return function(ctx)
    local AB, ui, state, log_line = ctx.AB, ctx.ui, ctx.state, ctx.log_line
    local TOGGLES, TOGGLE_BY_ABILITY = ctx.TOGGLES, ctx.TOGGLE_BY_ABILITY

    -- ===== Переключатели на панели способностей (версия 1.7) =====
    -- Имена панелей HUD — не из доки API и не по памяти, а из файлов игры (pak01_dir.vpk, снимок 2026-12-08):
    --   panorama/layout/hud/hud_reborn.vxml_c — список способностей DOTAAbilityList с id "abilities"; среди панелей
    --     над ним есть "AbilitiesAndStatBranch", "center_block", "lower_hud";
    --   panorama/layout/hud/dota_hud_ability_panel.vxml_c — в панели способности кнопка "AbilityButton" и картинка
    --     "AbilityImage".
    -- Сами панели способностей игра создаёт на лету, их id в файлах нет — поэтому перебираются дети списка.
    -- Способность к панели подбирается по адресу картинки (GetImageSrc); если в адресе имён нет — по порядку: видимые
    -- способности юнита слева направо. Не вышло ни так, ни так — рисуется отдельная полоса значков.
    -- В игре не проверено: что нашлось, один раз пишется в журнал строкой «[BREW] panel: ...».
    ---@class PanelCell
    ---@field toggle AbilityToggle
    ---@field x number               прямоугольник значка способности на экране
    ---@field y number
    ---@field w number
    ---@field h number
    ---@field icon boolean           значок рисует сам скрипт (отдельная полоса), а не игра

    ---@class PanelMark
    ---@field toggle AbilityToggle
    ---@field x integer
    ---@field y integer
    ---@field w integer
    ---@field h integer

    local panel = {
        frame = 0,                   -- счётчик кадров OnDraw
        ---@type UIPanel?
        list = nil,                  -- найденный список способностей HUD
        lookup_frame = -1000,
        layout_frame = -1000,
        ---@type PanelCell[]
        cells = {},
        ---@type PanelMark[]
        marks = {},                  -- метки последнего кадра: по ним проверяется клик
        click_frame = -1000,
        ---@type table<string, boolean>
        logged = {},                 -- какие варианты «что нашлось» уже записаны в журнал
        -- версия 1.19: метки на предметах инвентаря
        ---@type table<string, AbilityToggle>
        item_toggle = {},            -- внутреннее имя предмета -> его переключатель
        ---@type {rows: UIPanel[], neutral: UIPanel?}?
        inv = nil,                   -- найденные панели инвентаря HUD: ряды слотов и слот нейтрального предмета
        inv_lookup = -1000,
        item_frame = -1000,
        ---@type PanelCell[]
        item_cells = {},
        ---@type table<string, AbilityToggle|false>
        src_cache = {},              -- адрес картинки слота -> переключатель предмета (false — предмет не из комбо)
        ---@type fun(hero: CHero, player: CPlayer, text: table<string, string>)?
        draw_items = nil,
    }

    local HUD_ANCHORS = { "AbilitiesAndStatBranch", "center_block", "lower_hud" }
    local HUD_LIST, HUD_BUTTON, HUD_IMAGE = "abilities", "AbilityButton", "AbilityImage"
    local PANEL_REFRESH = 8          -- раз во столько кадров пересчитываются ячейки (панели HUD опрашивать недёшево)
    local PANEL_LOOKUP = 120         -- раз во столько кадров повторяется поиск списка способностей, если его нет
    local PANEL_DEBOUNCE = 12        -- столько кадров после переключения новые клики не считаются

    local COLOR_MARK_ON = Color(38, 112, 52, 235)
    local COLOR_MARK_OFF = Color(128, 40, 40, 235)
    local COLOR_MARK_EDGE = Color(255, 255, 255, 70)
    local COLOR_MARK_HOVER = Color(255, 255, 255, 235)
    local COLOR_TIP_BG = Color(0, 0, 0, 215)

    ---Список способностей в HUD игры: найденная панель запоминается, пока она жива.
    ---@return UIPanel?
    local function hud_ability_list()
        local list = panel.list
        if list then
            local ok, valid = pcall(list.IsValid, list)
            if ok and valid then return list end
            panel.list = nil
        end
        if panel.frame - panel.lookup_frame < PANEL_LOOKUP then return nil end
        panel.lookup_frame = panel.frame
        for _, anchor in ipairs(HUD_ANCHORS) do
            local ok, root = pcall(Panorama.GetPanelByName, anchor, false)
            if ok and root then
                local found, child = pcall(root.FindChildTraverse, root, HUD_LIST)
                if found and child then
                    panel.list = child
                    return child
                end
            end
        end
        return nil
    end

    ---Экранный прямоугольник панели HUD или nil, если он пустой либо выходит за экран.
    ---@param p UIPanel
    ---@param screen Vec2
    ---@param use_js boolean  считать через JS-функцию игры (второй способ из доки GetBounds)
    ---@return number? x
    ---@return number? y
    ---@return number? w
    ---@return number? h
    local function panel_rect(p, screen, use_js)
        local ok, b = pcall(p.GetBounds, p, use_js)
        if ok and type(b) == "table" and type(b.x) == "number" and type(b.y) == "number"
            and type(b.w) == "number" and type(b.h) == "number"
            and b.w >= 8 and b.h >= 8 and b.x >= 0 and b.y >= 0 and b.x + b.w <= screen.x + 1 and b.y + b.h <= screen.y + 1 then
            return b.x, b.y, b.w, b.h
        end
        return nil
    end

    ---Видимые панели способностей слева направо: прямоугольник кнопки и адрес картинки.
    ---@param list UIPanel
    ---@param screen Vec2
    ---@param image_id? string  id картинки внутри слота (по умолчанию — картинка способности)
    ---@return {x: number, y: number, w: number, h: number, src: string}[]
    local function hud_slots(list, screen, image_id)
        local slots = {}
        local ok, count = pcall(list.GetChildCount, list)
        if not ok or type(count) ~= "number" or count < 1 then return slots end
        -- С нуля или с единицы считает индексы GetChild, дока не говорит. Спрашиваем индекс первого ребёнка и за
        -- границы списка не выходим: что вернёт чит на несуществующий индекс, неизвестно.
        local base = 0
        local has_first, first = pcall(list.GetFirstChild, list)
        if has_first and first then
            local got, at = pcall(list.GetChildIndex, list, first)
            if got and at == 1 then base = 1 end
        end
        for i = base, base + count - 1 do
            local found, slot = pcall(list.GetChild, list, i)
            if found and slot then
                local shown, visible = pcall(slot.IsVisible, slot)
                if shown and visible then
                    local has_button, button = pcall(slot.FindChildTraverse, slot, HUD_BUTTON)
                    local target = has_button and button or slot
                    local x, y, w, h = panel_rect(target, screen, false)
                    if not x then x, y, w, h = panel_rect(target, screen, true) end
                    if x and y and w and h then
                        local src = ""
                        local has_image, image = pcall(slot.FindChildTraverse, slot, image_id or HUD_IMAGE)
                        if has_image and image then
                            local got, value = pcall(image.GetImageSrc, image)
                            if got and type(value) == "string" then src = value end
                        end
                        slots[#slots + 1] = { x = x, y = y, w = w, h = h, src = src }
                    end
                end
            end
        end
        table.sort(slots, function(a, b) return a.x < b.x end)
        return slots
    end

    ---Адрес картинки показывает именно эту способность: имя должно стоять в адресе целиком.
    ---«…/brewmaster_primal_split_png.vtex» подходит, «…/brewmaster_primal_split_cancel_png.vtex» — нет.
    ---@param src string
    ---@param ability string
    ---@return boolean
    local function src_is(src, ability)
        local from, to = src:find(ability, 1, true)
        if not from then return false end
        local rest = src:sub(to + 1)
        return rest == "" or rest:sub(1, 4) == "_png" or rest:find("^[^%w_]") ~= nil
    end

    -- Версия 1.14: значок способности может называться иначе, чем она сама. У Drunken Brawler он свой на каждую
    -- стойку — имена из файлов игры (pak01_dir.vpk, panorama/images/spellicons/brewmaster_drunken_brawler_*_png).
    ---@type table<string, string[]>
    local ICON_VARIANTS = { [AB.brawler] = { "_earth", "_storm", "_fire", "_void", "_active", "_crit", "_miss" } }

    ---Адрес картинки показывает эту способность: её имя или один из вариантов её значка.
    ---@param src string
    ---@param ability string
    ---@return boolean
    local function src_has(src, ability)
        if src_is(src, ability) then return true end
        for _, suffix in ipairs(ICON_VARIANTS[ability] or {}) do
            if src_is(src, ability .. suffix) then return true end
        end
        return false
    end

    ---Чьи способности сейчас на панели: юнит под запросом (клик по чужому юниту), иначе первый выделенный.
    ---@param player CPlayer
    ---@return CNPC?
    local function panel_unit(player)
        local ok, unit = pcall(Player.GetQueryUnit, player)
        if ok and unit then return unit end
        local got, selected = pcall(Player.GetSelectedUnits, player)
        if got and type(selected) == "table" then
            local _, first = next(selected)
            return first
        end
        return nil
    end

    ---"hero", вид брюлинга или nil, если юнит не наш.
    ---@param unit CNPC
    ---@param hero CHero
    ---@return string?
    local function panel_owner(unit, hero)
        if unit == hero then return "hero" end
        for _, brewling in ipairs(state.brewlings) do
            if brewling.npc == unit then return brewling.kind end
        end
        return nil
    end

    ---Имена способностей юнита в том порядке, в каком их показывает панель: без скрытых и без талантов.
    ---@param unit CNPC
    ---@param skip_innate boolean  не считать пассивные врождённые способности (в HUD у них своё место)
    ---@return string[]
    local function shown_abilities(unit, skip_innate)
        local names = {}
        for i = 0, 23 do
            local ability = NPC.GetAbilityByIndex(unit, i)
            if ability and not Ability.IsHidden(ability) and not Ability.IsAttributes(ability)
                and not (skip_innate and Ability.IsInnatePassive(ability)) then
                names[#names + 1] = Ability.GetName(ability)
            end
        end
        return names
    end

    ---Ячейки над панелью игры: к видимым панелям способностей подбираются переключатели.
    ---@param hero CHero
    ---@param player CPlayer
    ---@param screen Vec2
    ---@return PanelCell[]? cells  nil — панель найти или разобрать не удалось
    ---@return string how          способ сопоставления или причина неудачи (для журнала)
    local function hud_cells(hero, player, screen)
        local list = hud_ability_list()
        if not list then return nil, "HUD list not found" end
        local slots = hud_slots(list, screen)
        if #slots == 0 then return nil, "HUD list has no visible slots" end
        local unit = panel_unit(player)
        local owner = unit and panel_owner(unit, hero) or nil
        local shard = NPC.HasShard(hero)
        if unit and not owner then return {}, "HUD, foreign unit" end

        ---@type PanelCell[]
        local cells = {}
        -- 1) по адресу картинки
        for _, slot in ipairs(slots) do
            for _, toggle in ipairs(TOGGLES) do
                if (not owner or toggle.unit == owner) and (toggle.ability ~= AB.courage or shard)
                    and src_has(slot.src, toggle.ability) then
                    cells[#cells + 1] = { toggle = toggle, x = slot.x, y = slot.y, w = slot.w, h = slot.h, icon = false }
                    break
                end
            end
        end
        if #cells > 0 then return cells, "HUD by image" end

        -- 2) по порядку: число видимых способностей юнита должно совпасть с числом панелей
        if not unit then return nil, "HUD unit unknown" end
        local names = shown_abilities(unit, true)
        if #names ~= #slots then names = shown_abilities(unit, false) end
        if #names ~= #slots then
            return nil, string.format("HUD order mismatch: %d slots, %d abilities", #slots, #names)
        end
        for i, slot in ipairs(slots) do
            local toggle = TOGGLE_BY_ABILITY[names[i]]
            if toggle and (toggle.ability ~= AB.courage or shard) then
                cells[#cells + 1] = { toggle = toggle, x = slot.x, y = slot.y, w = slot.w, h = slot.h, icon = false }
            end
        end
        return cells, "HUD by order"
    end

    ---Отдельная полоса значков в нижней части экрана: способности героя (вне Primal Split) и живых брюлингов.
    ---@param screen Vec2
    ---@return PanelCell[]
    ---@param hero CHero
    local function strip_cells(screen, hero)
        ---@type table<string, boolean>
        local kinds = { hero = not state.split_active }
        for _, brewling in ipairs(state.brewlings) do kinds[brewling.kind] = true end
        ---@type AbilityToggle[]
        local list = {}
        for _, toggle in ipairs(TOGGLES) do
            if kinds[toggle.unit] and (toggle.ability ~= AB.courage or NPC.HasShard(hero)) then
                list[#list + 1] = toggle
            end
        end
        local size = math.floor(40 * ui.pn_scale:Get() / 100)
        local gap = math.floor(size * 0.35)
        local x = math.floor(screen.x / 2 - (#list * (size + gap) - gap) / 2) + ui.pn_strip_x:Get()
        local y = math.floor(screen.y * 0.74) + ui.pn_strip_y:Get()
        ---@type PanelCell[]
        local cells = {}
        for i, toggle in ipairs(list) do
            cells[i] = { toggle = toggle, x = x + (i - 1) * (size + gap), y = y, w = size, h = size, icon = true }
        end
        return cells
    end

    ---Пересчитывает ячейки по настройке «Ability toggles»; каждый новый вариант результата пишет в журнал один раз.
    ---@param hero CHero
    ---@param player CPlayer
    ---@param screen Vec2
    local function refresh_cells(hero, player, screen)
        ---@type PanelCell[]?
        local cells = nil
        local how = "strip"
        if ui.pn_mode:Get() == 1 then
            cells, how = hud_cells(hero, player, screen)
            if not cells then how = "strip, because " .. how end
        end
        if not cells then cells = strip_cells(screen, hero) end
        panel.cells = cells
        local key = how .. "/" .. #cells
        if not panel.logged[key] then
            panel.logged[key] = true
            local first = cells[1]
            log_line(string.format("panel: %s, marks %d%s, screen %.0fx%.0f", how, #cells,
                first and string.format(", first %.0f,%.0f %.0fx%.0f", first.x, first.y, first.w, first.h) or "", screen.x, screen.y))
        end
    end

    ctx.panel = panel
    ctx.HUD_BUTTON = HUD_BUTTON
    ctx.PANEL_REFRESH = PANEL_REFRESH
    ctx.PANEL_LOOKUP = PANEL_LOOKUP
    ctx.PANEL_DEBOUNCE = PANEL_DEBOUNCE
    ctx.COLOR_MARK_ON = COLOR_MARK_ON
    ctx.COLOR_MARK_OFF = COLOR_MARK_OFF
    ctx.COLOR_MARK_EDGE = COLOR_MARK_EDGE
    ctx.COLOR_MARK_HOVER = COLOR_MARK_HOVER
    ctx.COLOR_TIP_BG = COLOR_TIP_BG
    ctx.panel_rect = panel_rect
    ctx.hud_slots = hud_slots
    ctx.panel_unit = panel_unit
    ctx.refresh_cells = refresh_cells
end
