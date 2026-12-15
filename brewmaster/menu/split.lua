return function(ctx)
    local AB, NO_KEY, OPTS, L = ctx.AB, ctx.NO_KEY, ctx.OPTS, ctx.L
    local spell_icon, item_icon, FA, icon = ctx.spell_icon, ctx.item_icon, ctx.FA, ctx.icon
    local icon_list, menu_parts, gear, row = ctx.icon_list, ctx.menu_parts, ctx.gear, ctx.row
    local G, ui, combo = ctx.G, ctx.ui, ctx.combo

    -- ===== вкладка «Primal Split», группа «Primals Abilities» =====
    menu_parts.current = "split"
    ui.sp_enabled = icon(L(G.split:Switch("Control brewlings", true), "Control brewlings", "Управлять брюлингами"), FA.users)
    local gear_control = gear(ui.sp_enabled, "Control settings", "Настройки управления")
    ui.sp_auto = L(gear_control:Switch("Act without combo key", false), "Act without combo key", "Действовать без клавиши комбо",
        "Brewlings attack the target and use abilities on it by themselves, without holding the combo key.",
        "Брюлинги атакуют цель и применяют по ней способности сами, без зажатой клавиши комбо.")
    ui.sp_react = L(gear_control:Switch("Auto reactions (interrupt, dispel)", true), "Auto reactions (interrupt, dispel)", "Авто-реакции (сбить каст, диспел)",
        "Interrupt casts with the boulder and dispel buffs automatically, with no key and no chosen target.",
        "Сбивать касты камнем и снимать баффы диспелом автоматически, без клавиши и без выбранной цели.")
    -- Версия 1.16: долгие замахи сбиваются так же, как канальные способности
    ui.sp_interrupt_casts = L(gear_control:Switch("Interrupt long casts", true), "Interrupt long casts", "Сбивать долгие замахи",
        "Abilities with a cast time of 0.8 s or more (Requiem of Souls, Assassinate, Epicenter and others) are interrupted like channelled ones: with the boulder, or with Cyclone if the boulder is unavailable.",
        "Способности с замахом от 0.8 с (Requiem of Souls, Assassinate, Epicenter и другие) сбиваются так же, как канальные: камнем, а если он недоступен — Cyclone.")
    -- Версия 1.18: приказы разным брюлингам уходят в одном тике, а не по одному с общей паузой
    ui.sp_parallel = L(gear_control:Switch("Brewlings act at the same time", true), "Brewlings act at the same time", "Брюлинги действуют одновременно",
        "Each brewling gets its order in the same tick: the boulder, Fire Pull and Cyclone start together. Off - one order per 'Order delay' for all brewlings, as before 1.18.",
        "Каждый брюлинг получает свой приказ в одном тике: камень, Fire Pull и Cyclone уходят вместе. Выкл — один приказ за «Паузу между приказами» на всех брюлингов, как до 1.18.")
    -- версия 1.7: общий переключатель на каждую способность брюлингов (он же — метка на панели способностей)
    ui.sp_abilities = L(icon_list(G.split, "Used abilities", {
        { "Hurl Boulder", spell_icon(AB.boulder), true },
        { "Dispel Magic", spell_icon(AB.dispel), true },
        { "Cyclone", spell_icon(AB.cyclone), true },
        { "Wind Walk", spell_icon(AB.wind_walk), true },
        { "Fire Pull", spell_icon(AB.pull), true },       -- версия 1.17
    }), "Used abilities", "Используемые способности",
        "Abilities the brewlings use by themselves: in the combo, in auto reactions and when retreating. Unchecked ones are cast only by their own keys. When exactly each one is used is set below.",
        "Способности, которые брюлинги применяют сами: в комбо, в авто-реакциях и при отходе. Неотмеченные применяются только своими клавишами. Когда именно применять каждую, настраивается ниже.")

    local earth_row = row(G.split, "Earth", "Earth", spell_icon(AB.boulder))
    local gear_earth = gear(earth_row, "Earth: Hurl Boulder", "Earth: Hurl Boulder", FA.gear, G.split)
    ui.sp_boulder_channel = L(gear_earth:Switch("Earth: interrupt channeling", true), "Earth: interrupt channeling", "Earth: сбивать канальные способности")
    ui.sp_boulder_tp = L(gear_earth:Switch("Earth: interrupt TP", true), "Earth: interrupt TP", "Earth: сбивать TP")
    ui.sp_boulder_stun = L(gear_earth:Switch("Earth: stun combo target", true), "Earth: stun combo target", "Earth: оглушать цель комбо")
    -- версия 1.18: по умолчанию выключено — пока камень берёгся, цель комбо оставалась без стана
    ui.sp_boulder_reserve = L(gear_earth:Switch("Earth: keep boulder for TP", false), "Earth: keep boulder for TP", "Earth: беречь камень под TP",
        "Do not spend the boulder on stunning the target while an enemy nearby has a ready TP scroll and low health - but only when Storm has no Cyclone ready to interrupt that teleport instead. Otherwise the boulder is thrown on cooldown.",
        "Не тратить камень на стан цели, пока рядом есть враг с готовым свитком TP и малым здоровьем, — но только когда у Storm не готов Cyclone, чтобы сбить этот телепорт вместо камня. Иначе камень летит по кулдауну.")
    ui.sp_reserve_hp = L(gear_earth:Slider("Keep boulder: enemy HP below, %", 10, 100, 50, "%d"), "Keep boulder: enemy HP below, %", "Беречь камень: HP врага ниже, %",
        "An enemy with a ready TP counts as likely to flee when its health is below this value. 100 — any enemy with a ready TP.",
        "Враг с готовым TP считается готовым сбежать, когда его здоровье ниже этого значения. 100 — любой враг с готовым TP.")
    -- Версия 1.18
    ui.sp_boulder_walk = L(gear_earth:Slider("Earth: walk to throw the boulder, up to", 0, 800, 400, "%d"), "Earth: walk to throw the boulder, up to", "Earth: подходить для камня, не дальше",
        "Hurl Boulder has a range of 800. When the combo target is farther, the throw is ordered anyway while the target is within this extra distance: Earth walks into range and throws at once. 0 - throw only from where he stands.",
        "Дальность Hurl Boulder — 800. Если цель комбо дальше, бросок приказывается всё равно, пока цель не дальше этого запаса: Earth сам доходит до дальности и сразу бросает. 0 — бросать только с места.")

    local storm_row = row(G.split, "Storm", "Storm", spell_icon(AB.cyclone))
    local gear_storm = gear(storm_row, "Storm: abilities", "Storm: способности", FA.gear, G.split)
    ui.sp_cyclone_interrupt = icon(L(gear_storm:Switch("Storm: Cyclone interrupts casts", true), "Storm: Cyclone interrupts casts", "Storm: сбивать касты через Cyclone",
        "If the boulder is unavailable, Storm interrupts a channel, a long cast or TP with Cyclone.",
        "Если камень недоступен, Storm сбивает канальную способность, долгий замах или TP через Cyclone."), spell_icon(AB.cyclone))
    ui.sp_cyclone = icon(combo(gear_storm, "Storm: Cyclone", OPTS.cyclone, 1, "Storm: Cyclone",
        "Cyclone makes its target invulnerable, so by default it is thrown at another enemy nearby.",
        "Cyclone делает цель неуязвимой, поэтому по умолчанию кидается в другого врага рядом."), spell_icon(AB.cyclone))
    ui.sp_cyclone_focus = icon(combo(gear_storm, "Storm: Cyclone on the attacked hero", OPTS.cyclone_focus, 2, "Storm: Cyclone по герою, которого бьём",
        "Cyclone makes its target invulnerable. May Storm lift the hero that Brewmaster or the brewlings are attacking in order to cancel his cast.",
        "Cyclone делает цель неуязвимой. Можно ли поднимать героя, которого бьют Brewmaster или брюлинги, чтобы сбить ему каст."), spell_icon(AB.cyclone))
    -- Версия 1.19: спасение союзника из Chronosphere
    ui.sp_cyclone_chrono = icon(L(gear_storm:Switch("Storm: Cyclone on Faceless Void in Chronosphere", true), "Storm: Cyclone on Faceless Void in Chronosphere", "Storm: Cyclone по Faceless Void в куполе",
        "When an enemy Faceless Void catches an allied hero or one of the brewlings in Chronosphere, Storm lifts Void with Cyclone so that he cannot attack inside it. Works without the combo key while Cyclone is checked in 'Used abilities'. Storm walks into range (see the slider below) only around the sphere, never through it.",
        "Когда вражеский Faceless Void накрыл Chronosphere союзного героя или нашего брюлинга, Storm поднимает Void в Cyclone — бить в куполе тот не сможет. Работает без клавиши комбо, пока Cyclone отмечен в «Используемых способностях». На дальность Storm подходит (см. слайдер ниже) только в обход купола, не через него."), spell_icon(AB.cyclone))
    ui.sp_dispel_summons = icon(L(gear_storm:Switch("Storm: Dispel Magic on summons", true), "Storm: Dispel Magic on summons", "Storm: Dispel Magic по призванным",
        "Dispel Magic on enemy summoned units - 1000 damage to them by game data: treants, wolves, eidolons, spiderlings, golem, familiars and others.",
        "Dispel Magic по вражеским призванным существам — по данным игры 1000 урона по ним: тренты, волки, эйдолоны, паучки, голем, фамильяры и другие."), spell_icon(AB.dispel))
    ui.sp_summons_min = L(gear_storm:Slider("Storm: summons in the area, at least", 1, 6, 1, "%d"), "Storm: summons in the area, at least", "Storm: призванных в области, не меньше")
    -- Версия 1.16
    ui.sp_cyclone_walk = L(gear_storm:Slider("Storm: walk to cast Cyclone, up to", 0, 800, 400, "%d"), "Storm: walk to cast Cyclone, up to", "Storm: подходить для Cyclone, не дальше",
        "Cyclone has a range of 600. Storm walks this much closer when the hero to lift (another enemy next to the combo target, or an enemy whose cast must be interrupted) is out of range. 0 - cast only from where he stands.",
        "Дальность Cyclone — 600. Storm подходит на столько ближе, если герой, которого нужно поднять (другой враг рядом с целью комбо или враг, которому сбивают каст), вне дальности. 0 — кидать только с места.")
    ui.sp_dispel_keep = icon(L(gear_storm:Switch("Storm: do not dispel own Cyclone", true), "Storm: do not dispel own Cyclone", "Storm: не снимать свой Cyclone",
        "Dispel Magic drops a hero lifted by Cyclone. Storm does not cast it while a lifted enemy would be inside its area.",
        "Dispel Magic опускает героя, поднятого Cyclone. Storm не кидает его, пока в область попадает поднятый враг."), spell_icon(AB.dispel))
    ui.sp_dispel_ghost = icon(L(gear_storm:Switch("Storm: dispel Ghost form", true), "Storm: dispel Ghost form", "Storm: снимать Ghost-форму",
        "Dispel Magic on an enemy that is immune to attacks (Ghost Scepter and similar).",
        "Dispel Magic по врагу, неуязвимому к атакам (Ghost Scepter и подобное)."), spell_icon(AB.dispel))
    ui.sp_dispel_buffs = icon(L(gear_storm:Switch("Storm: dispel buffs", true), "Storm: dispel buffs", "Storm: снимать баффы",
        "Dispel Magic on an enemy with a temporary buff that a basic dispel removes (by game data).",
        "Dispel Magic по врагу с временным баффом, который снимается обычным диспелом (по данным игры)."), spell_icon(AB.dispel))
    ui.sp_dispel_ally = icon(combo(gear_storm, "Storm: dispel allies", OPTS.dispel_ally, 1, "Storm: развеивать с союзников",
        "Dispel Magic on an allied hero with an enemy debuff that a basic dispel removes.",
        "Dispel Magic по союзному герою с вражеским дебаффом, который снимает обычное развеивание."), spell_icon(AB.dispel))
    -- Версия 1.14: был переключатель «Storm: Wind Walk» (только догнать цель); теперь список с ударом из невидимости
    ui.sp_wind_walk = icon(combo(gear_storm, "Storm: Wind Walk in combo", OPTS.wind_walk, 2, "Storm: Wind Walk в комбо",
        "Strike from invisibility: Storm casts Wind Walk whenever it is ready, waits 0.6 s for the invisibility to set in and then attacks the combo target - that attack deals bonus damage. To reach a far target: only when the target is beyond attack range.",
        "Удар из невидимости: Storm применяет Wind Walk, как только тот готов, ждёт 0.6 с, пока наступит невидимость, и атакует цель комбо — этот удар идёт с прибавкой урона. Догнать далёкую цель: только когда цель дальше дальности атаки."), spell_icon(AB.wind_walk))

    -- Версия 1.12: Linken's Sphere и способности брюлингов
    ui.sp_linkens = icon(combo(G.split, "Brewlings: Linken's Sphere", OPTS.sp_linkens, 2, "Брюлинги: Linken's Sphere",
        "An enemy protected by Linken's Sphere. By default Storm throws Cyclone into it - the sphere absorbs it - and Earth throws the boulder so that it lands right after. Cyclone is spent on the sphere only when the boulder is ready to follow.",
        "Враг под Linken's Sphere. По умолчанию Storm кидает в него Cyclone — сфера его поглощает, — а Earth бросает камень так, чтобы тот прилетел сразу после. Cyclone тратится на сферу, только если следом готов камень."), item_icon("item_sphere"))
    ui.sp_pull = icon(combo(G.split, "Fire: Pull target", OPTS.pull, 5, "Fire: тянуть цель",
        "Where Fire pulls the combo target. Smart: under an allied tower nearby, else to an allied hero nearby, else away from the other enemies, else towards the nearest allied tower. Off: the combo target is not pulled; saving allies and breaking Dream Coil still work. Fire Pull as a whole is switched in 'Used abilities'.",
        "Куда Fire тянет цель комбо. «Умно»: под свою башню рядом, иначе к союзному герою рядом, иначе прочь от остальных врагов, иначе в сторону ближайшей своей башни. «Выкл»: цель комбо не тянуть; сейв союзника и Dream Coil при этом работают. Целиком Fire Pull выключается в «Используемых способностях»."), spell_icon(AB.pull))
    -- Версия 1.13: настройки Fire Pull
    local gear_fire = gear(ui.sp_pull, "Fire: Pull settings", "Fire: настройки Pull", FA.gear, G.split)
    -- Версия 1.18: на что рывок уходит первым и с какого расстояния Fire за ним бежит
    ui.sp_pull_first = icon(combo(gear_fire, "Fire Pull: what first", OPTS.pull_first, 0, "Fire Pull: что сначала",
        "Combo target: while the combo target can be pulled and is within 900 of Fire, the pull goes to it, and allies are saved only when it cannot be pulled. Ally save: an ally in danger is pulled first, as before 1.18.",
        "Цель комбо: пока цель комбо можно тянуть и она не дальше 900 от Fire, рывок идёт в неё, а союзников Fire спасает, только когда тянуть цель нельзя. Спасение союзника: сначала рывок на союзника в беде, как до 1.18."), spell_icon(AB.pull))
    ui.sp_pull_walk = L(gear_fire:Slider("Fire: run to pull, up to", 0, 1200, 600, "%d"), "Fire: run to pull, up to", "Fire: бежать для рывка, не дальше",
        "Fire Pull has a range of 150. The pull is ordered while the combo target is within this distance: Fire runs up and pulls at once, with no attack order in between. 0 - only when already next to the target.",
        "Дальность Fire Pull — 150. Рывок приказывается, пока цель комбо не дальше этого расстояния: Fire сам добегает и тянет сразу, без приказа атаки между делом. 0 — только когда уже рядом с целью.")
    ui.sp_pull_coil = icon(L(gear_fire:Switch("Fire: break Dream Coil", true), "Fire: break Dream Coil", "Fire: рвать Dream Coil",
        "An enemy leashed by the Dream Coil of an allied Puck is pulled outward from the coil centre when that takes him past the break radius: the leash snaps (stun and damage). Works without the combo key while Fire Pull is checked in 'Used abilities'.",
        "Врага на привязи Dream Coil союзного Puck Fire тянет от центра катушки наружу, если так тот окажется за радиусом обрыва: привязь рвётся (стан и урон). Работает и без клавиши комбо, пока Fire Pull отмечен в «Используемых способностях»."), spell_icon("puck_dream_coil"))
    -- Версия 1.15: сейв союзника
    ui.sp_save = icon(L(gear_fire:Switch("Fire: save allies", true), "Fire: save allies", "Fire: спасать союзников",
        "Fire Pull works on allies too. Fire drags an allied hero away from the enemies when he is low on health with an enemy hero nearby, or stunned, hexed or rooted next to an enemy. Also pulls an ally out of a delayed enemy strike. Not used on an ally who is invulnerable or leashed by an enemy Dream Coil. Works without the combo key, even when the pull direction is Off; not used when Fire Pull is unchecked in 'Used abilities'.",
        "Fire Pull действует и на своих. Fire оттаскивает союзного героя от врагов, когда у того мало здоровья и рядом вражеский герой либо он оглушён, в хексе или в корнях рядом с врагом. Вытаскивает и из-под отложенного удара врага. Не трогает союзника, который неуязвим или привязан вражеским Dream Coil. Работает без клавиши комбо, даже если направление рывка «Выкл»; не работает, если Fire Pull снят в «Используемых способностях»."), spell_icon(AB.pull))
    ui.sp_save_hp = L(gear_fire:Slider("Fire save: ally HP at or below, %", 0, 90, 35, "%d"), "Fire save: ally HP at or below, %", "Fire сейв: HP союзника не выше, %",
        "An enemy hero must also be near the ally. 0 - do not save by health.",
        "Рядом с союзником при этом должен быть вражеский герой. 0 — по здоровью не спасать.")
    -- Версия 1.16: кого ещё и когда спасать
    ui.sp_save_channel = L(gear_fire:Switch("Fire save: also a channelling ally", true), "Fire save: also a channelling ally", "Fire сейв: и читающего заклинание",
        "Also pull an ally who is channelling an ability or a Town Portal Scroll: the pull does not cancel the cast.",
        "Тянуть и союзника, который читает канальное заклинание или свиток телепорта: рывок каст не сбивает.")
    ui.sp_save_zones = L(gear_fire:Switch("Fire save: delayed enemy strikes", true), "Fire save: delayed enemy strikes", "Fire сейв: отложенные удары врага",
        "Pull an ally out of the area of a delayed enemy strike before it lands: Sun Strike, Torrent, Blood Rite, Nether Blast. Health does not matter here.",
        "Вытаскивать союзника из области отложенного удара врага, пока тот не сработал: Sun Strike, Torrent, Blood Rite, Nether Blast. Здоровье тут не важно.")
    ui.sp_save_radius = L(gear_fire:Slider("Fire save: enemy hero within", 200, 1200, 600, "%d"), "Fire save: enemy hero within", "Fire сейв: вражеский герой ближе",
        "An enemy hero must be this close to the ally.",
        "Вражеский герой должен быть не дальше этого расстояния от союзника.")
    ui.sp_save_disabled = L(gear_fire:Switch("Fire save: disabled ally", true), "Fire save: disabled ally", "Fire сейв: обездвиженный союзник",
        "Also save an ally who is stunned, hexed or rooted next to an enemy hero, when his health is at or below the threshold set below.",
        "Спасать и союзника, который оглушён, в хексе или в корнях рядом с вражеским героем, если здоровья у него не больше порога ниже.")
    ui.sp_save_disabled_hp = L(gear_fire:Slider("Fire save: disabled ally HP at or below, %", 10, 100, 75, "%d"), "Fire save: disabled ally HP at or below, %", "Fire сейв: HP обездвиженного не выше, %")
    ui.sp_save_walk = L(gear_fire:Slider("Fire save: walk to the ally, up to", 0, 800, 350, "%d"), "Fire save: walk to the ally, up to", "Fire сейв: идти к союзнику, не дальше",
        "Fire Pull has a range of 150. Fire walks to an ally that needs saving if he is no farther than this. 0 - only when already next to him.",
        "Дальность Fire Pull — 150. К союзнику, которого нужно спасать, Fire подходит сам, если тот не дальше этого расстояния. 0 — только когда уже рядом.")
    ui.sp_pull_auto = icon(L(gear_fire:Switch("Fire: pick the order format automatically", true), "Fire: pick the order format automatically", "Fire: подбирать формат приказа самому",
        "After each pull the script compares where the target actually went with the commanded direction and writes it to the log. If another format is selected below and the two differ by more than 30 degrees, it switches back to the format verified in the game.",
        "После каждого рывка скрипт сравнивает, куда цель сдвинулась на деле, с заданным направлением и пишет это в журнал. Если ниже выбран другой формат и они расходятся больше чем на 30°, возвращает формат, проверенный в игре."), FA.wrench)
    ui.sp_pull_format = icon(combo(gear_fire, "Fire: order format (experimental)", OPTS.pull_format, 1, "Fire: формат приказа (экспериментально)",
        "How the vector-targeted order is sent. The API documentation does not describe it. 'Vector with the target, then cast' is verified in the game (2026-12-08): the game sends a manual cast the same way. The other variants are kept in case a patch changes it.",
        "Как отдаётся приказ с векторным наведением. Документация API его не описывает. «Вектор с целью, затем каст» проверен в игре (2026-12-08): так же игра шлёт ручной каст. Остальные варианты оставлены на случай, если патч это изменит."), FA.wrench)

    -- ===== группа «Micro» =====
    ui.mc_focus = icon(combo(G.micro, "Brewlings target", OPTS.focus, 1, "Цель брюлингов",
        "Weakest enemy: during Primal Split brewlings focus the enemy hero with the least health nearby instead of the combo target.",
        "Самый слабый враг: во время Primal Split брюлинги бьют вражеского героя с наименьшим здоровьем рядом, а не цель комбо."), FA.crosshairs)
    ui.mc_tower = icon(combo(G.micro, "Enemy tower", OPTS.tower, 1, "Вражеская башня",
        "When an enemy tower shoots Storm, Fire or Void. Shift aggro: the brewling gives an attack order on an allied lane creep (or on Earth) so that the tower picks a new target, then goes back to its target. Used only while Earth or allied lane creeps are inside the tower range. Earth never leaves and takes the hits.",
        "Когда вражеская башня стреляет по Storm, Fire или Void. Переагр: брюлинг отдаёт приказ атаки по союзному линейному крипу (или по Earth), чтобы башня выбрала новую цель, и возвращается к своей цели. Работает, только пока в радиусе башни есть Earth или союзные линейные крипы. Earth не уходит и принимает выстрелы."), FA.shield)
    ui.mc_storm_kite = icon(L(G.micro:Switch("Storm: keep distance", true), "Storm: keep distance", "Storm: держать дистанцию",
        "Storm is ranged: it steps back when an enemy hero comes closer than the distance below.",
        "Storm — дальнего боя: отходит, когда вражеский герой подходит ближе дистанции ниже."), spell_icon(AB.cyclone))
    local gear_kite = gear(ui.mc_storm_kite, "Storm distance", "Дистанция Storm")
    ui.mc_storm_dist = L(gear_kite:Slider("Storm: distance", 200, 600, 350, "%d"), "Storm: distance", "Storm: дистанция")
    ui.mc_retreat_hp = icon(L(G.micro:Slider("Retreat below HP, %", 0, 60, 20, "%d"), "Retreat below HP, %", "Отходить при HP ниже, %",
        "A brewling below this health stops attacking and moves away from enemy heroes. 0 — off.",
        "Брюлинг со здоровьем ниже этого значения перестаёт атаковать и отходит от вражеских героев. 0 — выключено."), FA.exit)
    ui.mc_retreat_ww = icon(L(G.micro:Switch("Storm: Wind Walk when retreating", true), "Storm: Wind Walk when retreating", "Storm: Wind Walk при отходе"),
        spell_icon(AB.wind_walk))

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
        "Fire pulls the hero nearest to the cursor, an enemy or an ally. An enemy goes in the direction chosen in 'Fire: Pull target' (Off counts as Smart); an ally goes under an allied tower nearby, else away from the enemies.",
        "Fire тянет героя, ближайшего к курсору, — врага или союзника. Врага — в сторону из списка «Fire: тянуть цель» («Выкл» считается как «Умно»), союзника — под свою башню рядом, иначе прочь от врагов."), spell_icon(AB.pull))

    -- ===== группа «Escape Module» =====
    menu_parts.current = "escape"
    ui.esc_enabled = icon(L(G.escape:Switch("Enable escape module", true), "Enable escape module", "Включить модуль побега",
        "The toggle key switches escape mode: the chosen brewlings stop fighting and run away from enemy heroes.",
        "Клавиша включает и выключает режим побега: выбранные брюлинги перестают драться и уходят от вражеских героев."), FA.exit)
    ui.esc_key = icon(L(G.escape:Bind("Toggle key", NO_KEY), "Toggle key", "Клавиша включения"), FA.keyboard)
    ui.esc_units = L(icon_list(G.escape, "Retreating brewlings", {
        { "Earth", spell_icon(AB.boulder), true },
        { "Storm", spell_icon(AB.cyclone), true },
        { "Fire", spell_icon(AB.pull), true },
    }), "Retreating brewlings", "Кто отступает",
        "Unchecked brewlings keep fighting and cover the retreat.",
        "Неотмеченные брюлинги продолжают драться и прикрывают отход.")
    ui.esc_boulder = icon(L(G.escape:Switch("Earth: stun the chaser", true), "Earth: stun the chaser", "Earth: оглушать преследователя"), spell_icon(AB.boulder))
    -- Версия 1.16: прикрытие главного брюлинга
    ui.esc_cover = icon(L(G.escape:Switch("Others cover the main brewling", true), "Others cover the main brewling", "Остальные прикрывают главного",
        "After Primal Split the hero appears where Earth stands; without Earth - Storm, then Fire. While that brewling retreats, Storm lifts his chaser with Cyclone, and Fire carries him away with Fire Pull or drags the chaser off.",
        "После Primal Split герой появляется на месте Earth, без него — Storm, затем Fire. Пока этот брюлинг уходит, Storm поднимает его преследователя в Cyclone, а Fire уносит его рывком или оттаскивает преследователя."), FA.shield)
end
