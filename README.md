# ASR Add-ons

Fan-made community add-ons for [Azeroth Survivors Reborn](https://azreborn.com/).

These are not official game files. They do not play the game for you, and they do not send anything to the server.

## What's in this repo

- **ASR Quick Skip 1.0.3** — A compact movable box (about half the size of 1.0.2) with buttons to skip a level-up or jewelry upgrade, plus the game's own Auto-Skip Jewelry Upgrades and Store Level-Ups switches. Semi-transparent by default (45%) and fully opaque on mouseover; set the opacity with `/qskip alpha 0-100` or the - / + on the title row while unlocked. Skip uses the same path as the X key, so it works on game 0.8.11 and later.
- **ASR Hitboxes 1.2.2** — Draws a ring on each nearby enemy's hitbox, a gold ring at your own body radius, and your melee reach, with optional spell range rings. Display only.
- **ASR Compact UI 1.0.10** — A compact HUD in three movable blocks: buffs, health, experience and the six character-window stats, plus kills, gold and event currency; your spells with rank and cooldown; and your rings, trinkets and amulets. Read-only. 1.0.10 shows a shield as a see-through light-blue overlay on the health bar and hides the original ability bar's cooldown swipes. Checked against game 0.8.14.

You can install any combination of the three.

## Install

1. Close the game, or sit at the character screen.
2. Download the zip for the add-on you want from [Releases](https://github.com/BunsInTheSky/asr-addons/releases).
3. Extract it into the game's `Interface/AddOns` folder, so you have (for example) `Interface/AddOns/ASR_QuickSkip/ASR_QuickSkip.toc`.
4. Restart the game, tick the add-on in the AddOns list, and start a run.

## Updating

Close the game, download the new zip from Releases, and extract it into `Interface/AddOns` so it replaces the old folder. Your settings are stored by the game and are kept.

## Commands

- Quick Skip: `/qskip` or `/quickskip` shows or hides the box. Also `status`, `lock`, `unlock`, `scale`, `alpha 0-100`, and `reset`.
- Hitboxes: `/hitbox` or `/hitboxes` toggles the rings. `/hitbox help` and `/hitbox status` cover the rest.
- Compact UI: `/cui` or `/compactui` shows or hides the main block. `/cuedit` lets you place the blocks. `/cui status` shows what it found.

Each add-on folder also has its own readme with the full command list.

## License

MIT. See [LICENSE](LICENSE).
