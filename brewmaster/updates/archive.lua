-- Читаем только ZIP, который создаёт tools/brewmaster_modules.py. SHA-256 уже проверен.
-- Пути архива не попадают в io.open. Из них получаем только проверенные имена модулей.
local function key_for(name)
    local key = name:match("^scripts/brewmaster/([a-z0-9_/]+)%.lua$")
    if not key or #key > 90 or not key:match("^[a-z]") or key:find("/[^a-z]")
        or key:find("__", 1, true) or key:find("_/", 1, true) or key:sub(-1) == "/" then return end
    return key
end

local function unpack_zip(data, version)
    local tail = #data - 21
    if tail < 1 or data:sub(tail, tail + 3) ~= "PK\5\6" then return end
    local disk, start, entries, total, length, offset, comment = string.unpack("<I2I2I2I2I4I4I2", data, tail + 4)
    if disk ~= 0 or start ~= 0 or entries ~= total or total < 2 or total > 256
        or comment ~= 0 or offset + length + 1 ~= tail then return end
    local pos, central, modules = 1, offset + 1, {}
    for i = 1, total do
        if data:sub(pos, pos + 3) ~= "PK\3\4" or data:sub(central, central + 3) ~= "PK\1\2" then return end
        local flags, method = string.unpack("<I2I2", data, pos + 6)
        local packed, size, n, extra = string.unpack("<I4I4I2I2", data, pos + 18)
        if flags ~= 0 or method ~= 0 or extra ~= 0 or packed ~= size or size == 0 then return end
        local first = pos + 30 + n
        if first + size > offset + 1 or central + 46 + n > tail then return end
        local name = data:sub(pos + 30, first - 1)
        if data:sub(pos + 4, pos + 29) ~= data:sub(central + 6, central + 31)
            or data:sub(central + 32, central + 35) ~= "\0\0\0\0"
            or string.unpack("<I4", data, central + 42) ~= pos - 1
            or data:sub(central + 46, central + 45 + n) ~= name then return end
        if i == 1 then
            if name ~= "scripts/brew_loader.lua" then return end
        else
            local key = key_for(name)
            if not key or modules[key] then return end
            modules[key] = data:sub(first, first + size - 1)
        end
        pos, central = first + size, central + 46 + n
    end
    if pos ~= offset + 1 or central ~= tail or not modules.main or not modules["core/catalog"]
        or not modules["updates/archive"] or not modules["updates/release"] or not modules["updates/sha256"]
        or modules.main:match('version = "([^"]+)"') ~= version then return end
    for name in modules["core/catalog"]:gmatch('"([a-z0-9_/]+)",') do
        if not modules[name] then return end
    end
    return modules
end

return function(data, version)
    local ok, modules = pcall(unpack_zip, data, version)
    if ok then return modules end
end
