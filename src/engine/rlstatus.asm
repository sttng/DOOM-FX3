	arch 65816
;**********************************************************************
;*                                                                    *
;*                   P R O J E C T :   REALITY_ENGINE                 *
;*                                                                    *
;*                           STATUS BAR MODULE                        *
;*                                                                    *
;**********************************************************************

	incsrc "src/include/rage.inc"
	incsrc "src/include/rle.inc"
	incsrc "src/include/rlstatus.inc"
	incsrc "src/include/snes.inc"
	incsrc "src/include/xfer.inc"


	%section(ENGINE)
;
;	* * * * * * *       INITIALIZE STATUS BAR       * * * * * * *
;
	; dbr ?
	; dpr 0
_RLInitStatusBar:
	rep #$30		; mode 'AX!'
	ldx.w #(MaxOAMs*2/8)-2	; Clear Sprites' OAMAux
	lda.w #0
_RISB100:
	sta.w OAMAA,x
	dex
	dex
	bpl _RISB100
;
	lda.w #%1000000000000000	; 2x2, HMsb=0
	sta.w OAMAA+4
	lda.w #%1010101010101010	; 2x2, HMsb=0
	sta.w OAMAA+6
	if !HUDBARS	; (split screen)
	sta.w OAMAA+8	; player 2's digits: 32-39
	lda.w #%0010101010101010	;  and 40, the icons 41-46
	sta.w OAMAA+10
	endif
;
	ldx.w #(RLStatOAMs*4)-2	; Initialize Fixed OAMs
_RISB200:
	lda.l _RLStatOAMs,x
	sta.w OAMA+(0*4),x
	dex
	dex
	bpl _RISB200
;
	if !HUDBARS	; (split screen)
	lda.w _GameMode	; Deathmatch: the frags, not the keys
	beq ._co
	ldx.w #0
._dm:
	lda.l _RLStatFragOAMs,x
	sta.w OAMA+(0*4),x
	lda.l _RLStatFragOAMs+12,x
	sta.w OAMA+(11*4),x
	inx
	inx
	cpx.w #12
	bcc ._dm
	lda.w OAMAA+0	; 16x16: OAMs 0-2, 11-13
	ora.w #%0000000000101010
	sta.w OAMAA+0
	lda.w OAMAA+2
	ora.w #%0000101010000000
	sta.w OAMAA+2
._co:
;
	ldx.w #lo16(StatusBarXFer)	; Transfer StatusBar DataBlock
	lda.w _GameMode	; Deathmatch: its picture (frags, no keys)
	beq ._co2
	ldx.w #lo16(StatusBarDMXFer)
	assert bank(StatusBarDMXFer) == bank(StatusBarXFer), "StatusBarDMXFer: StatusBarXFer's bank"
._co2:
	sep #$20		; mode 'a!'
	else	; (one player)
	sep #$20		; mode 'a!'
	ldx.w #lo16(StatusBarXFer)	; Transfer StatusBar DataBlock
	endif
	lda.b #bank(StatusBarXFer)
	jsl.l XFer
;
;	* * * * * * *       INITIALIZE STATUS BAR NUMBERS       * * * * * * *
;
	sep #$20		; mode 'a!'
	lda.b #%00000001	; A->B, Abs., Auto Inc,2-Add-WriteLH
	sta.w DMA0INC
	lda.b #lo16(VMDATAL)	; VMDATA
	sta.w DMA0DEST
	lda.b #bank(DeCompBuffer)
	sta.w DMA0A1B
	rep #$20		; mode 'A!'
	lda.w #10-1	; 10 Digits to Transfer
	sta.b Temp
	lda.w #lo16(DeCompBuffer)
	ldy.w #vmNUMDEF
_RISB400:
	sta.w DMA0A1L	; First Line
	sty.w VMADDL
	ldx.w #(StatNumCharX*32)
	stx.w DMA0NUML
	ldx.w #(0<<8)+1
	stx.w MDMAEN
;
	clc	; Second Line
	adc.w #(StatNumsX*StatNumCharX*32)
	sta.w DMA0A1L
	pha
	tya
	xba	; Add $100
	inc a
	xba
	sta.w VMADDL
	ldx.w #(StatNumCharX*32)
	stx.w DMA0NUML
	ldx.w #(0<<8)+1
	stx.w MDMAEN
;
	tya	; Next VRAM Address
	clc
	adc.w #$120
	and.w #$7EF0
	tay
	pla
	sec	; Next SOURCE Data
	sbc.w #((StatNumsX-1)*StatNumCharX)*32
	dec.b Temp	; Next Digit
	bpl _RISB400
	rtl

;
;	* * * * * * *       TABLE OF SPRITE OAMS       * * * * * * *
;
	if !HUDBARS	; (split screen)
	incsrc "data/RLDATA/hudicons.inc"	; the icons' OBJ palettes (tools/hudnums.py)
	function hudicon(k,p) = ((($30|(p<<1)|(((StatIconChr+2*k)>>8)&1))<<8)|((StatIconChr+2*k)&$FF))
	endif
_RLStatOAMs:
	dw ((StatKeyBPosY+0)<<8)+(StatKeyBPosX+0),(%00111100<<8)+lo16(((vmKEYSDEF&$1FFF)>>4)+(0*1))
	dw ((StatKeyYPosY+0)<<8)+(StatKeyYPosX+0),(%00111110<<8)+lo16(((vmKEYSDEF&$1FFF)>>4)+(1*1))
	dw ((StatKeyRPosY+0)<<8)+(StatKeyRPosX+0),(%00111100<<8)+lo16(((vmKEYSDEF&$1FFF)>>4)+(2*1))
;
	if !HUDBARS	; (split screen)
	for p = 0..2	; The current weapon in the face's box: player 1 (3-10),
	!dy #= !p*StatP2DY	;  player 2 (14-21, the face's characters 4-11)
	if !p == 0
	!ac #= ((vmARMSDEF&$1FFF)>>4)
	else
	!ac #= ((vmFACEDEF&$1FFF)>>4)+4
	endif
	for r = 0..2
	for c = 0..4
	dw ((StatArmsPosY+!dy+(!r*8))<<8)+(StatArmsPosX+(!c*8)),(%00110010<<8)+lo16(!ac+(!r*4)+!c)
	endfor
	endfor
	if !p == 0
;
	dw ((StatKeyBPosY+StatP2DY)<<8)+(StatKeyBPosX+0),(%00111100<<8)+lo16(((vmFACEDEF&$1FFF)>>4)+(0*1))	; Player 2's keys
	dw ((StatKeyYPosY+StatP2DY)<<8)+(StatKeyYPosX+0),(%00111110<<8)+lo16(((vmFACEDEF&$1FFF)>>4)+(1*1))	;  (the face's characters)
	dw ((StatKeyRPosY+StatP2DY)<<8)+(StatKeyRPosX+0),(%00111100<<8)+lo16(((vmFACEDEF&$1FFF)>>4)+(2*1))
	endif
	endfor
	dw (MaxViewScanLines<<8),0	; (22: unused)
;
;	A character number here is 9 bits: the status bars' sprite characters lie
;	in the upper half of the sprites' table (rle.inc), bit 8 adds into the
;	attributes' bit 0.  The digits' OAMs get their low byte later (_RLStatNumOAMs).
	!__nt #= (((vmNUMDEF&$1FFF)>>4)&$100)
	for p = 0..2	; Digits: player 1 (23-31), player 2 (32-40)
	!dy #= !p*StatP2DY
	dw ((StatAmmoPosY+!dy)<<8)+(StatAmmoPosX+StatDigitX0),(%00111100<<8)+!__nt
	dw ((StatAmmoPosY+!dy)<<8)+(StatAmmoPosX+StatDigitX0+StatDigitDX),(%00111100<<8)+!__nt
	dw ((StatAmmoPosY+!dy)<<8)+(StatAmmoPosX+StatDigitX0+2*StatDigitDX),(%00111100<<8)+!__nt
	dw ((StatHealthPosY+!dy)<<8)+(StatHealthPosX+StatDigitX0),(%00111100<<8)+!__nt
	dw ((StatHealthPosY+!dy)<<8)+(StatHealthPosX+StatDigitX0+StatDigitDX),(%00111100<<8)+!__nt
	dw ((StatHealthPosY+!dy)<<8)+(StatHealthPosX+StatDigitX0+2*StatDigitDX),(%00111100<<8)+!__nt
	dw ((StatArmorPosY+!dy)<<8)+(StatArmorPosX+StatDigitX0),(%00111100<<8)+!__nt
	dw ((StatArmorPosY+!dy)<<8)+(StatArmorPosX+StatDigitX0+StatDigitDX),(%00111100<<8)+!__nt
	dw ((StatArmorPosY+!dy)<<8)+(StatArmorPosX+StatDigitX0+2*StatDigitDX),(%00111100<<8)+!__nt
	endfor
	for p = 0..2	; Icons: player 1 (41-43), player 2 (44-46)
	!dy #= !p*StatP2DY
	dw ((StatAmmoPosY+!dy)<<8)+StatIconAmmoX,hudicon(0,!HUDPAL0)	; the clip
	dw ((StatHealthPosY+!dy)<<8)+StatIconHealthX,hudicon(1,!HUDPAL1)	; the medikit
	dw ((StatArmorPosY+!dy)<<8)+StatIconArmorX,hudicon(2,!HUDPAL2)	; the green armor
	endfor
_RLStatOAMsE:
	assert _RLStatOAMsE-_RLStatOAMs == RLStatOAMs*4, "_RLStatOAMs: RLStatOAMs entries"
;
;	Deathmatch: OAMs 0-2 (player 1) and 11-13 (player 2): the
;	frags' 2 digits (chars: _RLUpdateStatusBar) and the skull
;
_RLStatFragOAMs:
	for p = 0..2
	!dy #= !p*StatP2DY
	dw ((StatFragsPosY+!dy)<<8)+(StatFragsPosX),(%00111100<<8)+!__nt
	dw ((StatFragsPosY+!dy)<<8)+(StatFragsPosX+StatDigitDX),(%00111100<<8)+!__nt
	dw ((StatFragsPosY+!dy)<<8)+StatIconFragsX,hudicon(3,!HUDPAL3)
	endfor
	else	; (one player)
	for r = 0..2	; The current weapon (3-10)
	for c = 0..4
	dw ((StatArmsPosY+(!r*8))<<8)+(StatArmsPosX+(!c*8)),(%00110010<<8)+lo16(((vmARMSDEF&$1FFF)>>4)+(!r*4)+!c)
	endfor
	endfor
;
	for r = 0..4	; The face (11-22)
	for c = 0..3
	dw ((StatFacePosY+(!r*8))<<8)+(StatFacePosX+(!c*8)),(%00110000<<8)+lo16(((vmFACEDEF&$1FFF)>>4)+(!r*3)+!c)
	endfor
	endfor
;
;	A character number here is 9 bits: the status bar's sprite characters lie
;	in the upper half of the sprites' table (rle.inc), bit 8 adds into the
;	attributes' bit 0.  The digits' OAMs get their low byte later (_RLStatNumOAMs).
	!__nt #= (((vmNUMDEF&$1FFF)>>4)&$100)
	dw ((StatAmmoPosY+0)<<8)+(StatAmmoPosX+0),(%00111100<<8)+!__nt
	dw ((StatAmmoPosY+0)<<8)+(StatAmmoPosX+15),(%00111100<<8)+!__nt
	dw ((StatAmmoPosY+0)<<8)+(StatAmmoPosX+31),(%00111100<<8)+!__nt
;
	dw ((StatHealthPosY+0)<<8)+(StatHealthPosX+0),(%00111100<<8)+!__nt
	dw ((StatHealthPosY+0)<<8)+(StatHealthPosX+15),(%00111100<<8)+!__nt
	dw ((StatHealthPosY+0)<<8)+(StatHealthPosX+31),(%00111100<<8)+!__nt
;
	dw ((StatArmorPosY+0)<<8)+(StatArmorPosX+0),(%00111100<<8)+!__nt
	dw ((StatArmorPosY+0)<<8)+(StatArmorPosX+15),(%00111100<<8)+!__nt
	dw ((StatArmorPosY+0)<<8)+(StatArmorPosX+31),(%00111100<<8)+!__nt
	endif


;
;	* * * * * * *       TRANSFER LISTS       * * * * * * *
;
	; mode '@A@X'
	if !HUDBARS	; (split screen)
StatusBarDMXFer:	; deathmatch: its picture, then as below
	dw xftVRAM16
	dd RLStatusBarDMDef
	dd vmSTATDEF
	dw 0,0,0
	dw xftVRAM16
	dd RLHudIconsDef
	dd vmHUDICONS
	dw 0,0,0
	dw xftVRAMF16+xftRAW
	dd StatusBarXFer0
	dd vmKEYSDEF
	dw (32*4)
	dw 0,0
	dw xftVRAMF16+xftRAW
	dd StatusBarXFer0
	dd vmFACEDEF
	dw (32*4)
	dw 0,0
	dw xftVRAMF16+xftRAW
	dd StatusBarXFer0
	dd vmZERO1B
	dw (2*32*2)
	dw 0,0
	dw xftRAM
	dd RLStatNumDef
	dd DeCompBuffer
	dw 0,0,0
	dw xftEND
	endif
StatusBarXFer:
	dw xftVRAM16	; Transfer StatusBar Def
	dd RLStatusBarDef
	dd vmSTATDEF
	dw 0,0,0
	if !HUDBARS	; (split screen)
	dw xftVRAM16	; The icons
	dd RLHudIconsDef
	dd vmHUDICONS
	dw 0,0,0
	endif
;
	dw xftVRAMF16+xftRAW	; Transfer Blank Keys/Character Def
	dd StatusBarXFer0
	dd vmKEYSDEF
	dw (32*4)	; Fill 128 Bytes (4 Characters)
StatusBarXFer0:
	dw 0,0
;
	if !HUDBARS	; (split screen)
	dw xftVRAMF16+xftRAW	; Blank player 2's keys (the face's characters)
	dd StatusBarXFer0
	dd vmFACEDEF
	dw (32*4)
	dw 0,0
;
	dw xftVRAMF16+xftRAW	; BG1's second map's rows 30-31, under player 1's bar: zero
	dd StatusBarXFer0
	dd vmZERO1B
	dw (2*32*2)
	dw 0,0
;
	endif
	dw xftRAM	; Transfer StatNum Def
	dd RLStatNumDef
	dd DeCompBuffer
	dw 0,0,0
;
	dw xftEND




;
;	* * * * * * *       A PLAYER'S STATUS DIGITS       * * * * * * *
;
;	Ammo, health and armor of a player into its 9 digit
;	OAMs (from OAM# <o>; <dy>: its bar below player 1's).  mode 'aX'.
;
macro StatDigits(ammo, health, armor, o, dy)
	ldx.w <ammo>	; Get Player's Ammo Digits
	stx.w WRDIVL
	lda.b #10
	sta.w WRDIVB
	lda.b #StatAmmoPosY+<dy>	; Normal Ammo?
	txy
	bpl ?ammo
	lda.b #MaxViewScanLines	; No, Fist/ChainSaw!
?ammo:
	sta.w OAMA+((<o>+0)*4)+oamsY
	sta.w OAMA+((<o>+1)*4)+oamsY
	sta.w OAMA+((<o>+2)*4)+oamsY
	ldx.w _RDMPYL
	lda.l _RLStatNumOAMs,x
	sta.w OAMA+((<o>+2)*4)+oamsChr
	ldx.w _RDDIVL
	stx.w WRDIVL
	lda.b #10
	sta.w WRDIVB
	tay
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	ldx.w _RDDIVL
	lda.l _RLStatNumOAMs,x
	sta.w OAMA+((<o>+0)*4)+oamsChr
	ldx.w _RDMPYL
	lda.l _RLStatNumOAMs,x
	sta.w OAMA+((<o>+1)*4)+oamsChr
	ldx.w <health>	; Get Player's Health Digits
	stx.w WRDIVL
	tya
	sta.w WRDIVB
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	ldx.w _RDMPYL
	lda.l _RLStatNumOAMs,x
	sta.w OAMA+((<o>+5)*4)+oamsChr
	ldx.w _RDDIVL
	stx.w WRDIVL
	tya
	sta.w WRDIVB
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	ldx.w _RDDIVL
	lda.l _RLStatNumOAMs,x
	sta.w OAMA+((<o>+3)*4)+oamsChr
	ldx.w _RDMPYL
	lda.l _RLStatNumOAMs,x
	sta.w OAMA+((<o>+4)*4)+oamsChr
	ldx.w <armor>	; Get Player's Armor Digits
	stx.w WRDIVL
	tya
	sta.w WRDIVB
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	ldx.w _RDMPYL
	lda.l _RLStatNumOAMs,x
	sta.w OAMA+((<o>+8)*4)+oamsChr
	ldx.w _RDDIVL
	stx.w WRDIVL
	tya
	sta.w WRDIVB
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	ldx.w _RDDIVL
	lda.l _RLStatNumOAMs,x
	sta.w OAMA+((<o>+6)*4)+oamsChr
	ldx.w _RDMPYL
	lda.l _RLStatNumOAMs,x
	sta.w OAMA+((<o>+7)*4)+oamsChr
endmacro

;
;	Deathmatch: frags <frags> (0-99) into OAMs <o>, <o>+1.  mode 'aX'.
;
	if !HUDBARS	; (split screen)
macro StatFrags(frags, o)
	ldx.w <frags>
	cpx.w #100
	bcc ?f
	ldx.w #99
?f:
	stx.w WRDIVL
	lda.b #10
	sta.w WRDIVB
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	ldx.w _RDDIVL
	lda.l _RLStatNumOAMs,x
	sta.w OAMA+((<o>+0)*4)+oamsChr
	ldx.w _RDMPYL
	lda.l _RLStatNumOAMs,x
	sta.w OAMA+((<o>+1)*4)+oamsChr
endmacro
	endif

	%section(ENGINE_RAMCODE)
;
;	* * * * * * *       UPDATE STATUS BAR       * * * * * * *
;
	; dbr ?
	; dpr 0
_RLUpdateStatusBar:
	sep #$20
	rep #$10		; mode 'aX!'
	%StatDigits(PlayerAmmo+!RLSNESGSUXVarsO, PlayerHealth+!RLSNESGSUXVarsO, PlayerArmor+!RLSNESGSUXVarsO, 23, 0)
	if !HUDBARS	; (split screen)
	%StatDigits(P2XAmmo, P2XHealth, P2XArmor, 32, StatP2DY)	; player 2
	lda.w _GameMode	; Deathmatch: the frags
	beq ._nf
	%StatFrags(FragsX+0, 0)
	%StatFrags(FragsX+2, 11)
._nf:
	endif
	lda.b #rlfStatus	; Status Built
	trb.b RLFlags
	rts

;
;	* * * * * * *       TABLE OF SPRITE NUMBERS FOR STATUS DIGITS       * * * * * * *
;
_RLStatNumOAMs:
	db lo16(((((vmNUMDEF&$1FFF)>>4)+(0*2))+$10)&$1EE)
	db lo16(((((vmNUMDEF&$1FFF)>>4)+(1*2))+$10)&$1EE)
	db lo16(((((vmNUMDEF&$1FFF)>>4)+(2*2))+$10)&$1EE)
	db lo16(((((vmNUMDEF&$1FFF)>>4)+(3*2))+$10)&$1EE)
	db lo16(((((vmNUMDEF&$1FFF)>>4)+(4*2))+$10)&$1EE)
	db lo16(((((vmNUMDEF&$1FFF)>>4)+(5*2))+$10)&$1EE)
	db lo16(((((vmNUMDEF&$1FFF)>>4)+(6*2))+$10)&$1EE)
	db lo16(((((vmNUMDEF&$1FFF)>>4)+(7*2))+$10)&$1EE)
	db lo16(((((vmNUMDEF&$1FFF)>>4)+(8*2))+$10)&$1EE)
	db lo16(((((vmNUMDEF&$1FFF)>>4)+(9*2))+$10)&$1EE)



	%section(ENGINE_GSUCODE)
	arch superfx

;
;	* * * * * * *       ADD TO HEALTH SCORE       * * * * * * *
;
;	Add VALUE to HEALTH SCORE
;
;	R4	= Health to Add
;	R11     = Return Address
;
_RLAddHealth:
	if useMULTIPLAYER == 0
	lm r0,(PlayerObject+rloHealth&$FFFF)	; Get Player's Health
	endif
	if useMULTIPLAYER != 0
	ibt r0,#rloHealth	; Get Player's Health
	lms r1,(MPPlayerObject&$FFFF)
;	with	r0
	add r1
;	to	r0
	ldw (r0)
	endif
;	with	r0
	add r4
	iwt r1,#(200+1)
;	from	r0
	cmp r1
	blt _RAHH200
	moves r0,r1
_RAHH200:
	bra _RLCalcFaceAnim	; ReCalculate Face Animation
;	from	r0
	sbk

;
;	* * * * * * *       SUBTRACT FROM HEALTH SCORE       * * * * * * *
;
;	Subtract VALUE from HEALTH SCORE
;
;	R4	= Health to Subtract
;	R11     = Return Address
;
_RLSubHealth:
	if useMULTIPLAYER == 0
	lm r0,(PlayerObject+rloHealth&$FFFF)	; Get Player's Health
	endif
	if useMULTIPLAYER != 0
	ibt r0,#rloHealth	; Get Player's Health
	lms r1,(MPPlayerObject&$FFFF)
;	with	r0
	add r1
;	to	r0
	ldw (r0)
	endif
;	with	r0
	sub r4
	bpl _RSHH200
	nop
;	with	r0
	sub r0
_RSHH200:
;	from	r0
	sbk
;
;	* * * * * * *       DETERMINE FACE ANIMATION       * * * * * * *
;
;	!!!   DANGER!!!   FALLS THROUGH FROM ABOVE!!!
;
_RLCalcFaceAnim:
;
;	>>>   FACEANIM FOR INVULNERABLE   <<<
;
	iwt r4,#lo16(_FacesInvulnerableList)	; Use Invulnerable Animation
	lms r0,(InvulnerableCount&$FFFF)	; Does Player have Invulnerable?
	dec r0
	bpl _RCFA800	; Yes!
	nop
;
;	>>>   FACEANIM BASED ON HEALTH   <<<
;
	if useMULTIPLAYER == 0
	lm r0,(PlayerObject+rloHealth&$FFFF)	; Get Player's Health
	endif
	if useMULTIPLAYER != 0
	ibt r0,#rloHealth	; Get Player's Health
	lms r1,(MPPlayerObject&$FFFF)
;	with	r0
	add r1
;	to	r0
	ldw (r0)
	endif
;	with	r0				; /16
	lsr
;	with	r0
	lsr
;	with	r0
	lsr
;	with	r0
	lsr
	ibt r1,#5
;	from	r0				; Health >= 80?
	cmp r1
	iwt r4,#lo16(_FacesNormalList)	; Base of FacesNormalList
	bge _RCFA200
	from r1	; Get FaceList Offset (0-4)
;	to	r0
	sub r0
	ibt r1,#(_FacesNormalList0-_FacesNormalList)
;	with	r0
	umult r1
	with r4
	add r0
_RCFA200:
;
;	>>>   CHECK IF PLAYER IS NOW DEAD   <<<
;
	if useMULTIPLAYER == 0
	lm r0,(PlayerObject+rloHealth&$FFFF)	; Get Player's Health
	endif
	if useMULTIPLAYER != 0
	ibt r0,#rloHealth	; Get Player's Health
	lms r1,(MPPlayerObject&$FFFF)
;	with	r0
	add r1
;	to	r0
	ldw (r0)
	endif
	moves r0,r0
	bne _RCFA300
;	with	r0				; Player is NOT Dead
	sub r0
	inc r0	; Player IS Dead!
;
;	>>>   FACEANIM FOR DEAD PLAYER   <<<
;
	iwt r4,#lo16(_FacesDeadList)
_RCFA300:
	sms (PlayerDead&$FFFF),r0
;
_RCFA800:
	lms r1,(PlayerFaceAnim0&$FFFF)	; Already using correct FaceAnim?
	from r4	; @CMP@
;	to	r0
	sub r1
	beq _RCFA900	; Yes, don't restart it!
	nop
	sms (PlayerFaceAnim0&$FFFF),r4	; Update FaceAnims
	sms (PlayerFaceAnim&$FFFF),r4
	ibt r0,#1	; Force FaceAnim Update Immediately!
	sms (PlayerFaceCount&$FFFF),r0
_RCFA900:
	jmp r11	; Return to Caller
	nop


;
;	* * * * * * *       ANIMATE PLAYER FACE       * * * * * * *
;
_RLAnimFace:
	lms r1,(FPSCount+!RLGSUSNESXVarsO&$FFFF)
	lms r0,(PlayerFaceCount&$FFFF)	; #Ticks for Current Face
;	with	r0
	sub r1
	dec r0
	bmi _RAF400	; Change Face
	inc r0	; Current Face Still Valid
_RAF100:
	jmp r11
	sbk
_RAF400:
	ibt r0,#bank(_FacesGetItemList)	; Base Address of FaceAnims
	romb
	lms r14,(PlayerFaceAnim&$FFFF)	; Pointer to FaceAnim
	getb	; Get next FaceNumber
	inc r14
;	with	r0
	sex
	bpl _RAF500	; Not done yet
	nop
	lms r14,(PlayerFaceAnim0&$FFFF)	; Done -- Return to "Normal"
	sms (PlayerFaceAnim&$FFFF),r14
	getb	; Get First Face
	inc r14
_RAF500:
	sms (PlayerFace&$FFFF),r0	; Save new Face
	getb	; Get #Ticks for Face
	sms (PlayerFaceCount&$FFFF),r0	; Save new Count
	inc r14
	sms (PlayerFaceAnim&$FFFF),r14	; Save Updated AnimPointer
_RAF800:
	jmp r11	; Return to Caller
	nop


;
;	* * * * * * *       LIST OF ANIMATION FOR INVULNERABLE       * * * * * * *
;
_FacesInvulnerableList:
	db (1*2),10,-1	; Invulnerable
;
;	* * * * * * *       LIST OF ANIMATION FOR GETTING ITEM       * * * * * * *
;
_FacesGetItemList:
	db (7*2),10,-1	; Get at 81%-100%
	db (8*2),10,-1	; Get at 61%-80%
	db (9*2),10,-1	; Get at 41%-60%
	db (10*2),10,-1	; Get at 21%-40%
	db (11*2),10,-1	; Get at  1%-20%
;
;	* * * * * * *       LIST OF ANIMATION FOR GETTING "GOOD" ITEM       * * * * * * *
;
_FacesGetItem2List:
	db (2*2),10,-1	; Get at 81%-100%
	db (3*2),10,-1	; Get at 61%-80%
	db (4*2),10,-1	; Get at 41%-60%
	db (5*2),10,-1	; Get at 21%-40%
	db (6*2),10,-1	; Get at  1%-20%
;
;	* * * * * * *       LIST OF ANIMATION FOR GETTING HIT       * * * * * * *
;
_FacesHitList:
	db (12*2),10,-1	; Hit at 81%-100%
	db (13*2),10,-1	; Hit at 61%-80%
	db (14*2),10,-1	; Hit at 41%-60%
	db (15*2),10,-1	; Hit at 21%-40%
	db (16*2),10,-1	; Hit at  1%-20%
;
;	* * * * * * *       LIST OF ANIMATION FOR NORMAL       * * * * * * *
;
_FacesNormalList:
	db (18*2),15,(17*2),20,(18*2),20,(19*2),20,(18*2),20,(17*2),25,(18*2),9,(17*2),20
	db (18*2),20,(19*2),15,(18*2),20,(17*2),15,(18*2),25,(19*2),20,(18*2),9,(19*2),25,-1
_FacesNormalList0:
	db (21*2),15,(20*2),20,(21*2),20,(22*2),20,(21*2),20,(20*2),25,(21*2),9,(20*2),20
	db (21*2),20,(22*2),15,(21*2),20,(20*2),15,(21*2),25,(22*2),20,(21*2),9,(22*2),25,-1
;
	db (24*2),15,(23*2),20,(24*2),20,(25*2),20,(24*2),20,(23*2),25,(24*2),9,(23*2),20
	db (24*2),20,(25*2),15,(24*2),20,(23*2),15,(24*2),25,(25*2),20,(24*2),9,(25*2),25,-1
;
	db (27*2),15,(26*2),20,(27*2),20,(28*2),20,(27*2),20,(26*2),25,(27*2),9,(26*2),20
	db (27*2),20,(28*2),15,(27*2),20,(26*2),15,(27*2),25,(28*2),20,(27*2),9,(28*2),25,-1
;
	db (30*2),15,(29*2),20,(30*2),20,(31*2),20,(30*2),20,(29*2),25,(30*2),9,(29*2),20
	db (30*2),20,(31*2),15,(30*2),20,(29*2),15,(30*2),25,(31*2),20,(30*2),9,(31*2),25,-1
;
	db (30*2),15,(29*2),20,(30*2),20,(31*2),20,(30*2),20,(29*2),25,(30*2),9,(29*2),20
	db (30*2),20,(31*2),15,(30*2),20,(29*2),15,(30*2),25,(31*2),20,(30*2),9,(31*2),25,-1
_FacesDeadList:
	db (0*2),1,-1	; Dead


;
;	* * * * * * *       STATUS BAR DATA       * * * * * * *
;
	%section(RL_STATUSBAR_DATA)
RLStatusBarDef:
	if !HUDBARS	; (split screen)
	incbin "data/RLDATA/COMP/Status2P.def0"	; a bar: RLStatCharX x RLHudCharY characters, its lines 0-11 (tools/hudnums.py)
RLStatusBarDMDef:	; the deathmatch's (tools/hudnums.py)
	incbin "data/RLDATA/COMP/StatusDM.def0"
RLHudIconsDef:	; the icons (tools/hudnums.py)
	incbin "data/RLDATA/COMP/HudIcons.def0"
;
;	BG2's map after the views' rows, to the end of its 32 x 32: an empty
;	row, a bar's RLHudCharY rows (the picture's characters one after the
;	other, priority; past its width its first: never shown, the window ends
;	with the picture), then empty rows (over view 1 in the upper half of the
;	picture; the last two are BG1's first map's rows under player 1's bar: no
;	priority).  Both players' bars are these rows (rlinit.asm, rlirq.asm).
;
RLStatusBarMap:
	!__sbr #= RLViewsCharY
	while !__sbr < 32
		if !__sbr == RLBarRow
RLStatusBarRows:	; (the bar's rows: the menus' map has a copy, rlmenus.asm)
		endif
		!__sbc #= 0
		while !__sbc < 32
			if !__sbr < RLBarRow || !__sbr >= RLBarRow+RLHudCharY
				dw RLBlankChr2
			elseif !__sbc < RLStatCharX
				dw ((vmSTATDEF-vmCHR2)/(32/2))+$2000+((!__sbr-RLBarRow)*RLStatCharX)+!__sbc
			else
				dw ((vmSTATDEF-vmCHR2)/(32/2))+$2000
			endif
			!__sbc #= !__sbc+1
		endwhile
		!__sbr #= !__sbr+1
	endwhile
RLStatusBarMapE:
	assert RLStatusBarMapE-RLStatusBarMap == RLStatMapRows*32*2, "RLStatusBarMap: BG2's rows in VRAM"
	else	; (one player)
;	The 4-colour background: tools/statusbar.py from tools/hud/StatusBar4.png
	incbin "build/gen/STATUS4.DEF0"
;
;	BG2's map at the status bar, RLStatCharY rows of 32: each place's character of
;	the picture (places with the same pixels share one; + flips), palette RLStatPal,
;	priority; past the picture's width its first place's character (never shown:
;	the window ends with the picture).
;
RLStatusBarMap:
RLStatusBarRows:
	!__sbr #= 0
	while !__sbr < RLHudCharY
		!__sbc #= 0
		while !__sbc < 32
			if !__sbc < RLStatCharX
				dw RLStatChr+$2000+(RLStatPal<<10)+readfile2("build/gen/STATUS4.MAP", 2+(((!__sbr*RLStatCharX)+!__sbc)*2))
			else
				dw RLStatChr+$2000+(RLStatPal<<10)
			endif
			!__sbc #= !__sbc+1
		endwhile
		!__sbr #= !__sbr+1
	endwhile
RLStatusBarMapE:
	endif


;
;	* * * * * * *       STATUS BAR NUMBERS DATA       * * * * * * *
;
	%section(RL_STATUSNUM_DATA)
RLStatNumDef:
	if !HUDBARS	; (split screen) the intermission's digits (tools/hudnums.py)
	incbin "data/RLDATA/COMP/StatNum2P.def0"
	else	; (one player)
	incbin "data/RLDATA/COMP/StatNum.def0"
	endif

;
;	* * * * * * *       STATUS BAR FACES DATA       * * * * * * *
;
	%section(RL_STATUSFACES_DATA)
RLStatFacesDef:
	incbin "data/RLDATA/COMP/StatFaces.def0"

;
;	* * * * * * *       STATUS BAR KEYS DATA       * * * * * * *
;
	%section(RL_STATUSKEYS_DATA)
RLStatKeysDef:
	incbin "data/RLDATA/COMP/StatKeys.def0"

;
;	* * * * * * *       STATUS BAR ARMS DATA       * * * * * * *
;
	%section(RL_STATUSARMS_DATA)
RLStatArmsDef:
	if !RLDOOM2MONSTERS != 0	; (DOOM II) with the Super Shotgun's picture (tools/hudarms.py)
	if !HUDBARS	; (split screen) in the bars' 12 lines (tools/hudnums.py)
	incbin "build/gen/STATARMS2P.DEF0"
	else	; (one player)
	incbin "build/gen/STATARMS.DEF0"
	endif
	else
	if !HUDBARS	; (split screen) in the bars' 12 lines (tools/hudnums.py)
	incbin "data/RLDATA/COMP/StatArms2P.def0"
	else	; (one player)
	incbin "data/RLDATA/COMP/StatArms.def0"
	endif
	endif
