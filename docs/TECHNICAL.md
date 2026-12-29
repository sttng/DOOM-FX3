# DOOM-FX: technical notes

Details behind the [README](../README.md): the build, how the data is
converted, the DOOM II and shareware sets, the engine's limits and
speed-ups, the FX3, the memory map, save games, the music driver and
song format and the tools.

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

`tools/build.sh` assembles the music driver (`music/drvasm.py`), places the
ROM sections and refreshes the cached constants until stable (`layout.py`,
`fixup.py`), writes the build id for save games, checks the graphics limits
(`gfxlimits.py`), assembles, then `romcheck.py` pads the ROM to 2 or 4 MB
and sets the header and checksum.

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
  types the engine has no code for are cleared. WAD texture names map to the
  cartridge's walls and floor colours. The visibility table (REJECT) is
  computed with 2D portal flow (`rlpvs.py`): it must never hide a visible
  sector, and it is much tighter than the WAD's. Converted maps match the FX3
  levels to 98–100 % in every field (`wad2rl.py compare`) except the upper
  and lower textures of two-sided lines (42 % and 49 %).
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
  barrel-explosion frames were missing).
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
  `wad2cut.py show` renders a weapon): the PC frames at the 216/320 view
  scale, clipped at the view bottom, each 8×8 tile with its best palette; a
  frame too big for its tile budget is shrunk.
* **Sound effects** (`wad2soundfx.py`): the WAD sounds resampled, cut and
  levelled as the cartridge did, stored as BRR (`brr.py`). A look-ahead
  limiter keeps them below full scale (the matched gain would clip most WAD
  sounds). `--drop-missing` silences sounds the WAD lacks. 7 samples are
  resident in sound RAM, 27 (and the three chainsaw sounds below) are
  streamed into the APU blast buffer. The
  demon death sample was never played (demons die with the imp's sound):
  its slot holds DOOM II's super shotgun (`DSDSHTGN`, whole, 4 kHz). The
  chainsaw has the WAD's start-up (`DSSAWUP`), cutting (`DSSAWFUL`) and hit
  (`DSSAWHIT`) sounds as streamed effects (4 kHz, at most 1.47 s: the
  cutting sound fades out, the others play whole; at the WAD's own level,
  not boosted), the start-up and hit ones in the two other demon death
  effect numbers. The imp's "active" sound (`DSBGACT`) was never played
  either (the engine has no active sounds): in DOOM II, TNT and Plutonia
  its slot holds the arch-vile fire's sound, `DSFLAMST` and `DSFLAME` timed
  as on the PC (the start, after 8 tics the crackle, after 28 more the
  crackle again; 1.47 s at 4 kHz, at the WAD's level). The player death's
  two quieter variants (the player dies at full volume) carry `DSSLOP`, a
  corpse the arch-vile raises (6 kHz, 0.98 s). A streamed sound already in
  a slot is replayed from there (the slot keeps the sample's start
  address).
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

* **Super shotgun** (weapon type 16): 2 shells, wider aim window, its own
  frames from the WAD; between shotgun and chainsaw in the weapon cycle.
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
* Per frame: 127 visible sectors; the BSP area list is filled in chunks so
  nothing is left out; floors/ceilings, wall pieces, wall and floor plot data
  share the plot data room and stop before they overrun other data (what does
  not fit is left out for that frame; the original had a fixed array of 40
  floors/ceilings and no check).
* Light tasks: at most 40 per map (the task table holds 48 for all kinds).
* Textures: heights and widths powers of two, up to 128 × 256
  (`gfxlimits.py` checks every strip at build time).

## Speed

Frame rates in MesenCE's FX3 mode (cart type `$17`/`$18`: 4× the Super FX 2
clock), Hurt Me Plenty, 600 rendered frames of `dettest.py` input:

| game | level | fps |
|---|---|---|
| DOOM-FX | E1M1, E3M6, E4M5 | 20.0, 20.0, 20.0 |
| DOOM II | MAP01, MAP15, MAP29 | 19.1, 20.0, 20.0 |
| TNT | MAP01, MAP12, MAP28 | 20.0, 20.0, 20.0 |
| Plutonia | MAP01, MAP11, MAP32 | 20.0, 20.0, 20.0 |
| Shareware | E1M1, E1M4, E1M8 | 20.0, 20.0, 20.0 |

The FX is busy 2–4 % of the time; the frame rate is set by the transfer to
video RAM (*The FX3*, below). What makes the renderer faster than the
original's:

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
  top/bottom IRQs in the last 5 lines before them: the phase's end code takes
  ~2 lines with IRQs off, and a late top IRQ would leave the view's top lines
  black. `CONFIG` keeps the FX IRQ masked (MesenCE still raises one).
* **Screen thirds to VRAM** (`rlirq.asm` `_RLCopyThird`, `_RIBStream`): the
  FX draws each third of the view (9 columns, 10 368 bytes) into one buffer;
  it is copied strip by strip into a ring of 24 strips in WRAM
  (`$7E:8000-$EBFF`, the save code's work area, unused while a level runs).
  Each blank sends as much of the ring as fits before the top IRQ (one DMA
  per piece, 160 bytes a line, 5 lines kept free): thirds A and B go to the
  character set of the view being built and may be split over two blanks;
  C goes to the set both views share, so it goes whole, in one blank, with
  the flip. The flip only sets BG1SC: both views' maps stay in VRAM
  (`vmMAP1` `$7000`, `vmMAP1B` `$7C00`). The next frame's A follows in the
  same blank; the top IRQ then does what follows each third (vars swap after
  A, joypad after B, frame done after C).
* **Why 20 fps:** the blank (lines 200–22) has room for about 82 lines of
  DMA, 13 KB; a frame is 3 × 10 368 bytes. After A and B, C fits in the rest
  of a blank only when B ended early, so a frame takes three blanks. Faster
  frames would need either a third character set (no room in VRAM: 6 × 10 KB
  plus the status bar, weapon and maps is more than 64 KB), a C split over
  two blanks (the right third tears for a field), or a smaller view
  (216×136 would give ~28 fps).
* **FX speed vs. the vars swap:** a frame's tasks phase starts only after
  the previous frame's A was sent and its vars swapped (`TQMiscTokens`), so
  the sounds and status of each frame reach the CPU.

## IRQs, time step, driver commands

* **IRQ lines:** the top and bottom IRQs come a line ahead (`RLVIntTopQ`,
  `RLVIntBottomQ`, `rle.inc`) and WAI for the end of their line, so one held
  up by code with IRQs off still turns the display on (after `RLVIntTop`)
  or off (after `RLVIntBottom`) in the horizontal blank. An FX start from an
  IRQ waits for the top IRQ when fewer than 5 lines are left before it
  (`GSUStartLines`: a phase's end code and start take up to ~2.5 lines),
  and the main loop's poll reads the raster position with IRQs off (an IRQ
  handler latches it too).
* **Time step:** `FPSCount` (VBlanks since the last frame) is at most
  `FPSCountMax` (39), the end of the FX's speed table (`rlmisc.asm`
  `_RLSpeedFPSRatios`); the VBlank count stops at 255 instead of going
  round. After a stall of 40 VBlanks or more the next frame's step came
  from the bytes behind the table.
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

| VRAM (words) | contents |
|---|---|
| `$0000-$653F` | the view's character sets: A, B, C (shared), D, E (5 × `$1440`) |
| `$6540-$6FFF` | status bar, face, numbers, arms, keys |
| `$7000-$74FF` | view 0's map, status bar map (BG1/BG2) |
| `$7500-$7B2F` | weapon sprites |
| `$7C00-$7EBF` | view 1's map (rows 18–21: a copy of the status bar rows) |
| `$7F80-$7FFF` | menu skull (in the menus) |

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
  has a checksum, and saves load only into the ROM build that wrote them.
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

## Rumble

* **Protocol** (`src/include/rumble.inc`): the LRG rumble controller takes
  16 bits on port 1's IO bit (`WRIO` bit 6), each clocked by a read of
  `$4016`: `%01110010`, then the two motors' strengths. The effects and
  their waves are the FX3 cartridge's.
* **Send** (`src/engine/rumble.asm`, `rumble_send`): the FX3 cartridge reads
  the joypads itself (latch, 16 bits, one more) and sends the 16 bits right
  behind, 0.3 ms from the latch to the last bit. Here the buttons come from
  the automatic read, so the send starts with such a read of its own (latch,
  16 clocks at the automatic read's pace, one more): the controller sees
  what the cartridge gives it. Sent alone, 4 to 6 ms after the automatic
  read's latch, the 16 bits did nothing on an LRG controller.
* **When:** every frame: in a level from the top IRQ (the effects' waves
  mixed, `RumbleFrame`), elsewhere from the NMI (motors off); not with a
  mouse in port 2.

## Music driver

* **Source** (`src/spc700/driver.asm`): Sculptured's SPC700 driver of the
  cartridge, taken apart into source, with every address inside it a
  label. Both cartridges hold the same driver, byte for byte; the 1995 one
  has a stamp behind the boot code that loads it: `SNDDRVR`, `01 03`,
  `DOOM`, `RANDYL` (Randy Linden's build for DOOM).
  `tools/music/drvasm.py` assembles it with asar and packs it
  (`build/gen/MUSIC_D.C`, the driver the ROM holds). `!ORIGINAL = 1`
  assembles the cartridge's driver byte for byte (`drvasm.py --check`
  compares it with the data set's `MUSIC_D.C`, which the build no longer
  uses). The driver is loaded at `$0700` and ends at `$1EDF`: the modules
  load from `$1EE0`, so it has no room left. The save games' build id
  does not cover it (`src/spc700/`).
* **This port's changes** (marked `this port` there): the driver's main
  loop made one song step, ran one queued command and made one voice update
  per pass. A pass takes most of a 20 ms timer tick as it is (the voice
  update 13 ms, a song step 2 or more, the volume ramp 1) and waits in the
  turbo loop while a streamed sound's block comes in (2.4 ms each). Every
  pass longer than a tick lost the other ticks: the music slowed down while
  sounds loaded, by 1 to 2% over a fight and by a tenth in its worst
  second. And a queued command waited a pass for each one ahead of it: a
  fight's sound commands (four for a streamed sound) piled up to 27 of the
  queue's 32 places. The loop now counts the ticks and makes a song step
  for each, and runs all the queued commands. A step that starts or ends a
  note is followed by a voice update before the next step, as in the
  driver's own order (the update frees the ended note's voice and keys the
  new note on), tick or no tick. The ticks are read again before a voice
  update, so a tick never has its voice update before its step: the two
  timers tick together, and the driver's loop, reading one after the other,
  keyed a step's notes on a tick late about a dozen times a minute. A
  song's first step is made at once and the ticks that go by during it are
  dropped (the driver's loop made one step for them all); so are the ticks
  from while no song runs, and further ones once 8 are owed. The voice
  update still runs once per pass, less often under load. The new code
  takes the place of the old tick code and of a leftover piece of source
  text in the driver image (`$1E90`).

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
src/layout.inc      section placement (generated)
build/gen/          generated by tools/build.sh: MUSIC_D.C (the music driver, packed: music/drvasm.py)
src/include/        the original headers + levels.inc, savegame.inc, rumble.inc
src/spc700/         the sound CPU: driver.asm, the cartridge's music driver as source
                    with this port's changes
src/engine/         the original modules + savegame.asm, cheats.asm, rumble.asm, order.asm;
                    startscreen.asm replaces legal.asm, exmy.asm the e1my/e2my/
                    e3my.asm level modules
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
| `build.sh` | the build: music driver, layout, cached values, build id, graphics check, asar, ROM check |
| `layout.py` | the "linker": places the ROM sections (`regions*.json`, `sections.json`), writes `src/layout.inc` |
| `fixup.py` | refreshes the cached alignment pads, constants and `ds` sizes the asserts guard |
| `gfxlimits.py` | checks walls and sprites against the engine's limits; holds the wall/sprite bank lists |
| `romcheck.py` | pads the ROM to 2 or 4 MB, checks the header, sets the checksum |

| Data set from your files (`make data`) | |
|---|---|
| `mkdata.py` | builds a whole data set from the FX3 cartridge, `DOOM.WAD` and `tools/doomfx-src/` |
| `rules.py` | the WAD conversion rules in `tools/rules/`: `install` into a data set (with `DOOM.WAD`'s palette and texture signatures), `export` learned ones, `check` |
| `fx3_gfx.py` | walls, sprites and colour maps from a cartridge ROM, rebuilt in the engine's format |
| `fx3_convert_levels.py` | the 36 FX3 levels as level data files and `levels.inc` |
| `menus.py` | `build`: the pause/save/load menus from the cartridge's lettering; `retouch`: puts in `tools/menus/*.png` |
| `titlemenus.py` | the title menus (New Game / Load Game, skill, episode, slots) for `title.asm`; `build.sh` runs it |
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
| `aresrun/` | the headless ares runner for the 2 MB ROMs (`main.cpp`, `build.sh`, `ares-probes.patch`) |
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

* `test/dettest.py`: deterministic play — pins the frame time, hashes the game
  state every rendered frame, takes screenshots and RAM dumps; options for
  menus, level, skill, joypad and mouse input, GSU profiling.
* `test/det_suite.sh`: `dettest.py` on 5 levels (`LEVELS="0 1 7"`: those a change
  touches), each level's result, and `--compare` against a baseline.
* `test/savetest.py ROM NAME LEVEL...`: save and load through the pause menu, every
  saved block checked byte for byte.
* `test/gsuprof.py`: GSU cycles per routine (`MESEN_GSU_PROF=<file>`).
  `MESEN_GSU_IDLE=<file>`: GSU time running, stopped, or waiting for the
  ROM/RAM bus, per frame and per GSU address (`MESEN_GSU_IDLE_FROM=<frame>`).
* `test/delaycheck.py`: GSU branches whose delay slot holds a prefix or a
  multi-byte instruction.
* `MESEN_RAM=random|ones`: random or set power-on RAM; `tools/aresrun` runs a
  Super FX 2 ROM in ares (ares has no FX3).
