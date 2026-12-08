ASR Compact UI 1.0.10  (checked against Azeroth Survivors Reborn 0.8.9, 0.8.10, 0.8.11 and 0.8.14)
=================================================================================

Three small blocks that keep what you watch most in one place:

  Main block (centered under the character by default)
   [buffs with stack counts and timers]
   [class icon] [health bar: name, health | percent]
                [thin XP bar: Lv N  percent]
                [Crit  Dmg  Crit Dmg]
                [Luck  Echo Area    ]
   [skull] kills · N/min     [coin] gold / next cache price
   [coin] gold earned   [event coin] count  ·  N/min

  Spell block (its own, just above the main block by default)
   [spell] [spell] [spell]     or stacked, if you switch it to vertical
   Cooldown times sit on the icons; the rank is at the bottom right.

  Jewelry block (its own, to the right of the main block by default)
   [ring] [trinket] [amulet]     or stacked, if you switch it to vertical

Everything is read from the game while you play. The add-on never presses a
button, picks a card, rerolls, moves you or sends anything.

What each part shows
--------------------
- Buffs: your buffs with their stack count (bottom right of the icon) and the
  time left (top of the icon, in seconds, e.g. 3.5; minutes from 60 s).
- Health: your class icon, name and "health | percent". When you have a shield, a
  see-through light-blue fill lies over the health bar, as wide as the shield is
  compared with your max health (never wider than the bar), and "+N" after the
  numbers gives the shield amount. The name and numbers stay on top of it.
  To the right of the bars is your Divine Steed / dash (the brown horse when Shift
  is the steed): a square the height of both bars, with a cooldown swipe, the seconds
  left in the middle, and your charges at the bottom right. It dims while a charge
  is coming back. The icon only shows the state; Shift and your bound key still
  work as they did. The game's own dash button is put away with the other old pieces
  (the "dash" part).
- Experience: a thin bar flush under the health bar, in the same border, filling
  toward the next level. The text is "Lv N  percent", for example "Lv 24  63%".
  Hover it for the exact experience numbers. The class icon spans both bars.
- The six numbers under the bars are exactly the ones in the character window,
  written the same way: Crit (critical strike chance), Dmg (damage),
  Crit Dmg (critical damage), Luck, Echo and Area. Hover one for what it does.
- Spells: the icon of each spell you know, its rank (bottom right) and the time
  until it can be cast again. The icon is dimmed while it waits. Up to 8 spells.
  Hover one for its name, rank and, when the game has one, its description.
- Kills: enemies slain this run, with the run's kills / min after it, for example
  "155  ·  81/min". The rate is the official Run Stats panel's run average
  (kills / the run clock * 60, time spent paused does not count), rounded the
  same way. Hover the line for the last-20-seconds rate that panel also shows.
  A "Kills / min" checkbox in the main block's right-click menu turns the rate
  off, leaving just the kill count. It is on by default.
- Coin with two numbers: your gold / the price of the next cache. The numbers
  are bright when you can afford the cache.
- "earned": all the gold you picked up this run, spent or not.
- Event currency: while a holiday event runs (for example Snowballs in Winter
  Veil) the amount you picked up this run, with its icon, and the collection
  rate on the same line, to the right of the count, in the same colour, for
  example "42  ·  1.3/min". Per minute by default, or per second. It is that
  amount divided by the run's own clock, so time spent paused does not count.
  It shows "-" for the first seconds of a run. With no event running the line
  is empty.
- Jewelry: a borderless, cropped icon for each ring, trinket and amulet you
  are wearing, in the order the game lists them. No rim or backdrop; rarity
  is in the tooltip. An amulet shows its rank. Hover an icon for its name,
  slot and description. In a vertical stack the block is anchored at the top,
  so the first icon stays put and further pieces grow downward.
- Ban highlight: on a level-up spell card, if that spell's duration is already
  at or above its cooldown (permanent uptime), the Ban button under the card
  gets a pulsing gold border and the tooltip "Duration 42s ≥ cooldown 40s,
  safe to ban". A softer green glow appears if taking this card would reach
  that point. It never clicks Ban and does not change the tray's keybinds.
  Turn it off with the main block's right-click menu or /cui banhl off.

Install
-------
1. Close the game, or be at the character screen.
2. Put the ASR_CompactUI folder in the game's Interface/AddOns folder, so that
   ASR_CompactUI/ASR_CompactUI.toc sits directly inside AddOns.
3. Start the game and make sure "ASR Compact UI" is ticked in the AddOns list.
   The main block appears centered under your character during a run; the spell
   block appears just above it, and the jewelry block to its right.
   The game's own bottom-left player frame (orb and bar), its spell action bar,
   its buff row and the gold / snowball row by the minimap are put away at the
   first start (see "Putting away the game's old pieces"). Your keybinds and
   spell casting keep working.
4. To move a block, type /cuedit (see "Moving the blocks").

Moving the blocks
-----------------
Everything starts LOCKED, so nothing moves by accident. To place the blocks:
  1. Type /cuedit. A small panel opens, every block gets a yellow outline and a
     label, and all three are unlocked (they also show outside a run, so you can
     place them).
  2. Drag each block by any part of it, including its icons and numbers. Each
     block moves only itself.
  3. Tick "Lock" in the panel. All three lock, the outlines go and the panel closes.
/cuedit again closes the panel without locking; the X or Esc does the same.

You can also right-click any block (or any of its icons or numbers) for that
block's own settings, even while it is locked. Only left-drag is blocked when
a block is locked. The menu has Lock, Scale, Show, and Reset position; the
spell and jewelry menus also have Horizontal / Vertical; the main menu also
has the snowball rate (per minute or per second), a "Kills / min" checkbox,
"Highlight Ban (duration ≥ cooldown)", and a checkbox for each of the game's
old pieces this add-on replaces. Changes apply at once and are saved.
Close the menu with its X, Esc, or by clicking off it.

Short lock toggles: /cuijl for the jewelry block, /cuisl for the spells block.
Each prints a one-line confirmation, for example "ASR Compact UI: jewelry locked".
The longer /cui trinkets lock|unlock and /cui spells lock|unlock still work, as
do /cui lock and /cui unlock for the main block. Locking all three by command
also closes edit mode.

Each block's place is saved on its own. The game writes saved settings on
/reload, log out or a normal exit, so a force-close can lose the last move.
Out of a run (in the hero menu or a hub) a locked block stays hidden.

Slash commands: /cui  or  /compactui
  /cui                 show or hide the main block
  /cui show | hide
  /cui lock | unlock   lock or unlock the main block
  /cuijl               toggle the jewelry block's lock
  /cuisl               toggle the spells block's lock
  /cuedit              edit mode: unlock all blocks, outlines, a panel with a Lock box
                       (/cuedit again, or /cuedit off, closes it; /cui edit is the same)
  /cui scale 0.5-2     make the main block smaller or bigger (default 1)
  /cui rate sec | min  collection rate per second or per minute (/cui rate with
                       nothing after it switches between the two)
  /cui banhl on | off  highlight Ban on a spell card when that spell's duration
                       is already at or above its cooldown (or a softer glow
                       if taking the card would reach it). /cui banhl switches.
                       On by default.
  /cui default                 list the game's old pieces and whether each is put away
  /cui default hide | show     put away / bring back all of them
  /cui default <part> hide | show
        parts: orb  bar  actions  buffs  gold  spells  dash  build  tally
        (a part name alone switches it: /cui default orb)
  /cui reset           all three blocks back to their defaults under the character,
                       locked, scale 1, spells and jewelry horizontal. It does not
                       change /cui default.
  /cui status          which game parts it found, and what is put away

  /cui spells                   show or hide the spell block
  /cui spells show | hide
  /cui spells lock | unlock
  /cui spells horizontal | vertical     (also h / v)
  /cui spells scale 0.5-2
  /cui spells reset             spell block only, back just above the main block,
                                horizontal, locked, scale 1

  /cui abilities ... is the same as /cui spells ...

  /cui trinkets                 show or hide the jewelry block
  /cui trinkets show | hide
  /cui trinkets lock | unlock
  /cui trinkets horizontal | vertical     (also h / v)
  /cui trinkets scale 0.5-2
  /cui trinkets reset           jewelry block only, back to the right of the
                                main block, horizontal, locked, scale 1

  /cui jewelry ... and /cui jewels ... are the same as /cui trinkets ...

Putting away the game's old pieces (/cui default)
--------------------------------------------------
These are the parts of the game's own screen that this add-on replaces. A fresh
install (and an update from an older version) puts all of them away; every one is
reversible and remembered per part.

  orb      the big level / experience orb of the game's player frame
  bar      the game's long health / experience bar next to it, with its shield
           and cast overlays
  actions  the interface pack's round spell action buttons (the spell row),
           and their cooldown swipes, charge cooldowns and overlay glow. Those
           cooldown frames do not fade with the button (on this client a cooldown
           is a model, and the game sets its alpha back to 0.75 whenever a
           cooldown starts), so they are made transparent one by one.
  buffs    the game's own buff icons: the player-frame row, the interface pack's
           buff header, and the base BuffFrame / temporary-enchant row
  gold     the gold, cache and event currency (snowball) row by the minimap
  spells   the game's own spell bar and the base action buttons at the bottom left
  dash     the game's Divine Steed / dash button (Shift and the keybind still work)
  build    the game's spell bar and its worn-jewelry row (the game's own switch)
  tally    the game's run line: zone, level, kills, gold (the game's own switch;
           it is only used when the default interface pack is not loaded)

How: build and tally use the game's own HUD switch for add-ons. The others have no
such switch, so each is made fully transparent (never hidden or moved, so the game
cannot bring it back by showing it again; if it sets its transparency again it is
put back to invisible within a fifth of a second). Giving a part back restores the
transparency it had.

What keeps working: the spell action bars (the interface pack's row, and the base
action buttons) are secure game bars, so they are only made invisible. They stay
where they are and keep working, so your keybinds and casting are not affected,
in a fight or out of one. The Divine Steed / dash button is also only made
invisible: Shift and your bound key still dash. The buff icons only stop answering
the mouse (no tooltips from invisible icons); that part waits until a fight is over.
If you remove ASR Compact UI, the game shows the parts it put away with its own
switch again on its own.

Not touched at all: the minimap, the run timer / target line, objectives, the damage
meter, the run stats panel, and the kills ring on the minimap. The dash (Shift)
button is only made invisible; Shift itself still works.

If something old is still visible after "/cui default hide", /cui default (or
/cui status) shows, for each part, how many game frames were found and made
transparent, or that its frame is not there.

Known limits
------------
- There is no snowball (event) leaderboard in this add-on. The game shows that
  board only in its own Event Shop window and does not give add-ons the numbers.
- Jewelry boxes do not show a proc or cooldown overlay. The game's own jewelry
  row has none, and the timers the add-on API publishes are the talents' clocks,
  not jewelry's.
- Buffs follow the game's own rule outside a fight: ones with a timer, or with
  more than one stack. Permanent single-stack ones are left out.
- The collection rate is the run average (amount / run time), not the last few seconds.
- Kills / min on the kills line is the run average (kills / run time * 60), the
  same formula as the Run Stats panel's "run" number. The last-20-seconds rate
  that panel also shows is in the tooltip, computed the same way (a rolling
  { time, kills } window).
- The class icon, buff, spell and jewelry icons come from the game's own pictures;
  if one is missing you see a question mark.
- It reads the game's own add-on tables, which a future game version could change.
  /cui status says MISSING for any part it cannot find, and that part stays blank
  instead of showing a guess.
