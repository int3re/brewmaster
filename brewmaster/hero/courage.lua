return function(ctx)
    local AB, MS, state, ui = ctx.AB, ctx.MS, ctx.state, ctx.ui
    local ready_ability, allowed, split_wanted = ctx.ready_ability, ctx.allowed, ctx.split_wanted
    local can_act, cast_range, order_done = ctx.can_act, ctx.cast_range, ctx.order_done

    ---@param hero CHero
    ---@return number
    local function hp(hero)
        return 100 * Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))
    end

    ---@param unit CHero
    ---@return boolean
    local function targetable(unit)
        return Entity.IsAlive(unit) and not NPC.HasState(unit, MS.MODIFIER_STATE_INVULNERABLE)
            and not NPC.HasState(unit, MS.MODIFIER_STATE_OUT_OF_GAME)
            and not NPC.HasState(unit, MS.MODIFIER_STATE_UNTARGETABLE)
    end

    ---@param hero CHero
    ---@param pos Vector
    ---@param radius number
    ---@return CHero?
    local function weakest_ally(hero, pos, radius)
        local limit = ui.lc_ally_hp:Get()
        ---@type CHero?
        local best
        local lowest = math.huge
        for _, ally in pairs(Heroes.InRadius(pos, radius, Entity.GetTeamNum(hero), ctx.FRIEND, true, true)) do
            if ally ~= hero and targetable(ally) and not NPC.IsIllusion(ally)
                and not NPC.HasState(ally, MS.MODIFIER_STATE_UNTARGETABLE_ALLIED)
                and not ctx.is_brewling_name(NPC.GetUnitName(ally))
                and pos:Distance2D(Entity.GetAbsOrigin(ally)) <= radius then
                local pct = hp(ally)
                if pct <= limit and pct < lowest then best, lowest = ally, pct end
            end
        end
        return best
    end

    ---Общий кулдаун. Если в комбо нужен каст на себя, союзная автоматика
    ---уступает ему очередь. Сам каст остаётся на выбранном месте в списке.
    ---@param hero CHero
    ---@param target CHero? Цель удерживаемого комбо
    ---@param t number
    ---@param support boolean
    ---@return boolean
    local function courage(hero, target, t, support)
        if state.split_active or t < state.busy_until or t < state.split_cast_until then return false end
        if support then
            if not ui.lc_allies:Get() or t < state.courage_next then return false end
            state.courage_next = t + 0.1
        elseif not allowed(AB.courage) then return false end

        if not NPC.HasShard(hero) or not can_act(hero) or NPC.IsSilenced(hero) or NPC.IsChannellingAbility(hero)
            or not targetable(hero) or ((support or ui.cond_invis:Get()) and NPC.HasState(hero, MS.MODIFIER_STATE_INVISIBLE)) then
            return false
        end
        local drink = ready_ability(hero, AB.courage)
        if not drink or Ability.IsInAbilityPhase(drink) then return false end

        local pos = Entity.GetAbsOrigin(hero)
        local dist = target and pos:Distance2D(Entity.GetAbsOrigin(target)) or math.huge
        local self_cast = target ~= nil and allowed(AB.courage) and dist <= ui.lc_range:Get()
            and hp(hero) <= ui.lc_self_hp:Get() and not NPC.HasState(hero, MS.MODIFIER_STATE_UNTARGETABLE_SELF)
        if (support and self_cast) or (not support and not self_cast) then return false end

        local mana = NPC.GetMana(hero)
        local after = mana - Ability.GetManaCost(drink)
        if after < 0 then return false end
        local ult = NPC.GetAbility(hero, AB.split)
        if ult and Ability.IsInAbilityPhase(ult) then return false end
        if ult and Ability.GetLevel(ult) > 0 and not Ability.IsHidden(ult) and Ability.GetCooldown(ult) <= 0 then
            if ui.lc_mana:Get() and after < Ability.GetManaCost(ult) then return false end
            if target and ui.lc_skip:Get() and allowed(AB.split) and Ability.IsCastable(ult, mana)
                and split_wanted(hero, target, pos, dist) then return false end
        end
        local recipient = hero
        if support then
            local ally = weakest_ally(hero, pos, cast_range(drink, 800))
            if not ally then return false end
            recipient = ally
        end
        -- Не прерывать ручной замах Cinder Brew или Thunder Clap.
        local clap, cinder = NPC.GetAbility(hero, AB.clap), NPC.GetAbility(hero, AB.cinder)
        if (clap and Ability.IsInAbilityPhase(clap)) or (cinder and Ability.IsInAbilityPhase(cinder)) then return false end

        state.reason = support and "Liquid Courage (ally)" or "Liquid Courage (combo)"
        Ability.CastTarget(drink, recipient, false, false, false, ctx.ORDER_ID)
        state.busy_until = t + Ability.GetCastPoint(drink, true) + 0.1
        order_done(t)
        return true
    end

    ctx.courage = courage
end
