# Glance UI changelog

## 1.07 (2026-12-08)
- Power Glance: armed stations get ATK and DEF too, on their sector line. ATK is the strongest of the station's six sides (`C.GetDefensibleDPS` on the station; a station can't turn), DEF is hull + shield generators (the station and its modules report no shield of their own). The mouse-over adds the weakest side, all turrets together (encyclopedia values; missile turrets counted apart) and the defence drones; "ATK -" while the turrets are still being built. Option "Also on armed stations".
- Distance Glance: measures from selected stations, outposts and construction sites too (a site without modules is not yet a "station" for the game); with the cursor in another sector it shows how many known gates away it is ("2 jumps", "1 - 3 jumps", "No known route", via a Mission Director script); hold Shift for the bearing from the nearest selected object ("4.7 km · 045°", 0 = sector north, clockwise).
- Inventory Glance: new "Crew seminars" filter (they were listed as diplomacy gifts); the same filter, without buttons, in the remote Safe Deposit view (Player Information > Inventory, Shift+I), where the game's Total Value follows it; the dropdown only takes the Ware column.
- Property Owned tooltips of stations and fleet leaders: the lines Glance UI adds show only while Shift is held (option "Tooltip details only while Shift is held" under General, on by default); fleet leaders keep the game's own line, single ships always show the details.

## 1.06 (2026-12-05)
- New module, **Faction Power Glance**: a power index for every faction in Diplomacy > Factions and Relations (Military = S x1 + M x3 + L x12 + XL x30, Economy = sectors x10 + stations x5), with rank, a Power / Military / Economy sort row, your own power in the tooltip, and a fog-of-war option (on by default). Counting is done by a Mission Director script on request, at most every 10 minutes of game time.
- New module, **Inventory Glance**: a "Show" filter by use (trade only, ship mod parts, crafting ingredients, diplomacy gifts, mission items, other) in the Safe Deposit Storage console and at item traders; the game's Retrieve all / Deposit all act on the shown items, the Safe Deposit shows their value, traders get "Sell all shown". Mission items are never offered for sale.
- Agent Glance: relations with one decimal ("Ally (+23.9)"), read from the game's real relation values and the game's own UI scale.
- Idle Glance: closed fleets and stations show a red flee icon when one of their ships is fleeing.

## 1.05 (2026-11-28)
- New module, **Power Glance**: a fleet "gear score" on the fleet leader's row in Property Owned, ATK (sustained damage on one target, MW) and DEF (hull + shield, MJ), with guns/turrets, hull/shield and the burst value in the mouse-over. Options: burst on the row, DEF from current values, missiles in ATK, combined PWR.
- New module, **Storage Glance**: ships in internal storage without a commander move into an "In Storage (N)" section at the bottom of Property Owned (closed by default); stored ships are shown dimmed with their carrier or station in the mouse-over; Idle Glance and Power Glance leave them out. Options: grouped, dimmed, off.
- Agent Glance: agent ranks and skills numbered on their ladder ("Handler 5/6", "Proficient 4/6") wherever the game names them; the rank also shows in the agent list and in the agent choice of actions and events; the mouse-over shows the whole ladder and the experience needed for the next step.
- Personnel Glance: crews of ships docked at stations or carriers were not read, and part of the gender data was read with the wrong sign, so some women showed up as men. Reported by LynxCDMX on Nexus Mods.
- Distance Glance: hidden while the mouse is over a window, as the game's own map cursor is.

## 1.04 (2026-11-24)
- New module, **Personnel Glance**: names tinted by gender (women pink, men light blue, a small grey F/M for colour-blind players) in Personnel Management and in the Crew tab of ships and stations, for captains, managers, ship traders, crew and marines; a "Show: all genders / women only / men only" filter in Personnel Management. Idea from LynxCDMX on Nexus Mods.
- New module, **Full Expand**: in Property Owned, opening a station or fleet opens every level below it at once. Prompted by the X4 Discord.
- Agent Glance: Factions and Relations gets slightly lower rows (all factions fit without scrolling) and opens sorted by relation, best first.
- Options page reorganised: a short main page with one line per module, grouped by category, and a page for each module's options.
- Compatibility note: not fully compatible with MUIO (it rebuilds Property Owned, so Readout and Idle can't show there).

## 1.03 (2026-11-22)
- New module, **Distance Glance**: on the map, with your ships selected, the distance from them to the point under the mouse cursor (same sector).
- New module, **Agent Glance**: the diplomacy Agent Actions list fits on one screen, with one-line summaries (full text in the mouse-over), slightly lower rows and the introduction moved into a mouse-over.
- Shield & Hull Readout: colour style "Gradient" is now the default. If you picked "Steps" in the options, your choice is kept.
- "Shield and hull" display: only the number that is dropping blinks red while the ship is under attack. Prompted by a question from zlp on the X4 Discord.
- Under attack, numbers blink between red and their own colour instead of red and grey; a hull that is already red still blinks against grey.

## 1.02 (2026-11-17)
- Shield & Hull Readout: new "Colour style" option. "Gradient" blends the colours smoothly as shield and hull drop, "Steps" keeps the fixed colours (default). Idea from zlp on the X4 Discord.
- Colours are now prepared once in lookup tables instead of being built for every number on every frame: lighter on big empires, in both styles.
- First release on Nexus Mods.

## 1.01 (2026-11-15)
- Shield & Hull Readout: numbers use the colours of their bars in both display modes (blue shield, white hull, faded at 100%), so the colour alone tells what a number is.
- Mouse over a number for the full status ("Hull 80% · Shield 60%").
- "Shield and hull" display shows the hull first by default (it does not regenerate, so it matters most); new option to put the shield first.

## 1.00 (2026-11-13)
- First release: Shield & Hull Readout, Compact Save List, Trade Glance, Mining Glance, Idle Glance, in-game options page.
