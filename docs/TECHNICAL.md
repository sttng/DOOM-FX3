# DOOM-FX: technical notes

Details behind the [README](../README.md): the build, both engines in one
ROM, the screen, the split screen, how the data is converted, the DOOM II
and shareware sets, the engine's limits and speed-ups, the FX3, the memory
map, save games, the music format and the tools.

## Build

`make data` also reads six files of the public DOOM-FX source release
(the wall, sprite and texture lists, the sound effect list and two math
tables). Copies of them are in
`tools/doomfx-src/`, so the source release isn't needed;
`SRC=<DOOM-FX-master/source>` reads them from another copy instead.
Nothing else is read: the build needs no dump of the original SNES DOOM
cartridge.

Every data set builds from the same source; `data/RLLEV/levels.inc` tells
the engine which set it is (level list, RAM limits, format flags).

`make data` and the game targets give the same data set and ROM every time
on one machine: no step depends on Python's hash seed or on the number of
CPU threads (`wad2gfx.py` runs numpy's BLAS and scikit-learn's k-means on
one thread). Between CPU families the DOOM II, TNT and Plutonia ROMs can
differ: their wall codebooks (`wallvq.py`) come from floating-point matrix
products, which the BLAS rounds differently with the CPU's vector
instructions.

`tools/build.sh` makes the title menus, the pause menu's New Game and level
select menus and the start screen's text (`titlemenus.py`, `menus.py dm` and
`ls`, `startscreen.py`), assembles the music driver (`music/drvasm.py`),
makes the one-player status bar's background, the menu skull's frames and
the weapon pictures with the super shotgun's (`statusbar.py`,
`menuskull.py`, `hudarms.py`), places the ROM sections and refreshes the
cached values until stable (`layout.py`, `fixup.py`), writes the build id
for save games, checks the graphics limits (`gfxlimits.py`) and the two
engines' sections (`enginecheck.py`), assembles both engines and puts them
together (`merge.py`), then `romcheck.py` pads the ROM to 2 or 4 MB and sets
the header and checksum. Each step's log is in `build/`. The build id is a
CRC of the CPU's and the FX's sources, the generated layout and the level
list; the sound CPU's code (`src/spc700/`) is not part of it.

A data set fits one layout of the engine: `RLLEV/levels.inc` gives the
Super FX RAM address its level data was placed for (`!RLVERTEXBASE`; the
vertex pointers in the level data are addresses), and the split screen's
bars (`Status2P.def0`, `StatusDM.def0`) are as wide as the views. The
converters make a data set for the source's layout (the address from
`tools/sections.json`). One from a build with 216-pixel views is brought
over with `python3 tools/wad2rl.py finalize --out <data>/RLLEV` (the build
stops with this hint at a data set for another address) and `python3
tools/hudnums.py --data <data> --wad <WAD>` (the bars; the build does not
check them).

## Both engines in one ROM

The one-player engine and the split screen are one source.
Where they differ the code is `if !<flag> ; (split screen)`, `else ; (one
player)`, `endif`, always in that order (`if !<flag> == 0` for code only the
one-player engine has, `if !MERGED` for the ROM with both). The flag names
what the split screen has there, all four set from `!SPLIT` in `doom.asm`
(they are not built one without the others):

| Flag | The split screen's |
|---|---|
| `!TWOVIEWS` | second view: its phases, the half-thirds, a pool of visible objects per view |
| `!TWOPLAYERS` | second player: controller, inventory, turn; co-op and deathmatch |
| `!HUDBARS` | status bars (12 lines a player, icons) for the one status bar with the face |
| `!FXWEAPON` | weapons drawn into the views by the FX (no weapon sprites) |

`!SPLIT` itself is left where the engine as such matters (the handover, the
title, whose save a slot holds). A value that differs is
`select(!<flag>,<split screen>,<one player>)`, or a constant
defined for both (`RLViewsCharY`, the views'
rows: 18 in both; `RLStatOAMs`; the menu map's `RLMenuRow`). The split
screen's own FX code is in `rlsplit.asm` (view 2, the players' turns) and
`rldrawp.asm` (the weapon). `doom.asm` takes `!SPLIT` and `!MERGED`
(`build.sh`: `SPLIT=`, `MERGED=`, default `MERGED=1`).

* **Build** (`MERGED=1`): `layout.py` measures both engines and places every
  section. A section both assemble alike is placed once; code, data of
  another size and the sections in `tools/merged.json` are each engine's
  own. The one-player engine's code keeps its home banks; the split
  screen's moves, a bank's sections together (16-bit calls), to other
  banks, and its FX code, fixed in bank 0 for the one-player engine, to a
  free 32 KB LoROM half bank (the CPU sets the FX's program bank to it).
  `build/gen/layout.inc` then has `if !SPLIT` blocks, and
  `!xsec<engine>_<section>_cpu` of every engine's own section for both
  engines. Both engines are
  assembled (`build/doom0.sfc`, `build/doom1.sfc`, symbols `.sym` alike) and
  `merge.py` puts engine 1's own sections into engine 0's ROM, after
  checking that every shared section is the same in both and that nothing
  overlaps. `build/doom.sym` (`roms/<game>.sym`) is the one-player engine's,
  `build/doom1.sym` (`roms/<game>.2p.sym`) the split screen's.
* **Section checks** (`enginecheck.py`, the build stops on a problem): before
  assembling, every block on one of these flags must leave the same section
  current in both engines (a `%section()` in one branch needs the same in
  the other); after it, from the symbols and the `SECVISIT`/`SECLEAVE` lines `%section`
  prints (`build/asar<engine>.log`): every label both engines have is in the
  same section in both (RAM sections aside), FX code is in code sections
  (`sections.json`), and every `iwt r15` jump stays in the bank of the code
  it is in (the FX's program bank does not change): FX code left in a data
  section by a switch one engine makes is out of the FX's reach. The RAM
  variables both engines have are at the same addresses (*RAM* below).
* **Handover** (`handover.asm`): New Game in either engine's title or pause
  menus may choose the other engine's game. `HandoverNewGame` writes the
  choices (mode, skill, first level, the level select's entry, Music /
  Sounds / Rumble, the sound driver's command serial number) to the battery
  RAM after the save games' header (`$71:D020`) and jumps to the other
  engine's `HandoverIn`, the start of its `INIT` section. That sets the
  machine up as a reset does but keeps the sound driver running (the same
  driver in both), then starts the game (`rage.asm` `RAGEHandover`). The
  split screen's end of the game hands over to the one-player title
  (`HandoverTitle`). Without a handover under way, `HandoverIn` resets.
* **Saves** have one header for both engines (one build id); bit 7 of a
  slot's skill byte marks a split-screen save, which the other engine lists
  and does not load.
* **Alone:** `MERGED=0 SPLIT=0` builds the one-player engine by itself. The
  split screen is built only into the ROM with both.
* **FX code bank 0:** both engines keep the automap's FX code
  (`ENGINE_GSUCODE2`) and the sound, weapon and item tables
  (`ENGINE_GSUDATA`, read through ROMB) out of it: the split screen's bank 0
  is full.
* **Tests:** `BOOT1` (an `asar --define` for both engines) makes a ROM that
  powers on into the split screen, for `dettest.py` with the `.2p.sym`.
* **RAM:** one map. A variable both engines have is at the same address in
  both: in each RAM section they come first and what only the split
  screen has follows (`rlram1.asm`: player 2's controller and status
  values; `rlram7.asm` `RAM7B`: the slope table, whose size is the view's,
  then player 2's variables). Buffers sized by the weapon's sprites hold
  the one-player 96 in both (`RLCutSprRAM`). The FX's screen buffer is 10
  columns of 20 characters: rows 18–19 of each column are free in both
  engines (`RAM7C1`–`7`, the same variables), a split-screen view's rows
  9–17 too (`RAM7S0`, `RAM7S4`, `RAM7S7`: view 1's visible objects, the
  deathmatch variables, the radius damages' owners). The wall band buffer
  starts at `RAMIMAGEEND` in both. `enginecheck.py` stops the build when a
  variable both engines have is at two addresses; its `RAM_DIFFER` lists
  the six that are: the ends of `RAM1` and `RAM7B`, and the renderer's
  lists behind the visible objects' pool (`_RLWallPlots`, `_RLClipRange`,
  `_RLFloorStart` and its end: 28 objects or 27, a byte per line of the
  view). The visible segments after them start at one address in both.
* **The view:** the drawing code reads the view's own variables in both
  engines: `ViewObject` (the player object, for the BSP's visibility row),
  `ViewAutoMap`, `ViewInvul` (the invulnerability colour map) and
  `VObjPool` (its visible objects). `_RLMisc2` sets them from the player's
  for the frame's first view, the one player's only one (`_RLSetView`,
  `rlmisc2.asm`); the split screen's `_RLView2` sets them again for
  player 2's.
* **Colour effects** (hit, pickup, berserk, radiation suit), both engines:
  the FX works out a colour from the player's counters each frame
  (`rlmisc.asm` `%halftint`: hit red 10 fading by 1 every 2 VBlanks, pickup
  gold 6 over 12 VBlanks, berserk red 3, radiation suit green 3) and the
  IRQs add it to BG1 and BG2 with colour maths (`COLDATA`; `CGADSUB` in the
  game, the menus' own in the menus). The cartridge's 14 palettes
  (`BASERGB.RGB`) and their animation tables are gone; the level's palette
  is the first one, loaded once. OBJ colour maths only works on OBJ
  palettes 4–7, so the one-player weapon and face sprites keep their
  colours.
* **IRQs:** top, middle and bottom in both engines. Each comes a line
  ahead (`RLVIntTopQ`, `RLVIntMidQ`, `RLVIntBottomQ`) and WAIs for the end
  of its line, so one held up by code with IRQs off still writes in time:
  the top one turns the display on (`RLVIntOn`), the bottom one off
  (`RLVIntBottom`), both at dot 270 of their line in every frame
  (MesenCE); the middle one writes in
  the horizontal blank after `RLVIntMid`: the split
  screen's player 2 colour, BG1 for view 2 and BG2's scroll of the lower
  half; the one-player game's status bar (mode 4, BG2, its backdrop) and the
  sub screen without OBJ there (`TS`: the weapon's lower sprites
  sit behind the status bar's BG2 and would blend into its colour; the top
  IRQ puts OBJ back for the see-through weapon of the invisibility). The
  split screen has one more before player 2's bar (`_RLIRQBar2`, *The split
  screen*). An
  IRQ's FX start waits for the next IRQ when fewer than 5 lines are left
  before it (`GSUStartLines`: the start's sound copies and the phase's end
  code take up to ~2.5 lines), and the main loop's poll reads the raster
  position with IRQs off (an IRQ handler latches it too).
* **Streamed sounds:** a turbo sound's next block is copied from the ROM to
  WRAM only while the FX3 is stopped (`rlsound.asm` `_RLStageTSound`; on
  the sd2snes the samples the SNES read from the ROM while the FX3 ran came
  out garbled); the top and middle IRQs send it from there when it ends
  before the next IRQ (`TSBlockLines`: 56 lines, a block takes 36 to 51),
  and switch the driver to its turbo mode only when a
  block goes (so port 2 is never written twice without the driver's answer
  between).
* **Driver serial number:** the driver answers each command with its
  serial number on port 2 and ignores one equal to its last. After 8 tries
  in a row without the answer (`musicdrv.asm` `_SDC520`), the next command
  goes with the driver's number + 2, so the two cannot stay out of step (no
  sound effects, the fade at a level's end waiting for good).
* **Sound effect commands:** a regular effect is two commands, volume and
  start (`rlsound.asm` `_RLIRQUpdateSounds`). The driver often answers the
  volume too late for the start's short wait (`_SendDriverCommandQuick`, 40
  tries); the original then sent both again at the next IRQ and missed
  again, so an effect waited for frames and went out with the ones queued
  behind it, each on a voice of its own. `SoundQueueVol` marks a volume
  already sent (the next try sends only the start), and an effect already
  waiting is not queued again (`_RLIRQQueueSound`).
* **Music driver** (`src/spc700/driver.asm`): Sculptured's SPC700 driver of
  the cartridge, taken apart into source, with every address inside it a
  label. Both cartridges hold the same driver, byte for byte; the 1995 one
  has a stamp behind the boot code that loads it: `SNDDRVR`, `01 03`,
  `DOOM`, `RANDYL` (Randy Linden's build for DOOM).
  `tools/music/drvasm.py` assembles it with asar and packs it
  (`build/gen/MUSIC_D.C`, the driver the ROM holds). `!ORIGINAL = 1`
  assembles the cartridge's driver byte for byte (`drvasm.py --check`
  compares it with the data set's `MUSIC_D.C`, which the build no longer
  uses). The driver is loaded at `$0700` and ends at `$1EDF`: the modules
  load from `$1EE0`, so it has no room left.
* **This port's changes to the driver** (marked `this port` there): its
  main loop made one song step, ran one queued command and made one voice
  update per pass.
  A pass takes most of a 20 ms timer tick as it is (the voice update 13 ms,
  a song step 2 or more, the volume ramp 1) and waits in the turbo loop
  while a streamed sound's block comes in (2.4 ms each). Every pass longer
  than a tick lost the other ticks: the music slowed down while sounds
  loaded, by up to a third with all four slots loading (and by up to 1%
  with no sound at all). And at a pass per tick a fight's sound commands
  (four for a streamed sound) filled the driver's queue of 32: it stopped
  answering, and sounds started late or found no free slot. The loop
  now counts the ticks and makes a song step for each, and runs all the
  queued commands. A step that starts or ends a note is followed by a voice
  update before the next step, as in the driver's own order (the update
  frees the ended note's voice and keys the new note on), tick or no tick.
  The ticks are read again before a voice update, so a tick never has its
  voice update before its step: the two timers tick together, and the
  driver's loop, reading one after the other, keyed a step's notes on a
  tick late about a dozen times a minute. A song's first step is made at
  once and the ticks that go by during it are dropped (the driver's loop
  made one step for them all); so are the ticks from while no song runs,
  and further ones once 8 are owed. The voice update still runs once per
  pass, less often under load. The new code takes the place of the old
  tick code and of a leftover piece of source text in the driver image
  (`$1E90`).
* **Rumble** (`rumble.asm`): the LRG controller takes 16 bits on port 1's IO
  bit (`WRIO` bit 6), each clocked by a read of `$4016`: `%01110010`, then
  the two motors' strengths. The cartridge reads the joypads itself (latch,
  16 bits, one more) and sends the 16 bits right behind, 0.3 ms from the
  latch to the last bit. Here the buttons come from the automatic read, so
  the send starts with such a read of its own (latch, 16 clocks at the
  automatic read's pace, one more): the controller sees what the cartridge
  gives it. Sent alone, 4 to 6 ms after the automatic read's latch, the 16
  bits did nothing on an LRG controller. Every frame: in a level from the
  top IRQ (the effects' waves mixed, `RumbleFrame`), elsewhere from the NMI
  (motors off); not with a mouse in port 2.
* **Gibs** (`gibs.inc`, `!RLGIBS`: the data set has the frames): a kill whose
  hit takes the health below minus the full health (`rlmodHealth`, the PC's
  `P_KillMobj`) leaves the health at -1 instead of 0 (`rlmobjects3.asm`
  `_RLDO2000`; dead either way). The damage states of the monsters that have
  gibs start with `_RLMSEnemyGib` and their xdeath animation: health -1 plays
  it with `DSSLOP` (`sxSlop`: the arch-vile's raise sound, its loud record
  from volume `$80` on; `GibSound` in `objdata2.asm`), no longer solid nor a
  target (the PC's `A_Fall`), otherwise the state goes on to
  `_RLMSEnemyDamage`. The push, as the PC's thrust for a mass of 100 (every
  monster that gibs): the hit's source (`PushX`/`PushY`, set by the radius
  damage, the projectile hit and the hitscan hit) and its damage go into the
  gib (`rloTObj`/`rloTDistance`, `rloVX`); its state `mosGIB_SLIDE`
  (`_RLMSGibSlide`) queues it as an enemy move, where `_RLEMGib`
  (`rlenemies4.asm`) first turns them into a momentum (damage/8 units a tic,
  at most 11, away from the source: `_RLGetAngle`, `SinTable`/`CosTable`),
  then each frame moves it by momentum × tics (at most 7) against walls and
  with gravity (`_RLMoveXY5`, `_RLMoveObject`) and applies the friction
  (0.90625 a tic: `GibFriction` by VBlanks); it stops below 1/16 unit a tic or
  at a wall. Its animation holds its last frame meanwhile (`_RLMAGibWait`)
  before the death routine takes it out of the process list. A hitscan hit
  (`rlweapons3.asm` `_RLFG7000`) sets `NoGib` for its damage unless it is the
  berserk fist's; a shotgun's pellets (`_RLFirePellets`, their damage added up
  for each target) do not gib either: on the PC they are hits of their own,
  each far below the threshold. The images: page 0 entries
  232–253 (zombieman 7, shotgun guy 7, imp 8; the zombieman's and imp's last
  frames are the cartridge's bloody-mess images), page 1 the chaingunner's 6
  and the SS's 9.
* **Falling** (`rlmobjects3.asm` `_RLMoveObject`, the player): from rest 1
  unit a tic per tic, as on the PC (`PlayerFallV`; the original engine dropped
  16 units a twentieth of a second at once). A lowering floor or lift
  (`rlfloors.asm` `_RLCF1500`) takes the player at its height down with it, as
  the PC's `P_ThingHeightClip`; the original engine skipped the player there,
  so he fell behind it and landed every few frames. In the air
  (`rlplayer2.asm` `_RLP2000`, R5) there is no walking or strafing, but
  turning, as on the PC (the original engine allowed nothing).
* **Shoot lines** (`rluse2.asm` `_RLShootLines`, in `ENGINE_GSUCODE2`; the
  PC's `P_LineAttack` and `P_ShootSpecialLine`): a hitscan attack of the
  player (bullets, fist, chainsaw: `rlweapons3.asm` `_RLFG4000`) triggers each
  line of type 46 (door opens, stays open), 24 (floor rises to the lowest
  ceiling) or 47 (to the next floor, with its texture) it crosses, up to the
  first wall that stops it, or the monster it hits; 2048 units at most, 64 for
  the fist and chainsaw. A wall: a one-sided line, or a two-sided one whose
  opening leaves out the shot's height (Z+36, as on the PC; the line that
  stops the shot is triggered too). In steps of 128 units along the shot, each
  step's lines come from the blockmap as for Use (`rluse.asm` `_RUXY3000`,
  each line once a shot); each line's crossing is worked out from its ends in
  the shot's frame. The lines then go through the Use code (`_URDoorOpen`,
  `_UFloorOnce`): a switch's texture and sound only on a switch
  (`rllfShotSwitch`, from the converter's SW textures). The converter keeps
  these types (`SHOOTTYPES`, flag `rllfShoot`); the original engine had no
  code for them and cleared them, so DOOM II MAP18's first door, for one, did
  not open.
* **Shotgun pellets** (`rlweapons3.asm` `_RLFirePellets`, in
  `ENGINE_GSUCODE2`; the PC's `A_FireShotgun` and `A_FireShotgun2`): 7
  pellets, the super shotgun 20, each 5 × (1–3) and each on its own way, the
  difference of two random bytes: ±5.6° or ±11.2°, most near the middle. Here
  in the view's pixel columns (focal length 128: ±12.5 and ±25 pixels): a
  pellet's column is the pattern's centre + (difference × spread + 256) / 512,
  its target the closest one of the shot's target list (`_RLFireTarget`: the
  monsters and barrels drawn) whose columns (`rlqXs1`..`rlqXs2`) hold it; so
  one shot hits several targets, a target in front shields the one behind, and
  fewer pellets reach a far one. The damage is added up for each target
  (`PelletTargets`, at most 10, in the use lines' list) and dealt once
  (`_RLPelletHit`, `_RLDamageObject`): one pain roll a target and shot, where
  the PC rolls one a pellet. The pattern's centre is the middle of the aimed
  target, the guns' pick (the closest target in the ±16-pixel aim window), at
  most `PelletAssist` (16 pixels, 7°) from the view's: the joypad turns in
  steps of several degrees; without an aimed target it is the view's centre,
  as on the PC. Not as on the PC: no vertical spread, a target partly behind a
  wall takes pellets on all its width, and the shot's lines (*Shoot lines*)
  are found on the view's centre line only. The cartridge's shotgun gives the
  closest target in the window one roll of 32 × (1–4).
* **Time step:** `FPSCount` (VBlanks since the last frame) is at most
  `FPSCountMax` (39), the end of the FX's speed table
  (`_RLSpeedFPSRatios`); the VBlank count stops at 255 instead of going
  round. After a stall of 40 VBlanks or more the next frame's step came
  from the bytes behind the table.

## The screen

The views and the status bars are 240 pixels wide in both engines (the
cartridges': 216): one view of 240×144, or the split screen's two of 240×72.
The views' five character sets take `$7080` of video RAM's `$8000` words
(*Cartridge and memory map*). What is left holds everything else: the
one-player status bar's background has 4 colours, the weapon 75 characters,
VRAM holds one frame of the menu skull, BG1's maps are the views' rows only
and BG2 has no map of its own.

* **Three thirds of 10 character columns:** the engine keeps a screen X in a
  byte, so a view is at most 256 pixels wide; with three equal thirds of
  whole characters that is 240.
* **The same scale, more to the sides:** `RLFocalX` (108 pixels for a world
  unit at distance 1) is the 216-pixel view's, so everything is as large on
  screen as on the cartridge; the 12 pixels more on each side widen the
  view from 90 to 96 degrees. `ScreenXAngleTable` (a column's angle) is
  worked out in the source for `RLViewPixX`.
* **The left sightline:** the BSP walk leaves out what lies wholly outside
  two sightlines from the player (`_RLBSPSight`, `SightRayTable`). The
  table's left one is 46.5 degrees from the view's middle, 1.5 degrees
  outside a view that ends at 45; its right one is at 64.6. This view ends
  at 48, so the left sightline is read `RLSightLeft` (9) entries further on
  in the table: 49.7 degrees, as far outside the view. The build stops when
  `RLSightLeft` is too small for `RLViewPixX`.
* **Messages** are three parts of 10 characters, one in each third.
* **Layers:** BG1 is the views, in 256 colours; BG2 the status bars and,
  while the game is paused, the menu. BG1's two maps are the views' 18 rows
  (`vmMAP1`, `vmMAP1B`; the frame flip sets `BG1SC`). BG2's map is BG1's
  first one: its rows follow the views' in the same 32×32 (`vmSTATMAP`).
  The IRQs set which layers are shown on which lines (`TM`).

### The one-player status bar

The background is `tools/hud/StatusBar4.png`, 240×32 pixels, 30×4
characters: the three colours of BG palette 2 (CGRAM 9, 10, 11: `4A4A4A`,
`8C8C8C`, `313131`) and one more colour of any value, which becomes pixel
value 0, transparent. `statusbar.py` reads it at every build and stops at
another colour. Places of 8×8 pixels that are the same share one character,
also when one is the other mirrored left-right or upside down; VRAM has room
for 48 different characters of 16 bytes (the picture has 40:
`build/statusbar.log`), and the build stops at more. Digits, face, arms and
keys are sprites; their places, in pixels from the picture's left edge
(`rlstatus.inc`): ammo 10, health 60, face 111, keys 141 / 153 / 164, arms
141, armor 184.

| IRQ | where | writes |
|---|---|---|
| bottom | in the blank | mode 3, BG1 + sprites (`TM` `$11`), CGRAM 0 = the palette's entry 0 |
| middle | the horizontal blank before the status bar's first line | BG2 + sprites (`TM` `$12`), mode 4, no sprites on the sub screen, CGRAM 0 = the palette's entry 3 (`CECECE`) |

* **Mode 4** gives BG2 four colours a character; BG1 stays 256 colours. It
  reads one row of BG3's map as offsets of BG2's columns: BG1's first map's
  first row, character numbers without attributes, so none.
* **The labels** are the picture's transparent pixels: the backdrop, CGRAM
  0, shows there. The game draws in colour 0 too (a few wall textures: the
  palette's entry 0 is `AD7373`), so CGRAM 0 is the labels' colour on the
  status bar's lines only. The tint (hit, pickup, radiation suit) is added
  to the backdrop as well (`CGADSUB`).
* **The middle IRQ's** six writes land in that horizontal blank: the first
  54 to 55 dots before the status bar's first line starts, the last 12.5
  before (MesenCE, every frame of a run: 1,950 on E4M2, 1,803 on TNT MAP12).
  It runs in the pause menus too.

### Pause menus

A menu is BG2 over the views. Its map buffer holds the views' 18 rows in
both engines: the menu's 14 from row 2 (split screen) or row 4 (one player),
its blank in the others. While a menu is open BG2 shows a map of its own, in
the character sets that are not shown then, after the menu's characters
there (`vmMENUMAPAB` `$2800` or `vmMENUMAPDE` `$6C00`, `rlmenus.inc`): the
buffer's rows, then a copy of the status bar's rows where the game's map has
them, so BG2's scroll is the game's. BG2 goes to that map when the first
menu's map is loaded and back to the game's when the menus end.

The menus' HDMA: channel 5 BG2's characters (the menu's over the views, the
game's at the status bar), channel 6 `TM` (a menu's table; the status bar's
entries are the game's values), channel 3 BG2's scroll. A menu's map is 216
pixels wide: over the views' lines the scroll puts it in the middle of the
picture (`_RLMenuHDMAHOFS`; one player `BG2HOFS`, split screen `BG2HOFS` and
`BG2VOFS`). The split screen rewrites a menu's `TM` table for its lines
(`_RLMenuTMSplit`): player 1's bar first, the views 16 lines longer. The
skull is sent to VRAM a frame at a time, from the ROM, when it changes
(`menuskull.py`: both frames unpacked, `build/gen/MENUSKULL.BIN`).

### Tested

In MesenCE's FX3 mode (ares has no FX3), one player and split screen:

* **Play:** 600 rendered frames of three levels of each of the six ROMs,
  walking, turning and shooting. With the time step pinned, objects, sectors
  and the players' places, angles and health are in every frame those of the
  same run with 216-pixel views.
* **Menus and screens:** the pause menus from opening to closing (main menu,
  New Game, Multiplayer, skill, episode, Save Game and its slots, the level
  select), a game saved and loaded, a level's end (tally, next level's
  screen, next level), the automap, a deathmatch from its menus into the
  game; DOOM and DOOM II.
* **The super shotgun's picture:** every weapon raised and fired (the
  weapons cheat) in DOOM II, TNT, Plutonia and the DOOM II demo, by both
  players in the split screen (DOOM II, TNT).

## The split screen

* **Views:** two 240×72 views (9 character rows each) between the two
  status bars. The FX3 draws six half-thirds a frame (view 1's A, B, C, then
  view 2's); the upload sends them in pairs, one character set each,
  [1A 1B] [1C 2A] [2B 2C], the last pair to the set both maps share
  (`rlinit.asm`). It also draws each player's weapon into its view
  (`rldrawp.asm`, `wad2pspr.py`).
* **Status bars:** a bar is 12 lines of the cartridge's status bar picture
  made 240 wide (`hudnums.py`: the AMMO field as it is, 10 columns of the
  HEALTH field's middle and 8 of the ARMOR field's twice), in 16 colours:
  30×2 characters, their lines 12–15 empty and not shown (`RLHudCut`).
  Digits, icons, keys and the weapon's picture are sprites. Both players'
  bars are the same 60 characters and the same two rows of BG2's map, which
  its vertical scroll puts on each player's lines:

  | lines | shown | BG2's scroll puts |
  |---|---|---|
  | player 1's bar, view 1 | BG1, BG2, sprites (`TM` `$13`) | the bar's rows on player 1's lines, the empty rows after them over view 1 |
  | view 2 | BG1, sprites (`$11`) | |
  | player 2's bar | BG2, sprites (`$12`) | the bar's rows on player 2's lines |

  BG2's rows in BG1's first map's 32×32: row 18 empty, 19–20 the bar, 21–31
  empty (its empty character is player 1's spare key character). Under
  player 1's bar BG1 shows its maps' rows 30–31: in the first map BG2's
  empty rows (no priority), in the second zero words. They lie behind the
  bar, whose characters have priority and no transparent pixel in their 12
  lines (`hudnums.py` stops at one). Places, from the bar's left edge
  (`rlstatus.inc`): ammo icon 6, digits 16; health 56, 74; weapon picture
  111; keys 149 / 161 / 172 (deathmatch: skull 147, frags 162); armor 188,
  206.
* **Player 2:** the engine plays one player at a time. After player 1's turn
  in a frame, `_RLSwapPlayers` exchanges the player variables with
  `P2Save` and the player and weapon code runs again (`rlsplit.asm`).
  `P2Carry` takes player 2's inventory to the next level (`rage.asm`).
* **IRQs:** the top one turns the display on before player 1's status bar;
  the middle one writes player 2's colour (`COLDATA`) in the horizontal
  blank after view 1's last line, with BG1 and sprites for view 2 and BG2's
  scroll of the lower half (in the pause menus the scroll only); the bar
  IRQ (`_RLIRQBar2`), in the horizontal blank after view 2's last line,
  shows BG2 and sprites for player 2's bar; the bottom IRQ sets player 1's
  colour, both layers and the scroll of the upper half in the blank. The
  middle and the bar IRQ's writes land in those blanks in every frame of a
  run (MesenCE: 1,923 on E4M2, 1,782 on DOOM II MAP01).

## Converting from a WAD

Each part of a data set can be built from a WAD and switched back to the
cartridge's. The conversions follow how the SNES version was made from the
PC data: which DOOM texture became which SNES wall and floor colour, how
each wall and sprite was resized, and how each sound effect was resampled.
These rules come with the source (`tools/rules/`); `make data` adds DOOM's
palette and texture signatures from your `DOOM.WAD` (`tools/rules.py
install`, giving `data/*.json`). `make data LEARN=1` learns them from your
cartridge again instead, and `rules.py check` compares the result with
`tools/rules/`.

The game targets of the README (`make doomfx`, `doom2`, `tnt`, `plutonia`,
`shareware`) copy `gamedata-fx3` to `gamedata-<game>`, link it as `data/`
and run these steps on it: `doomfx` runs `wad2gfx.py` (`DFMASKED`: 12
see-through middle textures, 64 KB of strips from the walls' banks),
`wad2art.py --cart skill` and `wadlevels.py` (as `make wadgfx`, `wadart`,
`wadlevels`); DOOM II, TNT and Plutonia `make doom2set` with the settings
below; shareware `make swset`; then each the music (`make wadmusic`), the
reworked skies (`make skypng`) and the build, copied to `roms/`. The steps
also work alone on the linked data set:

```sh
make wadlevels WAD=DOOM.WAD [MAPS="E1M6 E3M5"]                 # make fx3levels
make wadgfx    WAD=DOOM.WAD [PWAD=x.wad]                        # make fx3gfx
make wadart    WAD=DOOM.WAD                                     # make fx3art
make wadsfx    WAD=DOOM.WAD [FULL=1]                            # make fx3sfx
```

* **Levels** (`wad2rl.py`, `wadlevels.py`): a port of Sculptured's RIPDOOM
  level converter. The BSP comes from the WAD; FACES, LINES, SECTORS, OBJECTS,
  BLOCKMAP and the door/stair/floor/lift lists are built as RIPDOOM did. Line
  types the engine has no code for are cleared. Where a floor ends is worked
  out as the PC does (`Converter.height`), where RIPDOOM's rules differ: a
  rise by the shortest lower texture takes the WAD's texture heights, a side
  without one counting as the first texture (RIPDOOM: always 64; DOOM II
  MAP07's exit step rises 16); a floor lowered to its lowest neighbour, or to
  8 above its highest, stays when it is there already (RIPDOOM moved it up to
  the neighbour, or up 8); a rise to the next higher floor stays when there is
  none; line 83 lowers to the highest neighbour (RIPDOOM: the lowest). WAD
  texture names map to the cartridge's walls and floor colours. The visibility
  table (REJECT) is computed with 2D portal flow (`rlpvs.py`): it must never
  hide a visible sector, and it is much tighter than the WAD's. Converted maps
  match the FX3 levels to 98–100 % in every field (`wad2rl.py compare`) except
  the upper and lower textures of two-sided lines (42 % and 49 %).
* **Node rebuilds** (`wadnodes.py`, ZokumBSP at commit `22af6de`): every
  converted map gets new nodes (`-np=b`: node picks that split fewer segs and
  make fewer subsectors; `-nb`: no back side for lines whose back sector is
  closed and never moves). Nothing visible changes, and the maps get smaller.
  A map whose BSP, areas, vertexes, segs and faces still exceed one 64 KB bank
  is rebuilt without invisible segs and with look-alike sectors merged, and
  when the ROM is full the map that gains most is rebuilt. If a map still
  does not fit, it keeps the cartridge version (DOOM II, TNT, Plutonia: it is
  left out). `wadlevels.py --retry MAPS` tries left-out maps again on the
  levels converted before (as for the FX3's third megabyte), smallest
  first; each is converted again just before it is added, because a level's
  vertex pointers hold the vertex base (`!RLVERTEXBASE`) of its conversion,
  which the largest sector count moves.
* **Walls and sprites** (`wad2gfx.py`): the PC art in the SNES palette, with
  the cartridge's size savings learned per wall and sprite. Wall columns are
  shared with the most similar column of the same wall until the strips fit
  the 20 wall/sprite banks. The converted art is closer to the PC than the
  cartridge's in less space. The engine has 232 sprites (the FX3 cartridge
  206: no multiplayer frames), not the 229 of the source's `ImageList` (three
  barrel-explosion frames were missing), and the gib frames after them
  (`GIBS_PAGE0`, `IMAGES/GIBS.INC`).
* **Title, menus, fonts** (`wad2art.py`): `TITLEPIC`, the menus in DOOM's
  menu lettering (scaled to the cartridge's line height) and the menu skull
  (the in-game message font stays the cartridge's). `--intermission` adds the WIMAP pictures, `--textfont` the
  credits/end-text font, `--episodes N` limits the episode menu, `--title PNG`
  takes a 256×224 picture instead of `TITLEPIC`, `--cart ITEM,...` keeps the
  cartridge's skill/episode menu, skull or text font. Every build keeps the
  cartridge's skill menu (`make wadart`, `doom2set`, `swset` and `doomfx` pass
  `--cart skill`).
* **Pause, Save Game and Load Game menus** in the cartridge's lettering
  (the cartridge had no saving: `menus.py build` assembles them from its
  menu font; "Rumble:" from the FX3 main menu), retouched by hand in
  `tools/menus/*.png`. `menus.py retouch`
  puts them into the data set; `make data`, `wadart`, `fx3art`, `doom2set`,
  `swset` and `doomfx` run it (`PNGMENUS=` leaves them out).
* **Weapons** (`wad2cut.py --weapons`; the CUT format is described there,
  `wad2cut.py show` renders a weapon): the PC frames at the cartridge's
  scale (216/320), clipped at the view bottom, each 8×8 tile with its best
  palette. A frame has a character in VRAM for each of its tiles, 75 at most
  (`RLMaxCutSprCHRs`; the largest, the BFG firing, takes 74): the converter
  shrinks a bigger one, and `rlweapons.asm` checks every frame of the data
  set's weapons when assembling.
* **Sound effects** (`wad2soundfx.py`): the WAD sounds resampled, cut and
  levelled as the cartridge did, stored as BRR (`brr.py`). A look-ahead
  limiter keeps them below full scale (the matched gain would clip most WAD
  sounds). `--drop-missing` silences sounds the WAD lacks. 7 samples are
  resident in sound RAM, 27 (and the three chainsaw sounds below) are streamed
  into the APU blast buffer. The demon death sample was never played (demons
  die with the imp's sound): its slot holds DOOM II's super shotgun
  (`DSDSHTGN`, whole, 4 kHz). The chainsaw has the WAD's start-up (`DSSAWUP`),
  cutting (`DSSAWFUL`) and hit (`DSSAWHIT`) sounds as streamed effects (4 kHz,
  at most 1.47 s: the cutting sound fades out, the others play whole; at the
  WAD's own level, not boosted), the start-up and hit ones in the two other
  demon death effect numbers. The imp's "active" sound (`DSBGACT`) was never
  played either (the engine has no active sounds): in DOOM II, TNT and
  Plutonia its slot holds the arch-vile fire's sound, `DSFLAMST` and `DSFLAME`
  timed as on the PC (the start, after 8 tics the crackle, after 28 more the
  crackle again; 1.47 s at 4 kHz, at the WAD's level). The player death's two
  quieter variants (the player dies at full volume) carry `DSSLOP`, a corpse
  the arch-vile raises, and the gibs' (6 kHz, 0.98 s, its peak at the
  cartridge sounds' level). A streamed sound already in a slot is replayed
  from there (the slot keeps the sample's start address). The DOOM II
  monsters' own sight, pain and death sounds (`DOOM2SFX`, 19 when the WAD has
  them) take effect numbers past the driver's table (`$6A`-`$7C`,
  `rlsound.inc` `TurboExtraFirst`): turbo sounds in the super shotgun's sample
  number at 4 kHz (at most 1.47 s, a longer one fades out), at the level of
  the cartridge sound that stood in for them (`src/include/d2sfx.inc`; a sound
  the WAD lacks keeps its stand-in). The 65816 starts them with `$2F`'s record
  and gives the two far distance steps a quarter and half the volume, as the
  cartridge's quieter records (`_RIUSSExtra`). A slot of a shared sample
  number gets its sample address set again before a replay (`_RIUSQ7500`). A
  slot is held for its sound's length (`rlsound.asm` `TurboBPV`: each effect's
  bytes per VBlank), a sound is not restarted in its first 9 VBlanks, and a
  louder sound takes the quietest slot when none is free (`_RIUSQSteal`).
* **Music** (`tools/music/`, `make wadmusic`): `wad2music.py` converts the
  WAD's MUS scores into song modules for the SPC700 driver (*Song format*),
  played with the cartridge's instruments and arranged by the rules of the
  cartridge's own conversions (instrument per GM program, voice priorities,
  an echo of the lead part, repeats as pattern calls), with every note's
  velocity, drum hits included. Every track ends with a rest: at its loop
  the driver frees the track's voices without a release, so a note still
  sounding there held at its sustain level. A song must fit sound
  RAM; one that does not is simplified step by step (stand-in instruments,
  no echo, no guitar layer, no velocity detail, coarser or no pitch bends, fewer
  chord voices), and otherwise keeps the cartridge's song. Every ROM uses
  its WAD's music (`make wadmusic WAD=...` on each data set;
  DOOM-FX from the Ultimate DOOM `DOOM.WAD`, whose Episode 4 uses Episode 1-3
  songs as on the PC). Kept from the cartridge because they do not fit sound
  RAM: DOOM II `D_DDTBLU`, `D_DDTBL2`, `D_DDTBL3`; TNT `D_THEDA2`. The
  title song's tracks stay under the priority of the title menus' sounds
  (*Title menu sounds*).
  `rlsong.py` reads the songs (`list`, `dump`, `midi`, `compare`),
  `spcrender.py` renders them to WAV through the real driver (in an SPC
  emulator, `spcrender/build.sh <libgme source>`).

## DOOM II, TNT and Plutonia

`make doom2set` settings (the Makefile's `TNT_SET` and `PLUTONIA_SET`):
DOOM II the defaults; TNT `NAMES=tnt BANK3F=0x6000 MASKED=65536
MASKEDBANKS=3C` and `MASKEDMAPS` its 17 maps; Plutonia `NAMES=plutonia
BANK3F= MASKED=65536 MASKEDBANKS=29` and `MASKEDMAPS` its 19 maps. The
reworked skies: `TNT_SKIES`, `PLUTONIA_SKIES`.

* **Maps** in the first 32 level slots as one sequence (`!RLEPISODELEN =
  99`): *New Game* goes to skill, then MAP01; secret levels, MAP30 ending the
  game, level names and the three skies as on the PC. Every map's nodes are
  rebuilt.
* **Monsters:** all DOOM II monsters (`!RLDOOM2MONSTERS`; their images in a
  second image page), with the MAP07, MAP30 and MAP32 specials:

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
  | Boss brain, shooter | monsters appear at random spots; killing it ends the game | no cubes; DOOM's finale text |

* **Super shotgun** (weapon type 16): 2 shells, 20 pellets with twice the
  shotgun's spread (*Shotgun pellets*), its own frames from the WAD; between
  shotgun and chainsaw in the weapon cycle. Its picture in the status bars
  is `tools/hud/SuperShotgun.png`: 32×16 pixels on a transparent background,
  in the colours of the weapon pictures' sprite palette (CGRAM 144–159;
  another colour becomes the nearest of them). `hudarms.py` puts it behind
  the data set's eight pictures at every build (`build/gen/STATARMS.DEF0`;
  for the split screen, in the bars' rows 1–11, `STATARMS2P.DEF0`); the
  engine takes the nine with `!RLDOOM2MONSTERS` (2,304 bytes of RAM in bank
  `$7F`; eight: 2,048).
* **Walls:** a wall set chosen for the maps (`--map-walls`, `wallset.py`):
  252 slots picked by visual likeness to the WAD textures, stored as 2×4
  blocks indexed into per-group 256-block codebooks (wall format 3,
  `wallvq.py`); `WALLS=rle` gives the older run-length format 2. Skies are
  placed at the PC's horizon. Flats are one colour each.
* **Switches:** every switch the maps use has its own slot, with its pressed
  state (`SW1*`/`SW2*`, the alternate texture of `TEXTURE2.TBL`) also when
  the maps never show that state, and its texels count 8 times in the
  codebooks (`SWITCH_WEIGHT`), so lamps and levers keep their colours.
* **Middle textures of two-sided lines** (grates, bars, fences, windows,
  and those without holes, which the PC draws once, untiled) are drawn
  masked with the objects, so monsters behind them show through: up to 32
  textures, 255 high and 256 wide, chosen by area seen per byte within
  `MASKED` bytes of strips. DOOM II's banks are full, so its 48 KB come out
  of the walls. TNT and Plutonia get one more GamePak bank for them first
  (`MASKEDBANKS`, of `$3C $39 $29 $23 $27 $2B`: the one their maps leave
  emptiest; a second one cost each a map), the rest comes out of the walls;
  `MASKEDMAPS` counts only the maps that fit. DOOM II has 15 masked
  textures, TNT 14, Plutonia 11; left out (used on few sides): DOOM II
  SKSPINE2 BFALL1 BIGBRIK2 SP_FACE2 PIPE4 TEKBRON1, TNT FIREBLU1 BROWN96
  ROCK4 GSTFONT2 METAL PIPE2 SP_ROCK1 BRONZE2 METAL2, Plutonia A-BROCK2
  FIRELAVA METAL STONE6 A-BRBRK2. Animated ones show their first frame.
* **Score screen:** the WAD's `INTERPIC` behind every level (`wad2art.py
  --interpic`), no map and no level markers; no DOOM episode text between
  maps (MAP09, 18, 27), only at the end of the game. The finished level's
  name above FINISHED, from the WAD's `CWILVnn` pictures (`--level-names`;
  the shareware set has them too, from `WILVem`).
* **Music** from the WAD (`make wadmusic`, see above).

## The 2 MB shareware set

The same engine and source build a 2 MB ROM with everything in the GamePak
ROM, as on the original cartridge. Its data set carries `data/regions.json` (a
copy of `tools/regions-2mb.json`, written by the script below): it lists no
CPU-only sections and replaces `tools/regions.json`, so `make` on that set
gives a 2 MB ROM (`romcheck.py` pads to 2 MB). The set lives in its own data
directory, as the DOOM II sets do; switch with the `data` link.

Data-set flags in `levels.inc`: `!RLEPISODES` (episodes offered, score
screens kept), `!RLNOPLASMABFG` (no plasma/BFG frames), `!RLORDERSCREEN`
(every episode in the menu; the missing ones, and the end of the game after
the end text, show the order screen, `wad2art.py --order HELP2`).

| | original cartridge | shareware | full build |
|---|---|---|---|
| ROM | 2 MB | 2 MB (1.3 MB used) | 4 MB |
| levels | 22 | 9 | 36 (DOOM II: 32) |
| GSU RAM | 64 KB, no battery | 128 KB, battery | 128 KB, battery |

Like the 4 MB ROMs, the 2 MB ROM needs the FX3 (the sd2snes / FXPak Pro FX3
core, MesenCE's FX3 mode).

* `tools/mk2mb.py shareware` keeps the nine Episode 1 slots, makes E1M8 end the
  game and sets `!RLEPISODES = 1` and `!RLNOPLASMABFG`. With
  `--wad` it rebuilds the three walls whose texture the shareware WAD lacks
  (PIPE4, ROCKRED3, STARG2) from the texture the maps use there (PIPE2,
  REDWALL1, STARG3).
* `tools/mk2mb.py demo` (`make doom2demo WAD=DOOM2.WAD`, after `make
  doom2`): a copy of the DOOM II data set cut to MAP01–MAP03, after which
  the game ends (`roms/DOOM2-DEMO-FX.sfc`). Its 1.8 MB end past 2 MB, so the
  ROM is 4 MB.
* **Everything from the WAD** except the engine, the music, the status bar,
  the palette, the list of wall slots and the title, menus and fonts below:
  maps, walls, sprites, intermission picture, order screen, sound effects and
  weapon frames. Sounds the WAD lacks are silent, art it lacks is a 1×1
  placeholder (38 of 67 walls and 163 of 232 sprites are used).
* **Title screen:** `tools/title/TITLE.png`, the WAD's `TITLEPIC` at
  256×224 with a retouched bottom line ("PROVIDED BY id FREE OF CHARGE •
  PRICE $9.00"), converted by `wad2art.py --title`.
* **Menus:** the retouched Pause, Save Game and Load Game menus
  (`tools/menus/*.png`, `menus.py retouch`); the cartridge's skill and
  four-episode menus, menu skull and text font (`wad2art.py --cart`). `!RLORDERSCREEN`: a new game on Episodes 2–4 shows the WAD's
  order screen (`HELP2`) until a button is pressed, then the title.
* **Windows and grates** (the BRNBIG/BRNSMAL windows, BROWNGRN) are drawn
  masked, as on the PC; the cartridge had none.

Tested in MesenCE: boot → title → E1M1, the episode menu, E1M8's end text →
order screen → title, every map, save/load on all nine maps. The shareware
licence allows passing on `DOOM1.WAD` unchanged only: a ROM built from it is
for your own use.

## Engine limits

* Sectors: 255 per map (look-alike sectors are merged above that).
* BSP nodes and areas: 1664 each (`MaxRLVisNodes`/`MaxRLVisAreas`).
* BSP, areas, vertexes, segs and faces of a map: one 64 KB GamePak bank.
* Level RAM image (LINES, BLOCKMAP, OBJECTS, REJECT): 43 KB; REJECT moves to
  the GamePak ROM when the rest needs the room.
* Fixed objects: 180 per map (`MaxRLFObjects`). Movable objects: sized per
  data set, at most 300.
* Per frame: 127 visible sectors and, a view, 256 visible segments (the
  original: 168) and 28 visible objects (split screen: 27); the BSP area
  list is filled in chunks so nothing is left out; floors/ceilings, wall pieces, wall and floor plot data
  share the plot data room and stop before they overrun other data (what does
  not fit is left out for that frame; the original had a fixed array of 40
  floors/ceilings and no check).
* Light tasks: at most 40 per map (the task table holds 48 for all kinds).
* Textures: heights and widths powers of two, up to 128 × 256
  (`gfxlimits.py` checks every strip at build time).

## Speed

Frame rates in MesenCE's FX3 mode (cart type `$17`/`$18`: 4× the Super FX 2
clock), Hurt Me Plenty, 600 rendered frames of `dettest.py` input (a restart
after the player's death left out):

| game | level | fps |
|---|---|---|
| DOOM-FX | E1M1, E3M6, E4M5 | 20.0, 19.8, 19.8 |
| DOOM II | MAP01, MAP15, MAP29 | 19.8, 19.9, 19.4 |
| TNT | MAP01, MAP12, MAP28 | 19.7, 19.8, 19.7 |
| Plutonia | MAP01, MAP11, MAP32 | 20.0, 19.9, 20.0 |
| Shareware | E1M1, E1M4, E1M8 | 20.0, 19.8, 20.0 |

The slowest level found is E4M2: 17.1 with this input, 15.0 standing at its
start; the split screen makes 19.3 on E1M1 (16.5 standing at its start) and
14.0 on E4M2 (11.2). The FX runs 20 % of the time on E1M1 and 33 % on E4M2
(split screen: 36 % and 46 %; `MESEN_GSU_IDLE`). The frame rate is set by the
transfer to video RAM (*The FX3*, below) more than by the FX: with an FX ten
times as fast (`--gsuclock 1000`) E4M2 makes 18.3, the split screen 18.5
there. What makes the renderer faster than the original's:

* **Wall band buffer:** walls are drawn 8 pixels wide into a buffer and
  plotted row by row, so the pixel cache never reads back the screen.
* **BSP visibility bits:** the walk skips subtrees the player's sector cannot
  see.
* **BSP walk in chunks:** the segment passes run after each 1 KB chunk and
  the walk stops once the view is covered.
* **Wall texel loops** (cartridge wall format): a magnified wall plot keeps a
  texel's pixels in a LOOP (9 cycles a pixel instead of 15), a minified one
  steps a whole run in a LOOP (25 instead of 36).
* **Wall colour maps in GSU RAM:** the wall pixel loops read the lit colour
  from a RAM copy instead of switching the ROM bank to the colour maps and
  back for every pixel.
* Smaller gains: the BSP walk fits the 512-byte GSU cache, fast paths for
  single-colour floor strips and skies, and a LOOP for magnified wall plots
  (wall format 3).

## The FX3

* **Cart type `$18`** (FX3 + RAM + battery; `romcheck.py` accepts `$17`/`$18`
  only), map `$20`, 128 KB FX RAM at `$70-$71`, battery backed (the save
  games).
* **Registers at `$7000`** (`snes.inc`: `sfxBASE`), mirrored every `$400`.
  There is no `$6000-$7FFF` RAM window and no RON/RAN handover.
* **No FX IRQ:** STOP sets R15 to 0. The main loop polls it while it waits
  for a frame (`rlmain.asm` `_RLPollGSU`) and does what the FX IRQ did: the
  drawn third to WRAM, the next FX phase started. It leaves that to the
  IRQs in the last 5 lines before one (top, middle, bottom): the phase's
  end code takes ~2 lines with IRQs off, and a late top IRQ would leave the
  screen's top lines black. `CONFIG` keeps the FX IRQ masked (MesenCE
  still raises one).
* **Screen thirds to VRAM** (`rlirq.asm` `_RLCopyThird`, `_RIBStream`): the
  FX draws each third of the view (10 columns, 11 520 bytes) into one buffer;
  it is copied strip by strip into a ring of 24 strips in WRAM
  (`$7E:8000-$EBFF`, the save code's work area, unused while a level runs).
  Each blank sends as much of the ring as fits before the top IRQ (one DMA
  per piece, 160 bytes a line, 5 lines kept free): thirds A and B go to the
  character set of the view being built and may be split over two blanks;
  C goes to the set both views share, so it goes whole, in one blank, with
  the flip. The flip only sets BG1SC: both views' maps stay in VRAM
  (`vmMAP1` `$7400`, `vmMAP1B` `$7C00`). The next frame's A follows in the
  same blank; the top IRQ then does what follows each third (vars swap after
  A, joypad after B, frame done after C).
* **Why 20 fps:** the blank (lines 200–22) has room for about 82 lines of
  DMA, 13 KB; a frame is 3 × 11 520 bytes. After A and B, C fits in the rest
  of a blank only when B ended early, so a frame takes three blanks. Faster
  frames would need either a sixth character set, a C for each view (no
  room in VRAM: six sets are 69 KB of its 64), a C split over two blanks
  (the right third tears for a field), or a smaller view.
* **FX speed vs. the vars swap:** a frame's tasks phase starts only after
  the previous frame's A was sent and its vars swapped (`TQMiscTokens`), so
  the sounds and status of each frame reach the CPU.

## Cartridge and memory map

The ROM is **4 MB** (map `$20`, type `$18`: FX3 + RAM + battery, 128 KB FX
RAM). The FX3 maps the ROM linearly for the CPU: all 4 MB at `$C0-$FF`, the
first 3 MB also at `$40-$6F` (the FX too) and the first 2 MB as LoROM at
`$00-$3F:8000`. The FX reads the first 3 MB.

| file offset | CPU address | contents |
|---|---|---|
| `$000000-$1FFFFF` | `$00-$3F:8000`, `$40-$5F` (also FX) | **GamePak ROM**: FX code, walls, sprites, the level parts the FX reads, colour maps, CPU code |
| `$200000-$2FFFFF` | `$60-$6F` (also FX) | GamePak ROM too: data sections that do not fit the first 2 MB (the code stays there: home banks); from the top down, CPU-only data that does not fit the last MB (`$E0-$EF`) |
| `$300000-$3FFFFF` | `$F0-$FF` (CPU only) | level RAM images, music, menus, pictures, weapon graphics, status bar, save and cheat code |

| FX RAM | contents |
|---|---|
| `$70:0000-$FFFF` | variables, screen buffer, sectors, objects, vertexes, lines, visibility bits, the renderer's work lists |
| `$71:0000-$ACBF` | level RAM image, copied from ROM at level start |
| `$71:ACC0-$AEFF` | wall band buffer |
| `$71:AF00-$CFFF` | the walls' colour maps (33 × 256 bytes), copied from ROM at level start |
| `$71:D000-$FFFF` | save games (12 KB, battery backed) |

In bank `$70`:

* **The screen buffer** is 10 columns of 20 characters in both engines
  (`RLBufCharX`: a third of the view); variables lie in its rows that are
  not shown (*Both engines in one ROM*), and the sectors start after the
  last column's rows that are (`RAM7D`, `tools/sections.json`).
* **The lines' counts** (a byte a line: the frame it was last seen in) lie
  in the high bytes of the rotated vertexes' Y, which the engine does not
  use (`_RLLineRLCounts`, `rlmisc.asm`).
* **The visible segments** (`_RLVSegList`, 256 of 62 bytes) lie after the
  lists of the objects, the trace and the draw. The plot data starts where
  a view's list ends (`VSegListEnd`), so a view with few segments leaves
  their room to the plots. The game logic's lists share the segments'
  memory; the area and segment list follows the longest segment list.

Video RAM (words): the views' five character sets, A, B, C (both views'),
D, E, a third of 10 × 18 characters of 64 bytes each, end at `$7080`. From
there:

| one player | | split screen | |
|---|---|---|---|
| `$7080` | keys (3), a spare character | `$7080` | player 1's keys (3), a spare character (BG2's empty one) |
| `$70C0` | digits 0, 1: top halves | `$70C0` | digits 0, 1: top halves |
| `$7100` | face (12) | `$7100` | player 2's keys (3), a spare one, its weapon picture (8) |
| `$71C0` | digits 0, 1: bottom halves | `$71C0` | digits 0, 1: bottom halves |
| `$7200` | digits 2–9 | `$7200` | digits 2–9 |
| `$7400` | BG1's first map: 18 rows | `$7400` | BG1's first map: 18 rows |
| `$7640` | BG2's rows: the status bar's 4 | `$7640` | BG2's rows: an empty one, the bar's 2, 11 empty |
| `$76C0` | weapon (75) | `$7800` | the bars' picture (60 characters of 32 bytes) |
| `$7B70` | arms (8), a spare character | `$7BC0` | menu skull (4) |
| `$7C00` | BG1's second map: 18 rows | `$7C00` | BG1's second map: 18 rows |
| `$7E40` | menu skull (4) | `$7E40` | icons' top halves (8), player 1's weapon picture (8), icons' bottom halves (8) |
| `$7E80` | the status bar's picture (up to 48 characters of 16 bytes) | `$7FC0` | 64 zero words (the second map's rows 30–31) |

A digit is a 16×16 sprite (characters n, n+1, n+16, n+17), so the digits lie
in pairs of rows of the sprites' 16-wide character table; the split screen's
icons likewise. The status bars' sprite characters are in the upper half of
that table (character numbers of 9 bits).

`tools/regions.json` lists what goes into the CPU-only ROM; a data set's own
`data/regions.json` replaces it (the 2 MB builds: none).

## Save games

* **Save:** pause → *Save Game* → one of three slots (not while dead). A slot
  is named after its level ("E1M3 TOXIN REFINERY", "MAP10 REFUELING BASE").
* **Load:** pause → *Load Game*. The level is restarted, then everything is
  put back: monsters and objects, doors and lifts, switches, the automap,
  health, ammo, weapons, keys and the level time.
* **Storage:** a save keeps only what changed since the level started: the
  level blocks XORed with the freshly set-up level, plus the game variables,
  packed with a small LZ77 (1.2–2.7 KB). Saving restarts the level the same
  way, so the game continues exactly as after loading that save. Each slot
  has a checksum, and saves load only into the ROM build that wrote them,
  and only into the engine (one player or split screen) that made them.
* **Code:** `src/engine/savegame.asm`, `src/include/savegame.inc`; menu art by
  `tools/menus.py`.

## Cheats

* **Entry:** the pause menu passes every new joypad state to `CheatPress`
  (`src/engine/cheats.asm`, from `rlmenus.asm`); each of the three cheats
  follows its own sequence. A press that continues a cheat already begun is
  taken by it and does nothing in the menu (A and Down are menu buttons);
  the first presses (R, L, Right) do nothing there. Only in the main pause
  menu, with the joypad, and not while dead.
* **Ammo, weapons, keys:** ammo to the maximum (doubled with the backpack),
  every weapon the set has (no plasma rifle or BFG in the shareware set; the
  super shotgun in DOOM II, TNT and Plutonia), the six keys, 200% armor,
  health raised to 100%. The FX3 cartridge gives 200/50/50/300 ammo and sets
  the health to 100%.
* **Invulnerability:** 3600 VBlanks (60 s), as the sphere.
* **Map:** `ComputerMap` = 2: the computer map, and the automap draws every
  moving object (the original code for it, disabled in the 1995 source,
  `rlautomap.asm`). Reset at the next level.
* **Messages:** "VERY HAPPY AMMO ADDED", "INVULNERABILITY!", "COMPUTER AREA
  MAP", shown when the game goes on. The FX3 cartridge checks the sequences
  while playing.

## Title menu sounds

* **Effects:** the FX3 cartridge's: `swtchn` when the menu opens and for
  accept and back, `itemup` when the skull moves, `noway` for a save slot
  that cannot be loaded (the cartridge: a wrong access code). `title.asm`
  `TTLMenuSound` sends `DCOM_START_EFFECT`; the three effects are in the
  common module, in sound RAM with the driver. None with *Sounds* off. The
  pause menu has none, on the cartridge either: the driver is faded out
  while it shows.
* **Against the title's song:** an effect takes a voice from a song note of
  the same or a lower priority, and a song note takes its voice back the
  same way (`noway` 155, `swtchn` and `itemup` 160, halved when the effect's
  note ends). `wad2music.py` keeps the title song's tracks at 152 or less
  (`PRI_TITLE`; a level song's lead tracks have 200), so a menu sound plays
  to its end and the song's notes on that voice are skipped meanwhile.

## Song format

The SPC700 driver (`src/spc700/driver.asm`, APU `$0700`–`$1EDF`) loads one
module per song: song data and BRR samples from `$6517`, plus driver table entries
(sample addresses `$1F00`, instruments `$2156`, envelopes `$221C`, song
pointer `$25C4`). A song is a track count and a pointer per track. Timer 1
runs at 50 Hz; each tick adds the tempo to an 8-bit accumulator and the
sequencer steps on the carry.

| byte | meaning |
|---|---|
| `$00`–`$7F` | note: previous + (b >> 3) − 8, length (b & 7) + 1 |
| `$80`–`$BF` | note b − `$60`, length = next byte |
| `$C0`–`$DF` | rest b − `$BF` |
| `$F8` `$FD` `$FE` `$FF` | rest 32, 64, 128, 256 |
| `$EF` n l | note n, length l |
| `$F5` i | instrument |
| `$F2` v, `$F1` a b | volume, volume scale |
| `$ED` v | velocity |
| `$FB` p | pan offset |
| `$F3` p, `$E5` f v m, `$E6` | voice priority, voice allocation, default allocation |
| `$E9` m | voices sound effects may take |
| `$FA` t | tempo |
| `$F6` … | pattern call (address, end, count, transpose, volume scale, skip) |
| `$EB` / `$EC` … `$00` | pitch slide (`$EC`: key off first) |
| `$F4` | legato |
| `$F7` w, `$E0` w | fine pitch, detune |
| `$E1`–`$E4` x | envelope overrides |
| `$EA`, `$E7`, `$FC` f | key off, reset, flag |
| `$F9`, `$F0` | loop the track, end |

Notes are MIDI note numbers. The cartridge's songs step about once every
2.88 MUS ticks (MUS: 140 Hz); `wad2music.py` uses tempo 0, 50 steps a second,
2.8 MUS ticks a step.

## Source layout

```
doom.asm            master file: mapper, settings, module list
src/macros.inc      asar replacements for xa/xl features, project macros
build/gen/          generated by tools/build.sh: layout.inc (section placement, layout.py),
                    cached0.inc / cached1.inc (each engine's cached values, fixup.py),
                    MUSIC_D.C (the music driver, packed: music/drvasm.py), the status bar's
                    background, the menu skull's frames and the weapon pictures
                    (statusbar.py, menuskull.py, hudarms.py)
src/include/        the original headers + levels.inc, exmy.inc, dmlevels.inc, savegame.inc,
                    rumble.inc, d2sfx.inc, gibs.inc
src/spc700/         the sound CPU: driver.asm, the cartridge's music driver as source
                    with this port's changes
src/engine/         the original modules + savegame.asm, cheats.asm, rumble.asm, order.asm,
                    handover.asm and the split screen's rlsplit.asm, rldrawp.asm and
                    rlpspr.asm; startscreen.asm replaces legal.asm, exmy.asm the
                    e1my/e2my/e3my.asm level modules
data/               generated game data (not distributed)
tools/              build, conversion and test tools
tools/doomfx-src/   the files of the DOOM-FX source release `make data` reads
tools/rules/        the WAD conversion rules (textures to walls, wall and sprite sizes, sound effects)
tools/skies/        reworked skies (make skypng)
tools/music/        the music converter and song tools (make wadmusic)
tools/test/         test and analysis scripts (not used by the build)
tools/legacy/       the xa/xl reference assembler and the xa → asar translator
```

The first commits are the translation: with the original data it assembles
byte for byte to the original tool chain's ROM. Engine changes of this port
since then are marked `this port` in the source.

### Tools

Every script's header has the details and its usage.

| Build (`make`, `tools/build.sh`) | |
|---|---|
| `build.sh` | the build: generated menus and pictures, music driver, layout, cached values, build id, graphics check, section checks, asar (both engines), ROM check |
| `enginecheck.py` | the two engines' sections: `lint` (the section switches in blocks on `!SPLIT` and its four flags) and `syms` (labels' sections in both engines, FX code in code sections, `iwt r15` within the bank, one RAM map) |
| `layout.py` | the "linker": places the ROM sections (`regions*.json`, `sections.json`, `merged.json`), writes `build/gen/layout.inc` |
| `merge.py` | both engines' ROMs into one (`build/merged.json` from `layout.py`) |
| `fixup.py` | keeps `build/gen/cached<engine>.inc` current: the GSU alignment pads, constants and `ds` sizes asar cannot compute in place (`%align_pad`, `%cached`, `%cachedds`; the asserts check them). The sources are never rewritten. |
| `statusbar.py` | the one-player status bar's background from `tools/hud/StatusBar4.png` (`build/gen/STATUS4.DEF0`, `.MAP`) |
| `menuskull.py` | the menu skull's two frames as they go to VRAM (`build/gen/MENUSKULL.BIN`) |
| `hudarms.py` | the status bars' weapon pictures with the super shotgun's, `tools/hud/SuperShotgun.png` (`build/gen/STATARMS.DEF0`, `STATARMS2P.DEF0`) |
| `gfxlimits.py` | checks walls and sprites against the engine's limits; holds the wall/sprite bank lists |
| `romcheck.py` | pads the ROM to 2 or 4 MB, checks the header, sets the checksum |

| Data set from your files (`make data`) | |
|---|---|
| `mkdata.py` | builds a whole data set from the FX3 cartridge, `DOOM.WAD` and `tools/doomfx-src/` |
| `rules.py` | the WAD conversion rules in `tools/rules/`: `install` into a data set (with `DOOM.WAD`'s palette and texture signatures), `export` learned ones, `check` |
| `fx3_gfx.py` | walls, sprites and colour maps from a cartridge ROM, rebuilt in the engine's format |
| `fx3_convert_levels.py` | the 36 FX3 levels as level data files and `levels.inc` |
| `menus.py` | `build`: the pause/save/load menus from the cartridge's lettering; `retouch`: puts in `tools/menus/*.png`; `dm`: the pause menu's New Game / Multiplayer / Deathmatch menus; `ls`: its *Which Level?* line and the level select menu (`build.sh` runs both) |
| `hudnums.py` | the split screen's 12-line status bars: pictures, digits, weapon pictures and the icons from the WAD (`Status2P.def0`, `StatusDM.def0`, `StatNum2P.def0`, `StatArms2P.def0`, `HudIcons.def0`, `hudicons.inc`) |
| `wad2pspr.py` | the split screen's weapons, drawn into the views, from the WAD |
| `titlemenus.py` | the title menus (New Game / Load Game, Single Player / Multiplayer, Cooperative / Deathmatch, skill, episode, monsters, level, slots) for `title.asm`; `build.sh` runs it |
| `startscreen.py` | the start screen's text: the PC start-up log of the data set's game; `build.sh` runs it |
| `datagen/` | `mkdata.py`'s package: `fx3_art.py`, `fx3_music.py`, `rlmus.py` (the song, effect and music driver command numbers), `fx3dec.py` with `emu65816.py` and `dis65816.py` (the FX3 cartridge's own 65816 decompressor run under emulation), `tilequant.py` (full-colour screens to 4 bpp tiles and palettes), `snesgfx.py` (tiles, palettes, previews) |

| From a WAD (`make doom2set`, `swset`, `wadlevels`, `wadgfx`, ...) | |
|---|---|
| `wad2rl.py` | WAD maps to Reality Engine level data; `learn` / `compare` against the cartridge's levels |
| `wadlevels.py` | puts converted levels into the data set and fits them into the ROM (DOOM II profile; `--retry MAPS`: left-out maps again) |
| `wadnodes.py` | rebuilds a map's nodes with ZokumBSP so it fits one bank |
| `rlpvs.py` | the sector visibility table (REJECT/PVS) of a map |
| `wad2gfx.py` | walls, sprites and masked middle textures |
| `skypng.py` | a 128x128 picture as one of the skies (`make skypng SKY=n PNG=...`, after the art conversions; `tools/skies/`) |
| `wallset.py`, `wallvq.py` | the wall set for a WAD's maps; wall format 3 (VQ blocks and codebooks) |
| `wad2art.py` | title screen, menus, menu skull, fonts, score screens, level names |
| `wad2cut.py` | weapon HUD frames (the CUT format; `show` renders a weapon) |
| `wad2soundfx.py` | sound effects (BRR) |
| `mk2mb.py` | `shareware`: cuts a data set down to a 2 MB ROM |

| Libraries | |
|---|---|
| `wad.py` | the WAD reader all tools use |
| `snescomp.py` | the DeCompress formats: decompressors and compressors (`comp.asm`) |
| `rlmusic.py` | reads and writes the music and sound data (`RLDATA/MUSIC`) |
| `brr.py` | BRR sample encoder/decoder (`wad2soundfx.py`) |
| `rlcompare.py` | compares two level data sets field by field (`wad2rl.py compare`) |

| Tests and analysis | |
|---|---|
| `mesenrun/` | the headless MesenCE runner (`mesenrun.cpp`, `build.sh`; `tools/mesence-doomfx.patch`: the 4 MB map and the GSU probes) |
| `aresrun/` | the headless ares runner (`main.cpp`, `build.sh`, `ares-probes.patch`), for Super FX 2 ROMs: ares has no FX3, so it runs none of this repository's |
| `test/dettest.py` | deterministic play test: hashes, screenshots, RAM dumps, profiles |
| `test/det_suite.sh` | `dettest.py` on several levels, compared with a baseline |
| `test/savetest.py` | save and load through the pause menu, checked byte for byte |
| `test/gsuprof.py` | GSU cycles per routine from a `mesenrun` profile |
| `test/delaycheck.py` | GSU branch delay slot hazards in the sources |

| Music (`tools/music/`) | |
|---|---|
| `wad2music.py` | `convert`: a WAD's MUS music into song modules of the data set; `song`: one song as WAV |
| `musiclib.py` | the cartridge's instrument library and the song module builder |
| `mus.py` | reads DOOM's MUS lumps |
| `rlsong.py` | reads the songs: `list`, `dump`, `midi`, `compare` with the WAD's MUS |
| `spcrender.py`, `spcrender/` | renders songs to WAV through the SPC700 driver (libgme's SPC emulator) |
| `drvasm.py` | assembles the music driver `src/spc700/driver.asm` and packs it (`build/gen/MUSIC_D.C`); `--check`: without this port's changes it is the cartridge's driver |
| `disspc700.py` | SPC700 disassembler (the music driver) |

| Legacy (`tools/legacy/`, not used by the build) | |
|---|---|
| `xasm.py` | reference re-implementation of the original xa/xl assembler and linker |
| `xa2asar.py` | translates the original sources to asar syntax |
| `mkproject.py` | generated the first asar project tree with `xa2asar.py` (do not run it on this repository) |

**Tests** need the headless MesenCE runner (`tools/mesenrun/build.sh <MesenCE
source>`; set `MESENRUN`). MesenCE continues the archived Mesen 2; its
Super FX timing differs slightly, so results from the two do not compare
frame for frame. MesenCE runs these ROMs in its FX3 mode (cart type `$18`).

* `test/dettest.py`: deterministic play — pins the frame time and the buttons to
  the rendered frame, hashes the game state every rendered frame, takes
  screenshots and RAM dumps; options for menus, level, skill, joypad and mouse
  input, GSU profiling.
* `test/det_suite.sh`: `dettest.py` on 5 levels (`LEVELS="0 1 7"`: those a change
  touches), each level's result, and `--compare` against a baseline.
* `test/savetest.py ROM NAME LEVEL...`: save and load through the pause menu, every
  saved block checked byte for byte.
* `test/gsuprof.py`: GSU cycles per routine (`MESEN_GSU_PROF=<file>`).
  `MESEN_GSU_IDLE=<file>`: GSU time running, stopped, or waiting for the
  ROM/RAM bus, per frame and per GSU address (`MESEN_GSU_IDLE_FROM=<frame>`).
* `test/delaycheck.py`: GSU branches whose delay slot holds a prefix or a
  multi-byte instruction.
* `MESEN_RAM=random|ones`: random or set power-on RAM.
