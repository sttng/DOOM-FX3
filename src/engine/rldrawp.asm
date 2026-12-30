	arch 65816
;**********************************************************************
;*                                                                    *
;*                   P R O J E C T :   REALITY_ENGINE                 *
;*                                                                    *
;*                   (SPLIT SCREEN) DRAW THE WEAPON                   *
;*                                                                    *
;**********************************************************************

	incsrc "src/include/rage.inc"
	incsrc "src/include/rle.inc"

	%section(ENGINE_GSUCODE2)	; (bank 0 is full; reached by LJMP)
	arch superfx
;
;	* * * * * * *       DRAW THE WEAPON       * * * * * * *
;
;	The view's player's weapon (ViewNo: player 1's variables, or player 2's
;	in P2Save) at half size from PSPRData, its part in this third:
;	r3 = the third's first column (0, 72, 144); r11 = return.  The frame's
;	images (rlweapons.asm WeaponFrameLists: the first one on top) are drawn
;	from the last.  Uses r0-r14; ROMBR.
;
_RLDrawWeapon:
	sm (DWRet&$FFFF),r11
	sm (DWThird&$FFFF),r3
	lm r0,(ViewAutoMap&$FFFF)	; (AutoMap (1): no weapon)
	dec r0
	bne ._map
	nop
	iwt r15,#lo16(_RLDrawWeaponRet)
	nop
._map:
	lm r0,(ViewNo&$FFFF)
	dec r0
	bmi ._p1
	nop
	lm r4,(P2SaveD+0&$FFFF)	; Player 2: WeaponType
	lm r5,(P2SaveD+2&$FFFF)	; WeaponFrame
	lm r6,(P2SaveB+WeaponXOffset-WeaponData&$FFFF)
	lm r7,(P2SaveB+WeaponYOffset-WeaponData&$FFFF)
	bra ._go
	nop
._p1:
	lms r4,(WeaponType&$FFFF)
	lms r5,(WeaponFrame&$FFFF)
	lms r6,(WeaponXOffset&$FFFF)
	lms r7,(WeaponYOffset&$FFFF)
._go:
	moves r4,r4	; (no weapon)
	bpl ._w
	nop
	iwt r15,#lo16(_RLDrawWeaponRet)
	nop
._w:
	sm (DWType&$FFFF),r4
	with r6	; Half the offsets (half-size weapons)
	asr
	sm (DWSwayX&$FFFF),r6
	with r7
	asr
	sm (DWSwayY&$FFFF),r7
;
;	>>>   THE FRAME'S IMAGES   <<<
;
	ibt r0,#(_WeaponFrameListsTable>>16)
	romb
	iwt r14,#lo16(_WeaponFrameListsTable)
	with r14
	add r4
	getb
	inc r14
	getbh
	iwt r1,#lo16(_WeaponFrameLists)
	to r14
	add r1
	with r5	; Frame# (WeaponFrame = 4 * frame)
	lsr
	with r5
	lsr
._skip:
	dec r5	; Skip the frames before it
	bmi ._found
	nop
._sk2:
	getb
	inc r14
	getbh
	inc r14
	inc r0	; -1 ends a frame
	bne ._sk2
	nop
	bra ._skip
	nop
._found:
	getb	; First image
	inc r14
	getbh
	inc r14
	move r9,r0
	getb	; Second image (or -1)
	inc r14
	getbh
	move r8,r0
	inc r0
	beq ._one
	nop
	sm (DWImg2&$FFFF),r9	; (the first one, kept)
	move r0,r8	; The second one first (under the first)
	link #4
	iwt r15,#lo16(_RLDWImage)
	nop
	lm r9,(DWImg2&$FFFF)
._one:
	move r0,r9
	link #4
	iwt r15,#lo16(_RLDWImage)
	nop
_RLDrawWeaponRet:
	lm r0,(DWRet&$FFFF)	; (back to bank 0)
	ibt r8,#bank(_RLDrawMiscA)
	ljmp r8
	nop

;
;	r0 = 4 * image# (of weapon DWType); r11 = return.  Uses r0-r10, r12-r14.
;
_RLDWImage:
	move r10,r11
	lsr	; Image# * 2
	move r8,r0
	ibt r0,#bank(PSPRData)
	romb
	lm r4,(DWType&$FFFF)
	iwt r14,#lo16(PSPRData)	; The weapon's image table
	with r14
	add r4
	getb
	inc r14
	getbh
	iwt r1,#lo16(PSPRData)
	add r1
	to r14
	add r8	; Its image's offset
	getb
	inc r14
	getbh
	to r14
	add r1	; The image: width, height, x, y, rows
	to r4	; r4 = width
	getb
	inc r14
	to r3	; r3 = height
	getb
	inc r14
	getb	; x
	inc r14
	sex
	iwt r1,#(RLViewPixX/2)
	add r1
	lm r1,(DWSwayX&$FFFF)
	add r1
	lm r1,(DWThird&$FFFF)
	sub r1
	move r1,r0	; r1 = X0 (in this third)
	getb	; y
	inc r14
	sex
	iwt r2,#RLViewPixY
	add r2
	lm r2,(DWSwayY&$FFFF)
	to r2	; r2 = Y0
	add r2
;
;	>>>   COLUMNS IN THIS THIRD: r5 = first, r9 = count   <<<
;
	ibt r5,#0	; First: max(0, -X0)
	moves r1,r1
	bpl ._c1
	nop
	from r1
	to r5
	not
	inc r5
._c1:
	iwt r0,#(RLViewPixX/3)	; End: min(width, 72 - X0)
	sub r1
	move r8,r4
	from r4
	cmp r0
	blt ._c2
	nop
	move r8,r0
._c2:
	from r8	; Count = end - first
	to r9
	sub r5
	beq ._done
	nop
	bmi ._done
	nop
	from r1	; r6 = plot X of the first column
	to r6
	add r5
	from r14	; r7 = first row, first column
	to r7
	add r5
;
;	>>>   ROWS   <<<
;
._row:
	moves r2,r2	; Above the view?
	bmi ._next
	nop
	iwt r0,#RLViewPixY	; Below it?
	from r2
	cmp r0
	bge ._done
	nop
	move r14,r7
	move r1,r6
	move r12,r9
	move r13,r15
	getc	; (transparency on: colour 0 is not plotted)
	inc r14
	loop
	plot
._next:
	with r7	; Next row
	add r4
	dec r3
	bne ._row
	inc r2
._done:
	jmp r10
	nop
