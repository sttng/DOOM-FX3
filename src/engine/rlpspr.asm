	arch 65816
;**********************************************************************
;*                                                                    *
;*                   P R O J E C T :   REALITY_ENGINE                 *
;*                                                                    *
;*               (SPLIT SCREEN) WEAPON IMAGES FOR THE GSU             *
;*                                                                    *
;**********************************************************************

	incsrc "src/include/rage.inc"
	incsrc "src/include/rle.inc"

	%section(PSPRDATA)
;
;	The weapons at half size in the game colours (tools/wad2pspr.py): the
;	GSU draws them into each player's view (rldrawp.asm _RLDrawWeapon).
;
PSPRData:
	incbin "data/RLDATA/PSPR/PSPR.BIN"
PSPRDataE:
	assert bank(PSPRData) == bank(PSPRDataE-1), "PSPR.BIN must stay in one bank"
