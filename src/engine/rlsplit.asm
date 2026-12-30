	arch 65816
;**********************************************************************
;*                                                                    *
;*                   P R O J E C T :   REALITY_ENGINE                 *
;*                                                                    *
;*                (SPLIT SCREEN) VIEW 2 AND THE PLAYERS               *
;*                                                                    *
;**********************************************************************

	incsrc "src/include/rage.inc"
	incsrc "src/include/rle.inc"
	incsrc "src/include/gsumac.inc"


	%section(ENGINE_GSUCODE)
	arch superfx

;
;	* * * * * * *       VIEW 2       * * * * * * *
;
;	The second view of the frame: GSU phase View2, after view 1's thirds.
;	Player 2's object; its eye height and light adjustment are in P2Save
;	(player 1 is "the player" outside player 2's turn).
;
_RLView2:
	ibt r0,#1	; View 2
	sm (ViewNo&$FFFF),r0
	lms r0,(VObjListStart&$FFFF)	; View 1's visible objects (player 1's auto-aim)
	sm (VObjHead1&$FFFF),r0
	iwt r0,#lo16(_RLVObjList)	; view 2's pool
	sm (VObjPool&$FFFF),r0
	lm r0,(P2SaveD+10&$FFFF)	; player 2's automap (AutoMapMode-WeaponType = 10)
	sm (ViewAutoMap&$FFFF),r0
	lm r0,(P2SaveA+InvulnerableCount-PlayerJoyOld&$FFFF)	;  and invulnerability
	sm (ViewInvul&$FFFF),r0
	iwt r2,#lo16(PlayerObject2)
	ibt r3,#0	; (no turn)
	lm r4,(P2SaveA+PlayerHeight-PlayerJoyOld&$FFFF)
	link #4
	iwt r15,#lo16(_RLSetView)	; (rlmisc2.asm)
	nop
	lm r0,(P2SaveA+LightGoggles-PlayerJoyOld&$FFFF)	; Light Goggles?
	dec r0
	bmi ._1	; No
	nop
	ibt r0,#$FF	; YES!  Everything's Bright!
	bra ._2
	nop
._1:
	iwt r0,#lo16(P2SaveB+(WeaponLight-WeaponData))	; Weapon Light Adjustment
	ldb (r0)
._2:
	ibt r1,#lo16(LightAdjust)	; Save Light Adjustment
	assert (lo16(LightAdjust))&$FFFF < $80 || (lo16(LightAdjust))&$FFFF >= $FF80, "ibt: value does not fit a signed byte"
	stb (r1)
	if usePATCH == 0
	iwt r0,#lo16(_RLBuildBSP)	; BUILD BSP TREE
	endif
	if usePATCH != 0
	lms r0,(PTRLBuildBSP&$FFFF)	; BUILD BSP TREE
	endif
	ibt r8,#bank(_RLBuildBSP)
	if !PROFILE == 0
	ljmp r8
	endif
	if !PROFILE != 0
	stop
	endif
	nop

;
;	* * * * * * *       PLAYER 2'S TURN       * * * * * * *
;
;	Reached from the weapons (PTRLDoSectors) after each player: after
;	player 1, player 2 becomes "the player" (_RLSwapPlayers, MPPlayerObject)
;	and the player and weapons code runs again; after player 2, player 1 is
;	the player again and the frame goes on with the sectors.
;
_RLPlayerPass:
	lm r0,(PlayerPassNo&$FFFF)
	dec r0
	bpl ._2	; Player 2 done
	nop
	ibt r0,#1	; Player 1 done: player 2's turn
	sm (PlayerPassNo&$FFFF),r0
	link #4
	iwt r15,#lo16(_RLSwapPlayers)
	nop
	iwt r0,#lo16(PlayerObject2)
	sms (MPPlayerObject&$FFFF),r0
	lms r0,(PTRLPlayer&$FFFF)	; HANDLE PLAYER (2)
	ibt r8,#bank(_RLPlayer)
	ljmp r8
	nop
._2:
	lm r0,(PlayerObject2+rloHealth&$FFFF)	; Player 2's health (its status bar)
	sms (PlayerHealth&$FFFF),r0
	sub r0	; Player 1 again
	sm (PlayerPassNo&$FFFF),r0
	sm (DmgSrc&$FFFF),r0	; (no player's damage outside the players' turns)
	link #4
	iwt r15,#lo16(_RLSwapPlayers)
	nop
	iwt r0,#lo16(PlayerObject)
	sms (MPPlayerObject&$FFFF),r0
;
;	(co-op) The keys are the players' keys together (a key a player picks
;	up is gone from the level), and the monsters look for player 1 and
;	player 2 in turn.
;
	iwt r1,#lo16(PlayerKeys)
	to r2
	ldb (r1)
	iwt r3,#lo16(P2SaveC+PlayerKeys-PlayerAmmo)
	ldb (r3)
	or r2
	stb (r1)
	stb (r3)
	lms r0,(MPEnemyTarget&$FFFF)
	iwt r1,#lo16(PlayerObject)
	sub r1
	bne ._t
	nop
	iwt r1,#lo16(PlayerObject2)
._t:
	sms (MPEnemyTarget&$FFFF),r1
	iwt r0,#lo16(_RLDoSectors)	; HANDLE SECTORS
	ibt r8,#bank(_RLDoSectors)
	ljmp r8
	nop

;
;	* * * * * * *       EXCHANGE THE PLAYERS' VARIABLES       * * * * * * *
;
;	Swaps the engine's player variables with P2Save (_RLSwapPlayers) or
;	copies them there (_RLCopyPlayers: player 2 starts as player 1 does).
;	r11 = return.  Uses r0-r5, r7, r10, r12, r13.
;
_RLCopyPlayers:
	iwt r7,#lo16(_RLCopyRange)
	bra _RLSwapP0
	nop
_RLSwapPlayers:
	iwt r7,#lo16(_RLSwapRange)
_RLSwapP0:
	move r10,r11
	iwt r2,#lo16(P2Save)
	macro swapr(var, bytes)
	iwt r3,#lo16(<var>)
	ibt r12,#(<bytes>)/2
	link #3
	move r15,r7	; (a jump: its delay slot follows)
	nop
	endmacro
	%swapr(PlayerJoyOld, NumItems-PlayerJoyOld)
	%swapr(WeaponData, AutoMapScale-WeaponData)
	%swapr(PlayerAmmo, AutoMapMode+2-PlayerAmmo)	; (PlayerAmmo .. PlayerArms, WeaponType .. AutoMapMode)
	%swapr(InvisibleCount, 2)
	%swapr(PlayerFallV, 2)
	%swapr(PlayerJoy+!RLGSUSNESXVarsO, 6)
	%swapr(MouseTurn, 2)
	%swapr(MsgDataA, 8)
	jmp r10
	nop
	assert P2SaveB-P2SaveA == NumItems-PlayerJoyOld && P2SaveC-P2SaveB == AutoMapScale-WeaponData && P2SaveD-P2SaveC == WeaponType-PlayerAmmo && P2SaveE-P2SaveD == AutoMapMode+2-WeaponType, "P2Save: the parts' sizes changed"
	assert P2SaveEnd-P2Save == (NumItems-PlayerJoyOld)+(AutoMapScale-WeaponData)+(AutoMapMode+2-PlayerAmmo)+2+2+6+2+8, "P2Save does not match _RLSwapPlayers' ranges"
	assert ((NumItems-PlayerJoyOld)|(AutoMapScale-WeaponData)|(WeaponType-PlayerAmmo)|(AutoMapMode-WeaponType)|PlayerJoyOld|WeaponData|PlayerAmmo|WeaponType|InvisibleCount|PlayerFallV|P2Save|MouseTurn|MsgDataA|(PlayerJoy+!RLGSUSNESXVarsO))&1 == 0, "_RLSwapPlayers: odd address or size"
	assert AutoMapMode-WeaponType == 10, "_RLView2: P2SaveD+10 is AutoMapMode"
	assert MsgCount-MsgDataA == 6, "_RLSwapPlayers: MsgDataA/B/C, MsgCount in a row"
	assert (PlayerMouseX-PlayerJoy) == 2 && (PlayerMouseY-PlayerJoy) == 4, "_RLSwapPlayers: PlayerJoy, PlayerMouseX/Y in a row"
;
;	r3 = variables, r2 = save area (advanced), r12 = words; r11 = return.
;
_RLSwapRange:
	move r13,r15
	to r4
	ldw (r3)
	to r5
	ldw (r2)
	from r5
	stw (r3)
	from r4
	stw (r2)
	inc r2
	inc r2
	inc r3
	loop
	inc r3
	jmp r11
	nop
_RLCopyRange:
	move r13,r15
	to r4
	ldw (r3)
	from r4
	stw (r2)
	inc r2
	inc r2
	inc r3
	loop
	inc r3
	jmp r11
	nop

;
;	* * * * * * *       DAMAGE, THE OTHER PLAYER TOO (CO-OP)       * * * * * * *
;
;	PTRLDamageObject: r13 = the object hit, r4 = damage, r11 = return.  A
;	player whose turn it is not (a monster's attack hits "the player" =
;	player 1 outside player 2's turn; a player's shot hits the other) is
;	made "the player" for _RLDamagePlayer, then swapped back.
;
_RLDamageCoop:
	iwt r0,#lo16(_RLMObjects)	; Not an object (a VObj list
	from r13	;  gone bad)?  No damage
	cmp r0
	bcc ._bad
	nop
	iwt r0,#lo16(_RLVertexes)
	from r13
	cmp r0
	bcc ._ok
	nop
._bad:
	jmp r11
	nop
._ok:
	from r13	; A fixed object already gone?  (the other
	%add_i(rloFlags)	;  player shot it this frame: its VObj is a
	ldb (r0)	;  frame old) Neither ACTIVE nor MOVABLE:
	lsr	;  no damage
	lsr
	lsr
	lsr
	lsr
	lsr
	bne ._obj
	nop
	jmp r11
	nop
._obj:
	lms r0,(MPPlayerObject&$FFFF)	; The player whose turn it is?
	sub r13
	bne ._nown	; No
	nop
	lm r0,(GameMode&$FFFF)	; Yes: co-op, as it was
	moves r0,r0
	beq ._own
	nop
	sm (DCRet&$FFFF),r11	; Deathmatch: a frag?
	link #4
	iwt r15,#lo16(_RLDCBefore)
	nop
	link #4
	iwt r15,#lo16(_RLDamageObject0)
	nop
	link #4
	iwt r15,#lo16(_RLDCFrag)
	nop
	lm r11,(DCRet&$FFFF)
	jmp r11
	nop
._nown:
	iwt r0,#lo16(PlayerObject)
	sub r13
	beq ._other
	nop
	iwt r0,#lo16(PlayerObject2)
	sub r13
	beq ._other
	nop
._own:
	iwt r15,#lo16(_RLDamageObject0)
	nop
._other:
	sm (DCRet&$FFFF),r11
	link #4
	iwt r15,#lo16(_RLDCBefore)
	nop
	sm (DCDmg&$FFFF),r4
	sm (DCObj&$FFFF),r13
	sm (DCSave+0&$FFFF),r2
	sm (DCSave+2&$FFFF),r5
	sm (DCSave+4&$FFFF),r7
	sm (DCSave+6&$FFFF),r10
	sm (DCSave+8&$FFFF),r12
	sm (DCSave+10&$FFFF),r3	; (the shooter's sound effect: _RLFG9000)
	lms r0,(MPPlayerObject&$FFFF)
	sm (DCOld&$FFFF),r0
	link #4
	iwt r15,#lo16(_RLSwapPlayers)
	nop
	lm r0,(DCObj&$FFFF)
	sms (MPPlayerObject&$FFFF),r0
	lm r4,(DCDmg&$FFFF)
	lm r13,(DCObj&$FFFF)
	link #4
	iwt r15,#lo16(_RLDamagePlayer)
	nop
	link #4
	iwt r15,#lo16(_RLSwapPlayers)
	nop
	lm r0,(DCOld&$FFFF)
	sms (MPPlayerObject&$FFFF),r0
	lm r13,(DCObj&$FFFF)
	lm r2,(DCSave+0&$FFFF)
	lm r5,(DCSave+2&$FFFF)
	lm r7,(DCSave+4&$FFFF)
	lm r10,(DCSave+6&$FFFF)
	lm r12,(DCSave+8&$FFFF)
	lm r3,(DCSave+10&$FFFF)
	link #4	; (deathmatch) a frag?
	iwt r15,#lo16(_RLDCFrag)
	nop
	lm r11,(DCRet&$FFFF)
	jmp r11
	nop

;
;	(deathmatch) Before a player is hit: its health and DmgSrc
;	(_RLDCFrag: a frag when the other player's hit kills it).  r13 = the
;	player, r11 = return; uses r0.
;
_RLDCBefore:
	sm (DCObj&$FFFF),r13
	ibt r0,#rloHealth
	add r13
	to r0
	ldw (r0)
	sm (DCHealth&$FFFF),r0
	lm r0,(DmgSrc&$FFFF)
	sm (DCSrc&$FFFF),r0
	jmp r11
	nop
;
;	After it: deathmatch, a hit by the other player, alive before and not
;	now: the other player's frag.  r11 = return; uses r0, r1.
;
_RLDCFrag:
	lm r0,(GameMode&$FFFF)
	moves r0,r0
	beq ._r
	nop
	lm r1,(DCSrc&$FFFF)	; By a player,
	moves r1,r1
	beq ._r
	nop
	lm r0,(DCObj&$FFFF)	;  not itself?
	sub r1
	beq ._r
	nop
	lm r0,(DCHealth&$FFFF)	; Alive before?
	dec r0
	bmi ._r
	nop
	lm r1,(DCObj&$FFFF)	; Dead now?
	ibt r0,#rloHealth
	add r1
	to r0
	ldw (r0)
	dec r0
	bpl ._r
	nop
	lm r1,(DCSrc&$FFFF)
	iwt r0,#lo16(PlayerObject)	; Yes: a frag
	sub r1
	bne ._f2
	nop
	lm r0,(Frags1&$FFFF)
	inc r0
	sm (Frags1&$FFFF),r0
	jmp r11
	nop
._f2:
	lm r0,(Frags2&$FFFF)
	inc r0
	sm (Frags2&$FFFF),r0
._r:
	jmp r11
	nop

;
;	PTRLPlayer: the damage the player whose turn it is deals
;	(its shots, its punches) is its own (DmgSrc, for the frags); cleared
;	after player 2's turn (_RLPlayerPass)
;
_RLPlayerDS:
	lms r0,(MPPlayerObject&$FFFF)
	sm (DmgSrc&$FFFF),r0
	iwt r15,#lo16(_RLPlayer)
	nop
;
;	A player's projectile (rocket, plasma, BFG ball): its owner from its
;	flags (rlweapons3.asm: $04 a player's, $02 player 2's; not a TARGET: a
;	barrel's flags are another thing).  r1 = the flags; returns r0 = the
;	player object or 0.  r11 = return.
;
_RLProjOwner:
	from r1
	lsr
	lsr
	%and_i(9)	; ($20>>2)|($04>>2)
	%sub_i(1)
	bne ._n0
	nop
	from r1
	%and_i(2)
	beq ._p1
	nop
	iwt r0,#lo16(PlayerObject2)
	jmp r11
	nop
._p1:
	iwt r0,#lo16(PlayerObject)
	jmp r11
	nop
._n0:
	jmp r11
	sub r0

;
;	* * * * * * *       RESPAWN A DEAD PLAYER       * * * * * * *
;
;	The player whose turn it is (MPPlayerObject) comes back at its start
;	(PlayerStarts; deathmatch: a random deathmatch start at least 96 units
;	from the other player, when the level has them) with DOOM's new player's
;	kit: 100 health, no armor, fist and pistol, 50 bullets.  The keys stay
;	(co-op: shared).  r11 = return.
;
_RLRespawnPlayer:
	sm (RSRet&$FFFF),r11
	lm r0,(GameMode&$FFFF)	; Deathmatch with deathmatch starts?
	moves r0,r0
	beq ._coop
	nop
	lm r5,(DMStartN&$FFFF)
	moves r5,r5
	beq ._coop
	nop
	ibt r0,#bank(RandomTable)	; Yes: a random one (_RLDamageObjectMR's numbers)
	romb
	ibt r0,#lo16(RandomNumI)
	assert (lo16(RandomNumI))&$FFFF < $80, "ibt: RandomNumI"
	to r14
	ldb (r0)
	move r0,r14
	inc r0
	sbk
	getb
._mod:
	cmp r5	; (random 0-255) mod #starts
	bcc ._got
	nop
	bra ._mod
	sub r5
._got:
	move r2,r0	; r2 = index, r3 = tries left
	move r3,r5
	iwt r0,#lo16(PlayerObject)	; r6/r7 = the other player's X/Y
	lms r1,(MPPlayerObject&$FFFF)
	sub r1
	bne ._o
	nop
	iwt r1,#lo16(PlayerObject2)
	bra ._o2
	nop
._o:
	iwt r1,#lo16(PlayerObject)
._o2:
	from r1
	%add_i(rloX+2)
	to r6
	ldw (r0)
	from r1
	%add_i(rloY+2)
	to r7
	ldw (r0)
._try:
	from r2	; r4 = DMStarts + index*6
	to r4
	%umult_i(6)
	iwt r0,#lo16(DMStarts)
	with r4
	add r0
	to r0	; |X - other X| + |Y - other Y| >= 96: taken
	ldw (r4)
	sub r6
	bpl ._x
	nop
	not
	inc r0
._x:
	move r1,r0
	inc r4
	inc r4
	to r0
	ldw (r4)
	dec r4
	dec r4
	sub r7
	bpl ._y
	nop
	not
	inc r0
._y:
	add r1
	iwt r1,#96
	cmp r1
	bcs ._take
	nop
	dec r3	; Too close to the other player: the next (all tried: this one)
	beq ._take
	inc r2
	from r2
	cmp r5
	bcc ._try
	nop
	ibt r2,#0
	bra ._try
	nop
._take:
	move r0,r4
	bra ._s
	nop
._coop:
	iwt r0,#lo16(PlayerStarts)
	lms r1,(MPPlayerObject&$FFFF)
	iwt r2,#lo16(PlayerObject2)
	with r1
	sub r2
	bne ._s
	nop
	%add_i(6)
._s:
	sm (RSStart&$FFFF),r0
	lms r12,(MPPlayerObject&$FFFF)	; Out of its sector
	link #4
	iwt r15,#lo16(_RLRemSectorObject)
	nop
	lm r1,(RSStart&$FFFF)
	to r7	; X
	ldw (r1)
	inc r1
	inc r1
	to r8	; Y
	ldw (r1)
	link #4	; r6 = sector, r9 = SectorData
	iwt r15,#lo16(_RLGetXYSectorData)
	nop
	lms r12,(MPPlayerObject&$FFFF)
	lm r1,(RSStart&$FFFF)
	from r12
	to r2
	%add_i(rloX)
	sub r0	; X
	stw (r2)
	inc r2
	inc r2
	to r0
	ldw (r1)
	stw (r2)
	inc r2
	inc r2
	sub r0	; Y
	stw (r2)
	inc r2
	inc r2
	inc r1
	inc r1
	to r0
	ldw (r1)
	stw (r2)
	inc r2
	inc r2
	from r9	; Z: the floor
	%add_i(rlsdFloorHeight)
	to r3
	ldw (r0)
	from r3
	stw (r2)
	inc r2
	inc r2
	sub r0	; Velocity X, Y
	stw (r2)
	inc r2
	inc r2
	stw (r2)
	inc r2
	inc r2
	inc r1	; Angle
	inc r1
	to r0
	ldw (r1)
	stw (r2)
	inc r2
	inc r2
	from r6	; Sector
	stb (r2)
	ibt r0,#rloZ2	; Z2: the floor
	add r12
	move r2,r0
	from r3
	stw (r2)
	ibt r0,#rloHealth	; Health 100
	add r12
	move r2,r0
	ibt r0,#100
	stw (r2)
	link #4	; Into its sector
	iwt r15,#lo16(_RLAddSectorObject)
	nop
;
;	>>>   DOOM'S NEW PLAYER   <<<
;
	sub r0
	sms (PlayerDead&$FFFF),r0
	sms (PlayerDeadOld&$FFFF),r0
	sms (RadCount&$FFFF),r0
	sms (BerserkCount&$FFFF),r0
	sms (Berserk&$FFFF),r0
	sms (InvulnerableCount&$FFFF),r0
	sms (LightGoggles&$FFFF),r0
	sm (InvisibleCount&$FFFF),r0
	sms (PlayerArmor&$FFFF),r0
	sms (WeaponShells&$FFFF),r0
	sms (WeaponRockets&$FFFF),r0
	sms (WeaponCells&$FFFF),r0
	sm (PlayerFallV&$FFFF),r0
	iwt r1,#lo16(BackPack)
	stb (r1)
	ibt r0,#50
	sms (WeaponBullets&$FFFF),r0
	ibt r0,#odhPlayerEye
	sms (PlayerHeight&$FFFF),r0
	ibt r0,#-1
	sms (PlayerOnGround&$FFFF),r0
	ibt r0,#(wtbFist|wtbPistol)
	iwt r1,#lo16(PlayerArms)
	stb (r1)
	ibt r0,#wtPistol
	sm (WeaponNext&$FFFF),r0
	link #4	; Raise the pistol
	iwt r15,#lo16(_RLPickWeapon)
	nop
	link #4
	iwt r15,#lo16(_RLCalcFaceAnim)
	nop
	lm r11,(RSRet&$FFFF)
	jmp r11
	nop

;
;	* * * * * * *       A PLAYER'S IMAGE       * * * * * * *
;
;	The marine seen by the other player: DOOM's PLAY sprites as the
;	ImageList has them (images 0-25: poses A-G in 3 rotations, 1, 3/7, 5,
;	then H0-K0, N0).  The rotation is DOOM's, in 90-degree steps: the angle
;	from the player to the view less the player's angle; rotation 7 is 3
;	flipped.  A dead player falls (H0-K0) and lies (N0), a hit one flinches (G),
;	a firing one shoots (E, F with the muzzle flash), a moving one walks (A-D).
;	r0 = RLObject; r11 = return (the caller keeps its r11).
;	Returns r0 = image#, r1 = 1 if flipped.  Keeps r2-r10, r12-r14;
;	ROMB = the _ObjData bank.
;
	assert WeaponState-WeaponData == 2 && WeaponLight-WeaponState == 20, "_RLPlayerImage: weapon variable offsets"
_RLPlayerImage:
	sm (PIRet&$FFFF),r11
	sm (PIObj&$FFFF),r0
	sm (PISave+0&$FFFF),r2
	sm (PISave+2&$FFFF),r3
	sm (PISave+4&$FFFF),r4
	sm (PISave+6&$FFFF),r5
	sm (PISave+8&$FFFF),r6
	sm (PISave+10&$FFFF),r7
	sm (PISave+12&$FFFF),r8
	sm (PISave+14&$FFFF),r14
	move r2,r0
	ibt r0,#(rloX+2)	; DeltaX/Y: from the player to the view
	add r2
	to r7
	ldw (r0)
	ibt r0,#(rloY+2)
	add r2
	to r8
	ldw (r0)
	lms r0,(ViewX&$FFFF)
	with r7
	sub r0
	with r7	; (negate: View - Player)
	not
	inc r7
	lms r0,(ViewY&$FFFF)
	with r8
	sub r0
	with r8
	not
	inc r8
	link #4
	iwt r15,#lo16(_RLGetAngle)
	nop
	lm r2,(PIObj&$FFFF)
	ibt r1,#rloAngle	; Less the player's angle
	with r1
	add r2
	to r1
	ldw (r1)
	sub r1
	iwt r1,#$2000	; Quarter: 0 front, 1 rotation 3, 2 back, 3 rotation 7
	add r1
	hib
	lsr
	lsr
	lsr
	lsr
	lsr
	lsr
	move r3,r0
	ibt r0,#bank(_ObjData)
	romb
	ibt r0,#rloHealth	; Dead?
	add r2
	ldw (r0)
	dec r0
	iwt r4,#lo16(DeathStart1)	; (its death's RLFrame: player 1's or 2's)
	bpl ._alive
	nop
	iwt r0,#lo16(PlayerObject)
	sub r2
	beq ._d1
	nop
	iwt r4,#lo16(DeathStart2)
._d1:
	ldw (r4)	; Dying since?
	%sub_i(0)
	bne ._d2
	nop
	lms r0,(RLFrame&$FFFF)	; Just died: now (never 0)
	ibt r1,#1
	or r1
	stw (r4)
._d2:
	move r1,r0	; Falling: H, I, J, K (16 VBlanks each, as DOOM's 10 tics), then lying: N
	lms r0,(RLFrame&$FFFF)	; (RLFrame counts VBlanks)
	sub r1
	lsr
	lsr
	lsr
	lsr
	ibt r1,#4
	cmp r1
	blt ._d3
	nop
	ibt r0,#4
._d3:
	ibt r1,#21	; PLAYH0
	add r1
	ibt r1,#0
	iwt r15,#lo16(._ret)
	nop
._alive:
	iwt r0,#lo16(PlayerObject)	; Alive: not dying
	sub r2
	beq ._a1
	nop
	iwt r4,#lo16(DeathStart2)
._a1:
	sub r0
	stw (r4)
	ibt r1,#0	; Rotation 7: 3 flipped
	ibt r0,#3
	cmp r3
	bne ._r
	nop
	ibt r1,#1
	ibt r3,#1
._r:
	iwt r4,#lo16(HurtStart1)	; Hit in the last 14 VBlanks (DOOM's 8 tics)?
	iwt r0,#lo16(PlayerObject)	;  Pain: G
	sub r2
	beq ._h1
	nop
	iwt r4,#lo16(HurtStart2)
._h1:
	ldw (r4)
	%sub_i(0)	; Never hit?
	beq ._fire
	nop
	move r5,r0
	lms r0,(RLFrame&$FFFF)
	sub r5
	ibt r5,#14
	cmp r5
	bcs ._fire
	nop
	ibt r0,#6
	bra ._pose
	nop
._fire:
	iwt r4,#lo16(WeaponState)	; Firing?  (its weapon in the Use state:
	iwt r0,#lo16(PlayerObject)	;  player 1's variables, or player 2's in
	sub r2	;  P2Save: no player's turn while drawing)
	beq ._w1
	nop
	iwt r4,#lo16(P2SaveB+2)	; (WeaponState-WeaponData)
._w1:
	ldw (r4)
	ibt r5,#wdUse
	sub r5
	bne ._walk
	nop
	ibt r0,#20	; (WeaponLight-WeaponState) Muzzle flash: F, else E
	add r4
	ldb (r0)
	dec r0
	bmi ._e
	nop
	ibt r0,#5
	bra ._pose
	nop
._e:
	ibt r0,#4
	bra ._pose
	nop
._walk:
	ibt r0,#rloVX	; Moving?
	add r2
	to r4
	ldw (r0)
	inc r0
	inc r0
	ldw (r0)
	or r4
	beq ._pose	; No: A
	nop
	lms r0,(RLFrame&$FFFF)	; Walking: A-D (8 VBlanks each; RLFrame counts VBlanks)
	lsr
	lsr
	lsr
	ibt r4,#3
	and r4
._pose:
	move r4,r0	; Image# = Pose*3 + Rotation
	add r4
	add r4
	add r3
._ret:
	lm r2,(PISave+0&$FFFF)
	lm r3,(PISave+2&$FFFF)
	lm r4,(PISave+4&$FFFF)
	lm r5,(PISave+6&$FFFF)
	lm r6,(PISave+8&$FFFF)
	lm r7,(PISave+10&$FFFF)
	lm r8,(PISave+12&$FFFF)
	lm r14,(PISave+14&$FFFF)
	lm r11,(PIRet&$FFFF)
	jmp r11
	nop

;
;	Trace objects 2 (rltraceo2.asm PTTRO2SPlayer): a player's
;	FlipWidth.  r2 = its VObj.Obj; r1 = 0; r11 = the VObj (rVObj).
;
_TRO2SPlayer:
	sm (PIR11&$FFFF),r11
	ldw (r2)	; Its RLObject
	link #4
	iwt r15,#lo16(_RLPlayerImage)
	nop
	lm r11,(PIR11&$FFFF)
	dec r1	; Flipped?
	bpl ._f
	nop
	ibt r1,#0	; No: FlipWidth = 0
	iwt r15,#lo16(_TRO2S2400)
	nop
._f:
	ibt r0,#(rlqWidth-rlqObj)	; FlipWidth = Width-1
	add r2
	ldb (r0)
	dec r0
	to r1
	swap
	iwt r15,#lo16(_TRO2S2400)
	nop

;
;	* * * * * * *       PLAYER 2'S INVENTORY       * * * * * * *
;
;	At the level's start (_RLGSUInit2, after _RLCopyPlayers): player 2's
;	health, armor, keys/weapons, ammo, backpack and weapon from P2Carry
;	(rage.asm: _RLP2FromP1 at a new game, _RLP2Exit at a level's exit).
;	r11 = return.
;
	assert _PlayerShells-_PlayerBullets == 2 && _PlayerRockets-_PlayerBullets == 4 && _PlayerCells-_PlayerBullets == 6 && _PlayerHealth-_PlayerBullets == 8 && _PlayerArmor-_PlayerBullets == 10 && _PlayerKeys-_PlayerBullets == 12 && _PlayerWeapon-_PlayerBullets == 14 && _PlayerBackPack-_PlayerBullets == 16, "_RLP2Carry: P2Carry's layout is _PlayerBullets'"
_RLP2Carry:
	sm (P2CRet&$FFFF),r11
	link #4
	iwt r15,#lo16(_RLSwapPlayers)
	nop
	iwt r0,#lo16(PlayerObject2)
	sms (MPPlayerObject&$FFFF),r0
	lm r0,(P2Carry+8&$FFFF)
	sm (PlayerObject2+rloHealth&$FFFF),r0
	sms (PlayerHealth&$FFFF),r0
	lm r0,(P2Carry+10&$FFFF)
	sms (PlayerArmor&$FFFF),r0
	lm r0,(P2Carry+12&$FFFF)
	sms (PlayerKeys&$FFFF),r0
	lm r0,(P2Carry+0&$FFFF)
	sms (WeaponBullets&$FFFF),r0
	lm r0,(P2Carry+2&$FFFF)
	sms (WeaponShells&$FFFF),r0
	lm r0,(P2Carry+4&$FFFF)
	sms (WeaponRockets&$FFFF),r0
	lm r0,(P2Carry+6&$FFFF)
	sms (WeaponCells&$FFFF),r0
	lm r0,(P2Carry+16&$FFFF)
	iwt r1,#lo16(BackPack)
	stb (r1)
	lm r0,(P2Carry+14&$FFFF)
	sms (WeaponNext&$FFFF),r0
	link #4	; Pick Up Weapon
	iwt r15,#lo16(_RLPickWeapon)
	nop
	link #4	; Face Animation
	iwt r15,#lo16(_RLCalcFaceAnim)
	nop
	link #4
	iwt r15,#lo16(_RLSwapPlayers)
	nop
	iwt r0,#lo16(PlayerObject)
	sms (MPPlayerObject&$FFFF),r0
	lm r0,(PlayerObject+rloHealth&$FFFF)
	sms (PlayerHealth&$FFFF),r0
	lm r11,(P2CRet&$FFFF)
	jmp r11
	nop
