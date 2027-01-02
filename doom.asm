; DOOM for the Super Nintendo / FX3 (the Super FX of The Ultimate DOOM cartridge)
; Reality Engine by Randy Linden, Sculptured Software 1995.
; Master assembly file for asar (https://github.com/RPGHacker/asar).
;
;	make (tools/build.sh: layout, fixup, then asar -I. doom.asm build/doom.sfc)
;
norom			; sections are placed by file offset (build/gen/layout.inc, tools/layout.py)
warnings disable Wfeature_deprecated
math pri on			; operator precedence
math round on			; integer math (as the original xa assembler)

!SPLIT ?= 1			; 1: the split screen engine, 0: the one-player (FX3) engine (tools/build.sh)
!MERGED ?= 0			; 1: both engines in one ROM, this one assembled for its place there (tools/build.sh)
assert !MERGED || !SPLIT == 0, "the split screen engine is only built into the ROM with both engines (MERGED=1)"
;
;	What the split screen engine has that the one-player engine has not.  A
;	condition on the engine names its reason; !SPLIT itself only where it is
;	the engine that matters (the handover, the title, whose save a slot
;	holds).  The four go together: they are not built one without the others.
;
!TWOVIEWS #= !SPLIT		; two views a frame: view 2's phases, half-thirds, a pool of visible objects per view
!TWOPLAYERS #= !SPLIT		; a second player: its controller, inventory and turn; co-op and deathmatch
!HUDBARS #= !SPLIT		; a 12-line status bar per player (icons, no face) above and below the views
!FXWEAPON #= !SPLIT		; the weapons drawn into the views by the FX (no weapon sprites)

incsrc "src/macros.inc"
incsrc "build/gen/cached!SPLIT.inc"	; values asar can not compute in place (tools/fixup.py)
incsrc "build/gen/layout.inc"

incsrc "src/engine/monitor.asm"
incsrc "src/engine/bank00.asm"
incsrc "src/engine/vectors.asm"
incsrc "src/engine/random.asm"
incsrc "src/engine/rlram0.asm"
incsrc "src/engine/rlram1.asm"
incsrc "src/engine/rlram2.asm"
incsrc "src/engine/rlram3.asm"
incsrc "src/engine/rlram7.asm"
incsrc "src/engine/rlwallimgdef0.asm"
incsrc "src/engine/rlwallimgdef1.asm"
incsrc "src/engine/rlwallimgdef2.asm"
incsrc "src/engine/rlwallimgdef3.asm"
incsrc "src/engine/rlfloorsdef.asm"
incsrc "src/engine/musicdat.asm"
incsrc "src/engine/rl.asm"
incsrc "src/engine/rlinit.asm"
incsrc "src/engine/rlmain.asm"
incsrc "src/engine/rllevels.asm"
incsrc "src/engine/rlgsu.asm"
incsrc "src/engine/rlirq.asm"
incsrc "src/engine/rlnmi.asm"
incsrc "src/engine/rlpro.asm"
incsrc "src/engine/rlplayer.asm"
incsrc "src/engine/rumble.asm"
incsrc "src/engine/rlplayer2.asm"
incsrc "src/engine/rlweapons.asm"
incsrc "src/engine/rlweapons2.asm"
incsrc "src/engine/rlweapons3.asm"
incsrc "src/engine/rlobjects.asm"
incsrc "src/engine/rlobjects2.asm"
incsrc "src/engine/rlmobjects.asm"
incsrc "src/engine/rlmobjects2.asm"
incsrc "src/engine/rlmobjects3.asm"
incsrc "src/engine/rlenemies.asm"
incsrc "src/engine/rlenemies2.asm"
incsrc "src/engine/rlenemies3.asm"
incsrc "src/engine/rlenemies4.asm"
incsrc "src/engine/rlenemies5.asm"
incsrc "src/engine/rlenemies6.asm"
incsrc "src/engine/rlenemies7.asm"
incsrc "src/engine/rlprojectiles.asm"
incsrc "src/engine/rlradius.asm"
incsrc "src/engine/rlmove.asm"
incsrc "src/engine/rlmove2.asm"
incsrc "src/engine/rlmove3.asm"
incsrc "src/engine/rlmove4.asm"
incsrc "src/engine/rlmove5.asm"
incsrc "src/engine/rlmove6.asm"
incsrc "src/engine/rlmove7.asm"
incsrc "src/engine/rlmove8.asm"
incsrc "src/engine/rluse.asm"
incsrc "src/engine/rluse2.asm"
incsrc "src/engine/rlmath.asm"
incsrc "src/engine/rlbsp.asm"
incsrc "src/engine/rlsegs.asm"
incsrc "src/engine/rlsegs2.asm"
incsrc "src/engine/rlsegs3.asm"
incsrc "src/engine/rlsegs4.asm"
incsrc "src/engine/rlvsegs.asm"
incsrc "src/engine/rlvsegs2.asm"
incsrc "src/engine/rlvsegs3.asm"
incsrc "src/engine/rlvsegs4.asm"
incsrc "src/engine/rlvobjs.asm"
incsrc "src/engine/rlbuild.asm"
incsrc "src/engine/rltrace.asm"
incsrc "src/engine/rltracew.asm"
incsrc "src/engine/rltracew2.asm"
incsrc "src/engine/rltracew3.asm"
incsrc "src/engine/rltracew4.asm"
incsrc "src/engine/rltracew5.asm"
incsrc "src/engine/rltracef.asm"
incsrc "src/engine/rltracef2.asm"
incsrc "src/engine/rltracef3.asm"
incsrc "src/engine/rltraceo.asm"
incsrc "src/engine/rltraceo2.asm"
incsrc "src/engine/rltraceo3.asm"
incsrc "src/engine/rlmisc.asm"
incsrc "src/engine/rlmisc2.asm"
if !TWOPLAYERS	; (split screen)
incsrc "src/engine/rlsplit.asm"
endif
incsrc "src/engine/rllines.asm"
incsrc "src/engine/rlsectors.asm"
incsrc "src/engine/rlsound.asm"
incsrc "src/engine/rlsound2.asm"
incsrc "src/engine/rlsound3.asm"
incsrc "src/engine/rltasks.asm"
incsrc "src/engine/rllights.asm"
incsrc "src/engine/rltoggles.asm"
incsrc "src/engine/rlplats.asm"
incsrc "src/engine/rldoors.asm"
incsrc "src/engine/rlfloors.asm"
incsrc "src/engine/rlceilings.asm"
incsrc "src/engine/rllifts.asm"
incsrc "src/engine/rldraww.asm"
incsrc "src/engine/rldrawf.asm"
incsrc "src/engine/rldrawf2.asm"
incsrc "src/engine/rldrawo.asm"
incsrc "src/engine/rldraw.asm"
incsrc "src/engine/rldraw2.asm"
if !FXWEAPON	; (split screen)
incsrc "src/engine/rldrawp.asm"
endif
incsrc "src/engine/rlwalls.asm"
incsrc "src/engine/rltextures.asm"
incsrc "src/engine/rlimages.asm"
if !FXWEAPON	; (split screen)
incsrc "src/engine/rlpspr.asm"
endif
incsrc "src/engine/rlcolour.asm"
incsrc "src/engine/rlrgb.asm"
incsrc "src/engine/rltext.asm"
incsrc "src/engine/rlmsg.asm"
incsrc "src/engine/rlstatus.asm"
incsrc "src/engine/rlautomap.asm"
incsrc "src/engine/rlmenus.asm"
incsrc "src/engine/objdata.asm"
incsrc "src/engine/objdata2.asm"
incsrc "src/engine/objdata3.asm"
incsrc "src/engine/exmy.asm"
if !MERGED	; (both engines in one ROM)
incsrc "src/engine/handover.asm"	; (first in INIT: the other engine's way in)
endif
incsrc "src/engine/init.asm"
incsrc "src/engine/snes.asm"
incsrc "src/engine/sys.asm"
incsrc "src/engine/debug.asm"
incsrc "src/engine/vars.asm"
incsrc "src/engine/savegame.asm"
incsrc "src/engine/cheats.asm"
incsrc "src/engine/nmi.asm"
incsrc "src/engine/irq.asm"
incsrc "src/engine/common.asm"
incsrc "src/engine/comp.asm"
incsrc "src/engine/xfer.asm"
incsrc "src/engine/sincos.asm"
incsrc "src/engine/inverse.asm"
incsrc "src/engine/sightray.asm"
incsrc "src/engine/rlpixscale.asm"
incsrc "src/engine/rlcutdef.asm"
incsrc "src/engine/rlcutdata.asm"
incsrc "src/engine/musicdrv.asm"
incsrc "src/engine/logo.asm"
incsrc "src/engine/logo2.asm"
incsrc "src/engine/sculpt.asm"
incsrc "src/engine/title.asm"
incsrc "src/engine/startscreen.asm"
incsrc "src/engine/order.asm"
incsrc "src/engine/rage.asm"
incsrc "src/engine/score.asm"
incsrc "src/engine/xband.asm"
incsrc "src/engine/rl2.asm"
incsrc "src/engine/rev.asm"

%section_close()


;
;	section end positions, used by tools/layout.py
;
if defined("PRINT_LAYOUT")
	incsrc "build/gen/layout_end.inc"
endif
