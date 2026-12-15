return function(ctx)

    ---Текущий язык интерфейса скрипта.
    ---@type {lang: "en"|"ru"}
    local locale = { lang = "en" }

    -- Строки оверлея
    local TEXT = {
        en = { earth = "Earth", storm = "Storm", fire = "Fire", split = "Primal Split: %.1f",
            set_key = "Brewmaster: set Combo key in menu", target = "target", escape = "ESCAPE MODE",
            on = "ON", off = "OFF", click = "click to toggle",
            src_own = "Script: %s, %.1f s ago", src_signed = "Another script '%s': %s, %.1f s ago",
            src_manual = "Not the script (by hand or the cheat): %s, %.1f s ago",
            move = "move", attack = "attack", cast = "ability", stop = "stop", order = "order",
            combo_order = "Combo order: ", stance_on = "Auto stance: ON", stance_off = "Auto stance: OFF" },
        ru = { earth = "Земля", storm = "Буря", fire = "Огонь", split = "Primal Split: %.1f",
            set_key = "Brewmaster: назначьте клавишу комбо в меню", target = "цель", escape = "РЕЖИМ ПОБЕГА",
            on = "ВКЛ", off = "ВЫКЛ", click = "клик — переключить",
            src_own = "Скрипт: %s, %.1f с назад", src_signed = "Другой скрипт «%s»: %s, %.1f с назад",
            src_manual = "Не скрипт (вручную или чит): %s, %.1f с назад",
            move = "движение", attack = "атака", cast = "способность", stop = "стоп", order = "приказ",
            combo_order = "Порядок комбо: ", stance_on = "Авто-стойка: ВКЛ", stance_off = "Авто-стойка: ВЫКЛ" },
    }

    -- Варианты выпадающих списков (значение виджета — индекс с 0, от языка не зависит)
    local OPTS = {
        stance = { en = { "Don't change", "Earth", "Storm", "Fire" }, ru = { "Не менять", "Земля", "Буря", "Огонь" } },
        target = { en = { "Nearest to cursor", "Nearest to hero" }, ru = { "Ближайший к курсору", "Ближайший к герою" } },
        cyclone = { en = { "Off", "Another enemy", "Main target" }, ru = { "Выкл", "Другой враг", "Основная цель" } },
        pull = { en = { "Off", "To allied tower", "To allied hero", "Away from other enemies", "To cursor", "Smart" },
            ru = { "Выкл", "Под свою башню", "К союзному герою", "Прочь от остальных врагов", "К курсору", "Умно" } },
        pull_format = { en = { "Vector, then cast", "Vector with the target, then cast", "Cast, then vector", "Cast with the vector point" },
            ru = { "Вектор, затем каст", "Вектор с целью, затем каст", "Каст, затем вектор", "Каст с точкой вектора" } },
        duel = { en = { "As 'I attack'", "As 'I am attacked'", "By enemy items" },
            ru = { "Как «я атакую»", "Как «меня атакуют»", "По предметам врага" } },
        linkens = { en = { "Cast anyway", "Don't cast into it", "Break it first" },
            ru = { "Кидать всё равно", "Не кидать в него", "Сначала сбить" } },
        focus = { en = { "Combo target", "Weakest enemy" }, ru = { "Цель комбо", "Самый слабый враг" } },
        tower = { en = { "Off", "Shift aggro to Earth / creeps", "Shift aggro, else leave range", "Leave range" },
            ru = { "Выкл", "Переагр на Earth / крипов", "Переагр, иначе выйти из радиуса", "Выйти из радиуса" } },
        dispel_ally = { en = { "Off", "Silence, root, disarm", "Any dispellable debuff" },
            ru = { "Выкл", "Безмолвие, корни, обезоруживание", "Любой снимаемый дебафф" } },
        panel = { en = { "Off", "Above abilities (HUD)", "Separate strip" }, ru = { "Выкл", "Над способностями (HUD)", "Отдельная полоса" } },
        cyclone_focus = { en = { "Never", "Only to cancel TP", "TP, channels and long casts" },
            ru = { "Никогда", "Только сбить TP", "TP, каналы и долгие замахи" } },
        tp_split = { en = { "Off", "Combo target, key held", "Any enemy hero, key held", "Any enemy hero, without key" },
            ru = { "Выкл", "Цель комбо, клавиша зажата", "Любой вражеский герой, клавиша зажата", "Любой вражеский герой, без клавиши" } },
        sp_linkens = { en = { "Cast anyway", "Don't cast into it", "Cyclone breaks it, the boulder follows" },
            ru = { "Кидать всё равно", "Не кидать в него", "Cyclone сбивает, следом камень" } },
        wind_walk = { en = { "Off", "To reach a far target", "Strike from invisibility" },
            ru = { "Выкл", "Догнать далёкую цель", "Удар из невидимости" } },
        hr_style = { en = { "To enemy", "To cursor" }, ru = { "К врагу", "К курсору" } },
        hr_cant = { en = { "Follow the target", "Move to cursor", "Stand still" }, ru = { "Идти за целью", "Идти к курсору", "Стоять" } },
        pull_first = { en = { "Combo target", "Ally save" }, ru = { "Цель комбо", "Спасение союзника" } },
    }

    ---@class LocEntry
    ---@field widget any                              виджет или группа (у всех есть ForceLocalization)
    ---@field en string
    ---@field ru string
    ---@field tip_en? string
    ---@field tip_ru? string
    ---@field items? {en: string[], ru: string[]}     варианты комбобокса на обоих языках
    ---@field tips? {en: table<string, string>, ru: table<string, string>}  подсказки элементов списка с картинками

    ---@type LocEntry[]
    local loc = {}

    ---Регистрирует виджет для перевода и возвращает его же.
    ---@generic T
    ---@param widget T
    ---@param en string
    ---@param ru string
    ---@param tip_en? string
    ---@param tip_ru? string
    ---@param items? {en: string[], ru: string[]}
    ---@param tips? {en: table<string, string>, ru: table<string, string>}
    ---@return T
    local function L(widget, en, ru, tip_en, tip_ru, items, tips)
        loc[#loc + 1] = { widget = widget, en = en, ru = ru, tip_en = tip_en, tip_ru = tip_ru, items = items, tips = tips }
        return widget
    end

    local labels_forced = false   -- ForceLocalization уже вызывался (значит, при возврате к английскому текст надо вернуть)

    ---Применяет текущий язык ко всем зарегистрированным виджетам.
    ---@param update_items boolean  обновить и варианты комбобоксов (нужно только при смене языка на лету)
    local function apply_language(update_items)
        local ru = locale.lang == "ru"
        for _, e in ipairs(loc) do
            local w = e.widget
            -- pcall: ForceLocalization в доке помечен как «сложный»; сбой перевода не должен ронять скрипт
            if ru or labels_forced then
                pcall(w.ForceLocalization, w, ru and e.ru or e.en)
            end
            if e.tip_en then
                pcall(w.ToolTip, w, ru and (e.tip_ru or e.tip_en) or e.tip_en)
            end
            if e.tips then
                pcall(w.UpdateToolTips, w, e.tips[locale.lang])     -- у запасного MultiCombo такого метода нет — pcall это переживёт
            end
            if update_items and e.items then
                local ok, current = pcall(w.Get, w)
                if ok then
                    pcall(w.Update, w, e.items[locale.lang], current)   -- значение — индекс, сохраняем его
                    pcall(w.Set, w, current)
                end
            end
        end
        if ru then labels_forced = true end
    end

    ctx.locale = locale
    ctx.TEXT = TEXT
    ctx.OPTS = OPTS
    ctx.L = L
    ctx.apply_language = apply_language
end
