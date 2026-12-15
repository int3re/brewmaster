return function(ctx)
    local BLINKS, ITEMS, ui, state = ctx.BLINKS, ctx.ITEMS, ctx.ui, ctx.state
    local log_line, TOGGLE_BY_ABILITY, panel, HUD_BUTTON = ctx.log_line, ctx.TOGGLE_BY_ABILITY, ctx.panel, ctx.HUD_BUTTON
    local PANEL_REFRESH, PANEL_LOOKUP, panel_rect, hud_slots = ctx.PANEL_REFRESH, ctx.PANEL_LOOKUP, ctx.panel_rect, ctx.hud_slots
    local panel_unit, draw_mark, mark_tip = ctx.panel_unit, ctx.draw_mark, ctx.mark_tip

    -- ===== Метки на предметах инвентаря (версия 1.19) =====
    -- Имена панелей — из файлов игры (pak01_dir.vpk, снимок 2026-12-09): в hud/hud_reborn.vxml_c инвентарь
    -- DOTAInventory с id "inventory" и слот нейтрального предмета "inventory_neutral_slot"; в
    -- hud/dota_hud_inventory.vxml_c ряды слотов "inventory_list" и "inventory_list2". Сами слоты игра создаёт на
    -- лету — это те же панели, что у способностей (hud/dota_hud_ability_panel.vxml_c: кнопка "AbilityButton",
    -- картинка предмета "ItemImage"), поэтому перебираются дети рядов. Вложенность панелей по файлам не
    -- восстановить, поэтому ряды и нейтральный слот ищутся от нескольких панелей-якорей по очереди.
    -- [допущение] Адрес картинки предмета — "…/items/<имя без item_>_png…" (по такому пути иконки предметов грузит
    -- сам чит); если адреса нет, предмет слота берётся по номеру: NPC.GetItemByIndex, номера с нуля, по три в ряду
    -- (что шесть главных слотов идут первыми, в доке сказано только у NPC.GetItem: «1-6 slots and neutral item»).
    -- В игре не проверено: что нашлось, один раз пишется в журнал строкой «[BREW] items: ...».
    local INV_ANCHORS = { "inventory", "center_block", "lower_hud" }
    local INV_ROWS, INV_NEUTRAL, INV_IMAGE, INV_COLUMNS = { "inventory_list", "inventory_list2" }, "inventory_neutral_slot", "ItemImage", 3

    -- Переключатели предметов: у каждого предмета комбо — тот же вид, что у переключателя способности (читается
    -- через allowed(), пишется в меню). В общий список TOGGLES (панель способностей, отдельная полоса) не входят.
    do
        ---@param names string[]
        ---@param label string
        ---@param list CMenuMultiSelect|CMenuMultiComboBox
        local function item_toggle(names, label, list)
            ---@type AbilityToggle
            local toggle = { unit = "hero", ability = "item:" .. label, short = label, en = label .. " in the combo", ru = label .. " в комбо",
                get = function() return list:Get(label) end,
                set = function(on)
                    list:Set(label, on)
                    state.inventory_next = 0.0       -- кэш предметов комбо пересобрать сразу
                end }
            TOGGLE_BY_ABILITY[toggle.ability] = toggle
            for _, name in ipairs(names) do panel.item_toggle[name] = toggle end
        end
        for _, def in ipairs(ITEMS) do item_toggle(def.names, def.label, def.neutral and ui.neutral or ui.items) end
        item_toggle(BLINKS, "Blink", ui.combo_order)
    end

    ---Панели инвентаря HUD: ряды слотов и слот нейтрального предмета. Найденное запоминается, пока панели живы.
    ---@return UIPanel[]? rows
    ---@return UIPanel? neutral
    local function hud_inventory()
        local inv = panel.inv
        if inv then
            local ok, valid = pcall(inv.rows[1].IsValid, inv.rows[1])
            if ok and valid then return inv.rows, inv.neutral end
            panel.inv = nil
        end
        if panel.frame - panel.inv_lookup < PANEL_LOOKUP then return nil, nil end
        panel.inv_lookup = panel.frame
        ---@type UIPanel[], UIPanel?
        local rows, neutral = {}, nil
        for _, anchor in ipairs(INV_ANCHORS) do
            local ok, root = pcall(Panorama.GetPanelByName, anchor, false)
            if ok and root then
                if #rows == 0 then
                    for _, id in ipairs(INV_ROWS) do
                        local found, line = pcall(root.FindChildTraverse, root, id)
                        if found and line then rows[#rows + 1] = line end
                    end
                end
                if not neutral then
                    local found, slot = pcall(root.FindChildTraverse, root, INV_NEUTRAL)
                    if found and slot then neutral = slot end
                end
            end
        end
        if #rows == 0 then return nil, nil end
        panel.inv = { rows = rows, neutral = neutral }
        return rows, neutral
    end

    ---Переключатель предмета по адресу картинки слота. Имя файла должно стоять в адресе целиком:
    ---«…/blink_png.vtex» — это item_blink, «…/arcane_blink_png.vtex» — уже item_arcane_blink.
    ---@param src string
    ---@return AbilityToggle?
    local function src_toggle(src)
        local known = panel.src_cache[src]
        if known == nil then
            known = false
            for name, toggle in pairs(panel.item_toggle) do
                local short = "/" .. (name:gsub("^item_", ""))
                if src:find(short .. "_png", 1, true) or src:find(short .. ".", 1, true) then
                    known = toggle
                    break
                end
            end
            panel.src_cache[src] = known
        end
        return known or nil
    end

    ---Переключатель нейтрального предмета героя: первый предмет из списка «Neutral items», который у него есть.
    ---@param hero CHero
    ---@return AbilityToggle?
    local function neutral_toggle(hero)
        for _, def in ipairs(ITEMS) do
            if def.neutral then
                for _, name in ipairs(def.names) do
                    if NPC.GetItem(hero, name, true) then return panel.item_toggle[name] end
                end
            end
        end
        return nil
    end

    ---Ячейки на слотах инвентаря героя. Главные слоты: предмет — по картинке слота, а если адреса картинки нет — по
    ---номеру слота; нейтральный слот: по нейтральному предмету из списка, который есть у героя.
    ---@param hero CHero
    ---@param player CPlayer
    ---@param screen Vec2
    ---@return PanelCell[]? cells  nil — инвентарь в HUD не найден
    ---@return string how
    local function item_cells(hero, player, screen)
        local rows, neutral = hud_inventory()
        if not rows then return nil, "inventory not found" end
        local unit = panel_unit(player)
        if unit and unit ~= hero then return {}, "inventory, foreign unit" end
        ---@type PanelCell[]
        local cells = {}
        local by_image, by_slot, has_neutral = 0, 0, 0
        -- Сначала — по картинкам. Слоты, у которых предмет по картинке не узнан, запоминаются с их номером: место в
        -- ряду — по положению слота, если известен прямоугольник ряда (пустой слот игра могла скрыть), иначе по порядку.
        ---@type {slot: {x: number, y: number, w: number, h: number, src: string}, index: integer}[]
        local unknown = {}
        for row_index, line in ipairs(rows) do
            local rx, _, rw = panel_rect(line, screen, false)
            if not rx then rx, _, rw = panel_rect(line, screen, true) end
            for order, slot in ipairs(hud_slots(line, screen, INV_IMAGE)) do
                local toggle = slot.src ~= "" and src_toggle(slot.src) or nil
                if toggle then
                    by_image = by_image + 1
                    cells[#cells + 1] = { toggle = toggle, x = slot.x, y = slot.y, w = slot.w, h = slot.h, icon = false }
                else
                    local column = order - 1
                    if rx and rw and rw > 0 then
                        column = math.max(0, math.min(INV_COLUMNS - 1, math.floor((slot.x + slot.w / 2 - rx) / (rw / INV_COLUMNS))))
                    end
                    unknown[#unknown + 1] = { slot = slot, index = (row_index - 1) * INV_COLUMNS + column }
                end
            end
        end
        -- Затем — по номеру слота: для слотов без адреса картинки, а если по картинкам не узнан ни один предмет (адреса
        -- оказались не про предметы) — для всех. Когда картинки работают, слот с неузнанной картинкой — предмет не из комбо.
        for _, entry in ipairs(unknown) do
            if entry.slot.src == "" or by_image == 0 then
                local item = NPC.GetItemByIndex(hero, entry.index)
                local toggle = item and panel.item_toggle[Ability.GetName(item)] or nil
                if toggle then
                    by_slot = by_slot + 1
                    local slot = entry.slot
                    cells[#cells + 1] = { toggle = toggle, x = slot.x, y = slot.y, w = slot.w, h = slot.h, icon = false }
                end
            end
        end
        if neutral then
            local shown, visible = pcall(neutral.IsVisible, neutral)
            local toggle = shown and visible and neutral_toggle(hero) or nil
            if toggle then
                local has_button, button = pcall(neutral.FindChildTraverse, neutral, HUD_BUTTON)
                local target = has_button and button or neutral
                local x, y, w, h = panel_rect(target, screen, false)
                if not x then x, y, w, h = panel_rect(target, screen, true) end
                if x and y and w and h then
                    cells[#cells + 1] = { toggle = toggle, x = x, y = y, w = w, h = h, icon = false }
                    has_neutral = 1
                end
            end
        end
        return cells, string.format("HUD, by image %d, by slot %d, neutral %d", by_image, by_slot, has_neutral)
    end

    ---Рисует метки ВКЛ/ВЫКЛ на слотах предметов комбо и запоминает их прямоугольники для клика.
    ---@param hero CHero
    ---@param player CPlayer
    ---@param text table<string, string>
    function panel.draw_items(hero, player, text)
        local screen = Render.ScreenSize()
        if panel.frame - panel.item_frame >= PANEL_REFRESH then
            panel.item_frame = panel.frame
            local cells, how = item_cells(hero, player, screen)
            panel.item_cells = cells or {}
            local key = "items: " .. how
            if not panel.logged[key] then
                panel.logged[key] = true
                local first = panel.item_cells[1]
                log_line(string.format("%s, marks %d%s, screen %.0fx%.0f", key, #panel.item_cells,
                    first and string.format(", first %.0f,%.0f %.0fx%.0f", first.x, first.y, first.w, first.h) or "", screen.x, screen.y))
            end
        end
        local font_size = math.max(9, math.floor(11 * ui.pn_scale:Get() / 100))
        local shift = ui.pn_item_offset:Get()
        ---@type PanelMark?
        local hover = nil
        for _, cell in ipairs(panel.item_cells) do
            -- у верхнего края слота, внутри него: над нижним рядом места нет — там верхний ряд предметов
            local mark, hovered = draw_mark(cell.toggle, text, font_size, cell.x, cell.w, math.floor(cell.y + 1 + shift), 0.5, 6, 4)
            if hovered then hover = mark end
        end
        if hover then mark_tip(hover, text, screen) end
    end
end
