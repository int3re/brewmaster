return function(ctx)
    local AB, OPTS, L, spell_icon = ctx.AB, ctx.OPTS, ctx.L, ctx.spell_icon
    local FA, icon, gear, G = ctx.FA, ctx.icon, ctx.gear, ctx.G
    local ui, combo = ctx.ui, ctx.combo
    local indicators = G.overlay
    local orders = G.orders or indicators
    local marks = G.marks or indicators

    -- ===== группа «Drawing» =====
    ui.ov_clap = icon(L(G.overlay:Switch("Thunder Clap radius", true), "Thunder Clap radius", "Радиус Thunder Clap"), spell_icon(AB.clap))
    ui.ov_stance = icon(L(G.overlay:Switch("Current stance", true), "Current stance", "Текущая стойка"), spell_icon(AB.brawler))
    ui.ov_timer = icon(L(G.overlay:Switch("Primal Split timer", true), "Primal Split timer", "Таймер Primal Split"), spell_icon(AB.split))
    ui.ov_target = icon(L(G.overlay:Switch("Target marker", true), "Target marker", "Маркер цели"), FA.crosshairs)
    ui.ov_cooldowns = icon(L(G.overlay:Switch("Brewling cooldowns", true), "Brewling cooldowns", "Кулдауны брюлингов"), FA.clock)
    local gear_cd = not ctx.profile.legacy and indicators or gear(ui.ov_cooldowns, "Cooldown icons", "Иконки кулдаунов")
    ui.ov_cd_size = L(gear_cd:Slider("Cooldown icon size", 16, 48, 30, "%d"), "Icon size", "Размер иконок")
    ui.ov_cd_offset = L(gear_cd:Slider("Cooldowns: Y offset", -150, 150, 55, "%d"), "Vertical offset", "Смещение по Y")
    -- версия 1.8: кто отдал последний приказ
    ui.ov_source = icon(L(orders:Switch("Order source", true), "Show source", "Показывать источник",
        "For 4 seconds the top of the screen shows which module of the script gave the last order. If the hero acts and there is no 'Script:' line, the order did not come from this script.",
        "Вверху экрана 4 секунды видно, какой модуль скрипта отдал последний приказ. Если герой действует, а строки «Скрипт:» нет — приказ отдал не этот скрипт."), FA.list)
    local gear_source = G.orders or gear(ui.ov_source, "Order source settings", "Настройки источника приказа")
    ui.ov_source_other = L(gear_source:Switch("Show orders not from the script", true), "Include other orders", "Включая чужие приказы",
        "A second line: the last order for the hero or a brewling given by hand, by another script (with its signature) or by a built-in module of the cheat. Orders that the cheat does not pass to scripts are not visible.",
        "Вторая строка: последний приказ герою или брюлингу, отданный вручную, другим скриптом (с его подписью) или встроенным модулем чита. Приказы, которые чит не показывает скриптам, сюда не попадают.")
    ui.ov_source_y = L(gear_source:Slider("Order source: Y position", 40, 900, 210, "%d"), "Vertical position", "Положение по Y")
    -- версия 1.7: метки ВКЛ/ВЫКЛ над способностями на панели игры
    ui.pn_mode = icon(combo(marks, "Ability toggles", OPTS.panel, 1, "Abilities", "Умения",
        "On/off marks above the abilities: which of them the script uses by itself. Click a mark to toggle; the mark above Drunken Brawler switches auto stance. If the game HUD panel is not found, a separate strip of icons is drawn.",
        "Метки ВКЛ/ВЫКЛ над способностями: какие из них скрипт применяет сам. Клик по метке переключает; метка над Drunken Brawler включает и выключает авто-стойки. Если панель игры не нашлась, рисуется отдельная полоса значков."), FA.list)
    local gear_panel = G.marks or gear(ui.pn_mode, "Toggle marks", "Метки переключателей")
    -- Версия 1.19: такие же метки на предметах инвентаря и на нейтральном предмете
    ui.pn_items = icon(L(marks:Switch("Item toggles", true), "Items", "Предметы",
        "ON/OFF marks on the inventory slots and on the neutral item slot of the game HUD: a click takes the item out of the combo or puts it back. These are the same switches as the 'Main slots' and 'Neutral' lists and Blink in 'Combo order'. Items the combo does not use get no mark.",
        "Метки ВКЛ/ВЫКЛ на слотах инвентаря и на слоте нейтрального предмета в HUD игры: клик убирает предмет из комбо или возвращает. Это те же переключатели, что списки «Основные слоты», «Нейтральные» и Blink в «Порядке комбо». У предметов, которые комбо не применяет, метки нет."), FA.check)
    ui.pn_item_offset = L(gear_panel:Slider("Item marks: Y offset", -80, 80, 0, "%d"), "Item offset, Y", "Предметы по Y",
        "The mark sits at the top edge of the item slot. A negative value moves it up, above the slot.",
        "Метка стоит у верхнего края слота предмета. Отрицательное значение поднимает её выше слота.")
    ui.pn_click = L(gear_panel:Switch("Toggle by click", true), "Toggle on click", "Переключать кликом",
        "Off: the marks only show the state, a click on them goes to the game as usual.",
        "Выключено: метки только показывают состояние, клик по ним уходит в игру как обычно.")
    ui.pn_scale = L(gear_panel:Slider("Marks: size, %", 60, 200, 100, "%d"), "Size, %", "Размер, %")
    ui.pn_offset = L(gear_panel:Slider("Marks: Y offset", -150, 150, 0, "%d"), "Ability offset, Y", "Умения по Y",
        "Moves the marks up (negative) or down relative to the ability icons.",
        "Сдвигает метки вверх (отрицательное значение) или вниз относительно значков способностей.")
    ui.pn_strip_x = L((G.strip or gear_panel):Slider("Strip: X offset", -1500, 1500, 0, "%d"), "Horizontal offset", "Смещение по X")
    ui.pn_strip_y = L((G.strip or gear_panel):Slider("Strip: Y offset", -900, 300, 0, "%d"), "Vertical offset", "Смещение по Y",
        "The separate strip is drawn in the lower part of the screen, centred; these offsets move it.",
        "Отдельная полоса рисуется в нижней части экрана по центру; эти смещения её двигают.")
end
