-- Glance UI module: Distance Glance (X4: Foundations 9.00)
-- Settings: ui/settings.lua, section "distance_glance".
--
-- On the map, while one or more of your ships are selected, the text next to
-- the mouse cursor shows how far the point under the cursor is from them:
-- "4.7 km" (one ship) or "8.1 km - 15 km" (several ships, nearest - farthest).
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

-- Selected player-owned ships (as 64-bit ids).
local function selectedShips(menu)
	local ships = {}
	for id in pairs(menu.selectedcomponents or {}) do
		local ship64 = ConvertStringTo64Bit(tostring(id))
		if IsValidComponent(ship64) and C.IsComponentClass(ship64, "ship") then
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

local function distanceText(menu)
	local ships = selectedShips(menu)
	if #ships == 0 then
		return nil
	end
	local sector, target = cursorTarget(menu, ships)
	if not sector then
		return nil
	end
	local nearest, farthest
	for _, ship64 in ipairs(ships) do
		if sectorOf(ship64) == sector then
			local d = distance(C.GetObjectPositionInSector(ship64), target)
			if (not nearest) or (d < nearest) then
				nearest = d
			end
			if (not farthest) or (d > farthest) then
				farthest = d
			end
		end
	end
	if not nearest then
		return nil		-- no selected ship in that sector
	end
	if (farthest - nearest) < 50 then
		return formatDistance(nearest)
	end
	return formatDistance(nearest) .. " - " .. formatDistance(farthest)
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
