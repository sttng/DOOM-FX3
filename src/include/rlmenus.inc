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
;	A menu's map is BG2 over the views, rows 4-17, built in MenuDeCompBuffer
;	(rlram3.asm) and copied to vmMENUMAP.  The buffer holds the views' 18
;	rows (split screen: BG2 rows 2-19, the menu's from its row 2; one player:
;	rows 0-17, the menu's from its row 4): the menu's blank in the rest (the
;	game's overlay there would show the menu's characters as garbage).
;
	RLMenuCharY = RLViewsCharY-RLStatCharY	; A menu's rows (14)
	RLMenuBufCharY = RLViewsCharY	; The buffer's rows
	RLMenuRow = 4-select(!HUDBARS,RLHudCharY,0)	; The menu's first row in the buffer (split screen: 2, one player: 4)
	assert RLMenuRow >= 0 && RLMenuRow+RLMenuCharY <= RLMenuBufCharY, "the menu map: its 14 rows are not within the views' rows"
	if !HUDBARS	; (split screen)
	RLMenuHDMAViews = RLViewsPixY	; The menu HDMA's lines on the views (rlmenus.asm), from their top
	else	; (one player)
	RLMenuHDMAViews = RLVIntBottom-RLStatPixY	;  (one player: from the screen's top)
	endif
	vmMENUMAP = vmMAP2+((4-RLMenuRow)*32)	; The buffer's VRAM address
