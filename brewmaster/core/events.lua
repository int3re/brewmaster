return function(ctx)
    local script, ORDER_ID, AB, ui = ctx.script, ctx.ORDER_ID, ctx.AB, ctx.ui
    local state, log_line, allowed, is_brewling_name = ctx.state, ctx.log_line, ctx.allowed, ctx.is_brewling_name
    local HR = ctx.HR
    local order_details, note_coil, note_chrono = ctx.order_details, ctx.note_coil, ctx.note_chrono
    local note_strike, reacts_to, mark_spell, is_bloodthorn_debuff = ctx.note_strike, ctx.reacts_to, ctx.mark_spell, ctx.is_bloodthorn_debuff
    local mark_attacked = ctx.mark_attacked

    ---Источник события — существующий объект вражеской команды. Обращение к объекту, пришедшему из колбэка, идёт
    ---через pcall: чит может передать объект, который Entity.* не принимает (см. OnNpcSpawned ниже).
    ---@param source any
    ---@param hero CHero
    ---@return boolean
    local function is_enemy_source(source, hero)
        if not source then return false end
        local ok, same = pcall(Entity.IsSameTeam, source, hero)
        return ok and not same
    end

    ---Запоминает приказ герою или брюлингу, отданный не этим скриптом (версия 1.8): для строки на экране и журнала.
    ---В журнал идут применения способностей и любые приказы с чужой подписью; одинаковая строка — не чаще раза в секунду.
    ---@param data table
    ---@param hero CHero
    local function note_other_order(data, hero)
        local npc = data.npc
        if npc and npc ~= hero then
            local ours = false
            for _, brewling in ipairs(state.brewlings) do
                if brewling.npc == npc then
                    ours = true
                    break
                end
            end
            if not ours then return end              -- приказ чужому юниту (курьер и т.п.)
        end
        -- тип приказа — число Enum.UnitOrder; целым или дробным его отдаёт чит, дока не говорит
        local order = type(data.order) == "number" and math.tointeger(data.order) or nil
        if not order then return end
        local id = type(data.identifier) == "string" and data.identifier or ""
        local ability = ""
        if data.ability then
            local ok, name = pcall(Ability.GetName, data.ability)
            if ok and type(name) == "string" then ability = name end
        end
        local t = GameRules.GetGameTime()
        state.other_order, state.other_id, state.other_ability, state.other_time = order, id, ability, t
        local UO = Enum.UnitOrder
        if not data.queue and (not npc or npc == hero) then
            if order == UO.DOTA_UNIT_ORDER_ATTACK_TARGET or order == UO.DOTA_UNIT_ORDER_ATTACK_MOVE then
                HR.attacking(hero, t) -- только для старого режима
            elseif order == UO.DOTA_UNIT_ORDER_STOP or order == UO.DOTA_UNIT_ORDER_HOLD_POSITION
                or (id == "" and (order == UO.DOTA_UNIT_ORDER_MOVE_TO_POSITION or order == UO.DOTA_UNIT_ORDER_MOVE_TO_TARGET)) then
                HR.moving(hero, t)
            end
        end
        if order == UO.DOTA_UNIT_ORDER_CAST_NO_TARGET and ability == AB.brawler then
            -- стойку нажали не мы (свои нажатия идут без колбэка): пауза авто-стойки, незаконченные проверки — в сброс
            state.stance_manual_until = t + ui.st_manual_pause:Get()
            state.stance_swing, state.stance_expected = nil, nil
            state.stance_from, state.stance_burst, state.stance_owed = nil, nil, nil
        end
        -- Primal Split нажат вручную: брюлингов ищем чаще, как после своего каста
        if order == UO.DOTA_UNIT_ORDER_CAST_NO_TARGET and ability == AB.split then
            state.fast_scan_until, state.next_scan = t + 3.0, 0.0
            state.split_cast_until = t + 1.2    -- замах и превращение до появления панд
        end
        if ability ~= "" or id ~= "" then
            local line = string.format("other order: id='%s', order=%d, ability=%s", id, order, ability ~= "" and ability or "-")
            -- версия 1.13: у Fire Pull и приказа с вектором — ещё цель и точка: так видно, что шлёт игра при ручном касте
            if ability == AB.pull or order == Enum.UnitOrder.DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION then
                line = line .. order_details(data)
            end
            if line ~= state.other_line or t - state.other_logged > 1.0 then
                state.other_line, state.other_logged = line, t
                log_line(string.format("%s, %.1f", line, t))
            end
        end
    end

    ---Приказы, прошедшие через чит: игрока, других скриптов и свои, отданные с флагом callback. Свои узнаём по подписи
    ---ORDER_ID и пропускаем, остальные запоминаем. Сам приказ не трогаем: всегда возвращаем true (false отменил бы его),
    ---а ошибку разбора не пробрасываем — пишем в журнал и отключаем только этот модуль.
    function script.OnPrepareUnitOrders(data)
        local hero = state.hero
        if hero and type(data) == "table" and data.identifier ~= ORDER_ID and not state.broken.order_source then
            local ok, err = pcall(note_other_order, data, hero)
            if not ok then
                state.broken.order_source = true
                pcall(Log.Write, "[BREW] module 'order_source' is disabled after an error: " .. tostring(err))
            end
        end
        return true
    end

    ---Анимация юнита (версия 1.10): по замаху героя Hit & Run узнаёт начало атаки и время до удара. Ошибку разбора не
    ---пробрасываем (событие приходит на каждую анимацию каждого юнита) — пишем в журнал и отключаем только Hit & Run.
    function script.OnUnitAnimation(data)
        local hero = state.hero
        if not hero or type(data) ~= "table" or state.broken.hit_run or state.split_active then return end
        if not ui.hr_enabled:Get() and not (ui.st_timed:Get() and allowed(AB.brawler)) then return end
        local ok, err = pcall(HR.animation, data, hero)
        if not ok then
            state.broken.hit_run = true
            pcall(Log.Write, "[BREW] module 'hit_run' is disabled after an error: " .. tostring(err))
        end
    end

    ---Появился новый юнит: если это брюлинг — пересканировать список на ближайшем тике.
    function script.OnNpcSpawned(npc)
        if not state.hero then return end
        -- В игре (2026-12-08) сюда приходили объекты, которые NPC.GetUnitName не принимает: «arg is not a NPC».
        -- Имя спрашиваем через pcall; если его узнать не удалось — пересканируем на всякий случай.
        local ok, name = pcall(NPC.GetUnitName, npc)
        if not ok or (name and is_brewling_name(name)) then
            state.next_scan = 0.0
        end
    end

    ---Резкий обрыв анимации до удара отменяет ещё не выполненную смену.
    function script.OnUnitAnimationEnd(data)
        local swing = state.stance_swing
        if swing and data.unit == state.hero and data.snap and GameRules.GetGameTime() < swing.hit then
            state.stance_swing = nil
        end
    end

    ---Исчез юнит из списка брюлингов — пересканировать.
    function script.OnEntityDestroy(entity)
        for _, brewling in ipairs(state.brewlings) do
            if brewling.npc == entity then
                state.next_scan = 0.0
                return
            end
        end
    end

    ---Изменился инвентарь героя — обновить кэш предметов на ближайшем тике комбо.
    function script.OnUnitInventoryUpdated(npc)
        if npc == state.hero then
            state.inventory_next = 0.0
        end
    end

    -- Ниже — колбэки, по которым определяется «по герою применили способность» и «героя атакуют».

    ---Снаряд, летящий в героя: атака дальнего боя или направленная способность.
    function script.OnProjectile(data)
        local hero = state.hero
        local source = data.source
        if not hero or data.target ~= hero or not is_enemy_source(source, hero) then return end
        local t = GameRules.GetGameTime()
        if allowed(AB.brawler) then
            if data.isAttack then
                mark_attacked(t, source)
            elseif reacts_to(data.ability) then
                mark_spell(t)
            end
        end
        -- аварийный Primal Split: снаряд способности долетит не раньше, чем герой успеет применить ульту
        local speed = data.moveSpeed or 0     -- по доке поле есть всегда, но без него скрипт падать не должен
        if not data.isAttack and speed > 0 and ui.em_enabled:Get() and ui.em_projectile:Get() then
            local ult = NPC.GetAbility(hero, AB.split)
            local travel = Entity.GetAbsOrigin(source):Distance2D(Entity.GetAbsOrigin(hero)) / speed
            if ult and travel >= Ability.GetCastPoint(ult, true) + 0.1 then
                state.em_dodge_until = t + 0.3
            end
        end
    end

    ---Линейный снаряд (скиллшот) врага, линия полёта которого проходит рядом с героем.
    function script.OnLinearProjectileCreate(data)
        local hero = state.hero
        local source = data.source
        if not hero or not allowed(AB.brawler) or not ui.st_skillshots:Get() then return end
        if not is_enemy_source(source, hero) then return end
        local speed = data.velocity:Length2D()
        if speed <= 0 then return end
        local max_distance = data.distance > 0 and data.distance or 2000   -- дистанция может прийти нулевой
        local rel = Entity.GetAbsOrigin(hero) - data.origin
        local along = rel:Dot2D(data.velocity) / speed            -- проекция на направление полёта
        if along < 0 or along > max_distance + 250 then return end
        if rel:Length2DSqr() - along * along <= 300 * 300 then    -- ближе 300 к линии полёта
            mark_spell(GameRules.GetGameTime())
        end
    end

    ---Дебафф на герое от врага: эффект Bloodthorn или способность с уроном.
    function script.OnModifierCreate(entity, modifier)
        local hero = state.hero
        -- версия 1.13: центр Dream Coil (ошибку разбора не пробрасываем: колбэк идёт на каждый модификатор в игре)
        if hero and ui.sp_pull_coil:Get() then pcall(note_coil, entity, modifier) end
        -- версия 1.16: отложенные удары врага по области — для сейва союзника
        if hero then pcall(note_strike, entity, modifier, hero) end
        -- версия 1.19: вражеский Chronosphere — где стоит купол
        if hero and ui.sp_cyclone_chrono:Get() then pcall(note_chrono, entity, modifier, hero) end
        if not hero or not allowed(AB.brawler) or entity ~= hero or not Modifier.IsDebuff(modifier) then return end
        local caster = Modifier.GetCaster(modifier)
        if not is_enemy_source(caster, hero) then return end
        local t = GameRules.GetGameTime()
        if ui.st_bloodthorn:Get() ~= 0 and is_bloodthorn_debuff(modifier) then
            state.bloodthorn_until = t + 0.6      -- дальше флаг продлевает опрос в scan_threats
            state.bloodthorn_next = 0.0
        end
        if reacts_to(Modifier.GetAbility(modifier)) then
            mark_spell(t)
        end
    end

    ---Точное событие урона по герою. Вызывается только в unsafe mode; без него работают признаки выше.
    function script.OnEntityHurt(data)
        local hero = state.hero
        local source = data.source
        if not hero or not allowed(AB.brawler) or data.target ~= hero then return end
        if not is_enemy_source(source, hero) then return end
        local t = GameRules.GetGameTime()
        if data.ability == nil then
            -- урон без способности — обычная атака; предметы смотрим, только если источник — NPC
            if Entity.IsNPC(source) then
                ---@cast source CNPC
                mark_attacked(t, source)
            else
                mark_attacked(t)
            end
        elseif reacts_to(data.ability) then
            mark_spell(t)
        end
    end
end
