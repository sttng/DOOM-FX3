includeonce
;**********************************************************************
;*                                                                    *
;*                   P R O J E C T :   REALITY_ENGINE                 *
;*                                                                    *
;*                                STATUS BAR STRUCTURE DEFINITIONS    *
;*                                                                    *
;**********************************************************************


;
;	* * * * * * *       STATUS BAR DEFINITIONS       * * * * * * *
;
;	>>>   FACE DEFINITIONS   <<<
;
	StatFacesX = 8	; #Faces per Line in Imagery
	StatFacePixX = 24	; X Pixels Wide
	StatFacePixY = 32	; Y Pixels Tall
	StatFaceCharX = StatFacePixX/8	; X Characters Wide
	StatFaceCharY = StatFacePixY/8	; Y Characters Tall
	StatFacePosX = RLStatStartPixX+103	; X Coordinate of Face
	StatFacePosY = RLStatStartPixY+0	; Y Coordinate of Face
;
;	>>>   STATNUM DEFINITIONS   <<<
;
	StatNumsX = 10	; #Digits per Line in Imagery
	StatNumPixX = 16	; X Pixels Wide
	StatNumPixY = 16	; Y Pixels Tall
	StatNumCharX = StatNumPixX/8	; X Characters Wide
	StatNumCharY = StatNumPixY/8	; Y Characters Tall
;
	if !HUDBARS	; (split screen)
;
;	A bar shows 12 lines (RLHudCut: player 1's from RLHud1PixY+RLHudCut,
;	player 2's StatP2DY lower): an icon, then the number, in each field
;	(tools/hudnums.py: the fields' X).  The digits are the intermission's
;	(9 pixels wide, 11 tall, the bar's lines 1-11), 10 pixels apart; the
;	icons (16x16 sprites, their rows 1-11) and the weapon (rows 1-11) as
;	well.
;
	StatDigitX0 = 0	; X of the first digit in a number (from its Pos X)
	StatDigitDX = 10	; X from one digit to the next
	StatHudY = RLHud1PixY+RLHudCut	; OAM Y of player 1's bar (its line 0 next)
	StatP2DY = RLHud2PixY-RLHud1PixY-RLHudCut	; Player 2's bar: this far lower
;
	StatAmmoPosX = RLStatStartPixX+12	; The numbers' first digits
	StatAmmoPosY = StatHudY
	StatHealthPosX = RLStatStartPixX+62
	StatHealthPosY = StatHudY
	StatArmorPosX = RLStatStartPixX+186
	StatArmorPosY = StatHudY
;
	StatIconAmmoX = RLStatStartPixX+2	; The icons (hudnums.py ICONS: their places'
	StatIconHealthX = RLStatStartPixX+44	;  widths 9, 16, 16, 13)
	StatIconArmorX = RLStatStartPixX+168
	StatIconFragsX = RLStatStartPixX+131
	StatIconChr = (vmHUDICONS-vmSPR)/(32/2)	; their characters: icon k's 16x16 at +2k
;
;	>>>   KEYS DEFINITIONS   <<<
;
	StatKeyRPosX = RLStatStartPixX+133	; X Coordinate of Red Key
	StatKeyRPosY = StatHudY+2	; Y Coordinate of Red Key
	StatKeyYPosX = RLStatStartPixX+145	; X Coordinate of Yellow Key
	StatKeyYPosY = StatHudY+2	; Y Coordinate of Yellow Key
	StatKeyBPosX = RLStatStartPixX+156	; X Coordinate of Blue Key
	StatKeyBPosY = StatHudY+2	; Y Coordinate of Blue Key
;
;	>>>   ARMS DEFINITIONS   <<<
;
	StatArmsPosX = RLStatStartPixX+95	; The current weapon (32 pixels wide) in the box (95-127)
	StatArmsPosY = StatHudY	;  (StatArms2P.def0: its rows 1-11)
;
;	>>>   FRAGS DEFINITIONS   <<<
;
;	Deathmatch: the skull and 2 digits in the keys' panel (OAMs 0-2, 11-13)
;
	StatFragsPosX = RLStatStartPixX+146
	StatFragsPosY = StatHudY
	else	; (one player)
;
;	>>>   AMMO STATNUM DEFINITIONS   <<<
;
	StatAmmoPosX = RLStatStartPixX+2	; X Coordinate of Ammo
	StatAmmoPosY = RLStatStartPixY+3	; Y Offset of Ammo
;
;	>>>   HEALTH STATNUM DEFINITIONS   <<<
;
	StatHealthPosX = RLStatStartPixX+52	; X Coordinate of Health
	StatHealthPosY = RLStatStartPixY+3	; Y Offset of Health
;
;	>>>   ARMOR STATNUM DEFINITIONS   <<<
;
	StatArmorPosX = RLStatStartPixX+168	; X Coordinate of Armor
	StatArmorPosY = RLStatStartPixY+3	; Y Offset of Armor
;
;	>>>   KEYS DEFINITIONS   <<<
;
	StatKeyRPosX = RLStatStartPixX+133	; X Coordinate of Red Key
	StatKeyRPosY = RLStatStartPixY+2	; Y Coordinate of Red Key
	StatKeyYPosX = RLStatStartPixX+145	; X Coordinate of Yellow Key
	StatKeyYPosY = RLStatStartPixY+2	; Y Coordinate of Yellow Key
	StatKeyBPosX = RLStatStartPixX+156	; X Coordinate of Blue Key
	StatKeyBPosY = RLStatStartPixY+2	; Y Coordinate of Blue Key
;
;	>>>   ARMS DEFINITIONS   <<<
;
	StatArmsPosX = RLStatStartPixX+133	; X Coordinate of Arms
	StatArmsPosY = RLStatStartPixY+14	; Y Coordinate of Arms
	endif
