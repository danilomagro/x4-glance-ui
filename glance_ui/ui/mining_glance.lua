-- Glance UI module: Mining Glance (X4: Foundations 9.00)
-- Settings: ui/settings.lua, section "mining_glance".
--
-- Shows what a miner is going to mine without expanding its orders:
--   A. Order queue (map > Information > Behaviour): a full-width row under
--      every collapsed mining order, e.g. "Mine Ore".
--   B. Property Owned list: the mouse-over of a ship's row and order icons gets
--      "Mining: Ore", or "Mining (auto): Ore, Silicon" when the ship is between
--      runs of an automatic mining routine.
--
-- Every miner, including ships assigned to a station, runs a mining routine
-- (default behaviour) that creates one "collect" order per run; that order
-- carries the resource being mined right now. Between runs the routine's ware
-- basket is shown instead. Read once when the table is built; no per-frame work.

local ffi = require("ffi")
local C = ffi.C

local U = GlanceUI
local MODULE = "MiningGlance"
if type(U) ~= "table" or type(U.moduleSettings) ~= "function" then
	DebugError("GlanceUI/" .. MODULE .. ": core.lua not loaded, module inactive")
	return
end

local S = U.moduleSettings("mining_glance", {
	enabled = true,
	order_queue = true,
	property_tooltip = true,
	color = "text_inprogress",
	max_basket_wares = 3,
})

-- orders that mine one resource (param "ware")
local SINGLE_WARE_ORDERS = { MiningCollect = true, MiningPlayer = true }
-- mining routines (param "warebasket": one ware or a list)
local ROUTINE_ORDERS = { MiningRoutine = true, MiningRoutine_Basic = true, MiningRoutine_Advanced = true, MiningRoutine_Expert = true }

---------------------------------------------------------------------------
-- Mining data
---------------------------------------------------------------------------

local function paramValue(params, name)
	if type(params) ~= "table" then
		return nil
	end
	for _, param in ipairs(params) do
		if param.name == name then
			return param.value
		end
	end
	return nil
end

-- List of ware IDs mined by an order, or nil if it is not a mining order.
local function orderWares(orderid, params)
	if SINGLE_WARE_ORDERS[orderid] then
		local ware = paramValue(params, "ware")
		return ware and { ware } or nil
	elseif ROUTINE_ORDERS[orderid] then
		local basket = paramValue(params, "warebasket")
		if type(basket) == "table" then
			return (#basket > 0) and basket or nil
		elseif basket then
			return { basket }
		end
	end
	return nil
end

local function wareList(wares)
	local names = {}
	local max = math.max(1, tonumber(S.max_basket_wares) or 3)
	for i, ware in ipairs(wares) do
		if i > max then
			table.insert(names, "+" .. (#wares - max))
			break
		end
		table.insert(names, GetWareData(ware, "name") or tostring(ware))
	end
	return U.colorPrefix(S.color) .. table.concat(names, ", ") .. "\27X"
end

-- Tooltip line for a ship, or nil if it is not mining.
local function miningLine(ship64)
	local ids = U.orderIds(ship64)
	local routine
	for i = U.currentOrderIdx(ship64), #ids do
		local id = ids[i]
		if SINGLE_WARE_ORDERS[id] then
			local wares = orderWares(id, GetOrderParams(ship64, i))
			if wares then
				return "Mining: " .. wareList(wares)
			end
		elseif (not routine) and ROUTINE_ORDERS[id] then
			routine = orderWares(id, GetOrderParams(ship64, i))
		end
	end
	if not routine then
		local defaultid = U.defaultOrderId(ship64)
		if defaultid and ROUTINE_ORDERS[defaultid] then
			routine = orderWares(defaultid, GetOrderParams(ship64, "default"))
		end
	end
	if routine then
		return "Mining (auto): " .. wareList(routine)
	end
	return nil
end

---------------------------------------------------------------------------
-- A. Order queue
---------------------------------------------------------------------------

-- Text of the info row shown under order `orderidx`, or nil.
local function orderQueueLine(menu, instance, orderidx, ids)
	local ship64 = menu.infoSubmenuObject
	if (not ship64) or (ship64 == 0) then
		return nil
	end
	if menu.isOrderExtended and menu.isOrderExtended(ship64, orderidx, instance) then
		return nil		-- expanded orders already show their parameters
	end
	local id = ids[orderidx]
	if id and (SINGLE_WARE_ORDERS[id] or ROUTINE_ORDERS[id]) then
		local wares = orderWares(id, GetOrderParams(ship64, orderidx))
		if wares then
			return U.colorPrefix(S.color) .. "Mine\27X " .. wareList(wares)
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- B. Property Owned tooltips
---------------------------------------------------------------------------

local function decoratePropertyOwned(tables)
	for _, ftable in ipairs(tables) do
		for row, ship64 in U.propertyShipRows(ftable) do
			local ok, line = pcall(miningLine, ship64)
			if ok and line then
				U.appendRowMouseOver(row, ftable.numcolumns, line)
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

orderQueueLine = U.prof("mining.queue", orderQueueLine)
decoratePropertyOwned = U.prof("mining.build", decoratePropertyOwned)

local function patchMapMenu(menu)
	if menu.__glanceuiMiningGlancePatched then
		return
	end
	menu.__glanceuiMiningGlancePatched = true

	if type(menu.createOrderQueue) == "function" then
		local origCreateOrderQueue = menu.createOrderQueue
		menu.createOrderQueue = function (frame, mode, instance, ...)
			if (not S.enabled) or (not S.order_queue) or (type(frame) ~= "table") then
				return origCreateOrderQueue(frame, mode, instance, ...)
			end
			local ids		-- order IDs, read once per build
			local results = U.withOrderInfoRows(frame, function (orderidx)
				if not ids then
					local ship64 = menu.infoSubmenuObject
					ids = (ship64 and ship64 ~= 0) and U.orderIds(ship64) or {}
				end
				return orderQueueLine(menu, instance, orderidx, ids)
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
