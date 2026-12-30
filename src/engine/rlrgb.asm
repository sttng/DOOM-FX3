	arch 65816
;**********************************************************************
;*                                                                    *
;*                   P R O J E C T :   REALITY_ENGINE                 *
;*                                                                    *
;*                       RGB PALETTE BLOCKS MODULE                    *
;*                                                                    *
;**********************************************************************

	incsrc "src/include/rage.inc"
	incsrc "src/include/rle.inc"


	%section(ENGINE_RAMCODE)
;
;	* * * * * * *       RGB PALETTE       * * * * * * *
;
;_RLRGBs	equ	((**&$00ff8000)<<1)+(**&$7fff)+$8000
	%cached(_RLRGBs, ((snestopc(realbase())&$00FFFFFF)+$400000))

RLRGBs:	; The level's palette (this port: BASERGB.RGB's first; the cartridge's hit,
	;  pickup, berserk and radiation suit palettes after it are colour maths
	;  now, rlmisc.asm %halftint)
	incbin "data/RLDATA/COLOUR/BASERGB.RGB":0..512
