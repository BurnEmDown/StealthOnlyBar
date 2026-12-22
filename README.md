# StealthOnlyBar

A separate action bar for **World of Warcraft: Forever** (1.60.1) that only appears while you're
stealthed: Stealth, Vanish, Prowl or Shadowmeld. Your main action bar is never changed.

## Install
Extract the zip into `World of Warcraft/_forever_/Interface/AddOns/`, so the folder is
`AddOns/StealthOnlyBar/`. Restart the game.

## Setup
1. Type `/sob` or click the minimap button to open the settings window.
2. On the **Bar** tab, turn on **Setup mode**. The bar stays visible; drag your stealth abilities
   onto it and drag the blue handle to move it.
3. On the **Keys** tab, either pick a bar under **Copy key bindings from** and press **Copy**, or
   click a slot and press a key.
4. Turn off Setup mode. The bar now shows only while you're stealthed.

## Commands
| Command | What it does |
|---|---|
| `/sob` | Open or close the settings window |
| `/sob config` / `/sob lock` | Setup mode on / off |
| `/sob page <1-15>` | Advanced: raw action page (the window names them by action bar) |
| `/sob scale <0.5-2>` | Bar scale |
| `/sob rows <1-12>` | Number of rows |
| `/sob spacing <0-20>` | Space between buttons |
| `/sob keys 1 2 3 4 5 E Q T F R C X` | Keys for buttons 1-12 while stealthed |
| `/sob takeover on\|off` | Use the stealth keys while stealthed |
| `/sob empty on\|off` | Show empty slots |
| `/sob minimap` | Show or hide the minimap button |
| `/sob reset` | Reset position and layout |
| `/sob debug` | Show bar state, slots and keys (for bug reports) |

## Notes
- Showing, hiding and the stealth keys work in combat, including Vanish mid-fight.
- Settings, layout and keys can't be changed in combat; changes made then apply when combat ends.

## Development
The addon files sit at the top of the repository. `art/` (icon and logo sources), `tests/`
(a stubbed-API test run: `pip install lupa`, then `python tests/run_tests.py`) and `docs/` are
left out of the release zip by `.pkgmeta`.

Copyright (c) 2026 Amit Reuveni. All rights reserved. See LICENSE.txt.
