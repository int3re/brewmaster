return function(ctx)
    local ITEMS, TEAM_ITEMS, OPTS, L = ctx.ITEMS, ctx.TEAM_ITEMS, ctx.OPTS, ctx.L
    local item_icon, FA, icon, icon_list = ctx.item_icon, ctx.FA, ctx.icon, ctx.icon_list
    local gear, row, G, ui = ctx.gear, ctx.row, ctx.G, ctx.ui
    local combo = ctx.combo

    -- Элементы списков с картинками: { подпись (она же id), путь картинки, включён по умолчанию }
    local item_entries, neutral_entries, breaker_entries = {}, {}, {}
    -- Чем можно сбивать Linken's Sphere: любой направленный предмет из ITEMS; по умолчанию — недорогие по кулдауну
    local BREAKERS_DEFAULT = { ["Urn of Shadows"] = true, ["Spirit Vessel"] = true, ["Diffusal Blade"] = true, ["Disperser"] = true, ["Dagon"] = true }
    for _, def in ipairs(ITEMS) do
        local image = item_icon(def.names[#def.names])
        local list = def.neutral and neutral_entries or item_entries
        list[#list + 1] = { def.label, image, def.default }
        if def.kind == "target" then
            breaker_entries[#breaker_entries + 1] = { def.label, image, BREAKERS_DEFAULT[def.label] == true }
        end
    end

    -- ===== группа «Items Settings» =====
    local function settings(current, name, ru, image, glyph)
        if current then return current end
        local label = row(G.items, name, ru, image)
        return gear(label, name, ru, glyph, G.items)
    end
    local gear_items = settings(not ctx.profile.legacy and G.items, "Items Usage", "Использование предметов", item_icon("item_blink"), FA.bars)
    local blink = G.blink or gear_items
    ui.items = L(icon_list(gear_items, "Items", item_entries), "Main slots", "Основные слоты")
    ui.neutral = L(icon_list(gear_items, "Neutral items", neutral_entries), "Neutral", "Нейтральные",
        "Used by the general rule: target in range - use. Their effects are not described in the game data.",
        "Применяются по общему правилу: цель в дальности — применить. Что делает каждый, данные игры не описывают.")
    ui.blink_min = L(blink:Slider("Blink if farther than", 300, 1200, 500, "%d"), "Minimum distance", "Минимальная дальность")
    ui.blink_gap = L(blink:Slider("Blink: distance to target", 0, 600, 120, "%d"), "Gap after jump", "До цели после прыжка",
        "How far from the target the hero lands after Blink.",
        "На каком расстоянии от цели герой окажется после Blink.")

    local gear_team = settings(G.support, "Support Settings", "Командные предметы", item_icon("item_mekansm"), FA.gear)
    ui.team_auto = L(gear_team:Switch("Use without combo key", false), "Use without combo key", "Без клавиши комбо",
        "Off: team items are used only while the combo key is held.",
        "Выключено: командные предметы применяются, только пока зажата клавиша комбо.")
    ui.team = {}
    for i, def in ipairs(TEAM_ITEMS) do
        local name = def.label .. ": allies nearby"
        ui.team[i] = icon(L(gear_team:Slider(name, 0, 5, def.default, "%d"), def.label, def.label,
            "Allied heroes within the item radius, yourself included. 0 - do not use. An enemy hero must be near; healing items also need a wounded ally.",
            "Союзных героев в радиусе предмета, считая себя. 0 — не использовать. Рядом должен быть вражеский герой; лечащим предметам нужен ещё и раненый союзник."),
            item_icon(def.name))
    end

    local gear_cond = settings(G.conditions, "Items Conditions", "Условия предметов", FA.wrench, FA.bars)
    ui.cond_invis = icon(L(gear_cond:Switch("Invisible: only attack", true), "Attack first from invisibility", "Удар из невидимости",
        "While the hero is invisible the combo casts nothing and only attacks, so the first hit comes out of invisibility.",
        "Пока герой невидим, комбо ничего не применяет и только атакует — первый удар наносится из невидимости."), FA.eye)
    ui.cond_satanic = icon(L(gear_cond:Slider("Satanic: HP below, %", 5, 100, 25, "%d"), "Satanic: HP below, %", "Satanic: HP ниже, %"), item_icon("item_satanic"))
    ui.cond_bloodstone = icon(L(gear_cond:Slider("Bloodstone: HP below, %", 5, 100, 25, "%d"), "Bloodstone: HP below, %", "Bloodstone: HP ниже, %"),
        item_icon("item_bloodstone"))
    ui.cond_soul_ring = icon(L(gear_cond:Slider("Soul Ring: HP above, %", 0, 95, 30, "%d"), "Soul Ring: HP above, %", "Soul Ring: HP выше, %",
        "Soul Ring costs health: it is used only above this HP and while Cinder Brew or Thunder Clap is available.",
        "Soul Ring тратит здоровье: применяется только выше этого HP и пока доступен Cinder Brew или Thunder Clap."), item_icon("item_soul_ring"))
    ui.cond_stun = L(icon_list(gear_cond, "Use on disabled target", {
        { "Orchid", item_icon("item_orchid"), false },
        { "Bloodthorn", item_icon("item_bloodthorn"), true },
    }), "While disabled", "По цели в контроле",
        "Unchecked items wait until the stun or hex on the target ends.",
        "Неотмеченные предметы ждут, пока с цели спадёт оглушение или хекс.")

    ui.linkens_mode = icon(combo(G.items, "Linken's Sphere", OPTS.linkens, 2, "Linken’s", "Линка",
        "What to do when the target is protected by Linken's Sphere. Break it first: spend an item from the list below, then use the disables.",
        "Что делать, если цель под Linken's Sphere. Сначала сбить: потратить предмет из списка ниже, затем применять дизейблы."), item_icon("item_sphere"))
    local gear_linkens = gear(ui.linkens_mode, "Linkbreaker Items", "Сбитие Линки", FA.bars)
    ui.linkens_breakers = L(icon_list(gear_linkens, "Linken's breakers", breaker_entries), "Break with", "Чем сбивать",
        "Targeted items that may be spent on breaking Linken's Sphere. The item must also be enabled in Items.",
        "Направленные предметы, которые можно потратить на снятие Linken's Sphere. Предмет должен быть включён и в списке «Предметы».")
end
