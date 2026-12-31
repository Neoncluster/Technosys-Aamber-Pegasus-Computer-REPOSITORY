; Joust V072 candidate. Documentation and packaging only. V071 binary layout preserved.
; Joust V071 legs32 reconstruction from recovered V055 assembly and V057/V071 evidence.
; Assemble directly with lwasm --6809 --format=raw. Load and run at $5000.
; Matching V033s instructions recovered from its listing. Inherited V040
; code and tables without matching statements are retained as literal bytes.
; Keep absolute layout. V071 executable changes are expressed as 6809 instructions.

; READING THIS SOURCE
; This is the reconstructed V071 legs32 image for the expanded Aamber
; Pegasus. Assemble with LWASM 4.26, --6809 --format=raw. The raw image
; is 28,002 bytes at $5000-$BD61 inclusive. Execute at $5000 after the
; monitor has initialized the machine. The code uses native 6809 and PIA
; accesses, plus the running monitor's FIRQ and frame counter.
;
; Compare the output against joust_v071_legs32.bin:
; SHA-256 54966729C2F4A865DB7DFE9C47EC5811D408E39D23E3DE59A6BCC935588A2A41
;
; Follow START -> title/countdown -> LOOP -> PLAY -> ENEMIES -> FRAME.
; The main loop consumes keyboard input, advances actors and resolves
; contacts before rebuilding the visual state. RENDER -> RENDER_UPLOAD
; -> DIRTY_COMMIT (or full_copy) takes the shadow screen to live video.
; FRAMEWAIT synchronizes transfers with the monitor, not a host timer.
;
; MEMORY AND HARDWARE
; $5000       Cold entry. S is initialized to $BCE0, DP to $B9.
; $9BED-$9DEC 512-byte shadow character map (32 columns x 16 rows).
; $9DED       Resident 16-byte tile patterns and associated sprite data.
; $A36E       Temporary tile composition buffer, reused during startup.
; $A4AE-$A525 Dynamic PCG source pointers and generation flags.
; $A526       Cache lookup table for patterns with stable source addresses.
; $B392       PCG upload queue: one code byte and one pattern pointer per entry.
; $B3CE-$B5CD Saved background map, with the current wave layout.
; $B5CE       Dirty cell list, holding 16-bit addresses in the shadow map.
; $B900 page  Direct-page controls, timers, actor records and render state.
; $BDC2       Monitor TOCKS counter. FRAMEWAIT waits for its next change.
; $BE00-$BFFF Live character map. $BFFE/$BFFF double as PCG selectors
;             during briefly interrupt-masked updates and are restored.
; $E3FE/$E3FF Pixel write windows used with those temporary selectors.
; $E600/$E602 PIA registers shared by the keyboard and PCG transfers.
;
; Preserve absolute addresses. Several branches and tables refer to the
; original layout directly. FCB runs can be graphics, tables or inherited
; V040 code with surviving bytes only. A trailing address gives location,
; not type. Padding and earlier patch fragments are retained for identity.
; Monitor loading and gameplay stack depths are separate checks. The
; $BD68 assembly guard reflects the earlier monitor test, not a V071
; measurement. See JOUST_DEVELOPMENT.md and JOUST_PATCH_HISTORY.md.

        org $5000
        setdp $b9
queue   equ $b392

; Indexed offsets used with a shadow address in Y. ACTIVE_OFFSET maps the
; shadow cell to its saved background byte; SHADOW_TO_VIDEO maps it to VRAM.
ACTIVE_OFFSET equ $17E1
SHADOW_TO_VIDEO equ $2213
TITLE_WAIT equ $5091
TITLE_RELEASE equ $50A0
COLMASK_MID equ $5A32
POINTMASK_MID equ $5B32
FOOT_SPANS equ $5BB2
EGGPOINT equ $6103
PROMPT_FONT equ $6279
PROMPT_FONT_END equ $62D9
SPLASH_BOTTOM equ $62D9
SKIP_WAVE equ $6579
POP_STUB equ $657F
RENDER_UPLOAD equ $6587
UPLOAD_ONE equ $65D0
FAST_DRAW_TABLE equ $6D43
RISE_TABLE equ $99AB
FINE_GROUPS equ $99B9
SHADOW equ $9BED
SH_CELL_96 equ $9C4D
SH_CELL_98 equ $9C4F
SH_CELL_107 equ $9C58
SH_CELL_109 equ $9C5A
SH_CELL_111 equ $9C5C
SH_CELL_113 equ $9C5E
SH_CELL_115 equ $9C60
SH_CELL_124 equ $9C69
SH_CELL_126 equ $9C6B
SH_CELL_192 equ $9CAD
SH_CELL_194 equ $9CAF
SH_CELL_196 equ $9CB1
SH_CELL_198 equ $9CB3
SH_CELL_216 equ $9CC5
SH_CELL_218 equ $9CC7
SH_CELL_220 equ $9CC9
SH_CELL_222 equ $9CCB
SH_CELL_256 equ $9CED
SH_CELL_300 equ $9D19
SH_CELL_302 equ $9D1B
SH_CELL_304 equ $9D1D
SH_CELL_306 equ $9D1F
SH_CELL_335 equ $9D3C
SH_CELL_367 equ $9D5C
SH_CELL_398 equ $9D7B
SH_CELL_399 equ $9D7C
SH_CELL_416 equ $9D8D
SH_CELL_448 equ $9DAD
SH_CELL_480 equ $9DCD
SH_CELL_481 equ $9DCE
SH_CELL_482 equ $9DCF
SH_CELL_483 equ $9DD0
SH_CELL_484 equ $9DD1
SH_CELL_485 equ $9DD2
SH_CELL_489 equ $9DD6
SH_CELL_490 equ $9DD7
SH_CELL_491 equ $9DD8
SH_CELL_492 equ $9DD9
SH_CELL_493 equ $9DDA
SH_CELL_494 equ $9DDB
SH_CELL_500 equ $9DE1
SH_CELL_507 equ $9DE8
SH_CELL_508 equ $9DE9
SHADOW_END equ $9DED
STATIC equ $9DED
TILEBUFFER equ $A36E
SLOT_KEYS equ $A4AE
SLOT_FLAGS equ $A4FE
HASH_TABLE equ $A526
UPLOAD_QUEUE equ $B392
ACTIVE_BG equ $B3CE
DIRTY_LIST equ $B5CE
CREST_MASKS equ $B79C
CREST_OFFSETS equ $B7A4
CREST_RISE_TABLE equ $B7C4
CREST_X equ $B842
CREST_Y equ $B843
CREST_CELL equ $B844
CREST_FOUND equ $B845
CREST_LASTLIST equ $B846
CREST_SOURCE_KEY equ $B848
CREST_PHASE_KEY equ $B84A
CREST_CACHECODE equ $B84C
CREST_BITMAP equ $B84D
CREST_LIST equ $B85D

; Assembler direct-page symbols use full addresses with DP fixed at $B9.
TOTALLO equ $B900
TOTALHI equ $B901
RATEHI equ $B903
PAIR_DX equ $B904
LANCE_FIRST equ $B905
LANCE_SECOND equ $B906
GRAV_OVERRIDE equ $B907
WAS_GROUND equ $B908
PATNO equ $B909
LIVES equ $B90A
WAVE equ $B90B
SCOREHI equ $B90C
SCORELO equ $B90D
SCORECARRY equ $B90E
FLAPOLD equ $B90F
TICK equ $B910
OVER equ $B911
INVUL equ $B912
LAST equ $B913
KEYS equ $B914
OLDY equ $B915
OLDX equ $B916
NEWMASK equ $B918
CENTER equ $B91A
AIOFF equ $B91B
KEYRAW equ $B91D
DX equ $B91F
DY equ $B920
COL0 equ $B921
COL equ $B922
ROWS equ $B923
POSEID equ $B925
PHASE equ $B926
OLDKEYFLAG equ $B928
OVERFLOW equ $B92C
OLDPORTA equ $B92E
OLDPORTB equ $B92F
OLDLINES equ $B930
OLDCLOCK equ $B931
OLDCURSOR equ $B932
OLDECHO equ $B933
BANK equ $B937
NEXTCODE equ $B938
TILEROW equ $B93C
SCORETOP equ $B93E
HIGHTOP equ $B93F
HIGHLO equ $B940
HIGHSCORE equ $B941
WAVETIME equ $B942
WAVEFLAGS equ $B943
EGGCHAIN equ $B944
DELAY equ $B945
SKIDT equ $B946
SPAWNWAIT equ $B947
TROLLTIME equ $B948
WAVEMOD equ $B949
SURVIVE equ $B94A
WAVEAGE equ $B94B
TROLLCOL equ $B94C
TROLLED equ $B94E
BATCH equ $B94F
CACHECOUNT0 equ $B950
CACHECOUNT1 equ $B951
BGVALID equ $B954
BGFLAGS equ $B955
BGOVER equ $B956
FULLCOPY equ $B957
FASTCODE equ $B958
FASTCOL equ $B95A
FREECODE equ $B95B
PHYSCODE equ $B95C
KEY_READY equ $B95D
KEY_DOWN equ $B95E
FLAP_PENDING equ $B95F
HUD_SCORETOP equ $B960
HUD_SCOREHI equ $B961
HUD_LIVES equ $B963
HUD_WAVE equ $B964
HUD_CHANGED equ $B965
GLYPH_GEN equ $B966
GLYPH_PREV equ $B967
NEWPTR equ $B970
ROWBASE equ $B972
PHASEWORD equ $B97A
CACHEPTR equ $B986
LISTPTR equ $B988
OLDLISTEND equ $B98A
FASTPTR equ $B98E
HASH_PTR equ $B990
FREEPTR equ $B992
MAPCELL equ $B996

; Actors are 15-byte records. Common offsets used below: 0/1 position,
; 2/3 horizontal/vertical velocity, 4 facing, 5 flap timer, 6 state,
; 7 grounded flag, 9 fractional Y, 11 enemy type, 14 walk phase.
; Offsets 8, 12 and 13 depend on the actor and its current behavior.
PLAYER equ $B998
PLAYER_Y equ $B999
PLAYER_FLAP equ $B99D
PLAYER_STATE equ $B99E
PLAYER_GROUND equ $B99F
ENEMY0 equ $B9A7
ENEMY0_STATE equ $B9AD
ENEMY0_TIMER equ $B9AF
ENEMY1 equ $B9B6
ENEMY1_STATE equ $B9BC
ENEMY1_TIMER equ $B9BE
ENEMY1_TYPE equ $B9C1
ENEMY2 equ $B9C5
ENEMY2_STATE equ $B9CB
ENEMY2_TIMER equ $B9CD
ENEMY2_TYPE equ $B9D0
ENEMY3 equ $B9D4
ENEMY3_STATE equ $B9DA
ENEMY3_TIMER equ $B9DC
ENEMY3_TYPE equ $B9DF
FXTIME equ $B9E3
FXCELL equ $B9E4
XPHASE equ $B9E6
SIDE_SPAN_PTRS equ $B9E8
GRIP_TOP equ $BAE8
SPLASH_TIME equ $BAE9
SPLASH_COL equ $BAEA
SPLASH_PATTERNS equ $BAEB
GRIP_PATTERNS equ $BB0B
COUNT_CODES equ $BBF4

; Entry

; Cold start. Save the monitor flags used by EXIT, inhibit monitor
; keyboard/cursor/clock/echo activity, and select the 16-row display.
START:
        ORCC #$50
        LDS #$BCE0
        LDA #$B9
        TFR A,DP
        ORCC #$50
        LDA >$BDDE
        STA <OLDKEYFLAG
        LDA >$BDD7
        STA <OLDCURSOR
        LDA >$BDD5
        STA <OLDCLOCK
        LDA >$BDE0
        STA <OLDECHO
        LDA >$BDF8
        STA <OLDLINES
        LDA #$FF
        STA >$BDDE
        LDA #$FF
        STA >$BDD7
        CLR >$BDD5
        CLR >$BDE0
        LDA #$10
        STA >$BDF8
        LDA #$07
        STA >$E602
        JSR credit_boot
        CLR <PATNO

; Install 88 resident glyphs after the credit. startup_tile shares one
; monitor frame wait between two adjacent glyph uploads.
UPLOAD:
        LDA <PATNO
        JSR startup_tile
        INC <PATNO
        LDA <PATNO
        CMPA #$58
        BLO UPLOAD
        LDA #$D8
        STA <FREECODE
        LDX #SLOT_FLAGS
        STX <FREEPTR
        LDA #$01
        STA <GLYPH_GEN
        CLR <CACHECOUNT0
        CLR <CACHECOUNT1
        BRA BOOT_RESIDENT_DEFER

; Use the invulnerability counter to gate the normal water-troll update.
GRACE_TROLL:
        TST <INVUL
        LBEQ TROLL_STEP
        DEC <INVUL

        ifne *-$506C
        error alignment_506C
        endc
        jmp $a92c

; Unmask FIRQ and enter title setup beyond the platform-exit helper.
BOOT_RESIDENT_DEFER:
        LDA #$FF
        STA >$E600
        ANDCC #$BF

        ifne *-$5076
        error alignment_5076
        endc
        bra $508c
; Keep the existing direction for twelve updates after walking off an edge.
; Do not overwrite a queued takeoff or arm the timer for a standing bird.
platform_exit_walk
        tst 7,x
        beq platform_exit_done
        tst 2,x
        beq platform_exit_done
        tst 8,x
        bmi platform_exit_done
        lda #12
        sta 8,x
platform_exit_done
        jmp WALK_STEP

        zmb $508c-*
        CLR <BANK

        ifne *-$508E
        error alignment_508E
        endc
        jsr $a749

        ifne *-$5091
        error alignment_5091
        endc
        jsr $aea0
        LDA <KEYS
        BITA #$08
        LBNE EXIT
        BITA #$04
        BEQ TITLE_WAIT

        ifne *-$50A0
        error alignment_50A0
        endc
        jsr title_keys
        LDA <KEYS
        BITA #$04
        BNE TITLE_RELEASE

        ifne *-$50A9
        error alignment_50A9
        endc
        jsr $a8d5
        JSR COUNT_PREP
        CLR <KEY_READY
        CLR <BGVALID
        CLR <DELAY
        CLR <RATEHI
        CLR <TOTALLO
        CLR <TOTALHI
        LDA #$03
        STA <LIVES
        LDA #$01
        STA <WAVE
        CLR <SCORETOP
        CLR <SCOREHI
        CLR <SCORELO
        CLR <FLAPOLD
        CLR <TICK
        CLR <OVER
        CLR <EGGCHAIN
        JSR START_COUNTDOWN
        NOP
        NOP
        NOP
        NOP
        NOP
        NOP

; The render-time keyboard poll can supply this update's sample. Fall
; back to a fresh scan if it did not set KEY_READY.
LOOP:
        TST <KEY_READY
        BEQ LOOP_SCAN
        CLR <KEY_READY
        BRA LOOP_KEYS
LOOP_SCAN:
        JSR SCAN
LOOP_KEYS:
        JSR LATCH_KEYS
        LDA <KEYS
        BITA #$08
        LBNE EXIT
        TST <OVER

        ifne *-$50F2
        error alignment_50F2
        endc
        lbne $a956
        JSR wave_key_test
        NOP
        BNE SKIP_RELEASE
        TST <LAST
        BNE PLAY
        INC <LAST
        LDA <PLAYER_STATE
        CMPA #$01
        BNE PLAY
        JMP SKIP_WAVE
SKIP_RELEASE:
        CLR <LAST

; Advance effect and wave timers before dispatching the player state.
; State 0 is absent/dead, 1 is active and 3 is the rising spawn.
PLAY:
        JSR WATER_AGE

        ifne *-$5110
        error alignment_5110
        endc
        jsr $a742
FX_AGE_DONE:
        INC <TICK
        INC <WAVETIME
        BNE WAVE_AGE_OK
        INC <WAVEAGE
WAVE_AGE_OK:
        TST <DELAY
        BEQ NOINV
        DEC <DELAY
NOINV:
        LDA <PLAYER_STATE
        CMPA #$03
        BEQ PLAYER_RISING
        TSTA
        BNE PLAYER_ACTIVE
        CLR <FLAP_PENDING
        TST <DELAY
        BNE DEATH_WAIT
        TST <LIVES
        BNE DEATH_RESPAWN
        LDA #$01
        STA <OVER
        LDA #$01
        STA <FLAPOLD
        LBRA FRAME
DEATH_RESPAWN:
        JSR RESPAWN
        LDA #$03
        STA <PLAYER_STATE
        LDA #$07
        STA <SPAWNWAIT
        LBRA ENEMIES

; V071 grants 45 game updates of arrival immunity when the rise ends.
PLAYER_RISING:
        CLR <FLAP_PENDING
        DEC <SPAWNWAIT
        BNE DEATH_WAIT
        LDA #$01
        STA <PLAYER_STATE
        LDA #$2D
        STA <INVUL
DEATH_WAIT:
        LBRA ENEMIES

; Steer, resolve the flap request and integrate position for the live rider.
PLAYER_ACTIVE:
        LDX #PLAYER
        TST 13,X
        BEQ PLAYER_STEER
        DEC 13,X
        BRA H_DONE
PLAYER_STEER:
        TST 7,X
        BEQ AIR_STEER
        JSR GROUND_STEER
        BRA H_DONE
AIR_STEER:
        CLR <SKIDT
        LDA <KEYS
        ANDA #$03
        CMPA #$01
        BNE AIR_RIGHT
        CLR 4,X
        BRA H_DONE
AIR_RIGHT:
        CMPA #$02
        BNE H_DONE
        LDA #$01
        STA 4,X
H_DONE:
        TST <FLAP_PENDING
        BNE NEW_FLAP
        LDA <KEYS
        BITA #$04
        BEQ RELEASE
        BRA HOLD_FLAP
NEW_FLAP:
        DEC <FLAP_PENDING
        LDA #$01
        STA <FLAPOLD
        TST 7,X
        BNE DO_PLAYER_FLAP
        LDA <KEYS
        ANDA #$03
        CMPA #$01
        BNE THRUST_RIGHT
        LDA 2,X
        SUBA #$01
        CMPA #$FC
        BGE LEFT_FLAP_SAVE
        LDA #$FC
LEFT_FLAP_SAVE:
        STA 2,X
        BRA DO_PLAYER_FLAP
THRUST_RIGHT:
        CMPA #$02
        BNE DO_PLAYER_FLAP
        LDA 2,X
        ADDA #$01
        CMPA #$04
        BLE RIGHT_FLAP_SAVE
        LDA #$04
RIGHT_FLAP_SAVE:
        STA 2,X
DO_PLAYER_FLAP:
        TST 7,X
        BEQ FLAP_FACE_DONE
        LDA <KEYS
        ANDA #$03
        CMPA #$01
        BNE FLAP_FACE_RIGHT
        CLR 4,X
        BRA FLAP_FACE_DONE
FLAP_FACE_RIGHT:
        CMPA #$02
        BNE FLAP_FACE_DONE
        LDA #$01
        STA 4,X
FLAP_FACE_DONE:
        LDA 5,X
        PSHS A
        JSR FLAP
        PULS A
        TSTA
        BEQ FLAP_DRAIN
        STA 5,X
FLAP_DRAIN:
        TST <FLAP_PENDING
        BEQ PMOVE
        CLR 7,X
        BRA NEW_FLAP
HOLD_FLAP:
        BRA PMOVE
RELEASE:
        TST <FLAPOLD
        BEQ PMOVE
        CLR <FLAPOLD
        CLR 10,X
PMOVE:
        JSR PLAYER_PHYS
        TST 7,X
        BEQ RESET_RUN_AGE
        TST 2,X
        BNE RUN_AGE_DONE
RESET_RUN_AGE:
        CLR <SKIDT
RUN_AGE_DONE:
        JSR PLAYER_WALK_STEP
        LDA 1,X
        CMPA #$C8
        BLO CHECK_TROLL
        JSR DEATH
        BRA ENEMIES
CHECK_TROLL:
        JSR GRACE_TROLL
        TST <OVER
        LBNE FRAME

; Update four actor slots, then resolve their six unordered pairs.
; A wave ends when the player is active and all four slots are empty.
ENEMIES:
        JSR BAITER_CHECK
        LDX #ENEMY0
        LDA #$00
        STA <AIOFF
        JSR ENEMY_STEP
        TST <OVER
        LBNE FRAME
        LDX #ENEMY1
        LDA #$0D
        STA <AIOFF
        JSR ENEMY_STEP
        TST <OVER
        LBNE FRAME
        LDX #ENEMY2
        LDA #$1A
        STA <AIOFF
        JSR ENEMY_STEP
        TST <OVER
        LBNE FRAME
        LDX #ENEMY3
        LDA #$27
        STA <AIOFF
        JSR ENEMY_STEP
        TST <OVER
        LBNE FRAME
        LDU #ENEMY0
        LDX #ENEMY1
        JSR ENEMY_PAIR
        LDU #ENEMY0
        LDX #ENEMY2
        JSR ENEMY_PAIR
        LDU #ENEMY0
        LDX #ENEMY3
        JSR ENEMY_PAIR
        LDU #ENEMY1
        LDX #ENEMY2
        JSR ENEMY_PAIR
        LDU #ENEMY1
        LDX #ENEMY3
        JSR ENEMY_PAIR
        LDU #ENEMY2
        LDX #ENEMY3
        JSR ENEMY_PAIR
        LDA <PLAYER_STATE
        CMPA #$01
        BNE FRAME
        TST <ENEMY0_STATE
        BNE FRAME
        TST <ENEMY1_STATE
        BNE FRAME
        TST <ENEMY2_STATE
        BNE FRAME
        TST >ENEMY3_STATE
        BNE FRAME
        LDA <WAVEMOD
        CMPA #$02
        BNE NO_SURVIVE_BONUS
        TST <SURVIVE
        BEQ NO_SURVIVE_BONUS
        LDA #$50
        JSR ADD_SCORE
        LDA #$50
        JSR ADD_SCORE
        LDA #$50
        JSR ADD_SCORE
        LDA #$50
        JSR ADD_SCORE
        LDA #$50
        JSR ADD_SCORE
        LDA #$50
        JSR ADD_SCORE
NO_SURVIVE_BONUS:
        INC <WAVE
        LDA <WAVE
        CMPA #$64
        BLO WAVECAP
        LDA #$01
        STA <WAVE
WAVECAP:
        JSR NEW_WAVE

; Finish the update by composing and committing the display.
FRAME:
        JSR RENDER
        LBRA LOOP

; Wait for a frame, restore the saved monitor flags, switch DP back
; to $BD and return through the monitor vector at $F822.
EXIT:
        JSR FRAMEWAIT
        ORCC #$50
        LDA <OLDKEYFLAG
        STA >$BDDE
        LDA <OLDCURSOR
        STA >$BDD7
        LDA <OLDCLOCK
        STA >$BDD5
        LDA <OLDECHO
        STA >$BDE0
        LDA <OLDLINES
        STA >$BDF8
        LDA #$05
        STA >$E602
        LDA #$BD
        TFR A,DP
        ANDCC #$BF
        JMP [$F822]

; Place a fresh actor at X=$70, Y=$B8 and clear motion and animation state.
RESPAWN:
        CLR <SKIDT
        LDX #PLAYER
        LDA #$70
        STA 0,X
        LDA #$B8
        STA 1,X
        CLR 2,X
        CLR 3,X
        CLR 5,X
        CLR 7,X
        CLR 8,X
        CLR 9,X
        CLR 10,X
        CLR 11,X
        CLR 12,X
        CLR 13,X
        CLR 14,X
        LDA #$01
        STA 4,X
        LDA #$01
        STA 6,X
        STA 7,X
        LDA #$01
        STA <INVUL
        RTS

; Reset per-wave timers and seed enemy records. The 1-based five-wave
; cycle selects the enabled ledges and contributes to the wave rules.
NEW_WAVE:
        CLR <WAVETIME
        CLR <WAVEAGE
        CLR <EGGCHAIN
        CLR <TROLLTIME
        CLR <TROLLED
        LDA #$01
        STA <SURVIVE
        LDA #$0F
        STA <WAVEFLAGS
        LDA <WAVE
MOD5:
        CMPA #$06
        BLO MOD_DONE
        SUBA #$05
        BRA MOD5
MOD_DONE:
        STA <WAVEMOD
        LDA <WAVE
        CMPA #$06
        BLO KEEP_CLIFFS
        LDA <WAVEMOD
        CMPA #$04
        BNE CHECK_CLIFF_2
        LDA #$0A
        STA <WAVEFLAGS
        BRA KEEP_CLIFFS
CHECK_CLIFF_2:
        CMPA #$01
        BNE KEEP_CLIFFS
        LDA #$0D
        STA <WAVEFLAGS
KEEP_CLIFFS:
        LDX #ENEMY0
        LDA #$08
        STA 0,X
        LDA #$18
        STA 1,X
        CLR 2,X
        CLR 3,X
        CLR 5,X
        CLR 7,X
        CLR 8,X
        CLR 9,X
        CLR 10,X
        CLR 11,X
        CLR 12,X
        CLR 13,X
        CLR 14,X
        LDA #$01
        STA 4,X
        LDA #$01
        STA 6,X
        STA 7,X
        LDX #ENEMY1
        LDA #$D0
        STA 0,X
        LDA #$48
        STA 1,X
        CLR 2,X
        CLR 3,X
        CLR 5,X
        CLR 7,X
        CLR 8,X
        CLR 9,X
        CLR 10,X
        CLR 11,X
        CLR 12,X
        CLR 13,X
        CLR 14,X
        LDA #$00
        STA 4,X
        LDA #$01
        STA 6,X
        STA 7,X
        LDX #ENEMY2
        LDA #$70
        STA 0,X
        LDA #$78
        STA 1,X
        CLR 2,X
        CLR 3,X
        CLR 5,X
        CLR 7,X
        CLR 8,X
        CLR 9,X
        CLR 10,X
        CLR 11,X
        CLR 12,X
        CLR 13,X
        CLR 14,X
        LDA #$00
        STA 4,X
        LDA #$01
        STA 6,X
        STA 7,X
        LDX #ENEMY3
        LDA #$E8
        STA 0,X
        LDA #$18
        STA 1,X
        CLR 2,X
        CLR 3,X
        CLR 5,X
        CLR 7,X
        CLR 8,X
        CLR 9,X
        CLR 10,X
        CLR 11,X
        CLR 12,X
        CLR 13,X
        CLR 14,X
        LDA #$00
        STA 4,X
        LDA #$01
        STA 6,X
        STA 7,X
        LDA <WAVE
        CMPA #$01
        BNE NW_MORE
        CLR >ENEMY3_STATE
        BRA NW_DONE
NW_MORE:
        CMPA #$04
        BLO NW_DONE
        LDA #$01
        STA >ENEMY1_TYPE
        LDA #$01
        STA >ENEMY2_TYPE
        LDA <WAVEMOD
        CMPA #$05
        BNE NW_PTERO
        LDA #$02
        STA <ENEMY0_STATE
        LDA #$00
        STA <ENEMY0_TIMER
        LDA #$02
        STA <ENEMY1_STATE
        LDA #$00
        STA <ENEMY1_TIMER
        LDA #$02
        STA <ENEMY2_STATE
        LDA #$00
        STA <ENEMY2_TIMER
        LDA #$02
        STA >ENEMY3_STATE
        LDA #$00
        STA >ENEMY3_TIMER
        BRA NW_DONE
NW_PTERO:
        LDA <WAVE
        CMPA #$06
        BLO NW_DONE
        LDA #$02
        STA >ENEMY2_TYPE
        LDA <WAVEMOD
        CMPA #$03
        BNE NW_DONE
        LDA #$03
        STA >ENEMY3_TYPE
NW_DONE:
        RTS

; Remove the active player and hand off to the delayed respawn/game-over path.
DEATH:
        LDA <PLAYER_STATE
        CMPA #$01
        BNE DEATH_DONE
        CLR <FLAP_PENDING
        PSHS X
        LDX #PLAYER
        JSR PLAYER_FX_SPAWN
        PULS X
        CLR <PLAYER_STATE
        CLR <SURVIVE
        CLR <TROLLTIME
        CLR <TROLLED
        DEC <LIVES
DEATH_DONE:
        RTS

; Share the flap impulse logic between player and enemy actor records.
FLAP:
        TST 7,X
        BEQ AIR_IMPULSE
        LDA #$D0
        BRA SAVE_IMPULSE
AIR_IMPULSE:
        LDA 10,X
        CMPA #$10
        BLS LIFT_AGE
        LDA #$10
LIFT_AGE:
        SUBA #$28
        ADDA 3,X
        CMPA #$B8
        BGE SAVE_IMPULSE
        LDA #$B8
SAVE_IMPULSE:
        STA 3,X
        CLR 12,X
        CLR 10,X
        LDA #$05
        STA 5,X
        RTS

; Player-specific integration and landing handling wrap the common physics.
PLAYER_PHYS:
        LDA 7,X
        STA <WAS_GROUND
        LDA #$04
        STA <GRAV_OVERRIDE
        LDA <KEYS
        BITA #$04
        BNE PLAYER_INTEGRATE
        LDA #$08
        STA <GRAV_OVERRIDE
PLAYER_INTEGRATE:
        JSR AGE_FLAP
        JSR PHYS_CORE
        TST <WAS_GROUND
        BNE PLAYER_PHYS_DONE
        TST 7,X
        BEQ PLAYER_PHYS_DONE
        CLR 5,X
        LDA 2,X
        BEQ PLAYER_PHYS_DONE
        BMI LAND_FACE_LEFT
        LDA #$01
        STA 4,X
        BRA PLAYER_PHYS_DONE
LAND_FACE_LEFT:
        CLR 4,X
PLAYER_PHYS_DONE:
        RTS

; Apply ground acceleration, braking or skid behavior from the current keys.
GROUND_STEER:
        TST 12,X
        BNE GROUND_SKID_INPUT
GROUND_READ_KEYS:
        LDA <KEYS
        ANDA #$03
        CMPA #$01
        BEQ GROUND_LEFT
        CMPA #$02
        BEQ GROUND_RIGHT
        BRA GROUND_BRAKE
GROUND_LEFT:
        LDA 2,X
        BGT GROUND_BRAKE
        CLR 4,X
        BRA GROUND_ACCEL
GROUND_RIGHT:
        LDA 2,X
        BMI GROUND_BRAKE
        LDA #$01
        STA 4,X
GROUND_ACCEL:
        LDA <SKIDT
        CMPA #$09
        BHS GROUND_SPEED
        INCA
        STA <SKIDT
GROUND_SPEED:
        CMPA #$04
        BLO GROUND_SPEED1
        CMPA #$07
        BLO GROUND_SPEED2
        LDA #$03
        BRA GROUND_SIGN
GROUND_SPEED2:
        LDA #$02
        BRA GROUND_SIGN
GROUND_SPEED1:
        LDA #$01
GROUND_SIGN:
        TST 4,X
        BNE GROUND_SAVE
        NEGA
        BRA GROUND_SAVE
GROUND_BRAKE:
        LDA 2,X
        BEQ GROUND_STOP
        LDA <SKIDT
        CMPA #$09
        BLO GROUND_LOW_BRAKE
        LDA 2,X
        CMPA #$03
        BGE GROUND_START_SKID
        CMPA #$FD
        BGT GROUND_LOW_BRAKE
GROUND_START_SKID:
        LDA #$01
        STA 12,X
        CLR <SKIDT
        BRA GROUND_DECEL
GROUND_LOW_BRAKE:
        CLR <SKIDT
        BRA GROUND_DECEL
GROUND_SKID_INPUT:
        LDA <KEYS
        ANDA #$03
        CMPA #$01
        BEQ SKID_RESUME_LEFT
        CMPA #$02
        BNE GROUND_SKID_BRAKE
        LDA 2,X
        BLE GROUND_SKID_BRAKE
        BRA SKID_RESUME
SKID_RESUME_LEFT:
        LDA 2,X
        BGE GROUND_SKID_BRAKE
        NEGA
SKID_RESUME:
        CLR 12,X
        LDB #$00
        CMPA #$02
        BLO SKID_RESUME_AGE
        LDB #$03
        CMPA #$03
        BLO SKID_RESUME_AGE
        LDB #$06
SKID_RESUME_AGE:
        STB <SKIDT
        LBRA GROUND_READ_KEYS
GROUND_SKID_BRAKE:
        CLR <SKIDT
        LDA <TICK
        ANDA #$01
        BNE GROUND_DONE
GROUND_DECEL:
        LDA 2,X
        BEQ GROUND_STOP
        BMI GROUND_DECEL_NEG
        DECA
        BRA GROUND_SAVE
GROUND_DECEL_NEG:
        INCA
GROUND_SAVE:
        STA 2,X
        TSTA
        BNE GROUND_DONE
GROUND_STOP:
        CLR 12,X
        CLR <SKIDT
GROUND_DONE:
        RTS
PLAYER_WALK_STEP:
        TST 7,X
        BEQ WALK_RESET
        TST 12,X
        BNE WALK_RESET
        LDA 2,X
        BEQ PLAYER_WALK_DONE
        BPL PLAYER_WALK_POS
        NEGA
PLAYER_WALK_POS:
        ASLA
        BRA WALK_POS
PLAYER_WALK_DONE:
        RTS

; Update the actor's walk-phase field for the renderer.
WALK_STEP:
        TST 7,X
        BEQ WALK_RESET
        TST 12,X
        BNE WALK_RESET
        LDA 2,X
        BEQ WALK_RESET
        BPL WALK_POS
        NEGA
WALK_POS:
        ADDA 14,X
        ANDA #$0F
        STA 14,X
        RTS
WALK_RESET:
        CLR 14,X
        RTS
AGE_FLAP:
        LDA 10,X
        CMPA #$10
        BHS AGE_DONE
        INC 10,X
AGE_DONE:
        RTS

; Common actor integration. X points to the actor. Advance X, resolve side
; contact, apply gravity, then integrate Y with a four-bit fractional carry.
PHYS:
        JSR AGE_FLAP
        CLR <GRAV_OVERRIDE
PHYS_CORE:
        LDA 0,X
        STA <OLDX
        ADDA 2,X
        STA 0,X
        JSR HIT_SIDE
        TST 5,X
        BEQ NOSTROKE
        DEC 5,X
NOSTROKE:
        LDA <GRAV_OVERRIDE
        BEQ TIMER_GRAVITY
        ADDA 3,X
        BRA GRAV_CAP
TIMER_GRAVITY:
        LDA 5,X
        CMPA #$03
        BLO GRAV_UP
        LDA 3,X
        ADDA #$02
        BRA GRAV_CAP
GRAV_UP:
        LDA 3,X
        ADDA #$04
GRAV_CAP:
        CMPA #$48
        BLE GRAV_SAVE
        LDA #$48
GRAV_SAVE:
        STA 3,X
        LDA 1,X
        STA <OLDY
        CLR 7,X
        LDA 3,X
        ADDA 9,X
        TFR A,B
        ANDA #$0F
        STA 9,X
        TFR B,A
        ASRA
        ASRA
        ASRA
        ASRA
        BMI UP
        ADDA 1,X
        CMPA #$C8
        BLO STOREY
        LDA #$C8
        CLR 9,X
        BRA STOREY
UP:
        ADDA 1,X
        BHS HIT_CEILING
        BRA STOREY
HIT_CEILING:
        LDA 3,X
        NEGA
        STA 3,X
        CLRA
        CLR 9,X
STOREY:
        STA 1,X
        TST <NEWMASK
        LBEQ PHYS_DONE
        LDA 3,X
        LBMI HIT_UNDER
        LDA 1,X
        SUBA #$18
        CMPA #$06
        BLO LAND_LEVEL0
        SUBA #$30
        CMPA #$06
        BLO LAND_LEVEL1
        SUBA #$30
        CMPA #$06
        BLO LAND_LEVEL2
        SUBA #$40
        CMPA #$06
        BHS HIT_UNDER
        LDA #$B8
        LDB #$08
        BRA LAND_CHECK
LAND_LEVEL0:
        LDA #$18
        LDB #$01
        BRA LAND_CHECK
LAND_LEVEL1:
        LDA #$48
        LDB #$02
        BRA LAND_CHECK
LAND_LEVEL2:
        LDA #$78
        LDB #$04

; Test downward crossing against the active ledge and the pose's foot span.
LAND_CHECK:
        CMPA <OLDY
        BLO HIT_UNDER
        STB <PHASE
        ANDB <NEWMASK
        BEQ HIT_UNDER
        STA <DX
        JSR LAND_FOOTMASK
        ANDA <PHASE
        BEQ HIT_UNDER
        LDA <DX
        STA 1,X
        LDA 6,X
        CMPA #$02
        LBEQ EGG_LAND
        CLR 3,X
        CLR 9,X
        LDA #$01
        STA 7,X
        LBRA PHYS_DONE

; Handle underside contact while an actor is moving upward.
HIT_UNDER:
        LDA 1,X
        CMPA #$13
        LBLO PHYS_DONE
        CMPA #$30
        BLO BODY_LEVEL0
        CMPA #$43
        LBLO PHYS_DONE
        CMPA #$60
        BLO BODY_LEVEL1
        CMPA #$73
        LBLO PHYS_DONE
        CMPA #$90
        BLO BODY_LEVEL2
        CMPA #$B3
        LBLO PHYS_DONE
        CMPA #$D0
        LBHS PHYS_DONE
        LDA #$D3
        LDB #$08
        BRA BODY_START
BODY_LEVEL0:
        LDA #$33
        LDB #$01
        BRA BODY_START
BODY_LEVEL1:
        LDA #$63
        LDB #$02
        BRA BODY_START
BODY_LEVEL2:
        LDA #$93
        LDB #$04

; Test the swept body span on the relevant ledge tier.
BODY_START:
        STA <DX
        STB <PHASE
        ANDB <NEWMASK
        LBEQ PHYS_DONE
        JSR COLLISION_AIRPOSE
        LDA <OLDY
        STA <DY
        JSR BODY_CONTACT
        BNE BODY_OVERLAP
        LDA <DY
        CMPA 1,X
        LBEQ PHYS_DONE
        BLO BODY_DOWN_SWEEP
BODY_UP_SWEEP:
        DEC <DY
        JSR BODY_CONTACT
        BNE BODY_PUSH_DOWN
        LDA <DY
        CMPA 1,X
        BHI BODY_UP_SWEEP
        LBRA PHYS_DONE
BODY_DOWN_SWEEP:
        INC <DY
        JSR BODY_CONTACT
        BNE BODY_PUSH_UP
        LDA <DY
        CMPA 1,X
        BLO BODY_DOWN_SWEEP
        LBRA PHYS_DONE
BODY_OVERLAP:
        LDA 1,X
        STA <DY
        JSR BODY_CONTACT
        LBEQ PHYS_DONE
        LDA <DX
        SUBA #$11
        CMPA <DY
        BHI BODY_PUSH_UP
BODY_PUSH_DOWN:
        INC <DY
        JSR BODY_CONTACT
        BNE BODY_PUSH_DOWN
        LDA <DY
        STA 1,X
        CLR 9,X
        LDA 3,X
        BPL BODY_DOWN_SAVE
        NEGA
        LSRA
BODY_DOWN_SAVE:
        STA 3,X
        LBRA PHYS_DONE
BODY_PUSH_UP:
        DEC <DY
        JSR BODY_CONTACT
        BNE BODY_PUSH_UP
        LDA <DY
        STA 1,X
        CLR 9,X
        LDA 3,X
        BMI BODY_UP_SAVE
        LSRA
        NEGA
BODY_UP_SAVE:
        STA 3,X
        LBRA PHYS_DONE
BODY_CONTACT:
        LDA <DX
        SUBA <DY
        JSR CONTACT_SPAN
        BEQ BODY_CONTACT_DONE
        LDA 0,X
        JSR SPAN_MASK
        ANDA <PHASE
BODY_CONTACT_DONE:
        RTS

; Apply egg drag and bounce on landing before checking for rest.
EGG_LAND:
        LDA 2,X
        BEQ EGG_VY
        BMI EGG_DRAG_NEG
        DECA
        BRA EGG_DRAG_SAVE
EGG_DRAG_NEG:
        INCA
EGG_DRAG_SAVE:
        STA 2,X
EGG_VY:
        LDA 3,X
        CMPA #$14
        BLO EGG_REST
        LSRA
        LSRA
        NEGA
        STA 3,X
        CLR 9,X
        RTS
EGG_REST:
        CLR 3,X
        CLR 9,X
        TST 2,X
        BNE PHYS_DONE
        LDA #$01
        STA 7,X
PHYS_DONE:
        RTS

; Platform-side collision path used by common physics. Specialized
; pterodactyl flight uses pt_blocked instead.
HIT_SIDE:
        LDU #COLMASK_MID
        LDA 0,X
        JSR COLLISION_X
        EORA #$80
        LDA A,U
        ANDA <WAVEFLAGS
        STA <NEWMASK
        LBEQ SIDE_DONE
        LDA <OLDX
        CMPA 0,X
        LBEQ SIDE_DONE
        LDA 1,X
        SUBA #$19
        CMPA #$12
        BLO SIDE_LEVEL0
        SUBA #$30
        CMPA #$12
        BLO SIDE_LEVEL1
        SUBA #$30
        CMPA #$12
        BLO SIDE_LEVEL2
        SUBA #$40
        CMPA #$12
        LBHS SIDE_DONE
        LDA #$D3
        LDB #$08
        BRA SIDE_CHECK
SIDE_LEVEL0:
        LDA #$33
        LDB #$01
        BRA SIDE_CHECK
SIDE_LEVEL1:
        LDA #$63
        LDB #$02
        BRA SIDE_CHECK
SIDE_LEVEL2:
        LDA #$93
        LDB #$04
SIDE_CHECK:
        STB <PHASE
        ANDB <NEWMASK
        LBEQ SIDE_DONE
        SUBA 1,X
        STA <DX
        JSR COLLISION_SIDEPOSE
        LDA <DX
        JSR SIDE_CONTACT_SPAN
        LBEQ SIDE_DONE
        LDA 0,X
        JSR SPAN_MASK
        ANDA <PHASE
        LBEQ SIDE_DONE
        LDA <OLDX
        JSR SPAN_MASK
        ANDA <PHASE
        LBNE SIDE_DONE
SIDE_BACKSTEP:
SIDE_HIT:
        LDA 2,X
        BMI SIDE_BACK_RIGHT
        DEC 0,X
        BRA SIDE_BACK_TEST
SIDE_BACK_RIGHT:
        INC 0,X
SIDE_BACK_TEST:
        LDA 0,X
        JSR SPAN_MASK
        ANDA <PHASE
        BNE SIDE_BACKSTEP
        LDA 0,X
        JSR COLLISION_X
        EORA #$80
        LDU #COLMASK_MID
        LDA A,U
        ANDA <WAVEFLAGS
        STA <NEWMASK
        LDA 2,X
        BMI SIDE_NEG
        LSRA
        BNE SIDE_POS_NONZERO
        INCA
SIDE_POS_NONZERO:
        NEGA
        BRA SIDE_SAVE
SIDE_NEG:
        NEGA
        LSRA
        BNE SIDE_SAVE
        INCA

; Store the rebound velocity. V071 sends the player directly to the
; facing update, bypassing the enemy-only timer setup.
SIDE_SAVE:
        STA 2,X
        CMPX #PLAYER
        BEQ side_face_velocity
        LDA 6,X
        CMPA #$01
        BNE SIDE_VY
        LDA #$03
        STA 8,X
side_face_velocity:
        LDA 2,X
        BMI SIDE_RIDER_LEFT
        LDA #$01
        STA 4,X
        BRA SIDE_VY
SIDE_RIDER_LEFT:
        CLR 4,X
SIDE_VY:
        LDA 3,X
        BPL SIDE_DONE
        ASRA
        STA 3,X
SIDE_DONE:
        RTS

; Normalize the horizontal reference point used by the collision helpers.
COLLISION_X:
        CMPX #PLAYER
        BEQ COLLISION_X_DONE
        ANDA #$FE
COLLISION_X_DONE:
        RTS
COLLISION_SIDEPOSE:
        LDA 6,X
        CMPA #$02
        BEQ COLLISION_EGGPOSE
        TST 8,X
        BPL COLLISION_SIDE_NORMAL
        LDA #$05
        BRA COLLISION_FACE
COLLISION_SIDE_NORMAL:
        TST 7,X
        BEQ COLLISION_AIR_SIDE
        LDA 3,X
        BMI COLLISION_AIR_SIDE
        LDA 2,X
        BEQ COLLISION_STAND
        TST 12,X
        BNE COLLISION_SKID
        LDA 2,X
        BMI COLLISION_SIDE_NEG
        TST 4,X
        BEQ COLLISION_SKID
        BRA COLLISION_SIDE_PHASE
COLLISION_SIDE_NEG:
        TST 4,X
        BNE COLLISION_SKID
COLLISION_SIDE_PHASE:
        LDA 14,X
        BRA COLLISION_RUN
COLLISION_AIR_SIDE:
        LDA 5,X
        CMPA #$03
        BHS COLLISION_DOWN
        LDA #$05
        BRA COLLISION_FACE
COLLISION_AIRPOSE:
        LDA 6,X
        CMPA #$02
        BEQ COLLISION_EGGPOSE
        TST 8,X
        BMI COLLISION_PREP
        LDA 5,X
        CMPA #$02
        BHS COLLISION_DOWN

; Pick a collision pose using actor state, facing and vertical motion.
COLLISION_PREP:
        LDA #$05
        BRA COLLISION_FACE
COLLISION_DOWN:
        LDA #$06
        BRA COLLISION_FACE
COLLISION_EGGPOSE:
        LDA #$10
        BRA COLLISION_POSE_READY
COLLISION_STAND:
        CLRA
        BRA COLLISION_FACE
COLLISION_SKID:
        LDA #$07
        BRA COLLISION_FACE
COLLISION_RUN:
        LSRA
        LSRA
        ANDA #$03
        INCA
COLLISION_FACE:
        TST 4,X
        BEQ COLLISION_POSE_READY
        ADDA #$08
COLLISION_POSE_READY:
        STA <POSEID
        RTS

; Choose the foot mask for the actor's current pose and facing.
LAND_FOOTMASK:
        LDA 6,X
        CMPA #$02
        BEQ LAND_EGG
        LDA 2,X
        BEQ LAND_STAND
        TST 12,X
        BNE LAND_SKID
        LDA 2,X
        BMI LAND_NEG
        LDB #$01
        BRA LAND_VX_READY
LAND_NEG:
        NEGA
        CLRB
LAND_VX_READY:
        CMPX #PLAYER
        BNE LAND_ENEMY_ROWS
        ASLA
        STA <ROWS
        TST <WAS_GROUND
        BEQ LAND_FACE_READY
        BRA LAND_EXISTING_FACE
LAND_ENEMY_ROWS:
        STA <ROWS
LAND_EXISTING_FACE:
        LDA 4,X
        STB <CENTER
        CMPA <CENTER
        BNE LAND_SKID
LAND_FACE_READY:
        LDA <ROWS
        ADDA 14,X
        LSRA
        LSRA
        ANDA #$03
        INCA
        BRA LAND_ADD_FACE
LAND_STAND:
        CLRA
        BRA LAND_USE_FACE
LAND_SKID:
        LDA #$07
LAND_USE_FACE:
        LDB 4,X
        CMPX #PLAYER
        BNE LAND_ADD_FACE
        TST <WAS_GROUND
        BNE LAND_ADD_FACE
        LDB 2,X
        BEQ LAND_STATIONARY_FACE
        BMI LAND_LEFT_FACE
        LDB #$01
        BRA LAND_ADD_FACE
LAND_LEFT_FACE:
        CLRB
        BRA LAND_ADD_FACE
LAND_STATIONARY_FACE:
        LDB 4,X
LAND_ADD_FACE:
        TSTB
        BEQ LAND_LOOKUP
        ADDA #$08
        BRA LAND_LOOKUP
LAND_EGG:
        LDA #$10
LAND_LOOKUP:
        LDU #FOOT_SPANS
        LDA A,U
        STA <COL
        LDA 0,X
        JMP SPAN_MASK

; Convert the pose span and horizontal position into platform tier bits.
CONTACT_SPAN:
SIDE_CONTACT_SPAN:
        CMPX #PLAYER
        BEQ CONTACT_EXACT
        LDB 6,X
        CMPB #$01
        BNE CONTACT_EXACT
        ORA #$01
CONTACT_EXACT:
        CMPA #$1B
        BHS CONTACT_EMPTY
        STA <ROWS
        LDA <POSEID
        ASLA
        LDU #SIDE_SPAN_PTRS
        LDU A,U
CONTACT_LOOKUP:
        LDA <ROWS
        LDA A,U
        CMPA #$FF
        BEQ CONTACT_EMPTY
        STA <COL
        LDA #$01
        RTS
CONTACT_EMPTY:
        CLRA
        RTS
SPAN_MASK:
        JSR COLLISION_X
        ADDA #$08
        STA <COL0
        LDA <COL
        LSRA
        LSRA
        LSRA
        LSRA
        ADDA <COL0
        EORA #$80
        LDU #POINTMASK_MID
        LDA A,U
        STA <CENTER
        LDA <COL
        ANDA #$0F
        ADDA <COL0
        EORA #$80
        LDA A,U
        ORA <CENTER
        ANDA <WAVEFLAGS
        RTS
        fcb $03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03  ; $59B2
        fcb $03,$0B,$0B,$0B,$0B,$0B,$0B,$0B,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A  ; $59C2
        fcb $0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A  ; $59D2
        fcb $0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$08,$08,$08,$08,$08,$08,$08,$08  ; $59E2
        fcb $08,$08,$08,$08,$08,$08,$08,$08,$08,$09,$09,$09,$09,$09,$09,$09  ; $59F2
        fcb $09,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D  ; $5A02
        fcb $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D  ; $5A12
        fcb $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D  ; $5A22
        fcb $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D  ; $5A32
        fcb $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$09,$09,$09,$09,$09,$09,$09,$09  ; $5A42
        fcb $08,$08,$08,$08,$08,$08,$08,$08,$08,$08,$08,$08,$08,$08,$08,$08  ; $5A52
        fcb $08,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A  ; $5A62
        fcb $0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A  ; $5A72
        fcb $0A,$0B,$0B,$0B,$0B,$0B,$0B,$0B,$03,$03,$03,$03,$03,$03,$03,$03  ; $5A82
        fcb $03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03  ; $5A92
        fcb $03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03  ; $5AA2
        fcb $03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03  ; $5AB2
        fcb $03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03  ; $5AC2
        fcb $0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A  ; $5AD2
        fcb $0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A  ; $5AE2
        fcb $08,$08,$08,$08,$08,$08,$08,$08,$08,$08,$08,$08,$08,$08,$08,$08  ; $5AF2
        fcb $08,$08,$08,$08,$08,$08,$08,$08,$09,$09,$09,$09,$09,$09,$09,$09  ; $5B02
        fcb $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D  ; $5B12
        fcb $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D  ; $5B22
        fcb $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D  ; $5B32
        fcb $0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D,$0D  ; $5B42
        fcb $09,$09,$09,$09,$09,$09,$09,$09,$08,$08,$08,$08,$08,$08,$08,$08  ; $5B52
        fcb $08,$08,$08,$08,$08,$08,$08,$08,$08,$08,$08,$08,$08,$08,$08,$08  ; $5B62
        fcb $0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A  ; $5B72
        fcb $0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A,$0A  ; $5B82
        fcb $03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03  ; $5B92
        fcb $03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03  ; $5BA2
        fcb $25,$25,$33,$45,$56,$66,$44,$14,$25,$25,$44,$23,$12,$11,$33,$36  ; $5BB2
        fcb $24,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$12,$05,$05,$05,$05,$05  ; $5BC2
        fcb $06,$07,$17,$17,$17,$27,$36,$25,$25,$25,$25,$25,$FF,$FF,$FF,$FF  ; $5BD2
        fcb $FF,$FF,$FF,$FF,$FF,$12,$05,$05,$05,$05,$05,$06,$07,$17,$17,$17  ; $5BE2
        fcb $27,$36,$25,$25,$25,$25,$25,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF  ; $5BF2
        fcb $12,$05,$05,$05,$05,$05,$06,$07,$17,$17,$17,$27,$36,$47,$37,$37  ; $5C02
        fcb $37,$33,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$12,$05,$05,$05,$05  ; $5C12
        fcb $05,$06,$07,$17,$17,$17,$27,$36,$46,$46,$45,$45,$45,$FF,$FF,$FF  ; $5C22
        fcb $FF,$FF,$FF,$FF,$FF,$FF,$12,$05,$05,$05,$05,$05,$06,$07,$17,$17  ; $5C32
        fcb $17,$27,$36,$36,$36,$36,$56,$56,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF  ; $5C42
        fcb $FF,$12,$05,$05,$05,$05,$05,$06,$07,$17,$17,$17,$27,$36,$46,$56  ; $5C52
        fcb $66,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$12,$07,$07,$07  ; $5C62
        fcb $07,$07,$07,$07,$17,$17,$17,$27,$36,$44,$FF,$FF,$FF,$FF,$FF,$FF  ; $5C72
        fcb $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$23,$16,$16,$16,$06,$06  ; $5C82
        fcb $06,$07,$17,$17,$27,$16,$15,$15,$14,$FF,$FF,$FF,$FF,$FF,$FF,$FF  ; $5C92
        fcb $FF,$FF,$56,$27,$27,$27,$27,$27,$17,$07,$06,$06,$06,$05,$14,$25  ; $5CA2
        fcb $25,$25,$25,$25,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$56,$27,$27  ; $5CB2
        fcb $27,$27,$27,$17,$07,$06,$06,$06,$05,$14,$25,$25,$25,$25,$25,$FF  ; $5CC2
        fcb $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$56,$27,$27,$27,$27,$27,$17,$07  ; $5CD2
        fcb $06,$06,$06,$05,$14,$03,$04,$04,$04,$44,$FF,$FF,$FF,$FF,$FF,$FF  ; $5CE2
        fcb $FF,$FF,$FF,$56,$27,$27,$27,$27,$27,$17,$07,$06,$06,$06,$05,$14  ; $5CF2
        fcb $13,$13,$23,$23,$23,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$56,$27  ; $5D02
        fcb $27,$27,$27,$27,$17,$07,$06,$06,$06,$05,$14,$14,$14,$14,$12,$12  ; $5D12
        fcb $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$56,$27,$27,$27,$27,$27,$17  ; $5D22
        fcb $07,$06,$06,$06,$05,$14,$13,$12,$11,$FF,$FF,$FF,$FF,$FF,$FF,$FF  ; $5D32
        fcb $FF,$FF,$FF,$FF,$56,$07,$07,$07,$07,$07,$07,$07,$06,$06,$06,$05  ; $5D42
        fcb $14,$33,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF  ; $5D52
        fcb $FF,$FF,$45,$16,$16,$16,$17,$17,$17,$07,$06,$06,$05,$16,$26,$26  ; $5D62
        fcb $36,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF  ; $5D72
        fcb $FF,$FF,$FF,$FF,$23,$14,$15,$15,$15,$15,$15,$24  ; $5D82

; Dispatch empty slots, eggs and pterodactyls before ordinary rider AI.
ENEMY_STEP:
        LDA 6,X
        LBEQ ESTEP_DONE
        CMPA #$02
        LBEQ EGG_STEP
        LDA 11,X
        CMPA #$03
        LBEQ PTERO_STEP
        TST 13,X
        BEQ AI_NORMAL
        DEC 13,X
        BRA AI_MOVE

; Actor byte 8 holds a rider's walk/heading delay or a negative takeoff request.
AI_NORMAL:
        LDA 8,X
        BEQ AI_CHOOSE
        BMI AI_TAKEOFF
        DEC 8,X
        BRA AI_MOVE
AI_TAKEOFF:
        CLR 8,X
        JSR FLAP
        BRA AI_MOVE
AI_CHOOSE:
        LDA 11,X
        BNE AI_CHASE
        LDA <TICK
        ADDA <AIOFF
        ANDA #$1F
        BNE AI_CRUISE

; Ordinary riders choose facing from a signed horizontal delta; the helper
; retains heading while grounded or inside the airborne steering window.
AI_CHASE:
        JSR enemy_heading
        NOP
        BMI AI_LEFT
        LDA #$01
        STA 4,X
        BRA AI_CRUISE
AI_LEFT:
        CLR 4,X
AI_CRUISE:
        LDA 11,X
        ADDA #$02
        TST 4,X
        BNE AI_SPEED
        NEGA
AI_SPEED:
        STA 2,X
        LDA 1,X
        CMPA #$AE
        BHS AI_EMERGENCY
        LDA <TICK
        ADDA <AIOFF
        ANDA #$07
        BNE AI_MOVE
        LDA 11,X
        CMPA #$02
        BNE AI_NEAR
        LDA 1,X
        ADDA #$0C
        CMPA <PLAYER_Y
        BHI AI_FLAP
        BRA AI_MOVE
AI_NEAR:
        LDA 1,X
        CMPA <PLAYER_Y
        BHI AI_FLAP
        BRA AI_MOVE
AI_EMERGENCY:
        LDA 3,X
        BMI AI_MOVE
AI_FLAP:
        TST 7,X
        BEQ AI_FLAP_NOW
        LDA #$80
        STA 8,X
        BRA AI_MOVE
AI_FLAP_NOW:
        JSR FLAP

; Integrate motion, update the ledge-exit walk delay, then test for water
; and player contact. The pterodactyl path is separate.
AI_MOVE:
        JSR PHYS
        JSR platform_exit_walk
        LDA 1,X
        CMPA #$C8
        BLO COMBAT
        CLR 6,X
        RTS
COMBAT:
        TST <INVUL
        LBNE ESTEP_DONE
        LDU #PLAYER
        JMP PLAYER_PAIR

; Special flight path. Byte 8 is the V071 turn cooldown, byte 12 is
; the side-slide direction and byte 13 records blocked vertical pursuit.
PTERO_STEP:
        jmp pt_steer
pt_track:
        JMP pt_bounce_timer
        NOP

; Retain heading when the unsigned wrapped delta is below $11 or at
; least $EF. The remaining deltas select a heading by their sign bit.
pt_dead_zone
        CMPA #$11
        BLO PT_KEEP
        CMPA #$EF
        BHS PT_KEEP
        CMPA #$80
        BHS PTLEFT
        LDA #$01
        STA 4,X
        BRA PT_KEEP
PTLEFT:
        CLR 4,X
PT_KEEP:
        TST 4,X
        BEQ PT_GO_LEFT
        LDA #$04
        BRA PTMOVE
PT_GO_LEFT:
        LDA #$FC
PTMOVE:
        jsr pt_flight
        zmb $5e66-*

; Check player contact separately from normal rider-versus-rider combat.
PTCOMBAT:
        TST <INVUL
        LBNE ESTEP_DONE
        LDU #PLAYER
        JSR PAIR_CONTACT
        LBHS ESTEP_DONE
        LDA 4,X
        CMPA 4,U
        BEQ PTKILL
        LDA <PLAYER_Y
        SUBA 1,X
        BHS PTYABS
        NEGA
PTYABS:
        CMPA #$04
        BHS PTKILL
        JSR FX_SPAWN
        CLR 6,X
        LDA #$50
        JSR ADD_SCORE
        LDA #$50
        JSR ADD_SCORE
        RTS
PTKILL:
        JMP DEATH

; Check elapsed wave time and available slots before spawning the late pursuer.
BAITER_CHECK:
        LDA <WAVEAGE
        CMPA #$03
        BLO BAITER_DONE
        TST >ENEMY3_STATE
        BNE BAITER_DONE
        TST <ENEMY0_STATE
        BNE BAITER_SPAWN
        TST <ENEMY1_STATE
        BNE BAITER_SPAWN
        TST <ENEMY2_STATE
        BEQ BAITER_DONE
BAITER_SPAWN:
        LDX #ENEMY3
        LDA #$08
        STA 0,X
        LDA #$0C
        STA 1,X
        CLR 2,X
        CLR 3,X
        CLR 5,X
        CLR 7,X
        CLR 8,X
        CLR 9,X
        CLR 10,X
        CLR 11,X
        CLR 12,X
        CLR 13,X
        CLR 14,X
        LDA #$01
        STA 4,X
        LDA #$01
        STA 6,X
        STA 7,X
        LDA #$03
        STA >ENEMY3_TYPE
        CLR <WAVEAGE
BAITER_DONE:
        RTS
TROLL_STEP:
        JMP TROLL_UPDATE
WATER_RESET:
        CLR <KEY_DOWN
        CLR <FLAP_PENDING
        CLR <FXTIME
        CLR >GRIP_TOP
        CLR >SPLASH_TIME
        RTS

; Age the visible splash and hand state before actor updates.
WATER_AGE:
        CLRB
        TST <FXTIME
        BEQ WATER_AGE_SPLASH
        DEC <FXTIME
        INCB
WATER_AGE_SPLASH:
        TST >SPLASH_TIME
        BEQ WATER_AGE_HAND
        DEC >SPLASH_TIME
        INCB
WATER_AGE_HAND:
        TST <TROLLTIME
        BNE WATER_AGE_DONE
        LDA >GRIP_TOP
        BEQ WATER_AGE_DONE
        ADDA #$04
        CMPA #$E0
        BLO WATER_AGE_SAVE
        CLRA
WATER_AGE_SAVE:
        STA >GRIP_TOP
        INCB
WATER_AGE_DONE:
        TFR B,A
        TSTA
        RTS
        zmb 3  ; $5F1D

; Shared broad-phase geometry. X and U point to the two actors.
PAIR_CONTACT:
        LDA 6,U
        CMPA #$01
        BNE PAIR_MISS
        LDA 6,X
        CMPA #$01
        BNE PAIR_MISS
PAIR_GEOMETRY:
        LDA 0,U
        SUBA 0,X
        STA <PAIR_DX
        BPL PAIR_XABS
        NEGA
PAIR_XABS:
        TFR A,B
        LDA 11,X
        CMPA #$03
        BEQ PAIR_PT_X
        CMPB #$08
        BRA PAIR_X_TEST
PAIR_PT_X:
        CMPB #$0C
PAIR_X_TEST:
        BHS PAIR_MISS
        LDA 1,U
        SUBA 1,X
        BHS PAIR_YABS
        NEGA
PAIR_YABS:
        CMPA #$0B
        BHS PAIR_MISS
        ORCC #$01
        RTS
PAIR_MISS:
        ANDCC #$FE
        RTS

; Resolve the player's contact with a rider, including the height/pose
; comparison, scoring and tied-contact path.
PLAYER_PAIR:
        TST 13,U
        LBNE PAIR_RETURN
        TST 13,X
        LBNE PAIR_RETURN
        JSR PAIR_CONTACT
        LBHS PAIR_RETURN
        LDA 1,U
        STA <LANCE_FIRST
        TST 7,U
        BEQ LANCE_U_DONE
        LDA 2,U
        BEQ LANCE_U_DONE
        BMI LANCE_U_LEFT
        TST 4,U
        BNE LANCE_U_DONE
        BRA LANCE_U_SKID
LANCE_U_LEFT:
        TST 4,U
        BEQ LANCE_U_DONE
LANCE_U_SKID:
        LDA <LANCE_FIRST
        ADDA #$02
        STA <LANCE_FIRST
LANCE_U_DONE:
        LDA 1,X
        STA <LANCE_SECOND
        TST 7,X
        BEQ LANCE_X_DONE
        LDA 2,X
        BEQ LANCE_X_DONE
        BMI LANCE_X_LEFT
        TST 4,X
        BNE LANCE_X_DONE
        BRA LANCE_X_SKID
LANCE_X_LEFT:
        TST 4,X
        BEQ LANCE_X_DONE
LANCE_X_SKID:
        LDA <LANCE_SECOND
        ADDA #$02
        STA <LANCE_SECOND
LANCE_X_DONE:
        LDA <LANCE_FIRST
        CMPA <LANCE_SECOND
        BEQ PAIR_TIE
        BLO PLAYER_WINS
        JSR BOUNCE_X_UP
        JSR PAIR_SIDE
        JMP DEATH
PLAYER_WINS:
        JSR FX_SPAWN
        JSR BOUNCE_U_UP
        JSR WINNER_SIDE
        LDA #$02
        STA 6,X
        CLR 8,X
        CLR 5,X
        CLR 7,X
        LDA 11,X
        BEQ POINT_BOUND
        CMPA #$01
        BEQ POINT_HUNT
        BRA POINT_SHADOW
POINT_BOUND:
        LDA #$50
        BRA POINT_AWARD
POINT_HUNT:
        LDA #$75
        BRA POINT_AWARD
POINT_SHADOW:
        LDA #$90
        JSR ADD_SCORE
        LDA #$60
POINT_AWARD:
        JSR ADD_SCORE
        CLR <EGGCHAIN
        RTS
PAIR_TIE:
        JSR BOUNCE_U_DOWN
        JSR BOUNCE_X_UP
        JMP PAIR_SIDE

; Resolve rival contact without using the player scoring path.
ENEMY_PAIR:
        LDA 6,U
        CMPA #$01
        BNE PAIR_RETURN
        LDA 6,X
        CMPA #$01
        BNE PAIR_RETURN
        LDA 11,U
        CMPA #$03
        BEQ PAIR_RETURN
        LDA 11,X
        CMPA #$03
        BEQ PAIR_RETURN
        TST 13,U
        BNE PAIR_RETURN
        TST 13,X
        BNE PAIR_RETURN
        JSR PAIR_GEOMETRY
        BHS PAIR_RETURN
        LDA 1,U
        CMPA 1,X
        BLO PAIR_U_HIGH
        JSR BOUNCE_U_DOWN
        JSR BOUNCE_X_UP
        JMP PAIR_SIDE
PAIR_U_HIGH:
        JSR BOUNCE_U_UP
        JSR BOUNCE_X_DOWN
        JMP PAIR_SIDE
WINNER_SIDE:
        LDA <PAIR_DX
        BEQ WIN_SIDE_DONE
        BMI WIN_SIDE_LEFT
        LDA #$02
        STA 2,U
        LDA #$01
        STA 4,U
        RTS
WIN_SIDE_LEFT:
        LDA #$FE
        STA 2,U
        CLR 4,U
WIN_SIDE_DONE:
        RTS
PAIR_SIDE:
        LDA #$03
        STA 13,U
        STA 13,X
        LDA <PAIR_DX
        BMI PAIR_U_LEFT
        LDA #$03
        STA 2,U
        LDA #$01
        STA 4,U
        LDA #$FD
        STA 2,X
        CLR 4,X
        RTS
PAIR_U_LEFT:
        LDA #$FD
        STA 2,U
        CLR 4,U
        LDA #$03
        STA 2,X
        LDA #$01
        STA 4,X
PAIR_RETURN:
        RTS
BOUNCE_U_UP:
        LDA 3,U
        BMI BOUNCE_U_UP_AWAY
        NEGA
        ASRA
BOUNCE_U_UP_AWAY:
        CMPA #$E0
        BLE BOUNCE_U_UP_SAVE
        LDA #$E0
BOUNCE_U_UP_SAVE:
        STA 3,U
        CLR 7,U
        RTS
BOUNCE_U_DOWN:
        LDA 3,U
        BPL BOUNCE_U_DOWN_AWAY
        NEGA
        ASRA
BOUNCE_U_DOWN_AWAY:
        CMPA #$20
        BGE BOUNCE_U_DOWN_SAVE
        LDA #$20
BOUNCE_U_DOWN_SAVE:
        STA 3,U
        CLR 7,U
        RTS
BOUNCE_X_UP:
        LDA 3,X
        BMI BOUNCE_X_UP_AWAY
        NEGA
        ASRA
BOUNCE_X_UP_AWAY:
        CMPA #$E0
        BLE BOUNCE_X_UP_SAVE
        LDA #$E0
BOUNCE_X_UP_SAVE:
        STA 3,X
        CLR 7,X
        RTS
BOUNCE_X_DOWN:
        LDA 3,X
        BPL BOUNCE_X_DOWN_AWAY
        NEGA
        ASRA
BOUNCE_X_DOWN_AWAY:
        CMPA #$20
        BGE BOUNCE_X_DOWN_SAVE
        LDA #$20
BOUNCE_X_DOWN_SAVE:
        STA 3,X
        CLR 7,X
        RTS

; Apply egg motion first. A nearby live player can collect the egg and
; extend the chain; otherwise a grounded egg ages toward hatching.
EGG_STEP:
        JSR PHYS
        LDA 1,X
        CMPA #$C8
        BLO EGG_NEAR
        JMP EGG_SPLASH
EGG_NEAR:
        LDA <PLAYER_STATE
        CMPA #$01
        BNE EGG_TIMER
        LDA <PLAYER
        SUBA 0,X
        ADDA #$07
        CMPA #$0F
        BHS EGG_TIMER
        LDA <PLAYER_Y
        SUBA 1,X
        ADDA #$05
        CMPA #$15
        BHS EGG_TIMER
        CLR 6,X
        LDA <EGGCHAIN
        CMPA #$04
        BHS CHAINMAX
        INC <EGGCHAIN
CHAINMAX:
        LDA <EGGCHAIN
        NOP
        NOP
        CMPA #$01
        BEQ EGG250
        CMPA #$02
        BEQ EGG500
        CMPA #$04
        BNE EGG750
        LDA #$50
        JSR ADD_SCORE
        LDA #$50
        BRA EGGPOINT
EGG750:
        LDA #$75
        BRA EGGPOINT
EGG250:
        LDA #$25
        BRA EGGPOINT
EGG500:
        LDA #$50
        fcb $BD,$A7,$89  ; $6103
        RTS
EGG_TIMER:
        TST 7,X
        BEQ ESTEP_DONE
        INC 8,X
        LDA 8,X
        CMPA #$B4
        BLO ESTEP_DONE
        LDA #$01
        STA 6,X
        LDA 11,X
        CMPA #$02
        BHS HATCH_MAX
        INC 11,X
HATCH_MAX:
        CLR 8,X
        JSR FLAP
ESTEP_DONE:
        RTS

; Convert flap presses to a bounded pending count. KEY_DOWN prevents
; a held button from being counted as a new press on each poll.
LATCH_KEYS:
        LDA <KEYS
        BITA #$04
        BEQ LATCH_RELEASE
        TST <KEY_DOWN
        BNE LATCH_DONE
        LDA #$01
        STA <KEY_DOWN
        LDA <FLAP_PENDING
        CMPA #$10
        BHS LATCH_DONE
        INC <FLAP_PENDING
        RTS
LATCH_RELEASE:
        CLR <KEY_DOWN
LATCH_DONE:
        RTS

; Add packed decimal score with DAA. A carry into SCORETOP can add
; a life, subject to the cap tested here.
ADD_SCORE:
        PSHS A
        ANDA #$0F
        ASLA
        ASLA
        ASLA
        ASLA
        ADDA <SCORELO
        DAA
        STA <SCORELO
        BHS SCORE_NOCARRY
        LDA #$01
        BRA SCORE_CARRY
SCORE_NOCARRY:
        CLRA
SCORE_CARRY:
        STA <SCORECARRY
        PULS A
        LSRA
        LSRA
        LSRA
        LSRA
        ADDA <SCORECARRY
        ADDA <SCOREHI
        DAA
        STA <SCOREHI
        BHS SCORE_DONE
        LDA <SCORETOP
        ADDA #$01
        DAA
        STA <SCORETOP
        LDA <LIVES
        CMPA #$09
        BHS SCORE_DONE
        INC <LIVES
SCORE_DONE:
        RTS

; Convert actor coordinates into a shadow-cell address for the timed effect.
FX_SPAWN:
        PSHS A,B
        LDA 1,X
        ADDA #$10
        LSRA
        LSRA
        LSRA
        LSRA
        CMPA #$0F
        BLO FX_ROW_OK
        LDA #$0E
FX_ROW_OK:
        LDB #$20
        MUL
        ADDD #SHADOW
        STD <FXCELL
        LDA 0,X
        ADDA #$0C
        LSRA
        LSRA
        LSRA
        TFR A,B
        CLRA
        ADDD <FXCELL
        STD <FXCELL
        LDA #$06
        STA <FXTIME
        PULS A,B
        RTS

; Wait for the monitor scan before taking the keyboard PIA.
SCAN:
        JSR FRAMEWAIT

; Mask IRQ/FIRQ for the matrix transaction and restore the saved port
; state before resuming them. KEYS uses bits 0/1 for direction, 2 for
; flap and 3 for exit. The title interprets the same inputs separately.
SCAN_NOW:
        PSHS CC
        ORCC #$50
        LDA >$E600
        STA <OLDPORTA
        LDA >$E602
        ANDA #$0F
        STA <OLDPORTB

        ifne *-$61B4
        error alignment_61B4
        endc
; V040 native key matrix. Sample the two banks and restore port state.
        lda #$0f
        sta >$e602
        lda #$bf
        sta >$e600
        lda >$e602
        sta <$34
        lda #7
        sta >$e602
        lda >$e602
        sta <$35
        lda #$0f
        sta >$e602
        jsr $6569
        clrb
        lda #$bf
        sta >$e600
        lda #$0f
        sta >$e602
        lda >$e602
        bita #$20
        bne check_s
        orb #1
check_s lda #$7f
        sta >$e600
        lda #$0f
        sta >$e602
        lda >$e602
        bita #$20
        bne check_flap
        orb #2
check_flap lda #$bf
        sta >$e600
        lda #7
        sta >$e602
        lda >$e602
        bita #$10
        bne check_escape
        orb #4
check_escape jsr restore_pia
        puls cc
        lda <$34
        bita #$80
        bne save_buttons
        orb #8
save_buttons stb <$14
        rts
        zmb 2
TITLE_SCREEN:
TITLE_UPLOAD:
        JSR FRAMEWAIT
        LDA <PATNO
        JSR startup_tile
        INC <PATNO
        RTS

; Fill the shadow map with the blank character code $80.
TITLE_BLANK:
        LDX #SHADOW
        LDD #$8080
TITLE_CLEAR:
        STD ,X++
        CMPX #SHADOW_END
        BLO TITLE_CLEAR
        RTS

; Blank the visible playfield and reset dynamic PCG ownership before countdown.
COUNT_PREP:
        JSR TITLE_BLANK
        JSR COPY_SCREEN
        TST <OVER
        BNE RESET_CACHE
        fcb $BD,$A7,$26  ; $6244
RESET_CACHE:
        LDA #$D8
        STA <FREECODE
        LDX #SLOT_FLAGS
        STX <FREEPTR
        LDA #$01
        STA <GLYPH_GEN
        LDX #SLOT_KEYS
        LDD #$0000
CLEAR_RESIDENT:
        STD ,X++
        CMPX #HASH_TABLE
        BLO CLEAR_RESIDENT
        RTS
COUNT_FINISH:
        LDA >SH_CELL_335
        STA >$BF4F
        LDA >SH_CELL_367
        STA >$BF6F
        LDA #$03
        STA <PLAYER_STATE
        LDA #$07
        STA <SPAWNWAIT
        JMP RENDER
        fcb $00,$00,$00,$00,$78,$44,$44,$78,$40,$40,$40,$00,$00,$00,$00,$00  ; $6279
        fcb $00,$00,$00,$00,$78,$44,$44,$78,$50,$48,$44,$00,$00,$00,$00,$00  ; $6289
        fcb $00,$00,$00,$00,$7C,$40,$40,$78,$40,$40,$7C,$00,$00,$00,$00,$00  ; $6299
        fcb $00,$00,$00,$00,$3C,$40,$40,$38,$04,$04,$78,$00,$00,$00,$00,$00  ; $62A9
        fcb $00,$00,$00,$00,$38,$44,$44,$7C,$44,$44,$44,$00,$00,$00,$00,$00  ; $62B9
        fcb $00,$00,$00,$00,$38,$44,$40,$40,$40,$44,$38,$00,$00,$00,$00,$00  ; $62C9
        fcb $81,$24,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $62D9
        zmb 1  ; $62E9

; Wait for a change in the monitor's TOCKS byte at $BDC2. Preserves A.
; Call when FIRQ can run or the counter cannot advance.
FRAMEWAIT:
        PSHS A
        LDA >$BDC2
FW_LOOP:
        CMPA >$BDC2
        BEQ FW_LOOP
        PULS A
        RTS

; Advance the dynamic glyph generation. Restore cells from the previous
; frame if the background key is unchanged; rebuild when it is invalid.
RENDER:
        INC <GLYPH_GEN
        BNE GEN_NORMAL
        LDY #SLOT_FLAGS
GEN_REBASE:
        LDA ,Y
        CMPA #$FF
        BEQ GEN_KEEP
        CLRA
        BRA GEN_STORE
GEN_KEEP:
        LDA #$01
GEN_STORE:
        STA ,Y+
        CMPY #HASH_TABLE
        BLO GEN_REBASE
        LDA #$02
        STA <GLYPH_GEN
GEN_NORMAL:
        LDA <GLYPH_GEN
        DECA
        STA <GLYPH_PREV
        CLR <KEY_READY
        CLR <OVERFLOW
        CLR <FULLCOPY
        CLR <HUD_CHANGED
        TST <BGVALID
        BEQ REBUILD_BG
        LDA <WAVEFLAGS
        CMPA <BGFLAGS
        BNE REBUILD_BG
        LDA <OVER
        CMPA <BGOVER
        BNE REBUILD_BG
        JSR RESTORE_LIST
        LBRA BG_READY

; Expand the board, remove inactive ledges and save the active background.
; Flag a full copy to replace the old board in VRAM.
REBUILD_BG:
        LDA #$01
        STA <FULLCOPY
        LDA #$01
        STA <BGVALID
        LDA <WAVEFLAGS
        STA <BGFLAGS
        LDA <OVER
        STA <BGOVER
        LDX #DIRTY_LIST
        STX <OLDLISTEND
        STX <LISTPTR

        ifne *-$6350
        error alignment_6350
        endc
        jsr unpack_board

        ifne *-$6353
        error alignment_6353
        endc
        bra $636d
        zmb 16  ; $6355
        zmb 8  ; $6365
        LDA <WAVEFLAGS
        BITA #$01
        BNE CLIFF_OK_0
        LDD #$8080
        STD >SH_CELL_96
        STD >SH_CELL_98
        STD >SH_CELL_107
        STD >SH_CELL_109
        STD >SH_CELL_111
        STD >SH_CELL_113
        STD >SH_CELL_115
        STD >SH_CELL_124
        STD >SH_CELL_126
CLIFF_OK_0:
        LDA <WAVEFLAGS
        BITA #$02
        BNE CLIFF_OK_1
        LDD #$8080
        STD >SH_CELL_192
        STD >SH_CELL_194
        STD >SH_CELL_196
        STD >SH_CELL_198
        STD >SH_CELL_216
        STD >SH_CELL_218
        STD >SH_CELL_220
        STD >SH_CELL_222
CLIFF_OK_1:
        LDA <WAVEFLAGS
        BITA #$04
        BNE CLIFF_OK_2
        LDD #$8080
        STD >SH_CELL_300
        STD >SH_CELL_302
        STD >SH_CELL_304
        STD >SH_CELL_306
CLIFF_OK_2:
        LDX #SHADOW
        LDY #ACTIVE_BG
SAVE_ACTIVE_BG:
        LDD ,X++
        STD ,Y++
        LDD ,X++
        STD ,Y++
        LDD ,X++
        STD ,Y++
        LDD ,X++
        STD ,Y++
        CMPX #SHADOW_END
        BLO SAVE_ACTIVE_BG
BG_READY:
        NOP
        NOP
        NOP
        BRA NO_TROLL_DRAW
PLAYER_FX_SPAWN:
        PSHS A
        LDA <LIVES
        CMPA #$01
        BEQ FINAL_DEATH_DELAY
        LDA #$09
        BRA SET_DEATH_DELAY
FINAL_DEATH_DELAY:
        LDA #$06
SET_DEATH_DELAY:
        STA <DELAY
        PULS A
        JMP FX_SPAWN
NO_TROLL_DRAW:
        TST <FULLCOPY
        BNE HUD_UPDATE
        LDA <SCORETOP
        CMPA <HUD_SCORETOP
        BNE HUD_UPDATE
        LDD <SCOREHI
        CMPD <HUD_SCOREHI
        BNE HUD_UPDATE
        LDA <LIVES
        CMPA <HUD_LIVES
        BNE HUD_UPDATE
        LDA <WAVE
        CMPA <HUD_WAVE
        LBEQ HUD_UNCHANGED

; Update the shadow HUD and cached values only when needed. DIRTY_HUD
; handles the direct live-cell writes on a partial screen commit.
HUD_UPDATE:
        LDA <SCORETOP
        STA <HUD_SCORETOP
        LDD <SCOREHI
        STD <HUD_SCOREHI
        LDA <LIVES
        STA <HUD_LIVES
        LDA <WAVE
        STA <HUD_WAVE
        LDA #$01
        STA <HUD_CHANGED
        LDA <SCORETOP
        LSRA
        LSRA
        LSRA
        LSRA
        ADDA #$83
        STA >SH_CELL_480
        LDA <SCORETOP
        ANDA #$0F
        ADDA #$83
        STA >SH_CELL_481
        LDA <SCOREHI
        LSRA
        LSRA
        LSRA
        LSRA
        ADDA #$83
        STA >SH_CELL_482
        LDA <SCOREHI
        ANDA #$0F
        ADDA #$83
        STA >SH_CELL_483
        LDA <SCORELO
        LSRA
        LSRA
        LSRA
        LSRA
        ADDA #$83
        STA >SH_CELL_484
        LDA <SCORELO
        ANDA #$0F
        ADDA #$83
        STA >SH_CELL_485
        LDA <SCORETOP
        CMPA <HIGHTOP
        BHI NEW_BEST
        BLO BEST_DONE
        LDA <SCOREHI
        CMPA <HIGHSCORE
        BHI NEW_BEST
        BLO BEST_DONE
        LDA <SCORELO
        CMPA <HIGHLO
        BLS BEST_DONE
NEW_BEST:
        LDA <SCORETOP
        STA <HIGHTOP
        LDA <SCOREHI
        STA <HIGHSCORE
        LDA <SCORELO
        STA <HIGHLO
BEST_DONE:
        LDA <HIGHTOP
        LSRA
        LSRA
        LSRA
        LSRA
        ADDA #$83
        STA >SH_CELL_489
        LDA <HIGHTOP
        ANDA #$0F
        ADDA #$83
        STA >SH_CELL_490
        LDA <HIGHSCORE
        LSRA
        LSRA
        LSRA
        LSRA
        ADDA #$83
        STA >SH_CELL_491
        LDA <HIGHSCORE
        ANDA #$0F
        ADDA #$83
        STA >SH_CELL_492
        LDA <HIGHLO
        LSRA
        LSRA
        LSRA
        LSRA
        ADDA #$83
        STA >SH_CELL_493
        LDA <HIGHLO
        ANDA #$0F
        ADDA #$83
        STA >SH_CELL_494
        LDA <LIVES
        ADDA #$83
        STA >SH_CELL_500
        LDA <WAVE
        LDB #$83
WAVE_TENS:
        CMPA #$0A
        BLO WAVE_ONES
        SUBA #$0A
        INCB
        BRA WAVE_TENS
WAVE_ONES:
        STB >SH_CELL_507
        ADDA #$83
        STA >SH_CELL_508
HUD_UNCHANGED:
        CLR <NEXTCODE
        LDX #TILEBUFFER
        STX <NEWPTR
        LDU #UPLOAD_QUEUE
        STU <CACHEPTR
        TST <OVER
        BNE GAME_OVER_TEXT
        JSR TROLL_GRIP_DRAW
        JSR DRAW_ACTOR
        LDX #ENEMY1
        JSR DRAW_ACTOR
        LDX #ENEMY2
        JSR DRAW_ACTOR
        LDX #ENEMY3
        JSR DRAW_ACTOR
        LDX #PLAYER
        JSR DRAW_ACTOR
        LDA <FXTIME
        BEQ FX_DRAW_DONE
        DECA
        LSRA
        NEGA
        ADDA #$9F
        LDY <FXCELL
        JSR PLACE_FAST
FX_DRAW_DONE:
        BRA POP_STUB

; Select the game-over text path in the shadow renderer.
GAME_OVER_TEXT:
        TST <FULLCOPY
        BEQ OVER_PROMPT_READY
        JSR COPY_SCREEN
        fcb $BD,$A7,$81  ; $652C
OVER_PROMPT_READY:
        BRA RENDER_UPLOAD
POP_MAP:
        STY <MAPCELL
        JMP POP_LOG
TEXT_ROWS:
        LDY ,X++
        BEQ TEXT_ROWS_DONE
TEXT_CHARS:
        LDA ,X+
        BEQ TEXT_ROWS
        STA ,Y+
        BRA TEXT_CHARS
TEXT_ROWS_DONE:
        RTS
PROMPT_UPLOAD:
        LDX #PROMPT_FONT
        LDA #$FA
        STA <PATNO
PROMPT_LOOP:
        JSR TITLE_UPLOAD
        CMPX #PROMPT_FONT_END
        BLO PROMPT_LOOP
        RTS
SPLASH_DRAW_PAIR:
        LDA >SPLASH_TIME
        CMPA #$04
        BLO SPLASH_PAIR_LOWER
        JSR GRIP_DYNAMIC_TILE
        LEAX 16,X
SPLASH_PAIR_LOWER:
        LEAY 32,Y
        JMP GRIP_DYNAMIC_TILE
        zmb 1  ; $6568
SKIP_SCAN:
        JSR sample_wave_key
        NOP
        NOP
        LDA >$E602
        STA <KEYRAW
        LDA <OLDPORTA
        STA >$E600
        RTS

        ifne *-$6579
        error alignment_6579
        endc
        jsr $a8d5
        JMP NO_SURVIVE_BONUS

        ifne *-$657F
        error alignment_657F
        endc
        jmp $a923
POP_ALLOC:
        INC <NEXTCODE
        JMP POP_MAP

; Upload new glyphs, then commit the screen

        ifne *-$6587
        error alignment_6587
        endc
; FRAMEWAIT returns after the monitor's FIRQ scan. Send the first two
; pairs, then use the interval for the keyboard scan before sending more.
; Keep the V040 limit of ten glyphs per batch and the original screen
; commit. The corner selector cells are restored after each transfer.
        ldy #queue
        cmpy <CACHEPTR
        beq queue_done

; Queue entries are three bytes. Each batch has room for five paired
; transfers; an odd final entry uses boot_tile.
queue_batch
        jsr FRAMEWAIT
        lda #5
        sta <BATCH
queue_tile
        leax 3,y
        cmpx <CACHEPTR
        beq queue_single
        jsr pair
        dec <BATCH
        lda <BATCH
        cmpa #3
        bne poll_done
        jsr poll
poll_done
        cmpy <CACHEPTR
        beq check_poll
        tst <BATCH
        bne queue_tile
        bra queue_batch
queue_single
        lda ,y+
        ldx ,y++
        jsr boot_tile
check_poll
        lda <BATCH
        cmpa #3
        bls queue_done
        jsr short_poll

; Only commit character codes after the queued PCG pixels are in place.
queue_done
        tst <FULLCOPY
        lbeq DIRTY_COMMIT
        jmp full_copy
        zmb $65d0-*

; Title glyphs and unpaired tiles use one temporary selector.
boot_tile
        pshs cc,y,u
        orcc #$50
        ldy #$e3fe
        ldb >$bffe
        pshs b
        sta >$bffe
        ldu #$e600
        lda #3
        sta 2,u
        ldb #15
send1   stb ,u
        lda ,x+
        sta ,y
        decb
        stb ,u
        lda ,x+
        sta ,y
        decb
        stb ,u
        lda ,x+
        sta ,y
        decb
        stb ,u
        lda ,x+
        sta ,y
        decb
        bpl send1
        lda #7
        sta 2,u
        puls b
        stb >$bffe
        puls cc,y,u,pc
; Paired upload through consecutive hardware ports. X and Y read
; immutable pixel data. S remains the stack. Both selector cells are
; restored before interrupts can resume, even for overlapping sprites.
pair
        pshs cc
        orcc #$50
        ldd >$bffe
        std <$84
        lda ,y
        ldb 3,y
        std >$bffe
        ldx 1,y
        leay 6,y
        pshs y
        ldy -2,y
        ldu #$e600
        lda #3
        sta 2,u
        lda #15
        sta ,u
        lda ,x
        ldb ,y
        std >$e3fe
        lda #14
        sta ,u
        lda 1,x
        ldb 1,y
        std >$e3fe
        lda #13
        sta ,u
        lda 2,x
        ldb 2,y
        std >$e3fe
        lda #12
        sta ,u
        lda 3,x
        ldb 3,y
        std >$e3fe
        lda #11
        sta ,u
        lda 4,x
        ldb 4,y
        std >$e3fe
        lda #10
        sta ,u
        lda 5,x
        ldb 5,y
        std >$e3fe
        lda #9
        sta ,u
        lda 6,x
        ldb 6,y
        std >$e3fe
        lda #8
        sta ,u
        lda 7,x
        ldb 7,y
        std >$e3fe
        lda #7
        sta ,u
        lda 8,x
        ldb 8,y
        std >$e3fe
        lda #6
        sta ,u
        lda 9,x
        ldb 9,y
        std >$e3fe
        lda #5
        sta ,u
        lda 10,x
        ldb 10,y
        std >$e3fe
        lda #4
        sta ,u
        lda 11,x
        ldb 11,y
        std >$e3fe
        lda #3
        sta ,u
        lda 12,x
        ldb 12,y
        std >$e3fe
        lda #2
        sta ,u
        lda 13,x
        ldb 13,y
        std >$e3fe
        lda #1
        sta ,u
        lda 14,x
        ldb 14,y
        std >$e3fe
        lda #0
        sta ,u
        lda 15,x
        ldb 15,y
        std >$e3fe
        lda #7
        sta 2,u
        ldd <$84
        std >$bffe
        puls y
        puls cc,pc
poll
        tst <FULLCOPY
        bne no_poll
        tst <OVER
        bne no_poll
        jsr SCAN_NOW
        jsr LATCH_KEYS
        lda #1
        sta <KEY_READY
        rts
no_poll
        ldb #64
poll_wait
        decb
        bne poll_wait
        rts
full_copy
        jsr COPY_SCREEN
        jmp $67f6
; Delay screen commits for batches with fewer than four glyphs.
; CACHEPTR starts at $B392 and advances three bytes per glyph, so the
; low byte minus $92 gives the queued byte count. A short final batch
; can follow a full ten-glyph batch. Use the remaining byte count to
; allow for the transfer time of the missing glyphs.
short_poll
        jsr poll
        lda <$87
        suba #$92
        cmpa #30
        blo first_batch
        suba #30
first_batch
        ldb #142
        cmpa #3
        beq settle
        ldb #108
        cmpa #6
        beq settle
        ldb #35
settle  decb
        bne settle
        rts


; V071 cooldown. With a nonzero byte 8, decrement it and skip chase
; comparison this update. At zero, recompute player minus actor X.
pt_bounce_timer
        tst 8,x
        beq pt_resume_tracking
        dec 8,x
        jmp PT_KEEP
pt_resume_tracking
        lda <PLAYER
        suba 0,x
        jmp pt_dead_zone
        zmb $6757-*


; Copy the 512-byte map in two 256-byte halves with a monitor-frame
; wait before each half. Y addresses live video, X addresses the shadow.
COPY_SCREEN:
        LDX #SHADOW
        LDY #$BE00
        JSR FRAMEWAIT
COPY_FIRST:
        LDD ,X++
        STD ,Y++
        LDD ,X++
        STD ,Y++
        LDD ,X++
        STD ,Y++
        LDD ,X++
        STD ,Y++
        CMPX #SH_CELL_256
        BLO COPY_FIRST
        JSR FRAMEWAIT
COPY_NEXT:
        LDD ,X++
        STD ,Y++
        LDD ,X++
        STD ,Y++
        LDD ,X++
        STD ,Y++
        LDD ,X++
        STD ,Y++
        CMPX #SHADOW_END
        BLO COPY_NEXT
        RTS

; Append shadow address Y to the dirty list. Uses U as the write pointer.
LOG_CELL:
        LDU <LISTPTR
        STY ,U++
        STU <LISTPTR
        RTS

; Restore each previous dirty cell from ACTIVE_BG before drawing new actors.
RESTORE_LIST:
        LDX #DIRTY_LIST
        CMPX <OLDLISTEND
        BEQ RESTORE_LIST_DONE
RESTORE_LIST_LOOP:
        LDY ,X++
        LDA >ACTIVE_OFFSET,Y
        STA ,Y
        CMPX <OLDLISTEND
        BNE RESTORE_LIST_LOOP
RESTORE_LIST_DONE:
        STX <LISTPTR
        RTS

; Commit dirty shadow cells to the live screen after PCG uploads.
DIRTY_COMMIT:
        LDX #DIRTY_LIST
        CMPX <LISTPTR
        BEQ DIRTY_HUD
DIRTY_COMMIT_LOOP:
        LDY ,X++
        LDA ,Y
        STA >SHADOW_TO_VIDEO,Y
        CMPX <LISTPTR
        BNE DIRTY_COMMIT_LOOP
DIRTY_HUD:
        TST <HUD_CHANGED
        BEQ COMPACT_LIST
        LDD >SH_CELL_480
        STD >$BFE0
        LDD >SH_CELL_482
        STD >$BFE2
        LDD >SH_CELL_484
        STD >$BFE4
        LDD >SH_CELL_489
        STD >$BFE9
        LDD >SH_CELL_491
        STD >$BFEB
        LDD >SH_CELL_493
        STD >$BFED
        LDD >SH_CELL_507
        STD >$BFFB
        LDA >SH_CELL_500
        STA >$BFF4

; Retain this frame's dirty addresses for restoration on the next frame.
COMPACT_LIST:
        LDX <OLDLISTEND
        LDY #DIRTY_LIST
        CMPX <LISTPTR
        BEQ COMPACT_DONE
COMPACT_LOOP:
        LDD ,X++
        STD ,Y++
        CMPX <LISTPTR
        BNE COMPACT_LOOP
COMPACT_DONE:
        STY <OLDLISTEND
        RTS

; Dispatch by state and pose to the resident, sub-cell or pterodactyl
; render path. An inactive actor contributes no dirty cells.
DRAW_ACTOR:
        LDB 6,X
        LBEQ DRAW_RETURN
        CMPB #$03
        LBEQ CREST_RISE
        LDD ,X
        STD <DX
        LDB 6,X
        CMPB #$02
        BEQ EGG_POSE
        LDA 11,X
        CMPA #$03
        BEQ PTERO_POSE
        LDA 8,X
        BMI PREP_POSE
        TST 7,X
        BEQ AIRPOSE
        LDA 2,X
        BEQ STANDPOSE
        TST 12,X
        BNE SKIDPOSE
        TSTA
        BMI RUN_NEG
        TST 4,X
        BEQ SKIDPOSE
        BRA RUN_PHASE
RUN_NEG:
        TST 4,X
        BNE SKIDPOSE
RUN_PHASE:
        LDA 14,X
        LSRA
        LSRA
        ANDA #$03
        INCA
        BRA FACE_POSE
STANDPOSE:
        CLRA
        BRA FACE_POSE
SKIDPOSE:
        LDA #$07
        BRA FACE_POSE
AIRPOSE:
        LDA 5,X
        CMPA #$02
        BHS AIR_DOWN
PREP_POSE:
        LDA #$05
        BRA FACE_POSE
AIR_DOWN:
        LDA #$06
        BRA FACE_POSE
FACE_POSE:
        TST 4,X
        BEQ POSE_READY
        ADDA #$08
        BRA POSE_READY
EGG_POSE:
        LDA 8,X
        CMPA #$91
        LDA #$18
        BLO POSE_READY
        LDA #$19
        BRA POSE_READY
PTERO_POSE:
        jmp pt_draw
        zmb $6885-*
POSE_READY:
        STA <POSEID
        CMPA #$18
        BHS FINE_EGG
        CMPA #$12
        BHS COARSE_DRAW
        CMPX #PLAYER
        BEQ RIDER_Y
        LDA <DX
        ANDA #$FE
        STA <DX
        LDA <DY
        ANDA #$FE
        STA <DY
RIDER_Y:
        TST 7,X
        BEQ FINE_GO
        LDA <DY
        ANDA #$F0
        ORA #$08
        STA <DY
FINE_GO:
        JMP DRAW_FINE
FINE_EGG:
        LDA <DX
        ANDA #$FE
        STA <DX
        JMP DRAW_FINE
COARSE_DRAW:
        jmp pt_draw
; Five up-middle-down-middle cycles per 64 game ticks.
pt_flap_fast
        fcb 0,0,0,0,1,1,1,2,2,2,1,1,1,0,0,0
        fcb 1,1,1,1,2,2,2,1,1,1,0,0,0,1,1,1
        fcb 2,2,2,2,1,1,1,0,0,0,1,1,1,2,2,2
        fcb 1,1,1,1,0,0,0,1,1,1,2,2,2,1,1,1
        zmb $6907-*
DRAW_RETURN:
        RTS

; Write a resident code into blank space; composite over a nonblank cell.
PLACE_FAST:
        LDB ,Y
        CMPB #$80
        BEQ PLACE_DIRECT
        CMPA ,Y
        BEQ PLACE_DONE
        STA <FASTCODE
        JSR LOG_CELL
        PSHS X
        LDA <FASTCODE
        ANDA #$7F
        LDB #$10
        MUL
        ADDD #STATIC
        TFR D,X
        JSR COMPOSE_TILE
        PULS X
PLACE_DONE:
        RTS
PLACE_DIRECT:
        STA ,Y
        LDU <LISTPTR
        STY ,U++
        STU <LISTPTR
        RTS

; Y is the shadow cell, X the incoming pixel source. A nonblank cell
; combines the two 16-byte patterns with OR into the temporary buffer.
COMPOSE_TILE:
        LDA <NEXTCODE
        CMPA #$14
        LBHS TILE_FULL
        INC <NEXTCODE
        STY <MAPCELL
        LDA ,Y
        CMPA #$80
        BEQ ALLOC_TILE
        CMPA #$D8
        BHS TILE_EXISTING
        ANDA #$7F
        LDB #$10
        MUL
        ADDD #STATIC
        TFR D,Y
        BRA TILE_OR
TILE_EXISTING:
        SUBA #$D8
        ASLA
        LDY #SLOT_KEYS
        LDY A,Y
TILE_OR:
        LDU <NEWPTR
        LDD ,X++
        ORA ,Y+
        ORB ,Y+
        STD ,U++
        LDD ,X++
        ORA ,Y+
        ORB ,Y+
        STD ,U++
        LDD ,X++
        ORA ,Y+
        ORB ,Y+
        STD ,U++
        LDD ,X++
        ORA ,Y+
        ORB ,Y+
        STD ,U++
        LDD ,X++
        ORA ,Y+
        ORB ,Y+
        STD ,U++
        LDD ,X++
        ORA ,Y+
        ORB ,Y+
        STD ,U++
        LDD ,X++
        ORA ,Y+
        ORB ,Y+
        STD ,U++
        LDD ,X++
        ORA ,Y+
        ORB ,Y+
        STD ,U++
        LDX <NEWPTR
        STU <NEWPTR

; Stable pattern addresses can reuse a PCG slot after checking the stored
; source pointer. Temporary composites take the mutable path instead.
ALLOC_TILE:
        CMPX #TILEBUFFER
        BHS MUTABLE_MISS

        ifne *-$69AD
        error alignment_69AD
        endc
        jsr cache_lookup_address

        ifne *-$69B0
        error alignment_69B0
        endc
        nop
CREST_CACHE_LOOKUP:
        STY <HASH_PTR
        LDA ,Y
        BEQ CACHE_MISS
        STA <PHYSCODE
        SUBA #$D8
        TFR A,B
        ASLA
        LDY #SLOT_KEYS
        CMPX A,Y
        BNE CACHE_MISS
        LDY #SLOT_FLAGS
        LDA <GLYPH_GEN
        STA B,Y
        BRA MAP_SLOT
MUTABLE_MISS:
        JMP CREST_MUTABLE
CREST_MUTABLE_CLEAR:
        STD <HASH_PTR
CACHE_MISS:
        LDY <FREEPTR
        LDA <FREECODE
        LDB <GLYPH_PREV

; Find a reusable slot by generation age, wrapping the dynamic range
; from $FF back to $D8. A new slot adds a record to the upload queue.
FREE_FIND:
        CMPB ,Y+
        BHI FREE_FOUND
        INCA
        BNE FREE_FIND
        LDA #$D8
        LDY #SLOT_FLAGS
        BRA FREE_FIND
FREE_FOUND:
        STA <PHYSCODE
        LDA <GLYPH_GEN
        STA -1,Y
        LDA <PHYSCODE
        INCA
        BNE FREE_ADVANCE
        LDA #$D8
        LDY #SLOT_FLAGS
FREE_ADVANCE:
        STA <FREECODE
        STY <FREEPTR
        LDY <HASH_PTR
        BEQ NO_HASH_UPDATE
        LDA <PHYSCODE
        STA ,Y
NO_HASH_UPDATE:
        LDU <CACHEPTR
        LDA <PHYSCODE
        STA ,U+
        STX ,U++
        STU <CACHEPTR
        SUBA #$D8
        ASLA
        LDY #SLOT_KEYS
        STX A,Y
MAP_SLOT:
        LDY <MAPCELL
        LDA <PHYSCODE
        STA ,Y
        RTS
TILE_FULL:
        INC <OVERFLOW
        RTS

; Choose a wing frame and facing, then select aligned or half-cell-shifted
; column strips. Slice by Y to cover up to two character rows.
pt_draw
        lda <TICK
        anda #63
        nop
        nop
        ldy #pt_flap_fast
        lda a,y
        tst 4,x
        beq pt_face_ready
        adda #3
pt_face_ready
        ldb #12
        mul
        ldy #pt_columns
        leay d,y
        lda <DX
        adda #4
        bita #4
        beq pt_aligned
        leay 6,y
pt_aligned
        lsra
        lsra
        lsra
        sta <COL0
        sty pt_next
        lda <DY
        adda #9
        bcs pt_done
        tfr a,b
        anda #15
        nega
        sta pt_offset
        lsrb
        lsrb
        lsrb
        lsrb
        cmpb #15
        bhs pt_done
        lda #32
        mul
        addd #SHADOW
        std <ROWBASE
        lda #3
        sta pt_remaining
pt_column
        ldu pt_next
        ldx ,u++
        stu pt_next
        cmpx #0
        beq pt_advance
        lda pt_offset
        leax a,x
        ldb <COL0
        ldy <ROWBASE
        leay b,y
        pshs x,y
        bsr pt_tile
        puls x,y
        lda pt_offset
        beq pt_advance
        cmpa #-3
        bhs pt_advance
        leay 32,y
        cmpy #SH_CELL_480
        bhs pt_advance
        leax 16,x
        bsr pt_tile
pt_advance
        inc <COL0
        lda <COL0
        anda #31
        sta <COL0
        dec pt_remaining
        bne pt_column
pt_done
        rts
; Ignore transparent slices before reserving a dirty cell or PCG slot.
pt_tile
        tfr x,u
        ldb #16
pt_test
        tst ,u+
        bne pt_paint
        decb
        bne pt_test
        rts
pt_paint
        jsr LOG_CELL
        jmp COMPOSE_TILE
pt_flap
        fcb 0,1,2,1
pt_next  zmb 2
pt_offset zmb 1
pt_remaining zmb 1

; Each of the six poses has three column pointers per alignment.
; A zero pointer marks a transparent/absent column.
pt_columns
        fdb pt_strip_1,pt_strip_2,0
        fdb pt_strip_3,pt_strip_4,pt_strip_5
        fdb pt_strip_6,pt_strip_7,0
        fdb pt_strip_3,pt_strip_8,pt_strip_9
        fdb pt_strip_10,pt_strip_11,0
        fdb pt_strip_3,pt_strip_12,pt_strip_13
        fdb pt_strip_14,pt_strip_15,0
        fdb pt_strip_16,pt_strip_17,pt_strip_18
        fdb pt_strip_19,pt_strip_20,0
        fdb pt_strip_21,pt_strip_22,pt_strip_18
        fdb pt_strip_23,pt_strip_24,0
        fdb pt_strip_25,pt_strip_26,pt_strip_18
        zmb 15
pt_strip_1
        fcb $00,$00,$0c,$31,$f1,$1b,$0f,$03,$00,$00,$00,$00,$00
        zmb 15
pt_strip_2
        fcb $0e,$3c,$f8,$f0,$e0,$ff,$f8,$c0,$00,$00,$00,$00,$00
        zmb 15
pt_strip_3
        fcb $00,$00,$00,$03,$0f,$01,$00,$00,$00,$00,$00,$00,$00
        zmb 15
pt_strip_4
        fcb $00,$03,$cf,$1f,$1e,$bf,$ff,$3c,$00,$00,$00,$00,$00
        zmb 15
pt_strip_5
        fcb $e0,$c0,$80,$00,$00,$f0,$80,$00,$00,$00,$00,$00,$00
        zmb 15
pt_strip_6
        fcb $00,$00,$0c,$30,$f1,$1b,$0f,$03,$00,$00,$00,$00,$00
        zmb 15
pt_strip_7
        fcb $00,$00,$00,$00,$e0,$ff,$f8,$e0,$ff,$00,$00,$00,$00
        zmb 15
pt_strip_8
        fcb $00,$00,$c0,$00,$1e,$bf,$ff,$3e,$0f,$00,$00,$00,$00
        zmb 15
pt_strip_9
        fcb $00,$00,$00,$00,$00,$f0,$80,$00,$f0,$00,$00,$00,$00
        zmb 15
pt_strip_10
        fcb $00,$00,$0c,$30,$f1,$1b,$0f,$07,$01,$00,$00,$00,$00
        zmb 15
pt_strip_11
        fcb $00,$00,$00,$00,$e0,$ff,$f8,$f0,$f0,$f8,$3c,$0e,$00
        zmb 15
pt_strip_12
        fcb $00,$00,$c0,$00,$1e,$bf,$ff,$7f,$1f,$0f,$03,$00,$00
        zmb 15
pt_strip_13
        fcb $00,$00,$00,$00,$00,$f0,$80,$00,$00,$80,$c0,$e0,$00
        zmb 15
pt_strip_14
        fcb $70,$3c,$1f,$0f,$07,$ff,$1f,$03,$00,$00,$00,$00,$00
        zmb 15
pt_strip_15
        fcb $00,$00,$30,$8c,$8f,$d8,$f0,$c0,$00,$00,$00,$00,$00
        zmb 15
; Actor byte 13 holds the heading while a ledge blocks vertical pursuit.
; A side impact still permits climbing or diving along the outside edge.
pt_steer
        tst 13,x
        lbne PT_KEEP
        jmp pt_track

; Test the proposed horizontal position first. An open move clears the
; edge state; a blocked move keeps X and uses the upward/downward slide.
pt_flight
        adda ,x
        sta <DX
        ldb 1,x
        bsr pt_blocked
        bne pt_side
        lda <DX
        sta ,x
        clr 13,x
        clr 12,x
        lda 1,x
        cmpa <PLAYER_Y
        beq pt_flight_done
        bra pt_vertical

; V071 hook to pt_turn. The following NOP preserves the original footprint.
pt_side
        jmp pt_turn
        nop
pt_side_resume
        ldb 12,x
        bne pt_slide
        ldb #1
        lda 1,x
        cmpa <PLAYER_Y
        blo pt_save_slide
        negb
pt_save_slide
        stb 12,x
pt_slide
        addb 1,x
        tfr b,a
        bra pt_try_y
pt_vertical
        blo pt_dive
        deca
        bra pt_try_y
pt_dive
        inca
pt_try_y
        sta <DY
        tfr a,b
        bsr pt_blocked
        bne pt_follow_edge
        lda <DY
        sta 1,x
pt_flight_done
        rts
pt_follow_edge
        inc 13,x
        rts
; Input B = proposed actor Y, DX = proposed X. All three poses fit
; X+4..19, Y+9..20. Ledges occupy four raster lines at 48,96,144,208.
; The shortest ledge and gap exceed the sprite width and its 4px step.
pt_blocked
        subb #28
        cmpb #15
        blo pt_tier0
        subb #48
        cmpb #15
        blo pt_tier1
        subb #48
        cmpb #15
        blo pt_tier2
        subb #64
        cmpb #15
        bhs pt_clear
        ldb #8
        bra pt_span
pt_tier0
        ldb #1
        bra pt_span
pt_tier1
        ldb #2
        bra pt_span
pt_tier2
        ldb #4
pt_span
        andb <WAVEFLAGS
        beq pt_clear
        stb <PHASE
        ldu #POINTMASK_MID
        lda <DX
        adda #4
        eora #$80
        ldb a,u
        adda #15
        orb a,u
        andb <PHASE
        rts
pt_clear
        clrb
        rts
        ; Preserved fragment of an earlier platform-side movement patch.
        sta 2,x
        ldb 0,x
        stb <$16
        adda 0,x
        sta 0,x
        lda 1,x
        cmpa <PLAYER_Y
        beq pt_turn_store_facing


; On a fresh side hit, store the opposite facing and arm a 12-update
; cooldown. An active cooldown retains facing. Resume the side slide
; with DX restored to the actor's unchanged horizontal position.
pt_turn
        tst 8,x
        bne pt_turn_resume
        lda #1
        suba 4,x
pt_turn_store_facing
        sta 4,x
        lda #12
        sta 8,x
pt_turn_resume
        lda ,x
        sta <DX
        jmp pt_side_resume

        ; Preserved earlier byte-9 timer routine.
        tst 9,x
        bne pt_old_turn_done
        lda #1
        suba 4,x
        sta 4,x
        lda #12
        sta 9,x
pt_old_turn_done
        rts
        zmb $6da3-*

; Select the rising actor's draw state using the spawn countdown.
DRAW_RISE:
        LDA <SPAWNWAIT
        DECA
        ASLA
        LDY #RISE_TABLE
        LDX A,Y
        LDY #SH_CELL_398
        JSR LOG_CELL
        JMP COMPOSE_TILE

; Draw sub-cell sprite slices and use the tile compositor where they overlap.
DRAW_FINE:
        LDA <DX
        LSRA
        LSRA
        LSRA
        STA <COL0
        LDB <DY
        ANDB #$F0
        CLRA
        ASLB
        ROLA
        ADDB <COL0
        ADDD #SHADOW
        STD <ROWBASE
        LDA <POSEID
        ASLA
        LDY #FINE_GROUPS
        LDY A,Y
        LDA <DX
        ANDA #$07
        LDB ,Y+
        CMPB #$02
        BEQ FINE_LIST_PHASE
        MUL
        LEAY D,Y
        LDA <DY
        ANDA #$0F
FINE_LIST_PHASE:
        ASLA
        LDY A,Y
        JSR CREST_SELECT
        LDA <COL0
        CMPA #$1D
        BLO FINE_NOWRAP
FINE_CELL:
        LDY <FASTPTR
        LDA ,Y+
        CMPA #$FF
        BEQ FINE_DONE
        LDX ,Y++
        STY <FASTPTR
        LDB <COL0
        CMPB #$1D
        BLO FINE_OFFSET
        STA <FASTCOL
        ANDA #$1F
        ADDA <COL0
        CMPA #$20
        LDA <FASTCOL
        BLO FINE_OFFSET
        SUBA #$20
FINE_OFFSET:
        LDY <ROWBASE
        LEAY A,Y
        CMPY #SH_CELL_480
        BHS FINE_CELL
        CMPX #$0100
        BHS FINE_DYNAMIC
        TFR X,D
        TFR B,A
        JSR PLACE_FAST
        BRA FINE_CELL
FINE_DYNAMIC:
        LDU <LISTPTR
        STY ,U++
        STU <LISTPTR
        JSR COMPOSE_TILE
        BRA FINE_CELL
FINE_DONE:
        RTS
FINE_NOWRAP:
        LDY <FASTPTR
        LDA ,Y+
        CMPA #$FF
        BEQ FINE_DONE
        LDX ,Y++
        STY <FASTPTR
        LDY <ROWBASE
        LEAY A,Y
        CMPY #SH_CELL_480
        BHS FINE_NOWRAP
        CMPX #$0100
        BHS FINE_NOWRAP_DYNAMIC
        TFR X,D
        TFR B,A
        JSR PLACE_FAST
        BRA FINE_NOWRAP
FINE_NOWRAP_DYNAMIC:
        LDU <LISTPTR
        STY ,U++
        STU <LISTPTR
        JSR COMPOSE_TILE
        BRA FINE_NOWRAP
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$06  ; $6E6F
        fcb $0E,$06,$04,$0F,$04,$05,$07,$03,$01,$00,$00,$00,$00,$01,$03,$01  ; $6E7F
        fcb $01,$03,$01,$01,$01,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $6E8F
        fcb $00,$00,$00,$60,$EC,$64,$4C,$FC,$4C,$5E,$7F,$3F,$1E,$0E,$06,$02  ; $6E9F
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$30  ; $6EAF
        fcb $76,$32,$26,$7E,$26,$2F,$3F,$1F,$0F,$07,$03,$01,$00,$00,$00,$00  ; $6EBF
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$80,$80,$00,$00,$00,$00  ; $6ECF
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$18,$3B,$19,$13,$3F,$13  ; $6EDF
        fcb $17,$1F,$0F,$07,$03,$01,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $6EEF
        fcb $80,$C0,$C0,$80,$80,$80,$80,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $6EFF
        fcb $00,$00,$00,$80,$C0,$C0,$80,$80,$80,$80,$40,$00,$00,$00,$00,$00  ; $6F0F
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$0C,$1D,$0C,$09,$1F,$09  ; $6F1F
        fcb $0B,$0F,$07,$03,$01,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $6F2F
        fcb $00,$00,$80,$C0,$C0,$80,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $6F3F
        fcb $00,$00,$00,$00,$80,$C0,$80,$80,$C0,$80,$80,$80,$00,$00,$00,$00  ; $6F4F
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$80,$80,$80,$80,$80,$C0,$E0,$E0  ; $6F5F
        fcb $C0,$C0,$C0,$40,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $6F6F
        fcb $00,$00,$C0,$40,$C0,$C0,$C0,$E0,$F0,$F0,$E0,$E0,$60,$20,$00,$00  ; $6F7F
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$C0,$D8,$C8  ; $6F8F
        fcb $98,$F8,$98,$BC,$FE,$7E,$3C,$1C,$0C,$04,$00,$00,$00,$00,$00,$00  ; $6F9F
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$03,$07,$03,$02,$07,$02,$02  ; $6FAF
        fcb $03,$01,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$80  ; $6FBF
        fcb $80,$80,$80,$80,$00,$80,$80,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $6FCF
        fcb $00,$00,$00,$60,$20,$60,$E0,$60,$F0,$F8,$F8,$F0,$70,$30,$10,$00  ; $6FDF
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$40,$C0  ; $6FEF
        fcb $C0,$C0,$C0,$80,$C0,$C0,$80,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $6FFF
        fcb $00,$00,$00,$00,$60,$20,$60,$E0,$C0,$E0,$F0,$E0,$40,$40,$80,$B0  ; $700F
        fcb $90,$30,$F0,$30,$78,$FC,$FC,$78,$38,$18,$08,$00,$00,$00,$00,$00  ; $701F
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$A0,$E0,$E0,$E0,$E0,$C0  ; $702F
        fcb $E0,$E0,$C0,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $703F
        fcb $00,$00,$D0,$70,$F0,$F0,$F0,$E0,$F0,$F0,$E0,$80,$00,$00,$00,$00  ; $704F
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$60,$20,$60,$E0,$60,$F0  ; $705F
        fcb $F8,$F8,$F0,$60,$A0,$A0,$20,$20,$A0,$E0,$C0,$80,$00,$00,$00,$00  ; $706F
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$01,$03,$01,$01,$03,$01,$01,$01  ; $707F
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$80,$80,$00,$00,$00,$00,$80,$00  ; $708F
        fcb $00,$80,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $709F
        fcb $01,$03,$01,$00,$07,$01,$02,$01,$01,$00,$01,$02,$03,$03,$03,$07  ; $70AF
        fcb $0F,$0F,$07,$07,$06,$04,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $70BF
        fcb $00,$00,$00,$00,$80,$B0,$90,$30,$F0,$30,$78,$FC,$FC,$78,$38,$18  ; $70CF
        fcb $08,$00,$00,$80,$80,$80,$80,$80,$C0,$E0,$E0,$C0,$80,$80,$80,$80  ; $70DF
        fcb $80,$B4,$9C,$3C,$FC,$3C,$78,$FC,$FC,$78,$20,$00,$00,$00,$00,$00  ; $70EF
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$01,$00,$00,$01,$00,$00,$00  ; $70FF
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$60,$ED,$67,$4F,$FF  ; $710F
        fcb $4F,$5E,$7F,$3F,$1E,$08,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $711F
        fcb $00,$00,$00,$00,$68,$38,$78,$F8,$78,$F0,$F8,$F8,$F0,$40,$00,$00  ; $712F
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$68,$00,$60  ; $713F
        fcb $EC,$64,$4C,$FC,$4C,$5E,$7F,$3F,$1E,$0C,$14,$14,$24,$24,$00,$30  ; $714F
        fcb $76,$32,$26,$7E,$26,$2F,$3F,$1F,$0F,$06,$0A,$0A,$12,$12,$00,$18  ; $715F
        fcb $3B,$19,$13,$3F,$13,$17,$1F,$0F,$07,$03,$05,$05,$09,$09,$0C,$0F  ; $716F
        fcb $0C,$1E,$3F,$3F,$1E,$1C,$18,$10,$00,$00,$00,$00,$00,$00,$00,$00  ; $717F
        fcb $00,$00,$00,$00,$00,$00,$80,$B4,$9C,$3C,$FC,$3C,$78,$FC,$FC,$78  ; $718F
        fcb $20,$00,$00,$00,$00,$00,$00,$00,$80,$C0,$C0,$80,$00,$80,$00,$00  ; $719F
        fcb $00,$00,$00,$00,$00,$80,$C0,$C0,$80,$80,$80,$00,$80,$80,$00,$0C  ; $71AF
        fcb $1D,$0C,$09,$1F,$09,$0B,$0F,$07,$03,$01,$02,$02,$04,$04,$0F,$04  ; $71BF
        fcb $05,$07,$03,$01,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $71CF
        fcb $30,$76,$33,$27,$7F,$27,$2F,$3F,$1F,$0F,$04,$00,$00,$00,$00,$00  ; $71DF
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$C0,$DA,$CE,$9E,$FE,$9E,$BC  ; $71EF
        fcb $FE,$7E,$3C,$10,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $71FF
        fcb $00,$00,$06,$37,$26,$32,$3F,$32,$7A,$FE,$FC,$78,$70,$60,$40,$00  ; $720F
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$80,$00,$00  ; $721F
        fcb $80,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$30,$76  ; $722F
        fcb $33,$00,$06,$0E,$06,$04,$0F,$04,$05,$07,$03,$01,$00,$01,$01,$02  ; $723F
        fcb $02,$03,$03,$03,$03,$01,$03,$03,$01,$00,$00,$00,$00,$00,$00,$00  ; $724F
        fcb $00,$00,$00,$00,$00,$00,$03,$1B,$13,$19,$1F,$19,$3D,$7F,$7E,$3C  ; $725F
        fcb $38,$30,$20,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $726F
        fcb $00,$03,$1B,$13,$1A,$1F,$0D,$1E,$3F,$1F,$0A,$09,$04,$06,$07,$06  ; $727F
        fcb $0F,$1F,$1F,$0F,$0E,$0C,$08,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $728F
        fcb $00,$00,$00,$00,$00,$01,$0D,$09,$0C,$0F,$0C,$1E,$3F,$3F,$1E,$1C  ; $729F
        fcb $18,$10,$00,$00,$00,$00,$18,$3B,$19,$13,$3F,$13,$17,$1F,$0F,$07  ; $72AF
        fcb $02,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$06  ; $72BF
        fcb $04,$06,$07,$06,$0F,$1F,$1F,$0F,$0E,$0C,$08,$00,$00,$00,$00,$00  ; $72CF
        fcb $18,$3B,$19,$13,$3F,$13,$17,$1F,$0F,$07,$02,$00,$00,$C0,$40,$C0  ; $72DF
        fcb $C0,$C0,$E0,$F0,$F0,$E0,$C0,$40,$40,$40,$40,$C0,$80,$00,$00,$00  ; $72EF
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$C0,$E0,$C0,$40,$E0,$40  ; $72FF
        fcb $40,$C0,$80,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$80,$00  ; $730F
        fcb $00,$00,$00,$00,$00,$00,$00,$01,$00,$00,$00,$00,$00,$00,$00,$01  ; $731F
        fcb $03,$03,$01,$00,$00,$00,$00,$00,$80,$80,$80,$80,$00,$80,$C0,$80  ; $732F
        fcb $00,$00,$00,$00,$30,$76,$32,$16,$FE,$2C,$5E,$3F,$3E,$14,$24,$48  ; $733F
        fcb $00,$03,$07,$03,$02,$07,$02,$02,$03,$01,$00,$00,$00,$00,$01,$01  ; $734F
        fcb $01,$01,$01,$03,$07,$07,$03,$03,$03,$02,$00,$00,$00,$00,$00,$00  ; $735F
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$C0,$E0,$F0,$F0,$E0,$00,$00,$00  ; $736F
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$16,$1C,$1E,$1F  ; $737F
        fcb $1E,$0F,$1F,$1F,$0F,$02,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $738F
        fcb $00,$00,$00,$00,$03,$02,$03,$03,$03,$07,$0F,$0F,$07,$07,$06,$04  ; $739F
        fcb $00,$00,$00,$00,$18,$3B,$19,$0B,$7F,$16,$2F,$1F,$1F,$0A,$12,$24  ; $73AF
        fcb $00,$80,$B0,$90,$30,$F0,$30,$78,$FC,$FC,$78,$30,$50,$50,$90,$90  ; $73BF
        fcb $D0,$F0,$E0,$C0,$80,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $73CF
        fcb $00,$60,$70,$60,$20,$F0,$20,$A0,$E0,$C0,$80,$00,$00,$00,$00,$80  ; $73DF
        fcb $B0,$90,$B0,$F0,$60,$F0,$F8,$F0,$A0,$20,$40,$00,$C0,$D8,$C8,$98  ; $73EF
        fcb $F8,$98,$BC,$FE,$7E,$3C,$18,$28,$28,$48,$48,$00,$60,$EC,$64,$4C  ; $73FF
        fcb $FC,$4C,$5E,$7F,$3F,$1E,$0E,$0A,$0A,$09,$10,$00,$30,$76,$32,$26  ; $740F
        fcb $7E,$26,$2F,$3F,$1F,$0F,$07,$05,$05,$04,$08,$00,$18,$3B,$19,$13  ; $741F
        fcb $3F,$13,$17,$1F,$0F,$07,$03,$02,$02,$02,$04,$00,$0C,$1D,$0C,$09  ; $742F
        fcb $1F,$09,$0B,$0F,$07,$03,$01,$01,$01,$01,$02,$00,$00,$80,$80,$80  ; $743F
        fcb $80,$80,$C0,$E0,$E0,$C0,$C0,$40,$40,$20,$00,$00,$C0,$40,$C0,$C0  ; $744F
        fcb $C0,$E0,$F0,$F0,$E0,$E0,$A0,$A0,$90,$00,$00,$60,$20,$60,$E0,$60  ; $745F
        fcb $F0,$F8,$F8,$F0,$70,$50,$50,$48,$80,$00,$80,$B0,$90,$30,$F0,$30  ; $746F
        fcb $78,$FC,$FC,$78,$38,$28,$28,$24,$40,$00,$C0,$D8,$C8,$98,$F8,$98  ; $747F
        fcb $BC,$FE,$7E,$3C,$1C,$14,$14,$12,$20,$F0,$20,$A0,$E0,$C0,$80,$00  ; $748F
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$60,$70,$60,$40  ; $749F
        fcb $F8,$A0,$D0,$E0,$E0,$40,$20,$90,$F8,$90,$D0,$F0,$E0,$C0,$80,$00  ; $74AF
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$60,$70,$60  ; $74BF
        fcb $20,$F0,$20,$A0,$E0,$C0,$80,$00,$80,$80,$40,$40,$00,$60,$EC,$64  ; $74CF
        fcb $4C,$FC,$4C,$5E,$7F,$3F,$1E,$0C,$06,$0C,$04,$0C,$6E,$4C,$64,$7E  ; $74DF
        fcb $64,$F4,$FC,$F8,$F0,$E0,$C0,$80,$00,$00,$00,$00,$00,$00,$00,$00  ; $74EF
        fcb $00,$00,$00,$01,$01,$01,$01,$01,$03,$07,$07,$03,$03,$03,$00,$02  ; $74FF
        fcb $03,$03,$03,$03,$01,$03,$03,$01,$00,$00,$00,$00,$00,$00,$00,$00  ; $750F
        fcb $01,$01,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$01  ; $751F
        fcb $01,$01,$01,$01,$00,$01,$01,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $752F
        fcb $00,$00,$00,$30,$B8,$30,$90,$F8,$90,$D0,$F0,$E0,$C0,$80,$00,$00  ; $753F
        fcb $00,$00,$00,$00,$00,$00,$01,$01,$00,$00,$00,$00,$01,$00,$30,$76  ; $754F
        fcb $32,$26,$7E,$26,$2F,$3F,$1F,$0F,$06,$03,$06,$02,$06,$04,$0F,$04  ; $755F
        fcb $05,$07,$03,$01,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $756F
        fcb $00,$00,$01,$01,$00,$00,$00,$00,$00,$C0,$40,$C0,$C0,$80,$C0,$E0  ; $757F
        fcb $C0,$80,$80,$00,$18,$3B,$19,$13,$3F,$13,$17,$1F,$0F,$07,$03,$01  ; $758F
        fcb $03,$01,$03,$03,$01,$01,$01,$01,$00,$00,$00,$00,$00,$00,$00,$00  ; $759F
        fcb $00,$00,$00,$00,$00,$30,$B8,$30,$A0,$FC,$D0,$E8,$F0,$F0,$A0,$90  ; $75AF
        fcb $48,$00,$0C,$1D,$0C,$09,$1F,$09,$0B,$0F,$07,$03,$01,$00,$01,$00  ; $75BF
        fcb $01,$0D,$09,$0C,$0F,$0C,$1E,$3F,$3F,$1E,$0C,$0A,$0A,$09,$09,$00  ; $75CF
        fcb $00,$80,$80,$80,$80,$80,$C0,$E0,$E0,$C0,$80,$C0,$80,$80,$80,$00  ; $75DF
        fcb $00,$C0,$40,$C0,$C0,$C0,$E0,$F0,$F0,$E0,$C0,$60,$C0,$40,$C0,$00  ; $75EF
        fcb $00,$60,$20,$60,$E0,$60,$F0,$F8,$F8,$F0,$60,$30,$60,$20,$60,$20  ; $75FF
        fcb $F0,$20,$A0,$E0,$C0,$80,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $760F
        fcb $00,$00,$00,$00,$30,$B8,$30,$90,$F8,$90,$D0,$F0,$E0,$C0,$80,$40  ; $761F
        fcb $40,$20,$20,$00,$80,$B0,$90,$30,$F0,$30,$78,$FC,$FC,$78,$30,$18  ; $762F
        fcb $30,$10,$30,$78,$7C,$7C,$38,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $763F
        fcb $00,$00,$00,$00,$00,$00,$0B,$0E,$0F,$0F,$0F,$07,$0F,$0F,$07,$01  ; $764F
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$18,$DC  ; $765F
        fcb $98,$C8,$FC,$C8,$E8,$F8,$F0,$E0,$C0,$80,$00,$00,$00,$00,$00,$00  ; $766F
        fcb $00,$00,$00,$00,$01,$03,$03,$01,$01,$01,$01,$00,$00,$00,$00,$00  ; $767F
        fcb $00,$00,$00,$00,$00,$00,$01,$03,$03,$01,$01,$01,$00,$01,$01,$01  ; $768F
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$01,$03,$03,$01  ; $769F
        fcb $00,$01,$00,$00,$00,$00,$0C,$1D,$0C,$05,$3F,$0B,$17,$0F,$0F,$05  ; $76AF
        fcb $09,$12,$00,$C0,$D8,$C8,$98,$F8,$98,$BC,$FE,$7E,$3C,$18,$0C,$18  ; $76BF
        fcb $08,$18,$DC,$98,$C8,$FC,$C8,$E8,$F8,$F0,$E0,$40,$00,$00,$00,$00  ; $76CF
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$0C,$6E,$4C,$64,$7E,$64  ; $76DF
        fcb $F4,$FC,$F8,$F0,$E0,$C0,$80,$00,$00,$80,$80,$80,$80,$80,$C0,$E0  ; $76EF
        fcb $E0,$C0,$C0,$C0,$00,$40,$C0,$00,$60,$EC,$64,$4C,$FC,$4C,$5E,$7F  ; $76FF
        fcb $3F,$1E,$06,$0E,$18,$02,$06,$0E,$06,$04,$0F,$04,$05,$07,$03,$01  ; $770F
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$01,$03,$03  ; $771F
        fcb $5B,$73,$79,$7F,$79,$3D,$7F,$7E,$3C,$08,$00,$00,$00,$00,$00,$00  ; $772F
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$06,$B7,$E6,$F2,$FF,$F2,$7A,$FE  ; $773F
        fcb $FC,$78,$10,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $774F
        fcb $00,$03,$5B,$73,$79,$7F,$79,$3D,$7F,$7E,$3C,$08,$00,$00,$00,$00  ; $775F
        fcb $06,$0E,$06,$02,$1F,$05,$0B,$07,$07,$02,$04,$09,$00,$30,$76,$32  ; $776F
        fcb $26,$7E,$26,$2F,$3F,$1F,$0F,$03,$07,$0C,$01,$03,$07,$07,$03,$00  ; $777F
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$05,$07  ; $778F
        fcb $07,$07,$07,$03,$07,$07,$03,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $779F
        fcb $00,$00,$01,$2D,$39,$3C,$3F,$3C,$1E,$3F,$3F,$1E,$04,$00,$00,$00  ; $77AF
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$01,$2D,$39,$3C,$00  ; $77BF
        fcb $18,$3B,$19,$13,$3F,$13,$17,$1F,$0F,$07,$01,$03,$06,$00,$01,$0D  ; $77CF
        fcb $09,$0C,$0F,$0C,$1E,$3F,$3F,$1E,$1C,$14,$14,$24,$02,$00,$0C,$1D  ; $77DF
        fcb $0C,$09,$1F,$09,$0B,$0F,$07,$03,$00,$01,$03,$00,$00,$C0,$40,$C0  ; $77EF
        fcb $C0,$C0,$E0,$F0,$F0,$E0,$60,$E0,$80,$20,$60,$70,$60,$20,$F0,$20  ; $77FF
        fcb $A0,$E0,$C0,$80,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$02,$03  ; $780F
        fcb $03,$03,$03,$01,$03,$03,$01,$00,$00,$00,$00,$00,$01,$00,$00,$03  ; $781F
        fcb $00,$01,$00,$00,$00,$00,$01,$0D,$09,$0D,$0F,$06,$0F,$1F,$0F,$05  ; $782F
        fcb $04,$02,$00,$06,$0E,$06,$04,$0F,$04,$05,$07,$03,$01,$00,$00,$01  ; $783F
        fcb $00,$00,$60,$20,$60,$E0,$60,$F0,$F8,$F8,$F0,$30,$70,$C0,$10,$30  ; $784F
        fcb $00,$80,$B0,$90,$30,$F0,$30,$78,$FC,$FC,$78,$18,$38,$60,$08,$18  ; $785F
        fcb $00,$C0,$D8,$C8,$98,$F8,$98,$BC,$FE,$7E,$3C,$0C,$1C,$30,$04,$0C  ; $786F
        fcb $6E,$CC,$E4,$FE,$E4,$F4,$FC,$F8,$F0,$20,$00,$00,$00,$00,$00,$00  ; $787F
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$02,$03,$03,$03,$03,$07,$07,$07  ; $788F
        fcb $03,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $789F
        fcb $02,$00,$00,$00,$00,$03,$07,$03,$01,$0F,$02,$05,$03,$03,$01,$02  ; $78AF
        fcb $04,$00,$00,$00,$00,$C0,$D8,$C8,$58,$F8,$B0,$78,$FC,$F8,$50,$90  ; $78BF
        fcb $20,$00,$00,$00,$00,$60,$EC,$64,$2C,$FC,$58,$BC,$7E,$7C,$28,$48  ; $78CF
        fcb $90,$00,$06,$37,$26,$32,$3F,$32,$7A,$FE,$FC,$78,$30,$28,$28,$24  ; $78DF
        fcb $24,$00,$03,$1B,$13,$19,$1F,$19,$3D,$7F,$7E,$3C,$18,$14,$14,$12  ; $78EF
        fcb $12,$00,$00,$06,$04,$06,$07,$06,$0F,$1F,$1F,$0F,$06,$05,$05,$04  ; $78FF
        fcb $04,$00,$C0,$E0,$C0,$40,$E0,$40,$40,$C0,$80,$00,$00,$00,$00,$80  ; $790F
        fcb $80,$00,$00,$03,$02,$03,$03,$03,$07,$0F,$0F,$07,$03,$02,$02,$02  ; $791F
        fcb $02,$00,$00,$01,$01,$01,$01,$01,$03,$07,$07,$03,$01,$01,$01,$01  ; $792F
        fcb $01,$00,$18,$DC,$98,$C8,$FC,$C8,$E8,$F8,$F0,$E0,$C0,$A0,$A0,$90  ; $793F
        fcb $90,$00,$0C,$6E,$4C,$64,$7E,$64,$F4,$FC,$F8,$F0,$60,$50,$50,$48  ; $794F
        fcb $48,$00,$06,$37,$26,$32,$3F,$32,$7A,$FE,$FC,$78,$70,$50,$50,$90  ; $795F
        fcb $08,$00,$03,$1B,$13,$19,$1F,$19,$3D,$7F,$7E,$3C,$38,$28,$28,$48  ; $796F
        fcb $04,$00,$00,$06,$04,$06,$07,$06,$0F,$1F,$1F,$0F,$0E,$0A,$0A,$12  ; $797F
        fcb $01,$00,$00,$03,$02,$03,$03,$03,$07,$0F,$0F,$07,$07,$05,$05,$09  ; $798F
        fcb $00,$00,$01,$01,$01,$01,$01,$03,$07,$07,$03,$03,$02,$02,$04,$00  ; $799F
        fcb $30,$B8,$30,$90,$F8,$90,$D0,$F0,$E0,$C0,$80,$80,$80,$80,$40,$00  ; $79AF
        fcb $0C,$6E,$4C,$64,$7E,$64,$F4,$FC,$F8,$F0,$E0,$A0,$A0,$20,$10,$00  ; $79BF
        fcb $06,$37,$26,$32,$3F,$32,$7A,$FE,$FC,$78,$30,$60,$30,$20,$30,$00  ; $79CF
        fcb $03,$1B,$13,$19,$1F,$19,$3D,$7F,$7E,$3C,$18,$30,$18,$10,$18,$00  ; $79DF
        fcb $01,$0D,$09,$0C,$0F,$0C,$1E,$3F,$3F,$1E,$0C,$18,$0C,$08,$0C,$1E  ; $79EF
        fcb $1F,$1F,$0E,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $79FF
        fcb $00,$00,$30,$78,$7C,$7C,$38,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $7A0F
        fcb $00,$0C,$6E,$CC,$E4,$FE,$E4,$F4,$FC,$F8,$F0,$20,$00,$00,$00,$00  ; $7A1F
        fcb $18,$DC,$98,$C8,$FC,$C8,$E8,$F8,$F0,$E0,$40,$00,$00,$00,$00,$00  ; $7A2F
        fcb $18,$DC,$98,$C8,$FC,$C8,$E8,$F8,$F0,$E0,$40,$00,$00,$06,$04,$06  ; $7A3F
        fcb $07,$06,$0F,$1F,$1F,$0F,$06,$0C,$06,$04,$06,$00,$00,$03,$02,$03  ; $7A4F
        fcb $03,$03,$07,$0F,$0F,$07,$03,$06,$03,$02,$03,$00,$00,$01,$01,$01  ; $7A5F
        fcb $01,$01,$03,$07,$07,$03,$01,$03,$01,$01,$01,$00,$30,$B8,$30,$90  ; $7A6F
        fcb $F8,$90,$D0,$F0,$E0,$C0,$80,$00,$80,$00,$80,$00,$18,$DC,$98,$C8  ; $7A7F
        fcb $FC,$C8,$E8,$F8,$F0,$E0,$C0,$80,$C0,$80,$C0,$00,$0C,$6E,$4C,$64  ; $7A8F
        fcb $7E,$64,$F4,$FC,$F8,$F0,$60,$C0,$60,$40,$60,$00,$06,$37,$26,$32  ; $7A9F
        fcb $3F,$32,$7A,$FE,$FC,$78,$60,$70,$18,$40,$60,$00,$03,$1B,$13,$19  ; $7AAF
        fcb $1F,$19,$3D,$7F,$7E,$3C,$30,$38,$0C,$20,$30,$00,$01,$0D,$09,$0C  ; $7ABF
        fcb $0F,$0C,$1E,$3F,$3F,$1E,$18,$1C,$06,$10,$18,$00,$00,$06,$04,$06  ; $7ACF
        fcb $07,$06,$0F,$1F,$1F,$0F,$0C,$0E,$03,$08,$0C,$00,$00,$03,$02,$03  ; $7ADF
        fcb $03,$03,$07,$0F,$0F,$07,$06,$07,$01,$04,$06,$00,$60,$70,$60,$20  ; $7AEF
        fcb $F0,$20,$A0,$E0,$C0,$80,$00,$00,$80,$00,$00,$00,$00,$00,$00,$00  ; $7AFF
        fcb $00,$00,$00,$00,$0C,$6E,$CC,$E4,$FE,$00,$30,$B8,$30,$90,$F8,$90  ; $7B0F
        fcb $D0,$F0,$E0,$C0,$00,$80,$C0,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $7B1F
        fcb $00,$00,$00,$0C,$6E,$CC,$E4,$00,$18,$DC,$98,$C8,$FC,$C8,$E8,$F8  ; $7B2F
        fcb $F0,$E0,$80,$C0,$60,$00,$80,$00,$0C,$6E,$4C,$64,$7E,$64,$F4,$FC  ; $7B3F
        fcb $F8,$F0,$C0,$E0,$30,$80,$C0,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $7B4F
        fcb $00,$00,$00,$00,$0C,$6E,$CC,$00,$00,$00,$00,$0C,$6E,$4C,$68,$7F  ; $7B5F
        fcb $34,$7A,$FC,$7C,$28,$24,$12,$00,$00,$00,$00,$06,$37,$26,$34,$3F  ; $7B6F
        fcb $1A,$3D,$7E,$3E,$14,$12,$09,$00,$00,$00,$00,$00,$80,$00,$00,$C0  ; $7B7F
        fcb $00,$80,$00,$00,$00,$00,$80,$C0,$80,$00,$E0,$80,$40,$80,$80,$00  ; $7B8F
        fcb $80,$40,$00,$00,$00,$00,$00,$06,$04,$06,$07,$03,$07,$0F,$07,$02  ; $7B9F
        fcb $02,$01,$00,$00,$00,$00,$C0,$E0,$C0,$80,$F0,$40,$A0,$C0,$C0,$80  ; $7BAF
        fcb $40,$20,$00,$00,$00,$00,$00,$03,$02,$03,$03,$01,$03,$07,$03,$01  ; $7BBF
        fcb $01,$00,$00,$00,$00,$00,$01,$01,$01,$01,$00,$01,$03,$01,$00,$00  ; $7BCF
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$01,$00,$00,$00,$00,$18,$DC  ; $7BDF
        fcb $98,$D0,$FE,$68,$F4,$F8,$F8,$50,$48,$24,$00,$00,$00,$0C,$1E,$1F  ; $7BEF
        fcb $1F,$0E,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$0C,$1E,$1F,$1F  ; $7BFF
        fcb $0E,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$0C,$1E,$1F,$1F  ; $7C0F
        fcb $0E,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$0C,$1E,$1F  ; $7C1F
        fcb $1F,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$0C,$1E  ; $7C2F
        fcb $1F,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$0C  ; $7C3F
        fcb $1E,$00,$00,$00,$03,$07,$07,$07,$03,$00,$00,$00,$00,$00,$00,$00  ; $7C4F
        fcb $00,$00,$00,$03,$07,$07,$07,$03,$00,$00,$00,$00,$00,$00,$00,$00  ; $7C5F
        fcb $00,$00,$00,$03,$07,$07,$07,$03,$00,$00,$00,$00,$00,$00,$00,$00  ; $7C6F
        fcb $00,$00,$00,$00,$03,$07,$07,$07,$00,$00,$00,$00,$00,$00,$00,$00  ; $7C7F
        fcb $00,$00,$00,$00,$00,$03,$07,$07,$00,$00,$00,$00,$01,$01,$01,$00  ; $7C8F
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$01,$01,$01,$00,$00,$00  ; $7C9F
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$01,$01,$01,$00,$00,$00,$06  ; $7CAF
        fcb $37,$26,$32,$3F,$32,$7A,$FE,$FC,$78,$30,$28,$28,$00,$00,$00,$00  ; $7CBF
        fcb $00,$06,$37,$26,$32,$3F,$32,$7A,$FE,$FC,$78,$30,$21,$71,$4D,$FF  ; $7CCF
        fcb $21,$71,$5D,$22,$6E,$D1,$FF,$21,$71,$6D,$22,$6F,$3A,$FF,$21,$71  ; $7CDF
        fcb $BD,$22,$70,$E0,$FF,$21,$72,$40,$22,$72,$EA,$FF,$21,$73,$4F,$22  ; $7CEF
        fcb $70,$67,$FF,$21,$6E,$8B,$22,$73,$BF,$FF,$21,$71,$06,$22,$73,$FA  ; $7CFF
        fcb $FF,$21,$74,$0A,$FF,$21,$74,$1A,$22,$70,$8F,$FF,$21,$74,$2A,$22  ; $7D0F
        fcb $6F,$0B,$FF,$21,$74,$3A,$22,$74,$4A,$FF,$21,$6E,$7D,$22,$74,$59  ; $7D1F
        fcb $FF,$21,$6F,$B7,$22,$74,$68,$FF,$21,$6E,$8B,$22,$74,$78,$FF,$21  ; $7D2F
        fcb $71,$06,$22,$74,$88,$FF,$21,$74,$DB,$FF,$21,$75,$5C,$22,$6E,$D1  ; $7D3F
        fcb $FF,$21,$75,$92,$22,$71,$A0,$FF,$21,$75,$C0,$22,$75,$DE,$FF,$21  ; $7D4F
        fcb $00,$C7,$22,$75,$EE,$FF,$21,$6F,$B7,$22,$75,$FE,$FF,$21,$6E,$8B  ; $7D5F
        fcb $22,$76,$32,$FF,$21,$71,$06,$22,$76,$C1,$FF,$21,$77,$06,$FF,$21  ; $7D6F
        fcb $77,$7B,$22,$6E,$D1,$FF,$21,$77,$CE,$22,$71,$AD,$FF,$21,$77,$EC  ; $7D7F
        fcb $22,$76,$F6,$FF,$21,$78,$41,$22,$77,$FA,$FF,$21,$6F,$B7,$22,$78  ; $7D8F
        fcb $4F,$FF,$21,$6E,$8B,$22,$78,$5F,$FF,$21,$71,$06,$22,$78,$6F,$FF  ; $7D9F
        fcb $01,$6E,$99,$21,$6E,$A9,$FF,$01,$6E,$98,$21,$6E,$A8,$FF,$01,$6E  ; $7DAF
        fcb $97,$21,$6E,$A7,$FF,$01,$6E,$96,$21,$6E,$A6,$FF,$01,$6E,$95,$21  ; $7DBF
        fcb $6E,$A5,$FF,$01,$6E,$94,$21,$6E,$A4,$FF,$01,$00,$C0,$21,$6E,$A3  ; $7DCF
        fcb $FF,$21,$6E,$A2,$FF,$21,$6E,$A1,$FF,$21,$6E,$A0,$FF,$21,$6E,$9F  ; $7DDF
        fcb $FF,$21,$6E,$9E,$41,$6E,$AE,$FF,$21,$6E,$9D,$41,$6E,$AD,$FF,$21  ; $7DEF
        fcb $6E,$9C,$41,$6E,$AC,$FF,$21,$6E,$9B,$41,$6E,$AB,$FF,$21,$6E,$9A  ; $7DFF
        fcb $41,$6E,$AA,$FF,$01,$6E,$B5,$21,$6E,$C5,$22,$6E,$D9,$FF,$01,$6E  ; $7E0F
        fcb $B4,$21,$6E,$C4,$22,$6E,$D8,$FF,$01,$6E,$B3,$21,$6E,$C3,$22,$6E  ; $7E1F
        fcb $D7,$FF,$01,$6E,$B2,$21,$6E,$C2,$22,$6E,$D6,$FF,$01,$6E,$B1,$21  ; $7E2F
        fcb $6E,$C1,$22,$6E,$D5,$FF,$01,$6E,$B0,$21,$6E,$C0,$22,$6E,$D4,$FF  ; $7E3F
        fcb $01,$6E,$AF,$21,$6E,$BF,$22,$6E,$D3,$FF,$21,$6E,$BE,$22,$6E,$D2  ; $7E4F
        fcb $FF,$21,$6E,$BD,$22,$6E,$D1,$FF,$21,$6E,$BC,$22,$6E,$D0,$FF,$21  ; $7E5F
        fcb $6E,$BB,$22,$6E,$CF,$FF,$21,$6E,$BA,$22,$6E,$CE,$41,$00,$BD,$FF  ; $7E6F
        fcb $21,$6E,$B9,$22,$6E,$CD,$41,$6E,$C9,$FF,$21,$6E,$B8,$22,$6E,$CC  ; $7E7F
        fcb $41,$6E,$C8,$FF,$21,$6E,$B7,$22,$6E,$CB,$41,$6E,$C7,$FF,$21,$6E  ; $7E8F
        fcb $B6,$22,$00,$BF,$41,$6E,$C6,$42,$00,$BE,$FF,$01,$6E,$E0,$02,$00  ; $7E9F
        fcb $BF,$21,$6E,$C6,$22,$6F,$00,$FF,$01,$6E,$DF,$21,$6E,$EF,$22,$6E  ; $7EAF
        fcb $FF,$FF,$01,$6E,$DE,$21,$6E,$EE,$22,$6E,$FE,$FF,$01,$6E,$DD,$21  ; $7EBF
        fcb $6E,$ED,$22,$6E,$FD,$FF,$01,$6E,$DC,$21,$6E,$EC,$22,$6E,$FC,$FF  ; $7ECF
        fcb $01,$6E,$DB,$21,$6E,$EB,$22,$6E,$FB,$FF,$01,$00,$C5,$21,$6E,$EA  ; $7EDF
        fcb $22,$6E,$FA,$FF,$21,$6E,$E9,$22,$6E,$F9,$FF,$21,$6E,$E8,$22,$6E  ; $7EEF
        fcb $F8,$FF,$21,$6E,$E7,$22,$6E,$F7,$FF,$21,$6E,$E6,$22,$6E,$F6,$FF  ; $7EFF
        fcb $21,$6E,$E5,$22,$6E,$F5,$42,$00,$BE,$FF,$21,$6E,$E4,$22,$6F,$07  ; $7F0F
        fcb $41,$00,$BD,$42,$6E,$D9,$FF,$21,$6E,$E3,$22,$6F,$06,$41,$6E,$C9  ; $7F1F
        fcb $42,$00,$C8,$FF,$21,$6E,$E2,$22,$6F,$34,$41,$6E,$C8,$42,$6F,$02  ; $7F2F
        fcb $FF,$21,$6E,$E1,$22,$6F,$45,$41,$6E,$C7,$42,$6F,$01,$FF,$01,$6F  ; $7F3F
        fcb $20,$02,$6F,$5D,$21,$6E,$C7,$22,$6F,$6D,$FF,$01,$6F,$1F,$02,$6F  ; $7F4F
        fcb $5C,$21,$6F,$2F,$22,$6F,$6C,$FF,$01,$6F,$1E,$02,$6F,$5B,$21,$6F  ; $7F5F
        fcb $2E,$22,$6F,$6B,$FF,$01,$6F,$1D,$02,$6F,$C1,$21,$6F,$2D,$22,$6F  ; $7F6F
        fcb $6A,$FF,$01,$6F,$1C,$02,$6E,$CB,$21,$6F,$2C,$22,$6F,$69,$FF,$01  ; $7F7F
        fcb $6F,$1B,$02,$00,$BF,$21,$6F,$2B,$22,$6F,$68,$FF,$01,$6F,$1A,$21  ; $7F8F
        fcb $6F,$2A,$22,$6F,$67,$FF,$21,$6F,$29,$22,$6F,$66,$FF,$21,$6F,$28  ; $7F9F
        fcb $22,$6F,$65,$FF,$21,$6F,$27,$22,$6F,$64,$FF,$21,$6F,$26,$22,$6F  ; $7FAF
        fcb $63,$FF,$21,$6F,$25,$22,$6F,$62,$42,$6F,$19,$FF,$21,$6F,$24,$22  ; $7FBF
        fcb $6F,$61,$42,$6F,$71,$FF,$21,$6F,$23,$22,$6F,$60,$41,$00,$BD,$42  ; $7FCF
        fcb $6F,$70,$FF,$21,$6F,$22,$22,$6F,$5F,$41,$6E,$C9,$42,$6F,$6F,$FF  ; $7FDF
        fcb $21,$6F,$21,$22,$6F,$5E,$41,$6E,$C8,$42,$6F,$6E,$FF,$01,$6E,$75  ; $7FEF
        fcb $02,$6F,$77,$21,$6E,$C8,$22,$6F,$87,$FF,$01,$6E,$74,$02,$6F,$76  ; $7FFF
        fcb $21,$71,$CF,$22,$6F,$86,$FF,$01,$6E,$73,$02,$6F,$75,$21,$71,$CE  ; $800F
        fcb $22,$6F,$85,$FF,$01,$6E,$72,$02,$6F,$74,$21,$71,$CD,$22,$6F,$84  ; $801F
        fcb $FF,$01,$6E,$71,$02,$6F,$73,$21,$71,$CC,$22,$6F,$83,$FF,$01,$6E  ; $802F
        fcb $70,$02,$6F,$8D,$21,$75,$6B,$22,$6F,$82,$FF,$01,$6E,$6F,$21,$77  ; $803F
        fcb $16,$22,$6F,$81,$FF,$21,$77,$15,$22,$6F,$80,$FF,$21,$00,$C7,$22  ; $804F
        fcb $6F,$7F,$FF,$21,$6E,$7C,$22,$6F,$7E,$FF,$21,$6E,$7B,$22,$6F,$7D  ; $805F
        fcb $FF,$21,$6E,$7A,$22,$6F,$7C,$42,$6F,$8C,$FF,$21,$6E,$79,$22,$6F  ; $806F
        fcb $7B,$42,$6F,$8B,$FF,$21,$6E,$78,$22,$6F,$7A,$42,$6F,$8A,$FF,$21  ; $807F
        fcb $6E,$77,$22,$6F,$79,$41,$00,$BD,$42,$6F,$89,$FF,$21,$6E,$76,$22  ; $808F
        fcb $6F,$78,$41,$6E,$C9,$42,$6F,$88,$FF,$01,$6F,$AF,$02,$6F,$D8,$21  ; $809F
        fcb $6E,$C9,$22,$6F,$E8,$FF,$01,$6F,$AE,$02,$6F,$D7,$21,$6F,$BE,$22  ; $80AF
        fcb $6F,$E7,$FF,$01,$6F,$AD,$02,$6F,$D6,$21,$6F,$BD,$22,$6F,$E6,$FF  ; $80BF
        fcb $01,$6F,$AC,$02,$70,$06,$21,$6F,$BC,$22,$6F,$E5,$FF,$01,$6F,$AB  ; $80CF
        fcb $02,$70,$5B,$21,$6F,$BB,$22,$6F,$E4,$FF,$01,$6F,$AA,$02,$00,$C0  ; $80DF
        fcb $21,$6F,$BA,$22,$6F,$E3,$FF,$01,$6F,$A9,$21,$6F,$B9,$22,$6F,$E2  ; $80EF
        fcb $FF,$21,$6F,$B8,$22,$6F,$E1,$FF,$21,$6F,$B7,$22,$6F,$E0,$FF,$21  ; $80FF
        fcb $6F,$B6,$22,$6F,$DF,$FF,$21,$6F,$B5,$22,$6F,$DE,$FF,$21,$6F,$B4  ; $810F
        fcb $22,$6F,$DD,$42,$6F,$ED,$FF,$21,$6F,$B3,$22,$6F,$DC,$42,$6F,$EC  ; $811F
        fcb $FF,$21,$6F,$B2,$22,$6F,$DB,$42,$6F,$EB,$FF,$21,$6F,$B1,$22,$6F  ; $812F
        fcb $DA,$42,$6F,$EA,$FF,$21,$6F,$B0,$22,$6F,$D9,$41,$00,$BD,$42,$6F  ; $813F
        fcb $E9,$FF,$01,$70,$7E,$02,$70,$CA,$21,$00,$BD,$22,$70,$24,$FF,$01  ; $814F
        fcb $70,$7D,$02,$70,$C9,$21,$6E,$92,$22,$70,$23,$FF,$01,$70,$7C,$02  ; $815F
        fcb $70,$C8,$21,$6E,$91,$22,$70,$22,$FF,$01,$70,$7B,$02,$70,$C7,$21  ; $816F
        fcb $6E,$90,$22,$70,$21,$FF,$01,$70,$A2,$02,$70,$C6,$21,$6E,$8F,$22  ; $817F
        fcb $70,$20,$FF,$01,$70,$A1,$02,$70,$C5,$21,$6E,$8E,$22,$70,$1F,$FF  ; $818F
        fcb $01,$00,$C1,$02,$00,$BF,$21,$6E,$8D,$22,$70,$1E,$FF,$21,$6E,$8C  ; $819F
        fcb $22,$70,$1D,$FF,$21,$6E,$8B,$22,$70,$D2,$FF,$21,$6E,$8A,$22,$70  ; $81AF
        fcb $D1,$FF,$21,$6E,$89,$22,$70,$D0,$FF,$21,$6E,$88,$22,$70,$CF,$42  ; $81BF
        fcb $70,$29,$FF,$21,$70,$82,$22,$70,$CE,$42,$70,$28,$FF,$21,$70,$81  ; $81CF
        fcb $22,$70,$CD,$42,$70,$27,$FF,$21,$70,$80,$22,$70,$CC,$42,$70,$26  ; $81DF
        fcb $FF,$21,$70,$7F,$22,$70,$CB,$42,$70,$25,$FF,$01,$70,$FE,$02,$6F  ; $81EF
        fcb $93,$22,$6F,$A3,$FF,$01,$70,$FD,$02,$6F,$92,$22,$6F,$A2,$FF,$01  ; $81FF
        fcb $70,$FC,$02,$6F,$91,$22,$6F,$A1,$FF,$01,$70,$FB,$02,$6F,$90,$21  ; $820F
        fcb $00,$BD,$22,$6F,$A0,$FF,$01,$70,$FA,$02,$6F,$8F,$21,$71,$0A,$22  ; $821F
        fcb $6F,$9F,$FF,$01,$00,$C1,$02,$6F,$8E,$21,$71,$09,$22,$6F,$9E,$FF  ; $822F
        fcb $02,$6F,$8D,$21,$71,$08,$22,$6F,$9D,$FF,$21,$71,$07,$22,$6F,$9C  ; $823F
        fcb $FF,$21,$71,$06,$22,$6F,$9B,$FF,$21,$71,$05,$22,$6F,$9A,$FF,$21  ; $824F
        fcb $71,$04,$22,$6F,$99,$FF,$21,$71,$03,$22,$6F,$98,$42,$6F,$A8,$FF  ; $825F
        fcb $21,$71,$02,$22,$6F,$97,$42,$6F,$A7,$FF,$21,$71,$01,$22,$6F,$96  ; $826F
        fcb $42,$6F,$A6,$FF,$21,$71,$00,$22,$6F,$95,$42,$6F,$A5,$FF,$21,$70  ; $827F
        fcb $FF,$22,$6F,$94,$42,$6F,$A4,$FF,$01,$71,$11,$21,$71,$21,$FF,$01  ; $828F
        fcb $71,$10,$21,$71,$20,$FF,$01,$71,$0F,$21,$71,$1F,$FF,$01,$71,$0E  ; $829F
        fcb $21,$71,$1E,$FF,$01,$71,$0D,$21,$71,$1D,$FF,$01,$71,$0C,$21,$71  ; $82AF
        fcb $1C,$FF,$01,$00,$C0,$21,$71,$1B,$FF,$21,$71,$1A,$FF,$21,$71,$19  ; $82BF
        fcb $FF,$21,$71,$18,$FF,$21,$71,$17,$FF,$21,$71,$16,$FF,$21,$71,$15  ; $82CF
        fcb $FF,$21,$71,$14,$41,$70,$29,$FF,$21,$71,$13,$41,$71,$23,$FF,$21  ; $82DF
        fcb $71,$12,$41,$71,$22,$FF,$01,$71,$D6,$02,$6F,$C4,$21,$71,$E6,$22  ; $82EF
        fcb $6E,$D9,$FF,$01,$71,$D5,$02,$6F,$5C,$21,$71,$E5,$22,$6E,$D8,$FF  ; $82FF
        fcb $01,$71,$D4,$02,$6F,$5B,$21,$71,$E4,$22,$6F,$D2,$FF,$01,$71,$D3  ; $830F
        fcb $02,$6F,$C1,$21,$71,$E3,$22,$6F,$D1,$FF,$01,$72,$30,$02,$6E,$CB  ; $831F
        fcb $21,$71,$E2,$22,$6F,$D0,$FF,$01,$6E,$B0,$02,$00,$BF,$21,$71,$E1  ; $832F
        fcb $22,$6F,$CF,$FF,$01,$6E,$AF,$21,$71,$E0,$22,$6F,$CE,$FF,$21,$71  ; $833F
        fcb $DF,$22,$6F,$CD,$FF,$21,$71,$DE,$22,$6F,$CC,$FF,$21,$71,$DD,$22  ; $834F
        fcb $6F,$CB,$FF,$21,$71,$DC,$22,$6F,$CA,$FF,$21,$71,$DB,$22,$6F,$C9  ; $835F
        fcb $FF,$21,$71,$DA,$22,$6F,$C8,$FF,$21,$71,$D9,$22,$6F,$C7,$41,$6F  ; $836F
        fcb $A8,$FF,$21,$71,$D8,$22,$6F,$C6,$41,$71,$E8,$FF,$21,$71,$D7,$22  ; $837F
        fcb $6F,$C5,$41,$71,$E7,$42,$00,$BE,$FF,$01,$6E,$E0,$02,$6F,$F3,$21  ; $838F
        fcb $72,$BC,$22,$6F,$42,$FF,$01,$6E,$DF,$02,$6F,$F2,$21,$72,$BB,$22  ; $839F
        fcb $6F,$41,$FF,$01,$6E,$DE,$02,$6F,$F1,$21,$72,$BA,$22,$70,$01,$FF  ; $83AF
        fcb $01,$6E,$DD,$02,$6F,$F0,$21,$72,$B9,$22,$70,$00,$FF,$01,$6E,$DC  ; $83BF
        fcb $02,$6F,$EF,$21,$72,$B8,$22,$6F,$FF,$FF,$01,$6E,$DB,$02,$6F,$EE  ; $83CF
        fcb $21,$72,$B7,$22,$6F,$FE,$FF,$01,$00,$C5,$21,$72,$B6,$22,$6F,$FD  ; $83DF
        fcb $FF,$21,$72,$B5,$22,$6F,$FC,$FF,$21,$72,$B4,$22,$6F,$FB,$FF,$21  ; $83EF
        fcb $72,$B3,$22,$6F,$FA,$FF,$21,$72,$B2,$22,$6F,$F9,$FF,$21,$72,$B1  ; $83FF
        fcb $22,$6F,$F8,$FF,$21,$72,$DA,$22,$6F,$F7,$FF,$21,$6E,$E3,$22,$6F  ; $840F
        fcb $F6,$41,$6E,$AE,$FF,$21,$6E,$E2,$22,$6F,$F5,$41,$72,$BE,$42,$00  ; $841F
        fcb $BE,$FF,$21,$6E,$E1,$22,$6F,$F4,$41,$72,$BD,$42,$6F,$43,$FF,$01  ; $842F
        fcb $6F,$20,$02,$70,$2F,$21,$6E,$C7,$22,$70,$3F,$FF,$01,$6F,$1F,$02  ; $843F
        fcb $70,$2E,$21,$6F,$2F,$22,$70,$3E,$FF,$01,$6F,$1E,$02,$70,$2D,$21  ; $844F
        fcb $6F,$2E,$22,$70,$3D,$FF,$01,$6F,$1D,$02,$70,$2C,$21,$6F,$2D,$22  ; $845F
        fcb $70,$3C,$FF,$01,$6F,$1C,$02,$70,$2B,$21,$6F,$2C,$22,$70,$3B,$FF  ; $846F
        fcb $01,$6F,$1B,$02,$70,$2A,$21,$6F,$2B,$22,$70,$3A,$FF,$01,$6F,$1A  ; $847F
        fcb $21,$6F,$2A,$22,$70,$39,$FF,$21,$6F,$29,$22,$70,$38,$FF,$21,$6F  ; $848F
        fcb $28,$22,$70,$37,$FF,$21,$6F,$27,$22,$70,$36,$FF,$21,$6F,$26,$22  ; $849F
        fcb $70,$35,$FF,$21,$6F,$25,$22,$70,$34,$FF,$21,$6F,$24,$22,$70,$33  ; $84AF
        fcb $FF,$21,$6F,$23,$22,$70,$32,$41,$00,$BD,$FF,$21,$6F,$22,$22,$70  ; $84BF
        fcb $31,$41,$6E,$C9,$42,$70,$41,$FF,$21,$6F,$21,$22,$70,$30,$41,$6E  ; $84CF
        fcb $C8,$42,$70,$40,$FF,$01,$6E,$75,$02,$70,$47,$21,$6E,$C8,$22,$70  ; $84DF
        fcb $57,$FF,$01,$6E,$74,$02,$70,$46,$21,$71,$CF,$22,$70,$56,$FF,$01  ; $84EF
        fcb $6E,$73,$02,$70,$45,$21,$71,$CE,$22,$70,$55,$FF,$01,$6E,$72,$02  ; $84FF
        fcb $70,$44,$21,$71,$CD,$22,$70,$54,$FF,$01,$6E,$71,$02,$70,$43,$21  ; $850F
        fcb $71,$CC,$22,$70,$53,$FF,$01,$6E,$70,$02,$70,$42,$21,$75,$6B,$22  ; $851F
        fcb $70,$52,$FF,$01,$6E,$6F,$21,$77,$16,$22,$70,$51,$FF,$21,$77,$15  ; $852F
        fcb $22,$70,$50,$FF,$21,$00,$C7,$22,$70,$4F,$FF,$21,$6E,$7C,$22,$70  ; $853F
        fcb $4E,$FF,$21,$6E,$7B,$22,$70,$4D,$FF,$21,$6E,$7A,$22,$70,$4C,$FF  ; $854F
        fcb $21,$6E,$79,$22,$70,$4B,$FF,$21,$6E,$78,$22,$70,$4A,$42,$00,$BE  ; $855F
        fcb $FF,$21,$6E,$77,$22,$70,$49,$41,$00,$BD,$42,$70,$59,$FF,$21,$6E  ; $856F
        fcb $76,$22,$70,$48,$41,$6E,$C9,$42,$70,$58,$FF,$01,$6F,$AF,$02,$71  ; $857F
        fcb $29,$21,$6E,$C9,$22,$71,$39,$FF,$01,$6F,$AE,$02,$71,$28,$21,$6F  ; $858F
        fcb $BE,$22,$71,$38,$FF,$01,$6F,$AD,$02,$71,$27,$21,$6F,$BD,$22,$71  ; $859F
        fcb $37,$FF,$01,$6F,$AC,$02,$71,$26,$21,$6F,$BC,$22,$71,$36,$FF,$01  ; $85AF
        fcb $6F,$AB,$02,$71,$25,$21,$6F,$BB,$22,$71,$35,$FF,$01,$6F,$AA,$02  ; $85BF
        fcb $71,$3D,$21,$6F,$BA,$22,$71,$34,$FF,$01,$6F,$A9,$21,$6F,$B9,$22  ; $85CF
        fcb $71,$33,$FF,$21,$6F,$B8,$22,$71,$32,$FF,$21,$6F,$B7,$22,$71,$31  ; $85DF
        fcb $FF,$21,$6F,$B6,$22,$71,$30,$FF,$21,$6F,$B5,$22,$71,$2F,$FF,$21  ; $85EF
        fcb $6F,$B4,$22,$71,$2E,$FF,$21,$6F,$B3,$22,$71,$2D,$FF,$21,$6F,$B2  ; $85FF
        fcb $22,$71,$2C,$42,$6F,$19,$FF,$21,$6F,$B1,$22,$71,$2B,$42,$71,$3B  ; $860F
        fcb $FF,$21,$6F,$B0,$22,$71,$2A,$41,$00,$BD,$42,$71,$3A,$FF,$01,$70  ; $861F
        fcb $7E,$02,$71,$8C,$21,$00,$BD,$22,$70,$F6,$FF,$01,$70,$7D,$02,$71  ; $862F
        fcb $8B,$21,$6E,$92,$22,$70,$F5,$FF,$01,$70,$7C,$02,$71,$8A,$21,$6E  ; $863F
        fcb $91,$22,$70,$F4,$FF,$01,$70,$7B,$02,$71,$89,$21,$6E,$90,$22,$70  ; $864F
        fcb $F3,$FF,$01,$70,$A2,$02,$71,$88,$21,$6E,$8F,$22,$70,$F2,$FF,$01  ; $865F
        fcb $70,$A1,$02,$71,$87,$21,$6E,$8E,$22,$70,$F1,$FF,$01,$00,$C1,$02  ; $866F
        fcb $00,$BF,$21,$6E,$8D,$22,$70,$F0,$FF,$21,$6E,$8C,$22,$70,$EF,$FF  ; $867F
        fcb $21,$6E,$8B,$22,$71,$94,$FF,$21,$6E,$8A,$22,$71,$93,$FF,$21,$6E  ; $868F
        fcb $89,$22,$71,$92,$FF,$21,$6E,$88,$22,$71,$91,$FF,$21,$70,$82,$22  ; $869F
        fcb $71,$90,$FF,$21,$70,$81,$22,$71,$8F,$42,$6F,$8C,$FF,$21,$70,$80  ; $86AF
        fcb $22,$71,$8E,$42,$70,$F8,$FF,$21,$70,$7F,$22,$71,$8D,$42,$70,$F7  ; $86BF
        fcb $FF,$01,$70,$FE,$02,$71,$EF,$22,$71,$FF,$FF,$01,$70,$FD,$02,$71  ; $86CF
        fcb $EE,$22,$71,$FE,$FF,$01,$70,$FC,$02,$71,$ED,$22,$71,$FD,$FF,$01  ; $86DF
        fcb $70,$FB,$02,$71,$EC,$21,$00,$BD,$22,$71,$FC,$FF,$01,$70,$FA,$02  ; $86EF
        fcb $71,$EB,$21,$71,$0A,$22,$71,$FB,$FF,$01,$00,$C1,$02,$71,$EA,$21  ; $86FF
        fcb $71,$09,$22,$71,$FA,$FF,$02,$6F,$8D,$21,$71,$08,$22,$71,$F9,$FF  ; $870F
        fcb $21,$71,$07,$22,$71,$F8,$FF,$21,$71,$06,$22,$71,$F7,$FF,$21,$71  ; $871F
        fcb $05,$22,$71,$F6,$FF,$21,$71,$04,$22,$71,$F5,$FF,$21,$71,$03,$22  ; $872F
        fcb $71,$F4,$FF,$21,$71,$02,$22,$71,$F3,$FF,$21,$71,$01,$22,$71,$F2  ; $873F
        fcb $42,$6F,$ED,$FF,$21,$71,$00,$22,$71,$F1,$42,$72,$01,$FF,$21,$70  ; $874F
        fcb $FF,$22,$71,$F0,$42,$72,$00,$FF,$21,$73,$3F,$FF,$21,$73,$AF,$22  ; $875F
        fcb $73,$12,$FF,$21,$76,$B1,$22,$73,$32,$FF,$21,$77,$6B,$22,$75,$83  ; $876F
        fcb $FF,$21,$78,$B0,$22,$70,$0E,$FF,$21,$70,$AB,$22,$73,$EA,$FF,$21  ; $877F
        fcb $78,$26,$22,$78,$C0,$FF,$21,$73,$1E,$22,$78,$D0,$FF,$21,$78,$E0  ; $878F
        fcb $FF,$21,$78,$F0,$22,$70,$9B,$FF,$21,$75,$CE,$22,$6F,$52,$FF,$21  ; $879F
        fcb $79,$00,$22,$79,$10,$FF,$21,$79,$20,$22,$74,$CB,$FF,$21,$79,$30  ; $87AF
        fcb $22,$76,$22,$FF,$21,$73,$27,$22,$79,$40,$FF,$21,$75,$17,$22,$79  ; $87BF
        fcb $50,$FF,$21,$79,$60,$FF,$21,$79,$70,$22,$70,$9B,$FF,$21,$77,$DC  ; $87CF
        fcb $22,$6F,$52,$FF,$21,$79,$80,$22,$73,$08,$FF,$21,$79,$90,$22,$73  ; $87DF
        fcb $DF,$FF,$21,$79,$9F,$22,$79,$AE,$FF,$21,$00,$D3,$22,$00,$D4,$FF  ; $87EF
        fcb $21,$75,$4D,$22,$79,$BE,$FF,$21,$79,$CE,$FF,$21,$79,$DE,$22,$70  ; $87FF
        fcb $9B,$FF,$21,$79,$EE,$22,$6F,$52,$FF,$21,$7A,$4A,$22,$73,$08,$FF  ; $880F
        fcb $21,$7A,$5A,$22,$00,$C4,$FF,$21,$7A,$6A,$22,$7A,$7A,$FF,$21,$76  ; $881F
        fcb $A4,$22,$7A,$8A,$FF,$21,$75,$17,$22,$7A,$9A,$FF,$21,$7A,$AA,$FF  ; $882F
        fcb $21,$7A,$BA,$22,$70,$9B,$FF,$21,$7A,$CA,$22,$6F,$52,$FF,$21,$7A  ; $883F
        fcb $DA,$22,$73,$08,$FF,$21,$7A,$EA,$22,$7A,$FA,$FF,$21,$75,$00,$22  ; $884F
        fcb $7B,$18,$FF,$21,$76,$8E,$22,$7B,$36,$FF,$21,$75,$17,$22,$7B,$46  ; $885F
        fcb $FF,$01,$72,$08,$21,$72,$18,$FF,$01,$72,$07,$21,$72,$17,$FF,$01  ; $886F
        fcb $72,$06,$21,$72,$16,$FF,$01,$72,$05,$21,$72,$15,$FF,$01,$72,$04  ; $887F
        fcb $21,$72,$14,$FF,$01,$72,$03,$21,$72,$13,$FF,$01,$6E,$6F,$21,$72  ; $888F
        fcb $12,$FF,$21,$72,$11,$FF,$21,$72,$10,$FF,$21,$72,$0F,$FF,$21,$72  ; $889F
        fcb $0E,$FF,$21,$72,$0D,$41,$6F,$19,$FF,$21,$72,$0C,$41,$72,$1C,$FF  ; $88AF
        fcb $21,$72,$0B,$41,$72,$1B,$FF,$21,$72,$0A,$41,$72,$1A,$FF,$21,$72  ; $88BF
        fcb $09,$41,$72,$19,$FF,$01,$72,$5C,$02,$72,$22,$21,$72,$6C,$FF,$01  ; $88CF
        fcb $72,$5B,$02,$72,$21,$21,$72,$6B,$FF,$01,$72,$5A,$02,$72,$20,$21  ; $88DF
        fcb $72,$6A,$FF,$01,$72,$59,$02,$72,$1F,$21,$72,$69,$22,$00,$BE,$FF  ; $88EF
        fcb $01,$72,$58,$02,$72,$1E,$21,$72,$68,$22,$70,$9F,$FF,$01,$72,$72  ; $88FF
        fcb $02,$00,$BF,$21,$72,$67,$22,$70,$9E,$FF,$01,$6F,$A9,$21,$72,$66  ; $890F
        fcb $22,$70,$9D,$FF,$21,$72,$65,$22,$70,$9C,$FF,$21,$72,$64,$22,$70  ; $891F
        fcb $9B,$FF,$21,$72,$63,$22,$70,$9A,$FF,$21,$72,$62,$22,$70,$99,$FF  ; $892F
        fcb $21,$72,$61,$22,$72,$27,$41,$6F,$8C,$FF,$21,$72,$60,$22,$72,$26  ; $893F
        fcb $41,$72,$70,$FF,$21,$72,$5F,$22,$72,$25,$41,$72,$6F,$FF,$21,$72  ; $894F
        fcb $5E,$22,$72,$24,$41,$72,$6E,$FF,$21,$72,$5D,$22,$72,$23,$41,$72  ; $895F
        fcb $6D,$FF,$01,$72,$9B,$02,$6F,$4A,$21,$71,$81,$22,$00,$BE,$FF,$01  ; $896F
        fcb $72,$9A,$02,$6F,$49,$21,$71,$80,$22,$6E,$D9,$FF,$01,$72,$99,$02  ; $897F
        fcb $6F,$48,$21,$71,$7F,$22,$00,$C8,$FF,$01,$72,$98,$02,$6F,$47,$21  ; $898F
        fcb $71,$7E,$22,$6F,$57,$FF,$01,$72,$97,$02,$6F,$46,$21,$71,$7D,$22  ; $899F
        fcb $6F,$56,$FF,$01,$72,$96,$02,$6F,$45,$21,$71,$7C,$22,$6F,$55,$FF  ; $89AF
        fcb $01,$00,$C1,$02,$00,$BF,$21,$72,$A5,$22,$6F,$54,$FF,$21,$72,$A4  ; $89BF
        fcb $22,$6F,$53,$FF,$21,$72,$A3,$22,$6F,$52,$FF,$21,$72,$A2,$22,$6F  ; $89CF
        fcb $51,$FF,$21,$72,$A1,$22,$6F,$50,$FF,$21,$72,$A0,$22,$6F,$4F,$41  ; $89DF
        fcb $6F,$ED,$FF,$21,$72,$9F,$22,$6F,$4E,$41,$71,$85,$FF,$21,$72,$9E  ; $89EF
        fcb $22,$6F,$4D,$41,$71,$84,$FF,$21,$72,$9D,$22,$6F,$4C,$41,$71,$83  ; $89FF
        fcb $FF,$21,$72,$9C,$22,$6F,$4B,$41,$71,$82,$FF,$01,$72,$C4,$02,$73  ; $8A0F
        fcb $00,$21,$72,$90,$22,$6F,$43,$FF,$01,$72,$C3,$02,$72,$FF,$21,$72  ; $8A1F
        fcb $8F,$22,$72,$F9,$FF,$01,$72,$C2,$02,$72,$FE,$21,$72,$8E,$22,$72  ; $8A2F
        fcb $F8,$FF,$01,$72,$C1,$02,$72,$FD,$21,$72,$8D,$22,$73,$0D,$FF,$01  ; $8A3F
        fcb $72,$C0,$02,$72,$FC,$21,$72,$8C,$22,$73,$0C,$FF,$01,$6E,$6F,$02  ; $8A4F
        fcb $73,$69,$21,$72,$8B,$22,$73,$0B,$FF,$02,$6F,$8D,$21,$72,$CE,$22  ; $8A5F
        fcb $73,$0A,$FF,$21,$72,$CD,$22,$73,$09,$FF,$21,$72,$CC,$22,$73,$08  ; $8A6F
        fcb $FF,$21,$72,$CB,$22,$73,$07,$FF,$21,$72,$CA,$22,$73,$06,$FF,$21  ; $8A7F
        fcb $72,$C9,$22,$73,$05,$41,$70,$29,$FF,$21,$72,$C8,$22,$73,$04,$41  ; $8A8F
        fcb $72,$94,$FF,$21,$72,$C7,$22,$73,$03,$41,$72,$93,$FF,$21,$72,$C6  ; $8A9F
        fcb $22,$73,$02,$41,$72,$92,$FF,$21,$72,$C5,$22,$73,$01,$41,$72,$91  ; $8AAF
        fcb $42,$00,$BE,$FF,$01,$73,$99,$02,$73,$D7,$21,$70,$BF,$22,$74,$9B  ; $8ABF
        fcb $FF,$01,$73,$98,$02,$73,$D6,$21,$70,$BE,$22,$70,$77,$FF,$01,$73  ; $8ACF
        fcb $97,$02,$73,$D5,$21,$70,$BD,$22,$70,$76,$FF,$01,$73,$96,$02,$73  ; $8ADF
        fcb $D4,$21,$70,$BC,$22,$74,$98,$FF,$01,$73,$95,$02,$74,$9E,$21,$70  ; $8AEF
        fcb $BB,$22,$74,$97,$FF,$01,$6F,$A9,$02,$74,$BE,$21,$70,$BA,$22,$76  ; $8AFF
        fcb $0D,$FF,$02,$00,$C0,$21,$73,$A3,$22,$78,$0A,$FF,$21,$73,$A2,$22  ; $8B0F
        fcb $78,$09,$FF,$21,$73,$A1,$22,$00,$C4,$FF,$21,$73,$A0,$22,$73,$DE  ; $8B1F
        fcb $FF,$21,$73,$9F,$22,$73,$DD,$FF,$21,$73,$9E,$22,$73,$DC,$41,$6F  ; $8B2F
        fcb $A8,$FF,$21,$73,$9D,$22,$73,$DB,$41,$70,$C3,$FF,$21,$73,$9C,$22  ; $8B3F
        fcb $73,$DA,$41,$70,$C2,$FF,$21,$73,$9B,$22,$73,$D9,$41,$70,$C1,$42  ; $8B4F
        fcb $00,$BE,$FF,$21,$73,$9A,$22,$73,$D8,$41,$70,$C0,$42,$6F,$43,$FF  ; $8B5F
        fcb $01,$74,$F8,$02,$75,$39,$21,$73,$63,$22,$73,$D0,$FF,$01,$74,$F7  ; $8B6F
        fcb $02,$75,$38,$21,$73,$62,$22,$73,$CF,$FF,$01,$75,$22,$02,$75,$37  ; $8B7F
        fcb $21,$73,$61,$22,$73,$CE,$FF,$01,$75,$21,$02,$75,$36,$21,$73,$60  ; $8B8F
        fcb $22,$74,$B7,$FF,$01,$75,$73,$02,$75,$A7,$21,$73,$5F,$22,$74,$B6  ; $8B9F
        fcb $FF,$01,$00,$C1,$02,$76,$15,$21,$73,$5E,$22,$75,$44,$FF,$02,$6E  ; $8BAF
        fcb $AF,$21,$73,$5D,$22,$75,$43,$FF,$21,$73,$5C,$22,$75,$42,$FF,$21  ; $8BBF
        fcb $73,$5B,$22,$75,$41,$FF,$21,$73,$5A,$22,$75,$40,$FF,$21,$73,$59  ; $8BCF
        fcb $22,$75,$3F,$FF,$21,$74,$FD,$22,$75,$3E,$41,$6E,$AE,$FF,$21,$74  ; $8BDF
        fcb $FC,$22,$75,$3D,$41,$73,$67,$FF,$21,$74,$FB,$22,$75,$3C,$41,$73  ; $8BEF
        fcb $66,$42,$00,$BE,$FF,$21,$74,$FA,$22,$75,$3B,$41,$73,$65,$42,$6F  ; $8BFF
        fcb $43,$FF,$21,$74,$F9,$22,$75,$3A,$41,$73,$64,$42,$74,$9B,$FF,$01  ; $8C0F
        fcb $00,$C1,$02,$76,$64,$21,$75,$A1,$22,$74,$F2,$FF,$02,$76,$63,$21  ; $8C1F
        fcb $75,$A0,$22,$76,$73,$FF,$02,$76,$62,$21,$76,$82,$22,$76,$72,$FF  ; $8C2F
        fcb $02,$76,$61,$21,$76,$81,$22,$76,$71,$FF,$02,$76,$60,$21,$76,$80  ; $8C3F
        fcb $22,$76,$70,$FF,$02,$76,$5F,$21,$76,$7F,$22,$76,$6F,$FF,$02,$00  ; $8C4F
        fcb $C5,$21,$76,$7E,$22,$76,$6E,$FF,$21,$76,$7D,$22,$76,$6D,$FF,$21  ; $8C5F
        fcb $76,$7C,$22,$76,$6C,$FF,$21,$76,$7B,$22,$76,$6B,$FF,$21,$76,$7A  ; $8C6F
        fcb $22,$76,$6A,$FF,$21,$76,$79,$22,$76,$69,$41,$00,$BD,$FF,$21,$76  ; $8C7F
        fcb $8A,$22,$76,$68,$41,$6E,$92,$42,$00,$BE,$FF,$21,$76,$9F,$22,$76  ; $8C8F
        fcb $67,$41,$6E,$91,$42,$6F,$43,$FF,$21,$77,$1F,$22,$76,$66,$41,$75  ; $8C9F
        fcb $A3,$42,$74,$9B,$FF,$21,$70,$A1,$22,$76,$65,$41,$75,$A2,$42,$73  ; $8CAF
        fcb $D0,$FF,$02,$76,$E0,$21,$6E,$92,$22,$74,$F1,$FF,$02,$76,$DF,$21  ; $8CBF
        fcb $75,$1E,$22,$74,$F0,$FF,$02,$76,$DE,$21,$75,$1D,$22,$74,$EF,$FF  ; $8CCF
        fcb $02,$76,$DD,$21,$75,$1C,$22,$74,$EE,$FF,$02,$76,$DC,$21,$75,$1B  ; $8CDF
        fcb $22,$74,$ED,$FF,$02,$76,$DB,$21,$75,$1A,$22,$74,$EC,$FF,$02,$6F  ; $8CEF
        fcb $1A,$21,$75,$19,$22,$74,$EB,$FF,$21,$75,$18,$22,$74,$EA,$FF,$21  ; $8CFF
        fcb $75,$17,$22,$76,$E8,$FF,$21,$75,$78,$22,$76,$E7,$FF,$21,$75,$77  ; $8D0F
        fcb $22,$76,$E6,$FF,$21,$75,$76,$22,$76,$E5,$42,$00,$BE,$FF,$21,$75  ; $8D1F
        fcb $75,$22,$76,$E4,$42,$6F,$43,$FF,$21,$75,$74,$22,$76,$E3,$42,$74  ; $8D2F
        fcb $9B,$FF,$21,$75,$73,$22,$76,$E2,$42,$73,$D0,$FF,$21,$00,$C1,$22  ; $8D3F
        fcb $76,$E1,$41,$00,$BD,$42,$74,$F2,$FF,$01,$77,$3E,$21,$77,$4E,$FF  ; $8D4F
        fcb $01,$77,$3D,$21,$77,$4D,$FF,$01,$77,$3C,$21,$77,$4C,$FF,$01,$77  ; $8D5F
        fcb $3B,$21,$77,$4B,$FF,$01,$77,$3A,$21,$77,$4A,$FF,$01,$77,$39,$21  ; $8D6F
        fcb $77,$49,$FF,$01,$6E,$6F,$21,$77,$48,$FF,$21,$77,$47,$FF,$21,$77  ; $8D7F
        fcb $46,$FF,$21,$77,$45,$FF,$21,$77,$44,$FF,$21,$77,$43,$FF,$21,$77  ; $8D8F
        fcb $42,$FF,$21,$77,$41,$41,$6F,$ED,$FF,$21,$77,$40,$41,$77,$50,$FF  ; $8D9F
        fcb $21,$77,$3F,$41,$77,$4F,$FF,$01,$77,$57,$02,$72,$22,$21,$77,$35  ; $8DAF
        fcb $FF,$01,$77,$56,$02,$72,$21,$21,$77,$34,$FF,$01,$77,$55,$02,$72  ; $8DBF
        fcb $20,$21,$77,$33,$FF,$01,$77,$54,$02,$72,$1F,$21,$77,$32,$22,$00  ; $8DCF
        fcb $BE,$FF,$01,$77,$53,$02,$72,$1E,$21,$77,$31,$22,$70,$9F,$FF,$01  ; $8DDF
        fcb $77,$52,$02,$00,$BF,$21,$77,$30,$22,$70,$9E,$FF,$01,$6F,$A9,$21  ; $8DEF
        fcb $77,$2F,$22,$70,$9D,$FF,$21,$77,$2E,$22,$70,$9C,$FF,$21,$77,$5F  ; $8DFF
        fcb $22,$70,$9B,$FF,$21,$77,$5E,$22,$70,$9A,$FF,$21,$77,$5D,$22,$70  ; $8E0F
        fcb $99,$FF,$21,$77,$5C,$22,$72,$27,$FF,$21,$77,$5B,$22,$72,$26,$FF  ; $8E1F
        fcb $21,$77,$5A,$22,$72,$25,$41,$70,$29,$FF,$21,$77,$59,$22,$72,$24  ; $8E2F
        fcb $41,$77,$37,$FF,$21,$77,$58,$22,$72,$23,$41,$77,$36,$FF,$01,$77  ; $8E3F
        fcb $A8,$02,$6F,$4A,$21,$77,$B8,$22,$00,$BE,$FF,$01,$77,$A7,$02,$6F  ; $8E4F
        fcb $49,$21,$77,$B7,$22,$6E,$D9,$FF,$01,$77,$A6,$02,$6F,$48,$21,$77  ; $8E5F
        fcb $B6,$22,$00,$C8,$FF,$01,$77,$BE,$02,$6F,$47,$21,$77,$B5,$22,$6F  ; $8E6F
        fcb $57,$FF,$01,$77,$BD,$02,$6F,$46,$21,$77,$B4,$22,$6F,$56,$FF,$01  ; $8E7F
        fcb $77,$BC,$02,$6F,$45,$21,$77,$B3,$22,$6F,$55,$FF,$01,$00,$C1,$02  ; $8E8F
        fcb $00,$BF,$21,$77,$B2,$22,$6F,$54,$FF,$21,$77,$B1,$22,$6F,$53,$FF  ; $8E9F
        fcb $21,$77,$B0,$22,$6F,$52,$FF,$21,$77,$AF,$22,$6F,$51,$FF,$21,$77  ; $8EAF
        fcb $AE,$22,$6F,$50,$FF,$21,$77,$AD,$22,$6F,$4F,$FF,$21,$77,$AC,$22  ; $8EBF
        fcb $6F,$4E,$FF,$21,$77,$AB,$22,$6F,$4D,$41,$6F,$A8,$FF,$21,$77,$AA  ; $8ECF
        fcb $22,$6F,$4C,$41,$77,$BA,$FF,$21,$77,$A9,$22,$6F,$4B,$41,$77,$B9  ; $8EDF
        fcb $FF,$01,$73,$81,$02,$73,$00,$21,$73,$91,$22,$6F,$43,$FF,$01,$73  ; $8EEF
        fcb $80,$02,$72,$FF,$21,$73,$90,$22,$72,$F9,$FF,$01,$73,$7F,$02,$72  ; $8EFF
        fcb $FE,$21,$73,$8F,$22,$72,$F8,$FF,$01,$73,$7E,$02,$72,$FD,$21,$73  ; $8F0F
        fcb $8E,$22,$73,$0D,$FF,$01,$73,$7D,$02,$72,$FC,$21,$73,$8D,$22,$73  ; $8F1F
        fcb $0C,$FF,$01,$73,$7C,$02,$73,$69,$21,$73,$8C,$22,$73,$0B,$FF,$02  ; $8F2F
        fcb $6F,$8D,$21,$73,$8B,$22,$73,$0A,$FF,$21,$73,$8A,$22,$73,$09,$FF  ; $8F3F
        fcb $21,$73,$89,$22,$73,$08,$FF,$21,$73,$88,$22,$73,$07,$FF,$21,$73  ; $8F4F
        fcb $87,$22,$73,$06,$FF,$21,$73,$86,$22,$73,$05,$FF,$21,$73,$85,$22  ; $8F5F
        fcb $73,$04,$FF,$21,$73,$84,$22,$73,$03,$41,$6E,$AE,$FF,$21,$73,$83  ; $8F6F
        fcb $22,$73,$02,$41,$73,$93,$FF,$21,$73,$82,$22,$73,$01,$41,$73,$92  ; $8F7F
        fcb $42,$00,$BE,$FF,$01,$76,$4B,$02,$73,$D7,$21,$76,$5B,$22,$74,$9B  ; $8F8F
        fcb $FF,$01,$76,$4A,$02,$73,$D6,$21,$76,$5A,$22,$70,$77,$FF,$01,$76  ; $8F9F
        fcb $49,$02,$73,$D5,$21,$76,$59,$22,$70,$76,$FF,$01,$76,$48,$02,$73  ; $8FAF
        fcb $D4,$21,$76,$58,$22,$74,$98,$FF,$01,$76,$47,$02,$74,$9E,$21,$76  ; $8FBF
        fcb $57,$22,$74,$97,$FF,$01,$76,$46,$02,$74,$BE,$21,$76,$56,$22,$76  ; $8FCF
        fcb $0D,$FF,$02,$00,$C0,$21,$76,$55,$22,$78,$0A,$FF,$21,$76,$54,$22  ; $8FDF
        fcb $78,$09,$FF,$21,$76,$53,$22,$00,$C4,$FF,$21,$76,$52,$22,$73,$DE  ; $8FEF
        fcb $FF,$21,$76,$51,$22,$73,$DD,$FF,$21,$76,$50,$22,$73,$DC,$FF,$21  ; $8FFF
        fcb $76,$4F,$22,$73,$DB,$FF,$21,$76,$4E,$22,$73,$DA,$41,$00,$BD,$FF  ; $900F
        fcb $21,$76,$4D,$22,$73,$D9,$41,$76,$5D,$42,$00,$BE,$FF,$21,$76,$4C  ; $901F
        fcb $22,$73,$D8,$41,$76,$5C,$42,$6F,$43,$FF,$01,$77,$93,$02,$75,$39  ; $902F
        fcb $21,$77,$8B,$22,$73,$D0,$FF,$01,$77,$92,$02,$75,$38,$21,$77,$8A  ; $903F
        fcb $22,$73,$CF,$FF,$01,$77,$91,$02,$75,$37,$21,$77,$A1,$22,$73,$CE  ; $904F
        fcb $FF,$01,$77,$90,$02,$75,$36,$21,$77,$A0,$22,$74,$B7,$FF,$01,$77  ; $905F
        fcb $8F,$02,$75,$A7,$21,$77,$9F,$22,$74,$B6,$FF,$01,$77,$8E,$02,$76  ; $906F
        fcb $15,$21,$77,$9E,$22,$75,$44,$FF,$02,$6E,$AF,$21,$77,$9D,$22,$75  ; $907F
        fcb $43,$FF,$21,$77,$9C,$22,$75,$42,$FF,$21,$77,$9B,$22,$75,$41,$FF  ; $908F
        fcb $21,$77,$9A,$22,$75,$40,$FF,$21,$77,$99,$22,$75,$3F,$FF,$21,$77  ; $909F
        fcb $98,$22,$75,$3E,$FF,$21,$77,$97,$22,$75,$3D,$FF,$21,$77,$96,$22  ; $90AF
        fcb $75,$3C,$42,$00,$BE,$FF,$21,$77,$95,$22,$75,$3B,$41,$77,$8D,$42  ; $90BF
        fcb $6F,$43,$FF,$21,$77,$94,$22,$75,$3A,$41,$77,$8C,$42,$74,$9B,$FF  ; $90CF
        fcb $01,$78,$13,$02,$76,$64,$21,$72,$55,$22,$76,$D7,$FF,$01,$78,$8C  ; $90DF
        fcb $02,$76,$63,$21,$72,$54,$22,$76,$D6,$FF,$01,$78,$8B,$02,$76,$62  ; $90EF
        fcb $21,$72,$53,$22,$76,$D5,$FF,$01,$78,$8A,$02,$76,$61,$21,$72,$52  ; $90FF
        fcb $22,$76,$D4,$FF,$01,$78,$89,$02,$76,$60,$21,$72,$51,$22,$76,$D3  ; $910F
        fcb $FF,$01,$78,$A0,$02,$76,$5F,$21,$72,$50,$22,$76,$D2,$FF,$02,$00  ; $911F
        fcb $C5,$21,$72,$4F,$22,$76,$D1,$FF,$21,$75,$0D,$22,$76,$D0,$FF,$21  ; $912F
        fcb $78,$1B,$22,$7A,$2E,$FF,$21,$78,$1A,$22,$7A,$2D,$FF,$21,$78,$19  ; $913F
        fcb $22,$7A,$2C,$FF,$21,$78,$18,$22,$7A,$2B,$FF,$21,$78,$17,$22,$7A  ; $914F
        fcb $3A,$FF,$21,$78,$16,$22,$76,$67,$42,$6F,$19,$FF,$21,$78,$15,$22  ; $915F
        fcb $76,$66,$41,$00,$BD,$42,$76,$D9,$FF,$21,$78,$14,$22,$76,$65,$41  ; $916F
        fcb $6E,$C9,$42,$76,$D8,$FF,$01,$75,$24,$02,$7A,$17,$21,$6E,$92,$22  ; $917F
        fcb $78,$85,$FF,$01,$74,$F7,$02,$7A,$16,$21,$75,$1E,$22,$78,$84,$FF  ; $918F
        fcb $01,$75,$22,$02,$7B,$08,$21,$75,$32,$22,$78,$83,$FF,$01,$75,$21  ; $919F
        fcb $02,$7B,$26,$21,$75,$31,$22,$78,$82,$FF,$01,$75,$73,$02,$7B,$56  ; $91AF
        fcb $21,$75,$30,$22,$78,$81,$FF,$01,$00,$C1,$02,$76,$DB,$21,$75,$2F  ; $91BF
        fcb $22,$78,$80,$FF,$02,$6F,$1A,$21,$75,$2E,$22,$78,$7F,$FF,$21,$75  ; $91CF
        fcb $2D,$22,$78,$7E,$FF,$21,$75,$2C,$22,$7A,$1F,$FF,$21,$75,$2B,$22  ; $91DF
        fcb $7A,$1E,$FF,$21,$75,$2A,$22,$7A,$1D,$FF,$21,$75,$29,$22,$7A,$1C  ; $91EF
        fcb $FF,$21,$75,$28,$22,$7A,$1B,$FF,$21,$75,$27,$22,$7A,$1A,$42,$6F  ; $91FF
        fcb $8C,$FF,$21,$75,$26,$22,$7A,$19,$42,$78,$87,$FF,$21,$75,$25,$22  ; $920F
        fcb $7A,$18,$41,$00,$BD,$42,$78,$86,$FF,$21,$7B,$66,$FF,$21,$7B,$76  ; $921F
        fcb $22,$73,$15,$FF,$21,$72,$7C,$22,$7B,$86,$FF,$21,$78,$31,$22,$7B  ; $922F
        fcb $91,$FF,$21,$7B,$A1,$22,$7B,$B1,$FF,$21,$7B,$C1,$22,$74,$A7,$FF  ; $923F
        fcb $21,$7B,$D0,$22,$75,$B0,$FF,$21,$7B,$DD,$22,$7B,$E9,$FF,$21,$7A  ; $924F
        fcb $0E,$FF,$21,$7A,$0D,$FF,$21,$7A,$0C,$FF,$21,$7A,$0B,$FF,$21,$7A  ; $925F
        fcb $0A,$FF,$21,$7A,$09,$FF,$21,$7A,$08,$FF,$21,$7A,$07,$FF,$21,$00  ; $926F
        fcb $BC,$FF,$21,$7A,$05,$41,$76,$45,$FF,$21,$7A,$04,$41,$76,$44,$FF  ; $927F
        fcb $21,$7A,$03,$41,$76,$43,$FF,$21,$6E,$AF,$41,$76,$42,$FF,$41,$76  ; $928F
        fcb $41,$FF,$41,$7A,$10,$FF,$41,$7A,$0F,$FF,$21,$7B,$F9,$FF,$21,$7C  ; $929F
        fcb $07,$FF,$21,$7C,$06,$FF,$21,$7C,$05,$FF,$21,$7C,$04,$FF,$21,$7C  ; $92AF
        fcb $03,$FF,$21,$7C,$02,$FF,$21,$7C,$01,$FF,$21,$7C,$10,$FF,$21,$7C  ; $92BF
        fcb $20,$41,$7A,$01,$FF,$21,$7C,$30,$41,$7A,$00,$FF,$21,$7C,$40,$41  ; $92CF
        fcb $79,$FF,$FF,$21,$6F,$1A,$41,$79,$FE,$FF,$41,$79,$FD,$FF,$41,$7B  ; $92DF
        fcb $FB,$FF,$41,$7B,$FA,$FF,$21,$7C,$50,$22,$6F,$3D,$FF,$21,$7C,$5E  ; $92EF
        fcb $22,$6F,$3C,$FF,$21,$7C,$5D,$22,$6F,$3B,$FF,$21,$7C,$5C,$22,$6F  ; $92FF
        fcb $3A,$FF,$21,$7C,$5B,$22,$6F,$39,$FF,$21,$7C,$5A,$22,$6F,$38,$FF  ; $930F
        fcb $21,$7C,$59,$22,$6F,$37,$FF,$21,$7C,$58,$22,$6F,$36,$FF,$21,$7C  ; $931F
        fcb $67,$22,$6F,$06,$FF,$21,$7C,$77,$22,$6F,$34,$41,$77,$8D,$42,$00  ; $932F
        fcb $BE,$FF,$21,$7C,$87,$22,$6F,$45,$41,$77,$8C,$42,$6F,$43,$FF,$21  ; $933F
        fcb $6F,$AA,$22,$00,$BF,$41,$77,$8B,$42,$6F,$42,$FF,$21,$6F,$A9,$41  ; $934F
        fcb $78,$9C,$42,$6F,$41,$FF,$41,$78,$9B,$42,$6F,$40,$FF,$41,$7C,$52  ; $935F
        fcb $42,$6F,$3F,$FF,$41,$7C,$51,$42,$6F,$3E,$FF,$21,$7C,$97,$22,$73  ; $936F
        fcb $74,$FF,$21,$7C,$A4,$22,$73,$73,$FF,$21,$7C,$A3,$22,$73,$72,$FF  ; $937F
        fcb $21,$7C,$A2,$22,$73,$71,$FF,$21,$7C,$A1,$22,$73,$70,$FF,$21,$7C  ; $938F
        fcb $A0,$22,$73,$6F,$FF,$21,$7C,$9F,$22,$73,$6E,$FF,$21,$7C,$9E,$22  ; $939F
        fcb $73,$6D,$FF,$21,$7C,$AC,$22,$73,$6C,$FF,$21,$75,$21,$22,$73,$6B  ; $93AF
        fcb $42,$73,$7B,$FF,$21,$75,$73,$22,$73,$6A,$41,$00,$BD,$42,$73,$7A  ; $93BF
        fcb $FF,$21,$00,$C1,$22,$73,$69,$41,$6E,$92,$42,$73,$79,$FF,$22,$6F  ; $93CF
        fcb $8D,$41,$6E,$91,$42,$73,$78,$FF,$41,$76,$9B,$42,$73,$77,$FF,$41  ; $93DF
        fcb $7C,$99,$42,$73,$76,$FF,$41,$7C,$98,$42,$73,$75,$FF,$02,$7C,$DB  ; $93EF
        fcb $7C,$DF,$7C,$E6,$7C,$ED,$7C,$F4,$7C,$FB,$7D,$02,$7D,$09,$02,$7D  ; $93FF
        fcb $10,$7D,$14,$7D,$1B,$7D,$22,$7D,$29,$7D,$30,$7D,$37,$7D,$3E,$02  ; $940F
        fcb $7D,$45,$7D,$49,$7D,$50,$7D,$57,$7D,$5E,$7D,$65,$7D,$6C,$7D,$73  ; $941F
        fcb $02,$7D,$7A,$7D,$7E,$7D,$85,$7D,$8C,$7D,$93,$7D,$9A,$7D,$A1,$7D  ; $942F
        fcb $A8,$20,$7D,$AF,$7D,$B6,$7D,$BD,$7D,$C4,$7D,$CB,$7D,$D2,$7D,$D9  ; $943F
        fcb $7D,$E0,$7D,$E4,$7D,$E8,$7D,$EC,$7D,$F0,$7D,$F7,$7D,$FE,$7E,$05  ; $944F
        fcb $7E,$0C,$7E,$13,$7E,$1D,$7E,$27,$7E,$31,$7E,$3B,$7E,$45,$7E,$4F  ; $945F
        fcb $7E,$59,$7E,$60,$7E,$67,$7E,$6E,$7E,$75,$7E,$7F,$7E,$89,$7E,$93  ; $946F
        fcb $7E,$9D,$7E,$AA,$7E,$B7,$7E,$C1,$7E,$CB,$7E,$D5,$7E,$DF,$7E,$E9  ; $947F
        fcb $7E,$F3,$7E,$FA,$7F,$01,$7F,$08,$7F,$0F,$7F,$19,$7F,$26,$7F,$33  ; $948F
        fcb $7F,$40,$7F,$4D,$7F,$5A,$7F,$67,$7F,$74,$7F,$81,$7F,$8E,$7F,$9B  ; $949F
        fcb $7F,$A5,$7F,$AC,$7F,$B3,$7F,$BA,$7F,$C1,$7F,$CB,$7F,$D5,$7F,$E2  ; $94AF
        fcb $7F,$EF,$7F,$FC,$80,$09,$80,$16,$80,$23,$80,$30,$80,$3D,$80,$4A  ; $94BF
        fcb $80,$54,$80,$5B,$80,$62,$80,$69,$80,$70,$80,$7A,$80,$84,$80,$8E  ; $94CF
        fcb $80,$9B,$80,$A8,$80,$B5,$80,$C2,$80,$CF,$80,$DC,$80,$E9,$80,$F6  ; $94DF
        fcb $81,$00,$81,$07,$81,$0E,$81,$15,$81,$1C,$81,$26,$81,$30,$81,$3A  ; $94EF
        fcb $81,$44,$81,$51,$81,$5E,$81,$6B,$81,$78,$81,$85,$81,$92,$81,$9F  ; $94FF
        fcb $81,$AC,$81,$B3,$81,$BA,$81,$C1,$81,$C8,$81,$D2,$81,$DC,$81,$E6  ; $950F
        fcb $81,$F0,$81,$FA,$82,$04,$82,$0E,$82,$18,$82,$25,$82,$32,$82,$3F  ; $951F
        fcb $82,$49,$82,$50,$82,$57,$82,$5E,$82,$65,$82,$6F,$82,$79,$82,$83  ; $952F
        fcb $82,$8D,$20,$82,$97,$82,$9E,$82,$A5,$82,$AC,$82,$B3,$82,$BA,$82  ; $953F
        fcb $C1,$82,$C8,$82,$CC,$82,$D0,$82,$D4,$82,$D8,$82,$DC,$82,$E0,$82  ; $954F
        fcb $E7,$82,$EE,$82,$F5,$83,$02,$83,$0F,$83,$1C,$83,$29,$83,$36,$83  ; $955F
        fcb $43,$83,$4D,$83,$54,$83,$5B,$83,$62,$83,$69,$83,$70,$83,$77,$83  ; $956F
        fcb $81,$83,$8B,$83,$98,$83,$A5,$83,$B2,$83,$BF,$83,$CC,$83,$D9,$83  ; $957F
        fcb $E6,$83,$F0,$83,$F7,$83,$FE,$84,$05,$84,$0C,$84,$13,$84,$1A,$84  ; $958F
        fcb $24,$84,$31,$84,$3E,$84,$4B,$84,$58,$84,$65,$84,$72,$84,$7F,$84  ; $959F
        fcb $8C,$84,$96,$84,$9D,$84,$A4,$84,$AB,$84,$B2,$84,$B9,$84,$C0,$84  ; $95AF
        fcb $CA,$84,$D7,$84,$E4,$84,$F1,$84,$FE,$85,$0B,$85,$18,$85,$25,$85  ; $95BF
        fcb $32,$85,$3C,$85,$43,$85,$4A,$85,$51,$85,$58,$85,$5F,$85,$66,$85  ; $95CF
        fcb $70,$85,$7D,$85,$8A,$85,$97,$85,$A4,$85,$B1,$85,$BE,$85,$CB,$85  ; $95DF
        fcb $D8,$85,$E2,$85,$E9,$85,$F0,$85,$F7,$85,$FE,$86,$05,$86,$0C,$86  ; $95EF
        fcb $16,$86,$20,$86,$2D,$86,$3A,$86,$47,$86,$54,$86,$61,$86,$6E,$86  ; $95FF
        fcb $7B,$86,$88,$86,$8F,$86,$96,$86,$9D,$86,$A4,$86,$AB,$86,$B2,$86  ; $960F
        fcb $BC,$86,$C6,$86,$D0,$86,$DA,$86,$E4,$86,$EE,$86,$FB,$87,$08,$87  ; $961F
        fcb $15,$87,$1F,$87,$26,$87,$2D,$87,$34,$87,$3B,$87,$42,$87,$49,$87  ; $962F
        fcb $53,$87,$5D,$02,$87,$67,$87,$6B,$87,$72,$87,$79,$87,$80,$87,$87  ; $963F
        fcb $87,$8E,$87,$95,$02,$87,$9C,$87,$A0,$87,$A7,$87,$AE,$87,$B5,$87  ; $964F
        fcb $BC,$87,$C3,$87,$CA,$02,$87,$D1,$87,$D5,$87,$DC,$87,$E3,$87,$EA  ; $965F
        fcb $87,$F1,$87,$F8,$87,$FF,$02,$88,$06,$88,$0A,$88,$11,$88,$18,$88  ; $966F
        fcb $1F,$88,$26,$88,$2D,$88,$34,$02,$88,$3B,$88,$3F,$88,$46,$88,$4D  ; $967F
        fcb $88,$54,$88,$5B,$88,$62,$88,$69,$20,$88,$70,$88,$77,$88,$7E,$88  ; $968F
        fcb $85,$88,$8C,$88,$93,$88,$9A,$88,$A1,$88,$A5,$88,$A9,$88,$AD,$88  ; $969F
        fcb $B1,$88,$B8,$88,$BF,$88,$C6,$88,$CD,$88,$D4,$88,$DE,$88,$E8,$88  ; $96AF
        fcb $F2,$88,$FF,$89,$0C,$89,$19,$89,$23,$89,$2A,$89,$31,$89,$38,$89  ; $96BF
        fcb $3F,$89,$49,$89,$53,$89,$5D,$89,$67,$89,$71,$89,$7E,$89,$8B,$89  ; $96CF
        fcb $98,$89,$A5,$89,$B2,$89,$BF,$89,$CC,$89,$D3,$89,$DA,$89,$E1,$89  ; $96DF
        fcb $E8,$89,$F2,$89,$FC,$8A,$06,$8A,$10,$8A,$1A,$8A,$27,$8A,$34,$8A  ; $96EF
        fcb $41,$8A,$4E,$8A,$5B,$8A,$68,$8A,$72,$8A,$79,$8A,$80,$8A,$87,$8A  ; $96FF
        fcb $8E,$8A,$98,$8A,$A2,$8A,$AC,$8A,$B6,$8A,$C3,$8A,$D0,$8A,$DD,$8A  ; $970F
        fcb $EA,$8A,$F7,$8B,$04,$8B,$11,$8B,$1B,$8B,$22,$8B,$29,$8B,$30,$8B  ; $971F
        fcb $37,$8B,$41,$8B,$4B,$8B,$55,$8B,$62,$8B,$6F,$8B,$7C,$8B,$89,$8B  ; $972F
        fcb $96,$8B,$A3,$8B,$B0,$8B,$BD,$8B,$C7,$8B,$CE,$8B,$D5,$8B,$DC,$8B  ; $973F
        fcb $E3,$8B,$ED,$8B,$F7,$8C,$04,$8C,$11,$8C,$1E,$8C,$2B,$8C,$35,$8C  ; $974F
        fcb $3F,$8C,$49,$8C,$53,$8C,$5D,$8C,$67,$8C,$6E,$8C,$75,$8C,$7C,$8C  ; $975F
        fcb $83,$8C,$8D,$8C,$9A,$8C,$A7,$8C,$B4,$8C,$C1,$8C,$CB,$8C,$D5,$8C  ; $976F
        fcb $DF,$8C,$E9,$8C,$F3,$8C,$FD,$8D,$07,$8D,$0E,$8D,$15,$8D,$1C,$8D  ; $977F
        fcb $23,$8D,$2D,$8D,$37,$8D,$41,$8D,$4B,$20,$8D,$58,$8D,$5F,$8D,$66  ; $978F
        fcb $8D,$6D,$8D,$74,$8D,$7B,$8D,$82,$8D,$89,$8D,$8D,$8D,$91,$8D,$95  ; $979F
        fcb $8D,$99,$8D,$9D,$8D,$A1,$8D,$A8,$8D,$AF,$8D,$B6,$8D,$C0,$8D,$CA  ; $97AF
        fcb $8D,$D4,$8D,$E1,$8D,$EE,$8D,$FB,$8E,$05,$8E,$0C,$8E,$13,$8E,$1A  ; $97BF
        fcb $8E,$21,$8E,$28,$8E,$2F,$8E,$39,$8E,$43,$8E,$4D,$8E,$5A,$8E,$67  ; $97CF
        fcb $8E,$74,$8E,$81,$8E,$8E,$8E,$9B,$8E,$A8,$8E,$AF,$8E,$B6,$8E,$BD  ; $97DF
        fcb $8E,$C4,$8E,$CB,$8E,$D2,$8E,$DC,$8E,$E6,$8E,$F0,$8E,$FD,$8F,$0A  ; $97EF
        fcb $8F,$17,$8F,$24,$8F,$31,$8F,$3E,$8F,$48,$8F,$4F,$8F,$56,$8F,$5D  ; $97FF
        fcb $8F,$64,$8F,$6B,$8F,$72,$8F,$7C,$8F,$86,$8F,$93,$8F,$A0,$8F,$AD  ; $980F
        fcb $8F,$BA,$8F,$C7,$8F,$D4,$8F,$E1,$8F,$EB,$8F,$F2,$8F,$F9,$90,$00  ; $981F
        fcb $90,$07,$90,$0E,$90,$15,$90,$1F,$90,$2C,$90,$39,$90,$46,$90,$53  ; $982F
        fcb $90,$60,$90,$6D,$90,$7A,$90,$87,$90,$91,$90,$98,$90,$9F,$90,$A6  ; $983F
        fcb $90,$AD,$90,$B4,$90,$BB,$90,$C5,$90,$D2,$90,$DF,$90,$EC,$90,$F9  ; $984F
        fcb $91,$06,$91,$13,$91,$20,$91,$2D,$91,$37,$91,$3E,$91,$45,$91,$4C  ; $985F
        fcb $91,$53,$91,$5A,$91,$61,$91,$6B,$91,$78,$91,$85,$91,$92,$91,$9F  ; $986F
        fcb $91,$AC,$91,$B9,$91,$C6,$91,$D3,$91,$DD,$91,$E4,$91,$EB,$91,$F2  ; $987F
        fcb $91,$F9,$92,$00,$92,$07,$92,$11,$92,$1B,$02,$92,$28,$92,$2C,$92  ; $988F
        fcb $33,$92,$3A,$92,$41,$92,$48,$92,$4F,$92,$56,$20,$92,$5D,$92,$61  ; $989F
        fcb $92,$65,$92,$69,$92,$6D,$92,$71,$92,$75,$92,$79,$92,$7D,$92,$81  ; $98AF
        fcb $92,$88,$92,$8F,$92,$96,$92,$9D,$92,$A1,$92,$A5,$92,$5D,$92,$61  ; $98BF
        fcb $92,$65,$92,$69,$92,$6D,$92,$71,$92,$75,$92,$79,$92,$7D,$92,$81  ; $98CF
        fcb $92,$88,$92,$8F,$92,$96,$92,$9D,$92,$A1,$92,$A5,$92,$A9,$92,$AD  ; $98DF
        fcb $92,$B1,$92,$B5,$92,$B9,$92,$BD,$92,$C1,$92,$C5,$92,$C9,$92,$CD  ; $98EF
        fcb $92,$D4,$92,$DB,$92,$E2,$92,$E9,$92,$ED,$92,$F1,$92,$A9,$92,$AD  ; $98FF
        fcb $92,$B1,$92,$B5,$92,$B9,$92,$BD,$92,$C1,$92,$C5,$92,$C9,$92,$CD  ; $990F
        fcb $92,$D4,$92,$DB,$92,$E2,$92,$E9,$92,$ED,$92,$F1,$92,$F5,$92,$FC  ; $991F
        fcb $93,$03,$93,$0A,$93,$11,$93,$18,$93,$1F,$93,$26,$93,$2D,$93,$34  ; $992F
        fcb $93,$41,$93,$4E,$93,$5B,$93,$65,$93,$6C,$93,$73,$92,$F5,$92,$FC  ; $993F
        fcb $93,$03,$93,$0A,$93,$11,$93,$18,$93,$1F,$93,$26,$93,$2D,$93,$34  ; $994F
        fcb $93,$41,$93,$4E,$93,$5B,$93,$65,$93,$6C,$93,$73,$93,$7A,$93,$81  ; $995F
        fcb $93,$88,$93,$8F,$93,$96,$93,$9D,$93,$A4,$93,$AB,$93,$B2,$93,$B9  ; $996F
        fcb $93,$C3,$93,$D0,$93,$DD,$93,$E7,$93,$EE,$93,$F5,$93,$7A,$93,$81  ; $997F
        fcb $93,$88,$93,$8F,$93,$96,$93,$9D,$93,$A4,$93,$AB,$93,$B2,$93,$B9  ; $998F
        fcb $93,$C3,$93,$D0,$93,$DD,$93,$E7,$93,$EE,$93,$F5,$7C,$BB,$7C,$CB  ; $999F
        fcb $72,$0A,$72,$08,$72,$06,$72,$04,$6E,$6F,$93,$FC,$93,$FC,$94,$0D  ; $99AF
        fcb $94,$1E,$94,$2F,$94,$40,$95,$41,$96,$42,$96,$53,$96,$53,$96,$64  ; $99BF
        fcb $96,$75,$96,$86,$96,$97,$97,$98,$98,$99,$94,$40,$96,$97,$93,$FC  ; $99CF
        fcb $93,$FC,$93,$FC,$93,$FC,$93,$FC,$93,$FC,$98,$AA,$98,$AA  ; $99DF

        ifne *-$99ED
        error alignment_99ED
        endc

; Read count/code byte pairs and expand them into the 512-byte shadow map.
unpack_board
        ldx #$9a05
        ldy #$9bed
board_run
        ldb ,x+
        lda ,x+
board_cell
        sta ,y+
        addb #$ff
        bne board_cell
        cmpy #$9ded
        blo board_run
        rts
        fcb $60,$80,$04,$81,$07,$80,$0A,$81,$07,$80,$04,$81,$40,$80,$08,$81  ; $9A05
        fcb $10,$80,$08,$81,$4C,$80,$08,$81,$70,$80,$0A,$81,$01,$99,$01,$9A  ; $9A15
        fcb $01,$9B,$0B,$81,$04,$80,$01,$D2,$01,$D7,$01,$CC,$01,$D0,$01,$82  ; $9A25
        fcb $01,$CA,$01,$CB,$01,$D0,$01,$D2,$01,$CA,$01,$CB,$01,$CF,$01,$82  ; $9A35
        fcb $01,$CA,$01,$CC,$01,$CF,$01,$D2,$01,$D7,$01,$CB,$01,$D0,$01,$82  ; $9A45
        fcb $01,$CA,$01,$CC,$01,$D0,$01,$D2,$01,$D7,$01,$CC,$01,$CF,$01,$82  ; $9A55
        fcb $01,$CA,$01,$CB,$01,$D0,$20,$80,$FE,$0F,$10,$81,$FE,$0F,$20,$82  ; $9A65
        fcb $FE,$07,$10,$83,$FE,$07,$20,$84,$FE,$07,$40,$85,$FE,$07,$80,$86  ; $9A75
        fcb $FD,$0F,$10,$87,$FD,$0F,$20,$88,$FD,$0F,$40,$89,$FD,$07,$10,$8A  ; $9A85
        fcb $FD,$07,$20,$8B,$FD,$07,$40,$8C,$FD,$07,$80,$8D,$FB,$0F,$10,$8E  ; $9A95
        fcb $FB,$0F,$20,$8F,$FB,$0F,$40,$90,$FB,$0F,$80,$91,$FB,$07,$10,$92  ; $9AA5
        fcb $FB,$07,$20,$93,$FB,$07,$40,$94,$FB,$07,$80,$95,$F7,$0F,$10,$96  ; $9AB5
        fcb $F7,$0F,$20,$97,$F7,$0F,$40,$98,$F7,$07,$20,$99,$F7,$07,$40,$9A  ; $9AC5
        fcb $F7,$07,$80,$9B,$EF,$0F,$10,$9C,$EF,$0F,$20,$9D,$EF,$07,$20,$9E  ; $9AD5
        fcb $EF,$07,$40,$9F,$EF,$07,$80,$A0,$DF,$0F,$10,$A1,$DF,$0F,$20,$A2  ; $9AE5
        fcb $DF,$07,$20,$A3,$DF,$07,$40,$A4,$DF,$07,$80,$A5,$BF,$0F,$10,$A6  ; $9AF5
        fcb $BF,$0F,$20,$A7,$BF,$07,$10,$A8,$BF,$07,$40,$A9,$7F,$0F,$10,$AA  ; $9B05
        fcb $7F,$0F,$20,$AB,$7F,$07,$40,$AC,$7F,$07,$80,$AD,$9C,$16,$BD,$BE  ; $9B15
        fcb $BF,$C0,$C1,$C2,$C3,$C4,$C5,$C6,$C7,$C8,$C9,$CA,$00,$9C,$95,$85  ; $9B25
        fcb $A1,$A0,$96,$00,$9C,$D5,$9C,$8B,$95,$9A,$96,$00,$9D,$15,$A0,$85  ; $9B35
        fcb $A7,$86,$00,$9C,$35,$CB,$CB,$CB,$CB,$CB,$CB,$CB,$CB,$CB,$CB,$CB  ; $9B45
        fcb $CB,$CB,$CB,$CB,$CB,$00,$9D,$75,$CB,$CB,$CB,$CB,$CB,$CB,$CB,$CB  ; $9B55
        fcb $CB,$CB,$CB,$CB,$CB,$CB,$CB,$CB,$00,$00,$00,$A7,$AB,$A8,$00,$00  ; $9B65
        fcb $00,$00,$FE,$0F,$00,$00,$82,$81,$FE,$07,$86,$85,$84,$83,$FD,$0F  ; $9B75
        fcb $00,$89,$88,$87,$FD,$07,$8D,$8C,$8B,$8A,$FB,$0F,$91,$90,$8F,$8E  ; $9B85
        fcb $FB,$07,$95,$94,$93,$92,$F7,$0F,$00,$98,$97,$96,$F7,$07,$9B,$9A  ; $9B95
        fcb $99,$00,$EF,$0F,$00,$00,$9D,$9C,$EF,$07,$A0,$9F,$9E,$00,$DF,$0F  ; $9BA5
        fcb $01,$00,$A2,$A1,$DF,$07,$A5,$A4,$A3,$00,$BF,$0F,$02,$00,$A7,$A6  ; $9BB5
        fcb $BF,$07,$00,$A9,$00,$A8,$7F,$0F,$00,$00,$AB,$AA,$7F,$07,$AD,$AC  ; $9BC5
        fcb $00,$00,$00,$00,$A6,$80,$A1,$A4,$27,$02,$A7,$A4,$31,$21,$CB,$FF  ; $9BD5
        fcb $26,$F2,$39,$00,$00,$00,$00,$00,$80,$80,$80,$80,$80,$80,$80,$80  ; $9BE5
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9BF5
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9C05
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9C15
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9C25
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9C35
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9C45
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9C55
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9C65
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9C75
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9C85
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9C95
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9CA5
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9CB5
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9CC5
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9CD5
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9CE5
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9CF5
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9D05
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9D15
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9D25
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9D35
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9D45
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9D55
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9D65
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9D75
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9D85
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9D95
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9DA5
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9DB5
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9DC5
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80  ; $9DD5
        fcb $80,$80,$80,$80,$80,$80,$80,$80,$00,$00,$00,$00,$00,$00,$00,$00  ; $9DE5
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$FF,$FF,$AA,$55,$00,$00,$00,$00  ; $9DF5
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$0C,$33,$C0,$00,$00,$00  ; $9E05
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$38,$38,$44,$44,$4C,$4C,$54  ; $9E15
        fcb $54,$64,$64,$44,$44,$38,$38,$00,$00,$10,$10,$30,$30,$10,$10,$10  ; $9E25
        fcb $10,$10,$10,$10,$10,$38,$38,$00,$00,$38,$38,$44,$44,$04,$04,$08  ; $9E35
        fcb $08,$10,$10,$20,$20,$7C,$7C,$00,$00,$78,$78,$04,$04,$04,$04,$38  ; $9E45
        fcb $38,$04,$04,$04,$04,$78,$78,$00,$00,$08,$08,$18,$18,$28,$28,$48  ; $9E55
        fcb $48,$7C,$7C,$08,$08,$08,$08,$00,$00,$7C,$7C,$40,$40,$40,$40,$78  ; $9E65
        fcb $78,$04,$04,$04,$04,$78,$78,$00,$00,$38,$38,$40,$40,$40,$40,$78  ; $9E75
        fcb $78,$44,$44,$44,$44,$38,$38,$00,$00,$7C,$7C,$04,$04,$08,$08,$10  ; $9E85
        fcb $10,$20,$20,$20,$20,$20,$20,$00,$00,$38,$38,$44,$44,$44,$44,$38  ; $9E95
        fcb $38,$44,$44,$44,$44,$38,$38,$00,$00,$38,$38,$44,$44,$44,$44,$3C  ; $9EA5
        fcb $3C,$04,$04,$04,$04,$38,$38,$00,$00,$3C,$3C,$40,$40,$40,$40,$38  ; $9EB5
        fcb $38,$04,$04,$04,$04,$78,$78,$00,$00,$3C,$3C,$40,$40,$40,$40,$40  ; $9EC5
        fcb $40,$40,$40,$40,$40,$3C,$3C,$00,$00,$38,$38,$44,$44,$44,$44,$44  ; $9ED5
        fcb $44,$44,$44,$44,$44,$38,$38,$00,$00,$78,$78,$44,$44,$44,$44,$78  ; $9EE5
        fcb $78,$50,$50,$48,$48,$44,$44,$00,$00,$7C,$7C,$40,$40,$40,$40,$78  ; $9EF5
        fcb $78,$40,$40,$40,$40,$7C,$7C,$00,$00,$40,$40,$40,$40,$40,$40,$40  ; $9F05
        fcb $40,$40,$40,$40,$40,$7C,$7C,$00,$00,$3C,$3C,$40,$40,$40,$40,$5C  ; $9F15
        fcb $5C,$44,$44,$44,$44,$3C,$3C,$00,$00,$38,$38,$44,$44,$44,$44,$7C  ; $9F25
        fcb $7C,$44,$44,$44,$44,$44,$44,$00,$00,$44,$44,$6C,$6C,$54,$54,$54  ; $9F35
        fcb $54,$44,$44,$44,$44,$44,$44,$00,$00,$44,$44,$44,$44,$44,$44,$44  ; $9F45
        fcb $44,$44,$44,$28,$28,$10,$10,$00,$00,$78,$78,$44,$44,$44,$44,$78  ; $9F55
        fcb $78,$40,$40,$40,$40,$40,$40,$00,$00,$7C,$7C,$40,$40,$40,$40,$78  ; $9F65
        fcb $78,$40,$40,$40,$40,$40,$40,$00,$F0,$F7,$A0,$53,$00,$00,$00,$00  ; $9F75
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$FF,$00,$FF,$00,$00,$00,$00  ; $9F85
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$0F,$EF,$0A,$C5,$00,$00,$00,$00  ; $9F95
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$01,$19,$19,$19,$DD,$CD,$ED,$6D  ; $9FA5
        fcb $6F,$3F,$3F,$3F,$3F,$3F,$1F,$1F,$00,$00,$00,$00,$00,$10,$38,$6C  ; $9FB5
        fcb $38,$10,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$92,$54,$38,$EE  ; $9FC5
        fcb $38,$54,$92,$00,$00,$00,$00,$00,$00,$00,$28,$10,$92,$44,$00,$C6  ; $9FD5
        fcb $00,$44,$92,$10,$28,$00,$00,$00
; Packed, immutable pterodactyl column strips in the former pterodactyl glyph area.
        zmb 15
pt_strip_16
        fcb $07,$03,$01,$00,$00,$0f,$01,$00,$00,$00,$00,$00,$00
        zmb 15
pt_strip_17
        fcb $00,$c0,$f3,$f8,$78,$fd,$ff,$3c,$00,$00,$00,$00,$00
        zmb 15
pt_strip_18
        fcb $00,$00,$00,$c0,$f0,$80,$00,$00,$00,$00,$00,$00,$00
        zmb 15
pt_strip_19
        fcb $00,$00,$00,$00,$07,$ff,$1f,$07,$ff,$00,$00,$00,$00
        zmb 15
pt_strip_20
        fcb $00,$00,$30,$0c,$8f,$d8,$f0,$c0,$00,$00,$00,$00,$00
        zmb 15
pt_strip_21
        fcb $00,$00,$00,$00,$00,$0f,$01,$00,$0f,$00,$00,$00,$00
        zmb 15
pt_strip_22
        fcb $00,$00,$03,$00,$78,$fd,$ff,$7c,$f0,$00,$00,$00,$00
        zmb 15
pt_strip_23
        fcb $00,$00,$00,$00,$07,$ff,$1f,$0f,$0f,$1f,$3c,$70,$00
        zmb 15
pt_strip_24
        fcb $00,$00,$30,$0c,$8f,$d8,$f0,$e0,$80,$00,$00,$00,$00
        zmb 15
pt_strip_25
        fcb $00,$00,$00,$00,$00,$0f,$01,$00,$00,$01,$03,$07,$00
        zmb 15
pt_strip_26
        fcb $00,$00,$03,$00,$78,$fd,$ff,$fe,$f8,$f0,$c0,$00,$00
        zmb 15
        zmb $a1ad-*
        fcb $00,$00,$00,$00,$00,$00,$00,$00
        fcb $00,$00,$00,$30,$78,$7C,$7C,$38,$01,$00,$00,$00,$00,$00,$00,$00  ; $A1B5
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$80,$00,$00,$00,$00,$00,$00,$00  ; $A1C5
        zmb 16  ; $A1D5
        fcb $00,$00,$00,$00,$00,$00,$00,$80,$00,$00,$00,$00,$00,$00,$00,$00  ; $A1E5
        fcb $00,$00,$00,$00,$00,$00,$00,$60,$00,$00,$00,$00,$00,$00,$00,$00  ; $A1F5
        fcb $00,$00,$00,$00,$00,$00,$00,$01,$00,$00,$00,$00,$00,$00,$00,$00  ; $A205
        fcb $00,$78,$78,$04,$04,$04,$04,$38,$38,$04,$04,$04,$04,$78,$78,$00  ; $A215
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$60,$70,$60,$20,$F0,$20,$A0  ; $A225
        fcb $E0,$C0,$80,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $A235
        fcb $00,$00,$00,$00,$00,$00,$00,$18,$00,$00,$00,$00,$00,$00,$00,$00  ; $A245
        fcb $00,$38,$38,$44,$44,$04,$04,$08,$00,$06,$0E,$06,$04,$0F,$04,$05  ; $A255
        fcb $07,$03,$01,$00,$00,$00,$00,$00,$80,$80,$80,$00,$00,$00,$00,$00  ; $A265
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$08,$10,$10,$20,$20,$7C,$7C,$00  ; $A275
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$1C,$E3,$00,$00,$00  ; $A285
        fcb $00,$00,$00,$F8,$00,$00,$00,$00,$00,$00,$00,$07,$18,$E0,$00,$00  ; $A295
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$07,$18,$E0,$00,$3F  ; $A2A5
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$80,$80,$98,$98,$98,$B8,$B0,$B0  ; $A2B5
        fcb $F0,$F7,$EE,$9C,$78,$F8,$F0,$E0,$1F,$1F,$1F,$1F,$1F,$1F,$1F,$1F  ; $A2C5
        fcb $1F,$1F,$1F,$1F,$1F,$1F,$1F,$1F,$00,$00,$C0,$30,$0F,$00,$00,$00  ; $A2D5
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$C0,$30,$0F,$00,$00,$00  ; $A2E5
        fcb $00,$00,$7C,$00,$00,$00,$00,$00,$E0,$E0,$E0,$E0,$E0,$E0,$E0,$E0  ; $A2F5
        fcb $E0,$E0,$E0,$E0,$E0,$E0,$E0,$E0,$00,$00,$0C,$33,$C0,$00,$00,$00  ; $A305
        fcb $7E,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$01  ; $A315
        fcb $03,$03,$01,$01,$01,$01,$02,$00,$00,$18,$DC,$98,$C8,$FC,$C8,$E8  ; $A325
        fcb $F8,$F0,$E0,$C0,$40,$40,$40,$20,$00,$00,$00,$00,$00,$00,$00,$00  ; $A335
        fcb $00,$10,$10,$30,$30,$10,$10,$10,$10,$10,$10,$10,$10,$38,$38,$00  ; $A345
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$1C,$E3,$00,$00,$00  ; $A355
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$58,$00,$00,$00,$00,$00,$00,$00  ; $A365
        zmb 16  ; $A375
        zmb 16  ; $A385
        zmb 16  ; $A395
        zmb 16  ; $A3A5
        zmb 16  ; $A3B5
        zmb 16  ; $A3C5
        zmb 16  ; $A3D5
        zmb 16  ; $A3E5
        zmb 16  ; $A3F5
        zmb 16  ; $A405
        zmb 16  ; $A415
        zmb 16  ; $A425
        zmb 16  ; $A435
        zmb 16  ; $A445
        zmb 16  ; $A455
        zmb 16  ; $A465
        zmb 16  ; $A475
        zmb 16  ; $A485
        zmb 16  ; $A495
        zmb 16  ; $A4A5
        zmb 16  ; $A4B5
        zmb 16  ; $A4C5
        zmb 16  ; $A4D5
        zmb 16  ; $A4E5
        zmb 16  ; $A4F5
        zmb 16  ; $A505
        zmb 16  ; $A515
        zmb 16  ; $A525
        zmb 16  ; $A535
        zmb 16  ; $A545
        zmb 16  ; $A555
        zmb 16  ; $A565
        zmb 16  ; $A575
        zmb 16  ; $A585
        zmb 16  ; $A595
        zmb 16  ; $A5A5
        zmb 16  ; $A5B5
        zmb 16  ; $A5C5
        zmb 16  ; $A5D5
        zmb 16  ; $A5E5
        zmb 16  ; $A5F5
        zmb 16  ; $A605
        zmb 16  ; $A615
        zmb 16  ; $A625
        zmb 16  ; $A635
        zmb 16  ; $A645
        zmb 16  ; $A655
        zmb 16  ; $A665
        zmb 16  ; $A675
        zmb 16  ; $A685
        zmb 16  ; $A695
        zmb 16  ; $A6A5
        zmb 16  ; $A6B5
        zmb 16  ; $A6C5
        zmb 16  ; $A6D5
        zmb 16  ; $A6E5
        zmb 16  ; $A6F5
        zmb 14  ; $A705

; Inherited V040 data and routines
        zmb 16  ; $A713
        fcb $00,$00,$00,$8E,$9D,$FD,$86,$81,$97,$09,$7E,$A8,$60,$0F,$0F,$7E  ; $A723
        fcb $A8,$4B,$BD,$A8,$15,$A7,$80,$8C,$A3,$7E,$26,$F6,$7E,$A7,$78,$0D  ; $A733
        fcb $17,$27,$02,$0A,$17,$39,$BD,$62,$2C,$BD,$67,$57,$CE,$A9,$5F,$86  ; $A743
        fcb $81,$7E,$A7,$57,$97,$09,$0F,$03,$7E,$A8,$71,$BD,$AE,$8E,$96,$14  ; $A753
        fcb $85,$08,$10,$26,$AB,$84,$7E,$A8,$FF,$0D,$11,$10,$26,$01,$68,$BD  ; $A763
        fcb $65,$45,$7E,$A8,$8F,$8E,$A3,$6E,$BD,$62,$21,$7E,$A8,$0C,$CE,$AE  ; $A773
        fcb $0E,$86,$F4,$7E,$A7,$57,$BD,$61,$3F,$96,$44,$97,$19,$86,$12,$97  ; $A783
        fcb $17,$7E,$A7,$B2,$BD,$A8,$15,$A7,$80,$8C,$A4,$3D,$26,$F6,$7E,$A7  ; $A793
        fcb $6C,$10,$8C,$9C,$0D,$10,$25,$BD,$DB,$31,$A8,$E0,$7E,$A8,$B0,$A6  ; $A7A3
        fcb $01,$84,$F0,$C6,$02,$3D,$C3,$9B,$ED,$DD,$68,$7E,$A7,$C1,$A6,$00  ; $A7B3
        fcb $8B,$08,$44,$44,$44,$81,$1F,$25,$01,$4A,$7E,$A8,$69,$EC,$81,$ED  ; $A7C3
        fcb $C1,$EC,$81,$ED,$C1,$A6,$84,$A7,$C0,$7E,$A8,$C9,$DE,$70,$CC,$00  ; $A7D3
        fcb $00,$ED,$C1,$ED,$C1,$A7,$C0,$7E,$A7,$D0,$96,$09,$81,$F5,$10,$26  ; $A7E3
        fcb $00,$7C,$7E,$A8,$C3,$BD,$A8,$48,$81,$05,$10,$26,$00,$0A,$7E,$A8  ; $A7F3
        fcb $20,$97,$03,$BD,$A8,$48,$97,$02,$39,$0D,$11,$10,$26,$00,$45,$7E  ; $A803
        fcb $A7,$ED,$0D,$03,$10,$27,$FF,$DD,$0A,$03,$96,$02,$39,$BD,$A8,$48  ; $A813
        fcb $4D,$10,$2B,$00,$10,$7E,$A8,$04,$EC,$A4,$10,$83,$80,$80,$10,$27  ; $A823
        fcb $00,$42,$7E,$A7,$A4,$84,$7F,$97,$03,$4F,$97,$02,$39,$0F,$11,$BD  ; $A833
        fcb $A7,$49,$7E,$A7,$5E,$A6,$C0,$39,$30,$1F,$10,$27,$FF,$EF,$BD,$AE  ; $A843
        fcb $8E,$7E,$A8,$E6,$0D,$09,$10,$26,$00,$14,$7E,$A8,$C3,$BD,$62,$21  ; $A853
        fcb $8C,$A3,$6D,$25,$F8,$39,$1F,$89,$4F,$D3,$68,$DD,$68,$39,$8E,$A3  ; $A863
        fcb $6E,$7E,$A7,$35,$96,$19,$4A,$48,$8E,$A8,$98,$AE,$86,$7E,$A9,$18  ; $A873
        fcb $96,$19,$81,$04,$26,$03,$8E,$A9,$47,$7E,$A8,$E0,$8E,$A3,$6E,$BD  ; $A883
        fcb $65,$37,$7E,$B0,$5D,$A9,$08,$A9,$42,$A9,$4C,$A8,$F1,$9E,$70,$DF  ; $A893
        fcb $70,$7E,$65,$82,$85,$04,$10,$27,$FE,$83,$7E,$A8,$F6,$EC,$A4,$10  ; $A8A3
        fcb $83,$80,$80,$10,$26,$BC,$CD,$7E,$A8,$77,$10,$9E,$68,$7E,$A8,$2B  ; $A8B3
        fcb $8E,$A3,$6E,$7E,$A7,$97,$CC,$00,$00,$ED,$C1,$ED,$C1,$ED,$C1,$7E  ; $A8C3
        fcb $A8,$A0,$0F,$17,$7E,$5E,$E7,$8E,$A3,$6E,$7E,$65,$37,$BD,$A7,$DF  ; $A8D3
        fcb $7E,$65,$87,$96,$14,$85,$08,$10,$26,$A9,$FF,$7E,$A8,$A7,$4E,$CA  ; $A8E3
        fcb $4A,$4A,$EE,$0D,$0F,$10,$27,$A7,$AD,$7E,$A8,$4B,$85,$04,$10,$26  ; $A8F3
        fcb $FE,$59,$7E,$50,$91,$EE,$28,$EE,$82,$EE,$96,$38,$81,$13,$10,$24  ; $A903
        fcb $BC,$72,$7E,$A8,$BD,$BD,$A7,$DF,$31,$21,$8E,$A9,$51,$7E,$A8,$83  ; $A913
        fcb $0D,$17,$10,$27,$BC,$5E,$7E,$A9,$0D,$96,$98,$80,$60,$81,$20,$24  ; $A923
        fcb $09,$7E,$A9,$37,$96,$99,$81,$A8,$24,$02,$0F,$12,$7E,$5E,$E4,$EE  ; $A933
        fcb $8A,$EA,$2A,$EE,$EE,$AA,$AA,$AA,$EE,$EE,$28,$4E,$42,$4E,$E0,$A0  ; $A943
        fcb $A0,$A0,$E0,$8E,$01,$90,$BD,$AE,$8E,$7E,$A8,$E6,$05,$83,$0F,$0F  ; $A953
        fcb $0F,$05,$8C,$FF,$FF,$FF,$07,$05,$07,$03,$05,$83,$05,$03,$FF,$05  ; $A963
        fcb $07,$FE,$05,$83,$F0,$F0,$F0,$05,$94,$01,$03,$03,$07,$05,$84,$01  ; $A973
        fcb $07,$0F,$1F,$3F,$7F,$FF,$FF,$FE,$FC,$FC,$05,$82,$0F,$7F,$FF,$FF  ; $A983
        fcb $F8,$E0,$C0,$80,$05,$87,$FF,$FF,$FF,$07,$05,$8B,$80,$F0,$FC,$FF  ; $A993
        fcb $FF,$3F,$1F,$0F,$07,$07,$03,$01,$01,$05,$86,$80,$C0,$E0,$F0,$F8  ; $A9A3
        fcb $FC,$FE,$FE,$FF,$05,$83,$FF,$FF,$FF,$3F,$05,$07,$1F,$05,$83,$FF  ; $A9B3
        fcb $FF,$FF,$F8,$05,$07,$F0,$05,$83,$7F,$7F,$7F,$03,$05,$07,$01,$05  ; $A9C3
        fcb $83,$FF,$FF,$FF,$FE,$05,$07,$FC,$05,$89,$01,$01,$03,$03,$03,$07  ; $A9D3
        fcb $05,$82,$01,$07,$1F,$3F,$7E,$FC,$F8,$F8,$F0,$F0,$F0,$E0,$E0,$05  ; $A9E3
        fcb $82,$FF,$FF,$FF,$C3,$05,$8B,$80,$F0,$F8,$FC,$3F,$1F,$07,$03,$03  ; $A9F3
        fcb $01,$05,$85,$18,$38,$78,$05,$09,$F8,$05,$83,$05,$07,$FF,$FC,$F8  ; $AA03
        fcb $F8,$F0,$05,$83,$05,$06,$FF,$05,$88,$05,$06,$FF,$07,$0F,$3F,$7F  ; $AA13
        fcb $FF,$05,$83,$05,$07,$FF,$F8,$F0,$C0,$80,$05,$82,$03,$05,$06,$FF  ; $AA23
        fcb $05,$84,$38,$78,$F8,$05,$04,$F0,$E0,$E0,$E0,$60,$05,$83,$05,$0F  ; $AA33
        fcb $03,$05,$0F,$FE,$07,$0F,$0F,$0F,$05,$03,$1F,$05,$07,$3F,$FC,$05  ; $AA43
        fcb $04,$F8,$05,$09,$F0,$01,$05,$8E,$05,$05,$FF,$05,$09,$7F,$00,$80  ; $AA53
        fcb $80,$80,$05,$03,$C0,$05,$07,$E0,$05,$0F,$1F,$05,$0F,$F0,$05,$0F  ; $AA63
        fcb $01,$05,$0F,$FC,$05,$07,$07,$03,$03,$03,$01,$01,$05,$82,$F0,$F0  ; $AA73
        fcb $F0,$F8,$F8,$FC,$FE,$05,$07,$FF,$7F,$05,$86,$80,$F0,$05,$06,$FF  ; $AA83
        fcb $05,$89,$F0,$FC,$05,$03,$FF,$05,$03,$78,$38,$38,$38,$05,$85,$80  ; $AA93
        fcb $C0,$E0,$F0,$F0,$F0,$05,$05,$E0,$00,$00,$01,$01,$01,$03,$03,$01  ; $AAA3
        fcb $03,$07,$0F,$1F,$1F,$3F,$7F,$7F,$05,$07,$FF,$FE,$FC,$F8,$F8,$F0  ; $AAB3
        fcb $E0,$E0,$C0,$C0,$C0,$80,$80,$05,$82,$05,$08,$3F,$05,$03,$1F,$0F  ; $AAC3
        fcb $0F,$0F,$05,$0A,$F0,$05,$04,$F8,$05,$0A,$7F,$05,$04,$FF,$05,$08  ; $AAD3
        fcb $E0,$05,$03,$C0,$80,$80,$80,$05,$0E,$1F,$0F,$05,$0D,$F0,$F8,$F8  ; $AAE3
        fcb $05,$0C,$01,$03,$03,$03,$05,$89,$05,$05,$07,$3F,$1F,$07,$01,$05  ; $AAF3
        fcb $8A,$80,$05,$03,$FF,$3F,$07,$05,$89,$05,$05,$FF,$7F,$0F,$07,$03  ; $AB03
        fcb $01,$01,$05,$83,$F0,$F0,$F8,$F8,$FC,$FC,$FC,$05,$07,$FE,$7E,$03  ; $AB13
        fcb $03,$03,$05,$0A,$07,$03,$03,$FF,$FF,$05,$09,$FE,$05,$03,$FF,$05  ; $AB23
        fcb $8C,$01,$03,$03,$05,$8D,$80,$C0,$05,$87,$02,$07,$0F,$0F,$07,$03  ; $AB33
        fcb $01,$00,$03,$03,$03,$07,$07,$07,$0F,$0F,$1F,$3F,$FF,$FF,$FF,$FE  ; $AB43
        fcb $F8,$00,$FE,$FE,$FE,$FC,$FC,$FC,$F8,$F8,$F0,$F0,$E0,$C0,$80,$05  ; $AB53
        fcb $82,$07,$07,$03,$03,$01,$05,$8A,$FC,$FC,$FC,$FE,$FF,$FF,$7F,$3F  ; $AB63
        fcb $1F,$0F,$07,$01,$05,$89,$80,$C0,$E0,$F8,$FF,$FF,$7F,$0F,$05,$8B  ; $AB73
        fcb $07,$FF,$FF,$FF,$00,$00,$01,$01,$01,$03,$07,$07,$0F,$1F,$3F,$FF  ; $AB83
        fcb $FF,$FC,$F0,$80,$00,$00,$FF,$FF,$FE,$FE,$FC,$F8,$F0,$E0,$C0,$80  ; $AB93
        fcb $05,$85,$0F,$0F,$07,$07,$07,$03,$01,$05,$88,$F8,$F8,$F8,$FC,$FC  ; $ABA3
        fcb $FE,$FE,$FF,$FF,$3F,$1F,$0F,$01,$05,$8A,$80,$E0,$FF,$FF,$FF,$3F  ; $ABB3
        fcb $05,$89,$01,$07,$FF,$FF,$FF,$F8,$00,$00,$03,$07,$07,$0F,$0F,$1F  ; $ABC3
        fcb $3F,$7F,$FD,$F9,$E1,$C1,$01,$05,$82,$05,$06,$FC,$FE,$05,$04,$FF  ; $ABD3
        fcb $05,$8B,$05,$03,$F8,$05,$82,$05,$0C,$07,$06,$00,$00,$80,$80,$C0  ; $ABE3
        fcb $C0,$E0,$F0,$F8,$FC,$FE,$FF,$CF,$87,$01,$05,$8B,$C0,$FF,$FF,$FF  ; $ABF3
        fcb $3F,$05,$87,$01,$03,$07,$0F,$FF,$FF,$FE,$F8,$00,$00,$7E,$7E,$FC  ; $AC03
        fcb $FC,$FC,$F8,$F8,$F0,$F0,$E0,$C0,$80,$05,$83,$03,$03,$01,$01,$05  ; $AC13
        fcb $8B,$05,$05,$FF,$7F,$3F,$3F,$1F,$07,$03,$05,$83,$80,$80,$80,$C0  ; $AC23
        fcb $C0,$E0,$F0,$F0,$FC,$FE,$FF,$FF,$FF,$1F,$05,$8A,$03,$FF,$FF,$FF  ; $AC33
        fcb $FE,$00,$00,$07,$07,$0F,$0F,$1F,$3F,$3F,$7F,$FF,$FF,$FC,$F0,$C0  ; $AC43
        fcb $05,$82,$E0,$E0,$05,$03,$F0,$E0,$C0,$80,$05,$95,$38,$05,$8E,$40  ; $AC53
        fcb $05,$8E,$7C,$38,$05,$03,$44,$7C,$7C,$05,$05,$44,$05,$87,$38,$38  ; $AC63
        fcb $05,$88,$05,$0A,$40,$7C,$7C,$05,$82,$7C,$05,$03,$40,$78,$78,$05  ; $AC73
        fcb $03,$40,$7C,$7C,$05,$82,$7C,$05,$03,$40,$78,$78,$05,$05,$40,$05  ; $AC83
        fcb $82,$7C,$05,$0B,$10,$05,$83,$3C,$3C,$05,$03,$40,$38,$38,$05,$03  ; $AC93
        fcb $04,$78,$78,$05,$87,$38,$38,$05,$87,$78,$78,$05,$03,$44,$78,$78  ; $ACA3
        fcb $50,$50,$48,$48,$44,$44,$00,$00,$38,$38,$05,$09,$10,$38,$38,$00  ; $ACB3
        fcb $00,$3C,$3C,$05,$03,$40,$5C,$5C,$05,$03,$44,$3C,$3C,$00,$00,$05  ; $ACC3
        fcb $05,$44,$7C,$7C,$05,$05,$44,$00,$00,$7C,$7C,$05,$0B,$10,$05,$83  ; $ACD3
        fcb $3C,$3C,$05,$03,$40,$38,$38,$05,$03,$04,$78,$05,$82,$78,$78,$05  ; $ACE3
        fcb $03,$44,$78,$78,$05,$04,$40,$05,$82,$38,$38,$05,$03,$44,$7C,$7C  ; $ACF3
        fcb $05,$04,$44,$05,$82,$3C,$3C,$05,$09,$40,$3C,$05,$82,$7C,$7C,$05  ; $AD03
        fcb $03,$40,$78,$78,$05,$03,$40,$7C,$05,$88,$38,$38,$05,$87,$7C,$7C  ; $AD13
        fcb $05,$03,$40,$78,$78,$05,$04,$40,$05,$82,$05,$0B,$40,$7C,$78,$05  ; $AD23
        fcb $8E,$40,$05,$8E,$44,$05,$8E,$3C,$05,$8E,$7C,$05,$8E,$9C,$0E,$81  ; $AD33
        fcb $82,$83,$84,$85,$86,$87,$88,$89,$8A,$81,$8B,$8C,$84,$80,$8D,$8E  ; $AD43
        fcb $84,$8F,$90,$91,$92,$93,$80,$94,$95,$96,$97,$98,$99,$00,$9C,$2F  ; $AD53
        fcb $9A,$9B,$80,$9C,$9D,$80,$80,$9E,$9F,$A0,$A1,$A2,$80,$80,$A3,$A4  ; $AD63
        fcb $80,$A5,$A6,$A7,$A8,$A9,$80,$AA,$AB,$AC,$00,$9C,$4F,$9A,$9B,$80  ; $AD73
        fcb $AD,$AE,$80,$80,$80,$AF,$B0,$B1,$B2,$80,$80,$B3,$A4,$80,$B4,$B5  ; $AD83
        fcb $B6,$B7,$B8,$80,$B9,$BA,$80,$80,$BB,$BC,$00,$9C,$6E,$BD,$BE,$BF  ; $AD93
        fcb $80,$C0,$C1,$C2,$C3,$C4,$C5,$80,$C6,$C7,$C8,$C9,$CA,$CB,$CC,$CD  ; $ADA3
        fcb $CE,$CF,$D0,$D1,$80,$D2,$D3,$D4,$D5,$D6,$D7,$00,$9C,$D9,$D8,$80  ; $ADB3
        fcb $80,$80,$D9,$DA,$DA,$DA,$00,$9C,$F9,$DB,$80,$DC,$80,$DD,$DE,$DF  ; $ADC3
        fcb $E0,$00,$9D,$18,$E1,$80,$E2,$80,$E3,$E4,$E5,$E6,$E7,$00,$9D,$37  ; $ADD3
        fcb $E8,$E9,$EA,$EB,$EC,$80,$ED,$80,$EE,$EF,$EA,$E9,$00,$9D,$57,$F0  ; $ADE3
        fcb $F1,$F2,$F3,$F4,$80,$80,$80,$F1,$F4,$F2,$F1,$00,$9D,$B7,$FA,$FB  ; $ADF3
        fcb $FC,$FD,$FD,$80,$FD,$FA,$FE,$FF,$FC,$05,$82,$05,$8B,$78,$44,$44  ; $AE03
        fcb $78,$05,$8B,$78,$44,$44,$78,$05,$8B,$7C,$40,$40,$78,$05,$8B,$3C  ; $AE13
        fcb $40,$40,$38,$05,$8B,$38,$44,$44,$7C,$05,$8B,$38,$44,$05,$04,$40  ; $AE23
        fcb $05,$8C,$50,$48,$44,$05,$8C,$40,$40,$7C,$05,$8C,$04,$04,$78,$05  ; $AE33
        fcb $8C,$44,$44,$44,$05,$8C,$40,$44,$38,$05,$8C,$9C,$B8,$93,$94,$95  ; $AE43
        fcb $91,$80,$8F,$96,$91,$90,$00,$9C,$D7,$F4,$F5,$F6,$F7,$F7,$80,$F7  ; $AE53
        fcb $F4,$F8,$F9,$F6,$00,$9C,$F7,$FA,$FB,$FC,$FD,$FD,$80,$FD,$FA,$FE  ; $AE63
        fcb $FF,$FC,$05,$FF,$05,$A7  ; $AE73

        ifne *-$AE79
        error alignment_AE79
        endc

; Map the pattern pointer in X into the cache lookup address in Y.
cache_lookup_address
        tfr x,d
        anda #1
        addd #$a526
        tfr d,y
        rts

; Restore the port values saved by SCAN_NOW.
restore_pia
        lda <$2e
        sta >$e600
        lda <$2f
        sta >$e602
        rts

; Read the physical title start button independently of redefined play controls.
title_keys
        jsr $61a1
        lda <$14
        anda #8
        ldb <$35
        andb #$10
        bne title_buttons
        ora #4
title_buttons
        sta <$14
        rts
        jsr title_keys
        lda <$1d
        bita #$80
        beq $aeaa
        rts
        fcb $BD,$62,$2C,$BD,$67,$57,$CE,$B1,$53,$86,$81,$97,$09,$8E,$A3,$6E  ; $AEAA
        fcb $6F,$80,$8C,$A3,$7E,$25,$F9,$8E,$A3,$6E,$96,$09,$81,$AE,$24,$0F  ; $AEBA
        fcb $30,$01,$C6,$07,$A6,$C0,$A7,$80,$A7,$80,$5A,$26,$F7,$20,$15,$81  ; $AECA
        fcb $CB,$27,$0D,$30,$04,$C6,$07,$A6,$C0,$A7,$80,$5A,$26,$F9,$20,$04  ; $AEDA
        fcb $86,$FF,$A7,$07,$8E,$A3,$6E,$BD,$62,$21,$96,$09,$81,$CC,$25,$BD  ; $AEEA
        fcb $10,$8E,$A3,$6E,$8E,$B2,$79,$BD,$B1,$49,$8E,$B1,$76,$BD,$B1,$49  ; $AEFA
        fcb $86,$A8,$97,$09,$8E,$A3,$6E,$BD,$62,$21,$8E,$9B,$21,$BD,$65,$37  ; $AF0A
        fcb $FC,$9B,$70,$FD,$9B,$73,$B6,$9B,$72,$B7,$9B,$75,$7F,$9B,$76,$8E  ; $AF1A
        fcb $9B,$73,$10,$8E,$9C,$A3,$C6,$03,$A6,$80,$A7,$21,$31,$A8,$40,$5A  ; $AF2A
        fcb $26,$F6,$10,$8E,$9D,$B4,$8E,$B1,$1A,$C6,$0E,$BD,$B1,$41,$B6,$9B  ; $AF3A
        fcb $76,$BD,$B1,$37,$BD,$B3,$59,$8D,$67,$8D,$40,$4D,$27,$FB,$81,$01  ; $AF4A
        fcb $27,$F7,$81,$02,$27,$2D,$F6,$9B,$76,$CE,$9B,$73,$5D,$27,$0C,$A1  ; $AF5A
        fcb $C4,$27,$BC,$C1,$02,$26,$04,$A1,$41,$27,$B4,$A7,$C5,$7C,$9B,$76  ; $AF6A
        fcb $B6,$9B,$76,$81,$03,$25,$A8,$BD,$B0,$2A,$B6,$9B,$75,$B7,$9D,$24  ; $AF7A
        fcb $BD,$B3,$59,$8D,$2B,$BD,$A7,$49,$0F,$14,$39,$BD,$AF,$C1,$34,$02  ; $AF8A
        fcb $B6,$9B,$76,$C6,$40,$3D,$C3,$9C,$A4,$1F,$02,$86,$80,$F6,$BD,$C2  ; $AF9A
        fcb $C5,$10,$26,$02,$A6,$A4,$A7,$A9,$22,$13,$35,$02,$39,$12,$12,$12  ; $AFAA
        fcb $BD,$AF,$C1,$4D,$26,$FA,$39,$8E,$A3,$6E,$10,$8E,$E6,$00,$C6,$FE  ; $AFBA
        fcb $BD,$62,$EA,$1A,$50,$E7,$A4,$86,$0F,$A7,$22,$A6,$22,$A7,$80,$86  ; $AFCA
        fcb $07,$A7,$22,$A6,$22,$A7,$80,$58,$5C,$25,$EA,$86,$07,$A7,$22,$1C  ; $AFDA
        fcb $BF,$CE,$A3,$6E,$8E,$9B,$77,$86,$FF,$B7,$9B,$D7,$30,$02,$E6,$C0  ; $AFEA
        fcb $C4,$F0,$C1,$F0,$27,$1A,$CA,$08,$58,$27,$17,$A6,$80,$25,$F9,$4D  ; $AFFA
        fcb $27,$F6,$81,$02,$27,$19,$B1,$9B,$D7,$24,$ED,$B7,$9B,$D7,$20,$E8  ; $B00A
        fcb $30,$04,$8C,$9B,$D7,$25,$D5,$B6,$9B,$D7,$81,$FF,$26,$01,$4F,$39  ; $B01A
        fcb $CE,$9B,$73,$10,$8E,$9B,$70,$8E,$61,$D6,$A6,$C0,$A7,$A0,$80,$81  ; $B02A
        fcb $C6,$04,$3D,$34,$20,$10,$8E,$9A,$6D,$31,$AB,$A6,$A4,$A7,$01,$A6  ; $B03A
        fcb $21,$A7,$06,$A6,$22,$A7,$0E,$35,$20,$30,$88,$13,$10,$8C,$9B,$73  ; $B04A
        fcb $25,$D8,$39,$8E,$9C,$CD,$86,$80,$C6,$A0,$A7,$80,$5A,$26,$FB,$B6  ; $B05A
        fcb $9B,$70,$B7,$B0,$E2,$B6,$9B,$71,$B7,$B0,$EB,$B6,$9B,$72,$B7,$B0  ; $B06A
        fcb $F4,$86,$D8,$97,$09,$CE,$B0,$E2,$10,$8E,$9C,$D9,$C6,$09,$F7,$9B  ; $B07A
        fcb $76,$A6,$C0,$81,$80,$27,$10,$34,$20,$8D,$1F,$35,$20,$96,$09,$A7  ; $B08A
        fcb $A4,$8E,$A3,$6E,$BD,$62,$21,$31,$21,$7A,$9B,$76,$26,$E3,$31,$A8  ; $B09A
        fcb $37,$11,$83,$B0,$FD,$25,$D5,$7E,$67,$57,$10,$8E,$A3,$6E,$81,$A8  ; $B0AA
        fcb $26,$0C,$8E,$B2,$79,$BD,$B1,$49,$8E,$B1,$76,$7E,$B1,$49,$80,$81  ; $B0BA
        fcb $C6,$07,$3D,$C3,$B1,$53,$1F,$01,$6F,$A0,$C6,$07,$A6,$80,$A7,$A0  ; $B0CA
        fcb $A7,$A0,$5A,$26,$F7,$6F,$A4,$39,$80,$80,$81,$80,$85,$A1,$A0,$96  ; $B0DA
        fcb $80,$80,$80,$81,$80,$9C,$8B,$95,$9A,$96,$80,$80,$81,$80,$A0,$85  ; $B0EA
        fcb $A7,$86,$80,$12,$12,$12,$12,$12,$12,$12,$12,$12,$12,$12,$12,$12  ; $B0FA
        fcb $12,$12,$12,$12,$12,$12,$12,$12,$12,$12,$12,$12,$12,$12,$12,$12  ; $B10A
        fcb $B7,$AE,$AF,$B1,$B1,$80,$B5,$AF,$B6,$80,$B9,$B8,$AE,$80,$BA,$AF  ; $B11A
        fcb $B9,$BB,$80,$AE,$B2,$B3,$BC,$BB,$B9,$BA,$B0,$B7,$80,$C6,$05,$3D  ; $B12A
        fcb $8E,$B1,$28,$30,$8B,$C6,$05,$A6,$80,$A7,$A0,$5A,$26,$F9,$39,$C6  ; $B13A
        fcb $07,$8D,$F4,$6F,$A0,$39,$00,$00,$00,$00,$00,$00,$7C,$00,$00,$00  ; $B14A
        fcb $38,$44,$4C,$54,$64,$44,$38,$38,$20,$20,$20,$20,$20,$38,$40,$20  ; $B15A
        fcb $20,$10,$08,$08,$04,$40,$40,$40,$40,$40,$40,$7C,$78,$44,$44,$78  ; $B16A
        fcb $40,$40,$40,$00,$00,$00,$00,$18,$18,$30,$38,$44,$44,$3C,$04,$08  ; $B17A
        fcb $30,$20,$10,$08,$00,$00,$00,$00,$18,$18,$30,$00,$00,$00,$00,$38  ; $B18A
        fcb $10,$10,$10,$10,$10,$38,$44,$48,$50,$60,$50,$48,$44,$38,$44,$44  ; $B19A
        fcb $44,$44,$44,$38,$7C,$40,$78,$04,$04,$44,$38,$38,$44,$44,$38,$44  ; $B1AA
        fcb $44,$38,$18,$20,$40,$78,$44,$44,$38,$00,$00,$7C,$00,$7C,$00,$00  ; $B1BA
        fcb $0C,$10,$10,$20,$10,$10,$0C,$1C,$08,$08,$08,$08,$48,$30,$44,$44  ; $B1CA
        fcb $44,$44,$44,$44,$38,$3C,$40,$40,$5C,$44,$44,$3C,$7C,$10,$10,$10  ; $B1DA
        fcb $10,$10,$10,$7C,$04,$08,$10,$20,$20,$20,$08,$18,$28,$48,$7C,$08  ; $B1EA
        fcb $08,$00,$00,$00,$00,$00,$18,$18,$44,$44,$44,$7C,$44,$44,$44,$44  ; $B1FA
        fcb $44,$28,$10,$10,$10,$10,$78,$44,$44,$78,$50,$48,$44,$44,$44,$44  ; $B20A
        fcb $54,$54,$54,$28,$04,$08,$08,$10,$20,$20,$40,$3C,$40,$40,$40,$40  ; $B21A
        fcb $40,$3C,$7C,$40,$40,$78,$40,$40,$40,$7C,$40,$40,$78,$40,$40,$7C  ; $B22A
        fcb $38,$44,$44,$44,$54,$48,$34,$44,$6C,$54,$54,$44,$44,$44,$78,$44  ; $B23A
        fcb $44,$44,$44,$44,$78,$44,$64,$54,$4C,$44,$44,$44,$44,$44,$44,$44  ; $B24A
        fcb $44,$28,$10,$38,$44,$44,$7C,$44,$44,$44,$EE,$8A,$8A,$EE,$28,$28  ; $B25A
        fcb $E8,$44,$44,$28,$10,$28,$44,$44,$78,$44,$44,$78,$44,$44,$78,$3C  ; $B26A
        fcb $40,$40,$38,$04,$04,$78,$7C,$04,$08,$10,$20,$40,$7C,$00,$18,$18  ; $B27A
        fcb $00,$18,$18,$30,$78,$44,$44,$78,$50,$48,$44,$7C,$40,$40,$78,$40  ; $B28A
        fcb $40,$7C,$38,$44,$44,$7C,$44,$44,$44,$3C,$40,$40,$38,$04,$04,$78  ; $B29A
        fcb $38,$10,$10,$10,$10,$10,$38,$38,$44,$40,$5C,$44,$44,$38,$44,$64  ; $B2AA
        fcb $54,$4C,$44,$44,$44,$44,$48,$50,$60,$50,$48,$44,$44,$44,$28,$10  ; $B2BA
        fcb $10,$10,$10,$78,$44,$44,$78,$40,$40,$40,$38,$44,$44,$44,$44,$44  ; $B2CA
        fcb $38,$7C,$40,$40,$78,$40,$40,$40,$40,$40,$40,$40,$40,$40,$7C,$7C  ; $B2DA
        fcb $10,$10,$10,$10,$10,$10,$44,$44,$44,$7C,$44,$44,$44,$07,$04,$04  ; $B2EA
        fcb $07,$05,$04,$04,$87,$44,$44,$87,$04,$84,$47,$C3,$04,$04,$87,$04  ; $B2FA
        fcb $04,$C4,$83,$44,$44,$C3,$40,$40,$47,$C3,$04,$04,$83,$40,$40,$87  ; $B30A
        fcb $C3,$01,$01,$81,$41,$41,$83,$83,$04,$04,$05,$04,$04,$83,$84,$46  ; $B31A
        fcb $05,$C4,$44,$44,$84,$40,$40,$40,$C0,$40,$40,$40,$04,$04,$05,$06  ; $B32A
        fcb $05,$04,$04,$47,$84,$04,$07,$04,$84,$47,$C4,$04,$02,$81,$01,$01  ; $B33A
        fcb $C1,$43,$44,$84,$03,$00,$00,$07,$C0,$00,$00,$80,$40,$40,$80,$7D  ; $B34A
        fcb $9B,$76,$10,$27,$B3,$F7,$BD,$62,$EA,$8E,$9C,$A3,$10,$8E,$BE,$B6  ; $B35A
        fcb $EC,$84,$10,$A3,$A4,$27,$02,$ED,$A4,$30,$88,$40,$31,$A8,$40,$8C  ; $B36A
        fcb $9D,$63,$25,$EC,$8E,$9D,$B4,$10,$8E,$BF,$C7,$C6,$13,$7E,$9B,$D9  ; $B37A
        zmb 16  ; $B38A
        zmb 16  ; $B39A
        zmb 16  ; $B3AA
        zmb 16  ; $B3BA
        zmb 16  ; $B3CA
        zmb 16  ; $B3DA
        zmb 16  ; $B3EA
        zmb 16  ; $B3FA
        zmb 16  ; $B40A
        zmb 16  ; $B41A
        zmb 16  ; $B42A
        zmb 16  ; $B43A
        zmb 16  ; $B44A
        zmb 16  ; $B45A
        zmb 16  ; $B46A
        zmb 16  ; $B47A
        zmb 16  ; $B48A
        zmb 16  ; $B49A
        zmb 16  ; $B4AA
        zmb 16  ; $B4BA
        zmb 16  ; $B4CA
        zmb 16  ; $B4DA
        zmb 16  ; $B4EA
        zmb 16  ; $B4FA
        zmb 16  ; $B50A
        zmb 16  ; $B51A
        zmb 16  ; $B52A
        zmb 16  ; $B53A
        zmb 16  ; $B54A
        zmb 16  ; $B55A
        zmb 16  ; $B56A
        zmb 16  ; $B57A
        zmb 16  ; $B58A
        zmb 16  ; $B59A
        zmb 16  ; $B5AA
        zmb 16  ; $B5BA
        zmb 16  ; $B5CA
        zmb 16  ; $B5DA
        zmb 16  ; $B5EA
        zmb 16  ; $B5FA
        zmb 16  ; $B60A
        zmb 16  ; $B61A
        zmb 16  ; $B62A
        zmb 16  ; $B63A
        zmb 16  ; $B64A
        zmb 16  ; $B65A
        zmb 4  ; $B66A

; Select the rising crest artwork for the current frame and placement.
CREST_SELECT:
        STY <FASTPTR
        CMPX #PLAYER
        LBNE CREST_RETURN
        LDA <POSEID
        CMPA #$10
        LBHS CREST_RETURN
        CMPY >CREST_LASTLIST
        LBEQ CREST_USE_LIST
        STY >CREST_LASTLIST
        LDA <DX
        ANDA #$07
        STA >CREST_X
        LDA <DY
        ANDA #$0F
        STA >CREST_Y
        LDA <POSEID
        ASLA
        LDY #CREST_OFFSETS
        LDD A,Y
        ADDA >CREST_X
        ADDB >CREST_Y
        STD >CREST_X
        LSRA
        LSRA
        LSRA
        STA >CREST_CELL
        TFR B,A
        ANDA #$30
        ASLA
        ADDA >CREST_CELL
        STA >CREST_CELL
        CLR >CREST_FOUND
        LDY <FASTPTR
        LDU #CREST_LIST
CREST_NEXT:
        LDA ,Y+
        CMPA #$FF
        BEQ CREST_END
        STA ,U+
        LDX ,Y++
        CMPA >CREST_CELL
        BNE CREST_STORE
        INC >CREST_FOUND
        CMPX #$0100
        BHS CREST_SOURCE
        TFR X,D
        ANDB #$7F
        LDA #$10
        MUL
        ADDD #STATIC
        TFR D,X
CREST_SOURCE:
        JSR CREST_COPY
CREST_STORE:
        STX ,U++
        BRA CREST_NEXT
CREST_END:
        TST >CREST_FOUND
        BNE CREST_TERMINATE
        LDA >CREST_CELL
        STA ,U+
        LDX #STATIC
        JSR CREST_COPY
        STX ,U++
CREST_TERMINATE:
        LDA #$FF
        STA ,U
CREST_USE_LIST:
        LDY #CREST_LIST
        STY <FASTPTR
CREST_RETURN:
        RTS
CREST_COPY:
        CMPX >CREST_SOURCE_KEY
        BNE CREST_REBUILD
        LDD >CREST_X
        CMPD >CREST_PHASE_KEY
        BNE CREST_REBUILD
        LDX #CREST_BITMAP
        RTS

; Rebuild the mutable crest bitmap for composition into the active cell.
CREST_REBUILD:
        STX >CREST_SOURCE_KEY
        LDD >CREST_X
        STD >CREST_PHASE_KEY
        CLR >CREST_CACHECODE
        PSHS Y
        LDY #CREST_BITMAP
        LDD ,X++
        STD ,Y++
        LDD ,X++
        STD ,Y++
        LDD ,X++
        STD ,Y++
        LDD ,X++
        STD ,Y++
        LDD ,X++
        STD ,Y++
        LDD ,X++
        STD ,Y++
        LDD ,X++
        STD ,Y++
        LDD ,X++
        STD ,Y++
        LDY #CREST_BITMAP
        LDA >CREST_X
        ANDA #$07
        LDX #CREST_MASKS
        LDB A,X
        LDA >CREST_Y
        ANDA #$0F
        ORB A,Y
        STB A,Y
        PULS Y
        LDX #CREST_BITMAP
        RTS
CREST_MUTABLE:
        CMPX #CREST_BITMAP
        BNE CREST_NOT_CACHEABLE
        LDY #CREST_CACHECODE
        JMP CREST_CACHE_LOOKUP
CREST_NOT_CACHEABLE:
        LDD #$0000
        JMP CREST_MUTABLE_CLEAR
CREST_RISE:
        CMPX #PLAYER
        LBNE DRAW_RISE
        LDA <SPAWNWAIT
        DECA
        ASLA
        LDY #CREST_RISE_TABLE
        LDX A,Y
        LDY #SH_CELL_399
        JSR LOG_CELL
        JMP COMPOSE_TILE
        fcb $80,$40,$20,$10,$08,$04,$02,$01,$0A,$08,$0A,$08,$0A,$08,$0A,$08  ; $B79C
        fcb $0A,$08,$0A,$08,$0A,$08,$0B,$0B,$0D,$08,$0D,$08,$0D,$08,$0D,$08  ; $B7AC
        fcb $0D,$08,$0D,$08,$0D,$08,$0C,$0B,$B7,$D2,$B7,$E2,$B7,$F2,$B8,$02  ; $B7BC
        fcb $B8,$12,$B8,$22,$B8,$32,$00,$00,$04,$06,$37,$26,$32,$3F,$32,$7A  ; $B7CC
        fcb $FE,$FC,$78,$30,$28,$28,$00,$00,$00,$00,$04,$06,$37,$26,$32,$3F  ; $B7DC
        fcb $32,$7A,$FE,$FC,$78,$30,$00,$00,$00,$00,$00,$00,$04,$06,$37,$26  ; $B7EC
        fcb $32,$3F,$32,$7A,$FE,$FC,$00,$00,$00,$00,$00,$00,$00,$00,$04,$06  ; $B7FC
        fcb $37,$26,$32,$3F,$32,$7A,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $B80C
        fcb $04,$06,$37,$26,$32,$3F,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $B81C
        fcb $00,$00,$04,$06,$37,$26,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $B82C
        fcb $00,$00,$00,$00,$04,$06,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $B83C
        zmb 16  ; $B84C
        zmb 16  ; $B85C
        zmb 1  ; $B86C
TROLL_AGE:
        LDA <TROLLTIME
        CMPA #$08
        BHS TROLL_AGE_DONE
        INCA
        STA <TROLLTIME
TROLL_AGE_DONE:
        RTS
DRAW_WATER_TROLL:

; Near the water-side margins, advance the warning/grip state and apply
; downward motion when the grab is active and flap is not pressed.
TROLL_UPDATE:
        LDA <TROLLTIME
        BNE TU_CHECK
        TST >GRIP_TOP
        BNE TU_DONE
TU_CHECK:
        LDA <PLAYER_Y
        CMPA #$88
        BLO TU_RESET
        LDA <PLAYER
        ADDA #$0A
        CMPA #$20
        BLO TU_REACH
        CMPA #$E0
        BLO TU_RESET
TU_REACH:
        LSRA
        LSRA
        LSRA
        STA <TROLLCOL
        JSR TROLL_WARN_AGE
        CMPA #$08
        BLO TU_MISS
        LDA #$01
        STA <TROLLED
        JSR GRIP_POSITION
        LDA <KEYS
        BITA #$04
        BNE TU_DONE
        LDX #PLAYER
        LDA 3,X
        CMPA #$18
        BGE TU_DONE
        LDA #$18
        STA 3,X
TU_DONE:
        RTS
TU_MISS:
        TST <TROLLED
        BEQ TU_DONE
TU_RESET:
        CLR <TROLLTIME
        CLR <TROLLED
        RTS
TROLL_WARN_AGE:
        JSR TROLL_AGE
        CMPA #$03
        BLO TROLL_SHORT
        CMPA #$06
        BLO TROLL_MEDIUM
        LDA #$9A
        BRA TROLL_CONTACT
TROLL_MEDIUM:
        LDA #$AA
        BRA TROLL_CONTACT
TROLL_SHORT:
        LDA #$BA
TROLL_CONTACT:
        TST <TROLLED
        BNE TROLL_CONTACT_Y
        PSHS A
        ADDA #$16
        STA >GRIP_TOP
        PULS A
TROLL_CONTACT_Y:
        TST <PLAYER_GROUND
        BEQ TROLL_AIR_CONTACT
        SUBA #$04
        BRA TROLL_CHECK_Y
TROLL_AIR_CONTACT:
        LDB <PLAYER_FLAP
        CMPB #$02
        BHS TROLL_CHECK_Y
        SUBA #$02
TROLL_CHECK_Y:
        CMPA <PLAYER_Y
        BLS TROLL_WARN_PULL
        CLRA
        RTS
TROLL_WARN_PULL:
        LDA #$08
        RTS
        zmb 16  ; $B8FD
        zmb 16  ; $B90D
        zmb 16  ; $B91D
        zmb 16  ; $B92D
        zmb 16  ; $B93D
        zmb 16  ; $B94D
        zmb 16  ; $B95D
        zmb 16  ; $B96D
        zmb 16  ; $B97D
        zmb 16  ; $B98D
        zmb 16  ; $B99D
        zmb 16  ; $B9AD
        zmb 16  ; $B9BD
        zmb 16  ; $B9CD
        fcb $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$5B,$C3,$5B,$DE,$5B  ; $B9DD
        fcb $F9,$5C,$14,$5C,$2F,$5C,$4A,$5C,$65,$5C,$80,$5C,$9B,$5C,$B6,$5C  ; $B9ED
        fcb $D1,$5C,$EC,$5D,$07,$5D,$22,$5D,$3D,$5D,$58,$5D,$73  ; $B9FD
GRIP_POSITION:
        LDA <PLAYER_Y
        TST <PLAYER_GROUND
        BEQ GRIP_AIR
        ANDA #$F0
        ADDA #$14
        BRA GRIP_ROUND
GRIP_AIR:
        ADDA #$0C
GRIP_ROUND:
        ADDA #$02
        ANDA #$FC
        CMPA #$A0
        BHS GRIP_MIN_OK
        LDA #$A0
GRIP_MIN_OK:
        CMPA #$DC
        BLS GRIP_SAVE
        LDA #$DC
GRIP_SAVE:
        STA >GRIP_TOP
        RTS

; Render the water-troll hand with static or composited tiles as appropriate.
TROLL_GRIP_DRAW:
        LDA >GRIP_TOP
        LBEQ GRIP_DONE
        ANDA #$F0
        TFR A,B
        CLRA
        ASLB
        ROLA
        ADDD #SHADOW
        TFR D,Y
        LDA <TROLLCOL
        CMPA #$03
        BNE GRIP_RIGHT
        LDA #$02
GRIP_RIGHT:
        CMPA #$1F
        BNE GRIP_COL_OK
        LDA #$1E
GRIP_COL_OK:
        LEAY A,Y
        LDA >GRIP_TOP
        ANDA #$0C
        BEQ GRIP_STATIC
        SUBA #$04
        LDB #$10
        MUL
        ADDD #GRIP_PATTERNS
        TFR D,X
        JSR GRIP_DYNAMIC_PAIR
        LEAY 32,Y
        CMPY #SH_CELL_448
        BHS GRIP_DONE
        JSR GRIP_DYNAMIC_PAIR
        BRA GRIP_ARM_NEXT
GRIP_STATIC:
        LDD #$9CCD
        JSR GRIP_STATIC_PAIR
GRIP_ARM_NEXT:
        LEAY 32,Y
        CMPY #SH_CELL_448
        BHS GRIP_DONE
        LDD #$CED1
        JSR GRIP_STATIC_PAIR
        BRA GRIP_ARM_NEXT
GRIP_DONE:
        JSR SPLASH_DRAW
        LDX #ENEMY0
        RTS
GRIP_STATIC_PAIR:
        STD ,Y
        JSR LOG_CELL
        LEAY 1,Y
        JSR LOG_CELL
        LEAY -1,Y
        RTS
GRIP_DYNAMIC_PAIR:
        JSR GRIP_DYNAMIC_TILE
        LEAX 16,X
        LEAY 1,Y
        JSR GRIP_DYNAMIC_TILE
        LEAX 16,X
        LEAY -1,Y
        RTS
GRIP_DYNAMIC_TILE:
        JSR LOG_CELL
        PSHS X,Y
        JSR COMPOSE_TILE
        PULS X,Y
        RTS

; Record the splash column, start its timer and free the egg's actor slot.
EGG_SPLASH:
        LDA 0,X
        ADDA #$0C
        LSRA
        LSRA
        LSRA
        STA >SPLASH_COL
        LDA #$06
        STA >SPLASH_TIME
        CLR 6,X
        RTS
SPLASH_DRAW:
        LDA >SPLASH_TIME
        BEQ SPLASH_DONE
        CMPA #$04
        BLO SPLASH_LATE
        LDX #SPLASH_PATTERNS
        BRA SPLASH_POS
SPLASH_LATE:
        LDX #SPLASH_BOTTOM
SPLASH_POS:
        LDY #SH_CELL_416
        LDA >SPLASH_COL
        LEAY A,Y
        JMP SPLASH_DRAW_PAIR
SPLASH_DONE:
        RTS
        zmb 16  ; $BAE8
        fcb $10,$08,$42,$24,$18,$7E,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00  ; $BAF8
        fcb $00,$00,$00,$00,$00,$00,$00,$01,$19,$19,$19,$DD,$CD,$ED,$6D,$6F  ; $BB08
        fcb $3F,$3F,$3F,$00,$00,$00,$00,$80,$80,$98,$98,$98,$B8,$B0,$B0,$F0  ; $BB18
        fcb $F7,$EE,$9C,$3F,$3F,$1F,$1F,$1F,$1F,$1F,$1F,$1F,$1F,$1F,$1F,$1F  ; $BB28
        fcb $1F,$1F,$1F,$78,$F8,$F0,$E0,$E0,$E0,$E0,$E0,$E0,$E0,$E0,$E0,$E0  ; $BB38
        fcb $E0,$E0,$E0,$00,$00,$00,$00,$00,$00,$00,$00,$01,$19,$19,$19,$DD  ; $BB48
        fcb $CD,$ED,$6D,$00,$00,$00,$00,$00,$00,$00,$00,$80,$80,$98,$98,$98  ; $BB58
        fcb $B8,$B0,$B0,$6F,$3F,$3F,$3F,$3F,$3F,$1F,$1F,$1F,$1F,$1F,$1F,$1F  ; $BB68
        fcb $1F,$1F,$1F,$F0,$F7,$EE,$9C,$78,$F8,$F0,$E0,$E0,$E0,$E0,$E0,$E0  ; $BB78
        fcb $E0,$E0,$E0,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$01  ; $BB88
        fcb $19,$19,$19,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$80  ; $BB98
        fcb $80,$98,$98,$DD,$CD,$ED,$6D,$6F,$3F,$3F,$3F,$3F,$3F,$1F,$1F,$1F  ; $BBA8
        fcb $1F,$1F,$1F,$98,$B8,$B0,$B0,$F0,$F7,$EE,$9C,$78,$F8,$F0,$E0,$E0  ; $BBB8
        fcb $E0,$E0,$E0  ; $BBC8

; Initialize the board and show the countdown with monitor-frame waits.
START_COUNTDOWN:
        JSR RESPAWN
        CLR <PLAYER_STATE
        JSR NEW_WAVE
        JSR RENDER
        LDX #COUNT_CODES
COUNT_DIGIT:
        JSR FRAMEWAIT
        LDD ,X++
        STA >$BF4F
        STB >$BF6F
        LDB #$32
COUNT_WAIT:
        JSR FRAMEWAIT
        fcb $5A  ; $BBE9
        BNE COUNT_WAIT
        CMPX #COUNT_CODES_END
        BLO COUNT_DIGIT
        JMP COUNT_FINISH
        fcb $C2,$C3,$C6,$C9,$D5,$D6  ; $BBF4
COUNT_CODES_END:
POP_LOG:
        JSR LOG_CELL
        JMP ALLOC_TILE
        ifne *-$BC00
        error size_mismatch
        endc

; Cold entry only. boot_tile advances X by 16 and restores both the
; selector and the interrupt state. The normal static bank is loaded next.

; Build and upload 24 temporary credit glyphs, then hold the screen for
; 150 monitor ticks. Called only during cold entry.
credit_boot
        ldx #STATIC
        clra
        jsr boot_tile
        bsr credit_clear
        ldx #TILEBUFFER
        clra
        clrb
credit_zero
        std ,x++
        cmpx #TILEBUFFER+384
        blo credit_zero
        ldx #credit_art
        ldy #TILEBUFFER
credit_column
        ldd ,x++
        std 12,y
        ldd ,x++
        std 14,y
        ldd ,x++
        std 192,y
        lda ,x+
        sta 194,y
        leay 16,y
        cmpy #TILEBUFFER+192
        blo credit_column
        ldx #TILEBUFFER
        lda #1
credit_glyph
        pshs a
        jsr boot_tile
        puls a
        inca
        cmpa #25
        blo credit_glyph
        ldx #$beea
        ldb #$81
credit_cell
        stb ,x+
        incb
        cmpb #$8d
        bne credit_next
        leax 20,x
credit_next
        cmpb #$99
        blo credit_cell
        lda #$ff
        sta >$e600
        andcc #$bf
        ldb #150
credit_hold
        jsr FRAMEWAIT
        decb
        bne credit_hold
        andcc #$bf
        bsr credit_clear
        ldx #STATIC
        rts
credit_clear
        ldx #$be00
        ldd #$8080
credit_clear_cell
        std ,x++
        cmpx #$c000
        blo credit_clear_cell
        rts
; Upload the static bank in two-glyph batches after the monitor scan.
; A and X retain the normal cold-start uploader calling convention.
startup_tile
        bita #1
        bne startup_send
        jsr FRAMEWAIT
startup_send
        jmp boot_tile
        ifgt *-$bc90
        error credit_code_stack_overlap
        endc
        zmb $bce0-*

; Packed credit lettering data. credit_column expands it into 16-byte glyphs.
credit_art
        fcb $f,$c,$c,$f,$c,$c,$f
        fcb $99,$99,$99,$9f,$86,$86,$86
        fcb $0,$0,$0,$0,$0,$0,$0
        fcb $f9,$c9,$c9,$f9,$c1,$c1,$c1
        fcb $93,$93,$93,$f3,$93,$93,$93
        fcb $30,$30,$30,$30,$30,$30,$3e
        fcb $67,$66,$66,$67,$66,$66,$66
        fcb $c0,$40,$40,$c0,$0,$0,$0
        fcb $30,$30,$30,$30,$30,$30,$3e
        fcb $7c,$64,$64,$64,$64,$64,$7c
        fcb $f9,$c9,$c9,$f9,$d1,$c9,$c9
        fcb $e0,$90,$90,$90,$90,$90,$e0

; Sample the gameplay shortcut while the caller has the keyboard PIA set
; for input. Leave the original row selected for the shared KEYRAW read.
sample_wave_key
        lda #$ef
        sta >$e600
        lda >$e602
        sta >wave_key_row
        lda #$df
        sta >$e600
        rts

; Return Z set for an active-low key 2. LOOP uses LAST to skip once per press.
wave_key_test
        lda >wave_key_row
        bita #$40
        rts
wave_key_row
        fcb $ff
        ifgt *-$bd68
        error monitor_stack_overlap
        endc
; Keep walking on a platform. In flight, retain the current heading
; inside a 24-pixel window instead of reversing across the target.
; Return the original signed delta outside that window.
enemy_heading
        lda <PLAYER
        suba ,x
        tst 7,x
        bne heading_keep
        adda #12
        cmpa #24
        blo heading_keep
        suba #12
        rts
heading_keep
        lda 4,x
        suba #1
        rts
        ifgt *-$bd68
        error enemy_heading_monitor_stack_overlap
        endc