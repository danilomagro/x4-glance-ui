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
--     34 px rows and opens sorted by relation, best first;
--   * agent ranks and skills show their place on the ladder, "Handler 5/6",
--     "Proficient 4/6", wherever the game names them (agent details, agent
--     choice in actions and events, mission reports, recommended experience);
--     the mouse-over of the agent list and of the agent details has the whole
--     ladder and how much experience the next step needs;
--   * Factions and Relations shows the relation with one decimal, "Ally
--     (+23.9)", so you can see how close the next point is. The game gives Lua
--     only whole numbers; the real values come from md/glance_ui_relations.xml.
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
	rank_ladder = true,
	relation_decimals = true,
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

---------------------------------------------------------------------------
-- Relations with one decimal
---------------------------------------------------------------------------

-- Real relation values (-1 .. +1) by faction id, from the MD script.
local relations = {}
local lastRelationsRequest = -1000

local function requestRelations()
	local now = GetCurRealTime()
	if (now - lastRelationsRequest) >= 2 then
		lastRelationsRequest = now
		AddUITriggeredEvent("GlanceUI", "relations")
	end
end

RegisterEvent("GlanceUI.Relations", function ()
	local ok, err = pcall(function ()
		local player = ConvertStringTo64Bit(tostring(C.GetPlayerID()))
		local ids = GetNPCBlackboard(player, "$GlanceUI_RelIds")
		local values = GetNPCBlackboard(player, "$GlanceUI_RelValues")
		if type(ids) ~= "table" or type(values) ~= "table" then
			return
		end
		local fresh = {}
		for i, id in ipairs(ids) do
			local v = tonumber(values[i])
			if v then
				fresh[tostring(id)] = v
			end
		end
		relations = fresh
		U.debugLog(MODULE, "relations: %d factions", #ids)
	end)
	if not ok then
		U.log(MODULE, "relations read failed: %s", tostring(err))
	end
end)

-- The game's UI scale (libraries/factions.xml): fixed points, logarithmic
-- interpolation between them, linear below 0.0032 (0.00064 per point). The
-- "10 * log10(relation * 1000)" formula there is only an approximation and
-- disagrees with the game near the points (0.0252 is +13, not +14). Cut, not
-- rounded, to one decimal, as the game cuts to a whole number.
local UI_POINTS = { { 0.0032, 5 }, { 0.01, 10 }, { 0.032, 15 }, { 0.1, 20 }, { 0.32, 25 }, { 0.5, 27 }, { 1.0, 30 } }

local function uiRelation(r)
	local a = math.abs(r)
	local u = 30
	if a <= 0.0032 then
		u = a / 0.00064
	else
		for i = 2, #UI_POINTS do
			local lo, hi = UI_POINTS[i - 1], UI_POINTS[i]
			if a <= hi[1] then
				u = lo[2] + (hi[2] - lo[2]) * math.log(a / lo[1]) / math.log(hi[1] / lo[1])
				break
			end
		end
	end
	u = math.min(u, 30)
	u = math.floor(u * 10 + 1e-6) / 10
	return (r < 0) and -u or u
end

-- "+23.9", or nil when the value is unknown or does not match the game's
-- own whole number (e.g. the relation changed since the last reading).
local function decimalRelation(factionid)
	local r = relations[factionid]
	if not r then
		return nil
	end
	local u = uiRelation(r)
	local whole = (u < 0) and math.ceil(u) or math.floor(u)
	if whole ~= GetUIRelation(factionid) then
		requestRelations()
		return nil
	end
	if u == 0 then
		return "+0"
	end
	return string.format("%+.1f", u)
end

-- Wraps a relation text function "Ally (+23)" so it shows "Ally (+23.9)".
local function withDecimals(textfn, factionid)
	return function (...)
		local text = textfn(...)
		if S.enabled and S.relation_decimals and type(text) == "string" then
			local d = decimalRelation(factionid)
			if d then
				text = string.gsub(text, "%(([%+%-]%d+)%)%s*$", "(" .. d .. ")")
			end
		end
		return text
	end
end

local function decimalsInFactionList(frame)
	for _, ftable in ipairs(frame.content or {}) do
		if type(ftable) == "table" and type(ftable.rows) == "table" then
			for _, row in ipairs(ftable.rows) do
				local rowdata = row.rowdata
				if type(rowdata) == "table" and rowdata[1] == "faction" and type(rowdata[2]) == "table" and rowdata[2].id then
					local cell = row[4]
					if cell and cell.type == "icon" and type(cell.properties.text) == "table" and type(cell.properties.text.text) == "function" then
						cell.properties.text.text = withDecimals(cell.properties.text.text, rowdata[2].id)
					end
				end
			end
		end
	end
end

local function decimalsInFactionDetails(menu, tables)
	local entry = menu.factionData and menu.factionData.curEntry
	local id = type(entry) == "table" and entry.id
	if not id then
		return
	end
	local label = ReadText(1001, 7749)
	for _, ftable in ipairs(tables) do
		for _, row in ipairs(ftable.rows or {}) do
			local first, second = row[1], row[2]
			if first and first.type == "text" and first.properties.text == label and second and second.type == "text" and type(second.properties.text) == "function" then
				second.properties.text = withDecimals(second.properties.text, id)
			end
		end
	end
end

local function patchFactionDetails(menu)
	local original = menu.createFactionDetailsContext
	if type(original) ~= "function" then
		return
	end
	menu.createFactionDetailsContext = function (frame, ...)
		if not (S.enabled and S.relation_decimals and type(frame) == "table") then
			return original(frame, ...)
		end
		local tables, results = U.withCapturedTables(frame, nil, original, ...)
		local ok, err = pcall(decimalsInFactionDetails, menu, tables)
		if not ok then
			U.log(MODULE, "faction details failed: %s", tostring(err))
		end
		return U.unpackResults(results)
	end
end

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
		if S.enabled and S.relation_decimals then
			requestRelations()
			local ok, err = pcall(decimalsInFactionList, frame)
			if not ok then
				U.log(MODULE, "relation decimals failed: %s", tostring(err))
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

---------------------------------------------------------------------------
-- Rank and skill ladders
---------------------------------------------------------------------------

-- From libraries/diplomacy.xml (X4 9.00). Rank = negotiation + espionage
-- experience. Names come from the game's text page 1046, so they follow the
-- game language; a level is only numbered when its name matches the one the
-- game itself gives, so a future change of the ladders shows plain names.
local SKILL_LEVELS = { 0, 10, 20, 50, 100, 200 }	-- Unskilled .. Expert (1046, 6011 + 10 * i)
local RANK_LEVELS = { 0, 20, 50, 100, 200, 400 }	-- Recruit .. Spymaster (1046, 7011 + 10 * i)

local function levelIndex(levels, exp)
	exp = tonumber(exp) or 0
	local idx = 1
	for i, v in ipairs(levels) do
		if exp >= v then
			idx = i
		end
	end
	return idx
end

local function skillName(i)
	return ReadText(1046, 6011 + 10 * (i - 1))
end

local function rankName(i)
	return ReadText(1046, 7011 + 10 * (i - 1))
end

-- "Proficient" -> "Proficient 4/6", if the game's name is the expected one.
local mismatchLogged = false
local function numbered(name, levels, nameOf, exp)
	if type(name) ~= "string" or name == "" or string.find(name, "%d/%d$") then
		return name
	end
	local idx = levelIndex(levels, exp)
	if nameOf(idx) ~= name then
		if not mismatchLogged then
			mismatchLogged = true
			U.log(MODULE, "agent ladder differs from the game (%s at %s), ranks shown unnumbered", tostring(name), tostring(exp))
		end
		return name
	end
	return name .. " " .. idx .. "/" .. #levels
end

local function ladderLines(levels, nameOf, exp, title)
	local idx = levelIndex(levels, exp)
	local lines = { title }
	local hi = U.colorPrefix("text_positive")
	for i, v in ipairs(levels) do
		local line = string.format("%d. %s (%d)", i, nameOf(i), v)
		if i == idx then
			line = hi .. line .. "  <\27X"
		end
		table.insert(lines, line)
	end
	if idx < #levels then
		table.insert(lines, string.format("Next: %s at %d (%d to go)", nameOf(idx + 1), levels[idx + 1], levels[idx + 1] - exp))
	else
		table.insert(lines, "Highest level")
	end
	return table.concat(lines, "\n")
end

local function rankTooltip(neg, esp)
	neg, esp = tonumber(neg) or 0, tonumber(esp) or 0
	local total = neg + esp
	return ladderLines(RANK_LEVELS, rankName, total, string.format("Rank: experience %d (%d + %d)", total, neg, esp))
end

local function skillTooltip(label, exp)
	exp = tonumber(exp) or 0
	return ladderLines(SKILL_LEVELS, skillName, exp, string.format("%s: experience %d", label, exp))
end

-- Numbers the names in the menu's data tables right after menu.getData().
local function numberLadders(menu)
	local seen = {}
	local function patch(e)
		if type(e) ~= "table" or seen[e] then
			return
		end
		seen[e] = true
		if e.exp_negotiation_name then		-- agent
			e.exp_negotiation_name = numbered(e.exp_negotiation_name, SKILL_LEVELS, skillName, e.exp_negotiation)
			e.exp_espionage_name = numbered(e.exp_espionage_name, SKILL_LEVELS, skillName, e.exp_espionage)
			e.rankname = numbered(e.rankname, RANK_LEVELS, rankName, (tonumber(e.exp_negotiation) or 0) + (tonumber(e.exp_espionage) or 0))
		end
		if e.agentexp_negotiation_name then	-- action or event operation
			e.agentexp_negotiation_name = numbered(e.agentexp_negotiation_name, SKILL_LEVELS, skillName, e.agentexp_negotiation)
			e.agentexp_espionage_name = numbered(e.agentexp_espionage_name, SKILL_LEVELS, skillName, e.agentexp_espionage)
			e.agentrankname = numbered(e.agentrankname, RANK_LEVELS, rankName, (tonumber(e.agentexp_negotiation) or 0) + (tonumber(e.agentexp_espionage) or 0))
		end
		if e.agentexpname and e.agentexp then	-- action: recommended experience
			e.agentexpname = numbered(e.agentexpname, SKILL_LEVELS, skillName, e.agentexp)
		end
	end
	local function walk(list, depth)
		if type(list) ~= "table" then
			return
		end
		for _, v in pairs(list) do
			if type(v) == "table" then
				patch(v)
				if depth > 0 then
					walk(v, depth - 1)
				end
			end
		end
	end
	walk(menu.agents, 0)
	walk(menu.actions, 1)
	walk(menu.actionoperations, 1)
	walk(menu.eventoperations, 0)
end

local function textOfCell(cell)
	if cell and cell.type == "text" and type(cell.properties.text) == "string" then
		return cell.properties.text
	end
end

-- Agent list: the whole rank ladder and the two skills in the row's mouse-over.
local function agentListTooltips(menu, tables)
	for _, ftable in ipairs(tables) do
		for _, row in ipairs(ftable.rows or {}) do
			local rd = row.rowdata
			if type(rd) == "table" and rd.type == "agent" and row[1] then
				local agent = menu.agents and menu.agents[rd.id]
				if agent then
					row[1].properties.mouseOverText = rankTooltip(agent.exp_negotiation, agent.exp_espionage)
						.. "\n\n" .. ReadText(1001, 12820) .. ": " .. tostring(agent.exp_negotiation_name) .. " (" .. tostring(agent.exp_negotiation) .. ")"
						.. "\n" .. ReadText(1001, 12821) .. ": " .. tostring(agent.exp_espionage_name) .. " (" .. tostring(agent.exp_espionage) .. ")"
				end
			end
		end
	end
end

-- Agent details: ladders in the mouse-over of Rank, Negotiation and Espionage.
local function agentDetailsTooltips(menu, tables)
	local agent = menu.agents and menu.contextMenuData and menu.agents[menu.contextMenuData.id]
	if not agent then
		return
	end
	local labels = {
		[ReadText(1001, 12819)] = function () return rankTooltip(agent.exp_negotiation, agent.exp_espionage) end,
		[ReadText(1001, 12820)] = function () return skillTooltip(ReadText(1001, 12820), agent.exp_negotiation) end,
		[ReadText(1001, 12821)] = function () return skillTooltip(ReadText(1001, 12821), agent.exp_espionage) end,
	}
	for _, ftable in ipairs(tables) do
		for _, row in ipairs(ftable.rows or {}) do
			local label = textOfCell(row[2])
			local tip = label and labels[label]
			if tip and row[3] and row[3].type == "text" then
				local text = tip()
				row[2].properties.mouseOverText = text
				row[3].properties.mouseOverText = text
			end
		end
	end
end

-- Agent list: the game draws the status ("Idle") as a text cell at the top
-- right of each agent row and leaves the second line empty. While the list is
-- built, that cell is created instead as an invisible icon holding the status
-- on the first line and the rank ("Handler 5/6") on the second, aligned with
-- the name and ship lines of the row.
local function hookStatusCell(menu, row, agent)
	local cell = row[2]
	if not (cell and agent and type(agent.rankname) == "string" and agent.rankname ~= "") then
		return
	end
	rawset(cell, "createText", function (self, text, props)
		rawset(self, "createText", nil)
		local icon = row[1] and (row[1].type == "icon") and row[1].properties or nil
		if not (icon and type(icon.text) == "table" and type(icon.text2) == "table") then
			return self:createText(text, props)
		end
		props = props or {}
		self:createIcon("solid", {
			color = Color["icon_hidden"],
			height = icon.height,
			scaling = icon.scaling,
		}):setText(text, {
			halign = "right",
			font = props.font,
			fontsize = props.fontsize,
			y = icon.text.y,
		}):setText2(agent.rankname, {
			halign = "right",
			color = Color["text_lowlight"],
			y = icon.text2.y,
		})
		return self
	end)
end

local function withAgentRows(menu, frame, fn, ...)
	local hooked = {}
	local prev = rawget(frame, "addTable")
	local orig = frame.addTable
	rawset(frame, "addTable", function (self, ...)
		local t = orig(self, ...)
		local origAddRow = t.addRow
		rawset(t, "addRow", function (tt, rowdata, ...)
			local row = origAddRow(tt, rowdata, ...)
			if type(rowdata) == "table" and rowdata.type == "agent" and menu.agents then
				pcall(hookStatusCell, menu, row, menu.agents[rowdata.id])
			end
			return row
		end)
		table.insert(hooked, t)
		return t
	end)
	local results = { pcall(fn, frame, ...) }
	rawset(frame, "addTable", prev)
	for _, t in ipairs(hooked) do
		rawset(t, "addRow", nil)
	end
	if not results[1] then
		error(results[2], 0)
	end
	return hooked, results
end

local function patchAgentList(menu)
	local original = menu.createAgents
	if type(original) ~= "function" then
		U.log(MODULE, "menu.createAgents missing (game version changed?), agent list unchanged")
		return
	end
	menu.createAgents = function (frame, ...)
		if not (S.rank_ladder and type(frame) == "table") then
			return original(frame, ...)
		end
		local tables, results = withAgentRows(menu, frame, original, ...)
		local ok, err = pcall(agentListTooltips, menu, tables)
		if not ok then
			U.log(MODULE, "agent list tooltips failed: %s", tostring(err))
		end
		return U.unpackResults(results)
	end
end

-- Agent choice in actions and events: the game asks for the status without
-- timer only for those dropdowns; the rank goes in front of it there.
local function patchAgentStatus(menu)
	local original = menu.getAgentStatus
	if type(original) ~= "function" then
		return
	end
	menu.getAgentStatus = function (agentindex, notimer, ...)
		local status = original(agentindex, notimer, ...)
		if notimer and S.rank_ladder and type(status) == "string" then
			local agent = menu.agents and menu.agents[agentindex]
			if agent and type(agent.rankname) == "string" and agent.rankname ~= "" then
				return agent.rankname .. " \194\183 " .. status
			end
		end
		return status
	end
end

local function wrapWithTooltips(menu, name, decorateFn)
	local original = menu[name]
	if type(original) ~= "function" then
		U.log(MODULE, "menu.%s missing (game version changed?), no rank tooltips there", name)
		return
	end
	menu[name] = function (frame, ...)
		if not (S.rank_ladder and type(frame) == "table") then
			return original(frame, ...)
		end
		local tables, results = U.withCapturedTables(frame, nil, original, ...)
		local ok, err = pcall(decorateFn, menu, tables)
		if not ok then
			U.log(MODULE, "%s tooltips failed: %s", name, tostring(err))
		end
		return U.unpackResults(results)
	end
end

local function patchLadders(menu)
	local getData = menu.getData
	if type(getData) ~= "function" then
		U.log(MODULE, "menu.getData missing (game version changed?), agent ranks unnumbered")
		return
	end
	menu.getData = function (...)
		local results = { pcall(getData, ...) }
		if not results[1] then
			error(results[2], 0)
		end
		if S.rank_ladder then
			local ok, err = pcall(numberLadders, menu)
			if not ok then
				U.log(MODULE, "rank numbering failed: %s", tostring(err))
			end
		end
		return U.unpackResults(results)
	end
	patchAgentList(menu)
	patchAgentStatus(menu)
	wrapWithTooltips(menu, "createAgentDetailsContext", agentDetailsTooltips)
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
	patchLadders(menu)
	if type(menu.createFactions) == "function" then
		patchFactionList(menu)
		patchFactionDetails(menu)
	else
		U.log(MODULE, "menu.createFactions missing (game version changed?), faction list unchanged")
	end
	U.debugLog(MODULE, "loaded")
end

init()
