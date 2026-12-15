return function(ctx)
    local ENEMY, ui, STEPS, state = ctx.ENEMY, ctx.ui, ctx.STEPS, ctx.state
    local log_line = ctx.log_line

    ---Читает порядок шагов из списка «Combo order» (версия 1.9). Неизвестные и повторные идентификаторы пропускаются,
    ---а шаги, которых в ответе списка нет, дописываются в конец в порядке по умолчанию: что бы ни вернул чит,
    ---порядок получается полным.
    ---@return string[]
    local function read_order()
        ---@type any
        local list = ui.combo_order
        local ok, ids = pcall(function() return list:List() end)
        ---@type string[]
        local order = {}
        ---@type table<string, boolean>
        local seen = {}
        if ok and type(ids) == "table" then
            for _, id in ipairs(ids) do
                if type(id) == "string" and STEPS.known[id] and not seen[id] then
                    seen[id] = true
                    order[#order + 1] = id
                end
            end
        end
        for _, id in ipairs(STEPS.order) do
            if not seen[id] then order[#order + 1] = id end
        end
        return order
    end

    ---Обновляет state.order четыре раза в секунду. Смена порядка пишется в журнал и 4 секунды видна на экране
    ---(первое чтение после загрузки — только в журнал).
    ---@param t number
    local function refresh_order(t)
        if t < state.order_next then return end
        state.order_next = t + 0.25
        local order = read_order()
        local line = table.concat(order, " > ")
        if line ~= state.order_line then
            if state.order_line ~= "" then state.order_notice = t + 4.0 end
            state.order, state.order_line = order, line
            log_line("combo order: " .. line)
        end
    end

    ---Условия Primal Split в комбо (версия 1.9): дистанция до цели, HP цели, своё HP, число вражеских героев рядом.
    ---@param hero CHero
    ---@param target CHero
    ---@param my_pos Vector
    ---@param dist number
    ---@return boolean
    local function split_wanted(hero, target, my_pos, dist)
        if dist > ui.split_dist:Get() then return false end
        if Entity.GetHealth(target) / math.max(Entity.GetMaxHealth(target), 1) * 100 > ui.split_target_hp:Get() then return false end
        if Entity.GetHealth(hero) / math.max(Entity.GetMaxHealth(hero), 1) * 100 > ui.split_my_hp:Get() then return false end
        local need = ui.split_enemies:Get()
        if need > 1 then
            local count = 0
            for _, enemy in pairs(Heroes.InRadius(my_pos, 900, Entity.GetTeamNum(hero), ENEMY, true, true)) do
                if Entity.IsAlive(enemy) then count = count + 1 end
            end
            if count < need then return false end
        end
        return true
    end

    ctx.refresh_order = refresh_order
    ctx.split_wanted = split_wanted
end
