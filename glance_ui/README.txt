Glance UI 1.02 for X4: Foundations 9.00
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
    blinking red   under attack: shield or hull dropped in the last seconds
  Mouse over a number for the full status, e.g. "Hull 80% · Shield 60%".
  Collapsed fleets and stations show the worst status among all their
  subordinates, so an escort under attack inside a closed fleet is not missed.
  Single-number mode (default) shows the hull if damaged, otherwise the shield;
  "both" mode shows "<hull> <shield>" in the colours of their bars (white
  hull, blue shield), faded while at 100%; the order can be swapped in the
  options.
  Colour style "Steps" (default) uses the fixed colours above; "Gradient"
  blends them smoothly as shield and hull drop (shield blue to orange, hull
  white to orange to red). Both styles cost the same: the colours are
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
  Collapsed fleets and stations are marked when one of their ships is.


SETTINGS

In game: Settings > Extension Options > Glance UI. Requires SirNukes Mod
Support APIs and a loaded game. Changes apply immediately and are saved in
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


INSTALL / UNINSTALL

Subscribe on the Steam Workshop, or copy the glance_ui folder into
X4 Foundations\extensions. Safe to add or remove at any time: the mod stores
nothing in savegames.


CHANGELOG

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
