-- Glance UI module: Power Glance (X4: Foundations 9.00)
-- Settings: ui/settings.lua, section "power_glance".
--
-- A two-number "gear score" for fleets in the map's Property Owned list, on
-- the fleet leader's row: ATK (sustained damage per second the fleet can put
-- on one target, MW) and DEF (hull + shield of all its ships, MJ), e.g.
-- "ATK 9.8k  DEF 677k". The mouse-over has the breakdown.
--
-- Per ship (verified in game against the Info panel, which uses the same call):
--   * ATK: C.GetDefensibleDPS with lasers and turrets, heat on (sustained),
--     missiles off (limited ammo), active weapons only; the best of the six
--     facings (in practice the front: main guns + front turrets). The same
--     call with turrets only gives the turret part.
--   * DEF: hullmax + shieldmax (or current hull + shield in live mode).
-- Per fleet: the leader plus all subordinates at every level
-- (GetSubordinates(leader, nil, true)), drones, laser towers and ships in
-- internal storage left out.
-- The mouse-over also shows the burst output (the Info panel's "Burst Weapon
-- Damage": peak before overheating, missiles included); an option puts it on
-- the row instead of the sustained value.
-- Values are cached per fleet for a few seconds.

local ffi = require("ffi")
local C = ffi.C

local U = GlanceUI
local MODULE = "PowerGlance"
if type(U) ~= "table" or type(U.moduleSettings) ~= "function" then
	DebugError("GlanceUI/" .. MODULE .. ": core.lua not loaded, module inactive")
	return
end

local S = U.moduleSettings("power_glance", {
	enabled = true,
	live = false,			-- DEF from current hull + shield instead of the maximum
	missiles = false,		-- count missile launchers in ATK
	show_pwr = false,		-- also show PWR = sqrt(ATK x DEF)
	row_attack = "sustained",	-- ATK on the row: "sustained" or "burst"
})

pcall(ffi.cdef, [[
	typedef struct { float dps; uint32_t quadranttextid; } DPSData;
	uint32_t GetDefensibleDPS(DPSData* result, UniverseID defensibleid, bool primary, bool secondary, bool lasers, bool missiles, bool turrets, bool includeheat, bool includeinactive);
]])

local CACHE_SECONDS = 5
local LABEL_COLOR = { r = 170, g = 170, b = 170, a = 90 }

local cache = {}	-- key -> { time, data }

-- "950", "9.8k", "677k", "1.2M"
local function short(x)
	x = tonumber(x) or 0
	if x >= 999500 then
		return (string.format("%.1fM", x / 1e6):gsub("%.0M", "M"))
	elseif x >= 9950 then
		return string.format("%.0fk", x / 1e3)
	elseif x >= 1000 then
		return (string.format("%.1fk", x / 1e3):gsub("%.0k", "k"))
	end
	return string.format("%.0f", x)
end

-- Best facing (sustained) and the turret part of that same facing.
local function shipAttack(ship64)
	local all = ffi.new("DPSData[?]", 6)
	local n = C.GetDefensibleDPS(all, ship64, true, true, true, S.missiles and true or false, true, true, false)
	local best, bestidx = 0, nil
	for i = 0, n - 1 do
		if all[i].dps > best then
			best, bestidx = all[i].dps, i
		end
	end
	local turrets = 0
	if bestidx then
		local tur = ffi.new("DPSData[?]", 6)
		local m = C.GetDefensibleDPS(tur, ship64, false, false, false, false, true, true, false)
		for i = 0, m - 1 do
			if tur[i].quadranttextid == all[bestidx].quadranttextid then
				turrets = tur[i].dps
				break
			end
		end
	end
	return best, math.min(turrets, best)
end

-- Burst: the game's "Burst Weapon Damage" of the best facing (no heat,
-- missiles and inactive weapons included), as in the Info panel.
local function shipBurst(ship64)
	local t = ffi.new("DPSData[?]", 6)
	local n = C.GetDefensibleDPS(t, ship64, true, true, true, true, true, false, true)
	local best = 0
	for i = 0, n - 1 do
		if t[i].dps > best then
			best = t[i].dps
		end
	end
	return best
end

local function shipDefence(ship)
	local hull, shield
	if S.live then
		hull, shield = GetComponentData(ship, "hull", "shield")
	else
		hull, shield = GetComponentData(ship, "hullmax", "shieldmax")
	end
	return tonumber(hull) or 0, tonumber(shield) or 0
end

local function fleetPower(leader)
	local key = tostring(leader)
	local now = GetCurRealTime()
	local hit = cache[key]
	if hit and (now - hit.time) < CACHE_SECONDS then
		return hit.data
	end
	local data = { ships = 0, atk = 0, turrets = 0, hull = 0, shield = 0, burst = 0 }
	local seen = {}
	local function add(ship)
		local skey = tostring(ship)
		if seen[skey] then
			return
		end
		seen[skey] = true
		local ship64 = ConvertStringTo64Bit(skey)
		if (not C.IsComponentClass(ship64, "ship")) or C.IsComponentClass(ship64, "ship_xs") then
			return
		end
		if U.ignoreStored and U.ignoreStored(ship64) then
			return		-- parked in internal storage
		end
		local atk, tur = shipAttack(ship64)
		local hull, shield = shipDefence(ship)
		data.burst = data.burst + shipBurst(ship64)
		data.ships = data.ships + 1
		data.atk = data.atk + atk
		data.turrets = data.turrets + tur
		data.hull = data.hull + hull
		data.shield = data.shield + shield
	end
	add(leader)
	for _, sub in ipairs(GetSubordinates(leader, nil, true) or {}) do
		add(sub)
	end
	cache[key] = { time = now, data = data }
	return data
end

local function labelText(data)
	local def = data.hull + data.shield
	local atk = (S.row_attack == "burst") and data.burst or data.atk
	local text = "ATK " .. short(atk) .. "  DEF " .. short(def)
	if S.show_pwr then
		text = text .. "  PWR " .. short(math.sqrt(atk * def))
	end
	return text
end

local function tooltip(data)
	local guns = data.atk - data.turrets
	local lines = {
		string.format("Fleet power: %d ships", data.ships),
		string.format("ATK %s MW sustained (guns %s + turrets %s)%s", short(data.atk), short(guns), short(data.turrets), S.missiles and ", missiles included" or ""),
		string.format("DEF %s MJ (hull %s + shield %s)%s", short(data.hull + data.shield), short(data.hull), short(data.shield), S.live and ", current values" or ""),
	}
	table.insert(lines, 3, string.format("Burst %s MW (peak before overheating, missiles included)", short(data.burst)))
	return table.concat(lines, "\n")
end

-- Fleet leader row: the name cell is an icon whose text is
-- "<fleet name>\n<ship name>" and whose text2 (right-aligned) starts with the
-- location. The label goes on the fleet name line when it fits.
local function decorateLeaderRow(row, ship64)
	local cell = row[2]
	if not (cell and cell.type == "icon" and type(cell.properties.text) == "table") then
		return
	end
	local props = cell.properties.text
	if type(props.text) ~= "string" then
		return
	end
	local fleetline, rest = string.match(props.text, "^([^\n]*)\n(.*)$")
	if not fleetline then
		return
	end
	local data = fleetPower(ship64)
	if data.ships == 0 then
		return
	end
	local label = labelText(data)

	-- room left on the first line, next to the right-aligned location
	local font = props.font or Helper.standardFont
	local size = Helper.scaleFont(font, Helper.standardFontSize)
	local right = ""
	local t2 = cell.properties.text2
	if type(t2) == "table" and type(t2.text) == "string" then
		right = string.match(t2.text, "^([^\n]*)") or ""
	end
	local okw, width = pcall(function () return cell:getColSpanWidth() end)
	local room = okw and (width - Helper.scaleX(Helper.standardTextOffsetx) * 2 - C.GetTextWidth(fleetline, font, size) - C.GetTextWidth(right, font, size) - Helper.scaleX(20)) or 0
	if room >= C.GetTextWidth("  " .. label, font, size) then
		props.text = fleetline .. "  " .. Helper.convertColorToText(LABEL_COLOR) .. label .. "\27X\n" .. rest
	end
	U.appendMouseOver(cell, tooltip(data))
end

local function isTopLeader(ship64)
	local commander = GetCommander(ship64)
	return (not commander) or (not IsValidComponent(commander))
end

local function decoratePropertyOwned(menu, instance, tables)
	for _, ftable in ipairs(tables) do
		for row, ship64 in U.propertyShipRows(ftable) do
			local subs = GetSubordinates(ship64)
			if subs and #subs > 0 and isTopLeader(ship64) then
				decorateLeaderRow(row, ship64)
			end
		end
	end
end

decoratePropertyOwned = U.prof("power.build", decoratePropertyOwned)

local function isPropertyTable(_, properties)
	return (type(properties) == "table") and properties.multiSelect
end

local function patchMapMenu(menu)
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
	if not menu or type(menu.createPropertyOwned) ~= "function" then
		U.log(MODULE, "MapMenu.createPropertyOwned not found (game version changed?), module inactive")
		return
	end
	patchMapMenu(menu)
	U.debugLog(MODULE, "loaded")
end

init()
