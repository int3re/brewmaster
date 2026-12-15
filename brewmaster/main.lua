-- require кэширует функции модулей. Меню, состояние матча и колбэки создаются при каждом запуске.
return function(import)
    ---@type UmbrellaScript
    local script = {}
    local ctx = { script = script, version = "1.20" }
    for _, name in ipairs(import("core/catalog")) do
        import(name)(ctx)
    end
    pcall(Log.Write, "[BREW] brewmaster.lua " .. ctx.version .. " loaded")
    return script
end
