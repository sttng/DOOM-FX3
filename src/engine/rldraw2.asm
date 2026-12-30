	arch 65816
;**********************************************************************
;*                                                                    *
;*                   P R O J E C T :   REALITY_ENGINE                 *
;*                                                                    *
;*                   ENGINE DRAW MISCELLANEOUS MODULE                 *
;*                                                                    *
;**********************************************************************

	incsrc "src/include/rage.inc"
	incsrc "src/include/rle.inc"

	; public _RLDrawMiscA
	; public _RLDrawMiscB
	; public _RLDrawMiscC


	%section(ENGINE_GSUCODE)
	arch superfx

;
;	r3 = the view's player's messages: MsgDataA/B/C, MsgCount (split
;	screen: player 2's in P2SaveH).  Uses r0.
;
	macro msgptr()
	if !TWOPLAYERS	; (split screen)
	lm r0,(ViewNo&$FFFF)
	iwt r3,#lo16(MsgDataA)
	dec r0
	bmi ?p1
	nop
	iwt r3,#lo16(P2SaveH)
?p1:
	else	; (one player)
	iwt r3,#lo16(MsgDataA)
	endif
	endmacro

;
;	* * * * * * *       REALITY_ENGINE DRAW MISCELLANEOUS A       * * * * * * *
;

;	align	16,(_RLDrawMiscA-_RLDrawMiscAAlign)&$0f
_RLDrawMiscA:
;
;	>>>   HANDLE MESSAGES   <<<
;
	%msgptr()
	ibt r0,#6	; Any Message to Display?
	add r3
	ldw (r0)
	dec r0
	bmi _RLDMA200	; No
	nop
	ibt r1,#((RLViewPixX/3)*0)
	ibt r2,#0
	to r12	; MsgDataA
	ldw (r3)
	link #4
	iwt r15,#lo16(_RLText)
	nop
_RLDMA200:
	if !FXWEAPON	; (split screen)
	iwt r3,#0	; The weapon's part in this third
	iwt r11,#lo16(_RLDMA250)	; (in its own bank: by LJMP)
	iwt r0,#lo16(_RLDrawWeapon)
	ibt r8,#bank(_RLDrawWeapon)
	ljmp r8
	nop
_RLDMA250:
	endif
	ibt r1,#0	; Flush Pixel Cache
	ibt r2,#0
	rpix
	if !DEBUG != 0
	ibt r0,#0	; NO ERROR!
	sm (GSUERROR&$FFFF),r0
	endif
	stop
	nop


;
;	* * * * * * *       REALITY_ENGINE DRAW MISCELLANEOUS B       * * * * * * *
;
_RLDrawMiscB:
;
;	>>>   HANDLE MESSAGES   <<<
;
	%msgptr()
	ibt r0,#6	; Any Message to Display?
	add r3
	ldw (r0)
	dec r0
	bmi _RLDMB200	; No
	nop
	iwt r1,#((RLViewPixX/3)*0)
	ibt r2,#0
	ibt r0,#2	; MsgDataB
	add r3
	to r12
	ldw (r0)
	link #4
	iwt r15,#lo16(_RLText)
	nop
_RLDMB200:
;
;	>>>   HANDLE FACES   <<<
;
	link #4
	iwt r15,#lo16(_RLAnimFace)
	nop
	if !FXWEAPON	; (split screen)
	iwt r3,#(RLViewPixX/3)	; The weapon's part in this third
	iwt r11,#lo16(_RLDMB250)	; (in its own bank: by LJMP)
	iwt r0,#lo16(_RLDrawWeapon)
	ibt r8,#bank(_RLDrawWeapon)
	ljmp r8
	nop
_RLDMB250:
	endif
	ibt r1,#0	; Flush Pixel Cache
	ibt r2,#0
	rpix
	if !DEBUG != 0
	ibt r0,#0	; NO ERROR!
	sm (GSUERROR&$FFFF),r0
	endif
	stop
	nop


;
;	* * * * * * *       REALITY_ENGINE DRAW MISCELLANEOUS C       * * * * * * *
;
_RLDrawMiscC:
;
;	>>>   HANDLE MESSAGES   <<<
;
	%msgptr()
	ibt r0,#6	; Any Message to Display?
	to r4
	add r3
	ldw (r4)
	dec r0
	bmi _RLDMC200	; No
	inc r0
	lms r2,(FPSCount+!RLGSUSNESXVarsO&$FFFF)	; #VBlanks
;	with	r0				; Update Counter (split screen: each player's, once a frame)
	sub r2
	bpl _RLDMC120	; Not Finished
	nop
;	with	r0				; Finished
	sub r0
_RLDMC120:
	stw (r4)	; Save Updated Counter
;
	iwt r1,#((RLViewPixX/3)*0)
	ibt r2,#0
	ibt r0,#4	; MsgDataC
	add r3
	to r12
	ldw (r0)
	link #4
	iwt r15,#lo16(_RLText)
	nop
_RLDMC200:
	if !FXWEAPON	; (split screen)
	iwt r3,#(2*(RLViewPixX/3))	; The weapon's part in this third
	iwt r11,#lo16(_RLDMC250)	; (in its own bank: by LJMP)
	iwt r0,#lo16(_RLDrawWeapon)
	ibt r8,#bank(_RLDrawWeapon)
	ljmp r8
	nop
_RLDMC250:
	endif
	ibt r1,#0	; Flush Pixel Cache
	ibt r2,#0
	rpix
	if !DEBUG != 0
	ibt r0,#0	; NO ERROR!
	sm (GSUERROR&$FFFF),r0
	endif
	stop
	nop
