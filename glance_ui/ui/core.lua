-- Glance UI: shared helpers for all modules.

GlanceUI = GlanceUI or {}
local U = GlanceUI

local ffi = require("ffi")
local C = ffi.C

U.name = "GlanceUI"
U.settings = U.settings or {}

---------------------------------------------------------------------------
-- Settings store
--
-- ui/settings.lua holds the defaults. Changes made in the in-game
-- Extension Options page (md/glance_ui_options.xml, needs SirNukes Mod
-- Support APIs) arrive here as "module.key=value" events and are saved in
-- __GLANCEUI_SETTINGS, a UI saved variable stored in the player profile
-- (uidata.xml): they apply to every savegame and to the main menu, and
-- override settings.lua. Modules read their settings table on every use, so
-- changes take effect immediately.
---------------------------------------------------------------------------

local function deepcopy(t)
	if type(t) ~= "table" then
		return t
	end
	local copy = {}
	for k, v in pairs(t) do
		copy[k] = deepcopy(v)
	end
	return copy
end

U.defaults = deepcopy(U.settings)
__GLANCEUI_SETTINGS = (type(__GLANCEUI_SETTINGS) == "table") and __GLANCEUI_SETTINGS or {}

-- Converts an incoming value to the type of the default it replaces.
local function coerce(default, value)
	if type(default) == "boolean" then
		return (value == true) or (value == 1) or (value == "1") or (value == "true")
	elseif type(default) == "number" then
		return tonumber(value) or default
	end
	return tostring(value)
end

-- Splits "module.key" into module, key ("debug" has no module).
-- Accepts "module.key" and "module__key" (the options page uses the latter).
local function splitKey(fullkey)
	local module, key = string.match(fullkey, "^([%w_]+)%.([%w_]+)$")
	if not module then
		module, key = string.match(fullkey, "^(.-)__([%w_]+)$")
	end
	if module and (module ~= "") then
		return module, key
	end
	return nil, fullkey
end

-- canonical form used for the profile: "module.key"
local function canonicalKey(module, key)
	return module and (module .. "." .. key) or key
end

-- Allowed values for text settings; colour settings must name an existing colour.
U.choices = {
	["shield_hull_readout.display_mode"] = { single = true, both = true },
	["shield_hull_readout.both_order"] = { hull_first = true, shield_first = true },
	["shield_hull_readout.color_style"] = { steps = true, gradient = true },
	["compact_save_list.indicator"] = { letter = true, icon = true, color = true },
	["compact_save_list.position"] = { date = true, name = true },
}

local function isAllowed(module, key, value)
	local allowed = U.choices[module and (module .. "." .. key) or key]
	if allowed then
		return allowed[value] == true
	end
	if (type(value) == "string") and string.find(key, "color$") then
		return (Color ~= nil) and (Color[value] ~= nil)
	end
	return true
end

local function defaultFor(module, key)
	if module then
		return type(U.defaults[module]) == "table" and U.defaults[module][key] or nil
	end
	return U.defaults[key]
end

local function apply(module, key, value)
	if module then
		U.settings[module] = U.settings[module] or {}
		U.settings[module][key] = value
	else
		U.settings[key] = value
	end
end

-- Flat copy of the current settings for the options page: booleans as 0/1.
function U.flatSettings()
	local flat = {}
	for k, v in pairs(U.settings) do
		if type(v) == "table" then
			for key, value in pairs(v) do
				flat[k .. "__" .. key] = (type(value) == "boolean") and (value and 1 or 0) or value
			end
		else
			flat[k] = (type(v) == "boolean") and (v and 1 or 0) or v
		end
	end
	return flat
end

-- Publishes the current settings to the player blackboard, where the options page reads them.
function U.syncToMD()
	local ok, playerid = pcall(function () return ConvertStringTo64Bit(tostring(C.GetPlayerID())) end)
	if ok and playerid and (playerid ~= 0) then
		SetNPCBlackboard(playerid, "$GlanceUI_Settings", U.flatSettings())
	end
end

-- Changes one setting ("module.key" or a top-level key) and saves it to the profile.
function U.set(fullkey, value)
	local module, key = splitKey(fullkey)
	local default = defaultFor(module, key)
	if default == nil then
		U.log("Settings", "unknown setting '%s' ignored", tostring(fullkey))
		return
	end
	value = coerce(default, value)
	if not isAllowed(module, key, value) then
		U.log("Settings", "invalid value '%s' for '%s' ignored", tostring(value), tostring(fullkey))
		return
	end
	apply(module, key, value)
	__GLANCEUI_SETTINGS[canonicalKey(module, key)] = value
	U.syncToMD()
end

-- Back to the values in settings.lua.
function U.resetSettings()
	-- modules keep references to their settings tables: update them in place
	for k, v in pairs(U.defaults) do
		if (type(v) == "table") and (type(U.settings[k]) == "table") then
			for key, value in pairs(v) do
				U.settings[k][key] = deepcopy(value)
			end
		else
			U.settings[k] = deepcopy(v)
		end
	end
	__GLANCEUI_SETTINGS = {}
	U.syncToMD()
end

-- apply saved profile values on load (unknown keys from older versions are dropped)
for fullkey, value in pairs(__GLANCEUI_SETTINGS) do
	local module, key = splitKey(fullkey)
	local default = defaultFor(module, key)
	local coerced = (default ~= nil) and coerce(default, value) or nil
	if (default ~= nil) and isAllowed(module, key, coerced) then
		apply(module, key, coerced)
	else
		__GLANCEUI_SETTINGS[fullkey] = nil
	end
end

-- events from the options page: "module.key=value", sync request, reset
RegisterEvent("GlanceUI.Set", function (_, param)
	local fullkey, value = string.match(tostring(param), "^([%w_%.]+)=(.*)$")	-- "module__key=value"
	if fullkey then
		U.set(fullkey, value)
	end
end)
RegisterEvent("GlanceUI.Sync", function () U.syncToMD() end)
RegisterEvent("GlanceUI.Reset", function () U.resetSettings() end)

function U.log(module, fmt, ...)
	DebugError(string.format("%s/%s: %s", U.name, module, string.format(fmt, ...)))
end

function U.debugLog(module, fmt, ...)
	if U.settings.debug then
		U.log(module, fmt, ...)
	end
end

-- Returns a module's settings, filling missing values from `defaults`.
function U.moduleSettings(module, defaults)
	local s = U.settings[module]
	if type(s) ~= "table" then
		s = {}
		U.settings[module] = s
	end
	U.defaults[module] = U.defaults[module] or {}
	for key, value in pairs(defaults) do
		if s[key] == nil then
			s[key] = value
		end
		if U.defaults[module][key] == nil then
			U.defaults[module][key] = value
		end
	end
	return s
end

function U.findMenu(name)
	local list = rawget(_G, "Menus")
	if type(list) ~= "table" then
		return nil
	end
	for _, m in ipairs(list) do
		if type(m) == "table" and m.name == name then
			return m
		end
	end
	return nil
end

-- Text colour escape for an X4 colour ID, or "" if the ID is unknown.
function U.colorPrefix(key)
	local c = Color and Color[key]
	if c then
		return Helper.convertColorToText(c)
	end
	return ""
end

-- unpack() that keeps trailing nils of a pcall result table.
function U.unpackResults(results)
	return unpack(results, 2, table.maxn(results))
end

---------------------------------------------------------------------------
-- Shared helpers for modules that decorate map tables
---------------------------------------------------------------------------

-- "12,500"
function U.formatAmount(n)
	n = math.floor(tonumber(n) or 0)
	local formatted = tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if formatted:sub(1, 1) == "," then
		formatted = formatted:sub(2)
	end
	return formatted
end

-- Calls fn(frame, ...) and returns the tables it created in `frame`
-- (optionally only those accepted by filter(numcols, properties)), plus the
-- pcall result table of fn.
function U.withCapturedTables(frame, filter, fn, ...)
	local captured = {}
	local prev = rawget(frame, "addTable")
	local orig = frame.addTable
	rawset(frame, "addTable", function (self, numcols, properties, ...)
		local t = orig(self, numcols, properties, ...)
		if (not filter) or filter(numcols, properties) then
			table.insert(captured, t)
		end
		return t
	end)
	local results = { pcall(fn, frame, ...) }
	rawset(frame, "addTable", prev)
	if not results[1] then
		error(results[2], 0)
	end
	return captured, results
end

-- Adds a line to a cell's static mouse-over text (dynamic tooltips are left alone).
function U.appendMouseOver(cell, line)
	local current = cell.properties.mouseOverText
	if type(current) == "function" then
		return
	end
	if (type(current) ~= "string") or (current == "") then
		cell.properties.mouseOverText = line
	else
		cell.properties.mouseOverText = current .. "\n" .. line
	end
end

-- Adds a line to the tooltips of a Property Owned row: name cell and order
-- icons (the docked icon keeps its own tooltip).
function U.appendRowMouseOver(row, numcolumns, line)
	for col = 2, numcolumns do
		local cell = row[col]
		if cell and cell.colspan and cell.colspan > 0 then
			if ((col == 2) and ((cell.type == "text") or (cell.type == "icon")))
				or ((col > 2) and (cell.type == "icon") and (cell.properties.icon ~= "order_dockat")) then
				U.appendMouseOver(cell, line)
			end
		end
	end
end

-- Order definition IDs of a ship's queue, indexed like GetOrderParams(ship, i).
function U.orderIds(ship64)
	local ids = {}
	local n = tonumber(C.GetNumOrders(ship64)) or 0
	if n == 0 then
		return ids
	end
	local buf = ffi.new("Order2[?]", n)
	n = tonumber(C.GetOrders2(buf, n, ship64)) or 0
	for i = 0, n - 1 do
		ids[i + 1] = ffi.string(buf[i].orderdef)
	end
	return ids
end

-- Order definition ID of a ship's default behaviour, or nil.
function U.defaultOrderId(ship64)
	local buf = ffi.new("Order")
	if C.GetDefaultOrder(buf, ship64) then
		return ffi.string(buf.orderdef)
	end
	return nil
end

-- Index of the order the ship is executing (1-based), at least 1.
function U.currentOrderIdx(ship64)
	return math.max(1, tonumber(C.GetOrderQueueCurrentIdx(ship64)) or 1)
end

-- Rows of the Property Owned table that show a ship: yields row, ship64.
function U.propertyShipRows(ftable)
	local rows = ftable.rows or {}
	local i = 0
	return function ()
		while true do
			i = i + 1
			local row = rows[i]
			if not row then
				return nil
			end
			local rowdata = row.rowdata
			if (type(rowdata) == "table") and (rowdata[1] == "property") and rowdata[2] then
				local ship64 = ConvertStringTo64Bit(tostring(rowdata[2]))
				if C.IsComponentClass(ship64, "ship") then
					return row, ship64
				end
			end
		end
	end
end

-- Order rows of the order queue table: yields row, orderidx, namecell.
function U.orderQueueRows(ftable)
	local rows = ftable.rows or {}
	local i = 0
	return function ()
		while true do
			i = i + 1
			local row = rows[i]
			if not row then
				return nil
			end
			local rowdata = row.rowdata
			if (type(rowdata) == "table") and (#rowdata == 1) and (type(rowdata[1]) == "number") then
				-- name cell: column 2, or column 4 when the queue is a loop
				local namecell
				if row[2] and (row[2].type == "text") then
					namecell = row[2]
				elseif row[4] and (row[4].type == "text") then
					namecell = row[4]
				end
				if namecell and (type(namecell.properties.text) == "string") then
					return row, rowdata[1], namecell
				end
			end
		end
	end
end

-- Calls fn(frame, ...) (menu.createOrderQueue) and adds a full-width info row
-- right under every order row for which lineFor(orderidx) returns a text.
-- Rows are inserted while the game builds the table (just before the next row
-- it adds), so every row index the game records stays correct.
function U.withOrderInfoRows(frame, lineFor, fn, ...)
	local hooked = {}
	local prev = rawget(frame, "addTable")
	local orig = frame.addTable
	rawset(frame, "addTable", function (self, numcols, properties, ...)
		local t = orig(self, numcols, properties, ...)
		local origAddRow = t.addRow
		local entry = { t = t }
		entry.flush = function (tt)
			local text = entry.pending
			if text then
				entry.pending = nil
				local row = origAddRow(tt, false, { interactive = false })
				row[2]:setColSpan(tt.numcolumns - 1):createText(text, { x = Helper.standardTextOffsetx })
			end
		end
		rawset(t, "addRow", function (tt, rowdata, ...)
			entry.flush(tt)
			local row = origAddRow(tt, rowdata, ...)
			if (type(rowdata) == "table") and (#rowdata == 1) and (type(rowdata[1]) == "number") then
				local ok, text = pcall(lineFor, rowdata[1])
				if ok and text then
					entry.pending = text
				end
			end
			return row
		end)
		table.insert(hooked, entry)
		return t
	end)
	local results = { pcall(fn, frame, ...) }
	rawset(frame, "addTable", prev)
	for _, entry in ipairs(hooked) do
		pcall(entry.flush, entry.t)		-- last order row of the table
		rawset(entry.t, "addRow", nil)
	end
	if not results[1] then
		error(results[2], 0)
	end
	return results
end

-- All subordinates (recursively) of a commander, as 64-bit ids. `subordinates`
-- is menu.infoTableData[instance].subordinates, keyed by tostring(component).
function U.collectSubordinates(subordinates, key, out, seen)
	out = out or {}
	seen = seen or { [key] = true }
	local list = subordinates and subordinates[key]
	if type(list) ~= "table" then
		return out
	end
	for _, entry in ipairs(list) do
		if entry.component then
			local subkey = tostring(entry.component)
			if not seen[subkey] then
				seen[subkey] = true
				table.insert(out, ConvertStringTo64Bit(subkey))
				U.collectSubordinates(subordinates, subkey, out, seen)
			end
		end
	end
	return out
end

-- Puts `prefix` in front of the name shown by a Property Owned name cell,
-- after any indentation spaces of subordinate rows.
function U.prefixNameCell(cell, prefix)
	if not cell then
		return
	end
	local props
	if cell.type == "text" then
		props = cell.properties
	elseif cell.type == "icon" then
		props = cell.properties.text
	end
	if props and (type(props.text) == "string") then
		local indent, rest = string.match(props.text, "^( *)(.*)$")
		props.text = (indent or "") .. prefix .. (rest or props.text)
	end
end
