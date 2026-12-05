# ASR Hitboxes 1.2.2 (Azeroth Survivors Reborn 0.8.6)

Shows every nearby **hostile** enemy's **hitbox** (its `body_radius`) as a thin ring on the ground, a **thick gold ring plus a centre dot at your own body radius**, plus your **melee reach** ring and any spell range rings you add. A mob's ring turns **green** while you can hit it with a melee strike.

Pets, ghouls, minions, totems, shop / vanity companions and other friendlies do **not** get a ring (toggle with `/hitbox friendly on` if you ever want them). Run pickups — XP orbs, gold, magnets, runes and caches — and environmental objects — Northrend bonfires, the unhittable Outland Fel Reaver, hub wave-ring pillars, Cataclysm vortices — also get **no** ring, even with `/hitbox friendly on`. A pickup or bonfire that sits inside your melee reach used to turn **green** because that colour is “in melee reach”, not a friendly colour.

All of your range rings are **static**: no rotation, no orbiting markers. The 4-piece orbs indicator is a plain still ring around your current melee target. `/hitbox spin on` is an optional extra (four small markers on the set's 0.784 yd / 1 s orbit); it is off by default.

Display only: it reads positions the client already has and draws textures. It casts nothing, moves nothing, binds no keys, and sends nothing to the server or other players.

## Install
1. Close the game (or be at the character screen).
2. Copy the `ASR_Hitboxes` folder from the zip into the game's `Interface/AddOns/` folder
   (next to `AzerothSurvivors` and `AzerothSurvivorsAPI`), so you have
   `Interface/AddOns/ASR_Hitboxes/ASR_Hitboxes.toc`.
3. Start the game, make sure **ASR Hitboxes** is ticked in the AddOns list, and start a run.
   Type `/hitbox status` to check it found the API.

A 1.0.0 or 1.1.0 save is upgraded on first load and will turn your body ring **on** even if a stale variable had it off. After that, `/hitbox self off` is honoured. A 1.2.0 (or earlier) save that still has the old 0.5 yd body size (or no custom size) is migrated to the new 1.5 yd default; a custom size other than 0.5 yd is kept.

## Commands
| Command | What it does |
|---|---|
| `/hitbox` | Toggle everything on/off (`/hitbox on`, `/hitbox off`) |
| `/hitbox status` | What's on, your reach, your body radius, extra rings with their live yards, which API it found |
| `/hitbox mobs` | Toggle the enemy rings |
| `/hitbox max <1-100>` | Draw the nearest N enemies (default 40) |
| `/hitbox self` | Toggle your own body-radius ring (`/hitbox self on`, `/hitbox self off`; default on) |
| `/hitbox self <yd>` / `self reset` | Override your body radius (default 1.5 yd; engine collision is 0.5 yd) |
| `/hitbox friendly` | Also draw rings on pets / ghouls / shop pets / totems (`/hitbox friendly on`, `off`; default off) |
| `/hitbox spin` | Optional orbiting markers on the 4-pc imbue path (`/hitbox spin on`, `/hitbox spin off`; default off) |
| `/hitbox range` | Toggle your reach rings (melee reach + extras) |
| `/hitbox range add <spell>` | Add a ring: key or English name, e.g. `frost shock`, `fire nova`, `magma totem`, `orbs`, `storm` |
| `/hitbox range remove <spell>` / `clear` / `list` | Remove one / all extras / list your class's spells |
| `/hitbox reach <yd>` / `reach reset` | Override the melee reach (default 10 yd) |
| `/hitbox rate <2-20>` | Enemy list refreshes per second (default 8) |
| `/hitbox alpha <0.1-1>` | Ring opacity (your body ring stays at least 0.7 so it remains visible) |
| `/hitbox world on/off` | Experimental: your *reach* rings as true ground rings via the map editor's `AZS_EditorRing`. Your body ring always stays a screen-space overlay so it cannot disappear. |

Colours: white = normal, orange = elite, red = boss/guardian, **green = in melee reach**.
Your rings: **gold = your body radius** (thick ring + centre dot, drawn on top), blue = melee reach, then yellow, purple, teal, pink, green for the extras in the order added.

Good Enhancement set: `/hitbox range add frost shock`, `/hitbox range add fire nova`,
`/hitbox range add orbs` (4-pc Elemental Imbue: a static 8 yd ring round the enemy you're hitting),
`/hitbox range add storm` (8-pc Elemental Storm: 15 yd round you, area-scaled).

## How friendlies are hidden
A unit is treated as friendly (no mob ring) if any of these is true, unless you turn `/hitbox friendly on`:

1. `player` flag, or its guid is the hero, a party/raid member, `UnitGUID("pet")`, or a party/raid pet.
2. Live combat summons in `AZS_PETS` / `AZS_GetSummons`, matched by creature `entry` or the low 24 bits of the guid (`id`).
3. Shop / vanity companion: creature entry `9100 + place`. 0-based and 1-based place are both listed; the 9100-9199 band has no zone creatures in 0.8.5. The Sprite Darter shop pet is 9106 (0-based) or 9107 (1-based).
4. Undocumented `AZS_WorldUnits` fields, if a future client sets them: `pet`, `companion`, `minion`, `totem`, `friendly`, `hostile == false`, `reaction >= 4`, `kind` in pet/companion/minion/totem/summon, or an `owner` / `summoner` guid.
5. Set-bonus marker entries in 990000-990999 (not enemies).
6. A name in the friendly-name table (companions, combat pets, totems, every locale). If that name is also a zone enemy (Sprite Darter, Ghoul, and a few others), the unit is only hidden when its `entry` is *not* a known zone creature. The Feralas Sprite Darter (entry 802) still gets a ring.

The documented `AZS_WorldUnits` fields are only `{ guid, x, y, z, height, alive, rank, entry, name, player }`, so (2) and (3) are the reliable signals in 0.8.5.

## How pickups are hidden
XP orbs, gold, magnets, runes and standing caches appear in `AZS_WorldUnits` like creatures: they have no `player` flag, are not in `AZS_PETS`, and are not companion entries, so 1.2.0 drew a mob ring on them. Sitting within 10 yd of you, they went **green** because that is the in-melee-reach colour (`distance - body_radius <= 10`), not a friendly or neutral colour path.

Game 0.8.5 and the published API do not give these objects a creature entry or GUID range. They are identified by the official display name in every shipped locale — English XP orbs are named `Experience`, gold is `Gold`, and so on. A short list of English aliases (`XP Orb`, `Experience Orb`, `Gold Coin`, …) is included in case a client uses a longer label. `Explosive Orb` is an affix orb you destroy, not a pickup, and is left out of this list (it still gets a ring). `/hitbox friendly on` does not show pickups.

## How environmental hazards are hidden
Northrend's cold (every Wrath zone except Howling Fjord, Grizzly Hills, Sholazar Basin and Torghast) places **Bonfires** around the middle of the arena so you can thaw. They appear in `AZS_WorldUnits` like creatures: no `player` flag, not a pet or companion, so 1.2.1 drew a mob ring on them. The published `AZS_WorldUnits` fields have no attackable or creature-type flag. Bonfires have no creature entry; they are identified by the official name `bonfire` in every locale (English `Bonfire`).

The same filter hides similar environmental or non-attackable units found in game 0.8.6:

- The roaming Outland **Fel Reaver** (`fel_reaver`, "cannot be hurt"). Exact name only: the boss **the Fel Reaver** and the elite **Fel Reaver Sentry** still get a ring.
- Hub **Wave Ring** pillars (`wave_ring`) and **Edge of the Battlefield**.
- Cataclysm **vortices** (`[zone.vortex]`: Earthen, Sand, Storm, Twilight; entries 701310–701313). One Russian name (`Песчаный вихрь`) is also the Uldum **Sand Devil** (entry 701064); that enemy still gets a ring because of the collide rule.

**Not** hidden: Legion / Flame Portals (you destroy them), Risen Dead, Explosive Orbs (affix: destroy before they burst), lava tides and eruption burns (those are ground spells, not units). Classic Azeroth has no bonfires or roaming Fel Reavers. `/hitbox friendly on` does not show these objects.

A small override list in `Hitboxes.lua` (`HAZARD_OVERRIDE_ENTRIES` / `HAZARD_OVERRIDE_NAMES`) can force a unit shown or hidden by entry or exact name. Undocumented unit fields, if a future client sets them, are also honoured: `attackable == false`, `canAttack == false`, `notAttackable`, `civilian`, or `kind` / `type` in hazard, object, fire, environment, ground, vortex, doodad, effect, bonfire.

## How it works (API used)
- `AZS_WorldUnits(0)`: every creature the client knows, with guid, x/y/z, alive, rank, player
  flag. Read a few times a second; the nearest N hostiles are kept.
- `AZS_UnitWorldPosition(guid)` / `("player")`: each tracked unit's current place every frame
  (multiple returns, no tables), and its creature `entry` (8th return) to look up the radius.
- `AZS_PETS` / `AZS_GetSummons`: the hero's combat summons, used to hide their rings.
- `AZS_ProjectWorldPoint(x, y, z)` -> screen x/y, depth, **UI units per yard**, on-screen.
  Falls back to `AZS_WorldToScreen` (then a yard's size comes from two extra projections).
- `AZS_RegisterWorldAnchorFrameHandler` (AzerothSurvivorsAPI): runs right after the camera
  moves each frame, so rings don't trail. Falls back to chaining `AZS_OnWorldProjected`, then OnUpdate.
- `AZS_RUNSTATS.area` (your Area of effect %) and `AZS_SPELLTIPS[key]` (the server's live
  tooltip text) for area-scaled rings; `AZS_UNITS` to mark bosses; `AZS_RUN.ph` to draw only while playing.
- `Radii.lua`: 851 creatures from game 0.8.5: the explicit
  `body_radius`, else half of `size` (an enemy's size defaults to 1.0, a boss's to 3.0), the
  engine's own rule. Name fallback if the client gives no entry; else 0.5 yd (normal/elite) / 1.5 yd (boss).
- `Friends.lua`: companion entries, friendly names, and pickup names from every locale.
- `Hazards.lua`: bonfire / Fel Reaver / wave-ring names and Cataclysm vortex entries (game 0.8.6).
- `Ranges.lua`: every class spell's range/radius from game 0.8.5,
  plus the cata shaman set rings (orbs 8 yd, storm 15 yd).

## Accuracy
- **Reach test is the server's rule**: in reach when `distance(you, enemy centre) - body_radius <= 10`
  (every melee strike, Rockbiter / Stormstrike / Lava Lash, has `range = 10` in 0.8.5). Distance
  here is flat (x/y); on slopes the server may count height too.
- **Your body ring** defaults to **1.5 yd** (was 0.5 yd in 1.2.0). Game 0.8.5 sets `body_radius`
  only on an enemy, an elite or a boss. Left out it is half of `size`, and
  size left out is 1.0 for a model of ordinary build. A hero has no size or `body_radius` field;
  the mutator `scale` is a "hero size multiplier", so the implied size is 1.0 and the **engine
  collision radius is 0.5 yd**. The orb-and-coin pickup radius is 10 yd — the same number as melee reach, already drawn as the thin blue ring — so it
  must not be used as the body ring. 1.5 yd is three times the collision radius and one sixth of
  the reach ring, around a character plus weapons, and is clearly visible under the model. No
  API tells a live hero scale, so a size mutator (if one is on) is not applied. `/hitbox self
  <yd>` overrides; `/hitbox self reset` returns to 1.5. The ring uses a thicker gold texture and
  a centre dot at your exact feet, drawn on a HIGH-strata layer on top of the other rings. It is
  always screen-space (primary and fallback projection); `/hitbox world` does not apply to it.
- **Mob rings** are exact in width at the enemy's depth (the client's own yards-to-pixels); their
  height uses the camera tilt measured from your melee ring each frame. Radii are exact for the 70
  creatures with an explicit `body_radius` and engine-rule (`size / 2`) for the rest. Heroic or
  mutator size changes, if any change the hitbox, aren't known to the add-on.
- **Your rings** are fitted through the four projected points at ±R on each axis: exact at those
  points. Perspective makes the near half of a real ground circle a bit bigger than the far half,
  which one ellipse can't show; on a typical camera this is ~1-2% at the sides. They do not
  rotate. `/hitbox spin on` adds four small markers on the 4-pc Elemental Imbue orbit
  (`orbit_radius = 0.784`, `orbit_secs = 1.0` in the cata shaman set bonuses); the rings
  themselves stay still.
- **Area-scaled rings**: the yards in the server's tooltip are used when it names one (most
  exact), else base x (1 + Area%). Rockbiter's own card area for the 8-pc storm isn't exposed, so
  storm uses your global Area%.
- **Orbs** ring is a plain static 8 yd ring centred on the nearest enemy in melee reach, a
  stand-in for Rockbiter's real target. It does not try to match the set's orbiting animation.

## Limitations
- The rings are screen-space textures over the 3D world, not ground decals: they draw on top of
  models and are not hidden by walls. `/hitbox world on` tries the map editor's `AZS_EditorRing`
  for real ground rings on your *reach* rings only; it is editor-only in the shipped UI and may
  do nothing in a run (if your reach rings disappear, `/hitbox world off`). Your body ring and
  enemy rings always stay screen-space.
- Hiding the UI (Alt+Z) hides the rings (they live on UIParent).
- Needs the ASR client's Survivors extensions (`AZS_WorldUnits`, `AZS_UnitWorldPosition`,
  `AZS_ProjectWorldPoint`/`AZS_WorldToScreen`); `/hitbox status` shows what it found.
- Field names of `AZS_WorldUnits` entries are taken from the shipped AzerothSurvivorsAPI
  (`guid, x, y, z, alive, rank, player, name`); if a future build renames them the rings stop.
- A totem or a new combat pet whose name and entry are not yet in `Friends.lua` or `AZS_PETS`
  could still get a ring until the tables are updated. `/hitbox friendly off` is the default.

## Performance
- No tables or strings are created per frame; ring size/position/colour is only set when it
  changes by more than half a pixel. The unit list (the only allocation, made by the client) is
  read 8 times a second, and the live-summon list is refreshed then too.
- If you ever see a framerate drop, try `/hitbox max 20` and `/hitbox rate 4`.

## Files
`ASR_Hitboxes.toc`, `Hitboxes.lua`, `Radii.lua`, `Friends.lua`,
`Hazards.lua`, `Ranges.lua`, `Media/ring64.tga`, `Media/ring64thick.tga`, `Media/ring512.tga`,
`Media/dot16.tga`.
