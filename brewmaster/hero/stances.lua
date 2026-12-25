return function(ctx)
    local ORDER_ID, AB, TP_ITEM, PIERCE_ITEMS = ctx.ORDER_ID, ctx.AB, ctx.TP_ITEM, ctx.PIERCE_ITEMS
    local BLOODTHORN_ITEM, DMG, ENEMY, STANCE_BY_OPTION = ctx.BLOODTHORN_ITEM, ctx.DMG, ctx.ENEMY, ctx.STANCE_BY_OPTION
    local ui, state, can_act, log_line = ctx.ui, ctx.state, ctx.can_act, ctx.log_line
    local order_done, guarded, allowed, HR = ctx.order_done, ctx.guarded, ctx.allowed, ctx.HR

    local ST = Enum.DrunkenBrawlerState
    local next_stance = {
        [ST.DRUNKEN_BRAWLER_STATE_EARTH] = ST.DRUNKEN_BRAWLER_STATE_STORM,
        [ST.DRUNKEN_BRAWLER_STATE_STORM] = ST.DRUNKEN_BRAWLER_STATE_FIRE,
        [ST.DRUNKEN_BRAWLER_STATE_FIRE] = ST.DRUNKEN_BRAWLER_STATE_EARTH,
    }

    ---Нужно ли реагировать на способность с таким типом урона (переключатели «React: ...»).
    ---@param ability CAbility?
    ---@return boolean
    local function reacts_to(ability)
        if not ability then return ui.st_react_notype:Get() end
        local damage_type = Ability.GetDamageType(ability)   -- Enum.DamageTypes, битовая маска
        if damage_type & DMG.DAMAGE_TYPE_MAGICAL ~= 0 and ui.st_react_magical:Get() then return true end
        if damage_type & DMG.DAMAGE_TYPE_PHYSICAL ~= 0 and ui.st_react_physical:Get() then return true end
        if damage_type & DMG.DAMAGE_TYPE_PURE ~= 0 and ui.st_react_pure:Get() then return true end
        if damage_type == DMG.DAMAGE_TYPE_NONE then return ui.st_react_notype:Get() end
        return false
    end

    ---По герою применили способность: держим «режим способности» заданное в меню время.
    ---@param t number
    local function mark_spell(t)
        state.spell_until = math.max(state.spell_until, t + ui.st_spell_hold:Get())
        state.stance_spell_urgent = t + 0.12
    end

    ---Шанс (в процентах), что атака юнита пробьёт уклонение, по предметам в его активных слотах.
    ---Внутри группы берётся наибольший шанс; группы — независимые события: 1 - (1 - a)(1 - b).
    ---@param npc CNPC
    ---@return number
    local function pierce_chance(npc)
        local best = { pierce = 0, lightning = 0 }
        for _, def in ipairs(PIERCE_ITEMS) do
            if def.chance > best[def.group] and ui.st_pierce_items:Get(def.label) and NPC.HasItem(npc, def.name, true) then
                best[def.group] = def.chance
            end
        end
        return (1 - (1 - best.pierce / 100) * (1 - best.lightning / 100)) * 100
    end

    ---Модификатор — эффект Bloodthorn: дебафф, источник которого — предмет item_bloodthorn.
    ---@param modifier CModifier
    ---@return boolean
    local function is_bloodthorn_debuff(modifier)
        if not Modifier.IsDebuff(modifier) then return false end
        local ability = Modifier.GetAbility(modifier)
        if ability then
            return Ability.GetName(ability) == BLOODTHORN_ITEM
        end
        -- предмета нет в списке способностей чита — запасной признак по имени модификатора (только поиск)
        return Modifier.GetName(modifier):find("bloodthorn", 1, true) ~= nil
    end

    ---На герое висит активный эффект Bloodthorn.
    ---@param hero CHero
    ---@return boolean
    local function under_bloodthorn(hero)
        for _, modifier in pairs(NPC.GetModifiers(hero)) do
            if is_bloodthorn_debuff(modifier) then return true end
        end
        return false
    end

    ---Героя атакуют. attacker — кто именно (если известен): по его предметам выбирается стойка в дуэли.
    ---@param t number
    ---@param attacker? CNPC
    local function mark_attacked(t, attacker)
        state.attacked_until = math.max(state.attacked_until, t + 1.5)
        if attacker and ui.st_both:Get() == 2 then
            local chance = pierce_chance(attacker)
            -- запоминаем самого «точного» из недавно атаковавших
            if chance >= state.pierce_chance or t >= state.pierce_until then
                state.pierce_chance, state.pierce_until = chance, t + 1.5
            end
        end
    end

    ---10 раз в секунду опрашивает врагов рядом: кто атакует героя и кто кастует в него способность.
    ---@param hero CHero
    ---@param t number
    local function scan_threats(hero, t)
        if not ui.st_timed:Get() and NPC.IsAttacking(hero) then
            -- между ударами IsAttacking гаснет (в игре он true только на замахе), поэтому срок держит HR.attacking:
            -- настройка из меню, но не меньше цикла атаки (версия 1.18; раньше — ровно секунда)
            HR.attacking(hero, t)
        end
        if t < state.threat_next then return end
        state.threat_next = t + 0.05     -- версия 1.11: 20 раз в секунду (было 10)

        -- Bloodthorn: начало эффекта ловит OnModifierCreate, здесь — редкий опрос (2.5 раза в секунду),
        -- который продлевает флаг, пока эффект висит, и даёт ему погаснуть, когда эффект снят.
        if t >= state.bloodthorn_next and ui.st_bloodthorn:Get() ~= 0 then
            state.bloodthorn_next = t + 0.4
            if under_bloodthorn(hero) then
                state.bloodthorn_until = t + 0.5
            end
        end

        local pos = Entity.GetAbsOrigin(hero)
        local team = Entity.GetTeamNum(hero)
        local my_hull = NPC.GetHullRadius(hero)
        for _, enemy in pairs(Heroes.InRadius(pos, 1500, team, ENEMY, false, true)) do   -- иллюзии тоже бьют
            if Entity.IsAlive(enemy) then
                local dist = Entity.GetAbsOrigin(enemy):Distance2D(pos)
                local facing = NPC.GetTimeToFacePosition(enemy, pos) <= 0.15             -- враг повёрнут к герою
                if facing and NPC.IsAttacking(enemy) then
                    local reach = NPC.GetAttackRange(enemy) + NPC.GetAttackRangeBonus(enemy) + my_hull + NPC.GetHullRadius(enemy) + 150
                    if dist <= reach then mark_attacked(t, enemy) end
                end
                if not NPC.IsIllusion(enemy) then
                    for i = 0, 9 do
                        local ability = NPC.GetAbilityByIndex(enemy, i)
                        if ability and Ability.IsInAbilityPhase(ability) and reacts_to(ability) then
                            local range = Ability.GetCastRange(ability)
                            -- способность без дальности (вокруг себя) — по дистанции; с дальностью — ещё и по повороту
                            if (range <= 0 and dist <= 700) or (range > 0 and facing and dist <= range + 300) then
                                mark_spell(t)
                            end
                        end
                    end
                end
            end
        end
        for _, tower in pairs(Towers.InRadius(pos, 1100, team, ENEMY)) do
            if Entity.IsAlive(tower) and Tower.GetAttackTarget(tower) == hero then
                mark_attacked(t)
            end
        end
    end

    ---Герой читает свиток телепорта (версия 1.4). Сапоги телепорта в данных игры пассивные — канал идёт у свитка.
    ---Опрос 10 раз в секунду.
    ---@param hero CHero
    ---@param t number
    ---@return boolean
    local function is_teleporting(hero, t)
        if t >= state.tp_next then
            state.tp_next = t + 0.1
            local tp = NPC.GetItem(hero, TP_ITEM, false)     -- isReal = false: свиток лежит в отдельном слоте
            state.tp_flag = tp ~= nil and Ability.IsChannelling(tp)
        end
        return state.tp_flag
    end

    ---@param hero CHero
    ---@param t number
    ---@param current Enum.DrunkenBrawlerState
    ---@return Enum.DrunkenBrawlerState? stance
    ---@return boolean? strike
    local function desired_stance(hero, t, current)
        local timed = ui.st_timed:Get()
        local spell = t < state.spell_until and ui.st_spell:Get() ~= 0
        -- Свежая угроза важнее крита. Остаток таймера защиты не перекрывает следующие удары.
        if spell and (not timed or t < state.stance_spell_urgent) then
            return STANCE_BY_OPTION[ui.st_spell:Get()]
        end
        -- под Bloodthorn — всегда выбранная стойка (по умолчанию Earth), независимо от атаки и бега
        if t < state.bloodthorn_until and ui.st_bloodthorn:Get() ~= 0 then
            return STANCE_BY_OPTION[ui.st_bloodthorn:Get()]
        end
        -- читаем свиток телепорта — выбранная стойка (по умолчанию Storm)
        if ui.st_tp:Get() ~= 0 and guarded("tp_stance", is_teleporting, hero, t) then
            return STANCE_BY_OPTION[ui.st_tp:Get()]
        end
        local attacked = t < state.attacked_until
        local attacking = not timed and t < state.attacking_until
        if timed then
            local swing = state.stance_swing
            local option = ui.st_attack:Get()
            if swing and option ~= 0 and not NPC.HasState(hero, ctx.MS.MODIFIER_STATE_DISARMED) then
                local mode = ui.st_both:Get()
                local lead = swing.lead
                local attack = STANCE_BY_OPTION[option]
                -- Два отдельных нажатия при отключённой быстрой смене требуют больше времени.
                if current ~= attack and next_stance[current] ~= attack then
                    if not ui.st_fast:Get() then
                        lead = lead + 0.2
                    elseif state.stance_burst_fail > 0 or (Humanizer.OrdersCanBeCastedThisTick() or 0) < 2 then
                        lead = lead + swing.tick
                    end
                end
                if not attacked or mode ~= 1 then
                    if t < swing.hit and (swing.committed or t >= swing.hit - lead) then
                        return attack, true
                    end
                    if swing.committed and current == attack and t < swing.finish then return attack, true end
                end
                -- При подходе из Storm не делаем крюк через стойку «Стою» посреди замаха.
                if t < swing.hit and not attacked and not spell then return current end
                -- Между ударами размен по-прежнему учитывает MKB, уклонение и выбор игрока.
                attacking = attacked and t < swing.cycle_end and (mode ~= 0 or swing.committed)
            end
            if spell then return STANCE_BY_OPTION[ui.st_spell:Get()] end
        end
        local option
        if attacking and attacked then
            -- дуэль: по настройке — как «атакую», как «атакуют» или по предметам атакующего
            local mode = ui.st_both:Get()
            if mode == 0 then
                option = ui.st_attack:Get()
            elseif mode == 1 then
                option = ui.st_attacked:Get()
            else
                local chance = t < state.pierce_until and state.pierce_chance or 0
                if chance >= ui.st_pierce_min:Get() then
                    option = ui.st_duel_pierce:Get()     -- уклонение пробивается → по умолчанию Earth
                else
                    option = ui.st_duel_normal:Get()     -- уклонение работает → по умолчанию Storm
                end
            end
        elseif attacking then
            option = ui.st_attack:Get()
        elseif attacked then
            option = ui.st_attacked:Get()
        elseif NPC.IsRunning(hero) then
            option = ui.st_run:Get()
        else
            option = ui.st_idle:Get()
        end
        return STANCE_BY_OPTION[option]
    end

    ---Переключает стойку к желаемой. true — приказ отдан в этом тике.
    ---@param hero CHero
    ---@param t number
    ---@return boolean
    local function update_stance(hero, t)
        if not allowed(AB.brawler) or not can_act(hero) then return false end
        local brawler = NPC.GetAbility(hero, AB.brawler)
        if not brawler or Ability.GetLevel(brawler) < 1 then return false end
        ---@cast brawler CDrunkenBrawler
        -- Пока идёт замах Primal Split, стойку не трогаем: герой вот-вот исчезнет. В журнале матча 2026-12-08 на замах
        -- ульты пришлось три двойных нажатия подряд за 0.7 с — судя по повторам, стойка в это время не меняется.
        -- С версии 1.13 — ещё секунду после замаха: герой превращается 0.6 с (split_duration), нажатия в это время
        -- тоже были в журнале (9024.6 и 9025.0 при касте в 9024.0).
        local split = NPC.GetAbility(hero, AB.split)
        if split and Ability.IsInAbilityPhase(split) then state.split_cast_until = t + 1.0 end
        if t < state.split_cast_until then return false end
        -- версия 1.18: игрок сам нажал Drunken Brawler — какое-то время стойку не трогаем (в журнале 2026-12-09 игрок
        -- жал её девять раз подряд, а скрипт каждый раз возвращал свою)
        if t < state.stance_manual_until then return false end

        local current = DrunkenBrawler.GetState(brawler)
        local timed = ui.st_timed:Get()
        local want, strike = desired_stance(hero, t, current)
        local swing = state.stance_swing
        if strike and swing and current == want then swing.committed = true end
        -- Как только клиент подтвердил переключение, фиксированная пауза уже не нужна.
        if timed and ui.st_fast:Get() and state.stance_owed == nil and state.stance_expected ~= nil then
            if current == state.stance_expected or (current == state.stance_burst and t >= state.stance_check) then
                state.stance_next = t
            end
        end
        if want ~= state.stance_want then
            state.stance_want, state.stance_tries = want, 0
        end

        -- Вторая половина двойного нажатия: спам-фильтр чита пропускал только один приказ за тик.
        local owed = state.stance_owed
        if owed ~= nil then
            if want ~= owed or current == want or t >= state.stance_next then
                state.stance_owed = nil
                -- Отменённая вторая команда не является потерей двойного нажатия.
                if timed and want ~= owed then
                    state.stance_expected, state.stance_burst = state.stance_burst, nil
                    if current == state.stance_expected then state.stance_next = t end
                end
            elseif Humanizer.IsSafeToCastOrder() and Ability.IsCastable(brawler, NPC.GetMana(hero)) then
                state.stance_owed = nil
                Ability.CastNoTarget(brawler, false, false, false, ORDER_ID)
                state.reason = "auto_stance (second press)"
                order_done(t, nil, timed)
                return true
            else
                return false
            end
        end

        local fail_limit = timed and 1 or 2
        -- Пауза на обновление состояния прошла: запоминаем, куда ведёт одно нажатие, и проверяем двойное.
        if t >= state.stance_next then
            local from = state.stance_from
            if from ~= nil then
                if current ~= from then state.stance_after[from] = current end
                state.stance_from = nil
            end
            local burst = state.stance_burst
            if burst ~= nil then
                state.stance_burst = nil
                if current == burst then        -- из двух нажатий сработало одно
                    state.stance_burst_fail = state.stance_burst_fail + 1
                    log_line(string.format("stance: only one of two presses took effect%s, %.1f",
                        state.stance_burst_fail >= fail_limit and "; double press is off until the end of the match" or "", t))
                elseif current == (state.stance_expected or want) then
                    state.stance_burst_fail = 0
                end
            end
            state.stance_expected = nil
        end
        if want == nil then return false end

        if current == want then
            state.stance_tries = 0
            return false
        end
        -- [допущение] один каст = следующая стойка по кругу; стоек три, значит хватит двух кастов.
        -- Если после трёх нажатий нужной стойки нет — допущение неверно, не спамим и пробуем снова через 5 с.
        if state.stance_tries >= 3 then
            if t >= state.stance_retry then state.stance_tries = 0 end
            return false
        end
        -- Версия 1.11: стойка — мгновенная способность без кулдауна, она ничего не прерывает, поэтому общую паузу между
        -- приказами скрипта не ждём (раньше нажатие стойки стояло в общей очереди) — только спам-фильтр чита.
        if t < state.stance_next or not Humanizer.IsSafeToCastOrder() or not Ability.IsCastable(brawler, NPC.GetMana(hero)) then
            return false
        end
        -- Первый замах тоже может длиться всего 60 мс. В новом режиме используем
        -- стандартный цикл сразу, результат наблюдаемого переключения имеет приоритет.
        local step = state.stance_after[current] or (timed and next_stance[current] or nil)
        local double = ui.st_fast:Get() and state.stance_burst_fail < fail_limit and step ~= nil and step ~= want
            and (state.stance_after[step] or (timed and next_stance[step])) == want
        local room = double and Humanizer.OrdersCanBeCastedThisTick() or nil
        Ability.CastNoTarget(brawler, false, false, false, ORDER_ID)
        if double then
            if type(room) == "number" and room >= 2 then
                Ability.CastNoTarget(brawler, false, false, false, ORDER_ID)
            else
                state.stance_owed = want        -- второе нажатие — следующим тиком
            end
            state.stance_burst = step
            state.reason = "auto_stance x2"
        else
            state.stance_from = current
        end
        state.stance_tries = state.stance_tries + 1
        state.stance_expected = timed and (double and want or step) or nil
        state.stance_check = t + 0.03
        state.stance_next = t + (double and 0.3 or 0.2)
        if strike and swing then
            swing.committed = true
            state.act = string.format("attack %s, %.0f ms to hit", swing.source, (swing.hit - t) * 1000)
        end
        state.stance_retry = t + 5.0
        order_done(t, nil, timed)
        return true
    end

    ctx.reacts_to = reacts_to
    ctx.mark_spell = mark_spell
    ctx.is_bloodthorn_debuff = is_bloodthorn_debuff
    ctx.mark_attacked = mark_attacked
    ctx.scan_threats = scan_threats
    ctx.update_stance = update_stance
end
