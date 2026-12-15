return function(ctx)
    local ORDER_ID, RANGE, FRIEND, ui = ctx.ORDER_ID, ctx.RANGE, ctx.FRIEND, ctx.ui
    local state, cast_range, is_spell_immune, log_line = ctx.state, ctx.cast_range, ctx.is_spell_immune, ctx.log_line
    local order_done, is_brewling_name, brewling_cast_done = ctx.order_done, ctx.is_brewling_name, ctx.brewling_cast_done

    -- Версия 1.19: Chronosphere. Имя способности, радиус (500; талант даёт +125) и длительность (до 4.75 с) — из
    -- npc_abilities.json, имя юнита-«точки» npc_dota_thinker — из npc_units.json (снимок данных 2026-12-08). Имени
    -- модификатора «заморозки» в данных нет: пойманного узнаём по модификатору этой способности от вражеского
    -- кастера, купол — по такому же модификатору у юнита-«точки». keep_out — ближе к центру Storm не подходит.
    local CHRONO = { ability = "faceless_void_chronosphere", thinker = "npc_dota_thinker", radius = 500, keep_out = 700, duration = 4.75 }

    ---Запоминает вражеский купол (вызывается из OnModifierCreate): модификатор Chronosphere появился у «точки».
    ---У замороженных крипов и брюлингов модификатор той же способности тоже есть — они не центр купола.
    ---@param entity CNPC
    ---@param modifier CModifier
    ---@param hero CHero
    local function note_chrono(entity, modifier, hero)
        local ability = Modifier.GetAbility(modifier)
        if not ability or Ability.GetName(ability) ~= CHRONO.ability or NPC.GetUnitName(entity) ~= CHRONO.thinker then return end
        local caster = Modifier.GetCaster(modifier)
        if not caster or Entity.IsSameTeam(caster, hero) then return end
        ---@cast caster CNPC
        local pos, t = Entity.GetAbsOrigin(entity), GameRules.GetGameTime()
        state.chrono = { pos = pos, time = t, caster = caster }
        log_line(string.format("chrono: sphere of %s at (%d, %d), %.1f", NPC.GetUnitName(caster), math.floor(pos.x), math.floor(pos.y), t))
    end

    ---Storm поднимает Faceless Void в Cyclone, когда тот накрыл Chronosphere союзного героя или нашего брюлинга
    ---(версия 1.19): в Cyclone Void не атакует. true — приказ отдан: каст или шаг к Void.
    ---[допущение] Что Cyclone действует на Void внутри его купола и что у пойманного висит модификатор именно
    ---способности Chronosphere, нет ни в доке API, ни в данных игры. Запасной признак пойманного: купол известен, а
    ---союзник оглушён и стоит внутри него. В игре не проверено.
    ---@param brewling Brewling   Storm
    ---@param hero CHero
    ---@param cyclone CAbility
    ---@param pos Vector          где стоит Storm
    ---@param t number
    ---@return boolean
    local function chrono_save(brewling, hero, cyclone, pos, t)
        if t < state.chrono_next then return false end
        state.chrono_next = t + 0.1
        local zone = state.chrono
        if zone and t - zone.time > CHRONO.duration + 0.5 then
            zone, state.chrono = nil, nil
        end

        ---Кто держит юнита в куполе: вражеский кастер модификатора Chronosphere на нём.
        ---@param unit CNPC
        ---@return CNPC?
        local function holder(unit)
            for _, modifier in pairs(NPC.GetModifiers(unit)) do
                local ability = Modifier.GetAbility(modifier)
                if ability and Ability.GetName(ability) == CHRONO.ability then
                    local caster = Modifier.GetCaster(modifier)
                    if caster and not Entity.IsSameTeam(caster, hero) then
                        ---@cast caster CNPC
                        return caster
                    end
                end
            end
            if zone and NPC.IsStunned(unit) and Entity.GetAbsOrigin(unit):Distance2D(zone.pos) <= CHRONO.radius then return zone.caster end
            return nil
        end

        ---@type CNPC?, CNPC?
        local void, saved = nil, nil
        for _, ally in pairs(Heroes.InRadius(pos, 2500, Entity.GetTeamNum(hero), FRIEND, true, true)) do
            if not void and ally ~= hero and Entity.IsAlive(ally) and not is_brewling_name(NPC.GetUnitName(ally)) then
                void, saved = holder(ally), ally
            end
        end
        for _, other in ipairs(state.brewlings) do
            if not void and other ~= brewling and Entity.IsAlive(other.npc) then
                void, saved = holder(other.npc), other.npc
            end
        end
        if not void or not saved or not NPCs.Contains(void) or not Entity.IsAlive(void) then return false end
        -- Void под иммунитетом к магии или уже поднят (неуязвим); под Linken's Sphere — по общей настройке брюлингов
        if is_spell_immune(void) or NPC.IsLinkensProtected(void) and ui.sp_linkens:Get() ~= 0 then return false end
        local void_pos = Entity.GetAbsOrigin(void)
        local gap = pos:Distance2D(void_pos) - cast_range(cyclone, RANGE.cyclone)
        if gap <= 0 then
            Ability.CastTarget(cyclone, void, false, false, false, ORDER_ID)
            log_line(string.format("chrono: Cyclone on %s to save %s, %.1f", NPC.GetUnitName(void), NPC.GetUnitName(saved), t))
            brewling_cast_done(brewling, cyclone, t, void)
            return true
        end
        -- Подойти можно, только если известно, где купол, и путь его не задевает: внутри купола Storm замрёт сам.
        local walk = gap + 60
        if not zone or walk > ui.sp_cyclone_walk:Get() then return false end
        local steps = math.max(math.ceil(walk / 100), 1)
        for i = 1, steps do
            if pos:Extend2D(void_pos, walk * i / steps):Distance2D(zone.pos) < CHRONO.keep_out then return false end
        end
        NPC.MoveTo(brewling.npc, pos:Extend2D(void_pos, walk), false, false, false, false, ORDER_ID, true)
        state.unit_next[brewling.index] = t + 0.2
        state.unit_attack[brewling.index] = nil
        state.storm_busy_until = t + 0.5         -- пока идёт к Void, комбо не разворачивает его приказом атаки
        state.act = "storm: walk to lift " .. NPC.GetUnitName(void)
        order_done(t)
        return true
    end

    ctx.note_chrono = note_chrono
    ctx.chrono_save = chrono_save
end
