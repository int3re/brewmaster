-- require кэширует функции модулей. Меню, состояние матча и колбэки создаются при каждом запуске.
return function(import, updates)
    ---@type UmbrellaScript
    local script = {}
    local ctx = { script = script, version = "1.28" }
    local release = import("updates/release")(ctx.version, import("updates/sha256"), import("updates/archive"))
    local delegated = updates ~= nil
    local profile = import("menu/profile")(import, updates)
    if not delegated and profile.updates.enabled:Get() then
        local installed = release.start(profile.updates)
        if installed then return installed end
    end
    ctx.release, ctx.updates, ctx.profile = release, profile.updates, profile
    for _, name in ipairs(import("core/catalog")) do
        import(name)(ctx)
    end
    profile.finish()
    pcall(Log.Write, "[BREW] Brewmaster " .. ctx.version .. " loaded")
    return script
end
