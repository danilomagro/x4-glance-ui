# Glance UI

[![Steam Workshop](https://img.shields.io/badge/Steam%20Workshop-Glance%20UI-1b2838)](https://steamcommunity.com/sharedfiles/filedetails/?id=3840144181)
[![Nexus Mods](https://img.shields.io/badge/Nexus%20Mods-Glance%20UI-DA8E35)](https://www.nexusmods.com/x4foundations/mods/2612)
![X4: Foundations 9.00+](https://img.shields.io/badge/X4%3A%20Foundations-9.00%2B-2563EB)
[![License: MIT](https://img.shields.io/badge/license-MIT-06D6A0)](LICENSE)
[![Built with Claude Code](https://img.shields.io/badge/built%20with-Claude%20Code-D97757)](https://claude.com/claude-code)

> Small interface tweaks for **X4: Foundations** that show what matters at a glance and waste no space.

![Property Owned with Glance UI](assets/property_owned.png)

**Status: 1.07**, on the [Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3840144181) and [Nexus Mods](https://www.nexusmods.com/x4foundations/mods/2612). Pure Lua UI plus two small Mission Director scripts: no DLLs, no changes to game data, savegame safe.

---

## What it does

Thirteen independent modules, each one can be switched off.

| Module | Where | What you see |
|---|---|---|
| **Shield & Hull Readout** | Map > Property Owned | A narrow percentage next to every shield/hull bar: blue = shield, white = hull, orange/red when damaged, **blinking red under attack**. Collapsed fleets and stations show the worst status of all their ships. |
| **Compact Save List** | Load / Save menus | Modified savegames take one row instead of two: a small orange **M** before the date, "Modified" moves into the mouse-over. |
| **Trade Glance** | Order queue, Property Owned tooltips | What a trader is about to do (*Sell Turret Components*), before the ware is even in the hold. |
| **Mining Glance** | Order queue, Property Owned tooltips | What a miner is mining (*Mine Ore*, *Mining (auto): Ore, Silicon, Ice*). |
| **Idle Glance** | Property Owned | Ships that are not earning get a mark in front of their name: failed order (with the reason in the tooltip) or no orders at all; closed fleets show a red flee icon when one of their ships is fleeing. |
| **Distance Glance** | Map | With your ships or stations selected, the distance to the point under the mouse cursor appears next to it (*83 km*), on objects and in empty space; *2 jumps* in another sector; hold Shift for the bearing (*045°*). |
| **Full Expand** | Map > Property Owned | Opening a station or fleet opens every level below it at once, instead of one level per click. |
| **Power Glance** | Map > Property Owned | A fleet "gear score" on the leader's row, *ATK 8.4k  DEF 584k*: sustained damage on one target and hull + shield of all its ships, with the burst value in the tooltip. Armed stations too (strongest side, hull + shield generators). |
| **Faction Power Glance** | Diplomacy > Factions and Relations | A power index for every faction (military + economy) with its rank, sortable by Power / Military / Economy; fog of war on by default. |
| **Inventory Glance** | Safe Deposit Storage, item traders | A *Show* filter by use (trade only, ship mod parts, crafting, gifts, crew seminars, mission items); Retrieve all / Deposit all act on the shown items, traders get *Sell all shown*; also in the remote Safe Deposit view (Shift+I). |
| **Storage Glance** | Map > Property Owned | Ships parked in internal storage move into an *In Storage (N)* section at the bottom, closed by default, and are shown dimmed; Idle and Power Glance leave them out. |
| **Agent Glance** | Diplomacy > Agent Actions, Factions and Relations | The Agent Actions list fits on one screen: one-line summaries (full text in the tooltip), slightly lower rows, the introduction moved into a tooltip. Factions and Relations gets lower rows too and opens sorted by relation. Agent ranks and skills are numbered (*Handler 5/6*), with the whole ladder in the tooltip; relations get one decimal (*Ally (+23.9)*). |
| **Personnel Glance** | Personnel Management, ship/station Crew tab | Names tinted by gender (women pink, men light blue, a grey F/M for colour-blind players) for captains, managers, traders, crew and marines, plus a *Show: all / women / men* filter. |

All options live in **Settings > Extension Options > Glance UI** (needs [SirNukes Mod Support APIs](https://steamcommunity.com/sharedfiles/filedetails/?id=2042901274); without it the defaults apply).

| | |
|---|---|
| ![Collapsed fleets](assets/collapsed_summary.png) | ![Shield and hull](assets/shield_and_hull.png) |
| ![Compact save list](assets/compact_save_list.png) | ![Options page](assets/options_page.png) |
| ![Distance Glance](assets/distance_glance.png) | ![Agent Glance](assets/agent_glance.png) |
| ![Personnel Management](assets/personnel_management.png) | ![Crew tab](assets/crew_tab.png) |
| ![Power and Storage Glance](assets/power_and_storage.png) | ![Agent ranks](assets/agent_rank_ladder.png) |
| ![Faction Power Glance](assets/desc/faction_power.png) | ![Inventory Glance](assets/desc/inventory_filter.png) |

---

## Install

- **Steam:** subscribe on the [Workshop page](https://steamcommunity.com/sharedfiles/filedetails/?id=3840144181).
- **Manual / Nexus:** download from [Nexus Mods](https://www.nexusmods.com/x4foundations/mods/2612) or from the [Releases](../../releases) of this repository, and extract into `X4 Foundations\extensions`, so you get `extensions\glance_ui\content.xml`.
- Install from **one source only**: all copies use the same folder and id.
- **Protected UI Mode must be off** (Settings > Extensions), as for every Lua UI mod.

---

## How it works

The game's UI is Lua (Egosoft's `ego_detailmonitor`, `ego_gameoptions` and helper addons). Glance UI does not replace any of those files: every module **wraps one menu function** at load time and post-processes what the original built.

- **Shield & Hull Readout** wraps `menu.createPropertyOwned`. While the original runs, `frame:addTable` is intercepted so the Property Owned table is created with one extra column, and the frame is widened by exactly that column: vanilla columns keep their width. Afterwards every row with a shield/hull bar gets a live text cell; wide rows (headers, modules) get their colspan extended.
- Text cells are re-evaluated every frame, so the per-frame work is kept to a minimum: colours are **precomputed into 0-100 lookup tables** (one per colour style, Gradient by default), and each visible number costs one table lookup. Under attack only the dropping number blinks, alternating red with its own colour.
- "Under attack" is detected from shield/hull drops over the last few seconds, kept in a small history per object.
- **Trade / Mining Glance** read the order parameters (`GetOrderParams`, trade data via `GetTradeData`) and insert a full-width info row while the order queue is built.
- **Idle Glance** reads the order queue, the default order and the order failures (`C.GetOrderFailures`) of every player ship.
- **Faction Power Glance** asks a Mission Director script (`md/glance_ui_factionpower.xml`) to count ships by size, stations and sectors per owner in one pass each (fog of war: `isknown`), weights them in Lua and wraps the diplomacy menu's `createFactions` and `relationSorter`. Relation decimals come the same way (`md/glance_ui_relations.xml`), converted with the game's own UI scale (fixed points, logarithmic interpolation).
- **Inventory Glance** wraps `InventoryTraderMenu.initData` (the Safe Deposit console and item traders share it) to keep the full ware list and show only the filtered categories, so the game's Retrieve all / Deposit all act on them; categories come from `GetWareData` flags (`tradeonly`, `ismodpart`, `iscraftingresource`) and ware tags (`bribe`, `gift`, `missiononly`).
- **Distance Glance** wraps the map's `menu.onUpdate`. Four times a second it reads the object under the cursor (`GetPickedMapComponent`) or the point a "fly here" order would use (`GetMapPositionOnEcliptic2`), measures from the selected ships and stations (same sector; other sectors ask `md/glance_ui_gatedistance.xml` for the known gate distance) and shows the result with `SetMouseOverOverride`, the mechanism the game itself uses for the plot price while placing a station. It stays silent in special map modes and while a context menu is open.
- **Agent Glance** wraps the diplomacy menu's `menu.createEmbassy`: while the list is built, each action's short description is swapped for a one-line summary (only when the game text is the English one), then the rows are made slightly lower and the original text goes into the tooltip.
- **Full Expand** wraps the map's `menu.buttonExtendProperty` (the "+"/"-" handler). The game already keeps every listed object's subordinates in `menu.infoTableData[instance].subordinates`, keyed like the buttons (`tostring(component)` or `fleetunit:<id>`); the wrapper walks that tree and opens (or closes) every level below at once.
- **Agent Glance** also wraps `menu.createFactions`: smaller icons and closer text lines, and the first opening after a load switches the game's sorter to "relation". For agent ranks it wraps `menu.getData` and numbers the rank and skill names the game stores (ladders from `libraries/diplomacy.xml`, names from the game's own text page, so they follow the game language); the agent list's status cell is built as an invisible icon so it can carry the rank on its second line.
- **Power Glance** sums, over a fleet leader and all its subordinates, `C.GetDefensibleDPS` (the call behind the ship Info panel: best facing, weapons hot, turrets included; a second call without heat gives the burst value) and `hullmax + shieldmax`, cached for a few seconds, and appends the result to the leader row when it fits.
- **Storage Glance** wraps `menu.createPropertySection` for the unassigned ships: ships with `isinternallystored` are taken out of the list and drawn afterwards with the game's own `menu.createPropertyRow` under an extra collapsible header.
- **Personnel Glance** wraps `PlayerInfoMenu.createPersonnelInfo` / `getEmployeeList` and the map's `menu.setupCrewInfoSubmenuRows`. Captains, managers and traders are real NPCs: `GetComponentData(npc, "isfemale")`. Service crew and marines are NPC templates whose gender Lua can't read, so a Mission Director script (`md/glance_ui_personnel.xml`) walks `$ship.people.list`, collects the seeds of women and men (`npctemplateentry.isfemale`, `.seed`, docked ships included) into two player blackboard lists and raises a Lua event; Lua matches them with the seeds it gets from `GetRoleTierNPCs`. The *Show* filter runs right after the game's own search filter, before pagination, so page count, search and sorting stay correct.
- **Compact Save List** wraps `menu.addSavegameRow` and draws the "Modified" flag as a single mark instead of a second line.
- **Settings** are owned by Lua and saved in the player profile (`ui.xml` saved variable). The options page is a Mission Director script built on SirNukes' Simple Menu API (a short main page with one link per module, plus one private page per module); it talks to Lua through the NPC blackboard and `raise_lua_event`.

The hooks keep the original function names, so the mod works with and without kuertee's UI Extensions.

---

## Repository layout

```
glance_ui/                  the extension, exactly as it goes into X4 Foundations\extensions
  content.xml               id, version (107 = 1.07), dependencies
  ui.xml                    Lua addon declaration and saved variable
  ui/settings.lua           defaults (also editable by hand on manual installs)
  ui/core.lua               settings store, shared helpers, events
  ui/<module>.lua           one file per module
  md/glance_ui_options.xml  in-game options page (Mission Director)
  md/glance_ui_personnel.xml gender of crew and marines for Personnel Glance
  README.txt                player documentation and changelog
assets/                     screenshots for this README
CHANGELOG.md
```

## Development notes

- The Steam Workshop copy lives in `extensions\glance_ui` (packed `.cat/.dat`), so the source is kept outside the game folder. To test, copy `glance_ui` to `extensions\glance_ui_test`, change the id and name in `content.xml` (e.g. `glance_ui_test`, "Glance UI (TEST)"), switch the Workshop copy off and the test copy on, restart.
- Publishing to the Workshop uses Egosoft's X Workshop Tool: `WorkshopTool.exe update -path <glance_ui> -buildcat -changenote "..."`.
- Versions follow the X4 convention: `content.xml` holds an integer shown as N.NN, increased by one per release.

---

## Credits

- Egosoft, for X4: Foundations.
- SirNukes, for the Mod Support APIs that power the options page.
- The folks in the Egosoft Discord #x4_modding channel, for the ideas and feedback that shaped this mod (the gradient colours came from zlp).
- Built with [Claude Code](https://claude.com/claude-code).

## License

[MIT](LICENSE). X4: Foundations and its assets belong to Egosoft; this repository contains only the mod's own code.
