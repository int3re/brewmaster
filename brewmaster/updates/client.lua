return function(ctx)
    local release, ui = ctx.release, ctx.updates
    local latest = "https://raw.githubusercontent.com/int3re/brewmaster/main/latest-zip.txt"
    local download = "https://github.com/int3re/brewmaster/releases/download/v"
    local timeout = 12
    local client = { state = release.failed() ~= "" and "rollback" or "idle" }
    local next_check = os.time() + 6
    local pending, deadline, queued, reload_at, manual
    local last_tick

    local function outside_match()
        local ok, playing = pcall(Engine.IsInGame)
        return ok and playing == false
    end

    local function allowed()
        return ui.enabled:Get() and (manual or ui.auto:Get())
    end

    local function status(state)
        client.state = state
        client.render()
    end

    local function fail(reason)
        next_check = os.time() + 600
        client.info, queued = nil, nil
        status(reason)
    end

    -- Один запрос за раз. Даже если HTTP вызовет старый callback, он уже не владеет pending.
    local function fetch(url, done, asset)
        local function finish(res)
            if pending ~= finish then return end
            if os.time() >= deadline then res = nil end
            pending, deadline = nil, nil
            if not allowed() then return fail("idle") end
            if type(res) ~= "table" then return fail("network") end
            local code = tonumber(res.code)
            if asset and (code == 302 or code == 307) and type(res.header) == "string" then
                -- Некоторые клиенты возвращают заголовки GitHub Releases без перехода по ссылке.
                for line in res.header:gmatch("[^\r\n]+") do
                    local key, target = line:match("^([%a]+):%s*(https://release%-assets%.githubusercontent%.com/[^%s]+)$")
                    if key and key:lower() == "location" then return fetch(target, done, false) end
                end
            end
            if code ~= 200 or type(res.response) ~= "string" then return fail("network") end
            done(res.response)
        end
        pending, deadline = finish, os.time() + timeout + 3
        local ok, sent = pcall(function()
            return HTTP.Request("GET", url, { timeout = timeout }, finish, "brew_int3re_" .. client.state)
        end)
        if not ok or sent == false then finish(nil) end
    end

    local function defer(job)
        queued = job
        status("waiting")
    end

    local function install()
        if not outside_match() then return defer(install) end
        local info = client.info
        status("loading")
        fetch(download .. info.version .. "/brewmaster.zip", function(body)
            -- Если за время скачивания началась игра, скачиваем заново после выхода.
            if not outside_match() then return defer(install) end
            local ok, saved, reason = pcall(release.install, info, body)
            if not ok or not saved then return fail(ok and reason or "write") end
            reload_at = os.time() + 1
            status("saved")
        end, true)
    end

    local function check()
        if not outside_match() then return defer(check) end
        client.info, next_check = nil, os.time() + 3600
        status("checking")
        fetch(latest, function(body)
            local info = release.parse(body)
            if not info then return fail("invalid") end
            if not release.newer(info) then return status("latest") end
            client.info = info
            if release.failed() == info.version then return status("rollback") end
            if manual then return status("available") end
            install()
        end)
    end

    function client.busy()
        return pending ~= nil or queued ~= nil or reload_at ~= nil or client.state == "restart"
    end

    function client.click()
        if client.busy() or not ui.enabled:Get() then return end
        if not release.ready() then return fail("config") end
        manual = true
        if client.info then install() else check() end
    end

    function client.changed()
        if (pending or queued) and not allowed() then
            pending, deadline, queued, client.info = nil, nil, nil, nil
            next_check = os.time() + 6
            status("idle")
        else
            client.render()
        end
    end

    -- OnUpdateEx продолжает вызываться в главном меню. Игровая логика не участвует в обновлениях.
    function ctx.script.OnUpdateEx()
        local now = os.time()
        if now == last_tick then return end
        last_tick = now
        client.render()
        if pending then
            if now >= deadline then pending(nil) end
            return
        end
        if reload_at then
            if now >= reload_at and ui.enabled:Get() and outside_match() then
                reload_at = nil
                status("restart")
                pcall(Engine.ReloadScriptSystem)
            end
            return
        end
        if queued then
            if not allowed() then return client.changed() end
            if outside_match() then
                local job = queued
                queued = nil
                job()
            end
            return
        end
        if now < next_check or client.busy() or not ui.enabled:Get() or not ui.auto:Get() or not outside_match() then return end
        if not release.ready() then return fail("config") end
        manual = false
        check()
    end

    ctx.updater = client
end
