return function(ctx)
    local locale = ctx.locale
    local apply_language, menu_parts, G, ui = ctx.apply_language, ctx.menu_parts, ctx.G, ctx.ui
    local gear_general, resolve_language = ctx.gear_general, ctx.resolve_language

    ctx.profile.restore(ui)
    apply_language(false)

    ui.lang:SetCallback(function()
        local new_lang = resolve_language()
        if new_lang ~= locale.lang then
            locale.lang = new_lang
            apply_language(true)
        end
    end, false)

    ---Зависимые настройки: радиусы поиска — по режиму цели, правила дуэли — по режиму дуэли.
    local function apply_dependencies()
        -- Версия 1.15: вкладки Primal Split и Drunken Brawler и модуль побега гаснут по своим главным переключателям.
        -- Вкладка виджета — по началу его имени в таблице ui; главные переключатели и клавиша авто-стойки не гаснут.
        local scope_off = { split = not ui.sp_enabled:Get(), stance = not ui.st_enabled:Get(), escape = not ui.esc_enabled:Get() }
        local prefix_scope = { sp = "split", mc = "split", st = "stance", esc = "escape" }
        local masters = { [ui.sp_enabled] = true, [ui.st_enabled] = true, [ui.st_toggle_key] = true, [ui.esc_enabled] = true }
        for name, widget in pairs(ui) do
            local scope = prefix_scope[name:match("^(%a+)_") or ""]
            if scope and not masters[widget] then
                local off = scope_off[scope]
                pcall(function() widget:Disabled(off) end)
            end
        end
        for part, scope in pairs(menu_parts.scopes) do
            local off = scope_off[scope] == true
            pcall(function() part:Disabled(off) end)
        end
        local by_cursor = ui.target_mode:Get() == 0
        ui.cursor_radius:Disabled(not by_cursor)
        ui.hero_radius:Disabled(by_cursor)
        local duel_off = scope_off.stance or ui.st_both:Get() ~= 2
        ui.st_duel_pierce:Disabled(duel_off)
        ui.st_duel_normal:Disabled(duel_off)
        ui.st_pierce_min:Disabled(duel_off)
        ui.st_pierce_items:Disabled(duel_off)
    end

    -- Версия 1.6: скрипт выключен — меню гаснет (Disabled). Доступными остаются сам переключатель «Enabled» и настройки
    -- скрипта под его шестерёнкой (язык, пауза между приказами, журнал). Гасим и группы целиком, и каждый виджет,
    -- шестерёнку и строку-заголовок по отдельности: распространяется ли Disabled группы на вложенное, дока не говорит.
    ---@type any[]
    local dimmable = { G.auto, G.items, G.overlay, G.split, G.micro, G.keys, G.escape, G.stance, G.react, G.duel }
    do
        local keep_active = { [ui.enabled] = true, [ui.lang] = true, [ui.order_delay] = true, [ui.debug] = true }
        for name, widget in pairs(ui) do
            if name == "team" then
                for _, slider in ipairs(widget) do dimmable[#dimmable + 1] = slider end
            elseif not keep_active[widget] then
                dimmable[#dimmable + 1] = widget
            end
        end
        for _, part in ipairs(menu_parts) do
            if part ~= gear_general then dimmable[#dimmable + 1] = part end
        end
    end

    ---Гасит или зажигает меню по состоянию переключателя «Enabled».
    local function dim_menu()
        local off = not ui.enabled:Get()
        for _, widget in ipairs(dimmable) do
            pcall(function() widget:Disabled(off) end)
        end
        if not off then apply_dependencies() end     -- после включения возвращаем зависимые настройки в их состояние
    end

    ui.target_mode:SetCallback(apply_dependencies, false)
    ui.st_both:SetCallback(apply_dependencies, false)
    ui.sp_enabled:SetCallback(apply_dependencies, false)     -- версия 1.15: затемнение вкладок
    ui.st_enabled:SetCallback(apply_dependencies, false)
    ui.esc_enabled:SetCallback(apply_dependencies, false)
    ui.enabled:SetCallback(dim_menu, false)
    dim_menu()      -- состояние при загрузке; на forceCall не полагаемся

    ctx.apply_dependencies = apply_dependencies
end
