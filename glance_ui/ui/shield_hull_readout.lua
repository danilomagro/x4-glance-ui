-- Glance UI module: Shield & Hull Readout (X4: Foundations 9.00)
-- Settings: ui/settings.lua, section "shield_hull_readout".
--
-- Adds a narrow readout to the right of the shield/hull bar in the map's
-- Property Owned list. The panel is widened by the readout column, so vanilla
-- columns keep their original widths.
--
-- Colours (numbers use the colours of their bars: blue shield, white hull):
--   faded           undamaged (100)
--   blue / orange   shield down (orange at 25% or less; gradient style: blends)
--   orange / red    hull damaged (red below 50%; gradient style: blends)
--   blinking red    under attack: shield or hull dropped in the last few seconds
--                   (alternating with the number's own colour)
--                   (with two numbers, only the one that dropped blinks)
--
-- Collapsed fleets and stations show the worst value among the commander and
-- all of its subordinates, so a ship under attack inside a closed group is
-- still visible.
--
-- How it works: menu.createPropertyOwned (menu_map.lua) builds the table with
-- 5 + maxIcons columns, the last one holding the shield/hull bar. We wrap it,
-- create the table with one more column, then walk the finished rows:
--   * a row whose last vanilla column is a shield/hull bar gets a live text
--     cell in the new column;
--   * a row whose wide cell (section header, module row, ...) ends at the old
--     last column gets its colspan extended by one, so the layout stays clean.
-- Only the Property Owned table is touched; the Object List is left alone.

local ffi = require("ffi")
local C = ffi.C

local U = GlanceUI
local MODULE = "ShieldHullReadout"
if type(U) ~= "table" or type(U.moduleSettings) ~= "function" then
	DebugError("GlanceUI/" .. MODULE .. ": core.lua not loaded, module inactive")
	return
end

---------------------------------------------------------------------------
-- Settings (see ui/settings.lua)
---------------------------------------------------------------------------

local S = U.moduleSettings("shield_hull_readout", {
	enabled = true,
	display_mode = "single",
	both_order = "hull_first",
	color_style = "gradient",
	attack_window = 12,
	group_summary = true,
	font_size = 7,
})

-- settings are read on every use, so changes from the options page apply immediately
local function bothMode()
	return S.display_mode == "both"
end
local function attackWindow()
	return tonumber(S.attack_window) or 12		-- seconds "under attack" after the last drop
end
local function readoutFontSize()
	return tonumber(S.font_size) or 7
end

local STALE_SAMPLE = 3			-- seconds; older samples are re-baselined (map was closed)
local BLINK_PERIOD = 1.0		-- seconds for a full on/off blink cycle
local HISTORY_TTL = 300			-- seconds before an unused history entry is forgotten
local READOUT_OFFSET_X = 1		-- left padding (unscaled)
local READOUT_PAD_RIGHT = 3		-- right padding (unscaled)
local WIDTH_SAFETY = 1.25		-- text width safety factor, avoids truncation
local FALLBACK_WIDTH = 36

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local findMenu = U.findMenu
local colorPrefix = U.colorPrefix

local function logError(fmt, ...)
	U.log(MODULE, fmt, ...)
end

local function now()
	return getElapsedTime()
end

local function readoutWidth()
	local ok, width = pcall(function ()
		local font = Helper.standardFont
		local sample = bothMode() and "100 100" or "100"
		local textwidth = C.GetTextWidth(sample, font, Helper.scaleFont(font, readoutFontSize()))
		return math.ceil(textwidth * WIDTH_SAFETY + Helper.scaleX(READOUT_OFFSET_X + READOUT_PAD_RIGHT))
	end)
	if ok and type(width) == "number" and width > 0 then
		return width
	end
	return Helper.scaleX(FALLBACK_WIDTH)
end

local function toPercent(value)
	if type(value) == "function" then
		value = value()
	end
	value = tonumber(value) or 0
	return math.floor(value + 0.5)
end

---------------------------------------------------------------------------
-- Status and attack tracking
---------------------------------------------------------------------------

-- history[key] = { shield, hull, sampled, hit, shieldhit, hullhit }
local history = {}

local function recent(t, hit)
	return (hit ~= nil) and ((t - hit) <= attackWindow())
end

-- Records a sample. Returns three booleans: under attack (shield or hull
-- dropped recently), shield dropped recently, hull dropped recently.
local function trackAttack(key, shield, hull)
	if not key then
		return false, false, false
	end
	local t = now()
	local h = history[key]
	if h and (t - h.sampled) <= STALE_SAMPLE then
		if shield < h.shield then
			h.shieldhit, h.hit = t, t
		end
		if hull < h.hull then
			h.hullhit, h.hit = t, t
		end
	elseif not h then
		h = {}
		history[key] = h
	end
	h.shield, h.hull, h.sampled = shield, hull, t
	return recent(t, h.hit), recent(t, h.shieldhit), recent(t, h.hullhit)
end

local function pruneHistory()
	local t = now()
	for key, h in pairs(history) do
		if (t - h.sampled) > HISTORY_TTL then
			history[key] = nil
		end
	end
end

local function hasShieldGenerator(object64)
	local ok, shieldmax = pcall(GetComponentData, object64, "shieldmax")
	return not (ok and tonumber(shieldmax) == 0)
end

-- Live status of one object. Returns nil if the object is gone.
local function objectStatus(object64, hasshield)
	if not IsComponentOperational(object64) then
		return nil
	end
	local shield, hull = GetComponentData(object64, "shieldpercent", "hullpercent")
	shield, hull = toPercent(shield), toPercent(hull)
	local attacked, shieldhit, hullhit = trackAttack(tostring(object64), shield, hull)
	return {
		shield = shield,
		hull = hull,
		hasshield = hasshield,
		attacked = attacked,
		shieldhit = shieldhit,
		hullhit = hullhit,
	}
end

-- Lower score = worse. Under attack beats everything, hull damage beats shield damage.
local function statusScore(s)
	local score
	if s.hull < 100 then
		score = s.hull
	elseif s.hasshield then
		score = 100 + s.shield
	else
		score = 200
	end
	if s.attacked then
		score = score - 1000
	end
	return score
end

-- Text colour escape for an X4 colour ID at reduced opacity (0..1).
local function fadedPrefix(key, factor)
	local c = Color and Color[key]
	if not c then
		return colorPrefix("text_inactive")
	end
	return Helper.convertColorToText({ r = c.r, g = c.g, b = c.b, a = (c.a or 100) * factor })
end

-- hull values this low already look red: they blink against grey instead
local function hullRedBelow()
	return (S.color_style == "steps") and 50 or 35
end
local BAR_DIM = 0.6		-- opacity of the bar colours while a value is at 100%

-- Colour tables: percentage 0..100 -> text colour escape, one table for the
-- shield and one for the hull. They are built once for the current colour
-- style and rebuilt only when the style changes, so every visible number
-- costs a single table lookup per frame (no colour maths while rendering).
--   steps:    fixed colours with thresholds (shield orange at 25% or less,
--             hull orange below 100%, red below 50%)
--   gradient: colours blend continuously (shield blue -> orange from 35% to 20%,
--             hull white-orange -> orange at 50% -> red at 10%)
-- In both styles 100% uses the bar colour, faded.

local function rgba(key)
	local c = Color and Color[key]
	if not c then
		return nil
	end
	return { r = c.r or 255, g = c.g or 255, b = c.b or 255, a = c.a or 100 }
end

local function round(x)
	return math.floor(x + 0.5)
end

local function lerp(c1, c2, t)
	return {
		r = round(c1.r + (c2.r - c1.r) * t),
		g = round(c1.g + (c2.g - c1.g) * t),
		b = round(c1.b + (c2.b - c1.b) * t),
		a = c1.a + (c2.a - c1.a) * t,
	}
end

-- knots: { {pct, colour}, ... } in descending pct order
local function gradientAt(knots, pct)
	for i = 1, #knots - 1 do
		local hi, lo = knots[i], knots[i + 1]
		if pct >= lo[1] then
			return lerp(hi[2], lo[2], (hi[1] - pct) / (hi[1] - lo[1]))
		end
	end
	return knots[#knots][2]
end

local palette = { style = nil }

local function buildPalette(style)
	local shield, hull = {}, {}
	local done = false
	if style == "gradient" then
		local blue, white = rgba("shieldhullbar_shield"), rgba("shieldhullbar_hull")
		local orange, red = rgba("text_warning"), rgba("text_error")
		if blue and white and orange and red then
			local shieldknots = { { 99, blue }, { 35, blue }, { 20, orange } }
			local hullknots = { { 99, lerp(white, orange, 0.4) }, { 50, orange }, { 10, red } }
			for pct = 0, 99 do
				shield[pct] = Helper.convertColorToText(gradientAt(shieldknots, pct))
				hull[pct] = Helper.convertColorToText(gradientAt(hullknots, pct))
			end
			done = true
		end
	end
	if not done then
		local warn, err, blue = colorPrefix("text_warning"), colorPrefix("text_error"), colorPrefix("shieldhullbar_shield")
		for pct = 0, 99 do
			shield[pct] = (pct <= 25) and warn or blue
			hull[pct] = (pct < 50) and err or warn
		end
	end
	shield[100] = fadedPrefix("shieldhullbar_shield", BAR_DIM)
	hull[100] = fadedPrefix("shieldhullbar_hull", BAR_DIM)
	palette.shield, palette.hull = shield, hull
	palette.blinkon = colorPrefix("text_error")
	palette.blinkoff = colorPrefix("text_inactive")
end

local function currentPalette()
	local style = S.color_style
	if palette.style ~= style then
		palette.style = style
		buildPalette(style)
	end
	return palette
end

local function clampPct(v)
	if v < 0 then
		return 0
	elseif v > 100 then
		return 100
	end
	return v
end

local function formatStatus(s)
	-- Numbers keep the colours of the bars they belong to (blue shield, white
	-- hull), faded at 100%, so the colour alone tells what a number is, in
	-- both display modes. Damage shifts them towards orange/red.
	local p = currentPalette()
	local shieldcolor = p.shield[clampPct(s.shield)] or ""
	local hullcolor = p.hull[clampPct(s.hull)] or ""

	if s.attacked and ((now() % BLINK_PERIOD) < (BLINK_PERIOD / 2)) then
		-- blink between red and the number's own colour; a hull that is
		-- already red alternates with grey instead, so the blink stays visible
		local hullon = (s.hull < hullRedBelow()) and p.blinkoff or p.blinkon
		if bothMode() then
			-- two numbers: only the one that is dropping blinks
			if s.shieldhit then
				shieldcolor = p.blinkon
			end
			if s.hullhit then
				hullcolor = hullon
			end
		else
			shieldcolor, hullcolor = p.blinkon, hullon
		end
	end

	if bothMode() then
		-- default "hull_first": the number that matters most (hull damage does
		-- not regenerate) is read first; "shield_first" follows the bar order
		local hulltext = hullcolor .. s.hull .. "\27X"
		if not s.hasshield then
			return hulltext
		end
		local shieldtext = shieldcolor .. s.shield .. "\27X"
		if S.both_order == "shield_first" then
			return shieldtext .. " " .. hulltext
		end
		return hulltext .. " " .. shieldtext
	end
	-- single number: hull damage wins (shields regenerate, hull does not)
	if s.hull < 100 or not s.hasshield then
		return hullcolor .. s.hull .. "\27X"
	end
	return shieldcolor .. s.shield .. "\27X"
end

-- Mouse-over for a single object row: "Hull 80% · Shield 60%" (+ under attack).
local function makeObjectMouseOver(object64)
	local hasshield = hasShieldGenerator(object64)
	return function ()
		local ok, result = pcall(function ()
			if not IsComponentOperational(object64) then
				return ""
			end
			local shield, hull = GetComponentData(object64, "shieldpercent", "hullpercent")
			local text = "Hull " .. toPercent(hull) .. "%"
			if hasshield then
				text = text .. " · Shield " .. toPercent(shield) .. "%"
			end
			local h = history[tostring(object64)]
			if h and h.hit and ((now() - h.hit) <= attackWindow()) then
				text = text .. "\n" .. colorPrefix("text_error") .. "Under attack\27X"
			end
			return text
		end)
		return ok and result or ""
	end
end

-- Readout for a single object row.
local function makeObjectReadout(object64)
	local hasshield = hasShieldGenerator(object64)
	return U.prof("readout", function ()
		local ok, result = pcall(function ()
			local s = objectStatus(object64, hasshield)
			return s and formatStatus(s) or ""
		end)
		return ok and result or ""
	end)
end

-- Readout for rows without a known object (e.g. station modules): reuse the bar's sources.
local function makeBarReadout(shieldsource, hullsource)
	return U.prof("readout", function ()
		local ok, result = pcall(function ()
			return formatStatus({ shield = toPercent(shieldsource), hull = toPercent(hullsource), hasshield = true, attacked = false })
		end)
		return ok and result or ""
	end)
end

-- Readout for a collapsed commander: worst of itself and all subordinates.
local function makeGroupReadout(members)
	local shieldinfo = {}
	for i, object64 in ipairs(members) do
		shieldinfo[i] = hasShieldGenerator(object64)
	end
	return U.prof("readout.group", function ()
		local ok, result = pcall(function ()
			local worst, worstscore
			for i, object64 in ipairs(members) do
				local s = objectStatus(object64, shieldinfo[i])
				if s then
					local score = statusScore(s)
					if (not worstscore) or (score < worstscore) then
						worst, worstscore = s, score
					end
				end
			end
			return worst and formatStatus(worst) or ""
		end)
		return ok and result or ""
	end)
end

---------------------------------------------------------------------------
-- Table decoration
---------------------------------------------------------------------------

-- Returns the cell that covers column `col` in `row` (handles colspans).
local function coveringCell(row, col)
	for c = col, 1, -1 do
		local cell = row[c]
		if cell and cell.colspan and cell.colspan > 0 then
			if c + cell.colspan - 1 >= col then
				return cell
			end
			return nil
		end
	end
	return nil
end

local function decorateRows(menu, instance, ftable, lastcol)
	pruneHistory()

	local newcol = lastcol + 1
	local barlineheight = Helper.scaleY(Helper.standardTextHeight)
	local infodata = menu.infoTableData and menu.infoTableData[instance]
	local subordinates = infodata and infodata.subordinates or {}

	for _, row in ipairs(ftable.rows or {}) do
		local extra = row[newcol]
		if extra and extra.type == "cell" and extra.colspan == 1 then
			local owner = coveringCell(row, lastcol)
			if owner then
				if owner.type == "shieldhullbar" and owner.index == lastcol then
					local readout, mouseover
					if type(row.rowdata) == "table" and row.rowdata[1] == "property" and row.rowdata[2] then
						local key = tostring(row.rowdata[2])
						local object64 = ConvertStringTo64Bit(key)
						local collapsed = (row[1].type == "button") and (not menu.isPropertyExtended(key))
						local members = {}
						if collapsed and S.group_summary then
							U.collectSubordinates(subordinates, key, members)
						end
						if #members > 0 then
							table.insert(members, 1, object64)
							readout = makeGroupReadout(members)
							mouseover = "Worst status among this object and its " .. (#members - 1) .. " subordinate(s)"
						else
							readout = makeObjectReadout(object64)
							mouseover = makeObjectMouseOver(object64)
						end
					else
						readout = makeBarReadout(owner.properties.shield, owner.properties.hull)
					end

					-- vertically centre the smaller font on the bar's text line
					local bary = tonumber(owner.properties.y) or 0
					local y = (Helper.standardTextOffsety or 0) + Helper.standardTextHeight * (1 - readoutFontSize() / Helper.standardFontSize) / 2
					if bary >= barlineheight then
						-- fleet rows draw the bar on their second text line
						y = y + Helper.standardTextHeight
					end
					local props = {
						halign = "left",
						fontsize = readoutFontSize(),
						x = READOUT_OFFSET_X,
						y = y,
						mouseOverText = mouseover,
					}
					extra:createText(readout, props)
				elseif owner.type ~= "cell" and owner.colspan > 1 then
					owner:setColSpan(owner.colspan + 1)
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Hook
---------------------------------------------------------------------------

decorateRows = U.prof("readout.build", decorateRows)

local function patchMapMenu(menu)
	if menu.__shieldHullReadoutPatched then
		return
	end
	menu.__shieldHullReadoutPatched = true

	local origCreatePropertyOwned = menu.createPropertyOwned
	menu.createPropertyOwned = function (frame, instance, ...)
		if (not S.enabled) or (type(frame) ~= "table") then
			return origCreatePropertyOwned(frame, instance, ...)
		end

		local captured
		local prevFrameAddTable = rawget(frame, "addTable")
		local origAddTable = frame.addTable

		rawset(frame, "addTable", function (self, numcols, properties, ...)
			if (not captured) and type(numcols) == "number" and type(properties) == "table" and properties.multiSelect then
				-- Widen the panel instead of squeezing the vanilla columns: the frame
				-- and this table grow to the right by exactly the readout column, so
				-- every original column keeps its vanilla width.
				local extrawidth = readoutWidth()
				local grow = extrawidth + Helper.borderSize
				if type(properties.width) == "number" then
					properties.width = properties.width + grow
				end
				if type(self.properties) == "table" and type(self.properties.width) == "number" then
					self.properties.width = self.properties.width + grow
				end

				local ftable = origAddTable(self, numcols + 1, properties, ...)
				captured = { ftable = ftable, lastcol = numcols }

				local origSetColWidth = ftable.setColWidth
				rawset(ftable, "setColWidth", function (t, col, width, scaling, ...)
					local result = origSetColWidth(t, col, width, scaling, ...)
					if col == numcols then
						origSetColWidth(t, numcols + 1, extrawidth, false)
					end
					return result
				end)

				local origSetBgColSpan = ftable.setDefaultBackgroundColSpan
				rawset(ftable, "setDefaultBackgroundColSpan", function (t, col, bgcolspan, ...)
					if type(col) == "number" and type(bgcolspan) == "number" and (col + bgcolspan - 1 == numcols) then
						bgcolspan = bgcolspan + 1
					end
					return origSetBgColSpan(t, col, bgcolspan, ...)
				end)

				return ftable
			end
			return origAddTable(self, numcols, properties, ...)
		end)

		local results = { pcall(origCreatePropertyOwned, frame, instance, ...) }

		rawset(frame, "addTable", prevFrameAddTable)
		if captured then
			rawset(captured.ftable, "setColWidth", nil)
			rawset(captured.ftable, "setDefaultBackgroundColSpan", nil)
		end

		if not results[1] then
			error(results[2], 0)
		end

		if captured then
			local ok, err = pcall(decorateRows, menu, instance, captured.ftable, captured.lastcol)
			if not ok then
				logError("decorating rows failed: %s", tostring(err))
			end
		end

		return U.unpackResults(results)
	end
end

local function init()
	local menu = findMenu("MapMenu")
	if not menu then
		logError("MapMenu not found, mod inactive")
		return
	end
	if type(menu.createPropertyOwned) ~= "function" then
		logError("menu.createPropertyOwned missing (game version changed?), mod inactive")
		return
	end
	patchMapMenu(menu)
	U.debugLog(MODULE, "loaded")
end

init()
