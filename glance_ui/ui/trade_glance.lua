-- Glance UI module: Trade Glance (X4: Foundations 9.00)
-- Settings: ui/settings.lua, section "trade_glance".
--
-- Shows what a trader is going to buy or sell without expanding its orders:
--   A. Order queue (map > Information > Behaviour): a short full-width row
--      under every collapsed "Execute Trade" order: "Sell Advanced Electronics".
--   B. Property Owned list: the mouse-over of a ship's row and order icons gets
--      "Next trade: Buy 5,000 Energy Cells at <station>".
--
-- The data comes from the trade offer referenced by the order itself (the
-- same data the expanded order shows), so it is available before the ware is
-- in the cargo hold. Everything is read once when the table is built; no
-- per-frame work.

local ffi = require("ffi")
local C = ffi.C

local U = GlanceUI
local MODULE = "TradeGlance"
if type(U) ~= "table" or type(U.moduleSettings) ~= "function" then
	DebugError("GlanceUI/" .. MODULE .. ": core.lua not loaded, module inactive")
	return
end

local S = U.moduleSettings("trade_glance", {
	enabled = true,
	order_queue = true,
	property_tooltip = true,
	buy_color = "text_inprogress",
	sell_color = "text_positive",
})

---------------------------------------------------------------------------
-- Trade data
---------------------------------------------------------------------------

-- Trade data for one order of a ship, or nil if the order is not a trade.
local function orderTrade(ship64, orderidx)
	local params = GetOrderParams(ship64, orderidx)
	if type(params) ~= "table" then
		return nil
	end
	for _, param in ipairs(params) do
		if (param.type == "trade") and param.value and IsValidTrade(param.value) then
			local data = GetTradeData(param.value, ship64)
			if type(data) == "table" and data.ware then
				return data
			end
		end
	end
	return nil
end

-- "Buy Energy Cells" (coloured); optionally with amount and "at <station>".
local function describeTrade(data, withamount, withpartner)
	-- a buy offer means the station buys, so our ship sells
	local selling = data.isbuyoffer
	local verb = selling and ReadText(1001, 2917) or ReadText(1001, 2916)
	local color = U.colorPrefix(selling and S.sell_color or S.buy_color)
	local amount = withamount and (data.desiredamount or data.amount) or nil
	local text = color .. verb .. " " .. (amount and (U.formatAmount(amount) .. " ") or "") .. GetWareData(data.ware, "name") .. "\27X"
	if withpartner and data.station then
		local ok, stationname = pcall(GetComponentData, data.station, "name")
		if ok and stationname then
			text = text .. " at " .. stationname
		end
	end
	return text
end

-- First trade from the current order onwards, or nil.
local function nextTrade(ship64)
	local n = tonumber(C.GetNumOrders(ship64)) or 0
	for i = U.currentOrderIdx(ship64), n do
		local data = orderTrade(ship64, i)
		if data then
			return data
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- A. Order queue
---------------------------------------------------------------------------

-- Text of the info row shown under order `orderidx`, or nil.
local function orderQueueLine(menu, instance, orderidx)
	local ship64 = menu.infoSubmenuObject
	if (not ship64) or (ship64 == 0) then
		return nil
	end
	if menu.isOrderExtended and menu.isOrderExtended(ship64, orderidx, instance) then
		return nil		-- expanded orders already show their parameters
	end
	local data = orderTrade(ship64, orderidx)
	return data and describeTrade(data, false, false) or nil		-- short: action and ware only
end

---------------------------------------------------------------------------
-- B. Property Owned tooltips
---------------------------------------------------------------------------

local function decoratePropertyOwned(tables)
	for _, ftable in ipairs(tables) do
		for row, ship64 in U.propertyShipRows(ftable) do
			local ok, data = pcall(nextTrade, ship64)
			if ok and data then
				U.appendRowMouseOver(row, ftable.numcolumns, "Next trade: " .. describeTrade(data, true, true))
			end
		end
	end
end

---------------------------------------------------------------------------
-- Hooks
---------------------------------------------------------------------------

local function isPropertyTable(_, properties)
	return (type(properties) == "table") and properties.multiSelect
end

orderQueueLine = U.prof("trade.queue", orderQueueLine)
decoratePropertyOwned = U.prof("trade.build", decoratePropertyOwned)

local function patchMapMenu(menu)
	if menu.__glanceuiTradeGlancePatched then
		return
	end
	menu.__glanceuiTradeGlancePatched = true

	if type(menu.createOrderQueue) == "function" then
		local origCreateOrderQueue = menu.createOrderQueue
		menu.createOrderQueue = function (frame, mode, instance, ...)
			if (not S.enabled) or (not S.order_queue) or (type(frame) ~= "table") then
				return origCreateOrderQueue(frame, mode, instance, ...)
			end
			local results = U.withOrderInfoRows(frame, function (orderidx)
				return orderQueueLine(menu, instance, orderidx)
			end, origCreateOrderQueue, mode, instance, ...)
			return U.unpackResults(results)
		end
	end

	if type(menu.createPropertyOwned) == "function" then
		local origCreatePropertyOwned = menu.createPropertyOwned
		menu.createPropertyOwned = function (frame, ...)
			if (not S.enabled) or (not S.property_tooltip) or (type(frame) ~= "table") then
				return origCreatePropertyOwned(frame, ...)
			end
			local tables, results = U.withCapturedTables(frame, isPropertyTable, origCreatePropertyOwned, ...)
			local ok, err = pcall(decoratePropertyOwned, tables)
			if not ok then
				U.log(MODULE, "property tooltip decoration failed: %s", tostring(err))
			end
			return U.unpackResults(results)
		end
	end
end

local function init()
	local menu = U.findMenu("MapMenu")
	if not menu then
		U.log(MODULE, "MapMenu not found, module inactive")
		return
	end
	patchMapMenu(menu)
	U.debugLog(MODULE, "loaded")
end

init()
