return function(ctx)
    local script, state, ui = ctx.script, ctx.state, ctx.ui
    local update_hero, reset_match, bind_scope = ctx.update_hero, ctx.reset_match, ctx.bind_scope

    -- В демо объект может остаться прежним при смене персонажа. Проверяем имя
    -- и назначенного героя игрока. Выделение панды во время Split ничего не меняет.
    ---@return CHero?, CPlayer?, boolean
    local function resolve()
        if Engine.IsInGame and Engine.IsInGame() == false then return nil, nil, false end
        local player = Players.GetLocal()
        local hero = player and Heroes.GetLocal()
        if not player or not hero then return nil, nil, false end
        if NPC.GetUnitName(hero) ~= ctx.HERO_NAME or (Player.GetAssignedHero and Player.GetAssignedHero(player) ~= hero) then
            return nil, nil, true
        end
        if not ui.enabled:Get() then return nil, nil, false end
        return hero, player, false
    end

    local function refresh()
        local ok, hero, player, other = pcall(resolve)
        if not ok then hero, player, other = nil, nil, false end
        if state.hero and state.hero ~= hero then
            -- Порядок комбо принадлежит профилю, повторно объявлять его при переключении не нужно.
            local order, line = state.order, state.order_line
            reset_match()
            state.order, state.order_line = order, line
        end
        state.hero = hero
        bind_scope(hero ~= nil, other)
        return hero, player
    end

    -- Между сменой героя и следующим OnUpdate уже могут поступить клики и приказы.
    -- При выходе из матча OnUpdateEx остаётся доступен загрузчику.
    local function scoped(callback, pass, draw)
        return function(...)
            if (not draw and not state.hero) or not refresh() then return pass end
            return callback(...)
        end
    end
    for name, callback in pairs(script) do
        if name ~= "OnUpdateEx" then
            local input = name == "OnKeyEvent" or name == "OnPrepareUnitOrders"
            script[name] = scoped(callback, input or nil, name == "OnDraw")
        end
    end

    function script.OnUpdate()
        local hero, player = refresh()
        if hero and player then update_hero(hero, player) end
    end

    function script.OnGameEnd()
        reset_match()
        bind_scope(false, false)
    end
end
