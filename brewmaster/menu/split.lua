return function(ctx)
    local AB, NO_KEY, OPTS, L = ctx.AB, ctx.NO_KEY, ctx.OPTS, ctx.L
    local spell_icon, item_icon, FA, icon = ctx.spell_icon, ctx.item_icon, ctx.FA, ctx.icon
    local icon_list, menu_parts, gear, row = ctx.icon_list, ctx.menu_parts, ctx.gear, ctx.row
    local G, ui, combo = ctx.G, ctx.ui, ctx.combo

    -- При первом запуске после 1.25–1.27 читаем настройки переехавших групп
    -- теми же конструкторами, что и раньше. В старых группах не создаём биндов.
    if ctx.profile.previous_groups and next(ctx.profile.previous_groups) then
        local groups = setmetatable({}, {__index = G})
        for id, previous in pairs(ctx.profile.previous_groups) do
            local dest = G[id]
            local proxy = {}
            for _, method in ipairs({"Switch", "Slider", "Combo"}) do
                proxy[method] = function(_, ...)
                    local old = previous[method](previous, ...)
                    local current = dest[method](dest, ...)
                    ctx.profile.copy(old, current)
                    return current
                end
            end
            groups[id] = proxy
        end
        G = groups
    end

    -- ===== вкладка «Primal Split», общее управление и ручные клавиши =====
    menu_parts.current = "split"
    ui.sp_enabled = icon(L(G.split:Switch("Control brewlings", true), "Control brewlings", "Управлять брюлингами"), FA.users)
    local legacy = ctx.profile.legacy
    local gear_control = not legacy and G.split or gear(ui.sp_enabled, "Control settings", "Настройки управления")
    ui.sp_auto = L(gear_control:Switch("Act without combo key", false), "Fight without combo key", "Атака без клавиши комбо",
        "Brewlings attack the target and use abilities on it by themselves, without holding the combo key.",
        "Брюлинги атакуют цель и применяют по ней способности сами, без зажатой клавиши комбо.")
    ui.sp_react = L(gear_control:Switch("Auto reactions (interrupt, dispel)", true), "Auto interrupts and dispels", "Автосбив и развеивание",
        "Interrupt casts with the boulder and dispel buffs automatically, with no key and no chosen target.",
        "Сбивать касты камнем и снимать баффы диспелом автоматически, без клавиши и без выбранной цели.")
    -- Версия 1.16: долгие замахи сбиваются так же, как канальные способности
    ui.sp_interrupt_casts = L(gear_control:Switch("Interrupt long casts", true), "Interrupt long casts", "Сбивать долгие касты",
        "Abilities with a cast time of 0.8 s or more (Requiem of Souls, Assassinate, Epicenter and others) are interrupted like channelled ones: with the boulder, or with Cyclone if the boulder is unavailable.",
        "Способности с замахом от 0.8 с (Requiem of Souls, Assassinate, Epicenter и другие) сбиваются так же, как канальные: камнем, а если он недоступен — Cyclone.")
    -- Версия 1.18: приказы разным брюлингам уходят в одном тике, а не по одному с общей паузой
    ui.sp_parallel = L(gear_control:Switch("Brewlings act at the same time", true), "Act simultaneously", "Действовать одновременно",
        "Each brewling gets its order in the same tick: the boulder, Fire Pull and Cyclone start together. Off - one order per 'Order delay' for all brewlings, as before 1.18.",
        "Каждый брюлинг получает свой приказ в одном тике: камень, Fire Pull и Cyclone уходят вместе. Выкл — один приказ за «Паузу приказов» на всех брюлингов, как до 1.18.")
    -- версия 1.7: общий переключатель на каждую способность брюлингов (он же — метка на панели способностей)
    ui.sp_abilities = L(icon_list(G.split, "Used abilities", {
        { "Hurl Boulder", spell_icon(AB.boulder), true },
        { "Dispel Magic", spell_icon(AB.dispel), true },
        { "Cyclone", spell_icon(AB.cyclone), true },
        { "Wind Walk", spell_icon(AB.wind_walk), true },
        { "Fire Pull", spell_icon(AB.pull), true },       -- версия 1.17
    }), "Auto casts", "Автокасты",
        "Abilities the brewlings use by themselves: in the combo, in auto reactions and when retreating. Unchecked ones are cast only by their own keys. Set the conditions in the brewling settings.",
        "Способности, которые брюлинги применяют сами: в комбо, в авто-реакциях и при отходе. Неотмеченные применяются только своими клавишами. Выбери Earth, Storm или Fire в настройках панд, чтобы задать условия применения.")

    -- Группы с прежними именами создаются только для импорта старых значений.
    local boulder, reserve = G.boulder, G.reserve
    if legacy then
        local earth = row(G.split, "Earth", "Earth", spell_icon(AB.boulder))
        boulder = gear(earth, "Earth: Hurl Boulder", "Earth: Hurl Boulder", FA.gear, G.split)
        reserve = boulder
    end
    ui.sp_boulder_channel = icon(L(boulder:Switch("Earth: interrupt channeling", true), "Interrupt channeling", "Прерывать ченнелинг",
        "Interrupt a channelled spell with the boulder. Teleports have their own switch.",
        "Сбивать камнем заклинания, которые враг уже поддерживает. Для ТП есть отдельный переключатель."), spell_icon(AB.boulder))
    ui.sp_boulder_tp = L(boulder:Switch("Earth: interrupt TP", true), "Interrupt TP", "Сбивать ТП")
    ui.sp_boulder_stun = L(boulder:Switch("Earth: stun combo target", true), "Stun combo target", "Оглушать цель комбо")
    -- версия 1.18: по умолчанию выключено — пока камень берёгся, цель комбо оставалась без стана
    ui.sp_boulder_reserve = L(reserve:Switch("Earth: keep boulder for TP", false), "Hold the boulder", "Беречь камень",
        "Do not spend the boulder on stunning the target while an enemy nearby has a ready TP scroll and low health - but only when Storm has no Cyclone ready to interrupt that teleport instead. Otherwise the boulder is thrown on cooldown.",
        "Не тратить камень на стан цели, пока рядом есть враг с готовым свитком TP и малым здоровьем, — но только когда у Storm не готов Cyclone, чтобы сбить этот телепорт вместо камня. Иначе камень летит по кулдауну.")
    ui.sp_reserve_hp = L(reserve:Slider("Keep boulder: enemy HP below, %", 10, 100, 50, "%d"), "Enemy HP below, %", "HP врага ниже, %",
        "An enemy with a ready TP counts as likely to flee when its health is below this value. 100 — any enemy with a ready TP.",
        "Враг с готовым TP считается готовым сбежать, когда его здоровье ниже этого значения. 100 — любой враг с готовым TP.")
    -- Версия 1.18
    ui.sp_boulder_walk = L(boulder:Slider("Earth: walk to throw the boulder, up to", 0, 800, 400, "%d"), "Max approach distance", "Дальность подхода",
        "Hurl Boulder has a range of 800. When the combo target is farther, the throw is ordered anyway while the target is within this extra distance: Earth walks into range and throws at once. 0 - throw only from where he stands.",
        "Дальность Hurl Boulder — 800. Если цель комбо дальше, бросок приказывается всё равно, пока цель не дальше этого запаса: Earth сам доходит до дальности и сразу бросает. 0 — бросать только с места.")

    local cyclone, dispel, wind = G.cyclone, G.dispel, G.wind
    if legacy then
        local storm = row(G.split, "Storm", "Storm", spell_icon(AB.cyclone))
        cyclone = gear(storm, "Storm: abilities", "Storm: способности", FA.gear, G.split)
        dispel, wind = cyclone, cyclone
    end
    ui.sp_cyclone_interrupt = icon(L(cyclone:Switch("Storm: Cyclone interrupts casts", true), "Interrupt casts", "Сбивать касты",
        "If the boulder is unavailable, Storm interrupts a channel, a long cast or TP with Cyclone.",
        "Если камень недоступен, Storm сбивает канальную способность, долгий замах или TP через Cyclone."), spell_icon(AB.cyclone))
    ui.sp_cyclone = combo(cyclone, "Storm: Cyclone", OPTS.cyclone, 1, "Target", "Цель",
        "Cyclone makes its target invulnerable, so by default it is thrown at another enemy nearby.",
        "Cyclone делает цель неуязвимой, поэтому по умолчанию кидается в другого врага рядом.")
    ui.sp_cyclone_focus = combo(cyclone, "Storm: Cyclone on the attacked hero", OPTS.cyclone_focus, 2, "On focus", "По цели атаки",
        "Cyclone makes its target invulnerable. May Storm lift the hero that Brewmaster or the brewlings are attacking in order to cancel his cast.",
        "Cyclone делает цель неуязвимой. Можно ли поднимать героя, которого бьют Brewmaster или брюлинги, чтобы сбить ему каст.")
    -- Версия 1.19: спасение союзника из Chronosphere
    ui.sp_cyclone_chrono = L(cyclone:Switch("Storm: Cyclone on Faceless Void in Chronosphere", true), "Lift Void in Chronosphere", "Войд в куполе",
        "When an enemy Faceless Void catches an allied hero or one of the brewlings in Chronosphere, Storm lifts Void with Cyclone so that he cannot attack inside it. Works without the combo key while Cyclone is checked in 'Auto casts'. Storm walks into range (see Max approach distance) only around the sphere, never through it.",
        "Когда вражеский Faceless Void накрыл Chronosphere союзного героя или нашего брюлинга, Storm поднимает Void в Cyclone — бить в куполе тот не сможет. Работает без клавиши комбо, пока Cyclone отмечен в «Автокастах». На дальность Storm подходит (см. «Дальность подхода») только в обход купола, не через него.")
    ui.sp_dispel_summons = icon(L(dispel:Switch("Storm: Dispel Magic on summons", true), "Hit summons", "Бить призванных",
        "Dispel Magic on enemy summoned units - 1000 damage to them by game data: treants, wolves, eidolons, spiderlings, golem, familiars and others.",
        "Dispel Magic по вражеским призванным существам — по данным игры 1000 урона по ним: тренты, волки, эйдолоны, паучки, голем, фамильяры и другие."), spell_icon(AB.dispel))
    ui.sp_summons_min = L(dispel:Slider("Storm: summons in the area, at least", 1, 6, 1, "%d"), "Minimum summons", "Минимум существ")
    -- Версия 1.16
    ui.sp_cyclone_walk = L(cyclone:Slider("Storm: walk to cast Cyclone, up to", 0, 800, 400, "%d"), "Max approach distance", "Дальность подхода",
        "Cyclone has a range of 600. Storm walks this much closer when the hero to lift (another enemy next to the combo target, or an enemy whose cast must be interrupted) is out of range. 0 - cast only from where he stands.",
        "Дальность Cyclone — 600. Storm подходит на столько ближе, если герой, которого нужно поднять (другой враг рядом с целью комбо или враг, которому сбивают каст), вне дальности. 0 — кидать только с места.")
    ui.sp_dispel_keep = L(dispel:Switch("Storm: do not dispel own Cyclone", true), "Keep own Cyclone", "Беречь свой Cyclone",
        "Dispel Magic drops a hero lifted by Cyclone. Storm does not cast it while a lifted enemy would be inside its area.",
        "Dispel Magic опускает героя, поднятого Cyclone. Storm не кидает его, пока в область попадает поднятый враг.")
    ui.sp_dispel_ghost = L(dispel:Switch("Storm: dispel Ghost form", true), "Remove Ghost form", "Снимать Ghost",
        "Dispel Magic on an enemy that is immune to attacks (Ghost Scepter and similar).",
        "Dispel Magic по врагу, неуязвимому к атакам (Ghost Scepter и подобное).")
    ui.sp_dispel_buffs = L(dispel:Switch("Storm: dispel buffs", true), "Remove enemy buffs", "Снимать баффы врагов",
        "Remove temporary buffs, including the physical barrier from Ash Legion Shield.",
        "Снимать временные баффы, в том числе физический щит от Ash Legion Shield.")
    ui.sp_dispel_ally = combo(dispel, "Storm: dispel allies", OPTS.dispel_ally, 1, "Allies", "Союзники",
        "Dispel Magic on an allied hero with an enemy debuff that a basic dispel removes.",
        "Dispel Magic по союзному герою с вражеским дебаффом, который снимает обычное развеивание.")
    -- Версия 1.14: был переключатель «Storm: Wind Walk» (только догнать цель); теперь список с ударом из невидимости
    ui.sp_wind_walk = icon(combo(wind, "Storm: Wind Walk in combo", OPTS.wind_walk, 2, "In combo", "В комбо",
        "Strike from invisibility: Storm casts Wind Walk whenever it is ready, waits 0.6 s for the invisibility to set in and then attacks the combo target - that attack deals bonus damage. To reach a far target: only when the target is beyond attack range.",
        "Удар из невидимости: Storm применяет Wind Walk, как только тот готов, ждёт 0.6 с, пока наступит невидимость, и атакует цель комбо — этот удар идёт с прибавкой урона. Догнать далёкую цель: только когда цель дальше дальности атаки."), spell_icon(AB.wind_walk))

    -- Версия 1.12: Linken's Sphere и способности брюлингов
    ui.sp_linkens = icon(combo(G.split, "Brewlings: Linken's Sphere", OPTS.sp_linkens, 2, "Linken’s", "Линка",
        "An enemy protected by Linken's Sphere. By default Storm throws Cyclone into it - the sphere absorbs it - and Earth throws the boulder so that it lands right after. Cyclone is spent on the sphere only when the boulder is ready to follow.",
        "Враг под Linken's Sphere. По умолчанию Storm кидает в него Cyclone — сфера его поглощает, — а Earth бросает камень так, чтобы тот прилетел сразу после. Cyclone тратится на сферу, только если следом готов камень."), item_icon("item_sphere"))
    ui.sp_pull = combo(G.pull or G.split, "Fire: Pull target", OPTS.pull, 5, "Direction", "Куда тянуть",
        "Where Fire pulls the combo target. Smart: under an allied tower nearby, else to an allied hero nearby, else away from the other enemies, else towards the nearest allied tower. Off: the combo target is not pulled; saving allies and breaking Dream Coil still work. Fire Pull as a whole is switched in 'Auto casts'.",
        "Куда Fire тянет цель комбо. «Умно»: под свою башню рядом, иначе к союзному герою рядом, иначе прочь от остальных врагов, иначе в сторону ближайшей своей башни. «Выкл»: цель комбо не тянуть; сейв союзника и Dream Coil при этом работают. Целиком Fire Pull выключается в «Автокастах».")
    -- Версия 1.13: настройки Fire Pull
    local pull = G.pull or gear(ui.sp_pull, "Fire: Pull settings", "Fire: настройки Pull", FA.gear, G.split)
    local save, vector = G.save or pull, G.vector or pull
    -- Версия 1.18: на что рывок уходит первым и с какого расстояния Fire за ним бежит
    ui.sp_pull_first = combo(pull, "Fire Pull: what first", OPTS.pull_first, 0, "Priority", "Приоритет",
        "Combo target: while the combo target can be pulled and is within 900 of Fire, the pull goes to it, and allies are saved only when it cannot be pulled. Ally save: an ally in danger is pulled first, as before 1.18.",
        "Цель комбо: пока цель комбо можно тянуть и она не дальше 900 от Fire, рывок идёт в неё, а союзников Fire спасает, только когда тянуть цель нельзя. Спасение союзника: сначала рывок на союзника в беде, как до 1.18.")
    ui.sp_pull_walk = L(pull:Slider("Fire: run to pull, up to", 0, 1200, 600, "%d"), "Max approach distance", "Дальность подхода",
        "Fire Pull has a range of 150. The pull is ordered while the combo target is within this distance: Fire runs up and pulls at once, with no attack order in between. 0 - only when already next to the target.",
        "Дальность Fire Pull — 150. Рывок приказывается, пока цель комбо не дальше этого расстояния: Fire сам добегает и тянет сразу, без приказа атаки между делом. 0 — только когда уже рядом с целью.")
    ui.sp_pull_coil = icon(L(pull:Switch("Fire: break Dream Coil", true), "Break Dream Coil", "Рвать Dream Coil",
        "An enemy leashed by the Dream Coil of an allied Puck is pulled outward from the coil centre when that takes him past the break radius: the leash snaps (stun and damage). Works without the combo key while Fire Pull is checked in 'Auto casts'.",
        "Врага на привязи Dream Coil союзного Puck Fire тянет от центра катушки наружу, если так тот окажется за радиусом обрыва: привязь рвётся (стан и урон). Работает и без клавиши комбо, пока Fire Pull отмечен в «Автокастах»."), spell_icon("puck_dream_coil"))
    -- Версия 1.15: сейв союзника
    ui.sp_save = icon(L(save:Switch("Fire: save allies", true), "Enabled", "Включено",
        "Fire Pull works on allies too. Fire drags an allied hero away from the enemies when he is low on health with an enemy hero nearby, or stunned, hexed or rooted next to an enemy. Also pulls an ally out of a delayed enemy strike. Not used on an ally who is invulnerable or leashed by an enemy Dream Coil. Works without the combo key, even when the pull direction is Off; not used when Fire Pull is unchecked in 'Auto casts'.",
        "Fire Pull действует и на своих. Fire оттаскивает союзного героя от врагов, когда у того мало здоровья и рядом вражеский герой либо он оглушён, в хексе или в корнях рядом с врагом. Вытаскивает и из-под отложенного удара врага. Не трогает союзника, который неуязвим или привязан вражеским Dream Coil. Работает без клавиши комбо, даже если направление рывка «Выкл»; не работает, если Fire Pull снят в «Автокастах»."), spell_icon(AB.pull))
    ui.sp_save_hp = L(save:Slider("Fire save: ally HP at or below, %", 0, 90, 35, "%d"), "Ally HP at most, %", "Макс. HP союзника, %",
        "An enemy hero must also be near the ally. 0 - do not save by health.",
        "Рядом с союзником при этом должен быть вражеский герой. 0 — по здоровью не спасать.")
    -- Версия 1.16: кого ещё и когда спасать
    ui.sp_save_channel = L(save:Switch("Fire save: also a channelling ally", true), "Include channeling allies", "Во время каста или ТП",
        "Also pull an ally who is channelling an ability or a Town Portal Scroll: the pull does not cancel the cast.",
        "Тянуть и союзника, который читает канальное заклинание или свиток телепорта: рывок каст не сбивает.")
    ui.sp_save_zones = L(save:Switch("Fire save: delayed enemy strikes", true), "Dodge delayed strikes", "Из-под отложенных ударов",
        "Pull an ally out of the area of a delayed enemy strike before it lands: Sun Strike, Torrent, Blood Rite, Nether Blast. Health does not matter here.",
        "Вытаскивать союзника из области отложенного удара врага, пока тот не сработал: Sun Strike, Torrent, Blood Rite, Nether Blast. Здоровье тут не важно.")
    ui.sp_save_radius = L(save:Slider("Fire save: enemy hero within", 200, 1200, 600, "%d"), "Enemy search radius", "Радиус поиска врагов",
        "An enemy hero must be this close to the ally.",
        "Вражеский герой должен быть не дальше этого расстояния от союзника.")
    ui.sp_save_disabled = L(save:Switch("Fire save: disabled ally", true), "Rescue disabled allies", "Спасать из контроля",
        "Also save an ally who is stunned, hexed or rooted next to an enemy hero, when his health is at or below the threshold set below.",
        "Спасать и союзника, который оглушён, в хексе или в корнях рядом с вражеским героем, если здоровья у него не больше порога ниже.")
    ui.sp_save_disabled_hp = L(save:Slider("Fire save: disabled ally HP at or below, %", 10, 100, 75, "%d"), "HP under control, %", "HP под контролем, %")
    ui.sp_save_walk = L(save:Slider("Fire save: walk to the ally, up to", 0, 800, 350, "%d"), "Max approach distance", "Дальность подхода",
        "Fire Pull has a range of 150. Fire walks to an ally that needs saving if he is no farther than this. 0 - only when already next to him.",
        "Дальность Fire Pull — 150. К союзнику, которого нужно спасать, Fire подходит сам, если тот не дальше этого расстояния. 0 — только когда уже рядом.")
    ui.sp_pull_auto = icon(L(vector:Switch("Fire: pick the order format automatically", true), "Auto-correct format", "Автокоррекция приказа",
        "After each pull the script compares where the target actually went with the commanded direction and writes it to the log. If another format is selected below and the two differ by more than 30 degrees, it switches back to the format verified in the game.",
        "После каждого рывка скрипт сравнивает, куда цель сдвинулась на деле, с заданным направлением и пишет это в журнал. Если ниже выбран другой формат и они расходятся больше чем на 30°, возвращает формат, проверенный в игре."), FA.wrench)
    ui.sp_pull_format = combo(vector, "Fire: order format (experimental)", OPTS.pull_format, 1, "Format", "Формат",
        "How the vector-targeted order is sent. The API documentation does not describe it. 'Vector with the target, then cast' is verified in the game (2026-12-08): the game sends a manual cast the same way. The other variants are kept in case a patch changes it.",
        "Как отдаётся приказ с векторным наведением. Документация API его не описывает. «Вектор с целью, затем каст» проверен в игре (2026-12-08): так же игра шлёт ручной каст. Остальные варианты оставлены на случай, если патч это изменит.")

    -- ===== группа «Micro» =====
    ui.mc_focus = icon(combo(G.micro, "Brewlings target", OPTS.focus, 1, "Target", "Цель",
        "Weakest enemy: during Primal Split brewlings focus the enemy hero with the least health nearby instead of the combo target.",
        "Самый слабый враг: во время Primal Split брюлинги бьют вражеского героя с наименьшим здоровьем рядом, а не цель комбо."), FA.crosshairs)
    ui.mc_tower = icon(combo(G.micro, "Enemy tower", OPTS.tower, 1, "Tower", "Башня",
        "When an enemy tower shoots Storm, Fire or Void. Shift aggro: the brewling gives an attack order on an allied lane creep (or on Earth) so that the tower picks a new target, then goes back to its target. Used only while Earth or allied lane creeps are inside the tower range. Earth never leaves and takes the hits.",
        "Когда вражеская башня стреляет по Storm, Fire или Void. Переагр: брюлинг отдаёт приказ атаки по союзному линейному крипу (или по Earth), чтобы башня выбрала новую цель, и возвращается к своей цели. Работает, только пока в радиусе башни есть Earth или союзные линейные крипы. Earth не уходит и принимает выстрелы."), FA.shield)
    ui.mc_storm_kite = icon(L((G.distance or G.micro):Switch("Storm: keep distance", true), "Keep distance", "Держать дистанцию",
        "Storm is ranged: it steps back when an enemy hero comes closer than the distance below.",
        "Storm — дальнего боя: отходит, когда вражеский герой подходит ближе дистанции ниже."), spell_icon(AB.cyclone))
    local gear_kite = G.distance or gear(ui.mc_storm_kite, "Storm distance", "Дистанция Storm")
    ui.mc_storm_dist = L(gear_kite:Slider("Storm: distance", 200, 600, 350, "%d"), "Distance", "Дистанция")
    if not legacy then
        ui.mc_retreat_enabled = icon(L(G.micro:Switch("Retreat on low HP", false), "Retreat on low HP", "Отход при низком HP",
            "Off by default. Wounded brewlings keep fighting. Does not affect the escape key.",
            "По умолчанию раненые панды продолжают драться. Клавиша побега работает независимо."), FA.exit)
    end
    ui.mc_retreat_hp = icon(L(G.micro:Slider("Retreat below HP, %", 0, 60, 20, "%d"), "Health threshold, %", "Порог здоровья, %",
        "A brewling below this health stops attacking and moves away from enemy heroes. 0 — off.",
        "Брюлинг со здоровьем ниже этого значения перестаёт атаковать и отходит от вражеских героев. 0 — выключено."), FA.exit)
    ui.mc_retreat_ww = L((G.wind or G.micro):Switch("Storm: Wind Walk when retreating", true), "On retreat", "При отступлении")

    -- ===== группа «Abilities Binds» =====
    menu_parts.current = nil
    ui.key_boulder = icon(L(G.keys:Bind("Hurl Boulder", NO_KEY), "Hurl Boulder", "Hurl Boulder",
        "Earth throws the boulder at the enemy hero nearest to the cursor.",
        "Earth бросает камень во вражеского героя, ближайшего к курсору."), spell_icon(AB.boulder))
    ui.key_dispel = icon(L(G.keys:Bind("Dispel Magic", NO_KEY), "Dispel Magic", "Dispel Magic",
        "Storm casts Dispel Magic at the cursor.",
        "Storm применяет Dispel Magic в точку под курсором."), spell_icon(AB.dispel))
    ui.key_cyclone = icon(L(G.keys:Bind("Cyclone", NO_KEY), "Cyclone", "Cyclone",
        "Storm casts Cyclone on the enemy hero nearest to the cursor.",
        "Storm применяет Cyclone на вражеского героя, ближайшего к курсору."), spell_icon(AB.cyclone))
    ui.key_wind_walk = icon(L(G.keys:Bind("Wind Walk", NO_KEY), "Wind Walk", "Wind Walk"), spell_icon(AB.wind_walk))
    -- версия 1.17
    ui.key_pull = icon(L(G.keys:Bind("Fire Pull", NO_KEY), "Fire Pull", "Fire Pull",
        "Fire pulls the hero nearest to the cursor, an enemy or an ally. An enemy goes in the direction chosen in the Fire settings (Off counts as Smart); an ally goes under an allied tower nearby, else away from the enemies.",
        "Fire тянет героя, ближайшего к курсору, — врага или союзника. Врага — в сторону из списка «Куда тянуть» в настройках Fire («Выкл» считается как «Умно»), союзника — под свою башню рядом, иначе прочь от врагов."), spell_icon(AB.pull))

    -- ===== группа «Escape Module» =====
    menu_parts.current = "escape"
    ui.esc_enabled = icon(L(G.escape:Switch("Enable escape module", true), "Enabled", "Включено",
        "Toggle escape during Primal Split. Escape ends automatically when Brewmaster returns.",
        "Клавиша побега работает во время Primal Split. При возвращении героя побег выключается."), FA.exit)
    ui.esc_key = icon(L(G.escape:Bind("Toggle key", NO_KEY), "Toggle key", "Клавиша побега"), FA.keyboard)
    if not legacy then
        ui.esc_priority = L(G.escape:Switch("Retreat only on return brewling", true), "Only the lead brewling", "Только главная панда",
            "Only the brewling where Brewmaster will return retreats. Earth first, then Storm, then Fire. Turn off to choose manually.",
            "Уходит только панда, на месте которой вернётся Брю. Сначала Earth, после её гибели Storm, затем Fire. Выключи для ручного выбора.")
    end
    ui.esc_units = L(icon_list(G.escape, "Retreating brewlings", {
        { "Earth", spell_icon(AB.boulder), true },
        { "Storm", spell_icon(AB.cyclone), true },
        { "Fire", spell_icon(AB.pull), true },
    }), "Who retreats", "Кто отступает",
        "Unchecked brewlings keep fighting and cover the retreat.",
        "Неотмеченные брюлинги продолжают драться и прикрывают отход.")
    ui.esc_boulder = icon(L(G.escape:Switch("Earth: stun the chaser", true), "Stun the chaser", "Оглушать при погоне"), spell_icon(AB.boulder))
    -- Версия 1.16: прикрытие главного брюлинга
    ui.esc_cover = icon(L(G.escape:Switch("Others cover the main brewling", true), "Cover the lead brewling", "Прикрывать главного",
        "Storm lifts the chaser and Fire pulls them away. When both Fire and the lead brewling retreat, Fire can carry the lead brewling.",
        "Storm поднимает преследователя в Cyclone, Fire оттаскивает его. Если вручную отправить в побег ещё и Fire, она может унести главную панду."), FA.shield)
end
