return function(ctx)
    local RANGE, PULL_DISTANCE, ENEMY, state = ctx.RANGE, ctx.PULL_DISTANCE, ctx.ENEMY, ctx.state
    local cast_range, is_spell_immune, log_line, fire_pull = ctx.cast_range, ctx.is_spell_immune, ctx.log_line, ctx.fire_pull
    local nearest_tower, nearest_ally, linkens_blocks = ctx.nearest_tower, ctx.nearest_ally, ctx.linkens_blocks

    -- Dream Coil союзного Puck (версия 1.13). Имя способности и радиус обрыва — npc_abilities.json: puck_dream_coil,
    -- coil_break_radius; life — сколько секунд помним записанный центр (coil_duration не больше 6 с).
    local COIL = { ability = "puck_dream_coil", break_radius = 600, life = 8.0 }

    ---Запоминает центр катушки (вызывается из OnModifierCreate): модификатор способности Dream Coil появился не у
    ---героя — значит, у точки в центре катушки.
    ---@param entity CNPC
    ---@param modifier CModifier
    local function note_coil(entity, modifier)
        local ability = Modifier.GetAbility(modifier)
        if not ability or Ability.GetName(ability) ~= COIL.ability or Entity.IsHero(entity) then return end
        local pos, t = Entity.GetAbsOrigin(entity), GameRules.GetGameTime()
        local list = state.coil_centers
        list[#list + 1] = { pos = pos, time = t }
        if #list > 6 then table.remove(list, 1) end
        log_line(string.format("coil: centre recorded at (%d, %d), %.1f", math.floor(pos.x), math.floor(pos.y), t))
    end

    ---Модификатор Dream Coil союзника на враге (nil — враг не на привязи).
    ---@param enemy CHero
    ---@param hero CHero
    ---@return CModifier?
    local function coil_modifier(enemy, hero)
        for _, modifier in pairs(NPC.GetModifiers(enemy)) do
            local ability = Modifier.GetAbility(modifier)
            if ability and Ability.GetName(ability) == COIL.ability then
                local caster = Modifier.GetCaster(modifier)
                if caster and Entity.IsSameTeam(caster, hero) then return modifier end
            end
        end
        return nil
    end

    ---Центр катушки и откуда он взят; nil — узнать не удалось.
    ---@param enemy CHero
    ---@param modifier CModifier
    ---@param enemy_pos Vector
    ---@param t number
    ---@return Vector? center
    ---@return string source
    local function coil_center(enemy, modifier, enemy_pos, t)
        local owner = Modifier.GetAuraOwner(modifier)
        if owner and owner ~= enemy and not Entity.IsHero(owner) then return Entity.GetAbsOrigin(owner), "aura owner" end
        local caster = Modifier.GetCaster(modifier)
        if caster and caster ~= enemy and not Entity.IsHero(caster) then return Entity.GetAbsOrigin(caster), "caster" end
        local best, best_dist = nil, COIL.break_radius + 100
        for _, coil in ipairs(state.coil_centers) do
            if t - coil.time <= COIL.life then
                local dist = coil.pos:Distance2D(enemy_pos)
                if dist < best_dist then best, best_dist = coil.pos, dist end
            end
        end
        if best then return best, "recorded" end
        return nil, string.format("unknown (aura owner %s, caster %s)", owner and "is a hero" or "none", caster and "is a hero" or "none")
    end

    ---Куда тянуть врага на привязи (версия 1.15): как можно ближе к направлению на союзников (prefer), но так, чтобы
    ---после рывка он оказался за радиусом обрыва; без союзников — от центра наружу. nil — порвать нельзя.
    ---@param center Vector
    ---@param enemy_pos Vector
    ---@param length number     длина рывка
    ---@param prefer Vector?    союзный герой или своя башня рядом
    ---@param fire_pos Vector   где стоит Fire (на случай, если враг стоит в самом центре катушки)
    ---@return Vector? point
    ---@return string how
    local function coil_point(center, enemy_pos, length, prefer, fire_pos)
        local need = COIL.break_radius + 30
        ---@param angle number
        ---@return Vector?
        local function ends_outside(angle)
            local x, y = enemy_pos.x + math.cos(angle) * length, enemy_pos.y + math.sin(angle) * length
            local dx, dy = x - center.x, y - center.y
            if dx * dx + dy * dy >= need * need then return Vector(x, y, enemy_pos.z) end
            return nil
        end
        if prefer then
            local want = math.atan(prefer.y - enemy_pos.y, prefer.x - enemy_pos.x)
            for step = 0, 12 do                      -- от направления на союзников в обе стороны, шаг 15°
                for _, sign in ipairs(step == 0 and { 1 } or { 1, -1 }) do
                    local point = ends_outside(want + sign * step * math.rad(15))
                    if point then
                        return point, step == 0 and "towards allies" or string.format("%d deg off allies", step * 15)
                    end
                end
            end
            return nil, "cannot break"
        end
        local from = center:Distance2D(enemy_pos) > 1 and center or fire_pos
        local point = ends_outside(math.atan(enemy_pos.y - from.y, enemy_pos.x - from.x))
        if point then return point, "outward" end
        return nil, "cannot break"
    end

    ---Fire рвёт Dream Coil союзного Puck (версия 1.13): врага на привязи в досягаемости Fire Pull тянет от центра
    ---катушки наружу, если после рывка тот окажется за радиусом обрыва. true — приказ отдан.
    ---@param brewling Brewling   Fire
    ---@param hero CHero
    ---@param pull CAbility
    ---@param pos Vector          где стоит Fire
    ---@param t number
    ---@return boolean
    local function coil_pull(brewling, hero, pull, pos, t)
        local reach = cast_range(pull, RANGE.pull) + 50
        local length = PULL_DISTANCE[Ability.GetLevel(pull)] or PULL_DISTANCE[#PULL_DISTANCE]
        local my_hull = NPC.GetHullRadius(brewling.npc)
        for _, enemy in pairs(Heroes.InRadius(pos, reach + 150, Entity.GetTeamNum(hero), ENEMY, true, true)) do
            if Entity.IsAlive(enemy) and not is_spell_immune(enemy) and not linkens_blocks(enemy) then
                local enemy_pos = Entity.GetAbsOrigin(enemy)
                local in_reach = pos:Distance2D(enemy_pos) - my_hull - NPC.GetHullRadius(enemy) <= reach
                local modifier = in_reach and coil_modifier(enemy, hero) or nil
                if modifier then
                    local center, source = coil_center(enemy, modifier, enemy_pos, t)
                    local radius = center and center:Distance2D(enemy_pos) or 0
                    local point, how = nil, "cannot break"
                    if center then
                        -- версия 1.15: по возможности — в сторону союзного героя или своей башни
                        local prefer = nearest_ally(hero, enemy_pos, 1500) or nearest_tower(hero, enemy_pos, 1500)
                        point, how = coil_point(center, enemy_pos, length, prefer, pos)
                    end
                    if point then
                        return fire_pull(brewling, pull, enemy, point,
                            string.format("break Dream Coil, centre by %s, %s", source, how), t)
                    elseif t - state.coil_logged > 2.0 then
                        state.coil_logged = t
                        log_line(string.format("coil: %s is leashed, no pull: centre %s, %d from it, pull %d, %.1f",
                            NPC.GetUnitName(enemy), source, math.floor(radius), length, t))
                    end
                end
            end
        end
        return false
    end

    ctx.COIL = COIL
    ctx.note_coil = note_coil
    ctx.coil_pull = coil_pull
end
