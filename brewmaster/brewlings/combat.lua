return function(ctx)
    local ORDER_ID, AB, RANGE, SPLIT = ctx.ORDER_ID, ctx.AB, ctx.RANGE, ctx.SPLIT
    local PULL_DISTANCE, MS, ENEMY, ui = ctx.PULL_DISTANCE, ctx.MS, ctx.ENEMY, ctx.ui
    local state, cast_range, is_spell_immune, is_disabled = ctx.state, ctx.cast_range, ctx.is_spell_immune, ctx.is_disabled
    local can_act, log_line, order_done, guarded = ctx.can_act, ctx.log_line, ctx.order_done, ctx.guarded
    local auto_ability, is_focus, is_escaping, brewling_cast_done = ctx.auto_ability, ctx.is_focus, ctx.is_escaping, ctx.brewling_cast_done
    local fire_pull, linkens_blocks, boulder_allowed, pop_linkens = ctx.fire_pull, ctx.linkens_blocks, ctx.boulder_allowed, ctx.pop_linkens
    local should_reserve_boulder, coil_pull, save_ally, pull_destination = ctx.should_reserve_boulder, ctx.coil_pull, ctx.save_ally, ctx.pull_destination
    local waits, target_first, brewling_move, brewling_micro = ctx.waits, ctx.target_first, ctx.brewling_move, ctx.brewling_micro

    ---Ближайший к точке вражеский герой, кроме основной цели, которого можно законтролить.
    ---@param hero CHero
    ---@param from Vector
    ---@param main CHero
    ---@param radius number
    ---@param t number
    ---@param near? Vector  версия 1.16: брать ближайшего к этой точке (цели комбо) и не дальше 900 от неё
    ---@return CHero?
    local function find_secondary(hero, from, main, radius, t, near)
        local best, best_dist = nil, math.huge
        for _, enemy in pairs(Heroes.InRadius(from, radius, Entity.GetTeamNum(hero), ENEMY, true, true)) do
            if enemy ~= main and Entity.IsAlive(enemy) and not is_spell_immune(enemy) and not is_disabled(enemy)
                and not is_focus(enemy, t) and not linkens_blocks(enemy) then
                local dist = Entity.GetAbsOrigin(enemy):Distance2D(near or from)
                if dist < best_dist and (not near or dist <= 900) then best, best_dist = enemy, dist end
            end
        end
        return best
    end

    ---Один приказ одному брюлингу. true — приказ отдан.
    ---@param brewling Brewling
    ---@param player CPlayer
    ---@param target CHero
    ---@param t number
    ---@return boolean
    local function attack(brewling, player, target, t)
        local npc = brewling.npc
        -- Атака цели: при смене цели; если брюлинг перестал бить — не чаще раза в секунду; и раз в 2.5 с для страховки.
        local target_index = Entity.GetIndex(target)
        local last = state.unit_attack[brewling.index]
        local since = last and t - last.time or math.huge
        if not last or last.index ~= target_index or since > 2.5 or (since > 1.0 and not NPC.IsAttacking(npc)) then
            Player.AttackTarget(player, npc, target, false, false, false, ORDER_ID, true)
            state.unit_attack[brewling.index] = { index = target_index, time = t }
            state.attacked_recent[target_index] = t
            state.act = brewling.kind .. ": attack " .. NPC.GetUnitName(target)
            order_done(t)
            return true
        end
        return false
    end

    ---@param brewling Brewling
    ---@param hero CHero
    ---@param player CPlayer
    ---@param target CHero
    ---@param t number
    ---@return boolean
    local function brewling_act(brewling, hero, player, target, t)
        local npc = brewling.npc
        if (state.unit_next[brewling.index] or 0) > t or not can_act(npc) or is_escaping(brewling) then return false end
        -- версия 1.19: Storm идёт поднимать Void из купола — ни микроконтроль, ни комбо его не разворачивают
        if brewling.kind == "storm" and t < state.storm_busy_until then return false end

        local issued, hold = brewling_micro(brewling, hero, player, t)
        if issued then return true end
        if hold then return false end

        local pos = Entity.GetAbsOrigin(npc)
        local target_pos = Entity.GetAbsOrigin(target)
        local dist = pos:Distance2D(target_pos)
        local immune = is_spell_immune(target)

        if brewling.kind == "earth" then
            -- версия 1.18: замах камня уже идёт — никаким новым приказом его не сбиваем. Спрашиваем у самой способности:
            -- считает ли IsCastable способность готовой во время её же замаха, дока не говорит
            local hurl = NPC.GetAbility(npc, AB.boulder)
            if hurl and Ability.IsInAbilityPhase(hurl) then return false end
            local boulder = ui.sp_boulder_stun:Get() and auto_ability(npc, AB.boulder) or nil
            if boulder then
                -- Версия 1.18: бросок приказывается и чуть издалека — Earth сам доходит до дальности и бросает сразу
                -- (раньше он шёл приказом атаки, а камень ждал следующего тика уже в дальности). Причина, по которой
                -- камень не летит, пишется в журнал.
                local range = cast_range(boulder, RANGE.boulder)
                ---@type string?
                local why = nil
                if immune then
                    why = "boulder: the target is spell immune"
                elseif is_disabled(target) then
                    why = "boulder: the target is already disabled"
                elseif dist > range + ui.sp_boulder_walk:Get() then
                    why = "boulder: the target is out of reach"
                elseif not boulder_allowed(target, dist, boulder, t) then
                    why = "boulder: Linken's Sphere"
                elseif should_reserve_boulder(hero, pos, range + 200, t) then
                    why = "boulder: kept for an enemy TP"
                end
                waits(brewling, why, t)
                if not why then
                    Ability.CastTarget(boulder, target, false, false, false, ORDER_ID)
                    brewling_cast_done(brewling, boulder, t, target)
                    return true
                end
            end
        elseif brewling.kind == "storm" then
            -- Версия 1.14: удар из Wind Walk. После каста невидимость наступает через fade_time — до этого Storm не
            -- атакует (невидимость спала бы без прибавки урона), а подходит, если цель дальше дальности атаки; затем —
            -- приказ атаки. Пока удар не нанесён, остальное в комбо Storm не применяет.
            local strike = state.wind_walk[brewling.index]
            if strike then
                if t >= strike.give_up
                    or (strike.ordered and t >= strike.ordered + 0.3 and not NPC.HasState(npc, MS.MODIFIER_STATE_INVISIBLE)) then
                    state.wind_walk[brewling.index] = nil       -- удар нанесён (невидимость спала) либо не сложилось
                elseif t < strike.attack_at then
                    local reach = NPC.GetAttackRange(npc) + NPC.GetAttackRangeBonus(npc) + NPC.GetHullRadius(npc) + NPC.GetHullRadius(target)
                    if dist > reach and not strike.moved then
                        strike.moved = true
                        brewling_move(brewling, pos:Extend2D(target_pos, dist - reach + 50), 0.1, t)
                        return true
                    end
                    return false
                elseif not strike.ordered then
                    Player.AttackTarget(player, npc, target, false, false, false, ORDER_ID, true)
                    strike.ordered = t
                    state.unit_attack[brewling.index] = { index = Entity.GetIndex(target), time = t }
                    state.attacked_recent[Entity.GetIndex(target)] = t
                    order_done(t)
                    return true
                elseif not state.unit_attack[brewling.index] then
                    -- манёвр (например, уход из-под башни) сбил приказ атаки — отдаём его заново
                    Player.AttackTarget(player, npc, target, false, false, false, ORDER_ID, true)
                    strike.ordered = t
                    state.unit_attack[brewling.index] = { index = Entity.GetIndex(target), time = t }
                    order_done(t)
                    return true
                else
                    return false                                 -- приказ атаки отдан: ждём удара
                end
            end
            -- версия 1.12: цель под Linken's Sphere — Cyclone сбивает сферу, следом летит камень Earth
            -- (если камень бережётся под чужой TP, Earth его не бросит — тогда и Cyclone на сферу не тратим)
            if ui.sp_boulder_stun:Get() and not is_disabled(target)
                and not should_reserve_boulder(hero, pos, RANGE.boulder + 200, t)
                and pop_linkens(brewling, target, pos, t) then
                return true
            end
            local mode = ui.sp_cyclone:Get()
            local cyclone = mode ~= 0 and auto_ability(npc, AB.cyclone) or nil
            if cyclone then
                local range = cast_range(cyclone, RANGE.cyclone)
                ---@type CHero?
                local victim = nil
                if mode == 1 then
                    -- версия 1.16: другой враг — ближайший к цели комбо; если он вне дальности, Storm подходит
                    victim = find_secondary(hero, pos, target, range + ui.sp_cyclone_walk:Get(), t, target_pos)
                    if victim then
                        local victim_pos = Entity.GetAbsOrigin(victim)
                        local gap = pos:Distance2D(victim_pos) - range
                        if gap > 0 then
                            brewling_move(brewling, pos:Extend2D(victim_pos, gap + 60), 0.2, t)
                            return true
                        end
                    end
                elseif not immune and not is_disabled(target) and dist <= range and not linkens_blocks(target) then
                    victim = target
                end
                if victim then
                    Ability.CastTarget(cyclone, victim, false, false, false, ORDER_ID)
                    brewling_cast_done(brewling, cyclone, t, victim)
                    return true
                end
            end
            local ww_mode = ui.sp_wind_walk:Get()
            local wind_walk = ww_mode ~= 0 and auto_ability(npc, AB.wind_walk) or nil
            if wind_walk then
                local attack_range = NPC.GetAttackRange(npc)
                if ww_mode == 1 then
                    -- догнать далёкую цель (как было до 1.14)
                    if dist > attack_range + 150 then
                        Ability.CastNoTarget(wind_walk, false, false, false, ORDER_ID)
                        brewling_cast_done(brewling, wind_walk, t)
                        return true
                    end
                elseif dist <= attack_range + 400 and not NPC.HasState(target, MS.MODIFIER_STATE_ATTACK_IMMUNE)
                    and not NPC.HasState(npc, MS.MODIFIER_STATE_INVISIBLE) then
                    -- удар из невидимости: каст, затем (см. начало ветки) пауза на fade_time и приказ атаки
                    Ability.CastNoTarget(wind_walk, false, false, false, ORDER_ID)
                    state.wind_walk[brewling.index] = { attack_at = t + SPLIT.ww_fade + 0.1, give_up = t + 4.0 }
                    brewling_cast_done(brewling, wind_walk, t)
                    return true
                end
            end
        elseif brewling.kind == "fire" then
            -- Fire Pull: тянет цель в выбранную сторону. Не пробивает иммунитет к магии (ENEMIES_NO).
            -- версия 1.18: замах рывка уже идёт — никаким новым приказом его не сбиваем (как у камня Earth)
            local own_pull = NPC.GetAbility(npc, AB.pull)
            if own_pull and Ability.IsInAbilityPhase(own_pull) then return false end
            local pull = auto_ability(npc, AB.pull)       -- версия 1.17: переключатель — пункт Fire Pull в «Используемых способностях»
            -- версия 1.18: по настройке рывок сначала идёт в цель комбо; союзника Fire спасает, когда тянуть её нельзя
            local first = pull ~= nil and target_first(hero, target, pos, t)
            -- версия 1.15: сейв союзника (работает и при выключенном направлении рывка)
            if pull and not first and ui.sp_save:Get() and guarded("save_ally", save_ally, brewling, hero, pull, pos, t) then return true end
            -- версия 1.13: сначала — порвать Dream Coil союзного Puck (любому врагу на привязи рядом, не только цели)
            if pull and ui.sp_pull_coil:Get() and guarded("coil", coil_pull, brewling, hero, pull, pos, t) then return true end
            if pull and ui.sp_pull:Get() ~= 0 and t >= state.pull_hold then
                -- Версия 1.18: рывок приказывается издалека (Fire сам добегает на 150 и тянет) и повторяется с новой
                -- точкой направления, пока каста нет; приказ атаки в это время Fire не получает. Раньше приказ шёл
                -- только вплотную, а через 0.6 с его мог перебить приказ атаки.
                local edge_dist = dist - NPC.GetHullRadius(npc) - NPC.GetHullRadius(target)
                ---@type string?, Vector?
                local why, destination = nil, nil
                if immune then
                    why = "pull: the target is spell immune"
                elseif linkens_blocks(target) then
                    why = "pull: Linken's Sphere"
                elseif edge_dist > cast_range(pull, RANGE.pull) + 50 + ui.sp_pull_walk:Get() then
                    why = "pull: the target is out of reach"
                else
                    destination = pull_destination(hero, target, target_pos)
                    if not destination then why = "pull: no direction for mode " .. ui.sp_pull:Get() end
                end
                waits(brewling, why, t)
                if destination then
                    -- приказы идут, а каста нет дольше 3 с: 2 с Fire просто бьёт цель, потом пробуем снова
                    local watch = state.pull_watch
                    if watch and not watch.cast and watch.victim == target and t - watch.ordered < 1.5 and t - watch.first > 3.0 then
                        log_line(string.format("fire_pull: %d order(s) in %.1f s gave no cast, Fire attacks for 2 s, %.1f", watch.count, t - watch.first, t))
                        state.pull_watch, state.pull_hold = nil, t + 2.0
                    else
                        local length = PULL_DISTANCE[Ability.GetLevel(pull)] or PULL_DISTANCE[#PULL_DISTANCE]
                        return fire_pull(brewling, pull, target, target_pos:Extend2D(destination, length),
                            "direction mode " .. ui.sp_pull:Get(), t)
                    end
                end
            end
        elseif brewling.kind == "void" then
            local pulse = auto_ability(npc, AB.pulse)
            if pulse and not immune and dist <= RANGE.pulse - 50 then
                Ability.CastNoTarget(pulse, false, false, false, ORDER_ID)
                brewling_cast_done(brewling, pulse, t)
                return true
            end
        end

        return attack(brewling, player, target, t)
    end

    ---@param player CPlayer
    ---@param target CHero
    ---@param t number
    local function attack_chaser(player, target, t)
        if NPC.HasState(target, MS.MODIFIER_STATE_INVULNERABLE) or NPC.HasState(target, MS.MODIFIER_STATE_ATTACK_IMMUNE) then return end
        for _, brewling in ipairs(state.brewlings) do
            local npc = brewling.npc
            if not is_escaping(brewling) and (state.unit_next[brewling.index] or 0) <= t and can_act(npc)
                and (brewling.kind ~= "storm" or t >= state.storm_busy_until)
                and Entity.GetAbsOrigin(npc):Distance2D(Entity.GetAbsOrigin(target)) <= 1200
                and attack(brewling, player, target, t) then return end
        end
    end

    ---@param hero CHero
    ---@param player CPlayer
    ---@param target CHero
    ---@param t number
    ---@return boolean
    local function control_brewlings(hero, player, target, t)
        -- Версия 1.18: приказ получает каждый брюлинг, которому есть что делать, в одном тике — камень, рывок и Cyclone
        -- уходят вместе (раньше — один приказ на всех за «Паузу между приказами»). Следующий приказ в том же тике
        -- отдаётся, только пока спам-фильтр чита его пропустит.
        local parallel, issued = ui.sp_parallel:Get(), false
        for _, brewling in ipairs(state.brewlings) do
            if issued and not (parallel and Humanizer.IsSafeToCastOrder()) then break end
            if brewling_act(brewling, hero, player, target, t) then issued = true end
        end
        return issued
    end

    ctx.attack_chaser = attack_chaser
    ctx.control_brewlings = control_brewlings
end
