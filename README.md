# DOOM for the SNES: FX3 (Super FX 3)

SNES **DOOM** rebuilt from the 1995 [`DOOM-FX`](https://github.com/RandalLinden/DOOM-FX)
source (Randy Linden's "Reality Engine") with [`asar`](https://github.com/RPGHacker/asar),
for the **FX3**, the Super FX of *The Ultimate DOOM* cartridge: cart type
`$18`, FX registers at `$7000`, no FX IRQ, 128 KB of battery-backed FX RAM.
It runs on the sd2snes / FXPak Pro FX3 core (`fpga_gsu3`) and in MesenCE's
FX3 mode. It adds the content and fixes of The Ultimate DOOM cartridge, and
the same engine builds DOOM II, TNT: Evilution and Plutonia from their WADs,
and a 2 MB ROM of the shareware DOOM. Each ROM holds the one-player game and
a two-player split screen.

> **No game data is included.** The build makes it from your own FX3
> *The Ultimate DOOM* cartridge dump and your WADs. The repository only holds
> retouched menu art (`tools/menus/`), the status bar pictures (`tools/hud/`),
> the shareware title picture (`tools/title/`), reworked skies
> (`tools/skies/`) and the cartridge's music driver as source (`src/spc700/`).

## One player or two

New Game (title or pause menu) asks **Single Player** or **Multiplayer**;
Multiplayer asks **Cooperative** or **Deathmatch**. Then the skill (and the
episode in the DOOM games); a deathmatch then asks "No monsters" or "With
monsters" and the level. The ROM holds two engines: the one-player game and
the split screen. The game changes between them only through New Game; the
choices, Music, Sounds and Rumble go along. The power-on title is the
one-player engine's; the split screen's end of the game goes back to it.

## Two players, split screen

Controller 1 plays the top view, controller 2 the bottom one.

* **Screen:** two stacked 240×72 views; player 1's status bar above them,
  player 2's below, 12 lines each: ammo, health and armor in the
  intermission's digits, each after an icon from the WAD's sprites (the
  clip, the medikit, the green armor), the current weapon's picture in the
  face box, keys; `tools/hudnums.py`. Each view shows its player's
  weapon at half size, drawn by the FX3. The colour effects are each
  player's own on its half, view and status bar (switched in the blank
  between the views).
* **Co-op:** the monsters go after both players; each player sees the other
  (DOOM's marine sprite in front, side and back views: walking, shooting,
  flinching when hit, dying);
  a key either player picks up is both players'. A dead player presses Use
  to start again at its start spot with a pistol and 50 bullets; the level
  goes on.
* **Per player:** messages, auto-aim, automap (Select), inventory,
  invulnerability (the view in inverted grey, as on the cartridge).
  Player 2 keeps its inventory from level to level; a player 2 that is dead
  at the exit starts the next level with the new-player kit.
* **Shared:** either Start pauses, either controller works the menus.
  Sounds play at the volume of the nearer player. Lifts and doors check
  both players (a closing door goes back up on either).
* **Saves** hold player 1's inventory; a loaded game gives player 2 the same.
  A save loads only in the game it was made in: the one-player game lists a
  split-screen save as MULTIPLAYER SAVE, the split screen a one-player save
  as SINGLE PLAYER SAVE.
* **Speed:** E1M1 runs at about 16–19 fps at the FX3's clock (MesenCE), E4M2
  at 11–14.
* **Intermission:** kills, items and secrets of both players together.
* **Deathmatch** (level select: Up/Down one level, Left/Right nine; the maps
  in the ROM only), as DOOM's:
  a frag for killing the other player (shots, rockets and their blasts;
  shown in the status bar where the keys were, after the menu's skull, and
  on the intermission);
  a dead player presses Use to come back at a random deathmatch start (the
  level's own, at least 96 units from the other player; the player starts
  when the level has none) with a pistol and 50 bullets; the level's
  weapons stay where they are (a player who has the weapon cannot take
  it; ones the monsters drop go); no keys. The level ends at its exit.
  A game saved in a deathmatch loads as co-op.
* **Not in the split screen:** the mouse (port 2 is player 2's joypad), the
  face in the status bar.

## Building a ROM

You need:

- [`asar` 1.91](https://github.com/RPGHacker/asar)
- Python 3.8+ with Pillow, numpy, scipy and scikit-learn
- [ZokumBSP](https://github.com/zokum-no/zokumbsp) (commit `22af6de`) on the
  PATH, or `ZOKUMBSP=<path>`
- your FX3 cartridge dump `THE ULTIMATE DOOM.sfc`, The Ultimate DOOM's
  `DOOM.WAD` (v1.9), and the WAD of each other game you want

Make the data set once, then one command per game:

```sh
make data FX3="THE ULTIMATE DOOM.sfc" WAD=DOOM.WAD   # once: gamedata-fx3/

make doomfx    WAD=DOOM.WAD        # -> roms/DOOM-FX.sfc (4 MB)
make doom2     WAD=DOOM2.WAD       # -> roms/DOOM2-FX.sfc (4 MB)
make tnt       WAD=TNT.WAD         # -> roms/TNT-FX.sfc (4 MB)
make plutonia  WAD=PLUTONIA.WAD    # -> roms/PLUTONIA-FX.sfc (4 MB)
make shareware WAD=DOOM1.WAD       # -> roms/DOOM1-SHAREWARE-FX.sfc (2 MB)
make doom2demo WAD=DOOM2.WAD       # after make doom2: MAP01-MAP03 -> roms/DOOM2-DEMO-FX.sfc (4 MB)
```

Each game is built in its own copy of the data set (`gamedata-<game>/`,
linked as `data/`), so the games do not interfere; `make` alone rebuilds the
linked one to `build/doom.sfc`. DOOM II, TNT and Plutonia take 10–15 minutes
each, DOOM-FX and the shareware game a few minutes. The steps behind these
targets, and how to convert or restore single parts, are in
[docs/TECHNICAL.md](docs/TECHNICAL.md).

## Compared with the original 1995 SNES DOOM

* **All 36 levels** of The Ultimate DOOM (the original had 22) with Episode 4,
  its intermission and end texts, one sky per episode, and the line and
  sector specials its maps use. The DOOM-FX ROM takes the levels, walls,
  sprites, title and menus from `DOOM.WAD`.
* **A wider view:** 240 pixels, 96 degrees (the cartridges': 216 pixels, 90
  degrees) at the same scale, in the one-player game and in the split
  screen, and status bars of that width. The one-player status bar's
  background is the picture `tools/hud/StatusBar4.png`.
* **The Spectre** as a dark see-through shadow.
* **Grates, bars and windows** (the middle textures of two-sided lines)
  drawn see-through, as on the PC; the cartridge had none.
* **The Ultimate DOOM cartridge's** controls (circle strafing, walking,
  quicker turning), title menu (New Game / Load Game) with its sounds,
  screen melt and rumble (LRG rumble controller), and
  its cheats, entered in the pause menu, and a level select cheat (*Cheats*).
* **Save games:** three slots in battery-backed RAM.
* **As on the PC:** falling (riding lowering floors and lifts, turning in the
  air), lines that open or rise when shot (bullets, fist, chainsaw), shotgun
  pellets (7, the super shotgun 20, each to the closest monster in its way:
  one shot hits several monsters, fewer pellets reach a far one; the pattern
  follows the aimed monster by up to 7 degrees, for the joypad), Nightmare
  (respawning, fast monsters, double ammo), a start screen like the PC's
  start-up log, joypad plus mouse.
* **Gibs** as on the PC: a zombieman, shotgun guy or imp (DOOM II, TNT,
  Plutonia: also a chaingunner or Wolfenstein SS) killed by a hit that takes
  its health below minus its full health bursts, with the PC's frames and
  `DSSLOP`, and the hit pushes it away as on the PC (a kill without gibs and
  a living monster stay put). Rockets, barrels, the BFG and the berserk fist
  do it; bullets, shotgun pellets and the chainsaw do not (on the PC they are
  hits of their own, each too small).
* **Music** converted from each game's WAD.
* **Streamed sounds** (four slots): a slot is free when its sound has ended
  (the cartridges held it a fixed 64 VBlanks), a sound already playing is
  not restarted in its first 9 VBlanks, and a new sound takes the slot of a
  quieter one when none is free (the cartridges dropped it). Their samples
  are copied from the ROM only while the FX3 is stopped.
* **Faster** renderer (*Engine limits and speed*).
* **Colour effects** (a red flash when hit, a gold flash on a pickup, red
  while berserk, green with the radiation suit) added to the view and the
  status bar with the SNES colour maths instead of palette swaps, the same
  code in both engines; the weapon and the face (sprites) keep their
  colours.

### Fixes

Compared with the two cartridges:

* From The Ultimate DOOM cartridge, which fixed these in the original: using
  an already-used line goes on to the next line in reach (the original said
  "oof"); a sector whose floor type changes loses its old type; projectiles
  leave from half the monster's height (the Cyberdemon's rockets came out of
  its knees); a sound effect is no longer lost while the music driver is busy.
* On both cartridges: the player gets less hung up on walls (door frames,
  steps): a blocked move is tried along X only and Y only, as the PC's
  "stairstep" does; a monster that has lost its target by the time it
  attacks is skipped properly (the next queued attack was read one word off
  and ran as code: a hang); a wall whose first corner is exactly level with
  the viewer on the left is drawn at its distance, and a fireball, rocket
  or plasma shot at a target exactly due west rises or falls at the right
  rate (at exactly 180° the secant table was read far past its end); the
  music keeps its tempo while streamed sounds load, and a fight's sounds
  start without waiting for the music driver (it made one song step and
  ran one queued command per pass of its loop, however many timer ticks had
  gone by and commands were waiting); a sound effect the music driver
  answers late no longer piles up with the ones behind it and starts on
  several voices at once (the chainsaw's idle sound came in bursts with
  silences between).
* On the original cartridge: impassable windows and fences block the player
  from both sides; every monster of a level is created (the original had 100
  slots, its own levels need up to 162); a Cyberdemon killed outside E2M8 no
  longer writes a stray value to RAM.
* Changed from The Ultimate DOOM cartridge: E4M6 and E4M8 go on after the boss
  dies, as on the PC (the tagged doors open, the floor lowers). Floors that
  rise by their shortest lower texture rise 72 on E2M2, E3M2 and E4M7, as on
  the PC (the cartridge: 64), and E2M5's floor that is lowered while level
  with its highest neighbour stays (the cartridge raised it by 8).

## Cheats

The three cheats of The Ultimate DOOM cartridge, with its button sequences,
and a level select, entered in the pause menu: they do nothing while playing,
and take effect when the game goes on. Press each button on its own; a wrong
one starts that cheat over.

| Buttons | Cheat |
|---|---|
| R, A, Down ×5, A, L | full ammo, every weapon and key, 200% armor, at least 100% health |
| L, Right, Right, Down ×5, Left, Left, Down ×4 | invulnerability for 60 seconds |
| Right, Right, Down, Down, Left ×4, twice | the whole map and the monsters on it, for this level |
| Up, Up, Down, Down, Left, Right, Left, Right, R, L | level select: the pause menu gets *Which Level?* until the console is reset; Up/Down picks a level (Left/Right: nine at a time), A goes there with the current health, armor, weapons, ammo and skill (not while dead) |

## DOOM II, TNT and Plutonia

* The maps in one sequence: New Game → skill → MAP01, secret levels, level
  names, the three skies and MAP30's ending as on the PC.
* All DOOM II monsters and the super shotgun (its picture in the status
  bars: `tools/hud/SuperShotgun.png`):

  | Thing | Here | Differs from the PC |
  |---|---|---|
  | Chaingunner | 4-shot burst | does not fire continuously |
  | Wolfenstein SS | as on the PC | |
  | Hell knight | claw or fireball | 600 HP (PC 500), scaled like the SNES Baron |
  | Arachnotron | 4 plasma bolts | does not fire continuously |
  | Mancubus | 3 volleys of 2 fireballs | volley pattern |
  | Revenant | punch or missile | missile does not home, no smoke |
  | Pain elemental | spits lost souls | no souls on death, no 20-soul limit |
  | Arch-vile | flame attack, raises the dead | no blast lift; heals with its attack frames |
  | Commander Keen | hangs from the ceiling | |
  | Boss brain, shooter | monsters appear at random spots; killing it ends the game | no cubes |

* Walls, sprites, weapons, sounds, title, intermission picture and music from
  the WAD; grates, bars and windows drawn see-through. The DOOM II monsters
  have their own sight, pain and death sounds (4 kHz, at most 1.47 s; the
  attacks keep the cartridge's sounds, the boss brain the Cyberdemon's). TNT's three skies and
  Plutonia's SKY2 are reworked pictures (`tools/skies/`).
* Maps left out, because each needs more than the engine allows:

  | Game | Left out | Why |
  |---|---|---|
  | TNT (18 of 32 maps) | MAP09, 16, 18, 19, 22, 31 | over 255 sectors |
  | | MAP20, 21, 27, 31 | level RAM image over 43 KB |
  | | MAP23, 26, 29, 30, 32 | map data over one 64 KB bank |
  | Plutonia (27 of 32 maps) | MAP22, 23, 28, 30 | map data over one 64 KB bank |
  | | MAP29 | level RAM image over 43 KB |

## Shareware DOOM

Episode 1 (E1M1–E1M9) from the shareware `DOOM1.WAD` as a 2 MB ROM, laid out
like the original cartridge: maps, walls, sprites, weapons, sounds, music and
the order screen from the WAD; the title is `tools/title/TITLE.png`. Episodes 2–4
in the menu show the order screen. The shareware licence allows passing on
`DOOM1.WAD` unchanged only: a ROM built from it is for your own use.

## Cartridge and memory map

The ROMs use map `$20`, type `$18` (FX3 + RAM + battery, 128 KB FX RAM in
banks `$70-$71`, the save games in its last 12 KB). The FX3 maps the ROM
linearly: the whole 4 MB at `$C0-$FF` for the CPU, the first 3 MB at
`$40-$6F` for the CPU and the FX, the first 2 MB also as LoROM at
`$00-$3F:8000`. The FX reads 3 MB, a third more than a Super FX 2: TNT MAP12
and Plutonia MAP06, 09, 11, 13, 18, 25, 26 and 27 fit only because of it.

| file offset | CPU address | contents |
|---|---|---|
| `$000000-$1FFFFF` | `$00-$3F:8000`, `$40-$5F` (also FX) | FX code, walls, sprites, the map data the FX reads, colour maps, CPU code |
| `$200000-$2FFFFF` | `$60-$6F` (also FX) | map data and other FX data that do not fit the first 2 MB; from the top down, CPU-only data that does not fit the last MB (`$E0-$EF`) |
| `$300000-$3FFFFF` | `$F0-$FF` (CPU only) | level RAM images, music, menus, pictures, weapons, status bar, save and cheat code |

The two engines are assembled separately for one layout and put together:
the data both use is there once; each engine has its own code (the split
screen's in other banks, its FX code in a 32 KB LoROM half bank instead of
bank 0) and the data that differs, about 110 KB more than one engine.

The FX registers are at `$7000` (mirrored every `$400`). The FX3 has no FX
IRQ and no RAM handover: when the FX stops, R15 reads 0, and the CPU polls it.
The sd2snes / FXPak Pro firmware with FX3 support starts the FX3 core for
these cart types; classic Super FX boards and cores do not run these ROMs.

## Engine limits and speed

* Per map: 255 sectors, 1664 BSP nodes and areas, 180 fixed and up to 300
  moving objects, map data in one 64 KB bank, a 43 KB level RAM image.
* Per frame: 127 visible sectors; lists that would overflow leave the rest
  out for that frame instead of hanging.

Frame rates of the one-player game (split screen: see above) in MesenCE's
FX3 mode (4× the Super FX 2 clock), 600 rendered frames each, a restart after
the player's death left out:

| game | levels | fps |
|---|---|---|
| DOOM-FX | E1M1, E3M6, E4M5 | 20.0, 19.8, 19.8 |
| DOOM II | MAP01, MAP15, MAP29 | 19.8, 19.9, 19.4 |
| TNT | MAP01, MAP12, MAP28 | 19.7, 19.8, 19.7 |
| Plutonia | MAP01, MAP11, MAP32 | 20.0, 19.9, 20.0 |
| Shareware | E1M1, E1M4, E1M8 | 20.0, 19.8, 20.0 |

20 fps is the limit at this view size, set by the SNES rather than the FX3
(it runs a fifth of the time on E1M1): a blank has room for about 13 KB of
transfer to video RAM, a frame is 35 KB, and its last third goes to the
character set both views share, so it must arrive whole in one blank. A frame
takes three blanks; the heaviest views take more (E4M2: 17.1 fps, the FX3
running a third of the time).

## Source

```
doom.asm            master file
src/                engine (the original modules and this port's), headers, macros,
                    the music driver (SPC700)
tools/              build, conversion and test tools
docs/TECHNICAL.md   the two engines, the screen, conversions, memory map, save format,
                    song format, tools
```

The first commits are the translation: with the original data it assembles
byte for byte to the original tool chain's ROM. Later engine changes are
marked `this port` in the source. The split screen's changes are in
`if !TWOPLAYERS` / `!TWOVIEWS` / `!HUDBARS` / `!FXWEAPON` blocks of the same
source (each names what the split screen has there), its own FX code in
`rlsplit.asm` and `rldrawp.asm` (*docs/TECHNICAL.md*, *Both engines in one
ROM*).

## Credits / licence

Reality Engine and DOOM-FX source © Randal Linden, GPL v3 (the files in
`tools/doomfx-src/` are unchanged copies from it, with its `LICENSE`); DOOM ©
id Software (`RandomTable.bin` is DOOM's `rndtable`, GPL in the DOOM source
release). The Ultimate DOOM SNES content belongs to its owners and is read
from your cartridge; the music driver (`src/spc700/driver.asm`) is taken
apart from it: Sculptured Software's driver in Randy Linden's build for DOOM
(the 1995 cartridge stamps it `SNDDRVR`, `DOOM`, `RANDYL`). The rumble
protocol is Limited Run Games'
(`snes-rumble`, Randal Linden's *Super NES Rumble Controller Support*); the
effect waves are the FX3 cartridge's. Conversion tools, asar port and
extensions: this project, GPL v3.
