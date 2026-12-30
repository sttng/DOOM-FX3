	arch 65816
;**********************************************************************
;*                                                                    *
;*                   P R O J E C T :   REALITY_ENGINE                 *
;*                                                                    *
;*                                                  RAM1 MEMORY       *
;*                                                                    *
;**********************************************************************

	incsrc "src/include/rage.inc"
	incsrc "src/include/rle.inc"
	incsrc "src/include/snes.inc"
	incsrc "src/include/rlsound.inc"

	; extern RAM1Start,RAM1End


	%section(RAM1GSUVECTORS)

	%section(RAM1)

;
;	* * * * * * *       RAM1 VARIABLES       * * * * * * *
;
RAM1Start:

OAMA:	%ds(MaxOAMs*4)	; OAM Data Block A
OAMAA:	%ds(((MaxOAMs/16))*4)
OAMB:	%ds(RLCutSprRAM*4)	; (RLMaxCutSprOAMs of them used)

RGBData:	%ds(256*2)	; 512 bytes of RGB Data
RGBXFer:	%ds(1)	; $FF = Transfer RGB Data

JOY1:	%ds(1*2)	; Joystick Controller I
JOY1Stat:	%ds(1)	; $00=JOYSTICK,$01=MOUSE,$FF=INVALID!
MOUSE1X:	%ds(1)	; Mouse1 X Displacement
MOUSE1Y:	%ds(1)	; Mouse1 Y Displacement

View:	%ds(1)	; View being Displayed
ViewB:	%ds(1)	; View being Built

VBlankCount:	%ds(1)	; VBlank Counter (GameLoop)
	if usePAL != 0
VBlankCountF:	%ds(1)	; VBlank Counter Fraction
	endif

;
;	>>>   XFER VARIABLES   <<<
;
XFerNasty:	%ds(1)	; $FF=Transfer during ScreenON!

;
;	>>>   HARDWARE SHADOWS   <<<
;
INIDISP_S:	%ds(1)	; INIDISP Shadow
HDMAEN_S:	%ds(1)	; HDMAEN Shadow


;
;	>>>   MUSIC DRIVER VARIABLES   <<<
;
_MDSerialNum:	%ds(1)	; APU Serial Synchronization Number
_MDModule:	%ds(1*2)	; Resident Module# Loaded
_MDSong:	%ds(1*2)	; Song# Loaded
_MDLocks:	%ds(1*2)	; MusicDriver Semaphores
_MDStall:	%ds(1)	; (this port) Commands not answered in a row (musicdrv.asm _SDC520)


;
;	>>>   RGB COLOUR VARIABLES   <<<
;
RLRGBPtr:	%ds(1*2)	; Address of the palette to transfer (bit 15: none)

;
;	>>>   PLAYER VARIABLES   <<<
;
Level:	%ds(1*2)	; Current Level
_PlayerBullets:	%ds(1*2)	; #Bullets (Pistol/ChainGun)
_PlayerShells:	%ds(1*2)	; #Shells (ShotGun)
_PlayerRockets:	%ds(1*2)	; #Rockets (Rocket)
_PlayerCells:	%ds(1*2)	; #Cells (Plasma/BFG)
_PlayerHealth:	%ds(1*2)	; Player's Health
_PlayerArmor:	%ds(1*2)	; Player's Armor
_PlayerKeys:	%ds(1)	; Player's Keys
_PlayerArms:	%ds(1)	; Player's Weapons
_PlayerWeapon:	%ds(1*2)	; Player's Selected Weapon
_PlayerBackPack:	%ds(1*2)	; Player's BackPack
;
PlayerFaceOld:	%ds(1*2)	; OLD Player's Face
PlayerKeysOld:	%ds(1)	; OLD Player's Keys
PlayerArmsOld:	%ds(1)	; OLD Player's Arms
;
PlayerLevelCount:	%ds(1)	; #Ticks until 1 Second
PlayerLevelTime:	%ds(1*2)	; #Seconds in current Level
;
PlayerJoy0:	%ds(1*2)	; Player's Old JoyStick Bits


	if (RECORDDEMO|useDEMO) != 0
;
;	>>>   DEMO VARIABLES   <<<
;
DemoIndex:	%ds(1*2)	; Index into DemoData
DemoJOY:	%ds(1*2)	; JOYStickBits
DemoCount:	%ds(1*2)	; #Cycles
	endif


;
;	>>>   MENU VARIABLES   <<<
;
MenuSkillLevel:	%ds(1*2)	; 0=Easy,1=Med,2=Hrd,3=UltVio,4=Ngtmre
	if !MERGED	; (both engines in one ROM)
MenuGameMode:	%ds(1*2)	; the New Game menus' choice (title, pause menu): 0 single player; mpMULTI
	;  a multiplayer game: co-op, or gmDM (+ gmMonsters)
	endif
MenuLevelShown:	%ds(1*2)	; the pause menu's level selects: the level whose line is shown
CheatStep:	%ds(4*2)	; (this port) cheats.asm: per cheat, the next press (offset in its sequence)
CheatLevelSelect:	%ds(1*2)	; (this port) <>0: the level select cheat is on (the pause menu has Which Level?)
CheatJoyOld:	%ds(1*2)	; (this port) cheats.asm: the joypad bits of the last state seen (presses: buttons newly down)
CheatTaken:	%ds(1*2)	; (this port) cheats.asm: the buttons of presses a cheat took, while still down


;
;	>>>   SCORE VARIABLES   <<<
;
ScoreSecret:	%ds(1*2)	; -1=Player Got Episode Secret
ScoreLevelDone:	%ds(1*2)	; (this port) the level just finished (its name on the score page)
SaveLoadPending:	%ds(1*2)	; slot+1 of a game being loaded (savegame.asm)
SaveSavePending:	%ds(1*2)	; slot+1 of a game being saved (savegame.asm: finished after the level restart)
SaveMsgPending:	%ds(1*2)	; message after a save: 1 = saved, 2 = no room (savegame.asm SaveMessage)


;
;	>>>   MISCELLANEOUS VARIABLES   <<<
;
	if IDLERESET != 0
IdleCount:	%ds(1*2)	; Idle Counter
	endif


;
;	>>>   SCREEN THIRDS QUEUE (this port, rlirq.asm _RLCopyThird)   <<<
;
RQBytes:	%ds(1*2)	; Bytes in the WRAM ring, waiting for VRAM
RQHead:	%ds(1*2)	; Ring offset of the next byte to send
TQSrc:	%ds(1*2)	; (_RLCopyThird: a temporary)
TQStrip:	%ds(1*2)	; Strips of the drawn third copied so far (0-8)
TQMiscTokens:	%ds(1*2)	; Frames the GSU may start (its tasks phase) before the next A vars swap
TUpThird:	%ds(1*2)	; (FX3 line) The third being sent to VRAM (0/2/4: A/B/C)
TUpOff:	%ds(1*2)	; Its bytes sent so far
TUN:	%ds(1*2)	; (_RIBChunk: bytes of this DMA)
WeaponWait:	%ds(1*2)	; Nonzero: a weapon to send waited a blank (_RIBStream)
TQNoCopy:	%ds(1*2)	; Nonzero: _RLCopyThird copies nothing (the GSU start before a VRAM upload)

;
;	* * * * * * *       VARIABLE BLOCK TRANSFERRED TO GSU       * * * * * * *
;
RLSNESXVars:
FPSCount:	%ds(1*2)	; FramesPerSecond Counter
;
PlayerJoy:	%ds(1*2)	; Player's JoyStick Bits
PlayerMouseX:	%ds(1*2)	; X Displacement
PlayerMouseY:	%ds(1*2)	; Y Displacement
;
WeaponTypeBuilt:	%ds(1*2)	; Type of Weapon Built (wtType)
;
VBlankTotal:	%ds(1)	; VBlank Counter Total
	%ds(1)	; UNUSED
RLSNESXVarsE:

;
;	* * * * * * *       VARIABLE BLOCK TRANSFERRED FROM GSU       * * * * * * *
;
RLSNESGSUXVars:
	%cachedds(RLGSUXVars, 1, RLGSUXVarsE-RLGSUXVars)
	!RLSNESGSUXVarsO = (RLSNESGSUXVars-RLGSUXVars)	; to get GSU  from SNES
;
;	>>>   TABLE OF SOUND EFFECTS COMMANDS   <<<
;
RLSNESSounds:	%ds((MaxRLSounds*rlseSize))	; SNES Sound Effects Table
;
;	>>>   RUMBLE (this port, rumble.asm)   <<<
;
RLSNESRumbleN:	%ds(1*2)	; The GSU's requests of this frame (count, then
RLSNESRumbles:	%ds(MaxRLRumbles)	;  the requests: RLNumRumbles, RLGSURumbles)
RumbleFx:	%ds(MaxRumbles*2)	; Effect# per slot (0 = free)
RumblePos:	%ds(MaxRumbles*4)	; Per slot: left, right wave offset (0 = ended)
RumbleOut:	%ds(1*2)	; Motor strengths: right.4 | left.4
RumbleBits:	%ds(1*2)	; Bits being sent
RumbleSum:	%ds(1*2)
RumbleTemp:	%ds(1*2)


;
;	>>>   VARIABLES PRESERVED BETWEEN RESETS   <<<
;
VarsCheckSum:	%ds(1*2)	; CHECKSUM for RESTART

Vars:
RandSentry:	%ds(1*4)	; RAND sentry for RESTART
;
;	>>>   GAME GLOBALS   <<<
;
_SoundsOn:	%ds(1*2)	; $FFFF=Sound Effects ON, 0=OFF
_MusicOn:	%ds(1*2)	; $FFFF=Music ON, 0=OFF
_RumbleOn:	%ds(1*2)	; (this port) $FFFF=Rumble ON, 0=OFF
_SkillLevel:	%ds(1*2)	; 0=Easy,1=Med,2=Hrd,3=UltVio,4=Ngtmre
;
;	>>>   RESET COUNTER   <<<
;
_ResetCount:	%ds(1*2)	; Reset Counter
	if usePAL == 0
_TitleCount:	%ds(1*2)	; Title Counter
	endif
;
VarsEnd:

	if usePAL != 0
_TitleCount:	%ds(1*2)	; Title Counter
	endif


;
;	>>>   CUTTER SPRITE VARIABLES   <<<
;
WeaponPriMask:	%ds(1*2)	; PriorityMask
_MCHRGDMASP:	%ds(1*2)	; StackPointer
;
	%ds(64)	; NMIs,IRQs,ETC.
_WeaponDEFGDMAStack:	%ds(((RLCutSprRAM/8)+1)*((8*2)+2))	; DEF GDMA Stack


;
;	>>>   SOUND VARIABLES   <<<
;
SoundQueue:	%ds((MaxRLRSounds*rlserSize))	; Regular SoundEffects Queue
SoundQueueEnd:
SoundQueueVol:	%ds(1*2)	; (this port) The queue's first effect has its volume sent (rlsound.asm)
;
TSounds:	%ds((MaxRLTSounds*rlsetSize))	; Turbo SoundEffects
;
;	(this port) Each turbo sound's next block, copied from the ROM while
;	the FX is stopped (rlsound.asm _RLStageTSound): the SNES reading the
;	ROM while the FX ran garbled the samples.
;
TSStage:	%ds(MaxRLTSounds*112)	; the blocks
TSStaged:	%ds(MaxRLTSounds*rlsetSize)	; word at the slot's offset: #bytes staged (0 = none)
TSStageP:	%ds(MaxRLTSounds*rlsetSize)	; word at the slot's offset: its block's address
TSStageN:	%ds(1*2)	; the slot staged last
TSStageWant:	%ds(1*2)	; non-zero: a sound may have a block to stage
;
_MusicTurboTable:	%ds((128*rlsettSize))	; Turbo SoundEffects TurboTable


;
;	>>>   MOUSE IN PORT 2 / MOUSE TURNING (this port)   <<<
;
JOY2:	%ds(1*2)	; Mouse in port 2: buttons (bit 7 = right, bit 6 = left)
JOY2Stat:	%ds(1)	; Port 2: $01=MOUSE, $FF=no mouse
MOUSE2X:	%ds(1)	; Mouse2 X Displacement
MOUSE2Y:	%ds(1)	; Mouse2 Y Displacement
MouseTmp:	%ds(1*2)	; Mouse turn conversion temporary
PlayerMouseTurn:	%ds(1*2)	; Mouse turn since the last frame (angle units)
TintsX:	%ds(2*3)	; (this port) Tints (GSU, each frame): the IRQs' COLDATA (split screen: per half)
;
;	>>>   TITLE SCREEN MELT (this port)   <<<
;
MeltRnd:	%ds(1*2)	; RandomTable index
MeltY:	%ds(33*2)	; Column offsets (<0: frames still to wait, 224: gone)
MeltV:	%ds(33*2)	; Column BG VOFS (MeltV+2..: the offset-per-tile table)
;
;	>>>   TITLE MENUS (this port)   <<<
;
TitleLevel:	%ds(1*2)	; New Game from the title menu: the first level (episode*9)
TitleLoad:	%ds(1*2)	; <>0: Load Game from the title menu (LoadGame done)
	if !MERGED	; (both engines in one ROM)
DMLevel:	%ds(1*2)	; the deathmatch's level select (title, pause menu): its entry (dmlevels.inc)
	endif
TMenuNum:	%ds(1*2)	; Title menu shown (0-3)
TMenuItem:	%ds(1*2)	; Its item under the skull
TMenuMax:	%ds(1*2)	; Its #items
TMenuJoy:	%ds(1*2)	; Joypad bits of the last frame
TMenuFrame:	%ds(1*2)	; Frame counter (skull animation)
TMenuPtr:	%ds(1*2)	; TTLMenuData offset of the menu shown
TMenuTmp:	%ds(1*2)	; Scratch
TMenuTmp2:	%ds(1*2)	; Scratch
;
;	(this port) One RAM map: the variables both engines have come first,
;	at the same addresses in both (tools/enginecheck.py checks it); what
;	only the split screen has follows them.
;
	if !TWOPLAYERS	; (split screen)
;
;	>>>   PLAYER 2'S CONTROLLER   <<<
;
JOYP2:	%ds(1*2)	; Controller 2 (port 2), 0 = none
P2XVars:	; Player 2's PlayerAmmo .. PlayerArms (GSU P2SaveC, each frame)
P2XAmmo:	%ds(1*2)
P2XHealth:	%ds(1*2)
P2XArmor:	%ds(1*2)
P2XFace:	%ds(1*2)
P2XKeys:	%ds(1)
P2XArms:	%ds(1)
P2XVarsE:
P2KeysOld:	%ds(1*2)	; Player 2's keys shown
P2XWeapon:	%ds(1*2)	; Player 2's WeaponNext (GSU P2SaveD, each frame)
P2WeaponOld:	%ds(1*2)	; Player 2's weapon shown in the status bar
_GameMode:	%ds(1*2)	; 0 = co-op; deathmatch: gmDM (+ gmMonsters); set at a new game (rage.asm RAGEHandover, rlmenus.asm)
FragsX:	%ds(2*2)	; Frags1, Frags2 (GSU, each frame)
P2Joy:	%ds(1*2)	; Player 2's PlayerJoy, PlayerMouseX/Y, PlayerJoy0
P2MouseX:	%ds(1*2)	;  (ConvertJOY2; sent to the GSU's P2Input)
P2MouseY:	%ds(1*2)
P2Joy0:	%ds(1*2)
	endif

;
;	* * * * * * *       END OF RAM1 VARIABLES       * * * * * * *
;
RAM1End:
