	arch 65816
;**********************************************************************
;*                                                                    *
;*                   P R O J E C T :   R A G E                        *
;*                                                                    *
;*            (THIS PORT) BOTH ENGINES IN ONE ROM: THE HANDOVER       *
;*                                                                    *
;**********************************************************************
;
;	The ROM holds the one-player engine (SPLIT=0, engine 0: the power-on one)
;	and the split screen (SPLIT=1, engine 1), each with its own code and RAM
;	layout (tools/layout.py, tools/merge.py).  The engine changes only through
;	New Game (title or pause menu): Single Player is engine 0's, Multiplayer
;	(Cooperative / Deathmatch) engine 1's.  When the game chosen is the other
;	engine's, HandoverNewGame writes the choice into the battery RAM next to the
;	save games' header (HO_*: SaveInit leaves it alone) and jumps to the other
;	engine's HandoverIn, at the start of its INIT section (!xsec<engine>_INIT_cpu,
;	build/gen/layout.inc).  It sets the machine up as a reset does, but keeps the
;	sound driver running (the same driver: its command serial number goes
;	along) and starts that game.  The split screen's game over goes to engine
;	0's title the same way (HandoverTitle).  Music/Sounds/Rumble go along too.
;

	incsrc "src/include/rage.inc"
	incsrc "src/include/rle.inc"
	incsrc "src/include/snes.inc"
	incsrc "src/include/snesmac.inc"
	incsrc "src/include/savegame.inc"
	incsrc "src/include/music.inc"

	HOBASE = SAVEBASE+$20	; (battery RAM, after the save games' header; < SAVEDATA)
	HO_MAGIC = HOBASE+0	; "HO": a handover is under way
	HO_WHAT = HOBASE+2	; 0: the title (engine 0), 1: a new game
	HO_MODE = HOBASE+4	; MenuGameMode (0 single player, mpMULTI|gmDM|gmMonsters)
	HO_SKILL = HOBASE+6	; _SkillLevel
	HO_LEVEL = HOBASE+8	; the first level (TitleLevel)
	HO_DMLEVEL = HOBASE+10	; DMLevel (the level selects' entry)
	HO_SOUNDS = HOBASE+12	; _SoundsOn
	HO_MUSIC = HOBASE+14	; _MusicOn
	HO_RUMBLE = HOBASE+16	; _RumbleOn
	HO_SERIAL = HOBASE+18	; _MDSerialNum (the sound driver's command serial number)
	assert HO_SERIAL+2 <= SAVEDATA, "the handover block does not fit before the save games"


	%section(INIT)

;
;	* * * * * * *       FROM THE OTHER ENGINE       * * * * * * *
;
;	(the start of the INIT section)
;
HandoverIn:
	sei
	clc
	xce
	rep #$30		; mode 'AX!'
	lda.w #$1FFF	; Stack
	tcs
	lda.w #$0000	; DPR
	tcd
	; dpr 0
	lda.l HO_MAGIC	; (no handover under way: a reset, tools' BOOT1 test ROMs)
	cmp.w #$4F48
	beq HOI100
	jml.l RESET
HOI100:
	sep #$30		; mode 'ax!'
	pha	; DBR 0
	plb
	; dbr 0
	jsl.l InitSystem	; IRQ/NMI code, SNES registers
	jsl.l RestoreVars	; (this engine's variables: the defaults)
	rep #$30		; mode 'AX!'
	pea.w $0000	; DBR 0 (the variables)
	plb
	plb
	lda.l HO_SOUNDS	; Music/Sounds/Rumble as they were
	sta.w _SoundsOn
	lda.l HO_MUSIC
	sta.w _MusicOn
	lda.l HO_RUMBLE
	sta.w _RumbleOn
	lda.l HO_MODE	; The New Game menus' choices
	sta.w MenuGameMode
	lda.l HO_DMLEVEL
	sta.w DMLevel
	inc.w _ResetCount
	jsl.l CheckSumVars
	rep #$30		; mode 'AX!'
	pea.w $0000	; DBR 0
	plb
	plb
	if useSOUND != 0
	jsl.l _InitMusicDriverWarm	; The sound driver keeps running
	endif
	jml.l RAGEHandover	; (rage.asm)

;
;	* * * * * * *       TO THE OTHER ENGINE       * * * * * * *
;
;	HandoverNewGame: .A = MenuGameMode, .X = skill, .Y = the first level.
;	HandoverTitle: (engine 1) engine 0's title.  Neither returns.
;
	; dbr ?
	; dpr 0
	; mode 'AX'
HandoverNewGame:
	rep #$30		; mode 'AX!'
	pha
	pea.w $0000	; DBR 0 (the variables)
	plb
	plb
	pla
	sta.l HO_MODE
	txa
	sta.l HO_SKILL
	tya
	sta.l HO_LEVEL
	lda.w #1
	bra HandoverOut
HandoverTitle:
	rep #$30		; mode 'AX!'
	pea.w $0000	; DBR 0 (the variables)
	plb
	plb
	lda.w MenuGameMode
	sta.l HO_MODE
	lda.w #0
HandoverOut:
	sta.l HO_WHAT
	lda.w DMLevel
	sta.l HO_DMLEVEL
	lda.w _SoundsOn
	sta.l HO_SOUNDS
	lda.w _MusicOn
	sta.l HO_MUSIC
	lda.w _RumbleOn
	sta.l HO_RUMBLE
	lda.w _MDSerialNum
	and.w #$00FF
	sta.l HO_SERIAL
	lda.w #$4F48	; "HO"
	sta.l HO_MAGIC
	sep #$20		; mode 'a!'
	sei
	stz.w NMITIMEN	; No NMI/IRQ, no HDMA, display off
	stz.w HDMAEN
	lda.b #$80
	sta.w INIDISP
	if !SPLIT	; (split screen)
	jml.l !xsec0_INIT_cpu	; (the one-player engine's HandoverIn)
	else	; (one player)
	jml.l !xsec1_INIT_cpu	; (the split screen's HandoverIn)
	endif
