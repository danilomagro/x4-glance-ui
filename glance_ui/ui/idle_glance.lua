-- Glance UI module: Idle Glance (X4: Foundations 9.00)
-- Settings: ui/settings.lua, section "idle_glance".
--
-- Marks ships that are not earning in the map's Property Owned list, with a
-- symbol in front of the name and the reason in the mouse-over:
--   red flee icon         only on closed fleets and stations: one of their
--                         ships is fleeing (the ship row itself already shows
--                         the game's flee order icon)
--   orange warning icon   an order failed (the game keeps the failure until
--                         you clear it in the Behaviour panel)
--   grey hourglass        no orders and holding position
-- Your own ship (the one shown in white), laser towers, drones and ships in
-- internal storage are never marked.
-- Collapsed fleets and stations show the symbol when a subordinate is marked.
-- Read once when the table is built; no per-frame work.

local ffi = require("ffi")
local C = ffi.C

local U = GlanceUI
local MODULE = "IdleGlance"
if type(U) ~= "table" or type(U.moduleSettings) ~= "function" then
	DebugError("GlanceUI/" .. MODULE .. ": core.lua not loaded, module inactive")
	return
end

local S = U.moduleSettings("idle_glance", {
	enabled = true,
	failed_orders = true,
	idle_ships = true,
	fleeing = true,
	ignore_hold_position = false,
	group_summary = true,
	failed_color = "text_warning",
	idle_color = "text_inactive",
	flee_color = "text_negative",
})

---------------------------------------------------------------------------
-- Ship status
---------------------------------------------------------------------------

local function orderName(orderdefid)
	local def = ffi.new("OrderDefinition")
	if orderdefid and C.GetOrderDefinition(def, orderdefid) then
		return ffi.string(def.name)
	end
	return tostring(orderdefid)
end

local function waitIcon()
	local def = ffi.new("OrderDefinition")
	if C.GetOrderDefinition(def, "Wait") then
		local icon = ffi.string(def.icon)
		if icon ~= "" then
			return icon
		end
	end
	return "order_wait"
end

-- "AutoTrade failed: No matching trade offers found in range (12 min ago)"
local function failureText(ship64)
	local n = tonumber(C.GetNumOrderFailures(ship64, true)) or 0
	if n == 0 then
		return "Order failed"
	end
	local buf = ffi.new("OrderFailure[?]", n)
	n = tonumber(C.GetOrderFailures(buf, n, ship64, true)) or 0
	local latest
	for i = 0, n - 1 do
		if (not latest) or (buf[i].timestamp > latest.timestamp) then
			latest = buf[i]
		end
	end
	if not latest then
		return "Order failed"
	end
	local text = orderName(ffi.string(latest.orderdef)) .. " failed: " .. ffi.string(latest.message)
	local ok, ago = pcall(Helper.getPassedTime, latest.timestamp)
	if ok and ago and ago ~= "" then
		text = text .. " (" .. ago .. ")"
	end
	return text
end

-- The player's own ship(s): the one you are aboard and the "current" ship the
-- game shows in white in the lists (they differ e.g. while you are on foot in
-- a station). Returned as a set keyed by tostring of the 64-bit id.
local function playerShips()
	local set = {}
	for _, getter in ipairs({ "GetPlayerOccupiedShipID", "GetPlayerObjectID" }) do
		local ok, id = pcall(function () return C[getter]() end)
		if ok and id then
			local id64 = ConvertStringTo64Bit(tostring(id))
			if id64 and (id64 ~= 0) then
				set[tostring(id64)] = true
			end
		end
	end
	return set
end

-- { kind = "flee" | "failed" | "idle", text = tooltip line } or nil.
local function shipStatus(ship64, playerships)
	if playerships[tostring(ship64)] or C.IsComponentClass(ship64, "ship_xs") then
		return nil
	end
	-- parked in internal storage on purpose
	if U.ignoreStored and U.ignoreStored(ship64) then
		return nil
	end
	if S.fleeing then
		-- the escape is a temporary order put in front of the queue
		for _, id in ipairs(U.orderIds(ship64)) do
			if id == "Flee" then
				return { kind = "flee", text = "Fleeing" }
			end
		end
	end
	if S.failed_orders and C.HasControllableAnyOrderFailures(ship64) then
		return { kind = "failed", text = failureText(ship64) }
	end
	if S.idle_ships and ((tonumber(C.GetNumOrders(ship64)) or 0) == 0) then
		local default = U.defaultOrderId(ship64)
		if (default == nil) or (default == "") then
			return { kind = "idle", text = "Idle: no orders" }
		elseif (default == "Wait") and (not S.ignore_hold_position) then
			return { kind = "idle", text = "Idle: no orders, holding position" }
		end
	end
	return nil
end

local function colorFor(kind)
	if kind == "flee" then
		return S.flee_color
	elseif kind == "failed" then
		return S.failed_color
	end
	return S.idle_color
end

local function symbolFor(kind)
	if kind == "flee" then
		return U.colorPrefix(S.flee_color) .. "\27[order_flee]\27X "
	elseif kind == "failed" then
		return U.colorPrefix(S.failed_color) .. "\27[workshop_error]\27X "
	end
	return U.colorPrefix(S.idle_color) .. "\27[" .. waitIcon() .. "]\27X "
end

---------------------------------------------------------------------------
-- Property Owned decoration
---------------------------------------------------------------------------

local function decoratePropertyOwned(menu, instance, tables)
	local playerships = playerShips()
	local infodata = menu.infoTableData and menu.infoTableData[instance]
	local subordinates = infodata and infodata.subordinates or {}
	local cache = {}
	local function status(ship64)
		local key = tostring(ship64)
		if cache[key] == nil then
			cache[key] = shipStatus(ship64, playerships) or false
		end
		return cache[key] or nil
	end

	for _, ftable in ipairs(tables) do
		for _, row in ipairs(ftable.rows or {}) do
			local rowdata = row.rowdata
			if (type(rowdata) == "table") and (rowdata[1] == "property") and rowdata[2] then
				local key = tostring(rowdata[2])
				local object64 = ConvertStringTo64Bit(key)
				local own = C.IsComponentClass(object64, "ship") and status(object64) or nil
				-- a fleeing ship already shows the game's flee icon among its
				-- orders: the mark is only for closed fleets and stations
				if own and own.kind == "flee" then
					own = nil
				end

				-- collapsed fleet or station: summary of its subordinates
				local flee, failed, idle = 0, 0, 0
				if S.group_summary and row[1] and (row[1].type == "button") and (not menu.isPropertyExtended(key)) then
					for _, sub64 in ipairs(U.collectSubordinates(subordinates, key)) do
						local s = status(sub64)
						if s then
							if s.kind == "flee" then
								flee = flee + 1
							elseif s.kind == "failed" then
								failed = failed + 1
							else
								idle = idle + 1
							end
						end
					end
				end

				-- most urgent first: fleeing, failed, idle
				local kind = own and own.kind or nil
				if (flee > 0) and (kind ~= "flee") then
					kind = "flee"
				elseif (failed > 0) and (kind ~= "flee") and (kind ~= "failed") then
					kind = "failed"
				elseif (idle > 0) and (not kind) then
					kind = "idle"
				end
				if kind then
					U.prefixNameCell(row[2], symbolFor(kind))
					if own then
						U.appendRowMouseOver(row, ftable.numcolumns, U.colorPrefix(colorFor(own.kind)) .. own.text .. "\27X")
					end
					if (flee + failed + idle) > 0 then
						local parts = {}
						if flee > 0 then
							table.insert(parts, flee .. " fleeing")
						end
						if failed > 0 then
							table.insert(parts, failed .. " failed")
						end
						if idle > 0 then
							table.insert(parts, idle .. " idle")
						end
						U.appendRowMouseOver(row, ftable.numcolumns, "Subordinates: " .. table.concat(parts, ", "))
					end
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Hook
---------------------------------------------------------------------------

local function isPropertyTable(_, properties)
	return (type(properties) == "table") and properties.multiSelect
end

decoratePropertyOwned = U.prof("idle.build", decoratePropertyOwned)

local function patchMapMenu(menu)
	if menu.__glanceuiIdleGlancePatched then
		return
	end
	menu.__glanceuiIdleGlancePatched = true

	local origCreatePropertyOwned = menu.createPropertyOwned
	menu.createPropertyOwned = function (frame, instance, ...)
		if (not S.enabled) or (type(frame) ~= "table") then
			return origCreatePropertyOwned(frame, instance, ...)
		end
		local tables, results = U.withCapturedTables(frame, isPropertyTable, origCreatePropertyOwned, instance, ...)
		local ok, err = pcall(decoratePropertyOwned, menu, instance, tables)
		if not ok then
			U.log(MODULE, "property decoration failed: %s", tostring(err))
		end
		return U.unpackResults(results)
	end
end

local function init()
	local menu = U.findMenu("MapMenu")
	if not menu then
		U.log(MODULE, "MapMenu not found, module inactive")
		return
	end
	if type(menu.createPropertyOwned) ~= "function" then
		U.log(MODULE, "menu.createPropertyOwned missing (game version changed?), module inactive")
		return
	end
	patchMapMenu(menu)
	U.debugLog(MODULE, "loaded")
end

init()
