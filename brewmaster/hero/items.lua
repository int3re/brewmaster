return function(ctx)
    local ORDER_ID, BLINKS, ITEMS, TEAM_ITEMS = ctx.ORDER_ID, ctx.BLINKS, ctx.ITEMS, ctx.TEAM_ITEMS
    local MS, ENEMY, FRIEND, ui = ctx.MS, ctx.ENEMY, ctx.FRIEND, ctx.ui
    local state, cast_range, item_ready, is_spell_immune = ctx.state, ctx.cast_range, ctx.item_ready, ctx.is_spell_immune
    local is_disabled, can_act, pierces_immunity, order_done = ctx.is_disabled, ctx.can_act, ctx.pierces_immunity, ctx.order_done
    local allowed = ctx.allowed

    ---Кэш инвентаря: какие предметы из ITEMS есть у героя и включены в меню, и какой у него Blink.
    ---Обновляется раз в секунду и сразу после OnUnitInventoryUpdated или смены списка в меню —
    ---вместо ~45 запросов NPC.GetItem на каждый тик комбо.
    ---@param hero CHero
    ---@param t number
    local function refresh_inventory(hero, t)
        if t < state.inventory_next then return end
        state.inventory_next = t + 1.0

        ---@type OwnedItem[]
        local list = {}
        for _, def in ipairs(ITEMS) do
            -- версия 1.19: через allowed() — у предмета тот же переключатель, что и метка на его слоте в HUD
            if allowed("item:" .. def.label) then
                for _, name in ipairs(def.names) do
                    local item = NPC.GetItem(hero, name, true)   -- isReal = true: слоты 1-6 и нейтральный
                    if item then
                        list[#list + 1] = { def = def, item = item }
                        break
                    end
                end
            end
        end
        state.inventory = list

        state.blink = nil
        for _, name in ipairs(BLINKS) do
            local item = NPC.GetItem(hero, name, true)
            if item then
                state.blink = item
                break
            end
        end
    end

    -- формат приказа Fire Pull поменяли руками — автоподбор начинает заново (свою запись в меню он помечает сам)
    ui.sp_pull_format:SetCallback(function()
        if state.pull_setting then return end
        state.pull_format, state.pull_good = nil, nil
    end, false)
    ui.items:SetCallback(function() state.inventory_next = 0.0 end, false)
    ui.neutral:SetCallback(function() state.inventory_next = 0.0 end, false)

    ---Пытается применить один предмет заданной фазы из кэша инвентаря. true — приказ отдан.
    ---@param hero CHero
    ---@param target CHero
    ---@param dist number
    ---@param phase 1|2
    ---@param spells_left boolean  ещё есть доступные Cinder Brew / Thunder Clap
    ---@param mana number
    ---@param t number
    ---@return boolean
    local function use_items(hero, target, dist, phase, spells_left, mana, t)
        local immune = is_spell_immune(target)
        local disabled = is_disabled(target)
        -- для направленных предметов считаем дистанцию между краями моделей: герой, стоящий вплотную,
        -- находится от центра цели дальше 150 (дальность Abyssal Blade); если чуть не хватит — герой сам подойдёт
        local edge_dist = dist - NPC.GetHullRadius(hero) - NPC.GetHullRadius(target)

        -- Linken's Sphere: 0 — кидать всё равно, 1 — не кидать направленное, 2 — сначала сбить предметом из списка.
        -- Пока защита висит и сбить нечем, направленные предметы не тратятся (как в режиме 1).
        local linkens_mode = ui.linkens_mode:Get()
        local linkens = linkens_mode ~= 0 and NPC.IsLinkensProtected(target)
        if linkens and linkens_mode == 2 then
            for _, owned in ipairs(state.inventory) do
                local def, item = owned.def, owned.item
                if def.kind == "target" and ui.linkens_breakers:Get(def.label) and item_ready(item, mana)
                    and edge_dist <= cast_range(item, def.range)
                    and not (def.charges and Item.GetCurrentCharges(item) <= 0)
                    and not (immune and not pierces_immunity(item)) then
                    Ability.CastTarget(item, target, false, false, false, ORDER_ID)
                    order_done(t)
                    return true
                end
            end
        end

        local hp_pct = Entity.GetHealth(hero) / math.max(Entity.GetMaxHealth(hero), 1) * 100
        for _, owned in ipairs(state.inventory) do
            local def, item = owned.def, owned.item
            if def.phase == phase and item_ready(item, mana) then
                local on_enemy = def.kind == "target" or def.kind == "point"   -- эффект ложится на врага
                local ok
                if def.kind == "notarget" or def.kind == "self" then
                    ok = dist <= def.range
                elseif def.kind == "target" then
                    ok = edge_dist <= cast_range(item, def.range)
                else
                    ok = dist <= cast_range(item, def.range)
                end
                if def.min_range and dist < def.min_range then ok = false end
                if def.disable and disabled then ok = false end
                if def.after_spells and spells_left then ok = false end
                if def.charges and Item.GetCurrentCharges(item) <= 0 then ok = false end
                if on_enemy and immune and not pierces_immunity(item) then ok = false end
                if def.kind == "target" and linkens then ok = false end
                -- условия версии 1.4
                if def.hp_below and hp_pct > ui[def.hp_below]:Get() then ok = false end
                if def.hp_above and hp_pct < ui[def.hp_above]:Get() then ok = false end
                if def.needs_spells and not spells_left then ok = false end
                if def.stun_opt and disabled and not ui.cond_stun:Get(def.label) then ok = false end
                if def.no_root and NPC.HasState(hero, MS.MODIFIER_STATE_ROOTED) then ok = false end
                if ok then
                    if def.kind == "target" then
                        Ability.CastTarget(item, target, false, false, false, ORDER_ID)
                    elseif def.kind == "self" then
                        Ability.CastTarget(item, hero, false, false, false, ORDER_ID)
                    elseif def.kind == "point" then
                        Ability.CastPosition(item, Entity.GetAbsOrigin(target), false, false, false, ORDER_ID, true)
                    else
                        Ability.CastNoTarget(item, false, false, false, ORDER_ID)
                    end
                    if def.channel then
                        state.busy_until = t + def.channel + 0.3      -- канал: не перебивать следующими приказами
                    end
                    order_done(t)
                    return true
                end
            end
        end
        return false
    end

    ---Командные предметы (версия 1.4): применяются, когда в радиусе предмета набралось нужное число союзных героев
    ---(считая себя) и рядом есть вражеский герой; лечащим нужен ещё и раненый союзник. Проверка 4 раза в секунду.
    ---@param hero CHero
    ---@param t number
    ---@return boolean
    local function use_team_items(hero, t)
        if t < state.team_next then return false end
        state.team_next = t + 0.25
        if not can_act(hero) or t < state.busy_until or NPC.HasState(hero, MS.MODIFIER_STATE_MUTED) then return false end
        if ui.cond_invis:Get() and NPC.HasState(hero, MS.MODIFIER_STATE_INVISIBLE) then return false end
        local pos, team, mana = Entity.GetAbsOrigin(hero), Entity.GetTeamNum(hero), NPC.GetMana(hero)
        ---@type boolean?
        local fight = nil
        for i, def in ipairs(TEAM_ITEMS) do
            local need = ui.team[i]:Get()
            local item = need > 0 and NPC.GetItem(hero, def.name, true) or nil
            if item and Ability.IsCastable(item, mana) then
                if fight == nil then
                    fight = false
                    for _, enemy in pairs(Heroes.InRadius(pos, 1400, team, ENEMY, true, true)) do
                        if Entity.IsAlive(enemy) then fight = true; break end
                    end
                end
                if not fight then return false end
                -- себя считаем отдельно: попадает ли локальный герой в Heroes.InRadius с TEAM_FRIEND, дока не говорит
                local allies = 1
                local hurt = Entity.GetHealth(hero) / math.max(Entity.GetMaxHealth(hero), 1) < 0.75
                for _, ally in pairs(Heroes.InRadius(pos, def.radius, team, FRIEND, true, true)) do
                    if ally ~= hero and Entity.IsAlive(ally) then
                        allies = allies + 1
                        if Entity.GetHealth(ally) / math.max(Entity.GetMaxHealth(ally), 1) < 0.75 then hurt = true end
                    end
                end
                if allies >= need and (hurt or not def.heal) then
                    Ability.CastNoTarget(item, false, false, false, ORDER_ID)
                    order_done(t)
                    return true
                end
            end
        end
        return false
    end

    ctx.refresh_inventory = refresh_inventory
    ctx.use_items = use_items
    ctx.use_team_items = use_team_items
end
