return function(ctx)
    local ORDER_ID, AB, RANGE, SPLIT = ctx.ORDER_ID, ctx.AB, ctx.RANGE, ctx.SPLIT
    local BOULDER_SPEED, TP_ITEM, MS, ENEMY = ctx.BOULDER_SPEED, ctx.TP_ITEM, ctx.MS, ctx.ENEMY
    local ui, state, ready_ability, item_ready = ctx.ui, ctx.state, ctx.ready_ability, ctx.item_ready
    local is_spell_immune, can_act, log_line, order_done = ctx.is_spell_immune, ctx.can_act, ctx.log_line, ctx.order_done
    local allowed, refresh_inventory, is_focus = ctx.allowed, ctx.refresh_inventory, ctx.is_focus

    ---Сколько секунд осталось врагу до конца телепорта; nil — он не телепортируется или время узнать не удалось.
    ---Берётся меньшее из двух: по началу канала свитка и по времени жизни модификатора телепорта.
    ---@param enemy CHero
    ---@param t number
    ---@return number?
    local function tp_remaining(enemy, t)
        local left = nil
        local tp = NPC.GetItem(enemy, TP_ITEM, false)
        if tp and Ability.IsChannelling(tp) then
            local started = Ability.GetChannelStartTime(tp)
            local channel = NPC.GetItem(enemy, SPLIT.bot2, true) and SPLIT.tp_channel_bot2 or SPLIT.tp_channel
            if type(started) == "number" and started > 0 and t >= started and t - started < channel then
                left = channel - (t - started)
            end
        end
        -- имя модификатора не из доки: ищем по подстроке, как в is_interruptible
        for _, modifier in pairs(NPC.GetModifiers(enemy)) do
            if Modifier.GetName(modifier):find("teleporting", 1, true) then
                local by_modifier = Modifier.GetDieTime(modifier) - t
                if by_modifier > 0 and by_modifier < 10 and (not left or by_modifier < left) then left = by_modifier end
            end
        end
        return left
    end

    ---Через сколько секунд после приказа Primal Split брюлинг собьёт каст врагу на расстоянии dist и чем;
    ---nil — нечем или не дотянуться.
    ---@param ult CAbility
    ---@param enemy CHero
    ---@param dist number
    ---@param t number
    ---@return number? seconds
    ---@return string how
    local function interrupt_time(ult, enemy, dist, t)
        local base = Ability.GetCastPoint(ult, true) + SPLIT.delay + SPLIT.react
        local best, how = nil, "-"
        -- версия 1.12: враг под Linken's Sphere — нужны оба: Cyclone сбивает сферу, каст сбивает камень, летящий следом
        -- (ещё один период реакций, и камень не раньше, чем через 0.1 с после Cyclone)
        if NPC.IsLinkensProtected(enemy) then
            if ui.sp_linkens:Get() == 2 and ui.sp_boulder_tp:Get() and allowed(AB.boulder) and dist <= RANGE.boulder
                and ui.sp_cyclone_interrupt:Get() and allowed(AB.cyclone) and dist <= RANGE.cyclone then
                return base + SPLIT.react + math.max(SPLIT.boulder_point + dist / BOULDER_SPEED, SPLIT.cyclone_point + 0.1),
                    "cyclone+boulder"
            end
            return nil, "linkens"
        end
        -- Earth: камень летит со скоростью BOULDER_SPEED
        if ui.sp_boulder_tp:Get() and allowed(AB.boulder) and dist <= RANGE.boulder then
            best, how = base + SPLIT.boulder_point + dist / BOULDER_SPEED, "boulder"
        end
        -- Storm: Cyclone действует сразу после замаха; героя, которого бьём, — только если это разрешено в меню
        if ui.sp_cyclone_interrupt:Get() and allowed(AB.cyclone) and dist <= RANGE.cyclone
            and (ui.sp_cyclone_focus:Get() >= 1 or not is_focus(enemy, t)) then
            local by_cyclone = base + SPLIT.cyclone_point
            if not best or by_cyclone < best then best, how = by_cyclone, "cyclone" end
        end
        return best, how
    end

    ---У героя есть готовый предмет из комбо, который сам сбивает каст цели (стан, хекс) и достаёт до неё:
    ---тогда ульту ради этого не тратим — предмет применит шаг комбо «Disables and buffs».
    ---@param hero CHero
    ---@param dist number
    ---@param t number
    ---@return boolean
    local function has_interrupt_item(hero, dist, t)
        if not ui.combo_order:Get("Disables and buffs") or NPC.HasState(hero, MS.MODIFIER_STATE_MUTED) then return false end
        refresh_inventory(hero, t)      -- кэш предметов обновляет комбо, а эта проверка идёт раньше него
        local mana = NPC.GetMana(hero)
        for _, owned in ipairs(state.inventory) do
            if owned.def.interrupts and item_ready(owned.item, mana) and dist <= owned.def.range + 50 then return true end
        end
        return false
    end

    ---Primal Split ради сбития TP (версия 1.11). Опрос 10 раз в секунду. true — ульта нажата.
    ---@param hero CHero
    ---@param key_down boolean  клавиша комбо зажата
    ---@param t number
    ---@return boolean
    local function tp_split(hero, key_down, t)
        local mode = ui.tp_split:Get()
        if mode == 0 or t < state.tps_next then return false end
        state.tps_next = t + 0.1
        if mode ~= 3 and not key_down then return false end
        -- каст врагу сбивают авто-реакции брюлингов: без них ульта ушла бы впустую
        if not ui.sp_enabled:Get() or not ui.sp_react:Get() then return false end
        if not can_act(hero) or NPC.IsSilenced(hero) or t < state.busy_until then return false end
        local ult = ready_ability(hero, AB.split)
        if not ult or not Humanizer.IsSafeToCastOrder() then return false end

        local pos = Entity.GetAbsOrigin(hero)
        local reserve = ui.tp_reserve:Get() / 1000
        for _, enemy in pairs(Heroes.InRadius(pos, RANGE.boulder, Entity.GetTeamNum(hero), ENEMY, true, true)) do
            if Entity.IsAlive(enemy) and (mode ~= 1 or enemy == state.target) and not is_spell_immune(enemy) then
                local left = tp_remaining(enemy, t)
                if left then
                    local dist = Entity.GetAbsOrigin(enemy):Distance2D(pos)
                    local need, how = interrupt_time(ult, enemy, dist, t)
                    local by_item = key_down and enemy == state.target and has_interrupt_item(hero, dist, t)
                    if need and need + reserve <= left and not by_item then
                        Ability.CastNoTarget(ult, false, false, false, ORDER_ID)
                        state.busy_until = t + Ability.GetCastPoint(ult, true) + 0.1
                        state.fast_scan_until, state.split_cast_until = t + 3.0, state.busy_until + 0.6
                        log_line(string.format("tp_split: %s, tp ends in %.2f, need %.2f + %.2f (%s), distance %d",
                            NPC.GetUnitName(enemy), left, need, reserve, how, math.floor(dist)))
                        order_done(t)
                        return true
                    elseif t - state.tps_logged > 2.0 then        -- почему не нажали — в журнал, не чаще раза в 2 с
                        state.tps_logged = t
                        log_line(string.format("tp_split: skipped %s, tp ends in %.2f, need %s (%s), distance %d%s, %.1f",
                            NPC.GetUnitName(enemy), left, need and string.format("%.2f + %.2f", need, reserve) or "-", how,
                            math.floor(dist), by_item and ", an item will do it" or "", t))
                    end
                end
            end
        end
        return false
    end

    ctx.tp_split = tp_split
end
