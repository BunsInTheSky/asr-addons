ASR Quick Skip 1.0.3  (checked against Azeroth Survivors Reborn 0.8.11)
====================================================================

A compact box you can drag anywhere on screen, with four buttons:

  [ Skip Lvl ]     [ Skip Jewel ]
  [ Auto Jewel ]   [ Store Lvl ]

The box is about half as wide and half as tall as 1.0.2 (192 x 65 instead of
408 x 146). It is semi-transparent by default (45% opacity) so the game shows
through. Hovering the mouse over it makes it fully opaque until the mouse
leaves, so the labels stay easy to read when you use it.

Skip Lvl / Skip Jewel
  Skip the hand that is open right now, so you take its skip gold instead of
  picking a card. Same path as the game's X key (the official "skip" command).
  Each one lights up (gold border, "+N gold") only while the matching hand is
  open: Skip Lvl for a level-up hand, Skip Jewel for a jewelry offer (cache,
  guardian, cursed chest, treasure). Otherwise it is greyed out and says
  "none". If the game is still moving a hand in or out, it may ignore the
  press; click again. Hover a button for its full name.

Auto Jewel
  The game's own Auto-Skip Jewelry Upgrades setting (the Interface menu's
  Azeroth Survivors page). ON = every jewelry offer is skipped for its gold
  without opening the cards. Unlike level-ups, skipped jewelry offers are not
  stored: the game takes the skip gold instead of opening the cards, shows no
  count of them and has no key to open them later. The tooltip says so.
  Click to switch it on or off; it stays as you left it.

Store Lvl
  The game's own Store Level-Ups setting. ON = level-ups no longer stop the
  fight; they are stored (the button shows how many, "ON 2") and the Open
  Level-Ups key (T) opens them. Click to switch it on or off.

The two skip buttons only act when YOU click them. The add-on never clicks by
itself, never picks a card, never rerolls or banishes, and never moves you.
The two switches only change the same two settings you can change in the
game's menu.

Opacity
-------
Default 45%. Two ways to change it, both saved:

  /qskip alpha 0-100     0 is invisible until you hover it, 100 is fully opaque
  - 45% +                small buttons on the title row, in steps of 10

The - / + controls are shown only while the box is unlocked, so a locked box
stays clean. Unlock it (top right) to use them. Hovering always shows the box
at full opacity, even if the saved opacity is 0.

/qskip scale 0.5-2 still changes the size on top of the smaller default.

Install
-------
1. Close the game, or be at the character screen.
2. Copy the ASR_QuickSkip folder into the game's Interface\AddOns folder, so you
   have Interface\AddOns\ASR_QuickSkip\ASR_QuickSkip.toc
3. Start the game and make sure "ASR Quick Skip" is ticked in the AddOns list.
   If the game is already running, type /reload.

Using it
--------
- Drag the box by its title row (or any edge of the box) to move it. Its place
  is saved. The game writes saved variables on /reload, log out or a normal
  exit, so a force-close can lose the last move.
- Lock / Unlock (top right of the box) stops accidental drags.
- It stays clickable on top of the level-up and jewelry cards.

Slash commands: /qskip or /quickskip
  /qskip            show or hide the box
  /qskip show | hide
  /qskip lock | unlock
  /qskip scale 0.5-2   make the box smaller or bigger (default 1)
  /qskip alpha 0-100   opacity (default 45). Mouseover is fully opaque.
  /qskip reset         put it back at the left of the screen, unlocked, scale 1,
                       opacity 45%
  /qskip status        which game hooks it found, the opacity, and which route
                       the last skip took

If the box ever does nothing
----------------------------
Type /qskip status. It lists the game parts it needs (cards frame, Skip button,
the two settings) and says MISSING for any it cannot find. A game update can
rename them. In that case a switch that cannot find its setting greys out and
says "n/a" rather than pretending. Skip uses the game's own "skip" command
first (the same path as the X key). If that command is missing, it falls back
to the game's Skip button.

Known limits
------------
- Opening stored level-ups is still the game's T key; there is no button for it.
- The add-on cannot count auto-skipped jewelry offers: the game gives no signal
  for them.
- The two switches use the game's settings code, which is not part of the
  published addon API, so a future game version could move it.

Changelog
---------
1.0.3  (7 December 2026)
  Smaller box: about half the width and half the height of 1.0.2, with short
  button labels (Skip Lvl, Skip Jewel, Auto Jewel, Store Lvl). Semi-transparent
  by default (45%). Opacity is saved and set with /qskip alpha 0-100 or the
  - / + on the title row while unlocked. Hovering makes the box fully opaque.
  The 1.0.2 skip fix (always the game's "skip" command) is unchanged.

1.0.2  (4 December 2026)
  Skip now uses the game's own "skip" command, the same path as the X key.
  Fixes Skip doing nothing on game 0.8.11, where the official Skip button no
  longer responds to a programmatic click. The official button is only used if
  that command is missing.

1.0.1  (4 December 2026)
  First release, checked against game 0.8.9 and 0.8.10.
