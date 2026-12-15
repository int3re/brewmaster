-- Lua 5.4. Сначала собрать build и manifest. Сеть и каталог Umbrella не используются.
local root = debug.getinfo(1, "S").source:match("^@(.*[/\\])tests[/\\]") or "./"
local function read(name)
    local f = assert(io.open(root .. name, "rb"))
    local data = assert(f:read("a"))
    f:close()
    return data
end
local launcher = io.open(root .. "scripts/brewmaster.lua", "rb")
local prefix = launcher and "scripts/brewmaster/updates/" or "brewmaster/updates/"
if launcher then launcher:close() end
local sha = dofile(root .. prefix .. "sha256.lua")
local store = dofile(root .. prefix .. "release.lua")
local updater = dofile(root .. prefix .. "client.lua")
local bundle, pointer = read("dist/brewmaster.lua"), read("dist/latest.txt")
assert(sha("") == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
assert(sha("abc") == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
local base = store("1.9", sha)
local current = assert(base.parse(pointer))
assert(current.size == #bundle and current.hash == sha(bundle))
assert(base.newer({version = "1.10"}) and not base.newer({version = "1.8"}))
assert(not base.newer({version = "1.9"}) and base.newer({version = "2.0"}))
assert(base.parse("1.0 42 " .. current.hash))
for _, value in ipairs({"1.9.9", "2.01", "0.1", "1.2345", "../2.1", "2.1\n2.2"}) do
    assert(not base.parse(value .. " 42 " .. current.hash))
end
for _, value in ipairs({"", pointer .. "x", "2.0 0 " .. current.hash, "2.0 5000000 " .. current.hash,
    "2.0 10 xx", "2.0 10 " .. current.hash .. " https://example.com"}) do assert(not base.parse(value)) end
print("Manifest and SHA-256 OK")

local clock, playing, requests, reloads, files, cfg, broken, tick, client, ui
local latest = "https://raw.githubusercontent.com/int3re/brewmaster/main/latest.txt"
local link = "https://github.com/int3re/brewmaster/releases/download/v" .. current.version .. "/brewmaster.lua"
local old_time, old_open = os.time, io.open
os.time = function() return clock end
Engine = {
    IsInGame = function() return playing end,
    GetCheatDirectory = function() return "T:\\test\\" end,
    ReloadScriptSystem = function() assert(playing == false) reloads = reloads + 1 end,
}
Config = {
    ReadString = function(id, key, fallback) assert(id == "brew_int3re") return cfg[key] or fallback end,
    WriteString = function(id, key, value)
        assert(id == "brew_int3re")
        if broken ~= key then cfg[key] = value end
    end,
}
HTTP = { Request = function(method, url, opts, callback)
    assert(method == "GET" and opts.timeout == 12)
    if broken == "send" then return false end
    requests[#requests + 1] = { url = url, cb = callback }
    return true
end }
Log = { Write = function() end }
io.open = function(path, mode)
    assert(path:match("^T:\\test\\assets\\data\\brew_int3re_%d+_%d+_%x+%.lua$"), path)
    if mode == "rb" and not files[path] then return nil end
    if mode == "wb" and broken == "open" then return nil end
    return {
        read = function() return files[path] end,
        write = function(_, data)
            assert(playing == false)
            files[path] = broken == "partial" and data:sub(1, 50) or data
            return true
        end,
        close = function() return broken ~= "close" end,
    }
end
local function reset()
    clock, playing, requests, reloads, files, cfg, broken = 100, false, {}, 0, {}, {}, nil
    local function switch() return {on=true, Get=function(self) return self.on end} end
    ui = { enabled = switch(), auto = switch() }
    local ctx = { script = {}, release = base, updates = ui }
    updater(ctx)
    client, tick = ctx.updater, ctx.script.OnUpdateEx
    client.render = function() end
end
local function after(n)
    clock = clock + n
    tick()
end
local function reply(url, body, code, header)
    local req = assert(table.remove(requests, 1), url)
    assert(req.url == url, req.url)
    req.cb({code = tostring(code or 200), response = body, header = header})
end

reset()
playing = true
after(6)
assert(#requests == 0)
playing = false
after(1)
client.click()
assert(#requests == 1)
reply(latest, "1.9 42 " .. current.hash)
assert(client.state == "latest")
after(3599)
assert(#requests == 0)
after(1)
local expired = assert(table.remove(requests, 1))
after(15)
assert(client.state == "network")
after(599)
assert(#requests == 0)
after(1)
expired.cb({code = 200, response = pointer})
assert(client.state == "checking" and #requests == 1)
reply(latest, pointer)
ui.auto.on = false
client.changed()
reply(link, bundle)
assert(not cfg.installed and not next(files) and not client.busy())
after(3600)
assert(#requests == 0)
client.click()
reply(latest, pointer)
assert(client.state == "available" and #requests == 0)
client.click()
reply(link, bundle, 302, "Location: https://release-assets.githubusercontent.com.invalid/fake")
assert(client.state == "network" and #requests == 0)
ui.enabled.on = false
client.click()
assert(#requests == 0)
print("Schedule, timeout, cancellation, manual checks and redirects OK")

for _, fault in ipairs({"send", "open", "partial", "close", "installed", "previous", "changed", "truncated"}) do
    reset()
    broken = fault
    if fault == "previous" then cfg.previous = "stale" end
    after(6)
    if fault ~= "send" then
        reply(latest, pointer)
        local data = bundle
        if fault == "changed" then data = data:sub(1, 100) .. "!" .. data:sub(102) end
        if fault == "truncated" then data = data:sub(1, -2) end
        reply(link, data)
    end
    after(2)
    assert(not cfg.installed and reloads == 0 and not client.busy(), fault)
    if fault == "changed" or fault == "truncated" then assert(client.state == "invalid" and not next(files)) end
end
reset()
local cfg_service = Config
Config = nil
after(6)
assert(client.state == "config" and #requests == 0)
Config = cfg_service
print("Failed download, integrity, storage and config OK")

reset()
after(5)
assert(#requests == 0)
after(1)
reply(latest, pointer)
playing = true
reply(link, bundle)
assert(client.state == "waiting" and not next(files))
after(300)
assert(#requests == 0)
playing = false
after(1)
local target = "https://release-assets.githubusercontent.com/github-production-release-asset/test"
reply(link, "", 302, "HTTP/1.1 302 Found\r\nLocation: " .. target .. "\r\n")
reply(target, bundle)
assert(client.state == "saved" and cfg.installed == current.record)
playing = true
after(1)
assert(reloads == 0)
playing = false
after(1)
after(5000)
assert(reloads == 1 and #requests == 0)
local saved_path, saved_code = next(files)
assert(saved_code:sub(-14) == "return import\n")
local module = "assets.data." .. current.name
local function callback() end
package.preload[module] = function()
    return function(name)
        assert(name == "main")
        return function(_, passed) assert(passed == ui) return {OnUpdate = callback} end
    end
end
assert(base.start(ui).OnUpdate == callback)
local newer = store(current.version, sha)
assert(not newer.start(ui))
local broken_version = "999.999"
local bad_bundle = "-- Brewmaster for Umbrella v" .. broken_version .. '\nerror("startup")\nreturn import("main")(import)\n'
local bad = assert(base.parse(broken_version .. " " .. #bad_bundle .. " " .. sha(bad_bundle)))
assert(newer.install(bad, bad_bundle))
assert(cfg.previous == current.record and cfg.installed == bad.record)
package.preload["assets.data." .. bad.name] = function() error("startup") end
assert(base.start(ui).OnUpdate == callback)
assert(cfg.installed == current.record and cfg.failed == bad.version)
files[saved_path] = saved_code:sub(2)
assert(not base.start(ui) and cfg.installed == "" and cfg.failed == current.version)
reset()
cfg.failed = current.version
after(6)
reply(latest, pointer)
assert(client.state == "rollback" and #requests == 0)
client.click()
reply(link, bundle)
assert(cfg.installed == current.record and cfg.failed == "")
io.open, os.time = old_open, old_time
print("Staging, match deferral, reload, fallback and manual retry OK")
print("UPDATER OK")
