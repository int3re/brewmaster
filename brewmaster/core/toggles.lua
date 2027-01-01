return function(ctx)
    local AB, ui, apply_dependencies, ready_ability = ctx.AB, ctx.ui, ctx.apply_dependencies, ctx.ready_ability
    local log_line = ctx.log_line

    -- Переключатели способностей (версия 1.7). У каждой способности, которую скрипт нажимает сам, один переключатель:
    -- он хранится в меню, читается логикой через allowed() и рисуется меткой на панели способностей (см. оверлей).

    ---@class AbilityToggle
    ---@field unit "hero"|"earth"|"storm"|"fire"|"void"  у кого эта способность
    ---@field ability string                        внутреннее имя способности (npc_abilities.json)
    ---@field short string                          подпись, если иконка не загрузилась
    ---@field en string                             что включает переключатель — строка подсказки
    ---@field ru string
    ---@field get fun(): boolean                    состояние в меню
    ---@field set fun(on: boolean)                  записать состояние в меню

    ---@type AbilityToggle[]
    local TOGGLES = {}
    ---@type table<string, AbilityToggle>
    local TOGGLE_BY_ABILITY = {}

    do
        ---@param unit "hero"|"earth"|"storm"|"fire"|"void"
        ---@param ability string
        ---@param short string
        ---@param en string
        ---@param ru string
        ---@param get fun(): boolean
        ---@param set fun(on: boolean)
        local function add_toggle(unit, ability, short, en, ru, get, set)
            local toggle = { unit = unit, ability = ability, short = short, en = en, ru = ru, get = get, set = set }
            TOGGLES[#TOGGLES + 1] = toggle
            TOGGLE_BY_ABILITY[ability] = toggle
        end

        ---Переключатель — элемент списка с картинками (у MultiSelect и запасного MultiCombo одинаковые Get и Set).
        ---@param list CMenuMultiSelect|CMenuMultiComboBox
        ---@param id string
        ---@return fun(): boolean
        ---@return fun(on: boolean)
        local function list_item(list, id)
            return function() return list:Get(id) end, function(on) list:Set(id, on) end
        end

        add_toggle("hero", AB.clap, "TC", "Thunder Clap in the combo", "Thunder Clap в комбо", list_item(ui.combo_order, "Thunder Clap"))
        add_toggle("hero", AB.cinder, "CB", "Cinder Brew in the combo", "Cinder Brew в комбо", list_item(ui.combo_order, "Cinder Brew"))
        add_toggle("hero", AB.brawler, "DB", "Auto stance switching", "Автопереключение стоек",
            function() return ui.st_enabled:Get() end, function(on) ui.st_enabled:Set(on) end)
        add_toggle("hero", AB.courage, "LC", "Liquid Courage on self in combo", "Liquid Courage на себя в комбо",
            list_item(ui.combo_order, "Liquid Courage"))
        add_toggle("hero", AB.split, "PS", "Primal Split in the combo", "Primal Split в комбо", list_item(ui.combo_order, "Primal Split"))
        add_toggle("earth", AB.boulder, "HB", "Earth throws Hurl Boulder by itself", "Earth сам бросает Hurl Boulder",
            list_item(ui.sp_abilities, "Hurl Boulder"))
        add_toggle("storm", AB.dispel, "DM", "Storm casts Dispel Magic by itself", "Storm сам применяет Dispel Magic",
            list_item(ui.sp_abilities, "Dispel Magic"))
        add_toggle("storm", AB.cyclone, "CY", "Storm casts Cyclone by itself", "Storm сам применяет Cyclone",
            list_item(ui.sp_abilities, "Cyclone"))
        add_toggle("storm", AB.wind_walk, "WW", "Storm uses Wind Walk by itself", "Storm сам уходит в Wind Walk",
            list_item(ui.sp_abilities, "Wind Walk"))
        -- версия 1.17: Fire Pull — такой же элемент списка, как остальные (раньше его включал список направления)
        add_toggle("fire", AB.pull, "FP", "Fire uses Fire Pull by itself", "Fire сам применяет Fire Pull",
            list_item(ui.sp_abilities, "Fire Pull"))
    end

    -- Если меню не приняло запись (Set), метка живёт своим состоянием, пока значение в меню не поменяют руками.
    ---@type table<string, {on: boolean, menu: boolean}>
    local forced = {}

    ---Включена ли способность: её переключатель в меню (или состояние с панели, если меню запись не приняло).
    ---У способности без переключателя — всегда true.
    ---@param ability string
    ---@return boolean
    local function allowed(ability)
        local toggle = TOGGLE_BY_ABILITY[ability]
        if not toggle then return true end
        local menu = toggle.get()
        local override = forced[ability]
        if override then
            if override.menu == menu then return override.on end
            forced[ability] = nil                    -- значение в меню изменили руками — оно снова главное
        end
        return menu
    end

    ---Переключает способность (клик по метке). Запись в меню — в pcall: если чит её не принял, состояние остаётся
    ---за скриптом и в журнал уходит пометка.
    ---@param toggle AbilityToggle
    ---@param source string  откуда пришёл клик: "event" (OnKeyEvent) или "poll" (опрос мыши)
    local function flip(toggle, source)
        local on = not allowed(toggle.ability)
        pcall(toggle.set, on)
        pcall(apply_dependencies)      -- версия 1.15: вкладка гаснет и от метки или клавиши (вызовет ли чит колбэк на Set, неизвестно)
        local menu = toggle.get()
        forced[toggle.ability] = menu ~= on and { on = on, menu = menu } or nil
        log_line(string.format("toggle %s -> %s (%s%s)", toggle.ability, on and "on" or "off", source,
            menu ~= on and ", menu did not accept Set" or ""))
    end

    ---Способность, которую скрипту разрешено применять самому (переключатель включён) и которая сейчас готова.
    ---@param npc CNPC
    ---@param name string
    ---@return CAbility?
    local function auto_ability(npc, name)
        if not allowed(name) then return nil end
        return ready_ability(npc, name)
    end

    ctx.TOGGLES = TOGGLES
    ctx.TOGGLE_BY_ABILITY = TOGGLE_BY_ABILITY
    ctx.allowed = allowed
    ctx.flip = flip
    ctx.auto_ability = auto_ability
end
