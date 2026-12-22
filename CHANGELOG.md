# StealthOnlyBar changelog

## 1.0.0
First stable release. Since 0.4.8:
- New settings window in a dark "shadow" theme, with Bar, Keys and General tabs.
- Bar tab: a live preview of the stealth bar with your real icons, simple on/off switches, and
  sliders with - and + buttons.
- "Buttons from": choose what the stealth bar shows by action bar name ("Action Bar 1 - stealth
  page" by default, or Action Bars 1-8) instead of a page number.
- Keys tab: each slot shows its ability's icon and name, with its key in a badge.
- Tooltips on every control; the window remembers its position and last tab.

## 0.4.11
- "Spells from" renamed to "Buttons from": action bars hold items and macros too, not just spells.

## 0.4.10
- "Action page" (a 1-15 slider) is now "Spells from", a list named by action bar:
  "Action Bar 1 - stealth page" (the default), then Action Bars 1-8. No page numbers, and no
  pages players can't place spells on. Druids see "Action Bar 1 - Cat Form page".
- Picking an action bar shows that bar's spells on the stealth bar; the tooltip explains that
  they're shared, and suggests hiding that bar in Edit Mode.
- New druid installs default to the Cat Form page (where Prowl lives). A page outside the list,
  set by /sob page or an older version, keeps working and shows as "Page N (custom)".

## 0.4.9
- New "shadow" settings window: a dark violet theme with the addon icon in the title bar, and
  Bar / Keys / General tabs instead of one tall window.
- Bar tab: a live preview of the bar (real icons and row layout), on/off switches with a short
  explanation, and sliders with - and + buttons.
- Keys tab: each slot shows its ability's icon and name, with its key in a badge; the slot you're
  setting shows "Press a key".
- General tab: minimap button switch and the main chat commands.
- Tooltips on every control. The window remembers its position and last tab.

## 0.4.8
- Fixed: stealth bar buttons looked pressed but didn't use the action (0.4.7). Blizzard's button
  art template brings a flyout click script, and it was overriding the secure click. The secure
  template now comes last, as in Blizzard's own action buttons.
- The stealth handler now sets key bindings before showing the bar, and the addon no longer hooks
  the secure bar frame, so no addon code runs inside the secure stealth handler.

## 0.4.7
- Fixed a Lua error in combat from Blizzard's action buttons ("Secret values are only allowed
  during untainted execution" in SetCooldown). The stealth bar no longer uses Blizzard's action-bar
  button, which joined Blizzard's shared action-bar updates and spread taint to Blizzard's own
  bars. The buttons are now secure click buttons with Blizzard's button art, and the addon updates
  icons, cooldowns (via duration objects), counts, usability, range and tooltips itself.
- Empty slots are faded out instead of hidden, which also works in combat.

## 0.4.6
- Release preparation: author, license, README and changelog.
- New addon icon: the Stealth icon tinted violet, with an action-bar mark along the bottom.

## 0.4.5
- The minimap button draws its icon larger (22 px) with a round mask, so it reads better.

## 0.4.4
- "Buttons per row" is now "Number of rows" (1-12). Uneven counts put the extra buttons in the top rows.
- Saved layouts from earlier versions are converted automatically.
- `/sob cols` is replaced by `/sob rows`.

## 0.4.2 - 0.4.3
- Escape closes the settings window.
- First custom addon icon.

## 0.4.1
- Fixed: a key slot could only be set once. Key capture now uses one dedicated capture layer,
  and the key you press while setting a slot no longer reaches the game.

## 0.4.0
- "Copy key bindings from" a chosen action bar (Action Bar 1-8), shown with each bar's bound-key count.
- `/sob debug` diagnostic command.
- Stealth buttons now receive both key-down and key-up clicks, as the modern client expects.

## 0.3.0
- Settings window (`/sob`) with sliders, checkboxes and a click-then-press key grid.
- Minimap button (left-click: settings, right-click: setup mode, drag: move) and addon-compartment entry.

## 0.2.0
- Custom stealth keys (`/sob keys 1 2 3 4 5 E Q T F R C X`): while stealthed, these keys press
  the stealth bar; the main action bar is not changed.

## 0.1.0
- First version: a separate 12-button bar shown only while stealthed (Stealth, Vanish, Prowl,
  Shadowmeld), works in combat, configurable action page, setup mode, key bindings.
