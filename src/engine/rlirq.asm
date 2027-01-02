	arch 65816
;**********************************************************************
;*                                                                    *
;*                   P R O J E C T :   REALITY_ENGINE                 *
;*                                                                    *
;*                          ENGINE IRQ MODULE                         *
;*                                                                    *
;**********************************************************************

	incsrc "src/include/rage.inc"
	incsrc "src/include/rle.inc"
	incsrc "src/include/snes.inc"
	incsrc "src/include/snesmac.inc"

	; public _RLInitIRQ
	; public _RLIRQTop
	; public _RLIRQBottom


	%section(ENGINE)
;
;	* * * * * * *       INITIALIZE REALITY_ENGINE IRQS       * * * * * * *
;
	; dbr ?
	; dpr 0
_RLInitIRQ:
	rep #$20		; mode 'A!'
	stz.b IRQTPhase	; Phase of TOP IRQ Operations
	stz.b IRQBPhase	; Phase of BOTTOM IRQ Operations
	stz.w RQBytes	; (this port) no screen thirds waiting in WRAM
	stz.w RQHead
	stz.w TQStrip
	stz.w TQNoCopy
	stz.w WeaponWait
	stz.w TUpThird	; (FX3 line) the upload starts with an A
	stz.w TUpOff
	lda.w #1	; (_RLGSUReqMisc)
	sta.w TQMiscTokens
	sep #$20
	rep #$10		; mode 'aX!'
	ldx.w #RLHIntL	; Horizontal Interrupt
	stx.w HTIMEL
	ldx.w #RLVIntTopQ	; Vertical Interrupt
	stx.w VTIMEL
	ldx.w #lo16(_RLIRQTop)	; Top IRQ
	lda.b #bank(_RLIRQTop)
	jml.l InitIRQ	; Initialize IRQs


	%section(ENGINE_RAMCODE)
;
;	* * * * * * *       MIDDLE IRQ (THIS PORT)       * * * * * * *
;
;	In the horizontal blank after RLVIntMid's line.  Split screen, between
;	the views: the tint of player 2's half (COLDATA, red/green/blue, added
;	to BG1/BG2; player 1's: the bottom IRQ), BG1+OBJ for view 2 and BG2's
;	scroll of the lower half (in the menus the scroll only).  One player,
;	above the status bar: mode 4 and BG2+OBJ, its labels' colour as the
;	backdrop, and no OBJ on the sub screen (the weapon's lower sprites,
;	behind the status bar's BG2, would blend into its tint; the top IRQ puts
;	it back for the translucent weapon).  The IRQ comes a line ahead
;	(RLVIntMidQ: a late IRQ still makes it) and WAIs for that line's end;
;	then the bottom IRQ (split screen: the bar IRQ).  An IRQ from a line
;	above RLVIntMidQ to 2 lines above the bottom IRQ's is this one (maybe
;	late: an IRQ handler or a third's copy ran into its line; else the top
;	IRQ would never come), any other a GSU IRQ.  Either way the GSU's IRQ
;	code runs after it.
;
	; dbr ?
	; dpr 0
_RLIRQMid:
	sep #$20		; mode 'a!'
	pha
	lda.l _SLHV	; Latch Raster Position
	lda.l _STAT78	; Update H/V Counters
	lda.l _OPVCT	; Get Low 8Bits VPos
	cmp.b #(RLVIntMidQ-1)
	bcc ._g
	cmp.b #(RLVIntBottomQ-1)
	bcc ._m
._g:
	xba	; (GSU)
	pha
	phb
	lda.b #$00
	pha
	plb
	; dbr $00
	rep #$30		; mode 'AX!'
	phx
	phy
	jmp.w _RLIRQGSU
._m:
	xba
	pha
	phb
	lda.b #$00
	pha
	plb
	; dbr $00
	rep #$10		; mode 'X!'
	phx
	phy
	sep #$10		; mode 'x!'
	lda.b #RLVIntMid	; WAI for the end of the next line (the IRQ comes a line
	sta.w VTIMEL	;  ahead; A, X and Y hold the first values: the writes
	lda.b #RLHIntM	;  land in its horizontal blank)
	sta.w HTIMEL
	lda.w sfxSFR+1	; Clear GSU Flag (its IRQ code runs below anyway)
	lda.w _TIMEUP	; Clear IRQ Flag
	if !TWOVIEWS	; (split screen)
	lda.b IRQTPhase	; The menus: only BG2's scroll (their HDMA has the
	cmp.b #(4*2)	;  layers, their code the tint)
	bne ._mg
	jmp.w ._mv
._mg:
	ldx.w TintsX+select(!TWOPLAYERS,4,1)	; Player 2's (red, green, blue)
	ldy.w TintsX+select(!TWOPLAYERS,5,2)
	else	; (one player)
	ldx.b #$04	; The status bar's lines: mode 4 (BG2 4 colours), BG2+OBJ,
	ldy.b #lo16(RLStatBackdrop)	;  the backdrop its labels' colour
	endif
	lda.w _SLHV	; Latch Raster Position
	lda.w _STAT78	; (reset the OPHCT/OPVCT flip-flops)
	lda.w _OPVCT
	cmp.b #RLVIntMid
	bcc ._w	; (a line early)
	bne ._l	; Past the line: no WAI
	lda.w _OPHCT	; H (9 bits)
	pha
	lda.w _OPHCT
	lsr a
	pla
	bcs ._l
	cmp.b #(RLHIntM-16)
	bcs ._l
._w:
	if !TWOVIEWS	; (split screen)
	lda.w TintsX+select(!TWOPLAYERS,3,0)
	else	; (one player)
	lda.b #RLTMStat
	endif
	wai
	nop	; (the blank starts at H 278; the first write lands at H 289, one player 285: MesenCE)
	nop
	nop
	if !TWOVIEWS	; (split screen; one player: 6 writes, a NOP earlier)
	nop
	endif
	bra ._s
._l:
	if !TWOVIEWS	; (split screen)
	lda.w TintsX+select(!TWOPLAYERS,3,0)
	else	; (one player)
	lda.b #RLTMStat
	endif
._s:
	if !TWOVIEWS	; (split screen)
	sta.w COLDATA
	stx.w COLDATA
	sty.w COLDATA
	lda.b #RLTMView	; View 2's lines: BG1+OBJ (the bar IRQ: player 2's bar)
	sta.w TM
	stz.w TS
._mv:
	lda.b #RLBG2VOFSBottom	; BG2's scroll of the lower half: the bar's rows on
	sta.w BG2VOFS	;  player 2's lines (the layer is not shown before)
	stz.w BG2VOFS
	else	; (one player; the tint is the bottom IRQ's)
	sta.w TM
	stx.w BGMODE
	stz.w TS
	stz.w CGADD	; CGRAM 0
	sty.w CGDATA
	lda.b #hi16(RLStatBackdrop)
	sta.w CGDATA
	endif
	rep #$30		; mode 'AX!'
	if !TWOVIEWS	; (split screen)
	lda.w #RLVIntBar2Q	; The bar IRQ next
	sta.w VTIMEL
	lda.w #RLHIntL
	sta.w HTIMEL
	lda.w #lo16(_RLIRQBar2)
	sta.w GSUIRQRAM+1
	else	; (one player)
	lda.w #RLVIntBottomQ	; The bottom IRQ next
	sta.w VTIMEL
	lda.w #RLHIntL
	sta.w HTIMEL
	lda.w #lo16(_RLIRQBottom)
	sta.w GSUIRQRAM+1
	endif
	bit.w _TIMEUP	; Clear IRQ Flag
	jsr.w _RLGSUStart	; A GSU start that waited for this IRQ, before the sounds
	rep #$30		; mode 'AX!' (the phase code may leave 'a'/'x')
	jsr.w _RLIRQUpdateTSounds	; Turbo sound effects (the blocks that end before
				;  the next IRQ; the top IRQ sends too)
	jmp.w _RLIRQGSU
	assert RLVIntTop+9 < RLVIntMidQ-1 && RLVIntTopQ > 1 && RLVIntMidQ+9 < RLVIntBottomQ-1, "_RLIRQMid: the IRQ lines' windows overlap"

	if !TWOVIEWS	; (split screen)
;
;	* * * * * * *       BAR IRQ (SPLIT SCREEN)       * * * * * * *
;
;	In the lower half of the picture BG1 (the views) is shown on view 2's
;	lines and BG2 (a status bar) on player 2's bar's: the layers' maps share
;	a 32 x 32 (rle.inc's VRAM map).  The middle IRQ sets BG1+OBJ; this IRQ, in
;	the horizontal blank after RLVIntBar2's line (view 2's last), BG2+OBJ, a
;	line ahead with a WAI as the middle one.  The bottom IRQ, in the blank:
;	both layers for the upper half, and BG2's scroll there.  An IRQ from a
;	line above RLVIntBar2Q to 2 lines above the bottom IRQ's is this one
;	(maybe late), any other a GSU IRQ.
;
	; dbr ?
	; dpr 0
_RLIRQBar2:
	sep #$20		; mode 'a!'
	pha
	lda.l _SLHV	; Latch Raster Position
	lda.l _STAT78	; Update H/V Counters
	lda.l _OPVCT	; Get Low 8Bits VPos
	cmp.b #(RLVIntBar2Q-1)
	bcc ._g
	cmp.b #(RLVIntBottomQ-1)
	bcc ._m
._g:
	xba	; (GSU)
	pha
	phb
	lda.b #$00
	pha
	plb
	; dbr $00
	rep #$30		; mode 'AX!'
	phx
	phy
	jmp.w _RLIRQGSU
._m:
	xba
	pha
	phb
	lda.b #$00
	pha
	plb
	; dbr $00
	rep #$10		; mode 'X!'
	phx
	phy
	sep #$10		; mode 'x!'
	lda.b #RLVIntBar2	; WAI for the end of the next line (the IRQ comes a line
	sta.w VTIMEL	;  ahead: the write lands in its horizontal blank)
	lda.b #RLHIntM
	sta.w HTIMEL
	lda.w sfxSFR+1	; Clear GSU Flag (its IRQ code runs below anyway)
	lda.w _TIMEUP	; Clear IRQ Flag
	lda.w _SLHV	; Latch Raster Position
	lda.w _STAT78	; (reset the OPHCT/OPVCT flip-flops)
	lda.w _OPVCT
	cmp.b #RLVIntBar2
	bcc ._w	; (a line early)
	bne ._l	; Past the line: no WAI
	lda.w _OPHCT	; H (9 bits)
	pha
	lda.w _OPHCT
	lsr a
	pla
	bcs ._l
	cmp.b #(RLHIntM-16)
	bcs ._l
._w:
	lda.b #RLTMStat
	wai
	nop	; (the blank starts at H 278; the write then at H 289, as the middle IRQ's)
	nop
	nop
	nop
	bra ._s
._l:
	lda.b #RLTMStat
._s:
	sta.w TM
	rep #$30		; mode 'AX!'
	lda.w #RLVIntBottomQ	; The bottom IRQ next
	sta.w VTIMEL
	lda.w #RLHIntL
	sta.w HTIMEL
	lda.w #lo16(_RLIRQBottom)
	sta.w GSUIRQRAM+1
	bit.w _TIMEUP	; Clear IRQ Flag
	jmp.w _RLIRQGSU
	assert RLVIntMid+9 < RLVIntBar2Q-1 && RLVIntBar2+9 < RLVIntBottomQ-1, "the bar IRQ: the IRQ lines' windows overlap"
	endif

;
;	* * * * * * *       REALITY_ENGINE IRQ AT BOTTOM OF SCREEN       * * * * * * *
;
	; dbr ?
	; dpr 0
_RLIRQBottom:
	sep #$20		; mode 'a!'
	pha
	lda.l _SLHV	; Latch Raster Position
	lda.l _STAT78	; Update H/V Counters
	lda.l _OPVCT	; Get Low 8Bits VPos
	cmp.b #(RLVIntBottomQ-1)	; (this port) From 1 scanline above to 8 below:
	bcc _RIB0900	; the bottom IRQ, maybe late (an IRQ handler ran
	cmp.b #(RLVIntBottom+9)	; into its line; the original took it for a GSU IRQ and
	bcc _RIB1000	; then ran the IRQ again every scanline until the next
_RIB0900:	; frame's: no VRAM upload, the game stalled)
	xba	; (GSU)
	pha
	phb	; Save .DBR
	lda.b #$00
	pha
	plb
	; dbr $00
	rep #$30		; mode 'AX!'
	phx
	phy
	jmp.w _RLIRQGSU

;
;	>>>   SCANLINE AT BOTTOM OF DISPLAY   <<<
;
	; mode 'a'
_RIB1000:
	lda.b #RLVIntBottom	; (this port) The IRQ comes a line ahead (RLVIntBottomQ):
	sta.l VTIMEL	;  WAI for RLVIntBottom's end
	lda.b #RLHIntR	; Right Horizontal Interrupt
	sta.l HTIMEL
	lda.l sfxSFR+1	; Clear GSU Flag
	lda.l _TIMEUP	; Clear IRQ Flag
;	(this port) WAI waits for the IRQ at RLHIntR on this line.  When that
;	point has passed (the IRQ came late after a GSU IRQ handler), WAI would
;	wait up to a frame for the next GSU IRQ (display left blanked, or the
;	VRAM transfer lost): then no WAI.
	lda.l _SLHV	; Latch Raster Position
	lda.l _STAT78	; (reset the OPHCT/OPVCT flip-flops)
	lda.l _OPVCT
	cmp.b #RLVIntBottom
	bcc _RIB1000W	; (a line early: the IRQ is still to come)
	bne _RIB1000L	; Past the line
	lda.l _OPHCT	; H (9 bits)
	pha
	lda.l _OPHCT
	lsr a
	pla
	bcs _RIB1000L
	cmp.b #(RLHIntR-16)	; (the IRQ comes when H reaches RLHIntR)
	bcs _RIB1000L
_RIB1000W:
	lda.b #$80	; Disable Display
	wai
	bra _RIB1000S
_RIB1000L:
	lda.b #$80	; Disable Display
_RIB1000S:
	sta.l INIDISP
	if !TWOVIEWS	; (split screen)
	lda.b #RLTMBoth	; The upper half: both layers, BG2's scroll there
	sta.l TM	;  (the middle IRQ and the bar IRQ go on)
	lda.b #RLBG2VOFSTop
	sta.l BG2VOFS
	lda.b #0
	sta.l BG2VOFS
	else	; (one player)
	lda.b #$03	; The view's lines: mode 3, BG1+OBJ (the status
	sta.l BGMODE	;  bar's: the middle IRQ)
	lda.b #RLTMView
	sta.l TM
	lda.b #0	; CGRAM 0: the palette's own entry again
	sta.l CGADD
	lda.b #lo16(RLViewBackdrop)
	sta.l CGDATA
	lda.b #hi16(RLViewBackdrop)
	sta.l CGDATA
	endif
	lda.b IRQTPhase	; (this port) The tint (split screen: player 1's half), set
	cmp.b #(4*2)	;  here in the blank, before the status bar (split
	beq ._bm	;  screen: player 1's) however late the top IRQ
	lda.l TintsX	;  (not in the menus); red, green, blue
	sta.l COLDATA
	lda.l TintsX+1
	sta.l COLDATA
	lda.l TintsX+2
	sta.l COLDATA
._bm:
;
	xba
	pha
	phb
	lda.b #$00
	pha
	plb
	; dbr $00
	rep #$30		; mode 'AX!'
	lda.w #$00FF	; Close Window Completely
	sta.w WH0
	phx
	phy
	lda.w #RLVIntTopQ	; Initialize Interrupt Timer
	sta.w VTIMEL
	lda.w #RLHIntL	; Left Horizontal Interrupt
	sta.w HTIMEL
	lda.w #lo16(_RLIRQTop)	; Set up Top IRQ
	sta.w GSUIRQRAM+1
	bit.w _TIMEUP	; Clear IRQ Flag
;	cli					; Release Interrupts for GSU
;
;	>>>   IRQ PHASE DISPATCH   <<<
;
;_RIB3000
	ldx.b IRQBPhase	; Menus?
	cpx.w #(4*2)
	bne _RIB3400	; No: the screen thirds
	jmp.w _RIBMenus
_RIB3400:
	jmp.w _RIBStream

;
;	* * * * * * *       MENUS       * * * * * * *
;
	; mode 'AX'
_RIBMenus:
;
;	>>>   TRANSFER STATUS BAR PLAYER WEAPON   <<<
;
	ldx.w WeaponNext+!RLSNESGSUXVarsO	; Same Next Weapon as Last?
	cpx.b WeaponNextOld
	beq _RIBMenus200	; Yes
	stx.b WeaponNextOld	; No!  Different!
;
	stz.w MDMAEN	; Stop HDMAs
	lda.l RLStatArmsDefAddr,x	; Transfer FIRST Strip
	ldy.w #(1<<7)
	ldx.w #vmARMSDEF	; VRAM Destination
	stx.w VMADDL
	ldx.w #(4*32)	; 4 Characters Wide
	sta.w DMA7A1L
	stx.w DMA7NUML
	sty.w MDMAEN
	clc	; Transfer SECOND Strip
	adc.w #(RLStatArmsN*4*32)
	sta.w DMA7A1L
	stx.w DMA7NUML
	sty.w MDMAEN
;
;	>>>   RESTART HDMAS   <<<
;
_RIBMenus200:
	sep #$20		; mode 'a!'
	lda.w HDMAEN_S	; Start HDMAs
_RIBMenus220:
	bit.w _HVBJOY	; Wait for VBlank
	bpl _RIBMenus220
	sta.w HDMAEN
	jmp.w _RLIRQDone


;
;	* * * * * * *       STREAM THE SCREEN THIRDS TO VRAM (FX3 LINE)       * * * * * * *
;
;	The GSU's drawn thirds wait in a ring of strips in WRAM (_RLCopyThird).
;	Each blank sends as much of them as it has room for, through to its
;	last lines: a third may be split over two blanks.  Thirds A and B go to
;	the CHR set of the view being built; C goes to the one CHR set both
;	views share, so it goes whole, in one blank, followed by the flip (BG1
;	shows the other map: no map transfer).  The next frame's A follows in
;	the same blank.  (The blank has room for ~82 lines of DMA, 160 bytes
;	each: C fits after B in the same blank only when B ended early, so at
;	full view a frame takes 3 blanks, 20 fps, with or without a fast GSU.)
;	The top IRQ then does what follows each third
;	(IRQTPhase: TPA/TPB/TPC).  IRQBPhase: 1*2 from the first part of a
;	frame's A to its flip (the pause waits for 0).
;
;	First the palette, the sound effects and a weapon that waited.
;
	; mode 'AX'
_RIBStream:
	jsr.w _RIBRGB	; RGB Palette waiting?
	jsr.w _RLIRQUpdateSounds	; Update Regular Sound Effects
	lda.w #rlfWeaponDEF	; Weapon built, not sent?
	bit.b RLFlags
	bne _RIBS200	; No
	lda.w WeaponWait	; Waited a blank already?
	beq _RIBS200	; No
	jsr.w _RIBWeaponTry	; Yes: first (when it fits)
;
;	>>>   THE NEXT PART   <<<
;
_RIBS200:
	lda.w TUpOff	; A third begun?
	bne _RIBS600	; Yes: on with it
	ldx.w TUpThird
	cpx.w #(2*2)	; C?
	bne _RIBS400	; No
	lda.w RQBytes	; C: all of it in WRAM,
	cmp.w #TQThirdBytes
	bcc _RIBS800
	jsr.w _RLLinesLeft	; and room for all of it?
	cmp.w #TUCLines
	bcc _RIBS800	; No: next blank
	jsr.w _RIBExtrasC	; Automap, weapon OAM
	bra _RIBS600
_RIBS400:
	lda.w RQBytes	; A/B: some of it in WRAM?
	beq _RIBS800	; No
	jsr.w _RLLinesLeft	; Room for some?
	cmp.w #(TUMargin+3)
	bcc _RIBS800	; No
	ldx.w TUpThird
	jsr.w (_RIBExtras,x)	; A: Face, Keys, Arms; B: Status OAMs
	lda.w #(1*2)	; A frame on its way
	sta.b IRQBPhase
_RIBS600:
	jsr.w _RIBChunk	; Send a part
	bcs _RIBS800	; No room left, or nothing more drawn
	lda.w TUpOff	; The whole third sent?
	cmp.w #TQThirdBytes
	bne _RIBS200	; No
	stz.w TUpOff
	ldx.w TUpThird
	lda.l _TPendBits,x	; For the top IRQ
	tsb.b IRQTPhase
	cpx.w #(2*2)	; C?
	beq _RIBS700	; Yes: the flip
	inx
	inx
	stx.w TUpThird
	bra _RIBS200
;
;	>>>   C SENT: FLIP VIEW BUFFERS   <<<
;
_RIBS700:
	stz.w TUpThird	; Next: the next frame's A
	stz.b IRQBPhase	; (the frame is shown)
	lda.w View	; Flip Views
	xba
	sta.w View
	and.w #$0004
	sep #$20		; mode 'a!'
	beq _RIBS720
	lda.b #(hi16(vmMAP1B)&$FC)	; View 1: the second map (32 x 32, as rlinit.asm)
	bra _RIBS740
_RIBS720:
	lda.b #(hi16(vmMAP1)&$FC)	; View 0
_RIBS740:
	sta.w BG1SC
	rep #$20		; mode 'A!'
	bra _RIBS200
;
;	>>>   A WEAPON WAITING?   <<<
;
_RIBS800:
	if !DEBUGSCR != 0
	lda.w #rlfDebug	; DEBUGGING SCREEN UPDATE?
	tsb.b RLFlags
	bne ._d
	jsr.w _RLDebugScreen	; YES!  Update Debugging Screen!
._d:
	endif
	lda.w #rlfWeaponDEF	; Weapon built, not sent?
	bit.b RLFlags
	bne _RIBS900	; No
	jsr.w _RIBWeaponTry	; Room left for it?
	bcs _RIBS900	; Yes: sent
	lda.w #1	; No: first thing in the next blank
	sta.w WeaponWait
_RIBS900:
	jmp.w _RLIRQGSU

_RIBExtras:
	dw lo16(_RIBExtrasA)
	dw lo16(_RIBExtrasB)
_TPendBits:
	dw TPA,TPB,TPC

;
;	* * * * * * *       SEND A PART OF THE THIRD (ONE DMA)       * * * * * * *
;
;	As much as is in WRAM, up to the end of the ring, at most TUChunkMax
;	bytes and (A, B) as many as fit before the top IRQ; C: the room was
;	checked before.  A GSU that halted meanwhile is started again (it would
;	otherwise wait for the whole upload).  C = 1: nothing sent.
;	mode 'AX', dbr $00, dpr 0; A, X, Y.
;
	; mode 'AX'
_RIBChunk:
	lda.w #TQThirdBytes	; The rest of this third
	sec
	sbc.w TUpOff
	cmp.w RQBytes	; In WRAM so far?
	bcc ._0
	lda.w RQBytes
._0:
	sta.w TUN
	lda.w #TQRingBytes	; Up to the end of the ring
	sec
	sbc.w RQHead
	cmp.w TUN
	bcs ._1
	sta.w TUN
._1:
	lda.w TUN
	cmp.w #TUChunkMax
	bcc ._2
	lda.w #TUChunkMax
	sta.w TUN
._2:
	lda.w TUN	; Nothing of it in WRAM yet (a slower FX)?
	beq ._n	; Yes: nothing sent (a DMA of 0 bytes sends 64 KB)
	lda.w TUpThird	; C: all of it (its room was checked)
	cmp.w #(2*2)
	beq ._4
	jsr.w _RLLinesLeft	; Bytes that fit: (lines - margin) * TUBytesLine
	sec
	sbc.w #TUMargin
	bcc ._n
	bne ._3
._n:
	sec	; (no room)
	rts
._3:
	asl a	; (* 160 = * 32 + * 128)
	asl a
	asl a
	asl a
	asl a
	pha
	asl a
	asl a
	clc
	adc 1,s
	sta 1,s
	pla
	assert TUBytesLine == 160, "_RIBChunk multiplies by 160"
	cmp.w TUN	; All of it fits?
	bcs ._4	; Yes
	cmp.w #TUChunkMin	; Enough for a DMA?
	bcc ._n	; No
	sta.w TUN	; (a multiple of 32: even)
;
;	>>>   THE DMA (CHANNEL 0: WRAM -> VRAM)   <<<
;
._4:
	ldx.w TUpThird	; VRAM: its CHR set + the part sent so far
	cpx.w #(2*2)
	bne ._5
	lda.w #vmCHRC
	bra ._7
._5:
	lda.w ViewB
	and.w #$0004
	tay
	cpx.w #(1*2)
	beq ._6
	tyx
	lda.l _RLChrDefsA,x
	bra ._7
._6:
	tyx
	lda.l _RLChrDefsB,x
._7:
	pha
	lda.w TUpOff
	lsr a
	clc
	adc 1,s
	sta.w VMADDL
	pla
	lda.w RQHead	; WRAM: the head of the ring
	clc
	adc.w #lo16(TQRing)
	sta.w DMA0A1L
	lda.w TUN	; #Bytes
	sta.w DMA0NUML
	sep #$20		; mode 'a!'
	lda.b #bank(TQRing)
	sta.w DMA0A1B
	lda.b #$01
	sta.w MDMAEN
	lda.b #$70	; (channel 0: GSU RAM, as _RLReInitDMA left it)
	sta.w DMA0A1B
	rep #$20		; mode 'A!'
	lda.w RQHead	; Taken off the ring
	clc
	adc.w TUN
	cmp.w #TQRingBytes
	bcc ._8
	lda.w #0
._8:
	sta.w RQHead
	lda.w RQBytes
	sec
	sbc.w TUN
	sta.w RQBytes
	lda.w TUpOff
	clc
	adc.w TUN
	sta.w TUpOff
	lda.w sfxR15	; GSU halted? (FX3: STOP sets R15 to 0)
	bne ._9	; No
	inc.w TQNoCopy	; Yes: start its next phase (no copy now: the blank is the upload's)
	jsr.w _RLGSUStart
	stz.w TQNoCopy
._9:
	clc
	rts

;
;	>>>   SEND THE WEAPON WHEN IT FITS (C = 1: SENT)   <<<
;
	; mode 'AX'
_RIBWeaponTry:
	lda.w WeaponDEFGDMABytes	; Lines it takes: 1.5 + 0.14 per GDMA stack byte
	lsr a	; (measured), here 5 + 9/64 per byte (a margin
		; of 3 lines: it must end before the top IRQ)
	lsr a
	lsr a
	pha
	lsr a
	lsr a
	lsr a
	clc
	adc 1,s
	adc.w #5
	sta 1,s
	jsr.w _RLLinesLeft	; Room left in this blank?
	cmp 1,s
	pla
	bcc ._0	; No (C = 0)
	jsr.w _RIBWeaponUp
	sec
._0:
	rts

;
;	>>>   TRANSFER RGB   <<<
;
	; mode 'AX'
_RIBRGB:
	lda.w RLRGBPtr	; Any RGB to XFer?
	bmi ._0	; No
	sta.w DMA5A1L
	ora.w #$8000
	sta.w RLRGBPtr
	lda.w #(256*2)	; Transfer 256 RGB Colours
	sta.w DMA5NUML
	stz.w CGADD-1
	lda.w #(1<<5)
	sta.w MDMAEN
._0:
	rts


;
;	* * * * * * *       TABLE OF STATUS BAR FACES CHRDATA       * * * * * * *
;
RLStatFacesDefAddr:
	!fn #= 0
	for __rep = 0..(8*4)
	dw lo16(RLStatFacesDefRAM+((!fn&7)*3*32)+((!fn/8)*(8*3*4*32)))
	!fn #= !fn+1
	endfor
;
;	* * * * * * *       TABLE OF STATUS BAR ARMS CHRDATA       * * * * * * *
;
RLStatArmsDefAddr:
	!fn #= 0
	for __rep = 0..8	; (asar: 0..7)
	dw lo16(RLStatArmsDefRAM+((!fn&7)*4*32))
	!fn #= !fn+1
	endfor
	if !RLDOOM2MONSTERS != 0
	dw lo16(RLStatArmsDefRAM+(8*4*32))	; Super Shotgun (DOOM II): the ninth picture (tools/hudarms.py)
	endif


;
;	* * * * * * *       BEFORE THIRD A: STATUS BAR FACE, KEYS, ARMS       * * * * * * *
;
	; mode 'AX'
_RIBExtrasA:
	if !HUDBARS	; (split screen)
;
;	>>>   PLAYER 2'S KEYS: THE FACE'S CHARACTERS   <<<
;
	lda.w P2XKeys
	and.w #$00FF
	cmp.w P2KeysOld
	beq _RIBDrawA200
	sta.w P2KeysOld
	ldy.w #vmFACEDEF
	jsr.w _RIBKeys
	else	; (one player)
;
;	>>>   TRANSFER STATUS BAR PLAYER FACE   <<<
;
	ldx.w PlayerFace+!RLSNESGSUXVarsO	; Same Face as Last?
	cpx.w PlayerFaceOld
	beq _RIBDrawA200	; Yes
	stx.w PlayerFaceOld	; No!  Different!
;
	lda.w #vmFACEDEF	; VRAM Destination
	sta.w VMADDL
	lda.l RLStatFacesDefAddr,x	; Transfer FIRST Strip
	ldx.w #(1<<7)	; MDMAEN / HDMAEN
	ldy.w #(3*32)	; 3 Characters Wide
;
	sta.w DMA7A1L
	sty.w DMA7NUML
	stx.w MDMAEN
	clc	; Transfer SECOND Strip
	adc.w #(8*3*32)
	sta.w DMA7A1L
	sty.w DMA7NUML
	stx.w MDMAEN
;	clc					; Transfer THIRD Strip
	adc.w #(8*3*32)
	sta.w DMA7A1L
	sty.w DMA7NUML
	stx.w MDMAEN
;	clc					; Transfer FOURTH Strip
	adc.w #(8*3*32)
	sta.w DMA7A1L
	sty.w DMA7NUML
	stx.w MDMAEN
	endif
;
;	>>>   TRANSFER STATUS BAR PLAYER KEYS   <<<
;
_RIBDrawA200:
	ldx.w PlayerKeys+!RLSNESGSUXVarsO	; Same Keys as Last?
	cpx.w PlayerKeysOld
	beq _RIBDrawA600	; Yes
	stx.w PlayerKeysOld	; No!  Different!
	txa
	ldy.w #vmKEYSDEF
	jsr.w _RIBKeys
;
;	>>>   THE WEAPONS (SPLIT SCREEN: PLAYER 2'S IN THE FACE'S BOX)   <<<
;
_RIBDrawA600:
	ldx.w WeaponNext+!RLSNESGSUXVarsO	; Same Next Weapon as Last?
	cpx.b WeaponNextOld
	beq _RIBDrawA700	; Yes
	stx.b WeaponNextOld	; No!  Different!
	ldy.w #vmARMSDEF
	jsr.w _RIBArms
_RIBDrawA700:
	if !HUDBARS	; (split screen)
	ldx.w P2XWeapon	; Player 2's (the face's characters 4-11)
	cpx.w P2WeaponOld
	beq _RIBDrawA800
	stx.w P2WeaponOld
	ldy.w #vmFACEDEF+(4*32/2)
	jsr.w _RIBArms
	endif
_RIBDrawA800:
	rts

;
;	Weapon .X's 32x16 picture into the 8 characters at VRAM .Y
;	(4 top, 4 bottom).  mode 'AX'.
;
_RIBArms:
	sty.w VMADDL	; VRAM Destination
	lda.l RLStatArmsDefAddr,x	; Transfer FIRST Strip
	ldx.w #(1<<7)	; MDMAEN / HDMAEN
	ldy.w #(4*32)	; 4 Characters Wide
	sta.w DMA7A1L
	sty.w DMA7NUML
	stx.w MDMAEN
	clc	; Transfer SECOND Strip
	adc.w #(RLStatArmsN*4*32)
	sta.w DMA7A1L
	sty.w DMA7NUML
	stx.w MDMAEN
	rts

;
;	A player's keys .A (bits: blue 0-1, yellow 2-3, red 4-5)
;	into its 3 key characters at VRAM .Y.  mode 'AX'.
;
_RIBKeys:
	sty.b ITemp+2
	tax
	!k #= 0
	while !k < 3
	txa
	!sh #= 0
	while !sh < 2*!k
	lsr a
	!sh #= !sh+1
	endwhile
	and.w #%00000011
	beq ._nk!k
	dec a
	beq ._k1!k
	lda.w #32
._k1!k:
	clc
	adc.w #lo16(RLStatKeysDefRAM+(2*!k*32))
	sta.w DMA7A1L
	lda.w #(1*32)	; 1 Character Wide
	sta.w DMA7NUML
	lda.b ITemp+2	; VRAM Destination
	clc
	adc.w #((32*!k)/2)
	sta.w VMADDL
	lda.w #(1<<7)	; MDMAEN / HDMAEN
	sta.w MDMAEN
._nk!k:
	!k #= !k+1
	endwhile
	rts

;
;	* * * * * * *       BEFORE THIRD B: STATUS BAR OAMS       * * * * * * *
;
	; mode 'AX'
_RIBExtrasB:
;
;	>>>   TRANSFER STATUS BAR OAMS   <<<
;
_RIBDrawB200:
	lda.w #rlfStatus	; STATUS Ready?
	tsb.b RLFlags
	bne _RIBDrawB400	; No
	if !TWOPLAYERS	; (split screen)
	lda.w _GameMode	; Deathmatch: the frags' too (0-1, 11-12)
	bne _RIBDrawB300
	endif
	lda.w #(23*2)	; Transfer OAM structure
	sta.w OAMADDL
	lda.w #lo16(OAMA+(23*4))
	sta.w DMA6A1L
	if !HUDBARS	; (split screen)
	lda.w #(18*4)	; #Bytes to transfer (both players' digits)
	sta.w DMA6NUML
	lda.w #(1<<6)
	sta.w MDMAEN
	rts
_RIBDrawB300:
	stz.w OAMADDL
	lda.w #lo16(OAMA)
	sta.w DMA6A1L
	lda.w #(41*4)
	else	; (one player)
	lda.w #(9*4)	; #Bytes to transfer
	endif
	sta.w DMA6NUML
	lda.w #(1<<6)
	sta.w MDMAEN
_RIBDrawB400:
	rts


;
;	* * * * * * *       BEFORE THIRD C: AUTOMAP, WEAPON OAMS       * * * * * * *
;
	; mode 'AX'
_RIBExtrasC:
	if !FXWEAPON	; (split screen)
	rts	; no weapon sprites
	endif
;
;	>>>   TURN OFF WEAPON SPRITES WHEN IN AUTOMAP MODE!   <<<
;
	sep #$20		; mode 'a!'
	lda.w AutoMapMode+!RLSNESGSUXVarsO	; AutoMap On?
	cmp.b AutoMapModeOld	; Changed?
	beq _RIBDrawC400	; No
	sta.b AutoMapModeOld
	ldx.w #lo16(OAMA+(32*4))	; WEAPON Sprites
	ldy.b WeaponOAMBytesOld	; #Bytes to transfer
	dec a
	bmi _RIBDrawC200
	ldx.w #lo16(OAMB)	; BLANK Sprites
	ldy.w #(RLMaxCutSprOAMs*4)-2	; #Bytes to transfer
_RIBDrawC200:
	jmp.w _RIBDrawC480
;
;	>>>   TRANSFER WEAPON OAM TABLE   <<<
;
_RIBDrawC400:
	lda.b #rlfWeaponOAM	; WEAPON OAM BUILT?
	tsb.b RLFlags
	bne _RIBDrawC600
	lda.b AutoMapModeOld	; AutoMap On?
	bne _RIBDrawC600	; Yes, don't transfer OAMs!
	ldy.b WeaponOAMBytes	; #Bytes to transfer
	tyx
	cpy.b WeaponOAMBytesOld	; More than last time?
	bcs _RIBDrawC420	; Yes
	ldy.b WeaponOAMBytesOld	; No, must send BLANKS
_RIBDrawC420:
	stx.b WeaponOAMBytesOld	; #Bytes Transferred
	ldx.w #lo16(OAMA+(32*4))
_RIBDrawC480:
	stx.w DMA6A1L
	sty.w DMA6NUML
	ldx.w #(32*2)
	stx.w OAMADDL
	lda.b #(1<<6)
	sta.w MDMAEN
_RIBDrawC600:
	rep #$20		; mode 'A!'
	rts


;
;
;	>>>   SEND THE WEAPON: ITS DEFS, THEN ITS OAM TABLE   <<<
;
;	(this port: a subroutine; the GDMA chain returns through the stack,
;	and the saved stack pointer includes this call's return address)
;
	; mode 'AX'
_RIBWeaponUp:
	stz.w WeaponWait
	lda.w #rlfWeaponDEF	; Weapon sent
	tsb.b RLFlags
	tsc	; Save NMI StackPointer
	sta.w _MCHRGDMASP
	lda.w #lo16(DMA0INC)	; Set DPR $4300
	tcd
	; dpr DMA0INC
;
;	>>>   TRANSFER WEAPON DEF STACK TO VRAM   <<<
;
	lda.w WeaponDEFGDMA	; DEF GDMA Stack
	sta.b DMA7A1L-DMA0INC
	lda.w #vmWEAPONDEF	; VRAM Address
	sta.w VMADDL
	lda.w WeaponDEFGDMABytes	; #Bytes to DMA
	sta.b DMA7NUML-DMA0INC
	sep #$10		; mode 'x!'
	ldy.b #(1<<7)
	sty.w MDMAEN
;
;	>>>   TRANSFER VRAM COPY OF WEAPON DEF STACK TO EXECUTABLE WRAM LOCATION   <<<
;
	lda.w #vmWEAPONDEF	; VRAM Address
	sta.w VMADDL
	lda.w _VMDATAL	; Take care of false read
	lda.w WeaponDEFGDMABytes	; #Bytes to DMA
	sta.b DMA7NUML-DMA0INC
	lda.w #_WeaponDEFGDMAStack	; MCHR_GDMA StackPointer
	sta.b DMA7A1L-DMA0INC
	ldx.b #bank(_WeaponDEFGDMAStack)
	stx.b DMA7A1B-DMA0INC
	ldx.b #%10000001	; B->A, Abs., Auto Inc,2-Add-WriteLH
	stx.b DMA7INC-DMA0INC
	ldx.b #lo16(_VMDATAL)	; _VMDATA
	stx.b DMA7DEST-DMA0INC
	sty.w MDMAEN
;
;	>>>   INITIALIZE ALL GDMA CHANNELS   <<<
;
	ldx.b #bank(_CharDef)	; Bank of CharacterDEF Data
	stx.b DMA0A1B-DMA0INC
	stx.b DMA1A1B-DMA0INC
	stx.b DMA2A1B-DMA0INC
	stx.b DMA3A1B-DMA0INC
	stx.b DMA4A1B-DMA0INC
	stx.b DMA5A1B-DMA0INC
	stx.b DMA6A1B-DMA0INC
	stx.b DMA7A1B-DMA0INC
	ldx.b #%00000001	; A->B, Abs., Auto Inc,2-Add-WriteLH
	stx.b DMA4INC-DMA0INC
	stx.b DMA5INC-DMA0INC
	stx.b DMA6INC-DMA0INC
	stx.b DMA7INC-DMA0INC
	ldx.b #lo16(VMDATAL)	; B Address
	stx.b DMA4DEST-DMA0INC
	stx.b DMA5DEST-DMA0INC
	stx.b DMA6DEST-DMA0INC
	stx.b DMA7DEST-DMA0INC
;
;	* * * * * * *       START THE GDMA       * * * * * * *
;
	lda.w #vmWEAPONDEF	; Starting Character#
	sta.w VMADDL
	lda.w #(_WeaponDEFGDMAStack-1)	; MCHR_GDMA StackPointer
	tcs
	ldy.b #(1*32)	; #Bytes to Transfer per Channel
	ldx.b #%11111111	; Start 8-Channel GDMA
	rts	; Call First GDMA Transfer!
;
;	* * * * * * *       RETURNS HERE AFTER GDMA COMPLETED       * * * * * * *
;
_WDMGEndCode:
	lda.w #0	; Set DPR $0000
	tcd
	; dpr 0
	lda.w _MCHRGDMASP	; Restore StackPointer
	tcs
;
;	>>>   TRANSFER WEAPON OAM TABLE   <<<
;
	ldx.b AutoMapModeOld	; AutoMap On?
	bne _RIBDrawD300	; Yes, don't transfer OAMs!
	lda.b WeaponOAMBytes	; #Bytes to transfer
	cmp.b WeaponOAMBytesOld	; More than last time?
	bcs _RIBDrawD220	; Yes
	lda.b WeaponOAMBytesOld	; No, must send BLANKS
_RIBDrawD220:
	sta.w DMA6NUML
	lda.w #lo16(OAMA+(32*4))
	sta.w DMA6A1L
	lda.w #(32*2)
	sta.w OAMADDL
	ldx.b #(1<<6)
	stx.w MDMAEN
_RIBDrawD300:
	lda.b WeaponOAMBytes	; #Bytes Transferred
	sta.b WeaponOAMBytesOld
;
_RIBDrawD400:
	rep #$10		; mode 'X!'
	rts
;
;	(this port) Lines left in the blank before the top IRQ (0 in the view).  mode 'AX'; A.
;
_RLLinesLeft:
	sep #$20		; mode 'a!'
	lda.l _SLHV	; Latch Raster Position
	lda.l _STAT78	; (reset the OPVCT flip-flop)
	lda.l _OPVCT
	xba
	lda.l _OPVCT
	and.b #1
	xba
	rep #$20		; mode 'A!'
	cmp.w #RLVIntTopQ	; Before the top IRQ line?
	bcs ._1
	eor.w #$FFFF	; RLVIntTopQ - line
	sec
	adc.w #RLVIntTopQ
	rts
._1:
	cmp.w #RLVIntBottom	; In the view?
	bcs ._2
	lda.w #0
	rts
._2:
	eor.w #$FFFF	; lines per frame - line + RLVIntTopQ
	sec
	if usePAL != 0
	adc.w #(312+RLVIntTopQ)
	else
	adc.w #(262+RLVIntTopQ)
	endif
	rts



;
;	* * * * * * *       REALITY_ENGINE IRQ AT TOP OF SCREEN       * * * * * * *
;
	; dbr ?
	; dpr 0
_RLIRQTop:
	sep #$20		; mode 'a!'
	pha
	lda.l _SLHV	; Latch Raster Position
	lda.l _STAT78	; Update H/V Counters
	lda.l _OPVCT	; Get Low 8Bits VPos
	cmp.b #(RLVIntTopQ-1)	; (this port) From 1 scanline above to the
	bcc _RIT0900	; bottom IRQ's line: the top IRQ, maybe late (an IRQ
	cmp.b #(RLVIntBottomQ-1)	; handler ran into its line; the original took it for a GSU
	bcc _RIT1000	; IRQ: the display stayed off, a black frame)
_RIT0900:
	xba	; (GSU)
	pha
	phb	; Save .DBR
	lda.b #$00
	pha
	plb
	; dbr $00
	rep #$30		; mode 'AX!'
	phx
	phy
	jmp.w _RLIRQGSU

;
;	>>>   SCANLINE AT TOP OF DISPLAY   <<<
;
	; mode 'a'
_RIT1000:
	lda.b #RLVIntOn	; (this port) The IRQ comes a line ahead (RLVIntTopQ):
	sta.l VTIMEL	;  WAI for RLVIntOn's end
	lda.b #(RLHIntR+0)	; Right Horizontal Interrupt
	sta.l HTIMEL
	lda.l sfxSFR+1	; Clear GSU Flag
	lda.l _TIMEUP	; Clear IRQ Flag
;	(this port) WAI waits for the IRQ at RLHIntR on this line.  When that
;	point has passed (the IRQ came late after a GSU IRQ handler), WAI would
;	wait up to a frame for the next GSU IRQ (display left blanked, or the
;	VRAM transfer lost): then no WAI.
	lda.l _SLHV	; Latch Raster Position
	lda.l _STAT78	; (reset the OPHCT/OPVCT flip-flops)
	lda.l _OPVCT
	cmp.b #RLVIntOn
	bcc _RIT1000W	; (a line early: the IRQ is still to come)
	bne _RIT1000L	; Past the line
	lda.l _OPHCT	; H (9 bits)
	pha
	lda.l _OPHCT
	lsr a
	pla
	bcs _RIT1000L
	cmp.b #(RLHIntR-16)	; (the IRQ comes when H reaches RLHIntR)
	bcs _RIT1000L
_RIT1000W:
	lda.l INIDISP_S	; Enable Display
	wai
	bra _RIT1000S
_RIT1000L:
	lda.l INIDISP_S	; Enable Display
_RIT1000S:
	sta.l INIDISP
;
	xba
	pha
	phb
	lda.b #$00
	pha
	plb
	; dbr $00
;
	lda.b #hi16(((256-1-((256-RLPixX)/2))<<8)+((256-RLPixX)/2))	; Set Window Masks
	sta.w WH1
	lda.b #lo16(((256-1-((256-RLPixX)/2))<<8)+((256-RLPixX)/2))	; Set Window Masks
	sta.w WH0
	lda.b #$10	; (this port) OBJ on the sub screen again (the
	sta.w TS	;  translucent weapon; the middle IRQ: none)
	lda.b IRQTPhase	; The tint: added to the view and the status bar
	cmp.b #(4*2)	;  (BG2) (not in the menus: their COLDATA,
	beq ._tm	;  CGADSUB); COLDATA: the bottom IRQ.  Here, after
	lda.b #select(!TWOVIEWS,%01000011,%01100011)	;  the display is on: the value only changes
	bra ._tt	;  when a menu opens or closes (one player: the backdrop too, the status bar's labels)
._tm:
	lda.b #%01000001	; (BG1, as rlinit.asm)
._tt:
	sta.w CGADSUB
;
;	>>>   TIMERS/COUNTERS   <<<
;
	if (!DEBUG*WIRE) == 0
	inc.w VBlankCount	; VBlankCounter++ (this port: up to 255, not
	bne ._vc	;  round to 0 after a stall: _RITDrawC)
	dec.w VBlankCount
._vc:
	if usePAL != 0
	lda.l VBlankCountF
	clc
	adc.b #hi16((60-50)*65536/50)
	sta.l VBlankCountF
	bcc _RIT1100
	inc.w VBlankCount
	bne _RIT1100
	dec.w VBlankCount
_RIT1100:
	endif
	endif
;
	lda.b #(rlfHalt>>8)	; RLEngine Halting?
	bit.b RLFlags+1
	beq _RIT2000	; Yes, Don't Count Time when Halted!
;
	inc.w VBlankTotal	; VBlankCountTotal++
;
	dec.w PlayerLevelCount	; #Ticks until 1 Second
	bne _RIT2000
	lda.b #60	; Count one more Second!
	sta.w PlayerLevelCount
	rep #$20		; mode 'A!'
	lda.w PlayerLevelTime	; At 59:59?
	cmp.w #(60*60)-1
	beq _RIT2000	; Yes, No Higher!
	inc.w PlayerLevelTime	; Player's LevelTimer++
;
_RIT2000:
	rep #$30		; mode 'AX!'
	phx
	phy
	lda.w #RLVIntMidQ	; The middle IRQ next (in the menus too: the status bar's layers, the split screen's scroll)
	sta.w VTIMEL
	lda.w #RLHIntL	; (then WAI for RLHIntM on RLVIntMid: its writes in the blank)
	sta.w HTIMEL
	lda.w #lo16(_RLIRQMid)
	sta.w GSUIRQRAM+1
	bit.w _TIMEUP	; Clear IRQ Flag
;	cli					; Release Interrupts for GSU
;
;	>>>   IRQ PHASE DISPATCH   <<<
;
;	(FX3 line) IRQTPhase: the thirds the bottom IRQ just finished sending
;	(TPA/TPB/TPC, one or two of them), or 4*2 in the menus.
;
_RIT3000:
	lda.b IRQTPhase
	cmp.w #(4*2)	; Menus?
	bne _RIT3100
	jmp.w _RITMenus
_RIT3100:
	bit.w #TPA	; A sent?
	beq _RIT3200
	jsr.w _RLSwapRLXVars	; Swap Engine Transfer Variables
	rep #$30		; mode 'AX!'
	inc.w TQMiscTokens	; (FX3 line) the GSU may start the next frame
	lda.b IRQTPhase
_RIT3200:
	bit.w #TPB	; B sent?
	beq _RIT3300
	jsr.w ConvertJOY	; Convert JOYSTICK->MOUSE
	if !TWOPLAYERS	; (split screen)
	rep #$30		; mode 'AX!'
	jsr.w ConvertJOY2	; and player 2's controller
	endif
	rep #$30		; mode 'AX!'
	lda.b IRQTPhase
_RIT3300:
	bit.w #TPC	; C sent (the flip)?
	beq _RIT3400
	jsr.w _RITDrawC
_RIT3400:
	jmp.w _RIT6000


;
;	* * * * * * *       MENUS       * * * * * * *
;
	; mode 'AX'
_RITMenus:
	jsr.w ReadJOY	; Read JOYSTICK/MOUSE
	jsr.w ConvertJOY	; Convert JOYSTICK->MOUSE
	stz.w PlayerMouseTurn	; (no turning while in the menus)
	jmp.w _RIT10000


;
;	* * * * * * *       AFTER C       * * * * * * *
;
	; mode 'AX'
_RITDrawC:
;
;	>>>   FRAME PROCESSING COMPLETED   <<<
;
	sep #$20		; mode 'a!'
	if !DEBUG != 0
	bit.b FrameDone	; Did GSU Catch up with SNES?
	bpl ._0	; No
	%HALT($22)	; YES!!!  ERROR!!!
._0:
	endif
	dec.b FrameDone	; Frame Completed!
;
;	>>>   CALCULATE FRAMES_PER_SECOND COUNT   <<<
;
	lda.w VBlankCount	; Get #VBlanks from Last Frame
	stz.w VBlankCount
	rep #$20		; mode 'A!'
	and.w #$00FF
	cmp.w #FPSCountMax+1	; (this port) At most FPSCountMax: the FX's speed
	bcc ._f	;  table (rlmisc.asm _RLSpeedFPSRatios) ends there (after a
	lda.w #FPSCountMax	;  stall of 40 VBlanks or more the frame's step came
._f:	;  from the bytes behind it)
	sta.w FPSCount	; #FramesPerSecond
;
;	>>>   SWAP ENGINE TRANSFER VARIABLES   <<<
;
	jsr.w _RLSwapRLXVars2
	rep #$30		; mode 'AX!'
	rts

;
;	* * * * * * *       HANDLE WEAPON BUILDS       * * * * * * *
;
_RIT6000:
	ldx.b WeaponIRQBuildPhase	; Build Weapon Data!
	jsr.w (WeaponIRQBuildPhaseCode,x)
;
;	* * * * * * *       READ JOYSTICK/MOUSE       * * * * * * *
;
	jsr.w ReadJOY	; Read JOYSTICK/MOUSE
;
;	* * * * * * *       RESET TOP IRQ PHASE TO IDLE       * * * * * * *
;
_RIT9000:
	stz.b IRQTPhase	; IRQ Phase 0

;
;	* * * * * * *       HANDLE TURBO SOUND EFFECTS       * * * * * * *
;
_RIT10000:
	jsr.w RumbleFrame	; (this port) Rumble: mix and send (every frame)
	jsr.w _RLIRQUpdateTSounds	; Update Turbo Sound Effects (this port: as
				;  many blocks as end before the middle IRQ)

;
;	* * * * * * *       REALITY_ENGINE IRQ GSU START CODE       * * * * * * *
;
;	!!!   DANGER!!!   FALLS THROUGH FROM ABOVE   !!!
;
	; mode 'AX'
_RLIRQGSU:
;	sei					; Lock out GSU Interrupts!
	jsr.w _RLCopyThird	; (this port) a drawn third to WRAM?
	jsr.w _RLGSUStart	; Start the GSU's next phase if it is halted and ready
	jmp.w _RLIRQDone
;
;	(this port) The GSU start as a subroutine: also called by the bottom IRQ
;	before a VRAM upload, so the GSU runs on during it (the upload reads WRAM)
;	instead of waiting until the IRQ ends.  mode 'AX', dbr $00, dpr 0; A, X.
;
	; mode 'AX'
_RLGSUStart:
	lda.w sfxR15	; GSU Halted? (FX3: STOP sets R15 to 0)
	beq _RIG100	; Yes, Start It Up!
	rts
_RIG100:
	lda.w GSUIRQRAM+1	; (this port) Not in the last lines before the top
	cmp.w #lo16(_RLIRQTop)	;  IRQ (a phase's PostCode and start take over a line:
	bne ._n	;  the bottom IRQ's tail held the top IRQ up, the
	jsr.w _RLLinesLeft	;  screen's first lines black); the top IRQ starts it
	cmp.w #GSUStartLines
	bcs _RIG200
	rts
;
;	... nor before another IRQ: the middle one and the split screen's bar
;	one change the layers shown; held up, they would leave lines of the
;	wrong layer.  That IRQ starts the GSU.
;
._n:
	ldx.w #RLVIntMidQ
	cmp.w #lo16(_RLIRQMid)
	beq ._q
	ldx.w #RLVIntBottomQ
	if !TWOVIEWS	; (split screen)
	cmp.w #lo16(_RLIRQBottom)
	beq ._q
	ldx.w #RLVIntBar2Q
	endif
._q:
	phx
	sep #$20		; mode 'a!'
	lda.l _SLHV	; Latch Raster Position
	lda.l _STAT78	; (reset the OPVCT flip-flop)
	lda.l _OPVCT
	xba
	lda.l _OPVCT
	and.b #1
	xba
	rep #$20		; mode 'A!'
	eor.w #$FFFF	; The IRQ's line - this line
	sec
	adc.b 1,s
	plx
	cmp.w #$8000	; (past its line: that IRQ is waiting)
	bcs ._d
	cmp.w #GSUStartLines
	bcs _RIG200
._d:
	rts
	; mode 'AX'
_RIG200:
	lda.w TSStageWant	; (this port) a turbo sound block to copy while the FX is stopped?
	beq ._ts
	jsr.w _RLStageTSounds
._ts:
;_RLIRQGSU2
	ldx.b GSUPhase	; Get Current GSU Phase
	lda.w #rlfPhasePending	; Phase Pending
	tsb.b RLFlags	; Already Adjusted Phase?
	bne _RLIRQGSU3	; Yes
;
	if !DEBUG != 0
	lda.l GSUERROR	; Any GSU Error?
	beq ._1	; No
	cmp.w #$524C	; Debugging Halt?
	beq ._0	; YES!
	%HALT($23)	; No, GSU Error!!!
._0:
	cop #'R'	; ***SNES HALTS HERE***
	lda.w #0	; ***RESUME EXECUTION***
	sta.l GSUERROR
._1:
	endif
;
	jsr.w (GSUPhasePostCode,x)	; GSU PostCode
	inx	; Get Next GSU Phase
	inx
	cpx.w #MaxGSUPhase
	bne _RIG400
	ldx.w #0	; Completed All Phases!
_RIG400:
	stx.b GSUPhase
_RLIRQGSU3:
	jsr.w _RLCopyThird	; (this port) the third just drawn to WRAM?
	ldx.b GSUPhase
;
;	>>>   START GSU RUNNING NEXT PHASE   <<<
;
	jsr.w (GSUPhaseReqCode,x)	; All Requirements Met?
	beq _RIG900	; No, can't start GSU
	if !DEBUG != 0
	lda.w #$524C	; GSU DEBUGGING HALT CODE
	sta.l GSUERROR
	endif
	txa	; (this port) starting a frame's tasks phase?
	bne ._2
	dec.w TQMiscTokens	; Yes, use up one token (_RLGSUReqMisc)
._2:
	lda.l GSUPhaseR15,x	; Get Starting PC
	sta.w sfxR15
	lda.w #rlfPhasePending	; Phase NOT Pending
	trb.b RLFlags
_RIG900:
	rts
;
;	* * * * * * *       REALITY_ENGINE IRQ COMPLETION CODE       * * * * * * *
;
_RLIRQDone:
	ply
	plx
	plb
	sep #$20		; mode 'a!'
	pla
	xba
	pla
	rti


;
;	* * * * * * *       COPY A DRAWN SCREEN THIRD TO WRAM       * * * * * * *
;
;	(this port) The GSU draws each third of the view into one buffer
;	(_RLGSUChrDef, 11 KB).  A drawn third is copied, strip by strip (DMA GSU
;	RAM -> WMDATA, about 7 scanlines each; the GSU's RAM is taken meanwhile),
;	to a ring of TQRingStrips strips in WRAM ($7E:8000-$7E:EBFF, SaveRaw,
;	unused while a level runs), so the GSU draws on while the bottom IRQ
;	sends them to VRAM (_RIBStream).  In the ring the strips are packed:
;	a third is TQThirdBytes in a row (but for the ring's end).
;
;	Called from _RLIRQGSU at every IRQ and from the main loop while the
;	GSU is halted: copies strips while the GSU buffer holds a drawn third
;	(rlfDraw clear), the ring has room for a strip and the strip ends before
;	the next top/bottom IRQ's scanline (else a later call copies the rest).
;	Not in the menus (the save code uses that WRAM).
;
	; dbr 0
	; dpr 0
	; mode 'AX'
_RLCopyThird:
	lda.w TQNoCopy	; (the GSU start before a VRAM upload: the blank is the upload's)
	bne .no0
	lda.b RLFlags	; GSU buffer holds a drawn third?
	and.w #rlfDraw
	bne .no0	; No
	if !TQIDLE != 0
	lda.w sfxSFR	; (test build) only while the GSU is halted
	and.w #%0000000000100000
	bne .no0
	endif
	lda.b IRQBPhase	; Menus?
	cmp.w #(4*2)
	bne .strip	; No
.no0:
	rts
.strip:
	lda.w RQBytes	; Room in the ring for a strip?
	cmp.w #(TQRingBytes-TQStripBytes+1)
	bcs .no0	; No
	sep #$20		; mode 'a!'
	lda.l _SLHV	; Latch Raster Position
	lda.l _STAT78	; (reset the OPVCT flip-flop)
	lda.l _OPVCT
	xba
	lda.l _OPVCT
	and.b #1
	xba
	rep #$20		; mode 'A!'
	cmp.w #(RLVIntTopQ-TQStripLines-TQCopyMargin)	; In the blank, ending before the top IRQ?
	bcc .blank
	cmp.w #RLVIntTopQ
	bcc .no0
	cmp.w #(RLVIntBottomQ-TQStripLines-TQCopyMargin)	; In the display, ending before the bottom IRQ?
	bcc .display
	cmp.w #(RLVIntBottom+1)
	bcc .no0	; (after the bottom IRQ: the blank)
;
;	(this port) ... and only when that IRQ has come: an IRQ still waiting
;	(this IRQ came just before its line) would wait for the whole copy, and a
;	top IRQ that comes late is taken for a GSU IRQ (a black frame).
;
.blank:
	lda.w GSUIRQRAM+1	; The bottom IRQ done (the top one next)?
	cmp.w #lo16(_RLIRQTop)
	beq .copy
	rts
.display:
	pha
	lda.w GSUIRQRAM+1	; The top IRQ done (the bottom one next)?
	cmp.w #lo16(_RLIRQTop)
	beq .dno
	cmp.w #lo16(_RLIRQMid)	; The middle one next: the strip
	bne .dbar	;  ending before its line
	pla
	cmp.w #(RLVIntMidQ-TQStripLines-TQCopyMargin)
	bcc .dcopy2
	rts
.dbar:
	if !TWOVIEWS	; (split screen: the bar IRQ)
	cmp.w #lo16(_RLIRQBar2)
	bne .dcopy
	pla
	cmp.w #(RLVIntBar2Q-TQStripLines-TQCopyMargin)
	bcc .dcopy2
	rts
	endif
.dno:
	pla
	rts
.dcopy:
	pla
.dcopy2:
.copy:
	lda.w RQHead	; The tail of the ring
	clc
	adc.w RQBytes
	cmp.w #TQRingBytes
	bcc ._0
	sbc.w #TQRingBytes
._0:
	clc
	adc.w #lo16(TQRing)
	sta.w WMADDL	; WRAM bank $7E (WMADDB = 0)
	lda.w TQStrip	; Strip * 1280 (= *256 + *1024)
	xba
	sta.w TQSrc
	asl a
	asl a
	clc
	adc.w TQSrc
	clc
	adc.w #lo16(_RLGSUChrDef)
	sta.w DMA4A1L	; (channel 4: GSU RAM -> WMDATA, _RLReInitDMA)
	lda.w #TQStripBytes	; (the RLViewCharY rows shown; the rest of the 20 hold other data)
	sta.w DMA4NUML
	sep #$20		; mode 'a!'
	lda.b #%00010111	; 160 Pixels, GSU has ROM, SNES has RAM, 256 Colour
	sta.w sfxSCR
	lda.b #(1<<4)
	sta.w MDMAEN
	lda.b #%00011111	; 160 Pixels, GSU has ROM/RAM, 256 Colour
	sta.w sfxSCR
	rep #$20		; mode 'A!'
	lda.w RQBytes
	clc
	adc.w #TQStripBytes
	sta.w RQBytes
	inc.w TQStrip
	lda.w TQStrip
	cmp.w #(RLCharX/3)	; (a third's columns)
	bcs ._1
	jmp.w .strip
._1:
	stz.w TQStrip	; Third copied
	lda.w #rlfDraw	; GSU buffer free again
	tsb.b RLFlags
.no:
	rts

	TQStripLines = 9	; (1152 bytes x 8 master clocks / 1364 per line, + margin)
	TQCopyMargin = 3	; (FX3 line) and the GSU start after it: the main loop copies with
				; IRQs off (_RLPollGSU), a top IRQ held up leaves the view's top lines black
	TQStripBytes = RLViewCharY*64	; A strip: one column of a third, RLViewCharY characters (split screen: a view's, 9)
	if !TWOVIEWS	; (split screen)
	TQPartBytes = (RLCharX/3)*TQStripBytes	; What the GSU draws at a time: a half-third
	TQThirdBytes = 2*TQPartBytes	; An upload third: two half-thirds, one character set (11520 bytes)
	TQRingStrips = 48
	else	; (one player)
	TQThirdBytes = (RLCharX/3)*TQStripBytes	; A third: 10 strips (11520 bytes)
	TQRingStrips = 24
	endif
	TQRingBytes = TQRingStrips*TQStripBytes
	TQRing = $7E8000
	assert (_RLGSUChrDefEnd-_RLGSUChrDef) == (((RLCharX/3)-1)*20*64)+TQStripBytes, "the screen third buffer changed size"
	assert TQRing+TQRingBytes <= $7EF000, "the screen thirds ring overlaps the save text buffer"
;
;	(FX3 line) The upload: bytes per scanline (DMA: 8 master clocks per
;	byte, 1364 per line, HDMA), lines kept free before the top IRQ, the
;	least worth a DMA, the most per DMA (then the GSU start check).
;
	TUBytesLine = 160
	GSUStartLines = 5	; _RLGSUStart: lines needed before the top IRQ (its turbo sound copies, PostCode: up to ~2.5)
	TUMargin = 5	; (the CPU after the last DMA: ~2 lines; the top IRQ at RLHIntL)
	TUChunkMin = 256
	TUChunkMax = TQThirdBytes	; (one DMA: the CPU between DMAs costs ~1.5 lines)
	TUCLines = ((TQThirdBytes+TUBytesLine-1)/TUBytesLine)+TUMargin+1	; Room needed for C (whole)
	TPA = $10	; IRQTPhase: A, B, C sent
	TPB = $20
	TPC = $40

;
;	* * * * * * *       VIEW MAP COMMON AREAS       * * * * * * *
;
_RLChrDefsA:
	dd vmCHRA,vmCHRD
_RLChrDefsB:
	dd vmCHRB,vmCHRE
_RLVMaps:
	dd RLVMap0,RLVMap1


;
;	* * * * * * *       SWAP ENGINE TRANSFER VARIABLES       * * * * * * *
;
	; dbr 0
	; dpr 0
	; mode 'AX'
_RLSwapRLXVars:
	sep #$10		; mode 'x!'
	ldx.b #%00010111	; 160 Pixels, GSU has ROM, SNES has RAM, 256 Colour
	ldy.b #%00011111	; 160 Pixels, GSU has ROM/RAM, 256 Colour
;	ifn	DEBUG
;	stx	SCR_XS				; XSLV Shadow
;	endif
	stx.w sfxSCR
;
;	>>>   GET GSU VARIABLES   <<<
;
	lda.w #lo16(RLGSUXVars)	; SourceData
	sta.w DMA4A1L
	lda.w #lo16(RLSNESGSUXVars)	; WRAM Address
	sta.w WMADDL
	lda.w #(RLGSUXVarsE-RLGSUXVars)	; #Bytes
	sta.w DMA4NUML
	ldx.b #(1<<4)
	stx.w MDMAEN
	if !TWOPLAYERS	; (split screen)
	lda.w #lo16(P2SaveC)	; and player 2's (P2SaveC)
	sta.w DMA4A1L
	lda.w #lo16(P2XVars)
	sta.w WMADDL
	lda.w #(P2XVarsE-P2XVars)
	sta.w DMA4NUML
	stx.w MDMAEN
	assert P2XVarsE-P2XVars == 10, "P2XVars: P2SaveC's 10 bytes"
	lda.w #lo16(P2SaveD+(WeaponNext-WeaponType))	; and player 2's WeaponNext
	sta.w DMA4A1L
	lda.w #lo16(P2XWeapon)
	sta.w WMADDL
	lda.w #2
	sta.w DMA4NUML
	stx.w MDMAEN
	lda.w #lo16(Frags1)	; and the frags
	sta.w DMA4A1L
	lda.w #lo16(FragsX)
	sta.w WMADDL
	lda.w #2*2
	sta.w DMA4NUML
	stx.w MDMAEN
	assert Frags2 == Frags1+2, "FragsX: Frags1, Frags2 in a row"
	endif
	lda.w #lo16(Tints)	; (this port) the tints (rlmisc.asm %halftint)
	sta.w DMA4A1L
	lda.w #lo16(TintsX)
	sta.w WMADDL
	lda.w #select(!TWOPLAYERS,2*3,3)
	sta.w DMA4NUML
	stx.w MDMAEN
;
;	>>>   TRANSFER SOUND COMMAND BUFFER FROM GSU TO WRAM   <<<
;
	lda.w RLNumSounds+!RLSNESGSUXVarsO	; Any Sounds to Process?
	and.w _SoundsOn	; SoundEffects Enabled?
	beq _RLSwapRLXVarsB	; No!
	asl a	; Yes, Get the SoundEffects
	sta.w DMA4NUML
	lda.w #lo16(RLGSUSounds)	; SourceData
	sta.w DMA4A1L
	lda.w #lo16(RLSNESSounds)	; WRAM Address
	sta.w WMADDL
	stx.w MDMAEN
_RLSwapRLXVarsB:
;
;	>>>   TRANSFER RUMBLE REQUESTS FROM GSU TO WRAM (this port)   <<<
;
	lda.w #(2+MaxRLRumbles)	; (the count and the requests)
	sta.w DMA4NUML
	lda.w #lo16(RLNumRumbles)	; SourceData
	sta.w DMA4A1L
	lda.w #lo16(RLSNESRumbleN)	; WRAM Address
	sta.w WMADDL
	stx.w MDMAEN
;
;	>>>   CHECK FOR GSU ERROR   <<<
;
	if !DEBUG != 0
	lda.l GSUERROR	; ANY GSU ERROR?
	beq ._3	; No
	cmp.w #$524C	; DEBUGGING HALT?
	beq ._3	; Yes
	%HALT($24)	; NO, GSU ERROR!!!
._3:
	endif

;	ifn	DEBUG
;	sty	SCR_XS				; XSLV Shadow
;	endif
	sty.w sfxSCR
	rep #$10		; mode 'X!'
;
;	>>>   ADD RUMBLE REQUESTS (this port)   <<<
;
	lda.w RLSNESRumbleN
	beq ._r
	jsr.w RumbleQueue
._r:
;
;	>>>   UPDATE SOUND EFFECTS QUEUES   <<<
;
	lda.w RLNumSounds+!RLSNESGSUXVarsO	; Any New Sounds to Process?
	and.w _SoundsOn	; SoundEffects Enabled?
	beq _RLSwapRLXVarsC	; No
	jmp.w _RLIRQUpdateSoundQueues	; YES!  Add New SoundEffects to Queues
_RLSwapRLXVarsC:
	rts


;
;	* * * * * * *       SWAP ENGINE TRANSFER VARIABLES       * * * * * * *
;
	; dbr 0
	; dpr 0
	; mode 'AX'
_RLSwapRLXVars2:
	sep #$10		; mode 'x!'
	ldx.b #%00010111	; 160 Pixels, GSU has ROM, SNES has RAM, 256 Colour
	ldy.b #%00011111	; 160 Pixels, GSU has ROM/RAM, 256 Colour
;	ifn	DEBUG
;	stx	SCR_XS				; XSLV Shadow
;	endif
	stx.w sfxSCR
;
;	>>>   SEND SNES VARIABLES TO GSU   <<<
;
	lda.w FPSCount
	sta.l FPSCount+!RLGSUSNESXVarsO
	lda.w WeaponTypeBuilt
	sta.l WeaponTypeBuilt+!RLGSUSNESXVarsO
	lda.w PlayerJoy
	sta.l PlayerJoy+!RLGSUSNESXVarsO
	lda.w PlayerMouseX
	sta.l PlayerMouseX+!RLGSUSNESXVarsO
	lda.w PlayerMouseY
	sta.l PlayerMouseY+!RLGSUSNESXVarsO
	lda.w PlayerMouseTurn	; Mouse turn since the last frame
	sta.l MouseTurn
	stz.w PlayerMouseTurn
	if !TWOPLAYERS	; (split screen)
	lda.w P2Joy	; Player 2's controller
	sta.l P2Input+0
	lda.w P2MouseX
	sta.l P2Input+2
	lda.w P2MouseY
	sta.l P2Input+4
	endif
	lda.w VBlankTotal
	sta.l VBlankTotal+!RLGSUSNESXVarsO
;
;	>>>   DEBUGGING FPS COUNTER   <<<
;
	if (0*!DEBUG) != 0
	lda.w FPSCount
	sta.l PlayerArmor
	endif

;	ifn	DEBUG
;	sty	SCR_XS				; XSLV Shadow
;	endif
	sty.w sfxSCR
	rep #$10		; mode 'X!'
	rts
