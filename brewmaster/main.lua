-- require кэширует функции модулей. Меню, состояние матча и колбэки создаются при каждом запуске.
return function(import, updates)
    ---@type UmbrellaScript
    local script = {}
    local ctx = { script = script, version = "1.22" }
    local release = import("updates/release")(ctx.version, import("updates/sha256"), import("updates/archive"))
    -- Установленная сборка получает уже созданный переключатель и не выбирает версию повторно.
    if not updates then
        local group = Menu.Create("General", "Main", "Brewmaster", "Main Settings", "Updates")
        local switch = group.Find and group:Find("Use int3re releases")
        updates = { group = group, enabled = switch or group:Switch("Use int3re releases", true) }
        if updates.enabled:Get() then
            local installed = release.start(updates)
            if installed then return installed end
        end
    end
    ctx.release, ctx.updates = release, updates
    for _, name in ipairs(import("core/catalog")) do
        import(name)(ctx)
    end
    pcall(Log.Write, "[BREW] Brewmaster " .. ctx.version .. " loaded")
    return script
end
