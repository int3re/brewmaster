return function(ctx)
    local L = ctx.L

    -- Menu.Create(first, section, second, third, group): CMenuGroup — документированная 5-аргументная форма.
    -- Имена виджетов всегда английские: это их путь и ключ сохранённых настроек.
    --
    -- Версия 1.5: меню по образцу встроенного скрипта героя — вкладка героя с тремя внутренними вкладками, группы,
    -- иконки способностей и предметов, списки с картинками (CMenuMultiSelect), второстепенные настройки под
    -- шестерёнками (CMenuGearAttachment). Названия третьих вкладок перевести нельзя (у CThirdTab нет
    -- ForceLocalization), поэтому взяты строки, которые чит переводит сам по своему словарю (Main Settings), и
    -- названия способностей. Всё оформление — в pcall: ошибка в иконке не должна срывать загрузку скрипта.

    -- Пути картинок — по образцу примеров доки: panorama/images/spellicons/<способность>_png.vtex_c,
    -- panorama/images/items/<предмет без item_>_png.vtex_c, panorama/images/heroes/icons/<герой>_png.vtex_c.
    ---@param ability_name string
    ---@return string
    local function spell_icon(ability_name)
        return "panorama/images/spellicons/" .. ability_name .. "_png.vtex_c"
    end

    ---@param item_name string
    ---@return string
    local function item_icon(item_name)
        return "panorama/images/items/" .. item_name:gsub("^item_", "") .. "_png.vtex_c"
    end

    -- Глифы FontAwesome. В доке API есть только шестерёнка ("" — значение по умолчанию у Gear); остальные коды —
    -- стандартные глифы FontAwesome, взяты не из доки. Если глиф окажется не тем, меняется одна строка здесь.
    local FA = {
        gear = "\u{f013}", bars = "\u{f0c9}", check = "\u{f00c}", keyboard = "\u{f11c}", crosshairs = "\u{f05b}",
        shield = "\u{f132}", eye = "\u{f06e}", users = "\u{f0c0}", bolt = "\u{f0e7}", exit = "\u{f08b}",
        clock = "\u{f017}", language = "\u{f1ab}", list = "\u{f03a}", wrench = "\u{f0ad}",
    }

    ---Ставит виджету или вкладке картинку (путь panorama/...) либо глиф FontAwesome. Возвращает тот же объект.
    ---@generic T
    ---@param widget T
    ---@param image string
    ---@return T
    local function icon(widget, image)
        ---@type any
        local target = widget          -- Image и Icon есть у всех виджетов и вкладок, но общего класса у них нет
        local method = image:sub(1, 9) == "panorama/" and "Image" or "Icon"
        -- Смещение в доке необязательное ({0, 0}); обязательно ли оно на деле, неизвестно (GOTCHAS §13), поэтому
        -- сначала пробуем с явным смещением, затем без него.
        if not pcall(function() target[method](target, image, Vec2(0.0, 0.0)) end) then
            pcall(function() target[method](target, image) end)
        end
        return widget
    end

    ---Список с картинками (CMenuMultiSelect), идентификатор элемента — его подпись.
    ---Формат элементов в доке противоречив (GOTCHAS §1): в сигнатуре поля названы, в примере — позиционный массив
    ---{ id, путь, включён }. Берём форму из примера; если чит её не примет, откатываемся на текстовый MultiCombo —
    ---у обоих виджетов одинаковые :Get(id) и :SetCallback.
    ---@param parent CMenuGroup|CMenuGearAttachment
    ---@param name string
    ---@param entries {[1]: string, [2]: string, [3]: boolean}[]
    ---@return CMenuMultiSelect|CMenuMultiComboBox
    local function icon_list(parent, name, entries)
        local profile = ctx.profile
        local previous = profile.old and profile.old.profile.lists[name]
        if previous then entries = profile.ordered(previous, entries) end
        local ok, widget = pcall(function() return parent:MultiSelect(name, entries, true) end)
        if ok and widget then
            profile.lists[name] = widget
            if previous then
                -- Сохраняем также последовательность после перетаскивания.
                pcall(function() widget:Update(entries, true, true) end)
            end
            local tips = {}
            for _, entry in ipairs(entries) do tips[entry[1]] = entry[1] end
            pcall(function() widget:UpdateToolTips(tips) end)       -- при наведении — название элемента
            return widget
        end
        local labels, enabled = {}, {}
        for i, entry in ipairs(entries) do
            labels[i] = entry[1]
            if entry[3] then enabled[#enabled + 1] = entry[1] end
        end
        local fallback = parent:MultiCombo(name, labels, enabled)
        profile.lists[name] = fallback
        return fallback
    end

    -- Шестерёнки и строки-заголовки: в таблицу ui они не попадают, а гасить при выключенном скрипте их тоже нужно.
    -- scopes (версия 1.15): шестерёнка или строка -> вкладка, по главному переключателю которой она гаснет;
    -- current — вкладка, чьи виджеты сейчас создаются.
    ---@type any
    local menu_parts = { scopes = {} }

    ---Шестерёнка с настройками у виджета. Значок и мелкий шрифт передаём явно (GOTCHAS §13).
    ---Если чит шестерёнку не создал (или нет самого виджета-строки), возвращается группа: настройки лягут прямо в неё,
    ---меню станет длиннее, но скрипт загрузится — ошибка на верхнем уровне отменила бы его целиком.
    ---@param widget CMenuSwitch|CMenuLabel|CMenuComboBox|CMenuBind|CMenuSliderInt|nil
    ---@param name string
    ---@param ru string
    ---@param glyph? string
    ---@param group? CMenuGroup  куда класть настройки, если шестерёнки не будет (по умолчанию — родитель виджета)
    ---@return CMenuGearAttachment|CMenuGroup
    local function gear(widget, name, ru, glyph, group)
        if widget then
            local owner = widget
            local ok, attachment = pcall(function() return owner:Gear(name, glyph or FA.gear, true) end)
            if ok and attachment then
                menu_parts[#menu_parts + 1] = attachment
                if menu_parts.current then menu_parts.scopes[attachment] = menu_parts.current end
                return L(attachment, name, ru)
            end
            return group or owner:Parent()
        end
        return assert(group, "Brewmaster: no group for the settings of '" .. name .. "'")
    end

    ---Строка-заголовок с картинкой (CMenuLabel), к которой крепится шестерёнка со списком настроек.
    ---Картинку передаём сразу в конструктор: обязателен ли у Label второй аргумент, в игре не проверено.
    ---@param group CMenuGroup
    ---@param name string
    ---@param ru string
    ---@param image string
    ---@return CMenuLabel?
    local function row(group, name, ru, image)
        local ok, label = pcall(function() return group:Label(name, image) end)
        if ok and label then
            menu_parts[#menu_parts + 1] = label
            if menu_parts.current then menu_parts.scopes[label] = menu_parts.current end
            return L(label, name, ru)
        end
        return nil
    end

    ctx.spell_icon = spell_icon
    ctx.item_icon = item_icon
    ctx.FA = FA
    ctx.icon = icon
    ctx.icon_list = icon_list
    ctx.menu_parts = menu_parts
    ctx.gear = gear
    ctx.row = row
end
