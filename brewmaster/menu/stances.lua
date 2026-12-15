return function(ctx)
    local AB, TP_ITEM, PIERCE_ITEMS, BLOODTHORN_ITEM = ctx.AB, ctx.TP_ITEM, ctx.PIERCE_ITEMS, ctx.BLOODTHORN_ITEM
    local NO_KEY, OPTS, L, spell_icon = ctx.NO_KEY, ctx.OPTS, ctx.L, ctx.spell_icon
    local item_icon, FA, icon, icon_list = ctx.item_icon, ctx.FA, ctx.icon, ctx.icon_list
    local menu_parts, gear, G, ui = ctx.menu_parts, ctx.gear, ctx.G, ctx.ui
    local combo = ctx.combo

    local pierce_entries = {}
    for i, def in ipairs(PIERCE_ITEMS) do
        pierce_entries[i] = { def.label, item_icon(def.name), true }
    end

    -- ===== вкладка «Drunken Brawler», группа «Auto Drunken Brawler» =====
    menu_parts.current = "stance"
    ui.st_enabled = icon(L(G.stance:Switch("Auto stance", true), "Auto stance", "Авто-стойка",
        "Switch the Drunken Brawler stance by the rules below. Not during Primal Split.",
        "Переключать стойку Drunken Brawler по правилам ниже. Вне Primal Split."), spell_icon(AB.brawler))
    ui.st_toggle_key = icon(L(G.stance:Bind("Auto stance: toggle key", NO_KEY), "Auto stance: toggle key", "Авто-стойка: клавиша вкл/выкл",
        "A press turns automatic stance switching on or off. The same switch is the mark above Drunken Brawler on the game HUD.",
        "Нажатие включает или выключает автопереключение стоек. Тот же переключатель — метка над Drunken Brawler на панели игры."), FA.keyboard)
    ui.st_fast = icon(L(G.stance:Switch("Fast stance switch", true), "Fast stance switch", "Быстрое переключение стоек",
        "When the wanted stance is two presses away, both presses are sent at once instead of 0.2 s apart. The order of stances is learned from the first switches of the match.",
        "Когда до нужной стойки два нажатия, оба отдаются сразу, а не с паузой 0.2 с. Порядок стоек скрипт узнаёт по первым переключениям в матче."), FA.bolt)
    ui.st_attack = icon(combo(G.stance, "I attack", OPTS.stance, 3, "Я атакую",
        "Stance while the hero is attacking. It turns on at the attack order itself - yours, the Last Hit Helper's or the combo's.",
        "Стойка, когда герой атакует. Включается уже по самому приказу атаки — вашему, Last Hit Helper или комбо."), FA.crosshairs)
    -- Версия 1.18: стойка атаки держится между ударами; нажатие вручную ставит авто-стойку на паузу
    ui.st_attack_hold = L(G.stance:Slider("Keep the attack stance after a hit, s", 1.0, 8.0, 3.0, "%.1f"), "Keep the attack stance after a hit, s", "Держать стойку атаки после удара, с",
        "How long the 'I attack' stance stays after the last attack order or swing. Never shorter than one attack cycle, so the stance does not flip between hits. A move order of yours shortens it to one attack cycle.",
        "Сколько стойка «Я атакую» держится после последнего приказа атаки или замаха. Не меньше одного цикла атаки, чтобы стойка не прыгала между ударами. Ваш приказ движения сокращает её до одного цикла атаки.")
    ui.st_manual_pause = L(G.stance:Slider("Manual stance press pauses auto stance, s", 0, 15, 5, "%d"), "Manual stance press pauses auto stance, s", "Пауза авто-стойки после нажатия вручную, с",
        "After you press Drunken Brawler yourself, the script leaves the stance alone for this long. 0 - no pause.",
        "После того как вы сами нажали Drunken Brawler, скрипт столько секунд не трогает стойку. 0 — без паузы.")
    ui.st_attacked = icon(combo(G.stance, "I am attacked", OPTS.stance, 2, "Меня атакуют",
        "Stance while enemy heroes or a tower attack the hero.",
        "Стойка, когда героя атакуют вражеские герои или башня."), FA.shield)
    ui.st_run = icon(combo(G.stance, "Running, not attacking", OPTS.stance, 2, "Бегу и не бью",
        "Stance while the hero is running and not attacking.",
        "Стойка, когда герой бежит и не атакует."), FA.bolt)
    ui.st_idle = icon(combo(G.stance, "Standing", OPTS.stance, 0, "Стою",
        "Stance while the hero stands still.",
        "Стойка, когда герой стоит."), FA.clock)
    ui.st_tp = icon(combo(G.stance, "Teleporting", OPTS.stance, 2, "Телепортируюсь",
        "Stance while the hero channels a Town Portal Scroll. Rules 'enemy ability on me' and 'Bloodthorn' stay above it.",
        "Стойка, пока герой читает свиток телепорта. Правила «по мне применили способность» и «Bloodthorn» остаются выше."), item_icon(TP_ITEM))

    -- ===== группа «Enemy Ability» =====
    ui.st_spell = icon(combo(G.react, "Enemy ability on me", OPTS.stance, 1, "По мне применили способность",
        "Stance when an enemy uses an ability on the hero. Top priority.",
        "Стойка, когда враг применяет по герою способность. Главный приоритет."), FA.bolt)
    local gear_react = gear(ui.st_spell, "Reaction settings", "На что реагировать")
    ui.st_react_magical = L(gear_react:Switch("React: magical damage", true), "React: magical damage", "Реагировать: магический урон")
    ui.st_react_physical = L(gear_react:Switch("React: physical damage", true), "React: physical damage", "Реагировать: физический урон")
    ui.st_react_pure = L(gear_react:Switch("React: pure damage", false), "React: pure damage", "Реагировать: чистый урон")
    ui.st_react_notype = L(gear_react:Switch("React: no damage type", false), "React: no damage type", "Реагировать: без типа урона",
        "Abilities with no damage type in game data (most pure disables).",
        "Способности, у которых в данных игры нет типа урона (большинство чистых дизейблов).")
    ui.st_skillshots = L(gear_react:Switch("React to skillshots", true), "React to skillshots", "Реагировать на скиллшоты",
        "Treat a linear projectile flying along the hero's line as an ability used on the hero.",
        "Считать линейный снаряд, летящий по линии героя, способностью по герою.")
    ui.st_spell_hold = L(gear_react:Slider("Hold after ability, s", 0.5, 6.0, 2.5, "%.1f"), "Hold after ability, s", "Держать после способности, с",
        "How many seconds to keep the stance after an ability was detected.",
        "Сколько секунд держать стойку после обнаруженной способности.")
    ui.st_bloodthorn = icon(combo(G.react, "Bloodthorn used on me", OPTS.stance, 1, "По мне применили Bloodthorn",
        "Stance while the Bloodthorn effect is on the hero (attacks never miss). Always applies, not only in a duel.",
        "Стойка, пока на герое висит эффект Bloodthorn (по герою попадают всегда). Действует всегда, не только в дуэли."), item_icon(BLOODTHORN_ITEM))

    -- ===== группа «Duel» =====
    ui.st_both = icon(combo(G.duel, "Duel (attacking and attacked)", OPTS.duel, 2, "Дуэль (атакую и меня атакуют)",
        "Duel: the hero attacks and is attacked at once. By enemy items — the stance depends on the attacker's items.",
        "Дуэль: герой атакует и его атакуют одновременно. По предметам врага — стойка зависит от предметов атакующего."), FA.users)
    ui.st_duel_pierce = combo(G.duel, "Duel: evasion is pierced", OPTS.stance, 1, "Дуэль: уклонение пробивается",
        "Stance in a duel when the attacker's chance to pierce evasion is at or above the threshold.",
        "Стойка в дуэли, когда шанс пробить уклонение у атакующего не ниже порога (уклонение Storm почти бесполезно).")
    ui.st_duel_normal = combo(G.duel, "Duel: evasion works", OPTS.stance, 2, "Дуэль: уклонение работает",
        "Stance in a duel when the chance to pierce evasion is below the threshold.",
        "Стойка в дуэли, когда шанс пробить уклонение ниже порога.")
    ui.st_pierce_min = L(G.duel:Slider("Pierce chance for 'pierced', %", 1, 100, 50, "%d"), "Pierce chance for 'pierced', %", "Порог шанса пробития, %",
        "Threshold. MKB — 80%, Javelin, Mjollnir and Maelstrom — 25% each. At 50% a lone Javelin or Mjollnir keeps Storm.",
        "Порог. MKB — 80%, Javelin, Mjollnir и Maelstrom — по 25%. При пороге 50% одиночные Javelin или Mjollnir оставляют Storm.")
    ui.st_pierce_items = L(icon_list(G.duel, "Evasion pierce sources", pierce_entries), "Evasion pierce sources", "Источники пробития уклонения",
        "Which attacker items count towards the chance to pierce evasion.",
        "Какие предметы атакующего учитывать при расчёте шанса пробить уклонение.")
end
