return function(ctx)
    local ORDER_ID, AB, RANGE, PULL_DISTANCE = ctx.ORDER_ID, ctx.AB, ctx.RANGE, ctx.PULL_DISTANCE
    local MS, ui, state, cast_range = ctx.MS, ctx.ui, ctx.state, ctx.cast_range
    local is_spell_immune, is_disabled, can_act, order_done = ctx.is_spell_immune, ctx.is_disabled, ctx.can_act, ctx.order_done
    local auto_ability, is_escaping, brewling_cast_done, fire_pull = ctx.auto_ability, ctx.is_escaping, ctx.brewling_cast_done, ctx.fire_pull
    local nearest_tower, linkens_blocks, nearest_enemy, step_away = ctx.nearest_tower, ctx.linkens_blocks, ctx.nearest_enemy, ctx.step_away
    local brewling_move = ctx.brewling_move

    ---Точка, куда уходить от врага (версия 1.16): по возможности к своей башне, иначе прочь от врага, и так, чтобы на
    ---пути не было деревьев и непроходимых мест. nil — все направления перекрыты.
    ---@param hero CHero
    ---@param pos Vector
    ---@param threat_pos Vector
    ---@param distance number
    ---@return Vector?
    local function escape_point(hero, pos, threat_pos, distance)
        local base = math.atan(pos.y - threat_pos.y, pos.x - threat_pos.x)
        ---@type number[]
        local angles = {}
        local tower = nearest_tower(hero, pos, 6000)
        if tower then
            -- своя башня примерно в стороне «прочь от врага» (не дальше 80°) — сначала пробуем к ней
            local to_tower = math.atan(tower.y - pos.y, tower.x - pos.x)
            if math.abs((to_tower - base + math.pi) % (2 * math.pi) - math.pi) <= math.rad(80) then angles[1] = to_tower end
        end
        for _, turn in ipairs({ 0, 25, -25, 50, -50, 75, -75, 100, -100 }) do
            angles[#angles + 1] = base + math.rad(turn)
        end
        for _, angle in ipairs(angles) do
            local clear = true
            for step = 150, distance, 150 do
                local point = Vector(pos.x + math.cos(angle) * step, pos.y + math.sin(angle) * step, pos.z)
                if not GridNav.IsTraversable(point, 1, 2) or #Trees.InRadius(point, 100, true) > 0 then
                    clear = false
                    break
                end
            end
            if clear then return Vector(pos.x + math.cos(angle) * distance, pos.y + math.sin(angle) * distance, pos.z) end
        end
        return nil
    end

    ---Модуль побега (версия 1.4): отмеченные брюлинги уходят от ближайшего вражеского героя. Storm сначала уходит в
    ---Wind Walk, Earth оглушает камнем подошедшего вплотную. Врагов в 1600 нет — брюлинг стоит. true — приказ отдан.
    ---@param hero CHero
    ---@param t number
    ---@return boolean
    local function escape_brewlings(hero, t)
        -- Версия 1.16: главный брюлинг — тот, на чьём месте герой появится после Primal Split: Earth, без него — Storm,
        -- затем Fire ([допущение]: порядок со слов пользователя, в данных игры его нет). Остальные его прикрывают.
        ---@type Brewling?
        local carrier = nil
        for _, kind in ipairs({ "earth", "storm", "fire" }) do
            for _, brewling in ipairs(state.brewlings) do
                if not carrier and brewling.kind == kind and Entity.IsAlive(brewling.npc) then carrier = brewling end
            end
        end
        local carrier_pos = carrier and Entity.GetAbsOrigin(carrier.npc) or nil
        ---@type CHero?
        local chaser = nil
        if carrier_pos and ui.esc_cover:Get() then chaser = nearest_enemy(hero, carrier_pos, 700) end

        for _, brewling in ipairs(state.brewlings) do
            local npc = brewling.npc
            if is_escaping(brewling) and (state.unit_next[brewling.index] or 0) <= t and can_act(npc) then
                local pos = Entity.GetAbsOrigin(npc)
                -- прикрытие главного: рядом с ним вражеский герой
                if chaser and carrier and carrier_pos and brewling ~= carrier then
                    local chaser_pos = Entity.GetAbsOrigin(chaser)
                    if brewling.kind == "storm" and not is_spell_immune(chaser) and not is_disabled(chaser)
                        and not linkens_blocks(chaser) then
                        -- Storm поднимает преследователя в Cyclone, подходя на дальность
                        local cyclone = auto_ability(npc, AB.cyclone)
                        if cyclone then
                            local gap = pos:Distance2D(chaser_pos) - cast_range(cyclone, RANGE.cyclone)
                            if gap <= 0 then
                                Ability.CastTarget(cyclone, chaser, false, false, false, ORDER_ID)
                                brewling_cast_done(brewling, cyclone, t)
                                return true
                            elseif gap <= 400 then
                                brewling_move(brewling, pos:Extend2D(chaser_pos, gap + 60), 0.2, t)
                                return true
                            end
                        end
                    elseif brewling.kind == "fire" then
                        local pull = auto_ability(npc, AB.pull)
                        if pull then
                            local reach = cast_range(pull, RANGE.pull) + 50
                            local length = PULL_DISTANCE[Ability.GetLevel(pull)] or PULL_DISTANCE[#PULL_DISTANCE]
                            local hull = NPC.GetHullRadius(npc)
                            if pos:Distance2D(carrier_pos) - hull - NPC.GetHullRadius(carrier.npc) <= reach then
                                -- Fire рядом с главным: уносит его рывком (Fire уезжает вместе с ним)
                                local point = escape_point(hero, carrier_pos, chaser_pos, length) or step_away(carrier_pos, chaser_pos, length)
                                ---@type any
                                local carried = carrier.npc
                                return fire_pull(brewling, pull, carried, point, "escape, carry " .. carrier.kind, t)
                            elseif pos:Distance2D(chaser_pos) - hull - NPC.GetHullRadius(chaser) <= reach
                                and not is_spell_immune(chaser) and not linkens_blocks(chaser) then
                                -- Fire рядом с преследователем: оттаскивает его от главного
                                return fire_pull(brewling, pull, chaser, step_away(chaser_pos, carrier_pos, length),
                                    "escape, drag the chaser off", t)
                            end
                        end
                    end
                end
                local threat, dist = nearest_enemy(hero, pos, 1600)
                if threat then
                    if brewling.kind == "storm" and ui.mc_retreat_ww:Get()
                        and not NPC.HasState(npc, MS.MODIFIER_STATE_INVISIBLE) then
                        local wind_walk = auto_ability(npc, AB.wind_walk)
                        if wind_walk then
                            Ability.CastNoTarget(wind_walk, false, false, false, ORDER_ID)
                            state.unit_next[brewling.index] = t + 0.1
                            order_done(t)
                            return true
                        end
                    end
                    if brewling.kind == "earth" and ui.esc_boulder:Get() and dist <= 500
                        and not is_spell_immune(threat) and not is_disabled(threat) then
                        local boulder = auto_ability(npc, AB.boulder)
                        if boulder then
                            Ability.CastTarget(boulder, threat, false, false, false, ORDER_ID)
                            brewling_cast_done(brewling, boulder, t)
                            return true
                        end
                    end
                    -- версия 1.16: путь без деревьев и непроходимых мест, по возможности к своей башне; если все
                    -- направления перекрыты — как раньше, прямо от врага
                    local threat_pos = Entity.GetAbsOrigin(threat)
                    brewling_move(brewling, escape_point(hero, pos, threat_pos, 700) or step_away(pos, threat_pos, 700), 0.4, t)
                    return true
                end
            end
        end
        return false
    end

    ctx.escape_brewlings = escape_brewlings
end
