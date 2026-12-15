"""Validate Brewmaster, bundle a standalone Lua file or zip the modular installation."""
import argparse
import hashlib
from io import BytesIO
from pathlib import Path
import re
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
BASE = ROOT / "scripts" if (ROOT / "scripts/brewmaster.lua").is_file() else ROOT
ENTRY = BASE / "brewmaster.lua"
SOURCE = BASE / "brewmaster"
BOOT = {"main", "core/catalog", "updates/release", "updates/sha256"}


def version(modules):
    match = re.search(r'\bversion = "([1-9]\d{0,2}\.(?:0|[1-9]\d{0,2}))"', modules["main"])
    if not match:
        raise ValueError("Expected major.minor in main.lua")
    return match[1]


def collect():
    modules = {}
    for path in sorted(SOURCE.rglob("*.lua")):
        name = path.relative_to(SOURCE).with_suffix("").as_posix()
        if not re.fullmatch(r"[a-z][a-z0-9_]*(?:/[a-z][a-z0-9_]*)*", name):
            raise ValueError(f"Invalid module name: {name}")
        code = path.read_text(encoding="utf-8")
        if re.search(r"\b_ENV\b", code):
            raise ValueError(f"Explicit _ENV is not supported by Umbrella: {name}")
        modules[name] = code

    if not ENTRY.is_file() or not BOOT <= modules.keys():
        raise ValueError(f"Check launcher and bootstrap modules: {sorted(BOOT - modules.keys())}")
    version(modules)
    if 'require("brewmaster." .. path)' not in ENTRY.read_text(encoding="utf-8"):
        raise ValueError("Expected the modular launcher in brewmaster.lua")
    catalog = modules["core/catalog"]
    order = re.findall(r'^\s*"([^"]+)",', catalog, re.M)
    expected = modules.keys() - BOOT
    if set(order) != expected or len(order) != len(expected):
        raise ValueError(f"Check catalog for duplicates, missing {sorted(set(order) - expected)}, "
                         f"unlisted {sorted(expected - set(order))}")

    # Factories capture their imports in locals. A dependency must be ready at startup.
    available = {"script", "version", "updates", "release"}
    for name in order:
        code = modules[name]
        if not code.startswith("return function(ctx)"):
            raise ValueError(f"Expected a context factory in {name}")
        imports = set(re.findall(r"\bctx\.(\w+)", code))
        exports = set(re.findall(r"^    ctx\.(\w+) = ", code, re.M))
        missing = imports - available - exports
        if missing:
            raise ValueError(f"{name} uses {sorted(missing)} before initialization")
        if exports & available:
            raise ValueError(f"{name} redefines {sorted(exports & available)}")
        available.update(exports)
    return modules


def bundle(modules):
    lines = [f"-- Brewmaster for Umbrella v{version(modules)}",
             "local factories = {}"]
    for name, code in modules.items():
        lines.append(f'factories["{name}"] = function()\n{code.rstrip()}\nend')
    lines.extend(["local function import(name)", "    return assert(factories[name], name)()",
                  "end", 'return import("main")(import)', ""])
    return "\n".join(lines).encode("utf-8")


def archive(modules):
    stream = BytesIO()
    with ZipFile(stream, "w") as out:
        for path in [ENTRY, *(SOURCE / f"{name}.lua" for name in modules)]:
            # Stable timestamps and paths relative to Umbrella's scripts directory.
            info = ZipInfo(path.relative_to(BASE).as_posix(), (1980, 1, 1, 0, 0, 0))
            out.writestr(info, path.read_bytes(), compress_type=ZIP_DEFLATED)
    return stream.getvalue()


def manifest(modules):
    data = bundle(modules)
    return f"{version(modules)} {len(data)} {hashlib.sha256(data).hexdigest()}\n".encode("ascii")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=["check", "build", "zip", "manifest"])
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    modules = collect()
    if args.command == "check":
        print(f"OK: {len(modules)} modules")
        return
    filename, render = {"build": ("brewmaster.lua", bundle), "zip": ("brewmaster.zip", archive),
                        "manifest": ("latest.txt", manifest)}[args.command]
    suffix = Path(filename).suffix
    dest = (args.output or ROOT / "dist" / filename).resolve()
    if dest == ENTRY.resolve() or SOURCE.resolve() in dest.parents or dest.suffix.lower() != suffix:
        parser.error(f"Choose a {suffix} output outside the working modules and entry point")
    data = render(modules)
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_bytes(data)
    print(f"{dest} | {len(modules)} modules | {len(data)} bytes | SHA256 {hashlib.sha256(data).hexdigest()}")


if __name__ == "__main__":
    main()
