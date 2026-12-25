return function(ctx)
    local ui, state, order_done = ctx.ui, ctx.state, ctx.order_done

    ---Герой, которого сейчас бьют Brewmaster или брюлинги: цель скрипта и герои, по которым за последние 3 секунды отдавался приказ атаки.
    ---Такого героя Cyclone не поднимает (он стал бы неуязвимым) — кроме случаев из настройки «Cyclone по герою, которого бьём».
    ---@param enemy CHero
    ---@param t number
    ---@return boolean
    local function is_focus(enemy, t)
        if enemy == state.target then return true end
        local last = state.attacked_recent[Entity.GetIndex(enemy)]
        return last ~= nil and t - last < 3.0
    end

    local KIND_LABEL = { earth = "Earth", storm = "Storm", fire = "Fire", void = "Void" }

    ---Приоритет пересчитывается после гибели каждой панды. Ручной выбор остаётся отдельным режимом.
    ---@param brewling Brewling
    ---@return boolean
    local function is_escaping(brewling)
        if not state.escape_on or state.broken.escape then return false end
        if ui.esc_priority:Get() then return brewling == state.escape_carrier end
        -- Void-брюлинга в меню нет с версии 1.13 (его нет в данных игры); если такой юнит всё же есть — отступает со всеми
        if brewling.kind == "void" then return true end
        local label = KIND_LABEL[brewling.kind]
        return label ~= nil and ui.esc_units:Get(label)
    end

    ---Запоминает, что брюлинг занят кастом, чтобы приказ атаки не сбил анимацию.
    ---@param brewling Brewling
    ---@param ability CAbility
    ---@param t number
    ---@param victim? CNPC  версия 1.18: по кому каст — для журнала
    local function brewling_cast_done(brewling, ability, t, victim)
        state.unit_next[brewling.index] = t + Ability.GetCastPoint(ability, true) + 0.15
        state.act = brewling.kind .. ": " .. Ability.GetName(ability) .. (victim and " -> " .. NPC.GetUnitName(victim) or "")
        order_done(t)
    end

    ctx.is_focus = is_focus
    ctx.is_escaping = is_escaping
    ctx.brewling_cast_done = brewling_cast_done
end
