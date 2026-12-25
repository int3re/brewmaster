return function(ctx)
    local BREWLING_PREFIX, AB, SPLIT_DURATION, MS = ctx.BREWLING_PREFIX, ctx.AB, ctx.SPLIT_DURATION, ctx.MS
    local ENEMY, ui, state, npc_valid = ctx.ENEMY, ctx.ui, ctx.state, ctx.npc_valid

    ---@param hero CHero?
    ---@return boolean
    local function is_valid_target(hero)
        return hero ~= nil and Heroes.Contains(hero) and Entity.IsAlive(hero) and not Entity.IsDormant(hero)
    end

    ---@param name string
    ---@return boolean
    local function is_brewling_name(name)
        return name:sub(1, #BREWLING_PREFIX) == BREWLING_PREFIX
    end

    ---@param name string
    ---@return "earth"|"storm"|"fire"|"void"|"unknown"
    local function brewling_kind(name)
        if name:find("_earth_", 1, true) then return "earth" end
        if name:find("_storm_", 1, true) then return "storm" end
        if name:find("_fire_", 1, true) then return "fire" end
        if name:find("_void_", 1, true) then return "void" end
        return "unknown"
    end



    ---Ищет живых брюлингов игрока и обновляет состояние Primal Split.
    ---Полный перебор NPC дорогой, поэтому идёт раз в секунду, а появление и исчезновение брюлингов
    ---ловят колбэки OnNpcSpawned / OnEntityDestroy — они сбрасывают next_scan и вызывают перебор сразу.
    ---@param hero CHero
    ---@param t number
    local function scan_brewlings(hero, t)
        if t < state.next_scan then return end
        state.next_scan = t + (t < state.fast_scan_until and 0.1 or 1.0)     -- после своего Primal Split — чаще

        local player_id = Hero.GetPlayerID(hero)
        ---@type Brewling[]
        local list = {}
        for _, npc in pairs(NPCs.GetAll()) do
            if Entity.IsAlive(npc) and Entity.IsSameTeam(npc, hero) then
                local name = NPC.GetUnitName(npc)
                if is_brewling_name(name) and NPC.IsControllableByPlayer(npc, player_id) then
                    list[#list + 1] = { npc = npc, kind = brewling_kind(name), index = Entity.GetIndex(npc) }
                end
            end
        end
        table.sort(list, function(a, b) return a.kind < b.kind end)   -- earth первым: он же «якорь» для поиска цели
        -- Одна панда может быть последней выжившей или отдельным Primal Companion.
        -- При повторном сканировании таблицы новые, поэтому сравниваем сами юниты.
        local continuing = false
        if state.split_active then
            for _, current in ipairs(list) do
                for _, old in ipairs(state.brewlings) do
                    if current.npc == old.npc then continuing = true break end
                end
                if continuing then break end
            end
        end
        state.brewlings = list
        local expires = 0
        if list[1] then
            for _, modifier in pairs(NPC.GetModifiers(list[1].npc)) do
                if (Modifier.GetName(modifier) or ""):find("primal_split", 1, true) then
                    expires = math.max(expires, Modifier.GetDieTime(modifier))
                end
            end
        end
        local active = #list >= 2 or expires > t or (continuing and state.split_end > t)
        if not continuing then state.escape_on = false end
        if active and not continuing then
            local ult = NPC.GetAbility(hero, AB.split)
            local level = ult and Ability.GetLevel(ult) or 0
            state.split_end = t + (SPLIT_DURATION[level] or SPLIT_DURATION[#SPLIT_DURATION])
            state.unit_next, state.unit_attack = {}, {}
            state.unit_micro, state.unit_kite, state.interrupt_pending = {}, {}, {}
            state.unit_aggro, state.unit_aggro_tries = {}, {}
            state.wind_walk = {}
            state.focus_next = 0.0
            state.wait_why, state.pull_hold = {}, 0.0
        end
        state.split_active = active

        if expires > t then state.split_end = expires end
    end

    -- Порядок возвращения героя отличается от порядка обработки способностей.
    local return_priority = { earth = 1, storm = 2, fire = 3, void = 4 }

    ---Каждый тик выбрасывает из списка исчезнувших и мёртвых брюлингов (дёшево: в списке 1–4 юнита).
    ---@param t number
    local function prune_brewlings(t)
        local list = state.brewlings
        for i = #list, 1, -1 do
            if not npc_valid(list[i].npc) then table.remove(list, i) end
        end
        if #list == 0 or (#list == 1 and t >= state.split_end) then state.split_active = false end
        state.escape_carrier = nil
        if not state.split_active then
            state.escape_on, state.split_end = false, 0
            return
        end
        local best = math.huge
        for _, brewling in ipairs(list) do
            local rank = return_priority[brewling.kind]
            if rank and rank < best then
                state.escape_carrier, best = brewling, rank
            end
        end
    end

    ---Точка, от которой ищем цель: герой, а во время Primal Split — первый брюлинг.
    ---@param hero CHero
    ---@return Vector
    local function anchor_position(hero)
        local first = state.brewlings[1]
        if state.split_active and first then
            return Entity.GetAbsOrigin(first.npc)
        end
        return Entity.GetAbsOrigin(hero)
    end

    ---@param hero CHero
    ---@param anchor Vector
    ---@return CHero?
    local function find_target(hero, anchor)
        local team = Entity.GetTeamNum(hero)
        if ui.target_mode:Get() == 0 then
            -- Input.GetNearestHeroToCursor уже исключает невидимых, иллюзии и мёртвых (хинт в input.md)
            local nearest = Input.GetNearestHeroToCursor(team, ENEMY)
            if nearest and Entity.GetAbsOrigin(nearest):Distance2D(Input.GetWorldCursorPos()) <= ui.cursor_radius:Get() then
                return nearest
            end
            return nil
        end
        local best, best_dist = nil, math.huge
        for _, enemy in pairs(Heroes.InRadius(anchor, ui.hero_radius:Get(), team, ENEMY, true, true)) do
            if Entity.IsAlive(enemy) then
                local dist = Entity.GetAbsOrigin(enemy):Distance2D(anchor)
                if dist < best_dist then best, best_dist = enemy, dist end
            end
        end
        return best
    end

    ---Вражеский герой с наименьшим здоровьем в радиусе, которого можно атаковать.
    ---@param hero CHero
    ---@param anchor Vector
    ---@param radius number
    ---@return CHero?
    local function find_weakest(hero, anchor, radius)
        local best, best_hp = nil, math.huge
        for _, enemy in pairs(Heroes.InRadius(anchor, radius, Entity.GetTeamNum(hero), ENEMY, true, true)) do
            if Entity.IsAlive(enemy) and not NPC.HasState(enemy, MS.MODIFIER_STATE_INVULNERABLE)
                and not NPC.HasState(enemy, MS.MODIFIER_STATE_ATTACK_IMMUNE) then
                local hp = Entity.GetHealth(enemy)
                if hp < best_hp then best, best_hp = enemy, hp end
            end
        end
        return best
    end

    ---Держит цель, пока она валидна и не убежала слишком далеко; иначе ищет новую.
    ---Во время Primal Split в режиме «Самый слабый враг» цель пересчитывается дважды в секунду.
    ---@param hero CHero
    ---@param anchor Vector
    ---@param wanted boolean
    ---@param t number
    local function update_target(hero, anchor, wanted, t)
        if not wanted then
            state.target = nil
            return
        end
        if state.split_active and ui.mc_focus:Get() == 1 then
            if t >= state.focus_next or not is_valid_target(state.target) then
                state.focus_next = t + 0.5
                state.target = find_weakest(hero, anchor, 1200) or find_target(hero, anchor)
            end
            return
        end
        local target = state.target
        if target and is_valid_target(target) and Entity.GetAbsOrigin(target):Distance2D(anchor) <= 3000 then
            return
        end
        state.target = find_target(hero, anchor)
    end

    ctx.is_valid_target = is_valid_target
    ctx.is_brewling_name = is_brewling_name
    ctx.scan_brewlings = scan_brewlings
    ctx.prune_brewlings = prune_brewlings
    ctx.anchor_position = anchor_position
    ctx.update_target = update_target
end
