return function(ctx)
    local ORDER_ID, MS, ui, state = ctx.ORDER_ID, ctx.MS, ctx.ui, ctx.state
    local log_line, order_done = ctx.log_line, ctx.order_done

    -- ===== Hit & Run (версия 1.10) =====
    -- Цикл атаки: замах → удар (через hr_point после начала замаха) → остаток анимации и ожидание следующей атаки
    -- (всего NPC.GetSecondsPerAttack). После удара остаток анимации можно прервать шагом, а к моменту готовности атаки
    -- снова приказать атаку. Начало замаха сообщает событие анимации (OnUnitAnimation) или, запасным способом, смена
    -- активности героя на атаку (HR.poll, каждый тик).
    -- rate и point — AttackRate и AttackAnimationPoint у npc_dota_hero_brewmaster в npc_heroes.json.
    local HR = { rate = 1.7, point = 0.35 }
    do
        local GA = Enum.GameActivity
        -- [допущение] активности замаха: обычная атака, её второй вариант и «attack event». Какой из них игра проигрывает
        -- удары Brewmaster, нет ни в доке, ни в данных игры; первая анимация героя каждого вида пишется в журнал.
        ---@type table<number, boolean>
        local SWING = { [GA.ACT_DOTA_ATTACK] = true, [GA.ACT_DOTA_ATTACK2] = true, [GA.ACT_DOTA_ATTACK_EVENT] = true }
        local REPEAT_MOVE = 0.25      -- повторный приказ движения — не раньше, и только если точка сместилась на 40

        ---Секунд на одну атаку; nil — API не отдал осмысленного числа (тогда шагов нет).
        ---@param hero CHero
        ---@return number?
        local function attack_cycle(hero)
            local cycle = NPC.GetSecondsPerAttack(hero, false)
            if type(cycle) == "number" and cycle > 0.1 and cycle < 6.0 then return cycle end
            return nil
        end

        ---Герой атакует: замах или приказ атаки (версия 1.18). С этого момента авто-стойка держит «я атакую» столько,
        ---сколько задано в меню, но не меньше цикла атаки с запасом: иначе стойка сбрасывалась между ударами (журнал
        ---2026-12-09: «Огонь» включался на замахе и выключался за 0.1 с до следующего).
        ---@param hero CHero
        ---@param t number
        function HR.attacking(hero, t)
            if ui.st_timed:Get() then return end
            local cycle = attack_cycle(hero) or 0.0
            state.attacking_until = math.max(state.attacking_until, t + math.max(ui.st_attack_hold:Get(), cycle + 0.4))
        end

        ---Игрок сам увёл героя приказом движения (версия 1.18): «я атакую» остаётся не дольше одного цикла атаки —
        ---этого хватает на шаг между ударами, а при отходе стойка «бегу» включается без долгого ожидания.
        ---@param hero CHero
        ---@param t number
        function HR.moving(hero, t)
            if ui.st_timed:Get() then
                state.stance_swing = nil
                return
            end
            state.attacking_until = math.min(state.attacking_until, t + (attack_cycle(hero) or 1.0) + 0.3)
        end

        ---Через сколько секунд после начала замаха наносится удар и откуда взято значение.
        ---@param hero CHero
        ---@param cycle number?
        ---@param castpoint any     поле castpoint события анимации; nil — события не было
        ---@return number point
        ---@return string source
        local function hit_point(hero, cycle, castpoint)
            local base = NPC.GetAttackAnimPoint(hero)
            if type(base) ~= "number" or base <= 0 or base > 2.0 then base = HR.point end
            local scale = cycle and cycle / HR.rate or 1.0     -- 100 / скорость атаки, пока базовое время атаки не менялось
            -- castpoint события принимаем, только если он правдоподобен: от половины расчётного до длины цикла атаки
            if type(castpoint) == "number" and castpoint >= 0.03 and castpoint >= base * scale * 0.5
                and castpoint <= math.max(cycle or 2.0, base) then
                return castpoint, "event"
            end
            -- С запасом: [допущение] GetAttackAnimPoint — базовая точка атаки без поправки на скорость. При скорости
            -- атаки выше 100 настоящий удар раньше неё (шаг немного запоздает), при замедлении — пропорционально позже.
            return base * math.max(scale, 1.0), "data"
        end

        ---Запас на доставку приказа. В демо сетевой канал может отсутствовать.
        ---@return number
        local function latency()
            if NetChannel and NetChannel.GetAvgLatency then
                local ok, value = pcall(NetChannel.GetAvgLatency)
                if ok and type(value) == "number" and value > 0 then return math.min(value, 0.2) end
            end
            return 0
        end

        ---Начало отсчёта берём из реального замаха. Клик по далёкой цели лишь задаёт маршрут.
        ---@param hero CHero
        ---@param t number
        ---@param castpoint number?
        ---@param source string
        local function time_stance(hero, t, castpoint, source)
            if not ui.st_timed:Get() or not ui.st_enabled:Get() or state.split_active
                or t < state.stance_manual_until or t < state.split_cast_until then return end
            local cycle = attack_cycle(hero) or HR.rate
            local old = state.stance_swing
            -- На один удар приходят и событие, и смена активности, и IsAttacking.
            -- Уточняем прогноз по событию, не сдвигая начало замаха вперёд.
            if old and t - old.start < math.min(0.15, cycle * 0.5) then
                if source ~= "event" or old.source == "event" or old.committed then return end
                t = old.start
            end
            local base = NPC.GetAttackAnimPoint(hero)
            if type(base) ~= "number" or base <= 0 or base > 2 then base = HR.point end
            -- Для смены стойки нужна точка удара с учётом скорости. Hit & Run оставляет
            -- собственную консервативную оценку, чтобы шаг не оборвал атаку.
            local point = base * cycle / HR.rate
            if type(castpoint) == "number" and castpoint >= 0.025 and castpoint <= math.min(1, cycle) then
                point = castpoint
            end
            local tick = GlobalVars and GlobalVars.GetIntervalPerTick and GlobalVars.GetIntervalPerTick()
            if type(tick) ~= "number" or tick < 0.005 or tick > 0.1 then tick = 1 / 30 end
            local net = latency()
            local lead = net + tick + ui.st_margin:Get() / 1000
            if point <= net + 2 * tick then lead = point end
            state.stance_swing = {
                start = t, hit = t + point, lead = lead, finish = t + point + tick,
                cycle_end = t + cycle + tick, tick = tick, source = source, committed = false,
            }
        end

        ---Начался новый замах героя.
        ---@param hero CHero
        ---@param t number
        ---@param castpoint any
        ---@param source string     "event" — событие анимации, "poll" — смена активности
        function HR.swing(hero, t, castpoint, source)
            time_stance(hero, t, castpoint, source)
            local cycle = attack_cycle(hero)
            local point, from = hit_point(hero, cycle, castpoint)
            state.hr_start, state.hr_point, state.hr_moved = t, point, false
            local line = string.format("hit&run swing: via %s, hit in %.2f (%s), castpoint %s, cycle %s", source, point, from,
                type(castpoint) == "number" and string.format("%.2f", castpoint) or "-", cycle and string.format("%.2f", cycle) or "-")
            if line ~= state.hr_line or t - state.hr_logged > 5.0 then      -- одинаковая строка — не чаще раза в 5 секунд
                state.hr_line, state.hr_logged = line, t
                log_line(string.format("%s, %.1f", line, t))
            end
        end

        ---Событие анимации юнита (из OnUnitAnimation): замах героя.
        ---@param data table
        ---@param hero CHero
        function HR.animation(data, hero)
            if data.unit ~= hero then return end
            local act = data.activity
            if type(act) ~= "number" then return end
            local t = GameRules.GetGameTime()
            if not state.hr_seen[act] then      -- по этим строкам в журнале видно, что именно присылает чит
                state.hr_seen[act] = true
                log_line(string.format("hero animation: activity=%s, castpoint=%s, rate=%s, sequence=%s, %.1f", tostring(act),
                    tostring(data.castpoint), tostring(data.playbackRate), tostring(data.sequenceName), t))
            end
            if SWING[act] then
                HR.swing(hero, t, data.castpoint, "event")
            elseif act == Enum.GameActivity.ACT_DOTA_RUN or act == Enum.GameActivity.ACT_DOTA_IDLE then
                local swing = state.stance_swing
                if swing and t < swing.hit then state.stance_swing = nil end
            end
        end

        ---Опрос активности героя (каждый тик): запасной способ заметить замах, если событие анимации не пришло.
        ---@param hero CHero
        ---@param t number
        function HR.poll(hero, t)
            local act = NPC.GetActivity(hero)
            if ui.st_timed:Get() and ui.st_enabled:Get() then
                local attacking = NPC.IsAttacking(hero)
                local swing = state.stance_swing
                if swing and t >= swing.cycle_end then
                    state.stance_swing = nil
                    -- Запасной вариант, если оба флага не сбросились между автоатаками.
                    -- Восстанавливаем цикл только при одновременном подтверждении обоих.
                    if attacking and SWING[act] and state.stance_swinging then
                        time_stance(hero, math.max(t - swing.tick, swing.cycle_end - swing.tick), nil, "poll")
                    end
                elseif swing and swing.source ~= "event" and t < swing.hit and not attacking and not SWING[act] then
                    state.stance_swing = nil
                end
                if attacking and not state.stance_swinging and not SWING[act] then
                    time_stance(hero, t, nil, "flag")
                end
                state.stance_swinging = attacking
            end
            if act == state.hr_act then return end
            state.hr_act = act
            -- событие анимации о том же замахе приходит раньше опроса; 0.15 с заведомо меньше цикла атаки
            if act and SWING[act] and t - state.hr_start > 0.15 then HR.swing(hero, t, nil, "poll") end
        end

        ---Приказ движения героя. Повтор после того же удара — не раньше REPEAT_MOVE и только если точка сместилась.
        ---@param hero CHero
        ---@param destination Vector
        ---@param t number
        ---@param why string        причина для журнала и строки «источник приказа»
        ---@param hold number       сколько секунд после шага герой ещё считается атакующим (для авто-стойки)
        local function step_to(hero, destination, t, why, hold)
            local last = state.hr_move_pos
            if state.hr_moved and last and (t - state.hr_move_time < REPEAT_MOVE or last:Distance2D(destination) < 40) then return end
            state.reason = why
            NPC.MoveTo(hero, destination, false, false, false, false, ORDER_ID, true)
            state.hr_moved, state.hr_move_time, state.hr_move_pos = true, t, destination
            -- шаг между ударами — всё ещё бой: авто-стойка не должна решить, что герой «бежит и не бьёт»
            if not ui.st_timed:Get() then state.attacking_until = math.max(state.attacking_until, t + hold) end
            order_done(t)
        end

        ---Куда шагать: к курсору или к цели; nil — шаг короче минимального, не нужен.
        ---@param to_cursor boolean
        ---@param my_pos Vector
        ---@param target_pos Vector
        ---@param dist number
        ---@param reach number      дальность атаки героя между центрами: дальность + радиусы моделей героя и цели
        ---@return Vector?
        local function step_destination(to_cursor, my_pos, target_pos, dist, reach)
            local min_move = math.max(ui.hr_min_move:Get(), 1)
            if to_cursor then
                local cursor = Input.GetWorldCursorPos()
                if my_pos:Distance2D(cursor) >= min_move then return cursor end
                return nil
            end
            -- к врагу: подойти так, чтобы цель оказалась на «запас дальности» глубже края дальности атаки
            local need = dist - math.max(reach - ui.hr_keep:Get(), 0)
            if need >= min_move then return my_pos:Extend2D(target_pos, need) end
            return nil
        end

        ---Атака цели с шагами между ударами (комбо вызывает её перед обычным приказом атаки).
        ---true — модуль сам решил, что делать в этом тике (в том числе «ничего»); false — начало замаха неизвестно,
        ---шаг не нужен или пора бить: действует обычное правило приказа атаки.
        ---@param hero CHero
        ---@param target CHero
        ---@param t number
        ---@param my_pos Vector
        ---@param target_pos Vector
        ---@param dist number
        ---@param same_target boolean   последний приказ атаки был по этой же цели
        ---@return boolean
        function HR.step(hero, target, t, my_pos, target_pos, dist, same_target)
            local reach = NPC.GetAttackRange(hero) + NPC.GetAttackRangeBonus(hero) + NPC.GetHullRadius(hero) + NPC.GetHullRadius(target)
            -- герой обезоружен или цель нельзя атаковать: вместо приказа атаки — движение по настройке
            if NPC.HasState(hero, MS.MODIFIER_STATE_DISARMED) or NPC.HasState(target, MS.MODIFIER_STATE_ATTACK_IMMUNE) then
                local mode = ui.hr_cant:Get()
                if mode ~= 2 then
                    local destination = step_destination(mode == 1, my_pos, target_pos, dist, reach)
                    if destination then step_to(hero, destination, t, "cant_attack", 0.0) end
                end
                return true
            end
            if not same_target then return false end
            local cycle = attack_cycle(hero)
            local elapsed = t - state.hr_start
            if not cycle or state.hr_start <= 0 or elapsed < 0 then return false end      -- начало замаха неизвестно
            if elapsed < state.hr_point + ui.hr_delay:Get() / 1000 then return true end      -- замах: удар ещё не нанесён
            -- Пора бить снова? Приказ атаки нужен раньше конца цикла на время разворота к цели и возврата в дальность.
            local turn = NPC.GetTimeToFace(hero, target)
            if type(turn) ~= "number" or turn < 0 then turn = 0.0 end
            local speed = NPC.GetMoveSpeed(hero)
            if type(speed) ~= "number" or speed < 100 then speed = 100.0 end
            local lead = math.min(turn, 0.6) + 0.05 + math.max(dist - reach, 0) / speed
            -- пора (или замах был давно): после шага приказ атаки отдаст обычное правило (hr_moved)
            if elapsed >= cycle - lead then return false end
            local destination = step_destination(ui.hr_style:Get() == 1, my_pos, target_pos, dist, reach)
            if destination then step_to(hero, destination, t, "hit_run", cycle) end
            return state.hr_moved
        end
    end

    ctx.HR = HR
end
