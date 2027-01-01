return function(ctx)
    local ORDER_ID, AB, ENEMY, ui = ctx.ORDER_ID, ctx.AB, ctx.ENEMY, ctx.ui
    local state, ready_ability, can_act, order_done = ctx.state, ctx.ready_ability, ctx.can_act, ctx.order_done

    ---Аварийный Primal Split: мало HP под уроном, большой урон за секунду или летящий снаряд способности.
    ---Проверяется 10 раз в секунду, работает без клавиши. true — ульта нажата.
    ---@param hero CHero
    ---@param t number
    ---@return boolean
    local function emergency_split(hero, t)
        if not ui.em_enabled:Get() or t < state.em_next then return false end
        state.em_next = t + 0.1
        if not can_act(hero) or NPC.IsSilenced(hero) or t < state.busy_until then return false end

        local max_hp = math.max(Entity.GetMaxHealth(hero), 1)
        local recent = Hero.GetRecentDamage(hero)                    -- урон примерно за последнюю секунду
        local low = recent > 0 and Entity.GetHealth(hero) / max_hp * 100 <= ui.em_hp:Get()
        local burst = ui.em_burst:Get()
        local bursted = burst > 0 and recent / max_hp * 100 >= burst
        local dodge = t < state.em_dodge_until
        if not (low or bursted or dodge) then return false end

        if ui.em_heroes:Get() then
            local found = false
            for _, enemy in pairs(Heroes.InRadius(Entity.GetAbsOrigin(hero), 1500, Entity.GetTeamNum(hero), ENEMY, true, true)) do
                if Entity.IsAlive(enemy) then
                    found = true
                    break
                end
            end
            if not found then return false end
        end

        local ult = ready_ability(hero, AB.split)
        if not ult or not Humanizer.IsSafeToCastOrder() then return false end
        Ability.CastNoTarget(ult, false, false, false, ORDER_ID)
        state.busy_until = t + Ability.GetCastPoint(ult, true) + 0.1
        state.fast_scan_until, state.split_cast_until = t + 3.0, state.busy_until + 0.6
        state.em_dodge_until = 0.0
        order_done(t)
        return true
    end

    ctx.emergency_split = emergency_split
end
