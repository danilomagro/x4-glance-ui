-- Glance UI: settings
--
-- Edit the values below, then type /reloadui in the chat window (or restart
-- the game) to apply them. Every module can be switched off on its own.
--
-- Colour names are X4 colour IDs (libraries/colors.xml), for example:
-- "text_warning" (orange), "text_error" (red), "text_success" (green),
-- "text_player" (player green), "text_inactive" (grey), "shieldhullbar_shield" (blue).

GlanceUI = GlanceUI or {}

GlanceUI.settings = {
	-- Write a "loaded" line per module to the debug log.
	debug = false,

	-- Developer tool: measure the time spent in Glance UI code and write a
	-- summary to the debug log every 10 seconds. Needs the game started with
	-- -debug all -logfile debug.log. Read when the UI loads.
	profile = false,

	-- Property Owned tooltips of stations and fleet leaders: the lines Glance UI adds (Power, Idle, Trade,
	-- Mining, Storage) appear only while Shift is held; the game's own lines
	-- are always shown. false: always show them.
	tooltips = {
		shift_only = true,
	},

	-- Shield & Hull Readout: percentages next to the bars in the map's Property Owned list.
	shield_hull_readout = {
		enabled = true,
		-- "single": one number. Hull if damaged, otherwise shield, otherwise a dim 100.
		-- "both":   "<hull> <shield>" in the colours of their bars (order: both_order).
		display_mode = "single",
		-- Order of the two numbers in "both" mode: "hull_first" or "shield_first".
		both_order = "hull_first",
		-- Colours of the numbers: "steps" (fixed colours with thresholds) or
		-- "gradient" (colours blend continuously as shield/hull drop).
		color_style = "gradient",
		-- Seconds a ship keeps blinking as "under attack" after its last drop in shield or hull.
		attack_window = 12,
		-- Collapsed fleets and stations show the worst value of all their subordinates.
		group_summary = true,
		-- Font size of the readout (the list itself uses 9).
		font_size = 7,
	},

	-- Compact Save List: modified savegames take one row instead of two.
	compact_save_list = {
		enabled = true,
		-- How a modified savegame is marked:
		--   "letter": a coloured letter before the name (see "letter")
		--   "icon":   a coloured icon before the name (see "icon")
		--   "color":  the savegame name itself is coloured
		indicator = "letter",
		-- Where the letter/icon goes: "date" (just before the date, marks line up
		-- in a column) or "name" (before the savegame name).
		position = "date",
		letter = "M",
		icon = "workshop_error",
		color = "text_warning",
	},

	-- Trade Glance: what traders are going to buy or sell, without expanding their orders.
	trade_glance = {
		enabled = true,
		-- Map > Information > Behaviour: "Buy 5,000 Energy Cells" next to each Execute Trade order.
		order_queue = true,
		-- Map > Property Owned: "Next trade: ..." in the mouse-over of ship rows and order icons.
		property_tooltip = true,
		buy_color = "text_inprogress",
		sell_color = "text_positive",
	},

	-- Mining Glance: what miners are going to mine, without expanding their orders.
	mining_glance = {
		enabled = true,
		-- Map > Information > Behaviour: "Mine Ore" next to each mining order.
		order_queue = true,
		-- Map > Property Owned: "Mining: Ore" in the mouse-over of ship rows and order icons.
		property_tooltip = true,
		color = "text_inprogress",
		-- Automatic routines can mine several resources: show at most this many names.
		max_basket_wares = 3,
	},

	-- Idle Glance: marks ships that are not earning, with a symbol in front of the name.
	idle_glance = {
		enabled = true,
		-- Orange warning icon: an order failed (until you clear it in the Behaviour panel).
		failed_orders = true,
		-- Grey hourglass: no orders and holding position.
		idle_ships = true,
		-- Red flee icon on closed fleets and stations when one of their ships is fleeing.
		fleeing = true,
		-- Do not mark ships parked on purpose with "Hold Position".
		ignore_hold_position = false,
		-- Collapsed fleets and stations show the symbol when a subordinate is marked.
		group_summary = true,
		failed_color = "text_warning",
		idle_color = "text_inactive",
		flee_color = "text_negative",
	},

	-- Distance Glance: on the map, with your ships selected, the distance from
	-- them to the point under the mouse cursor (same sector only).
	distance_glance = {
		enabled = true,
	},

	-- Agent Glance: the diplomacy Agent Actions list fits on one screen.
	agent_glance = {
		enabled = true,
		-- One-line summaries under each action; the full description moves into the mouse-over.
		short_descriptions = true,
		-- Action rows 34 px high instead of 40.
		compact_rows = true,
		-- The introduction paragraph moves into the mouse-over of "Your level of influence".
		hide_intro = true,
		-- Diplomacy faction list: rows 34 px high instead of 40.
		compact_factions = true,
		-- Factions and Relations opens sorted by relation, best first.
		sort_by_relation = true,
		-- Agent ranks and skills numbered on their ladder ("Handler 5/6"), with
		-- the whole ladder in the mouse-over of the agent list and details.
		rank_ladder = true,
		-- Factions and Relations: relation with one decimal, "Ally (+23.9)".
		relation_decimals = true,
	},

	-- Personnel Glance: in Player Info > Personnel Management, names are tinted
	-- by gender (captains, managers, crew, marines).
	personnel_glance = {
		-- "both" (women pink, men light blue), "women", "men" or "off"
		highlight = "both",
		-- An F or M before the highlighted names, readable without colours.
		letters = true,
		-- Personnel Management: a dropdown to show all, only women or only men.
		filter = true,
	},

	-- Full Expand: in Property Owned, opening a station or fleet opens every
	-- level below it at once (the list still starts closed).
	full_expand = {
		enabled = true,
	},

	-- Power Glance: fleet "gear score" on the fleet leader's row in Property
	-- Owned: ATK (sustained MW on one target) and DEF (hull + shield, MJ).
	power_glance = {
		enabled = true,
		-- Also on your stations (turrets, hull and shield generators of all modules).
		stations = true,
		-- DEF from current hull + shield instead of the maximum.
		live = false,
		-- Count missile launchers in ATK (missiles are limited ammunition).
		missiles = false,
		-- Also show PWR = square root of ATK x DEF.
		show_pwr = false,
		-- ATK on the row: "sustained" (weapons hot, default) or "burst" (peak).
		row_attack = "sustained",
	},

	-- Faction Power Glance: Diplomacy > Factions and Relations, a power index
	-- per faction under its relation, and sort buttons Power / Military / Economy.
	--   Military = S x weight_s + M x weight_m + L x weight_l + XL x weight_xl
	--   Economy  = sectors x weight_sector + stations x weight_station
	faction_power = {
		enabled = true,
		-- Count only ships, stations and sectors known to the player.
		fog = true,
		-- Minutes of game time between counts (the count runs when the list opens).
		interval = 10,
		weight_s = 1,
		weight_m = 3,
		weight_l = 12,
		weight_xl = 30,
		weight_sector = 10,
		weight_station = 5,
	},

	-- Inventory Glance: Safe Deposit Storage console and item traders, a "Show"
	-- filter by use (trade only, ship mod parts, crafting, gifts, mission items);
	-- "Retrieve all" / "Deposit all" then act on the shown items only, and item
	-- traders get a "Sell all shown" button.
	inventory_glance = {
		enabled = true,
	},

	-- Storage Glance: in Property Owned, ships parked in internal storage are
	-- shown dimmed; Idle Glance and Power Glance leave them out.
	storage_glance = {
		-- "grouped" (unassigned stored ships in an "In Storage" section at the
		-- bottom, closed by default), "dimmed" (dimmed where they are) or "off"
		mode = "grouped",
	},
}
