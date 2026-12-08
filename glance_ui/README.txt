Glance UI 1.06 for X4: Foundations 9.00
=========================================

Small interface tweaks that show what matters at a glance and waste no space.
Each feature is a separate module that can be switched on and off on its own.


MODULES

Shield & Hull Readout
  Map > Property Owned. A narrow readout to the right of each shield/hull bar.
  The panel grows to the right by that column only; vanilla columns keep their
  width.
    blue           shield (faded while at 100%; orange at 25% or less)
    white          hull (faded while at 100%)
    orange / red   hull damaged (red below 50%)
    blinking red   under attack: shield or hull dropped in the last seconds,
                   alternating with the number's own colour
                   (with two numbers, only the one that dropped blinks)
  Mouse over a number for the full status, e.g. "Hull 80% · Shield 60%".
  Collapsed fleets and stations show the worst status among all their
  subordinates, so an escort under attack inside a closed fleet is not missed.
  Single-number mode (default) shows the hull if damaged, otherwise the shield;
  "both" mode shows "<hull> <shield>" in the colours of their bars (white
  hull, blue shield), faded while at 100%; the order can be swapped in the
  options.
  Colour style "Gradient" (default) blends the colours smoothly as shield and
  hull drop (shield blue to orange, hull white to orange to red); "Steps"
  keeps the fixed colours above. Both styles cost the same: the colours are
  prepared once, not computed while the list is drawn.

Compact Save List
  Load / Save game menus. A modified savegame normally takes two rows, the
  second one only saying "Modified". With this module it takes one row and is
  marked by a coloured letter (default: an orange M before the date), a
  coloured icon or a coloured name. "Modified" moves into the row's
  mouse-over. Savegames with load errors are left as they are.

Trade Glance
  Map > Information > Behaviour: a short row under each collapsed
  "Execute Trade" order shows what the ship will do, e.g. "Sell Turret
  Components". Map > Property Owned: the mouse-over of a ship shows the next
  trade with amount and partner station. Works before the ware is in the
  cargo hold: the data comes from the order.

Mining Glance
  The same for miners: "Mine Ore" under mining orders, and "Mining: Ore" (or
  "Mining (auto): Ore, Silicon" between runs) in the Property Owned
  mouse-over. Works for station-assigned miners too.

Idle Glance
  Map > Property Owned: ships that are not earning get a symbol in front of
  their name, with the reason in the mouse-over.
    orange warning icon   an order failed, e.g. "AutoTrade failed: No
                          matching trade offers found in range", until you
                          clear the failure in the Behaviour panel
    grey hourglass        no orders and holding position
  The ship you are aboard, laser towers and drones are never marked.
  Collapsed fleets and stations are marked when one of their ships is,
  and show a red flee icon when one of their ships is fleeing (the ship
  itself already shows the game's flee order icon).

Full Expand
  Map > Property Owned: opening a station or a fleet with "+" opens
  everything below it at once, sub-fleets at every level, instead of one
  level per click. Closing it closes the levels below too. The list still
  starts closed, as in the base game.

Power Glance
  Map > Property Owned: a "gear score" on each fleet leader's row,
  "ATK 9.8k  DEF 677k". ATK is the damage per second the whole fleet keeps
  putting on one target once weapons are hot (MW, best facing of each ship,
  main guns and turrets); DEF is hull + shield of all its ships (MJ). The
  mouse-over has the breakdown (guns and turrets, hull and shield) and the
  burst value, the peak before overheating with missiles included. Options:
  burst instead of sustained on the row, DEF from current hull and shield,
  missiles in ATK, and a combined PWR number. Drones, laser towers and
  ships in internal storage are left out.
  Armed stations get the same on their row: ATK is the strongest side of
  the station (turrets of all modules), DEF its hull + shield generators;
  the mouse-over adds the weakest side, all turrets together and the
  defence drones.

Storage Glance
  Map > Property Owned: ships parked in internal storage stop cluttering
  the list. Stored ships without a commander move out of Unassigned Ships
  into an "In Storage (N)" section at the bottom, closed by default; stored
  ships are shown dimmed, with "In internal storage at <carrier or
  station>" in the mouse-over. Idle Glance does not mark them as idle and
  Power Glance does not count them. Options: grouped, only dimmed, or off.

Faction Power Glance
  Diplomacy > Factions and Relations: a power index for every faction on
  the second line of its row, "Power 5.8k  #1", with the rank. Military =
  S x 1 + M x 3 + L x 12 + XL x 30 (ships owned), Economy = sectors x 10 +
  stations x 5 (weights in ui/settings.lua). The mouse-over has the rank in
  power, military and economy, the counts, and your own power for
  comparison. A second row of sort buttons: Power, Military, Economy (click
  again to reverse). Fog of war (on by default): only ships, stations and
  sectors you know are counted. Counted when the list opens, at most every
  10 minutes of game time (option). Mass traffic, wrecks, drones and laser
  towers are left out.

Inventory Glance
  Safe Deposit Storage console (HQ) and inventory item traders: a "Show"
  filter above the list, by what the items are good for: trade only (no
  recipe uses them, safe to sell), ship mod parts, crafting ingredients,
  diplomacy gifts, crew seminars, mission items, other. The game's own "Retrieve all" and
  "Deposit all" buttons then act only on the items shown, and the Safe
  Deposit shows the value of the shown items still stored. Item traders get
  a "Sell all shown" button (confirm the deal as usual). Categories come
  from the game's own item data.
  The same filter, without buttons, is in Player Information > Inventory
  when it shows the Safe Deposit Storage remotely.

Distance Glance
  On the map, with one or more of your ships or stations selected (outposts
  and stations under construction too), the text next to the mouse cursor
  shows how far the point under it is: "850 m", "4.7 km", "149 km", or
  "8.1 km - 15 km" for several (nearest - farthest). The point is the object
  under the cursor or, in empty space, the spot a "fly here" order would use.
  Stations are measured from their centre. Objects in another sector show
  how many known gates away the cursor is instead: "2 jumps", "1 - 3 jumps",
  or "No known route".
  Hold Shift to add the bearing from the nearest selected object: 0 is the
  sector's north (the top of an unrotated map), clockwise, e.g.
  "4.7 km · 045°".

Agent Glance
  Diplomacy > Agent Actions: the list fits on one screen without scrolling.
  Every action keeps its second line, with a short summary that never wraps
  ("Station module blueprints, from a faction HQ"); the game's full
  description moves into the mouse-over. Rows are slightly lower, and the
  introduction paragraph moves into the mouse-over of "Your level of
  influence". Summaries are in English: with the game in another language
  the original text stays, cut to one line.
  Diplomacy > Factions and Relations gets the same slightly lower rows and
  opens sorted by relation, best first (your own choice of sorting is kept
  until the next game load).
  Agent ranks and skills show their place on the ladder wherever the game
  names them: "Handler 5/6", "Proficient 4/6" (agent details, agent choice
  in actions and events, mission reports, recommended experience). The
  mouse-over of the agent list and of the agent details shows the whole
  ladder and how much experience the next step needs.
  Factions and Relations also shows relations with one decimal, "Ally
  (+23.9)", so you can see how close the next point is.

Personnel Glance
  Player Info > Personnel Management and the Crew tab of ships and stations
  on the map: names are tinted by gender, women pink and men light blue,
  with a small grey F or M before the name (readable without colours).
  Covers captains, managers, ship traders, crew and marines. Personnel
  Management also gets a "Show" dropdown next to "Display skill for role":
  all genders, women only or men only, with correct page count, search and
  sorting. Options: highlight women and men, only women, only men, or off;
  letters and the Show dropdown can be turned off. The gender of crew and
  marines comes from a small mission script, so the very first list after
  loading a game may need a moment to colour them.

SETTINGS

In game: Settings > Extension Options > Glance UI. Requires SirNukes Mod
Support APIs and a loaded game. The main page has the general options
(Glance UI details in the Property Owned tooltips of stations and fleet
leaders only while Shift is held, on by default)
and lists the modules by category (Map, Menus), one line each, marked "(off)" when switched off;
each line opens the page with that module's options. Changes apply immediately and are saved in
your player profile, so they apply to all savegames and to the main menu.

Steam Workshop installs are packed into a catalog, so ui/settings.lua cannot
be edited there: install SirNukes Mod Support APIs to change settings, or the
defaults apply.

For a manual install without SirNukes Mod Support APIs, edit ui/settings.lua (it also holds
a few extra options such as the indicator letter, icon and colours), then
type /reloadui in the chat window or restart the game. Values chosen in the
in-game page take precedence over ui/settings.lua; "Reset all to defaults" on
that page goes back to the file.


REQUIREMENTS

- X4: Foundations 9.00 or later.
- Lua mods must be allowed: Settings > Extensions > disable "Protected UI Mode".
- Optional: SirNukes Mod Support APIs, for the in-game options page.


COMPATIBILITY

- Works with and without kuertee's UI Extensions and HUD.
- Each module wraps a single function of the game's menus and leaves the rest
  untouched. Other mods that rebuild the same lists (Property Owned, order
  queue, savegame list) may conflict.
- Does not change the game's data, ships or economy.
- Not fully compatible with MUIO (modernised user interface overhaul): MUIO
  rebuilds the Property Owned list, so Glance UI's main features (Shield &
  Hull Readout, Idle Glance) can't show there. Some smaller modules still
  work and nothing breaks, but using both is at your own risk.


INSTALL / UNINSTALL

Subscribe on the Steam Workshop, or copy the glance_ui folder into
X4 Foundations\extensions. Safe to add or remove at any time: the mod stores
nothing in savegames that the game needs (only a few helper values for the
options page and Personnel Glance, ignored once the mod is removed).


CHANGELOG

1.07 (2026-12-08)
- Distance Glance: hold Shift to see the bearing too ("4.7 km · 045°", 0 = sector
  north, clockwise)
- Property Owned tooltips of stations and fleet leaders: the lines Glance UI
  adds show only while Shift is held (option "Tooltip details only while
  Shift is held", on by default); single ships always show them
- Power Glance: armed stations show ATK and DEF too (strongest side, hull +
  shield generators), with the weakest side and all turrets in the mouse-over
- Distance Glance: selected objects in other sectors show how many known gates
  away the cursor is ("2 jumps", "1 - 3 jumps", "No known route")
- Inventory Glance: the Show filter also in Player Information > Inventory when
  it shows the Safe Deposit Storage remotely (no transfer buttons there)
- Inventory Glance: new "Crew seminars" filter (seminars were listed as diplomacy gifts)
- Distance Glance: works from selected stations too, outposts and stations under construction included
- Inventory Glance: the Show dropdown only takes the Ware column (it spanned the price and inventory columns too)

1.06 (2026-12-05)
- Agent Glance: relations with one decimal in Factions and Relations,
  "Ally (+23.9)", to see how close the next point is.
- Idle Glance: closed fleets and stations show a red flee icon when one of
  their ships is fleeing.
- New module, Faction Power Glance: power index of every faction (military
  and economy) in Factions and Relations, with rank and sort buttons.
- New module, Inventory Glance: "Show" filter by use in the Safe Deposit
  Storage and at item traders; Retrieve all / Deposit all act on the shown
  items, the Safe Deposit shows the value of the shown items, and traders
  get "Sell all shown". Mission items are never offered for sale.

1.05 (2026-11-28)
- Personnel Glance: crews of ships docked at stations or carriers were not
  read, and part of the gender data was read with the wrong sign, so
  some women showed up as men and the "Men only" page count
  changed as ships docked and undocked. Reported by LynxCDMX on Nexus Mods.
  People not read yet (just hired or moved) are no longer counted as men.
- New module, Power Glance: ATK and DEF of each fleet on its leader row in
  Property Owned (sustained damage on one target, hull + shield), with a
  breakdown and the burst value in the mouse-over.
- Distance Glance: hidden while the mouse is over a window (Property
  Owned, Information, side bars), as the game's own map cursor is.
- New module, Storage Glance: ships in internal storage are grouped in an
  "In Storage" section at the bottom of Property Owned and shown dimmed;
  Idle Glance and Power Glance leave them out.
- Agent Glance: agent ranks and skills numbered on their ladder ("Handler
  5/6", "Proficient 4/6"), with the whole ladder and the experience needed
  for the next step in the mouse-over.

1.04 (2026-11-24)
- New module, Personnel Glance: names tinted by gender (women pink, men
  light blue, F / M letters for colour-blind players) in Personnel
  Management and in the Crew tab of ships and stations, for captains,
  managers, ship traders, crew and marines; a "Show: all genders / women
  only / men only" filter in Personnel Management. Idea from LynxCDMX on
  Nexus Mods.
- New module, Full Expand: in Property Owned, opening a station or fleet
  opens every level below it at once. Prompted by the X4 Discord.
- Agent Glance: Factions and Relations gets slightly lower rows (all
  factions fit without scrolling) and opens sorted by relation, best first.
- Options page reorganised: a short main page with one line per module,
  grouped by category, and a page for each module's options.
- Compatibility note about MUIO.

1.03 (2026-11-22)
- New module, Agent Glance: the diplomacy Agent Actions list fits on one
  screen, with one-line summaries (full text in the mouse-over), slightly
  lower rows and the introduction moved into a mouse-over.
- New module, Distance Glance: on the map, with your ships selected, the
  distance from them to the point under the mouse cursor (same sector).
- Shield & Hull Readout: colour style "Gradient" is now the default. If you
  picked "Steps" in the options, your choice is kept.
- "Shield and hull" display: only the number that is dropping blinks red
  while the ship is under attack (the other keeps its colour). Prompted by a
  question from zlp on the X4 Discord.
- Under attack, numbers blink between red and their own colour (blue shield,
  white or orange hull) instead of red and grey. A hull that is already red
  still blinks against grey.

1.02 (2026-11-17)
- Shield & Hull Readout: new "Colour style" option. "Gradient" blends the
  colours smoothly as shield and hull drop, "Steps" keeps the fixed colours
  (default). Idea from zlp on the X4 Discord.
- Colours are now prepared once in lookup tables instead of being built for
  every number on every frame: lighter on big empires, in both styles.

1.01 (2026-11-15)
- Shield & Hull Readout, "Shield and hull" display: the two numbers now use
  the colours of their bars (white hull, blue shield), faded at 100%, so they
  can be told apart. Thanks to the X4 Discord for the suggestion.
- Numbers use the colours of their bars in both display modes (blue shield,
  white hull, faded at 100%), so the colour alone tells what a number is.
- Mouse over a number for the full status ("Hull 80% · Shield 60%").
- "Shield and hull" display shows the hull first by default (it does not
  regenerate, so it matters most); new option to put the shield first.

1.00 (2026-11-13)
- First release: Shield & Hull Readout, Compact Save List, Trade Glance,
  Mining Glance, Idle Glance, in-game options page.


CREDITS

- Egosoft, for X4: Foundations.
- SirNukes, for the Mod Support APIs that power the options page.
- The folks in the Egosoft Discord #x4_modding channel, for the ideas and
  feedback that shaped this mod.
