; Stage 50 controls candidate, unexpanded 4K. Stack $BD9E.
; See PROJECT_CHECKPOINT.md for build and launch. A/S move, M or Space fires.
SCREEN          EQU $BE00
BOTTOMROW       EQU $BFC0
SHIP_L0         EQU $01
SHIP_R0         EQU $02
SHIP_L1         EQU $03
SHIP_M1         EQU $04
SHIP_R1         EQU $05
EXP_A_L         EQU $06
EXP_A_R         EQU $07
SHIP_EXP1_L     EQU $08
SHIP_EXP1_R     EQU $09
SHIP_EXP2_L     EQU $0A
SHIP_EXP2_R     EQU $0B

; Aliens
ALIEN0          EQU $10
ALIENEND        EQU $1C

BULLETCH        EQU $1C
BULLETCH_HALF   EQU $1F
BOMBCH          EQU $1D

; UFO Graphics (Safely at $60)
UFO_L0          EQU $60
UFO_R0          EQU $61
UFO_L1          EQU $62
UFO_M1          EQU $63
UFO_R1          EQU $64
UFO_F1_L0       EQU $65
UFO_F1_R0       EQU $66
UFO_F1_L1       EQU $67
UFO_F1_M1       EQU $68
UFO_F1_R1       EQU $69

; Barriers: each barrier cell has its own glyph (see BARRBASE); the glyph pixels
; are eroded in place in the PCG RAM.
BARR_ROW        EQU 11             ; top screen row of the barriers (rows 11-12)

BDIV_MAX        EQU 2
FBOMBDIV_MAX    EQU 2
BOMBSTEP        EQU 3
EXP_DUR         EQU 5
MON_TICK        EQU $BDC2
MON_LINES       EQU $BDF8
MON_KEYLOCK     EQU $BDDE
MON_CURSOR      EQU $BDD7
MON_CLOCK       EQU $BDD5

;==========================================================
;----- Variables (RAM, $B000-$B0FF) -----
PCOL            EQU $B002
PHALF           EQU $B003
KEYS            EQU $B005
RND             EQU $B006

BULLET_ACTIVE   EQU $B007
BGLYPH          EQU $B008
BDIV            EQU $B009
BROW            EQU $B00A
BCOL            EQU $B00B

BOMB_ACTIVE     EQU $B00C
BOMBROW         EQU $B00D
BOMBCOL         EQU $B00E
BOMBTIMER       EQU $B00F
BOMBDIV         EQU $B010

FBOMB_ACTIVE    EQU $B011
FBOMBROW        EQU $B012
FBOMBCOL        EQU $B013
FBOMBDIV        EQU $B014

EXP0_TMR        EQU $B015
EXP0_ROW        EQU $B016
EXP0_COL        EQU $B017
EXP1_TMR        EQU $B018
EXP1_ROW        EQU $B019
EXP1_COL        EQU $B01A

UFO_ACTIVE      EQU $B01B
UFO_COL         EQU $B01C
UFO_HALF        EQU $B01D
UFO_FRAME       EQU $B01E
UFO_DIR         EQU $B01F
UFO_SPEED       EQU $B020
UFO_TIMER       EQU $B021

ETOP            EQU $B022
EFRAME          EQU $B023
ELEFT           EQU $B026
EDIR            EQU $B027
ETIMER          EQU $B028
ESPEEDV         EQU $B029
ENEMYCOUNT      EQU $B02A
LIVES           EQU $B02B

MINC            EQU $B02C
MAXC            EQU $B02D
TMPR            EQU $B02E
TMPC            EQU $B02F
TMPCH           EQU $B030

BH_DIR          EQU $B031
BH_ROW          EQU $B032
BH_CNT          EQU $B033
BD_CODE         EQU $B034
BD_IDX          EQU $B035
BD_T            EQU $B036
BD_CELL         EQU $B037

SCORE           EQU $B039
ALIVE           EQU $B03D

HITXT           EQU $B055          ; 8 bytes: "HI " + 4 digits + 0
HIDIG           EQU HITXT+3
TICKBASE        EQU $B05D
TICKPHASE       EQU $B05E
BHSTAGE         EQU $B05F
BHPREV          EQU $B060
BHFREE          EQU $B061
BHSTAMP         EQU $B062
VAREND          EQU $B063          ; first free RAM byte after the variables

                SETDP $B0          ; variables live in page $B0, DP is set at START
                ORG $1000          ; $1000 = MAME rom2; use $D000 / $C000 for a real EPROM

                BRA START          ; byte 0 must be $20 (BRA), offset <= $20
                FCC "INVADERS II"     ; menu title, first letter is the launch key
                FCB $00            ; string terminator
                FCB $00,$40        ; machine ID ($00 = demo BIOS), ROM flag ($40)

START
                ORCC #$50          ; mask IRQ and FIRQ for initial graphics load only
                LDA #$B0
                TFR A,DP           ; direct page = $B0 (the variables)
                LDS #$BD9E         ; below all known monitor workspace

                LDX #$B000         ; RAM is not preloaded: clear all variables
CLRVAR          CLR ,X+
                CMPX #VAREND
                BNE CLRVAR
                LDA #77
                STA RND            ; random seed
                LDD #$4849         ; HI score string "HI 0000" (terminator already 0)
                STD HITXT
                LDD #$2030
                STD HITXT+2
                LDD #$3030
                STD HITXT+4
                STA HITXT+6

                ; PIA already initialized by monitor. Keep DDR and control registers.
                LDA #1
                STA MON_KEYLOCK
                STA MON_CURSOR
                CLR MON_CLOCK
                LDA #16
                STA MON_LINES
                JSR INTRO           ; selects ROM first and returns with PCG selected
                JSR LOADPCG

                LDX #SCREEN
                JSR CLEARFROM
                JSR SHOWHI         ; row 0 is never cleared again
                ANDCC #$BF         ; FIRQ on for all gameplay, IRQ remains masked

INITGAME
                LDS #$BD9E
                LDA #$30
                STA SCORE
                STA SCORE+1
                STA SCORE+2
                STA SCORE+3
                LDA #3
                STA LIVES
                CLR ESPEEDV
                CLR PCOL           ; new game: ship starts on the far left
                CLR PHALF          ; (new waves keep the ship where it is)
                BSR INITWAVE
                CLR TICKPHASE
                LDA MON_TICK
                STA TICKBASE

                LDB #$33           ; 3-2-1 countdown, centre of screen
CD1             STB SCREEN+8*32+16
                LDA #24            ; ~1 second of frame delays
CD2             JSR DELAY
                DECA
                BNE CD2
                DECB
                CMPB #$30
                BNE CD1
                EORB #$10          ; '0' -> space
                STB SCREEN+8*32+16

;==========================================================
MAIN
                JSR READKEYS


MCHKKEYS        LDA KEYS
                BITA #1
                BEQ M1
                JSR MOVELEFT
                BRA M2
M1              LDA KEYS
                BITA #2
                BEQ M2
                JSR MOVERIGHT
M2              LDA KEYS
                BITA #4
                BEQ M3
                JSR FIREBULLET

M3              DEC ETIMER
                BNE M4
                JSR SETTIMER
                JSR ENEMYSTEP

M4              CLR BHFREE         ; new bounded projectile sequence
                LDA #1
                STA BHSTAGE
                JSR UPDATEBULLET
                INC BHSTAGE
                JSR UPDATEBOMB
                INC BHSTAGE
                JSR UPDATEFBOMB
                JSR UPDATEEXPLOSIONS
                JSR UPDATEUFO

                LDA ENEMYCOUNT
                BNE M5
                JSR NEXTWAVE

M5              JSR MAINDELAY
                BRA MAIN

;==========================================================
CLEARFROM       LDA #$20
CLRLOOP         STA ,X+
                CMPX #$C000
                BNE CLRLOOP
                RTS

INITWAVE
                CLR BHFREE         ; no window survives a wave rebuild
                LDX #SCREEN+32
                JSR CLEARFROM

                LDX #ALIVE
                LDA #1
                LDB #24
SETALIVE        STA ,X+
                DECB
                BNE SETALIVE

                LDA #24
                STA ENEMYCOUNT
                LDA #8             ; invaders start horizontally centred (16 wide)
                STA ELEFT
                CLR EFRAME
                LDA #2
                STA ETOP
                LDA #1
                STA EDIR
                BSR SETTIMER

                CLR BULLET_ACTIVE
                LDA #BDIV_MAX
                STA BDIV
                CLR BOMB_ACTIVE
                CLR FBOMB_ACTIVE
                LDA #FBOMBDIV_MAX
                STA FBOMBDIV
                BSR SETBOMBTIMER
                LDA #BOMBSTEP
                STA BOMBDIV

                BSR CLEAREXPLOSIONS

                JSR DRAWPLAYER

                CLR UFO_ACTIVE
                LDA #255
                STA UFO_TIMER

                JSR SHOWSCORE
                JSR SHOWLIVES
                JSR DRAWBARRIERS

                LDA #1
                JMP DRAWE

NEXTWAVE
                LDA ESPEEDV
                CMPA #4
                BHS NW1
                INCA
NW1             STA ESPEEDV
                JMP INITWAVE

;----- Frames until the next alien step -----
SETTIMER
                LDA ENEMYCOUNT
                LSRA
                INCA
                CMPA ESPEEDV
                BHI ST1
                LDA #1
                BRA ST2
ST1             SUBA ESPEEDV
ST2             STA ETIMER
                RTS

;----- Alien bomb firing interval -----
SETBOMBTIMER
                LDA #20            ; base gap in frames (bigger = fewer bombs)
                LDB ENEMYCOUNT
                LSRB
                LSRB
                LSRB
                PSHS B
                SUBA ,S+
                SUBA ESPEEDV
                CMPA #2
                BHS SBT_OK
                LDA #2
SBT_OK          STA BOMBTIMER
                RTS

;==========================================================
CLEAREXPLOSIONS
                CLR EXP0_TMR
                CLR EXP1_TMR
                RTS

SPAWN_ALIEN_EXP
                PSHS A,B,X
                LDB EXP0_TMR
                BEQ SAE_SLOT0
                LDB EXP1_TMR
                BNE SAE_DONE

                STA EXP1_ROW
                LDA 1,S
                STA EXP1_COL
                LDA #EXP_DUR
                STA EXP1_TMR
                LDA ,S
                LDB EXP1_COL
                JSR SCRADDR
                LDA #EXP_A_L
                STA ,X
                LDA #EXP_A_R
                STA 1,X
                BRA SAE_DONE

SAE_SLOT0
                STA EXP0_ROW
                LDA 1,S
                STA EXP0_COL
                LDA #EXP_DUR
                STA EXP0_TMR
                LDA ,S
                LDB EXP0_COL
                JSR SCRADDR
                LDA #EXP_A_L
                STA ,X
                LDA #EXP_A_R
                STA 1,X

SAE_DONE        PULS A,B,X
                RTS

UPDATEEXPLOSIONS
                LDA EXP0_TMR
                BEQ UE_CHK1
                DECA
                STA EXP0_TMR
                BNE UE_CHK1
                LDA EXP0_ROW
                LDB EXP0_COL
                JSR SCRADDR
                LDA #$20
                STA ,X
                STA 1,X

UE_CHK1         LDA EXP1_TMR
                BEQ UE_DONE
                DECA
                STA EXP1_TMR
                BNE UE_DONE
                LDA EXP1_ROW
                LDB EXP1_COL
                JSR SCRADDR
                LDA #$20
                STA ,X
                STA 1,X
UE_DONE         RTS

ANIMATE_SHIP_EXPLOSION
                PSHS A,B,X

                ; Clear ship footprint (3 cells if half-shifted, else 2) before animating
                LDX #BOTTOMROW
                LDB PCOL
                ABX
                LDA #$20
                STA ,X
                STA 1,X
                TST PHALF
                BEQ ASE_START
                LDA PCOL
                CMPA #30
                BHS ASE_START
                LDA #$20
                STA 2,X

ASE_START       LDB #3
ASE_LOOP        PSHS B

                LDX #BOTTOMROW
                LDB PCOL
                ABX
                LDA #SHIP_EXP1_L
                STA ,X
                LDA #SHIP_EXP1_R
                STA 1,X
                JSR DELAY
                JSR DELAY

                LDX #BOTTOMROW
                LDB PCOL
                ABX
                LDA #SHIP_EXP2_L
                STA ,X
                LDA #SHIP_EXP2_R
                STA 1,X
                JSR DELAY
                JSR DELAY

                PULS B
                DECB
                BNE ASE_LOOP

                LDX #BOTTOMROW
                LDB PCOL
                ABX
                LDA #$20
                STA ,X
                STA 1,X
                LDA PCOL
                CMPA #30
                BHS ASE_END
                LDA #$20
                STA 2,X

ASE_END         PULS A,B,X
                RTS

;==========================================================
READKEYS
                PSHS CC
                ORCC #$50
                CLRB
                LDA #$BF
                STA $E600
                LDA #$0F
                STA $E602
                LDA $E602
                ANDA #$20
                BNE RK1
                ORB #1
RK1             LDA #$7F
                STA $E600
                LDA #$0F
                STA $E602
                LDA $E602
                ANDA #$20
                BNE RK2
                ORB #2
RK2             LDA #$BF
                STA $E600
                LDA #$07
                STA $E602
                LDA $E602
                ANDA #$10
                BNE RK3
                ORB #4
RK3             LDA #$DF
                STA $E600
                LDA #$07
                STA $E602
                LDA $E602
                ANDA #$20
                BNE RK4
                ORB #4
RK4             STB KEYS
                LDA #$07
                STA $E602
                PULS CC,PC

;==========================================================
SCRADDR
                PSHS B
                LDB #32
                MUL
                ADDD #SCREEN
                TFR D,X
                PULS B
                ABX
                RTS

;==========================================================
DRAWPLAYER
                LDX #BOTTOMROW
                LDB PCOL
                ABX
                LDA PHALF
                BNE DP_HALF
                LDA #SHIP_L0
                STA ,X
                LDA #SHIP_R0
                STA 1,X
                LDA PCOL
                CMPA #30
                BHS DP_DONE
                LDA #$20
                STA 2,X
DP_DONE         RTS
DP_HALF
                LDA #SHIP_L1
                STA ,X
                LDA #SHIP_M1
                STA 1,X
                LDA #SHIP_R1
                STA 2,X
                RTS

MOVELEFT
                LDA PHALF
                BEQ ML_FULLSTEP
                CLR PHALF
                BSR DRAWPLAYER
                RTS
ML_FULLSTEP
                LDA PCOL
                BEQ MLDONE
                DEC PCOL
                LDA #1
                STA PHALF
                BSR DRAWPLAYER
MLDONE          RTS

MOVERIGHT
                LDA PHALF
                BNE MR_FULLSTEP
                LDA PCOL
                CMPA #29
                BHI MRDONE
                LDA #1
                STA PHALF
                BSR DRAWPLAYER
                RTS
MR_FULLSTEP
                LDA PCOL
                CMPA #29
                BHS MRDONE
                LDX #BOTTOMROW
                LDB PCOL
                ABX
                LDA #$20
                STA ,X
                INC PCOL
                CLR PHALF
                JSR DRAWPLAYER
MRDONE          RTS

;==========================================================
;----- Player bullet -----
FIREBULLET
                LDA BULLET_ACTIVE
                BNE FBDONE

                LDA #13
                STA BROW

                LDA PCOL
                INCA
                STA BCOL

                LDA #BULLETCH
                LDB PHALF
                BEQ FB_GLYPH_DONE
                LDA #BULLETCH_HALF
FB_GLYPH_DONE
                STA BGLYPH

                LDA #1
                STA BULLET_ACTIVE
                LDA #BDIV_MAX
                STA BDIV

                LDA BROW
                LDB BCOL
                JSR SCRADDR
                LDA BGLYPH
                STA ,X
FBDONE          RTS

UPDATEBULLET
                LDA BULLET_ACTIVE
                BEQ UBDONE

                DEC BDIV
                BNE UBDONE
                LDA #BDIV_MAX
                STA BDIV

                LDA BROW
                LDB BCOL
                JSR SCRADDR
                LDA ,X

                ; Check for UFO hit
                CMPA #UFO_L0
                BLO UB0
                CMPA #UFO_F1_R1+1
                BHS UB0
                JMP UFO_HIT

UB0             CMPA #ALIEN0
                BLO UB1
                CMPA #ALIENEND
                BLO UBHIT
UB1             CMPA BGLYPH
                BNE UBMOVE
                LDA #$20
                STA ,X

UBMOVE          LDA BROW
                DECA
                BEQ UBREMOVE
                STA BROW
                LDB BCOL
                JSR SCRADDR
                LDA ,X

                ; Check for UFO hit on new position
                CMPA #UFO_L0
                BLO UB2
                CMPA #UFO_F1_R1+1
                BHS UB2
                JMP UFO_HIT

UB2             CMPA #ALIEN0
                BLO UB3
                CMPA #ALIENEND
                BLO UBHIT
UB3             LDB #0                 ; shot arrives from below
                JSR BARRHIT            ; B: 0 = not a barrier, 1 = eroded, 2 = lane open
                TSTB
                BEQ UB4               ; not a barrier: draw the bullet
                CMPB #1
                BNE UBDONE            ; lane already open: shot passes through
                CLR BULLET_ACTIVE      ; barrier eroded, shot used up
                RTS
UB4             LDA BGLYPH
                STA ,X
UBDONE          RTS

UBREMOVE        CLR BULLET_ACTIVE
                RTS

UBHIT           BSR KILLENEMY
                RTS

KILLENEMY
                LDA BROW
                SUBA ETOP
                BMI KMISS
                BITA #1
                BNE KMISS
                LSRA
                CMPA #3
                BHS KMISS
                STA TMPR

                LDA BCOL
                SUBA ELEFT
                BMI KMISS
                LSRA
                CMPA #8
                BHS KMISS
                STA TMPC

                LDA TMPR
                ASLA
                ASLA
                ASLA
                ADDA TMPC
                LDX #ALIVE
                LEAX A,X
                TST ,X
                BEQ KMISS
                CLR ,X

                DEC ENEMYCOUNT
                CLR BULLET_ACTIVE

                LDB TMPC
                ASLB
                ADDB ELEFT
                LDA BROW
                JSR SPAWN_ALIEN_EXP

                LDB #3
                SUBB TMPR
KS1             PSHS B
                JSR ADDSCORE
                PULS B
                DECB
                BNE KS1
KMISS           RTS

;==========================================================
ENEMYSTEP
                CLRA
                JSR DRAWE
                BSR FINDCOLS

                LDA EDIR
                BMI ESLEFT

                LDA MAXC
                ASLA
                ADDA ELEFT
                CMPA #30
                BHS ESEDGE
                BRA ESMOVE

ESLEFT          LDA MINC
                ASLA
                ADDA ELEFT
                BEQ ESEDGE

ESMOVE          LDA ELEFT
                ADDA EDIR
                STA ELEFT
                BRA ESDRAW

ESEDGE          INC ETOP
                LDA EDIR
                NEGA
                STA EDIR

ESDRAW          LDA EFRAME
                EORA #2
                STA EFRAME
                LDA #1
                JSR DRAWE
                JSR DRAWPLAYER

                LDA #2
                STA TMPR
LR1             LDA TMPR
                ASLA
                ASLA
                ASLA
                LDX #ALIVE
                LEAX A,X
                LDB #8
LR2             TST ,X+
                BNE LRFOUND
                DECB
                BNE LR2
                DEC TMPR
                BPL LR1
                BRA ESDONE

LRFOUND         LDA TMPR
                ASLA
                ADDA ETOP
                CMPA #14
                BLO ESDONE
                JMP GAMEOVER
ESDONE          RTS

FINDCOLS
                LDA #8
                STA MINC
                CLR MAXC
                CLR TMPC
FC1             LDX #ALIVE
                LDB TMPC
                ABX
                TST ,X
                BNE FCALIVE
                TST 8,X
                BNE FCALIVE
                TST 16,X
                BEQ FCNEXT
FCALIVE         LDA TMPC
                STA MAXC
                LDB MINC
                CMPB #8
                BNE FCNEXT
                STA MINC
FCNEXT          INC TMPC
                LDA TMPC
                CMPA #8
                BNE FC1
                LDA MINC
                CMPA #8
                BNE FCEND
                CLR MINC
FCEND           RTS

DRAWE
                STA TMPCH
                PSHS Y
                LDY #ALIVE
                CLR TMPR
DRROW           LDA TMPR
                ASLA
                ADDA ETOP
                CLRB
                JSR SCRADDR
                LDA ELEFT
                LEAX A,X
                LDA #8
                STA TMPC
                LDD #$2020
                TST TMPCH
                BEQ DRCOL
                LDA TMPR
                ASLA
                ASLA
                ADDA #ALIEN0
                ADDA EFRAME
                TFR A,B
                INCB
DRCOL           TST ,Y+
                BEQ DRNEXT
                STD ,X
DRNEXT          LEAX 2,X
                DEC TMPC
                BNE DRCOL
                INC TMPR
                LDA TMPR
                CMPA #3
                BNE DRROW
                PULS Y,PC

;==========================================================
;----- UFO -----
UPDATEUFO
                LDA UFO_ACTIVE
                BNE UFO_MOVE

                ; Countdown timer
                DEC UFO_TIMER
                BNE UFO_DONE

                ; Reset timer for next spawn
                LDA #255
                STA UFO_TIMER

                ; Spawn it! Random direction
                LDA #1
                STA UFO_ACTIVE
                CLR UFO_HALF
                CLR UFO_FRAME
                
                JSR RANDOM
                ANDA #1
                BNE UFO_SPAWN_LEFT
                
                ; Start Right, move Left
                LDA #28
                STA UFO_COL
                LDA #$FF
                STA UFO_DIR
                BRA UFO_DRAW
UFO_SPAWN_LEFT
                ; Start Left, move Right
                LDA #1
                STA UFO_COL
                LDA #1
                STA UFO_DIR
                BRA UFO_DRAW

UFO_MOVE
                ; Move every 2 frames for speed
                INC UFO_SPEED
                LDA UFO_SPEED
                CMPA #2
                BLO UFO_ANIM
                CLR UFO_SPEED
                
                BSR UFO_ERASE
                
                LDA UFO_HALF
                EORA #1
                STA UFO_HALF
                BNE UFO_NEWHALF1

                ; New half = 0 (aligned)
                LDA UFO_DIR
                BMI UFO_STEP_COL   ; moving left: column already moved on the 0->1 step
                BRA UFO_MOVECOL    ; moving right: column moves on the 1->0 step

UFO_NEWHALF1
                ; New half = 1 (shifted +4px)
                LDA UFO_DIR
                BPL UFO_STEP_COL   ; moving right: column does not move yet

UFO_MOVECOL
                ; Moving right: (c,0) -> (c,1) -> (c+1,0)
                ; Moving left:  (c,0) -> (c-1,1) -> (c-1,0)   (steady 4px steps both ways)
                LDA UFO_COL
                ADDA UFO_DIR
                STA UFO_COL

                ; Check bounds: 0 to 28 (a column of $FF = off the left edge)
                CMPA #28
                BHI UFO_DESPAWN

UFO_STEP_COL
UFO_ANIM
                LDA UFO_FRAME
                EORA #1
                STA UFO_FRAME
                BSR UFO_DRAW
UFO_DONE        RTS

UFO_DESPAWN
                CLR UFO_ACTIVE
                RTS

UFO_ERASE
                LDA #1
                LDB UFO_COL
                JSR SCRADDR
                LDA #$20
                STA ,X
                STA 1,X
                LDA UFO_HALF
                BEQ UFO_ERASE_DONE
                LDA #$20
                STA 2,X
UFO_ERASE_DONE  RTS

UFO_DRAW
                LDA #1
                LDB UFO_COL
                JSR SCRADDR
                
                LDA UFO_FRAME
                BEQ UFO_DRAW_F0
                
                ; Frame 1
                LDA UFO_HALF
                BNE UFO_F1_HALF
                LDA #UFO_F1_L0
                STA ,X
                LDA #UFO_F1_R0
                STA 1,X
                RTS
UFO_F1_HALF
                LDA #UFO_F1_L1
                STA ,X
                LDA #UFO_F1_M1
                STA 1,X
                LDA #UFO_F1_R1
                STA 2,X
                RTS

UFO_DRAW_F0
                LDA UFO_HALF
                BNE UFO_F0_HALF
                LDA #UFO_L0
                STA ,X
                LDA #UFO_R0
                STA 1,X
                RTS
UFO_F0_HALF
                LDA #UFO_L1
                STA ,X
                LDA #UFO_M1
                STA 1,X
                LDA #UFO_R1
                STA 2,X
                RTS

UFO_HIT
                BSR UFO_ERASE
                LDA #1
                LDB UFO_COL
                JSR SPAWN_ALIEN_EXP

                LDB #10            ; 10 x 10 = 100 points
UFO_HIT_SCORE   PSHS B
                JSR ADDSCORE
                PULS B
                DECB
                BNE UFO_HIT_SCORE

                CLR UFO_ACTIVE
                CLR BULLET_ACTIVE
                RTS

;==========================================================
;----- Slow alien bombs -----
UPDATEBOMB
                LDA BOMB_ACTIVE
                BNE UBMOVEB

                DEC BOMBTIMER
                LBNE UBBX
                JSR SETBOMBTIMER

                JSR RANDOM
                ANDA #3
                BNE UB_SLOWPATH
                LDA FBOMB_ACTIVE
                BNE UB_SLOWPATH
                JSR SPAWN_FBOMB
                LDA FBOMB_ACTIVE
                LBNE UBBX

UB_SLOWPATH     JSR RANDOM
                ANDA #7
                STA TMPC

                LDA #2
                STA TMPR
FINDB           LDA TMPR
                ASLA
                ASLA
                ASLA
                ADDA TMPC
                LDX #ALIVE
                LEAX A,X
                TST ,X
                BNE FOUNDB
                DEC TMPR
                BPL FINDB
                LDA #2
                STA BOMBTIMER
                RTS

FOUNDB          LDA TMPR
                ASLA
                ADDA ETOP
                STA BOMBROW
                LDA TMPC
                ASLA
                ADDA ELEFT
                STA BOMBCOL
                LDA #1
                STA BOMB_ACTIVE
                RTS

UBMOVEB
                DEC BOMBDIV
                BNE UBBX
                LDA #BOMBSTEP
                STA BOMBDIV

                LDA BOMBROW
                LDB BOMBCOL
                JSR SCRADDR
                LDA ,X
                CMPA #BOMBCH
                BNE UBB_ADV
                LDA #$20
                STA ,X

UBB_ADV         LDA BOMBROW
                CMPA #14
                BHS UB_BLOCKED
                INCA
                STA BOMBROW
                CMPA #14
                BEQ UBB_HIT_ROW14

                LDB BOMBCOL
                JSR SCRADDR
                LDA ,X
                LDB #1                 ; bomb arrives from above
                JSR BARRHIT            ; B: 0 = not a barrier (A, X unchanged), 1 = eroded, 2 = open
                TSTB
                BEQ UBB_NB
                CMPB #1
                BEQ UB_BLOCKED        ; barrier eroded, bomb used up
                RTS                    ; lane open: bomb falls through unseen
UBB_NB          CMPA #$20
                BNE UB_BLOCKED
                LDA #BOMBCH
                STA ,X
UBBX            RTS

UBB_HIT_ROW14
                LDA BOMBCOL
                SUBA PCOL          ; unsigned delta 0,1 or 2 if shifted
                CMPA #2
                BLO UBB_SHIP_HIT
                BNE UBB_DRAW_MISS
                TST PHALF
                BNE UBB_SHIP_HIT

UBB_DRAW_MISS   LDA BOMBROW
                LDB BOMBCOL
                JSR SCRADDR
                LDA ,X
                BRA UBB_NB

UB_BLOCKED      CLR BOMB_ACTIVE
                JMP SETBOMBTIMER

UBB_SHIP_HIT    CLR BOMB_ACTIVE
                JSR SETBOMBTIMER
                JMP PLAYERHIT

;==========================================================
;----- Fast alien bullet -----
SPAWN_FBOMB
                JSR RANDOM
                ANDA #7
                STA TMPC

                LDA #2
                STA TMPR
FINDF           LDA TMPR
                ASLA
                ASLA
                ASLA
                ADDA TMPC
                LDX #ALIVE
                LEAX A,X
                TST ,X
                BNE FOUNDF
                DEC TMPR
                BPL FINDF
                RTS

FOUNDF          LDA TMPR
                ASLA
                ADDA ETOP
                STA FBOMBROW
                LDA TMPC
                ASLA
                ADDA ELEFT
                STA FBOMBCOL
                LDA #1
                STA FBOMB_ACTIVE
                LDA #FBOMBDIV_MAX
                STA FBOMBDIV
                RTS

UPDATEFBOMB
                LDA FBOMB_ACTIVE
                BEQ UFB_DONE

                DEC FBOMBDIV
                BNE UFB_DONE
                LDA #FBOMBDIV_MAX
                STA FBOMBDIV

                LDA FBOMBROW
                LDB FBOMBCOL
                JSR SCRADDR
                LDA ,X
                CMPA #BULLETCH
                BNE UFB_ADV
                LDA #$20
                STA ,X

UFB_ADV         LDA FBOMBROW
                CMPA #14
                BHS UFB_BLOCKED
                INCA
                STA FBOMBROW
                CMPA #14
                BEQ UFB_HIT_ROW14

                LDB FBOMBCOL
                JSR SCRADDR
                LDA ,X
                LDB #1                 ; bomb arrives from above
                JSR BARRHIT
                TSTB
                BEQ UFB_NB
                CMPB #1
                BEQ UFB_BLOCKED       ; barrier eroded, bomb used up
                RTS                    ; lane open: bomb falls through unseen
UFB_NB          CMPA #$20
                BNE UFB_BLOCKED
                LDA #BULLETCH
                STA ,X
UFB_DONE        RTS

UFB_HIT_ROW14
                LDA FBOMBCOL
                SUBA PCOL          ; unsigned delta 0,1 or 2 if shifted
                CMPA #2
                BLO UFB_SHIP_HIT
                BNE UFB_DRAW_MISS
                TST PHALF
                BNE UFB_SHIP_HIT

UFB_DRAW_MISS   LDA FBOMBROW
                LDB FBOMBCOL
                JSR SCRADDR
                LDA ,X
                BRA UFB_NB

UFB_BLOCKED     CLR FBOMB_ACTIVE
                RTS

UFB_SHIP_HIT    CLR FBOMB_ACTIVE
                BSR PLAYERHIT
                RTS

;==========================================================
PLAYERHIT
                JSR ANIMATE_SHIP_EXPLOSION
                DEC LIVES
                BSR SHOWLIVES
                LDA LIVES
                BEQ GAMEOVER
                JMP DRAWPLAYER

RANDOM
                LDA RND
                LDB #137
                MUL
                ADDB #17
                STB RND
                TFR B,A
                LSRA
                LSRA
                LSRA
                RTS

;==========================================================
ADDSCORE
                LDX #SCORE+2
ASLOOP          INC ,X
                LDA ,X
                CMPA #$3A
                BNE ASDONE
                LDA #$30
                STA ,X
                LEAX -1,X
                CMPX #SCORE
                BHS ASLOOP
ASDONE          CMPX #SCORE        ; thousands digit just incremented ...
                BNE ASD1
                CMPA #$31          ; ... to '1' = score reached 1000
                BNE ASD1
                INC LIVES          ; free life
                BSR SHOWLIVES
ASD1            BSR SHOWSCORE
                RTS

SHOWSCORE
                LDX #SCREEN
                LDY #SCORETXT
                JSR PRINT
                LDY #SCORE
                LDB #4
SS1             LDA ,Y+
                STA ,X+
                DECB
                BNE SS1
                RTS

SHOWLIVES
                LDX #SCREEN+25
                LDY #LIVESTXT
                JSR PRINT
                LDA LIVES
                ADDA #$30
                STA ,X
                RTS

;==========================================================
GAMEOVER
                LDD SCORE          ; new best? (ASCII digits compare like numbers)
                CMPD HIDIG
                BLO GO0
                BHI GONEW
                LDD SCORE+2
                CMPD HIDIG+2
                BLS GO0
GONEW           LDD SCORE
                STD HIDIG
                LDD SCORE+2
                STD HIDIG+2
                JSR SHOWHI
GO0             LDX #SCREEN+6*32+11
                LDY #GOTEXT
                JSR PRINT
                LDX #SCREEN+8*32+7
                LDY #PLAYTEXT
                JSR PRINT

GO2             BSR READYN
                LDA KEYS
                BITA #1
                BNE GOYES
                BITA #2
                BEQ GO2
                CLR $E602
                LDX $FFFE
                JMP ,X
GOYES           JMP INITGAME

READYN
                JSR FRAMEWAIT
                PSHS CC
                ORCC #$50
                CLRB
                LDA #$F7
                STA $E600
                LDA #$07
                STA $E602
                LDA $E602
                ANDA #$80
                BNE RY1
                ORB #1
RY1             LDA #$DF
                STA $E600
                LDA #$07
                STA $E602
                LDA $E602
                ANDA #$80
                BNE RY2
                ORB #2
RY2             STB KEYS
                LDA #$07
                STA $E602
                PULS CC,PC


;==========================================================
;----- Barriers -----
; 4 barriers, each 3 x 2 characters (24 x 16 pixels, drawn from BARRTPL).
; Every cell has its own glyph; hits edit that glyph directly in the PCG RAM
; (read back with LDA $2400,X). Glyph codes: barriers 1-3 use $6A-$7B,
; barrier 4 uses $5A-$5F (codes must stay below $80 = inverse video).

; A = screen character  ->  B = $FF if it is not a barrier glyph.
; A and X are preserved.
BARRIDX
                CMPA #$5A
                BLO BI_NO
                CMPA #$60
                BLO BI_LOW
                CMPA #$6A
                BLO BI_NO              ; $60-$69 is the UFO
                CMPA #$7C
                BHS BI_NO
                TFR A,B
                SUBB #$6A
                RTS
BI_LOW          TFR A,B
                SUBB #$48
                RTS
BI_NO           LDB #$FF
                RTS

; X = screen cell, B = row 0-7  ->  A = pixels of that row (scanline 2*row)
GETROW
                PSHS B
                ASLB
                COMB
                STB $E600
                LDA #$03
                STA $E602
                LDA $2400,X
                LDB #$07
                STB $E602
                COMA
                PULS B,PC

PUTROW
                PSHS A,B
                COMA
                ASLB
                COMB
                STB $E600
                PSHS A
                LDA #$03
                STA $E602
                LDA ,S
                STA $2400,X
                DECB
                STB $E600
                STA $2400,X
                LDB #$07
                STB $E602
                PULS A
                PULS A,B,PC

; Rebuild one character immediately after a full frame. FIRQ masked only
; for the bounded upload; PAGE restored before return. No stack writes
; while PAGE is low in the loop.
PCGUPLOAD
                JSR FRAMEWAIT
                PSHS CC
                ORCC #$50
                LDA #$03
                STA $E602
                CLRB
PU1             TFR B,A
                COMA
                STA $E600
                TFR B,A
                LSRA
                LDA A,Y
                COMA
                STA $2400,X
                INCB
                CMPB #16
                BNE PU1
                LDA #$07
                STA $E602
                PULS CC,PC

; A = screen character, X = its screen cell, B = 0 shot from below / 1 from above
; Returns B = 0 if the character is not a barrier (A and X untouched),
;         B = 1 if it hit pixels (and eroded them),
;         B = 2 if the cell's centre lane (pixel columns 3-4, where every shot
;               travels) is already open, so the shot passes through.
BARRHIT
                STB BH_DIR
                JSR BARRIDX
                CMPB #$FF
                BNE BH_YES
                CLRB
                RTS

; Reuse only after an immediately preceding projectile stage contacted a
; barrier on a fresh frame. The direct contact-to-contact path is bounded;
; no third transaction shares the same window. A nested DELAY invalidates it.
BH_YES          PSHS CC
                LDA BHFREE
                BEQ BH_FRESH
                LDA BHSTAGE
                DECA
                CMPA BHPREV
                BNE BH_FRESH
                LDA MON_TICK
                CMPA BHSTAMP
                BNE BH_FRESH
                CLR BHFREE         ; spent: never reuse a third time
                BRA BH_LOCK
BH_FRESH        JSR FRAMEWAIT
                LDA MON_TICK
                STA BHSTAMP
                LDA #1
                STA BHFREE
BH_LOCK         LDA BHSTAGE
                STA BHPREV
                ORCC #$50
                LDB BH_DIR
                BNE BH_DOWN
                LDB #7                 ; from below: lowest pixel in the lane first
BH_UP           JSR GETROW
                BITA #$18
                BNE BH_FOUND
                DECB
                BPL BH_UP
                BRA BH_MISS
BH_DOWN         CLRB                   ; from above: highest pixel first
BH_DN1          JSR GETROW
                BITA #$18
                BNE BH_FOUND
                INCB
                CMPB #8
                BLO BH_DN1
BH_MISS         LDB #2
                PULS CC,PC

BH_FOUND        STB BH_ROW             ; impact row
                JSR RANDOM
                ANDA #3
                LDB #3
                MUL                    ; B = crater shape * 3
                LDY #BITES
                LEAY B,Y
                LDA #3
                STA BH_CNT             ; a crater is 3 rows deep
BH_LP           LDB BH_ROW
                JSR GETROW
                PSHS A
                LDA ,Y+
                COMA                   ; ~crater mask
                ANDA ,S+               ; row & ~mask
                JSR PUTROW
                LDA BH_DIR
                BNE BH_INC
                DEC BH_ROW             ; bullets bite upward ...
                BRA BH_CHK
BH_INC          INC BH_ROW             ; ... bombs bite downward
BH_CHK          LDA BH_ROW
                CMPA #8
                BHS BH_END
                DEC BH_CNT
                BNE BH_LP
BH_END          LDB #1
                PULS CC,PC

; Draw all barriers (fresh glyphs) - called at the start of every wave
DRAWBARRIERS
                CLR BD_IDX
DBLOOP          LDX #BARRCOLS
                LDB BD_IDX
                LDB B,X                ; left column of this barrier, 0 = end
                BEQ DBDONE
                LDA #BARR_ROW
                JSR SCRADDR            ; X = top-left cell of this barrier
                STX BD_CELL
                LDX #BARRBASE
                LDB BD_IDX
                LDA B,X                ; first glyph code of this barrier
                STA BD_CODE
                CLR BD_T
DBCELL          LDX #BARROFS
                LDB BD_T
                LDB B,X                ; cell offset: 0,1,2,32,33,34
                LDX BD_CELL
                ABX                    ; X = this cell's screen address
                LDA BD_CODE
                STA ,X                 ; glyph code on the screen
                LDA #8
                LDB BD_T
                MUL                    ; B = template offset
                LDY #BARRTPL
                LEAY B,Y               ; Y = template rows
                JSR PCGUPLOAD
                INC BD_CODE
                INC BD_T
                LDA BD_T
                CMPA #6
                BNE DBCELL
                INC BD_IDX
                BRA DBLOOP
DBDONE          RTS

BARRCOLS        FCB 4,11,18,25,0       ; left screen column of each barrier
BARRBASE        FCB $6A,$70,$76,$5A    ; first glyph code of each barrier
BARROFS         FCB 0,1,2,32,33,34     ; cell offsets: top L/M/R, bottom L/M/R
BITES           FCB $3C,$7E,$3C        ; four crater shapes, 3 rows each
                FCB $18,$3C,$7E
                FCB $7E,$3C,$18
                FCB $3C,$18,$7E
; Barrier artwork (24 x 16 pixels), 8 rows per cell
BARRTPL         FCB $0F,$1F,$3F,$7F,$FF,$FF,$FF,$FF   ; top-left
                FCB $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF   ; top-middle
                FCB $F0,$F8,$FC,$FE,$FF,$FF,$FF,$FF   ; top-right
                FCB $FF,$FF,$FF,$FF,$FF,$FE,$FC,$FC   ; bottom-left
                FCB $FF,$FF,$FF,$FF,$00,$00,$00,$00   ; bottom-middle (arch)
                FCB $FF,$FF,$FF,$FF,$FF,$7F,$3F,$3F   ; bottom-right


;==========================================================
;----- Load the PCG (character generator RAM) -----
; Two tables, each entry = character code followed by its pixel rows; code 0 ends a table.
;   PCGSPR  - 8 rows, each drawn on 2 scanlines (sprites, 16 scanlines tall)
;   PCGFONT - 7 rows, drawn on scanlines 4-10 (text)
LOADPCG
                LDY #PCGSPR
                CLR TMPCH              ; sprite code offset
                BSR LP1
                LDY #UFODATA
                LDA #5
                STA TMPCH
                BSR LP1
                LDY #PCGFONT
                LDA #$FF
                STA TMPCH              ; negative selects font
LP1             LDA ,Y+
                BEQ LPEND
                TST TMPCH
                BMI LPSTORE
                ADDA TMPCH
LPSTORE
                STA SCREEN             ; video RAM cell 0 holds the character code
                CLR TMPR
LP2             LDA TMPR
                COMA
                STA $E600
                LDA TMPCH
                BPL LPDBL
                LDA TMPR
                SUBA #4
                CMPA #7
                BHS LPZERO
                BRA LPGET
LPDBL           LDA TMPR
                LSRA
LPGET           LDA A,Y
                BRA LPPUT
LPZERO          CLRA
LPPUT           COMA                   ; inverted video: white on black
                LDB #$03
                STB $E602
                STA $E200
                LDB #$07
                STB $E602
                INC TMPR
                LDA TMPR
                CMPA #16
                BNE LP2
                LEAY 8,Y
                TST TMPCH
                BPL LP1
                LEAY -1,Y              ; font entries only have 7 rows
                BRA LP1
LPEND           LDA #$FF
                STA $E600
                RTS


; Fresh completed monitor frame. A preserved. IRQ/FIRQ must be enabled
; for TOCKS to advance. No display bypass and no invented interrupt vector.
FRAMEWAIT
                PSHS A
                LDA MON_TICK
FW1             CMPA MON_TICK
                BEQ FW1
                PULS A,PC

; 2,2,2,3 frame cadence = 22.22 game ticks/sec at native 50Hz.
; Ordinary delays still finish at a fresh frame boundary. MAINDELAY can
; avoid a redundant frame ONLY after a single fresh barrier transaction
; and bounded remaining projectile/explosion/UFO paths (not a shared pair).
; Ship-hit animation delays and wave rebuilds invalidate the token.
; This preserves the safe window for READKEYS at the start of MAIN.
DELAY
                CLR BHFREE         ; nested animation/countdown invalidates window
MAINDELAY
                PSHS A,B
                LDB #2
                INC TICKPHASE
                LDA TICKPHASE
                CMPA #4
                BLO DREADY
                CLR TICKPHASE
                INCB
DREADY          LDA BHFREE
                BEQ DWAIT
                LDA MON_TICK
                CMPA BHSTAMP
                BEQ DCHECK
DWAIT           JSR FRAMEWAIT
DCHECK          LDA MON_TICK
                SUBA TICKBASE
                PSHS B
                CMPA ,S+
                BLO DWAIT
                LDA MON_TICK
                STA TICKBASE
                CLR BHFREE
                PULS A,B,PC


SHOWHI          LDX #SCREEN+14
                LDY #HITXT         ; falls into PRINT
PRINT           LDA ,Y+
                BEQ PRINTDONE
                STA ,X+
                BRA PRINT
PRINTDONE       RTS


SCORETXT        FCC "SCORE "
                FCB 0
LIVESTXT        FCC "LIVES "
                FCB 0
GOTEXT          FCC "GAME OVER"
                FCB 0
PLAYTEXT        FCC "PLAY AGAIN? (Y/N)"
                FCB 0

; Standard ROM, poll Space just after the monitor scan.
INTRO           LDA #5
                STA $E602
                LDX #SCREEN
                JSR CLEARFROM
                LDY #CONTROLS
                LDX #SCREEN+3*32+7
                BSR PRINT
                LDX #SCREEN+6*32+11
                BSR PRINT
                LDX #SCREEN+8*32+11
                BSR PRINT
                LDX #SCREEN+10*32+11
                BSR PRINT
                LDX #SCREEN+13*32+8
                BSR PRINT
                ANDCC #$BF
                LDB #20
IWAIT           JSR FRAMEWAIT
                DECB
                BNE IKEY
                LDX #SCREEN+6*32+11
                LDB #3
IFLASH          LDA ,X
                EORA #$80
                STA ,X
                LEAX 64,X
                DECB
                BNE IFLASH
                LDB #20
IKEY            LDA #$BF
                STA $E600
                LDA #5
                STA $E602
                LDA $E602
                BITA #$10
                BNE IWAIT
                ORCC #$50
                LDA #7
                STA $E602
                RTS
CONTROLS        FCC "SPACE INVADERS II"
                FCB 0
                FCC "A - LEFT"
                FCB 0
                FCC "S - RIGHT"
                FCB 0
                FCC "M - FIRE"
                FCB 0
                FCC "SPACE TO START"
                FCB 0

PCGSPR
                ; Ships
                FCB $01,$00,$01,$03,$03,$7F,$FF,$FF,$FF
                FCB $02,$00,$00,$80,$80,$FC,$FE,$FE,$FE
                FCB $03,$00,$00,$00,$00,$07,$0F,$0F,$0F
                FCB $04,$00,$10,$38,$38,$FF,$FF,$FF,$FF
                FCB $05,$00,$00,$00,$00,$C0,$E0,$E0,$E0
                ; Explosions
                FCB $06,$00,$44,$22,$10,$80,$10,$22,$44
                FCB $07,$00,$22,$44,$08,$01,$08,$44,$22
                ; Player explosion - Frame 1 (first screenshot)
                FCB $08,$02,$00,$02,$12,$01,$45,$1F,$3F
                FCB $09,$00,$10,$A0,$00,$B0,$A8,$E4,$F5
                ; Player explosion - Frame 2 (second screenshot)
                FCB $0A,$10,$82,$10,$02,$4B,$21,$1F,$37
                FCB $0B,$04,$19,$C0,$02,$31,$C4,$F0,$F2
                ; Aliens
                FCB $10,$01,$03,$07,$0D,$0F,$02,$05,$0A
                FCB $11,$80,$C0,$E0,$B0,$F0,$40,$A0,$50
                FCB $12,$01,$03,$07,$0D,$0F,$05,$08,$04
                FCB $13,$80,$C0,$E0,$B0,$F0,$A0,$10,$20
                FCB $14,$08,$04,$0F,$1B,$3F,$2F,$28,$06
                FCB $15,$20,$40,$E0,$B0,$F8,$E8,$28,$C0
                FCB $16,$08,$24,$2F,$3B,$3F,$1F,$08,$10
                FCB $17,$20,$48,$E8,$B8,$F8,$F0,$20,$10
                FCB $18,$03,$1F,$3F,$39,$3F,$06,$0D,$30
                FCB $19,$C0,$F8,$FC,$9C,$FC,$60,$B0,$0C
                FCB $1A,$03,$1F,$3F,$39,$3F,$0E,$19,$0C
                FCB $1B,$C0,$F8,$FC,$9C,$FC,$70,$98,$30
                ; Player bullet
                FCB $1C,$00,$00,$80,$80,$80,$80,$00,$00
                ; Slow bomb
                FCB $1D,$00,$08,$10,$08,$10,$08,$10,$08
                ; Player bullet half-step
                FCB $1F,$00,$00,$08,$08,$08,$08,$00,$00
UFODATA         ; same five bitmaps for both animation banks
                FCB $60,$00,$07,$1F,$3F,$6D,$FF,$39,$10
                FCB $61,$00,$E0,$F8,$FC,$AE,$FF,$9C,$08
                ; UFO Frame 0 (Half-shifted)
                FCB $62,$00,$00,$01,$03,$06,$0F,$03,$01
                FCB $63,$00,$7E,$FF,$FF,$DB,$FF,$99,$00
                FCB $64,$00,$00,$80,$C0,$60,$F0,$C0,$80
                FCB 0

PCGFONT
                ; Blank space character
                FCB $20,$00,$00,$00,$00,$00,$00,$00
                ; Font
                FCB $30,$38,$44,$4C,$54,$64,$44,$38
                FCB $31,$10,$30,$10,$10,$10,$10,$38
                FCB $32,$38,$44,$04,$08,$10,$20,$7C
                FCB $33,$38,$44,$04,$18,$04,$44,$38
                FCB $34,$08,$18,$28,$48,$7C,$08,$08
                FCB $35,$7C,$40,$78,$04,$04,$44,$38
                FCB $36,$18,$20,$40,$78,$44,$44,$38
                FCB $37,$7C,$04,$08,$10,$20,$20,$20
                FCB $38,$38,$44,$44,$38,$44,$44,$38
                FCB $39,$38,$44,$44,$3C,$04,$08,$30
                FCB $41,$38,$44,$44,$7C,$44,$44,$44
                FCB $43,$38,$44,$40,$40,$40,$44,$38
                FCB $45,$7C,$40,$40,$78,$40,$40,$7C
                FCB $47,$38,$44,$40,$5C,$44,$44,$38
                FCB $48,$44,$44,$44,$7C,$44,$44,$44
                FCB $49,$38,$10,$10,$10,$10,$10,$38
                FCB $4C,$40,$40,$40,$40,$40,$40,$7C
                FCB $4D,$44,$6C,$54,$54,$44,$44,$44
                FCB $4E,$44,$64,$54,$4C,$44,$44,$44
                FCB $4F,$38,$44,$44,$44,$44,$44,$38
                FCB $50,$78,$44,$44,$78,$40,$40,$40
                FCB $52,$78,$44,$44,$78,$50,$48,$44
                FCB $53,$3C,$40,$40,$38,$04,$04,$78
                FCB $56,$44,$44,$44,$44,$44,$28,$10
                FCB $59,$44,$44,$28,$10,$10,$10,$10
                FCB $28,$08,$10,$20,$20,$20,$10,$08
                FCB $29,$20,$10,$08,$08,$08,$10,$20
                FCB $2F,$04,$04,$08,$10,$20,$40,$40
                FCB $3F,$38,$44,$04,$08,$10,$00,$10
                FCB 0

                END
