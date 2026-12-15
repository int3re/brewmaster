return function(ctx)
    local locale = ctx.locale
    local ui, allowed, flip, font = ctx.ui, ctx.allowed, ctx.flip, ctx.font
    local COLOR_TEXT, draw_text_centered, cd_icons, COLOR_ICON = ctx.COLOR_TEXT, ctx.draw_text_centered, ctx.cd_icons, ctx.COLOR_ICON
    local COLOR_ICON_CD, panel, PANEL_REFRESH, PANEL_DEBOUNCE = ctx.COLOR_ICON_CD, ctx.panel, ctx.PANEL_REFRESH, ctx.PANEL_DEBOUNCE
    local COLOR_MARK_ON, COLOR_MARK_OFF, COLOR_MARK_EDGE, COLOR_MARK_HOVER = ctx.COLOR_MARK_ON, ctx.COLOR_MARK_OFF, ctx.COLOR_MARK_EDGE, ctx.COLOR_MARK_HOVER
    local COLOR_TIP_BG, refresh_cells = ctx.COLOR_TIP_BG, ctx.refresh_cells

    ---Клик по метке под курсором. true — курсор был на метке (одно нажатие могут увидеть и событие, и опрос мыши —
    ---переключаем один раз, но клик считаем своим в обоих случаях).
    ---@param source string
    ---@return boolean
    local function panel_click(source)
        for _, mark in ipairs(panel.marks) do
            if Input.IsCursorInRect(mark.x, mark.y, mark.w, mark.h) then
                if panel.frame - panel.click_frame >= PANEL_DEBOUNCE then
                    panel.click_frame = panel.frame
                    flip(mark.toggle, source)
                end
                return true
            end
        end
        return false
    end

    ---Рисует одну метку ВКЛ/ВЫКЛ и запоминает её прямоугольник для клика (версия 1.19: общая для способностей и
    ---предметов). Возвращает метку и «курсор на ней».
    ---@param toggle AbilityToggle
    ---@param text table<string, string>
    ---@param font_size integer
    ---@param cx number          левый край и ширина значка, к которому относится метка
    ---@param cw number
    ---@param y integer          верх метки
    ---@param min_part number    наименьшая ширина метки в долях ширины значка
    ---@param pad integer        поля вокруг подписи: по ширине и по высоте
    ---@param tall integer
    ---@return PanelMark mark
    ---@return boolean hovered
    local function draw_mark(toggle, text, font_size, cx, cw, y, min_part, pad, tall)
        local on = allowed(toggle.ability)
        local label = on and text.on or text.off
        local w = math.floor(math.max(cw * min_part, Render.TextSize(font, font_size, label).x + pad))
        local h = font_size + tall
        local x = math.floor(cx + (cw - w) / 2)
        local hovered = Input.IsCursorInRect(x, y, w, h)
        Render.FilledRect(Vec2(x, y), Vec2(x + w, y + h), on and COLOR_MARK_ON or COLOR_MARK_OFF, 4.0)
        Render.Rect(Vec2(x, y), Vec2(x + w, y + h), hovered and COLOR_MARK_HOVER or COLOR_MARK_EDGE, 4.0, Enum.DrawFlags.None, 1.0)
        draw_text_centered(label, Vec2(x + w / 2, y + tall // 2 - 1), font_size, COLOR_TEXT)
        local mark = { toggle = toggle, x = x, y = y, w = w, h = h }
        panel.marks[#panel.marks + 1] = mark
        return mark, hovered
    end

    ---Подсказка над меткой под курсором (что именно она включает) и запасной способ поймать клик по ней.
    ---@param hover PanelMark
    ---@param text table<string, string>
    ---@param screen Vec2
    local function mark_tip(hover, text, screen)
        local can_click = ui.pn_click:Get()
        local tip = locale.lang == "ru" and hover.toggle.ru or hover.toggle.en
        if can_click then tip = tip .. " — " .. text.click end
        local tip_size = Render.TextSize(font, 13, tip)
        local tx = math.floor(math.max(4, math.min(hover.x + hover.w / 2 - tip_size.x / 2 - 6, screen.x - tip_size.x - 16)))
        local ty = math.floor(hover.y - tip_size.y - 12)
        Render.FilledRect(Vec2(tx, ty), Vec2(tx + tip_size.x + 12, ty + tip_size.y + 6), COLOR_TIP_BG, 4.0)
        Render.Text(font, 13, tip, Vec2(tx + 6, ty + 3), COLOR_TEXT)
        -- запасной способ поймать клик, если чит не прислал событие мыши в OnKeyEvent
        if can_click and Input.IsKeyDownOnce(Enum.ButtonCode.KEY_MOUSE1, false) then
            panel_click("poll")
        end
    end

    ---Рисует метки ВКЛ/ВЫКЛ над значками способностей и запоминает их прямоугольники для клика.
    ---@param hero CHero
    ---@param player CPlayer
    ---@param text table<string, string>
    local function draw_panel(hero, player, text)
        local screen = Render.ScreenSize()
        if panel.frame - panel.layout_frame >= PANEL_REFRESH then
            panel.layout_frame = panel.frame
            refresh_cells(hero, player, screen)
        end
        local scale = ui.pn_scale:Get() / 100
        local shift = ui.pn_offset:Get()
        local font_size = math.max(10, math.floor(13 * scale))
        ---@type PanelMark?
        local hover = nil
        for _, cell in ipairs(panel.cells) do
            local toggle = cell.toggle
            local on = allowed(toggle.ability)
            if cell.icon then
                local handle = cd_icons[toggle.ability]
                if handle then
                    Render.Image(handle, Vec2(cell.x, cell.y), Vec2(cell.w, cell.h), on and COLOR_ICON or COLOR_ICON_CD, 4.0)
                else
                    Render.FilledRect(Vec2(cell.x, cell.y), Vec2(cell.x + cell.w, cell.y + cell.h), COLOR_TIP_BG, 4.0)
                    draw_text_centered(toggle.short, Vec2(cell.x + cell.w / 2, cell.y + cell.h / 2 - 7), 13, COLOR_TEXT)
                end
            end
            local mark, hovered = draw_mark(toggle, text, font_size, cell.x, cell.w, math.floor(cell.y - (font_size + 6) - 3 + shift), 0.72, 10, 6)
            if hovered then hover = mark end
        end
        if hover then mark_tip(hover, text, screen) end
    end

    ctx.panel_click = panel_click
    ctx.draw_mark = draw_mark
    ctx.mark_tip = mark_tip
    ctx.draw_panel = draw_panel
end
