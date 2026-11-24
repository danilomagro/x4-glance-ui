-- Glance UI module: Full Expand (X4: Foundations 9.00)
-- Settings: ui/settings.lua, section "full_expand".
--
-- Map > Property Owned: opening a station or a fleet with "+" opens
-- everything below it at once (sub-fleets at every level), instead of one
-- level per click. Closing it with "-" closes the levels below as well, so
-- the next opening starts clean. The list still starts closed, as in the
-- base game.
--
-- How it works: MapMenu's menu.buttonExtendProperty (the "+"/"-" handler) is
-- wrapped. The game already keeps the subordinates of every listed object in
-- menu.infoTableData[instance].subordinates, keyed like the "+" buttons
-- (tostring(component), or "fleetunit:<id>" for fleet units); the wrapper
-- walks that tree and marks every node with subordinates as open in
-- menu.extendedproperty, then lets the game redraw the list once.

local U = GlanceUI
local MODULE = "FullExpand"
if type(U) ~= "table" or type(U.moduleSettings) ~= "function" then
	DebugError("GlanceUI/" .. MODULE .. ": core.lua not loaded, module inactive")
	return
end

local S = U.moduleSettings("full_expand", {
	enabled = true,
})

local MAX_NODES = 5000		-- safety limit for huge empires

-- Keys of all nodes below `name` that have subordinates of their own.
local function descendants(menu, name)
	local result = {}
	local seen = { [name] = true }
	local stack = { name }
	local count = 0
	while #stack > 0 and count < MAX_NODES do
		local key = table.remove(stack)
		for _, instance in ipairs({ "left", "right" }) do
			local data = type(menu.infoTableData) == "table" and menu.infoTableData[instance]
			local subs = type(data) == "table" and type(data.subordinates) == "table" and data.subordinates[key]
			if type(subs) == "table" then
				for _, entry in ipairs(subs) do
					local child
					if entry.component then
						child = tostring(entry.component)
					elseif entry.fleetunit then
						child = "fleetunit:" .. tostring(entry.fleetunit)
					end
					if child and not seen[child] then
						seen[child] = true
						count = count + 1
						local childsubs = data.subordinates[child]
						if type(childsubs) == "table" and #childsubs > 0 then
							table.insert(result, child)
							table.insert(stack, child)
						end
					end
				end
			end
		end
	end
	return result
end

local function patchMapMenu(menu)
	local original = menu.buttonExtendProperty
	menu.buttonExtendProperty = function (name, ...)
		if S.enabled and type(menu.extendedproperty) == "table" and type(name) == "string" then
			local ok, err = pcall(function ()
				local opening = not menu.isPropertyExtended(name)
				for _, child in ipairs(descendants(menu, name)) do
					menu.extendedproperty[child] = opening or nil
				end
			end)
			if not ok then
				U.log(MODULE, "expand failed: %s", tostring(err))
			end
		end
		return original(name, ...)
	end
end

local function init()
	local menu = U.findMenu("MapMenu")
	if not menu then
		U.log(MODULE, "MapMenu not found, module inactive")
		return
	end
	if type(menu.buttonExtendProperty) ~= "function" or type(menu.isPropertyExtended) ~= "function" then
		U.log(MODULE, "menu.buttonExtendProperty missing (game version changed?), module inactive")
		return
	end
	patchMapMenu(menu)
	U.debugLog(MODULE, "loaded")
end

init()
