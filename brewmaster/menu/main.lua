return function(ctx)
    local locale = ctx.locale
    local AB, STANCE, NO_KEY, OPTS = ctx.AB, ctx.STANCE, ctx.NO_KEY, ctx.OPTS
    local L, spell_icon, item_icon, FA = ctx.L, ctx.spell_icon, ctx.item_icon, ctx.FA
    local icon, icon_list, gear, row = ctx.icon, ctx.icon_list, ctx.gear, ctx.row

    local g_hero = ctx.hero_group

    local STANCE_BY_OPTION = {
        [1] = STANCE.DRUNKEN_BRAWLER_STATE_EARTH,
        [2] = STANCE.DRUNKEN_BRAWLER_STATE_STORM,
        [3] = STANCE.DRUNKEN_BRAWLER_STATE_FIRE,
    }

    local ui = {}

    -- ===== вкладка «Combo», группа «Hero Settings» =====
    ui.enabled = icon(L(g_hero:Switch("Enabled", true), "Enabled", "Включено",
        "Only active when you play Brewmaster. You can set keys in the main menu.",
        "Работает только за Brewmaster. Назначить клавиши можно и в главном меню."), FA.check)
    if not ctx.profile.legacy then
        local ok, label = pcall(g_hero.Label, g_hero, "Waiting for Brewmaster", FA.clock)
        if ok and label then
            ctx.profile.waiting = L(label, "Paused on other heroes", "Пауза до выбора Brewmaster")
            label:Visible(false)
        end
    end
    local gear_general = gear(ui.enabled, "Script settings", "Настройки скрипта")
    -- Язык создаётся раньше остальных: списки сразу строятся на нужном языке.
    ui.lang = icon(L(gear_general:Combo("Language", { "Auto", "English", "Русский" }, 0), "Language", "Язык",
        "Auto follows the cheat interface language.", "Auto — язык интерфейса чита."), FA.language)
    if ctx.profile.old then ctx.profile.copy(ctx.profile.old.ui.lang, ui.lang) end

    ---Язык по настройке; Auto — язык интерфейса чита, затем язык игры.
    ---@return "en"|"ru"
    local function resolve_language()
        local choice = ui.lang:Get()
        if choice == 1 then return "en" end
        if choice == 2 then return "ru" end
        -- "Enabled" есть в словаре чита (localizer/ru.json); Localizer.Get возвращает перевод на текущем языке чита.
        -- Кириллица в UTF-8 начинается с байтов 0xD0/0xD1.
        local probe = Localizer.Get("Enabled")
        if probe and probe:find("[\208\209]") then return "ru" end
        local game_language = Steam.GetGameLanguage()
        if game_language and game_language:lower():find("rus", 1, true) then return "ru" end
        return "en"
    end

    locale.lang = resolve_language()

    ---Комбобокс с вариантами на текущем языке.
    ---@param group CMenuGroup|CMenuGearAttachment
    ---@param name string
    ---@param items {en: string[], ru: string[]}
    ---@param default integer
    ---@param en string
    ---@param ru string
    ---@param tip_en? string
    ---@param tip_ru? string
    ---@return CMenuComboBox
    local function combo(group, name, items, default, en, ru, tip_en, tip_ru)
        return L(group:Combo(name, items[locale.lang], default), en, ru, tip_en, tip_ru, items)
    end

    ui.order_delay = icon(L(gear_general:Slider("Order delay, ms", 50, 500, 120, "%d"), "Order delay, ms", "Пауза приказов, мс",
        "Minimum pause between the script's orders.",
        "Минимальная пауза между приказами скрипта."), FA.clock)
    ui.debug = icon(L(gear_general:Switch("Log orders", true), "Log orders", "Писать приказы в журнал",
        "Writes a line to the cheat console for every order of the script: which module gave it. Needed to find out why the hero acts by itself.",
        "Пишет в консоль чита строку на каждый приказ скрипта: какой модуль его отдал. Нужно, чтобы выяснить, почему герой действует сам."), FA.list)

    ui.key = icon(L(g_hero:Bind("Combo key", NO_KEY), "Combo key", "Клавиша комбо",
        "While held, the combo runs on the chosen target. The target is locked until the key is released.",
        "Пока клавиша зажата — выполняется комбо по выбранной цели. Цель фиксируется до отпускания клавиши."), FA.keyboard)
    ui.clap_key = icon(L(g_hero:Bind("Clap-only key", NO_KEY), "Clap only", "Только Clap",
        "Hold to cast Thunder Clap without using items or Cinder Brew.",
        "Удерживай для применения Thunder Clap без предметов и Cinder Brew."), spell_icon(AB.clap))
    local gear_clap = gear(ui.clap_key, "Thunder Clap settings", "Настройки Thunder Clap")
    ui.clap_radius = L(gear_clap:Slider("Thunder Clap radius", 200, 800, 400, "%d"), "Radius", "Радиус",
        "Thunder Clap radius: 400 in game data. Increase it if you have an area-of-effect bonus.",
        "Радиус Thunder Clap: 400 по данным игры. Увеличьте, если есть бонус к области действия.")
    ui.clap_min = L(gear_clap:Slider("Heroes needed", 1, 5, 1, "%d"), "Minimum heroes", "Минимум героев",
        "Cast Thunder Clap only when at least this many enemy heroes are in radius. Never waits for more heroes than are nearby.",
        "Нажимать Thunder Clap, только когда в радиусе не меньше стольких вражеских героев. Не ждёт больше героев, чем есть рядом.")
    ui.clap_step = L(gear_clap:Switch("Step to hit more heroes", true), "Step to hit more enemies", "Подшаг к группе врагов",
        "Before clapping, step to the centre of the enemy group if that hits more heroes (waits up to 0.7 s).",
        "Перед Clap подшагнуть к центру группы врагов, если оттуда заденет больше героев (ждёт не дольше 0,7 с).")

    ui.target_mode = icon(combo(g_hero, "Target", OPTS.target, 0, "Target", "Цель",
        "Enemy hero nearest to the cursor or to Brewmaster (to a brewling during Primal Split).",
        "Ближайший вражеский герой к курсору или к самому Brewmaster (во время Primal Split — к брюлингу)."), FA.crosshairs)
    local gear_target = gear(ui.target_mode, "Target search", "Поиск цели")
    ui.cursor_radius = L(gear_target:Slider("Cursor search radius", 100, 1500, 600, "%d"), "Cursor search radius", "Радиус поиска у курсора")
    ui.hero_radius = L(gear_target:Slider("Hero search radius", 300, 3000, 1500, "%d"), "Hero search radius", "Радиус поиска у героя")
    -- Версия 1.9: порядок комбо. Шаги можно перетаскивать (DragAllowed): чем выше шаг, тем раньше он применяется;
    -- галочка — участвует ли шаг в комбо. Порядок читается через List(). Встроенные скрипты чита хранят порядок таких
    -- списков в gui.json отдельным ключом «…_internal_order» (например, Abilities у Shadow Shaman).
    -- Идентификаторы шагов английские — это ключи сохранённых настроек; русские названия — в names и tips.
    local STEPS = {
        order = { "Blink", "Disables and buffs", "Cinder Brew", "Thunder Clap", "Other items", "Primal Split" },   -- по умолчанию
        ---@type table<string, boolean>
        known = {},
        names = {
            en = { ["Blink"] = "Blink", ["Disables and buffs"] = "disables and buffs", ["Cinder Brew"] = "Cinder Brew",
                ["Thunder Clap"] = "Thunder Clap", ["Other items"] = "other items", ["Liquid Courage"] = "Liquid Courage", ["Primal Split"] = "Primal Split" },
            ru = { ["Blink"] = "Blink", ["Disables and buffs"] = "дизейблы и баффы", ["Cinder Brew"] = "Cinder Brew",
                ["Thunder Clap"] = "Thunder Clap", ["Other items"] = "остальные предметы", ["Liquid Courage"] = "Liquid Courage", ["Primal Split"] = "Primal Split" },
        },
        tips = {
            en = { ["Blink"] = "Blink to the target", ["Disables and buffs"] = "Items: protection, disables, damage amplification (BKB, Abyssal Blade, Scythe of Vyse, Orchid, Veil of Discord and others)",
                ["Cinder Brew"] = "Cinder Brew", ["Thunder Clap"] = "Thunder Clap",
                ["Other items"] = "The rest of the items (Shiva's Guard, Dagon, Urn of Shadows, Diffusal Blade, Manta Style and others)",
                ["Liquid Courage"] = "Liquid Courage on self with Aghanim's Shard. Ally casts are configured separately.",
                ["Primal Split"] = "Primal Split - its conditions are under the gear below" },
            ru = { ["Blink"] = "Blink к цели", ["Disables and buffs"] = "Предметы: защита, дизейблы, усиление урона (BKB, Abyssal Blade, Scythe of Vyse, Orchid, Veil of Discord и другие)",
                ["Cinder Brew"] = "Cinder Brew", ["Thunder Clap"] = "Thunder Clap",
                ["Other items"] = "Остальные предметы (Shiva's Guard, Dagon, Urn of Shadows, Diffusal Blade, Manta Style и другие)",
                ["Liquid Courage"] = "Liquid Courage на себя с Aghanim’s Shard. Применение на союзников настраивается отдельно.",
                ["Primal Split"] = "Primal Split — условия под шестерёнкой ниже" },
        },
    }
    local entries = {
        { "Blink", item_icon("item_blink"), true },
        { "Disables and buffs", item_icon("item_abyssal_blade"), true },
        { "Cinder Brew", spell_icon(AB.cinder), true },
        { "Thunder Clap", spell_icon(AB.clap), true },
        { "Other items", item_icon("item_dagon"), true },
        { "Primal Split", spell_icon(AB.split), false },
    }
    if not ctx.profile.legacy then
        STEPS.order[#STEPS.order + 1] = "Liquid Courage"
        entries[#entries + 1] = { "Liquid Courage", spell_icon(AB.courage), false }
    end
    for _, id in ipairs(STEPS.order) do STEPS.known[id] = true end
    ui.combo_order = L(icon_list(g_hero, "Combo order", entries), "Combo order", "Порядок комбо",
        "Steps of the combo. Drag to reorder: the higher a step, the earlier it is used; unchecked steps are skipped. Each moment the first step that has something to do is performed, attacking comes last. The ability switches are also shown above the abilities on the game HUD.",
        "Шаги комбо. Перетаскивайте, чтобы поменять порядок: чем выше шаг, тем раньше он применяется; шаг без галочки пропускается. В каждый момент выполняется первый шаг, которому есть что делать, атака — последней. Переключатели способностей видны и над способностями на панели игры.",
        nil, STEPS.tips)
    do
        ---@type any
        local order_list = ui.combo_order          -- у запасного MultiCombo перетаскивания нет: порядок останется по умолчанию
        pcall(function() order_list:DragAllowed(true) end)

        if not ctx.profile.legacy then
            -- Старый профиль может вернуть только шесть сохранённых элементов.
            -- Дописываем новый, сохраняя порядок и отметки остальных.
            pcall(function()
                local ids = order_list:List()
                if #ids ~= #entries - 1 then return end
                for _, id in ipairs(ids) do if id == "Liquid Courage" then return end end
                order_list:Update(ctx.profile.ordered(order_list, entries), true, true)
            end)
            local label = row(g_hero, "Liquid Courage", "Liquid Courage", spell_icon(AB.courage))
            local g = gear(label, "Liquid Courage settings", "Условия применения", FA.gear, g_hero)
            ui.lc_self_hp = L(g:Slider("Liquid Courage: self HP, %", 1, 100, 75, "%d"), "Self HP at most, %", "Моё HP не выше, %",
                "Enable Liquid Courage in Combo order. At 100% you can cast at full health.",
                "Включи Liquid Courage в порядке комбо. При 100% можно применять и с полным здоровьем.")
            ui.lc_range = L(g:Slider("Liquid Courage: enemy distance", 100, 1500, 600, "%d"), "Enemy within", "Дальность до врага",
                "For the self cast only. Wait until the combo target is close.",
                "Только для каста на себя. Брю ждёт, пока цель комбо окажется в пределах этой дистанции.")
            ui.lc_mana = L(g:Switch("Liquid Courage: reserve mana", true), "Keep mana for Split", "Мана на ульт",
                "For both targets, keep enough mana for a learned Primal Split that is off cooldown.",
                "При касте на себя или союзника оставить ману на изученный Primal Split, если он не на перезарядке.")
            ui.lc_skip = L(g:Switch("Liquid Courage: skip before Split", true), "Skip before Split", "Пропускать перед ультом",
                "Skip both casts when Primal Split is ready and its combo conditions are met.",
                "Не тратить заряд на себя или союзника, если Primal Split готов и выполнены его условия в комбо.")
            ui.lc_allies = L(g:Switch("Liquid Courage: auto allies", false), "Auto cast on allies", "Авто на союзников",
                "Independent of the combo key and self toggle. Pick the lowest HP percentage in cast range. Never walk to cast.",
                "Без клавиши и независимо от каста на себя. Выбирает союзника с наименьшим процентом HP в радиусе каста. Не подбегает.")
            ui.lc_ally_hp = L(g:Slider("Liquid Courage: ally HP, %", 1, 100, 35, "%d"), "Ally HP at most, %", "HP союзника не выше, %")
        end

        local split_row = row(g_hero, "Primal Split in combo", "Primal Split в комбо", spell_icon(AB.split))
        local gear_split = gear(split_row, "Primal Split conditions", "Условия применения", FA.gear, g_hero)
        ui.split_wait = L(gear_split:Switch("Split: wait for abilities above it", true), "Wait for earlier spells", "Ждать предыдущие умения",
            "Primal Split is not cast while Cinder Brew or Thunder Clap placed above it in the combo order is still ready to be used.",
            "Primal Split не нажимается, пока готовы к применению Cinder Brew или Thunder Clap, стоящие выше него в порядке комбо.")
        ui.split_dist = L(gear_split:Slider("Split: distance to target, up to", 150, 1200, 500, "%d"), "Max target distance", "Дистанция до цели")
        ui.split_enemies = L(gear_split:Slider("Split: enemy heroes nearby, at least", 1, 5, 1, "%d"), "Minimum nearby enemies", "Минимум врагов рядом",
            "Living enemy heroes within 900 of Brewmaster, the target included.",
            "Живые вражеские герои в радиусе 900 от Brewmaster, считая цель.")
        ui.split_target_hp = L(gear_split:Slider("Split: target HP at or below, %", 1, 100, 100, "%d"), "Target HP at most, %", "Макс. HP цели, %",
            "100 - with any health.",
            "100 — при любом здоровье.")
        ui.split_my_hp = L(gear_split:Slider("Split: my HP at or below, %", 1, 100, 100, "%d"), "Own HP at most, %", "Макс. HP героя, %",
            "100 - with any health. The emergency Primal Split (Auto Usage) is a separate rule and works without the combo key.",
            "100 — при любом здоровье. Аварийный Primal Split («Авто-использование») — отдельное правило, он работает и без клавиши комбо.")

        -- Версия 1.10: Hit & Run. Пункты — по образцу встроенного скрипта чита (gui.json: Brewmaster/Extra Settings/
        -- Hit & Run: Move Style, Keep Distance, Minimal Distance to Move, Cant Attack); поведение написано заново.
        ui.hr_enabled = icon(L(g_hero:Switch("Hit & Run", true), "Hit & Run", "Hit & Run",
            "In the combo: between a hit and the next attack the hero takes a step (to the enemy or to the cursor) instead of standing through the rest of the attack animation.",
            "В комбо: между ударом и следующей атакой герой делает шаг (к врагу или к курсору), а не достаивает анимацию удара."),
            item_icon("item_phase_boots"))
        local gear_hr = gear(ui.hr_enabled, "Hit & Run settings", "Перемещение", FA.gear, g_hero)
        ui.hr_style = combo(gear_hr, "Hit & Run: step", OPTS.hr_style, 0, "Step toward", "Куда идти",
            "To enemy: the hero closes in on the target. To cursor: the hero walks to the cursor and turns back in time for the next attack.",
            "К врагу: герой подходит к цели вплотную. К курсору: герой идёт к курсору и возвращается к моменту следующей атаки.")
        ui.hr_keep = L(gear_hr:Slider("Hit & Run: keep inside attack range by", 0, 150, 50, "%d"), "Attack range buffer", "Запас дальности атаки",
            "Step 'To enemy': the hero closes in until the target is this deep inside his attack range, so a target that starts moving is not lost at once.",
            "Шаг «К врагу»: герой подходит, пока цель не окажется на столько глубже края его дальности атаки, — чтобы не потерять её, как только она сдвинется.")
        ui.hr_min_move = L(gear_hr:Slider("Hit & Run: minimal step", 0, 200, 25, "%d"), "Minimum step", "Минимальный шаг",
            "Shorter steps are not made: the hero just keeps attacking.",
            "Шаги короче не делаются: герой просто продолжает бить.")
        ui.hr_delay = L(gear_hr:Slider("Hit & Run: delay after the hit, ms", 0, 300, 60, "%d"), "Delay after attack, ms", "Пауза после удара, мс",
            "Reserve between the calculated moment of the hit and the step. Increase it if the hero starts a swing and cancels it without hitting.",
            "Запас между расчётным моментом удара и шагом. Увеличьте, если герой замахивается и срывает удар, не нанеся его.")
        ui.hr_cant = combo(gear_hr, "Hit & Run: if the hero can't attack", OPTS.hr_cant, 0, "Can't attack", "Без атаки",
            "The hero is disarmed or the target cannot be attacked (ethereal form).",
            "Герой обезоружен или цель нельзя атаковать (эфирная форма).")
    end
    ctx.STANCE_BY_OPTION = STANCE_BY_OPTION
    ctx.ui = ui
    ctx.gear_general = gear_general
    ctx.resolve_language = resolve_language
    ctx.combo = combo
    ctx.STEPS = STEPS
end
