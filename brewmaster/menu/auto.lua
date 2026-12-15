return function(ctx)
    local AB, TP_ITEM, OPTS, L = ctx.AB, ctx.TP_ITEM, ctx.OPTS, ctx.L
    local spell_icon, item_icon, icon, gear = ctx.spell_icon, ctx.item_icon, ctx.icon, ctx.gear
    local G, ui, combo = ctx.G, ctx.ui, ctx.combo

    -- ===== группа «Auto Usage» =====
    ui.em_enabled = icon(L(G.auto:Switch("Emergency Primal Split", true), "Emergency Primal Split", "Аварийный Primal Split",
        "Cast Primal Split automatically in danger. Works without the combo key.",
        "Автоматически нажимать Primal Split в опасности. Работает без клавиши комбо."), spell_icon(AB.split))
    local gear_em = gear(ui.em_enabled, "Emergency settings", "Условия срабатывания")
    ui.em_hp = L(gear_em:Slider("HP below, %", 5, 80, 25, "%d"), "HP below, %", "HP ниже, %",
        "Trigger when health is below this value and the hero is taking damage.",
        "Сработать, когда здоровье ниже этого значения и герой получает урон.")
    ui.em_burst = L(gear_em:Slider("Burst per second, % of max HP", 0, 80, 0, "%d"), "Burst per second, % of max HP", "Урон за секунду, % от макс. HP",
        "Trigger when damage taken in about a second reaches this share of max health. 0 — off.",
        "Сработать, когда урон примерно за секунду достигает этой доли максимального здоровья. 0 — выключено.")
    ui.em_heroes = L(gear_em:Switch("Only with enemy heroes nearby", true), "Only with enemy heroes nearby", "Только если рядом вражеские герои",
        "Do not spend the ultimate on creeps, towers or Roshan.",
        "Не тратить ульту на крипов, башни и Рошана.")
    ui.em_projectile = L(gear_em:Switch("Dodge ability projectile", false), "Dodge ability projectile", "Уходить от снаряда способности",
        "Experimental: split when an enemy ability projectile is flying at the hero and there is time to finish the cast.",
        "Экспериментально: уходить в ульту, когда в героя летит снаряд вражеской способности и хватает времени на каст.")
    -- Версия 1.11: Primal Split ради сбития TP
    ui.tp_split = icon(combo(G.auto, "Primal Split to cancel TP", OPTS.tp_split, 1, "Primal Split ради сбития TP",
        "An enemy hero starts a Town Portal Scroll: the script calculates whether the brewlings have time to appear and cancel it with the boulder (Earth) or Cyclone (Storm) before the teleport ends, and only then casts Primal Split.",
        "Вражеский герой начал телепорт: скрипт считает, успеют ли брюлинги появиться и сбить его камнем (Earth) или Cyclone (Storm) до конца телепорта, и только тогда нажимает Primal Split."), item_icon(TP_ITEM))
    local gear_tp = gear(ui.tp_split, "TP split settings", "Расчёт времени")
    ui.tp_reserve = L(gear_tp:Slider("TP split: time reserve, ms", 0, 800, 250, "%d"), "TP split: time reserve, ms", "Сплит на TP: запас времени, мс",
        "Added to the calculated time: cast of Primal Split 0.55 s, appearance of the brewlings 0.6 s, their reaction 0.15 s, cast of the ability and flight of the boulder. Covers ping. Increase it if the ultimate is spent and the teleport still completes.",
        "Прибавляется к расчётному времени: каст Primal Split 0.55 с, появление брюлингов 0.6 с, их реакция 0.15 с, замах способности и полёт камня. Покрывает пинг. Увеличьте, если ульта потрачена, а телепорт всё равно прошёл.")
    ui.clap_auto = icon(L(G.auto:Switch("Auto Clap without key", false), "Auto Clap without key", "Авто-Clap без клавиши",
        "Cast Thunder Clap by itself when enough enemy heroes are in radius. Does not break invisibility.",
        "Нажимать Thunder Clap самому, когда в радиусе достаточно вражеских героев. Из невидимости не выходит."), spell_icon(AB.clap))
    local gear_auto_clap = gear(ui.clap_auto, "Auto Clap settings", "Настройки авто-Clap")
    ui.clap_auto_min = L(gear_auto_clap:Slider("Auto Clap: heroes in radius", 1, 5, 2, "%d"), "Auto Clap: heroes in radius", "Авто-Clap: героев в радиусе")
    -- Килл-стил по умолчанию выключен: у чита есть свой общий Kill Stealer, он работает и без скрипта героя.
    ui.ks_clap = icon(L(G.auto:Switch("Kill steal with Thunder Clap", false), "Kill steal with Thunder Clap", "Добивать через Thunder Clap",
        "Casts Thunder Clap without the key when it kills an enemy hero in radius. Damage is taken by level from the game data, talents are not counted.",
        "Нажимает Thunder Clap без клавиши, когда он добивает вражеского героя в радиусе. Урон берётся по уровню из данных игры, таланты не учитываются."), spell_icon(AB.clap))
    local gear_ks = gear(ui.ks_clap, "Kill steal settings", "Настройки килл-стила")
    ui.ks_margin = L(gear_ks:Slider("Safety margin, HP", 0, 200, 30, "%d"), "Safety margin, HP", "Запас, HP",
        "The enemy must have this much less health than the estimated damage.",
        "На столько здоровья у врага должно быть меньше расчётного урона.")
end
