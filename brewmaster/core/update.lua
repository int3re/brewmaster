return function(ctx)
    local script, HERO_NAME, AB, ui = ctx.script, ctx.HERO_NAME, ctx.AB, ctx.ui
    local state, can_order, guarded, bind_down = ctx.state, ctx.can_order, ctx.guarded, ctx.bind_down
    local allowed, scan_brewlings, prune_brewlings, anchor_position = ctx.allowed, ctx.scan_brewlings, ctx.prune_brewlings, ctx.anchor_position
    local update_target, use_team_items, clap_standalone, kill_steal = ctx.update_target, ctx.use_team_items, ctx.clap_standalone, ctx.kill_steal
    local refresh_order, HR, hero_combo, emergency_split = ctx.refresh_order, ctx.HR, ctx.hero_combo, ctx.emergency_split
    local pull_check, tp_split, react_brewlings, control_brewlings = ctx.pull_check, ctx.tp_split, ctx.react_brewlings, ctx.control_brewlings
    local escape_brewlings, poll_keys, manual_cast, scan_threats = ctx.escape_brewlings, ctx.poll_keys, ctx.manual_cast, ctx.scan_threats
    local update_stance = ctx.update_stance

    function script.OnUpdate()
        if not ui.enabled:Get() then
            state.hero, state.target = nil, nil
            return
        end
        local hero = Heroes.GetLocal()
        if hero ~= state.last_local then          -- имя героя сравниваем только при смене героя, а не каждый тик
            state.last_local = hero
            state.is_brewmaster = hero ~= nil and NPC.GetUnitName(hero) == HERO_NAME
        end
        if not hero or not state.is_brewmaster then
            state.hero, state.target = nil, nil
            return
        end
        state.hero = hero
        local player = Players.GetLocal()
        if not player or GameRules.IsPaused() then return end

        local t = GameRules.GetGameTime()
        scan_brewlings(hero, t)
        prune_brewlings()
        refresh_order(t)         -- версия 1.9: порядок комбо из меню
        guarded("pull_check", pull_check, t)      -- версия 1.15: куда на деле уехала цель после Fire Pull
        if not Entity.IsAlive(hero) and not state.split_active then
            state.target = nil
            return
        end
        -- версия 1.10: Hit & Run следит за началом замаха героя и без события анимации
        if ui.hr_enabled:Get() and not state.split_active then guarded("hit_run", HR.poll, hero, t) end

        -- при открытом чате/консоли/магазине клавишу комбо не считаем нажатой; неназначенную — тоже
        local key_down = bind_down(ui.key)
        if not key_down then state.hr_moved = false end     -- шаг Hit & Run относится к зажатой клавише комбо
        poll_keys(t)             -- версия 1.4: переключатель побега и клавиши способностей брюлингов
        local have_brewlings = #state.brewlings > 0 and ui.sp_enabled:Get()
        local brewlings_on = have_brewlings and (key_down or ui.sp_auto:Get())
        update_target(hero, anchor_position(hero), key_down or brewlings_on, t)

        -- аварийный Primal Split и стойки: только когда герой сам на поле
        if not state.split_active then
            if allowed(AB.brawler) then scan_threats(hero, t) end
            state.reason = "emergency_split"
            if emergency_split(hero, t) then return end
            state.reason = "tp_split"
            if guarded("tp_split", tp_split, hero, key_down, t) then return end
            state.reason = "auto_stance"
            if update_stance(hero, t) then return end
        end
        if not can_order(t) then return end

        -- версия 1.4: клавиши способностей брюлингов и модуль побега — раньше автоматики
        if #state.brewlings > 0 then
            state.reason = "brewling_key"
            if next(state.manual) and guarded("manual_keys", manual_cast, hero, t) then return end
            state.reason = "escape"
            if state.escape_on and guarded("escape", escape_brewlings, hero, t) then return end
        end

        -- авто-реакции брюлингов (сбить каст, снять бафф) — без клавиши и без цели
        state.reason = "brewling_reaction"
        -- версия 1.18: после реакции одного брюлинга остальные в том же тике делают своё по цели комбо
        if have_brewlings and ui.sp_react:Get() and react_brewlings(hero, t)
            and not (state.split_active and ui.sp_parallel:Get() and Humanizer.IsSafeToCastOrder()) then
            return
        end

        -- версия 1.4: килл-стил и командные предметы — когда герой сам на поле
        if not state.split_active then
            state.reason = "kill_steal"
            if guarded("kill_steal", kill_steal, hero, t) then return end
            state.reason = "team_items"
            if (key_down or ui.team_auto:Get()) and guarded("team_items", use_team_items, hero, t) then return end
        end

        -- Thunder Clap вне комбо: отдельная клавиша или авто
        if not key_down and not state.split_active and clap_standalone(hero, t) then return end

        local target = state.target
        if not target then return end
        state.reason = key_down and "brewlings (combo key)" or "brewlings (no key)"
        if brewlings_on and control_brewlings(hero, player, target, t) then return end
        if key_down and not state.split_active then
            state.reason = "combo (key held)"
            hero_combo(hero, player, target, t)
        end
    end
end
