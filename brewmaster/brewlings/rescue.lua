return function(ctx)
    local ORDER_ID, RANGE, PULL_DISTANCE, MS = ctx.ORDER_ID, ctx.RANGE, ctx.PULL_DISTANCE, ctx.MS
    local ENEMY, FRIEND, ui, state = ctx.ENEMY, ctx.FRIEND, ctx.ui, ctx.state
    local cast_range, is_disabled, log_line, order_done = ctx.cast_range, ctx.is_disabled, ctx.log_line, ctx.order_done
    local is_brewling_name, fire_pull, nearest_tower, COIL = ctx.is_brewling_name, ctx.fire_pull, ctx.nearest_tower, ctx.COIL

    -- Отложенные удары врага по области (версия 1.16): способность -> радиус и задержка из npc_abilities.json
    -- (invoker_sun_strike: area_of_effect, delay; kunkka_torrent, bloodseeker_blood_bath, pugna_nether_blast: radius,
    -- delay). Удары с задержкой короче 0.8 с не взяты: вытащить из-под них не успеть.
    ---@type table<string, {radius: number, delay: number}>
    local STRIKES = {
        invoker_sun_strike = { radius = 175, delay = 1.7 },
        kunkka_torrent = { radius = 250, delay = 1.6 },
        bloodseeker_blood_bath = { radius = 600, delay = 2.6 },
        pugna_nether_blast = { radius = 400, delay = 0.8 },
    }

    ---Запоминает отложенный удар врага (вызывается из OnModifierCreate): модификатор такой способности появился не
    ---у героя — значит, у точки удара.
    ---@param entity CNPC
    ---@param modifier CModifier
    ---@param hero CHero
    local function note_strike(entity, modifier, hero)
        local ability = Modifier.GetAbility(modifier)
        local strike = ability and STRIKES[Ability.GetName(ability)] or nil
        if not ability or not strike or Entity.IsHero(entity) then return end
        local caster = Modifier.GetCaster(modifier)
        if not caster or Entity.IsSameTeam(caster, hero) then return end
        local pos, t = Entity.GetAbsOrigin(entity), GameRules.GetGameTime()
        local list = state.strikes
        list[#list + 1] = { pos = pos, radius = strike.radius, lands = t + strike.delay, name = Ability.GetName(ability) }
        if #list > 8 then table.remove(list, 1) end
        log_line(string.format("strike: %s at (%d, %d), lands in %.1f s, %.1f", Ability.GetName(ability),
            math.floor(pos.x), math.floor(pos.y), strike.delay, t))
    end

    ---Сейв союзника (версия 1.15): Fire Pull применяется и на своих (AbilityUnitTargetTeam = BOTH в данных игры).
    ---Когда спасать: (1) у союзного героя мало здоровья и рядом вражеский герой; (2) он оглушён, в хексе или в
    ---корнях рядом с вражеским героем, а здоровья не больше 75%. Куда: от средней точки врагов; если своя башня
    ---примерно в той же стороне (не дальше 75° от «прочь») — к ней. Кого не трогаем: читающего заклинание или TP,
    ---неуязвимого и того, кого держит вражеский Dream Coil (привязь порвалась бы: стан и урон по союзнику).
    ---true — приказ отдан: рывок или шаг к союзнику.
    ---@param brewling Brewling   Fire
    ---@param hero CHero
    ---@param pull CAbility
    ---@param pos Vector          где стоит Fire
    ---@param t number
    ---@return boolean
    local function save_ally(brewling, hero, pull, pos, t)
        if t < state.save_next then return false end
        state.save_next = t + 0.2
        local team = Entity.GetTeamNum(hero)
        local reach = cast_range(pull, RANGE.pull) + 50
        local walk, radius = ui.sp_save_walk:Get(), ui.sp_save_radius:Get()
        local my_hull = NPC.GetHullRadius(brewling.npc)
        local length = PULL_DISTANCE[Ability.GetLevel(pull)] or PULL_DISTANCE[#PULL_DISTANCE]
        for _, ally in pairs(Heroes.InRadius(pos, reach + walk + 150, team, FRIEND, true, true)) do
            if ally ~= hero and Entity.IsAlive(ally) and not is_brewling_name(NPC.GetUnitName(ally))
                and not NPC.HasState(ally, MS.MODIFIER_STATE_INVULNERABLE)
                and (ui.sp_save_channel:Get() or not NPC.IsChannellingAbility(ally))
                and (state.saved[Entity.GetIndex(ally)] or 0) <= t then
                local ally_pos = Entity.GetAbsOrigin(ally)
                local sum_x, sum_y, count = 0, 0, 0
                for _, enemy in pairs(Heroes.InRadius(ally_pos, radius, team, ENEMY, true, true)) do
                    if Entity.IsAlive(enemy) then
                        local p = Entity.GetAbsOrigin(enemy)
                        sum_x, sum_y, count = sum_x + p.x, sum_y + p.y, count + 1
                    end
                end
                local hp = Entity.GetHealth(ally) / math.max(Entity.GetMaxHealth(ally), 1) * 100
                local why = nil
                -- версия 1.16: союзник стоит в области отложенного удара врага — вытаскиваем, пока удар не сработал
                ---@type {pos: Vector, radius: number, lands: number, name: string}?
                local zone = nil
                if ui.sp_save_zones:Get() then
                    for _, strike in ipairs(state.strikes) do
                        local left = strike.lands - t
                        local inside = ally_pos:Distance2D(strike.pos)
                        -- рывок идёт от центра области: тянем, только если он вынесет союзника за её край
                        if left >= 0.3 and left <= 3.0 and inside <= strike.radius + 30
                            and inside + length >= strike.radius + 50 then
                            zone = strike
                        end
                    end
                end
                if zone then
                    why = "strike " .. zone.name
                elseif count > 0 and hp <= ui.sp_save_hp:Get() then
                    why = "low health"
                elseif count > 0 and hp <= ui.sp_save_disabled_hp:Get() and ui.sp_save_disabled:Get()
                    and (is_disabled(ally) or NPC.HasState(ally, MS.MODIFIER_STATE_ROOTED)) then
                    why = "disabled"
                end
                -- привязь вражеского Dream Coil: модификатор той же способности, кастер — не из своей команды
                if why then
                    for _, modifier in pairs(NPC.GetModifiers(ally)) do
                        local ability = Modifier.GetAbility(modifier)
                        local caster = ability and Ability.GetName(ability) == COIL.ability and Modifier.GetCaster(modifier) or nil
                        if caster and not Entity.IsSameTeam(caster, hero) then why = nil end
                    end
                end
                if why then
                    local edge = pos:Distance2D(ally_pos) - my_hull - NPC.GetHullRadius(ally)
                    if edge <= reach then
                        local away_x, away_y = ally_pos.x - pos.x, ally_pos.y - pos.y
                        if zone and ally_pos:Distance2D(zone.pos) > 1 then
                            away_x, away_y = ally_pos.x - zone.pos.x, ally_pos.y - zone.pos.y      -- из области удара — от её центра
                        elseif count > 0 then
                            away_x, away_y = ally_pos.x - sum_x / count, ally_pos.y - sum_y / count
                        end
                        if away_x * away_x + away_y * away_y < 1 then away_x, away_y = ally_pos.x - pos.x, ally_pos.y - pos.y end
                        local angle = math.atan(away_y, away_x)
                        local tower = not zone and nearest_tower(hero, ally_pos, 2500) or nil
                        if tower then
                            local to_tower = math.atan(tower.y - ally_pos.y, tower.x - ally_pos.x)
                            if math.abs((to_tower - angle + math.pi) % (2 * math.pi) - math.pi) <= math.rad(75) then angle = to_tower end
                        end
                        local point = Vector(ally_pos.x + math.cos(angle) * length, ally_pos.y + math.sin(angle) * length, ally_pos.z)
                        -- версия 1.18: отметку «спасён» ставим, только когда приказ действительно отдан
                        if not fire_pull(brewling, pull, ally, point, "save ally, " .. why, t) then return false end
                        state.saved[Entity.GetIndex(ally)] = t + 3.0
                        return true
                    elseif edge <= reach + walk then
                        -- до союзника несколько шагов: подходим (brewling_move объявлена ниже, поэтому приказ здесь)
                        NPC.MoveTo(brewling.npc, pos:Extend2D(ally_pos, edge - reach + 30), false, false, false, false, ORDER_ID, true)
                        state.unit_next[brewling.index] = t + 0.3
                        state.unit_attack[brewling.index] = nil
                        state.act = "fire: walk to save " .. NPC.GetUnitName(ally)
                        order_done(t)
                        return true
                    end
                end
            end
        end
        return false
    end

    ctx.note_strike = note_strike
    ctx.save_ally = save_ally
end
