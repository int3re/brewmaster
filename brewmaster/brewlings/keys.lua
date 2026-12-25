return function(ctx)
    local ORDER_ID, AB, PULL_DISTANCE, ENEMY = ctx.ORDER_ID, ctx.AB, ctx.PULL_DISTANCE, ctx.ENEMY
    local FRIEND, ui, state, ready_ability = ctx.FRIEND, ctx.ui, ctx.state, ctx.ready_ability
    local is_spell_immune, can_act, key_pressed, TOGGLE_BY_ABILITY = ctx.is_spell_immune, ctx.can_act, ctx.key_pressed, ctx.TOGGLE_BY_ABILITY
    local flip, is_valid_target, is_brewling_name, brewling_cast_done = ctx.flip, ctx.is_valid_target, ctx.is_brewling_name, ctx.brewling_cast_done
    local fire_pull, nearest_tower, pull_destination = ctx.fire_pull, ctx.nearest_tower, ctx.pull_destination

    ---Fire Pull по клавише (версия 1.17). Цель — ближайший к курсору герой, вражеский или союзный (не дальше 600 от
    ---курсора; свой герой и брюлинги не в счёт), иначе текущая цель скрипта. Врага тянет в сторону из списка «Fire: Pull
    ---target» («Выкл» — как «Умно»), союзника — под свою башню рядом, иначе прочь от врагов. Направление не нашлось —
    ---к ближайшей своей башне, без неё — к курсору, а если курсор стоит на самой цели — от Fire. Приказ отдаётся и
    ---издалека (до 1200): к цели Fire подходит сам, как при обычном касте. true — приказ отдан.
    ---@param brewling Brewling
    ---@param hero CHero
    ---@param pull CAbility
    ---@param t number
    ---@return boolean
    local function manual_pull(brewling, hero, pull, t)
        local team, cursor = Entity.GetTeamNum(hero), Input.GetWorldCursorPos()
        ---@type CHero?
        local victim, best = nil, math.huge
        for _, side in ipairs({ ENEMY, FRIEND }) do
            for _, candidate in pairs(Heroes.InRadius(cursor, 600, team, side, true, true)) do
                if candidate ~= hero and Entity.IsAlive(candidate) and not is_brewling_name(NPC.GetUnitName(candidate)) then
                    local dist = Entity.GetAbsOrigin(candidate):Distance2D(cursor)
                    if dist < best then victim, best = candidate, dist end
                end
            end
        end
        victim = victim or state.target
        if not victim or not is_valid_target(victim) or is_spell_immune(victim) then return false end
        local pos, fire_pos = Entity.GetAbsOrigin(victim), Entity.GetAbsOrigin(brewling.npc)
        if pos:Distance2D(fire_pos) > 1200 then return false end
        ---@type Vector?
        local destination
        if Entity.IsSameTeam(victim, hero) then
            destination = nearest_tower(hero, pos, 1200) or pull_destination(hero, victim, pos, 3)
        else
            local mode = ui.sp_pull:Get()
            destination = pull_destination(hero, victim, pos, mode ~= 0 and mode or 5)
        end
        -- точка должна задавать направление: ближе 50 к цели — не годится
        if not destination or destination:Distance2D(pos) < 50 then destination = nearest_tower(hero, pos, 6000) end
        if not destination or destination:Distance2D(pos) < 50 then destination = cursor end
        if destination:Distance2D(pos) < 50 then destination = fire_pos:Extend2D(pos, fire_pos:Distance2D(pos) + 500) end
        local length = PULL_DISTANCE[Ability.GetLevel(pull)] or PULL_DISTANCE[#PULL_DISTANCE]
        return fire_pull(brewling, pull, victim, pos:Extend2D(destination, length), "key", t)
    end

    -- Клавиши способностей брюлингов (версия 1.4): имя бинда в ui -> кто и что применяет
    ---@type table<string, {unit: string, ability: string, mode: "target"|"point"|"notarget"|"pull"}>
    local MANUAL = {
        key_pull = { unit = "fire", ability = AB.pull, mode = "pull" },       -- версия 1.17
        key_boulder = { unit = "earth", ability = AB.boulder, mode = "target" },
        key_dispel = { unit = "storm", ability = AB.dispel, mode = "point" },
        key_cyclone = { unit = "storm", ability = AB.cyclone, mode = "target" },
        key_wind_walk = { unit = "storm", ability = AB.wind_walk, mode = "notarget" },
    }

    ---Опрашивает клавиши версии 1.4: переключатель режима побега и клавиши способностей брюлингов.
    ---Нажатие способности запоминается на 0.6 с — приказ уйдёт, как только это разрешит пауза между приказами.
    ---@param t number
    local function poll_keys(t)
        -- Запоминаем удержание и между ультами, чтобы оно не включило побег в следующем сплите.
        local pressed = key_pressed("esc_key")
        if state.split_active and state.escape_carrier and ui.esc_enabled:Get() then
            if pressed then state.escape_on = not state.escape_on end
        else
            state.escape_on = false
        end
        for name in pairs(MANUAL) do
            if key_pressed(name) then state.manual[name] = t + 0.6 end
        end
        -- версия 1.11: клавиша включает и выключает авто-стойку; 2 секунды новое состояние видно на экране
        if key_pressed("st_toggle_key") then
            flip(TOGGLE_BY_ABILITY[AB.brawler], "key")
            state.stance_notice = t + 2.0
        end
    end

    ---Выполняет запомненные нажатия клавиш способностей брюлингов. true — приказ отдан.
    ---Цель направленных способностей — вражеский герой у курсора (не дальше 600), иначе текущая цель скрипта.
    ---@param hero CHero
    ---@param t number
    ---@return boolean
    local function manual_cast(hero, t)
        for name, deadline in pairs(state.manual) do
            if t > deadline then
                state.manual[name] = nil
            else
                local def = MANUAL[name]
                ---@type Brewling?
                local caster = nil
                for _, brewling in ipairs(state.brewlings) do
                    if brewling.kind == def.unit then
                        caster = brewling
                        break
                    end
                end
                -- ждём, пока брюлинг закончит предыдущий каст (unit_next), иначе новый приказ сбил бы его анимацию
                local ability = caster and (state.unit_next[caster.index] or 0) <= t and can_act(caster.npc)
                    and ready_ability(caster.npc, def.ability) or nil
                if caster and ability and def.mode == "pull" then
                    -- Fire Pull сам ведёт свои паузы и журнал (fire_pull); некого тянуть — нажатие ждёт до срока
                    if manual_pull(caster, hero, ability, t) then
                        state.manual[name] = nil
                        return true
                    end
                elseif caster and ability then
                    local done = false
                    if def.mode == "target" then
                        ---@type CHero?
                        local victim = Input.GetNearestHeroToCursor(Entity.GetTeamNum(hero), ENEMY)
                        if not victim or Entity.GetAbsOrigin(victim):Distance2D(Input.GetWorldCursorPos()) > 600 then
                            victim = state.target
                        end
                        if victim and is_valid_target(victim) and not is_spell_immune(victim) then
                            Ability.CastTarget(ability, victim, false, false, false, ORDER_ID)
                            done = true
                        end
                    elseif def.mode == "point" then
                        Ability.CastPosition(ability, Input.GetWorldCursorPos(), false, false, false, ORDER_ID, true)
                        done = true
                    else
                        Ability.CastNoTarget(ability, false, false, false, ORDER_ID)
                        done = true
                    end
                    if done then
                        brewling_cast_done(caster, ability, t)
                        state.manual[name] = nil
                        return true
                    end
                end
            end
        end
        return false
    end

    ctx.poll_keys = poll_keys
    ctx.manual_cast = manual_cast
end
