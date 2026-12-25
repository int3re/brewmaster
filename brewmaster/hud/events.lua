return function(ctx)
    local locale = ctx.locale
    local script, AB, TEXT, ui = ctx.script, ctx.AB, ctx.TEXT, ctx.ui
    local STEPS, state, reset_state, ready_ability = ctx.STEPS, ctx.state, ctx.reset_state, ctx.ready_ability
    local npc_valid, guarded, allowed, is_valid_target = ctx.npc_valid, ctx.guarded, ctx.allowed, ctx.is_valid_target
    local COLOR_TEXT, COLOR_RING, COLOR_RING_READY, COLOR_TARGET = ctx.COLOR_TEXT, ctx.COLOR_RING, ctx.COLOR_RING_READY, ctx.COLOR_TARGET
    local STANCE_VIEW, ring, draw_text_centered, draw_world_circle = ctx.STANCE_VIEW, ctx.ring, ctx.draw_text_centered, ctx.draw_world_circle
    local draw_cooldowns, draw_source, panel, panel_click = ctx.draw_cooldowns, ctx.draw_source, ctx.panel, ctx.panel_click
    local draw_panel = ctx.draw_panel

    function script.OnDraw()
        panel.frame = panel.frame + 1
        if #panel.marks > 0 then panel.marks = {} end      -- метки живут один кадр: не нарисованы — клика по ним нет
        local hero = state.hero
        if not hero or not ui.enabled:Get() then return end
        local text = TEXT[locale.lang]

        -- версия 1.4: кулдауны брюлингов и индикатор режима побега
        if ui.ov_cooldowns:Get() and #state.brewlings > 0 then
            guarded("cooldown_overlay", draw_cooldowns)
        end
        if state.escape_on then
            local carrier = state.escape_carrier
            local label = text.escape
            if carrier and ui.esc_priority:Get() then label = label .. " · " .. carrier.kind:upper() end
            draw_text_centered(label, Vec2(Render.ScreenSize().x / 2, 170), 20, COLOR_TARGET)
        end
        -- версия 1.8: кто отдал последний приказ
        if ui.ov_source:Get() then
            guarded("order_source_draw", draw_source, text)
        end
        -- версия 1.9: порядок комбо поменяли — 4 секунды показываем новый
        if GameRules.GetGameTime() < state.order_notice then
            local names = {}
            for i, id in ipairs(state.order) do names[i] = STEPS.names[locale.lang][id] or id end
            draw_text_centered(text.combo_order .. table.concat(names, " > "), Vec2(Render.ScreenSize().x / 2, ui.ov_source_y:Get() + 46), 16, COLOR_TEXT)
        end
        -- версия 1.11: авто-стойку переключили клавишей
        if GameRules.GetGameTime() < state.stance_notice then
            draw_text_centered(allowed(AB.brawler) and text.stance_on or text.stance_off,
                Vec2(Render.ScreenSize().x / 2, ui.ov_source_y:Get() + 68), 18, COLOR_TEXT)
        end

        if Entity.IsAlive(hero) and not state.split_active then
            local hero_pos = Entity.GetAbsOrigin(hero)
            -- радиус Thunder Clap: зелёный, когда способность готова
            if ui.ov_clap:Get() then
                local ready = ready_ability(hero, AB.clap) ~= nil
                draw_world_circle(hero_pos, ui.clap_radius:Get(), ready and COLOR_RING_READY or COLOR_RING)
            end
            local screen, visible = Render.WorldToScreen(hero_pos)
            if visible then
                -- текущая стойка под героем
                if ui.ov_stance:Get() then
                    local brawler = NPC.GetAbility(hero, AB.brawler)
                    if brawler and Ability.GetLevel(brawler) > 0 then
                        ---@cast brawler CDrunkenBrawler
                        local view = STANCE_VIEW[DrunkenBrawler.GetState(brawler)]
                        if view then
                            draw_text_centered(text[view.key], Vec2(screen.x, screen.y + 28), 16, view.color)
                        end
                    end
                end
                -- подсказка, если клавиша комбо не назначена
                local key = ui.key:Get()
                if key == Enum.ButtonCode.BUTTON_CODE_INVALID or key == Enum.ButtonCode.KEY_NONE then
                    draw_text_centered(text.set_key, Vec2(screen.x, screen.y + 48), 13, COLOR_TEXT)
                end
            end
        end

        -- таймер Primal Split над первым брюлингом
        local first = state.brewlings[1]
        if ui.ov_timer:Get() and state.split_active and first and npc_valid(first.npc) then
            local left = state.split_end - GameRules.GetGameTime()
            if left > 0 then
                local pos = Entity.GetAbsOrigin(first.npc)
                pos.z = pos.z + NPC.GetHealthBarOffset(first.npc, true)
                local screen, visible = Render.WorldToScreen(pos)
                if not visible then
                    screen = Vec2(Render.ScreenSize().x / 2, 140)
                end
                draw_text_centered(string.format(text.split, left), Vec2(screen.x, screen.y - 46), 18, COLOR_TEXT)
            end
        end

        -- маркер цели
        local target = state.target
        if ui.ov_target:Get() and target and is_valid_target(target) then
            local screen, visible = Render.WorldToScreen(Entity.GetAbsOrigin(target))
            if visible then
                Render.Circle(screen, 22, COLOR_TARGET, 2.0, 0.0, 1.0, false, 32)
                local name = Engine.GetDisplayNameByUnitName(NPC.GetUnitName(target)) or text.target
                draw_text_centered(name, Vec2(screen.x, screen.y + 26), 14, COLOR_TARGET)
            end
        end

        -- версия 1.7: метки переключателей на панели способностей (поверх остального)
        if ui.pn_mode:Get() ~= 0 then
            local player = Players.GetLocal()
            if player then guarded("ability_panel", draw_panel, hero, player, text) end
        end
        -- версия 1.19: метки на предметах инвентаря героя (во время Primal Split героя на поле нет)
        if ui.pn_items:Get() and not state.split_active and panel.draw_items then
            local player = Players.GetLocal()
            if player then guarded("item_panel", panel.draw_items, hero, player, text) end
        end
    end

    ---Клик левой кнопкой по метке переключателя: переключаем и игре событие не отдаём (иначе под меткой сработал бы
    ---обычный клик по миру). Любое другое событие пропускаем дальше. Метки существуют только пока их рисует OnDraw.
    function script.OnKeyEvent(data)
        if type(data) ~= "table" or data.key ~= Enum.ButtonCode.KEY_MOUSE1
            or data.event ~= Enum.EKeyEvent.EKeyEvent_KEY_DOWN then
            return true
        end
        if #panel.marks == 0 or not ui.enabled:Get() or not ui.pn_click:Get() then return true end
        -- guarded после ошибки модуля возвращает false: сравниваем с true, чтобы сломанный модуль не глотал клики
        if guarded("ability_panel", panel_click, "event") == true then return false end
        return true
    end


    local function reset_match()
        reset_state()
        ring.cell_x, ring.cell_y, ring.radius = math.huge, math.huge, -1
        panel.list, panel.cells, panel.marks, panel.logged = nil, {}, {}, {}
        panel.lookup_frame, panel.layout_frame, panel.click_frame = -1000, -1000, -1000
        panel.inv, panel.inv_lookup, panel.item_frame, panel.item_cells, panel.src_cache = nil, -1000, -1000, {}, {}
    end

    ctx.reset_match = reset_match
end
