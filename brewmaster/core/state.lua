return function(ctx)
    local STEPS = ctx.STEPS

    ---@class Brewling
    ---@field npc CNPC
    ---@field kind "earth"|"storm"|"fire"|"void"|"unknown"
    ---@field index integer

    ---@class OwnedItem
    ---@field def BrewItem
    ---@field item CItem

    local state = {
        reason = "?",  -- текущий источник приказа, общий для логики героя и панд
        ---@type CHero?
        hero = nil,
        ---@type CHero?
        target = nil,
        next_order = 0.0,        -- раньше этого времени приказов не отдаём
        busy_until = 0.0,        -- герой в касте — не перебивать атакой
        attack_index = -1,       -- по кому последний раз отдан приказ атаки героем
        attack_time = 0.0,
        clap_step_deadline = 0.0, -- до этого времени можно подшагивать ради Thunder Clap (0 — подшаг не начат)
        courage_next = 0.0,     -- поиск союзника не чаще 10 раз в секунду
        em_next = 0.0,           -- следующая проверка аварийного Primal Split
        em_dodge_until = 0.0,    -- до этого времени в героя летит снаряд способности, от которого можно уйти ультой
        ---@type OwnedItem[]
        inventory = {},          -- предметы из ITEMS, которые есть у героя и включены в меню
        ---@type CItem?
        blink = nil,
        inventory_next = 0.0,    -- следующее обновление кэша инвентаря
        ---@type Brewling[]
        brewlings = {},
        next_scan = 0.0,
        split_active = false,
        ---@type Brewling?
        escape_carrier = nil,
        split_end = 0.0,
        ---@type table<integer, number>
        unit_next = {},          -- индекс брюлинга -> время следующего приказа
        ---@type table<integer, {index: integer, time: number}>
        unit_attack = {},
        ---@type table<integer, number>
        unit_micro = {},         -- индекс брюлинга -> время следующей проверки микроконтроля
        ---@type table<integer, number>
        unit_kite = {},          -- индекс брюлинга -> время последнего шага назад (Storm)
        ---@type table<integer, number>
        unit_aggro = {},         -- индекс брюлинга -> до какого времени не повторять переагр башни
        ---@type table<integer, integer>
        unit_aggro_tries = {},   -- индекс брюлинга -> сколько приказов переагра подряд не увели башню
        ---@type table<integer, number>
        interrupt_pending = {},  -- индекс врага -> до какого времени по нему уже летит сбивающий каст
        focus_next = 0.0,        -- следующий пересчёт «самого слабого врага»
        reserve_next = 0.0,      -- следующая проверка «беречь ли камень»
        reserve_flag = false,
        react_next = 0.0,        -- следующая проверка авто-реакций брюлингов
        threat_next = 0.0,       -- следующий опрос «кто меня атакует / кастует в меня»
        bloodthorn_next = 0.0,   -- следующий опрос модификаторов героя на эффект Bloodthorn
        spell_until = 0.0,       -- до этого времени считаем, что по герою применили способность
        attacked_until = 0.0,    -- ... что героя атакуют
        pierce_until = 0.0,      -- до этого времени действует pierce_chance
        pierce_chance = 0.0,     -- наибольший шанс пробить уклонение среди недавно атаковавших, %
        bloodthorn_until = 0.0,  -- до этого времени на герое висит эффект Bloodthorn
        attacking_until = 0.0,   -- ... что герой атакует сам
        ---@type Enum.DrunkenBrawlerState?
        stance_want = nil,
        ---@type {start:number, hit:number, lead:number, finish:number, cycle_end:number, tick:number, source:string, committed:boolean}?
        stance_swing = nil,
        stance_swinging = false,
        stance_spell_urgent = 0.0,
        ---@type Enum.DrunkenBrawlerState?
        stance_expected = nil,
        stance_check = 0.0,
        stance_tries = 0,
        stance_next = 0.0,
        stance_retry = 0.0,
        -- версия 1.4
        escape_on = false,       -- режим побега включён клавишей-переключателем
        ---@type table<string, boolean>
        key_prev = {},           -- имя бинда в ui -> была ли клавиша зажата на прошлом тике (свой фронт нажатия)
        ---@type table<string, number>
        manual = {},             -- вид ручного каста брюлинга -> до какого времени ждём возможности его отдать
        team_next = 0.0,         -- следующая проверка командных предметов
        ks_next = 0.0,           -- следующая проверка килл-стила
        tp_next = 0.0,           -- следующий опрос «герой читает свиток телепорта»
        tp_flag = false,
        ---@type table<string, boolean>
        broken = {},             -- модули, отключённые после ошибки (см. guarded)
        -- версия 1.8: источник приказа
        ---@type string?
        own_reason = nil,        -- какой модуль скрипта отдал последний приказ
        own_time = 0.0,
        ---@type integer?
        other_order = nil,       -- последний приказ не от скрипта: тип (Enum.UnitOrder), подпись, способность
        other_id = "",
        other_ability = "",
        other_time = 0.0,
        other_line = "",         -- последняя строка о чужом приказе в журнале и когда она записана
        other_logged = 0.0,
        -- версия 1.9: порядок комбо
        ---@type string[]
        order = STEPS.order,     -- шаги комбо в порядке списка «Combo order»
        order_line = "",         -- тот же порядок строкой: по ней видно, что его поменяли
        order_next = 0.0,        -- следующее чтение порядка из меню
        order_notice = 0.0,      -- до этого времени новый порядок показывается на экране
        -- версия 1.10: Hit & Run
        hr_start = 0.0,          -- когда начался последний замах героя (0 — неизвестно)
        hr_point = 0.0,          -- через сколько секунд после начала замаха наносится удар
        ---@type integer?
        hr_act = nil,            -- активность героя на прошлом тике (NPC.GetActivity)
        hr_moved = false,        -- после удара отдан приказ движения: атаку нужно приказать заново
        hr_move_time = 0.0,
        ---@type Vector?
        hr_move_pos = nil,       -- куда был последний шаг
        ---@type table<number, boolean>
        hr_seen = {},            -- активности анимаций героя, уже записанные в журнал
        hr_line = "",            -- последняя строка о замахе в журнале и когда она записана
        hr_logged = 0.0,
        -- версия 1.11: быстрые стойки
        ---@type table<integer, integer>
        stance_after = {},       -- стойка -> стойка после одного нажатия Drunken Brawler (узнаётся по ходу матча)
        ---@type integer?
        stance_from = nil,       -- из какой стойки отдано одиночное нажатие: ждём, во что она превратится
        ---@type integer?
        stance_burst = nil,      -- отдано двойное нажатие; значение — стойка после первого из двух
        stance_burst_fail = 0,   -- сколько раз из двух нажатий сработало одно (2 — двойное нажатие отключено)
        ---@type integer?
        stance_owed = nil,       -- второе нажатие перенесено на следующий тик; значение — нужная стойка
        stance_notice = 0.0,     -- до этого времени на экране «Авто-стойка: ВКЛ/ВЫКЛ»
        -- версия 1.11: призванные, сплит ради TP
        summons_next = 0.0,      -- следующий поиск вражеских призванных существ
        tps_next = 0.0,          -- следующая проверка «враг телепортируется»
        tps_logged = 0.0,        -- когда в журнал последний раз писалось «не успеваем»
        fast_scan_until = 0.0,   -- после своего Primal Split брюлингов ищем 10 раз в секунду
        ---@type table<integer, number>
        attacked_recent = {},    -- индекс вражеского героя -> когда по нему последний раз отдан приказ атаки
        ---@type table<integer, number>
        linkens_pop = {},        -- версия 1.12: индекс врага -> когда Cyclone, брошенный в его Linken's Sphere, будет поглощён
        -- версия 1.13
        ---@type {pos: Vector, time: number}[]
        coil_centers = {},       -- центры Dream Coil, записанные при появлении катушки
        coil_logged = 0.0,       -- когда в журнал последний раз писалось «не тяну»
        split_cast_until = 0.0,  -- до этого времени идёт замах Primal Split и превращение: стойку не трогаем
        ---@type table<integer, {attack_at: number, give_up: number, ordered: number?, moved: boolean?}>
        wind_walk = {},          -- версия 1.14: индекс Storm -> удар из Wind Walk (когда атаковать, когда бросить ждать)
        -- версия 1.15: проверка Fire Pull и сейв союзника
        ---@type table?
        pull_watch = nil,        -- последний свой Fire Pull: ждём каста и смотрим, куда уехала цель
        ---@type table<integer, boolean>
        ---@type integer?
        pull_good = nil,         -- формат, после которого цель уехала куда задано
        ---@type integer?
        pull_format = nil,       -- формат, выбранный автоподбором, если меню запись не приняло
        pull_setting = false,    -- автоподбор сейчас сам пишет формат в меню
        ---@type table<integer, number>
        saved = {},              -- индекс союзника -> до какого времени его не спасаем повторно
        save_next = 0.0,         -- следующая проверка «кого спасать»
        -- версия 1.16
        ---@type {pos: Vector, radius: number, lands: number, name: string}[]
        strikes = {},            -- отложенные удары врага по области: где, какой радиус, когда сработает
        ---@type table<integer, {name: string, time: number}>
        cast_seen = {},          -- индекс врага -> долгий замах, который у него идёт, и когда он замечен
        -- версия 1.18
        ---@type string?
        act = nil,               -- что именно приказано (юнит, способность, цель): попадает в строку журнала о приказе
        ---@type table<integer, string>
        wait_why = {},           -- индекс брюлинга -> почему он пока не применяет способность по цели комбо (для журнала)
        ---@type number?
        pull_wait = nil,         -- с какого времени Fire Pull ждёт, пока спам-фильтр чита пропустит два приказа за тик
        pull_hold = 0.0,         -- до этого времени рывок по цели комбо не приказываем: приказы не становились кастом
        stance_manual_until = 0.0,   -- до этого времени авто-стойку не трогаем: игрок сам нажал Drunken Brawler
        -- версия 1.19
        ---@type {pos: Vector, time: number, caster: CNPC}?
        chrono = nil,            -- последний вражеский Chronosphere: центр купола, когда появился и кто поставил
        chrono_next = 0.0,       -- следующая проверка «союзник в куполе»
        storm_busy_until = 0.0,  -- до этого времени Storm идёт поднимать Void: комбо его не трогает
    }

    local function reset_state()
        state.hero, state.target = nil, nil
        state.next_order, state.busy_until, state.courage_next = 0.0, 0.0, 0.0
        state.attack_index, state.attack_time = -1, 0.0
        state.clap_step_deadline, state.em_next, state.em_dodge_until = 0.0, 0.0, 0.0
        state.inventory, state.blink, state.inventory_next = {}, nil, 0.0
        state.brewlings, state.next_scan = {}, 0.0
        state.split_active, state.split_end, state.escape_carrier = false, 0.0, nil
        state.unit_next, state.unit_attack = {}, {}
        state.unit_micro, state.unit_kite, state.interrupt_pending = {}, {}, {}
        state.unit_aggro, state.unit_aggro_tries = {}, {}
        state.focus_next, state.reserve_next, state.reserve_flag = 0.0, 0.0, false
        state.react_next, state.threat_next, state.bloodthorn_next = 0.0, 0.0, 0.0
        state.spell_until, state.attacked_until, state.attacking_until = 0.0, 0.0, 0.0
        state.pierce_until, state.pierce_chance, state.bloodthorn_until = 0.0, 0.0, 0.0
        state.stance_want, state.stance_tries = nil, 0
        state.stance_swing, state.stance_swinging, state.stance_spell_urgent = nil, false, 0.0
        state.stance_expected, state.stance_check = nil, 0.0
        state.stance_next, state.stance_retry = 0.0, 0.0
        state.escape_on, state.key_prev, state.manual = false, {}, {}
        state.team_next, state.ks_next, state.tp_next, state.tp_flag = 0.0, 0.0, 0.0, false
        state.broken = {}
        state.own_reason, state.own_time = nil, 0.0
        state.other_order, state.other_id, state.other_ability, state.other_time = nil, "", "", 0.0
        state.other_line, state.other_logged = "", 0.0
        state.order, state.order_line, state.order_next, state.order_notice = STEPS.order, "", 0.0, 0.0
        state.hr_start, state.hr_point, state.hr_act, state.hr_moved = 0.0, 0.0, nil, false
        state.hr_move_time, state.hr_move_pos, state.hr_seen = 0.0, nil, {}
        state.hr_line, state.hr_logged = "", 0.0
        state.stance_after, state.stance_from, state.stance_burst, state.stance_burst_fail = {}, nil, nil, 0
        state.stance_owed, state.stance_notice = nil, 0.0
        state.summons_next, state.tps_next, state.tps_logged, state.fast_scan_until = 0.0, 0.0, 0.0, 0.0
        state.attacked_recent, state.linkens_pop = {}, {}
        state.coil_centers, state.coil_logged, state.split_cast_until = {}, 0.0, 0.0
        state.wind_walk = {}
        state.pull_watch, state.pull_good, state.pull_format, state.pull_setting = nil, nil, nil, false
        state.saved, state.save_next = {}, 0.0
        state.strikes, state.cast_seen = {}, {}
        state.act, state.wait_why, state.pull_wait = nil, {}, nil
        state.pull_hold, state.stance_manual_until = 0.0, 0.0
        state.chrono, state.chrono_next, state.storm_busy_until = nil, 0.0, 0.0
    end

    ctx.state = state
    ctx.reset_state = reset_state
end
