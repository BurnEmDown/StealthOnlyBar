# StealthOnlyBar changelog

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
