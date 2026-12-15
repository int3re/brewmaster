return function(ctx)
    local ENEMY, ui, state, is_spell_immune = ctx.ENEMY, ctx.ui, ctx.state, ctx.is_spell_immune
    local log_line, is_valid_target, nearest_tower, nearest_ally = ctx.log_line, ctx.is_valid_target, ctx.nearest_tower, ctx.nearest_ally
    local linkens_blocks = ctx.linkens_blocks

    ---Точка, в сторону которой Fire тянет цель (nil — тянуть некуда).
    ---@param hero CHero
    ---@param target CHero
    ---@param target_pos Vector
    ---@param mode_override? integer  версия 1.17: взять этот режим вместо выбранного в меню
    ---@return Vector?
    local function pull_destination(hero, target, target_pos, mode_override)
        local mode = mode_override or ui.sp_pull:Get()

        ---Прочь от остальных врагов: от их средней точки через цель.
        ---@return Vector?
        local function away()
            local sum_x, sum_y, count = 0, 0, 0
            for _, enemy in pairs(Heroes.InRadius(target_pos, 1200, Entity.GetTeamNum(hero), ENEMY, true, true)) do
                if enemy ~= target and Entity.IsAlive(enemy) then
                    local p = Entity.GetAbsOrigin(enemy)
                    sum_x, sum_y, count = sum_x + p.x, sum_y + p.y, count + 1
                end
            end
            if count == 0 then return nil end
            local direction = Vector(target_pos.x - sum_x / count, target_pos.y - sum_y / count, 0)
            if direction:Length2D() < 1 then return nil end
            return target_pos + direction:Normalized():Scaled(1000)
        end

        if mode == 1 then
            return nearest_tower(hero, target_pos, 2500)
        elseif mode == 2 then
            return nearest_ally(hero, target_pos, 2500)
        elseif mode == 3 then
            return away()
        elseif mode == 4 then
            return Input.GetWorldCursorPos()
        elseif mode == 5 then
            -- версия 1.13, «умно»: под свою башню рядом → к союзному герою рядом → прочь от остальных врагов
            -- версия 1.18: если нет ничего из этого (один враг, ни башни, ни союзника рядом) — в сторону ближайшей своей
            -- башни, то есть вглубь своей территории; раньше в такой драке Fire не тянул вовсе
            return nearest_tower(hero, target_pos, 1200) or nearest_ally(hero, target_pos, 1500) or away()
                or nearest_tower(hero, target_pos, math.huge)
        end
        return nil
    end

    ---Почему брюлинг пока не применяет способность по цели комбо (версия 1.18): строка в журнал при смене причины.
    ---@param brewling Brewling
    ---@param why string?  nil — причины больше нет
    ---@param t number
    local function waits(brewling, why, t)
        if state.wait_why[brewling.index] == why then return end
        state.wait_why[brewling.index] = why
        if why then log_line(string.format("%s waits: %s, %.1f", brewling.kind, why, t)) end
    end

    ---Рывок Fire сначала идёт в цель комбо, а не на спасение союзника (версия 1.18, настройка «Fire Pull: what first»):
    ---цель есть, её можно тянуть, есть куда, и она не дальше 900 от Fire. Иначе рывок свободен для союзника.
    ---@param hero CHero
    ---@param target CHero?
    ---@param pos Vector  где стоит Fire
    ---@param t number
    ---@return boolean
    local function target_first(hero, target, pos, t)
        if ui.sp_pull_first:Get() ~= 0 or ui.sp_pull:Get() == 0 or t < state.pull_hold then return false end
        if not target or not is_valid_target(target) or is_spell_immune(target) or linkens_blocks(target) then return false end
        local target_pos = Entity.GetAbsOrigin(target)
        return target_pos:Distance2D(pos) <= 900 and pull_destination(hero, target, target_pos) ~= nil
    end

    ctx.pull_destination = pull_destination
    ctx.waits = waits
    ctx.target_first = target_first
end
