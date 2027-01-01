return function(ctx)
    local ORDER_ID, AB, RANGE, MS = ctx.ORDER_ID, ctx.AB, ctx.RANGE, ctx.MS
    local ui, state, cast_range, ready_ability = ctx.ui, ctx.state, ctx.cast_range, ctx.ready_ability
    local item_ready, is_spell_immune, can_act, order_done = ctx.item_ready, ctx.is_spell_immune, ctx.can_act, ctx.order_done
    local guarded, allowed, auto_ability, refresh_inventory = ctx.guarded, ctx.allowed, ctx.auto_ability, ctx.refresh_inventory
    local use_items, try_clap, split_wanted, HR = ctx.use_items, ctx.try_clap, ctx.split_wanted, ctx.HR

    ---Один шаг комбо героя: максимум один приказ за вызов.
    ---@param hero CHero
    ---@param player CPlayer
    ---@param target CHero
    ---@param t number
    local function hero_combo(hero, player, target, t)
        if not can_act(hero) or t < state.busy_until then return end
        refresh_inventory(hero, t)

        local my_pos = Entity.GetAbsOrigin(hero)
        local target_pos = Entity.GetAbsOrigin(target)
        local dist = my_pos:Distance2D(target_pos)
        local mana = NPC.GetMana(hero)
        local immune = is_spell_immune(target)
        local silenced = NPC.IsSilenced(hero)
        local muted = NPC.HasState(hero, MS.MODIFIER_STATE_MUTED)

        local cinder = not silenced and auto_ability(hero, AB.cinder) or nil
        local clap = not silenced and auto_ability(hero, AB.clap) or nil
        local spells_left = cinder ~= nil or clap ~= nil

        -- 0. В невидимости (Shadow Blade, Silver Edge и т.п.) ничего не применяем — только атака из невидимости
        local stealth = ui.cond_invis:Get() and NPC.HasState(hero, MS.MODIFIER_STATE_INVISIBLE)
        if stealth then
            muted, cinder, clap = true, nil, nil
        end

        -- Шаги в порядке списка «Combo order» (версия 1.9): выполняется первый шаг, которому есть что делать.
        -- wait_split — выше Primal Split стоит способность, которую ещё можно применить.
        local wait_split = false
        for _, id in ipairs(state.order) do
            if id == "Blink" then
                local blink = state.blink
                if blink and not muted and allowed("item:Blink") and dist > ui.blink_min:Get()
                    and not NPC.HasState(hero, MS.MODIFIER_STATE_ROOTED) and item_ready(blink, mana) then
                    local range = cast_range(blink, RANGE.blink) - 20     -- за пределами дальности блинк короче
                    if dist <= range + 400 then
                        local step = math.min(dist - ui.blink_gap:Get(), range)
                        if step > 200 then
                            Ability.CastPosition(blink, my_pos:Extend2D(target_pos, step), false, false, false, ORDER_ID, true)
                            order_done(t, 0.05)
                            return
                        end
                    end
                end
            elseif id == "Disables and buffs" then
                -- предметы первой группы: защита, дизейблы, усиление урона (BKB, Abyssal, Veil ...)
                if not muted and ui.combo_order:Get(id) and use_items(hero, target, dist, 1, spells_left, mana, t) then return end
            elseif id == "Other items" then
                if not muted and ui.combo_order:Get(id) and use_items(hero, target, dist, 2, spells_left, mana, t) then return end
            elseif id == "Cinder Brew" then
                -- не пробивает иммунитет к магии: SpellImmunityType = ENEMIES_NO
                if cinder then
                    if not immune and dist <= cast_range(cinder, RANGE.cinder) then
                        Ability.CastPosition(cinder, target_pos, false, false, false, ORDER_ID, true)
                        state.busy_until = t + Ability.GetCastPoint(cinder, true) + 0.1
                        order_done(t)
                        return
                    end
                    wait_split = true
                end
            elseif id == "Thunder Clap" then
                -- цель в радиусе и набралось нужное число героев (при необходимости — подшаг к центру группы)
                if clap then
                    if not immune and try_clap(hero, clap, my_pos, ui.clap_min:Get(), t, target_pos, ui.clap_step:Get()) then
                        return
                    end
                    wait_split = true
                end
            elseif id == "Liquid Courage" then
                if not silenced and not stealth and guarded("courage", ctx.courage, hero, target, t, false) then return end
            elseif id == "Primal Split" then
                if allowed(AB.split) and not silenced and not stealth and not (wait_split and ui.split_wait:Get())
                    and split_wanted(hero, target, my_pos, dist) then
                    local ult = ready_ability(hero, AB.split)
                    if ult then
                        Ability.CastNoTarget(ult, false, false, false, ORDER_ID)
                        state.busy_until = t + Ability.GetCastPoint(ult, true) + 0.1
                        state.fast_scan_until, state.split_cast_until = t + 3.0, state.busy_until + 0.6
                        order_done(t)
                        return
                    end
                end
            end
        end

        -- Атака цели — всегда последней. Приказ отдаём при смене цели; если герой перестал бить — не чаще раза в 0.6 с;
        --    и раз в 2 с на случай, если игрок сам увёл героя другим приказом.
        local target_index = Entity.GetIndex(target)
        -- Версия 1.10: Hit & Run — шаг между ударами. Пока начало замаха неизвестно, действует правило ниже; после шага
        -- (hr_moved) оно же отдаёт приказ атаки заново.
        if ui.hr_enabled:Get()
            and guarded("hit_run", HR.step, hero, target, t, my_pos, target_pos, dist, state.attack_index == target_index) == true then
            return
        end
        local since = t - state.attack_time
        if state.attack_index ~= target_index or state.hr_moved or since > 2.0 or (since > 0.6 and not NPC.IsAttacking(hero)) then
            Player.AttackTarget(player, hero, target, false, false, false, ORDER_ID, true)
            state.attack_index, state.attack_time, state.hr_moved = target_index, t, false
            HR.attacking(hero, t)        -- в режиме смены по приказу
            state.attacked_recent[target_index] = t
            order_done(t)
        end
    end

    ctx.hero_combo = hero_combo
end
