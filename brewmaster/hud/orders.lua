return function(ctx)
    local locale = ctx.locale
    local ui, state, COLOR_TEXT, draw_text_centered = ctx.ui, ctx.state, ctx.COLOR_TEXT, ctx.draw_text_centered

    local SOURCE_SECONDS = 4.0               -- сколько секунд строка остаётся на экране
    local COLOR_SOURCE = Color(255, 225, 120, 255)
    local COLOR_SOURCE_OLD = Color(200, 200, 200, 190)
    -- Подписи модулей скрипта (значения state.reason в OnUpdate); в журнал идут сами значения, на экран — подписи
    local REASON_TEXT = {
        en = { emergency_split = "emergency Primal Split", auto_stance = "auto stance", brewling_key = "brewling ability key",
            escape = "brewlings escape", brewling_reaction = "brewling auto reaction", kill_steal = "kill steal with Thunder Clap",
            team_items = "team item", clap_key = "Clap-only key", auto_clap = "auto Clap",
            ["brewlings (combo key)"] = "brewlings (combo key)", ["brewlings (no key)"] = "brewlings (no key)",
            ["combo (key held)"] = "combo (key held)", hit_run = "Hit & Run (step between attacks)",
            tp_split = "Primal Split to cancel a TP", ["auto_stance x2"] = "auto stance (double press)",
            ["auto_stance (second press)"] = "auto stance (second press)",
            cant_attack = "Hit & Run (the hero can't attack)" },
        ru = { emergency_split = "аварийный Primal Split", auto_stance = "авто-стойка", brewling_key = "клавиша способности брюлинга",
            escape = "побег брюлингов", brewling_reaction = "авто-реакция брюлинга", kill_steal = "добивание через Thunder Clap",
            team_items = "командный предмет", clap_key = "клавиша «только Clap»", auto_clap = "авто-Clap",
            ["brewlings (combo key)"] = "брюлинги (клавиша комбо)", ["brewlings (no key)"] = "брюлинги (без клавиши)",
            ["combo (key held)"] = "комбо (клавиша зажата)", hit_run = "Hit & Run (шаг между ударами)",
            tp_split = "Primal Split ради сбития TP", ["auto_stance x2"] = "авто-стойка (двойное нажатие)",
            ["auto_stance (second press)"] = "авто-стойка (второе нажатие)",
            cant_attack = "Hit & Run (герой не может атаковать)" },
    }
    -- Вид приказа для строки «не скрипт»: ключ в TEXT. Остальные приказы показываются номером.
    local UO = Enum.UnitOrder
    local ORDER_KIND = {
        [UO.DOTA_UNIT_ORDER_MOVE_TO_POSITION] = "move", [UO.DOTA_UNIT_ORDER_MOVE_TO_TARGET] = "move",
        [UO.DOTA_UNIT_ORDER_MOVE_TO_DIRECTION] = "move", [UO.DOTA_UNIT_ORDER_ATTACK_MOVE] = "attack",
        [UO.DOTA_UNIT_ORDER_ATTACK_TARGET] = "attack", [UO.DOTA_UNIT_ORDER_CAST_POSITION] = "cast",
        [UO.DOTA_UNIT_ORDER_CAST_TARGET] = "cast", [UO.DOTA_UNIT_ORDER_CAST_TARGET_TREE] = "cast",
        [UO.DOTA_UNIT_ORDER_CAST_NO_TARGET] = "cast", [UO.DOTA_UNIT_ORDER_CAST_TOGGLE] = "cast",
        [UO.DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION] = "cast", [UO.DOTA_UNIT_ORDER_HOLD_POSITION] = "stop",
        [UO.DOTA_UNIT_ORDER_STOP] = "stop",
    }

    ---Строки вверху экрана: последний приказ скрипта и последний приказ не от скрипта, пока им меньше 4 секунд.
    local function draw_source(text)
        local t = GameRules.GetGameTime()
        local x = Render.ScreenSize().x / 2
        local y = ui.ov_source_y:Get()
        local own_age = t - state.own_time
        if state.own_reason and own_age >= 0 and own_age <= SOURCE_SECONDS then
            local label = REASON_TEXT[locale.lang][state.own_reason] or state.own_reason
            draw_text_centered(string.format(text.src_own, label, own_age), Vec2(x, y), 16,
                own_age < 1.0 and COLOR_SOURCE or COLOR_SOURCE_OLD)
            y = y + 20
        end
        local order = state.other_order
        local age = t - state.other_time
        if order and ui.ov_source_other:Get() and age >= 0 and age <= SOURCE_SECONDS then
            local kind = ORDER_KIND[order]
            local what = kind and text[kind] or string.format("%s %d", text.order, order)
            if state.other_ability ~= "" then what = what .. " " .. state.other_ability end
            local line = state.other_id ~= "" and string.format(text.src_signed, state.other_id, what, age)
                or string.format(text.src_manual, what, age)
            draw_text_centered(line, Vec2(x, y), 16, age < 1.0 and COLOR_TEXT or COLOR_SOURCE_OLD)
        end
    end

    ctx.draw_source = draw_source
end
