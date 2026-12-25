-- Общий путь для загрузчика, настроек обновлений и игрового меню.
local tab_name = "Brewmaster [Lua]"
local layout = "sections"
local panels_marker = "panels_migrated"
local marker = "tabs_migrated"
local function group(name)
    return Menu.Create("Heroes", "Hero List", tab_name, "Combo", name)
end

local function hero_group(name)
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

-- Скрытие вкладки не убирает её клавиши из Binds Island. После копирования
-- отключаем только прежние виджеты. Обе сохранённые кнопки остаются на месте.
local function retire_bindings(previous)
    if not previous or not previous.ui then return end
    for _, widget in pairs(previous.ui) do
        if widget.Buttons then
            pcall(function() widget:ShowInBindIsland(false) end)
            pcall(function() widget:Disabled(true) end)
            hide(widget)
        end
    end
end

local function switch(parent, name)
    return (parent.Find and parent:Find(name)) or parent:Switch(name, true)
end

-- При ручной установке определяем наличие старого профиля. Значения читает сама
-- Umbrella через старые виджеты, поэтому не приходится перезаписывать gui.json.
local function saved_layout()
    local dir = Engine.GetCheatDirectory()
    if not dir or dir == "" then return nil end
    local f = io.open(dir:gsub("[\\/]$", "") .. "\\gui.json", "rb")
    if not f then return nil end
    local ok, text = pcall(f.read, f, "a")
    f:close()
    if not ok or not text then return nil end
    local root = '"Heroes/Hero List/' .. tab_name .. '/'
    local key = '/Hero Settings/Combo key"'
    -- Клавиша комбо может быть ещё не назначена. Достаточно настроек вкладок.
    if text:find(root .. "Combo/", 1, true) or text:find(root .. "Earth/", 1, true)
        or text:find(root .. "Storm/", 1, true) or text:find(root .. "Fire/", 1, true) then
        local old = {}
        for _, name in ipairs({"Earth", "Storm", "Fire", "Combo/Updates"}) do
            old[name] = text:find(root .. name .. "/", 1, true) ~= nil
        end
        return "tabs", old
    end
    if text:find(root .. "Main Settings" .. key, 1, true) then return "hero" end
    if text:find('"General/Main/Brewmaster/Main Settings' .. key, 1, true) then return "general" end
    return "fresh"
end

local function marked(key)
    if not Config or not Config.ReadInt then return false end
    local ok, value = pcall(Config.ReadInt, "brew_int3re", key, 0)
    return ok and value == 1
end

local function migration_source(incoming, where)
    if marked(marker) or (incoming and incoming.layout == "tabs") then return end
    if where then
        if where == "hero" then return hero_group end
        if where == "general" then return old_group end
        return
    end
    -- Если gui.json недоступен, используем версию загрузчика и отметку предыдущего переноса.
    if incoming then return incoming.layout == tab_name and hero_group or old_group end
    if marked("hero_menu_migrated") then return hero_group end
    local available, dir = pcall(function() return Engine.GetCheatDirectory() end)
    if available and type(dir) == "string" and dir ~= "" and Config and Config.WriteInt then
        return old_group
    end
end

local function previous_menu(import, source)
    local old = {profile = {legacy = true, group = source, hide = hide, hide_group = hide_group, lists = {}}}
    -- Только конструкторы. У старых виджетов нет игровых обработчиков и OnUpdateEx.
    for _, name in ipairs({"core/data", "menu/language", "menu/widgets", "menu/layout", "menu/main",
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

-- Порядок вкладок задаётся при создании. Сохраняем путь настроек при смене
-- языка клиента, а виджеты внутри вкладок переводим независимо от него.
local function create_pages()
    local lang = 0
    if Config and Config.ReadInt then
        local ok, saved = pcall(Config.ReadInt, "brew_int3re", "page_language", 0)
        if ok then lang = saved end
    end
    if lang ~= 1 and lang ~= 2 then
        local ok, probe = pcall(function() return Localizer.Get("Enabled") end)
        lang = ok and probe and probe:find("[\208\209]") and 1 or 2
    end
    local hero = group("Hero Settings")
    local root = hero:Parent():Parent()
    local pages = {hero = hero, language = lang}
    pages.items = root:Create("Items")
    pages.split = root:Create("Split")
    pages.pandas = root:Create(lang == 1 and "Панды" or "Brewlings")
    pages.stance = root:Create("Stance")
    pages.hud = root:Create("HUD")
    pages.updates = root:Create(lang == 1 and "Обновления" or "Updates")
    return pages
end

return function(import, incoming)
    local profile = {group = group, lists = {}, ordered = ordered, hide = hide, hide_group = hide_group, previous_groups = {}}
    local errors = 0
    function profile.copy(src, dest, list)
        if not pcall(transfer, src, dest, list) then errors = errors + 1 end
    end

    if incoming and incoming.layout == layout then
        -- Локальная сборка уже подготовила нужную вкладку для загруженного релиза.
        profile.updates, profile.old = incoming, incoming.old
    else
        local migrated = marked(panels_marker)
        local where, old, source
        if not migrated then
            local ok, saved, panels = pcall(saved_layout)
            if ok then where, old = saved, panels end
            source = migration_source(incoming, where)
        end
        local pages = create_pages()
        local status = pages.updates:Create("Version", Enum.GroupSide.Left)
        local parent = pages.updates:Create("Updates", Enum.GroupSide.Right)
        local updates = {layout = layout, group = parent, status = status, pages = pages,
            enabled = switch(parent, "Use int3re releases"), auto = switch(parent, "Auto-update")}
        local legacy = incoming
        if not source and not migrated and not (incoming and incoming.old) then
            -- 1.25–1.27. Переносим только группы с изменившимся путём. Все бинды остаются на месте.
            local fallback = not where and (marked(marker) or (incoming and incoming.layout == "tabs"))
            updates.old_panels = old or (fallback and { Earth=true, Storm=true, Fire=true })
            if not legacy and (fallback or (old and old["Combo/Updates"])) then
                local previous = group("Updates")
                legacy = {layout = "tabs", group = previous, enabled = switch(previous, "Use int3re releases"),
                    auto = switch(previous, "Auto-update")}
            end
        end
        if source and not legacy then
            local old = source("Updates")
            legacy = {group = old, enabled = switch(old, "Use int3re releases")}
        end
        if legacy then
            hide_group(legacy.group)
            -- Старая группа обновлений 1.27 лежит в живой вкладке Combo.
            if legacy.layout ~= "tabs" then hide(legacy.group:Parent()) end
        end
        if source then
            profile.copy(legacy.enabled, updates.enabled)
            profile.copy(legacy.auto or switch(legacy.group, "Auto-update"), updates.auto)
            -- Загрузчик 1.23/1.24 мог уже создать невидимое меню из «Общего».
            local prior = incoming and incoming.old
            if prior and source == old_group then
                profile.old = prior
            else
                local ok, old = pcall(previous_menu, import, source)
                if ok then
                    profile.old = old
                else
                    pcall(Log.Write, "[BREW] Cannot restore previous menu: " .. tostring(old))
                end
            end
            updates.old = profile.old
        end
        if legacy and legacy.layout == "tabs" then
            if not migrated then
                profile.copy(legacy.enabled, updates.enabled)
                if legacy.auto then profile.copy(legacy.auto, updates.auto) end
            end
            profile.old, updates.old = legacy.old, legacy.old
        end
        if incoming then
            updates.previous = incoming.enabled
            -- Старый загрузчик читает этот переключатель до передачи управления новой сборке.
            profile.copy(incoming.enabled, updates.enabled)
        end
        profile.updates = updates
    end

    profile.pages, profile.old_panels = profile.updates.pages, profile.updates.old_panels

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
        if errors == 0 and Config and Config.WriteInt then
            if not marked(panels_marker) then pcall(Config.WriteInt, "brew_int3re", panels_marker, 1) end
            pcall(Config.WriteInt, "brew_int3re", "page_language", profile.pages.language)
        end
        -- При обновлении ранний загрузчик мог сам открыть ещё один старый профиль.
        if incoming and incoming.old ~= profile.old then retire_bindings(incoming.old) end
        retire_bindings(profile.old)
        if profile.old then
            if errors == 0 then
                if Config and Config.WriteInt then pcall(Config.WriteInt, "brew_int3re", marker, 1) end
                pcall(Log.Write, "[BREW] Settings and bindings moved to tabs / " .. tab_name)
            else
                pcall(Log.Write, "[BREW] Settings migration errors: " .. errors)
            end
            profile.old, profile.updates.old = nil, nil
        end
    end
    return profile
end
