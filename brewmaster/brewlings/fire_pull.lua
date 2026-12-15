return function(ctx)
    local ORDER_ID, FRIEND, ui, state = ctx.ORDER_ID, ctx.FRIEND, ctx.ui, ctx.state
    local log_line, is_brewling_name, brewling_cast_done = ctx.log_line, ctx.is_brewling_name, ctx.brewling_cast_done

    ---Fire Pull: приказ с векторным наведением — в одном месте и с записью в журнал (версия 1.13). true — отдан.
    ---[допущение] При ручном применении игра шлёт два приказа подряд: VECTOR_TARGET_POSITION (30) и CAST_TARGET (6) —
    ---это видно в журнале матча 2026-12-08. Что лежит в их полях, дока не описывает, поэтому формат выбирается в
    ---меню: 0 — вектор (точка направления), затем каст по цели; 1 — то же, но в приказе вектора указана и цель;
    ---2 — каст, затем вектор; 3 — один приказ каста по цели с точкой направления.
    ---@param brewling Brewling   Fire
    ---@param pull CAbility
    ---@param victim CHero
    ---@param direction_point Vector  точка, в сторону которой тянуть (от цели)
    ---@param why string         причина для журнала
    ---@param t number
    ---@return boolean
    local function fire_pull(brewling, pull, victim, direction_point, why, t)
        local player = Players.GetLocal()
        if not player then return false end
        local npc = brewling.npc
        local UO, issuer = Enum.UnitOrder, Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY
        local format = state.pull_format or ui.sp_pull_format:Get()
        -- Версия 1.18: рывок — это два приказа в одном тике. Если спам-фильтр чита сейчас пропустит только один,
        -- ждём (до 0.3 с): приказ вектора без каста ничего не даёт. Не дождались — отдаём как раньше.
        local room = Humanizer.OrdersCanBeCastedThisTick()
        if format ~= 3 and type(room) == "number" and room < 2 then
            if not state.pull_wait or t - state.pull_wait > 1.0 then state.pull_wait = t end
            if t - state.pull_wait < 0.3 then return false end
        end
        state.pull_wait = nil
        if format == 3 then
            Player.PrepareUnitOrders(player, UO.DOTA_UNIT_ORDER_CAST_TARGET, victim, direction_point, pull, issuer, npc,
                false, false, false, false, ORDER_ID, true)
        else
            local function vector()
                Player.PrepareUnitOrders(player, UO.DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION, format == 1 and victim or nil,
                    direction_point, pull, issuer, npc, false, false, false, false, ORDER_ID, true)
            end
            if format ~= 2 then vector() end
            Ability.CastTarget(pull, victim, false, false, false, ORDER_ID)
            if format == 2 then vector() end
        end
        local from, to = Entity.GetAbsOrigin(npc), Entity.GetAbsOrigin(victim)
        log_line(string.format("fire_pull: %s (%s), format %d, vector point (%d, %d), target at (%d, %d), fire at (%d, %d), room %s, %.1f",
            NPC.GetUnitName(victim), why, format, math.floor(direction_point.x), math.floor(direction_point.y),
            math.floor(to.x), math.floor(to.y), math.floor(from.x), math.floor(from.y), tostring(room), t))
        brewling_cast_done(brewling, pull, t, victim)
        -- версия 1.14: дальность Fire Pull — 150, Fire часто ещё идёт к цели; в журнале 1.13 приказ повторялся через 0.3 с
        state.unit_next[brewling.index] = t + 0.6
        -- версия 1.15: запоминаем приказ — pull_check проверит, куда цель уехала на самом деле
        -- версия 1.18: повтор приказа по той же цели, пока каста не было, — тот же рывок (считаем приказы и время);
        -- перерыв больше 1.5 с — уже новая попытка
        local last = state.pull_watch
        local first, count = t, 0
        if last and not last.cast and last.victim == victim and t - last.ordered < 1.5 then first, count = last.first, last.count end
        state.pull_watch = { ability = pull, npc = npc, victim = victim, point = direction_point, format = format, ordered = t,
            first = first, count = count + 1 }
        return true
    end

    ---Проверка своего Fire Pull (версия 1.15), каждый тик. Приказ с векторным наведением дока не описывает, а в журнале
    ---1.13–1.14 цель уезжала на длину рывка не в ту сторону. Здесь видно, куда она сдвинулась на деле: результат идёт в
    ---журнал, а если направление не совпало (больше 30°), скрипт сам берёт следующий формат приказа.
    ---@param t number
    local function pull_check(t)
        local watch = state.pull_watch
        if not watch then return end
        if not NPCs.Contains(watch.victim) or not NPCs.Contains(watch.npc) then
            state.pull_watch = nil
            return
        end
        if t - watch.ordered > 4.0 then
            -- версия 1.18: приказ так и не стал кастом — строка в журнал (в матче 2026-12-09 два таких случая прошли молча)
            if not watch.cast then
                log_line(string.format("fire_pull: no cast after %d order(s), first %.1f s ago, fire %d from the target, %.1f",
                    watch.count, t - watch.first, math.floor(Entity.GetAbsOrigin(watch.npc):Distance2D(Entity.GetAbsOrigin(watch.victim))), t))
            end
            state.pull_watch = nil
            return
        end
        if not watch.cast then
            if Ability.GetCooldown(watch.ability) > 0 then        -- способность ушла на кулдаун: каст состоялся
                watch.cast = t
                watch.from, watch.fire_from = Entity.GetAbsOrigin(watch.victim), Entity.GetAbsOrigin(watch.npc)
                watch.cursor = Input.GetWorldCursorPos()
            end
            return
        end
        if t < watch.cast + 0.7 then return end                   -- pull_duration 0.5 с из данных игры + запас
        state.pull_watch = nil
        local from, fire_from, cursor = watch.from, watch.fire_from, watch.cursor
        local to, fire_to = Entity.GetAbsOrigin(watch.victim), Entity.GetAbsOrigin(watch.npc)
        local dx, dy = to.x - from.x, to.y - from.y
        local moved = math.sqrt(dx * dx + dy * dy)
        local wanted = math.deg(math.atan(watch.point.y - from.y, watch.point.x - from.x)) % 360
        local actual = math.deg(math.atan(dy, dx)) % 360
        local off = math.abs((actual - wanted + 180) % 360 - 180)
        log_line(string.format("fire_pull result: format %d, moved %d at %d deg, wanted %d deg (off by %d), target (%d, %d) -> (%d, %d), fire (%d, %d) -> (%d, %d), cursor (%d, %d), cast %.1f s after the first of %d order(s), %.1f",
            watch.format, math.floor(moved), math.floor(actual), math.floor(wanted), math.floor(off),
            math.floor(from.x), math.floor(from.y), math.floor(to.x), math.floor(to.y),
            math.floor(fire_from.x), math.floor(fire_from.y), math.floor(fire_to.x), math.floor(fire_to.y),
            math.floor(cursor.x), math.floor(cursor.y), watch.cast - watch.first, watch.count, t))
        if moved < 150 then return end                             -- цель почти не сдвинулась: судить не о чем
        if off <= 30 then
            state.pull_good = watch.format
            return
        end
        -- Версия 1.16: формат 1 проверен в игре (журнал 1.15: расхождение 0°, и ручной каст игра шлёт так же).
        -- Промах с ним значит, что цель сдвинулась сама (свой рывок, чужой толчок) — формат не трогаем; промах с
        -- другим форматом — возвращаемся к проверенному.
        local verified = 1
        if watch.format == verified or not ui.sp_pull_auto:Get() or state.pull_good ~= nil then return end
        state.pull_setting = true
        pcall(function() ui.sp_pull_format:Set(verified) end)
        state.pull_setting = false
        state.pull_format = ui.sp_pull_format:Get() ~= verified and verified or nil    -- меню запись не приняло
        log_line(string.format("fire_pull: format %d pulled the wrong way, trying format %d", watch.format, verified))
    end

    ---Ближайшая своя башня не дальше limit от точки.
    ---@param hero CHero
    ---@param pos Vector
    ---@param limit number
    ---@return Vector?
    local function nearest_tower(hero, pos, limit)
        local best, best_dist = nil, limit
        for _, tower in pairs(Towers.GetAll()) do
            if Entity.IsAlive(tower) and Entity.IsSameTeam(tower, hero) then
                local dist = Entity.GetAbsOrigin(tower):Distance2D(pos)
                if dist < best_dist then best, best_dist = tower, dist end
            end
        end
        return best and Entity.GetAbsOrigin(best) or nil
    end

    ---Ближайший союзный герой не дальше limit от точки. Сам Brewmaster во время сплита не считается; брюлингов
    ---отсекаем по имени — на случай, если чит отдаёт их в списке героев (версия 1.13).
    ---@param hero CHero
    ---@param pos Vector
    ---@param limit number
    ---@return Vector?
    local function nearest_ally(hero, pos, limit)
        local best, best_dist = nil, limit
        for _, ally in pairs(Heroes.InRadius(pos, limit, Entity.GetTeamNum(hero), FRIEND, true, true)) do
            if ally ~= hero and Entity.IsAlive(ally) and not is_brewling_name(NPC.GetUnitName(ally)) then
                local dist = Entity.GetAbsOrigin(ally):Distance2D(pos)
                if dist < best_dist then best, best_dist = ally, dist end
            end
        end
        return best and Entity.GetAbsOrigin(best) or nil
    end

    ---Цель и точка чужого приказа — для журнала (версия 1.13): по ручному касту Fire Pull видно, что шлёт сама игра.
    ---@param data table
    ---@return string
    local function order_details(data)
        local target, point = "-", "-"
        if data.target then
            local ok, name = pcall(NPC.GetUnitName, data.target)
            target = ok and type(name) == "string" and name or "?"
            local ok_pos, where = pcall(Entity.GetAbsOrigin, data.target)
            if ok_pos and where then target = string.format("%s at (%d, %d)", target, math.floor(where.x), math.floor(where.y)) end
        end
        local position = data.position
        if position then
            local ok, x, y = pcall(function() return position.x, position.y end)
            if ok and type(x) == "number" and type(y) == "number" then point = string.format("(%d, %d)", math.floor(x), math.floor(y)) end
        end
        return string.format(", target=%s, pos=%s", target, point)
    end

    ctx.fire_pull = fire_pull
    ctx.pull_check = pull_check
    ctx.nearest_tower = nearest_tower
    ctx.nearest_ally = nearest_ally
    ctx.order_details = order_details
end
