return function(ctx)
    local ORDER_ID, AB, CLAP_DAMAGE, MS = ctx.ORDER_ID, ctx.AB, ctx.CLAP_DAMAGE, ctx.MS
    local ENEMY, ui, state, ready_ability = ctx.ENEMY, ctx.ui, ctx.state, ctx.ready_ability
    local is_spell_immune, can_act, order_done, bind_down = ctx.is_spell_immune, ctx.can_act, ctx.order_done, ctx.bind_down

    ---Позиции вражеских героев рядом с точкой, по которым попадёт Thunder Clap (живые, без иммунитета к магии).
    ---@param hero CHero
    ---@param pos Vector
    ---@param radius number
    ---@return Vector[]
    local function clap_victims(hero, pos, radius)
        local out = {}
        for _, enemy in pairs(Heroes.InRadius(pos, radius, Entity.GetTeamNum(hero), ENEMY, true, true)) do
            if Entity.IsAlive(enemy) and not is_spell_immune(enemy) then
                out[#out + 1] = Entity.GetAbsOrigin(enemy)
            end
        end
        return out
    end

    ---@param positions Vector[]
    ---@param center Vector
    ---@param radius number
    ---@return integer
    local function count_within(positions, center, radius)
        local n = 0
        for _, p in ipairs(positions) do
            if p:Distance2D(center) <= radius then n = n + 1 end
        end
        return n
    end

    ---Thunder Clap с учётом числа целей. true — отдан приказ (подшаг к группе или сам Clap).
    ---@param hero CHero
    ---@param clap CAbility
    ---@param my_pos Vector
    ---@param need integer        сколько вражеских героев должно попасть в радиус
    ---@param t number
    ---@param must_hit? Vector    позиция цели комбо: она обязана попасть в радиус
    ---@param allow_step boolean  можно ли подшагнуть к центру группы
    ---@return boolean
    local function try_clap(hero, clap, my_pos, need, t, must_hit, allow_step)
        local radius = ui.clap_radius:Get() - 40
        local near = clap_victims(hero, my_pos, radius + 400)
        if #near == 0 then return false end
        need = math.min(need, #near)                 -- не ждём больше героев, чем есть рядом
        local here = count_within(near, my_pos, radius)

        -- подшаг к центру группы, если оттуда Clap заденет больше героев; ждём не дольше 0.7 с
        if allow_step and here < #near then
            local sum_x, sum_y = 0, 0
            for _, p in ipairs(near) do sum_x, sum_y = sum_x + p.x, sum_y + p.y end
            local center = Vector(sum_x / #near, sum_y / #near, my_pos.z)
            local step = my_pos:Distance2D(center)
            if step > 60 and step <= 400 and count_within(near, center, radius) > here
                and (not must_hit or must_hit:Distance2D(center) <= radius) then
                if state.clap_step_deadline == 0 then state.clap_step_deadline = t + 0.7 end
                if t < state.clap_step_deadline then
                    NPC.MoveTo(hero, center, false, false, false, false, ORDER_ID, true)
                    order_done(t)
                    return true
                end
            end
        end

        if here >= need and (not must_hit or must_hit:Distance2D(my_pos) <= radius) then
            Ability.CastNoTarget(clap, false, false, false, ORDER_ID)
            state.busy_until = t + Ability.GetCastPoint(clap, true) + 0.1
            state.clap_step_deadline = 0.0
            order_done(t)
            return true
        end
        return false
    end

    ---Thunder Clap вне комбо: по отдельной клавише (с подшагом) или сам, когда в радиусе достаточно героев.
    ---@param hero CHero
    ---@param t number
    ---@return boolean
    local function clap_standalone(hero, t)
        local by_key = bind_down(ui.clap_key)
        state.reason = by_key and "clap_key" or "auto_clap"
        if not by_key then state.clap_step_deadline = 0.0 end
        if not by_key and not ui.clap_auto:Get() then return false end
        if not can_act(hero) or t < state.busy_until or NPC.IsSilenced(hero) then return false end
        local clap = ready_ability(hero, AB.clap)
        if not clap then return false end
        local my_pos = Entity.GetAbsOrigin(hero)
        if by_key then
            return try_clap(hero, clap, my_pos, ui.clap_min:Get(), t, nil, ui.clap_step:Get())
        end
        -- авто: без подшага и не выходя из невидимости
        if NPC.HasState(hero, MS.MODIFIER_STATE_INVISIBLE) then return false end
        local radius = ui.clap_radius:Get() - 40
        if #clap_victims(hero, my_pos, radius) >= ui.clap_auto_min:Get() then
            Ability.CastNoTarget(clap, false, false, false, ORDER_ID)
            state.busy_until = t + Ability.GetCastPoint(clap, true) + 0.1
            order_done(t)
            return true
        end
        return false
    end

    ---Килл-стил (версия 1.4): Thunder Clap без клавиши, если он добивает вражеского героя в радиусе.
    ---Урон — по уровню из данных игры, умноженный на множитель магического урона цели; таланты не учитываются.
    ---@param hero CHero
    ---@param t number
    ---@return boolean
    local function kill_steal(hero, t)
        if not ui.ks_clap:Get() or t < state.ks_next then return false end
        state.ks_next = t + 0.1
        if not can_act(hero) or t < state.busy_until or NPC.IsSilenced(hero) then return false end
        if ui.cond_invis:Get() and NPC.HasState(hero, MS.MODIFIER_STATE_INVISIBLE) then return false end
        local clap = ready_ability(hero, AB.clap)
        if not clap then return false end
        local damage = CLAP_DAMAGE[Ability.GetLevel(clap)] or CLAP_DAMAGE[#CLAP_DAMAGE]
        local margin = ui.ks_margin:Get()
        local radius = ui.clap_radius:Get() - 40
        for _, enemy in pairs(Heroes.InRadius(Entity.GetAbsOrigin(hero), radius, Entity.GetTeamNum(hero), ENEMY, true, true)) do
            if Entity.IsAlive(enemy) and not is_spell_immune(enemy)
                and Entity.GetHealth(enemy) + margin <= damage * NPC.GetMagicalArmorDamageMultiplier(enemy) then
                Ability.CastNoTarget(clap, false, false, false, ORDER_ID)
                state.busy_until = t + Ability.GetCastPoint(clap, true) + 0.1
                order_done(t)
                return true
            end
        end
        return false
    end

    ctx.count_within = count_within
    ctx.try_clap = try_clap
    ctx.clap_standalone = clap_standalone
    ctx.kill_steal = kill_steal
end
