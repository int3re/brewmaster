return function(ctx)
    local MS, ui, state = ctx.MS, ctx.ui, ctx.state

    ---Дальность применения: Ability.GetCastRange, а если он вернул 0 — значение из данных игры.
    ---@param ability CAbility
    ---@param fallback number
    ---@return number
    local function cast_range(ability, fallback)
        local r = Ability.GetCastRange(ability)
        if r and r > 0 then return r end
        return fallback
    end

    ---Способность юнита, если она выучена, не скрыта и её можно применить прямо сейчас.
    ---@param npc CNPC
    ---@param name string
    ---@return CAbility?
    local function ready_ability(npc, name)
        local ability = NPC.GetAbility(npc, name)
        if ability and Ability.GetLevel(ability) > 0 and not Ability.IsHidden(ability)
            and Ability.IsCastable(ability, NPC.GetMana(npc)) then
            return ability
        end
        return nil
    end

    ---Предмет из кэша ещё существует и готов к применению (IsCastable проверяет ману, кулдаун и слот).
    ---@param item CItem
    ---@param mana number
    ---@return boolean
    local function item_ready(item, mana)
        return Abilities.Contains(item) and Ability.IsCastable(item, mana)
    end

    ---@param npc CNPC
    ---@return boolean
    local function is_spell_immune(npc)
        return NPC.HasState(npc, MS.MODIFIER_STATE_MAGIC_IMMUNE)
            or NPC.HasState(npc, MS.MODIFIER_STATE_DEBUFF_IMMUNE)
            or NPC.HasState(npc, MS.MODIFIER_STATE_INVULNERABLE)
    end

    ---@param npc CNPC
    ---@return boolean
    local function is_disabled(npc)
        return NPC.IsStunned(npc) or NPC.HasState(npc, MS.MODIFIER_STATE_HEXED)
    end

    ---Юнит может выполнять приказы (жив, не в стане и не в хексе).
    ---@param npc CNPC
    ---@return boolean
    local function can_act(npc)
        return Entity.IsAlive(npc) and not is_disabled(npc)
    end

    ---Юнит ещё существует и жив. Между сканированиями брюлинг может исчезнуть — обращаться к нему нельзя.
    ---@param npc CNPC
    ---@return boolean
    local function npc_valid(npc)
        return NPCs.Contains(npc) and Entity.IsAlive(npc)
    end

    ---@param ability CAbility
    ---@return boolean
    local function pierces_immunity(ability)
        return Ability.GetImmunityType(ability, false) == Enum.ImmunityTypes.SPELL_IMMUNITY_ENEMIES_YES
    end

    ---@param t number
    ---@return boolean
    local function can_order(t)
        return t >= state.next_order and Humanizer.IsSafeToCastOrder()
    end

    ---Пишет строку в консоль чита (Log.Write), если включён журнал приказов. Сбой журнала не должен мешать игре.
    ---@param text string
    local function log_line(text)
        -- Log.Write пишет в консоль чита и в его debug.log (проверено в игре 2026-12-08)
        if ui.debug:Get() then pcall(Log.Write, "[BREW] " .. text) end
    end

    ---Отмечает отданный приказ: пауза до следующего и строка в журнале с причиной.
    ---@param t number
    ---@param extra? number
    ---@param instant? boolean Мгновенная смена стойки не сдвигает следующий шаг Hit & Run.
    local function order_done(t, extra, instant)
        if not instant then state.next_order = t + ui.order_delay:Get() / 1000 + (extra or 0) end
        state.own_reason, state.own_time = state.reason, t        -- для строки «источник приказа» на экране
        -- версия 1.18: после причины и времени — что именно приказано (кто, что, по кому), если это известно
        local what = state.act
        state.act = nil
        log_line(what and string.format("%s, %.1f, %s", state.reason, t, what) or string.format("%s, %.1f", state.reason, t))
    end

    ---Вызывает модуль версии 1.4 так, чтобы его ошибка не ломала остальной скрипт. Первая ошибка пробрасывается
    ---дальше — чит запишет её в debug.log, — а сам модуль отключается до конца матча (state.broken).
    ---@param name string
    ---@param fn function
    ---@param ... any
    ---@return any
    local function guarded(name, fn, ...)
        if state.broken[name] then return false end
        local ok, result = pcall(fn, ...)
        if ok then return result end
        state.broken[name] = true
        error("[brewmaster] module '" .. name .. "' is disabled after an error: " .. tostring(result), 0)
    end

    ---Клавиша бинда зажата. Бинд без клавиши (KEY_NONE или BUTTON_CODE_INVALID) считаем не зажатым сами: что вернёт
    ---IsDown у неназначенного бинда, дока не говорит, а чит хранит такой бинд как [0, -1].
    ---@param bind CMenuBind
    ---@return boolean
    local function bind_down(bind)
        local key = bind:Get(0)
        if key == Enum.ButtonCode.KEY_NONE or key == Enum.ButtonCode.BUTTON_CODE_INVALID then return false end
        return bind:IsDown() and not Input.IsInputCaptured()
    end

    ---Клавиша бинда нажата именно на этом тике (фронт считаем сами по IsDown: тик OnUpdate и кадр не совпадают).
    ---@param name string  имя бинда в таблице ui
    ---@return boolean
    local function key_pressed(name)
        local down = bind_down(ui[name])
        local was = state.key_prev[name]
        state.key_prev[name] = down
        return down and not was
    end

    ctx.cast_range = cast_range
    ctx.ready_ability = ready_ability
    ctx.item_ready = item_ready
    ctx.is_spell_immune = is_spell_immune
    ctx.is_disabled = is_disabled
    ctx.can_act = can_act
    ctx.npc_valid = npc_valid
    ctx.pierces_immunity = pierces_immunity
    ctx.can_order = can_order
    ctx.log_line = log_line
    ctx.order_done = order_done
    ctx.guarded = guarded
    ctx.bind_down = bind_down
    ctx.key_pressed = key_pressed
end
