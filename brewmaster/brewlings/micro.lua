return function(ctx)
    local ORDER_ID, AB, ENEMY, FRIEND = ctx.ORDER_ID, ctx.AB, ctx.ENEMY, ctx.FRIEND
    local ui, state, order_done, auto_ability = ctx.ui, ctx.state, ctx.order_done, ctx.auto_ability

    ---Ближайший к точке живой вражеский герой в радиусе и расстояние до него.
    ---@param hero CHero
    ---@param pos Vector
    ---@param radius number
    ---@return CHero? enemy
    ---@return number distance
    local function nearest_enemy(hero, pos, radius)
        local best, best_dist = nil, math.huge
        for _, enemy in pairs(Heroes.InRadius(pos, radius, Entity.GetTeamNum(hero), ENEMY, true, true)) do
            if Entity.IsAlive(enemy) then
                local dist = Entity.GetAbsOrigin(enemy):Distance2D(pos)
                if dist < best_dist then best, best_dist = enemy, dist end
            end
        end
        return best, best_dist
    end

    ---Точка на distance дальше от угрозы по прямой «угроза → юнит».
    ---@param pos Vector
    ---@param threat_pos Vector
    ---@param distance number
    ---@return Vector
    local function step_away(pos, threat_pos, distance)
        local away = Vector(pos.x - threat_pos.x, pos.y - threat_pos.y, 0)
        if away:Length2D() < 1 then away = Vector(1, 0, 0) end
        return pos + away:Normalized():Scaled(distance)
    end

    ---Приказ движения брюлингу с паузой перед следующим приказом этому же юниту.
    ---@param brewling Brewling
    ---@param destination Vector
    ---@param pause number
    ---@param t number
    local function brewling_move(brewling, destination, pause, t)
        NPC.MoveTo(brewling.npc, destination, false, false, false, false, ORDER_ID, true)
        state.unit_next[brewling.index] = t + pause
        state.unit_attack[brewling.index] = nil      -- после манёвра приказ атаки надо отдать заново
        state.act = brewling.kind .. ": move"
        order_done(t)
    end

    ---По кому отдать приказ атаки, чтобы вражеская башня сменила цель (переагр), — или nil, если принять её
    ---выстрелы некому. Принять могут Earth и союзные линейные крипы, стоящие в радиусе атаки башни.
    ---«Кликаем» по ближайшему к брюлингу союзному линейному крипу, а если крипов рядом нет — по Earth.
    ---@param hero CHero
    ---@param npc CNPC         брюлинг, по которому стреляет башня
    ---@param tower_pos Vector
    ---@param reach number     дальность атаки башни вместе с её хуллом
    ---@return CNPC?
    local function aggro_decoy(hero, npc, tower_pos, reach)
        local pos = Entity.GetAbsOrigin(npc)
        local has_taker = false
        ---@type CNPC?
        local click, click_dist = nil, math.huge
        for _, unit in pairs(NPCs.InRadius(tower_pos, reach + 300, Entity.GetTeamNum(hero), FRIEND, false, true)) do
            if unit ~= npc and Entity.IsAlive(unit) and NPC.IsLaneCreep(unit) then
                local unit_pos = Entity.GetAbsOrigin(unit)
                if unit_pos:Distance2D(tower_pos) <= reach + NPC.GetHullRadius(unit) then has_taker = true end
                local dist = unit_pos:Distance2D(pos)
                if dist < click_dist then click, click_dist = unit, dist end
            end
        end
        for _, other in ipairs(state.brewlings) do
            if other.kind == "earth" and other.npc ~= npc and Entity.IsAlive(other.npc)
                and Entity.GetAbsOrigin(other.npc):Distance2D(tower_pos) <= reach + NPC.GetHullRadius(other.npc) then
                has_taker = true
                click = click or other.npc
            end
        end
        return has_taker and click or nil
    end

    ---Вражеская башня стреляет по хрупкому брюлингу (Storm, Fire, Void): переагр на Earth или крипов либо выход
    ---из радиуса — по настройке «Enemy tower». Earth не трогаем: он принимает выстрелы.
    ---[допущение] Переагр — игровая механика, которой нет ни в доке API, ни в данных игры: башня выбирает цель
    ---заново, когда её текущая цель получает приказ атаки по союзному юниту. Новую цель башня выбирает сама,
    ---поэтому приказ отдаётся, только если в её радиусе есть Earth или союзные линейные крипы. Сработает ли приказ
    ---по Earth (а не по крипу), неизвестно. Два приказа подряд не помогли — 5 с не повторяем (режим 1) или выходим
    ---из радиуса (режим 2). В игре не проверено.
    ---@param brewling Brewling
    ---@param hero CHero
    ---@param player CPlayer
    ---@param pos Vector  позиция брюлинга
    ---@param t number
    ---@return boolean issued
    local function tower_micro(brewling, hero, player, pos, t)
        local mode = ui.mc_tower:Get()
        if mode == 0 or brewling.kind == "earth" then return false end
        local npc, index = brewling.npc, brewling.index
        for _, tower in pairs(Towers.InRadius(pos, 1100, Entity.GetTeamNum(hero), ENEMY)) do
            if Entity.IsAlive(tower) and Tower.GetAttackTarget(tower) == npc then
                local tower_pos = Entity.GetAbsOrigin(tower)
                local reach = NPC.GetAttackRange(tower) + NPC.GetAttackRangeBonus(tower) + NPC.GetHullRadius(tower)
                if mode ~= 3 then
                    if t < (state.unit_aggro[index] or 0) then return false end   -- приказ отдан: ждём, пока башня сменит цель
                    local tries = state.unit_aggro_tries[index] or 0
                    local decoy = tries < 2 and aggro_decoy(hero, npc, tower_pos, reach) or nil
                    if decoy then
                        Player.AttackTarget(player, npc, decoy, false, false, false, ORDER_ID, true)
                        state.unit_aggro[index] = t + 1.0
                        state.unit_aggro_tries[index] = tries + 1
                        state.unit_next[index] = t + 0.15
                        state.unit_attack[index] = nil       -- следующим приказом брюлинг возвращается к настоящей цели
                        order_done(t)
                        return true
                    end
                    if mode == 1 then
                        if tries >= 2 then
                            state.unit_aggro[index] = t + 5.0
                            state.unit_aggro_tries[index] = nil
                        end
                        return false
                    end
                end
                local step = math.max(reach + NPC.GetHullRadius(npc) - pos:Distance2D(tower_pos), 0) + 200
                brewling_move(brewling, step_away(pos, tower_pos, step), 0.6, t)
                state.unit_aggro_tries[index] = nil
                return true
            end
        end
        state.unit_aggro_tries[index] = nil                  -- башня по этому брюлингу не стреляет
        return false
    end

    ---Микроконтроль одного брюлинга: отход при малом HP, вражеская башня, дистанция Storm.
    ---Здоровье проверяется каждый раз (иначе раненый брюлинг успел бы ударить и выйти из Wind Walk),
    ---башня и дистанция Storm — 5 раз в секунду на брюлинга.
    ---@param brewling Brewling
    ---@param hero CHero
    ---@param player CPlayer
    ---@param t number
    ---@return boolean issued  отдан приказ
    ---@return boolean hold    приказа нет, но брюлинг в этом тике не атакует (отступил и ждёт)
    local function brewling_micro(brewling, hero, player, t)
        local index = brewling.index
        local npc = brewling.npc
        local pos = Entity.GetAbsOrigin(npc)

        -- В приоритетном побеге оставшиеся панды держат бой и не отходят вслед за главной.
        if state.escape_on and ui.esc_priority:Get() then return false, false end

        -- 1. мало здоровья: не атакуем и отходим от ближайшего врага; Storm сначала уходит в Wind Walk
        -- Старый профиль хранит порог 20%. Сам по себе порог больше не включает отход.
        local limit = not state.escape_on and ui.mc_retreat_enabled:Get() and ui.mc_retreat_hp:Get() or 0
        if limit > 0 and Entity.GetHealth(npc) / math.max(Entity.GetMaxHealth(npc), 1) * 100 <= limit then
            local threat = nearest_enemy(hero, pos, 900)
            if not threat then
                return false, true                   -- врагов рядом нет: стоим на месте и не атакуем
            end
            if brewling.kind == "storm" and ui.mc_retreat_ww:Get() then
                local wind_walk = auto_ability(npc, AB.wind_walk)
                if wind_walk then
                    Ability.CastNoTarget(wind_walk, false, false, false, ORDER_ID)
                    state.unit_next[index] = t + 0.1
                    order_done(t)
                    return true, false
                end
            end
            brewling_move(brewling, step_away(pos, Entity.GetAbsOrigin(threat), 500), 0.5, t)
            return true, false
        end

        if t < (state.unit_micro[index] or 0) then return false, false end
        state.unit_micro[index] = t + 0.2

        -- 2. вражеская башня стреляет по хрупкому брюлингу — переагр на Earth / крипов или выход из радиуса
        if tower_micro(brewling, hero, player, pos, t) then return true, false end

        -- 3. Storm (дальний бой) держит дистанцию: шаг назад не чаще раза в 0.9 с, между шагами атакует
        -- (версия 1.14: пока готовится удар из Wind Walk, Storm невидим и не отходит — шаг назад сорвал бы атаку)
        if brewling.kind == "storm" and ui.mc_storm_kite:Get() and t - (state.unit_kite[index] or 0) > 0.9
            and not state.wind_walk[index] then
            local keep = ui.mc_storm_dist:Get()
            local threat, dist = nearest_enemy(hero, pos, keep)
            if threat then
                state.unit_kite[index] = t
                brewling_move(brewling, step_away(pos, Entity.GetAbsOrigin(threat), keep - dist + 150), 0.35, t)
                return true, false
            end
        end
        return false, false
    end

    ctx.nearest_enemy = nearest_enemy
    ctx.step_away = step_away
    ctx.brewling_move = brewling_move
    ctx.brewling_micro = brewling_micro
end
