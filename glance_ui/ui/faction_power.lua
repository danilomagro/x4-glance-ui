-- Glance UI module: Faction Power Glance (X4: Foundations 9.00)
-- Settings: ui/settings.lua, section "faction_power".
--
-- Diplomacy > Factions and Relations: a power index for every faction, on
-- the second line of its row, under the relation ("Power 5.8k"), with the
-- breakdown in the mouse-over, and a second row of sort buttons (Power,
-- Military, Economy; click again to reverse).
--
--   Military = S x 1 + M x 3 + L x 12 + XL x 30   (ships owned)
--   Economy  = sectors x 10 + stations x 5
--   Power    = Military + Economy
-- Weights are in ui/settings.lua. Left out: mass traffic, wrecks, drones and
-- other XS ships, laser towers.
--
-- Fog of war (option, on by default): only ships, stations and sectors known
-- to the player are counted, so the numbers grow as you explore. Off: the
-- whole galaxy is counted.
--
-- How it works: the counting is done by md/glance_ui_factionpower.xml, on
-- request, at most once per "interval" minutes of game time (default 10),
-- when the faction list is opened; the results are kept until the next count.
-- DiplomacyMenu's menu.createFactions and menu.relationSorter are wrapped.

local ffi = require("ffi")
local C = ffi.C

local U = GlanceUI
local MODULE = "FactionPower"
if type(U) ~= "table" or type(U.moduleSettings) ~= "function" then
	DebugError("GlanceUI/" .. MODULE .. ": core.lua not loaded, module inactive")
	return
end

local S = U.moduleSettings("faction_power", {
	enabled = true,
	fog = true,			-- count only what the player knows
	interval = 10,		-- minutes of game time between counts
	weight_s = 1,
	weight_m = 3,
	weight_l = 12,
	weight_xl = 30,
	weight_sector = 10,
	weight_station = 5,
})

local LABEL_COLOR = { r = 170, g = 170, b = 170, a = 90 }

local counts = {}		-- faction id -> { s, m, l, xl, stations, sectors }
local countedAt = nil	-- game time of the last count
local countedFog = nil
local lastRequest = -1000

-- "950", "9.8k", "58k", "1.2M"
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

local function power(id)
	local c = counts[id]
	if not c then
		return nil
	end
	local military = c.s * S.weight_s + c.m * S.weight_m + c.l * S.weight_l + c.xl * S.weight_xl
	local economy = c.sectors * S.weight_sector + c.stations * S.weight_station
	return { military = military, economy = economy, total = military + economy, c = c }
end

local function wantFog()
	return S.fog and true or false
end

local function requestCount(force)
	local now = GetCurRealTime()
	if (now - lastRequest) < 3 then
		return
	end
	local gametime = C.GetCurrentGameTime()
	local stale = (countedAt == nil) or (countedFog ~= wantFog()) or ((gametime - countedAt) >= (tonumber(S.interval) or 10) * 60)
	if force or stale then
		lastRequest = now
		AddUITriggeredEvent("GlanceUI", "factionpower")
	end
end

---------------------------------------------------------------------------
-- Data from the MD script
---------------------------------------------------------------------------

local diplomacyMenu

RegisterEvent("GlanceUI.FactionPower", function ()
	local ok, err = pcall(function ()
		local player = ConvertStringTo64Bit(tostring(C.GetPlayerID()))
		local function list(name)
			local l = GetNPCBlackboard(player, "$GlanceUI_FP_" .. name)
			return (type(l) == "table") and l or {}
		end
		local ids, ls, lm, ll, lxl, lst, lsec = list("Ids"), list("S"), list("M"), list("L"), list("XL"), list("Stations"), list("Sectors")
		local fresh = {}
		for i, id in ipairs(ids) do
			fresh[tostring(id)] = {
				s = tonumber(ls[i]) or 0, m = tonumber(lm[i]) or 0, l = tonumber(ll[i]) or 0, xl = tonumber(lxl[i]) or 0,
				stations = tonumber(lst[i]) or 0, sectors = tonumber(lsec[i]) or 0,
			}
		end
		counts = fresh
		countedAt = C.GetCurrentGameTime()
		countedFog = (GetNPCBlackboard(player, "$GlanceUI_FP_Fog") ~= 0)
		U.debugLog(MODULE, "counted %d factions (fog %s)", #ids, tostring(countedFog))
		-- redraw the faction list so the values and the sort order show up
		local menu = diplomacyMenu
		if menu and menu.infoFrame and (menu.mode == "factions") and type(menu.refreshInfoFrame) == "function" then
			menu.refreshInfoFrame()
		end
	end)
	if not ok then
		U.log(MODULE, "read failed: %s", tostring(err))
	end
end)

---------------------------------------------------------------------------
-- Faction list
---------------------------------------------------------------------------

local SORTERS = {
	power = function (p) return p.total end,
	military = function (p) return p.military end,
	economy = function (p) return p.economy end,
}

local function sortKey(sorter)
	if type(sorter) ~= "string" then
		return nil
	end
	local base, inv = string.match(sorter, "^glanceui_(%a+)(_?i?n?v?)$")
	if base and SORTERS[base] then
		return base, inv == "_inv"
	end
	return nil
end

-- Ranks among the factions in the list plus the player:
-- ranks[id] = { power = n, military = n, economy = n }
local ranks = {}
local rankPool = 0

local function computeRanks(menu)
	ranks, rankPool = {}, 0
	local pool = {}
	for _, relation in ipairs(menu.relations or {}) do
		local p = relation.id and power(relation.id)
		if p then
			table.insert(pool, { id = relation.id, p = p })
		end
	end
	local mine = power("player")
	if mine then
		table.insert(pool, { id = "player", p = mine })
	end
	rankPool = #pool
	for key, getter in pairs(SORTERS) do
		table.sort(pool, function (a, b)
			local va, vb = getter(a.p), getter(b.p)
			if va == vb then
				return a.id < b.id
			end
			return va > vb
		end)
		for i, e in ipairs(pool) do
			ranks[e.id] = ranks[e.id] or {}
			ranks[e.id][key] = i
		end
	end
end

local function tooltip(id)
	local p = power(id)
	if not p then
		return nil
	end
	local c = p.c
	local r = ranks[id]
	local lines = { string.format("Power %s", short(p.total)) }
	if r then
		table.insert(lines, string.format("Rank: #%d Power, #%d Military, #%d Economy (of %d)", r.power, r.military, r.economy, rankPool))
	end
	table.insert(lines, string.format("Military %s: %d S, %d M, %d L, %d XL", short(p.military), c.s, c.m, c.l, c.xl))
	table.insert(lines, string.format("Economy %s: %d sectors, %d stations", short(p.economy), c.sectors, c.stations))
	local mine, myrank = power("player"), ranks["player"]
	if mine and myrank then
		table.insert(lines, string.format("You: Power %s, #%d of %d", short(mine.total), myrank.power, rankPool))
	end
	local footer = countedFog and "Known objects only" or "Whole galaxy"
	if countedAt then
		local ago = math.floor((C.GetCurrentGameTime() - countedAt) / 60)
		footer = footer .. ((ago < 1) and ", counted just now" or string.format(", counted %d min ago", ago))
	end
	table.insert(lines, footer)
	return table.concat(lines, "\n")
end

local function decorateRows(infotable)
	for _, row in ipairs(infotable.rows or {}) do
		local rowdata = row.rowdata
		if type(rowdata) == "table" and rowdata[1] == "faction" and type(rowdata[2]) == "table" and rowdata[2].id then
			local id = rowdata[2].id
			local cell, icon = row[4], row[1]
			if cell and cell.type == "icon" and type(cell.properties.text) == "table" and type(cell.properties.text2) == "table" then
				local y = (tonumber(cell.properties.text.y) or 0) + ((icon and tonumber(icon.properties.height)) or 40) / 2
				cell:setText2(function ()
					local p = S.enabled and power(id)
					if not p then
						return ""
					end
					-- rank by the active power sorting, otherwise by total power
					local r = ranks[id]
					local base = sortKey(diplomacyMenu and diplomacyMenu.factionData and diplomacyMenu.factionData.sorter) or "power"
					local value = SORTERS[base](p)
					local label = (base == "military") and "Military " or ((base == "economy") and "Economy " or "Power ")
					return label .. short(value) .. ((r and r[base]) and ("  #" .. r[base]) or "")
				end, {
					halign = "right",
					x = cell.properties.text.x,
					y = y,
					color = LABEL_COLOR,
				})
				local prev = cell.properties.mouseOverText
				cell.properties.mouseOverText = function (...)
					local base = (type(prev) == "function") and prev(...) or prev
					local extra = S.enabled and tooltip(id)
					if extra then
						return ((type(base) == "string" and base ~= "") and (base .. "\n\n") or "") .. extra
					end
					return base
				end
			end
		end
	end
end

local function addSortRow(menu, titletable, infotable)
	local before = titletable:getFullHeight()
	local arrowWidth = Helper.scaleY(Helper.sortButtonHeight)
	local current, inv = sortKey(menu.factionData and menu.factionData.sorter)
	local row = titletable:addRow(true, { fixed = true })
	local function button(cell, base, label)
		cell:createButton({ height = Helper.sortButtonHeight, mouseOverText = "Sort by " .. string.lower(label) .. ", highest first; click again for lowest first" }):setText(label, { halign = "center" })
		if current == base then
			cell.properties.bgColor = Color["row_background_selected"]
			cell:setIcon(inv and "table_arrow_inv_up" or "table_arrow_inv_down", { scaling = false, width = arrowWidth, height = arrowWidth, x = cell:getColSpanWidth() - arrowWidth })
		end
		cell.handlers.onClick = function ()
			local s = "glanceui_" .. base
			menu.factionData.sorter = (menu.factionData.sorter == s) and (s .. "_inv") or s
			menu.refreshInfoFrame()
		end
	end
	row[1]:setColSpan(2)
	button(row[1], "power", "Power")
	button(row[3], "military", "Military")
	button(row[4], "economy", "Economy")
	local after = titletable:getFullHeight()
	infotable.properties.y = (infotable.properties.y or 0) + (after - before)
end

local function patchDiplomacyMenu(menu)
	local originalCreate = menu.createFactions
	menu.createFactions = function (frame, ...)
		if not (S.enabled and type(frame) == "table") then
			return originalCreate(frame, ...)
		end
		requestCount()
		local tables, results = U.withCapturedTables(frame, nil, originalCreate, ...)
		local ok, err = pcall(function ()
			local infotable, titletable
			for _, t in ipairs(tables) do
				for _, row in ipairs(t.rows or {}) do
					if type(row.rowdata) == "table" and row.rowdata[1] == "faction" then
						infotable = t
						break
					end
				end
				if t.properties and t.properties.backgroundColor == Color["frame_background_black"] then
					titletable = t
				end
			end
			if infotable then
				computeRanks(menu)
				decorateRows(infotable)
				if titletable then
					addSortRow(menu, titletable, infotable)
				end
			end
		end)
		if not ok then
			U.log(MODULE, "faction list failed: %s", tostring(err))
		end
		return U.unpackResults(results)
	end

	local originalSorter = menu.relationSorter
	menu.relationSorter = function (a, b, ...)
		local base, inv = sortKey(menu.factionData and menu.factionData.sorter)
		if not base then
			return originalSorter(a, b, ...)
		end
		local pa, pb = power(a.id), power(b.id)
		local va = pa and SORTERS[base](pa) or -1
		local vb = pb and SORTERS[base](pb) or -1
		if va == vb then
			return a.name < b.name
		end
		if inv then
			return va < vb
		end
		return va > vb
	end
end

local function init()
	local menu = U.findMenu("DiplomacyMenu")
	if not menu or type(menu.createFactions) ~= "function" or type(menu.relationSorter) ~= "function" then
		U.log(MODULE, "DiplomacyMenu faction list not found (game version changed?), module inactive")
		return
	end
	diplomacyMenu = menu
	patchDiplomacyMenu(menu)
	U.debugLog(MODULE, "loaded")
end

init()
