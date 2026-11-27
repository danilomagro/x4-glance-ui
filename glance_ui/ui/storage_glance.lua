-- Glance UI module: Storage Glance (X4: Foundations 9.00)
-- Settings: ui/settings.lua, section "storage_glance".
--
-- Map > Property Owned: ships parked in internal storage (a carrier's or
-- station's internal docking bay) stop cluttering the list.
--   grouped  unassigned stored ships move out of "Unassigned Ships" into an
--            "In Storage (N)" section at the bottom, closed by default
--            (open/closed is kept until the next game load); stored ships
--            are shown dimmed
--   dimmed   ships stay where they are, shown dimmed
--   off      base game behaviour
-- In every mode the mouse-over says where the ship is stored. Unless the
-- module is off, Idle Glance does not mark stored ships and Power Glance does
-- not count them (U.ignoreStored).
--
-- How it works: MapMenu's menu.createPropertySection is wrapped for the
-- "ownedships" section (unassigned ships): stored ships are taken out of its
-- list and drawn afterwards in a section of their own with the game's own
-- menu.createPropertyRow. menu.createPropertyOwned is wrapped to dim the rows.

local ffi = require("ffi")
local C = ffi.C

local U = GlanceUI
local MODULE = "StorageGlance"
if type(U) ~= "table" or type(U.moduleSettings) ~= "function" then
	DebugError("GlanceUI/" .. MODULE .. ": core.lua not loaded, module inactive")
	return
end

local S = U.moduleSettings("storage_glance", {
	mode = "grouped",	-- "grouped", "dimmed" or "off"
})

local DIM_COLOR = "text_inactive"

-- Used by Idle Glance and Power Glance: leave stored ships out unless this module is off.
function U.ignoreStored(ship64)
	return (S.mode ~= "off") and U.isStored(ship64)
end
local expanded = false		-- "In Storage" section, kept until the next game load

local function storedAt(ship64)
	local ok, name = pcall(function ()
		local container = C.GetContextByClass(ship64, "container", false)
		if container and (container ~= 0) then
			return GetComponentData(ConvertStringTo64Bit(tostring(container)), "name")
		end
	end)
	if ok and name and (name ~= "") then
		return "In internal storage at " .. name
	end
	return "In internal storage"
end

---------------------------------------------------------------------------
-- "In Storage" section
---------------------------------------------------------------------------

local function addStorageSection(menu, instance, ftable, stored, numdisplayed, sorter)
	local data = menu.infoTableData and menu.infoTableData[instance]
	local maxicons = (data and data.maxIcons) or 5

	local row = ftable:addRow("glanceui_storage", { borderBelow = false })
	row[1]:createButton({ height = Helper.headerRow1Height }):setText(expanded and "-" or "+", { halign = "center" })
	row[1].handlers.onClick = function ()
		expanded = not expanded
		menu.settoprow = GetTopRow(menu.infoTable)
		menu.createInfoFrame()
	end
	row[2]:setColSpan(4 + maxicons):createText(string.format("In Storage (%d)", #stored), Helper.headerRowCenteredProperties)
	row[2].properties.mouseOverText = "Ships parked in internal storage, without a commander. Click + to show them."

	if expanded then
		local rowgroup = ftable:addRowGroup({ })
		for _, component in ipairs(stored) do
			numdisplayed = menu.createPropertyRow(instance, ftable, rowgroup, component, 0, nil, nil, nil, numdisplayed, sorter)
		end
	end
	return numdisplayed
end

local function patchSection(menu)
	local orig = menu.createPropertySection
	menu.createPropertySection = function (instance, id, ftable, name, array, nonetext, showmodules, numdisplayed, hidesubordinates, sorter, ...)
		if (S.mode ~= "grouped") or (id ~= "ownedships") or (type(array) ~= "table") then
			return orig(instance, id, ftable, name, array, nonetext, showmodules, numdisplayed, hidesubordinates, sorter, ...)
		end
		local active, stored = {}, {}
		for _, component in ipairs(array) do
			local ok, isstored = pcall(U.isStored, ConvertStringTo64Bit(tostring(component)))
			if ok and isstored then
				table.insert(stored, component)
			else
				table.insert(active, component)
			end
		end
		local result = orig(instance, id, ftable, name, active, nonetext, showmodules, numdisplayed, hidesubordinates, sorter, ...)
		if #stored > 0 then
			local ok, n = pcall(addStorageSection, menu, instance, ftable, stored, result, sorter)
			if ok then
				result = n
			else
				U.log(MODULE, "storage section failed: %s", tostring(n))
			end
		end
		return result
	end
end

---------------------------------------------------------------------------
-- Dimmed rows
---------------------------------------------------------------------------

local function dimCell(cell)
	if not cell then
		return
	end
	local props
	if cell.type == "text" then
		props = cell.properties
	elseif (cell.type == "icon") and (type(cell.properties.text) == "table") then
		props = cell.properties.text
	end
	if props then
		props.color = Color[DIM_COLOR]
	end
end

local function decoratePropertyOwned(menu, instance, tables)
	for _, ftable in ipairs(tables) do
		for row, ship64 in U.propertyShipRows(ftable) do
			if U.isStored(ship64) then
				dimCell(row[2])
				U.appendRowMouseOver(row, ftable.numcolumns, storedAt(ship64))
			end
		end
	end
end

decoratePropertyOwned = U.prof("storage.build", decoratePropertyOwned)

local function isPropertyTable(_, properties)
	return (type(properties) == "table") and properties.multiSelect
end

local function patchPropertyOwned(menu)
	local orig = menu.createPropertyOwned
	menu.createPropertyOwned = function (frame, instance, ...)
		if (S.mode == "off") or (type(frame) ~= "table") then
			return orig(frame, instance, ...)
		end
		local tables, results = U.withCapturedTables(frame, isPropertyTable, orig, instance, ...)
		local ok, err = pcall(decoratePropertyOwned, menu, instance, tables)
		if not ok then
			U.log(MODULE, "property decoration failed: %s", tostring(err))
		end
		return U.unpackResults(results)
	end
end

local function init()
	local menu = U.findMenu("MapMenu")
	if not menu or (type(menu.createPropertySection) ~= "function") or (type(menu.createPropertyOwned) ~= "function") or (type(menu.createPropertyRow) ~= "function") then
		U.log(MODULE, "MapMenu property functions not found (game version changed?), module inactive")
		return
	end
	patchSection(menu)
	patchPropertyOwned(menu)
	U.debugLog(MODULE, "loaded")
end

init()
