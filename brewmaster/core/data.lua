return function(ctx)

    local ORDER_ID = "brewmaster_script"            -- identifier наших приказов (виден в OnPrepareUnitOrders)
    local HERO_NAME = "npc_dota_hero_brewmaster"    -- npc_heroes.json
    local BREWLING_PREFIX = "npc_dota_brewmaster_"  -- npc_units.json: ..._earth_1, _storm_1, _fire_1, _void_1

    local AB = {                                    -- npc_abilities.json
        clap = "brewmaster_thunder_clap",           -- NO_TARGET, radius 400
        cinder = "brewmaster_cinder_brew",          -- POINT | AOE, cast range 950
        brawler = "brewmaster_drunken_brawler",     -- NO_TARGET | IMMEDIATE, стойки Earth/Storm/Fire
        courage = "brewmaster_liquid_courage",     -- UNIT_TARGET с Aghanim’s Shard, на себя или союзника
        split = "brewmaster_primal_split",          -- NO_TARGET, duration 16/20/24/24
        boulder = "brewmaster_earth_hurl_boulder",  -- UNIT_TARGET enemy, range 800 (стан)
        dispel = "brewmaster_storm_dispel_magic",   -- POINT | AOE, range 500
        cyclone = "brewmaster_storm_cyclone",       -- UNIT_TARGET enemy, range 600
        wind_walk = "brewmaster_storm_wind_walk",   -- NO_TARGET | IMMEDIATE
        pulse = "brewmaster_void_astral_pulse",     -- NO_TARGET, radius 500
        pull = "brewmaster_fire_pull",              -- UNIT_TARGET | VECTOR_TARGETING, team BOTH, range 150, pull 400/500/600/700
    }

    -- Запасные значения дальности из данных игры, если Ability.GetCastRange вернёт 0 [допущение]
    local RANGE = { cinder = 950, boulder = 800, cyclone = 600, dispel = 500, pulse = 500, blink = 1200, pull = 150 }
    local DISPEL_RADIUS = 600                       -- brewmaster_storm_dispel_magic.radius
    -- Версия 1.11, расчёт «успеют ли брюлинги сбить TP»: до Primal Split самих брюлингов и их способностей нет, поэтому
    -- времена берутся из данных игры: split_duration у brewmaster_primal_split, AbilityCastPoint у Hurl Boulder и
    -- Cyclone, AbilityChannelTime у item_tpscroll и tp_channel_time у item_travel_boots_2. react — период авто-реакций.
    local SPLIT = { delay = 0.6, boulder_point = 0.25, cyclone_point = 0.4, tp_channel = 3.0, tp_channel_bot2 = 2.0,
        bot2 = "item_travel_boots_2", react = 0.15,
        ww_fade = 0.6 }     -- brewmaster_storm_wind_walk.fade_time: через столько после каста наступает невидимость
    local BOULDER_SPEED = 800                       -- brewmaster_earth_hurl_boulder.speed (скорость полёта камня)
    local PULL_DISTANCE = { 400, 500, 600, 700 }    -- brewmaster_fire_pull.pull_distance по уровням
    local SPLIT_DURATION = { 16, 20, 24, 24 }       -- brewmaster_primal_split.duration по уровням

    local BLINKS = { "item_arcane_blink", "item_overwhelming_blink", "item_swift_blink", "item_blink" }
    local TP_ITEM = "item_tpscroll"                 -- items.json: CHANNELLED, AbilityChannelTime 3

    ---@class BrewItem
    ---@field label string                       имя в меню (название предмета, не переводится)
    ---@field names string[]                     внутренние имена (items.json), первое найденное используется
    ---@field kind "target"|"point"|"notarget"|"self"  AbilityBehavior из items.json; "self" — UNIT_TARGET по союзнику, кидаем на себя
    ---@field range number                       запасная дальность / дистанция срабатывания для notarget и self
    ---@field phase 1|2                          1 — до Cinder Brew/Thunder Clap, 2 — после
    ---@field default boolean                    включён ли по умолчанию
    ---@field disable? boolean                   не тратить, если цель уже оглушена/в хексе
    ---@field charges? boolean                   нужны заряды (ItemRequiresCharges)
    ---@field min_range? number                  не применять ближе этой дистанции
    ---@field after_spells? boolean              только когда Cinder Brew и Thunder Clap уже недоступны
    ---@field neutral? boolean                   нейтральный предмет (отдельный список в меню)
    ---@field hp_below? string                   имя слайдера в ui: применять, только если HP героя ниже порога, %
    ---@field hp_above? string                   имя слайдера в ui: применять, только если HP героя выше порога, %
    ---@field needs_spells? boolean              только пока есть на что тратить ману (Cinder Brew / Thunder Clap)
    ---@field stun_opt? boolean                  по оглушённой цели — только если отмечен в «Use on disabled target»
    ---@field no_root? boolean                   предмет-перемещение: не работает в корнях (ROOT_DISABLES)
    ---@field channel? number                    канальный предмет: столько секунд герой занят (AbilityChannelTime)
    ---@field interrupts? boolean                сбивает канальный каст цели (стан или хекс по данным предмета)

    ---@type BrewItem[]
    local ITEMS = {
        -- фаза 1: защита, дизейблы, усиление урона
        { label = "Black King Bar", names = { "item_black_king_bar" }, kind = "notarget", range = 700, phase = 1, default = false },
        { label = "Blade Mail", names = { "item_blade_mail" }, kind = "notarget", range = 700, phase = 1, default = false },
        { label = "Abyssal Blade", names = { "item_abyssal_blade" }, kind = "target", range = 175, phase = 1, default = true, disable = true, interrupts = true },   -- stun_duration
        { label = "Scythe of Vyse", names = { "item_sheepstick" }, kind = "target", range = 800, phase = 1, default = true, disable = true, interrupts = true },   -- sheep_duration
        { label = "Rod of Atos", names = { "item_rod_of_atos" }, kind = "target", range = 1100, phase = 1, default = true, disable = true },
        { label = "Gleipnir", names = { "item_gungir" }, kind = "point", range = 1100, phase = 1, default = true, disable = true },
        { label = "Orchid", names = { "item_orchid" }, kind = "target", range = 900, phase = 1, default = true, stun_opt = true },
        { label = "Bloodthorn", names = { "item_bloodthorn" }, kind = "target", range = 900, phase = 1, default = true, stun_opt = true },
        { label = "Nullifier", names = { "item_nullifier" }, kind = "target", range = 900, phase = 1, default = true },
        { label = "Heaven's Halberd", names = { "item_heavens_halberd" }, kind = "target", range = 500, phase = 1, default = true },
        { label = "Harpoon", names = { "item_harpoon" }, kind = "target", range = 700, phase = 1, default = true, min_range = 250 },
        { label = "Veil of Discord", names = { "item_veil_of_discord" }, kind = "notarget", range = 800, phase = 1, default = true },   -- debuff_radius 900
        -- фаза 2: после своих заклинаний
        { label = "Shiva's Guard", names = { "item_shivas_guard" }, kind = "notarget", range = 700, phase = 2, default = true },       -- blast_radius 840
        { label = "Dagon", names = { "item_dagon_5", "item_dagon_4", "item_dagon_3", "item_dagon_2", "item_dagon" }, kind = "target", range = 640, phase = 2, default = true },
        { label = "Spirit Vessel", names = { "item_spirit_vessel" }, kind = "target", range = 750, phase = 2, default = true, charges = true },
        { label = "Urn of Shadows", names = { "item_urn_of_shadows" }, kind = "target", range = 750, phase = 2, default = true, charges = true },
        { label = "Disperser", names = { "item_disperser" }, kind = "target", range = 600, phase = 2, default = true },
        { label = "Diffusal Blade", names = { "item_diffusal_blade" }, kind = "target", range = 600, phase = 2, default = true },
        { label = "Mask of Madness", names = { "item_mask_of_madness" }, kind = "notarget", range = 300, phase = 2, default = false, after_spells = true },

        -- Версия 1.4: предметы из списков встроенного скрипта (gui.json чита: Items Usage). Тип и дальность — из
        -- items.json (снимок 2026-11-18), включённость по умолчанию — как во встроенном, кроме канальных (выключены:
        -- двухсекундный канал посреди комбо ближнего боя — спорное решение, включается вручную).
        { label = "Satanic", names = { "item_satanic" }, kind = "notarget", range = 700, phase = 1, default = true, hp_below = "cond_satanic" },
        { label = "Bloodstone", names = { "item_bloodstone" }, kind = "notarget", range = 900, phase = 1, default = true, hp_below = "cond_bloodstone" },
        { label = "Soul Ring", names = { "item_soul_ring" }, kind = "notarget", range = 1500, phase = 1, default = true, hp_above = "cond_soul_ring", needs_spells = true },
        { label = "Mjollnir (static on self)", names = { "item_mjollnir" }, kind = "self", range = 600, phase = 1, default = true },       -- team FRIENDLY, range 800
        { label = "Phase Boots", names = { "item_phase_boots" }, kind = "notarget", range = 1500, phase = 1, default = true, min_range = 250 },
        { label = "Fallen Sky", names = { "item_fallen_sky" }, kind = "point", range = 1200, phase = 1, default = true, disable = true, no_root = true, min_range = 300 },
        { label = "Ethereal Blade", names = { "item_ethereal_blade" }, kind = "target", range = 800, phase = 1, default = false },         -- цель становится неуязвимой к атакам
        { label = "Skypiercer", names = { "item_skypiercer" }, kind = "target", range = 500, phase = 1, default = true },
        { label = "Manta Style", names = { "item_manta" }, kind = "notarget", range = 350, phase = 2, default = true },
        { label = "Blood Grenade", names = { "item_blood_grenade" }, kind = "point", range = 900, phase = 2, default = true },
        { label = "Bloodslinger", names = { "item_bloodslinger" }, kind = "point", range = 1200, phase = 2, default = true },
        { label = "Meteor Hammer", names = { "item_meteor_hammer" }, kind = "point", range = 600, phase = 2, default = false, channel = 2 },
        { label = "Starforge", names = { "item_starforge" }, kind = "point", range = 600, phase = 2, default = false, channel = 2 },

        -- Нейтральные предметы (список встроенного: Neutral Items). Что делает каждый, данные игры не описывают —
        -- известны только тип применения и дальность, поэтому правило общее: цель рядом → применить.
        { label = "Brick", names = { "item_brick" }, kind = "target", range = 600, phase = 1, default = true, neutral = true },
        { label = "Crippling Crossbow", names = { "item_crippling_crossbow" }, kind = "target", range = 700, phase = 1, default = true, neutral = true },
        { label = "Ash Legion Shield", names = { "item_ash_legion_shield" }, kind = "notarget", range = 700, phase = 1, default = true, neutral = true },   -- block_radius 800
        { label = "Minotaur Horn", names = { "item_minotaur_horn" }, kind = "notarget", range = 600, phase = 1, default = true, neutral = true },
        { label = "Jidi Pollen Bag", names = { "item_jidi_pollen_bag" }, kind = "notarget", range = 800, phase = 1, default = true, neutral = true },       -- debuff_radius 900
        { label = "Kobold Cup", names = { "item_kobold_cup" }, kind = "notarget", range = 900, phase = 1, default = true, neutral = true },                 -- buff_radius 1000
        { label = "Polliwog Charm (on self)", names = { "item_polliwog_charm" }, kind = "self", range = 900, phase = 1, default = true, neutral = true },   -- team FRIENDLY
        { label = "Heavy Blade", names = { "item_heavy_blade" }, kind = "point", range = 700, phase = 2, default = true, neutral = true },                  -- radius 300, team BOTH
        { label = "Demonicon", names = { "item_demonicon" }, kind = "notarget", range = 900, phase = 2, default = true, neutral = true },
        { label = "Riftshadow Prism", names = { "item_riftshadow_prism" }, kind = "notarget", range = 900, phase = 2, default = true, neutral = true },
        { label = "Idol of Screeauk", names = { "item_idol_of_screeauk" }, kind = "notarget", range = 600, phase = 2, default = false, neutral = true },
    }

    -- Командные предметы (встроенный: Support Settings → «Use if Teammates»). Радиусы — items.json: heal_radius /
    -- barrier_radius / aura_radius / radius = 1200. default — сколько союзных героев (считая себя) должно быть в радиусе;
    -- 0 — не использовать. heal — лечащий предмет: нужен ещё и раненый союзник.
    ---@type {label: string, name: string, radius: number, default: integer, heal?: boolean}[]
    local TEAM_ITEMS = {
        { label = "Mekansm", name = "item_mekansm", radius = 1200, default = 3, heal = true },
        { label = "Guardian Greaves", name = "item_guardian_greaves", radius = 1200, default = 3, heal = true },
        { label = "Pipe of Insight", name = "item_pipe", radius = 1200, default = 3 },
        { label = "Crimson Guard", name = "item_crimson_guard", radius = 1200, default = 3 },
        { label = "Boots of Bearing", name = "item_boots_of_bearing", radius = 1200, default = 3 },
        { label = "Drum of Endurance", name = "item_ancient_janggo", radius = 1200, default = 0 },
    }

    -- brewmaster_thunder_clap.damage по уровням (npc_abilities.json), тип урона — магический. Для килл-стила.
    local CLAP_DAMAGE = { 80, 160, 240, 320 }

    -- Источники пробивания уклонения у атакующего (для выбора стойки в дуэли) и шанс каждого в процентах.
    --   group "pierce"    — пассивный шанс пробить уклонение: items.json, значение bonus_chance (MKB 80, Javelin 25;
    --                       в снимке от 2026-11-18 у item_javelin стоит IsObsolete = 1, запись оставлена на случай,
    --                       если предмет всё же встретится);
    --   group "lightning" — атака с цепной молнией проходит сквозь уклонение: items.json, chain_chance 25
    --                       (про Mjollnir — со слов пользователя; у Maelstrom в данных та же механика и то же число).
    -- Внутри группы берётся наибольший шанс, группы складываются как независимые события.
    ---@type {label: string, name: string, chance: number, group: "pierce"|"lightning"}[]
    local PIERCE_ITEMS = {
        { label = "Monkey King Bar (80%)", name = "item_monkey_king_bar", chance = 80, group = "pierce" },
        { label = "Javelin (25%)", name = "item_javelin", chance = 25, group = "pierce" },
        { label = "Mjollnir (25%)", name = "item_mjollnir", chance = 25, group = "lightning" },
        { label = "Maelstrom (25%)", name = "item_maelstrom", chance = 25, group = "lightning" },
    }
    -- Bloodthorn — отдельное правило стоек, а не источник из списка выше: пока на герое висит дебафф от
    -- item_bloodthorn, атаки по нему попадают всегда (со слов пользователя), поэтому стойка — всегда Earth,
    -- даже если герой не отвечает на атаки.
    local BLOODTHORN_ITEM = "item_bloodthorn"

    local MS = Enum.ModifierState
    local STANCE = Enum.DrunkenBrawlerState
    local DMG = Enum.DamageTypes
    local ENEMY = Enum.TeamType.TEAM_ENEMY
    local FRIEND = Enum.TeamType.TEAM_FRIEND
    -- Клавиша по умолчанию для Bind. В доке второй аргумент помечен необязательным, но чит без него падает при
    -- загрузке скрипта (проверено в игре 2026-12-08: «stack index 3, expected number, received no value»).
    local NO_KEY = Enum.ButtonCode.KEY_NONE

    ctx.ORDER_ID = ORDER_ID
    ctx.HERO_NAME = HERO_NAME
    ctx.BREWLING_PREFIX = BREWLING_PREFIX
    ctx.AB = AB
    ctx.RANGE = RANGE
    ctx.DISPEL_RADIUS = DISPEL_RADIUS
    ctx.SPLIT = SPLIT
    ctx.BOULDER_SPEED = BOULDER_SPEED
    ctx.PULL_DISTANCE = PULL_DISTANCE
    ctx.SPLIT_DURATION = SPLIT_DURATION
    ctx.BLINKS = BLINKS
    ctx.TP_ITEM = TP_ITEM
    ctx.ITEMS = ITEMS
    ctx.TEAM_ITEMS = TEAM_ITEMS
    ctx.CLAP_DAMAGE = CLAP_DAMAGE
    ctx.PIERCE_ITEMS = PIERCE_ITEMS
    ctx.BLOODTHORN_ITEM = BLOODTHORN_ITEM
    ctx.MS = MS
    ctx.STANCE = STANCE
    ctx.DMG = DMG
    ctx.ENEMY = ENEMY
    ctx.FRIEND = FRIEND
    ctx.NO_KEY = NO_KEY
end
