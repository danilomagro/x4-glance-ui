-- Glance UI module: Inventory Glance (X4: Foundations 9.00)
-- Settings: ui/settings.lua, section "inventory_glance".
--
-- Safe Deposit Storage console and inventory item traders: a "Show" filter
-- above the list, by what the items are good for:
--   Trade only (sell)      no recipe uses them (game tag "tradeonly")
--   Ship mod parts         ingredients of ship and equipment mods
--   Crafting ingredients   other crafting resources (spacesuit items, gifts...)
--   Diplomacy gifts        items factions like as gifts or bribes
--   Crew seminars          seminars that train management and piloting
--   Mission items          used only by missions
--   Other                  none of the above
-- The same filter (without buttons) is in Player Information > Inventory
-- when it shows the Safe Deposit Storage remotely (HQ view).
-- The game's own "Retrieve all" / "Deposit all" buttons of the Safe Deposit
-- then act only on the items shown. At an item trader a "Sell all shown"
-- button puts every shown item the trader buys into the deal (still to be
-- confirmed with the game's Confirm button).
--
-- How it works: InventoryTraderMenu's menu.initData is wrapped to keep the
-- full ware categories and show only the filtered ones; menu.display is
-- wrapped to add the filter row under the column headers while the table is
-- built. Item data comes from the game (GetWareData and ware tags).

local ffi = require("ffi")
local C = ffi.C

local U = GlanceUI
local MODULE = "InventoryGlance"
if type(U) ~= "table" or type(U.moduleSettings) ~= "function" then
	DebugError("GlanceUI/" .. MODULE .. ": core.lua not loaded, module inactive")
	return
end

local S = U.moduleSettings("inventory_glance", {
	enabled = true,
})

pcall(ffi.cdef, [[
	uint32_t GetNumWares(const char* tags, bool research, const char* licenceownerid, const char* exclusiontags);
	uint32_t GetWares(const char** result, uint32_t resultlen, const char* tags, bool research, const char* licenceownerid, const char* exclusiontags);
	bool IsWillingToBuyFromPlayer(UniverseID componentid, const char* warename);
]])

local FILTERS = {
	{ id = "all",      text = "All items" },
	{ id = "sell",     text = "Trade only (sell)" },
	{ id = "modparts", text = "Ship mod parts" },
	{ id = "crafting", text = "Crafting ingredients" },
	{ id = "gifts",    text = "Diplomacy gifts" },
	{ id = "seminars", text = "Crew seminars" },
	{ id = "mission",  text = "Mission items" },
	{ id = "other",    text = "Other" },
}

local filter = "all"	-- kept until the next game load
local fullCategories = nil
local tagSets = nil

local function waresWithTag(tag)
	local set = {}
	local ok = pcall(function ()
		local n = C.GetNumWares(tag, false, nil, "")
		if n > 0 then
			local buf = ffi.new("const char*[?]", n)
			n = C.GetWares(buf, n, tag, false, nil, "")
			for i = 0, n - 1 do
				set[ffi.string(buf[i])] = true
			end
		end
	end)
	return set
end

local function classes(ware)
	if not tagSets then
		tagSets = { bribe = waresWithTag("bribe"), gift = waresWithTag("gift"), missiononly = waresWithTag("missiononly"), seminar = waresWithTag("seminar") }
	end
	local tradeonly, iscraftingresource, ismodpart, isprimarymodpart = GetWareData(ware, "tradeonly", "iscraftingresource", "ismodpart", "isprimarymodpart")
	local c = {}
	-- mission items can carry the tradeonly tag too: never offer them for sale
	if tradeonly and not tagSets.missiononly[ware] then c.sell = true end
	if ismodpart or isprimarymodpart then
		c.modparts = true
	elseif iscraftingresource then
		c.crafting = true
	end
	-- seminars carry the gift tag too, but they are for training crew
	-- (old "inv_digitalseminar_*" wares lack the seminar tag)
	if tagSets.seminar[ware] or string.find(ware, "seminar", 1, true) then
		c.seminars = true
	elseif tagSets.bribe[ware] or tagSets.gift[ware] then
		c.gifts = true
	end
	if tagSets.missiononly[ware] then c.mission = true end
	if not next(c) then c.other = true end
	return c
end

local function applyFilter(menu)
	if not fullCategories then
		return
	end
	local result = {}
	for _, cat in ipairs(fullCategories) do
		local wares = {}
		for _, ware in ipairs(cat.wares) do
			if (filter == "all") or classes(ware)[filter] then
				table.insert(wares, ware)
			end
		end
		if #wares > 0 then
			table.insert(result, { name = cat.name, id = cat.id, wares = wares })
		end
	end
	menu.warecategories = result
end

local function countWares(n, ware)
	n.all = n.all + 1
	for k in pairs(classes(ware)) do
		n[k] = (n[k] or 0) + 1
	end
end

local function counts()
	local n = { all = 0 }
	for _, cat in ipairs(fullCategories or {}) do
		for _, ware in ipairs(cat.wares) do
			countWares(n, ware)
		end
	end
	return n
end

local function filterOptions(n)
	local options = {}
	for _, f in ipairs(FILTERS) do
		if (f.id == "all") or (n[f.id] or 0) > 0 or (f.id == filter) then
			table.insert(options, { id = f.id, text = "Show: " .. f.text .. " (" .. (n[f.id] or 0) .. ")", icon = "", displayremoveoption = false })
		end
	end
	return options
end

-- trader: every shown ware the trader buys goes into the deal
local function sellAllShown(menu, apply)
	local any = false
	for _, cat in ipairs(menu.warecategories or {}) do
		if (cat.id ~= "upgradewares") and (cat.id ~= "paintmodwares") then
			for _, ware in ipairs(cat.wares) do
				local have = menu.playerinventory[ware] and math.max(0, menu.playerinventory[ware].amount) or 0
				if (have > 0) and GetWareData(ware, "allowdrop") and C.IsWillingToBuyFromPlayer(menu.trader, ware) then
					if apply then
						menu.tradedetails[ware] = -have
					elseif (menu.tradedetails[ware] or 0) > -have then
						any = true
					end
				end
			end
		end
	end
	return any
end

-- Safe Deposit: average value of the shown items still in storage
local function storedValue(menu)
	local total = 0
	for _, cat in ipairs(menu.warecategories or {}) do
		for _, ware in ipairs(cat.wares) do
			local stored = menu.traderinventory[ware] and menu.traderinventory[ware].amount or 0
			local pending = menu.tradedetails[ware] or 0
			local i = menu.findWare(ware)
			local price = i and menu.tradewares[i].price or 0
			total = total + math.max(0, stored - pending) * price
		end
	end
	return total
end

local function addFilterRow(menu, ftable)
	local options = filterOptions(counts())
	local row = ftable:addRow("glanceui_filter", { fixed = true })
	row[1]:createDropDown(options, { startOption = filter, height = Helper.standardTextHeight })
	row[1].handlers.onDropDownConfirmed = function (_, id)
		if id and id ~= filter then
			filter = id
			applyFilter(menu)
			menu.resetrow = true
			menu.refreshMenu()
		end
	end
	if menu.islockbox then
		row[4]:setColSpan(2):createText(function ()
			return "Stored: " .. ConvertMoneyString(tostring(math.floor(storedValue(menu))), false, true, nil, true) .. " " .. ReadText(1001, 101)
		end, { halign = "right", mouseOverText = "Average value of the shown items still in the Safe Deposit Storage (pending transfers counted)" })
	else
		row[4]:setColSpan(2):createButton({ active = function () return sellAllShown(menu, false) end, height = Helper.standardTextHeight, mouseOverText = "Put every shown item this trader buys into the deal. Confirm to sell." }):setText("Sell all shown", { halign = "center" })
		row[4].handlers.onClick = function ()
			sellAllShown(menu, true)
			menu.tallyTotalPrice()
			menu.refreshMenu()
		end
	end
end

local function patchMenu(menu)
	local origInit = menu.initData
	menu.initData = function (...)
		local results = { pcall(origInit, ...) }
		if not results[1] then
			error(results[2], 0)
		end
		if S.enabled then
			local ok, err = pcall(function ()
				fullCategories = {}
				for _, cat in ipairs(menu.warecategories or {}) do
					table.insert(fullCategories, { name = cat.name, id = cat.id, wares = cat.wares })
				end
				applyFilter(menu)
			end)
			if not ok then
				U.log(MODULE, "filter failed: %s", tostring(err))
			end
		else
			fullCategories = nil
		end
		return U.unpackResults(results)
	end

	-- add the filter row right after the header separator of the list
	local origDisplay = menu.display
	menu.display = function (...)
		if not (S.enabled and fullCategories) then
			return origDisplay(...)
		end
		local origCreate = Helper.createFrameHandle
		Helper.createFrameHandle = function (...)
			local frame = origCreate(...)
			Helper.createFrameHandle = origCreate
			local origAddTable = frame.addTable
			rawset(frame, "addTable", function (self, numcols, properties, ...)
				local t = origAddTable(self, numcols, properties, ...)
				if (numcols == 5) and type(properties) == "table" and properties.tabOrder == 1 then
					local origAddRow = t.addRow
					local state = "wait"
					rawset(t, "addRow", function (tt, rowdata, props, ...)
						if state == "pending" then
							state = "done"
							pcall(addFilterRow, menu, tt)
						end
						local row = origAddRow(tt, rowdata, props, ...)
						if (state == "wait") and type(props) == "table" and props.bgColor == Color["row_separator"] then
							state = "pending"
						end
						return row
					end)
					local origFrameDisplay = frame.display
					rawset(frame, "display", function (fself, ...)
						if state == "pending" then
							state = "done"
							pcall(addFilterRow, menu, t)
						end
						return origFrameDisplay(fself, ...)
					end)
				end
				return t
			end)
			return frame
		end
		local results = { pcall(origDisplay, ...) }
		Helper.createFrameHandle = origCreate
		if not results[1] then
			error(results[2], 0)
		end
		return U.unpackResults(results)
	end
end

---------------------------------------------------------------------------
-- Player Information > Inventory, remote Safe Deposit view (mode "hq")
---------------------------------------------------------------------------

-- the wares the game lists there (personal upgrades, online and brane items are not)
local function listedInInventory(ware, onlineitems)
	local iscraftingresource, ismodpart, isprimarymodpart, ispersonalupgrade, tradeonly, ispaintmod, isbraneitem = GetWareData(ware, "iscraftingresource", "ismodpart", "isprimarymodpart", "ispersonalupgrade", "tradeonly", "ispaintmod", "isbraneitem")
	if iscraftingresource or ismodpart or isprimarymodpart then
		return true
	elseif ispersonalupgrade then
		return false
	elseif tradeonly or ispaintmod then
		return true
	end
	return not (onlineitems[ware] or isbraneitem)
end

local function patchPlayerInfo(menu)
	local origCreate = menu.createInventory
	menu.createInventory = function (frame, tableProperties, mode, ...)
		if not (S.enabled and menu.inventoryData and menu.inventoryData.mode == "hq" and mode ~= "personalupgrade" and type(frame) == "table") then
			return origCreate(frame, tableProperties, mode, ...)
		end
		local n = { all = 0 }
		-- the game reads the Safe Deposit with GetInventory(HQ defence NPC): hand it the filtered list
		local origGetInventory = GetInventory
		GetInventory = function (...)
			local inv = origGetInventory(...)
			if type(inv) ~= "table" then
				return inv
			end
			local onlineitems = OnlineGetUserItems() or {}
			local shown = {}
			for ware, data in pairs(inv) do
				if listedInInventory(ware, onlineitems) then
					countWares(n, ware)
					if (filter == "all") or classes(ware)[filter] then
						shown[ware] = data
					end
				end
			end
			return shown
		end
		-- filter row right under the title row of the 4-column list
		local ownAddTable = rawget(frame, "addTable")
		local origAddTable = frame.addTable
		rawset(frame, "addTable", function (self, numcols, properties, ...)
			local t = origAddTable(self, numcols, properties, ...)
			if numcols == 4 then
				rawset(frame, "addTable", ownAddTable)
				local origAddRow = t.addRow
				local added = 0
				rawset(t, "addRow", function (tt, ...)
					if added == 1 then
						added = 2
						local ok, err = pcall(function ()
							local row = origAddRow(tt, "glanceui_filter", { fixed = true })
							row[1]:createDropDown(filterOptions(n), { startOption = filter, height = Helper.standardTextHeight })
							row[1].handlers.onDropDownConfirmed = function (_, id)
								if id and id ~= filter then
									filter = id
									menu.refreshInfoFrame(1, 1)
								end
							end
						end)
						if not ok then
							U.log(MODULE, "inventory filter row failed: %s", tostring(err))
						end
					elseif added == 0 then
						added = 1
					end
					return origAddRow(tt, ...)
				end)
			end
			return t
		end)
		local results = { pcall(origCreate, frame, tableProperties, mode, ...) }
		GetInventory = origGetInventory
		rawset(frame, "addTable", ownAddTable)
		if not results[1] then
			error(results[2], 0)
		end
		return U.unpackResults(results)
	end
end

local function init()
	local menu = U.findMenu("InventoryTraderMenu")
	if not menu or type(menu.initData) ~= "function" or type(menu.display) ~= "function" then
		U.log(MODULE, "InventoryTraderMenu not found (game version changed?), console filter inactive")
	else
		patchMenu(menu)
	end
	local info = U.findMenu("PlayerInfoMenu")
	if not info or type(info.createInventory) ~= "function" then
		U.log(MODULE, "PlayerInfoMenu not found (game version changed?), remote filter inactive")
	else
		patchPlayerInfo(info)
	end
	U.debugLog(MODULE, "loaded")
end

init()
