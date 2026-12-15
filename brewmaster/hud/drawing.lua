return function(ctx)
    local AB, STANCE, spell_icon, ui = ctx.AB, ctx.STANCE, ctx.spell_icon, ctx.ui
    local state, npc_valid, TOGGLES = ctx.state, ctx.npc_valid, ctx.TOGGLES

    local font = Render.LoadFont("Arial", Enum.FontCreate.FONTFLAG_ANTIALIAS, 600)
    local COLOR_TEXT = Color(255, 255, 255, 255)
    local COLOR_SHADOW = Color(0, 0, 0, 220)
    local COLOR_RING = Color(120, 200, 255, 160)
    local COLOR_RING_READY = Color(120, 255, 140, 200)
    local COLOR_TARGET = Color(255, 70, 70, 230)
    local STANCE_VIEW = {
        [STANCE.DRUNKEN_BRAWLER_STATE_EARTH] = { key = "earth", color = Color(205, 160, 90, 255) },
        [STANCE.DRUNKEN_BRAWLER_STATE_STORM] = { key = "storm", color = Color(120, 190, 255, 255) },
        [STANCE.DRUNKEN_BRAWLER_STATE_FIRE] = { key = "fire", color = Color(255, 130, 50, 255) },
    }

    -- Кольцо радиуса: точки на земле пересчитываются, только когда герой сдвинулся или изменился радиус.
    -- Пока герой стоит, на кадр остаётся одна проекция на точку вместо проекции и запроса высоты земли.
    local RING_SEGMENTS = 40
    local ring = {
        cell_x = math.huge, cell_y = math.huge, radius = -1,
        ---@type Vector[]
        points = {},
    }
    for i = 1, RING_SEGMENTS + 1 do ring.points[i] = Vector() end

    ---@param text string
    ---@param center Vec2   точка, по которой текст центрируется по горизонтали
    ---@param size number
    ---@param color Color
    local function draw_text_centered(text, center, size, color)
        local text_size = Render.TextSize(font, size, text)
        local pos = Vec2(center.x - text_size.x / 2, center.y)
        Render.Text(font, size, text, Vec2(pos.x + 1, pos.y + 1), COLOR_SHADOW)
        Render.Text(font, size, text, pos, color)
    end

    ---Окружность на земле: отрезки между спроецированными точками.
    ---@param center Vector
    ---@param radius number
    ---@param color Color
    local function draw_world_circle(center, radius, color)
        local cell_x, cell_y = math.floor(center.x / 4), math.floor(center.y / 4)
        if cell_x ~= ring.cell_x or cell_y ~= ring.cell_y or radius ~= ring.radius then
            ring.cell_x, ring.cell_y, ring.radius = cell_x, cell_y, radius
            for i = 0, RING_SEGMENTS do
                local angle = i / RING_SEGMENTS * 2 * math.pi
                local x = center.x + math.cos(angle) * radius
                local y = center.y + math.sin(angle) * radius
                ring.points[i + 1]:Set(x, y, World.GetGroundZ(x, y))
            end
        end
        ---@type Vec2?
        local prev = nil
        for i = 1, RING_SEGMENTS + 1 do
            local point, visible = Render.WorldToScreen(ring.points[i])
            if visible and prev then
                Render.Line(prev, point, color, 1.5)
            end
            prev = visible and point or nil
        end
    end

    -- Кулдауны способностей брюлингов (версия 1.4). Путь иконок — как у самого чита в его журнале:
    -- panorama/images/spellicons/<имя>_png.vtex_c. Если иконка не загрузилась, рисуется короткая подпись.
    local CD_ABILITIES = {
        earth = { AB.boulder },
        storm = { AB.dispel, AB.cyclone, AB.wind_walk },
        fire = { AB.pull },
        void = { AB.pulse },
    }
    local CD_SHORT = {
        [AB.boulder] = "HB", [AB.dispel] = "DM", [AB.cyclone] = "CY", [AB.wind_walk] = "WW", [AB.pull] = "FP", [AB.pulse] = "AP",
    }
    ---@type table<string, integer>
    local cd_icons = {}
    for _, list in pairs(CD_ABILITIES) do
        for _, name in ipairs(list) do
            local ok, handle = pcall(Render.LoadImage, "panorama/images/spellicons/" .. name .. "_png.vtex_c")
            if ok and handle then cd_icons[name] = handle end
        end
    end
    for _, toggle in ipairs(TOGGLES) do              -- версия 1.7: иконки способностей героя для отдельной полосы
        if not cd_icons[toggle.ability] then
            local ok, handle = pcall(Render.LoadImage, spell_icon(toggle.ability))
            if ok and handle then cd_icons[toggle.ability] = handle end
        end
    end
    local COLOR_ICON = Color(255, 255, 255, 255)
    local COLOR_ICON_CD = Color(90, 90, 90, 230)

    ---Ряд иконок способностей под каждым брюлингом: готовая — яркая, на кулдауне — тёмная с секундами.
    local function draw_cooldowns()
        local size = ui.ov_cd_size:Get()
        local offset = ui.ov_cd_offset:Get()
        for _, brewling in ipairs(state.brewlings) do
            local list = CD_ABILITIES[brewling.kind]
            if list and npc_valid(brewling.npc) then
                local screen, visible = Render.WorldToScreen(Entity.GetAbsOrigin(brewling.npc))
                if visible then
                    local x = math.floor(screen.x - (#list * (size + 2) - 2) / 2)
                    local y = math.floor(screen.y + offset)
                    for i, name in ipairs(list) do
                        local ability = NPC.GetAbility(brewling.npc, name)
                        if ability and Ability.GetLevel(ability) > 0 then
                            local cooldown = Ability.GetCooldown(ability)
                            local left = x + (i - 1) * (size + 2)
                            local handle = cd_icons[name]
                            if handle then
                                Render.Image(handle, Vec2(left, y), Vec2(size, size), cooldown > 0 and COLOR_ICON_CD or COLOR_ICON, 4.0)
                            else
                                draw_text_centered(CD_SHORT[name], Vec2(left + size / 2, y - 14), 12, cooldown > 0 and COLOR_ICON_CD or COLOR_TEXT)
                            end
                            if cooldown > 0 then
                                draw_text_centered(string.format(cooldown >= 10 and "%.0f" or "%.1f", cooldown),
                                    Vec2(left + size / 2, y + size / 2 - 7), 14, COLOR_TEXT)
                            end
                        end
                    end
                end
            end
        end
    end

    ctx.font = font
    ctx.COLOR_TEXT = COLOR_TEXT
    ctx.COLOR_RING = COLOR_RING
    ctx.COLOR_RING_READY = COLOR_RING_READY
    ctx.COLOR_TARGET = COLOR_TARGET
    ctx.STANCE_VIEW = STANCE_VIEW
    ctx.ring = ring
    ctx.draw_text_centered = draw_text_centered
    ctx.draw_world_circle = draw_world_circle
    ctx.cd_icons = cd_icons
    ctx.COLOR_ICON = COLOR_ICON
    ctx.COLOR_ICON_CD = COLOR_ICON_CD
    ctx.draw_cooldowns = draw_cooldowns
end
