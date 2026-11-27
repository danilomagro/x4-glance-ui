-- Glance UI module: Personnel Glance (X4: Foundations 9.00)
-- Settings: ui/settings.lua, section "personnel_glance".
--
-- Names are tinted by gender (women pink, men light blue; "highlight" picks
-- both, one or none), with an optional F or M before the name for
-- colour-blind players, in:
--   * Player Info > Personnel Management (all employees);
--   * the map's Information > Crew tab of ships and stations (captain,
--     manager, ship trader, Full Crew List, player employees on board).
-- Personnel Management also gets a "Show: all genders / women only / men
-- only" dropdown next to the game's role dropdown.
-- Names the game already colours (crew in transit, transfer scheduled,
-- online objects) are left alone.
--
-- Where the gender comes from:
--   * captains, managers and other real NPCs ("entities"): the Lua call
--     GetComponentData(npc, "isfemale");
--   * service crew and marines ("persons", NPC templates without a body):
--     Lua has no gender for them, so md/glance_ui_personnel.xml reads
--     isfemale from the game's people lists (docked ships included) and
--     publishes the seeds of the women and of the men in the player
--     blackboard vars $GlanceUI_Female and $GlanceUI_Male; a person in
--     neither list counts as "not known yet", not as a man. The list is
--     requested when a game is loaded and when one of the pages is built (at
--     most every 30 seconds); when it arrives the page is refreshed once.

local ffi = require("ffi")
local C = ffi.C

local U = GlanceUI
local MODULE = "PersonnelGlance"
if type(U) ~= "table" or type(U.moduleSettings) ~= "function" then
	DebugError("GlanceUI/" .. MODULE .. ": core.lua not loaded, module inactive")
	return
end

local S = U.moduleSettings("personnel_glance", {
	highlight = "both",
	letters = true,
	filter = true,
})

local FEMALE_COLOR = { r = 255, g = 150, b = 205, a = 100 }	-- soft pink
local MALE_COLOR = { r = 140, g = 200, b = 255, a = 100 }		-- light blue
-- The game font has no gender signs (U+2640 / U+2642): a small grey letter
-- stands in for them, the name keeps its tint.
local FEMALE_LETTER = "F"
local MALE_LETTER = "M"
local LETTER_COLOR = { r = 150, g = 150, b = 150, a = 70 }

local function colorCode(color)
	return Helper.convertColorToText(color)
end
local REQUEST_EVERY = 30	-- seconds between two requests to the MD side

local femaleSeeds = nil		-- set of seed strings, nil until the MD side answered
local maleSeeds = nil		-- set of seed strings, same
local missingPerson = false	-- a person not in either list was seen (hired or moved since)
local lastRequest = nil
local waitingRefresh = false
local playerMenu = nil
local mapMenu = nil
local loggedPerson = false

-- "ID: 13506656211281034323" (or a plain number) -> "13506656211281034323"
local function seedKey(value)
	return string.match(tostring(value), "(%d+)")
end

-- Seeds are unsigned 64-bit numbers. The Lua side prints them unsigned
-- ("ID: 15866642935632265151"), but the MD side formats them as signed
-- 64-bit, so every seed above 2^63 arrives negative ("-2580101137..."). Turn
-- those back into the unsigned form with 64-bit integer maths.
local negativeSeeds = 0
local function mdSeedKey(value)
	local text = tostring(value)
	local digits = string.match(text, "^%s*%-(%d+)")
	if not digits then
		return seedKey(text)
	end
	negativeSeeds = negativeSeeds + 1
	local v = ffi.new("uint64_t", 0)
	for i = 1, #digits do
		v = v * 10 + (string.byte(digits, i) - 48)
	end
	v = ffi.new("uint64_t", 0) - v		-- two's complement: 2^64 - |x|
	return (string.gsub(tostring(v), "ULL$", ""))
end

local function readList(var, keyfn)
	local list = GetNPCBlackboard(ConvertStringTo64Bit(tostring(C.GetPlayerID())), var)
	if type(list) ~= "table" then
		return nil
	end
	local set = {}
	for _, value in ipairs(list) do
		local key = keyfn(value)
		if key then
			set[key] = true
		end
	end
	return set
end

local function readFemaleSeeds()
	return readList("$GlanceUI_Female", mdSeedKey), readList("$GlanceUI_Male", mdSeedKey)
end

-- Ask the MD side for a fresh list. refresh: redraw the page when it
-- arrives (only when nothing was known before, or on Personnel Management,
-- so a crew tab being edited is not redrawn under the mouse).
local function requestData(refresh)
	local now = GetCurRealTime()
	if lastRequest and (now - lastRequest) < REQUEST_EVERY then
		return
	end
	lastRequest = now
	waitingRefresh = refresh and true or false
	AddUITriggeredEvent("GlanceUI", "personnel")
end

-- true (woman), false (man) or nil (not known yet).
-- kind: "entity" (real NPC, id is a component) or "person" (id is a seed).
local function isFemale(kind, id, name)
	if kind == "entity" then
		local ok, female = pcall(GetComponentData, id, "isfemale")
		if not ok then
			return nil
		end
		return female and true or false
	elseif kind == "person" and femaleSeeds then
		local key = seedKey(id)
		if (U.settings.debug or U.settings.profile) and not loggedPerson then
			loggedPerson = true
			U.log(MODULE, "first person id %s -> key %s", tostring(id), tostring(key))
		end
		if key and femaleSeeds[key] then
			return true
		elseif key and maleSeeds and maleSeeds[key] then
			return false
		end
		-- not in either list yet (hired or moved since the last read): ask again
		missingPerson = true
		return nil
	end
	return nil
end

-- Tint one name cell (and put the letter in front) if its gender is known
-- and selected. Cells the game already coloured are left alone.
local function decorateCell(cell, kind, id)
	if not (cell and cell.type == "text" and rawget(cell.properties, "color") == nil) then
		return
	end
	local text = cell.properties.text
	if type(text) == "table" then
		text = text.text
	end
	if type(text) ~= "string" or text == "" or string.byte(text, 1) == 27 then
		return
	end
	local female = isFemale(kind, id, text)
	if (female == true and (S.highlight == "both" or S.highlight == "women"))
		or (female == false and (S.highlight == "both" or S.highlight == "men")) then
		local color = female and FEMALE_COLOR or MALE_COLOR
		cell.properties.color = color
		if S.letters then
			cell.properties.text = colorCode(LETTER_COLOR) .. (female and FEMALE_LETTER or MALE_LETTER) .. "  " .. colorCode(color) .. text
		end
	end
end

-- Personnel Management: rows { "personnel_employee", employee }, name in column 2.
local function decoratePersonnel(frame)
	for _, ftable in ipairs(frame.content or {}) do
		if type(ftable) == "table" and type(ftable.rows) == "table" then
			for _, row in ipairs(ftable.rows) do
				local rowdata = row.rowdata
				if type(rowdata) == "table" and rowdata[1] == "personnel_employee" and type(rowdata[2]) == "table" then
					decorateCell(row[2], rowdata[2].type, rowdata[2].id)
				end
			end
		end
	end
end

decoratePersonnel = U.prof("personnel.build", decoratePersonnel)

-- Map info table (Crew tab): captain, manager and ship trader
-- { "info_pilot" / "info_manager" / "info_shiptrader", entity } names in
-- column 1; crew { "info_crewperson", seed } and employees on board
-- { "info_crewnpc", entity } names in column 2.
local function decorateCrew(ftable)
	if type(ftable) ~= "table" or type(ftable.rows) ~= "table" then
		return false
	end
	local found = false
	for _, row in ipairs(ftable.rows) do
		local rowdata = row.rowdata
		if type(rowdata) == "table" then
			local kind = rowdata[1]
			if kind == "info_pilot" or kind == "info_manager" or kind == "info_shiptrader" then
				decorateCell(row[1], "entity", rowdata[2])
			elseif kind == "info_crewnpc" then
				decorateCell(row[2], "entity", rowdata[2])
			elseif kind == "info_crewperson" then
				found = true
				decorateCell(row[2], "person", rowdata[2])
			end
		end
	end
	return found
end

decorateCrew = U.prof("personnel.crew", decorateCrew)

-- "Show" filter of Personnel Management: all / women / men. Kept for the
-- session only, like the game's own role dropdown next to it.
local showFilter = "all"
local SHOW_OPTIONS = {
	{ id = "all",   text = "All genders", icon = "", displayremoveoption = false },
	{ id = "women", text = "Women only",  icon = "", displayremoveoption = false },
	{ id = "men",   text = "Men only",    icon = "", displayremoveoption = false },
}

-- Runs after the game's getEmployeeList (which applies the search text), so
-- the page count, sorting and paging all work on the filtered list.
local function filterEmployees(menu)
	if showFilter == "all" or not S.filter then
		return
	end
	local list = type(menu.empireData) == "table" and menu.empireData.filteredemployees
	if type(list) ~= "table" then
		return
	end
	local kept = {}
	for _, employee in ipairs(list) do
		local female = isFemale(employee.type, employee.id, employee.name)
		if (showFilter == "women" and female == true) or (showFilter == "men" and female == false) then
			table.insert(kept, employee)
		end
	end
	menu.empireData.filteredemployees = kept
end

-- The dropdown goes into the free cell right of "Display skill for role".
local function addShowDropdown(menu, frame)
	for _, ftable in ipairs(frame.content or {}) do
		if type(ftable) == "table" and type(ftable.rows) == "table" then
			for _, row in ipairs(ftable.rows) do
				local roleCell, freeCell = row[5], row[6]
				if roleCell and roleCell.type == "dropdown" and freeCell and freeCell.type == "cell" then
					freeCell:createDropDown(SHOW_OPTIONS, { height = roleCell.properties.height, startOption = showFilter, mouseOverText = "Glance UI: show only women or only men" })
					freeCell.handlers.onDropDownConfirmed = function (_, choice)
						if choice ~= showFilter then
							showFilter = choice
							menu.personnelData.curPage = 1
							menu.personnelData.curEntry = {}
							menu.refreshInfoFrame()
						end
					end
					return
				end
			end
		end
	end
end

local function patchPlayerInfoMenu(menu)
	local original = menu.createPersonnelInfo
	menu.createPersonnelInfo = function (frame, ...)
		local results = { pcall(original, frame, ...) }
		if not results[1] then
			error(results[2], 0)
		end
		local ok, err = pcall(function ()
			if S.highlight ~= "off" or (S.filter and showFilter ~= "all") then
				requestData(true)
			end
			if S.highlight ~= "off" then
				decoratePersonnel(frame)
			end
			if S.filter then
				addShowDropdown(menu, frame)
			end
		end)
		if not ok then
			U.log(MODULE, "decorate failed: %s", tostring(err))
		end
		return U.unpackResults(results)
	end
	if type(menu.getEmployeeList) == "function" then
		local originalList = menu.getEmployeeList
		menu.getEmployeeList = function (...)
			local results = { pcall(originalList, ...) }
			if not results[1] then
				error(results[2], 0)
			end
			local ok, err = pcall(filterEmployees, menu)
			if not ok then
				U.log(MODULE, "filter failed: %s", tostring(err))
			end
			return U.unpackResults(results)
		end
	end
end

local function patchMapMenu(menu)
	local original = menu.setupCrewInfoSubmenuRows
	menu.setupCrewInfoSubmenuRows = function (mode, inputtable, ...)
		local results = { pcall(original, mode, inputtable, ...) }
		if not results[1] then
			error(results[2], 0)
		end
		if S.highlight ~= "off" then
			local ok, err = pcall(function ()
				if decorateCrew(inputtable) then
					requestData(femaleSeeds == nil or missingPerson)
				end
			end)
			if not ok then
				U.log(MODULE, "crew list failed: %s", tostring(err))
			end
		end
		return U.unpackResults(results)
	end
end

-- Refresh whichever page is waiting for the list.
local function refreshPages()
	local menu = playerMenu
	if menu and menu.mode == "personnel" and menu.infoFrame then
		local ok, err = pcall(menu.refreshInfoFrame)
		if not ok then
			U.log(MODULE, "refresh failed: %s", tostring(err))
		end
	end
	menu = mapMenu
	if menu and type(menu.infoMode) == "table" then
		if menu.infoTableMode == "info" and menu.infoMode.left == "objectcrew" and type(menu.refreshInfoFrame) == "function" then
			pcall(menu.refreshInfoFrame)
		end
		if menu.searchTableMode == "info" and menu.infoMode.right == "objectcrew" and type(menu.refreshInfoFrame2) == "function" then
			pcall(menu.refreshInfoFrame2)
		end
	end
end

-- The MD side has published a fresh list.
RegisterEvent("GlanceUI.Personnel", function ()
	negativeSeeds = 0
	local ok, set, names = pcall(readFemaleSeeds)
	if not ok then
		U.log(MODULE, "reading the list failed: %s", tostring(set))
		return
	end
	femaleSeeds, maleSeeds = set, names
	missingPerson = false
	if (U.settings.debug or U.settings.profile) and set then
		local n, sample = 0, nil
		for key in pairs(set) do
			n = n + 1
			sample = sample or key
		end
		local m = 0
		for _ in pairs(names or {}) do
			m = m + 1
		end
		local mdships = GetNPCBlackboard(ConvertStringTo64Bit(tostring(C.GetPlayerID())), "$GlanceUI_PeopleShips")
		local okships, luaships = pcall(function () return C.GetNumAllFactionShips("player") end)
		U.log(MODULE, "%d women, %d men in crews and marines (%d seeds converted from negative); ships read by MD %s, player ships %s (sample seed %s)", n, m, negativeSeeds, tostring(mdships), okships and tostring(luaships) or "?", tostring(sample))
	end
	if waitingRefresh and (S.highlight ~= "off" or showFilter ~= "all") then
		refreshPages()
	end
	waitingRefresh = false
end)

local function init()
	local menu = U.findMenu("PlayerInfoMenu")
	if menu and type(menu.createPersonnelInfo) == "function" then
		playerMenu = menu
		patchPlayerInfoMenu(menu)
	else
		U.log(MODULE, "PlayerInfoMenu.createPersonnelInfo not found (game version changed?), Personnel Management unchanged")
	end
	menu = U.findMenu("MapMenu")
	if menu and type(menu.setupCrewInfoSubmenuRows) == "function" then
		mapMenu = menu
		patchMapMenu(menu)
	else
		U.log(MODULE, "MapMenu.setupCrewInfoSubmenuRows not found (game version changed?), crew lists unchanged")
	end
	U.debugLog(MODULE, "loaded")
end

init()
