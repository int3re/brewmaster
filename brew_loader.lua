-- Umbrella loader. Install this file together with the whole brewmaster directory.
local function import(name)
	local path = name:gsub("/", ".")
	return require("brewmaster." .. path)
end

local function launch()
	return import("main")(import)
end

-- Some clients supply empty search templates. Drop only these entries, and
-- restore the caller's exact path even if a module failed to initialize.
local previous
pcall(function()
	local path = package.path
	local clean = path:gsub("^;+", ""):gsub(";+$", ""):gsub(";;+", ";")
	if clean ~= path and clean ~= "" then
		package.path = clean
		previous = path
	end
end)
if not previous then return launch() end
local ok, suite = pcall(launch)
package.path = previous
if not ok then error(suite, 0) end
return suite
