	arch 65816
;**********************************************************************
;*                                                                    *
;*                   P R O J E C T :   REALITY_ENGINE                 *
;*                                                                    *
;*                     ENGINE INITIALIZATION MODULE                   *
;*                                                                    *
;**********************************************************************

	incsrc "src/include/rage.inc"
	incsrc "src/include/rle.inc"
	incsrc "src/include/snes.inc"
	incsrc "src/include/xfer.inc"

	; public _RLInit


	%section(ENGINE)
;
;	* * * * * * *       INITIALIZE REALITY_ENGINE       * * * * * * *
;
	; dbr ?
	; dpr 0
_RLInit:
;
;	>>>   INITIALIZE SNES HARDWARE   <<<
;
	jsr.w _RLInitPPU	; Initialize PPU
	jsr.w _RLInitRGB	; Initialize RGB
;
;	>>>   INITIALIZE SNES SOFTWARE   <<<
;
	jsr.w _RLInitRAMCode	; Initialize RL RAM Code
;
;	>>>   INITIALIZE ENGINE/SNES SOFTWARE   <<<
;
	if !DEBUGSCR != 0
	jsl.l _RLInitDebug	; Initialize DEBUG
	endif
	jsl.l _RLInitStatusBar	; Initialize Status Bar
	jsl.l _RLFinalDeComp	; Final DeCompression!
;
	; mode 'A'
	lda.w #$0201	; Initialize Single Bit Array
	sta.l SingleBitArray+0
	lda.w #$0804
	sta.l SingleBitArray+2
	lda.w #$2010
	sta.l SingleBitArray+4
	lda.w #$8040
	sta.l SingleBitArray+6
;
	jsr.w _RLInitVRAMMaps	; Initialize VRAM Maps
	jsr.w _RLInitOAM	; Initialize OAMs
	jsl.l _RLInitAutoMap	; Initialize AutoMap
	jsl.l _RLInitSound	; Initialize SOUND
	jsl.l _RLInitTasks	; Initialize TASKS
	jsl.l _RLInitPlats	; Initialize PLATFORMS
	jsl.l _RLInitMObjects	; Initialize MOVABLE OBJECTS
	jsl.l _RLInitToggles	; Initialize TOGGLES
;
;	>>>   INITIALIZE ENGINE<->SNES HARDWARE   <<<
;
	jsr.w _RLInitGSU	; Initialize GSU
	jsl.l _RLInitDMA	; Initialize DMA
;
;	>>>   INITIALIZE ENGINE<->SNES SOFTWARE   <<<
;
	jsr.w _RLInitView	; Initialize RL View
	jsl.l _RLInitIRQ	; Initialize RL IRQs
	jsl.l _RLInitNMI	; Initialize RL NMIs
;
	rep #$20		; mode 'A!'
	lda.w #~0	; RLEngine Running!
	sta.b RLFlags
	stz.b FrameDone	; Frame NOT Completed!
	lda.w #0	; Initialize Timer1
	sta.l Timer1
	stz.w FPSCount	; FPSCount = 0
	sta.l FPSRatio	; FPSRatio = 0
	sta.l RLCount	; Initialize RLEngineCount
	sta.l RLFrame	; Initialize RLFrameCount
	sta.l HurtStart1	; (this port) No hit, no pickup yet (the tints:
	sta.l HurtStart2	;  the times are RLFrame's)
	sta.l PickStart1
	sta.l PickStart2
	sta.l RLLineCount	; Initialize RLEngineLineCount
	sta.l RandomNumI	; Initialize RandomNumberIndex
;
	sta.l ExitLevel	; LEVEL NOT COMPLETED
;
	if IDLERESET != 0
	stz.w IdleCount	; Clear Idle TimeOut Reset
	endif
	rtl


;
;	* * * * * * *       INITIALIZE REALITY_ENGINE RAMCODE       * * * * * * *
;
;	Transfer Engine_RAMCode to WRAM
;
	; dbr ?
	; dpr 0
_RLInitRAMCode:
	rep #$30		; mode 'AX!'
	ldx.w #lo16(_RLRAMCodeROM)
	ldy.w #lo16(_RLRAMCode)
	lda.w #(_RLRAMCodeEnd-_RLRAMCode-1)
	phb
	mvn bank(_RLRAMCode),bank(_RLRAMCodeROM)	; src,dst = ^_RLRAMCodeROM,^_RLRAMCode
	plb
	rts


;
;	* * * * * * *       INITIALIZE REALITY_ENGINE PPU       * * * * * * *
;
;	Initialize SNES PPU Settings
;
	; dbr ?
	; dpr 0
_RLInitPPU:
	sep #$20
	rep #$10		; mode 'aX!'
	lda.b #(((vmCHR2>>12)<<4)|(vmCHR1>>12))
	sta.w BG12NBA	; Characters @$0000
	lda.b #lo16((RLPixX-256)/2)	; HOFS
	sta.w BG1HOFS
;	lda	#>((RLPixX-256)/2)
	stz.w BG1HOFS
	sta.w BG2HOFS
	stz.w BG2HOFS
	lda.b #(hi16(vmMAP1)&$FC)	; SC1 (32 x 32; the split screen shows its rows 30-31 under player 1's bar)
	sta.w BG1SC
	lda.b #(hi16(vmMAP2)&$FC)	; SC2 (BG1's first map's 32 x 32: its rows after the views')
	sta.w BG2SC
;	A map's first row is the views' first: at the picture's top (split screen:
;	below player 1's bar)
	!__v1 #= 0-((224-RLPixY)/2)-select(!HUDBARS,RLHudCharY*8,0)
	lda.b #lo16(!__v1)
	sta.w BG1VOFS
	lda.b #hi16(!__v1)
	sta.w BG1VOFS
	if !TWOVIEWS	; (split screen)
	lda.b #RLBG2VOFSTop	; (the upper half's, as the bottom IRQ sets it; the middle IRQ sets the lower half's)
	sta.w BG2VOFS
	stz.w BG2VOFS
	else	; (one player)
	lda.b #lo16(!__v1)	; (the status bar's rows after the view's)
	sta.w BG2VOFS
	stz.w BG2VOFS
	endif
	if !TWOVIEWS == 0	; (one player)
;	Mode 4, at the status bar (rlirq.asm), reads a row of BG3's map as offsets
;	of BG2's columns: BG1's first map's first row, character numbers without
;	attributes, so none
	lda.b #(hi16(vmMAP1)&$FC)
	sta.w BG3SC
	stz.w BG3HOFS
	stz.w BG3HOFS
	stz.w BG3VOFS
	stz.w BG3VOFS
	endif
;
	ldx.w #(((256-1-((256-RLPixX)/2))<<8)+((256-RLPixX)/2))	; Set Window Masks
	stx.w WH0
	lda.b #%00110011	; Use Window1
	sta.w W12SEL
;	lda	#%00110011
	sta.w WOBJSEL
;	lda	#%00000000				; Window Logic is OR
	stz.w WBGLOG
	stz.w WOBJLOG
;
;	lda	#%00001000				; PseudoH512, 224Lines
	stz.w SETINI
	lda.b #$03	; Mode3 (BG1 256 Colour/BG2 16 Colour)
	sta.w BGMODE
	lda.b #%10100010	; SUB Colour Add Enable
	sta.w CGSWSEL
	lda.b #%01000001	; Enable 1/2 Addition on BG1
	sta.w CGADSUB
	lda.b #$13	; BG1+BG2+OBJ
	sta.w TMW	; BG1+BG2+OBJ Window
	if !TWOVIEWS	; (split screen)
	lda.b #RLTMBoth	; Both layers in the upper half (then the middle and the bar IRQ)
	else	; (one player)
	lda.b #RLTMView	; BG1+OBJ on the view's lines (the status bar's: the middle IRQ)
	endif
	sta.w TM
	lda.b #$10	; OBJ
	sta.w TS
	sta.w TSW	; OBJ Window
;
	lda.b #%00000000+(vmSPR>>13)	; (1x1,2x2) (8K contig.) (BaseAddr)
	sta.w OBJSEL
;
	lda.b #$80	; 16Bit VRAM Transfers
	sta.w VMAINC
	rts


;
;	* * * * * * *       INITIALIZE REALITY_ENGINE VRAM MAPS       * * * * * * *
;
;	Build and transfer MAPs for View0/View1 to VRAM
;
	; dbr ?
	; dpr 0
_RLInitVRAMMaps:
;
;	>>>   BUILD STATUS BAR MAP (BG2)   <<<
;
;	BG2's rows (rlstatus.asm RLStatusBarMap) follow the views' in BG1's first
;	map's 32 x 32: one player the status bar's 4; split screen a bar's 2,
;	which BG2's scroll puts on both players' lines, and the empty rows around
;	them.  BG1's maps are the views' rows (rle.inc's VRAM map, rlirq.asm).
;
	sep #$20		; mode 'a!'
	lda.b #%00000001	; A->B, Abs., Auto Inc,2-Add-WriteLH
	sta.w DMA0INC
	lda.b #lo16(VMDATAL)	; VMDATA
	sta.w DMA0DEST
	lda.b #bank(RLStatusBarMap)
	sta.w DMA0A1B
	rep #$30		; mode 'AX!'
	lda.w #lo16(RLStatusBarMap)
	sta.w DMA0A1L
	lda.w #vmSTATMAP
	sta.w VMADDL
	lda.w #(RLStatMapRows*32*2)
	sta.w DMA0NUML
	lda.w #(0<<8)+1
	sta.w MDMAEN
;
	lda.w #0	; BG1: character 0 past the views' columns (outside the window)
	ldx.w #((2*RLCharY*32)-1)*2	; (both maps)
_RLIVM180:
	sta.l RLVMap0,x
	dex
	dex
	bpl _RLIVM180
;
;	>>>   BUILD MAP 0 AND MAP 1   <<<
;
;	Each map: its parts (_RLVMapParts, below), a part's characters
;	running down each column.
;
	rep #$30		; mode 'AX!'
	ldy.w #0
_RLIVM400:
	tyx
	lda.l _RLVMapParts+2,x	; First character
	pha
	lda.l _RLVMapParts,x	; Map offset
	tax
	pla
	phy
	jsr.w _RLBuildVRAMMapPart
	ply
	iny
	iny
	iny
	iny
	cpy.w #(_RLVMapPartsE-_RLVMapParts)
	bcc _RLIVM400
;
;	>>>   TRANSFER BOTH VIEW MAPS TO VRAM (FX3 LINE)   <<<
;
;	View 0's map at vmMAP1, view 1's at vmMAP1B: the flip only sets BG1SC
;	(rlirq.asm _RIBStream).
;
	RLVMapBytes = (RLViewsCharY*32*2)	; A map in VRAM: the views' rows
	assert RLVMapBytes <= (RLVMap1-RLVMap0), "a view map in VRAM is more than its buffer"
	sep #$20		; mode 'a!'
	lda.b #bank(RLVMap0)
	sta.w DMA0A1B
	rep #$20		; mode 'A!'
	lda.w #lo16(RLVMap0)
	sta.w DMA0A1L
	lda.w #vmMAP1
	sta.w VMADDL
	lda.w #RLVMapBytes
	sta.w DMA0NUML
	lda.w #(0<<8)+1
	sta.w MDMAEN
	lda.w #lo16(RLVMap1)
	sta.w DMA0A1L
	lda.w #vmMAP1B
	sta.w VMADDL
	lda.w #RLVMapBytes
	sta.w DMA0NUML
	lda.w #(0<<8)+1
	sta.w MDMAEN
	assert bank(DeCompBuffer) == bank(RLVMap0), "DeCompBuffer: the bank set above"
	rts
;
;	* * * * * * *       BUILD VRAM MAP PART       * * * * * * *
;
;	.X = Offset within RLVMap0 (RLVMap1 follows it)
;	.A = Starting Character#
;	One part: a third's RLCharX/3 columns of RLViewCharY characters.
;
	; mode 'AX'
	; dbr ?
	; dpr 0
_RLBuildVRAMMapPart:
	ldy.w #(RLCharX/3)-1	; #Strips
_RLBVMP200:
	!r #= 0
	while !r < RLViewCharY
	sta.l RLVMap0+(!r*32*2),x
	inc a
	!r #= !r+1
	endwhile
	inx	; Next Strip
	inx
	dey	; One less strip
	bpl _RLBVMP200
	rts

;
;	Each map's parts: map offset, first character.  Character sets
;	(8bpp characters) A, B, C, D, E: !sc characters each.
;
	!pc #= (RLCharX/3)*RLViewCharY	; Characters in a part (split screen: a half-third, 90; one player: a third, 180)
	!m1 = (RLVMap1-RLVMap0)
	if !TWOVIEWS	; (split screen)
;
;	Each view is 9 rows: view 1 in map rows 0-8, view 2 in
;	rows 9-17.  The GSU draws six half-thirds a frame (view 1's A, B, C,
;	then view 2's), and the upload sends them two at a time, in that order,
;	to one character set each: [1A 1B] [1C 2A] [2B 2C].  The last pair goes
;	to the set both maps share (C), so the flip stays as it was.
;
	!sc #= 2*!pc	; Characters in a set (180)
	!v1 #= 0	; View 1: map row 0
	!v2 #= !v1+(RLViewCharY*32*2)	; View 2: map row 9
_RLVMapParts:
	dw !v1+(0*(RLCharX/3)*2),(0*!sc)+(0*!pc)	; Map 0: view 1 A (set A)
	dw !v1+(1*(RLCharX/3)*2),(0*!sc)+(1*!pc)	; view 1 B (set A)
	dw !v1+(2*(RLCharX/3)*2),(1*!sc)+(0*!pc)	; view 1 C (set B)
	dw !v2+(0*(RLCharX/3)*2),(1*!sc)+(1*!pc)	; view 2 A (set B)
	dw !v2+(1*(RLCharX/3)*2),(2*!sc)+(0*!pc)	; view 2 B (set C)
	dw !v2+(2*(RLCharX/3)*2),(2*!sc)+(1*!pc)	; view 2 C (set C)
	dw !m1+!v1+(0*(RLCharX/3)*2),(3*!sc)+(0*!pc)	; Map 1: view 1 A (set D)
	dw !m1+!v1+(1*(RLCharX/3)*2),(3*!sc)+(1*!pc)	; view 1 B (set D)
	dw !m1+!v1+(2*(RLCharX/3)*2),(4*!sc)+(0*!pc)	; view 1 C (set E)
	dw !m1+!v2+(0*(RLCharX/3)*2),(4*!sc)+(1*!pc)	; view 2 A (set E)
	dw !m1+!v2+(1*(RLCharX/3)*2),(2*!sc)+(0*!pc)	; view 2 B (set C)
	dw !m1+!v2+(2*(RLCharX/3)*2),(2*!sc)+(1*!pc)	; view 2 C (set C)
_RLVMapPartsE:
	else	; (one player)
;
;	The view is 18 rows: map rows 0-17, a third to a set: map 0 A, B, C,
;	map 1 D, E and the set both maps share (C).
;
	!sc #= !pc	; Characters in a set (180)
_RLVMapParts:
	dw 0*(RLCharX/3)*2,0*!sc	; Map 0: A
	dw 1*(RLCharX/3)*2,1*!sc	; B
	dw 2*(RLCharX/3)*2,2*!sc	; C
	dw !m1+(0*(RLCharX/3)*2),3*!sc	; Map 1: D
	dw !m1+(1*(RLCharX/3)*2),4*!sc	; E
	dw !m1+(2*(RLCharX/3)*2),2*!sc	; C
_RLVMapPartsE:
	endif
	assert vmCHRB-vmCHRA == !sc*32 && vmCHRD-vmCHRA == 3*!sc*32 && vmCHRE-vmCHRA == 4*!sc*32 && vmCHRC-vmCHRA == 2*!sc*32, "the character sets moved"
	assert vmCHRA == 0, "_RLVMapParts: characters count from vmCHRA = 0"

;
;	* * * * * * *       INITIALIZE REALITY_ENGINE OAM SPRITES       * * * * * * *
;
	; dbr ?
	; dpr 0
_RLInitOAM:
	sep #$20
	rep #$10		; mode 'aX!'
	ldy.w #MaxOAMs-RLStatOAMs-1	; #OAMs total
	ldx.w #RLStatOAMs*4	; Move All OAMs off-screen
	lda.b #MaxViewScanLines	; (256-32)
_RIO200:
	sta.w OAMA+oamsY,x
	sta.w OAMB+oamsY-(RLStatOAMs*4),x
	inx
	inx
	inx
	inx
	dey
	bpl _RIO200
;
	sep #$10
	rep #$20		; mode 'Ax!'
	stz.w OAMADDL	; Transfer OAM structure
	lda.w #lo16(OAMA)	; Start Channel#0
	sta.w DMA0A1L
	lda.w #(MaxOAMs+(MaxOAMs/16))*4	; #Bytes to transfer
	sta.w DMA0NUML
	ldx.b #lo16(OAMDATA)	; OAMDATA
	stx.w DMA0DEST
	ldx.b #%00000010	; A->B, Abs., Auto Inc,1-Add-Write2x
	stx.w DMA0INC
	ldx.b #bank(OAMA)
	stx.w DMA0A1B
	ldx.b #1	; Enable/Start Channel#0
	stx.w MDMAEN
	rts


;
;	* * * * * * *       INITIALIZE REALITY_ENGINE RGB PALETTE       * * * * * * *
;
;	Transfer RGB Palette
;
	; dbr ?
	; dpr 0
_RLInitRGB:
	rep #$20		; mode 'A!'
	lda.w #lo16(RLRGBs)	; The palette, once (this port: the hit, pickup,
	sta.w RLRGBPtr	;  berserk and radiation suit colours are colour
	rts	;  maths, rlmisc.asm %halftint)


;
;	* * * * * * *       INITIALIZE VIEW       * * * * * * *
;
	; dbr ?
	; dpr 0
_RLInitView:
	sep #$20		; mode 'a!'
	lda.b #$80	; Disable Display
	sta.w INIDISP_S
	stz.w HDMAEN_S
	rep #$20		; mode 'A!'
	lda.w #(4<<8)+0	; View being DISPLAYED/BUILT
	sta.w View
	if useHIGHDETAIL != 0
	lda.w #1	; LOW Detail
	sta.l DetailLevel
	lda.w #(RLViewPixX/2)	; Maximum View X
	sta.l RLViewPixX2
	endif
	rts


;
;	* * * * * * *       INITIALIZE REALITY_ENGINE DMA       * * * * * * *
;
;	Channel#0	XRAM 70	-> VRAM		(Draw)
;	Channel#1	XRAM 70	-> VRAM		(Draw)
;	Channel#2	XRAM 70	-> VRAM		(Draw)
;	Channel#3	XRAM 70	-> VRAM		(Draw)
;	Channel#4	XRAM 70	-> WRAM 7E	(XVars, screen thirds)
;	Channel#5	WRAM 7E	-> CGRAM	(RGB)
;	Channel#6	WRAM 00	-> OAMRAM	(OAM)
;	Channel#7	WRAM 7F	-> VRAM		(OAM/VMaps)
;
;	(this port) The screen thirds go to VRAM from WRAM 7E on channel 0;
;	rlirq.asm _RIBChunk sets its bank back afterwards.
;
	; dbr ?
	; dpr 0
_RLInitDMA:
	sep #$10		; mode 'x!'
	ldx.b #%00000001	; A->B, Abs., Auto Inc,2-Add-WriteLH
	stx.w DMA0INC
	stx.w DMA1INC
	stx.w DMA2INC
	stx.w DMA3INC
	stx.w DMA7INC
	ldx.b #lo16(VMDATAL)	; B Address
	stx.w DMA0DEST
	stx.w DMA1DEST
	stx.w DMA2DEST
	stx.w DMA3DEST
	stx.w DMA7DEST
	ldx.b #$7F	; A Bank
	stx.w DMA7A1B
	ldx.b #0	; WM Bank
	stx.w WMADDB
	rep #$20		; mode 'A!'
	stz.w DMA0NUML	; PreClear SIZE HighByte
	stz.w DMA1NUML
	stz.w DMA2NUML
	stz.w DMA3NUML
	stz.w DMA4NUML
	stz.w DMA5NUML
	stz.w DMA6NUML
	stz.w DMA7NUML
	jml.l __RLReInitDMA	; Initialize Remaining Channels


	%section(ENGINE_RAMCODE)
;
;	* * * * * * *       RE-INITIALIZE REALITY_ENGINE DMA       * * * * * * *
;
;	Called after a WEAPON MCHR STACK GDMA
;
	; mode 'x'
__RLReInitDMA:
	jsr.w _RLReInitDMA
	rtl
_RLReInitDMA:
	ldx.b #$70	; A Bank
	stx.w DMA0A1B
	stx.w DMA1A1B
	stx.w DMA2A1B
	stx.w DMA3A1B
	stx.w DMA4A1B
	ldx.b #$7E
	stx.w DMA5A1B
	ldx.b #$00
	stx.w DMA6A1B
;
	ldx.b #%00000000	; A->B, Abs., Auto Inc,1-Add-Write1x
	stx.w DMA4INC
	ldx.b #%00000010	; A->B, Abs., Auto Inc,1-Add-Write2x
	stx.w DMA5INC
	stx.w DMA6INC
;
	ldx.b #lo16(WMDATA)	; B Address
	stx.w DMA4DEST
	ldx.b #lo16(CGDATA)
	stx.w DMA5DEST
	ldx.b #lo16(OAMDATA)
	stx.w DMA6DEST
	rts


	%section(ENGINE)
;
;	* * * * * * *       FINAL DECOMPRESSION/TRANSFERS       * * * * * * *
;
;	Final DeComp/Transfers overtop of DeComp Buffer
;
	; dbr ?
	; dpr 0
_RLFinalDeComp:
	sep #$20
	rep #$10		; mode 'aX!'
	ldx.w #lo16(_RLFinalDeCompXFer)	; Transfer Final DataBlocks
	lda.b #bank(_RLFinalDeCompXFer)
	jml.l XFer
;
;	* * * * * * *       FINAL DECOMP TRANSFER LIST       * * * * * * *
;
_RLFinalDeCompXFer:
	dw xftRAM	; Transfer FACESDEF
	dd RLStatFacesDef
	dd RLStatFacesDefRAM
	dw 0,0,0
;
	dw xftRAM	; Transfer KEYSDEF
	dd RLStatKeysDef
	dd RLStatKeysDefRAM
	dw 0,0,0
;
	dw xftRAM	; Transfer STATARMSDEF
	dd RLStatArmsDef
	dd RLStatArmsDefRAM
	dw 0,0,0
;
	dw xftRAM+xftRAW	; Transfer SlopeYInvTable to RAM
	dd SlopeYInvTable+(144-RLViewPixY)	; (the view's rows of the 144-line table, centred)
	dd _RLSlopeYInvTable
	dw (RLViewPixY*2)
	dw 0,0
;
	dw xftRAM+xftRAW	; Transfer RLTextureXLatTable to RAM
	dd RLTextureXLatTable
	dd _RLTextureXLatTable
	dw lo16(RLTextureXLatTableE-RLTextureXLatTable)
	dw 0,0
;
	dw xftEND
