-- Glance UI module: Agent Glance (X4: Foundations 9.00)
-- Settings: ui/settings.lua, section "agent_glance".
--
-- Makes the diplomacy Agent Actions list (Diplomacy > Embassy) fit on one
-- screen without scrolling:
--   * short descriptions: every action keeps a second line, but with a short
--     summary that never wraps; the game's full description moves into the
--     mouse-over (English game only: other languages keep their own text,
--     cut to one line, with the full text in the mouse-over);
--   * compact rows: action rows 34 px high instead of 40;
--   * the introduction paragraph moves into the mouse-over of "Your level of
--     influence";
--   * the faction list (Diplomacy > Factions and Relations) gets the same
--     34 px rows and opens sorted by relation, best first.
-- Only the layout of the list changes: actions, agents and missions work as
-- in the base game.
--
-- How it works: DiplomacyMenu's menu.createEmbassy is wrapped. Before it runs,
-- each action's short description is swapped for the summary (and restored
-- right after); once the table is built, the rows are post-processed.

local ffi = require("ffi")
local C = ffi.C

local U = GlanceUI
local MODULE = "AgentGlance"
if type(U) ~= "table" or type(U.moduleSettings) ~= "function" then
	DebugError("GlanceUI/" .. MODULE .. ": core.lua not loaded, module inactive")
	return
end

local S = U.moduleSettings("agent_glance", {
	enabled = true,
	short_descriptions = true,
	compact_rows = true,
	hide_intro = true,
	compact_factions = true,
	sort_by_relation = true,
})

local ROW_HEIGHT = 34		-- vanilla: 40 (config.factionIconHeight)
local NAME_Y = 0			-- vanilla: 2
local DESC_Y = 18			-- vanilla: 22 (description line just below the name)

-- Summaries, keyed by action id. "en" is the start of the game's English
-- short description: the summary is only used when it matches.
local SUMMARIES = {
	cultivate_influence              = { en = "Assign agent to cultivate influence with a non",   text = "Build influence with a non-hostile faction" },
	improve_relations_low            = { en = "Assign agent to improve relations",                text = "Improve relations with a non-hostile faction" },
	improve_relations_medium         = { en = "Assign agent to improve relations",                text = "Improve relations with a non-hostile faction" },
	negotiate_ceasefire              = { en = "Send agent to a hostile faction to negotiate",     text = "Negotiate a ceasefire with a hostile faction" },
	active_station_information       = { en = "Send agent to non-hostile station",                text = "Live sensor data of a non-hostile station" },
	active_ship_information          = { en = "Send agent to non-hostile capital ship",           text = "Live sensor data of a non-hostile capital ship" },
	negotiate_trade_deal             = { en = "Assign an agent to negotiate a station-wide",      text = "Station-wide discount or bonus" },
	declare_war                      = { en = "The agent is tasked with delivering a formal",     text = "Deliver a formal declaration of war" },
	build_intelligence_network       = { en = "Assign agent to cultivate influence with any",     text = "Build influence with any faction" },
	steal_blueprint_equipment        = { en = "Assign an agent to infiltrate an equipment dock",  text = "Equipment blueprints, from an equipment dock" },
	steal_blueprint_module           = { en = "Assign an agent to infiltrate a faction's head",   text = "Station module blueprints, from a faction HQ" },
	steal_blueprint_ship_sm          = { en = "Assign an agent to infiltrate a wharf",            text = "S/M ship blueprint, from a wharf" },
	steal_blueprint_ship_lxl         = { en = "Assign an agent to infiltrate a shipyard",         text = "L/XL ship blueprint, from a shipyard" },
	spy_station                      = { en = "Send agent to hostile station",                    text = "Live sensor data of a hostile station" },
	spy_ship                         = { en = "Assign an agent to infiltrate a hostile capital",  text = "Live sensor data of a hostile capital ship" },
	acquire_inventory_item_low       = { en = "Assign an agent to acquire a specified item",      text = "Acquire an item of your choice" },
	acquire_inventory_item_medium    = { en = "Assign an agent to acquire a specified item",      text = "Acquire an item of your choice" },
	acquire_inventory_item_high      = { en = "Assign an agent to acquire a specified item",      text = "Acquire an item of your choice" },
	initiate_diplomatic_interference = { en = "Assign an agent to generate diplomatic",           text = "Stir up tensions between factions" },
	enable_protocol_null             = { en = "Assign an agent to establish an independent",      text = "Set up an independent interference cell" },
	disable_protocol_null            = { en = "Assign an agent to dismantle an interference",     text = "Dismantle an interference cell" },
	enable_factionlogic_hereticsend  = { en = "Assign an agent to officially nullify",            text = "Let factions claim Heretic's End" },
}

local function startsWith(text, prefix)
	return string.sub(text, 1, #prefix) == prefix
end

-- One-line text for an action, or nil to leave the game's text alone.
local function shortText(action, width)
	local original = action.shortdesc or ""
	local summary = SUMMARIES[action.id]
	if summary and startsWith(original, summary.en) then
		return summary.text
	end
	-- unknown action or another language: the game's text, cut to one line
	local ok, cut = pcall(TruncateText, original, Helper.standardFont, Helper.scaleFont(Helper.standardFont, Helper.standardFontSize), width)
	return ok and cut or nil
end

---------------------------------------------------------------------------
-- Table post-processing
---------------------------------------------------------------------------

local function textOf(cell)
	local text = cell and cell.properties and cell.properties.text
	if type(text) == "table" then
		text = text.text
	end
	return text
end

local function decorate(menu, originals)
	local ftable = menu.actiontable
	if type(ftable) ~= "table" or type(ftable.rows) ~= "table" then
		return
	end
	local introtext = ReadText(1001, 12845)
	local introcell, influencerow

	for _, row in ipairs(ftable.rows) do
		local rowdata = row.rowdata
		local first = row[1]
		if type(rowdata) == "table" and rowdata.type == "action" and rowdata.operationid == nil then
			-- an action row: icon cell with name (text) and description (text2)
			local original = originals[rowdata.id]
			if first and first.type == "icon" then
				if original and original ~= "" and S.short_descriptions then
					first.properties.mouseOverText = original
				end
				if S.compact_rows then
					first.properties.width = ROW_HEIGHT
					first.properties.height = ROW_HEIGHT
					first.properties.text.x = ROW_HEIGHT + Helper.standardTextOffsetx
					first.properties.text.y = NAME_Y
					first.properties.text2.x = ROW_HEIGHT + Helper.standardTextOffsetx
					first.properties.text2.y = DESC_Y
					local influence = row[5]
					if influence and influence.type == "text" then
						influence.properties.minRowHeight = ROW_HEIGHT
						influence.properties.y = NAME_Y
					end
				end
			end
		elseif rowdata == nil and first and first.type == "text" then
			if textOf(first) == introtext then
				introcell = first
			elseif (not influencerow) and textOf(first) == ReadText(1001, 12847) then
				influencerow = row
			end
		end
	end

	if S.hide_intro and introcell and influencerow then
		introcell.properties.text = " "
		introcell.properties.fontsize = 1
		introcell.properties.wordwrap = false
		introcell.properties.minRowHeight = 0
		for col = 1, 6 do
			local cell = influencerow[col]
			if cell and cell.type == "text" then
				cell.properties.mouseOverText = introtext
			end
		end
	end
end

decorate = U.prof("agent.build", decorate)

-- Faction list: rows 34 px high instead of 40 (icon smaller, both text lines
-- closer together). menu.createFactions is not stored anywhere, so the table
-- is found among the frame's tables by its "faction" rows.
local FACTION_NAME_Y = -14		-- vanilla: -40 / 2 + 4 = -16
local FACTION_DESC_Y = 3		-- vanilla: 4

local function compactFactions(frame)
	for _, ftable in ipairs(frame.content or {}) do
		if type(ftable) == "table" and type(ftable.rows) == "table" then
			for _, row in ipairs(ftable.rows) do
				local rowdata = row.rowdata
				if type(rowdata) == "table" and rowdata[1] == "faction" then
					local icon, name, relation = row[1], row[2], row[4]
					if icon and icon.type == "icon" then
						icon.properties.height = ROW_HEIGHT
						icon.properties.width = ROW_HEIGHT
						icon.properties.x = (icon.properties.x or 0) + 3
					end
					if name and name.type == "icon" then
						if type(name.properties.text) == "table" then
							name.properties.text.y = FACTION_NAME_Y
						end
						if type(name.properties.text2) == "table" then
							name.properties.text2.y = FACTION_DESC_Y
						end
					end
					if relation and relation.type == "icon" and type(relation.properties.text) == "table" then
						relation.properties.text.y = FACTION_NAME_Y
					end
				end
			end
		end
	end
end

compactFactions = U.prof("factions.build", compactFactions)

local sortApplied = false

local function patchFactionList(menu)
	local original = menu.createFactions
	menu.createFactions = function (frame, ...)
		-- first opening after a game load: sort by relation, best first (the
		-- game's own "Relation" sorting). Any choice made afterwards is kept.
		if not sortApplied then
			sortApplied = true
			if S.enabled and S.sort_by_relation and type(menu.factionData) == "table" and menu.factionData.sorter == "default" then
				menu.factionData.sorter = "relation"
			end
		end
		local results = { pcall(original, frame, ...) }
		if not results[1] then
			error(results[2], 0)
		end
		if S.enabled and S.compact_factions then
			local ok, err = pcall(compactFactions, frame)
			if not ok then
				U.log(MODULE, "faction list failed: %s", tostring(err))
			end
		end
		return U.unpackResults(results)
	end
end

local function patchDiplomacyMenu(menu)
	local original = menu.createEmbassy
	menu.createEmbassy = function (frame, tableProperties, ...)
		if not S.enabled then
			return original(frame, tableProperties, ...)
		end
		-- swap the short descriptions for one-line summaries while the table is built
		local originals, swapped = {}, {}
		if S.short_descriptions then
			local ok, err = pcall(function ()
				local width = (menu.narrowtablewidth or 0) - Helper.scrollbarWidth - Helper.scaleX(ROW_HEIGHT) - 2 * Helper.scaleX(Helper.standardTextOffsetx)
				for _, group in pairs(menu.actions or {}) do
					if type(group) == "table" then
						for _, action in ipairs(group) do
							if type(action) == "table" and action.id and action.shortdesc then
								local short = shortText(action, width)
								if short and short ~= action.shortdesc then
									originals[action.id] = action.shortdesc
									swapped[action] = action.shortdesc
									action.shortdesc = short
								end
							end
						end
					end
				end
			end)
			if not ok then
				U.log(MODULE, "summaries failed: %s", tostring(err))
			end
		end
		local results = { pcall(original, frame, tableProperties, ...) }
		for action, text in pairs(swapped) do
			action.shortdesc = text
		end
		if not results[1] then
			error(results[2], 0)
		end
		local ok, err = pcall(decorate, menu, originals)
		if not ok then
			U.log(MODULE, "decorate failed: %s", tostring(err))
		end
		return U.unpackResults(results)
	end
end

local function init()
	local menu = U.findMenu("DiplomacyMenu")
	if not menu then
		U.log(MODULE, "DiplomacyMenu not found, module inactive")
		return
	end
	if type(menu.createEmbassy) ~= "function" then
		U.log(MODULE, "menu.createEmbassy missing (game version changed?), module inactive")
		return
	end
	patchDiplomacyMenu(menu)
	if type(menu.createFactions) == "function" then
		patchFactionList(menu)
	else
		U.log(MODULE, "menu.createFactions missing (game version changed?), faction list unchanged")
	end
	U.debugLog(MODULE, "loaded")
end

init()
