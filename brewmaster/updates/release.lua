-- Формат latest-zip.txt и единственная точка записи обновлений в assets/data.
local config = "brew_int3re"

local function number(v)
    local major, minor = v:match("^([1-9]%d?%d?)%.(%d%d?%d?)$")
    if not major or (#minor > 1 and minor:sub(1, 1) == "0") then return 0 end
    return tonumber(major) * 1000 + tonumber(minor)
end

local function parse(text)
    if type(text) ~= "string" or #text > 100 then return end
    local v, size, hash = text:match("^(%d+%.%d+) ([1-9]%d*) ([0-9a-f]+)\r?\n?$")
    if not v or number(v) == 0 or #hash ~= 64 or tonumber(size) > 4 * 1024 * 1024 then return end
    return { version = v, size = tonumber(size), hash = hash, record = v .. " " .. size .. " " .. hash,
        name = "brew_int3re_" .. v:gsub("%.", "_") .. "_" .. hash:sub(1, 12) }
end

local function get(key)
    if not Config or not Config.ReadString then return end
    local ok, value = pcall(Config.ReadString, config, key, "")
    if ok and type(value) == "string" then return value end
end

local function put(key, value)
    return Config and Config.WriteString and pcall(Config.WriteString, config, key, value) and get(key) == value
end

local function folder()
    local root = Engine.GetCheatDirectory()
    assert(type(root) == "string" and #root > 0)
    return root:gsub("[\\/]$", "") .. "\\assets\\data\\"
end

local function module_name(info, key)
    return info.name .. "__" .. key:gsub("/", "__")
end

local function read(file)
    local f = io.open(file, "rb")
    if not f then return end
    local ok, data = pcall(f.read, f, "a")
    local closed = f:close()
    if ok and closed then return data end
end

local function save(file, code)
    if read(file) == code then return true end
    local f = io.open(file, "wb")
    if not f then return false end
    local ok, written = pcall(f.write, f, code)
    local closed = f:close()
    return ok and written and closed and read(file) == code
end

return function(version, sha256, unpack_zip)
    local release = { parse = parse }
    local current = number(version)

    function release.newer(info)
        return info and number(info.version) > current
    end

    function release.ready()
        return Config and Config.WriteString and get("installed") ~= nil
    end

    function release.failed()
        return get("failed") or ""
    end

    local function verified(info, body)
        if type(body) ~= "string" or #body ~= info.size or sha256(body) ~= info.hash then return end
        return unpack_zip(body, info.version)
    end

    -- Сверяем все модули с архивом до первого require. Загружаем файлы только одного релиза.
    local function launch(info, updates)
        local dir = folder()
        local modules = verified(info, read(dir .. info.name .. ".zip"))
        if not modules then return end
        for key, code in pairs(modules) do
            if read(dir .. module_name(info, key) .. ".lua") ~= code then return end
        end
        local function import(key)
            assert(modules[key], key)
            return require("assets.data." .. module_name(info, key))
        end
        return import("main")(import, updates)
    end

    function release.start(updates)
        local installed, previous = parse(get("installed")), parse(get("previous"))
        if not installed or not release.newer(installed) then return end
        if previous and number(previous.version) >= number(installed.version) then previous = nil end
        for _, info in ipairs({installed, previous}) do
            if release.newer(info) and release.failed() ~= info.version then
                local ok, script = pcall(launch, info, updates)
                if ok and type(script) == "table" and type(script.OnUpdate) == "function" then
                    if info ~= installed then
                        put("installed", info.record)
                        put("previous", "")
                    end
                    return script
                end
                put("failed", installed.version)
                pcall(Log.Write, "[BREW] Cannot start " .. info.version .. ", rolling back")
            end
        end
        put("installed", "")
        put("previous", "")
    end

    -- Действующие файлы остаются на месте. Указатель меняется только после чтения записанной копии.
    function release.install(info, body)
        local modules = release.newer(info) and verified(info, body)
        if not modules then return false, "invalid" end
        local old = get("installed")
        if not old then return false, "config" end
        local last = parse(old)
        if release.newer(last) then return false, "restart" end
        local dir = folder()
        for key, code in pairs(modules) do
            if not save(dir .. module_name(info, key) .. ".lua", code) then return false, "write" end
        end
        if not save(dir .. info.name .. ".zip", body) then return false, "write" end
        local prior = last and last.version == version and old or ""
        if not put("previous", prior) or not put("failed", "") or not put("installed", info.record) then
            return false, "config"
        end
        return true
    end

    return release
end
