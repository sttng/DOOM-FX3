includeonce
;**********************************************************************
;*                                                                    *
;*                   P R O J E C T :   REALITY_ENGINE                 *
;*                                                                    *
;*                                     MENUS STRUCTURE DEFINITIONS    *
;*                                                                    *
;**********************************************************************


;
;	* * * * * * *       MENU DATA STRUCTURE       * * * * * * *
;
	!rlmd #= 0
	rlmdMenuMap = !rlmd	; Menu VRAM Map
	!rlmd #= !rlmd+3
	rlmdMenuDef = !rlmd	; Menu VRAM Def
	!rlmd #= !rlmd+3
	rlmdMenuHDMATM = !rlmd	; Menu HDMATM Table
	!rlmd #= !rlmd+3
	rlmdInitCode = !rlmd	; InitCode-1
	!rlmd #= !rlmd+2
	rlmdBackCode = !rlmd	; BackCode-1
	!rlmd #= !rlmd+2
	rlmdItems = !rlmd	; Number of Menu Items
	!rlmd #= !rlmd+1
	rlmdItemData = !rlmd	; ItemData
;rlmdSize		equ	rlmd
;
;	>>>   MENU ITEM DATA SUBSTRUCTURE   <<<
;
	!rlmid #= 0
	rlmidCode = !rlmid	; ItemCode-1
	!rlmid #= !rlmid+2
	rlmid0 = !rlmid
	rlmidSize = rlmid0+6
;
;	>>>   MENU ITEM "NORMAL" SUBSTRUCTURE   <<<
;
	!rlmid #= rlmid0
;
;	>>>   MENU ITEM "TOGGLE" SUBSTRUCTURE   <<<
;
	!rlmid #= rlmid0
	rlmidtVar = !rlmid	; Address of Toggle Variable
	!rlmid #= !rlmid+2
;
;	>>>   MENU KEY DATA SUBSTRUCTURE   <<<
;
	!rlmkd #= 0
	rlmkdKeys = !rlmkd	; KeyBits (Terminated with $0000)
	!rlmkd #= !rlmkd+2
	rlmkdCode = !rlmkd	; KeyCode-1
	!rlmkd #= !rlmkd+2


;
;	* * * * * * *       MENU MAP       * * * * * * *
;
;	A menu's map is BG2 over the views, built in MenuDeCompBuffer (rlram3.asm).
;	The buffer holds the views' 18 rows (the menu's 14 from its row RLMenuRow:
;	split screen 2, one player 4; the menu's blank in the rest).
;
;	BG2's map in the game is BG1's first one (its rows after the views':
;	the status bar's).  While a menu is open BG2 shows a map of its own, 32 x 32,
;	in the character sets that are not shown then, after the menu's characters
;	there: the buffer's 18 rows from its row RLMenuMapRow0, then a copy of the
;	status bar's, which are at the game's map's rows, so BG2's scroll is the
;	game's (rlmenus.asm _RLMenuMapAddr: vmMENUMAPAB when the menu's characters
;	are in sets A and B, else vmMENUMAPDE).
;
	RLMenuCharY = RLViewsCharY-RLStatCharY	; A menu's rows (14)
	RLMenuBufCharY = RLViewsCharY	; The buffer's rows
	RLMenuRow = 4-select(!HUDBARS,RLHudCharY,0)	; The menu's first row in the buffer (split screen: 2, one player: 4)
	assert RLMenuRow >= 0 && RLMenuRow+RLMenuCharY <= RLMenuBufCharY, "the menu map: its 14 rows are not within the views' rows"
;	The menus' HDMA tables count lines from the picture's top: the entry after
;	n lines is written in line n's horizontal blank (the IRQs' lines, rle.inc)
	if !HUDBARS	; (split screen)
	RLMenuHDMATop = RLVIntBar1	; Player 1's bar's lines
	RLMenuHDMAViews = RLViewsPixY	; The lines down to the status bar after that: the views'
	else	; (one player)
	RLMenuHDMATop = 0
	RLMenuHDMAViews = RLVIntMid	;  (one player: from the picture's top)
	endif
	RLMenuMapRow0 = select(!HUDBARS,1,0)	; The buffer's first row in the map (split screen: the bar's rows are 19-20)
	RLMenuMapCharY = RLMenuMapRow0+RLMenuBufCharY+RLHudCharY	; The map's rows
	vmMENUMAPAB = (vmCHRC-(RLMenuMapCharY*32))&$FC00
	vmMENUMAPDE = (vmCHRE+(vmCHRB-vmCHRA)-(RLMenuMapCharY*32))&$FC00
	RLMenuDefMax = 8192	; A menu's characters: MenuDeCompBuffer (rlram3.asm)
	RLTMMenuStat = RLTMStat	; TM at the status bar in the menus' HDMA tables: as in the game (rlirq.asm)
	assert vmCHRA+(RLMenuDefMax/2) <= vmMENUMAPAB && vmCHRD+(RLMenuDefMax/2) <= vmMENUMAPDE && vmMENUMAPDE >= vmCHRD, "the menu's map overlaps its characters"
	if !HUDBARS	; (split screen)
	assert RLMenuHDMATop+RLMenuHDMAViews == RLVIntBar2, "the menu HDMA: the split screen's lines"
	endif
