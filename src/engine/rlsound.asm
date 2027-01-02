	arch 65816
;**********************************************************************
;*                                                                    *
;*                   P R O J E C T :   REALITY_ENGINE                 *
;*                                                                    *
;*                         ENGINE SOUND MODULE                        *
;*                                                                    *
;**********************************************************************

	incsrc "src/include/rage.inc"
	incsrc "src/include/rle.inc"
	incsrc "src/include/gsumac.inc"
	incsrc "src/include/snes.inc"
	incsrc "src/include/rlsound.inc"
	incsrc "src/include/music.inc"


	%section(LEVEL)

;
;	* * * * * * *       INITIALIZE GSU SOUND COMMANDS       * * * * * * *
;
	; dbr ?
	; dpr 0
_RLInitSound:
	rep #$20		; mode 'A!'
	lda.w #0	; NO Sounds to Process
	sta.l RLNumSounds
;
;	>>>   INITIALIZE MUSIC DRIVER SEMAPHORE LOCKS   <<<
;
	stz.w _MDLocks	; MusicDriver Semaphore Locks
;
;	>>>   INITIALIZE REGULAR SOUND EFFECTS   <<<
;
	stz.b SoundQueueI	; Empty Regular SoundEffects Queue
	stz.b SoundQueueE
	stz.w SoundQueueVol
;
;	>>>   INITIALIZE TURBO SOUND EFFECTS   <<<
;
	lda.w #($FF<<8)|rlsetfIdle	; BWAVE# / IDLE
	!rlset #= 0
	for __rep = 0..MaxRLTSounds
	sta.w TSounds+rlsetFlags+(!rlset*rlsetSize)
	!rlset #= !rlset+1
	endfor

	!rlset #= 0
	!rlapu #= BlastBufferAddress
	for __rep = 0..MaxRLTSounds
	lda.w #lo16(!rlapu)	; APUBASE
	sta.w TSounds+rlsetAPUBase+(!rlset*rlsetSize)
	!rlset #= !rlset+1
	!rlapu #= !rlapu+((BlastBufferSize/MaxRLTSounds)/9*9)
	endfor

	!rlset #= 0
	for __rep = 0..MaxRLTSounds
	lda.w #lo16(TSStage+(!rlset*112))	; (this port) the staged blocks
	sta.w TSStageP+(!rlset*rlsetSize)
	stz.w TSStaged+(!rlset*rlsetSize)
	!rlset #= !rlset+1
	endfor
	stz.w TSStageN
	stz.w TSStageWant

	!rlset #= 0
	for __rep = 0..MaxRLTSounds
	lda.w #(!rlset*rlsetSize)	; PRIORITY INDEX ORDER
	sta.b TSoundsI+(!rlset*2)
	!rlset #= !rlset+1
	endfor
;
	rtl



	%section(ENGINE_RAMCODE)

;
;	* * * * * * *       HANDLE TURBO SOUND EFFECTS       * * * * * * *
;
	; dbr 0
	; dpr 0
	; mode 'AX'
_RLIRQUpdateTSounds:
;
;	>>>   ANY TURBO SOUNDS TO PROCESS?   <<<
;
	bit.w _MDLocks	; MusicDriver Locked?
	bmi _RIUTS800	; Yes, Can't Activate Turbo!
;
;	(this port) The turbo mode only when a block goes: one staged (or staged
;	now, the FX stopped) and the lines for it before the next IRQ.  (One with
;	no block wrote port 2 twice without the driver's answer between: a
;	driver read in the middle could take a wrong number, and the serial
;	numbers go out of step, musicdrv.asm _SDC520.)
;
	!rlset #= 0
	for __rep = 0..MaxRLTSounds
	bit.w TSounds+rlsetFlags-1+(!rlset*rlsetSize)	; TurboSound Active?
	bmi +
	lda.w TSounds+rlsetBytes+(!rlset*rlsetSize)	; Bytes left?
	beq +
	lda.w TSStaged+(!rlset*rlsetSize)	; Its block staged?
	bne _RIUTS700
	lda.w sfxR15	; No: the FX stopped?  Then now
	bne +
	ldx.w #(!rlset*rlsetSize)
	jsr.w _RLStageTSound
	bra _RIUTS700
+
	!rlset #= !rlset+1
	endfor
	bra _RIUTS2000	; None: the loaded ones still start
_RIUTS700:
	jsr.w _RLTSLinesLeft
	cmp.w #TSBlockLines
	bcs _RIUTS1000	; ACTIVATE TURBO!
	bra _RIUTS2000
_RIUTS800:
	rts
;
;	>>>   ACTIVATE TURBO   <<<
;
_RIUTS1000:
	sep #$20		; mode 'a!'
	lda.w _MDSerialNum	; Has the music driver taken the last command?
	cmp.w APUIO2	; (this port: otherwise both could be lost)
	beq _RIUTS1050
	rep #$20		; mode 'A!'
	rts	; No: try again at the next IRQ
_RIUTS1050:
	sep #$20		; mode 'a!'
	lda.b #DCOM_SLOW_BLAST	; Activate Turbo
	xba
	lda.w _MDSerialNum	; Get New Serial#
	inc a
	bmi _RIUTS1100
	lda.b #$80
_RIUTS1100:
	sta.w _MDSerialNum	; Save New Serial#
	sta.w _MDLocks	; Activate Turbo
	rep #$20		; mode 'A!'
	ldx.w #(BlastBufferAddress+BlastBufferSize-3)	; APU ADDRESS
	sta.w APUIO2
	stx.w APUIO0
;
;	>>>   PROCESS TURBO SOUNDS   <<<
;
_RIUTS2000:
	sep #$10		; mode 'x!'
	!rlset #= 0
	for __rep = 0..MaxRLTSounds
	ldy.w TSounds+rlsetFlags+(!rlset*rlsetSize)	; TurboSound Active?
	db $30,$05	; bmi *+5	; No
	ldx.b #(!rlset*rlsetSize)
	jsr.w _RLIRQUpdateTSound	; Process TurboSound Effect
	!rlset #= !rlset+1
	endfor
;
;	>>>   DEACTIVATE TURBO   <<<
;
	ldx.w _MDLocks	; Turbo Activated?
	beq _RIUTS2800	; No!
	cpx.w _MDSerialNum	; (this port) No block sent (none staged, the FX
	bne ._sent	; running)?  The driver leaves the turbo mode only when port 2
	inx	; changes: writing the turbo serial again left it there,
	bmi ._sent	; taking the next commands for turbo data (APU RAM
	ldx.b #$80	; overwritten, the driver dead, the IRQ waiting forever
._sent:	; for its answer).  Then the next serial ($80-$FF).
	stz.w _MDLocks	; Yes, DeActivate Turbo
	stx.w _MDSerialNum	; Restore Turbo Serial#
	stz.w APUIO0
	stx.w APUIO2
_RIUTS2800:
	rep #$10		; mode 'X!'
	rts


;
;	(this port) Lines from here to the next IRQ's line (0: at or past it),
;	for a turbo block: its 3-byte groups take about a line each to be
;	acknowledged (111 bytes: 36 to 51 lines, measured, and up to 4 for what
;	follows it in the handler; TSBlockLines: the block must end before the
;	IRQ that follows, which changes the layers shown).  mode 'Ax'; A.
;
	TSBlockLines = 56
	; dbr 0
	; dpr 0
	; mode 'Ax'
_RLTSLinesLeft:
	sep #$20		; mode 'a!'
	lda.l _SLHV	; Latch Raster Position
	lda.l _STAT78	; (reset the OPVCT flip-flop)
	lda.l _OPVCT
	xba
	lda.l _OPVCT
	and.b #1
	xba
	rep #$20		; mode 'A!'
	sta.b _TSBytes	; (the line, for now)
	lda.w GSUIRQRAM+1	; The next IRQ
	cmp.w #lo16(_RLIRQMid)
	bne ._b
	lda.w #RLVIntMidQ
	bra ._s
._b:
	if !TWOVIEWS	; (split screen: the bar IRQ)
	cmp.w #lo16(_RLIRQBar2)
	bne ._b3
	lda.w #RLVIntBar2Q
	bra ._s
._b3:
	endif
	cmp.w #lo16(_RLIRQBottom)
	bne ._t
	lda.w #RLVIntBottomQ
	bra ._s
._t:
	lda.w #RLVIntTopQ	; (the top one: this frame's, or the next one's)
	cmp.b _TSBytes
	bcs ._s
	if usePAL != 0
	adc.w #(312-1)	; (carry set)
	else
	adc.w #(262-1)	; (carry set)
	endif
._s:
	sec
	sbc.b _TSBytes
	bpl ._r
	lda.w #0
._r:
	rts


;
;	* * * * * * *       HANDLE ONE TURBO SOUND EFFECT       * * * * * * *
;
;	.X = Offset into TSounds
;
	; dbr 0
	; dpr 0
	; mode 'Ax'
_RIUT1000:
	jmp.w _RIUT6000
_RLIRQUpdateTSound:
;
;	>>>   ANY MORE DATA TO LOAD?   <<<
;
;_RIUT2000
	lda.w TSounds+rlsetBytes,x	; #Bytes Remaining to Transfer
	beq _RIUT1000	; Nothing to Transfer!
	lda.w _MDLocks	; (this port) In the turbo mode?  (No: at the next IRQ)
	and.w #$00FF
	bne ._on
	rts
._on:
	lda.w TSStaged,x	; The block (up to 111 bytes) staged?
	bne ._time
	lda.w sfxR15	; No: the FX stopped?  Then copy it now
	beq ._stage
	rts	; No: at the next IRQ
._stage:
	jsr.w _RLStageTSound
._time:
	sep #$20		; mode 'a!'
	lda.w _MDSerialNum	; The turbo mode's first block?  Its lines were
	cmp.w _MDLocks	;  checked before it (_RLIRQUpdateTSounds)
	rep #$20		; mode 'A!'
	beq ._send
	jsr.w _RLTSLinesLeft	; Sent before the next IRQ's line?  (No: at the next
	cmp.w #TSBlockLines	;  IRQ.  The top and the middle IRQs send: a block
	bcs ._send	;  held the bottom IRQ up past its window, the
	rts	;  display left on in the border)
._send:
	lda.w TSStaged,x
_RIUT2200:
	pha	; Save #Bytes to Transfer
;
;	>>>   SEND TRANSFER ADDRESS   <<<
;
;_RIUT3000
	ldy.w _MDSerialNum	; Get Serial#
_RIUT3200:
	cpy.w APUIO2	; Wait for MusicDriver
	bne _RIUT3200
	iny	; New Serial#
	bmi _RIUT3300
	ldy.b #$80
_RIUT3300:
	lda.w TSounds+rlsetAPU,x	; APU ADDRESS
	sta.w APUIO0
	sty.w APUIO2
	lda.w TSStageP,x	; DATA ADDRESS (this port: the staged block)
	sta.b _TSData
_RIUT3400:
	cpy.w APUIO2	; Wait for Acknowledge
	bne _RIUT3400
	ldy.b #bank(TSStage)	; DATA BANK
	sty.b _TSData+2
;
;	>>>   TRANSFER NEXT BLOCK   <<<
;
;_RIUT4000
	pla	; Get #Bytes to Transfer
	sta.b _TSBytes
;
	ldy.b #0	; Data Index (this port: from WRAM, the FX keeps the ROM)
_RIUT4200:
	lda.b [_TSData],y	; Bytes 0/1
	sta.w APUIO0
	iny
	iny
	sep #$20		; mode 'a!'
	lda.b [_TSData],y	; Byte 2
	sta.w APUIO3
	iny
	sty.w APUIO2	; Serial#
	rep #$20		; mode 'A!'
_RIUT4400:
	cpy.w APUIO2	; Wait for Acknowledge
	bne _RIUT4400
	cpy.b _TSBytes	; Finished Block?
	bne _RIUT4200	; No, Keep Transferring
	sty.w _MDSerialNum	; Yes, Save New Synchronized Serial#
	stz.w TSStaged,x	; (this port) the staged block is sent: the next one to stage
	inc.w TSStageWant
;
;	>>>   UPDATE #BYTES REMAINING   <<<
;
;_RIUT5000
	lda.w TSounds+rlsetBytes,x	; #Bytes -= #Bytes Transferred
	sec
	sbc.b _TSBytes
	sta.w TSounds+rlsetBytes,x
	beq _RIUT6000	; Finished Transferring!
;
;	>>>   UPDATE TRANSFER VARIABLES   <<<
;
	ldy.b _TSBytes	; APUAddress += #Bytes Transferred
	tya
	clc
	adc.w TSounds+rlsetAPU,x
	sta.w TSounds+rlsetAPU,x
;
	tya	; DataAddress += #Bytes Transferred
	clc
	adc.w TSounds+rlsetData,x
	sta.w TSounds+rlsetData,x
	bcc _RIUT5600
	inc.w TSounds+rlsetData+2,x
_RIUT5600:
	ldy.w TSounds+rlsetFlags,x	; Ready to Start Playing?
	cpy.b #4	; #Minimum LoadCycles
	bcc _RIUT8000	; No

;
;	>>>   START PLAYING TURBO SOUND EFFECT   <<<
;
_RIUT6000:
	bit.w TSounds+rlsetFlags-1,x	; Already Playing Sound?
	bvs _RIUT8000	; Yes
;
	rep #$10		; mode 'X!'
	phx
	txa	; Queue TurboSound Initialization
	ora.w #$8000
	jsr.w _RLIRQQueueSound
	plx
	bcs _RIUT9000	; Queue Full!
;
	phx
	lda.w TSounds+rlsetPriority,x	; Queue Priority/Effect#
	jsr.w _RLIRQQueueSound
	plx
	bcs _RIUT9000	; Queue Full!
;
	sep #$30		; mode 'ax!'
	lda.w TSounds+rlsetHold,x	; Now Playing Sound!  (this port: for its length)
	sta.w TSounds+rlsetFlags,x
	rep #$20		; mode 'A!'
;
;	>>>   WAIT FOR SOUND TO FINISH PLAYING   <<<
;
_RIUT8000:
	inc.w TSounds+rlsetFlags,x	; PlayCycle++
	rts
;
;	>>>   CAN'T QUEUE SOUND EFFECT!   <<<
;
_RIUT9000:
	sep #$10		; mode 'x!'
	rts

;
;	* * * * * * *       STAGE TURBO SOUND BLOCKS (THIS PORT)       * * * * * * *
;
;	The SNES copies a turbo sound's next block (up to 111 bytes) from the
;	ROM to its TSStage block by DMA, only while the FX is stopped
;	(_RLGSUStart: one sound per call; the IRQ: when the block is due and the
;	FX is stopped).  The sd2snes FX3 core garbled the samples the SNES read
;	from the ROM while the FX ran.  dbr 0, any mode.
;
;	_RLStageTSound: X = the sound's offset in TSounds.
;
_RLStageTSound:
	php
	rep #$30		; mode 'AX!'
	lda.w TSStaged,x	; Staged already?
	bne ._r
	lda.w TSounds+rlsetBytes,x
	beq ._r
	cmp.w #111
	bcc ._n
	lda.w #111
._n:
	pha	; #Bytes
	lda.w TSStageP,x	; WRAM address (bank $7E/$00)
	sta.w WMADDL
	sep #$20		; mode 'a!'
	stz.w WMADDL+2
	lda.b #%00001111	; GSU has RAM, SNES has ROM (as the original's transfer)
	sta.w sfxSCR
	lda.w TSounds+rlsetData+2,x	; ROM bank
	sta.w DMA4A1B
	rep #$20		; mode 'A!'
	lda.w TSounds+rlsetData,x
	sta.w DMA4A1L
	clc	; Past the end of the bank?
	adc 1,s
	bcc ._one
	beq ._one
	pha	; Yes: the bytes in the next bank
	lda 3,s
	sec
	sbc 1,s
	sta.w DMA4NUML
	sep #$20		; mode 'a!'
	lda.b #(1<<4)
	sta.w MDMAEN
	inc.w DMA4A1B	; (the address wrapped to $0000)
	rep #$20		; mode 'A!'
	pla
	sta.w DMA4NUML
	bra ._go
._one:
	lda 1,s
	sta.w DMA4NUML
._go:
	sep #$20		; mode 'a!'
	lda.b #(1<<4)
	sta.w MDMAEN
	lda.b #$70	; (DMA4's usual bank: _RLSwapRLXVars)
	sta.w DMA4A1B
	lda.b #%00011111	; GSU has ROM/RAM
	sta.w sfxSCR
	rep #$20		; mode 'A!'
	pla
	sta.w TSStaged,x
._r:
	plp
	rts
;
;	_RLStageTSounds: the next sound (round robin) that has a block to stage.
;
_RLStageTSounds:
	php
	rep #$30		; mode 'AX!'
	phx
	phy
	ldx.w TSStageN
	ldy.w #MaxRLTSounds
._l:
	txa
	clc
	adc.w #rlsetSize
	cmp.w #(MaxRLTSounds*rlsetSize)
	bcc ._s
	lda.w #0
._s:
	tax
	bit.w TSounds+rlsetFlags-1,x	; Idle?
	bmi ._nx
	lda.w TSStaged,x	; Staged?
	bne ._nx
	lda.w TSounds+rlsetBytes,x	; Anything to send?
	beq ._nx
	stx.w TSStageN
	jsr.w _RLStageTSound
	bra ._x
._nx:
	dey
	bne ._l
	stz.w TSStageWant	; None: nothing to do until one is sent or started
._x:
	ply
	plx
	plp
	rts

;
;	* * * * * * *       HANDLE REGULAR SOUND EFFECTS       * * * * * * *
;
	; dbr 0
	; dpr 0
	; mode 'AX'
_RLIRQUpdateSounds:
	bit.w _MDLocks	; MusicDriver Locked?
	bmi _RIUSS900	; Yes
	lda.w #4	; Maximum #SoundEffects to Send
	sta.b _TSBytes
	ldx.b SoundQueueI	; Regular SoundEffects Queue Index
_RIUSS200:
	cpx.b SoundQueueE	; Any More Regular SoundEffects Queued?
	beq _RIUSS900	; No
	ldy.w SoundQueue+rlserPriority,x	; Regular/TURBO SoundEffect?
	bpl _RIUSS500	; REGULAR
;
;	>>>   TURBO SOUNDEFFECT INITIALIZATION   <<<
;
	tyx	; APU BASEADDRESS
	ldy.w TSounds+rlsetAPUBase+$8000,x
	lda.w #DCOM_BLAST_ADDR
	jsl.l _SendDriverCommandQuick
	bcs _RIUSS800	; TimeOut!  Don't Empty from Queue!
;
	ldy.b SoundQueueI	; BWAVE#
	ldx.w SoundQueue+rlserPriority,y
	ldy.w TSounds+rlsetBWave+$8000,x
	lda.w #DCOM_SETWAVEASBLAST
	jsl.l _SendDriverCommandQuick
	bcc _RIUSS700
	bra _RIUSS800	; TimeOut!  Don't Empty from Queue!
;
;	>>>   REGULAR SOUNDEFFECT   <<<
;
;	(this port) The driver often answers the volume command too late for the
;	start's short wait.  The original sent both again at the next try, and
;	answered late again: an effect waited for frames, then went out with the
;	ones queued behind it, each on a voice of its own (the chainsaw's idle
;	sound: bursts of two or three, then silence).  A try that got the volume
;	through now sends only the start.
;
_RIUSS500:
	lda.w SoundQueueVol	; Volume already sent?
	bne _RIUSS550	; Yes
	jsr.w _RIUSSExtra	; (this port) volume of an extra effect number
	lda.w #DCOM_SET_NEXT_EFFECT_VOL	; VOLUME LEVEL
	jsl.l _SendDriverCommandQuick
	bcs _RIUSS800	; TimeOut!  Don't Empty from Queue!
	inc.w SoundQueueVol
_RIUSS550:
	ldx.b SoundQueueI
	jsr.w _RIUSSEffect	; EFFECT NUMBER (this port: of an extra one, its record's)
	lda.w #DCOM_START_EFFECT
	jsl.l _SendDriverCommandQuick
	bcs _RIUSS800	; TimeOut!  Don't Empty from Queue!
	stz.w SoundQueueVol
;
;	>>>   NEXT REGULAR SOUNDEFFECT   <<<
;
_RIUSS700:
	ldx.b SoundQueueI	; Empty SoundEffect from Queue
	inx
	inx
	cpx.w #lo16(SoundQueueEnd-SoundQueue)	; WrapAround?
	bne _RIUSS750	; No
	ldx.w #0	; Yes!
_RIUSS750:
	stx.b SoundQueueI
	dec.b _TSBytes	; One More SoundEffect Sent
	bne _RIUSS200	; We Can Send More!
;
;	>>>   TIMEOUT ERROR!   <<<
;
_RIUSS800:
;
;	>>>   ALL SOUNDEFFECTS HANDLED   <<<
;
_RIUSS900:
	rts

;
;	(this port) An extra effect number (rlsound.inc TurboExtraFirst: the DOOM
;	II monster sounds, d2sfx.inc) plays with one effect record at all
;	distances.  _RIUSSExtra: its volume (Y = volume | effect << 8) goes down
;	as the cartridge's quieter records' did (a quarter below the $80 distance
;	step, half below $D0: rlsound3.asm).  _RIUSSEffect: Y = the effect number
;	of the queue entry at X, an extra one's record TurboExtraEffect.
;	mode 'AX'; A.
;
_RIUSSExtra:
	cpy.w #(TurboExtraFirst<<8)	; Extra effect number?
	bcc ._r	; No
	tya
	and.w #$00FF	; Volume
	cmp.w #$80
	bcs ._mid
	lsr a
	lsr a
	bra ._set
._mid:
	cmp.w #$D0
	bcs ._set
	lsr a
._set:
	tay
._r:
	rts
_RIUSSEffect:
	lda.w SoundQueue+rlserEffect,x
	and.w #$00FF
	cmp.w #TurboExtraFirst
	bcc ._e
	lda.w #TurboExtraEffect
._e:
	tay
	rts


;
;	* * * * * * *       UPDATE SOUND EFFECTS QUEUES       * * * * * * *
;
	; dbr 0
	; dpr 0
	; mode 'AX'
_RLIRQUpdateSoundQueues:
	ldy.w #0	; .Y = SoundEffects Index
_RIUSQ2000:
	lda.w RLSNESSounds+rlseEffect,y	; Get SoundEffect Effect#
	and.w #$00FF
	asl a	; .X = TurboTable Index
	sta.b _TSBytes
	asl a
;	clc
	adc.b _TSBytes
	tax
	lda.w _MusicTurboTable+rlsettBWave,x	; Regular/Turbo?
	bne _RIUSQ3000	; Turbo
	jmp.w _RIUSQ8000	; Regular

;
;	* * * * * * *       QUEUE A TURBO SOUNDEFFECT       * * * * * * *
;
_RIUSQ3000:
	phy	; Save SoundEffect Index
	txy	; .Y = TurboTable Index

;
;	>>>   CHECK ALL TURBO SOUNDS FOR MATCHING BWAVE   <<<
;
;	(this port) ... and the same data: the chainsaw sounds share the super
;	shotgun's BWave (sample number), tools/wad2soundfx.py NEWTURBO.
;
	!rlset #= 0
	for __rep = 0..MaxRLTSounds
	ldx.w #(!rlset*rlsetSize)	; .X = TurboSound Index
	sep #$20		; mode 'a!'
	cmp.w TSounds+rlsetBWave,x	; Same BWAVE Number?
	rep #$20		; mode 'A!'
	bne +
	lda.w _MusicTurboTable+rlsettData,y	; Same data?
	cmp.w TSounds+rlsetStart,x
	beq _RIUSQ3790	; Yes!
	lda.w _MusicTurboTable+rlsettBWave,y
+
	!rlset #= !rlset+1
	endfor
	sep #$20		; mode 'a!'

;
;	>>>   FIND A FREE TURBOSOUND   <<<
;
	!rlset #= 0
	for __rep = 0..MaxRLTSounds
	ldx.b TSoundsI+(!rlset*2)	; Get Priority Order Index
	bit.w TSounds+rlsetFlags,x	; Is TurboSound Idle?
	bmi _RIUSQ5000	; Yes!
	!rlset #= !rlset+1
	endfor

;
;	>>>   NO FREE TURBOSOUNDS!   <<<
;
	jmp.w _RIUSQSteal	; (this port) a quieter one's slot?
_RIUSQ3790:
	lda.w _MusicTurboTable+rlsettBWave,y
	sep #$20		; mode 'a!'
;
;	>>>   EXISTING TURBOSOUND EFFECT MATCHES BWAVE NUMBER   <<<
;
_RIUSQ3800:
	jsr.w _RIUSQ4000	; Update Priority Order Index
	jmp.w _RIUSQ7000

;
;	>>>   UPDATE PRIORITY INDEX   <<<
;
;	.X = TSound Index to Use
;
_RIUSQ4000:
	phy	; Save _MusicTurboTable Index
	stx.b _TSBytes
	phx	; Most Recently Used
	ldy.w #((MaxRLTSounds-1)*2)
_RIUSQ4200:
	ldx.b TSoundsI,y	; Get Priority Order Index
	cpx.b _TSBytes	; Our New Top Priority?
	beq _RIUSQ4300	; Yes, Don't Add Twice!
	phx	; No, Add This Older Priority!
_RIUSQ4300:
	dey
	dey
	bpl _RIUSQ4200

	!rlset #= 0
	for __rep = 0..MaxRLTSounds
	plx	; Get Priority Order Index
	stx.b TSoundsI+(!rlset*2)
	!rlset #= !rlset+1
	endfor
	ply	; Restore _MusicTurboTable Index
	rts

;
;	>>>   INITIALIZE NEW TURBOSOUND   <<<
;
_RIUSQ5000:
	jsr.w _RIUSQ4000	; Update Priority Order Index
	stz.w TSounds+rlsetFlags,x	; Cycle
	rep #$20		; mode 'A!'
	stz.w TSStaged,x	; (this port) nothing staged of it yet
	inc.w TSStageWant
	sta.w TSounds+rlsetBWave,x	; BWave# / Data Address Low
	lda.w _MusicTurboTable+rlsettData+1,y	; Data Address High/Bank
	sta.w TSounds+rlsetData+1,x
	lda.w _MusicTurboTable+rlsettBytes,y	; #Bytes to Transfer
	sta.w TSounds+rlsetBytes,x
	lda.w _MusicTurboTable+rlsettData,y	; (this port) Which sound
	sta.w TSounds+rlsetStart,x
	ply	; Restore SoundEffect Index
	lda.w RLSNESSounds+rlsePriority,y	; Priority/Effect#
	sta.w TSounds+rlsetPriority,x
	lda.w TSounds+rlsetAPUBase,x	; APU BaseAddress
	sta.w TSounds+rlsetAPU,x	; APU
;
;	(this port) How long it plays: #bytes / its bytes per VBlank (+4), at
;	most 64 VBlanks (the original's fixed time).  Its slot is free after that
;	(the four slots were too few to hold each sound 64 VBlanks).
;
	phx	; (no hardware divide: the IRQ, the status bar's digits use it)
	lda.w TSounds+rlsetEffect,x
	and.w #$007F
	tax
	lda.l TurboBPV,x
	and.w #$00FF
	plx
	sta.b _TSBytes
	phy
	lda.w TSounds+rlsetBytes,x
	ldy.w #4
._h:
	cpy.w #64
	bcs ._hx
	iny
	sec
	sbc.b _TSBytes
	bcs ._h
._hx:
	tya
	ply
	sep #$20		; mode 'a!'
	eor.b #$FF	; $80 - VBlanks
	sec
	adc.b #$80
	sta.w TSounds+rlsetHold,x
	rep #$20		; mode 'A!'
	bra _RIUSQ9500

;
;	>>>   MATCHING TURBO SOUND EXISTS!   <<<
;
	; mode 'a'
_RIUSQ7000:
	ply	; Restore SoundEffect Index
	lda.w RLSNESSounds+rlsePriority,y	; Get New Priority
;
	bit.w TSounds+rlsetFlags,x	; Is TurboSound Idle?
	bpl _RIUSQ7200	; No, Playing or Loading
;
;	>>>   TURBOSOUND IS IDLE   <<<
;
	sta.w TSounds+rlsetPriority,x	; Yes, Force New Priority!
	bra _RIUSQ7500
;
;	>>>   TURBOSOUND IS LOADING/PLAYING   <<<
;
_RIUSQ7200:
	cmp.w TSounds+rlsetPriority,x	; New Priority >= Old Priority?
	bcc _RIUSQ7300	; No
	sta.w TSounds+rlsetPriority,x	; Yes!  Use New Priority!
;
;	>>>   TURBOSOUND NOT PLAYING YET -- WAIT FOR NORMAL LOAD PROCESS   <<<
;
_RIUSQ7300:
	bvc _RIUSQ9000	; TurboSound NOT Playing -- Wait
	lda.w TSounds+rlsetFlags,x	; (this port) Started under 9 VBlanks ago?  Let
	sec	;  it play (a restart every frame cut it to a stutter)
	sbc.w TSounds+rlsetHold,x
	cmp.b #9
	bcc _RIUSQ9000
;
;	>>>   TURBOSOUND LOADED!  QUEUE REGULAR SOUNDEFFECT TO PLAY TURBOSOUND   <<<
;
_RIUSQ7500:
	lda.w TSounds+rlsetHold,x	; ReStart PlayCycle (this port: for its length)
	sta.w TSounds+rlsetFlags,x
;
;	(this port) A BWave several sounds share (TurboSharedBWave) may point at
;	another slot by now: set it to this slot again before the start.
;
	lda.w TSounds+rlsetBWave,x	; Shared BWave?
	cmp.b #TurboSharedBWave
	rep #$20		; mode 'A!'
	bne _RIUSQ8000	; No
	txa	; Queue TurboSound Initialization
	ora.w #$8000
	jsr.w _RLIRQQueueSound
	bcs _RIUSQ9000	; Queue Full!
;
;	* * * * * * *       QUEUE A REGULAR SOUNDEFFECT       * * * * * * *
;
_RIUSQ8000:
	lda.w RLSNESSounds+rlsePriority,y	; Get SoundEffect Priority/Effect#
	jsr.w _RLIRQQueueSound
;
;	>>>   ONE MORE SOUNDEFFECT QUEUED   <<<
;
_RIUSQ9000:
	rep #$20		; mode 'A!'
_RIUSQ9500:
	iny	; Next SoundEffect
	iny
	dec.w RLNumSounds+!RLSNESGSUXVarsO	; Any More SoundEffects to Queue?
	beq _RIUSQ9900	; No
	jmp.w _RIUSQ2000	; Yes
_RIUSQ9900:
	rts

;
;	>>>   NO FREE TURBOSOUND   <<<
;
;	(this port) The quietest playing one quieter than this one gives up its
;	slot (as DOOM's channels), else this one is not played.  (Its tail may
;	glitch as the new sound streams in.)
;
_RIUSQSteal:
	rep #$20		; mode 'A!'
	pha	; (the turbo table word: _RIUSQ5000)
	lda 3,s	; SoundEffect Index
	tax
	sep #$20		; mode 'a!'
	lda.w RLSNESSounds+rlsePriority,x	; Its priority (volume)
	sta.b _TSBytes+1
	ldx.w #$FFFF	; None yet
	assert MaxRLTSounds == 4, "the slot steal checks 4 slots"
	lda.w TSounds+rlsetFlags+(0*rlsetSize)	; Playing (not loading)?
	and.b #(rlsetfIdle|rlsetfPlaying)
	cmp.b #rlsetfPlaying
	bne +
	lda.w TSounds+rlsetPriority+(0*rlsetSize)	; Quieter than the quietest yet?
	cmp.b _TSBytes+1
	bcs +
	sta.b _TSBytes+1
	ldx.w #(0*rlsetSize)
+
	lda.w TSounds+rlsetFlags+(1*rlsetSize)	; Playing (not loading)?
	and.b #(rlsetfIdle|rlsetfPlaying)
	cmp.b #rlsetfPlaying
	bne +
	lda.w TSounds+rlsetPriority+(1*rlsetSize)	; Quieter than the quietest yet?
	cmp.b _TSBytes+1
	bcs +
	sta.b _TSBytes+1
	ldx.w #(1*rlsetSize)
+
	lda.w TSounds+rlsetFlags+(2*rlsetSize)	; Playing (not loading)?
	and.b #(rlsetfIdle|rlsetfPlaying)
	cmp.b #rlsetfPlaying
	bne +
	lda.w TSounds+rlsetPriority+(2*rlsetSize)	; Quieter than the quietest yet?
	cmp.b _TSBytes+1
	bcs +
	sta.b _TSBytes+1
	ldx.w #(2*rlsetSize)
+
	lda.w TSounds+rlsetFlags+(3*rlsetSize)	; Playing (not loading)?
	and.b #(rlsetfIdle|rlsetfPlaying)
	cmp.b #rlsetfPlaying
	bne +
	lda.w TSounds+rlsetPriority+(3*rlsetSize)	; Quieter than the quietest yet?
	cmp.b _TSBytes+1
	bcs +
	sta.b _TSBytes+1
	ldx.w #(3*rlsetSize)
+
	cpx.w #$FFFF
	beq ._none
	rep #$20		; mode 'A!'
	pla
	sep #$20		; mode 'a!'
	jmp.w _RIUSQ5000	; Use that slot
._none:
	rep #$20		; mode 'A!'
	pla
	ply	; Restore SoundEffect Index
;_RIUSQ3600
	jmp.w _RIUSQ9000	; No TurboSounds Free!


;
;	* * * * * * *       QUEUE A REGULAR SOUND EFFECT       * * * * * * *
;
;	.A = Priority/Effect
;	.A = TurboSound Index + $8000
;
;	.C = 0 = SoundEffect Queued
;	   = 1 = Queue Full!
;
	; dbr 0
	; dpr 0
	; mode 'AX'
_RLIRQQueueSound:
	ldx.b SoundQueueI	; (this port) The same effect still waits: not twice
_RIQS100:
	cpx.b SoundQueueE
	beq _RIQS150
	cmp.w SoundQueue+rlserPriority,x
	beq _RIQS800
	inx
	inx
	cpx.w #lo16(SoundQueueEnd-SoundQueue)	; WrapAround?
	bne _RIQS100
	ldx.w #0
	bra _RIQS100
_RIQS150:
	ldx.b SoundQueueE	; SoundEffect Queue Full?
	inx
	inx
	cpx.w #lo16(SoundQueueEnd-SoundQueue)	; WrapAround?
	bne _RIQS200
	ldx.w #0
_RIQS200:
	cpx.b SoundQueueI
	beq _RIQS900	; YES!  CAN'T QUEUE SOUNDEFFECT!
	phx
	ldx.b SoundQueueE	; Queue SoundEffect
	sta.w SoundQueue+rlserPriority,x
	plx
	stx.b SoundQueueE
_RIQS800:
	clc
_RIQS900:
	rts

;
;	(this port) Each turbo effect's bytes per VBlank: its playback rate
;	(tools/wad2soundfx.py EFFECT_PITCH, Hz = pitch * 32000 / 4096; the
;	quieter variants $1A-$1B, $36-$4F, $50-$69 as the effect they vary) * 9 / 16
;	/ 60, rounded down; 4000 Hz where none is known.
;
TurboBPV:
	db 56,37,37,75,37,37,37,37,42,37,37,37,37,37,56,56	; $00-$0F
	db 37,37,37,37,103,37,37,44,37,84,84,84,37,37,56,37	; $10-$1F
	db 46,37,63,56,59,63,56,70,70,56,57,56,84,84,84,37	; $20-$2F
	db 37,77,56,65,102,70,37,37,56,37,46,37,63,56,59,63	; $30-$3F
	db 56,70,70,56,57,56,84,84,84,37,37,77,56,65,102,70	; $40-$4F
	db 37,37,56,37,46,37,63,56,59,63,56,70,70,56,57,56	; $50-$5F
	db 84,84,84,37,37,77,56,65,102,70,37,37,37,37,37,37	; $60-$6F
	db 37,37,37,37,37,37,37,37,37,37,37,37,37,37,37,37	; $70-$7F
