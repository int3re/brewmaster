-- Общий путь для загрузчика, настроек обновлений и игрового меню.
local tab_name = "Brewmaster [Lua]"
local marker = "hero_menu_migrated"
local function group(name)
    return Menu.Create("Heroes", "Hero List", tab_name, "Main Settings", name)
end

local function old_group(name)
    return Menu.Create("General", "Main", "Brewmaster", "Main Settings", name)
end

local function hide(tab)
    pcall(function() tab:Visible(false) end)
end

local function hide_group(parent)
    hide(parent)
    pcall(function() parent:SearchHidden(true) end)
end

local function switch(parent, name)
    return (parent.Find and parent:Find(name)) or parent:Switch(name, true)
end

-- При ручной установке определяем наличие старого профиля. Значения читает сама
-- Umbrella через старые виджеты, поэтому не приходится перезаписывать gui.json.
local function has_previous_profile()
    local dir = Engine.GetCheatDirectory()
    if not dir or dir == "" then return nil end
    local f = io.open(dir:gsub("[\\/]$", "") .. "\\gui.json", "rb")
    if not f then return nil end
    local ok, text = pcall(f.read, f, "a")
    f:close()
    if not ok or not text then return nil end
    local key = "/Main Settings/Hero Settings/Combo key\""
    if text:find('"Heroes/Hero List/' .. tab_name .. key, 1, true) then return false end
    return text:find('"General/Main/Brewmaster' .. key, 1, true) ~= nil
end

local function needs_copy(legacy)
    if Config and Config.ReadInt then
        local ok, done = pcall(Config.ReadInt, "brew_int3re", marker, 0)
        if ok and done == 1 then return false end
    end
    local ok, found = pcall(has_previous_profile)
    if ok and found ~= nil then return found end
    -- У загрузчика 1.22 уже есть группа. Если клиент запрещает читать gui.json,
    -- ручной переход также выполняем через API меню при первом запуске.
    if legacy then return true end
    local available, dir = pcall(function() return Engine.GetCheatDirectory() end)
    return available and type(dir) == "string" and dir ~= "" and Config and Config.WriteInt ~= nil
end

local function previous_menu(import)
    local old = {profile = {legacy = true, group = old_group, hide = hide, hide_group = hide_group, lists = {}}}
    -- Только конструкторы. У старых виджетов нет игровых обработчиков и OnUpdateEx.
    for _, name in ipairs({"core/data", "menu/language", "menu/widgets", "menu/main",
        "menu/auto", "menu/items", "menu/drawing", "menu/split", "menu/stances"}) do
        import(name)(old)
    end
    return old
end

local function ordered(previous, entries)
    local ok, order = pcall(function() return previous:List() end)
    if not ok or type(order) ~= "table" then return entries end
    local by_id, result = {}, {}
    for _, entry in ipairs(entries) do by_id[entry[1]] = entry end
    local function add(id)
        local entry = by_id[id]
        if not entry then return end
        by_id[id] = nil
        local read, value = pcall(previous.Get, previous, id)
        if not read or type(value) ~= "boolean" then value = entry[3] end
        result[#result + 1] = {id, entry[2], value}
    end
    for _, id in ipairs(order) do add(id) end
    for _, entry in ipairs(entries) do add(entry[1]) end
    return result
end

local function transfer(src, dest, list)
    if list then
        local selected = {}
        for _, name in ipairs(src:List()) do
            if src:Get(name) then selected[#selected + 1] = name end
        end
        dest:Set(selected)
    elseif src.Buttons then
        local ok, first, second = pcall(src.Buttons, src)
        if not ok then first, second = src:Get(0), src:Get(1) end
        if first and first > 0 then dest:Set(first, second and second > 0 and second or 0) end
    else
        local value = src:Get()
        if value ~= nil and value ~= dest:Get() then dest:Set(value) end
    end
end

return function(import, incoming)
    local profile = {group = group, lists = {}, ordered = ordered}
    local errors = 0
    function profile.copy(src, dest, list)
        if not pcall(transfer, src, dest, list) then errors = errors + 1 end
    end

    if incoming and incoming.layout == tab_name then
        profile.updates, profile.old = incoming, incoming.old
    else
        local legacy = incoming
        local migrate = needs_copy(legacy)
        if migrate and not legacy then
            local parent = old_group("Updates")
            legacy = {group = parent, enabled = switch(parent, "Use int3re releases")}
        end
        if legacy then
            hide_group(legacy.group)
            hide(legacy.group:Parent())
        end
        local parent = group("Updates")
        local updates = {layout = tab_name, group = parent,
            enabled = switch(parent, "Use int3re releases"), auto = switch(parent, "Auto-update")}
        if migrate then
            profile.copy(legacy.enabled, updates.enabled)
            profile.copy(switch(legacy.group, "Auto-update"), updates.auto)
            local ok, old = pcall(previous_menu, import)
            if ok then
                profile.old, updates.old = old, old
            else
                pcall(Log.Write, "[BREW] Cannot restore General/Brewmaster: " .. tostring(old))
            end
        end
        if incoming then
            -- Старый загрузчик решает, запускать ли релизы, до входа в этот модуль.
            updates.previous = incoming.enabled
            profile.copy(incoming.enabled, updates.enabled)
        end
        profile.updates = updates
    end

    function profile.restore(ui)
        if not profile.old then return end
        local lists = {}
        for _, value in pairs(profile.old.profile.lists) do lists[value] = true end
        for key, src in pairs(profile.old.ui) do
            local dest = ui[key]
            if key == "team" then
                for i, slider in ipairs(src) do profile.copy(slider, dest[i]) end
            elseif key ~= "lang" and dest then
                profile.copy(src, dest, lists[src])
            end
        end
    end

    function profile.finish()
        if profile.old then
            if errors == 0 then
                if Config and Config.WriteInt then pcall(Config.WriteInt, "brew_int3re", marker, 1) end
                pcall(Log.Write, "[BREW] Settings and bindings moved to Heroes / " .. tab_name)
            else
                pcall(Log.Write, "[BREW] Settings migration errors: " .. errors)
            end
            profile.old, profile.updates.old = nil, nil
        end
    end
    return profile
end
