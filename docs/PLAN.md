# StealthOnlyBar — plan

An addon for **World of Warcraft: Forever** (client 1.60.1, `## Interface: 16001`) that adds a
separate action bar that is only visible, and only usable, while you are stealthed.

## What the research says

- Forever runs on Blizzard's **modern (Mainline / Midnight-era) UI code**, not the Classic Era
  code. So the modern secure templates are available (`ActionBarButtonTemplate`,
  `SecureHandlerStateTemplate`, `RegisterStateDriver`), and the Midnight "addon disarmament"
  rules apply. Secure action buttons and macro-condition state drivers are exactly what those
  rules still allow. Addons can't decide what to cast, but they can show a button to press.
- TOC: `## Interface: 16001`. A `_Forever.toc` (or `_Camelot.toc`) suffix is also accepted.
- The macro condition `[stealth]` is true for Stealth, Vanish, Prowl and Shadowmeld, and it's
  evaluated by the secure state driver. So **showing and hiding works in combat**. Vanishing
  mid-fight brings the bar up.
- Classic-style rogues page the main bar to **action page 7 (slots 73–84)** in stealth
  (`[bonusbar:1]`). On the Forever beta that swap was reported as broken for the default UI
  (see the "Stealthbarfix" addon). A separate bar sidesteps that issue completely.
- Established bar addons (Bartender4, Dominos, PageBoy) do stealth paging through the same
  secure state-driver mechanism. That's our model.

## Design

| Piece | How |
|---|---|
| Bar frame | `SecureHandlerStateTemplate` header, holds 12 buttons |
| Buttons | `ActionBarButtonTemplate` (Blizzard's own button: icon, cooldown, range, usable, drag & drop) with an explicit `action` attribute pointing at one action page |
| Show/hide | `RegisterStateDriver(header, "stealth", "[stealth] on; off")`. `_onstate-stealth` shows/hides in the restricted environment, so it's combat-safe |
| Which slots | One 12-slot action page, configurable. Default: page 7 (slots 73–84, the rogue's existing stealth page, so an existing setup carries over). Druids default to page 10 so they don't collide with the Cat Form bar |
| Key bindings | (a) `Bindings.xml` gives each button its own entry under Key Bindings › AddOns. (b) Optional **takeover** mode: while stealthed, the keys bound to Action Button 1–12 press the stealth bar instead. This is done with `SetBindingClick` inside the secure state handler, so it works in combat |
| Setup mode | `/sob config` forces the bar visible (out of combat) so you can drag spells onto it and move it |
| Saved settings | `StealthOnlyBarDB`: page, position, scale, columns, spacing, takeover |
| Combat lockdown | Every change to attributes, layout or state drivers is queued until `PLAYER_REGEN_ENABLED` if you're in combat |

## Milestones

1. **Skeleton (done in this first pass):** TOC, Bindings.xml, Core.lua with the bar, the state
   driver, the config mode, the slash commands, saved position, and the takeover keys.
2. **In-game verification (needs you, since I can't run the client):** load on a rogue, check
   the list below, and report any Lua errors (`/console scriptErrors 1`).
3. **Done (0.2–0.3):** custom stealth keys (`/sob keys …`), a settings window (`/sob`) with
   sliders, checkboxes and a click-then-press key grid, and a library-free minimap button
   (left-click: settings; right-click: setup mode; drag to move), plus an addon-compartment entry.
4. **Polish:** fade-in, a "hide empty buttons" toggle, Masque
   support, a second optional page for Shadowmeld vs Stealth, and a CurseForge packaging
   `.pkgmeta`.

## In-game test checklist

- [ ] Addon loads with no errors and isn't marked "out of date".
- [ ] `/sob config` shows the bar, spells can be dragged onto it, and it can be moved.
- [ ] `/sob lock` hides it. Stealth shows it, unstealth hides it.
- [ ] Vanish **in combat** shows it (the state driver is working).
- [ ] Buttons show cooldowns, range colouring and usability. Clicking casts.
- [ ] Key Bindings › AddOns › StealthOnlyBar bindings work.
- [ ] `/sob takeover on`: keys 1–=, pressed while stealthed, hit the stealth bar, and go back to normal when you leave stealth, in and out of combat.
- [ ] `/reload` while in combat doesn't throw errors (setup is deferred until combat ends).

## Known risks / things to confirm in game

- Blizzard's `ActionBarButtonTemplate` internals change between builds. If Forever's version
  doesn't refresh from the `action` attribute, the fallback is to drive the button art ourselves
  from `ACTIONBAR_SLOT_CHANGED` and related events.
- Empty-slot visibility (the "grid") is handled by Blizzard's mixin. Config mode calls
  `ShowGrid` if it exists.
- If Blizzard fixes the default stealth swap, the main bar *and* this bar will both show page 7
  while stealthed. If that's unwanted, choose another page (`/sob page 9`, say).
