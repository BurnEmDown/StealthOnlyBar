<!--
CURSEFORGE PROJECT FIELDS
Name:      StealthOnlyBar
Summary:   A separate action bar that appears only while you're stealthed, using your own keys, so your main bar never changes.
Category:  Action Bars
License:   All Rights Reserved
Logo:      StealthOnlyBar_Logo_448.png
File:      StealthOnlyBar-0.4.6.zip  |  Flavor: Forever  |  Game version: 1.60.1  |  Release type: Beta or Release
Changelog: paste the 0.4.6 section of CHANGELOG.md

Everything below this comment is the project description. Paste it with the Markdown editor.
-->

# StealthOnlyBar

**A separate action bar that only shows up while you're stealthed, and lets your normal keys press it, without touching your main bar.**

## Features

Stealth, Vanish, Prowl or Shadowmeld, and your stealth bar appears. Step out of the shadows and it's gone. Your main action bar stays exactly where it is, with exactly what's on it: no page flipping, no shuffling.

**Same keys, different bar.** Tell StealthOnlyBar which keys to use (say 1-5 and E, Q, T, F, R, C, X) and while you're stealthed those keys press the stealth bar instead. The moment you leave stealth they go back to your main bar. Your muscle memory stays the same; the buttons under your fingers change.

**Works in combat.** Visibility and keys are handled by the game's own secure system, so a Vanish mid-fight brings the bar up instantly, and the keys follow.

**Easy setup.**
- Settings window with everything in one place: `/sob` or the minimap button.
- Setup mode keeps the bar visible so you can drag abilities onto it and move it around.
- Copy key bindings straight from any of your action bars, or click a slot and press a key.
- Pick the number of rows (1-12), the scale and the spacing.
- Right-click the minimap button to jump in and out of setup mode.

## Why StealthOnlyBar exists

The classic rogue setup flips your whole main bar to a stealth page. That's fine until you want your everyday abilities to stay put, or the swap just doesn't happen. StealthOnlyBar gives stealth its own bar instead, and borrows your keys only while you need them.

## Status

This is a young addon for a young game. It's been built carefully against the WoW Forever UI, but Forever is still changing. If something doesn't work, type `/sob debug` while stealthed and post the output (or a screenshot) in the comments, along with what you expected to happen.

## Commands

- `/sob`: open the settings window
- `/sob config` / `/sob lock`: setup mode on / off
- `/sob keys 1 2 3 4 5 E Q T F R C X`: set your stealth keys from chat
- `/sob rows <1-12>`, `/sob scale <0.5-2>`, `/sob spacing <0-20>`: layout
- `/sob page <1-15>`: which action page the bar uses
- `/sob minimap`: show or hide the minimap button
- `/sob reset`: reset position and layout
- `/sob debug`: bar state, slots and keys, for bug reports

## Install

Install with the CurseForge app, or extract the zip into `World of Warcraft/_forever_/Interface/AddOns/` so you have `AddOns/StealthOnlyBar/`. Restart the game, then type `/sob`.
