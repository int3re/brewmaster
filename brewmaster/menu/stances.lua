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
    ui.st_toggle_key = icon(L(G.stance:Bind("Auto stance: toggle key", NO_KEY), "Toggle key", "Клавиша переключения",
        "A press turns automatic stance switching on or off. The same switch is the mark above Drunken Brawler on the game HUD.",
        "Нажатие включает или выключает автопереключение стоек. Тот же переключатель — метка над Drunken Brawler на панели игры."), FA.keyboard)
    ui.st_fast = icon(L(G.stance:Switch("Fast stance switch", true), "Fast switching", "Быстрая смена",
        "Use two presses when necessary. Check the actual stance after switching.",
        "Если до нужной стойки два нажатия, отправлять их подряд и проверять результат."), FA.bolt)
    ui.st_attack = icon(combo(G.stance, "I attack", OPTS.stance, 3, "I attack", "Я атакую",
        "Stance for the attack point of a normal hit, including right clicks and combo attacks.",
        "Стойка для обычного удара с руки и атаки в комбо."), FA.crosshairs)
    if not ctx.profile.legacy then
        ui.st_timed = L(G.stance:Switch("Time stance to hit", true), "Time stance to hit", "Смена к моменту удара",
            "Wait for the swing. Use the attack stance just before impact, then follow the movement and defense rules. Off restores order-based switching.",
            "Дождаться замаха, включить стойку атаки перед ударом и вернуться к правилам защиты и движения. Выключи для смены по приказу.")
        ui.st_margin = L(G.stance:Slider("Attack timing margin, ms", 0, 100, 20, "%d"), "Extra lead, ms", "Запас до удара, мс",
            "Extra time on top of network latency and one game tick. Increase if the stance arrives late.",
            "Добавляется к задержке сети и одному тику игры. Увеличь, если стойка запаздывает.")
    end
    -- Версия 1.18: стойка атаки держится между ударами; нажатие вручную ставит авто-стойку на паузу
    ui.st_attack_hold = L(G.stance:Slider("Keep the attack stance after a hit, s", 1.0, 8.0, 3.0, "%.1f"), "Hold after attack, s", "После удара, с",
        "How long the 'I attack' stance stays after the last attack order or swing. Never shorter than one attack cycle, so the stance does not flip between hits. A move order of yours shortens it to one attack cycle.",
        "Сколько стойка «Я атакую» держится после последнего приказа атаки или замаха. Не меньше одного цикла атаки, чтобы стойка не прыгала между ударами. Ваш приказ движения сокращает её до одного цикла атаки.")
    ui.st_manual_pause = L(G.stance:Slider("Manual stance press pauses auto stance, s", 0, 15, 5, "%d"), "Pause after manual cast, s", "Пауза после смены, с",
        "After you press Drunken Brawler yourself, the script leaves the stance alone for this long. 0 - no pause.",
        "После того как вы сами нажали Drunken Brawler, скрипт столько секунд не трогает стойку. 0 — без паузы.")
    ui.st_attacked = icon(combo(G.stance, "I am attacked", OPTS.stance, 2, "Under fire", "Меня бьют",
        "Stance while enemy heroes or a tower attack the hero.",
        "Стойка, когда героя атакуют вражеские герои или башня."), FA.shield)
    ui.st_run = icon(combo(G.stance, "Running, not attacking", OPTS.stance, 2, "Moving", "Бегу",
        "Stance while the hero is running and not attacking.",
        "Стойка, когда герой бежит и не атакует."), FA.bolt)
    ui.st_idle = icon(combo(G.stance, "Standing", OPTS.stance, 0, "Standing", "Стою",
        "Stance while the hero stands still.",
        "Стойка, когда герой стоит."), FA.clock)
    ui.st_tp = icon(combo(G.stance, "Teleporting", OPTS.stance, 2, "During TP", "При ТП",
        "Stance while the hero channels a Town Portal Scroll. Rules 'enemy ability on me' and 'Bloodthorn' stay above it.",
        "Стойка, пока герой читает свиток телепорта. Правила «Заклинание» и «Bloodthorn» остаются выше."), item_icon(TP_ITEM))

    -- ===== группа «Enemy Ability» =====
    ui.st_spell = icon(combo(G.react, "Enemy ability on me", OPTS.stance, 1, "Enemy cast", "Заклинание",
        "Stance when an enemy uses an ability on the hero. Top priority.",
        "Стойка, когда враг применяет по герою способность. Главный приоритет."), FA.bolt)
    local gear_react = gear(ui.st_spell, "Reaction settings", "На что реагировать")
    ui.st_react_magical = L(gear_react:Switch("React: magical damage", true), "Magical damage", "Магический урон")
    ui.st_react_physical = L(gear_react:Switch("React: physical damage", true), "Physical damage", "Физический урон")
    ui.st_react_pure = L(gear_react:Switch("React: pure damage", false), "Pure damage", "Чистый урон")
    ui.st_react_notype = L(gear_react:Switch("React: no damage type", false), "No damage type", "Без типа урона",
        "Abilities with no damage type in game data (most pure disables).",
        "Способности, у которых в данных игры нет типа урона (большинство чистых дизейблов).")
    ui.st_skillshots = L(gear_react:Switch("React to skillshots", true), "Skillshots", "Скиллшоты",
        "Treat a linear projectile flying along the hero's line as an ability used on the hero.",
        "Считать линейный снаряд, летящий по линии героя, способностью по герою.")
    ui.st_spell_hold = L(gear_react:Slider("Hold after ability, s", 0.5, 6.0, 2.5, "%.1f"), "Hold after cast, s", "После заклинания, с",
        "How many seconds to keep the stance after an ability was detected.",
        "Сколько секунд держать стойку после обнаруженной способности.")
    ui.st_bloodthorn = icon(combo(G.react, "Bloodthorn used on me", OPTS.stance, 1, "Bloodthorn", "Bloodthorn",
        "Stance while the Bloodthorn effect is on the hero (attacks never miss). Always applies, not only in a duel.",
        "Стойка, пока на герое висит эффект Bloodthorn (по герою попадают всегда). Действует всегда, не только в дуэли."), item_icon(BLOODTHORN_ITEM))

    -- ===== группа «Duel» =====
    ui.st_both = icon(combo(G.duel, "Duel (attacking and attacked)", OPTS.duel, 2, "Trading", "Размен",
        "With hit timing, enemy items determine defense between attacks. To keep defending even at impact, select As 'I am attacked'.",
        "В режиме смены к удару предметы врага определяют защиту между ударами. Чтобы защищаться и в момент удара, выбери второй вариант «Как меня атакуют»."), FA.users)
    ui.st_duel_pierce = combo(G.duel, "Duel: evasion is pierced", OPTS.stance, 1, "Evasion pierced", "Есть пробитие",
        "Stance in a duel when the attacker's chance to pierce evasion is at or above the threshold.",
        "Стойка в дуэли, когда шанс пробить уклонение у атакующего не ниже порога (уклонение Storm почти бесполезно).")
    ui.st_duel_normal = combo(G.duel, "Duel: evasion works", OPTS.stance, 2, "Evasion works", "Без пробития",
        "Stance in a duel when the chance to pierce evasion is below the threshold.",
        "Стойка в дуэли, когда шанс пробить уклонение ниже порога.")
    ui.st_pierce_min = L(G.duel:Slider("Pierce chance for 'pierced', %", 1, 100, 50, "%d"), "Pierce threshold, %", "Порог пробития, %",
        "Threshold. MKB — 80%, Javelin, Mjollnir and Maelstrom — 25% each. At 50% a lone Javelin or Mjollnir keeps Storm.",
        "Порог. MKB — 80%, Javelin, Mjollnir и Maelstrom — по 25%. При пороге 50% одиночные Javelin или Mjollnir оставляют Storm.")
    ui.st_pierce_items = L(icon_list(G.duel, "Evasion pierce sources", pierce_entries), "Evasion pierce sources", "Источники пробития уклонения",
        "Which attacker items count towards the chance to pierce evasion.",
        "Какие предметы атакующего учитывать при расчёте шанса пробить уклонение.")
end
