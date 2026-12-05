ASR Quick Skip 1.0.2  (checked against Azeroth Survivors Reborn 0.8.11)
====================================================================

A small box you can drag anywhere on screen, with four big buttons:

  [ Skip Level-Up ]            [ Skip Jewelry Upgrade ]
  [ Auto-Skip Jewelry Upgrades ]   [ Store Level-Ups ]

Skip Level-Up / Skip Jewelry Upgrade
  Skip the hand that is open right now, so you take its skip gold instead of
  picking a card. Same path as the game's X key (the official "skip" command).
  Each one lights up (gold border, "+N gold") only while the matching hand is
  open: Skip Level-Up for a level-up hand, Skip Jewelry Upgrade for a jewelry
  offer (cache, guardian, cursed chest, treasure). Otherwise it is greyed out
  and does nothing. If the game is still moving a hand in or out, it may ignore
  the press; click again.

Auto-Skip Jewelry Upgrades
  The game's own setting of that name (the Interface menu's Azeroth Survivors
  page). ON = every jewelry offer is skipped for its gold without opening the
  cards. Unlike level-ups, skipped jewelry offers are not stored: the game takes
  the skip gold instead of opening the cards, shows no count of them and has no
  key to open them later. The button says so ("ON - gold taken, none stored"). Switch it OFF to see the cards
  again. Click to switch it on or off; it stays as you left it.

Store Level-Ups
  The game's own setting of that name. ON = level-ups no longer stop the fight;
  they are stored (the box shows how many) and the Open Level-Ups key (T)
  opens them. Click to switch it on or off.

Skip Level-Up and Skip Jewelry Upgrade only act when YOU click them. The add-on
never clicks by itself, never picks a card, never rerolls or banishes, and
never moves you. The two switches only change the same two settings you can
change in the game's menu.

Install
-------
1. Close the game, or be at the character screen.
2. Copy the ASR_QuickSkip folder into the game's Interface\AddOns folder, so you
   have Interface\AddOns\ASR_QuickSkip\ASR_QuickSkip.toc
3. Start the game and make sure "ASR Quick Skip" is ticked in the AddOns list.
   The box appears at the left of the screen.

Using it
--------
- Drag the box by its title bar (or any edge of the box) to move it. Its place is
  saved. Note the game writes saved variables on /reload, log out or a normal
  exit, so a force-close can lose the last move.
- Lock / Unlock (top right of the box) stops accidental drags.
- It stays clickable on top of the level-up and jewelry cards.

Slash commands: /qskip or /quickskip
  /qskip            show or hide the box
  /qskip show | hide
  /qskip lock | unlock
  /qskip scale 0.5-2   make the box smaller or bigger (default 1)
  /qskip reset         put it back at the left of the screen, unlocked, scale 1
  /qskip status        which game hooks it found, and which route the last skip took

If the box ever does nothing
----------------------------
Type /qskip status. It lists the game parts it needs (cards frame, Skip button,
the two settings) and says MISSING for any it cannot find. A game update can
rename them. In that case a switch that cannot find its setting greys out and
says "not available" rather than pretending. Skip uses the game's own "skip"
command first (the same path as the X key). If that command is missing, it
falls back to the game's Skip button.

Known limits
------------
- Opening stored level-ups is still the game's T key; there is no button for it.
- The add-on cannot count auto-skipped jewelry offers: the game gives no signal for them.
- The two switches use the game's settings code, which is not part of the
  published addon API, so a future game version could move it.

Changelog
---------
1.0.2  (4 December 2026)
  Skip now uses the game's own "skip" command, the same path as the X key.
  Fixes Skip doing nothing on game 0.8.11, where the official Skip button no
  longer responds to a programmatic click. The official button is only used if
  that command is missing. Auto-Skip Jewelry Upgrades and everything else is
  unchanged.

1.0.1  (4 December 2026)
  First release, checked against game 0.8.9 and 0.8.10.
