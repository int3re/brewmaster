return function(ctx)
    local ORDER_ID, AB, RANGE, DISPEL_RADIUS = ctx.ORDER_ID, ctx.AB, ctx.RANGE, ctx.DISPEL_RADIUS
    local BOULDER_SPEED, ENEMY, ui, state = ctx.BOULDER_SPEED, ctx.ENEMY, ctx.ui, ctx.state
    local cast_range, is_spell_immune, can_act, order_done = ctx.cast_range, ctx.is_spell_immune, ctx.can_act, ctx.order_done
    local guarded, auto_ability, is_escaping, brewling_cast_done = ctx.guarded, ctx.auto_ability, ctx.is_escaping, ctx.brewling_cast_done
    local watch_casts, find_interrupt_target, linkens_blocks, boulder_allowed = ctx.watch_casts, ctx.find_interrupt_target, ctx.linkens_blocks, ctx.boulder_allowed
    local pop_linkens, coil_pull, chrono_save, save_ally = ctx.pop_linkens, ctx.coil_pull, ctx.chrono_save, ctx.save_ally
    local dispel_safe, dispel_summons, has_dispellable_buff, dispel_ally = ctx.dispel_safe, ctx.dispel_summons, ctx.has_dispellable_buff, ctx.dispel_ally
    local target_first = ctx.target_first

    ---Автоматические реакции брюлинга, не зависящие от цели комбо. true — приказ отдан.
    ---@param brewling Brewling
    ---@param hero CHero
    ---@param t number
    ---@return boolean
    local function brewling_react(brewling, hero, t)
        local npc = brewling.npc
        if (state.unit_next[brewling.index] or 0) > t or not can_act(npc) or is_escaping(brewling) then return false end
        local pos = Entity.GetAbsOrigin(npc)

        if brewling.kind == "earth" then
            -- камень в того, кто кастует канальную способность или TP
            local channel, teleport = ui.sp_boulder_channel:Get(), ui.sp_boulder_tp:Get()
            local boulder = (channel or teleport or ui.sp_interrupt_casts:Get()) and auto_ability(npc, AB.boulder) or nil
            if boulder then
                -- версия 1.16: долгий замах сбиваем, только если камень долетит до его конца
                local victim, dist = find_interrupt_target(hero, pos, cast_range(boulder, RANGE.boulder), channel, teleport, t, nil,
                    function(d) return Ability.GetCastPoint(boulder, true) + d / BOULDER_SPEED end)
                if victim and boulder_allowed(victim, dist, boulder, t) then      -- под Linken's — только вслед за Cyclone
                    Ability.CastTarget(boulder, victim, false, false, false, ORDER_ID)
                    -- пока камень летит, другие брюлинги этого врага не сбивают
                    state.interrupt_pending[Entity.GetIndex(victim)] = t + Ability.GetCastPoint(boulder, true) + dist / BOULDER_SPEED + 0.3
                    brewling_cast_done(brewling, boulder, t, victim)
                    return true
                end
            end
        elseif brewling.kind == "storm" then
            -- версия 1.19: Faceless Void накрыл союзника Chronosphere — раньше всего поднимаем Void в Cyclone
            if ui.sp_cyclone_chrono:Get() then
                local lift = auto_ability(npc, AB.cyclone)
                if lift and guarded("chrono", chrono_save, brewling, hero, lift, pos, t) then return true end
            end
            -- Cyclone как второй способ сбить канал/TP: сюда доходим, только если Earth в этом тике камень не кинул
            local cyclone = ui.sp_cyclone_interrupt:Get() and auto_ability(npc, AB.cyclone) or nil
            if cyclone then
                local range = cast_range(cyclone, RANGE.cyclone)
                -- Версия 1.12: враг под Linken's Sphere кастует то, что сбивает камень, — Cyclone сбивает сферу (она его
                -- поглотит, поэтому правило «герой, которого бьём» тут не нужно), а каст собьёт камень, летящий следом.
                local shielded = find_interrupt_target(hero, pos, range, ui.sp_boulder_channel:Get(), ui.sp_boulder_tp:Get(), t)
                if shielded and linkens_blocks(shielded) then
                    if pop_linkens(brewling, shielded, pos, t) then return true end
                else
                    -- версия 1.16: врага ищем дальше дальности Cyclone — Storm подходит сам
                    local speed = math.max(NPC.GetMoveSpeed(npc), 100)
                    local victim, gap = find_interrupt_target(hero, pos, range + ui.sp_cyclone_walk:Get(), true, true, t, ui.sp_cyclone_focus:Get(),
                        function(d) return Ability.GetCastPoint(cyclone, true) + math.max(d - range, 0) / speed end)
                    if victim and not linkens_blocks(victim) and gap > range then
                        NPC.MoveTo(npc, pos:Extend2D(Entity.GetAbsOrigin(victim), gap - range + 60), false, false, false, false, ORDER_ID, true)
                        state.unit_next[brewling.index] = t + 0.2
                        state.unit_attack[brewling.index] = nil
                        order_done(t)
                        return true
                    end
                    if victim and not linkens_blocks(victim) then
                        Ability.CastTarget(cyclone, victim, false, false, false, ORDER_ID)
                        state.interrupt_pending[Entity.GetIndex(victim)] = t + Ability.GetCastPoint(cyclone, true) + 0.5
                        brewling_cast_done(brewling, cyclone, t, victim)
                        return true
                    end
                end
            end
            -- Dispel Magic по союзнику с вражеским дебаффом (версия 1.4) — раньше, чем по вражеским баффам
            if ui.sp_dispel_ally:Get() ~= 0 then
                local ally_dispel = auto_ability(npc, AB.dispel)
                if ally_dispel and guarded("dispel_ally", dispel_ally, brewling, hero, ally_dispel, t) then return true end
            end
            -- Dispel Magic по врагу с положительным эффектом; область 600, поэтому достаём дальше дальности каста
            local dispel = (ui.sp_dispel_ghost:Get() or ui.sp_dispel_buffs:Get()) and auto_ability(npc, AB.dispel) or nil
            if dispel then
                local range = cast_range(dispel, RANGE.dispel)
                local reach = range + DISPEL_RADIUS - 100
                for _, enemy in pairs(Heroes.InRadius(pos, reach, Entity.GetTeamNum(hero), ENEMY, true, true)) do
                    if Entity.IsAlive(enemy) and not is_spell_immune(enemy) and has_dispellable_buff(enemy, t) then
                        local enemy_pos = Entity.GetAbsOrigin(enemy)
                        local point = pos:Extend2D(enemy_pos, math.min(pos:Distance2D(enemy_pos), range))
                        if dispel_safe(hero, point) then
                            Ability.CastPosition(dispel, point, false, false, false, ORDER_ID, true)
                            brewling_cast_done(brewling, dispel, t, enemy)
                            return true
                        end
                    end
                end
            end
            -- версия 1.11: Dispel Magic по вражеским призванным существам — после баффов и дебаффов героев
            if ui.sp_dispel_summons:Get() then
                local summon_dispel = auto_ability(npc, AB.dispel)
                if summon_dispel and guarded("dispel_summons", dispel_summons, brewling, hero, summon_dispel, pos, t) then return true end
            end
        elseif brewling.kind == "fire" then
            -- версия 1.15: сейв союзника — и без клавиши, и при выключенном направлении рывка
            -- версия 1.18: но не раньше цели комбо, если рывок по настройке сначала идёт в неё
            if ui.sp_save:Get() and not target_first(hero, state.target, pos, t) then
                local save_pull = auto_ability(npc, AB.pull)
                if save_pull and guarded("save_ally", save_ally, brewling, hero, save_pull, pos, t) then return true end
            end
            -- версия 1.13: порвать Dream Coil союзного Puck — пока Fire Pull отмечен в «Используемых способностях»
            local pull = ui.sp_pull_coil:Get() and auto_ability(npc, AB.pull) or nil
            if pull and guarded("coil", coil_pull, brewling, hero, pull, pos, t) then return true end
        end
        return false
    end

    ---@param hero CHero
    ---@param t number
    ---@return boolean
    local function react_brewlings(hero, t)
        if t < state.react_next then return false end
        state.react_next = t + 0.15
        guarded("watch_casts", watch_casts, hero, t)
        -- версия 1.18: реакции разных брюлингов — в одном тике, если спам-фильтр чита пропустит ещё приказ
        local parallel, issued = ui.sp_parallel:Get(), false
        for _, brewling in ipairs(state.brewlings) do
            if issued and not (parallel and Humanizer.IsSafeToCastOrder()) then break end
            if brewling_react(brewling, hero, t) then issued = true end
        end
        return issued
    end

    ctx.react_brewlings = react_brewlings
end
