return function(ctx)
    local profile, L = ctx.profile, ctx.L
    local hero = profile.pages and profile.pages.hero or profile.group("Hero Settings")
    local first = hero:Parent()
    local root = first:Parent()
    local left, right = Enum.GroupSide.Left, Enum.GroupSide.Right
    local G = {}
    local function section(id, tab, side, name, en, ru)
        local parent = tab:Create(name, side)
        G[id] = L(parent, en, ru)
    end

    -- Старые пути нужны только при чтении сохранённых значений до первого запуска.
    -- Контролы строятся теми же конструкторами, без второго набора обработчиков.
    if profile.legacy then
        local split = root:Create("Primal Split")
        local stance = root:Create("Drunken Brawler")
        G.auto = first:Create("Auto Usage", left)
        G.items = first:Create("Items Settings", right)
        G.overlay = first:Create("Drawing", right)
        G.split = split:Create("Primals Abilities", left)
        G.micro = split:Create("Micro", left)
        G.keys = split:Create("Abilities Binds", right)
        G.escape = split:Create("Escape Module", right)
        G.stance = stance:Create("Auto Drunken Brawler", left)
        G.react = stance:Create("Enemy Ability", right)
        G.duel = stance:Create("Duel", right)
        for _, tab in ipairs({first, split, stance}) do profile.hide(tab) end
        profile.hide_group(hero)
        for _, group in pairs(G) do profile.hide_group(group) end
    else
        -- Не вызываем LinkHero. За данным ID уже закреплён встроенный Brewmaster.
        ctx.icon(root, "panorama/images/heroes/icons/npc_dota_hero_brewmaster_png.vtex_c")
        local pages = profile.pages
        local items, split, stance, hud = pages.items, pages.split, pages.stance, pages.hud
        L(hero, "Controls", "Управление")
        section("auto", first, right, "Auto Usage", "Automatic casts", "Автоприменение")

        section("items", items, left, "Items Settings", "Inventory", "Инвентарь")
        section("blink", items, left, "Blink", "Blink", "Blink")
        section("conditions", items, right, "Items Conditions", "Conditions", "Условия применения")
        section("support", items, right, "Support Settings", "Allies nearby", "Союзников рядом")

        section("split", split, left, "Primals Abilities", "Primal Split", "Primal Split")
        section("micro", split, left, "Micro", "Micro", "Микроконтроль")
        section("keys", split, right, "Abilities Binds", "Manual casts", "Ручное управление")
        section("escape", split, right, "Escape Module", "Escape", "Побег")

        -- Переключатель меняет только видимые группы. Все три панды по-прежнему
        -- управляются одновременно, а их настройки доступны в поиске.
        local pandas = pages.pandas
        section("picker", pandas, left, "Brewling", "Ability settings", "Настройки способностей")
        local choose = L(G.picker:Combo("Choose brewling", {"Earth", "Storm", "Fire"}, 0), "Unit", "Панда",
            "This changes which settings you see. All brewlings stay active.",
            "Выбор меняет только видимые настройки. Остальные панды продолжают действовать.")
        local sets = {Earth = {}, Storm = {}, Fire = {}}
        local old_tabs = {}
        local function panda_group(id, kind, side, name, en, ru)
            section(id, pandas, side, name, en, ru)
            table.insert(sets[kind], G[id])
            if profile.old_panels and profile.old_panels[kind] then
                if not old_tabs[kind] then
                    old_tabs[kind] = root:Create(kind)
                    profile.hide(old_tabs[kind])
                end
                local previous = old_tabs[kind]:Create(name, side)
                profile.hide_group(previous)
                profile.previous_groups[id] = previous
            end
        end

        panda_group("boulder", "Earth", left, "Hurl Boulder settings", "Hurl Boulder", "Hurl Boulder")
        panda_group("reserve", "Earth", right, "TP reserve", "Reserve for TP", "Резерв под ТП")

        panda_group("cyclone", "Storm", left, "Cyclone settings", "Cyclone", "Cyclone")
        panda_group("distance", "Storm", left, "Kiting", "Positioning", "Позиция в бою")
        panda_group("dispel", "Storm", right, "Dispel settings", "Dispel Magic", "Dispel Magic")
        panda_group("wind", "Storm", right, "Wind Walk settings", "Wind Walk", "Wind Walk")

        panda_group("pull", "Fire", left, "Pull settings", "Fire Pull", "Fire Pull")
        panda_group("vector", "Fire", left, "Vector", "Vector targeting", "Вектор рывка")
        panda_group("save", "Fire", right, "Ally save", "Rescue allies", "Спасение союзников")

        local names = {"Earth", "Storm", "Fire"}
        local function display_panda()
            local visible = names[choose:Get() + 1] or "Earth"
            for name, groups in pairs(sets) do
                for _, parent in ipairs(groups) do parent:Visible(name == visible) end
            end
        end
        choose:SetCallback(display_panda, false)
        display_panda()

        section("stance", stance, left, "Auto Drunken Brawler", "Drunken Brawler", "Drunken Brawler")
        section("react", stance, right, "Enemy Ability", "Reactions", "Реакции")
        section("duel", stance, right, "Duel", "Duel", "Дуэль")

        section("overlay", hud, left, "Drawing", "Indicators", "Индикаторы")
        section("orders", hud, left, "Order history", "Orders", "Приказы")
        section("marks", hud, right, "Toggle marks", "Toggles", "Переключатели")
        section("strip", hud, right, "Strip position", "Separate strip", "Отдельная полоса")
    end
    ctx.hero_group = hero
    ctx.G = G
end
