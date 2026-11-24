-- Glance UI module: Compact Save List (X4: Foundations 9.00)
-- Settings: ui/settings.lua, section "compact_save_list".
--
-- In the Load/Save game menus, a modified savegame normally takes two rows:
-- its name, then a second line that only says "Modified". This module keeps
-- it on one row and marks it with a compact indicator instead: a coloured
-- letter, a coloured icon, or a coloured name. "Modified" moves into the
-- row's mouse-over text, so the information is not lost.
--
-- How it works: gameoptions.lua builds each savegame row in
-- menu.addSavegameRow(ftable, savegame, name, slot, ...). The second line and
-- the double row height depend only on savegame.modified, so we wrap that one
-- function, clear the flag for the duration of the call and restore it right
-- after (the savegame table is the row data, so the load warning and every
-- other use of the flag still see the real value). Then we add the indicator
-- to the row that was just created. Rows with a load error or another second
-- line are left untouched. Works with the vanilla menu and with kuertee's
-- UI Extensions, which keeps the same function name.

local ffi = require("ffi")
local C = ffi.C

local U = GlanceUI
local MODULE = "CompactSaveList"
if type(U) ~= "table" or type(U.moduleSettings) ~= "function" then
	DebugError("GlanceUI/" .. MODULE .. ": core.lua not loaded, module inactive")
	return
end

local S = U.moduleSettings("compact_save_list", {
	enabled = true,
	indicator = "letter",
	position = "date",
	letter = "M",
	icon = "workshop_error",
	color = "text_warning",
})

local MODIFIED_TEXT_ID = 8901		-- {1001, 8901} = "Modified"

-- True if vanilla would show the "Modified" line and nothing else on the second row.
local function isPlainModified(menu, savegame)
	if type(savegame) ~= "table" or not savegame.modified then
		return false
	end
	if (menu.currentOption == "load") and (savegame.error or savegame.invalidgameid or savegame.invalidversion or savegame.invalidpatches) then
		return false
	end
	if IsCheatVersion() and savegame.isonline and (not savegame.isonlinesavefilename) then
		return false
	end
	return true
end

local function textWidth(text, font, fontsize)
	return C.GetTextWidth(text, font, fontsize)
end

-- Adds the indicator to the name cell of a freshly built savegame row.
local function decorateRow(row, name)
	local cell = row[3]
	if (not cell) or (cell.type ~= "icon") then
		return
	end
	local textprops = cell.properties.text
	local modifiedlabel = ReadText(1001, MODIFIED_TEXT_ID)
	local indicator = S.indicator

	local font = textprops.font
	local fontsize = Helper.scaleFont(font, textprops.fontsize)
	local available = cell:getWidth() - Helper.scaleX(textprops.x or 0)
	local finalname = TruncateText(name, font, fontsize, available)

	local datecell = row[4]
	if indicator == "color" then
		local c = Color and Color[S.color]
		if c then
			textprops.color = c
		end
	elseif (S.position ~= "name") and datecell and (datecell.type == "text") and (type(datecell.properties.text) == "string") then
		-- in front of the date: dates are right-aligned and equally long, so the
		-- marks line up in their own column and the names stay aligned
		local mark = (indicator == "icon") and ("\27[" .. tostring(S.icon) .. "]") or tostring(S.letter)
		datecell.properties.text = U.colorPrefix(S.color) .. mark .. "\27X  " .. datecell.properties.text
	else
		local mark = (indicator == "icon") and ("\27[" .. tostring(S.icon) .. "]") or tostring(S.letter)
		local prefix = U.colorPrefix(S.color) .. mark .. "\27X "

		-- icons render roughly as wide as a capital letter pair
		local markwidth = textWidth(((indicator == "icon") and "WW" or tostring(S.letter)) .. " ", font, fontsize)

		local text = textprops.text or ""
		local vanillaname = finalname
		local shortname = TruncateText(name, font, fontsize, available - markwidth)
		if (#vanillaname > 0) and (text:sub(-#vanillaname) == vanillaname) then
			-- keep anything vanilla put in front of the name (e.g. the online warning icon)
			textprops.text = text:sub(1, #text - #vanillaname) .. prefix .. shortname
		else
			textprops.text = prefix .. text
		end
		finalname = shortname
	end

	-- full name if it got truncated, plus "Modified"
	local mouseover = U.colorPrefix(S.color) .. modifiedlabel .. "\27X"
	if finalname ~= name then
		mouseover = name .. "\n" .. mouseover
	end
	cell.properties.mouseOverText = mouseover
end

decorateRow = U.prof("savelist.row", decorateRow)

local function patchOptionsMenu(menu)
	if menu.__glanceuiCompactSaveListPatched then
		return
	end
	menu.__glanceuiCompactSaveListPatched = true

	local origAddSavegameRow = menu.addSavegameRow
	menu.addSavegameRow = function (ftable, savegame, name, ...)
		if (not S.enabled) or (type(ftable) ~= "table") or (not isPlainModified(menu, savegame)) then
			return origAddSavegameRow(ftable, savegame, name, ...)
		end

		local rowsbefore = #(ftable.rows or {})
		savegame.modified = false
		local results = { pcall(origAddSavegameRow, ftable, savegame, name, ...) }
		savegame.modified = true
		if not results[1] then
			error(results[2], 0)
		end

		local rows = ftable.rows or {}
		if #rows > rowsbefore then
			local ok, err = pcall(decorateRow, rows[#rows], name)
			if not ok then
				U.log(MODULE, "decorating savegame row failed: %s", tostring(err))
			end
		end
		return U.unpackResults(results)
	end
end

local function init()
	local menu = U.findMenu("OptionsMenu")
	if not menu then
		U.log(MODULE, "OptionsMenu not found, module inactive")
		return
	end
	if type(menu.addSavegameRow) ~= "function" then
		U.log(MODULE, "menu.addSavegameRow missing (game version changed?), module inactive")
		return
	end
	patchOptionsMenu(menu)
	U.debugLog(MODULE, "loaded")
end

init()
