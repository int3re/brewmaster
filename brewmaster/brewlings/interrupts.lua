return function(ctx)
    local TP_ITEM, ENEMY, ui, state = ctx.TP_ITEM, ctx.ENEMY, ctx.ui, ctx.state
    local is_spell_immune, guarded, is_focus = ctx.is_spell_immune, ctx.guarded, ctx.is_focus

    ---Долгий замах врага (версия 1.16): способность в фазе каста с замахом от 0.8 с. Возвращает, сколько секунд до
    ---срабатывания (считая от момента, когда замах замечен), и имя способности; nil — такого замаха нет.
    ---@param enemy CHero
    ---@param t number
    ---@return number? left
    ---@return string? name
    local function long_cast(enemy, t)
        local index = Entity.GetIndex(enemy)
        for i = 0, 9 do
            local ability = NPC.GetAbilityByIndex(enemy, i)
            if ability and Ability.IsInAbilityPhase(ability) then
                local point = Ability.GetCastPoint(ability, true)
                if point >= 0.8 then
                    local name = Ability.GetName(ability)
                    local seen = state.cast_seen[index]
                    if not seen or seen.name ~= name or t - seen.time > point + 0.5 then
                        seen = { name = name, time = t }
                        state.cast_seen[index] = seen
                    end
                    return seen.time + point - t, name
                end
            end
        end
        return nil, nil
    end

    ---Запоминает начало долгих замахов у врагов рядом с брюлингами (версия 1.16) — сразу, даже когда сбивать пока
    ---нечем: иначе способность, вышедшая с кулдауна посреди чужого замаха, считала бы его только что начатым.
    ---@param hero CHero
    ---@param t number
    local function watch_casts(hero, t)
        local first = state.brewlings[1]
        if not first or not ui.sp_interrupt_casts:Get() then return end
        for _, enemy in pairs(Heroes.InRadius(Entity.GetAbsOrigin(first.npc), 2000, Entity.GetTeamNum(hero), ENEMY, true, true)) do
            if Entity.IsAlive(enemy) then long_cast(enemy, t) end
        end
    end

    ---Враг применяет канальную способность или телепортируется — его можно сбить станом.
    ---@param enemy CHero
    ---@param channel boolean  считать канальные способности
    ---@param teleport boolean считать TP
    ---@param cast_t? number   версия 1.16: считать и долгий замах; значение — текущее время
    ---@param need? number     сколько секунд нужно, чтобы сбить (по умолчанию 0.45): до конца замаха должно быть не меньше
    ---@return boolean
    local function is_interruptible(enemy, channel, teleport, cast_t, need)
        if cast_t then
            local left = guarded("long_cast", long_cast, enemy, cast_t)      -- ошибка разбора чужих способностей не ломает реакции
            if left and left >= (need or 0.45) then return true end     -- меньше — камень или Cyclone уже не успеют
        end
        if channel and NPC.IsChannellingAbility(enemy) then
            return true    -- по доке NPC.IsChannellingAbility не видит предметы — TP ловим ниже
        end
        if teleport then
            -- TP — канальный предмет item_tpscroll. isReal = false: искать во всех слотах, включая слот свитка.
            local tp = NPC.GetItem(enemy, TP_ITEM, false)
            if tp then
                return Ability.IsChannelling(tp)
            end
            -- свиток не найден — запасной признак: модификатор с "teleporting" в имени (имя не из доки — только поиск)
            for _, modifier in pairs(NPC.GetModifiers(enemy)) do
                if Modifier.GetName(modifier):find("teleporting", 1, true) then return true end
            end
        end
        return false
    end

    ---Ближайший к точке вражеский герой в радиусе, которому можно сбить каст.
    ---Пропускает врагов, по которым сбивающий каст уже летит (interrupt_pending), чтобы не тратить два сразу.
    ---@param hero CHero
    ---@param from Vector
    ---@param radius number
    ---@param channel boolean
    ---@param teleport boolean
    ---@param t number
    ---@param focus_mode? integer  только для Cyclone: что можно сбивать герою, которого бьём (0 — ничего, 1 — TP, 2 — TP, каналы и долгие замахи)
    ---@param need? fun(dist: number): number  версия 1.16: за сколько секунд сбивающий каст сработает по врагу на таком расстоянии
    ---@return CHero? victim
    ---@return number distance
    local function find_interrupt_target(hero, from, radius, channel, teleport, t, focus_mode, need)
        local best, best_dist = nil, math.huge
        for _, enemy in pairs(Heroes.InRadius(from, radius, Entity.GetTeamNum(hero), ENEMY, true, true)) do
            if Entity.IsAlive(enemy) and (state.interrupt_pending[Entity.GetIndex(enemy)] or 0) <= t
                and not is_spell_immune(enemy) then
                local by_channel, by_teleport, by_cast = channel, teleport, ui.sp_interrupt_casts:Get()
                if focus_mode and is_focus(enemy, t) then
                    by_channel, by_teleport, by_cast = channel and focus_mode == 2, teleport and focus_mode >= 1, by_cast and focus_mode == 2
                end
                local dist = Entity.GetAbsOrigin(enemy):Distance2D(from)
                if (by_channel or by_teleport or by_cast)
                    and is_interruptible(enemy, by_channel, by_teleport, by_cast and t or nil, need and need(dist) + 0.05 or nil) then
                    if dist < best_dist then best, best_dist = enemy, dist end
                end
            end
        end
        return best, best_dist
    end

    ---У врага есть готовый свиток телепорта.
    ---@param enemy CHero
    ---@return boolean
    local function can_teleport(enemy)
        local tp = NPC.GetItem(enemy, TP_ITEM, false)
        return tp ~= nil and Ability.GetCooldown(tp) <= 0
    end

    ctx.watch_casts = watch_casts
    ctx.find_interrupt_target = find_interrupt_target
    ctx.can_teleport = can_teleport
end
