-- Glance UI module: Distance Glance (X4: Foundations 9.00)
-- Settings: ui/settings.lua, section "distance_glance".
--
-- On the map, while one or more of your ships or stations are selected, the
-- text next to the mouse cursor shows how far the point under the cursor is
-- from them: "4.7 km" (one object) or "8.1 km - 15 km" (several, nearest -
-- farthest). Stations include outposts and stations still under construction;
-- their distance is measured from the station's centre.
-- Holding Shift adds the bearing from the nearest selected object, 0 = sector
-- north (the map's "up" with an unrotated view), clockwise: "4.7 km · 045°".
-- Objects in another sector than the cursor give the number of known gates
-- to cross instead: "2 jumps", "1 - 3 jumps", "No known route" (counted by the
-- Mission Director script md/glance_ui_gatedistance.xml, cached per sector
-- pair for a while).
-- The point is the object under the cursor, or the spot in empty space the
-- game would use for a "fly here" order. Same sector only.
--
-- How it works: MapMenu's menu.onUpdate is wrapped. After the original runs,
-- the distance is computed a few times per second and shown with
-- SetMouseOverOverride(menu.map, text), the same mechanism the game uses for
-- the plot price while placing a station. Nothing is shown (and the game's own
-- texts are left alone) while the map is in a special mode (station
-- placement, order parameters, diplomacy targets...) or a context menu is open.

local ffi = require("ffi")
local C = ffi.C

local U = GlanceUI
local MODULE = "DistanceGlance"
if type(U) ~= "table" or type(U.moduleSettings) ~= "function" then
	DebugError("GlanceUI/" .. MODULE .. ": core.lua not loaded, module inactive")
	return
end

local S = U.moduleSettings("distance_glance", {
	enabled = true,
})

local REFRESH = 0.25		-- seconds between two computations (4 per second)

local state = {
	shown = false,		-- whether we set the mouse-over override
	text = nil,
	next = 0,
}

---------------------------------------------------------------------------
-- Geometry
---------------------------------------------------------------------------

local function sectorOf(component64)
	local sector = C.GetContextByClass(component64, "sector", true)
	return ConvertStringTo64Bit(tostring(sector))
end

local function distance(a, b)
	local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- "850 m", "4.7 km", "149 km" (km unit and decimal point from the game's own texts)
local function formatDistance(meters)
	if meters < 1000 then
		return string.format("%d m", math.floor(meters + 0.5))
	end
	if meters >= 9950 then
		return string.format("%d", math.floor(meters / 1000 + 0.5)) .. " " .. ReadText(1001, 108)
	end
	local km = string.format("%.1f", meters / 1000)
	local point = ReadText(1001, 105)
	if point and point ~= "" and point ~= "." then
		km = string.gsub(km, "%.", point)
	end
	return km .. " " .. ReadText(1001, 108)
end

-- Selected player-owned objects (as 64-bit ids): ships, stations, and also
-- construction sites, which are not of class "station" until a module exists.
local function selectedShips(menu)
	local ships = {}
	for id in pairs(menu.selectedcomponents or {}) do
		local ship64 = ConvertStringTo64Bit(tostring(id))
		if IsValidComponent(ship64) and C.IsComponentClass(ship64, "object") then
			local isplayerowned = GetComponentData(ship64, "isplayerowned")
			if isplayerowned then
				table.insert(ships, ship64)
			end
		end
	end
	return ships
end

-- Target under the cursor: sector (64-bit) and position in that sector, or nil.
local function cursorTarget(menu, ships)
	local picked = C.GetPickedMapComponent(menu.holomap)
	if picked ~= 0 then
		local picked64 = ConvertStringTo64Bit(tostring(picked))
		for _, ship64 in ipairs(ships) do
			if ship64 == picked64 then
				return nil		-- hovering one of the selected ships
			end
		end
		if C.IsComponentClass(picked64, "object") then
			return sectorOf(picked64), C.GetObjectPositionInSector(picked64)
		end
	end
	local posrot = ffi.new("UIPosRot")
	local eclipticoffset = ffi.new("UIPosRot")
	local component = C.GetMapPositionOnEcliptic2(menu.holomap, posrot, false, 0, eclipticoffset)
	if component ~= 0 then
		local component64 = ConvertStringTo64Bit(tostring(component))
		if C.IsComponentClass(component64, "sector") then
			return component64, posrot
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- Gate distance (other sectors), asked to the MD script and cached
---------------------------------------------------------------------------

local GATE_TTL = 30		-- seconds a cached gate distance stays valid
local GATE_TIMEOUT = 2	-- seconds before an unanswered request is dropped

local gates = {
	cache = {},			-- "srcSector:dstSector" -> { jumps = n or -1, t = time }
	pending = nil,		-- keys of the outstanding request, in order
	pendingAt = 0,
}

local function gateKey(src, dst)
	return tostring(src) .. ":" .. tostring(dst)
end

-- one request at a time: the keys missing from the cache for this cursor sector
local function requestGates(missing, dst)
	local now = GetCurRealTime()
	if gates.pending and (now - gates.pendingAt) < GATE_TIMEOUT then
		return
	end
	-- components go to the MD script as Lua ids
	local args = { dst = ConvertStringToLuaID(tostring(dst)), n = #missing }
	local keys = {}
	for i, m in ipairs(missing) do
		args["src" .. i] = ConvertStringToLuaID(tostring(m.object))
		keys[i] = m.key
	end
	gates.pending, gates.pendingAt = keys, now
	AddUITriggeredEvent("GlanceUI", "gatedistance", args)
end

RegisterEvent("GlanceUI.GateDistance", function ()
	local ok, err = pcall(function ()
		local keys = gates.pending
		gates.pending = nil
		if not keys then
			return
		end
		local player = ConvertStringTo64Bit(tostring(C.GetPlayerID()))
		local values = GetNPCBlackboard(player, "$GlanceUI_GateDist")
		if type(values) ~= "table" then
			return
		end
		local now = GetCurRealTime()
		for i, key in ipairs(keys) do
			local v = tonumber(values[i])
			gates.cache[key] = { jumps = (v and v >= 0) and v or -1, t = now }
		end
		U.debugLog(MODULE, "gate distances: %d", #keys)
	end)
	if not ok then
		U.log(MODULE, "gate distance read failed: %s", tostring(err))
	end
end)

-- "2 jumps", "1 - 3 jumps", "No known route"; nil while not known yet
local function jumpsText(others, dst)
	local now = GetCurRealTime()
	local lo, hi, unreachable, missing, seen = nil, nil, false, {}, {}
	for _, o in ipairs(others) do
		local key = gateKey(o.sector, dst)
		if not seen[key] then
			seen[key] = true
			local c = gates.cache[key]
			if c and (now - c.t) < GATE_TTL then
				if c.jumps < 0 then
					unreachable = true
				else
					lo = (lo and math.min(lo, c.jumps)) or c.jumps
					hi = (hi and math.max(hi, c.jumps)) or c.jumps
				end
			else
				table.insert(missing, { key = key, object = o.object })
				if c then	-- expired: keep showing the old value meanwhile
					if c.jumps < 0 then
						unreachable = true
					else
						lo = (lo and math.min(lo, c.jumps)) or c.jumps
						hi = (hi and math.max(hi, c.jumps)) or c.jumps
					end
				end
			end
		end
	end
	if #missing > 0 then
		requestGates(missing, dst)
	end
	if not lo then
		return unreachable and "No known route" or nil
	end
	if hi > lo then
		return string.format("%d - %d jumps", lo, hi)
	end
	return (lo == 1) and "1 jump" or string.format("%d jumps", lo)
end

pcall(ffi.cdef, [[
	bool IsShiftPressed(void);
]])

local function shiftPressed()
	local ok, pressed = pcall(function () return C.IsShiftPressed() end)
	return ok and pressed
end

local function distanceText(menu)
	local ships = selectedShips(menu)
	if #ships == 0 then
		return nil
	end
	local sector, target = cursorTarget(menu, ships)
	if not sector then
		return nil
	end
	local nearest, farthest, nearestPos
	local others = {}
	for _, ship64 in ipairs(ships) do
		local shipSector = sectorOf(ship64)
		if shipSector ~= sector then
			table.insert(others, { sector = shipSector, object = ship64 })
		else
			local pos = C.GetObjectPositionInSector(ship64)
			local d = distance(pos, target)
			if (not nearest) or (d < nearest) then
				nearest, nearestPos = d, pos
			end
			if (not farthest) or (d > farthest) then
				farthest = d
			end
		end
	end
	local here
	if nearest then
		if (farthest - nearest) < 50 then
			here = formatDistance(nearest)
		else
			here = formatDistance(nearest) .. " - " .. formatDistance(farthest)
		end
		-- Shift: bearing from the nearest selected object, sector north (+z) = 0, clockwise
		if shiftPressed() and nearestPos then
			local dx, dz = target.x - nearestPos.x, target.z - nearestPos.z
			if (dx * dx + dz * dz) > 1 then
				local deg = math.deg(math.atan2(dx, dz)) % 360
				here = here .. " \194\183 " .. string.format("%03d", math.floor(deg + 0.5) % 360) .. ReadText(1001, 109)
			end
		end
	end
	local away = (#others > 0) and jumpsText(others, sector) or nil
	if here and away then
		return here .. " \194\183 " .. away
	end
	return here or away
end

---------------------------------------------------------------------------
-- Map hook
---------------------------------------------------------------------------

local function clear(menu)
	if state.shown then
		SetMouseOverOverride(menu.map, nil)
		state.shown, state.text = false, nil
	end
end

local function update(menu)
	if not (menu.map and menu.holomap and menu.holomap ~= 0) then
		state.shown, state.text = false, nil
		return
	end
	-- the game uses the same text in special modes: leave it alone there;
	-- with a context menu open (right click) the cursor is over the menu, not the map;
	-- over a window (Property Owned, Information, side bars...) the game itself
	-- stops map picking (menu.onTableMouseOver sets picking = false)
	if (not S.enabled) or menu.mode or (menu.plotData and menu.plotData.active)
			or Helper.interactMenuActive or menu.contextMenuMode or menu.contextFrame
			or menu.currentMouseOverTable or (menu.picking == false) then
		clear(menu)
		return
	end
	local t = GetCurRealTime()
	if t < state.next then
		return
	end
	state.next = t + REFRESH

	local ok, text = pcall(distanceText, menu)
	if not ok then
		U.debugLog(MODULE, "distance failed: %s", tostring(text))
		text = nil
	end
	if text then
		if text ~= state.text or not state.shown then
			SetMouseOverOverride(menu.map, text)
			state.shown, state.text = true, text
		end
	else
		clear(menu)
	end
end

update = U.prof("distance", update)

local function patchMapMenu(menu)
	local original = menu.onUpdate
	menu.onUpdate = function (...)
		local result = { original(...) }
		local ok, err = pcall(update, menu)
		if not ok then
			U.log(MODULE, "update error: %s", tostring(err))
		end
		return unpack(result, 1, table.maxn(result))
	end
	-- forget our text when the map closes
	local originalCleanup = menu.cleanup
	if type(originalCleanup) == "function" then
		menu.cleanup = function (...)
			state.shown, state.text, state.next = false, nil, 0
			return originalCleanup(...)
		end
	end
end

local function init()
	local menu = U.findMenu("MapMenu")
	if not menu then
		U.log(MODULE, "MapMenu not found, module inactive")
		return
	end
	if type(menu.onUpdate) ~= "function" then
		U.log(MODULE, "menu.onUpdate missing (game version changed?), module inactive")
		return
	end
	patchMapMenu(menu)
	U.debugLog(MODULE, "loaded")
end

init()
