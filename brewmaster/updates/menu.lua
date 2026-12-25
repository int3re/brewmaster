return function(ctx)
    local ui, client, L = ctx.updates, ctx.updater, ctx.L
    local group = L(ui.group, "Preferences", "Настройки загрузки")
    local status = L(ui.status, "Installed version", "Установленная версия")
    local function find(parent, name)
        return parent.Find and parent:Find(name)
    end
    L(ui.enabled, "Use GitHub releases", "Загружать с GitHub",
        "Load the installed GitHub release. Turn this off and reload Lua to run the copy in scripts.",
        "Загружать установленный релиз с GitHub. Чтобы вернуться к копии в scripts, отключи и перезагрузи Lua.")
    local auto = "Auto-update"
    ui.auto = L(ui.auto or find(group, auto) or group:Switch(auto, true), auto, "Автообновление",
        "Check int3re/brewmaster on startup and hourly. Installation reloads all Lua scripts outside a match.",
        "Проверять int3re/brewmaster при запуске и раз в час. После установки вне матча перезагружаются все Lua-скрипты.")
    local ok, label = pcall(function()
        return find(status, "Update status") or status:Label("Update status", "\u{f021}")
    end)
    local button = find(status, "Check for updates") or status:Button("Check for updates", function() end)
    local messages = {
        idle      = {en = "Ready to check",           ru = "Ожидаю проверки"},
        manual    = {en = "Manual updates",           ru = "Обновление вручную"},
        disabled  = {en = "Releases off",             ru = "Релизы отключены"},
        checking  = {en = "Checking GitHub…",         ru = "Проверяю GitHub…"},
        latest    = {en = "Up to date",              ru = "Обновлений нет"},
        available = {en = "Available %s",             ru = "Доступна %s"},
        loading   = {en = "Downloading %s…",          ru = "Скачиваю %s…"},
        waiting   = {en = "Waiting for match end",    ru = "Продолжу после матча"},
        saved     = {en = "Saved %s",                 ru = "Скачана %s"},
        restart   = {en = "Reload Lua",               ru = "Перезагрузи Lua"},
        network   = {en = "GitHub unavailable",       ru = "GitHub недоступен"},
        invalid   = {en = "Invalid release",          ru = "Ошибка проверки файла"},
        write     = {en = "Cannot save update",       ru = "Ошибка записи файла"},
        config    = {en = "Config unavailable",       ru = "Config недоступен"},
        rollback  = {en = "Rolled back",              ru = "Откат после ошибки"},
    }
    local last_text, last_button, last_disabled, last_enabled
    function client.render()
        local lang = ctx.locale.lang
        local state = client.state
        local enabled = ui.enabled:Get()
        if not enabled then state = "disabled"
        elseif state == "idle" and not ui.auto:Get() then state = "manual" end
        local info = client.info
        local text = ctx.version .. " · " .. messages[state][lang]:format(info and info.version or "")
        local disabled = client.busy() or state == "disabled"
        local action = lang == "ru" and "Проверить" or "Check for updates"
        if info and not disabled then action = (lang == "ru" and "Установить " or "Install ") .. info.version end
        if last_text ~= text then
            if ok and label then pcall(label.ForceLocalization, label, text) end
            pcall(button.ToolTip, button, text)
            last_text = text
        end
        if last_button ~= action then
            pcall(button.ForceLocalization, button, action)
            last_button = action
        end
        if last_disabled ~= disabled then
            pcall(button.Disabled, button, disabled)
            last_disabled = disabled
        end
        if last_enabled ~= enabled then
            pcall(ui.auto.Disabled, ui.auto, not enabled)
            last_enabled = enabled
        end
    end
    ui.auto:SetCallback(client.changed, false)
    ui.enabled:SetCallback(function()
        if ui.previous and ui.previous:Get() ~= ui.enabled:Get() then ui.previous:Set(ui.enabled:Get()) end
        client.changed()
    end, false)
    button:SetCallback(client.click, false)
    client.render()
end
