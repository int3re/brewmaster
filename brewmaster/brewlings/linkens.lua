return function(ctx)
    local ORDER_ID, AB, RANGE, BOULDER_SPEED = ctx.ORDER_ID, ctx.AB, ctx.RANGE, ctx.BOULDER_SPEED
    local ENEMY, ui, state, cast_range = ctx.ENEMY, ctx.ui, ctx.state, ctx.cast_range
    local is_spell_immune, can_act, log_line, auto_ability = ctx.is_spell_immune, ctx.can_act, ctx.log_line, ctx.auto_ability
    local is_focus, brewling_cast_done, can_teleport = ctx.is_focus, ctx.brewling_cast_done, ctx.can_teleport

    ---Телепорт этого врага есть кому сбить и без камня: у Storm готов Cyclone, враг в его досягаемости, и сбивать
    ---ему TP через Cyclone разрешено (версия 1.14). Тогда камень под TP беречь незачем.
    ---@param enemy CHero
    ---@param t number
    ---@return boolean
    local function cyclone_covers(enemy, t)
        if not ui.sp_cyclone_interrupt:Get() or NPC.IsLinkensProtected(enemy) then return false end
        if ui.sp_cyclone_focus:Get() == 0 and is_focus(enemy, t) then return false end
        local enemy_pos = Entity.GetAbsOrigin(enemy)
        for _, other in ipairs(state.brewlings) do
            if other.kind == "storm" and can_act(other.npc) then
                local cyclone = auto_ability(other.npc, AB.cyclone)
                if cyclone and Entity.GetAbsOrigin(other.npc):Distance2D(enemy_pos) <= cast_range(cyclone, RANGE.cyclone) + 200 then
                    return true
                end
            end
        end
        return false
    end

    ---Враг под Linken's Sphere, и настройка запрещает просто кидать в неё способности брюлингов (версия 1.12).
    ---@param victim CHero
    ---@return boolean
    local function linkens_blocks(victim)
        return ui.sp_linkens:Get() ~= 0 and NPC.IsLinkensProtected(victim)
    end

    ---Можно ли сейчас кидать во врага камень Earth (версия 1.12). Под Linken's Sphere — по настройке: всё равно;
    ---не кидать; только вслед за Cyclone, который сбивает сферу, — и так, чтобы камень долетел после него.
    ---@param victim CHero
    ---@param dist number
    ---@param boulder CAbility
    ---@param t number
    ---@return boolean
    local function boulder_allowed(victim, dist, boulder, t)
        if not linkens_blocks(victim) then return true end
        local pop = ui.sp_linkens:Get() == 2 and state.linkens_pop[Entity.GetIndex(victim)] or nil
        if not pop or t > pop + 1.0 then return false end
        -- [допущение] сфера поглощает Cyclone в конце его замаха, а камень — когда он долетел
        return t + Ability.GetCastPoint(boulder, true) + dist / BOULDER_SPEED >= pop + 0.1
    end

    ---Storm сбивает врагу Linken's Sphere через Cyclone — только если следом готов камень Earth (версия 1.12).
    ---true — приказ отдан.
    ---@param brewling Brewling   Storm
    ---@param victim CHero
    ---@param pos Vector          где стоит Storm
    ---@param t number
    ---@return boolean
    local function pop_linkens(brewling, victim, pos, t)
        if ui.sp_linkens:Get() ~= 2 or not NPC.IsLinkensProtected(victim) or is_spell_immune(victim) then return false end
        local index = Entity.GetIndex(victim)
        local pending = state.linkens_pop[index]
        if pending and t < pending + 1.0 then return false end       -- Cyclone в эту сферу уже брошен
        local cyclone = auto_ability(brewling.npc, AB.cyclone)
        local victim_pos = Entity.GetAbsOrigin(victim)
        if not cyclone or pos:Distance2D(victim_pos) > cast_range(cyclone, RANGE.cyclone) then return false end
        -- следом нужен камень: Earth с готовым Hurl Boulder, который достаёт до врага
        local follow = false
        for _, other in ipairs(state.brewlings) do
            if other.kind == "earth" and can_act(other.npc) then
                local boulder = auto_ability(other.npc, AB.boulder)
                if boulder and Entity.GetAbsOrigin(other.npc):Distance2D(victim_pos) <= cast_range(boulder, RANGE.boulder) then
                    follow = true
                end
            end
        end
        if not follow then return false end
        Ability.CastTarget(cyclone, victim, false, false, false, ORDER_ID)
        local turn = NPC.GetTimeToFace(brewling.npc, victim)
        if type(turn) ~= "number" or turn < 0 then turn = 0.0 end
        state.linkens_pop[index] = t + math.min(turn, 0.5) + Ability.GetCastPoint(cyclone, true)
        log_line(string.format("linkens: Cyclone breaks Linken's Sphere of %s, the boulder follows, %.1f", NPC.GetUnitName(victim), t))
        brewling_cast_done(brewling, cyclone, t)
        return true
    end

    ---Камень стоит придержать: рядом есть враг с готовым TP и здоровьем ниже порога (может сбежать).
    ---Пересчитывается раз в 0.3 с.
    ---@param hero CHero
    ---@param pos Vector  позиция Earth
    ---@param radius number
    ---@param t number
    ---@return boolean
    local function should_reserve_boulder(hero, pos, radius, t)
        if not ui.sp_boulder_reserve:Get() then return false end
        if t < state.reserve_next then return state.reserve_flag end
        state.reserve_next = t + 0.3
        state.reserve_flag = false
        local limit = ui.sp_reserve_hp:Get()
        for _, enemy in pairs(Heroes.InRadius(pos, radius, Entity.GetTeamNum(hero), ENEMY, true, true)) do
            if Entity.IsAlive(enemy) and not is_spell_immune(enemy)
                and Entity.GetHealth(enemy) / math.max(Entity.GetMaxHealth(enemy), 1) * 100 <= limit
                and can_teleport(enemy) and not cyclone_covers(enemy, t) then
                state.reserve_flag = true
                break
            end
        end
        return state.reserve_flag
    end

    ctx.linkens_blocks = linkens_blocks
    ctx.boulder_allowed = boulder_allowed
    ctx.pop_linkens = pop_linkens
    ctx.should_reserve_boulder = should_reserve_boulder
end
