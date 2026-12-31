; Defender P15DK v1.22.1 - expanded Aamber Pegasus, Motorola 6809
; Derived from the P15DK Integrated source.
; Resident menu data shares the ROM-free load image with packed renderer
; tables. The title is redrawn from permanent assets on every visit.
; The 350-tick timer starts when a completed page is visible.
; LWASM 4.26: lwasm --6809 --format=raw --output=defender_v1.22.1.bin defender_v1.22.1.asm
;
; MEMORY AND LIFETIMES
; $5000-$BD64 raw load image; entry $5000 jumps to $50BB.
; $50xx direct page and cold key menu. Some code, strings and operands
; share RAM with gameplay state after the title has been released.
; S starts at $BBFF. Display and falling-human helpers occupy $BB90-$BBD2.
; $BDC2 monitor TOCKS, $BDF8 monitor scan-line count.
; $BE00-$BFFF live video RAM. $E600/$E602 shared PIA ports.
; $669B resident title renderer with immutable compressed title assets.
; $8D12 is the ground-span dispatch table; $91AB is also used as a font
; source and can share storage with later gameplay assets.
;
; CONTROL FLOW
; entry -> boot -> cold title and input -> normal frame loop at $5120.
; FLIGHT, projectile and actor updates precede the render commit. Menu
; routines manage native key mapping, title display and the high scores.
; Code modifies several operands in RAM.
; Fixed-address blocks use the original layout because the game reuses
; code as scratch RAM and modifies operands in place. Address comments
; identify the recovery baseline unless a block is marked relocated.
;
; SOURCE PROVENANCE
; Recovery combines the Mac P15b source labels, the original native
; FIRQ/menu patches, the partial Mac DK annotation and direct control-flow
; analysis of HS_LEFT2. Address comments refer to the assembled image.
; loc_/sub_ names identify recovered control points without an original
; name. Some historical labels were retained based on exact byte spans.
; FCB/ZMB regions include real graphics, tables and scratch initializers
; as well as retained fragments whose role or reachability is unresolved.
; See DEFENDER_DEVELOPMENT.md for verification and limits.

        ORG     $5000
        SETDP   $50
MON_TOCKS EQU $BDC2
MON_LINES EQU $BDF8
VIDEO_RAM EQU $BE00
PIA_PORT_A EQU $E600
PIA_PORT_B EQU $E602


; The preserved disk image starts with a jump over direct-page state and cold menu assets.
entry:
        JMP    >boot                       ; $5000
        FCB     $00,$00,$64,$00,$00 ; $5003

; Menu font codes for PUSH ESC TO EXIT. $FF terminates a text stream.
text_push_escape:
        FCB     $3A,$3F,$3D,$32,$20,$2F,$3D,$2D,$20,$3E,$39,$20 ; $5008
        FCB     $2F,$42,$33,$3E,$FF,$FF,$35,$10 ; $5014
        JMP    >loc_BA70                   ; $501C
        FCB     $BE,$83 ; $501F

sub_5021:
        JSR    >wait_monitor_tick                   ; $5021
        JMP    >scan_key_matrix            ; $5024

HITS:
        FCB     $00 ; $5027

LASX:
        FCB     $00 ; $5028

LASEND:
        FCB     $00 ; $5029

LASY:
        FCB     $00 ; $502A

XP:
        FCB     $A0 ; $502B

OLDXP:
        FCB     $A0 ; $502C

XORIG:
        FCB     $A0 ; $502D

XPHASE:
        FCB     $00 ; $502E

LASTFLIGHT:
        FCB     $00 ; $502F

FLIGHTREM:
        FCB     $00 ; $5030

FLIGHTN:
        FCB     $00 ; $5031

LASTLASROW:
        FCB     $FF ; $5032

PREVY:
        FCB     $00 ; $5033

DENSE:
        FCB     $00 ; $5034

EBOTTOM:
        FCB     $00 ; $5035

ESTEPS:
        FCB     $00 ; $5036

STEPLEFT:
        FCB     $00 ; $5037

ESX:
        FCB     $00 ; $5038

ECLIP:
        FCB     $00 ; $5039

ELISTEND:
        FCB     $00,$00,$FF ; $503A

; Y walks three-byte rule descriptors. X receives the destination or
; text pointer and B receives the rule parameter; the last entry tail calls the drawer.
draw_key_menu_rules:
        LDY    #$5051                      ; $503D

loc_5041:
        LDX    ,Y++                        ; $5041
        LDB    ,Y+                         ; $5043
        TST    ,Y                          ; $5045
        BEQ    loc_504E                    ; $5047
        JSR    >draw_menu_rule             ; $5049
        BRA    loc_5041                    ; $504C

loc_504E:
        JMP    >draw_menu_rule             ; $504E

; Cold key-menu descriptors read by draw_key_menu_rules. Several bytes
; in this low page are reused as game state after the title.
key_menu_rule_table:
        FCB     $50,$08,$17,$50,$21,$0A,$50,$73,$15,$50,$8F,$0F ; $5051
        FCB     $68,$B1,$4E,$8A,$52,$50,$B1,$5E,$3B,$B9,$DD,$B6 ; $505D
        FCB     $50,$3D,$35,$00,$00,$00,$00,$00,$00,$FF ; $5069

; REMAP KEYS is stored in Defender's character codes. Preserve the
; terminator and surrounding workspace, which differs across DK variants.
text_key_menu_heading:
        FCB     $3C,$2F,$37,$2B,$3A,$20,$35,$2F,$43,$3D,$FF,$43 ; $5073
        FCB     $3D,$FF,$3B,$2B,$35,$36,$46,$37,$32,$FF,$00,$FF ; $507F
        FCB     $FF,$00,$00,$A8 ; $508B

loc_508F:
        LDA    ,X                          ; $508F
        EORA   #$20                        ; $5091
        STA    >$5099                      ; $5093
        JMP    >loc_BA70                   ; $5096
        FCB     $00,$00,$3C,$20,$FF,$03,$01,$00,$00,$00,$00,$00 ; $5099
        FCB     $01,$00,$00,$00,$00,$00,$00,$00,$00,$31,$00,$00 ; $50A5
        FCB     $00,$00,$00,$00,$00,$00,$00,$00,$00,$05 ; $50B1

; Real entry at $50BB. Mask interrupts, initialize DP=$50 and S=$BBFF,
; configure the monitor flags and begin with MON_LINES cleared.
boot:
        ORCC   #$50                        ; $50BB
        LDA    #$50                        ; $50BD
        TFR    A,DP                        ; $50BF
        LDS    #$BBFF                      ; $50C1
        LDA    #$FF                        ; $50C5
        STA    >$BDDE                      ; $50C7
        STA    >$BDD6                      ; $50CA
        CLR    >$BDD5                      ; $50CD
        CLR    >$BDE0                      ; $50D0
        LDA    #$00                        ; $50D3
        STA    >MON_LINES                  ; $50D5
        LDA    #$07                        ; $50D8
        STA    >PIA_PORT_B                 ; $50DA
        ANDCC  #$BF                        ; $50DD
        JMP    >loc_6AD5                   ; $50DF

loc_50E2:
        LDD    #$2020                      ; $50E2

loc_50E5:
        STD    ,X++                        ; $50E5
        CMPX   #$C000                      ; $50E7
        BNE    loc_50E5                    ; $50EA
        JMP    >loc_670D                   ; $50EC

loc_50EF:
        JSR    >transition_tick                    ; $50EF
        TFR    U,X                         ; $50F2
        LEAY   <<$8,U                      ; $50F4
        JSR    >ship_upload_synced         ; $50F6
        LEAU   >$0088,U                    ; $50F9
        TFR    U,D                         ; $50FD
        CMPD   #$7DAA                      ; $50FF
        BNE    loc_50EF                    ; $5103
        JSR    >sub_B880                   ; $5105
        JSR    >sub_A0AC                   ; $5108
        CLR    >$B856                      ; $510B
        CLRA                               ; $510E
        STD    >$B857                      ; $510F
        STD    >title_keys                 ; $5112
        CLR    <$0A                        ; $5115
        NOP                                ; $5117
        NOP                                ; $5118
        LDA    >MON_TOCKS                  ; $5119
        SUBA   #$01                        ; $511C
        STA    <$2F                        ; $511E

frame_loop:
; Normal frame-loop entry, reached here after the first-frame scan patch restores the JMP.
        TST    <$A2                        ; $5120
        LBNE   loc_5781                    ; $5122
        LDA    >HNEWPHASE                  ; $5126
        CMPA   #$06                        ; $5129
        BEQ    loc_5137                    ; $512B
        TST    >HEND                       ; $512D
        BEQ    update_controls             ; $5130
        CLR    >HEND                       ; $5132
        BRA    update_controls                    ; $5135

loc_5137:
        CLR    >HEND                       ; $5137
        JSR    >wait_monitor_tick                   ; $513A
        JSR    >sub_A38F                   ; $513D
        BRA    update_controls                    ; $5140

        FCB     $12,$12,$12                ; fixed layout at $5142

update_controls:
        JSR    >scan_with_wave_test       ; $5145
        TST    <$67                        ; $5148
        BEQ    loc_514E                    ; $514A
        CLR    <$07                        ; $514C

loc_514E:
        INC    <$08                        ; $514E
        JSR    >sub_9F69                   ; $5150
        JSR    >sub_6BAF                   ; $5153
        JSR    >sub_B6AD                   ; $5156
        JSR    >sub_7F53                   ; $5159
        JSR    >sub_B34D                   ; $515C
        BRA    loc_5177                    ; $515F

sub_5161:
        TST    >$684D                      ; $5161
        BEQ    loc_5171                    ; $5164
        CLR    >$684D                      ; $5166
        TST    >$68B3                      ; $5169
        BEQ    loc_5171                    ; $516C
        JSR    >sub_6D5A                   ; $516E

loc_5171:
        JMP    >loc_A0C0                   ; $5171
        FCB     $12,$12,$12 ; $5174

loc_5177:
        JSR    >sub_54F7                   ; $5177
        JSR    >BPREP                      ; $517A
        CLRA                               ; $517D
        LDB    <$07                        ; $517E
        BITB   #$10                        ; $5180
        BEQ    ANIMREADY                   ; $5182
        LDA    <$08                        ; $5184
        ANDA   #$03                        ; $5186
        INCA                               ; $5188

ANIMREADY:
        LDB    <$06                        ; $5189
        BEQ    ANIMFACE                    ; $518B
        ADDA   #$05                        ; $518D

ANIMFACE:
        ASLA                               ; $518F
        ASLA                               ; $5190
        ASLA                               ; $5191
        ADDA   <$2E                        ; $5192
        LDB    #$18                        ; $5194
        MUL                                ; $5196
        LDX    #$6FB2                      ; $5197
        LEAX   D,X                         ; $519A
        TST    <$67                        ; $519C
        BEQ    loc_51A3                    ; $519E
        LDX    #$77DA                      ; $51A0

loc_51A3:
        JSR    >PREPARE                    ; $51A3
        JSR    >sub_B3AC                   ; $51A6
        JSR    >sub_8ECA                   ; $51A9
        LDX    #$7732                      ; $51AC
        STX    <$12                        ; $51AF
        LDA    <$05                        ; $51B1
        ANDA   #$F0                        ; $51B3
        LDB    #$02                        ; $51B5
        MUL                                ; $51B7
        ADDD   #$BE00                      ; $51B8
        TFR    D,X                         ; $51BB
        LDB    <$2D                        ; $51BD
        LSRB                               ; $51BF
        LSRB                               ; $51C0
        LSRB                               ; $51C1
        ABX                                ; $51C2
        STX    <$0C                        ; $51C3
        JSR    >sub_56BF                   ; $51C5
        JSR    >sub_8C0D                   ; $51C8
        JSR    >sub_B417                   ; $51CB
        JSR    >sub_AA2C                   ; $51CE
        JSR    >sub_9F1D                   ; $51D1
        LDX    <$10                        ; $51D4
        LDY    <$12                        ; $51D6
        TST    <$78                        ; $51D9
        BNE    loc_51E2                    ; $51DB
        JSR    >sub_9E2B                   ; $51DD
        BRA    loc_51E5                    ; $51E0

loc_51E2:
        JSR    >UPLOADSHIP                 ; $51E2

loc_51E5:
        JSR    >sub_9E74                   ; $51E5
        NEG    <$00                        ; $51E8
        NEG    <$00                        ; $51EA
        NEG    <$00                        ; $51EC
        CLR    <$AF                        ; $51EE
        TST    <$AD                        ; $51F0
        BNE    loc_523A                    ; $51F2

EXSHIPDONE:
        LDA    <$34                        ; $51F4
        TST    <$78                        ; $51F6
        BEQ    EXUPPERGUARD                ; $51F8
        ADDA   #$10                        ; $51FA
        BCC    EXOLDGUARD                  ; $51FC
        LDA    #$FF                        ; $51FE
        BRA    EXOLDGUARD                  ; $5200

EXUPPERGUARD:
        SUBA   #$24                        ; $5202
        BCC    EXOLDGUARD                  ; $5204
        CLRA                               ; $5206

EXOLDGUARD:
        TST    <$7A                        ; $5207
        BEQ    L1GUARD                     ; $5209
        ADDA   #$24                        ; $520B
        BCC    L1GUARD                     ; $520D
        LDA    #$FF                        ; $520F

L1GUARD:
        TST    <$7A                        ; $5211
        BNE    L2GUARD                     ; $5213
        TST    <$5E                        ; $5215
        BEQ    P8DNOEXTRA                  ; $5217

L2GUARD:
        PSHS   A                           ; $5219
        TST    <$7A                        ; $521B
        BEQ    L2NOTLOW                    ; $521D
        TST    <$78                        ; $521F
        BEQ    L2NOTLOW                    ; $5221
        PULS   A                           ; $5223
        BRA    loc_523A                    ; $5225

L2NOTLOW:
        PULS   A                           ; $5227
        CMPA   #$40                        ; $5229
        BCC    loc_523A                    ; $522B

P8DNOEXTRA:
        CMPA   #$4C                        ; $522D
        BCC    loc_523A                    ; $522F
        LDD    <$3A                        ; $5231
        SUBD   #$8A52                      ; $5233
        CMPB   #$1B                        ; $5236
        BCS    loc_523F                    ; $5238

loc_523A:
        JSR    >wait_monitor_tick                   ; $523A
        INC    <$AF                        ; $523D

loc_523F:
        JSR    >sub_6B9B                   ; $523F
        JSR    >UPLOADLASER2               ; $5242
        JSR    >sub_56C8                   ; $5245
        BRA    sprite_commit_call           ; 3 cycles, keep marker Z
        NOP

sprite_commit_call:
        JSR    >sub_5AF7                  ; $524B
        JSR    >sub_5161                   ; $524E

; Writable JMP operand at $5252. Cold startup points it to
; first_frame_enable_scan, which restores the normal $5120 target.
main_loop_jump:
        JMP    >frame_loop                   ; $5251
main_loop_target EQU main_loop_jump+1

loc_5254:
        LDA    <$36                        ; $5254
        LBEQ   UWDONE                      ; $5256
        STA    <$37                        ; $525A

loc_525C:
        JSR    >sub_8A49                   ; $525C
        TST    <$46                        ; $525F
        BEQ    loc_5265                    ; $5261
        DEC    <$46                        ; $5263

loc_5265:
        CLRA                               ; $5265
        LDB    <$2B                        ; $5266
        ADDD   <$03                        ; $5268
        STD    <$AA                        ; $526A
        CLR    <$40                        ; $526C
        NOP                                ; $526E
        LDU    #$898C                      ; $526F

loc_5272:
        LDA    <<$4,U                      ; $5272
        BEQ    loc_52A9                    ; $5274
        CMPA   #$01                        ; $5276
        BEQ    loc_527E                    ; $5278
        CMPA   #$07                        ; $527A
        BNE    loc_5283                    ; $527C

loc_527E:
        JSR    >sub_87B8                   ; $527E
        BRA    loc_52A9                    ; $5281

loc_5283:
        JMP    >loc_6F26                   ; $5283

loc_5286:
        ANDA   #$07                        ; $5286
        CMPD   #$0003                      ; $5288
        BLS    loc_52A3                    ; $528C
        CMPD   #$07FD                      ; $528E
        BCC    loc_52A3                    ; $5292
        LDB    <<$4,U                      ; $5294
        DECB                               ; $5296
        CMPB   #$05                        ; $5297
        BEQ    loc_529D                    ; $5299
        LDB    #$03                        ; $529B

loc_529D:
        BITA   #$04                        ; $529D
        BEQ    loc_52A2                    ; $529F
        NEGB                               ; $52A1

loc_52A2:
        SEX                                ; $52A2

loc_52A3:
        ADDD   ,U                          ; $52A3
        ANDA   #$07                        ; $52A5
        STD    ,U                          ; $52A7

loc_52A9:
        LEAU   <<$5,U                      ; $52A9
        CMPU   #$89BE                      ; $52AB
        BNE    loc_5272                    ; $52AF
        BRA    loc_52C0                    ; $52B1

sub_52B3:
        TFR    B,A                         ; $52B3
        ANDB   #$7F                        ; $52B5
        ADDB   #$40                        ; $52B7
        ASLA                               ; $52B9
        LDA    #$02                        ; $52BA
        BCC    loc_52BF                    ; $52BC
        NEGA                               ; $52BE

loc_52BF:
        RTS                                ; $52BF

loc_52C0:
        DEC    <$37                        ; $52C0
        LBNE   loc_525C                    ; $52C2

UWDONE:
        RTS                                ; $52C6

; Translate a world-space object into a visible screen location and set
; the associated projection state before rendering.
PROJECT:
        SUBD   <$03                        ; $52C7
        ANDA   #$07                        ; $52C9
        BEQ    PROJVISIBLE                 ; $52CB
        CMPA   #$07                        ; $52CD
        BNE    PROJOFF                     ; $52CF
        CMPB   #$F8                        ; $52D1
        BCS    PROJOFF                     ; $52D3
        LDA    #$01                        ; $52D5
        BRA    PROJSET                     ; $52D7

PROJVISIBLE:
        CLRA                               ; $52D9
        CMPB   #$F8                        ; $52DA
        BCS    PROJSET                     ; $52DC
        LDA    #$02                        ; $52DE

PROJSET:
        STA    <$39                        ; $52E0
        STB    <$38                        ; $52E2
        ANDCC  #$FE                        ; $52E4
        RTS                                ; $52E6

PROJOFF:
        ORCC   #$01                        ; $52E7
        RTS                                ; $52E9

; Update the first player laser slot. A second slot has its own state
; and follows the parallel LASSTEP2 path.
LASSTEP:
        CLR    <$65                        ; $52EA
        TST    <$5E                        ; $52EC
        BEQ    LSDONE                      ; $52EE
        LDA    <$36                        ; $52F0
        ADDA   <$5E                        ; $52F2
        CMPA   #$09                        ; $52F4
        BCC    LSEXPIRE                    ; $52F6
        STA    <$5E                        ; $52F8
        LDA    <$36                        ; $52FA
        LDB    #$20                        ; $52FC
        MUL                                ; $52FE
        STB    <$65                        ; $52FF
        TST    <$5F                        ; $5301
        BNE    LSADV                       ; $5303
        COMA                               ; $5305
        COMB                               ; $5306
        ADDD   #$0001                      ; $5307

LSADV:
        ADDD   <$60                        ; $530A
        ANDA   #$07                        ; $530C
        STD    <$60                        ; $530E
        RTS                                ; $5310

LSEXPIRE:
        CLR    <$5E                        ; $5311
        RTS                                ; $5313

LSNEW:
        LDA    <$06                        ; $5314
        STA    <$5F                        ; $5316
        LDB    <$2B                        ; $5318
        TSTA                               ; $531A
        BEQ    LSLEFT                      ; $531B
        ADDB   #$0E                        ; $531D
        ANDB   #$F8                        ; $531F
        ADDB   #$08                        ; $5321
        BRA    LSSTORE                     ; $5323

LSLEFT:
        ANDB   #$F8                        ; $5325
        SUBB   #$28                        ; $5327

LSSTORE:
        CLRA                               ; $5329
        ADDD   <$03                        ; $532A
        ANDA   #$07                        ; $532C
        STD    <$60                        ; $532E
        LDA    <$05                        ; $5330
        ADDA   #$04                        ; $5332
        STA    <$2A                        ; $5334
        LDA    #$01                        ; $5336
        STA    <$5E                        ; $5338

LSDONE:
        RTS                                ; $533A

LASSTEP2:
        CLR    <$81                        ; $533B
        TST    <$7A                        ; $533D
        BEQ    LSDONE2                     ; $533F
        LDA    <$36                        ; $5341
        ADDA   <$7A                        ; $5343
        CMPA   #$09                        ; $5345
        BCC    LSEXPIRE2                   ; $5347
        STA    <$7A                        ; $5349
        LDA    <$36                        ; $534B
        LDB    #$20                        ; $534D
        MUL                                ; $534F
        STB    <$81                        ; $5350
        TST    <$7B                        ; $5352
        BNE    LSADV2                      ; $5354
        COMA                               ; $5356
        COMB                               ; $5357
        ADDD   #$0001                      ; $5358

LSADV2:
        ADDD   <$7C                        ; $535B
        ANDA   #$07                        ; $535D
        STD    <$7C                        ; $535F
        RTS                                ; $5361

LSEXPIRE2:
        CLR    <$7A                        ; $5362
        RTS                                ; $5364

LSNEW2:
        LDA    <$06                        ; $5365
        STA    <$7B                        ; $5367
        LDB    <$2B                        ; $5369
        TSTA                               ; $536B
        BEQ    LSLEFT2                     ; $536C
        ADDB   #$0E                        ; $536E
        ANDB   #$F8                        ; $5370
        ADDB   #$08                        ; $5372
        BRA    LSSTORE2                    ; $5374

LSLEFT2:
        ANDB   #$F8                        ; $5376
        SUBB   #$28                        ; $5378

LSSTORE2:
        CLRA                               ; $537A
        ADDD   <$03                        ; $537B
        ANDA   #$07                        ; $537D
        STD    <$7C                        ; $537F
        LDA    <$05                        ; $5381
        ADDA   #$04                        ; $5383
        STA    <$85                        ; $5385
        LDA    #$01                        ; $5387
        STA    <$7A                        ; $5389

LSDONE2:
        RTS                                ; $538B

LASPAIR:
        JSR    >LASSTEP                    ; $538C
        JSR    >LASSTEP2                   ; $538F
        LDA    <$89                        ; $5392
        SUBA   <$36                        ; $5394
        BCC    LPSTORE                     ; $5396
        CLRA                               ; $5398

LPSTORE:
        STA    <$89                        ; $5399
        BNE    LPEND                       ; $539B
        LDA    <$07                        ; $539D
        BITA   #$20                        ; $539F
        BEQ    LPEND                       ; $53A1
        TST    <$5E                        ; $53A3
        BEQ    loc_53B0                    ; $53A5
        TST    <$7A                        ; $53A7
        BNE    LPEND                       ; $53A9
        JSR    >LSNEW2                     ; $53AB
        BRA    LPSTART                     ; $53AE

loc_53B0:
        JSR    >LSNEW                      ; $53B0

LPSTART:
        LDA    #$03                        ; $53B3
        STA    <$89                        ; $53B5

LPEND:
        RTS                                ; $53B7

; Compute the visible character-column range for the first laser.
LASERRANGE:
        TST    <$5E                        ; $53B8
        BEQ    LRNOT                       ; $53BA
        LDD    <$60                        ; $53BC
        SUBD   <$03                        ; $53BE
        ANDA   #$07                        ; $53C0
        BEQ    LRPOS                       ; $53C2
        CMPA   #$07                        ; $53C4
        BNE    LROFF                       ; $53C6
        CMPB   #$E0                        ; $53C8
        BCS    LROFF                       ; $53CA
        LSRB                               ; $53CC
        LSRB                               ; $53CD
        LSRB                               ; $53CE
        ORB    #$E0                        ; $53CF
        BRA    LRCOL                       ; $53D1

LRPOS:
        LSRB                               ; $53D3
        LSRB                               ; $53D4
        LSRB                               ; $53D5

LRCOL:
        STB    <$28                        ; $53D6
        ADDB   #$05                        ; $53D8
        STB    <$29                        ; $53DA
        LDD    <$60                        ; $53DC
        SUBD   <$03                        ; $53DE
        ANDB   #$07                        ; $53E0
        STB    <$64                        ; $53E2
        LDD    <$60                        ; $53E4
        SUBB   <$64                        ; $53E6
        BCC    LRALIGN                     ; $53E8
        DECA                               ; $53EA

LRALIGN:
        ANDA   #$07                        ; $53EB
        STD    <$62                        ; $53ED
        LDA    #$2F                        ; $53EF
        STA    <$66                        ; $53F1
        LDB    <$65                        ; $53F3
        CMPB   #$20                        ; $53F5
        BLS    LRSWEEPDONE                 ; $53F7
        SUBB   #$20                        ; $53F9
        ADDB   #$2F                        ; $53FB
        STB    <$66                        ; $53FD
        TST    <$5F                        ; $53FF
        BEQ    LRSWEEPDONE                 ; $5401
        SUBB   #$2F                        ; $5403
        CLRA                               ; $5405
        COMA                               ; $5406
        COMB                               ; $5407
        ADDD   #$0001                      ; $5408
        ADDD   <$62                        ; $540B
        ANDA   #$07                        ; $540D
        STD    <$62                        ; $540F

LRSWEEPDONE:
        LDA    <$2A                        ; $5411
        ANDA   #$F0                        ; $5413
        LDB    #$02                        ; $5415
        MUL                                ; $5417
        ADDD   #$BE00                      ; $5418
        TFR    D,X                         ; $541B
        LDB    <$28                        ; $541D
        LEAX   B,X                         ; $541F
        STX    <$0E                        ; $5421

LRNOT:
        RTS                                ; $5423

LROFF:
        CLR    <$5E                        ; $5424
        RTS                                ; $5426

LASERRANGE2:
        TST    <$7A                        ; $5427
        BEQ    LRNOT2                      ; $5429
        LDD    <$7C                        ; $542B
        SUBD   <$03                        ; $542D
        ANDA   #$07                        ; $542F
        BEQ    LRPOS2                      ; $5431
        CMPA   #$07                        ; $5433
        BNE    LROFF2                      ; $5435
        CMPB   #$E0                        ; $5437
        BCS    LROFF2                      ; $5439
        LSRB                               ; $543B
        LSRB                               ; $543C
        LSRB                               ; $543D
        ORB    #$E0                        ; $543E
        BRA    LRCOL2                      ; $5440

LRPOS2:
        LSRB                               ; $5442
        LSRB                               ; $5443
        LSRB                               ; $5444

LRCOL2:
        STB    <$83                        ; $5445
        ADDB   #$05                        ; $5447
        STB    <$84                        ; $5449
        LDD    <$7C                        ; $544B
        SUBD   <$03                        ; $544D
        ANDB   #$07                        ; $544F
        STB    <$80                        ; $5451
        LDD    <$7C                        ; $5453
        SUBB   <$80                        ; $5455
        BCC    LRALIGN2                    ; $5457
        DECA                               ; $5459

LRALIGN2:
        ANDA   #$07                        ; $545A
        STD    <$7E                        ; $545C
        LDA    #$2F                        ; $545E
        STA    <$82                        ; $5460
        LDB    <$81                        ; $5462
        CMPB   #$20                        ; $5464
        BLS    LRSWEEPDONE2                ; $5466
        SUBB   #$20                        ; $5468
        ADDB   #$2F                        ; $546A
        STB    <$82                        ; $546C
        TST    <$7B                        ; $546E
        BEQ    LRSWEEPDONE2                ; $5470
        SUBB   #$2F                        ; $5472
        CLRA                               ; $5474
        COMA                               ; $5475
        COMB                               ; $5476
        ADDD   #$0001                      ; $5477
        ADDD   <$7E                        ; $547A
        ANDA   #$07                        ; $547C
        STD    <$7E                        ; $547E

LRSWEEPDONE2:
        LDA    <$85                        ; $5480
        ANDA   #$F0                        ; $5482
        LDB    #$02                        ; $5484
        MUL                                ; $5486
        ADDD   #$BE00                      ; $5487
        TFR    D,X                         ; $548A
        LDB    <$83                        ; $548C
        LEAX   B,X                         ; $548E
        STX    <$86                        ; $5490

LRNOT2:
        RTS                                ; $5492

LROFF2:
        CLR    <$7A                        ; $5493
        RTS                                ; $5495

; Check actor contact against the current shot before updating draw state.
ACTORHIT:
        JSR    >sub_8B35                   ; $5496
        TST    <$5E                        ; $5499
        BEQ    loc_54B3                    ; $549B
        LDA    <$2A                        ; $549D
        JSR    >sub_86DA                   ; $549F
        BCC    loc_54B3                    ; $54A2
        LDD    ,U                          ; $54A4
        SUBD   <$62                        ; $54A6
        ADDD   #$0007                      ; $54A8
        ANDA   #$07                        ; $54AB
        BNE    loc_54B3                    ; $54AD
        CMPB   <$66                        ; $54AF
        BCS    loc_54D3                    ; $54B1

loc_54B3:
        TST    <$7A                        ; $54B3
        BEQ    loc_54F4                    ; $54B5
        LDA    <$85                        ; $54B7
        JSR    >sub_86DA                   ; $54B9
        BCC    loc_54F4                    ; $54BC
        LDD    ,U                          ; $54BE
        SUBD   <$7E                        ; $54C0
        ADDD   #$0007                      ; $54C2
        ANDA   #$07                        ; $54C5
        BNE    loc_54F4                    ; $54C7
        CMPB   <$82                        ; $54C9
        BCC    loc_54F4                    ; $54CB
        BRA    loc_54D3                    ; $54CD
        FCB     $D1,$82,$24,$21 ; $54CF

loc_54D3:
        JSR    >sub_5565                   ; $54D3

loc_54D6:
        PSHS   B                           ; $54D6
        INC    <$27                        ; $54D8
        DECB                               ; $54DA
        ASLB                               ; $54DB
        LDX    #$B5EB                      ; $54DC
        LDD    B,X                         ; $54DF
        ADDD   <$A0                        ; $54E1
        STD    <$A0                        ; $54E3
        PULS   B                           ; $54E5
        CMPB   #$04                        ; $54E7
        BNE    loc_54EE                    ; $54E9
        JSR    >sub_B5F7                   ; $54EB

loc_54EE:
        CLRA                               ; $54EE
        RTS                                ; $54EF
        FCB     $B5,$F7,$4F,$39 ; $54F0

loc_54F4:
        LDA    #$01                        ; $54F4
        RTS                                ; $54F6

sub_54F7:
        CLR    <$AC                        ; $54F7
        CLR    <$AD                        ; $54F9
        CLR    <$58                        ; $54FB
        JSR    >LASERRANGE                 ; $54FD
        JSR    >LASERRANGE2                ; $5500
        JSR    >sub_6CE1                   ; $5503
        LDA    <$09                        ; $5506
        EORA   #$01                        ; $5508
        STA    <$09                        ; $550A
        LDB    #$08                        ; $550C
        MUL                                ; $550E
        LDX    #$5D8A                      ; $550F
        LEAX   D,X                         ; $5512
        STX    <$10                        ; $5514
        LDB    <$09                        ; $5516
        ASLB                               ; $5518
        ASLB                               ; $5519
        LDX    #$7FCA                      ; $551A
        ABX                                ; $551D
        STX    <$23                        ; $551E
        LDY    #$8A52                      ; $5520
        LDU    #$898C                      ; $5524
        LDA    <<$4,U                      ; $5527
        LBEQ   loc_5605                    ; $5529
        LDD    ,U                          ; $552D
        JSR    >PROJECT                    ; $552F
        LBCS   loc_5605                    ; $5532
        LDA    <<$4,U                      ; $5536
        CMPA   #$07                        ; $5538
        BEQ    loc_555D                    ; $553A
        JSR    >ACTORHIT                   ; $553C
        LDA    <<$4,U                      ; $553F
        LBEQ   loc_5605                    ; $5541
        CMPA   #$07                        ; $5545
        BEQ    loc_555D                    ; $5547
        CMPA   #$02                        ; $5549
        BEQ    loc_5559                    ; $554B
        CLRA                               ; $554D
        LDB    <<$2,U                      ; $554E
        ANDB   #$F0                        ; $5550
        CMPB   #$30                        ; $5552
        BNE    loc_555F                    ; $5554
        INCA                               ; $5556
        BRA    loc_555F                    ; $5557

loc_5559:
        LDA    #$03                        ; $5559
        BRA    loc_555F                    ; $555B

loc_555D:
        LDA    #$02                        ; $555D

loc_555F:
        JSR    >queue_primary_actor_aligned ; $555F
        JMP    >loc_5605                   ; $5562

sub_5565:
        JSR    >sub_9090                   ; $5565

sub_5568:
        LDB    <<$4,U                      ; $5568
        PSHS   B                           ; $556A
        JSR    >sub_88B0                   ; $556C
        PULS   B,PC                        ; $556F

loc_5571:
        JSR    >sub_5568                   ; $5571
        JMP    >loc_54D6                   ; $5574
        FCB     $7B,$16,$00,$8A ; $5577

sub_557B:
        INC    <$58                        ; $557B
        STA    <$44                        ; $557D
        LDA    <<$3,U                      ; $557F
        ANDA   #$0F                        ; $5581
        STA    <$35                        ; $5583
        LDX    #$7FD2                      ; $5585
        LDB    <$44                        ; $5588
        BEQ    loc_559D                    ; $558A
        LDX    #$7FDA                      ; $558C
        CMPB   #$01                        ; $558F
        BEQ    loc_559D                    ; $5591
        LDX    #$7FE2                      ; $5593
        CMPB   #$02                        ; $5596
        BEQ    loc_559D                    ; $5598
        LDX    #$7FEA                      ; $559A

loc_559D:
        LDB    <$38                        ; $559D
        ANDB   #$06                        ; $559F
        LDX    B,X                         ; $55A1
        LDB    #$0F                        ; $55A3
        SUBB   <$35                        ; $55A5
        ASLB                               ; $55A7
        ABX                                ; $55A8
        STX    <$25                        ; $55A9
        LDA    <<$3,U                      ; $55AB
        CMPA   #$C0                        ; $55AD
        BCC    loc_55B5                    ; $55AF
        INC    <$AC                        ; $55B1
        BRA    loc_55D1                    ; $55B3

loc_55B5:
        PSHS   U,Y                         ; $55B5
        JSR    >sub_B249                   ; $55B7
        LDY    <$25                        ; $55BA
        LDX    <$23                        ; $55BD
        JSR    >wait_monitor_tick                   ; $55BF
        JSR    >P7LOWER                    ; $55C2
        BCS    loc_55CC                    ; $55C5
        JSR    >sub_5748                   ; $55C7
        BRA    loc_55CF                    ; $55CA

loc_55CC:
        JSR    >sub_5807                   ; $55CC

loc_55CF:
        PULS   Y,U                         ; $55CF

loc_55D1:
        JSR    >ACTORADDR                  ; $55D1
        PSHS   Y                           ; $55D4
        LDY    <$23                        ; $55D6
        LDA    ,Y                          ; $55D9
        PULS   Y                           ; $55DB
        JSR    >PAIRLIST                   ; $55DD
        JSR    >P7LOWER                    ; $55E0
        BCC    loc_5604                    ; $55E3
        LEAX   <$20,X                      ; $55E5
        CMPX   #$C000                      ; $55E8
        BCC    loc_5604                    ; $55EB
        CMPX   #$BFC0                      ; $55ED
        BCS    P9DRAWLOW                   ; $55F0
        LDA    <$44                        ; $55F2
        CMPA   #$04                        ; $55F4
        BCC    loc_5604                    ; $55F6

P9DRAWLOW:
        PSHS   Y                           ; $55F8
        LDY    <$23                        ; $55FA
        LDA    <<$2,Y                      ; $55FD
        PULS   Y                           ; $55FF
        JSR    >PAIRLIST                   ; $5601

loc_5604:
        RTS                                ; $5604

loc_5605:
        LDU    #$8991                      ; $5605

loc_5608:
        TST    <<$4,U                      ; $5608
        BEQ    loc_5638                    ; $560A
        LDD    ,U                          ; $560C
        JSR    >PROJECT                    ; $560E
        BCS    loc_5638                    ; $5611
        LDD    ,U                          ; $5613
        PSHS   D                           ; $5615
        SUBD   <$03                        ; $5617
        ANDB   #$F8                        ; $5619
        ADDD   <$03                        ; $561B
        ANDA   #$07                        ; $561D
        STD    ,U                          ; $561F
        LDA    <$38                        ; $5621
        ANDA   #$F8                        ; $5623
        STA    <$38                        ; $5625
        JSR    >sub_9028                   ; $5627
        PULS   D                           ; $562A
        STD    ,U                          ; $562C
        TST    <<$4,U                      ; $562E
        BEQ    loc_5638                    ; $5630
        JSR    >ACTORADDR                  ; $5632
        JSR    >sub_9032                   ; $5635

loc_5638:
        LEAU   <<$5,U                      ; $5638
        CMPU   #$89BE                      ; $563A
        BNE    loc_5608                    ; $563E
        JMP    >loc_6E37                   ; $5640
        FCB     $12,$12 ; $5643

loc_5645:
        JSR    >sub_90A8                   ; $5645
        LDY    <$3A                        ; $5648
        STY    <$3A                        ; $564B
        TFR    Y,D                         ; $564E
        SUBD   #$8A52                      ; $5650
        LDA    <$0A                        ; $5653
        ASLA                               ; $5655
        ADDA   <$0A                        ; $5656
        BCS    loc_5662                    ; $5658
        PSHS   B                           ; $565A
        ADDA   ,S                          ; $565C
        PULS   B                           ; $565E
        BCC    loc_5664                    ; $5660

loc_5662:
        LDA    #$FF                        ; $5662

loc_5664:
        STA    <$34                        ; $5664
        LDD    <$4C                        ; $5666
        SUBD   #$91AB                      ; $5668
        ADDB   <$54                        ; $566B
        ADDB   <$34                        ; $566D
        BCC    EXDENSEOK                   ; $566F
        LDB    #$FF                        ; $5671

EXDENSEOK:
        STB    <$34                        ; $5673
        RTS                                ; $5675

; Calculate an actor's screen destination for rendering and clipping.
ACTORADDR:
        LDA    <<$3,U                      ; $5676
        ANDA   #$F0                        ; $5678
        LDB    #$02                        ; $567A
        MUL                                ; $567C
        ADDD   #$BE00                      ; $567D
        TFR    D,X                         ; $5680
        LDB    <$38                        ; $5682
        TST    <$39                        ; $5684
        BEQ    AACOL                       ; $5686
        CMPB   #$F8                        ; $5688
        BCS    AACOL                       ; $568A
        LDA    <$39                        ; $568C
        CMPA   #$01                        ; $568E
        BEQ    AADONE                      ; $5690

AACOL:
        LSRB                               ; $5692
        LSRB                               ; $5693
        LSRB                               ; $5694
        ABX                                ; $5695

AADONE:
        RTS                                ; $5696

PAIRLIST:
        PSHS   A                           ; $5697
        LDA    <$39                        ; $5699
        CMPA   #$01                        ; $569B
        PULS   A                           ; $569D
        BEQ    loc_56B9                    ; $569F
        JSR    >loc_57FB                   ; $56A1
        NOP                                ; $56A4
        PSHS   A                           ; $56A5
        LDA    <$39                        ; $56A7
        CMPA   #$02                        ; $56A9
        PULS   A                           ; $56AB
        BEQ    loc_56B8                    ; $56AD
        LEAX   <<$1,X                      ; $56AF
        INCA                               ; $56B1
        JSR    >loc_57FB                   ; $56B2
        NOP                                ; $56B5
        LEAX   <<-$1,X                     ; $56B6

loc_56B8:
        RTS                                ; $56B8

loc_56B9:
        INCA                               ; $56B9
        JSR    >loc_57FB                   ; $56BA
        NOP                                ; $56BD
        RTS                                ; $56BE

sub_56BF:
        JMP    >loc_6F55                   ; $56BF
position_wave_tens:
        LSRA
        LSRA
        LSRA
        JMP    >wave_row_in_position

sub_56C8:
        LDA    <$3D                        ; $56C8
        CMPA   <$3C                        ; $56CA
        BEQ    loc_5747                    ; $56CC
        STA    <$3C                        ; $56CE
        LDY    #$89DA                      ; $56D0
        JSR    >sub_9F0F                   ; $56D4
        NOP                                ; $56D7
        ORCC   #$50                        ; $56D8
        LDD    #$606C                      ; $56DA
        STD    >$BE38                      ; $56DD
        LDA    #$03                        ; $56E0
        JMP    >loc_5736                   ; $56E2

sub_56E5:
        PSHS   X,CC
        LDA    #$FD
upload_marker_row:
        STA    >PIA_PORT_A
        LDX    ,Y++
        STX    >$E238
        DECA
        CMPA   #$F5
        BNE    upload_marker_row
        PULS   X,CC
        LDD    -2,Y
        RTS

; Update the two resident wave digit glyphs before the normal HUD upload.
draw_wave_badge:
        LDA    <$9F
        CMPA   #99
        BLS    wave_decimal
        CLRA
wave_decimal:
        CLRB
wave_tens:
        CMPA   #10
        BCS    wave_digits
        SUBA   #10
        INCB
        BRA    wave_tens
wave_digits:
        PSHS   A
        TFR    B,A
        LDY    #$A925
        LBSR   write_wave_digit
        PULS   A
        LEAY   <-39,Y
        LBSR   write_wave_digit
        JMP    >loc_A8BE
; Five nonzero three-pixel rows, followed by a zero fill bit.
small_wave_digits:
        FDB    $F6DE,$592E,$E7CE,$E79E,$B792
        FDB    $F39E,$F3DE,$E492,$F7DE,$F79E
        ZMB    $5736-*

loc_5736:
        STA    >PIA_PORT_B                 ; $5736
        JSR    >sub_56E5                   ; $5739
        JMP    >loc_576E                   ; $573C

loc_573F:
        JSR    >sub_9FF0                   ; $573F
        PULS   X                           ; $5742
        JMP    >loc_6AD5                   ; $5744

loc_5747:
        RTS                                ; $5747

sub_5748:
        ORCC   #$50                        ; $5748
        LDD    ,X                          ; $574A
        STD    >$BE38                      ; $574C
        LDA    #$03                        ; $574F
        STA    >PIA_PORT_B                 ; $5751
        LDA    #$FF                        ; $5754
        STA    >PIA_PORT_A                 ; $5756
        LDD    ,Y++                        ; $5759
        STD    >$E238                      ; $575B
        LDA    #$FE                        ; $575E
        STA    >PIA_PORT_A                 ; $5760
        LDD    ,Y++                        ; $5763
        STD    >$E238                      ; $5765
        JSR    >sub_56E5                   ; $5768
        JMP    >loc_57B8                   ; $576B

loc_576E:
        LDA    #$07                        ; $576E
        STA    >PIA_PORT_B                 ; $5770
        LDA    #$FF                        ; $5773
        STA    >PIA_PORT_A                 ; $5775
        JSR    >hud_resting_cells         ; $5778
        STD    >$BE38                      ; $577B
        ANDCC  #$BF                        ; $577E
        RTS                                ; $5780

loc_5781:
        JMP    >loc_6713                   ; $5781

sub_5784:
        CLRB                               ; $5784

loc_5785:
        LDX    #$5D52                      ; $5785
        LDA    B,X                         ; $5788
        BMI    loc_579C                    ; $578A
        LDX    #$7DAA                      ; $578C
        CMPA   B,X                         ; $578F
        BEQ    loc_579C                    ; $5791
        STA    B,X                         ; $5793
        PSHS   B                           ; $5795
        JSR    >sub_AC3B                   ; $5797
        PULS   B                           ; $579A

loc_579C:
        INCB                               ; $579C
        CMPB   #$08                        ; $579D
        BNE    loc_5785                    ; $579F
        LDU    #$AEF2                      ; $57A1
        RTS                                ; $57A4
        STX    <$69                        ; $57A5

loc_57A7:
        LDA    ,Y+                         ; $57A7
        STA    ,X+                         ; $57A9
        DECB                               ; $57AB
        BNE    loc_57A7                    ; $57AC
        RTS                                ; $57AE

loc_57AF:
        LDD    #$FFFF                      ; $57AF
        STD    >$68AF                      ; $57B2
        JMP    >loc_90B7                   ; $57B5

loc_57B8:
        LDA    #$F5                        ; $57B8

loc_57BA:
        STA    >PIA_PORT_A                 ; $57BA
        PSHS   A                           ; $57BD
        LDD    ,Y++                        ; $57BF
        STD    >$E238                      ; $57C1
        PULS   A                           ; $57C4
        DECA                               ; $57C6
        CMPA   #$EF                        ; $57C7
        BNE    loc_57BA                    ; $57C9
        JMP    >loc_576E                   ; $57CB

loc_57CE:
        LDX    #$8A52                      ; $57CE

loc_57D1:
        CMPX   <$3A                        ; $57D1
        BCC    loc_57E2                    ; $57D3
        CMPA   <<$2,X                      ; $57D5
        BEQ    loc_57DD                    ; $57D7
        LEAX   <<$3,X                      ; $57D9
        BRA    loc_57D1                    ; $57DB

loc_57DD:
        LDX    ,X                          ; $57DD
        JMP    >precommit_alien_glyph     ; $57DF

loc_57E2:
        LDX    #$BE40                      ; $57E2
        JMP    >loc_7FBA                   ; $57E5

loc_57E8:
        TST    <$67                        ; $57E8
        BNE    loc_57EF                    ; $57EA
        CLR    >$5D62                      ; $57EC

loc_57EF:
        JMP    >FLIGHT                     ; $57EF
; The native radar upload uses a single batch during game setup.
wait_radar_batch:
        TST    >MON_LINES
        BEQ    radar_batch_ready
        JMP    >wait_monitor_tick
radar_batch_ready:
        RTS

loc_57FB:
        CMPY   #$8AA0                      ; $57FB
        BCC    loc_5805                    ; $57FF
        STX    ,Y++                        ; $5801
        STA    ,Y+                         ; $5803

loc_5805:
        RTS                                ; $5805
        FCB     $12 ; $5806

sub_5807:
        ORCC   #$50                        ; $5807
        LDD    ,X++                        ; $5809
        STD    >$BE38                      ; $580B
        LDD    ,X                          ; $580E
        STD    >$BE3A                      ; $5810
        LDA    #$03                        ; $5813
        STA    >PIA_PORT_B                 ; $5815
; Keep the line selector in A and preserve X once for the full transfer.
        PSHS   X
        LDA    #$FF
upload_turn_scanline:
        STA    >PIA_PORT_A
        LDX    ,Y++
        STX    >$E238
        LDX    <$1E,Y
        STX    >$E23A
        DECA
        CMPA   #$EF
        BNE    upload_turn_scanline
        PULS   X
        JMP    >loc_5918
        IFNE   *-$5834
        ERROR  turn_upload_layout
        ENDC

loc_5834:
        LDA    #$CE                        ; $5834
        STA    >$50EC                      ; $5836
        LDD    #$77D2                      ; $5839
        STD    >$50ED                      ; $583C
        LDU    #$B8AE                      ; $583F

loc_5842:
        LDX    ,U++                        ; $5842
        CMPX   #$0000                      ; $5844
        BEQ    loc_5854                    ; $5847
        LDY    ,U++                        ; $5849

loc_584C:
        CLR    ,X+                         ; $584C
        LEAY   <<-$1,Y                     ; $584E
        BNE    loc_584C                    ; $5850
        BRA    loc_5842                    ; $5852

loc_5854:
        JMP    >loc_6AD5                   ; $5854

sub_5857:
        TST    <<-$4,X                     ; $5857
        BEQ    loc_58BC                    ; $5859
        TST    <$40                        ; $585B
        LBEQ   loc_6F0D                    ; $585D
        PSHS   A                           ; $5861
        LDU    #$898C                      ; $5863

loc_5866:
        LDA    <<$4,U                      ; $5866
        CMPA   #$07                        ; $5868
        BEQ    loc_5878                    ; $586A
        CMPA   #$01                        ; $586C
        BNE    loc_58AF                    ; $586E
        LDA    <<$2,U                      ; $5870
        ANDA   #$F0                        ; $5872
        CMPA   #$30                        ; $5874
        BNE    loc_58AF                    ; $5876

loc_5878:
        LDA    ,S                          ; $5878
        JSR    >sub_86DA                   ; $587A
        LDB    <<$4,U                      ; $587D
        DECB                               ; $587F
        BNE    loc_5884                    ; $5880
        SUBA   #$07                        ; $5882

loc_5884:
        CMPA   #$08                        ; $5884
        BCC    loc_58AF                    ; $5886
        LDD    ,U                          ; $5888
        ADDD   #$0002                      ; $588A
        SUBD   ,X                          ; $588D
        ANDA   #$07                        ; $588F
        BNE    loc_58AF                    ; $5891
        CMPB   <<$4,X                      ; $5893
        BCC    loc_58AF                    ; $5895
        CLR    <<-$4,X                     ; $5897
        JSR    >sub_9090                   ; $5899
        JSR    >sub_6C81                   ; $589C
        LDA    <<$4,U                      ; $589F
        CMPA   #$07                        ; $58A1
        BEQ    loc_58AB                    ; $58A3
        LDA    #$02                        ; $58A5
        STA    <<$2,U                      ; $58A7
        BRA    loc_58AD                    ; $58A9

loc_58AB:
        CLR    <<$4,U                      ; $58AB

loc_58AD:
        PULS   A,PC                        ; $58AD

loc_58AF:
        LEAU   <<$5,U                      ; $58AF
        CMPU   #$89BE                      ; $58B1
        BNE    loc_5866                    ; $58B5
        PULS   A                           ; $58B7
        JMP    >loc_6F0D                   ; $58B9

loc_58BC:
        RTS                                ; $58BC

loc_58BD:
        LDA    >$6C73                      ; $58BD
        BEQ    loc_58F8                    ; $58C0
        DEC    >$6C73                      ; $58C2
        LDA    >$6C72                      ; $58C5
        ANDA   #$F0                        ; $58C8
        LDB    #$02                        ; $58CA
        MUL                                ; $58CC
        ADDD   #$BE00                      ; $58CD
        TFR    D,X                         ; $58D0
        LDD    >$6C70                      ; $58D2
        SUBD   <$03                        ; $58D5
        ANDA   #$07                        ; $58D7
        BNE    loc_58F8                    ; $58D9
        LSRB                               ; $58DB
        LSRB                               ; $58DC
        LSRB                               ; $58DD
        ABX                                ; $58DE
        CMPX   #$BE40                      ; $58DF
        BCS    loc_58F8                    ; $58E2
        LDA    ,X                          ; $58E4
        CMPA   #$20                        ; $58E6
        BNE    loc_58F8                    ; $58E8
        CMPU   #$5D52                      ; $58EA
        BCC    loc_58F8                    ; $58EE
        LDA    #$32                        ; $58F0
        SUBA   >$6C73                      ; $58F2
        JSR    >sub_8742                   ; $58F5

loc_58F8:
        JMP    >loc_684F                   ; $58F8

loc_58FB:
        LDA    #$09                        ; $58FB
        STA    >loc_68B1                   ; $58FD

loc_5900:
        LDB    ,U+                         ; $5900
        LDX    #$5DB2                      ; $5902
        ABX                                ; $5905
        ABX                                ; $5906
        ABX                                ; $5907
        ABX                                ; $5908
        LDD    ,X                          ; $5909
        STD    ,Y++                        ; $590B
        LDD    <<$2,X                      ; $590D
        STD    ,Y++                        ; $590F
        DEC    >loc_68B1                   ; $5911
        BNE    loc_5900                    ; $5914
        RTS                                ; $5916
        FCB     $12 ; $5917

loc_5918:
        LDA    #$07                        ; $5918
        STA    >PIA_PORT_B                 ; $591A
        LDA    #$FF                        ; $591D
        STA    >PIA_PORT_A                 ; $591F
        JSR    >hud_resting_cells         ; $5922
        STD    >$BE38                      ; $5925
        STD    >$BE3A                      ; $5928
        ANDCC  #$BF                        ; $592B
        RTS                                ; $592D

; Prepare the render pass and its working lists before sprite uploads.
PREPARE:
        TST    <$76                        ; $592E
        BNE    clear_entire_laser_shadow                    ; $5930
        LDA    <$33                        ; $5932
        CMPA   #$C0                        ; $5934
        BCS    loc_5980                    ; $5936

clear_entire_laser_shadow:
        CLR    <$76
        LDU    #$77D2
        LDD    #$FFFF

clear_laser_pairs:
        STD    ,--U
        STD    ,--U
        CMPU   #$7732
        BHI    clear_laser_pairs
        BRA    P8CLEARLAS
        ZMB    $594E-*

draw_platform_rows:
        CMPU   #$5D4E                      ; $594E
        BHI    loc_597B                    ; $5952
        LDD    ,X                          ; $5954
        CMPD   #$2020                      ; $5956
        BNE    loc_5961                    ; $595A
        LDD    >$6847                      ; $595C
        STD    ,X                          ; $595F

loc_5961:
        STX    ,U++                        ; $5961
        LEAX   <<$1,X                      ; $5963

loc_5965:
        STX    ,U++                        ; $5965
        LEAX   <<-$1,X                     ; $5967
        DEC    ,S                          ; $5969
        BEQ    loc_597B                    ; $596B
        TFR    X,D                         ; $596D
        BITB   #$20                        ; $596F
        BEQ    loc_5976                    ; $5971
        LEAX   <$40,X                      ; $5973

loc_5976:
        LEAX   <-$1F,X                     ; $5976
        BRA    draw_platform_rows                    ; $5979

loc_597B:
        LEAS   <<$1,S                      ; $597B
        JMP    >loc_689A                   ; $597D

loc_5980:
        LDA    <$33                        ; $5980
        ANDA   #$0F                        ; $5982
        STA    <$1B                        ; $5984
        LDB    #$0A                        ; $5986
        MUL                                ; $5988
        LDU    #$7732                      ; $5989
        LEAU   D,U                         ; $598C
        LDA    #$06                        ; $598E
        STA    <$1C                        ; $5990
        LDD    #$FFFF                      ; $5992

P6CLEAR:
        STD    ,U                          ; $5995
        STD    <<$2,U                      ; $5997
        INC    <$1B                        ; $5999
        LDA    <$1B                        ; $599B
        CMPA   #$10                        ; $599D
        BNE    P6CADV                      ; $599F
        LDU    #$7736                      ; $59A1
        BRA    P6CNEXT                     ; $59A4

P6CADV:
        LEAU   <<$A,U                      ; $59A6

P6CNEXT:
        LDA    #$FF                        ; $59A8
        DEC    <$1C                        ; $59AA
        BNE    P6CLEAR                     ; $59AC

P8CLEARLAS:
        LDA    <$05                        ; $59AE
        STA    <$33                        ; $59B0
        LDA    <$05                        ; $59B2
        ANDA   #$0F                        ; $59B4
        STA    <$1B                        ; $59B6
        LDB    #$0A                        ; $59B8
        MUL                                ; $59BA
        LDU    #$7732                      ; $59BB
        LEAU   D,U                         ; $59BE
        LDA    #$06                        ; $59C0
        STA    <$1C                        ; $59C2

PREPROW:
        LDD    ,X++                        ; $59C4
        STD    ,U                          ; $59C6
        LDD    ,X++                        ; $59C8
        STD    <<$2,U                      ; $59CA
        INC    <$1B                        ; $59CC
        LDA    <$1B                        ; $59CE
        CMPA   #$10                        ; $59D0
        BNE    loc_59D9                    ; $59D2
        LDU    #$7736                      ; $59D4
        BRA    loc_59DB                    ; $59D7

loc_59D9:
        LEAU   <<$A,U                      ; $59D9

loc_59DB:
        DEC    <$1C                        ; $59DB
        BNE    PREPROW                     ; $59DD
        RTS                                ; $59DF

; Native PIA scan. The action bit mask is stored in direct-page byte $07.
; Menu assignment can update the embedded scanner operands during play.
scan_play_keys:
        ORCC   #$50                        ; $59E0
        CLRB                               ; $59E2
first_bindable_row:
        LDA    #$DF                        ; $59E3
        STA    >PIA_PORT_A                 ; $59E5
        LDA    #$0F                        ; $59E8
        STA    >PIA_PORT_B                 ; $59EA
        LDA    >PIA_PORT_B                 ; $59ED
        BITA   #$20                        ; $59F0
        BNE    K2                          ; $59F2
        ORB    #$04                        ; $59F4

K2:
        LDA    #$BF                        ; $59F6
        STA    >PIA_PORT_A                 ; $59F8
        LDA    #$0F                        ; $59FB
        STA    >PIA_PORT_B                 ; $59FD
        LDA    >PIA_PORT_B                 ; $5A00
        BITA   #$20                        ; $5A03
        BNE    K3                          ; $5A05
        ORB    #$08                        ; $5A07

K3:
        LDA    #$FD                        ; $5A09
        STA    >PIA_PORT_A                 ; $5A0B
        LDA    #$07                        ; $5A0E
        STA    >PIA_PORT_B                 ; $5A10
        LDA    >PIA_PORT_B                 ; $5A13
        BITA   #$40                        ; $5A16
        BNE    K0                          ; $5A18
        ORB    #$11                        ; $5A1A

K0:
        LDA    #$FE                        ; $5A1C
        STA    >PIA_PORT_A                 ; $5A1E
        LDA    #$07                        ; $5A21
        STA    >PIA_PORT_B                 ; $5A23
        LDA    >PIA_PORT_B                 ; $5A26
        BITA   #$40                        ; $5A29
        BNE    loc_5A2F                    ; $5A2B
        ORB    #$12                        ; $5A2D

loc_5A2F:
        LDA    #$BF                        ; $5A2F
        STA    >PIA_PORT_A                 ; $5A31
        LDA    #$07                        ; $5A34
        STA    >PIA_PORT_B                 ; $5A36
        LDA    >PIA_PORT_B                 ; $5A39
        BITA   #$10                        ; $5A3C
        BNE    K4                          ; $5A3E
        ORB    #$20                        ; $5A40

K4:
        LDA    #$DF                        ; $5A42
        STA    >PIA_PORT_A                 ; $5A44
        LDA    #$07                        ; $5A47
        STA    >PIA_PORT_B                 ; $5A49
        LDA    >PIA_PORT_B                 ; $5A4C
        BITA   #$20                        ; $5A4F
        BNE    K5                          ; $5A51
        ORB    #$40                        ; $5A53

K5:
        LDA    #$F7                        ; $5A55
        STA    >PIA_PORT_A                 ; $5A57
        LDA    #$07                        ; $5A5A
        STA    >PIA_PORT_B                 ; $5A5C
        LDA    >PIA_PORT_B                 ; $5A5F
        BITA   #$40                        ; $5A62
        BNE    K6                          ; $5A64
        ORB    #$80                        ; $5A66

K6:
        STB    <$07                        ; $5A68
        LDA    #$0F                        ; $5A6A
        STA    >PIA_PORT_B                 ; $5A6C
        LDA    #$EF                        ; $5A6F
        STA    >PIA_PORT_A                 ; $5A71
        LDA    >PIA_PORT_B                 ; $5A74
        COMA
        ASLA                               ; carry = key 3, negative = key 2
        JMP    >loc_5D64                   ; $5A79

wait_monitor_tick:
; Shared monitor frame wait. Synchronizes callers through the monitor tick.
        PSHS   A,CC                        ; $5A7C
        LDA    >MON_TOCKS                  ; $5A7E
        TST    <$B1                        ; $5A81
        BEQ    loc_5A93                    ; $5A83
        PSHS   U,Y,X,D                     ; $5A85
        STA    >$A37C                      ; $5A87
        LDA    #$01                        ; $5A8A
        STA    <$B9                        ; $5A8C
        JSR    >sub_A34B                   ; $5A8E
        PULS   D,X,Y,U                     ; $5A91

loc_5A93:
        CMPA   >MON_TOCKS                  ; $5A93
        BEQ    loc_5A93                    ; $5A96
        PULS   CC,A,PC                     ; $5A98
        FCB     $83 ; $5A9A

sub_5A9B:
        JSR    >sub_9F0F                   ; $5A9B
ship_upload_synced:
        ORCC   #$50                        ; $5A9E
        PSHS   U                           ; $5AA0
        LDD    ,X++                        ; $5AA2
        STD    >$BE38                      ; $5AA4
        LDD    ,X++                        ; $5AA7
        STD    >$BE3A                      ; $5AA9
        LDD    ,X++                        ; $5AAC
        STD    >$BE3C                      ; $5AAE
        LDD    ,X++                        ; $5AB1
        STD    >$BE3E                      ; $5AB3
        LDA    #$03                        ; $5AB6
        STA    >PIA_PORT_B                 ; $5AB8
        LDU    #$E238                      ; $5ABB
        LDA    #$10                        ; $5ABE
        STA    <$1C                        ; $5AC0

loc_5AC2:
        LDA    <$1C                        ; $5AC2
        ADDA   #$EF                        ; $5AC4
        STA    >PIA_PORT_A                 ; $5AC6
        LDD    ,Y                          ; $5AC9
        STD    ,U                          ; $5ACB
        LDD    <<$2,Y                      ; $5ACD
        STD    <<$2,U                      ; $5ACF
        LDD    <<$4,Y                      ; $5AD1
        STD    <<$4,U                      ; $5AD3
        LDD    <<$6,Y                      ; $5AD5
        STD    <<$6,U                      ; $5AD7
        LEAY   <<$8,Y                      ; $5AD9
        DEC    <$1C                        ; $5ADB
        BEQ    loc_5AEA                    ; $5ADD
        LDA    <$1C                        ; $5ADF
        CMPA   #$08                        ; $5AE1
        BNE    loc_5AC2                    ; $5AE3
        JSR    >sub_9F3E                   ; $5AE5
        BRA    loc_5AC2                    ; $5AE8

loc_5AEA:
        JMP    >loc_876F                   ; $5AEA

; Draw a native key-menu rule into the active screen layout.
draw_menu_rule:
        CLR    ,X+                         ; $5AED
        DECB                               ; $5AEF
        BNE    draw_menu_rule              ; $5AF0
        RTS                                ; $5AF2
; Visible actors arm this one-shot commit hook.
sprite_commit_stub:
        JMP    >sync_sprite_commit
        ZMB    $5AF7-*

sub_5AF7:
        JMP    >loc_6B14                   ; $5AF7
        FCB     $12 ; $5AFA

loc_5AFB:
        LDU    #$5CC6                      ; $5AFB
        LDA    #$20                        ; $5AFE

; Remove the previous dynamic draw marks before writing the new positions.
ERASE:
        BITB   #$01                        ; $5B00
        BEQ    ERASEPAIR                   ; $5B02
        LDX    ,U++                        ; $5B04
        STA    ,X                          ; $5B06

ERASEPAIR:
        BITB   #$02                        ; $5B08
        BEQ    ERASE4SET                   ; $5B0A
        LDX    ,U++                        ; $5B0C
        STA    ,X                          ; $5B0E
        LDX    ,U++                        ; $5B10
        STA    ,X                          ; $5B12

ERASE4SET:
        ANDB   #$FC                        ; $5B14
        BEQ    loc_5B2C                    ; $5B16

ERASE4:
        LDX    ,U++                        ; $5B18
        STA    ,X                          ; $5B1A
        LDX    ,U++                        ; $5B1C
        STA    ,X                          ; $5B1E
        LDX    ,U++                        ; $5B20
        STA    ,X                          ; $5B22
        LDX    ,U++                        ; $5B24
        STA    ,X                          ; $5B26
        SUBB   #$04                        ; $5B28
        BNE    ERASE4                      ; $5B2A

loc_5B2C:
        JSR    >sync_initial_terrain       ; $5B2C
        LDY    #$BFA0                      ; $5B2F

loc_5B35:
        PULU   D,X                         ; $5B35
        STD    ,Y++                        ; $5B37
        STX    ,Y++                        ; $5B39
        PULU   D,X                         ; $5B3B
        STD    ,Y++                        ; $5B3D
        STX    ,Y++                        ; $5B3F
        CMPY   #$BFE0                      ; $5B41
        BNE    loc_5B35                    ; $5B45
        JMP    >loc_6AFC                   ; $5B47
; The first playfield commit starts promptly after a monitor tick.
sync_initial_terrain:
        TST    >MON_LINES
        BNE    commit_terrain
        JSR    >transition_tick
commit_terrain:
        JMP    >sub_5784
        ZMB    $5B54-*

loc_5B54:
        LDU    #$508F                      ; $5B54
        LDY    #$89BE                      ; $5B57
        CLR    <$9C                        ; $5B5B

loc_5B5D:
        LDB    <$9C                        ; $5B5D
        LDA    B,U                         ; $5B5F
        ANDA   #$03                        ; $5B61
        BNE    loc_5B9F                    ; $5B63
        BRA    loc_5B75                    ; $5B65

sub_5B67:
        ABX                                ; $5B67
        LDD    ,X                          ; $5B68
        CMPA   #$58                        ; $5B6A
        LBEQ   queue_lander_aligned
        JMP    >arm_alien_commit
        ZMB    $5B75-*

loc_5B75:
        LDD    ,Y                          ; $5B75
        SUBD   <$03                        ; $5B77
        ANDA   #$07                        ; $5B79
        BEQ    loc_5B8C                    ; $5B7B
        CMPA   #$07                        ; $5B7D
        BNE    loc_5B9F                    ; $5B7F
        CMPB   #$F9                        ; $5B81
        BCS    loc_5B9F                    ; $5B83
        LDA    #$6C                        ; $5B85
        STA    >$BFE0                      ; $5B87
        BRA    loc_5B9F                    ; $5B8A

loc_5B8C:
        LSRB                               ; $5B8C
        LSRB                               ; $5B8D
        LSRB                               ; $5B8E
        LDX    #$BFE0                      ; $5B8F
        ABX                                ; $5B92
        LDA    #$60                        ; $5B93
        STA    ,X                          ; $5B95
        CMPB   #$1F                        ; $5B97
        BEQ    loc_5B9F                    ; $5B99
        LDA    #$6C                        ; $5B9B
        STA    <<$1,X                      ; $5B9D

loc_5B9F:
        LEAY   <<$2,Y                      ; $5B9F
        INC    <$9C                        ; $5BA1
        CMPY   #$89D2                      ; $5BA3
        BNE    loc_5B5D                    ; $5BA7
        CLR    <$1B                        ; $5BA9
        BRA    loc_5BAF                    ; $5BAB
        FCB     $12,$12 ; $5BAD

loc_5BAF:
        LDU    #$5CC6                      ; $5BAF
        LDY    #$8A52                      ; $5BB2

loc_5BB6:
        CMPY   <$3A                        ; $5BB6
        BEQ    loc_5BC5                    ; $5BB9
        LDX    ,Y++                        ; $5BBB
        LDA    ,Y+                         ; $5BBD
        JMP    >loc_8907                   ; $5BBF
        FCB     $12 ; $5BC2

loc_5BC3:
        BRA    loc_5BB6                    ; $5BC3

loc_5BC5:
        TST    <$4F                        ; $5BC5
        BEQ    EXLISTDRAW                  ; $5BC7
        LDY    <$50                        ; $5BC9
        LDX    <$48                        ; $5BCC

EXDDRAW:
        LDD    ,Y++                        ; $5BCE
        LEAX   A,X                         ; $5BD0
        LDA    ,X                          ; $5BD2
        CMPA   #$20                        ; $5BD4
        BNE    EXDSKIP14                   ; $5BD6
        STB    ,X                          ; $5BD8
        STX    ,U++                        ; $5BDA

EXDSKIP14:
        CMPY   <$52                        ; $5BDC
        BNE    EXDDRAW                     ; $5BDF
        BRA    loc_5BFC                    ; $5BE1

EXLISTDRAW:
        LDY    #$91AB                      ; $5BE3

; Draw the current explosion list with the resident sprite/PCG path.
EXRENDER:
        CMPY   <$4C                        ; $5BE7
        BEQ    loc_5BFC                    ; $5BEA
        LDX    ,Y++                        ; $5BEC
        LDA    ,Y+                         ; $5BEE
        LDB    ,X                          ; $5BF0
        CMPB   #$20                        ; $5BF2
        BNE    EXRENDER                    ; $5BF4
        STA    ,X                          ; $5BF6
        STX    ,U++                        ; $5BF8
        BRA    EXRENDER                    ; $5BFA

loc_5BFC:
        JMP    >loc_B7CB                   ; $5BFC
        FCB     $12 ; $5BFF

loc_5C00:
        LDX    <$0E                        ; $5C00
        LDY    #$5D76                      ; $5C02
        TST    <$5F                        ; $5C06
        BEQ    LASDRAW                     ; $5C08
        LDY    #$5D7B                      ; $5C0A

; Draw character codes for the first laser. PCG pattern changes are
; handled by the corresponding UPLOADLASER routine.
LASDRAW:
        LDB    <$28                        ; $5C0E

LASDRAWLOOP:
        TSTB                               ; $5C10
        BMI    LASDRAWNEXT                 ; $5C11
        CMPB   #$20                        ; $5C13
        BCC    NOLASER                     ; $5C15
        LDA    ,X                          ; $5C17
        CMPA   #$20                        ; $5C19
        BNE    LASDRAWNEXT                 ; $5C1B
        LDA    ,Y                          ; $5C1D
        STA    ,X                          ; $5C1F
        STX    ,U++                        ; $5C21

LASDRAWNEXT:
        LEAY   <<$1,Y                      ; $5C23
        LEAX   <<$1,X                      ; $5C25
        INCB                               ; $5C27
        CMPB   <$29                        ; $5C28
        BNE    LASDRAWLOOP                 ; $5C2A

NOLASER:
        TST    <$7A                        ; $5C2C
        BEQ    NOLASEREND                  ; $5C2E
        LDX    <$86                        ; $5C30
        LDY    #$5D80                      ; $5C32
        TST    <$7B                        ; $5C36
        BEQ    LASDRAW2                    ; $5C38
        LDY    #$5D85                      ; $5C3A

LASDRAW2:
        LDB    <$83                        ; $5C3E

LASDRAWLOOP2:
        TSTB                               ; $5C40
        BMI    LASDRAWNEXT2                ; $5C41
        CMPB   #$20                        ; $5C43
        BCC    NOLASEREND                  ; $5C45
        LDA    ,X                          ; $5C47
        CMPA   #$20                        ; $5C49
        BNE    LASDRAWNEXT2                ; $5C4B
        LDA    ,Y                          ; $5C4D
        STA    ,X                          ; $5C4F
        STX    ,U++                        ; $5C51

LASDRAWNEXT2:
        LEAY   <<$1,Y                      ; $5C53
        LEAX   <<$1,X                      ; $5C55
        INCB                               ; $5C57
        CMPB   <$84                        ; $5C58
        BNE    LASDRAWLOOP2                ; $5C5A

NOLASEREND:
        LDX    <$73                        ; $5C5C
        BEQ    loc_5C6B                    ; $5C5E
        LDA    ,X                          ; $5C60
        CMPA   #$20                        ; $5C62
        BNE    loc_5C6B                    ; $5C64
        LDA    #$69                        ; $5C66
        JSR    >sub_8BCF                   ; $5C68

loc_5C6B:
        TST    <$67                        ; $5C6B
        BNE    loc_5C9A                    ; $5C6D
        LDX    <$0C                        ; $5C6F
        LDY    <$10                        ; $5C71
        LDB    #$04                        ; $5C74

loc_5C76:
        LDA    ,Y+                         ; $5C76
        STA    ,X                          ; $5C78
        STX    ,U++                        ; $5C7A
        LEAX   <<$1,X                      ; $5C7C
        DECB                               ; $5C7E
        BNE    loc_5C76                    ; $5C7F
        TST    <$78                        ; $5C81
        BEQ    loc_5C9A                    ; $5C83
        LEAX   <$1C,X                      ; $5C85
        CMPX   #$C000                      ; $5C88
        BCC    loc_5C9A                    ; $5C8B
        LDB    #$04                        ; $5C8D

loc_5C8F:
        LDA    ,Y+                         ; $5C8F
        STA    ,X                          ; $5C91
        STX    ,U++                        ; $5C93
        LEAX   <<$1,X                      ; $5C95
        DECB                               ; $5C97
        BNE    loc_5C8F                    ; $5C98

loc_5C9A:
        JMP    >loc_58BD                   ; $5C9A

sub_5C9D:
        LDA    #$0A                        ; $5C9D
        SUBA   <$43                        ; $5C9F
        RTS                                ; $5CA1
        FCB     $12 ; $5CA2

loc_5CA3:
        PSHS   B                           ; $5CA3
        CLRA                               ; $5CA5
        LDB    <$2D                        ; $5CA6
        ADDD   <$03                        ; $5CA8
        ADDD   #$0008                      ; $5CAA
        ANDA   #$07                        ; $5CAD
        STD    <$59                        ; $5CAF
        LDA    <$05                        ; $5CB1
        ADDA   #$03                        ; $5CB3
        STA    <$5C                        ; $5CB5
        LDA    #$0E                        ; $5CB7
        STA    <$46                        ; $5CB9
        PULS   B,PC                        ; $5CBB
        FCB     $12,$12,$12,$12 ; $5CBD

sub_5CC1:
        STA    ,X                          ; $5CC1
        STX    ,U++                        ; $5CC3
        RTS                                ; $5CC5

; Install and draw temporary credit glyphs. These slots and cold helper
; addresses have a different role once the title has been released.
draw_title_byline:
        LDX    #$6902                      ; $5CC6
        LDA    #$FF                        ; $5CC9
        LDB    #$10                        ; $5CCB

loc_5CCD:
        STA    ,X+                         ; $5CCD
        DECB                               ; $5CCF
        BNE    loc_5CCD                    ; $5CD0
        LDY    #$5D00                      ; $5CD2
        LDA    #$62                        ; $5CD6

loc_5CD8:
        PSHS   A                           ; $5CD8
        LDX    #$6907                      ; $5CDA
        LDB    #$09                        ; $5CDD

loc_5CDF:
        LDA    ,Y+                         ; $5CDF
        STA    ,X+                         ; $5CE1
        DECB                               ; $5CE3
        BNE    loc_5CDF                    ; $5CE4
        PULS   A                           ; $5CE6
        PSHS   Y                           ; $5CE8
        LDY    #$6902                      ; $5CEA
        JSR    >sub_5D3F                   ; $5CEE
        PULS   Y                           ; $5CF1
        LDX    #$BECB                      ; $5CF3
        STA    A,X                         ; $5CF6
        INCA                               ; $5CF8
        CMPA   #$68                        ; $5CF9
        BNE    loc_5CD8                    ; $5CFB
        JMP    >resident_byline_text       ; $5CFD
        FCB     $9F,$AF,$AA,$9A,$AA,$AA,$9C,$FE,$F9,$E6,$EA,$EA ; $5D00
        FCB     $E6,$EE,$EE,$EE,$FF,$FF,$EA,$FB,$6A,$AA,$AA,$AA ; $5D0C
        FCB     $AA,$FF,$FF,$FE,$FE,$9E,$AE,$AE,$AE,$9E,$BF,$BF ; $5D18
        FCB     $FF,$FF,$F6,$EA,$EA,$EA,$36,$FF,$FF,$F7,$F7,$A7 ; $5D24
        FCB     $57,$D7,$D7,$E7,$FF,$FF ; $5D30

; Restore the normal title hook operand and prepare to hand off the cold workspace.
restore_title_byline:
        LDX    #$6C65                      ; $5D36
        STX    >title_byline_target                      ; $5D39
        JMP    >install_high_score_overlay ; $5D3C

sub_5D3F:
        PSHS   U,X,D                       ; $5D3F
        LDX    #$BE00                      ; $5D41
        JMP    >loc_7FBA                   ; $5D44

; Load the native menu character set before placing heading, rules and labels.
load_menu_font:
        JSR    >load_wave_font             ; $5D47
        LDA    #$46                        ; $5D4A
        LDY    #$5D53                      ; $5D4C
        JMP    >load_one_glyph             ; $5D50
        FCB     $FF,$FF,$FF,$FF,$11,$75,$75,$11,$D7,$D7,$17,$FF ; $5D53
        FCB     $FF,$FF,$FF,$FF,$00 ; $5D5F

loc_5D64:
        BPL    loc_5D73                    ; $5D64
        JMP    >loc_6C30                   ; $5D66

loc_5D69:
        STB    <$43                        ; $5D69

sub_5D6B:
        LDX    #$508F                      ; $5D6B

loc_5D6E:
        STA    ,X+                         ; $5D6E
        DECB                               ; $5D70
        BNE    loc_5D6E                    ; $5D71

loc_5D73:
        JMP    >loc_6FA9                   ; $5D73

LASARTLEFT:
        FCB     $7D,$7D,$7D,$7E,$7E ; $5D76

LASARTRIGHT:
        FCB     $7E,$7E,$7D,$7D,$7D ; $5D7B

LASARTLEFT2:
        FCB     $6A,$6A,$6A,$6B,$6B ; $5D80

LASARTRIGHT2:
        FCB     $6B,$6B,$6A,$6A,$6A ; $5D85

BANKS:
        FCB     $6D,$6E,$6F,$70,$71,$72,$73,$74,$75,$76,$77,$78 ; $5D8A
        FCB     $79,$7A,$7B,$7C ; $5D96

ENGLYPHS:
        FCB     $58,$59,$5A,$5B,$5C,$5D,$5E,$5F ; $5D9A

sub_5DA2:
        CMPY   #$91F9                      ; $5DA2
        BCC    loc_5DAC                    ; $5DA6
        CMPY   >$5D5C                      ; $5DA8

loc_5DAC:
        RTS                                ; $5DAC
        FCB     $F2,$6B,$32,$6D,$72 ; $5DAD

WORLD0:
        FCB     $20,$04,$0C,$14,$1C,$08,$1C,$31,$20,$20,$20,$20 ; $5DB2
        FCB     $03,$0B,$13,$1B,$24,$2A,$30,$20,$20,$20,$20,$03 ; $5DBE
        FCB     $0B,$13,$1B,$24,$2A,$30,$20,$20,$20,$20,$20,$05 ; $5DCA
        FCB     $0D,$15,$1D,$09,$1D,$32,$20,$20,$20,$00,$08,$10 ; $5DD6
        FCB     $18,$21,$27,$2D,$20,$01,$36,$32,$20,$20,$20,$00 ; $5DE2
        FCB     $08,$10,$18,$21,$27,$2D,$20,$20,$20,$20,$04,$2D ; $5DEE
        FCB     $20,$03,$38,$20,$2E,$20,$20,$20,$02,$0A,$12,$1A ; $5DFA
        FCB     $23,$29,$2F,$20,$02,$37,$20,$20,$38,$20,$20,$20 ; $5E06
        FCB     $20,$01,$09,$11,$19,$22,$28,$2E,$20,$07,$0F,$17 ; $5E12
        FCB     $1F,$26,$2C,$20,$01,$09,$11,$19,$22,$28,$2E,$20 ; $5E1E
        FCB     $33,$2F,$20,$20,$20,$20,$00,$08,$10,$18,$21,$27 ; $5E2A
        FCB     $2D,$20,$20,$20,$0C,$3F,$20,$20,$20,$20,$20,$47 ; $5E36
        FCB     $4D,$51,$51,$57,$3E,$20,$20,$20,$20,$20,$46,$4C ; $5E42
        FCB     $51,$51,$51,$51,$51,$51,$57,$3E,$20,$46,$4C,$51 ; $5E4E
        FCB     $51,$51,$0D,$40,$20,$48,$4E,$51,$54,$3B,$20,$20 ; $5E5A
        FCB     $20,$20,$20,$43,$18,$51,$51,$51,$55,$3C,$20,$48 ; $5E66
        FCB     $4E,$51,$51,$51,$51,$51,$54,$3B,$20,$43,$18,$51 ; $5E72
        FCB     $51,$0C,$3F,$43,$57,$3E,$42,$4A,$50,$51,$0D,$40 ; $5E7E
        FCB     $44,$19,$51,$51,$50,$51,$51,$51,$51,$51,$51,$56 ; $5E8A
        FCB     $3D,$20,$20,$20,$20,$20,$45,$4B,$3D,$20,$49,$4F ; $5E96
        FCB     $42,$4A,$50,$51,$55,$3C,$20,$20,$20,$20,$20,$44 ; $5EA2
        FCB     $19,$51,$51,$53,$3A,$20,$20,$20,$20,$20,$42,$4A ; $5EAE
        FCB     $44,$19,$51,$55,$3C,$20,$20,$20,$20,$20,$44,$19 ; $5EBA
        FCB     $51,$51,$52,$39,$41,$45,$4B,$51,$51,$54,$3B,$20 ; $5EC6
        FCB     $43,$18,$51,$51,$20,$05,$0D,$15,$1D,$09,$1D,$32 ; $5ED2
        FCB     $04,$0C,$14,$1C,$08,$1C,$31,$20,$20,$20,$20,$04 ; $5EDE
        FCB     $0C,$14,$1C,$08,$1C,$31,$20,$20,$20,$20,$20,$06 ; $5EEA
        FCB     $0E,$16,$1E,$25,$2B,$20,$20,$20,$20,$02,$37,$20 ; $5EF6
        FCB     $20,$20,$20,$01,$09,$11,$19,$22,$28,$2E,$20,$20 ; $5F02
        FCB     $20,$20,$05,$2E,$20,$04,$2D,$20,$20,$20,$20,$33 ; $5F0E
        FCB     $2F,$20,$20,$20,$03,$38,$20,$20,$20,$02,$0A,$12 ; $5F1A
        FCB     $1A,$23,$29,$2F,$00,$08,$10,$18,$21,$27,$2D,$20 ; $5F26
        FCB     $34,$30,$20,$20,$20,$20,$01,$09,$11,$19,$22,$28 ; $5F32
        FCB     $0D,$40,$20,$20,$20,$20,$20,$48,$4E,$51,$51,$0C ; $5F3E
        FCB     $3F,$20,$20,$20,$20,$20,$47,$4D,$51,$51,$0C,$3F ; $5F4A
        FCB     $20,$47,$4D,$51,$51,$52,$39,$41,$20,$49,$4F,$51 ; $5F56
        FCB     $19,$51,$51,$51,$56,$3D,$20,$49,$4F,$51,$51,$51 ; $5F62
        FCB     $51,$51,$55,$3C,$20,$44,$19,$51,$51,$0D,$40,$44 ; $5F6E
        FCB     $0C,$3F,$43,$18,$45,$4B,$51,$51,$51,$51,$51,$57 ; $5F7A
        FCB     $3E,$42,$4A,$50,$56,$3D,$20,$20,$20,$20,$20,$45 ; $5F86
        FCB     $4B,$51,$51,$54,$3B,$20,$20,$20,$20,$20,$43,$18 ; $5F92
        FCB     $45,$4B,$51,$56,$51,$51,$53,$3A,$51,$55,$3C,$20 ; $5F9E
        FCB     $20,$06,$0E,$16,$1E,$25,$2B,$20,$05,$0D,$15,$1D ; $5FAA
        FCB     $09,$1D,$32,$20,$20,$20,$20,$07,$0F,$17,$1F,$26 ; $5FB6
        FCB     $2C,$20,$20,$20,$20,$20,$20 ; $5FC2

WORLD6:
        FCB     $02,$0A,$12,$1A,$23,$29,$2F,$20,$20,$20,$20,$33 ; $5FC9
        FCB     $2F,$20,$05,$2E,$20,$20,$20,$20,$34,$30,$20,$20 ; $5FD5
        FCB     $20,$04,$2D,$20,$20,$20,$03,$0B,$13,$1B,$24,$2A ; $5FE1
        FCB     $30,$35,$31,$20,$20,$20,$20,$02,$0A,$12,$1A,$23 ; $5FED
        FCB     $29,$39,$41,$20,$20,$20,$20,$20,$49,$4F,$51,$51 ; $5FF9
        FCB     $0D,$40,$20,$20,$20,$20,$20,$48,$4E,$51,$53,$3A ; $6005
        FCB     $20,$4B,$51,$51,$51,$51,$51,$56,$3D,$20,$45,$4B ; $6011
        FCB     $51,$52,$39,$41,$45,$0D,$40,$44,$19,$46,$4C,$51 ; $601D
        FCB     $51,$51,$51,$51,$0C,$3F,$43,$18,$51,$57,$3E,$20 ; $6029
        FCB     $20,$20,$20,$20,$46,$4C,$51,$51,$55,$46,$4C,$51 ; $6035
        FCB     $57,$51,$56,$3D,$20,$51,$51,$51,$52,$06,$0E,$16 ; $6041
        FCB     $1E,$25,$2B,$20,$20,$20,$20,$34,$30,$20,$33,$2F ; $604D
        FCB     $20,$20,$20,$00,$35,$31,$20,$20,$20,$05,$2E,$20 ; $6059
        FCB     $20,$36,$32,$20,$20,$20,$20,$03,$0B,$13,$1B,$24 ; $6065
        FCB     $2A,$50,$51,$52,$39,$41,$20,$20,$20,$20,$20,$49 ; $6071
        FCB     $4F,$4C,$51,$51,$51,$53,$3A,$20,$46,$39,$41,$45 ; $607D
        FCB     $4B,$47,$4D,$51,$52,$51,$51,$51,$0D,$40,$44,$19 ; $6089
        FCB     $51,$4D,$51,$51,$56,$47,$4D,$51,$0C,$51,$57,$3E ; $6095
        FCB     $20,$51,$51,$51,$53,$07,$0F,$17,$1F,$26,$2C,$20 ; $60A1
        FCB     $20,$20,$00,$35,$31,$20,$34,$30,$20,$20,$20,$01 ; $60AD
        FCB     $36,$32,$20,$20,$20,$37,$20,$20,$20,$20,$20,$04 ; $60B9
        FCB     $0C,$14,$1C,$08,$1C,$20,$42,$4A,$50,$4D,$51,$51 ; $60C5
        FCB     $51,$54,$3B,$20,$47,$3A,$20,$46,$4C,$48,$4E,$51 ; $60D1
        FCB     $53,$4E,$51,$51,$57,$48,$4E,$51,$0D,$51,$0C,$3F ; $60DD
        FCB     $20,$47,$4D,$51,$51,$51,$51,$51,$54,$00,$35,$31 ; $60E9
        FCB     $20,$20,$20,$02,$37,$20,$20,$05,$0D,$15,$1D,$09 ; $60F5
        FCB     $1D,$3B,$20,$47,$4D,$49,$4F,$51,$54,$4F,$51,$51 ; $6101
        FCB     $0C,$49,$4F,$52,$39,$51,$0D,$40,$20,$48,$4E,$51 ; $610D
        FCB     $51,$51,$51,$51,$55,$01,$36,$32,$20,$20,$20,$03 ; $6119
        FCB     $38,$20,$20,$06,$0E,$16,$1E,$25,$2B,$3C,$20,$48 ; $6125
        FCB     $4E,$51,$57,$3E,$42,$4A,$50,$51,$55,$50,$51,$51 ; $6131
        FCB     $0D,$4A,$50,$53,$3A,$52,$39,$41,$20,$49,$4F,$51 ; $613D
        FCB     $51,$20,$20,$07,$0F,$17,$1F,$26,$2C,$18,$51,$51 ; $6149
        FCB     $56,$18,$51,$54,$3B,$53,$3A,$20,$20,$20,$20,$20 ; $6155
        FCB     $42,$4A,$50,$51,$51,$00,$01,$02,$03,$04,$02,$05 ; $6161
        FCB     $06,$07,$02,$08,$09,$0A,$02,$0B,$0C,$02,$02,$0D ; $616D
        FCB     $02,$0E,$0F,$10,$11,$02,$02,$12,$08,$13,$12,$02 ; $6179
        FCB     $02,$14,$15,$02,$02,$16,$05,$17,$11,$02,$02,$18 ; $6185
        FCB     $19,$02,$1A,$1B,$02,$08,$13,$1C,$1D,$02,$02,$1E ; $6191
        FCB     $02,$1E,$1F,$20,$21,$02,$02,$02,$02,$00,$01,$02 ; $619D
        FCB     $03,$04,$02,$05,$06,$22,$23,$24,$25,$26,$27,$28 ; $61A9
        FCB     $02,$29,$27,$2A,$02,$2B,$27,$2C,$2D,$2E,$27,$2F ; $61B5
        FCB     $30,$31,$02,$32,$33,$2E,$27,$34,$35,$36,$34,$37 ; $61C1
        FCB     $38,$39,$3A,$27,$38,$3B,$28,$3C,$33,$2E,$27,$3D ; $61CD
        FCB     $3E,$3F,$40,$41,$37,$2A,$42,$43,$44,$27,$45,$46 ; $61D9
        FCB     $45,$46,$47,$02,$48,$27,$27,$27,$27,$22,$23,$24 ; $61E5
        FCB     $25,$26,$27,$28,$02 ; $61F1

loc_61F6:
        CLR    <$A4                        ; $61F6
        LDX    #$AD32                      ; $61F8
        LDY    <$14                        ; $61FB
        LDU    #$AEF2                      ; $61FE
        BSR    sub_620B                    ; $6201
        LDY    <$16                        ; $6203
        BSR    sub_620B                    ; $6206
        CLR    <$9C                        ; $6208
        RTS                                ; $620A

sub_620B:
        LDA    #$04                        ; $620B
        STA    <$9C                        ; $620D

loc_620F:
        LDD    ,Y++                        ; $620F
        STD    <-$40,U                     ; $6211
        LDA    A,X                         ; $6214
        BMI    loc_6250                    ; $6216
        LDB    B,X                         ; $6218
        BMI    loc_6250                    ; $621A
        STD    ,U++                        ; $621C
        LDD    ,Y++                        ; $621E
        STD    <-$40,U                     ; $6220
        LDA    A,X                         ; $6223
        BMI    loc_6250                    ; $6225
        LDB    B,X                         ; $6227
        BMI    loc_6250                    ; $6229
        STD    ,U++                        ; $622B
        LDD    ,Y++                        ; $622D
        STD    <-$40,U                     ; $622F
        LDA    A,X                         ; $6232
        BMI    loc_6250                    ; $6234
        LDB    B,X                         ; $6236
        BMI    loc_6250                    ; $6238
        STD    ,U++                        ; $623A
        LDD    ,Y++                        ; $623C
        STD    <-$40,U                     ; $623E
        LDA    A,X                         ; $6241
        BMI    loc_6250                    ; $6243
        LDB    B,X                         ; $6245
        BMI    loc_6250                    ; $6247
        STD    ,U++                        ; $6249
        DEC    <$9C                        ; $624B
        BNE    loc_620F                    ; $624D
        RTS                                ; $624F

loc_6250:
        LEAS   <<$2,S                      ; $6250
        LDA    <$A5                        ; $6252
        ADDA   #$02                        ; $6254
        BCC    loc_6267                    ; $6256
        LDX    #$AE32                      ; $6258
        LDD    #$0000                      ; $625B

loc_625E:
        STD    ,X++                        ; $625E
        CMPX   #$AEB2                      ; $6260
        BNE    loc_625E                    ; $6263
        LDA    #$02                        ; $6265

loc_6267:
        STA    <$A5                        ; $6267
        DECA                               ; $6269
        LDX    #$ADB2                      ; $626A
        LDU    #$AE32                      ; $626D
        LDY    #$BFA0                      ; $6270

loc_6274:
        LDB    ,Y+                         ; $6274
        BMI    loc_627E                    ; $6276
        LDB    B,X                         ; $6278
        BMI    loc_627E                    ; $627A
        STA    B,U                         ; $627C

loc_627E:
        LDB    ,Y+                         ; $627E
        BMI    loc_6288                    ; $6280
        LDB    B,X                         ; $6282
        BMI    loc_6288                    ; $6284
        STA    B,U                         ; $6286

loc_6288:
        LDB    ,Y+                         ; $6288
        BMI    loc_6292                    ; $628A
        LDB    B,X                         ; $628C
        BMI    loc_6292                    ; $628E
        STA    B,U                         ; $6290

loc_6292:
        LDB    ,Y+                         ; $6292
        BMI    loc_629C                    ; $6294
        LDB    B,X                         ; $6296
        BMI    loc_629C                    ; $6298
        STA    B,U                         ; $629A

loc_629C:
        CMPY   #$BFE0                      ; $629C
        BNE    loc_6274                    ; $62A0
        JMP    >loc_AA60                   ; $62A2

sub_62A5:
        LDD    >$6847                      ; $62A5
        BEQ    loc_62BD                    ; $62A8
        LDA    <$A5                        ; $62AA
        LDX    #$AE32                      ; $62AC
        LDY    #$AEB2                      ; $62AF

loc_62B3:
        LDB    ,Y+                         ; $62B3
        STA    B,X                         ; $62B5
        CMPY   #$AEF2                      ; $62B7
        BNE    loc_62B3                    ; $62BB

loc_62BD:
        RTS                                ; $62BD
        FCB     $8F,$90,$91,$5A,$02,$02,$02,$02,$7E,$7F,$02,$80 ; $62BE
        FCB     $81,$02,$08,$09,$92,$93,$94,$95,$96,$27,$2A,$02 ; $62CA
        FCB     $2B,$27,$97,$02,$3C,$27,$76,$77,$98,$27,$34,$37 ; $62D6
        FCB     $99,$02,$9A,$9B,$98,$27,$9C,$97,$9D,$9C,$27,$9E ; $62E2
        FCB     $66,$67,$27,$9E,$9F,$2A,$36,$9B,$98,$27,$A0,$A1 ; $62EE
        FCB     $A2,$43,$44,$27,$97,$A3,$25,$26,$27,$31,$69,$31 ; $62FA
        FCB     $69,$A4,$02,$73,$27,$27,$27,$A5,$92,$93,$94,$95 ; $6306
        FCB     $96,$27,$2A,$02,$1A,$1B,$02,$A6,$A7,$02,$50,$51 ; $6312
        FCB     $52,$02,$1F,$20,$21,$02,$8D,$8E,$02,$02,$58,$02 ; $631E
        FCB     $05,$06,$07,$A8,$02,$02,$A9,$AA,$AB,$A9,$02,$02 ; $632A
        FCB     $80,$81,$02,$02,$AC,$59,$5A,$A8,$02,$02,$00,$01 ; $6336
        FCB     $02,$14,$15,$02,$AA,$AB,$4B,$4C,$02,$54,$AD,$54 ; $6342
        FCB     $AD,$AE,$AF,$8B,$02,$02,$02,$02,$1A,$1B,$02,$A6 ; $634E
        FCB     $A7,$02,$50,$51,$40,$41,$B0,$B1,$B2,$27,$6A,$02 ; $635A
        FCB     $6B,$27,$47,$02,$48,$27,$A0,$A1,$B3,$27,$72,$27 ; $6366
        FCB     $28,$02,$29,$B4,$B3,$A5,$B5,$47,$B6,$B5,$27,$B7 ; $6372
        FCB     $95,$96,$27,$B7,$B8,$6A,$73,$B4,$B3,$27,$22,$23 ; $637E
        FCB     $B9,$39,$3A,$27,$47,$BA,$66,$67,$27,$6F,$2B,$6F ; $638A
        FCB     $2B,$BB,$02,$9D,$27,$27,$27,$BC,$40,$41,$B0,$B1 ; $6396
        FCB     $B2,$27,$6A,$02,$5E,$5F,$02,$BD,$BE,$02,$82,$83 ; $63A2
        FCB     $84,$02,$61,$62,$13,$02,$00,$01,$02,$02,$89,$02 ; $63AE
        FCB     $4D,$4E,$4F,$BF,$02,$02,$C0,$C1,$C2,$C0,$02,$02 ; $63BA
        FCB     $A6,$A7,$02,$02,$1E,$8A,$8B,$BF,$02,$02,$49,$4A ; $63C6
        FCB     $02,$03,$04,$02,$C1,$C2,$80,$81,$02,$85,$C3,$85 ; $63D2
        FCB     $C3,$C4,$C5,$AB,$02,$02,$02,$02,$5E,$5F,$02,$BD ; $63DE
        FCB     $BE,$02,$82,$83,$79,$7A,$7C,$02,$C6,$27,$97,$02 ; $63EA
        FCB     $3C,$27,$7D,$02,$36,$27,$22,$23,$C7,$27,$9C,$27 ; $63F6
        FCB     $68,$02,$69,$C8,$C7,$BC,$C9,$7D,$CA,$C9,$27,$45 ; $6402
        FCB     $B1,$B2,$27,$45,$46,$97,$9D,$C8,$C7,$27,$63,$64 ; $640E
        FCB     $CB,$25,$26,$27,$7D,$CC,$95,$96,$27,$99,$6B,$99 ; $641A
        FCB     $6B,$CD,$02,$CE,$27,$27,$27,$CF,$79,$7A,$7C,$02 ; $6426
        FCB     $C6,$27,$97,$02 ; $6432

loc_6436:
        LDA    <$BA                        ; $6436
        BEQ    loc_645D                    ; $6438
        DEC    <$BA                        ; $643A
        LDB    <$9F                        ; $643C
        DECB                               ; $643E
        BEQ    loc_6458                    ; $643F
        CMPB   #$03                        ; $6441
        BLS    loc_6447                    ; $6443
        LDB    #$03                        ; $6445

loc_6447:
        JSR    >prepare_enemy_roster
        NOP                      ; $6447
        CMPA   B,Y                         ; $644B
        BHI    loc_645E                    ; $644D
        LEAY   <<$3,Y                      ; $644F
        CMPA   B,Y                         ; $6451
        BLS    loc_6461                    ; $6453
        LDA    #$03                        ; $6455
        RTS                                ; $6457

loc_6458:
        CMPA   #$06                        ; $6458
        BNE    loc_645E                    ; $645A
        CLRA                               ; $645C

loc_645D:
        RTS                                ; $645D

loc_645E:
        LDA    #$01                        ; $645E
        RTS                                ; $6460

loc_6461:
        LDA    #$04                        ; $6461
        RTS                                ; $6463
        FCB     $04,$07,$09,$01,$03,$04 ; $6464

loc_646A:
        CLR    <$40                        ; $646A
        CLR    <$99                        ; $646C
        LDD    #$0120                      ; $646E
        STD    >$64F8                      ; $6471
        JMP    >loc_7F09                   ; $6474

loc_6477:
        JSR    >COMBAT                     ; $6477
        LDX    #$898C                      ; $647A

loc_647D:
        LDA    <<$4,X                      ; $647D
        BEQ    loc_6485                    ; $647F
        CMPA   #$06                        ; $6481
        BNE    loc_64AA                    ; $6483

loc_6485:
        LEAX   <<$5,X                      ; $6485
        CMPX   #$89BE                      ; $6487
        BNE    loc_647D                    ; $648A
        LDA    <$67                        ; $648C
        ORA    <$46                        ; $648E
        ORA    >$B857                      ; $6490
        BNE    loc_64F7                    ; $6493
        LDX    #$8991                      ; $6495

loc_6498:
        LDA    <<$4,X                      ; $6498
        CMPA   #$06                        ; $649A
        BNE    loc_64A0                    ; $649C
        CLR    <<$4,X                      ; $649E

loc_64A0:
        LEAX   <<$5,X                      ; $64A0
        CMPX   #$89BE                      ; $64A2
        BNE    loc_6498                    ; $64A5
        JMP    >loc_B83F                   ; $64A7

loc_64AA:
        TST    <$67                        ; $64AA
        BNE    loc_64F7                    ; $64AC
        LDD    >$64F8                      ; $64AE
        BEQ    loc_64BB                    ; $64B1
        SUBD   #$0001                      ; $64B3
        STD    >$64F8                      ; $64B6
        BNE    loc_64F7                    ; $64B9

loc_64BB:
        LDX    #$8991                      ; $64BB
        LDU    #$0000                      ; $64BE

loc_64C1:
        LDA    <<$4,X                      ; $64C1
        CMPA   #$06                        ; $64C3
        BEQ    loc_64F7                    ; $64C5
        TSTA                               ; $64C7
        BNE    loc_64D2                    ; $64C8
        CMPU   #$0000                      ; $64CA
        BNE    loc_64D2                    ; $64CE
        TFR    X,U                         ; $64D0

loc_64D2:
        LEAX   <<$5,X                      ; $64D2
        CMPX   #$89BE                      ; $64D4
        BNE    loc_64C1                    ; $64D7
        CMPU   #$0000                      ; $64D9
        BEQ    loc_64F7                    ; $64DD
        LDD    <$03                        ; $64DF
        ADDD   #$00DC                      ; $64E1
        ANDA   #$07                        ; $64E4
        STD    ,U                          ; $64E6
        LDD    #$0264                      ; $64E8
        STD    <<$2,U                      ; $64EB
        LDA    #$06                        ; $64ED
        STA    <<$4,U                      ; $64EF
        LDD    #$0060                      ; $64F1
        STD    >$64F8                      ; $64F4

loc_64F7:
        RTS                                ; $64F7
        FCB     $01,$20 ; $64F8

loc_64FA:
        LDA    #$A5                        ; $64FA
        STA    >$6532                      ; $64FC
        CLR    >$5D62                      ; $64FF
        JMP    >loc_9F95                   ; $6502

loc_6505:
        LDA    >$6532                      ; $6505
        LSRA                               ; $6508
        BCC    loc_650D                    ; $6509
        EORA   #$B8                        ; $650B

loc_650D:
        STA    >$6532                      ; $650D
        BITA   #$03                        ; $6510
        BEQ    loc_652D                    ; $6512
        LDB    <$08                        ; $6514
        EORB   >MON_TOCKS                  ; $6516
        EORB   <$05                        ; $6519
        LSRA                               ; $651B
        LSRA                               ; $651C
        LSRA                               ; $651D
        ANDA   #$07                        ; $651E
        STD    <$03                        ; $6520
        TFR    B,A                         ; $6522
        ANDA   #$7F                        ; $6524
        ADDA   #$30                        ; $6526
        STA    <$05                        ; $6528
        JMP    >loc_7F42                   ; $652A

loc_652D:
        CLR    <$68                        ; $652D
        JMP    >loc_8B14                   ; $652F
        FCB     $A5,$7D,$D9,$6D,$6E,$BC,$40,$41,$E2,$95,$96,$27 ; $6532
        FCB     $E0,$E3,$02,$C6,$27,$68,$48,$68,$48,$E4,$02,$E5 ; $653E
        FCB     $27,$27,$27,$38,$39,$3A,$6F,$02,$70,$27,$7D,$02 ; $654A
        FCB     $03,$04,$85,$86,$87,$02,$90,$91,$5A,$02,$C4,$C5 ; $6556
        FCB     $AB,$02,$1A,$1B,$02,$02,$D0,$02,$82,$83,$84,$12 ; $6562
        FCB     $02,$02,$16,$11,$02,$16,$02,$54,$55,$56,$02,$54 ; $656E
        FCB     $AD,$D1,$02,$12,$02,$02,$5E,$5F,$02,$A6,$A7,$02 ; $657A
        FCB     $11,$0E,$0F,$10,$02,$08,$13,$08,$13,$E6,$E7,$02 ; $6586
        FCB     $02,$02,$02,$02,$03,$04,$85,$86,$87,$02,$90,$91 ; $6592
        FCB     $25,$26,$99,$02,$9A,$27,$A4,$02,$73,$27,$CD,$02 ; $659E
        FCB     $CE,$BC,$40,$41,$37,$CF,$D4,$27,$97,$02,$3C,$34 ; $65AA
        FCB     $37,$38,$3B,$33,$E8,$3B,$27,$6F,$02,$70,$27,$6F ; $65B6
        FCB     $2B,$A4,$E5,$34,$37,$CF,$79,$7A,$45,$B1,$B2,$27 ; $65C2
        FCB     $33,$E9,$02,$32,$27,$2A,$36,$2A,$36,$EA,$EB,$EC ; $65CE
        FCB     $27,$27,$27,$74,$25,$26,$99,$02,$9A,$27,$A4,$02 ; $65DA

; v1.21. A 36-byte strip only depends on the 32-pixel block and
; phase bit 2. Bits 4:3 select a window within both decoded strips.
; $68AF holds the masked key. Equal pointers mean a cleared game or
; the blank planet at $7FB1, so never reuse the strips in that case.
loc_65E6:
        LDD    <$03
        ANDB   #$E4
        CMPD   >$68AF
        BNE    terrain_decode
        LDX    <$14
        CMPX   <$16
        BNE    terrain_window
terrain_decode:
        STD    >$68AF
        CLR    <$A8                ; force selector refresh on new strips
        LDU    #$6166
        BITB   #$04
        BEQ    terrain_block
        LDU    #$63A6              ; $6166 + 4 * $90
terrain_block:
        LSRA
        RORB
        LSRA
        RORB
        LSRA
        RORB
        LSRA
        RORB
        LSRA
        RORB
        LEAU   B,U
        LDY    #$68B7
        JSR    >loc_58FB
        LEAU   <$3F,U
        JSR    >loc_58FB
terrain_window:
        LDB    <$04
        LSRB
        LSRB
        LSRB
        ANDB   #$03
        LDX    #$68B7
        ABX
        STX    <$14
        LEAX   <$24,X
        STX    <$16
        RTS
        ZMB    $6634-*

loc_6634:
        PULS   X                           ; $6634
        LDA    #$01                        ; $6636
        STA    >$684D                      ; $6638
        JMP    >loc_689A                   ; $663B

sub_663E:
        CMPY   #$91F9                      ; $663E
        BCC    loc_6648                    ; $6642
        STX    ,Y++                        ; $6644
        STA    ,Y+                         ; $6646

loc_6648:
        RTS                                ; $6648
        FCB     $A1,$7A,$68,$B1,$26,$E7,$39 ; $6649

; Native video clear path. Keep its PIA writes and interrupt order.
clear_screen:
        LDX    #$BE00                      ; $6650
        LDD    #$2020                      ; $6653

loc_6656:
        STD    ,X++                        ; $6656
        CMPX   #$C000                      ; $6658
        BNE    loc_6656                    ; $665B
        RTS                                ; $665D

sub_665E:
        JSR    >wait_monitor_tick                   ; $665E
        DECA                               ; $6661
        BNE    sub_665E                    ; $6662
        RTS                                ; $6664

sub_6665:
        PSHS   U,X,D                       ; $6665
        JSR    >wait_monitor_tick                   ; $6667
        LDX    #$BE38                      ; $666A
        JMP    >loc_7FBA                   ; $666D
        FCB     $84 ; $6670

loc_6671:
        PSHS   B                           ; $6671
        STA    ,X                          ; $6673
        LDA    #$03                        ; $6675
        STA    >PIA_PORT_B                 ; $6677
        LDB    #$FF                        ; $667A

loc_667C:
        JMP    >loc_B322                   ; $667C
; Initial radar and score selectors share one blanked upload window.
prepare_score_cells:
        TST    >MON_LINES
        LBNE   wait_monitor_tick
        JMP    >write_hud_template
        ZMB    $6689-*

loc_6689:
        PULS   B                           ; $6689
; Restore the PIA's ordinary cell-write selection before restoring the borrowed selector.
        LDA    #$07                        ; $668B
        STA    >PIA_PORT_B                 ; $668D
        STB    ,X                          ; $6690
        LDA    #$FF                        ; $6692
        STA    >PIA_PORT_A                 ; $6694
        ANDCC  #$BF                        ; $6697
        PULS   D,X,U,PC                    ; $6699

; Resident title renderer. Graphics streams remain available during play.
draw_title_page:
        JSR    >blank_to_menu              ; $669B
        LDY    #title_stream_one
        LDA    #$20                        ; $66A2

loc_66A4:
        PSHS   A                           ; $66A4
        LDD    ,Y++                        ; $66A6
        STD    >$68FF                      ; $66A8
        LDA    #$FF                       ; current decoded row, inverted
        LDX    #$6902                      ; $66AF
        LDB    #$10                        ; $66B2

loc_66B4:
        ASL    >$6900                      ; $66B4
        ROL    >$68FF                      ; $66B7
        BCC    emit_title_row                    ; $66BA
        LDA    ,Y+                         ; $66BC
        COMA

emit_title_row:
        STA    ,X+                         ; $66C5
        DECB                               ; $66C7
        BNE    loc_66B4                    ; $66C8
        PULS   A                           ; $66CA
        PSHS   Y                           ; $66CC
        LEAY   <<-$10,X                    ; $66CE
        CMPA   #$52                        ; $66D0
        JSR    >sub_8765                   ; $66D2
        PULS   Y                           ; $66D5
        INCA                               ; $66D7
        JMP    >loc_6912                   ; $66D8
; Attract state is resident beside the title decoder.
return_to_cold_title EQU attract_draw
; Allow just over 2 ms after the existing frame-synchronized terrain handoff.
hud_scroll_delay:
        LDB    #255
hud_scroll_wait:
        ABX
        DECB
        BNE    hud_scroll_wait
        JMP    >sub_AB56
        ZMB    $66DC-*

loc_66DC:
        JSR    >transition_tick
        LDY    #title_screen_runs
title_text_record:
        LDX    ,Y++
        BEQ    title_byline_hook
copy_title_text:
        LDA    ,Y+
        BEQ    title_text_record
        LBMI   copy_title_sequence
        STA    ,X+
        BRA    copy_title_text
        ZMB    $66F4-*

; Finish drawing the resident title and enable display scanning.
title_byline_hook:
        JMP    >resident_draw_title_byline
title_byline_target EQU title_byline_hook+1
title_input_target EQU $6704
attract_space_text:
        FCB    $3D,$3A,$2B,$2D,$2F,$FF,$20,$20,$20,$20,$20,$FF

resident_key_names:
        FCB    $3B,$2B,$35,$36,$46,$37,$32
attract_page:
        FCB    0
attract_ticks:
        FDB    0
        ZMB    $670D-*

loc_670D:
        JSR    >cold_title_loop
        JMP    >loc_5834                   ; $6710

loc_6713:
        CLR    <$B1                        ; $6713
        JMP    >loc_692B                   ; $6715
; The old startup continuation at $6718 had no incoming references.
; ESC uses bit 5. Return the same tick in B and a space in A for bit 4.
flash_binding_escape:
        PSHS   X
        LDX    #$BFCD
        LDY    #escape_visible
        LDB    >MON_TOCKS
        BITB   #$20
        BEQ    show_escape_text
        LEAY   <<4,Y
show_escape_text:
        BSR    sub_673F
        LDA    #$20
        PULS   X,PC
        ZMB    $6730-*

loc_6730:
        CLR    >$684D                      ; $6730
        JMP    >loc_6DB3                   ; $6733

loc_6736:
        JSR    >sub_68A3                   ; $6736
        JSR    >reset_render_pointers      ; $6739
        STD    <$8A                        ; $673C
        RTS                                ; $673E

sub_673F:
; Write a $FF-terminated stream of native character codes from Y to the screen at X.
        LDA    ,Y+                         ; $673F
        CMPA   #$FF                        ; $6741
        BEQ    loc_6749                    ; $6743
        STA    ,X+                         ; $6745
        BRA    sub_673F                    ; $6747

loc_6749:
        RTS                                ; $6749

sub_674A:
        ADDA   #$21                        ; $674A
        STA    ,X+                         ; $674C
        RTS                                ; $674E

sub_674F:
        CLRB                               ; $674F

loc_6750:
        CMPA   #$0A                        ; $6750
        BCS    loc_6759                    ; $6752
        SUBA   #$0A                        ; $6754
        INCB                               ; $6756
        BRA    loc_6750                    ; $6757

loc_6759:
        PSHS   A                           ; $6759
        TFR    B,A                         ; $675B
        JSR    >sub_674A                   ; $675D
        PULS   A                           ; $6760
        BRA    sub_674A                    ; $6762

sub_6764:
        PSHS   A                           ; $6764
        JSR    >sub_B378                   ; $6766
        LDX    #$BE8A                      ; $6769
        LDY    #$6DC0                      ; $676C
        JSR    >sub_673F                   ; $6770
        LDA    <$9F                        ; $6773
        CMPA   #$0A                        ; $6775
        BCS    loc_677E                    ; $6777
        JSR    >sub_674F                   ; $6779
        BRA    loc_6781                    ; $677C

loc_677E:
        JSR    >sub_674A                   ; $677E

loc_6781:
        LDX    #$BEAC                      ; $6781
        LDY    #$6DCD                      ; $6784
        JSR    >sub_673F                   ; $6788
        LDX    #$BF0B                      ; $678B
        LDY    #$6DD7                      ; $678E
        JSR    >sub_673F                   ; $6792
        LDA    <$9F                        ; $6795
        CMPA   #$05                        ; $6797
        BLS    loc_679D                    ; $6799
        LDA    #$05                        ; $679B

loc_679D:
        JSR    >sub_674A                   ; $679D
        CLRA                               ; $67A0
        JSR    >sub_674A                   ; $67A1
        CLRA                               ; $67A4
        JSR    >sub_674A                   ; $67A5
        LDX    #$BF2C                      ; $67A8
        LDY    #$6DE0                      ; $67AB
        JSR    >sub_673F                   ; $67AF
        CLRA                               ; $67B2
        JSR    >sub_674A                   ; $67B3
        CLRA                               ; $67B6
        JSR    >sub_674A                   ; $67B7
        CLR    >$68B2                      ; $67BA

loc_67BD:
        LDB    >$68B2                      ; $67BD
        CMPB   ,S                          ; $67C0
        BCC    loc_67E0                    ; $67C2
        ASLB                               ; $67C4
        LDX    #$BF47                      ; $67C5
        ABX                                ; $67C8
        LDA    #$45                        ; $67C9
        STA    ,X                          ; $67CB
        INC    >$68B2                      ; $67CD
        LDX    #$BF33                      ; $67D0
        LDA    >$68B2                      ; $67D3
        JSR    >sub_674F                   ; $67D6
        LDA    #$0A                        ; $67D9
        JSR    >sub_665E                   ; $67DB
        BRA    loc_67BD                    ; $67DE

loc_67E0:
        LDA    #$96                        ; $67E0
        JSR    >sub_665E                   ; $67E2
        PULS   A,PC                        ; $67E5

loc_67E7:
        JSR    >sub_6764                   ; $67E7
        LDB    <$9F                        ; $67EA
        CMPB   #$05                        ; $67EC
        BLS    loc_67F2                    ; $67EE
        LDB    #$05                        ; $67F0

loc_67F2:
        MUL                                ; $67F2
        TFR    B,A                         ; $67F3
        LDB    #$64                        ; $67F5
        MUL                                ; $67F7
        ADDD   <$A0                        ; $67F8
        STD    <$A0                        ; $67FA
        JMP    >loc_573F                   ; $67FC
        FCB     $CC,$01,$F4,$20,$00 ; $67FF

sub_6804:
        PSHS   U,Y,X,D                     ; $6804
        ADDD   <$A0                        ; $6806
        STD    <$A0                        ; $6808
        LDD    ,U                          ; $680A
        NOP                                ; $680C
        STD    >$68B4                      ; $680D
        LDA    <<$3,U                      ; $6810
        NOP                                ; $6812
        CMPA   #$40                        ; $6813
        BCC    loc_681B                    ; $6815
        ADDA   #$10                        ; $6817
        BRA    loc_681D                    ; $6819

loc_681B:
        SUBA   #$10                        ; $681B

loc_681D:
        ANDA   #$F0                        ; $681D
        CMPA   #$D0                        ; $681F
        BCS    loc_6825                    ; $6821
        LDA    #$C0                        ; $6823

loc_6825:
        STA    >$68B6                      ; $6825
        LDA    #$23                        ; $6828
        STA    >$68B3                      ; $682A
        LDD    ,S                          ; $682D
        CMPD   #$00FA                      ; $682F
        BEQ    loc_6839                    ; $6833
        LDA    #$01                        ; $6835
        BRA    loc_683A                    ; $6837

loc_6839:
        CLRA                               ; $6839

loc_683A:
        STA    >$684B                      ; $683A
        PULS   D,X,Y,U,PC                  ; $683D
        FCB     $86,$7D,$BD,$66,$65,$10,$8E,$6E,$08,$86 ; $683F
        JMP    >loc_5965                   ; $6849
        FCB     $65,$35,$F6 ; $684C

loc_684F:
        TST    >$68B3                      ; $684F
        BEQ    loc_689A                    ; $6852
        DEC    >$68B3                      ; $6854
        LDD    >$68B4                      ; $6857
        SUBD   <$03                        ; $685A
        ANDA   #$07                        ; $685C
        CMPD   #$00F8                      ; $685E
        BCC    loc_689A                    ; $6862
        LSRB                               ; $6864
        LSRB                               ; $6865
        LSRB                               ; $6866
        PSHS   B                           ; $6867
        LDA    >$68B6                      ; $6869
        LDB    #$02                        ; $686C
        MUL                                ; $686E
        LDX    #$BE00                      ; $686F
        LEAX   D,X                         ; $6872
        PULS   B                           ; $6874
        ABX                                ; $6876
        CMPX   #$BE80                      ; $6877
        BCS    loc_689A                    ; $687A
        CMPX   #$BFA0                      ; $687C
        BCC    loc_689A                    ; $687F
        CMPU   #$5D52                      ; $6881
        BCC    loc_689A                    ; $6885
        JMP    >loc_89ED                   ; $6887
        SUBD   #$2020                      ; $688A
        BNE    loc_689A                    ; $688D
        JMP    >loc_89ED                   ; $688F
        JMP    >draw_platform_marker                   ; $6892
        FCB     $C1,$30,$01,$AF,$C1 ; $6895

loc_689A:
        TFR    U,D                         ; $689A
        SUBD   #$5CC6                      ; $689C
        LSRB                               ; $689F
        STB    <$0A                        ; $68A0
        RTS                                ; $68A2

sub_68A3:
        JSR    >sub_6E2D                   ; $68A3
        LDD    #$FFFF                      ; $68A6
        STD    >$68AF                      ; $68A9
        JMP    >clear_render_shadow        ; $68AC
        FCB     $FF,$FF ; $68AF

loc_68B1:
        PSHS   Y,X                         ; $68B1
        LDY    #$BE96                      ; $68B3

loc_68B7:
        CMPY   ,S                          ; $68B7
        BEQ    loc_68CA                    ; $68BA
        CMPA   ,Y                          ; $68BC
        BEQ    loc_68C5                    ; $68BE
        LEAY   <$20,Y                      ; $68C0
        BRA    loc_68B7                    ; $68C3

loc_68C5:
        PULS   X,Y                         ; $68C5
        JMP    >loc_BA70                   ; $68C7

loc_68CA:
        PULS   X,Y                         ; $68CA
        STA    ,X                          ; $68CC
        STA    ,U+                         ; $68CE
        LDD    <$28                        ; $68D0
        STD    ,U++                        ; $68D2
        LDA    <$2A                        ; $68D4
        STA    ,U+                         ; $68D6
        LEAX   <$20,X                      ; $68D8
        CMPX   #$BF76                      ; $68DB
        LBNE   loc_508F                    ; $68DE
        JMP    >commit_key_bindings                   ; $68E2

apply_key_binding:
        LDA    ,U+                         ; $68E5
        STA    ,Y+                         ; $68E7
        LDD    ,U++                        ; $68E9
        STA    ,X                          ; $68EB
        STB    <<$D,X                      ; $68ED
        LDA    ,U+                         ; $68EF
        STA    <<$5,X                      ; $68F1
        LEAX   <$13,X                      ; $68F3
        CMPX   #first_bindable_row+1+7*$13                      ; $68F6
        BNE    apply_key_binding                    ; $68F9
        JMP    >return_to_cold_title                   ; $68FB
        ZMB     20 ; $68FE

loc_6912:
        CMPA   #$50                        ; $6912
        BNE    loc_691A                    ; $6914
        LDY    #title_stream_two

loc_691A:
        CMPA   #$5F                        ; $691A
        BNE    loc_6922                    ; $691C
        LDY    #title_stream_three

loc_6922:
        CMPA   #$62                        ; $6922
        LBNE   loc_66A4                    ; $6924
        JMP    >loc_66DC                   ; $6928

loc_692B:
        JSR    >sub_69B4            ; insert each finished score once
        LDA    #1
        JSR    >attract_loop
        JMP    >loc_6AF6

draw_score_page:
        JSR    >blank_to_menu
        JSR    >load_wave_font
        JMP    >sub_6ACF

cold_title_loop:
        CLRA
        JSR    >attract_loop
        JMP    >draw_key_menu_rules   ; release the cold scratch before game init

blink_attract_prompt:
        LDX    #$BFAC
        LDY    #attract_space_text
        TST    >attract_page
        BNE    blink_prompt_phase
        LEAX   -$40,X
        LDY    #title_stream_two+$68
blink_prompt_phase:
        LDA    >MON_TOCKS
        BITA   #$20
        BEQ    blink_prompt_write
        LEAY   6,Y
blink_prompt_write:
        JMP    >sub_673F

finish_menu_font:
        JMP    >transition_tick
        ZMB    $6969-*

; Expand compact font rows from $BC5C into the glyph buffer at $6902.
load_wave_font:
        LDA    #$20                        ; $6969
        LDY    #$7FF2                      ; $696B
        JSR    >sub_6AC7                   ; $696F
        LDY    #$BC5C                      ; $6972
        LDA    #$21                        ; $6976

loc_6978:
        PSHS   A                           ; $6978
        LDX    #$6902                      ; $697A
        LDD    #$FFFF                      ; $697D
        STD    ,X++                        ; $6980
        STD    ,X++                        ; $6982
        LDB    ,Y+                         ; $6984

loc_6986:
        ASLB                               ; $6986
        BCC    loc_698B                    ; $6987
        LDA    ,Y+                         ; $6989

loc_698B:
        STA    ,X+                         ; $698B
        CMPX   #$690E                      ; $698D
        BNE    loc_6986                    ; $6990
        LDD    #$FFFF                      ; $6992
        STD    ,X++                        ; $6995
        STD    ,X++                        ; $6997
        PULS   A                           ; $6999
        PSHS   Y                           ; $699B
        LDY    #$6902                      ; $699D
        JSR    >sub_6AC7                   ; $69A1
        PULS   Y                           ; $69A4
        INCA                               ; $69A6
        CMPA   #$45                        ; $69A7
        BNE    loc_6978                    ; $69A9
        LDY    #$6AAB
        JSR    >sub_6AC7
        BRA    finish_menu_font

sub_69B4:
        LDD    <$A0                        ; $69B4
        LDX    #$6ABB                      ; $69B6
        LDY    #$0000                      ; $69B9

loc_69BD:
        CMPD   ,X                          ; $69BD
        BHI    loc_69CB                    ; $69C0
        LEAX   <<$2,X                      ; $69C2
        CMPX   #$6AC5                      ; $69C4
        BNE    loc_69BD                    ; $69C7
        BRA    loc_69E2                  ; keep the last qualifying score marked

loc_69CB:
        TFR    X,Y                         ; $69CB

loc_69CD:
        PSHS   D                           ; $69CD
        LDD    ,X                          ; $69CF
        TFR    D,U                         ; $69D1
        PULS   D                           ; $69D3
        STD    ,X++                        ; $69D5
        TFR    U,D                         ; $69D7
        CMPX   #$6AC5                      ; $69D9
        BNE    loc_69CD                    ; $69DC

loc_69DE:
        STY    >$6AC5                      ; $69DE
loc_69E2:
        RTS

; Draw the score-page labels, ranks and PROMPT using native character codes.
; The destination addresses in this block identify the HS_LEFT2 layout.
draw_high_scores:
        LDX    #$BE4B                      ; $69E3
        LDY    #$6A82                      ; $69E6
        JSR    >sub_673F                   ; $69EA
        LDX    #$BE8B                      ; $69ED
        LDY    #$6A8D                      ; $69F0
        JSR    >sub_673F                   ; $69F4
        LDX    #$BEA9                      ; $69F7
        LDB    #$0E                        ; $69FA
        LDA    #$45                        ; $69FC

loc_69FE:
        STA    ,X+                         ; $69FE
        DECB                               ; $6A00
        BNE    loc_69FE                    ; $6A01
        LDX    #$BFA7                      ; $6A03
        LDY    #$6A98                      ; $6A06
        JSR    >sub_673F                   ; $6A0A
        LDU    #$6ABB                      ; $6A0D
        LDX    #$BECB                      ; $6A10
        LDA    #$22                        ; $6A13

loc_6A15:
        STA    ,X                          ; $6A15
        PSHS   A                           ; $6A17
        LEAX   <<$4,X                      ; $6A19
        LDD    ,U++                        ; $6A1B
        JSR    >sub_6A2B                   ; $6A1D
        LEAX   <$16,X                      ; $6A20
        PULS   A                           ; $6A23
        INCA                               ; $6A25
        CMPA   #$27                        ; $6A26
        BNE    loc_6A15                    ; $6A28
        RTS                                ; $6A2A

sub_6A2B:
        PSHS   D                           ; $6A2B
        LDA    #$21                        ; $6A2D
        STA    ,X+                         ; $6A2F
        PULS   D                           ; $6A31
        LDY    #$A57B                      ; $6A33

loc_6A37:
        PSHS   D                           ; $6A37
        LDA    #$21                        ; $6A39
        STA    ,X                          ; $6A3B
        PULS   D                           ; $6A3D

loc_6A3F:
        CMPD   ,Y                          ; $6A3F
        BCS    loc_6A4A                    ; $6A42
        SUBD   ,Y                          ; $6A44
        INC    ,X                          ; $6A46
        BRA    loc_6A3F                    ; $6A48

loc_6A4A:
        LEAX   <<$1,X                      ; $6A4A
        LEAY   <<$2,Y                      ; $6A4C
        CMPY   #$A585                      ; $6A4E
        BNE    loc_6A37                    ; $6A52
        RTS                                ; $6A54

; Update visibility of the newest score. This is separate from the
; SPACE prompt flashing done by the relocated high-score input block.
blink_new_score:
        LDU    >$6AC5                      ; $6A55
        TFR    U,D                         ; $6A58
; The score blink samples the monitor frame counter. Prompt blink uses a different bit.
        CMPD   #$0000                      ; $6A5A
        BEQ    loc_6A81                    ; $6A5E
        SUBD   #$6ABB                      ; $6A60
        LDA    #$10                        ; $6A63
        MUL                                ; $6A65
        LDX    #$BECF                      ; $6A66
        LEAX   D,X                         ; $6A69
        LDA    >MON_TOCKS                  ; $6A6B
        BITA   #$10                        ; $6A6E
        BNE    loc_6A7C                    ; $6A70
        LDD    #$2020                      ; $6A72
        STD    ,X++                        ; $6A75
        STD    ,X++                        ; $6A77
        STD    ,X                          ; $6A79
        RTS                                ; $6A7B

loc_6A7C:
        LDD    ,U                          ; $6A7C
        JMP    >sub_6A2B                   ; $6A7E

loc_6A81:
        RTS                                ; $6A81
        FCB     $31,$2B,$37,$2F,$20,$2F,$38,$2E,$2F,$2E,$FF,$32 ; $6A82
        FCB     $33,$31,$32,$20,$3D,$2D,$39,$3C,$2F,$FF ; $6A8E

; PUSH SPACE TO PLAY in Defender's character codes. The related DK
; variants contain different label, prompt and layout bytes.
text_high_score_prompt:
        FCB     $3A,$3F,$3D,$32,$20,$3D,$3A,$2B,$2D,$2F,$20,$3E ; $6A98
        FCB     $39,$20,$3A,$36,$2B,$43,$FF,$FF,$FF,$FF,$FF,$FF ; $6AA4
        FCB     $FF,$FF,$00,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$00 ; $6AB0
        FCB     $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $6ABC

sub_6AC7:
        PSHS   U,X,D                       ; $6AC7
        LDX    #$BE38                      ; $6AC9
        JMP    >menu_font_upload           ; $6ACC

sub_6ACF:
        JSR    >draw_high_scores           ; $6ACF
        JMP    >loc_6C65                   ; $6AD2

loc_6AD5:
        CLR    >MON_LINES                  ; $6AD5
        LDD    #first_frame_enable_scan                      ; $6AD8
        STD    >main_loop_target                      ; $6ADB
        LDX    #$BE00                      ; $6ADE
        JMP    >loc_50E2                   ; $6AE1

; This entry is reached through the writable JMP at $5251. Restore
; its operand to $5120, set the monitor scan to 16 rows and resume there.
first_frame_enable_scan:
        JSR    >write_hud_template
        LDD    #frame_loop
        STD    >main_loop_target
        LDA    #$10
        STA    >MON_LINES
        JMP    >frame_loop
        ZMB    $6AF6-*

loc_6AF6:
        CLR    >MON_LINES                  ; $6AF6
        JMP    >loc_9F81                   ; $6AF9

loc_6AFC:
        TFR    U,X                         ; $6AFC
        LDD    #$2020                      ; $6AFE

loc_6B01:
        STD    ,Y++                        ; $6B01
        STD    ,Y++                        ; $6B03
        STD    ,Y++                        ; $6B05
        STD    ,Y++                        ; $6B07
        CMPY   #$C000                      ; $6B09
        BNE    loc_6B01                    ; $6B0D
        JMP    >loc_5B54                   ; $6B0F
        FCB     $12,$12 ; $6B12

loc_6B14:
        TST    >title_keys                 ; $6B14
        BEQ    loc_6B2D                    ; $6B17
        LDY    #$B9DF                      ; $6B19
        LDX    #$BE80                      ; $6B1D
        LDA    #$20                        ; $6B20

loc_6B22:
        LDB    ,Y+                         ; $6B22
        EORB   #$80                        ; $6B24
        STA    B,X                         ; $6B26
        DEC    >title_keys                 ; $6B28
        BNE    loc_6B22                    ; $6B2B

loc_6B2D:
        TST    >$B9DE                      ; $6B2D
        BEQ    loc_6B46                    ; $6B30
        LDY    #$BA93                      ; $6B32
        LDX    #$BF80                      ; $6B36
        LDA    #$20                        ; $6B39

loc_6B3B:
        LDB    ,-Y                         ; $6B3B
        EORB   #$80                        ; $6B3D
        STA    B,X                         ; $6B3F
        DEC    >$B9DE                      ; $6B41
        BNE    loc_6B3B                    ; $6B44

loc_6B46:
        LDB    <$0A                        ; $6B46
        LBEQ   loc_5B2C                    ; $6B48
        JMP    >loc_5AFB                   ; $6B4C

loc_6B4F:
        TST    >$B859                      ; $6B4F
        LBNE   loc_916F                    ; $6B52
        LDD    <$3A                        ; $6B56
        SUBD   #$8A52                      ; $6B58
        JMP    >loc_9137                   ; $6B5B

loc_6B5E:
        PULS   A                           ; $6B5E
        STA    <$5C                        ; $6B60
        PULS   D                           ; $6B62
        STD    <$59                        ; $6B64
        PULS   A                           ; $6B66
        STA    <$46                        ; $6B68
        PULS   U                           ; $6B6A
        LDA    >$B857                      ; $6B6C
        SUBA   <$36                        ; $6B6F
        BHI    loc_6B74                    ; $6B71
        CLRA                               ; $6B73

loc_6B74:
        STA    >$B857                      ; $6B74

loc_6B77:
        TST    <$5E                        ; $6B77
        LBEQ   NOLASER                     ; $6B79
        JMP    >loc_5C00                   ; $6B7D

sub_6B80:
        PSHS   A,CC                        ; $6B80
        TST    <$A4                        ; $6B82
        BEQ    loc_6B94                    ; $6B84
        TST    <$21                        ; $6B86
        BEQ    loc_6B94                    ; $6B88
        TST    <$B1                        ; $6B8A
        BNE    loc_6B94                    ; $6B8C
        TST    <$AC                        ; $6B8E
        BNE    loc_6B94                    ; $6B90
        PULS   CC,A,PC                     ; $6B92

loc_6B94:
        CLR    <$21                        ; $6B94
        PULS   CC,A                        ; $6B96
        JMP    >wait_monitor_tick                   ; $6B98

sub_6B9B:
        PSHS   A,CC                        ; $6B9B
        TST    <$21                        ; $6B9D
        BEQ    loc_6BAA                    ; $6B9F
        CLR    <$21                        ; $6BA1
        TST    <$AF                        ; $6BA3
        BNE    loc_6BAA                    ; $6BA5
        JSR    >wait_monitor_tick                   ; $6BA7

loc_6BAA:
        PULS   CC,A                        ; $6BAA
        JMP    >UPLOADLASER                ; $6BAC

sub_6BAF:
        TST    <$42                        ; $6BAF
        BEQ    loc_6BFB                    ; $6BB1
        LDA    <$67                        ; $6BB3
        BNE    loc_6BFE                    ; $6BB5
        LDA    <$05                        ; $6BB7
        CMPA   #$D8                        ; $6BB9
        BCS    loc_6BFB                    ; $6BBB
        BSR    sub_6BC4                    ; $6BBD
        JSR    >sub_888A                   ; $6BBF
        BRA    loc_6BFB                    ; $6BC2

sub_6BC4:
        CLRA                               ; $6BC4
        LDB    <$2B                        ; $6BC5
        ADDD   <$03                        ; $6BC7
        ADDD   #$000A                      ; $6BC9
        ANDA   #$07                        ; $6BCC
        ANDB   #$F8                        ; $6BCE
        LDX    #$508F                      ; $6BD0
        LDY    #$89BE                      ; $6BD3

loc_6BD7:
        PSHS   D                           ; $6BD7
        LDA    ,X                          ; $6BD9
        CMPA   #$02                        ; $6BDB
        BNE    loc_6BEC                    ; $6BDD
        CLR    ,X                          ; $6BDF
        PULS   D                           ; $6BE1
        STD    ,Y                          ; $6BE3
        ADDD   #$0010                      ; $6BE5
        ANDA   #$07                        ; $6BE8
        BRA    loc_6BEE                    ; $6BEA

loc_6BEC:
        PULS   D                           ; $6BEC

loc_6BEE:
        LEAY   <<$2,Y                      ; $6BEE
        LEAX   <<$1,X                      ; $6BF0
        CMPX   #$5099                      ; $6BF2
        BNE    loc_6BD7                    ; $6BF5
        RTS                                ; $6BF7
        FCB     $42,$0F,$99 ; $6BF8

loc_6BFB:
        JMP    >loc_5254                   ; $6BFB

loc_6BFE:
        LDX    #$508F                      ; $6BFE
        LDA    #$01                        ; $6C01

loc_6C03:
        LDB    ,X                          ; $6C03
        CMPB   #$02                        ; $6C05
        BNE    loc_6C0D                    ; $6C07
        STA    ,X                          ; $6C09
        INC    <$43                        ; $6C0B

loc_6C0D:
        LEAX   <<$1,X                      ; $6C0D
        CMPX   #$5099                      ; $6C0F
        BNE    loc_6C03                    ; $6C12
        CLR    <$42                        ; $6C14
        BRA    loc_6BFB                    ; $6C16

loc_6C18:
        TST    >$8990                      ; $6C18
        BNE    loc_6C2F                    ; $6C1B
        LDX    #$8991                      ; $6C1D

loc_6C20:
        LDA    <<$4,X                      ; $6C20
        CMPA   #$01                        ; $6C22
        BEQ    loc_6C99                    ; $6C24
        LEAX   <<$5,X                      ; $6C26
        CMPX   #$89BE                      ; $6C28
        BNE    loc_6C20                    ; $6C2B
        INC    <$99                        ; $6C2D

loc_6C2F:
        RTS                                ; $6C2F

loc_6C30:
        CLR    <$42                        ; $6C30
        LDD    #$010A                      ; $6C32
        JMP    >loc_5D69                   ; $6C35

loc_6C38:
        TST    <$42                        ; $6C38
        BEQ    loc_6C41                    ; $6C3A
        JSR    >sub_6BC4                   ; $6C3C
        CLR    <$42                        ; $6C3F

loc_6C41:
        JSR    >sub_5C9D                   ; $6C41
        JMP    >loc_67E7                   ; $6C44

loc_6C47:
        ; X is still an interleaved landscape, U is a packed sprite.
        LEAU   A,U
composite_ground_row:
        LDA    ,X
        ANDA   ,U+
        STA    ,Y+
        LEAX   <<8,X
        DECB
        BNE    composite_ground_row
        JMP    >loc_B986

; Select the glyph through a borrowed screen cell and invoke the PCG
; writer. The scratch selector and PIA state are restored by the helper.
load_one_glyph:
        PSHS   U,X,D                       ; $6C57
        LDX    #$BEAA                      ; $6C59
        JMP    >menu_font_upload           ; $6C5C

; Set MON_LINES to zero for the display transition, then use the
; existing monitor-timed blanking path.
blank_to_menu:
        JSR    >begin_display_transition   ; $6C5F
        JMP    >clear_screen               ; $6C62

loc_6C65:
        LDA    #$10                        ; $6C65
        STA    >MON_LINES                  ; $6C67
        JMP    >wait_monitor_tick                   ; $6C6A
        FCB     $83,$6B,$70,$00,$00,$00,$00,$AA,$7E,$7F,$BA ; $6C6D

loc_6C78:
        LDA    #$01                        ; $6C78
        STA    ,U                          ; $6C7A
        INC    <$43                        ; $6C7C
        CLR    <<-$4,X                     ; $6C7E
        RTS                                ; $6C80

sub_6C81:
        JSR    >sub_6C91                   ; $6C81
        LDA    B,X                         ; $6C84
        CMPA   #$01                        ; $6C86
        BEQ    loc_6C90                    ; $6C88
        LDA    #$01                        ; $6C8A
        STA    B,X                         ; $6C8C
        INC    <$43                        ; $6C8E

loc_6C90:
        RTS                                ; $6C90

sub_6C91:
        LDB    <<$2,U                      ; $6C91
        ANDB   #$0F                        ; $6C93
        LDX    #$508F                      ; $6C95
        RTS                                ; $6C98

loc_6C99:
        JMP    >loc_B9C9                   ; $6C99
        FCB     $39,$FF,$FF,$FF ; $6C9C

loc_6CA0:
        JSR    >clear_screen               ; $6CA0
        LDY    #$BC5C                      ; $6CA3
        LDA    #$21                        ; $6CA7

loc_6CA9:
        PSHS   A                           ; $6CA9
        LDX    #$6902                      ; $6CAB
        LDD    #$FFFF                      ; $6CAE
        STD    ,X++                        ; $6CB1
        STD    ,X++                        ; $6CB3
        LDB    ,Y+                         ; $6CB5

loc_6CB7:
        ASLB                               ; $6CB7
        BCC    loc_6CBC                    ; $6CB8
        LDA    ,Y+                         ; $6CBA

loc_6CBC:
        STA    ,X+                         ; $6CBC
        CMPX   #$690E                      ; $6CBE
        BNE    loc_6CB7                    ; $6CC1
        LDD    #$FFFF                      ; $6CC3
        STD    ,X++                        ; $6CC6
        STD    ,X++                        ; $6CC8
        PULS   A                           ; $6CCA
        PSHS   Y                           ; $6CCC
        LDY    #$6902                      ; $6CCE
        JSR    >sub_B359                   ; $6CD2
        PULS   Y                           ; $6CD5
        INCA                               ; $6CD7
        CMPA   #$45                        ; $6CD8
        BNE    loc_6CA9                    ; $6CDA
        JMP    >loc_B3F7                   ; $6CDC
        FCB     $66,$65 ; $6CDF

sub_6CE1:
        LDX    #$5062                      ; $6CE1
        LDA    <$2A                        ; $6CE4
        JSR    >sub_5857                   ; $6CE6
        LDX    #$507E                      ; $6CE9
        LDA    <$85                        ; $6CEC
        JSR    >sub_5857                   ; $6CEE
        JMP    >loc_B65C                   ; $6CF1
        FCB     $7F ; $6CF4

loc_6CF5:
        LDA    B,X                         ; $6CF5
        PSHS   B                           ; $6CF7
        LDB    <$A4                        ; $6CF9
        LDX    #$B16F                      ; $6CFB
        CMPA   #$58                        ; $6CFE
        BNE    loc_6D12                    ; $6D00
        PSHS   X,D                         ; $6D02
        JSR    >sub_6D17                   ; $6D04
        PULS   D,X                         ; $6D07
        LDA    #$4C                        ; $6D09
        STA    B,X                         ; $6D0B
        LDA    #$58                        ; $6D0D
        JMP    >loc_AC9B                   ; $6D0F

loc_6D12:
        STA    B,X                         ; $6D12
        JMP    >loc_AC9B                   ; $6D14

sub_6D17:
        LDX    >$6849                      ; $6D17
        BEQ    loc_6D29                    ; $6D1A
        LDD    ,X                          ; $6D1C
        CMPD   >$6847                      ; $6D1E
        BNE    loc_6D29                    ; $6D22
        LDD    #$2020                      ; $6D24
        STD    ,X                          ; $6D27

loc_6D29:
        LDD    #$0000                      ; $6D29
        STD    >$6849                      ; $6D2C
        RTS                                ; $6D2F

sub_6D30:
        LEAY   <<-$1,Y                     ; $6D30
        LDB    ,Y                          ; $6D32
        LDX    #$ADB2                      ; $6D34
        LDA    B,X                         ; $6D37
        CMPA   #$58                        ; $6D39
        BEQ    loc_6D57                    ; $6D3B
        LDU    #$AE32                      ; $6D3D
        LDA    A,U                         ; $6D40
        CMPA   <$A5                        ; $6D42
        BEQ    sub_6D30                    ; $6D44
        LDA    B,X                         ; $6D46
        LDU    #$AD32                      ; $6D48
        PSHS   B                           ; $6D4B
        LDB    #$FF                        ; $6D4D
        STB    A,U                         ; $6D4F
        PULS   B                           ; $6D51
        LDA    #$58                        ; $6D53
        STA    B,X                         ; $6D55

loc_6D57:
        TFR    B,A                         ; $6D57
        RTS                                ; $6D59

sub_6D5A:
        PSHS   U,Y,X                       ; $6D5A
        JSR    >sub_62A5                   ; $6D5C
        LDD    >$6847                      ; $6D5F
        BEQ    loc_6D7D                    ; $6D62
        LDX    #$ADB2                      ; $6D64
        LDA    A,X                         ; $6D67
        CMPA   #$58                        ; $6D69
        BNE    loc_6D7D                    ; $6D6B
        LDA    B,X                         ; $6D6D
        CMPA   #$58                        ; $6D6F
        BNE    loc_6D7D                    ; $6D71
        LDA    >$684B                      ; $6D73
        CMPA   >$684C                      ; $6D76
        BEQ    loc_6DAE                    ; $6D79
        BRA    loc_6D8D                    ; $6D7B

loc_6D7D:
        LDY    #$ACF2                      ; $6D7D
        JSR    >sub_6D30                   ; $6D81
        STA    >$6847                      ; $6D84
        JSR    >sub_6D30                   ; $6D87
        STA    >$6848                      ; $6D8A

loc_6D8D:
        LDA    >$684B                      ; $6D8D
        STA    >$684C                      ; $6D90
        LDY    #$6DF8                      ; $6D93
        TSTA                               ; $6D97
        BNE    loc_6D9E                    ; $6D98
        LDY    #$6DE8                      ; $6D9A

loc_6D9E:
        LDA    >$6847                      ; $6D9E
        JSR    >sub_6665                   ; $6DA1
        LDY    #$6E08                      ; $6DA4
        LDA    >$6848                      ; $6DA8
        JSR    >sub_6665                   ; $6DAB

loc_6DAE:
        LDD    >$6847                      ; $6DAE
        PULS   X,Y,U,PC                    ; $6DB1

loc_6DB3:
        CLR    >$68B3                      ; $6DB3
        LDD    #$0000                      ; $6DB6
        STD    >$6847                      ; $6DB9
        STD    >$6849                      ; $6DBC
        FCB     $39,$2B,$3E,$3E,$2B,$2D,$35,$20,$41,$2B,$40,$2F ; $6DBF
        FCB     $20,$FF,$2D,$39,$37,$3A,$36,$2F,$3E,$2F,$2E,$FF ; $6DCB
        FCB     $2C,$39,$38,$3F,$3D,$20,$42,$20,$FF,$32,$3F,$37 ; $6DD7
        FCB     $2B,$38,$3D,$20,$FF,$FF,$FF,$FF,$FF,$FF,$11,$D7 ; $6DE3
        FCB     $11,$7D,$11,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $6DEF
        FCB     $FF,$FF,$11,$75,$15,$D5,$11,$FF,$FF,$FF,$FF,$FF ; $6DFB
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$1F,$5F,$5F,$5F,$1F,$FF ; $6E07
        FCB     $FF,$FF,$FF,$FF,$FF,$7E,$58,$FB ; $6E13

loc_6E1B:
        LDD    ,Y                          ; $6E1B
        ADDD   #$0004                      ; $6E1D
        STD    <$59                        ; $6E20
        LDA    #$F4                        ; $6E22
        STA    <$5C                        ; $6E24
        LDA    #$0E                        ; $6E26
        STA    <$46                        ; $6E28
        JMP    >loc_6C78                   ; $6E2A

sub_6E2D:
        CLR    >$6C73                      ; $6E2D
        JMP    >loc_6730                   ; $6E30
        FCB     $B1,$26,$E7,$39 ; $6E33

loc_6E37:
        STY    >$5D5A                      ; $6E37
        LDA    #$FF                        ; $6E3B

loc_6E3D:
        STA    >$5D5E                      ; $6E3D
        LDX    #$5D52                      ; $6E40
        LDD    #$FFFF                      ; $6E43
        STD    ,X++                        ; $6E46
        STD    ,X++                        ; $6E48
        STD    ,X++                        ; $6E4A
        STD    ,X                          ; $6E4C
        LDU    #$8A52                      ; $6E4E
        LDY    #$91AB                      ; $6E51

loc_6E55:
        CMPU   >$5D5A                      ; $6E55
        LBEQ   loc_B59B                    ; $6E59
        LDX    ,U++                        ; $6E5D
        LDA    ,U+                         ; $6E5F
        BPL    loc_6EA1                    ; $6E61
        ANDA   >$5D5E                      ; $6E63
        ANDA   #$7F                        ; $6E66
        STA    >$5D5F                      ; $6E68
        LSRA                               ; $6E6B
        PSHS   X                           ; $6E6C
        JSR    >sub_9045                   ; $6E6E
        BRA    loc_6E73                    ; $6E71

loc_6E73:
        PULS   X                           ; $6E73
        STA    >$5D60                      ; $6E75
        BITA   #$01                        ; $6E78
        BEQ    loc_6E89                    ; $6E7A
        LDA    >$5D5F                      ; $6E7C
        JSR    >sub_AB98                   ; $6E7F
        BCS    loc_6EA6                    ; $6E82
        JSR    >sub_663E                   ; $6E84
        BCC    loc_6EA6                    ; $6E87

loc_6E89:
        LDA    >$5D60                      ; $6E89
        BITA   #$02                        ; $6E8C
        BEQ    loc_6E55                    ; $6E8E
        LEAX   <$20,X                      ; $6E90
        CMPX   #$C000                      ; $6E93
        BCC    loc_6E55                    ; $6E96
        LDA    >$5D5F                      ; $6E98
        INCA                               ; $6E9B
        JSR    >sub_AB98                   ; $6E9C
        BCS    loc_6EA6                    ; $6E9F

loc_6EA1:
        JSR    >sub_663E                   ; $6EA1
        BCS    loc_6E55                    ; $6EA4

loc_6EA6:
        LDA    >$5D5E                      ; $6EA6
        CMPA   #$FF                        ; $6EA9
        BNE    loc_6EB1                    ; $6EAB
        LDA    #$FD                        ; $6EAD
        BRA    loc_6E3D                    ; $6EAF

loc_6EB1:
        LDA    #$F9                        ; $6EB1
        BRA    loc_6E3D                    ; $6EB3

sub_6EB5:
        LDA    <$08                        ; $6EB5
        COMA                               ; $6EB7
        BITA   #$03                        ; $6EB8
        BNE    loc_6EC0                    ; $6EBA
        CMPB   #$02                        ; $6EBC
        BNE    loc_6ECC                    ; $6EBE

loc_6EC0:
        LDA    ,X                          ; $6EC0
        EORA   ,U                          ; $6EC2
        STA    ,U                          ; $6EC4
        LDA    <<$1,X                      ; $6EC6
        EORA   <<$1,U                      ; $6EC8
        STA    <<$1,U                      ; $6ECA

loc_6ECC:
        RTS                                ; $6ECC
        FCB     $E7,$FF,$F7,$FF,$F3,$FF,$E3,$FF,$F3,$FF,$FB,$FF ; $6ECD
        FCB     $F9,$FF,$F1,$FF,$F9,$FF,$FD,$FF,$FC,$FF,$F8,$FF ; $6ED9
        FCB     $FC,$FF,$FE,$FF,$FE,$7F,$FC,$7F,$FE,$7F,$FF,$7F ; $6EE5
        FCB     $FF,$3F,$FE,$3F,$FF,$3F,$FF,$BF,$FF,$9F,$FF,$1F ; $6EF1
        FCB     $FF,$9F,$FF,$DF,$FF,$CF,$FF,$8F,$FF,$CF,$FF,$EF ; $6EFD
        FCB     $FF,$E7,$FF,$C7 ; $6F09

loc_6F0D:
        TST    <<-$4,X                     ; $6F0D
        BEQ    loc_6F51                    ; $6F0F
        SUBA   #$F2                        ; $6F11
        CMPA   #$08                        ; $6F13
        BCC    loc_6F51                    ; $6F15
        LDU    #$508F                      ; $6F17
        LDY    #$89BE                      ; $6F1A

loc_6F1E:
        LDA    ,U                          ; $6F1E
        ANDA   #$03                        ; $6F20
        BNE    loc_6F47                    ; $6F22
        BRA    loc_6F38                    ; $6F24

loc_6F26:
        CMPA   #$02                        ; $6F26
        BEQ    loc_6F31                    ; $6F28
        CMPA   #$05                        ; $6F2A
        BCC    loc_6F31                    ; $6F2C
        JMP    >loc_88D8                   ; $6F2E

loc_6F31:
        JMP    >loc_88DE                   ; $6F31
        FCB     $81,$05,$27,$0F ; $6F34

loc_6F38:
        LDD    ,Y                          ; $6F38
        SUBD   ,X                          ; $6F3A
        ADDD   #$0002                      ; $6F3C
        ANDA   #$07                        ; $6F3F
        BNE    loc_6F47                    ; $6F41
        CMPB   <<$4,X                      ; $6F43
        BCS    loc_6F52                    ; $6F45

loc_6F47:
        LEAY   <<$2,Y                      ; $6F47
        LEAU   <<$1,U                      ; $6F49
        CMPU   #$5099                      ; $6F4B
        BNE    loc_6F1E                    ; $6F4F

loc_6F51:
        RTS                                ; $6F51

loc_6F52:
        JMP    >loc_6E1B                   ; $6F52

loc_6F55:
        LDA    <$04                        ; $6F55
        NEGA                               ; $6F57
        ANDA   #$07                        ; $6F58
        STA    <$3D                        ; $6F5A
        CMPA   <$3C                        ; $6F5C
        BEQ    loc_6F8A                    ; $6F5E
        PSHS   Y,X,B                       ; $6F60
        LDB    #$08                        ; $6F62
        MUL                                ; $6F64
        LDX    #$6ECD                      ; $6F65
        LEAX   D,X                         ; $6F68
        LDY    #$89DA                      ; $6F6A
        LDD    ,X++                        ; $6F6E
        STD    ,Y++                        ; $6F70
        LDD    ,X++                        ; $6F72
        STD    ,Y++                        ; $6F74
        LDD    ,X++                        ; $6F76
        STD    ,Y++                        ; $6F78
        LDD    ,X                          ; $6F7A
        STD    ,Y++                        ; $6F7C
        STD    ,Y++                        ; $6F7E
        LDD    <<-$6,X                     ; $6F80
        STD    ,Y++                        ; $6F82
        STD    ,Y++                        ; $6F84
        STD    ,Y++                        ; $6F86
        PULS   B,X,Y                       ; $6F88

loc_6F8A:
        RTS                                ; $6F8A

loc_6F8B:
        LDX    #$A596                      ; $6F8B
        LDD    #$FFFF                      ; $6F8E

loc_6F91:
        STD    ,X++                        ; $6F91
        STD    ,X++                        ; $6F93
        STD    ,X++                        ; $6F95
        STD    ,X++                        ; $6F97
        STD    ,X++                        ; $6F99
        STD    ,X++                        ; $6F9B
        STD    ,X++                        ; $6F9D
        STD    ,X++                        ; $6F9F
        CMPX   #$A696                      ; $6FA1
        BNE    loc_6F91                    ; $6FA4
        JMP    >loc_A11E                   ; $6FA6

loc_6FA9:
        LDA    #$07                        ; $6FA9
        STA    >PIA_PORT_B                 ; $6FAB
        ANDCC  #$BF                        ; $6FAE
        RTS                                ; $6FB0
        FCB     $20 ; $6FB1

; Resident ship pattern data. Retain the byte layout used by the PCG paths.
SHIPART:
        FCB     $FF,$E7,$FF,$FF,$FF,$C3,$BF,$FF,$FF,$81,$3F,$FF ; $6FB2
        FCB     $E8,$03,$5F,$FF,$00,$01,$3F,$FF,$FE,$07,$BF,$FF ; $6FBE
        FCB     $FF,$F3,$FF,$FF,$FF,$E1,$DF,$FF,$FF,$C0,$9F,$FF ; $6FCA
        FCB     $F4,$01,$AF,$FF,$80,$00,$9F,$FF,$FF,$03,$DF,$FF ; $6FD6
        FCB     $FF,$F9,$FF,$FF,$FF,$F0,$EF,$FF,$FF,$E0,$4F,$FF ; $6FE2
        FCB     $FA,$00,$D7,$FF,$C0,$00,$4F,$FF,$FF,$81,$EF,$FF ; $6FEE
        FCB     $FF,$FC,$FF,$FF,$FF,$F8,$77,$FF,$FF,$F0,$27,$FF ; $6FFA
        FCB     $FD,$00,$6B,$FF,$E0,$00,$27,$FF,$FF,$C0,$F7,$FF ; $7006
        FCB     $FF,$FE,$7F,$FF,$FF,$FC,$3B,$FF,$FF,$F8,$13,$FF ; $7012
        FCB     $FE,$80,$35,$FF,$F0,$00,$13,$FF,$FF,$E0,$7B,$FF ; $701E
        FCB     $FF,$FF,$3F,$FF,$FF,$FE,$1D,$FF,$FF,$FC,$09,$FF ; $702A
        FCB     $FF,$40,$1A,$FF,$F8,$00,$09,$FF,$FF,$F0,$3D,$FF ; $7036
        FCB     $FF,$FF,$9F,$FF,$FF,$FF,$0E,$FF,$FF,$FE,$04,$FF ; $7042
        FCB     $FF,$A0,$0D,$7F,$FC,$00,$04,$FF,$FF,$F8,$1E,$FF ; $704E
        FCB     $FF,$FF,$CF,$FF,$FF,$FF,$87,$7F,$FF,$FF,$02,$7F ; $705A
        FCB     $FF,$D0,$06,$BF,$FE,$00,$02,$7F,$FF,$FC,$0F,$7F ; $7066
        FCB     $FF,$E7,$FF,$FF,$FF,$C3,$AF,$FF,$FF,$81,$17,$FF ; $7072
        FCB     $E8,$03,$24,$FF,$00,$01,$1B,$FF,$FE,$07,$AF,$FF ; $707E
        FCB     $FF,$F3,$FF,$FF,$FF,$E1,$D7,$FF,$FF,$C0,$8B,$FF ; $708A
        FCB     $F4,$01,$92,$7F,$80,$00,$8D,$FF,$FF,$03,$D7,$FF ; $7096
        FCB     $FF,$F9,$FF,$FF,$FF,$F0,$EB,$FF,$FF,$E0,$45,$FF ; $70A2
        FCB     $FA,$00,$C9,$3F,$C0,$00,$46,$FF,$FF,$81,$EB,$FF ; $70AE
        FCB     $FF,$FC,$FF,$FF,$FF,$F8,$75,$FF,$FF,$F0,$22,$FF ; $70BA
        FCB     $FD,$00,$64,$9F,$E0,$00,$23,$7F,$FF,$C0,$F5,$FF ; $70C6
        FCB     $FF,$FE,$7F,$FF,$FF,$FC,$3A,$FF,$FF,$F8,$11,$7F ; $70D2
        FCB     $FE,$80,$32,$4F,$F0,$00,$11,$BF,$FF,$E0,$7A,$FF ; $70DE
        FCB     $FF,$FF,$3F,$FF,$FF,$FE,$1D,$7F,$FF,$FC,$08,$BF ; $70EA
        FCB     $FF,$40,$19,$27,$F8,$00,$08,$DF,$FF,$F0,$3D,$7F ; $70F6
        FCB     $FF,$FF,$9F,$FF,$FF,$FF,$0E,$BF,$FF,$FE,$04,$5F ; $7102
        FCB     $FF,$A0,$0C,$93,$FC,$00,$04,$6F,$FF,$F8,$1E,$BF ; $710E
        FCB     $FF,$FF,$CF,$FF,$FF,$FF,$87,$5F,$FF,$FF,$02,$2F ; $711A
        FCB     $FF,$D0,$06,$49,$FE,$00,$02,$37,$FF,$FC,$0F,$5F ; $7126
        FCB     $FF,$E7,$FF,$FF,$FF,$C3,$9F,$FF,$FF,$81,$2B,$FF ; $7132
        FCB     $E8,$03,$55,$FF,$00,$01,$27,$FF,$FE,$07,$9F,$FF ; $713E
        FCB     $FF,$F3,$FF,$FF,$FF,$E1,$CF,$FF,$FF,$C0,$95,$FF ; $714A
        FCB     $F4,$01,$AA,$FF,$80,$00,$93,$FF,$FF,$03,$CF,$FF ; $7156
        FCB     $FF,$F9,$FF,$FF,$FF,$F0,$E7,$FF,$FF,$E0,$4A,$FF ; $7162
        FCB     $FA,$00,$D5,$7F,$C0,$00,$49,$FF,$FF,$81,$E7,$FF ; $716E
        FCB     $FF,$FC,$FF,$FF,$FF,$F8,$73,$FF,$FF,$F0,$25,$7F ; $717A
        FCB     $FD,$00,$6A,$BF,$E0,$00,$24,$FF,$FF,$C0,$F3,$FF ; $7186
        FCB     $FF,$FE,$7F,$FF,$FF,$FC,$39,$FF,$FF,$F8,$12,$BF ; $7192
        FCB     $FE,$80,$35,$5F,$F0,$00,$12,$7F,$FF,$E0,$79,$FF ; $719E
        FCB     $FF,$FF,$3F,$FF,$FF,$FE,$1C,$FF,$FF,$FC,$09,$5F ; $71AA
        FCB     $FF,$40,$1A,$AF,$F8,$00,$09,$3F,$FF,$F0,$3C,$FF ; $71B6
        FCB     $FF,$FF,$9F,$FF,$FF,$FF,$0E,$7F,$FF,$FE,$04,$AF ; $71C2
        FCB     $FF,$A0,$0D,$57,$FC,$00,$04,$9F,$FF,$F8,$1E,$7F ; $71CE
        FCB     $FF,$FF,$CF,$FF,$FF,$FF,$87,$3F,$FF,$FF,$02,$57 ; $71DA
        FCB     $FF,$D0,$06,$AB,$FE,$00,$02,$4F,$FF,$FC,$0F,$3F ; $71E6
        FCB     $FF,$E7,$FF,$FF,$FF,$C3,$BF,$FF,$FF,$81,$15,$FF ; $71F2
        FCB     $E8,$03,$2A,$FF,$00,$01,$4F,$FF,$FE,$07,$BF,$FF ; $71FE
        FCB     $FF,$F3,$FF,$FF,$FF,$E1,$DF,$FF,$FF,$C0,$8A,$FF ; $720A
        FCB     $F4,$01,$95,$7F,$80,$00,$A7,$FF,$FF,$03,$DF,$FF ; $7216
        FCB     $FF,$F9,$FF,$FF,$FF,$F0,$EF,$FF,$FF,$E0,$45,$7F ; $7222
        FCB     $FA,$00,$CA,$BF,$C0,$00,$53,$FF,$FF,$81,$EF,$FF ; $722E
        FCB     $FF,$FC,$FF,$FF,$FF,$F8,$77,$FF,$FF,$F0,$22,$BF ; $723A
        FCB     $FD,$00,$65,$5F,$E0,$00,$29,$FF,$FF,$C0,$F7,$FF ; $7246
        FCB     $FF,$FE,$7F,$FF,$FF,$FC,$3B,$FF,$FF,$F8,$11,$5F ; $7252
        FCB     $FE,$80,$32,$AF,$F0,$00,$14,$FF,$FF,$E0,$7B,$FF ; $725E
        FCB     $FF,$FF,$3F,$FF,$FF,$FE,$1D,$FF,$FF,$FC,$08,$AF ; $726A
        FCB     $FF,$40,$19,$57,$F8,$00,$0A,$7F,$FF,$F0,$3D,$FF ; $7276
        FCB     $FF,$FF,$9F,$FF,$FF,$FF,$0E,$FF,$FF,$FE,$04,$57 ; $7282
        FCB     $FF,$A0,$0C,$AB,$FC,$00,$05,$3F,$FF,$F8,$1E,$FF ; $728E
        FCB     $FF,$FF,$CF,$FF,$FF,$FF,$87,$7F,$FF,$FF,$02,$2B ; $729A
        FCB     $FF,$D0,$06,$55,$FE,$00,$02,$9F,$FF,$FC,$0F,$7F ; $72A6
        FCB     $FF,$E7,$FF,$FF,$FF,$C3,$AF,$FF,$FF,$81,$57,$FF ; $72B2
        FCB     $E8,$03,$14,$FF,$00,$01,$1B,$FF,$FE,$07,$BF,$FF ; $72BE
        FCB     $FF,$F3,$FF,$FF,$FF,$E1,$D7,$FF,$FF,$C0,$AB,$FF ; $72CA
        FCB     $F4,$01,$8A,$7F,$80,$00,$8D,$FF,$FF,$03,$DF,$FF ; $72D6
        FCB     $FF,$F9,$FF,$FF,$FF,$F0,$EB,$FF,$FF,$E0,$55,$FF ; $72E2
        FCB     $FA,$00,$C5,$3F,$C0,$00,$46,$FF,$FF,$81,$EF,$FF ; $72EE
        FCB     $FF,$FC,$FF,$FF,$FF,$F8,$75,$FF,$FF,$F0,$2A,$FF ; $72FA
        FCB     $FD,$00,$62,$9F,$E0,$00,$23,$7F,$FF,$C0,$F7,$FF ; $7306
        FCB     $FF,$FE,$7F,$FF,$FF,$FC,$3A,$FF,$FF,$F8,$15,$7F ; $7312
        FCB     $FE,$80,$31,$4F,$F0,$00,$11,$BF,$FF,$E0,$7B,$FF ; $731E
        FCB     $FF,$FF,$3F,$FF,$FF,$FE,$1D,$7F,$FF,$FC,$0A,$BF ; $732A
        FCB     $FF,$40,$18,$A7,$F8,$00,$08,$DF,$FF,$F0,$3D,$FF ; $7336
        FCB     $FF,$FF,$9F,$FF,$FF,$FF,$0E,$BF,$FF,$FE,$05,$5F ; $7342
        FCB     $FF,$A0,$0C,$53,$FC,$00,$04,$6F,$FF,$F8,$1E,$FF ; $734E
        FCB     $FF,$FF,$CF,$FF,$FF,$FF,$87,$5F,$FF,$FF,$02,$AF ; $735A
        FCB     $FF,$D0,$06,$29,$FE,$00,$02,$37,$FF,$FC,$0F,$7F ; $7366
        FCB     $FF,$E7,$FF,$FF,$FD,$C3,$FF,$FF,$FC,$81,$FF,$FF ; $7372
        FCB     $FA,$C0,$17,$FF,$FC,$80,$00,$FF,$FD,$E0,$7F,$FF ; $737E
        FCB     $FF,$F3,$FF,$FF,$FE,$E1,$FF,$FF,$FE,$40,$FF,$FF ; $738A
        FCB     $FD,$60,$0B,$FF,$FE,$40,$00,$7F,$FE,$F0,$3F,$FF ; $7396
        FCB     $FF,$F9,$FF,$FF,$FF,$70,$FF,$FF,$FF,$20,$7F,$FF ; $73A2
        FCB     $FE,$B0,$05,$FF,$FF,$20,$00,$3F,$FF,$78,$1F,$FF ; $73AE
        FCB     $FF,$FC,$FF,$FF,$FF,$B8,$7F,$FF,$FF,$90,$3F,$FF ; $73BA
        FCB     $FF,$58,$02,$FF,$FF,$90,$00,$1F,$FF,$BC,$0F,$FF ; $73C6
        FCB     $FF,$FE,$7F,$FF,$FF,$DC,$3F,$FF,$FF,$C8,$1F,$FF ; $73D2
        FCB     $FF,$AC,$01,$7F,$FF,$C8,$00,$0F,$FF,$DE,$07,$FF ; $73DE
        FCB     $FF,$FF,$3F,$FF,$FF,$EE,$1F,$FF,$FF,$E4,$0F,$FF ; $73EA
        FCB     $FF,$D6,$00,$BF,$FF,$E4,$00,$07,$FF,$EF,$03,$FF ; $73F6
        FCB     $FF,$FF,$9F,$FF,$FF,$F7,$0F,$FF,$FF,$F2,$07,$FF ; $7402
        FCB     $FF,$EB,$00,$5F,$FF,$F2,$00,$03,$FF,$F7,$81,$FF ; $740E
        FCB     $FF,$FF,$CF,$FF,$FF,$FB,$87,$FF,$FF,$F9,$03,$FF ; $741A
        FCB     $FF,$F5,$80,$2F,$FF,$F9,$00,$01,$FF,$FB,$C0,$FF ; $7426
        FCB     $FF,$E7,$FF,$FF,$F5,$C3,$FF,$FF,$E8,$81,$FF,$FF ; $7432
        FCB     $24,$C0,$17,$FF,$D8,$80,$00,$FF,$F5,$E0,$7F,$FF ; $743E
        FCB     $FF,$F3,$FF,$FF,$FA,$E1,$FF,$FF,$F4,$40,$FF,$FF ; $744A
        FCB     $92,$60,$0B,$FF,$EC,$40,$00,$7F,$FA,$F0,$3F,$FF ; $7456
        FCB     $FF,$F9,$FF,$FF,$FD,$70,$FF,$FF,$FA,$20,$7F,$FF ; $7462
        FCB     $C9,$30,$05,$FF,$F6,$20,$00,$3F,$FD,$78,$1F,$FF ; $746E
        FCB     $FF,$FC,$FF,$FF,$FE,$B8,$7F,$FF,$FD,$10,$3F,$FF ; $747A
        FCB     $E4,$98,$02,$FF,$FB,$10,$00,$1F,$FE,$BC,$0F,$FF ; $7486
        FCB     $FF,$FE,$7F,$FF,$FF,$5C,$3F,$FF,$FE,$88,$1F,$FF ; $7492
        FCB     $F2,$4C,$01,$7F,$FD,$88,$00,$0F,$FF,$5E,$07,$FF ; $749E
        FCB     $FF,$FF,$3F,$FF,$FF,$AE,$1F,$FF,$FF,$44,$0F,$FF ; $74AA
        FCB     $F9,$26,$00,$BF,$FE,$C4,$00,$07,$FF,$AF,$03,$FF ; $74B6
        FCB     $FF,$FF,$9F,$FF,$FF,$D7,$0F,$FF,$FF,$A2,$07,$FF ; $74C2
        FCB     $FC,$93,$00,$5F,$FF,$62,$00,$03,$FF,$D7,$81,$FF ; $74CE
        FCB     $FF,$FF,$CF,$FF,$FF,$EB,$87,$FF,$FF,$D1,$03,$FF ; $74DA
        FCB     $FE,$49,$80,$2F,$FF,$B1,$00,$01,$FF,$EB,$C0,$FF ; $74E6
        FCB     $FF,$E7,$FF,$FF,$F9,$C3,$FF,$FF,$D4,$81,$FF,$FF ; $74F2
        FCB     $AA,$C0,$17,$FF,$E4,$80,$00,$FF,$F9,$E0,$7F,$FF ; $74FE
        FCB     $FF,$F3,$FF,$FF,$FC,$E1,$FF,$FF,$EA,$40,$FF,$FF ; $750A
        FCB     $D5,$60,$0B,$FF,$F2,$40,$00,$7F,$FC,$F0,$3F,$FF ; $7516
        FCB     $FF,$F9,$FF,$FF,$FE,$70,$FF,$FF,$F5,$20,$7F,$FF ; $7522
        FCB     $EA,$B0,$05,$FF,$F9,$20,$00,$3F,$FE,$78,$1F,$FF ; $752E
        FCB     $FF,$FC,$FF,$FF,$FF,$38,$7F,$FF,$FA,$90,$3F,$FF ; $753A
        FCB     $F5,$58,$02,$FF,$FC,$90,$00,$1F,$FF,$3C,$0F,$FF ; $7546
        FCB     $FF,$FE,$7F,$FF,$FF,$9C,$3F,$FF,$FD,$48,$1F,$FF ; $7552
        FCB     $FA,$AC,$01,$7F,$FE,$48,$00,$0F,$FF,$9E,$07,$FF ; $755E
        FCB     $FF,$FF,$3F,$FF,$FF,$CE,$1F,$FF,$FE,$A4,$0F,$FF ; $756A
        FCB     $FD,$56,$00,$BF,$FF,$24,$00,$07,$FF,$CF,$03,$FF ; $7576
        FCB     $FF,$FF,$9F,$FF,$FF,$E7,$0F,$FF,$FF,$52,$07,$FF ; $7582
        FCB     $FE,$AB,$00,$5F,$FF,$92,$00,$03,$FF,$E7,$81,$FF ; $758E
        FCB     $FF,$FF,$CF,$FF,$FF,$F3,$87,$FF,$FF,$A9,$03,$FF ; $759A
        FCB     $FF,$55,$80,$2F,$FF,$C9,$00,$01,$FF,$F3,$C0,$FF ; $75A6
        FCB     $FF,$E7,$FF,$FF,$FD,$C3,$FF,$FF,$A8,$81,$FF,$FF ; $75B2
        FCB     $54,$C0,$17,$FF,$F2,$80,$00,$FF,$FD,$E0,$7F,$FF ; $75BE
        FCB     $FF,$F3,$FF,$FF,$FE,$E1,$FF,$FF,$D4,$40,$FF,$FF ; $75CA
        FCB     $AA,$60,$0B,$FF,$F9,$40,$00,$7F,$FE,$F0,$3F,$FF ; $75D6
        FCB     $FF,$F9,$FF,$FF,$FF,$70,$FF,$FF,$EA,$20,$7F,$FF ; $75E2
        FCB     $D5,$30,$05,$FF,$FC,$A0,$00,$3F,$FF,$78,$1F,$FF ; $75EE
        FCB     $FF,$FC,$FF,$FF,$FF,$B8,$7F,$FF,$F5,$10,$3F,$FF ; $75FA
        FCB     $EA,$98,$02,$FF,$FE,$50,$00,$1F,$FF,$BC,$0F,$FF ; $7606
        FCB     $FF,$FE,$7F,$FF,$FF,$DC,$3F,$FF,$FA,$88,$1F,$FF ; $7612
        FCB     $F5,$4C,$01,$7F,$FF,$28,$00,$0F,$FF,$DE,$07,$FF ; $761E
        FCB     $FF,$FF,$3F,$FF,$FF,$EE,$1F,$FF,$FD,$44,$0F,$FF ; $762A
        FCB     $FA,$A6,$00,$BF,$FF,$94,$00,$07,$FF,$EF,$03,$FF ; $7636
        FCB     $FF,$FF,$9F,$FF,$FF,$F7,$0F,$FF,$FE,$A2,$07,$FF ; $7642
        FCB     $FD,$53,$00,$5F,$FF,$CA,$00,$03,$FF,$F7,$81,$FF ; $764E
        FCB     $FF,$FF,$CF,$FF,$FF,$FB,$87,$FF,$FF,$51,$03,$FF ; $765A
        FCB     $FE,$A9,$80,$2F,$FF,$E5,$00,$01,$FF,$FB,$C0,$FF ; $7666
        FCB     $FF,$E7,$FF,$FF,$F5,$C3,$FF,$FF,$EA,$81,$FF,$FF ; $7672
        FCB     $28,$C0,$17,$FF,$D8,$80,$00,$FF,$FD,$E0,$7F,$FF ; $767E
        FCB     $FF,$F3,$FF,$FF,$FA,$E1,$FF,$FF,$F5,$40,$FF,$FF ; $768A
        FCB     $94,$60,$0B,$FF,$EC,$40,$00,$7F,$FE,$F0,$3F,$FF ; $7696
        FCB     $FF,$F9,$FF,$FF,$FD,$70,$FF,$FF,$FA,$A0,$7F,$FF ; $76A2
        FCB     $CA,$30,$05,$FF,$F6,$20,$00,$3F,$FF,$78,$1F,$FF ; $76AE
        FCB     $FF,$FC,$FF,$FF,$FE,$B8,$7F,$FF,$FD,$50,$3F,$FF ; $76BA
        FCB     $E5,$18,$02,$FF,$FB,$10,$00,$1F,$FF,$BC,$0F,$FF ; $76C6
        FCB     $FF,$FE,$7F,$FF,$FF,$5C,$3F,$FF,$FE,$A8,$1F,$FF ; $76D2
        FCB     $F2,$8C,$01,$7F,$FD,$88,$00,$0F,$FF,$DE,$07,$FF ; $76DE
        FCB     $FF,$FF,$3F,$FF,$FF,$AE,$1F,$FF,$FF,$54,$0F,$FF ; $76EA
        FCB     $F9,$46,$00,$BF,$FE,$C4,$00,$07,$FF,$EF,$03,$FF ; $76F6
        FCB     $FF,$FF,$9F,$FF,$FF,$D7,$0F,$FF,$FF,$AA,$07,$FF ; $7702
        FCB     $FC,$A3,$00,$5F,$FF,$62,$00,$03,$FF,$F7,$81,$FF ; $770E
        FCB     $FF,$FF,$CF,$FF,$FF,$EB,$87,$FF,$FF,$D5,$03,$FF ; $771A
        FCB     $FE,$51,$80,$2F,$FF,$B1,$00,$01,$FF,$FB,$C0,$FF ; $7726

; Dynamic character and render workspace. Initial bytes are part of the image.
DYNBUF:
; Initialized scratch/graphics workspace. Later initialization writes into this area.
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7732
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $773E
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $774A
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7756
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7762
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $776E
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $777A
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7786
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7792
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $779E
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $77AA
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $77B6
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $77C2
        FCB     $FF,$FF,$FF,$FF ; $77CE

STATICDATA:
        FCB     $20,$00,$01,$02,$03,$04,$05,$06,$FF,$FF,$FF,$FF ; $77D2
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $77DE
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $77EA
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $77F6
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7802
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $780E
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $781A
        FCB     $FF,$FF,$FF,$FE,$FF,$FF,$FF,$FF,$FF,$FF,$FE,$FD ; $7826
        FCB     $FF,$FF,$FF,$FF,$FF,$FE,$FD,$FB,$FF,$FF,$FF,$FF ; $7832
        FCB     $FE,$FD,$FB,$F7,$FF,$FF,$FF,$FE,$FD,$FB,$F7,$EF ; $783E
        FCB     $FF,$FF,$FE,$FD,$FB,$F7,$EF,$DF,$FF,$FE,$FD,$FB ; $784A
        FCB     $F7,$EF,$DF,$BF,$07,$08,$09,$0A,$0B,$0C,$0D,$0E ; $7856
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7862
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FE,$FC ; $786E
        FCB     $FF,$FF,$FF,$FF,$FF,$FE,$FD,$FB,$FF,$FF,$FF,$FF ; $787A
        FCB     $FE,$FD,$FB,$F7,$FF,$FF,$FF,$FE,$FD,$FB,$F7,$EF ; $7886
        FCB     $FF,$FF,$FE,$FD,$FB,$F7,$EF,$DF,$FF,$FE,$FD,$FB ; $7892
        FCB     $F7,$EF,$DF,$BF,$FE,$FD,$FB,$F7,$EF,$DF,$BF,$7F ; $789E
        FCB     $FD,$FB,$F7,$EF,$DF,$BF,$7F,$FF,$FB,$F7,$EF,$DF ; $78AA
        FCB     $BF,$7F,$FF,$FF,$F7,$EF,$DF,$BF,$7F,$FF,$FF,$FF ; $78B6
        FCB     $EF,$DF,$BF,$7F,$FF,$FF,$FF,$FF,$DF,$BF,$7F,$FF ; $78C2
        FCB     $FF,$FF,$FF,$FF,$BF,$7F,$FF,$FF,$FF,$FF,$FF,$FF ; $78CE
        FCB     $7F,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$0F,$10,$11,$12 ; $78DA
        FCB     $13,$14,$15,$16,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $78E6
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$F8,$F0,$E0,$C1 ; $78F2
        FCB     $83,$07,$0F,$1F,$F7,$EF,$DF,$BE,$7D,$FB,$F7,$EF ; $78FE
        FCB     $EF,$DF,$BF,$7F,$FE,$FD,$FB,$F7,$DF,$BF,$7F,$FF ; $790A
        FCB     $FF,$FE,$FD,$FB,$BF,$7F,$FF,$FF,$FF,$FF,$FE,$FD ; $7916
        FCB     $7F,$FF,$FF,$FF,$FF,$FF,$FF,$FE,$FF,$FF,$FF,$FF ; $7922
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $792E
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $793A
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7946
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7952
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $795E
        FCB     $17,$18,$19,$1A,$1B,$1C,$1D,$1E,$FF,$FF,$FF,$FF ; $796A
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7976
        FCB     $3F,$7F,$FF,$FF,$FF,$FF,$FF,$FF,$DF,$BF,$7F,$FF ; $7982
        FCB     $FF,$FF,$FF,$FF,$EF,$DF,$BF,$7F,$FF,$FF,$FF,$FF ; $798E
        FCB     $F7,$EF,$DF,$BF,$7F,$FF,$FF,$FF,$FB,$F7,$EF,$DF ; $799A
        FCB     $BF,$7F,$FF,$FF,$FD,$FB,$F7,$EF,$DF,$BF,$7F,$FF ; $79A6
        FCB     $FE,$FD,$FB,$F7,$EF,$DF,$BF,$7F,$FF,$FE,$FD,$FB ; $79B2
        FCB     $F7,$EF,$DF,$BF,$FF,$FF,$FE,$FD,$FB,$F7,$EF,$DF ; $79BE
        FCB     $FF,$FF,$FF,$FE,$FD,$FB,$F7,$EF,$FF,$FF,$FF,$FF ; $79CA
        FCB     $FE,$FD,$FB,$F7,$FF,$FF,$FF,$FF,$FF,$FE,$FD,$FA ; $79D6
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FE,$FD,$FF,$FF,$FF,$FF ; $79E2
        FCB     $FF,$FF,$FF,$FF,$1F,$21,$22,$23,$24,$25,$26,$27 ; $79EE
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $79FA
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7A06
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7A12
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7A1E
        FCB     $FF,$FF,$FF,$FF,$FF,$FD,$FB,$F7,$FF,$FF,$FF,$FF ; $7A2A
        FCB     $FF,$FA,$F5,$EB,$FF,$FF,$FF,$FF,$FE,$F7,$EE,$DD ; $7A36
        FCB     $7F,$FF,$FF,$FE,$FD,$EF,$DF,$BE,$BF,$7F,$FE,$FD ; $7A42
        FCB     $FB,$DF,$BF,$7F,$DF,$BE,$7D,$FB,$F7,$BF,$7F,$FF ; $7A4E
        FCB     $EE,$DD,$BB,$77,$EF,$7F,$FF,$FF,$F5,$EB,$D7,$AF ; $7A5A
        FCB     $5F,$FF,$FF,$FF,$FB,$F7,$EF,$DF,$BF,$FF,$FF,$FF ; $7A66
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$28,$29,$2A,$2B ; $7A72
        FCB     $2C,$2D,$2E,$2F,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7A7E
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7A8A
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7A96
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7AA2
        FCB     $FF,$FF,$FF,$FF,$EF,$DF,$BF,$FF,$FF,$FF,$FF,$FF ; $7AAE
        FCB     $D7,$AF,$5F,$FF,$FF,$FF,$FF,$FF,$BB,$77,$EF,$7F ; $7ABA
        FCB     $FF,$FF,$FF,$FF,$7D,$FB,$F7,$BF,$7F,$FF,$FF,$FF ; $7AC6
        FCB     $FE,$FD,$FB,$DF,$BF,$7F,$FF,$FF,$FF,$FE,$FD,$EF ; $7AD2
        FCB     $DF,$BF,$7F,$FF,$FF,$FF,$FE,$F7,$EF,$DF,$BF,$7F ; $7ADE
        FCB     $FF,$FF,$FF,$FB,$F7,$EF,$DF,$BF,$FF,$FF,$FF,$FD ; $7AEA
        FCB     $FB,$F7,$EF,$DF,$FF,$FF,$FF,$FE,$FD,$FB,$F7,$EF ; $7AF6
        FCB     $30,$31,$32,$33,$34,$35,$36,$37,$FF,$FF,$FF,$FF ; $7B02
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7B0E
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7B1A
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7B26
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7B32
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7B3E
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7B4A
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FD,$FB,$F7,$EF,$DF ; $7B56
        FCB     $FF,$FF,$FF,$FA,$F5,$EB,$D7,$AF,$FF,$FF,$FF,$F7 ; $7B62
        FCB     $EE,$DD,$BB,$77,$7F,$FF,$FF,$EF,$DF,$BE,$7D,$FB ; $7B6E
        FCB     $BF,$7F,$FF,$DF,$BF,$7F,$FE,$FD,$DF,$BF,$7F,$BF ; $7B7A
        FCB     $7F,$FF,$FF,$FE,$38,$39,$3A,$3B,$3C,$3D,$3E,$3F ; $7B86
        FCB     $FF,$FF,$FE,$FD,$FB,$F7,$EF,$DF,$FF,$FE,$FD,$FB ; $7B92
        FCB     $F7,$EF,$DF,$BF,$FF,$FD,$FB,$F7,$EF,$DF,$BF,$7F ; $7B9E
        FCB     $FF,$FB,$F7,$EF,$DF,$BF,$7F,$FF,$FF,$F7,$EF,$DF ; $7BAA
        FCB     $BF,$7F,$FF,$FF,$FF,$EF,$DF,$BF,$7F,$FF,$FF,$FF ; $7BB6
        FCB     $FF,$DF,$BF,$7F,$FF,$FF,$FF,$FF,$FF,$BF,$7F,$FF ; $7BC2
        FCB     $FF,$FF,$FF,$FF,$FF,$7F,$FF,$FF,$FF,$FF,$FF,$FF ; $7BCE
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$BF,$FF,$FF,$FF ; $7BDA
        FCB     $FF,$FF,$FF,$FF,$5F,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7BE6
        FCB     $EF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$F7,$FF,$FF,$FF ; $7BF2
        FCB     $FF,$FF,$FF,$FF,$FB,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7BFE
        FCB     $FD,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$40,$41,$42,$43 ; $7C0A
        FCB     $44,$45,$46,$47,$BF,$7F,$FE,$FD,$FB,$F7,$EF,$DF ; $7C16
        FCB     $7F,$FF,$FF,$FE,$FD,$FB,$F7,$EF,$FF,$FF,$FF,$FF ; $7C22
        FCB     $FE,$FD,$FB,$F7,$FF,$FF,$FF,$FF,$FF,$FE,$FD,$FB ; $7C2E
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FE,$FD,$FF,$FF,$FF,$FF ; $7C3A
        FCB     $FF,$FF,$FF,$FE,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7C46
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7C52
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7C5E
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7C6A
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7C76
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7C82
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7C8E
        FCB     $48,$49,$4A,$4B,$4C,$4D,$4E,$4F,$BF,$7F,$FF,$FF ; $7C9A
        FCB     $FF,$FF,$FF,$FF,$DF,$BF,$7F,$FF,$FF,$FF,$FF,$FF ; $7CA6
        FCB     $EF,$DF,$BF,$FF,$FF,$FF,$FF,$FF,$F7,$EF,$DF,$FF ; $7CB2
        FCB     $FF,$FF,$FF,$FF,$FB,$F7,$EF,$7F,$FF,$FF,$FF,$FF ; $7CBE
        FCB     $FD,$FB,$F7,$BF,$7F,$FF,$FF,$FF,$FE,$FD,$FB,$DF ; $7CCA
        FCB     $BF,$7F,$FF,$FF,$FF,$FE,$FD,$EF,$DF,$BF,$7F,$FF ; $7CD6
        FCB     $FF,$FF,$FE,$F7,$EF,$DF,$BF,$7F,$FF,$FF,$FF,$FB ; $7CE2
        FCB     $F7,$EF,$DF,$BF,$FF,$FF,$FF,$FC,$F8,$F0,$E0,$C0 ; $7CEE
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7CFA
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7D06
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7D12
        FCB     $FF,$FF,$FF,$FF,$50,$51,$52,$53,$54,$55,$56,$57 ; $7D1E
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7D2A
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7D36
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7D42
        FCB     $FF,$FF,$FF,$FE,$FF,$FF,$FF,$FF,$FF,$FF,$FE,$FD ; $7D4E
        FCB     $FF,$FF,$FF,$FF,$FF,$FE,$FD,$FB,$FF,$FF,$FF,$FF ; $7D5A
        FCB     $FE,$FD,$FB,$F7,$FF,$FF,$FF,$FE,$FD,$FB,$F7,$EF ; $7D66
        FCB     $7F,$FF,$FE,$FD,$FB,$F7,$EF,$DF,$80,$00,$01,$03 ; $7D72
        FCB     $07,$0F,$1F,$3F,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7D7E
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7D8A
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7D96
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$58,$59,$5A,$5B ; $7DA2
        FCB     $5C,$5D,$5E,$5F,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7DAE
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7DBA
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7DC6
        FCB     $C1,$FF,$C1,$83,$C7,$FF,$E3,$FF,$94,$FF,$9C,$7B ; $7DD2
        FCB     $83,$D7,$C1,$FF,$94,$FF,$9C,$4B,$29,$83,$00,$7F ; $7DDE
        FCB     $C1,$FF,$C1,$4B,$01,$C7,$A2,$FF,$D5,$FF,$D5,$7B ; $7DEA
        FCB     $29,$BB,$FF,$FF,$B6,$FF,$B6,$07,$83,$FF,$FF,$FF ; $7DF6
        FCB     $77,$7F,$77,$FF,$C7,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7E02
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7E0E
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7E1A
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7E26
        FCB     $60,$61,$62,$63,$64,$65,$66,$67,$09,$00,$0A,$00 ; $7E32
        FCB     $0B,$00,$0C,$00,$0D,$00,$0E,$00,$0F,$00,$10,$3F ; $7E3E
        FCB     $11,$7F,$18,$BF,$19,$7F,$20,$9F,$21,$7F,$28,$1F ; $7E4A
        FCB     $29,$7F,$30,$1F,$31,$7F,$38,$3F,$39,$7F,$40,$3F ; $7E56
        FCB     $41,$7F,$48,$3F,$49,$7F,$4D,$DF,$50,$FF,$51,$7F ; $7E62
        FCB     $59,$7F,$61,$7F,$69,$7F,$71,$7F,$79,$7F,$7A,$FD ; $7E6E
        FCB     $7B,$EF,$7C,$FB,$7E,$F7,$FF,$68,$69,$6A,$6B,$6C ; $7E7A
        FCB     $7D,$7E,$7F,$08,$00,$18,$00,$20,$7F,$28,$DF,$37 ; $7E86
        FCB     $00,$54,$FF,$78,$DE,$FF ; $7E92

clear_render_shadow:
        LDU    #$7E32                      ; $7E98

loc_7E9B:
        LDX    #$A596                      ; $7E9B
        LDD    #$FFFF                      ; $7E9E

loc_7EA1:
        STD    ,X++                        ; $7EA1
        CMPX   #$A616                      ; $7EA3
        BNE    loc_7EA1                    ; $7EA6
        PSHS   U                           ; $7EA8
        LEAU   <<$8,U                      ; $7EAA
        LDX    #$A596                      ; $7EAC

loc_7EAF:
        LDB    ,U+                         ; $7EAF
        CMPB   #$FF                        ; $7EB1
        BEQ    loc_7EBB                    ; $7EB3
        LDA    ,U+                         ; $7EB5
        STA    B,X                         ; $7EB7
        BRA    loc_7EAF                    ; $7EB9

loc_7EBB:
        PULS   X                           ; $7EBB
        LDY    #$A596                      ; $7EBD
        JSR    >wait_monitor_tick                   ; $7EC1
        JSR    >sub_5A9B                   ; $7EC4
        CMPU   #$7E98                      ; $7EC7
        BNE    loc_7E9B                    ; $7ECB
        JMP    >loc_B998                   ; $7ECD
        FCB     $12 ; $7ED0

loc_7ED1:
        LDA    <$68                        ; $7ED1
        ORA    <$67                        ; $7ED3
        BNE    loc_7F06                    ; $7ED5
        TST    >$B857                      ; $7ED7
        BNE    loc_7EDF                    ; $7EDA
        CLR    >$B858                      ; $7EDC

loc_7EDF:
        LDB    >$B858                      ; $7EDF
        CMPB   #$0A                        ; $7EE2
        BCC    loc_7EFE                    ; $7EE4
        LDA    #$05                        ; $7EE6
        MUL                                ; $7EE8
        LDX    #$B89A                      ; $7EE9
        LEAX   D,X                         ; $7EEC
        LDD    ,U                          ; $7EEE
        STD    ,X                          ; $7EF0
        LDA    <<$3,U                      ; $7EF2
        STA    <<$3,X                      ; $7EF4
        INC    >$B858                      ; $7EF6
        LDA    #$0E                        ; $7EF9
        STA    >$B857                      ; $7EFB

loc_7EFE:
        JSR    >loc_8B14                   ; $7EFE
        PULS   X                           ; $7F01
        JMP    >loc_5571                   ; $7F03

loc_7F06:
        JMP    >loc_8B50                   ; $7F06

loc_7F09:
        TST    >$5D63                      ; $7F09
        BEQ    loc_7F3E                    ; $7F0C
        LDA    <$BA                        ; $7F0E
        CMPA   #$0F                        ; $7F10
        BNE    loc_7F3B                    ; $7F12
        LDA    <$9F                        ; $7F14

loc_7F16:
        SUBA   #$05                        ; $7F16
        BHI    loc_7F16                    ; $7F18
        BNE    loc_7F3B                    ; $7F1A
        CLR    >$5D63                      ; $7F1C
        CLR    <$43                        ; $7F1F
        LDD    #$000A                      ; $7F21
        JSR    >sub_5D6B                   ; $7F24
        LDX    #$88E5                      ; $7F27
        LDY    #$89BE                      ; $7F2A

loc_7F2E:
        LDD    ,X++                        ; $7F2E
        STD    ,Y++                        ; $7F30
        CMPY   #$89D2                      ; $7F32
        BNE    loc_7F2E                    ; $7F36
        JMP    >loc_57AF                   ; $7F38

loc_7F3B:
        JSR    >sub_7F78                   ; $7F3B

loc_7F3E:
        JMP    >loc_90B7                   ; $7F3E
        FCB     $B7 ; $7F41

loc_7F42:
        CLRA                               ; $7F42
        CLRB                               ; $7F43
        STD    <$18                        ; $7F44
        STA    <$5E                        ; $7F46
        STA    <$7A                        ; $7F48
        STA    <$89                        ; $7F4A
        LDA    #$0F                        ; $7F4C
        STA    <$68                        ; $7F4E
        JMP    >loc_B874                   ; $7F50

sub_7F53:
        TST    >$5D63                      ; $7F53
        BNE    loc_7F75                    ; $7F56
        LDA    <$43                        ; $7F58
        CMPA   #$0A                        ; $7F5A
        BCS    loc_7F75                    ; $7F5C
        INC    >$5D63                      ; $7F5E
        JSR    >sub_7F78                   ; $7F61
        LDB    #$04                        ; $7F64

loc_7F66:
        PSHS   B                           ; $7F66
        JSR    >sub_B757                   ; $7F68
        LDA    #$06                        ; $7F6B
        JSR    >sub_665E                   ; $7F6D
        PULS   B                           ; $7F70
        DECB                               ; $7F72
        BNE    loc_7F66                    ; $7F73

loc_7F75:
        JMP    >loc_6477                   ; $7F75

sub_7F78:
        LDX    #$898C                      ; $7F78

loc_7F7B:
        LDA    <<$4,X                      ; $7F7B
        CMPA   #$01                        ; $7F7D
        BNE    loc_7F83                    ; $7F7F
        INC    <<$4,X                      ; $7F81

loc_7F83:
        LEAX   <<$5,X                      ; $7F83
        CMPX   #$89BE                      ; $7F85
        BNE    loc_7F7B                    ; $7F88
        RTS                                ; $7F8A

loc_7F8B:
        LDB    <<$2,U                      ; $7F8B
        ANDB   #$F0                        ; $7F8D
        CMPB   #$30                        ; $7F8F
        JMP    >loc_B6EC                   ; $7F91

loc_7F94:
        LDA    >$5D63                      ; $7F94
        LBEQ   loc_65E6                    ; $7F97
        CMPA   #$02                        ; $7F9B
        BEQ    loc_7FB1                    ; $7F9D
        LDD    #$2020                      ; $7F9F
        LDX    #$68B7                      ; $7FA2

loc_7FA5:
        STD    ,X++                        ; $7FA5
        CMPX   #$68FF                      ; $7FA7
        BNE    loc_7FA5                    ; $7FAA
        INC    >$5D63                      ; $7FAC
        CLR    <$A8                        ; $7FAF

loc_7FB1:
        LDX    #$68B7                      ; $7FB1
        STX    <$14                        ; $7FB4
        STX    <$16                        ; $7FB6
        RTS                                ; $7FB8
        FCB     $A7 ; $7FB9

loc_7FBA:
        ORCC   #$50                        ; $7FBA
        LEAU   >$2400,X                    ; $7FBC
        LDB    ,X                          ; $7FC0
        JMP    >loc_6671                   ; $7FC2
        FCB     $5A,$7C,$7E,$5A,$9B,$61,$62,$63,$64,$65,$66,$67 ; $7FC5
        FCB     $68,$7F,$F2,$80,$71,$80,$F0,$80,$31,$81,$6F,$81 ; $7FD1
        FCB     $AF,$81,$EF,$80,$B0,$82,$2F,$82,$6F,$82,$AF,$82 ; $7FDD
        FCB     $EF,$83,$2F,$83,$6F,$83,$AF,$81,$2F,$FF,$FF,$FF ; $7FE9
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $7FF5
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $8001
        FCB     $FF,$FF,$FF,$C1,$FF,$94,$FF,$94,$FF,$C1,$FF,$D5 ; $800D
        FCB     $FF,$B6,$FF,$77,$7F,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $8019
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $8025
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $8031
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $803D
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$07,$FE,$53,$FE,$53 ; $8049
        FCB     $FF,$07,$FF,$57,$FE,$DB,$FD,$DD,$FF,$FF,$FF,$FF ; $8055
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $8061
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $806D
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $8079
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$F0,$7F ; $8085
        FCB     $E5,$3F,$E5,$3F,$F0,$7F,$F5,$7F,$ED,$BF,$DD,$DF ; $8091
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $809D
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $80A9
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $80B5
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $80C1
        FCB     $FF,$FF,$07,$FE,$53,$FE,$53,$FF,$07,$FF,$57,$FE ; $80CD
        FCB     $DB,$FD,$DD,$FF,$9F,$FF,$DF,$FF,$CF,$FF,$8F,$FF ; $80D9
        FCB     $8F,$FF,$9F,$FF,$9F,$FF,$9F,$FF,$FF,$FF,$FF,$FF ; $80E5
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $80F1
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $80FD
        FCB     $FF,$FF,$FF,$FF,$FF,$FC,$1F,$F9,$4F,$F9,$4F,$FC ; $8109
        FCB     $1F,$FD,$5F,$FB,$6F,$F7,$77,$FF,$FF,$FF,$FF,$FF ; $8115
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $8121
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $812D
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $8139
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$07,$FE,$73 ; $8145
        FCB     $FE,$73,$FF,$07,$FF,$57,$FE,$DB,$FD,$DD,$FF,$FF ; $8151
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $815D
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $8169
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $8175
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $8181
        FCB     $C1,$FF,$94,$FF,$94,$FF,$C1,$FF,$D5,$FF,$B6,$FF ; $818D
        FCB     $77,$7F,$E7,$FF,$F7,$FF,$F3,$FF,$E3,$FF,$E3,$FF ; $8199
        FCB     $E7,$FF,$E7,$FF,$E7,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $81A5
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $81B1
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $81BD
        FCB     $FF,$FF,$FF,$FF,$F0,$7F,$E5,$3F,$E5,$3F,$F0,$7F ; $81C9
        FCB     $F5,$7F,$ED,$BF,$DD,$DF,$F9,$FF,$FD,$FF,$FC,$FF ; $81D5
        FCB     $F8,$FF,$F8,$FF,$F9,$FF,$F9,$FF,$F9,$FF,$FF,$FF ; $81E1
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $81ED
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $81F9
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FC,$1F,$F9,$4F ; $8205
        FCB     $F9,$4F,$FC,$1F,$FD,$5F,$FB,$6F,$F7,$77,$FE,$7F ; $8211
        FCB     $FF,$7F,$FF,$3F,$FE,$3F,$FE,$3F,$FE,$7F,$FE,$7F ; $821D
        FCB     $FE,$7F,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $8229
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $8235
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $8241
        FCB     $3F,$FF,$BF,$FF,$9F,$FF,$1F,$FF,$1F,$FF,$3F,$FF ; $824D
        FCB     $3F,$FF,$3F,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $8259
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $8265
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $8271
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $827D
        FCB     $FF,$FF,$FF,$FF,$CF,$FF,$EF,$FF,$E7,$FF,$C7,$FF ; $8289
        FCB     $C7,$FF,$CF,$FF,$CF,$FF,$CF,$FF,$FF,$FF,$FF,$FF ; $8295
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $82A1
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $82AD
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $82B9
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$F3,$FF,$FB,$FF ; $82C5
        FCB     $F9,$FF,$F1,$FF,$F1,$FF,$F3,$FF,$F3,$FF,$F3,$FF ; $82D1
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $82DD
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $82E9
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $82F5
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $8301
        FCB     $FC,$FF,$FE,$FF,$FE,$7F,$FC,$7F,$FC,$7F,$FC,$FF ; $830D
        FCB     $FC,$FF,$FC,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $8319
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $8325
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $8331
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $833D
        FCB     $FF,$FF,$FF,$FF,$C1,$FF,$9C,$FF,$9C,$FF,$C1,$FF ; $8349
        FCB     $D5,$FF,$B6,$FF,$77,$7F,$FF,$FF,$FF,$FF,$FF,$FF ; $8355
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $8361
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $836D
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $8379
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$F0,$7F,$E7,$3F ; $8385
        FCB     $E7,$3F,$F0,$7F,$F5,$7F,$ED,$BF,$DD,$DF,$FF,$FF ; $8391
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $839D
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $83A9
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $83B5
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $83C1
        FCB     $FC,$1F,$F9,$CF,$F9,$CF,$FC,$1F,$FD,$5F,$FB,$6F ; $83CD
        FCB     $F7,$77,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $83D9
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $83E5
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $83F1
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $83FD
        FCB     $FF,$FF,$FF,$FF ; $8409

; Apply the current input, acceleration and drag. Update camera and
; ship position with the existing fixed-point motion state.
FLIGHT:
        LDA    >MON_TOCKS                  ; $840D
        TFR    A,B                         ; $8410
        SUBA   <$2F                        ; $8412
        STB    <$2F                        ; $8414
        ADDA   <$30                        ; $8416
        TFR    A,B                         ; $8418
        ANDB   #$01                        ; $841A
        STB    <$30                        ; $841C
        LSRA                               ; $841E
        CMPA   #$02                        ; $841F
        BLS    FLIGHTLIMIT                 ; $8421
        LDA    #$02                        ; $8423

FLIGHTLIMIT:
        STA    <$31                        ; $8425
        STA    <$36                        ; $8427
        LBEQ   FLIGHTDONE                  ; $8429

FLIGHTLOOP:
        LDA    <$2B                        ; $842D
        STA    <$2C                        ; $842F
        LDA    <$06                        ; $8431
        STA    <$1A                        ; $8433
        LDA    <$07                        ; $8435
        BITA   #$01                        ; $8437
        BEQ    FNORIGHT                    ; $8439
        CLR    <$06                        ; $843B

FNORIGHT:
        LDA    <$07                        ; $843D
        BITA   #$02                        ; $843F
        BEQ    FNOLEFT                     ; $8441
        LDA    #$01                        ; $8443
        STA    <$06                        ; $8445

FNOLEFT:
        LDA    <$07                        ; $8447
        BITA   #$04                        ; $8449
        BEQ    FNOUP                       ; $844B
        LDA    <$05                        ; $844D
        SUBA   #$03                        ; $844F
        CMPA   #$20                        ; $8451
        BCC    FUPSTORE                    ; $8453
        LDA    #$20                        ; $8455

FUPSTORE:
        STA    <$05                        ; $8457

FNOUP:
        LDA    <$07                        ; $8459
        BITA   #$08                        ; $845B
        BEQ    FNODOWN                     ; $845D
        LDA    <$05                        ; $845F
        ADDA   #$03                        ; $8461
        CMPA   #$FA                        ; $8463
        BLS    FDOWNSTORE                  ; $8465
        LDA    #$FA                        ; $8467

FDOWNSTORE:
        STA    <$05                        ; $8469

FNODOWN:
        LDB    #$A0                        ; $846B
        TST    <$06                        ; $846D
        BEQ    FANCHOR                     ; $846F
        LDB    #$50                        ; $8471

FANCHOR:
        CMPB   <$2B                        ; $8473
        BEQ    FACCEL                      ; $8475
        BCS    FANCHDEC                    ; $8477
        INC    <$2B                        ; $8479
        INC    <$2B                        ; $847B
        BRA    FACCEL                      ; $847D

FANCHDEC:
        DEC    <$2B                        ; $847F
        DEC    <$2B                        ; $8481

FACCEL:
        LDA    <$06                        ; $8483
        CMPA   <$1A                        ; $8485
        BNE    FCAMSTEP                    ; $8487
        LDA    <$07                        ; $8489
        BITA   #$10                        ; $848B
        BEQ    FDRAG                       ; $848D
        TST    <$06                        ; $848F
        BNE    FACCR                       ; $8491
        LDA    <$18                        ; $8493
        BEQ    FACCLNORMAL                 ; $8495
        BMI    FACCLNORMAL                 ; $8497
        SUBA   #$02                        ; $8499

FACCLNORMAL:
        SUBA   #$02                        ; $849B
        CMPA   #$E4                        ; $849D
        BPL    FACCSTORE                   ; $849F
        LDA    #$E4                        ; $84A1
        BRA    FACCSTORE                   ; $84A3

FACCR:
        LDA    <$18                        ; $84A5
        BPL    FACCRNORMAL                 ; $84A7
        ADDA   #$02                        ; $84A9

FACCRNORMAL:
        ADDA   #$02                        ; $84AB
        CMPA   #$1C                        ; $84AD
        BMI    FACCSTORE                   ; $84AF
        LDA    #$1C                        ; $84B1

FACCSTORE:
        STA    <$18                        ; $84B3
        BRA    FCAMSTEP                    ; $84B5

FDRAG:
        LDA    <$18                        ; $84B7
        BEQ    FCAMSTEP                    ; $84B9
        BMI    FDRAGNEG                    ; $84BB
        DECA                               ; $84BD
        BRA    FDRAGSTORE                  ; $84BE

FDRAGNEG:
        INCA                               ; $84C0

FDRAGSTORE:
        STA    <$18                        ; $84C1

FCAMSTEP:
        LDA    <$18                        ; $84C3
        ADDA   <$19                        ; $84C5
        TFR    A,B                         ; $84C7
        ANDB   #$03                        ; $84C9
        STB    <$19                        ; $84CB
        ASRA                               ; $84CD
        ASRA                               ; $84CE
        ADDA   <$2C                        ; $84CF
        SUBA   <$2B                        ; $84D1
        TFR    A,B                         ; $84D3
        SEX                                ; $84D5
        ADDD   <$03                        ; $84D6
        ANDA   #$07                        ; $84D8
        STD    <$03                        ; $84DA
        DEC    <$31                        ; $84DC
        LBNE   FLIGHTLOOP                  ; $84DE

FLIGHTDONE:
        LDA    <$2B                        ; $84E2
        TST    <$06                        ; $84E4
        BEQ    FORIGIN                     ; $84E6
        SUBA   #$09                        ; $84E8

FORIGIN:
        STA    <$2D                        ; $84EA
        ANDA   #$07                        ; $84EC
        STA    <$2E                        ; $84EE
        RTS                                ; $84F0

; Write changed PCG patterns for the first laser and retain the previous
; state for the next frame's comparison.
UPLOADLASER:
        TST    <$5E                        ; $84F1
        BEQ    ULEND                       ; $84F3
        LDA    <$2A                        ; $84F5
        ANDA   #$0F                        ; $84F7
        COMA                               ; $84F9
        CMPA   <$32                        ; $84FA
        BNE    ULCHANGED                   ; $84FC
        LDA    <$5F                        ; $84FE
        CMPA   <$8A                        ; $8500
        BEQ    ULEND                       ; $8502

ULCHANGED:
        LDA    <$5F                        ; $8504
        STA    <$8A                        ; $8506
        JSR    >sub_9F2C                   ; $8508
        NOP                                ; $850B
        NOP                                ; $850C
        STD    >$BE38                      ; $850D
        LDA    #$03                        ; $8510
        STA    >PIA_PORT_B                 ; $8512
        LDA    <$32                        ; $8515
        STA    >PIA_PORT_A                 ; $8517
        LDD    #$FFFF                      ; $851A
        STD    >$E238                      ; $851D
        LDA    <$2A                        ; $8520
        ANDA   #$0F                        ; $8522
        COMA                               ; $8524
        STA    <$32                        ; $8525
        STA    >PIA_PORT_A                 ; $8527
        LDD    #$09AD                      ; $852A
        TST    <$5F                        ; $852D
        BEQ    ULWRITE                     ; $852F
        LDD    #$90B5                      ; $8531

ULWRITE:
        STD    >$E238                      ; $8534
        LDA    #$07                        ; $8537
        STA    >PIA_PORT_B                 ; $8539
        LDA    #$FF                        ; $853C
        STA    >PIA_PORT_A                 ; $853E
        JSR    >hud_resting_cells         ; $8541
        STD    >$BE38                      ; $8544
        ANDCC  #$BF                        ; $8547

ULEND:
        RTS                                ; $8549

UPLOADLASER2:
        TST    <$7A                        ; $854A
        BEQ    ULEND2                      ; $854C
        LDA    <$85                        ; $854E
        ANDA   #$0F                        ; $8550
        COMA                               ; $8552
        CMPA   <$88                        ; $8553
        BNE    ULCHANGED2                  ; $8555
        LDA    <$7B                        ; $8557
        CMPA   <$8B                        ; $8559
        BEQ    ULEND2                      ; $855B

ULCHANGED2:
        LDA    <$7B                        ; $855D
        STA    <$8B                        ; $855F
        JSR    >sub_9F35                   ; $8561
        NOP                                ; $8564
        NOP                                ; $8565
        STD    >$BE38                      ; $8566
        LDA    #$03                        ; $8569
        STA    >PIA_PORT_B                 ; $856B
        LDA    <$88                        ; $856E
        STA    >PIA_PORT_A                 ; $8570
        LDD    #$FFFF                      ; $8573
        STD    >$E238                      ; $8576
        LDA    <$85                        ; $8579
        ANDA   #$0F                        ; $857B
        COMA                               ; $857D
        STA    <$88                        ; $857E
        STA    >PIA_PORT_A                 ; $8580
        LDD    #$09AD                      ; $8583
        TST    <$7B                        ; $8586
        BEQ    ULWRITE2                    ; $8588
        LDD    #$90B5                      ; $858A

ULWRITE2:
        STD    >$E238                      ; $858D
        LDA    #$07                        ; $8590
        STA    >PIA_PORT_B                 ; $8592
        LDA    #$FF                        ; $8595
        STA    >PIA_PORT_A                 ; $8597
        JSR    >hud_resting_cells         ; $859A
        STD    >$BE38                      ; $859D
        ANDCC  #$BF                        ; $85A0

ULEND2:
        RTS                                ; $85A2

; Upload ship patterns through the scheduled native PCG path. Keep
; selector borrowing, restoration and display timing in the original order.
UPLOADSHIP:
        ORCC   #$50                        ; $85A3
        PSHS   U                           ; $85A5
        LDD    ,X++                        ; $85A7
        STD    >$BE38                      ; $85A9
        LDD    ,X++                        ; $85AC
        STD    >$BE3A                      ; $85AE
        LDD    ,X++                        ; $85B1
        STD    >$BE3C                      ; $85B3
        LDD    ,X++                        ; $85B6
        STD    >$BE3E                      ; $85B8
        LDA    #$03                        ; $85BB
        STA    >PIA_PORT_B                 ; $85BD
        LDU    #$E238                      ; $85C0
        LDA    #$FF                        ; $85C3
        STA    >PIA_PORT_A                 ; $85C5
        LDD    ,Y                          ; $85C8
        STD    ,U                          ; $85CA
        LDD    <<$2,Y                      ; $85CC
        STD    <<$2,U                      ; $85CE
        LDD    <<$4,Y                      ; $85D0
        STD    <<$4,U                      ; $85D2
        LDD    <<$6,Y                      ; $85D4
        STD    <<$6,U                      ; $85D6
        LEAY   <<$A,Y                      ; $85D8
        LDA    #$FE                        ; $85DA
        STA    >PIA_PORT_A                 ; $85DC
        LDD    ,Y                          ; $85DF
        STD    ,U                          ; $85E1
        LDD    <<$2,Y                      ; $85E3
        STD    <<$2,U                      ; $85E5
        LDD    <<$4,Y                      ; $85E7
        STD    <<$4,U                      ; $85E9
        LDD    <<$6,Y                      ; $85EB
        STD    <<$6,U                      ; $85ED
        LEAY   <<$A,Y                      ; $85EF
        LDA    #$FD                        ; $85F1
        STA    >PIA_PORT_A                 ; $85F3
        LDD    ,Y                          ; $85F6
        STD    ,U                          ; $85F8
        LDD    <<$2,Y                      ; $85FA
        STD    <<$2,U                      ; $85FC
        LDD    <<$4,Y                      ; $85FE
        STD    <<$4,U                      ; $8600
        LDD    <<$6,Y                      ; $8602
        STD    <<$6,U                      ; $8604
        LEAY   <<$A,Y                      ; $8606
        LDA    #$FC                        ; $8608
        STA    >PIA_PORT_A                 ; $860A
        LDD    ,Y                          ; $860D
        STD    ,U                          ; $860F
        LDD    <<$2,Y                      ; $8611
        STD    <<$2,U                      ; $8613
        LDD    <<$4,Y                      ; $8615
        STD    <<$4,U                      ; $8617
        LDD    <<$6,Y                      ; $8619
        STD    <<$6,U                      ; $861B
        LEAY   <<$A,Y                      ; $861D
        LDA    #$FB                        ; $861F
        STA    >PIA_PORT_A                 ; $8621
        LDD    ,Y                          ; $8624
        STD    ,U                          ; $8626
        LDD    <<$2,Y                      ; $8628
        STD    <<$2,U                      ; $862A
        LDD    <<$4,Y                      ; $862C
        STD    <<$4,U                      ; $862E
        LDD    <<$6,Y                      ; $8630
        STD    <<$6,U                      ; $8632
        LEAY   <<$A,Y                      ; $8634
        LDA    #$FA                        ; $8636
        STA    >PIA_PORT_A                 ; $8638
        LDD    ,Y                          ; $863B
        STD    ,U                          ; $863D
        LDD    <<$2,Y                      ; $863F
        STD    <<$2,U                      ; $8641
        LDD    <<$4,Y                      ; $8643
        STD    <<$4,U                      ; $8645
        LDD    <<$6,Y                      ; $8647
        STD    <<$6,U                      ; $8649
        LEAY   <<$A,Y                      ; $864B
        LDA    #$F9                        ; $864D
        STA    >PIA_PORT_A                 ; $864F
        LDD    ,Y                          ; $8652
        STD    ,U                          ; $8654
        LDD    <<$2,Y                      ; $8656
        STD    <<$2,U                      ; $8658
        LDD    <<$4,Y                      ; $865A
        STD    <<$4,U                      ; $865C
        LDD    <<$6,Y                      ; $865E
        STD    <<$6,U                      ; $8660
        LEAY   <<$A,Y                      ; $8662
        LDA    #$F8                        ; $8664
        STA    >PIA_PORT_A                 ; $8666
        LDD    ,Y                          ; $8669
        STD    ,U                          ; $866B
        LDD    <<$2,Y                      ; $866D
        STD    <<$2,U                      ; $866F
        LDD    <<$4,Y                      ; $8671
        STD    <<$4,U                      ; $8673
        LDD    <<$6,Y                      ; $8675
        STD    <<$6,U                      ; $8677
        LEAY   <<$A,Y                      ; $8679
        LDA    #$F7                        ; $867B
        STA    >PIA_PORT_A                 ; $867D
        LDD    ,Y                          ; $8680
        STD    ,U                          ; $8682
        LDD    <<$2,Y                      ; $8684
        STD    <<$2,U                      ; $8686
        LDD    <<$4,Y                      ; $8688
        STD    <<$4,U                      ; $868A
        LDD    <<$6,Y                      ; $868C
        STD    <<$6,U                      ; $868E
        LEAY   <<$A,Y                      ; $8690
        LDA    #$F6                        ; $8692
        STA    >PIA_PORT_A                 ; $8694
        LDD    ,Y                          ; $8697
        STD    ,U                          ; $8699
        LDD    <<$2,Y                      ; $869B
        STD    <<$2,U                      ; $869D
        LDD    <<$4,Y                      ; $869F
        STD    <<$4,U                      ; $86A1
        LDD    <<$6,Y                      ; $86A3
        STD    <<$6,U                      ; $86A5
        LEAY   <<$A,Y                      ; $86A7
        LDA    #$F5                        ; $86A9
        STA    >PIA_PORT_A                 ; $86AB
        LDD    ,Y                          ; $86AE
        STD    ,U                          ; $86B0
        LDD    <<$2,Y                      ; $86B2
        STD    <<$2,U                      ; $86B4
        LDD    <<$4,Y                      ; $86B6
        STD    <<$4,U                      ; $86B8
        LDD    <<$6,Y                      ; $86BA
        STD    <<$6,U                      ; $86BC
        LEAY   <<$A,Y                      ; $86BE
        JMP    >loc_9E99                   ; $86C0

sub_86C3:
        LDA    >MON_TOCKS                  ; $86C3
        TFR    A,B                         ; $86C6
        JSR    >sub_6B80                   ; $86C8
        CMPB   >MON_TOCKS                  ; $86CB
        BNE    loc_86D3                    ; $86CE
        JMP    >wait_monitor_tick                   ; $86D0

loc_86D3:
        RTS                                ; $86D3

sub_86D4:
        JSR    >scan_play_keys             ; $86D4
        JMP    >loc_6FA9                   ; $86D7

sub_86DA:
        CMPU   #$898C                      ; $86DA
        BEQ    loc_86ED                    ; $86DE
        LDB    <<$3,U                      ; $86E0
        ANDB   #$FC                        ; $86E2
        PSHS   B                           ; $86E4
        SUBA   ,S+                         ; $86E6
        SUBA   #$04                        ; $86E8
        CMPA   #$07                        ; $86EA
        RTS                                ; $86EC

loc_86ED:
        SUBA   <<$3,U                      ; $86ED
        CMPA   #$07                        ; $86EF
        RTS                                ; $86F1
        FCB     $6E,$26,$F8,$7C,$87,$6E,$0D,$67,$26,$F1,$BD,$6F ; $86F2
        FCB     $A9,$7E,$57,$3F,$FF,$FF,$FF,$FF,$FF,$FF,$E7,$C3 ; $86FE
        FCB     $E7,$DB,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $870A
        FCB     $E7,$FF,$BD,$DB,$E7,$FF,$BD,$E7,$FF,$FF,$FF,$FF ; $8716
        FCB     $FF,$FF,$FF,$BD,$FF,$E7,$FF,$7E,$FF,$DB,$FF,$FF ; $8722
        FCB     $BD,$E7,$FF,$FF,$FF,$FF,$7F,$FE,$FF,$FF,$BF,$FF ; $872E
        FCB     $FF,$FD,$FF,$FF,$7F,$FE,$FF,$FF ; $873A

sub_8742:
        PSHS   Y,B                         ; $8742
        SUBA   #$2F                        ; $8744
        LDB    #$10                        ; $8746
        MUL                                ; $8748
        LDY    #$8702                      ; $8749
        LEAY   D,Y                         ; $874D
        LDA    #$2F                        ; $874F
        JSR    >sub_6665                   ; $8751
        PULS   B,Y                         ; $8754
        JMP    >sub_5CC1                   ; $8756

loc_8759:
        LDA    #$20                        ; $8759
        LDY    #$7FF2                      ; $875B
        JSR    >sub_6665                   ; $875F
        JMP    >loc_6CA0                   ; $8762

sub_8765:
        BNE    loc_876B                    ; $8765
        LDB    #$7F                        ; $8767
        STB    <<$7,Y                      ; $8769

loc_876B:
        JMP    >load_one_glyph             ; $876B
        FCB     $00 ; $876E

loc_876F:
        LDA    #$07                        ; $876F
        STA    >PIA_PORT_B                 ; $8771
        LDA    #$FF                        ; $8774
        STA    >PIA_PORT_A                 ; $8776
        LDU    #$BE38                      ; $8779
        JSR    >hud_resting_cells         ; $877C
        STD    ,U++                        ; $877F
        STD    ,U++                        ; $8781
        STD    ,U++                        ; $8783
        STD    ,U++                        ; $8785
        PULS   U                           ; $8787
        ANDCC  #$BF                        ; $8789
        RTS                                ; $878B

P7LOWER:
        LDA    <$44                        ; $878C
        BEQ    P7LOWNORMAL                 ; $878E
        CMPA   #$01                        ; $8790
        BEQ    P7LOWCARRY                  ; $8792
        CMPA   #$03                        ; $8794
        BEQ    P7LOWNORMAL                 ; $8796
        BHI    P9LOWEXP                    ; $8798
        LDA    <$35                        ; $879A
        CMPA   #$09                        ; $879C
        BRA    P7LOWRET                    ; $879E

P9LOWEXP:
        LDA    <$35                        ; $87A0
        CMPA   #$04                        ; $87A2
        BRA    P7LOWRET                    ; $87A4

P7LOWCARRY:
        LDA    <$35                        ; $87A6
        CMPA   #$02                        ; $87A8
        BRA    P7LOWRET                    ; $87AA

P7LOWNORMAL:
        LDA    <$35                        ; $87AC
        CMPA   #$0A                        ; $87AE

P7LOWRET:
        BCC    P7LOWYES                    ; $87B0
        ANDCC  #$FE                        ; $87B2
        RTS                                ; $87B4

P7LOWYES:
        ORCC   #$01                        ; $87B5
        RTS                                ; $87B7

sub_87B8:
        LDA    <<$4,U                      ; $87B8
        CMPA   #$07                        ; $87BA
        LBEQ   loc_892E                    ; $87BC
        LDA    <<$2,U                      ; $87C0
        ANDA   #$F0                        ; $87C2
        CMPA   #$30                        ; $87C4
        LBEQ   loc_886F                    ; $87C6
        CMPA   #$10                        ; $87CA
        BEQ    loc_87FE                    ; $87CC
        CMPA   #$20                        ; $87CE
        BEQ    loc_87FE                    ; $87D0
        TST    <$99                        ; $87D2
        BNE    loc_87EF                    ; $87D4
        TFR    U,D                         ; $87D6
        ASLB                               ; $87D8
        ASLB                               ; $87D9
        ADDB   <$08                        ; $87DA
        CMPB   #$80                        ; $87DC
        BCC    loc_87EF                    ; $87DE
        LDX    #$508F                      ; $87E0
        CLRB                               ; $87E3

loc_87E4:
        TST    B,X                         ; $87E4
        BEQ    loc_87F6                    ; $87E6
        INCB                               ; $87E8
        CMPB   #$0A                        ; $87E9
        BCS    loc_87E4                    ; $87EB
        INC    <$99                        ; $87ED

loc_87EF:
        LDA    #$01                        ; $87EF
        JSR    >sub_B9B1                   ; $87F1
        BRA    loc_8832                    ; $87F4

loc_87F6:
        LDA    #$04                        ; $87F6
        STA    B,X                         ; $87F8
        ORB    #$10                        ; $87FA
        STB    <<$2,U                      ; $87FC

loc_87FE:
        JSR    >sub_6C91                   ; $87FE
        LDA    B,X                         ; $8801
        CMPA   #$04                        ; $8803
        BNE    loc_8855                    ; $8805
        LDA    <<$2,U                      ; $8807
        BITA   #$20                        ; $8809
        BNE    loc_8846                    ; $880B
        ASLB                               ; $880D
        LDX    #$89BE                      ; $880E
        LDD    B,X                         ; $8811
        ADDD   #$0003                      ; $8813
        SUBD   ,U                          ; $8816
        ANDA   #$07                        ; $8818
        CMPD   #$0002                      ; $881A
        BLS    loc_8839                    ; $881E
        CMPD   #$07FE                      ; $8820
        BCC    loc_8839                    ; $8824
        BITA   #$04                        ; $8826
        BNE    loc_882F                    ; $8828
        LDD    #$0002                      ; $882A
        BRA    loc_8832                    ; $882D

loc_882F:
        LDD    #$FFFE                      ; $882F

loc_8832:
        ADDD   ,U                          ; $8832
        ANDA   #$07                        ; $8834
        STD    ,U                          ; $8836
        RTS                                ; $8838

loc_8839:
        ADDD   ,U                          ; $8839
        ANDA   #$07                        ; $883B
        STD    ,U                          ; $883D
        LDA    <<$2,U                      ; $883F
        ADDA   #$10                        ; $8841
        STA    <<$2,U                      ; $8843
        RTS                                ; $8845

loc_8846:
        INC    <<$3,U                      ; $8846
        LDA    <<$3,U                      ; $8848
        CMPA   #$EB                        ; $884A
        BCS    loc_8859                    ; $884C
        LDA    #$EB                        ; $884E
        STA    <<$3,U                      ; $8850
        JMP    >loc_A27A                   ; $8852

loc_8855:
        LDA    #$02                        ; $8855
        STA    <<$2,U                      ; $8857

loc_8859:
        RTS                                ; $8859
        LDA    #$02                        ; $885A
        STA    <<$2,U                      ; $885C
        RTS                                ; $885E
        BCC    loc_886F                    ; $885F
        JMP    >loc_6C18                   ; $8861

loc_8864:
        LDA    #$23                        ; $8864
        STA    >$68B3                      ; $8866
        CLR    <$42                        ; $8869
        CLR    <$99                        ; $886B
        RTS                                ; $886D
        FCB     $1B ; $886E

loc_886F:
        INC    <$40                        ; $886F
        DEC    <<$3,U                      ; $8871
        LDA    <<$3,U                      ; $8873
        CMPA   #$20                        ; $8875
        BHI    loc_8882                    ; $8877
        JSR    >sub_6C81                   ; $8879
        LDA    #$02                        ; $887C
        STA    <<$4,U                      ; $887E
        STA    <<$2,U                      ; $8880

loc_8882:
        RTS                                ; $8882
        FCB     $F2,$24,$2A,$B7,$89,$8F,$39 ; $8883

sub_888A:
        LDA    <$42                        ; $888A
        STA    >$684B                      ; $888C
        LDB    #$05                        ; $888F
        MUL                                ; $8891
        TFR    B,A                         ; $8892
        LDB    #$64                        ; $8894
        MUL                                ; $8896
        ADDD   <$A0                        ; $8897
        STD    <$A0                        ; $8899
        CLRA                               ; $889B
        LDB    <$2B                        ; $889C
        ADDD   <$03                        ; $889E
        ADDD   #$000A                      ; $88A0
        ANDA   #$07                        ; $88A3
        STD    >$68B4                      ; $88A5
        LDA    #$C0                        ; $88A8
        STA    >$68B6                      ; $88AA
        JMP    >loc_8864                   ; $88AD

sub_88B0:
        LDA    <<$4,U                      ; $88B0
        CMPA   #$01                        ; $88B2
        BNE    loc_88D5                    ; $88B4
        LDA    <<$2,U                      ; $88B6
        ANDA   #$F0                        ; $88B8
        CMPA   #$30                        ; $88BA
        LBEQ   loc_B71D                    ; $88BC
        CMPA   #$10                        ; $88C0
        BEQ    loc_88C8                    ; $88C2
        CMPA   #$20                        ; $88C4
        BNE    loc_88D5                    ; $88C6

loc_88C8:
        JSR    >sub_6C91                   ; $88C8
        LDA    B,X                         ; $88CB
        CMPA   #$04                        ; $88CD
        BNE    loc_88D5                    ; $88CF
        CLR    B,X                         ; $88D1
        CLR    <$99                        ; $88D3

loc_88D5:
        CLR    <<$4,U                      ; $88D5
        RTS                                ; $88D7

loc_88D8:
        JSR    >sub_B9B1                   ; $88D8
        JMP    >loc_52A3                   ; $88DB

loc_88DE:
        JSR    >sub_B8E3                   ; $88DE
        JMP    >loc_5286                   ; $88E1
        FCB     $39,$00,$A8,$04,$D8,$02,$30,$06,$E0,$01,$40,$03 ; $88E4
        FCB     $10,$03,$C8,$05,$30,$06,$00,$07,$90 ; $88F0

loc_88F9:
        LDX    <$0C                        ; $88F9
        CMPX   #$BFE0                      ; $88FB
        BCC    loc_8906                    ; $88FE
        CMPX   #$BF80                      ; $8900
        JMP    >loc_8C24                   ; $8903

loc_8906:
        RTS                                ; $8906

loc_8907:
        CMPA   #$61                        ; $8907
        BCC    loc_8916                    ; $8909
        CMPX   #$BFA0                      ; $890B
        BCS    loc_8916                    ; $890E
        LDB    ,X                          ; $8910
        CMPB   #$20                        ; $8912
        BNE    loc_891D                    ; $8914

loc_8916:
        STA    ,X                          ; $8916
        STX    ,U++                        ; $8918

loc_891A:
        JMP    >loc_5BC3                   ; $891A

loc_891D:
        CMPB   #$58                        ; $891D
        BCC    loc_891A                    ; $891F
        LDB    <$1B                        ; $8921
        CMPB   #$04                        ; $8923
        BCC    loc_8916                    ; $8925
        PSHS   U,Y,X,A                     ; $8927
        TFR    X,D                         ; $8929
        JMP    >loc_B954                   ; $892B

loc_892E:
        INC    <$40                        ; $892E
        JSR    >sub_6C91                   ; $8930
        LDA    B,X                         ; $8933
        CMPA   #$03                        ; $8935
        LBNE   loc_88D5                    ; $8937
        TST    <$67                        ; $893B
        BNE    loc_896C                    ; $893D
        LDD    ,U                          ; $893F
        SUBD   <$03                        ; $8941
        SUBB   <$2B                        ; $8943
        BCC    loc_8948                    ; $8945
        DECA                               ; $8947

loc_8948:
        ADDD   #$0008                      ; $8948
        ANDA   #$07                        ; $894B
        BNE    loc_896C                    ; $894D
        CMPB   #$17                        ; $894F
        BCC    loc_896C                    ; $8951
        LDA    <<$3,U                      ; $8953
        SUBA   <$05                        ; $8955
        ADDA   #$07                        ; $8957
        CMPA   #$11                        ; $8959
        BCC    loc_896C                    ; $895B
        JSR    >sub_6C91                   ; $895D
        LDA    #$02                        ; $8960
        STA    B,X                         ; $8962
        INC    <$42                        ; $8964
        LDD    #$01F4                      ; $8966
        JMP    >loc_8A3A                   ; $8969

loc_896C:
        LDA    <<$2,U                      ; $896C
        ANDA   #$70                        ; $896E
        CMPA   #$70                        ; $8970
        BEQ    loc_897F                    ; $8972
        LDA    <<$2,U                      ; $8974
        ADDA   #$10                        ; $8976
        STA    <<$2,U                      ; $8978
        LDA    <<$3,U                      ; $897A
        INCA                               ; $897C
        BRA    loc_8983                    ; $897D

loc_897F:
        LDA    <<$3,U                      ; $897F
        ADDA   #$02                        ; $8981

loc_8983:
        CMPA   #$F2                        ; $8983
        LBCC   loc_8A1C                    ; $8985
        STA    <<$3,U                      ; $8989
        RTS                                ; $898B
        FCB     $00,$00,$FE,$88,$00,$00,$C8,$FE,$50,$01,$01,$90 ; $898C
        FCB     $02,$98,$01,$02,$58,$02,$60,$01,$03,$20,$FE,$A8 ; $8998
        FCB     $01,$03,$E8,$FE,$70,$01,$04,$B0,$02,$B8,$01,$05 ; $89A4
        FCB     $78,$02,$80,$01,$06,$40,$02,$48,$01,$07,$08,$FE ; $89B0
        FCB     $90,$00 ; $89BC

LANDERSEND:
        FCB     $00,$A8,$04,$D8,$02,$30,$06,$E0,$01,$40,$03,$10 ; $89BE
        FCB     $03,$C8,$05,$30,$06,$00,$07,$90,$3F,$BF,$9F,$1F ; $89CA
        FCB     $1F,$3F,$3F,$3F,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $89D6
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$7E,$6F,$55 ; $89E2

loc_89ED:
        PSHS   X                           ; $89ED
        LDD    >$6847                      ; $89EF
        BEQ    loc_8A16                    ; $89F2
        LDX    #$ADB2                      ; $89F4
        LDA    A,X                         ; $89F7
        CMPA   #$58                        ; $89F9
        BNE    loc_8A16                    ; $89FB
        LDA    B,X                         ; $89FD
        CMPA   #$58                        ; $89FF
        BNE    loc_8A16                    ; $8A01
        LDA    >$684B                      ; $8A03
        CMPA   >$684C                      ; $8A06
        BNE    loc_8A16                    ; $8A09
        PULS   X                           ; $8A0B
        STX    >$6849                      ; $8A0D
        LDD    >$6847                      ; $8A10
        JMP    >draw_platform_marker                   ; $8A13

loc_8A16:
        JMP    >loc_6634                   ; $8A16
        FCB     $35,$34,$39 ; $8A19

loc_8A1C:
        TST    <<$2,U                      ; $8A1C
        BMI    loc_8A40                    ; $8A1E
        JSR    >sub_6C91                   ; $8A20
        CLR    B,X                         ; $8A23
        CLR    <$99                        ; $8A25
        ASLB                               ; $8A27
        LDX    #$89BE                      ; $8A28
        ABX                                ; $8A2B
        LDD    ,U                          ; $8A2C
        ADDD   #$0004                      ; $8A2E
        ANDA   #$07                        ; $8A31
        ANDB   #$F8                        ; $8A33
        STD    ,X                          ; $8A35
        LDD    #$00FA                      ; $8A37

loc_8A3A:
        JSR    >sub_6804                   ; $8A3A
        JMP    >loc_88D5                   ; $8A3D

loc_8A40:
        JSR    >sub_6C81                   ; $8A40
        JSR    >sub_9090                   ; $8A43
        JMP    >loc_88D5                   ; $8A46

sub_8A49:
        TST    <$99                        ; $8A49
        BNE    loc_8A50                    ; $8A4B
        JMP    >loc_6C18                   ; $8A4D

loc_8A50:
        RTS                                ; $8A50
        FCB     $12 ; $8A51

; Enter the key reassignment transaction from the title matrix scanner.
; Blank, load the menu font, draw rows, then capture native matrix values.
; The menu includes an escape path and temporary display state.
redefine_keys:
        LEAS   <<$2,S                      ; $8A52
        JSR    >load_menu_font             ; $8A54
        JSR    >blank_to_menu              ; $8A57
        LDX    #$BE2B                      ; $8A5A
        LDY    #$5073                      ; $8A5D
        JSR    >sub_673F                   ; $8A61
        LDX    #$BE48                      ; $8A64
        LDD    #$4510                      ; $8A67

loc_8A6A:
        STA    >$0140,X                    ; $8A6A
        STA    ,X+                         ; $8A6E
        DECB                               ; $8A70
        BNE    loc_8A6A                    ; $8A71
        LDY    #$B15E                      ; $8A73
        LDX    #$BE89                      ; $8A77
        LDU    #$5081                      ; $8A7A

loc_8A7D:
        PSHS   X                           ; $8A7D
        JSR    >sub_673F                   ; $8A7F
        PULS   X                           ; $8A82
        LDA    ,U+                         ; $8A84
        STA    <<$D,X                      ; $8A86
        LEAX   <$20,X                      ; $8A88
        CMPX   #$BF69                      ; $8A8B
        BNE    loc_8A7D                    ; $8A8E
        LDX    #$BFC8                      ; $8A90
        LDY    #$5008                      ; $8A93
        JSR    >sub_673F                   ; $8A97
        JSR    >loc_6C65                   ; $8A9A
        JMP    >loc_B18C                   ; $8A9D
        FCB     $00,$00 ; $8AA0

; Gameplay collision and hit handling. Follow the actor/laser tests
; before the sprite commit when tracing changes in this section.
COMBAT:
        TST    <$71                        ; $8AA2
        BEQ    P8BCREADY                   ; $8AA4
        DEC    <$71                        ; $8AA6

P8BCREADY:
        TST    <$68                        ; $8AA8
        BEQ    P8NOGRACE                   ; $8AAA
        DEC    <$68                        ; $8AAC

P8NOGRACE:
        TST    <$67                        ; $8AAE
        BEQ    loc_8ACE                    ; $8AB0
        DEC    <$67                        ; $8AB2
        BNE    loc_8AD3                    ; $8AB4
        TST    <$9E                        ; $8AB6
        BNE    P12RESPAWN                  ; $8AB8
        INC    <$67                        ; $8ABA
        INC    <$A2                        ; $8ABC
        BRA    loc_8AD3                    ; $8ABE

P12RESPAWN:
        LDA    #$64                        ; $8AC0
        STA    <$05                        ; $8AC2
        CLR    <$18                        ; $8AC4
        CLR    <$19                        ; $8AC6
        LDA    #$0F                        ; $8AC8
        STA    <$68                        ; $8ACA
        BRA    loc_8AD3                    ; $8ACC

loc_8ACE:
        JSR    >LASPAIR                    ; $8ACE
        BRA    P8BSTEP                     ; $8AD1

loc_8AD3:
        JMP    >loc_B85A                   ; $8AD3
        FCB     $7A ; $8AD6
        CLR    <$89                        ; $8AD7

P8BSTEP:
        TST    <$6A                        ; $8AD9
        BEQ    loc_8B13                    ; $8ADB
        DEC    <$6A                        ; $8ADD
        LDD    <$6B                        ; $8ADF
        ADDD   <$6E                        ; $8AE1
        ANDA   #$07                        ; $8AE3
        STD    <$6B                        ; $8AE5
        LDA    <$6D                        ; $8AE7
        ADDA   <$70                        ; $8AE9
        STA    <$6D                        ; $8AEB
        CMPA   #$20                        ; $8AED
        BCS    loc_8B11                    ; $8AEF
        CMPA   #$FA                        ; $8AF1
        BHI    loc_8B11                    ; $8AF3
        SUBA   <$05                        ; $8AF5
        INCA                               ; $8AF7
        CMPA   #$08                        ; $8AF8
        BCC    loc_8B13                    ; $8AFA
        LDD    <$6B                        ; $8AFC
        SUBD   <$03                        ; $8AFE
        ANDA   #$07                        ; $8B00
        BNE    loc_8B13                    ; $8B02
        CMPB   <$2D                        ; $8B04
        BCS    loc_8B13                    ; $8B06
        SUBB   <$2D                        ; $8B08
        CMPB   #$18                        ; $8B0A
        BCC    loc_8B13                    ; $8B0C
        JSR    >loc_8B14                   ; $8B0E

loc_8B11:
        CLR    <$6A                        ; $8B11

loc_8B13:
        RTS                                ; $8B13

loc_8B14:
        TST    <$68                        ; $8B14
        BNE    loc_8B34                    ; $8B16
        TST    <$67                        ; $8B18
        BNE    loc_8B34                    ; $8B1A
        LDA    #$14                        ; $8B1C
        STA    <$67                        ; $8B1E
        INC    <$69                        ; $8B20
        DEC    <$9E                        ; $8B22
        CLR    <$18                        ; $8B24
        CLR    <$19                        ; $8B26
        CLR    <$5E                        ; $8B28
        CLR    <$7A                        ; $8B2A
        CLR    <$89                        ; $8B2C
        CLR    <$07                        ; $8B2E
        JMP    >loc_5CA3                   ; $8B30
        FCB     $12 ; $8B33

loc_8B34:
        RTS                                ; $8B34

sub_8B35:
        TST    <$39                        ; $8B35
        BNE    P8ECEND                     ; $8B37
        LDA    <$05                        ; $8B39
        JSR    >sub_86DA                   ; $8B3B
        ADDA   #$06                        ; $8B3E
        CMPA   #$0D                        ; $8B40
        BCC    loc_8B50                    ; $8B42
        LDA    <$38                        ; $8B44
        SUBA   <$2D                        ; $8B46
        ADDA   #$08                        ; $8B48
        CMPA   #$20                        ; $8B4A
        LBCS   loc_7ED1                    ; $8B4C

loc_8B50:
        TST    <$6A                        ; $8B50
        BNE    P8ECEND                     ; $8B52
        TST    <$71                        ; $8B54
        BNE    P8ECEND                     ; $8B56
        LDA    <<$4,U                      ; $8B58
        CMPA   #$03                        ; $8B5A
        LBEQ   loc_B63D                    ; $8B5C
        LDA    #$32                        ; $8B60
        STA    <$6A                        ; $8B62
        JSR    >sub_A149                   ; $8B64
        NOP                                ; $8B67
        LDD    ,U                          ; $8B68
        ADDD   #$0004                      ; $8B6A
        ANDA   #$07                        ; $8B6D
        STD    <$6B                        ; $8B6F
        LDD    #$0003                      ; $8B71
        LDA    <$38                        ; $8B74
        CMPA   <$2B                        ; $8B76
        BCS    P8BRIGHT                    ; $8B78
        LDD    #$FFFD                      ; $8B7A
        BRA    P8BVSET                     ; $8B7D

P8BRIGHT:
        LDD    #$0003                      ; $8B7F

P8BVSET:
        STD    <$6E                        ; $8B82
        LDA    <<$3,U                      ; $8B84
        ADDA   #$04                        ; $8B86
        STA    <$6D                        ; $8B88
        LDB    #$01                        ; $8B8A
        CMPA   <$05                        ; $8B8C
        BCS    P8BYSET                     ; $8B8E
        LDB    #$FF                        ; $8B90

P8BYSET:
        STB    <$70                        ; $8B92

P8ECEND:
        RTS                                ; $8B94

; Prepare projectile draw state before the main compositor runs.
BPREP:
        LDD    #$0000                      ; $8B95
        STD    <$73                        ; $8B98
        TST    <$6A                        ; $8B9A
        BEQ    P8BPDONE                    ; $8B9C
        LDD    <$6B                        ; $8B9E
        SUBD   <$03                        ; $8BA0
        ANDA   #$07                        ; $8BA2
        BNE    P8BPDONE                    ; $8BA4
        TFR    B,A                         ; $8BA6
        LSRB                               ; $8BA8
        ANDB   #$03                        ; $8BA9
        LDX    #$8BCB                      ; $8BAB
        LDB    B,X                         ; $8BAE
        STB    <$75                        ; $8BB0
        TFR    A,B                         ; $8BB2
        LSRB                               ; $8BB4
        LSRB                               ; $8BB5
        LSRB                               ; $8BB6
        PSHS   B                           ; $8BB7
        LDA    <$6D                        ; $8BB9
        ANDA   #$F0                        ; $8BBB
        LDB    #$02                        ; $8BBD
        MUL                                ; $8BBF
        ADDD   #$BE00                      ; $8BC0
        TFR    D,X                         ; $8BC3
        PULS   B                           ; $8BC5
        ABX                                ; $8BC7
        STX    <$73                        ; $8BC8

P8BPDONE:
        RTS                                ; $8BCA
        FCB     $3F,$CF,$F3,$FC ; $8BCB

sub_8BCF:
        PSHS   Y,X,D,CC                    ; $8BCF
        ORCC   #$50                        ; $8BD1
        JSR    >sub_5CC1                   ; $8BD3
        LEAY   >$2400,X                    ; $8BD6
        LDX    #$E600                      ; $8BDA
        LDA    #$03                        ; $8BDD
        STA    <<$2,X                      ; $8BDF
        LDA    <$72                        ; $8BE1
        LDB    #$FF                        ; $8BE3
        BSR    sub_8BFC                    ; $8BE5
        LDA    <$6D                        ; $8BE7
        ANDA   #$0E                        ; $8BE9
        COMA                               ; $8BEB
        STA    <$72                        ; $8BEC
        LDB    <$75                        ; $8BEE
        BSR    sub_8BFC                    ; $8BF0
        LDA    #$07                        ; $8BF2
        STA    <<$2,X                      ; $8BF4
        LDA    #$FF                        ; $8BF6
        STA    ,X                          ; $8BF8
        PULS   CC,D,X,Y,PC                 ; $8BFA

sub_8BFC:
        STA    ,X                          ; $8BFC
        STB    ,Y                          ; $8BFE
        DECA                               ; $8C00
        STA    ,X                          ; $8C01
        STB    ,Y                          ; $8C03
        RTS                                ; $8C05
        FCB     $4A,$A7,$84,$F7,$E2,$38,$39 ; $8C06

sub_8C0D:
        CLR    <$78                        ; $8C0D
        LDA    <$42                        ; $8C0F
        CMPA   #$00                        ; $8C11
        BNE    loc_8C1D                    ; $8C13
        LDA    <$05                        ; $8C15
        ANDA   #$0F                        ; $8C17
        CMPA   #$0B                        ; $8C19
        BCS    loc_8C1F                    ; $8C1B

loc_8C1D:
        INC    <$78                        ; $8C1D

loc_8C1F:
        JMP    >loc_88F9                   ; $8C1F
        FCB     $12,$12 ; $8C22

loc_8C24:
        LBCS   loc_8CF9                    ; $8C24
        LDA    #$04                        ; $8C28
        STA    <$77                        ; $8C2A
        LDU    #$7736                      ; $8C2C
        CMPX   #$BFA0                      ; $8C2F
        BCC    loc_8C3E                    ; $8C32
        TST    <$78                        ; $8C34
        LBEQ   loc_8CF9                    ; $8C36
        LDX    <$14                        ; $8C3A
        BRA    P8GCOL                      ; $8C3C

loc_8C3E:
        LDU    #$7732                      ; $8C3E
        LDX    <$14                        ; $8C41
        LDA    <$0D                        ; $8C43
        CMPA   #$C0                        ; $8C45
        BCS    P8GCOL                      ; $8C47
        LDX    <$16                        ; $8C49

P8GCOL:
        LDB    <$0D                        ; $8C4B
        ANDB   #$1F                        ; $8C4D
        ABX                                ; $8C4F

P8GLOOP:
        CLRA                               ; $8C50
        LDB    ,X+                         ; $8C51
        CMPB   #$20                        ; $8C53
        LBEQ   P8GNEXT                     ; $8C55
        CMPB   #$51                        ; $8C59
        BEQ    loc_8C65                    ; $8C5B
        CMPB   #$60                        ; $8C5D
        BEQ    loc_8C65                    ; $8C5F
        CMPB   #$6C                        ; $8C61
        BNE    loc_8C6B                    ; $8C63

loc_8C65:
        STA    <$64,U                      ; $8C65
        JMP    >loc_B922                   ; $8C68

loc_8C6B:
        JMP    >dispatch_packed_ground
assign_escape:
        FCB    $3A,$3F,$3D,$32,$20,$2F,$3D,$2D,$20,$3E,$39,$20,$2F,$42,$33,$3E,$FF

        ZMB    $8C82-*

; First entry of an unrolled terrain-span compositor. Jumping farther
; into the sequence omits leading row operations for a shorter span.
GSPAN0:
        LDA    <<$0,U                      ; $8C82
        ANDA   <<$0,Y                      ; $8C84
        STA    <<$0,U                      ; $8C86

GSPAN1:
        LDA    <<$A,U                      ; $8C88
        ANDA   <<$8,Y                      ; $8C8A
        STA    <<$A,U                      ; $8C8C

GSPAN2:
        LDA    <$14,U                      ; $8C8E
        ANDA   <$10,Y                      ; $8C91
        STA    <$14,U                      ; $8C94

GSPAN3:
        LDA    <$1E,U                      ; $8C97
        ANDA   <$18,Y                      ; $8C9A
        STA    <$1E,U                      ; $8C9D

GSPAN4:
        LDA    <$28,U                      ; $8CA0
        ANDA   <$20,Y                      ; $8CA3
        STA    <$28,U                      ; $8CA6

GSPAN5:
        LDA    <$32,U                      ; $8CA9
        ANDA   <$28,Y                      ; $8CAC
        STA    <$32,U                      ; $8CAF

GSPAN6:
        LDA    <$3C,U                      ; $8CB2
        ANDA   <$30,Y                      ; $8CB5
        STA    <$3C,U                      ; $8CB8

GSPAN7:
        LDA    <$46,U                      ; $8CBB
        ANDA   <$38,Y                      ; $8CBE
        STA    <$46,U                      ; $8CC1
        PULS   X,U                         ; $8CC4

P8GNEXT:
        LEAU   <<$1,U                      ; $8CC6
        DEC    <$77                        ; $8CC8
        LBNE   P8GLOOP                     ; $8CCA
        LDX    <$0C                        ; $8CCE
        CMPX   #$BFA0                      ; $8CD0
        LBCS   loc_8CF9                    ; $8CD3
        CMPX   #$BFC0                      ; $8CD7
        BCC    loc_8CF9                    ; $8CDA
        TST    <$78                        ; $8CDC
        BEQ    loc_8CF9                    ; $8CDE
        TFR    U,D                         ; $8CE0
        CMPD   #$7736                      ; $8CE2
        BNE    loc_8CF9                    ; $8CE6
        LDU    #$7736                      ; $8CE8
        LDX    <$16                        ; $8CEB
        LDB    <$0D                        ; $8CED
        ANDB   #$1F                        ; $8CEF
        ABX                                ; $8CF1
        LDA    #$04                        ; $8CF2
        STA    <$77                        ; $8CF4
        LBRA   P8GLOOP                     ; $8CF6

loc_8CF9:
        RTS                                ; $8CF9
        FCB     $31,$2B,$37,$2F,$20,$39,$40,$2F,$3C ; $8CFA

reset_render_pointers:
        LDX    #$7DAA                      ; $8D03
        LDD    #$FFFF                      ; $8D06
        STD    ,X++                        ; $8D09
        STD    ,X++                        ; $8D0B
        STD    ,X++                        ; $8D0D
        STD    ,X                          ; $8D0F
        RTS                                ; $8D11

; Five-byte records: pattern pointer, destination adjustment, span entry.
; The dispatcher at $8C6F indexes by five and jumps to the selected entry.
ground_span_dispatch:
        FDB    $781B
        FCB    $7F
        FDB    $781C
        FCB    $7E
        FDB    $781D
        FCB    $7D
        FDB    $781E
        FCB    $7C
        FDB    $781F
        FCB    $7B
        FDB    $7820
        FCB    $7A
        FDB    $7821
        FCB    $79
        FDB    $78A2
        FCB    $78
        FDB    $789B
        FCB    $70
        FDB    $7894
        FCB    $68
        FDB    $788D
        FCB    $60
        FDB    $7886
        FCB    $58
        FDB    $787F
        FCB    $50
        FDB    $7878
        FCB    $48
        FDB    $7871
        FCB    $41
        FDB    $78EA
        FCB    $3A
        FDB    $78E3
        FCB    $33
        FDB    $78DC
        FCB    $2C
        FDB    $78D5
        FCB    $25
        FDB    $78D6
        FCB    $25
        FDB    $78DF
        FCB    $2C
        FDB    $78E8
        FCB    $33
        FDB    $78F1
        FCB    $3A
        FDB    $797A
        FCB    $41
        FDB    $7983
        FCB    $48
        FDB    $798C
        FCB    $50
        FDB    $7995
        FCB    $58
        FDB    $799E
        FCB    $60
        FDB    $79A7
        FCB    $68
        FDB    $79B0
        FCB    $70
        FDB    $79B1
        FCB    $71
        FDB    $7A32
        FCB    $72
        FDB    $7F19
        FCB    $7
        FDB    $7A33
        FCB    $73
        FDB    $7A34
        FCB    $73
        FDB    $7A35
        FCB    $72
        FDB    $7A36
        FCB    $71
        FDB    $7A27
        FCB    $61
        FDB    $7A20
        FCB    $5A
        FDB    $7A19
        FCB    $53
        FDB    $7A9A
        FCB    $53
        FDB    $7AA3
        FCB    $5A
        FDB    $7AAC
        FCB    $61
        FDB    $7AC5
        FCB    $78
        FDB    $7AC6
        FCB    $79
        FDB    $7AC7
        FCB    $7A
        FDB    $7AC8
        FCB    $7B
        FDB    $7AC9
        FCB    $7C
        FDB    $7B4A
        FCB    $7D
        FDB    $7B4B
        FCB    $7E
        FDB    $7B4C
        FCB    $7F
        FDB    $7B4D
        FCB    $7A
        FDB    $7B4E
        FCB    $7A
        FDB    $7B47
        FCB    $73
        FDB    $7B48
        FCB    $73
        FDB    $7B51
        FCB    $7A
        FDB    $7BD2
        FCB    $7A
        FDB    $7B9B
        FCB    $40
        FDB    $7B94
        FCB    $38
        FDB    $7B8D
        FCB    $31
        FDB    $7B86
        FCB    $2A
        FDB    $7B7F
        FCB    $23
        FDB    $7B78
        FCB    $1C
        FDB    $7B71
        FCB    $15
        FDB    $7BEA
        FCB    $E
        FDB    $7BE3
        FCB    $7
        FDB    $7BE4
        FCB    $7
        FDB    $7BED
        FCB    $E
        FDB    $7BF6
        FCB    $15
        FDB    $7BFF
        FCB    $1C
        FDB    $7C08
        FCB    $23
        FDB    $7C11
        FCB    $2A
        FDB    $7C9A
        FCB    $31
        FDB    $7CA3
        FCB    $38
        FDB    $7CAC
        FCB    $40
        FDB    $7CBD
        FCB    $51
        FDB    $7CBE
        FCB    $52
        FDB    $7CBF
        FCB    $53
        FDB    $7CC0
        FCB    $54
        FDB    $7CC1
        FCB    $55
        FDB    $7D42
        FCB    $56
        FDB    $7D43
        FCB    $57
        FDB    $7D44
        FCB    $56
        FDB    $7D45
        FCB    $55
        FDB    $7D46
        FCB    $54
        FDB    $7D47
        FCB    $53
        FDB    $7D48
        FCB    $52
        FDB    $7D49
        FCB    $51
dispatch_packed_ground:
        LDA    #3
        MUL
        LDY    #ground_span_dispatch
        LEAY   D,Y
        PSHS   U,X
        LDB    2,Y
        TFR    B,A
        ANDB   #7
        LDX    #ground_span_entries
        ASLB
        LDX    B,X
        LSRA
        LSRA
        LSRA
        SUBA   #7
        LDB    #10
        MUL
        SEX
        LEAU   D,U
        LDY    ,Y
        JMP    ,X
ground_span_entries:
        FDB    GSPAN0,GSPAN1,GSPAN2,GSPAN3,GSPAN4,GSPAN5,GSPAN6,GSPAN7

resident_scan_key_matrix:
        ORCC   #$50                        ; $B9F9
        PSHS   X                           ; $B9FB
        LDX    #menu_key_codes                      ; $B9FD
        LDB    #$FE                        ; $BA00

resident_loc_BA02:
        STB    <$28                        ; $BA02
        STB    >PIA_PORT_A                 ; $BA04
        LDA    #$0F                        ; $BA07

resident_loc_BA09:
        STA    <$2A                        ; $BA09
        STA    >PIA_PORT_B                 ; $BA0B
        LDA    #$10                        ; $BA0E

resident_loc_BA10:
        BITA   >PIA_PORT_B                 ; $BA10
        BEQ    resident_loc_BA26                    ; $BA13
        LEAX   <<$1,X                      ; $BA15
        ASLA                               ; $BA17
        BNE    resident_loc_BA10                    ; $BA18
        LDA    <$2A                        ; $BA1A
        SUBA   #$08                        ; $BA1C
        BPL    resident_loc_BA09                    ; $BA1E
        ASLB                               ; $BA20
        INCB                               ; $BA21
        BCS    resident_loc_BA02                    ; $BA22
        BRA    resident_loc_BA28                    ; $BA24

resident_loc_BA26:
        STA    <$29                        ; $BA26

resident_loc_BA28:
        JSR    >loc_6FA9                   ; $BA28
        LDA    ,X                          ; $BA2B
        PULS   X,PC                        ; $BA2D
menu_key_codes:
        FCB     $FF,$21,$FF,$FF,$FF,$FF,$36,$3A,$FF,$2A,$FF,$FF ; $BA2F
        FCB     $FF,$33,$35,$39,$26,$29,$27,$FF,$FF,$34,$3F,$31 ; $BA3B
        FCB     $3E,$28,$25,$FF,$FF,$FF,$32,$43,$3C,$41,$FF,$24 ; $BA47
        FCB     $FF,$FF,$2D,$30,$2F,$3B,$FF,$01,$FF,$37,$2E,$38 ; $BA53
        FCB     $40,$2B,$FF,$02,$46,$FF,$42,$FF,$2C,$3D,$FF,$FF ; $BA5F
        FCB     $FF,$FF,$44,$FF,$00 ; $BA6B


        ZMB    $8ECA-*
sub_8ECA:
        TST    <$42                        ; $8ECA
        BEQ    P8CAEND                     ; $8ECC
        JMP    >loc_BA93                   ; $8ECE
        FCB     $01,$97,$76 ; $8ED1

loc_8ED4:
        LDA    <$05                        ; $8ED4
        ADDA   #$07                        ; $8ED6
        ANDA   #$0F                        ; $8ED8
        STA    <$1B                        ; $8EDA
        LDB    #$0A                        ; $8EDC
        MUL                                ; $8EDE
        LDU    #$7732                      ; $8EDF
        LEAU   D,U                         ; $8EE2
        LDA    <$05                        ; $8EE4
        ANDA   #$0F                        ; $8EE6
        CMPA   #$09                        ; $8EE8
        BCS    P8CATOP                     ; $8EEA
        LEAU   <<$4,U                      ; $8EEC

P8CATOP:
        LDA    <$2E                        ; $8EEE
        LDB    #$20                        ; $8EF0
        MUL                                ; $8EF2
        LDX    #$8F28                      ; $8EF3
        LEAX   D,X                         ; $8EF6
        LDA    #$08                        ; $8EF8
        STA    <$1C                        ; $8EFA

P8CAROW:
        LDA    ,X+                         ; $8EFC
        ANDA   ,U                          ; $8EFE
        STA    ,U                          ; $8F00
        LDA    ,X+                         ; $8F02
        ANDA   <<$1,U                      ; $8F04
        STA    <<$1,U                      ; $8F06
        LDA    ,X+                         ; $8F08
        ANDA   <<$2,U                      ; $8F0A
        STA    <<$2,U                      ; $8F0C
        LDA    ,X+                         ; $8F0E
        ANDA   <<$3,U                      ; $8F10
        STA    <<$3,U                      ; $8F12
        INC    <$1B                        ; $8F14
        LDA    <$1B                        ; $8F16
        CMPA   #$10                        ; $8F18
        BNE    P8CAADV                     ; $8F1A
        LDU    #$7736                      ; $8F1C
        BRA    P8CANEXT                    ; $8F1F

P8CAADV:
        LEAU   <<$A,U                      ; $8F21

P8CANEXT:
        DEC    <$1C                        ; $8F23
        BNE    P8CAROW                     ; $8F25

P8CAEND:
        RTS                                ; $8F27

; Pattern data for the carried human sprite.
HUMCARRYART:
        FCB     $FF,$CF,$FF,$FF,$FF,$EF,$FF,$FF,$FF,$E7,$FF,$FF ; $8F28
        FCB     $FF,$C7,$FF,$FF,$FF,$C7,$FF,$FF,$FF,$CF,$FF,$FF ; $8F34
        FCB     $FF,$CF,$FF,$FF,$FF,$CF,$FF,$FF,$FF,$E7,$FF,$FF ; $8F40
        FCB     $FF,$F7,$FF,$FF,$FF,$F3,$FF,$FF,$FF,$E3,$FF,$FF ; $8F4C
        FCB     $FF,$E3,$FF,$FF,$FF,$E7,$FF,$FF,$FF,$E7,$FF,$FF ; $8F58
        FCB     $FF,$E7,$FF,$FF,$FF,$F3,$FF,$FF,$FF,$FB,$FF,$FF ; $8F64
        FCB     $FF,$F9,$FF,$FF,$FF,$F1,$FF,$FF,$FF,$F1,$FF,$FF ; $8F70
        FCB     $FF,$F3,$FF,$FF,$FF,$F3,$FF,$FF,$FF,$F3,$FF,$FF ; $8F7C
        FCB     $FF,$F9,$FF,$FF,$FF,$FD,$FF,$FF,$FF,$FC,$FF,$FF ; $8F88
        FCB     $FF,$F8,$FF,$FF,$FF,$F8,$FF,$FF,$FF,$F9,$FF,$FF ; $8F94
        FCB     $FF,$F9,$FF,$FF,$FF,$F9,$FF,$FF,$FF,$FC,$FF,$FF ; $8FA0
        FCB     $FF,$FE,$FF,$FF,$FF,$FE,$7F,$FF,$FF,$FC,$7F,$FF ; $8FAC
        FCB     $FF,$FC,$7F,$FF,$FF,$FC,$FF,$FF,$FF,$FC,$FF,$FF ; $8FB8
        FCB     $FF,$FC,$FF,$FF,$FF,$FE,$7F,$FF,$FF,$FF,$7F,$FF ; $8FC4
        FCB     $FF,$FF,$3F,$FF,$FF,$FE,$3F,$FF,$FF,$FE,$3F,$FF ; $8FD0
        FCB     $FF,$FE,$7F,$FF,$FF,$FE,$7F,$FF,$FF,$FE,$7F,$FF ; $8FDC
        FCB     $FF,$FF,$3F,$FF,$FF,$FF,$BF,$FF,$FF,$FF,$9F,$FF ; $8FE8
        FCB     $FF,$FF,$1F,$FF,$FF,$FF,$1F,$FF,$FF,$FF,$3F,$FF ; $8FF4
        FCB     $FF,$FF,$3F,$FF,$FF,$FF,$3F,$FF,$FF,$FF,$9F,$FF ; $9000
        FCB     $FF,$FF,$DF,$FF,$FF,$FF,$CF,$FF,$FF,$FF,$8F,$FF ; $900C
        FCB     $FF,$FF,$8F,$FF,$FF,$FF,$9F,$FF,$FF,$FF,$9F,$FF ; $9018
        FCB     $FF,$FF,$9F,$FF ; $9024

sub_9028:
        LDA    <<$4,U                      ; $9028
        CMPA   #$07                        ; $902A
        BEQ    loc_9031                    ; $902C
        JMP    >ACTORHIT                   ; $902E

loc_9031:
        RTS                                ; $9031

sub_9032:
        LDA    <<$4,U                      ; $9032
        CMPA   #$07                        ; $9034
        BEQ    loc_903B                    ; $9036
        JMP    >loc_ABD8                   ; $9038

loc_903B:
        LDA    <<$3,U                      ; $903B
        ANDA   #$0C                        ; $903D
        LSRA                               ; $903F
        ORA    #$C0                        ; $9040
        JMP    >arm_fall_commit           ; $9042

sub_9045:
        CMPA   #$24                        ; $9045
        BCC    loc_9055                    ; $9047
        CMPA   #$20                        ; $9049
        BCS    loc_904F                    ; $904B
        ANDA   #$03                        ; $904D

loc_904F:
        LDX    #$B540                      ; $904F
        LDA    A,X                         ; $9052
        RTS                                ; $9054

loc_9055:
        ANDA   #$03                        ; $9055
        CMPA   #$03                        ; $9057
        BEQ    loc_905E                    ; $9059
        LDA    #$03                        ; $905B
        RTS                                ; $905D

loc_905E:
        LDA    #$02                        ; $905E
        RTS                                ; $9060

sub_9061:
        LDA    #$08                        ; $9061
        STA    <$1B                        ; $9063
        BITB   #$40                        ; $9065
        BNE    loc_9071                    ; $9067
        ANDB   #$38                        ; $9069
        LDX    #$B500                      ; $906B
        LEAX   B,X                         ; $906E
        RTS                                ; $9070

loc_9071:
        LDX    #$9086                      ; $9071
        BITB   #$08                        ; $9074
        BEQ    loc_907E                    ; $9076
        LDA    #$0F                        ; $9078
        STA    <$1B                        ; $907A
        LEAX   <<-$7,X                     ; $907C

loc_907E:
        RTS                                ; $907E
        FCB     $C1,$94,$94,$C1,$D5,$B6,$77,$E7,$F7,$F3,$E3,$E3 ; $907F
        FCB     $E7,$E7,$E7,$8F,$39 ; $908B

sub_9090:
        LDD    ,U                          ; $9090
        ADDD   #$0004                      ; $9092
        ANDA   #$07                        ; $9095
        STD    <$59                        ; $9097
        LDA    <<$3,U                      ; $9099
        CMPA   #$FD                        ; $909B
        BCC    loc_90A1                    ; $909D
        ADDA   #$02                        ; $909F

loc_90A1:
        STA    <$5C                        ; $90A1
        LDA    #$0E                        ; $90A3
        STA    <$46                        ; $90A5
        RTS                                ; $90A7

sub_90A8:
        CLR    <$A3                        ; $90A8
        CLR    <$4F                        ; $90AA
        CLR    <$54                        ; $90AC
        LDY    #$91AB                      ; $90AE
        STY    <$4C                        ; $90B2
        BRA    loc_90BC                    ; $90B5

loc_90B7:
        CLR    <$6A                        ; $90B7
        CLR    <$71                        ; $90B9
        RTS                                ; $90BB

loc_90BC:
        LDA    <$46                        ; $90BC
        LBEQ   loc_91AA                    ; $90BE
        CMPA   #$0E                        ; $90C2
        LBHI   loc_91AA                    ; $90C4
        LDA    #$0E                        ; $90C8
        SUBA   <$46                        ; $90CA
        ASLA                               ; $90CC
        ASLA                               ; $90CD
        ASLA                               ; $90CE
        ASLA                               ; $90CF
        STA    <$4A                        ; $90D0
        LDD    <$59                        ; $90D2
        SUBD   <$03                        ; $90D4
        ANDA   #$07                        ; $90D6
        CMPA   #$00                        ; $90D8
        BEQ    loc_90F6                    ; $90DA
        CMPA   #$01                        ; $90DC
        BEQ    loc_90F0                    ; $90DE
        CMPA   #$07                        ; $90E0
        LBNE   loc_91AA                    ; $90E2
        CMPB   #$C0                        ; $90E6
        LBCS   loc_91AA                    ; $90E8
        LDA    #$FF                        ; $90EC
        BRA    loc_90F6                    ; $90EE

loc_90F0:
        CMPB   #$40                        ; $90F0
        LBCC   loc_91AA                    ; $90F2

loc_90F6:
        PSHS   D                           ; $90F6
        ANDB   #$06                        ; $90F8
        ADDB   <$4A                        ; $90FA
        LDA    <$5C                        ; $90FC
        BITA   #$08                        ; $90FE
        BEQ    loc_9104                    ; $9100
        ADDB   #$08                        ; $9102

loc_9104:
        CLRA                               ; $9104
        STD    <$55                        ; $9105
        JSR    >expand_explosion
        NOP
        NOP
        PULS   D                           ; $910C
        ASRA                               ; $910E
        RORB                               ; $910F
        ASRA                               ; $9110
        RORB                               ; $9111
        ASRA                               ; $9112
        RORB                               ; $9113
        STB    <$47                        ; $9114
        STD    <$48                        ; $9116
        LDA    <$5C                        ; $9118
        ANDA   #$F0                        ; $911A
        LDB    #$02                        ; $911C
        MUL                                ; $911E
        ADDD   #$BE00                      ; $911F
        ADDD   <$48                        ; $9122
        STD    <$48                        ; $9124
        BRA    explosion_dispatch
escape_visible:
        FCB    $2F,$3D,$2D,$FF
        FCB    $20,$20,$20,$FF
explosion_dispatch:
        LDX    <$48                        ; $9130
        JMP    >loc_6B4F                   ; $9132
        FCB     $12,$12 ; $9135

loc_9137:
        CMPB   #$24                        ; $9137
        BCC    loc_9141                    ; $9139
        LDA    <$0A                        ; $913B
        CMPA   #$24                        ; $913D
        BCS    loc_9145                    ; $913F

loc_9141:
        INC    <$A3                        ; $9141
        BRA    loc_916F                    ; $9143

loc_9145:
        LDA    <$47                        ; $9145
        CMPA   #$08                        ; $9147
        BCS    loc_916F                    ; $9149
        CMPA   #$18                        ; $914B
        BCC    loc_916F                    ; $914D
        LDA    <$5C                        ; $914F
        CMPA   #$50                        ; $9151
        BCS    loc_916F                    ; $9153
        CMPA   #$B0                        ; $9155
        BCC    loc_916F                    ; $9157
        LDD    <$55                        ; $9159
        LDX    #explosion_buffer
        NOP
        NOP
        STX    <$50                        ; $9160
        LDB    <$4E                        ; $9162
        ASLB                               ; $9164
        ABX                                ; $9165
        STX    <$52                        ; $9166
        ADDB   <$4E                        ; $9168
        STB    <$54                        ; $916A
        INC    <$4F                        ; $916C
        RTS                                ; $916E

loc_916F:
        LDX    <$48                        ; $916F

loc_9171:
        LDD    ,U++                        ; $9171
        LEAX   A,X                         ; $9173
        STB    <$4B                        ; $9175
        TFR    X,D                         ; $9177
        SUBD   <$48                        ; $9179
        ANDB   #$1F                        ; $917B
        BITB   #$10                        ; $917D
        BEQ    loc_9183                    ; $917F
        ORB    #$E0                        ; $9181

loc_9183:
        ADDB   <$47                        ; $9183
        CMPB   #$20                        ; $9185
        BCC    loc_91A3                    ; $9187
        CMPX   #$BE40                      ; $9189
        BCS    loc_91A3                    ; $918C
        CMPX   #$C000                      ; $918E
        BCC    loc_91A3                    ; $9191
        TST    <$A3                        ; $9193
        BEQ    loc_919D                    ; $9195
        LDA    <$4E                        ; $9197
        BITA   #$01                        ; $9199
        BEQ    loc_91A3                    ; $919B

loc_919D:
        STX    ,Y++                        ; $919D
        LDA    <$4B                        ; $919F
        STA    ,Y+                         ; $91A1

loc_91A3:
        DEC    <$4E                        ; $91A3
        BNE    loc_9171                    ; $91A5
        STY    <$4C                        ; $91A7

loc_91AA:
        RTS                                ; $91AA
        FCB     $C4,$60,$FF,$FC,$FF,$FD,$FC,$EC,$DF,$FF,$1F,$0F ; $91AB
        FCB     $1F,$FF,$FE,$FF,$7F,$3F,$1F,$0F,$07,$86,$BF,$F0 ; $91B7
        FCB    $E0,$C0,$0,$80,$C0,$E0,$F0,$F8,$FC,$D,$90,$7C
        FCB    $64,$7C,$60,$0,$8,$30,$64,$7C,$0,$D,$B0,$7C
        FCB    $60,$7C,$C,$7C,$0,$9,$90,$64,$7C,$64,$0,$D
        FCB    $90,$7C,$4C,$7C,$4C,$0,$C,$30,$7C,$60,$7C,$0
        FCB    $D,$B0,$7C,$60,$78,$60,$7C,$0,$C,$10,$7E,$18
        FCB    $0,$C,$30,$7C,$64,$7C,$0,$8,$30,$60,$7C,$0
        FCB    $B,$10,$44,$28,$10,$0,$0,$0,$55,$53,$57,$58
        FCB    $59,$FF,$20,$20,$20,$20,$20,$FF,$3,$C3,$0,$0
; Decode a list into the buffer used by both the clipped and fast renderer.
; Each selector packs an 11-bit stream offset and a five-bit word count.
expand_explosion:
        LDX    #explosion_pointers
        LDD    D,X
        PSHS   A
        ANDA   #7
        LDU    #explosion_pairs
        LEAU   D,U
        PULS   A
        LSRA
        LSRA
        LSRA
        STA    <$4E
        PSHS   Y,A
        LDY    #explosion_buffer
        LDX    #explosion_dictionary
expand_pair:
        LDB    ,U+
        CMPB   #224
        BCS    emit_single
        CMPB   #255
        BEQ    emit_escape
        SUBB   #224
        ASLB
        PSHS   X
        LDX    #explosion_motifs
        LDD    B,X
        PULS   X
        PSHS   B
        TFR    A,B
        BSR    emit_pair
        PULS   B
        DEC    ,S
        BRA    emit_single
emit_escape:
        LDB    ,U+
emit_single:
        BSR    emit_pair
        DEC    ,S
        BNE    expand_pair
        LEAS   1,S
        LDU    #explosion_buffer
        PULS   Y,PC
emit_pair:
        CLRA
        ASLB
        ROLA
        LDD    D,X
        STD    ,Y++
        RTS

resident_load_menu_font:
        JSR    >load_wave_font
        LDA    #$46
        LDY    #resident_space_glyph
        JMP    >load_one_glyph

resident_space_glyph:
        FCB    $FF,$FF,$FF,$FF,$11,$75,$75,$11,$D7,$D7,$17,$FF
        FCB    $FF,$FF,$FF,$FF
explosion_pointers:
        FDB    $2928,$212B,$312F,$2934,$147C,$1937,$1937,$1937,$293A,$293E,$3143,$3149
        FDB    $314D,$2952,$3157,$315C,$3961,$3968,$316E,$3972,$3178,$317D,$3182,$3187
        FDB    $418C,$4991,$4197,$399D,$41A3,$39AA,$39B0,$41B6,$61BD,$51C6,$59CF,$61D7
        FDB    $71E0,$61EC,$61F5,$71FE,$5A0A,$6210,$6A17,$5A20,$7228,$7234,$7A40,$6A4D
        FDB    $5A58,$6A61,$626B,$5A75,$827E,$7A8A,$7A96,$7AA1,$72AC,$62B9,$62C5,$6AD1
        FDB    $8ADB,$82E5,$7AEF,$82F7,$8AFF,$8310,$8320,$9330,$8B41,$7B4C,$7B55,$835D
        FDB    $7B67,$8375,$9385,$7B95,$83A3,$7BAE,$83BA,$7BC6,$7BD1,$83DE,$7BEA,$7BF6
        FDB    $8403,$8C11,$8420,$7C2E,$8C3C,$8449,$7C55,$8461,$946D,$8000,$800E,$881F
        FDB    $8030,$783E,$784A,$8856,$9063,$8077,$8086,$8897,$78A9,$78B7,$88C6,$78D6
        FDB    $80E3,$80F5,$8906,$7917
explosion_pairs:
        FCB    $DD,$16,$19,$B,$E6,$E1,$DE,$2C,$44,$77,$DF,$F
        FCB    $10,$11,$FF,$E0,$27,$27,$1C,$E6,$E1,$FF,$E1,$25
        FCB    $2C,$FF,$E2,$78,$F,$11,$10,$FF,$E3,$EB,$A,$1C
        FCB    $EF,$E1,$FF,$E4,$50,$25,$FF,$E5,$FF,$E6,$F,$F7
        FCB    $3C,$2,$E1,$0,$51,$1E,$45,$B,$F,$1,$E7,$52
        FCB    $4C,$79,$3B,$EC,$3,$7A,$19,$B,$16,$E6,$E1,$43
        FCB    $79,$7B,$FC,$E1,$43,$B,$27,$13,$E6,$E1,$FF,$E7
        FCB    $7B,$4E,$FC,$E1,$74,$13,$13,$1E,$4,$FD,$E1,$0
        FCB    $7C,$4E,$4C,$FF,$E8,$D,$44,$44,$FF,$E9,$FF,$EA
        FCB    $28,$E1,$0,$2,$52,$1E,$45,$B,$28,$29,$11,$FF
        FCB    $EB,$2C,$2C,$FF,$EC,$78,$E6,$E1,$43,$19,$19,$1C
        FCB    $F,$F7,$FF,$ED,$25,$25,$FF,$EE,$FF,$EF,$E6,$E1
        FCB    $FF,$F0,$B,$27,$1C,$F,$F7,$FF,$F1,$50,$50,$77
        FCB    $FF,$F2,$FD,$E1,$FF,$F3,$13,$13,$1E,$17,$28,$11
        FCB    $29,$3C,$E1,$3,$FF,$F4,$13,$45,$16,$28,$3A,$E7
        FCB    $46,$29,$29,$3C,$2,$45,$2,$52,$1E,$38,$13,$FF
        FCB    $F5,$E7,$3A,$47,$11,$29,$3C,$1E,$4,$1E,$2,$51
        FCB    $41,$27,$1E,$4,$7D,$E7,$3,$46,$29,$11,$3C,$3
        FCB    $E1,$7A,$B,$13,$38,$FD,$53,$3,$46,$29,$29,$FF
        FCB    $F6,$53,$5C,$2F,$47,$E1,$0,$2,$FF,$F7,$1C,$41
        FCB    $16,$FF,$F8,$7E,$7F,$FF,$F9,$25,$22,$6F,$53,$47
        FCB    $2,$E7,$7C,$13,$80,$1C,$FF,$FA,$81,$7E,$FF,$FB
        FCB    $82,$3A,$25,$D,$46,$3,$E1,$51,$38,$1C,$13,$4
        FCB    $7D,$83,$81,$FF,$FC,$3A,$25,$82,$47,$E1,$3,$FF
        FCB    $FD,$16,$27,$80,$FF,$FE,$7F,$83,$48,$F3,$EE,$3D
        FCB    $D,$84,$9,$48,$3E,$D,$49,$FE,$85,$F3,$EE,$20
        FCB    $0,$D,$86,$F3,$5,$9,$48,$21,$87,$9,$0,$3D
        FCB    $54,$22,$49,$5,$4,$3D,$3E,$F3,$EE,$88,$E0,$89
        FCB    $4,$4,$20,$0,$8A,$17,$17,$20,$E0,$55,$9,$9
        FCB    $20,$E0,$49,$9,$9,$8B,$0,$31,$1F,$5,$C,$0
        FCB    $56,$E0,$32,$C,$5,$2D,$4A,$E0,$1F,$F8,$56,$E0
        FCB    $1F,$5,$C,$0,$57,$E0,$55,$23,$2D,$20,$E0,$8C
        FCB    $2D,$5,$20,$E0,$8D,$5,$24,$20,$E0,$8E,$24,$23
        FCB    $F2,$E0,$32,$0,$F8,$F2,$E0,$32,$5,$F8,$D,$4A
        FCB    $E0,$32,$5,$F8,$22,$4A,$E0,$1F,$0,$5,$34,$8F
        FCB    $E0,$17,$14,$17,$0,$18,$90,$0,$E0,$58,$0,$12
        FCB    $57,$0,$E0,$58,$1,$5,$20,$E0,$32,$4,$0,$9
        FCB    $0,$1B,$E0,$E0,$91,$F4,$C,$92,$19,$18,$33,$E3
        FCB    $2E,$C,$C,$C,$93,$18,$12,$33,$E0,$FA,$C,$EA
        FCB    $59,$12,$A,$F2,$E0,$5A,$5,$EA,$2D,$94,$A,$19
        FCB    $95,$D,$D,$D,$14,$E0,$F8,$14,$9,$7,$2D,$0
        FCB    $96,$22,$22,$59,$E0,$FA,$17,$C,$EA,$97,$21,$21
        FCB    $2E,$E0,$FA,$2D,$5,$EA,$3D,$3E,$3E,$5A,$0,$E0
        FCB    $4,$14,$24,$0,$FE,$0,$F9,$E3,$98,$F4,$F0,$E1
        FCB    $F9,$35,$ED,$9,$F8,$ED,$EC,$1B,$EE,$9,$ED,$7
        FCB    $5,$9,$F0,$E5,$1B,$E8,$FA,$C,$5,$7,$6,$E1
        FCB    $99,$34,$3F,$54,$14,$0,$E0,$ED,$5,$1,$C,$21
        FCB    $9A,$21,$22,$9B,$34,$14,$E3,$ED,$24,$1,$5,$40
        FCB    $9C,$4B,$31,$21,$D,$6,$E8,$ED,$18,$0,$24,$4
        FCB    $22,$9D,$31,$21,$4B,$14,$0,$E3,$14,$C,$F4,$34
        FCB    $9E,$7,$23,$5,$6,$1,$7,$F0,$E7,$9F,$5,$7
        FCB    $24,$4,$6,$F4,$0,$F0,$E1,$A0,$24,$17,$5,$7
        FCB    $A1,$0,$12,$E9,$E1,$A2,$7,$A3,$7,$6,$E8,$E9
        FCB    $2,$3,$A4,$E2,$31,$6,$1,$E0,$F0,$35,$E3,$A5
        FCB    $41,$B,$1B,$31,$1,$E9,$E3,$F0,$1,$35,$0,$A6
        FCB    $B,$1C,$1B,$E8,$E9,$E3,$E9,$0,$E,$0,$A7,$1C
        FCB    $13,$A8,$1,$34,$E9,$E8,$E9,$9,$E2,$A9,$13,$41
        FCB    $AA,$18,$35,$FE,$36,$1,$7,$0,$4,$8,$AB,$35
        FCB    $21,$AC,$7,$23,$18,$5B,$1,$7,$7,$8,$5C,$23
        FCB    $40,$AD,$2A,$2A,$12,$AE,$1,$12,$7,$8,$AF,$A
        FCB    $3F,$B0,$EE,$24,$12,$B1,$E3,$E9,$25,$E,$2B,$37
        FCB    $E2,$E0,$8,$1,$E0,$F0,$E3,$E4,$F5,$37,$E2,$E4
        FCB    $E2,$E4,$E8,$E8,$8,$2,$3,$1B,$E3,$E4,$E2,$E4
        FCB    $E2,$E4,$E7,$F9,$E0,$E9,$E3,$E9,$E3,$E4,$F5,$B2
        FCB    $D,$40,$40,$5D,$4C,$5D,$E,$1D,$18,$4D,$E,$1D
        FCB    $18,$4D,$5E,$38,$B3,$3F,$3F,$5F,$4E,$5F,$23,$18
        FCB    $7,$36,$23,$23,$12,$36,$38,$60,$B4,$26,$26,$36
        FCB    $B5,$36,$18,$2A,$A,$B6,$18,$2A,$12,$B7,$60,$61
        FCB    $B8,$4F,$4F,$5B,$B9,$4D,$A,$A,$EB,$BA,$A,$A
        FCB    $E,$17,$62,$61,$5E,$39,$E2,$E8,$FB,$E8,$E4,$0
        FCB    $2,$F1,$10,$3,$37,$0,$EC,$8,$E2,$E4,$E2,$E4
        FCB    $F5,$37,$E2,$E4,$E2,$E4,$E2,$E4,$F5,$37,$E2,$E4
        FCB    $E2,$E4,$E2,$E8,$1A,$3,$10,$BB,$2B,$2C,$4B,$BC
        FCB    $A,$1D,$7,$BD,$12,$19,$7,$F6,$10,$BE,$26,$22
        FCB    $BF,$2B,$C0,$E,$B,$A,$62,$A,$16,$12,$1A,$3
        FCB    $10,$C1,$2F,$30,$26,$D,$63,$19,$2A,$EB,$C2,$B
        FCB    $12,$A,$4,$F6,$3,$C3,$30,$26,$2F,$C4,$18,$A
        FCB    $B,$C5,$7,$2A,$16,$F6,$10,$39,$1,$EC,$FB,$E8
        FCB    $F1,$30,$E5,$64,$65,$66,$39,$1,$1D,$1,$FB,$E5
        FCB    $C6,$E5,$30,$C7,$67,$65,$39,$EB,$E,$F1,$2,$E2
        FCB    $C8,$2,$EC,$68,$69,$67,$39,$E5,$E4,$1,$EC,$FB
        FCB    $2B,$2,$C9,$66,$69,$CA,$E1,$30,$63,$B,$1D,$A
        FCB    $15,$1D,$EC,$15,$11,$10,$42,$30,$E1,$6A,$A,$B
        FCB    $EB,$E6,$1D,$F1,$10,$10,$42,$2,$EC,$6B,$E,$27
        FCB    $B,$EF,$1E,$F1,$10,$10,$CB,$2,$2B,$2,$6C,$19
        FCB    $A,$16,$15,$E,$E1,$F6,$11,$CC,$16,$19,$12,$15
        FCB    $E5,$E3,$CD,$2F,$2C,$2B,$6C,$6D,$6E,$CE,$12,$16
        FCB    $A,$4,$EF,$E5,$64,$2B,$6F,$26,$D,$6B,$6E,$70
        FCB    $CF,$A,$17,$12,$16,$EF,$E1,$D0,$26,$3A,$2F,$D1
        FCB    $70,$71,$D2,$16,$2A,$16,$15,$2,$EC,$68,$2C,$26
        FCB    $2F,$D3,$71,$6D,$3B,$E1,$E8,$43,$19,$1D,$EB,$F
        FCB    $1,$E1,$D4,$72,$73,$FC,$E1,$74,$B,$B,$B,$E6
        FCB    $EC,$0,$D5,$75,$72,$42,$1,$E1,$D6,$13,$27,$16
        FCB    $E6,$E1,$D7,$76,$75,$42,$E8,$EC,$6A,$E,$13,$13
        FCB    $EF,$E1,$D8,$73,$76,$D9,$B,$1D,$E,$17,$F,$E5
        FCB    $E3,$DA,$44,$4F,$DB,$DC,$28,$F7,$20,$0
explosion_motifs:
        FCB    $0,$0,$2,$2,$1,$1,$0,$1,$1,$8,$2,$1
        FCB    $F,$2,$3,$2,$1,$0,$1,$6,$5,$0,$E,$4
        FCB    $1,$2,$0,$14,$9,$4,$15,$1,$0,$6,$1,$1A
        FCB    $33,$0,$D,$1F,$0,$7,$3,$3,$15,$10,$11,$11
        FCB    $0,$C,$1B,$0,$0,$2E,$1A,$1,$3B,$2,$28,$2
        FCB    $9,$17
explosion_dictionary:
        FDB    $150,$250,$350,$450,$141,$145,$1B50,$23E,$1A50,$142,$243,$33F
        FDB    $13E,$132,$242,$1750,$550,$650,$245,$343,$1C50,$1850,$33E,$140
        FDB    $23F,$340,$1950,$DD50,$345,$341,$342,$1E50,$FF50,$101,$131,$240
        FDB    $143,$301,$201,$344,$1650,$750,$244,$202,$331,$13F,$1D3E,$32F
        FDB    $203,$103,$1D50,$DE50,$102,$241,$1A40,$DC50,$43F,$DB50,$303,$BA50
        FDB    $B950,$DF01,$100,$231,$232,$440,$BB50,$3740,$332,$441,$3550,$3650
        FDB    $DF00,$1E42,$DF50,$22F,$740,$1943,$643,$200,$300,$3642,$3643,$302
        FDB    $12F,$1E43,$DF03,$FE50,$1D44,$1D3F,$1D45,$1A43,$431,$1942,$540,$1A41
        FDB    $445,$443,$1945,$3842,$1931,$532,$401,$531,$1801,$502,$3841,$3840
        FDB    $3843,$640,$53F,$330,$545,$543,$632,$501,$3743,$631,$602,$1743
        FDB    $943,$63F,$3741,$645,$3645,$1501,$732,$601,$43E,$731,$42F,$702
        FDB    $1F42,$E000,$DF2F,$1F45,$FE42,$1F41,$1F40,$DE01,$1E40,$1E3F,$1E45,$FE3E
        FDB    $FE45,$1C42,$1C43,$1D40,$1C45,$DE00,$DF31,$DF02,$1C3E,$DD30,$DD01,$130
        FDB    $DD00,$DE31,$DC42,$DD3F,$DD3E,$1B3E,$DD45,$144,$DC01,$1B43,$1C40,$1C3F
        FDB    $DD03,$1B45,$DC3E,$432,$DC44,$DC43,$1A42,$402,$DD40,$1B41,$BD00,$BE31
        FDB    $BE02,$642,$1A3E,$1A3F,$BE01,$741,$1944,$BB30,$3940,$193E,$BB01,$230
        FDB    $3943,$BB00,$1842,$BC31,$3941,$193F,$1903,$1902,$1901,$1932,$BA01,$BB03
        FDB    $DA42,$1800,$DB3F,$DB3E,$1830,$383F,$DB45,$3845,$1831,$1702,$3742,$1701
        FDB    $1832,$DA3E,$1B32,$1840,$941,$DA44,$1A31,$940,$DA43,$1A01,$1742,$DB40
        FDB    $1A00,$1841,$842,$373F,$BC00,$1642,$A40,$BD31,$1741,$BD02,$1740,$942
        FDB    $373E,$BD01,$A41,$3744,$3640,$1603,$B930,$363E,$1631,$B901,$1602,$B900
        FDB    $BA31,$363F,$1632
title_stream_one:
        FCB    $0,$0,$7B,$63,$1,$7,$F,$1F,$3E,$3C,$3E,$3F
        FCB    $3D,$3C,$7F,$7F,$E0,$F8,$FC,$FE,$3E,$1F,$F,$1F
        FCB    $3E,$FE,$FC,$F8,$E0,$0,$7F,$7F,$3,$F,$1F,$3F
        FCB    $3E,$7C,$7F,$7C,$3E,$3F,$1F,$F,$3,$0,$7F,$7F
        FCB    $C0,$F0,$F8,$FC,$7C,$3E,$FE,$0,$7C,$FC,$F8,$F0
        FCB    $C0,$0,$7F,$7F,$7,$1F,$3F,$7F,$7C,$F8,$F0,$F8
        FCB    $7C,$7F,$3F,$1F,$7,$0,$7B,$63,$80,$E0,$F0,$F8
        FCB    $7D,$3D,$7D,$FC,$BC,$3C,$7F,$7F,$F,$3F,$7F,$FF
        FCB    $F9,$F0,$E0,$F0,$F9,$FF,$7F,$3F,$F,$0,$3B,$D7
        FCB    $C1,$E3,$F3,$FB,$79,$78,$F8,$FB,$F9,$78,$0,$6F
        FCB    $EF,$F8,$FC,$C0,$E0,$F0,$F8,$FC,$3E,$1E,$FE,$FC
        FCB    $F0,$0,$40,$37,$F0,$F9,$7F,$1F,$6,$0,$71,$DF
        FCB    $F1,$F3,$F7,$F3,$F1,$F0,$E6,$E7,$83,$1,$0,$6F
        FCB    $EF,$F0,$F8,$80,$C0,$E0,$F0,$F8,$7C,$3C,$FC,$F8
        FCB    $E0,$0,$0,$4,$1F,$0,$4,$FF,$0,$7,$F8,$FE
        FCB    $FF,$0,$4,$1,$0,$4,$E1,$82,$4,$3C,$0,$FF
        FCB    $0,$4,$F1,$FE,$4,$F8,$7C,$7F,$3F,$1F,$7,$0
        FCB    $FF,$DE,$4,$7C,$F8,$F0,$E0,$80,$0,$E1,$0,$7
        FCB    $FC,$FE,$FF,$0,$4,$FC,$0,$4,$3F,$0,$7,$F0
        FCB    $FC,$FE,$0,$4,$3,$0,$4,$C3,$0,$3,$C0,$E0
        FCB    $80,$0,$1F,$A0,$10,$FF,$E0,$FF,$BB,$73,$FF,$7F
        FCB    $1F,$F,$7,$F,$1F,$7F,$FF,$FE,$F8,$E8,$5C,$81
        FCB    $C1,$E1,$F1,$E1,$C1,$81,$1,$A8,$50,$FF,$FC,$FF
        FCB    $FC,$FF,$A8,$50,$FF,$0,$FF,$0,$FF,$A8,$50,$E1
        FCB    $1,$81,$1,$F1,$A4,$20,$FF,$FC,$FF,$FC,$A4,$20
        FCB    $FF,$0,$FF,$0,$A4,$20,$F1,$1,$C1,$1,$81,$80
        FCB    $FF,$FD,$FC,$FE,$7F,$81,$C1,$E1,$F1,$F9,$FD,$FF
        FCB    $7F,$3F,$1F,$F,$7,$3,$1,$80,$0,$FC,$80,$0
        FCB    $3F,$A0,$10,$FF,$C0,$FF,$9B,$67,$FF,$3F,$1F,$F
        FCB    $1F,$3F,$FF,$FE,$FC,$F0,$E8,$58,$3,$83,$C3,$E3
        FCB    $C3,$83,$3,$A8,$50,$FF,$F8,$FF,$F8,$FF,$A0,$10
        FCB    $C3,$3,$E3
title_stream_two:
        FCB    $C4,$60,$FF,$FC,$FF,$FD,$FC,$EC,$DF,$FF,$1F,$F
        FCB    $1F,$FF,$FE,$FF,$7F,$3F,$1F,$F,$7,$86,$BF,$F0
        FCB    $E0,$C0,$0,$80,$C0,$E0,$F0,$F8,$FC,$D,$90,$7C
        FCB    $64,$7C,$60,$0,$8,$30,$64,$7C,$0,$D,$B0,$7C
        FCB    $60,$7C,$C,$7C,$0,$9,$90,$64,$7C,$64,$0,$D
        FCB    $90,$7C,$4C,$7C,$4C,$0,$C,$30,$7C,$60,$7C,$0
        FCB    $D,$B0,$7C,$60,$78,$60,$7C,$0,$C,$10,$7E,$18
        FCB    $0,$C,$30,$7C,$64,$7C,$0,$8,$30,$60,$7C,$0
        FCB    $B,$10,$44,$28,$10,$0,$0,$0,$55,$53,$57,$58
        FCB    $59,$FF,$20,$20,$20,$20,$20,$FF,$3,$C3,$0
title_stream_three:
        FCB    $0,$0,$0,$0,$0,$0,$0,$D,$D0,$9F,$99,$9F
        FCB    $9A,$99,$0,$C,$10,$3F,$C,$0
resident_draw_title_byline:
        LDX    #$6902                      ; $5CC6
        LDA    #$FF                        ; $5CC9
        LDB    #$10                        ; $5CCB

resident_loc_5CCD:
        STA    ,X+                         ; $5CCD
        DECB                               ; $5CCF
        BNE    resident_loc_5CCD                    ; $5CD0
        LDY    #resident_byline_bitmap                      ; $5CD2
        LDA    #$62                        ; $5CD6

resident_loc_5CD8:
        PSHS   A                           ; $5CD8
        LDX    #$6907                      ; $5CDA
        LDB    #$09                        ; $5CDD

resident_loc_5CDF:
        LDA    ,Y+                         ; $5CDF
        STA    ,X+                         ; $5CE1
        DECB                               ; $5CE3
        BNE    resident_loc_5CDF                    ; $5CE4
        PULS   A                           ; $5CE6
        PSHS   Y                           ; $5CE8
        LDY    #$6902                      ; $5CEA
        JSR    >resident_byline_glyph                   ; $5CEE
        PULS   Y                           ; $5CF1
        LDX    #$BECB                      ; $5CF3
        STA    A,X                         ; $5CF6
        INCA                               ; $5CF8
        CMPA   #$68                        ; $5CF9
        BNE    resident_loc_5CD8                    ; $5CFB
        JMP    >resident_byline_text                   ; $5CFD
resident_byline_bitmap:
        FCB     $9F,$AF,$AA,$9A,$AA,$AA,$9C,$FE,$F9,$E6,$EA,$EA ; $5D00
        FCB     $E6,$EE,$EE,$EE,$FF,$FF,$EA,$FB,$6A,$AA,$AA,$AA ; $5D0C
        FCB     $AA,$FF,$FF,$FE,$FE,$9E,$AE,$AE,$AE,$9E,$BF,$BF ; $5D18
        FCB     $FF,$FF,$F6,$EA,$EA,$EA,$36,$FF,$FF,$F7,$F7,$A7 ; $5D24
        FCB     $57,$D7,$D7,$E7,$FF,$FF ; $5D30


resident_credit_text:
        FCB    $53,$54,$55,$56,$20,$55,$53,$57,$58,$59,$20,$5A
        FCB    $5B,$20,$53,$5C,$57,$5D,$FF
resident_key_labels:
        FCB    $3F,$3A,$FF,$2E,$39,$41,$38,$FF,$36,$2F,$30,$3E
        FCB    $FF,$3C,$33,$31,$32,$3E,$FF,$30,$33,$3C,$2F,$FF
        FCB    $3D,$37,$2B,$3C,$3E,$20,$2C,$39,$37,$2C,$FF,$32
        FCB    $43,$3A,$2F,$3C,$3D,$3A,$2B,$2D,$2F,$FF
resident_byline_glyph:
        PSHS   U,X,D
        LDX    #$BE00
        JMP    >loc_7FBA

resident_byline_text:
        LDX    #$BF67
        LDY    #resident_credit_text
        JSR    >sub_673F
        JMP    >loc_6C65

explosion_buffer:
        ZMB    36

attract_loop:
        STA    >attract_page
        JSR    >resident_wait_release
attract_draw:
        TST    >attract_page
        BNE    attract_draw_scores
        JSR    >draw_title_page
        BRA    attract_show
attract_draw_scores:
        JSR    >draw_score_page
attract_show:
        LDD    #350
        STD    >attract_ticks
attract_poll:
        JSR    >wait_monitor_tick
        JSR    >blink_attract_prompt
        TST    >attract_page
        BEQ    attract_keys
        JSR    >blink_new_score
attract_keys:
        JSR    >resident_scan_key_matrix
        DECA
        BEQ    attract_assign
        CMPA   #$45               ; physical Space after decrement
        BEQ    attract_start
        INCA
        BEQ    attract_count
        JSR    >scan_play_keys
        LDA    <$07
        BITA   #$20
        BNE    attract_start
attract_count:
        LDD    >attract_ticks
        SUBD   #1
        STD    >attract_ticks
        BNE    attract_poll
        LDA    >attract_page
        EORA   #1
        STA    >attract_page
        BRA    attract_draw
attract_assign:
        BSR    resident_redefine
        BRA    attract_draw
attract_start:
        JMP    >blank_to_menu

resident_redefine:
        JSR    >blank_to_menu
        JSR    >resident_load_menu_font
        LDX    #$BE2B
        LDY    #assign_heading
        JSR    >sub_673F
        LDX    #$BE89
        LDY    #resident_key_labels
        LDU    #resident_key_names
assign_draw_row:
        PSHS   X
        JSR    >sub_673F
        PULS   X
        LDA    ,U+
        STA    13,X
        LEAX   <$20,X
        CMPX   #$BF69
        BNE    assign_draw_row
        LDX    #$BFC8
        LDY    #assign_escape
        JSR    >sub_673F
        JSR    >loc_6C65
        LDX    #$BE96
        LDU    #$7742               ; seven staged bindings in menu scratch
assign_next:
        ; Keep the original glyph in the uncommitted slot until accepted.
        LDA    ,X
        STA    ,U
assign_retry:
        JSR    >resident_wait_release
assign_key:
        JSR    >wait_monitor_tick
        JSR    >flash_binding_escape
        BITB   #$10
        BEQ    paint_binding
        LDA    ,U
paint_binding:
        STA    ,X
        JSR    >resident_scan_key_matrix
        CMPA   #2
        LBEQ   resident_wait_release
        BCS    assign_key
        TSTA
        BMI    assign_retry         ; $FF invalid, all names below $80
        TFR    X,Y
assign_duplicate:
        LEAY   <-$20,Y
        CMPY   #$BE96
        BCS    assign_accept
        CMPA   ,Y
        BEQ    assign_retry
        BRA    assign_duplicate
assign_accept:
        STA    ,X
        STA    ,U+
        LDD    <$28
        STD    ,U++
        LDA    <$2A
        STA    ,U+
        LEAX   <$20,X
        CMPX   #$BF76
        BNE    assign_next
        LDU    #$7742
        LDX    #first_bindable_row+1
        LDY    #resident_key_names
assign_commit:
        LDA    ,U+
        STA    ,Y+
        LDD    ,U++
        STA    ,X
        STB    13,X
        LDA    ,U+
        STA    5,X
        LEAX   <$13,X
        CMPX   #first_bindable_row+1+7*$13
        BNE    assign_commit
        JMP    >resident_wait_release
assign_heading:
        FCB    $3C,$2F,$37,$2B,$3A,$20,$35,$2F,$43,$3D,$FF

        ZMB    $9E2B-*

sub_9E2B:
        ORCC   #$50                        ; $9E2B
        PSHS   U                           ; $9E2D
        LDD    ,X++                        ; $9E2F
        STD    >$BE38                      ; $9E31
        LDD    ,X++                        ; $9E34
        STD    >$BE3A                      ; $9E36
        LDA    #$03                        ; $9E39
        STA    >PIA_PORT_B                 ; $9E3B
        LDU    #$E238                      ; $9E3E
; Transfer the same 16 scanlines with a register-held selector.
        PSHS   X
        LDA    #$FF
upload_ship_scanline:
        STA    >PIA_PORT_A
        LDX    ,Y
        STX    ,U
        LDX    <<$2,Y
        STX    <<$2,U
        LEAY   <<$A,Y
        DECA
        BITA   #$10
        BNE    upload_ship_scanline
        PULS   X
        BRA    restore_ship_selectors
        ZMB    $9E5C-*
restore_ship_selectors:
        LDA    #$07                        ; $9E5C
        STA    >PIA_PORT_B                 ; $9E5E
        LDA    #$FF                        ; $9E61
        STA    >PIA_PORT_A                 ; $9E63
        JSR    >hud_resting_cells         ; $9E66
        STD    >$BE38                      ; $9E69
        STD    >$BE3A                      ; $9E6C
        PULS   U                           ; $9E6F
        ANDCC  #$BF                        ; $9E71
        RTS                                ; $9E73

sub_9E74:
        TST    <$78                        ; $9E74
        BEQ    loc_9E8A                    ; $9E76
        LDB    #$5F                        ; $9E78

loc_9E7A:
        DECB                               ; $9E7A
        BNE    loc_9E7A                    ; $9E7B
        PSHS   U,D                         ; $9E7D
        NOP                                ; $9E7F
        NOP                                ; $9E80
        NOP                                ; $9E81
        PULS   D,U                         ; $9E82
        TST    <$AC                        ; $9E84
        BEQ    loc_9E98                    ; $9E86
        BRA    loc_9E93                    ; $9E88

loc_9E8A:
        TST    <$AC                        ; $9E8A
        BEQ    loc_9E98                    ; $9E8C
        LDB    #$AA                        ; $9E8E

loc_9E90:
        DECB                               ; $9E90
        BNE    loc_9E90                    ; $9E91

loc_9E93:
        JSR    >sub_B8CC                   ; $9E93
        INC    <$AD                        ; $9E96

loc_9E98:
        RTS                                ; $9E98

loc_9E99:
        LDA    #$F4                        ; $9E99
        STA    >PIA_PORT_A                 ; $9E9B
        LDD    ,Y                          ; $9E9E
        STD    ,U                          ; $9EA0
        LDD    <<$2,Y                      ; $9EA2
        STD    <<$2,U                      ; $9EA4
        LDD    <<$4,Y                      ; $9EA6
        STD    <<$4,U                      ; $9EA8
        LDD    <<$6,Y                      ; $9EAA
        STD    <<$6,U                      ; $9EAC
        LEAY   <<$A,Y                      ; $9EAE
        LDA    #$F3                        ; $9EB0
        STA    >PIA_PORT_A                 ; $9EB2
        LDD    ,Y                          ; $9EB5
        STD    ,U                          ; $9EB7
        LDD    <<$2,Y                      ; $9EB9
        STD    <<$2,U                      ; $9EBB
        LDD    <<$4,Y                      ; $9EBD
        STD    <<$4,U                      ; $9EBF
        LDD    <<$6,Y                      ; $9EC1
        STD    <<$6,U                      ; $9EC3
        LEAY   <<$A,Y                      ; $9EC5
        LDA    #$F2                        ; $9EC7
        STA    >PIA_PORT_A                 ; $9EC9
        LDD    ,Y                          ; $9ECC
        STD    ,U                          ; $9ECE
        LDD    <<$2,Y                      ; $9ED0
        STD    <<$2,U                      ; $9ED2
        LDD    <<$4,Y                      ; $9ED4
        STD    <<$4,U                      ; $9ED6
        LDD    <<$6,Y                      ; $9ED8
        STD    <<$6,U                      ; $9EDA
        LEAY   <<$A,Y                      ; $9EDC
        LDA    #$F1                        ; $9EDE
        STA    >PIA_PORT_A                 ; $9EE0
        LDD    ,Y                          ; $9EE3
        STD    ,U                          ; $9EE5
        LDD    <<$2,Y                      ; $9EE7
        STD    <<$2,U                      ; $9EE9
        LDD    <<$4,Y                      ; $9EEB
        STD    <<$4,U                      ; $9EED
        LDD    <<$6,Y                      ; $9EEF
        STD    <<$6,U                      ; $9EF1
        LEAY   <<$A,Y                      ; $9EF3
        LDA    #$F0                        ; $9EF5
        STA    >PIA_PORT_A                 ; $9EF7
        LDD    ,Y                          ; $9EFA
        STD    ,U                          ; $9EFC
        LDD    <<$2,Y                      ; $9EFE
        STD    <<$2,U                      ; $9F00
        LDD    <<$4,Y                      ; $9F02
        STD    <<$4,U                      ; $9F04
        LDD    <<$6,Y                      ; $9F06
        STD    <<$6,U                      ; $9F08
        LEAY   <<$A,Y                      ; $9F0A
        JMP    >loc_876F                   ; $9F0C

sub_9F0F:
        PSHS   A,CC                        ; $9F0F
        LDA    >MON_TOCKS                  ; $9F11
        ANDCC  #$BF                        ; $9F14

loc_9F16:
        CMPA   >MON_TOCKS                  ; $9F16
        BEQ    loc_9F16                    ; $9F19
        PULS   CC,A,PC                     ; $9F1B

sub_9F1D:
        JSR    >sub_86C3                   ; $9F1D
        TST    <$78                        ; $9F20
        BNE    loc_9F2B                    ; $9F22
        PSHS   U,D,CC                      ; $9F24
        NOP                                ; $9F26
        NOP                                ; $9F27
        NOP                                ; $9F28
        PULS   CC,D,U,PC                   ; $9F29

loc_9F2B:
        RTS                                ; $9F2B

sub_9F2C:
        JSR    >sub_9F0F                   ; $9F2C
        ORCC   #$50                        ; $9F2F
        LDD    #$7D7E                      ; $9F31
        RTS                                ; $9F34

sub_9F35:
        JSR    >sub_9F0F                   ; $9F35
        ORCC   #$50                        ; $9F38
        LDD    #$6A6B                      ; $9F3A
        RTS                                ; $9F3D

sub_9F3E:
        JSR    >sub_9F60                   ; $9F3E
        JSR    >sub_9F0F                   ; $9F41
        ORCC   #$50                        ; $9F44
        LDD    <<-$8,X                     ; $9F46
        STD    >$BE38                      ; $9F48
        LDD    <<-$6,X                     ; $9F4B
        STD    >$BE3A                      ; $9F4D
        LDD    <<-$4,X                     ; $9F50
        STD    >$BE3C                      ; $9F52
        LDD    <<-$2,X                     ; $9F55
        STD    >$BE3E                      ; $9F57
        LDA    #$03                        ; $9F5A
        STA    >PIA_PORT_B                 ; $9F5C
        RTS                                ; $9F5F

sub_9F60:
        PSHS   U                           ; $9F60
        JMP    >loc_876F                   ; $9F62
        FCB     $00,$00,$00,$39 ; $9F65

sub_9F69:
        TST    <$07                        ; $9F69
        BMI    loc_9F70                    ; $9F6B
        JMP    >loc_57E8                   ; $9F6D

loc_9F70:
        TST    >$5D62                      ; $9F70
        BNE    loc_9F7B                    ; $9F73
        INC    >$5D62                      ; $9F75
        JSR    >sub_B79D                   ; $9F78

loc_9F7B:
        JMP    >FLIGHT                     ; $9F7B
        FCB     $20,$27,$F4 ; $9F7E

loc_9F81:
        LDX    #$88E5                      ; $9F81
        LDY    #$89BE                      ; $9F84

loc_9F88:
        LDD    ,X++                        ; $9F88
        STD    ,Y++                        ; $9F8A
        CMPY   #$89D2                      ; $9F8C
        BNE    loc_9F88                    ; $9F90
        JMP    >loc_64FA                   ; $9F92

loc_9F95:
        CLR    >$5D63                      ; $9F95
        CLR    >$8990                      ; $9F98
        LDY    #$5003                      ; $9F9B

loc_9F9F:
        CLR    ,Y+                         ; $9F9F
        CMPY   #$50BB                      ; $9FA1
        BNE    loc_9F9F                    ; $9FA5
        LDY    #$9FCF                      ; $9FA7

loc_9FAB:
        LDB    ,Y+                         ; $9FAB
        CMPB   #$FF                        ; $9FAD
        BEQ    loc_9FBB                    ; $9FAF
        LDX    #$5003                      ; $9FB1
        ABX                                ; $9FB4
        LDA    ,Y+                         ; $9FB5
        STA    ,X                          ; $9FB7
        BRA    loc_9FAB                    ; $9FB9

loc_9FBB:
        JSR    >sub_9FF0                   ; $9FBB
        JMP    >boot                       ; $9FBE
        FCB     $7E,$67,$E7 ; $9FC1

loc_9FC4:
        PSHS   U,X,D                       ; $9FC4
        JMP    >loc_57CE                   ; $9FC6
        FCB     $0E,$13,$16,$18,$3F,$12,$02,$64,$1C,$BE,$1D,$83 ; $9FC9
        FCB     $28,$A0,$29,$A0,$2A,$A0,$2F,$FF,$39,$FF,$6F,$FF ; $9FD5
        FCB     $73,$01,$85,$FF,$87,$FF,$88,$FF,$8B,$A8,$9B,$03 ; $9FE1
        FCB     $9C,$00,$FF ; $9FED

sub_9FF0:
        INC    <$9F                        ; $9FF0
        LDA    <$9F                        ; $9FF2
        CMPA   #$04                        ; $9FF4
        BLS    loc_9FFA                    ; $9FF6
        LDA    #$04                        ; $9FF8

loc_9FFA:
        LDX    #$9FC8                      ; $9FFA
        LDA    A,X                         ; $9FFD
        STA    <$BA                        ; $9FFF

loc_A001:
        LDX    #$8991                      ; $A001
        LDD    #$00C8                      ; $A004

loc_A007:
        STD    ,X++                        ; $A007
        ADDD   #$00C8                      ; $A009
        PSHS   D                           ; $A00C
        JSR    >sub_52B3                   ; $A00E
        STD    ,X++                        ; $A011
        JSR    >sub_A12B                   ; $A013
        STA    ,X+                         ; $A016
        PULS   D                           ; $A018
        CMPX   #$89BE                      ; $A01A
        BNE    loc_A007                    ; $A01D
        JMP    >loc_646A                   ; $A01F

        ZMB    3
spill_wave_units:
        ASLA
        BCC    spill_wave_done
        DEC    <<-1,Y
spill_wave_done:
        RTS
shift_wave_stream:
        ASLB
        ROLA
        ASLB
        ROLA
        ASLB
        ROLA
        RTS
        ZMB    $A033-*
hud_template_ready:
        JSR    >draw_wave_badge            ; $A033
        JSR    >sub_A056                   ; $A036
        LDD    #$FFFF                      ; $A039
        STD    >$A585                      ; $A03C
        LDA    #$FF                        ; $A03F
        STA    >$A9E4                      ; $A041
        JSR    >sub_A11B                   ; $A044
        JSR    >sub_A31A                   ; $A047
        LDA    #$06                        ; $A04A
        STA    >HNEWPHASE                  ; $A04C
        JSR    >loc_A0C0                   ; $A04F
        CLR    >HEND                       ; $A052
        RTS                                ; $A055

sub_A056:
        PSHS   U,B                         ; $A056
        LDX    #$77DF                      ; $A058
        LDY    #$B05E                      ; $A05B

loc_A05F:
        TFR    X,U                         ; $A05F
        LDB    #$03                        ; $A061
        JSR    >sub_A082                   ; $A063
        LEAU   >$0080,U                    ; $A066
        LDB    #$08                        ; $A06A
        JSR    >sub_A082                   ; $A06C
        LEAU   >$0080,U                    ; $A06F
        LDB    #$05                        ; $A073
        JSR    >sub_A082                   ; $A075
        LEAX   <<$8,X                      ; $A078
        CMPY   #$B15E                      ; $A07A
        BNE    loc_A05F                    ; $A07E
        PULS   B,U,PC                      ; $A080

sub_A082:
        LDA    ,U+                         ; $A082
        STA    ,Y+                         ; $A084
        DECB                               ; $A086
        BNE    sub_A082                    ; $A087
        RTS                                ; $A089

sub_A08A:
        LDB    #$03                        ; $A08A
        LDX    #$A8FC                      ; $A08C

loc_A08F:
        LDA    #$FF                        ; $A08F
        CMPB   >$B855                      ; $A091
        BHI    loc_A098                    ; $A094
        LDA    #$47                        ; $A096

loc_A098:
        STA    ,X                          ; $A098
        STA    <$10,X                      ; $A09A
        CMPA   #$FF                        ; $A09D
        BEQ    loc_A0A3                    ; $A09F
        LDA    #$83                        ; $A0A1

loc_A0A3:
        STA    <<$8,X                      ; $A0A3
        LEAX   <$20,X                      ; $A0A5
        DECB                               ; $A0A8
        BNE    loc_A08F                    ; $A0A9
        RTS                                ; $A0AB

sub_A0AC:
        LDD    #$0300                      ; $A0AC
        STD    >$B855                      ; $A0AF
        BSR    sub_A08A                    ; $A0B2
        JMP    >hud_template_ready        ; $A0B4

sub_A0B7:
        DEC    >$B855                      ; $A0B7
        BSR    sub_A08A                    ; $A0BA
        JMP    >loc_A8BE                   ; $A0BC
        FCB     $39 ; $A0BF

loc_A0C0:
        CLR    <$B0                        ; $A0C0
        LDA    >HNEWPHASE                  ; $A0C2
        BNE    loc_A0D1                    ; $A0C5
        LDA    #$07                        ; $A0C7
        STA    >HNEWPHASE                  ; $A0C9
        JSR    >sub_A11B                   ; $A0CC
        BRA    loc_A0DF                    ; $A0CF

loc_A0D1:
        CMPA   #$07                        ; $A0D1
        BEQ    loc_A0D9                    ; $A0D3
        INC    <$B0                        ; $A0D5
        BRA    loc_A0DC                    ; $A0D7

loc_A0D9:
        JSR    >sub_A345                   ; $A0D9

loc_A0DC:
        DEC    >HNEWPHASE                  ; $A0DC

loc_A0DF:
        LDD    <$A0                        ; $A0DF
        CMPD   >$A585                      ; $A0E1
        BNE    loc_A0F0                    ; $A0E5
        LDA    <$9E                        ; $A0E7
        CMPA   >$A9E4                      ; $A0E9
        BEQ    loc_A107                    ; $A0EC
        LDD    <$A0                        ; $A0EE

loc_A0F0:
        STD    >$A585                      ; $A0F0
        LDA    <$9E                        ; $A0F3
        STA    >$A9E4                      ; $A0F5
        JSR    >sub_A45F                   ; $A0F8
        JSR    >prepare_score_cells       ; $A0FB
        JSR    >sub_A50C                   ; $A0FE
        LDA    #$01                        ; $A101
        STA    >HEND                       ; $A103

loc_A106:
        RTS                                ; $A106

loc_A107:
        TST    <$B0                        ; $A107
        BEQ    loc_A106                    ; $A109
        TST    <$AF                        ; $A10B
        BEQ    loc_A106                    ; $A10D
        LDA    <$34                        ; $A10F
        CMPA   #$61                        ; $A111
        BCC    loc_A106                    ; $A113
        LDA    #$01                        ; $A115
        STA    >HEND                       ; $A117
        RTS                                ; $A11A

sub_A11B:
        JMP    >loc_6F8B                   ; $A11B

loc_A11E:
        TST    >$5D63                      ; $A11E
        LBNE   loc_A1A8                    ; $A121
        JMP    >loc_A153                   ; $A125
        FCB     $7E,$A1,$53 ; $A128

sub_A12B:
        JMP    >loc_6436                   ; $A12B
        LBRA   $ABEB                       ; $A12E
        LDB    <$9F                        ; $A131
        DECB                               ; $A133
        BEQ    loc_A143                    ; $A134
        CMPB   #$01                        ; $A136
        BNE    loc_A13C                    ; $A138
        ANDA   #$03                        ; $A13A

loc_A13C:
        ANDA   #$07                        ; $A13C
        INCA                               ; $A13E
        CMPA   #$06                        ; $A13F
        BLS    loc_A145                    ; $A141

loc_A143:
        LDA    #$01                        ; $A143

loc_A145:
        RTS                                ; $A145
        FCB     $05,$06,$01 ; $A146

sub_A149:
        LDA    #$24                        ; $A149
        SUBA   <$9F                        ; $A14B
        BCC    loc_A150                    ; $A14D
        CLRA                               ; $A14F

loc_A150:
        STA    <$71                        ; $A150
        RTS                                ; $A152

loc_A153:
        LDD    <$03                        ; $A153
        LSRA                               ; $A155
        RORB                               ; $A156
        LSRA                               ; $A157
        RORB                               ; $A158
        LSRA                               ; $A159
        RORB                               ; $A15A
        LSRA                               ; $A15B
        RORB                               ; $A15C
        SUBB   #$38                        ; $A15D
        ANDB   #$7F                        ; $A15F
        STB    >LASSWEEP                   ; $A161
        ANDB   #$07                        ; $A164
        LDA    #$30                        ; $A166
        MUL                                ; $A168
        LDX    #$A6F6                      ; $A169
        LEAX   D,X                         ; $A16C
        TFR    X,U                         ; $A16E
        LDB    >LASSWEEP                   ; $A170
        LSRB                               ; $A173
        LSRB                               ; $A174
        LSRB                               ; $A175
        LDA    #$03                        ; $A176
        MUL                                ; $A178
        LEAX   D,X                         ; $A179
        LEAU   <$30,U                      ; $A17B
        TFR    U,D                         ; $A17E
        STD    >$A8BC                      ; $A180
        LDY    #$A646                      ; $A183

loc_A187:
        LDA    ,X+                         ; $A187
        COMA                               ; $A189
        STA    ,Y                          ; $A18A
        LDA    ,X+                         ; $A18C
        COMA                               ; $A18E
        STA    <$10,Y                      ; $A18F
        LDA    ,X+                         ; $A192
        COMA                               ; $A194
        STA    <$20,Y                      ; $A195
        LEAY   <<$1,Y                      ; $A198
        CMPX   >$A8BC                      ; $A19A
        BNE    loc_A1A2                    ; $A19D
        LEAX   <-$30,U                     ; $A19F

loc_A1A2:
        CMPY   #$A656                      ; $A1A2
        BNE    loc_A187                    ; $A1A6

loc_A1A8:
        LDX    #$A5A6                      ; $A1A8
        LDD    #$0000                      ; $A1AB

loc_A1AE:
        STD    ,X++                        ; $A1AE
        CMPX   #$A5B6                      ; $A1B0
        BNE    loc_A1AE                    ; $A1B3
        LDX    #$A5B6                      ; $A1B5

loc_A1B8:
        LDA    ,X                          ; $A1B8
        ANDA   #$7F                        ; $A1BA
        STA    ,X                          ; $A1BC
        LDA    <<$F,X                      ; $A1BE
        ANDA   #$FE                        ; $A1C0
        STA    <<$F,X                      ; $A1C2
        LEAX   <$10,X                      ; $A1C4
        CMPX   #$A696                      ; $A1C7
        BNE    loc_A1B8                    ; $A1CA
        LDD    #$0000                      ; $A1CC
        STD    >$A5CD                      ; $A1CF
        LDD    #$7FFE                      ; $A1D2
        STD    >$A5DD                      ; $A1D5
        BRA    loc_A1E2                    ; $A1D8
        JMP    >loc_646A                   ; $A1DA
        FCB     $99 ; $A1DD
        JMP    >loc_7F09                   ; $A1DE
        FCB     $12 ; $A1E1

loc_A1E2:
        TST    <$67                        ; $A1E2
        BNE    loc_A221                    ; $A1E4
        LDA    <$05                        ; $A1E6
        JSR    >sub_A2C4                   ; $A1E8
        CMPA   #$06                        ; $A1EB
        BCC    loc_A1F1                    ; $A1ED
        LDA    #$06                        ; $A1EF

loc_A1F1:
        STA    >ABDSTATE                   ; $A1F1
        CLRA                               ; $A1F4
        LDB    <$2B                        ; $A1F5
        ADDD   <$03                        ; $A1F7
        ADDD   #$0006                      ; $A1F9
        PSHS   D                           ; $A1FC
        JSR    >sub_A2DE                   ; $A1FE
        PULS   D                           ; $A201
        ADDD   #$0010                      ; $A203
        JSR    >sub_A2DE                   ; $A206
        DEC    >ABDSTATE                   ; $A209
        CLRA                               ; $A20C
        LDB    <$2B                        ; $A20D
        ADDD   <$03                        ; $A20F
        ADDD   #$0006                      ; $A211
        PSHS   D                           ; $A214
        JSR    >sub_A2DE                   ; $A216
        PULS   D                           ; $A219
        ADDD   #$0010                      ; $A21B
        JSR    >sub_A2DE                   ; $A21E

loc_A221:
        LDU    #$898C                      ; $A221

loc_A224:
        TST    <<$4,U                      ; $A224
        BEQ    loc_A247                    ; $A226
        LDA    <<$3,U                      ; $A228
        JSR    >sub_A2C4                   ; $A22A
        STA    >ABDSTATE                   ; $A22D
        LDD    ,U                          ; $A230
        JSR    >sub_A2DE                   ; $A232
        LDA    <<$4,U                      ; $A235
        CMPA   #$01                        ; $A237
        BNE    loc_A247                    ; $A239
        LDA    <<$2,U                      ; $A23B
        ANDA   #$F0                        ; $A23D
        CMPA   #$30                        ; $A23F
        BNE    loc_A247                    ; $A241
        JSR    >sub_A289                   ; $A243
        NOP                                ; $A246

loc_A247:
        LEAU   <<$5,U                      ; $A247
        CMPU   #$89BE                      ; $A249
        BNE    loc_A224                    ; $A24D
        TFR    U,D                         ; $A24F
        LDY    #$89BE                      ; $A251
        LDU    #$508F                      ; $A255
        CLR    >ABDLOST                    ; $A258

loc_A25B:
        LDA    ,U+                         ; $A25B
        CMPA   #$02                        ; $A25D
        BEQ    loc_A2A4                    ; $A25F
        ANDA   #$03                        ; $A261
        BNE    loc_A2B6                    ; $A263
        LDA    #$0F                        ; $A265
        STA    >ABDSTATE                   ; $A267
        LDD    ,Y                          ; $A26A
        JSR    >sub_A2DE                   ; $A26C
        BRA    loc_A2B6                    ; $A26F
; The resting selector carries the HUD border once scanning resumes.
hud_resting_cells:
        TST    >MON_LINES
        BEQ    hud_blank_cells
        LDD    #$7F7F
        RTS

loc_A27A:
        INC    <$40                        ; $A27A
        LDA    #$03                        ; $A27C
        STA    B,X                         ; $A27E
        LDA    <<$2,U                      ; $A280
        ADDA   #$10                        ; $A282
        STA    <<$2,U                      ; $A284
        RTS                                ; $A286
        FCB     $20,$2D ; $A287

sub_A289:
        LDA    <<$3,U                      ; $A289
        ADDA   #$07                        ; $A28B
        JSR    >sub_A2C4                   ; $A28D
        STA    >ABDSTATE                   ; $A290
        LDD    ,U                          ; $A293
        JMP    >sub_A2DE                   ; $A295

loc_A298:
        JSR    >loc_9FC4                   ; $A298
        PULS   B,X,Y,U                     ; $A29B
        JMP    >loc_8916                   ; $A29D
hud_blank_cells:
        LDD    #$2020
        RTS

loc_A2A4:
        LDA    <$05                        ; $A2A4
        ADDA   #$07                        ; $A2A6
        JSR    >sub_A2C4                   ; $A2A8
        STA    >ABDSTATE                   ; $A2AB
        CLRA                               ; $A2AE
        LDB    <$2B                        ; $A2AF
        ADDD   <$03                        ; $A2B1
        JSR    >sub_A2DE                   ; $A2B3

loc_A2B6:
        LEAY   <<$2,Y                      ; $A2B6
        INC    >ABDLOST                    ; $A2B8
        CMPY   #$89D2                      ; $A2BB
        BNE    loc_A25B                    ; $A2BF
        JMP    >loc_A326                   ; $A2C1

sub_A2C4:
        LSRA                               ; $A2C4
        LSRA                               ; $A2C5
        LSRA                               ; $A2C6
        LSRA                               ; $A2C7
        LDX    #$A2CE                      ; $A2C8
        LDA    A,X                         ; $A2CB
        RTS                                ; $A2CD
        FCB     $05,$05,$05,$06,$07,$07,$08,$09,$0A,$0A,$0B,$0C ; $A2CE
        FCB     $0D,$0D,$0E,$0F ; $A2DA

sub_A2DE:
        SUBD   <$03                        ; $A2DE
        LSRA                               ; $A2E0
        RORB                               ; $A2E1
        LSRA                               ; $A2E2
        RORB                               ; $A2E3
        LSRA                               ; $A2E4
        RORB                               ; $A2E5
        LSRA                               ; $A2E6
        RORB                               ; $A2E7
        ADDB   #$38                        ; $A2E8
        ANDB   #$7F                        ; $A2EA
        TFR    B,A                         ; $A2EC
        ANDA   #$07                        ; $A2EE
        LDX    #$A571                      ; $A2F0
        LDA    A,X                         ; $A2F3
        STA    >ABDSAVED                   ; $A2F5
        LSRB                               ; $A2F8
        LSRB                               ; $A2F9
        LSRB                               ; $A2FA
        LDA    >ABDSTATE                   ; $A2FB
        ANDA   #$0F                        ; $A2FE
        ASLA                               ; $A300
        ASLA                               ; $A301
        ASLA                               ; $A302
        ASLA                               ; $A303
        STA    >ABDFALL                    ; $A304
        ADDB   >ABDFALL                    ; $A307
        LDX    #$A596                      ; $A30A
        ABX                                ; $A30D
        LDA    ,X                          ; $A30E
        ANDA   >ABDSAVED                   ; $A310
        STA    ,X                          ; $A313
        RTS                                ; $A315
        FCB     $84,$39,$84,$39 ; $A316

sub_A31A:
        BSR    loc_A326
        BSR    sub_A345
        JSR    >transition_tick
        JSR    >write_hud_template
        BRA    sub_A38F

loc_A326:
        LDX    #$A596                      ; $A326
        STX    <$B2                        ; $A329
        LDY    #$B05E                      ; $A32B
        STY    <$B4                        ; $A32F
        LDU    #$B15E                      ; $A332
        TFR    U,D                         ; $A335
        STD    <$B6                        ; $A337
        CLR    ,U                          ; $A339
        CLR    >$B16E                      ; $A33B
        LDA    #$01                        ; $A33E
        STA    <$B8                        ; $A340
        STA    <$B1                        ; $A342
        RTS                                ; $A344

sub_A345:
        TST    <$B1                        ; $A345
        BEQ    loc_A38B                    ; $A347
        CLR    <$B9                        ; $A349

sub_A34B:
        LDX    <$B2                        ; $A34B
        LDY    <$B4                        ; $A34D
        LDU    <$B6                        ; $A350

loc_A352:
        LDD    ,X++                        ; $A352
        CMPD   ,Y++                        ; $A354
        BEQ    loc_A361                    ; $A357
        STD    <<-$2,Y                     ; $A359
        LDA    ,U                          ; $A35B
        ORA    <$B8                        ; $A35D
        STA    ,U                          ; $A35F

loc_A361:
        ASL    <$B8                        ; $A361
        BNE    loc_A377                    ; $A363
        LDA    ,U+                         ; $A365
        BEQ    loc_A36C                    ; $A367
        INC    >$B16E                      ; $A369

loc_A36C:
        CMPX   #$A696                      ; $A36C
        BEQ    loc_A38C                    ; $A36F
        CLR    ,U                          ; $A371
        LDA    #$01                        ; $A373
        STA    <$B8                        ; $A375

loc_A377:
        TST    <$B9                        ; $A377
        BEQ    loc_A352                    ; $A379
        LDA    #$00                        ; $A37B
        CMPA   >MON_TOCKS                  ; $A37D
        BEQ    loc_A352                    ; $A380
        STX    <$B2                        ; $A382
        STY    <$B4                        ; $A384
        TFR    U,D                         ; $A387
        STD    <$B6                        ; $A389

loc_A38B:
        RTS                                ; $A38B

loc_A38C:
        CLR    <$B1                        ; $A38C
        RTS                                ; $A38E

sub_A38F:
        TST    >$B16E                      ; $A38F
        LBEQ   loc_A451                    ; $A392
        LDX    #$B15E                      ; $A396
        LDY    #$A596                      ; $A399
        LDA    #$FF                        ; $A39D
        STA    >ABDTYPE                    ; $A39F
        BRA    loc_A3A7                    ; $A3A2

loc_A3A4:
        JSR    >wait_radar_batch           ; $A3A4

loc_A3A7:
        ORCC   #$50                        ; $A3A7
        LDA    #$03                        ; $A3A9
        STA    >PIA_PORT_B                 ; $A3AB
        LDA    #$08                        ; $A3AE
        STA    >$A9E7                      ; $A3B0

loc_A3B3:
        LDA    ,X+                         ; $A3B3
        LBEQ   loc_A445                    ; $A3B5
        LDB    >ABDTYPE                    ; $A3B9
        STB    >PIA_PORT_A                 ; $A3BC
        BITA   #$01                        ; $A3BF
        BEQ    loc_A3CD                    ; $A3C1
        LDB    <<$0,Y                      ; $A3C3
        STB    >$E208                      ; $A3C5
        LDB    <<$1,Y                      ; $A3C8
        STB    >$E209                      ; $A3CA

loc_A3CD:
        BITA   #$02                        ; $A3CD
        BEQ    loc_A3DB                    ; $A3CF
        LDB    <<$2,Y                      ; $A3D1
        STB    >$E20A                      ; $A3D3
        LDB    <<$3,Y                      ; $A3D6
        STB    >$E20B                      ; $A3D8

loc_A3DB:
        BITA   #$04                        ; $A3DB
        BEQ    loc_A3E9                    ; $A3DD
        LDB    <<$4,Y                      ; $A3DF
        STB    >$E20C                      ; $A3E1
        LDB    <<$5,Y                      ; $A3E4
        STB    >$E20D                      ; $A3E6

loc_A3E9:
        BITA   #$08                        ; $A3E9
        BEQ    loc_A3F7                    ; $A3EB
        LDB    <<$6,Y                      ; $A3ED
        STB    >$E20E                      ; $A3EF
        LDB    <<$7,Y                      ; $A3F2
        STB    >$E20F                      ; $A3F4

loc_A3F7:
        BITA   #$10                        ; $A3F7
        BEQ    loc_A405                    ; $A3F9
        LDB    <<$8,Y                      ; $A3FB
        STB    >$E210                      ; $A3FD
        LDB    <<$9,Y                      ; $A400
        STB    >$E211                      ; $A402

loc_A405:
        BITA   #$20                        ; $A405
        BEQ    loc_A413                    ; $A407
        LDB    <<$A,Y                      ; $A409
        STB    >$E212                      ; $A40B
        LDB    <<$B,Y                      ; $A40E
        STB    >$E213                      ; $A410

loc_A413:
        BITA   #$40                        ; $A413
        BEQ    loc_A421                    ; $A415
        LDB    <<$C,Y                      ; $A417
        STB    >$E214                      ; $A419
        LDB    <<$D,Y                      ; $A41C
        STB    >$E215                      ; $A41E

loc_A421:
        BITA   #$80                        ; $A421
        BEQ    loc_A42F                    ; $A423
        LDB    <<$E,Y                      ; $A425
        STB    >$E216                      ; $A427
        LDB    <<$F,Y                      ; $A42A
        STB    >$E217                      ; $A42C

loc_A42F:
        DEC    >$B16E                      ; $A42F
        BEQ    loc_A44E                    ; $A432
        DEC    >$A9E7                      ; $A434
        BNE    loc_A445                    ; $A437
        LEAY   <$10,Y                      ; $A439
        DEC    >ABDTYPE                    ; $A43C
        JSR    >sub_A452                   ; $A43F
        LBRA   loc_A3A4                    ; $A442

loc_A445:
        LEAY   <$10,Y                      ; $A445
        DEC    >ABDTYPE                    ; $A448
        LBRA   loc_A3B3                    ; $A44B

loc_A44E:
        JSR    >sub_A452                   ; $A44E

loc_A451:
        RTS                                ; $A451

sub_A452:
        LDA    #$07                        ; $A452
        STA    >PIA_PORT_B                 ; $A454
        LDA    #$FF                        ; $A457
        STA    >PIA_PORT_A                 ; $A459
        ANDCC  #$BF                        ; $A45C
        RTS                                ; $A45E

sub_A45F:
        LDD    <$A0                        ; $A45F
        LDX    #$A579                      ; $A461
        LDY    #$A590                      ; $A464
        CLR    ,Y+                         ; $A468
        LEAX   <<$2,X                      ; $A46A

loc_A46C:
        CLR    >ABDTOP                     ; $A46C

loc_A46F:
        CMPD   ,X                          ; $A46F
        BCS    loc_A47B                    ; $A472
        SUBD   ,X                          ; $A474
        INC    >ABDTOP                     ; $A476
        BRA    loc_A46F                    ; $A479

loc_A47B:
        PSHS   D                           ; $A47B
        LDA    >ABDTOP                     ; $A47D
        STA    ,Y+                         ; $A480
        PULS   D                           ; $A482
        LEAX   <<$2,X                      ; $A484
        CMPX   #$A585                      ; $A486
        BNE    loc_A46C                    ; $A489
        LDX    #$A696                      ; $A48B
        LDD    #$0000                      ; $A48E

loc_A491:
        STD    ,X++                        ; $A491
        CMPX   #$A6E6                      ; $A493
        BNE    loc_A491                    ; $A496
        LDA    <$9E                        ; $A498
        LDB    #$14                        ; $A49A
        MUL                                ; $A49C
        LDX    #$A994                      ; $A49D
        LEAX   D,X                         ; $A4A0
        LDY    #$A69A                      ; $A4A2
        LDB    #$05                        ; $A4A6

loc_A4A8:
        LDA    ,X+                         ; $A4A8
        STA    ,Y                          ; $A4AA
        LDA    ,X+                         ; $A4AC
        STA    <<$1,Y                      ; $A4AE
        LDA    ,X+                         ; $A4B0
        STA    <<$2,Y                      ; $A4B2
        LDA    ,X+                         ; $A4B4
        STA    <<$3,Y                      ; $A4B6
        LEAY   <$10,Y                      ; $A4B8
        DECB                               ; $A4BB
        BNE    loc_A4A8                    ; $A4BC
        CLR    >$A9E5                      ; $A4BE

loc_A4C1:
        LDB    >$A9E5                      ; $A4C1
        LDX    #$A590                      ; $A4C4
        LDA    B,X                         ; $A4C7
        LDB    #$07                        ; $A4C9
        MUL                                ; $A4CB
        LDX    #$A876                      ; $A4CC
        LEAX   D,X                         ; $A4CF
        LDB    >$A9E5                      ; $A4D1
        ASLB                               ; $A4D4
        LDU    #$A9E8                      ; $A4D5
        LDD    B,U                         ; $A4D8
        STA    >$A9E6                      ; $A4DA
        LDY    #$A69F                      ; $A4DD
        LEAY   B,Y                         ; $A4E1
        LDA    #$07                        ; $A4E3
        STA    >$A9F4                      ; $A4E5

loc_A4E8:
        LDA    ,X+                         ; $A4E8
        LDB    >$A9E6                      ; $A4EA
        MUL                                ; $A4ED
        ORA    ,Y                          ; $A4EE
        STA    ,Y                          ; $A4F0
        ORB    <$10,Y                      ; $A4F2
        STB    <$10,Y                      ; $A4F5
        LEAY   <<$1,Y                      ; $A4F8
        DEC    >$A9F4                      ; $A4FA
        BNE    loc_A4E8                    ; $A4FD
        INC    >$A9E5                      ; $A4FF
        LDA    >$A9E5                      ; $A502
        CMPA   #$06                        ; $A505
        LBNE   loc_A4C1                    ; $A507
        RTS                                ; $A50B

sub_A50C:
        ORCC   #$50                        ; $A50C
        LDA    #$03                        ; $A50E
        STA    >PIA_PORT_B                 ; $A510
        LDX    #$A696                      ; $A513
        LDA    #$FF                        ; $A516
        STA    >ABDTYPE                    ; $A518

loc_A51B:
        LDA    >ABDTYPE                    ; $A51B
        STA    >PIA_PORT_A                 ; $A51E
        LDA    ,X                          ; $A521
        COMA                               ; $A523
        STA    >$E201                      ; $A524
        LDA    <$10,X                      ; $A527
        COMA                               ; $A52A
        STA    >$E202                      ; $A52B
        LDA    <$20,X                      ; $A52E
        COMA                               ; $A531
        STA    >$E203                      ; $A532
        LDA    <$30,X                      ; $A535
        COMA                               ; $A538
        STA    >$E204                      ; $A539
        LDA    <$40,X                      ; $A53C
        COMA                               ; $A53F
        STA    >$E205                      ; $A540
        LEAX   <<$1,X                      ; $A543
        DEC    >ABDTYPE                    ; $A545
        LDA    >ABDTYPE                    ; $A548
        CMPA   #$EF                        ; $A54B
        BNE    loc_A51B                    ; $A54D
        JSR    >sub_A452
        TST    >MON_LINES
        BNE    score_upload_complete
        JMP    >clear_screen
        ZMB    $A55B-*
score_upload_complete:
        RTS
; In wave-test mode swap the low specialty band with the head of the queue.
; All of the original positions are still consumed exactly once.
prepare_enemy_roster:
        LDY    #$6463
        TST    <wave_test_mode
        BEQ    roster_ready
        CMPA   #16
        BCS    roster_low
        SUBA   #15
        RTS
roster_low:
        ADDA   #15
roster_ready:
        RTS
        ZMB    $A571-*
        FCB     $7F,$BF,$DF,$EF,$F7,$FB,$FD,$FE,$FF,$FF,$27,$10 ; $A571
        FCB     $03,$E8,$00,$64,$00,$0A,$00,$01,$FF,$FF ; $A57D

HNEWPHASE:
        FCB     $00 ; $A587

HEND:
        FCB     $00 ; $A588

LASSWEEP:
        FCB     $00 ; $A589

ABDSTATE:
        FCB     $00 ; $A58A

ABDFALL:
        FCB     $00 ; $A58B

ABDSAVED:
        FCB     $00 ; $A58C

ABDLOST:
        FCB     $00 ; $A58D

ABDTYPE:
        FCB     $00 ; $A58E

ABDTOP:
        FCB     $00 ; $A58F

EXPTTL:
        FCB     $00 ; $A590

EXCOL:
        FCB     $00 ; $A591

EXROW:
        FCB     $00 ; $A592

LASY2:
        FCB     $00 ; $A593

EXPHASE:
        FCB     $00 ; $A594

EXCODE:
        FCB     $00 ; $A595

LASTLASROW2:
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $A596
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $A5A2
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $A5AE
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $A5BA
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $A5C6
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $A5D2
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $A5DE
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $A5EA
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $A5F6
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $A602
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $A60E
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $A61A
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $A626
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $A632
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $A63E
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $A64A
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $A656
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $A662
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $A66E
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $A67A
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $A686
        FCB     $FF,$FF,$FF,$FF ; $A692

sub_A696:
        INC    >$509A                      ; $A696
        LDA    >$509A                      ; $A699
        BITA   #$0F                        ; $A69C
        BNE    loc_A6A7                    ; $A69E
        LDA    ,X                          ; $A6A0
        EORA   >$5099                      ; $A6A2
        STA    ,X                          ; $A6A5

loc_A6A7:
        JMP    >sub_5021                   ; $A6A7

; Position-independent relative branches within this copied block retain
; their offsets. The embedded address for prompt data deliberately refers
; to the execution copy at $669B, not the cold source address.
high_score_overlay_source:
        BSR    sub_A6BF                    ; $A6AA
        LDX    #$BFAC                      ; $A6AC
        LDY    #draw_title_page+high_score_prompt-high_score_overlay_source                      ; $A6AF

sub_A6B3:
        LDA    >MON_TOCKS                  ; $A6B3
        BITA   #$20                        ; $A6B6
        BEQ    loc_A6BC                    ; $A6B8
        LEAY   <<$6,Y                      ; $A6BA

loc_A6BC:
        JMP    >sub_673F                   ; $A6BC

sub_A6BF:
; Use the gameplay scan, then test Space on the PIA and merge it into action bit $20.
        JSR    >scan_play_keys             ; $A6BF
        PSHS   CC                          ; $A6C2
        ORCC   #$50                        ; $A6C4
        LDA    #$BF                        ; $A6C6
        STA    >PIA_PORT_A                 ; $A6C8
        LDA    #$07                        ; $A6CB
        STA    >PIA_PORT_B                 ; $A6CD
        LDA    >PIA_PORT_B                 ; $A6D0
        BITA   #$10                        ; $A6D3
        BNE    loc_A6DD                    ; $A6D5
        LDA    <$07                        ; $A6D7
        ORA    #$20                        ; $A6D9
        STA    <$07                        ; $A6DB

loc_A6DD:
        LDA    #$07                        ; $A6DD
        STA    >PIA_PORT_B                 ; $A6DF
        LDA    #$EF                        ; $A6E2
        STA    >PIA_PORT_A                 ; $A6E4
; The matched cell is the incoming actor position. Publish the new glyph
; there once, so the uploader cannot restore an interim different character.
; The HUD, terrain rows and unmatched fallback retain their old cell contents.
high_score_prompt EQU $A6EA
high_score_overlay_end EQU $A6F6
precommit_alien_glyph:
        LEAU   >-$BE40,X
        CMPU   #$0160
        BCC    alien_upload
        STA    ,X
alien_upload:
        JMP    >loc_7FBA
        IFNE   *-$A6F6
        ERROR  alien_precommit_layout
        ENDC
        FCB     $21,$52,$8C,$01,$82,$7C,$01,$82,$7C,$02,$85,$78 ; $A6F6
        FCB     $00,$04,$FB,$10,$29,$C6,$00,$00,$FF,$00,$00,$FF ; $A702
        FCB     $40,$A0,$1F,$00,$81,$7E,$02,$05,$F8,$10,$28,$C7 ; $A70E
        FCB     $04,$0A,$F1,$00,$08,$F7,$08,$94,$63,$00,$00,$FF ; $A71A
        FCB     $42,$A5,$18,$02,$05,$F8,$02,$05,$F8,$04,$0A,$F1 ; $A726
        FCB     $00,$08,$F7,$20,$52,$8D,$00,$00,$FF,$00,$01,$FE ; $A732
        FCB     $80,$41,$3E,$00,$02,$FD,$04,$0A,$F1,$20,$50,$8F ; $A73E
        FCB     $08,$14,$E3,$00,$11,$EE,$10,$28,$C7,$00,$00,$FF ; $A74A
        FCB     $84,$4A,$31,$04,$0A,$F1,$04,$0A,$F1,$08,$14,$E3 ; $A756
        FCB     $00,$10,$EF,$40,$A4,$1B,$00,$00,$FF,$01,$02,$FC ; $A762
        FCB     $00,$82,$7D,$00,$04,$FB,$08,$14,$E3,$40,$A0,$1F ; $A76E
        FCB     $10,$28,$C7,$00,$22,$DD,$20,$50,$8F,$00,$01,$FE ; $A77A
        FCB     $08,$94,$63,$08,$14,$E3,$08,$14,$E3,$10,$28,$C7 ; $A786
        FCB     $00,$21,$DE,$80,$48,$37,$00,$00,$FF,$02,$05,$F8 ; $A792
        FCB     $00,$04,$FB,$00,$08,$F7,$10,$29,$C6,$80,$40,$3F ; $A79E
        FCB     $20,$50,$8F,$00,$44,$BB,$40,$A0,$1F,$01,$02,$FC ; $A7AA
        FCB     $10,$28,$C7,$10,$28,$C7,$10,$28,$C7,$20,$50,$8F ; $A7B6
        FCB     $01,$42,$BC,$00,$90,$6F,$00,$00,$FF,$04,$0A,$F1 ; $A7C2
        FCB     $00,$08,$F7,$00,$10,$EF,$21,$52,$8C,$00,$80,$7F ; $A7CE
        FCB     $40,$A0,$1F,$00,$89,$76,$80,$40,$3F,$02,$05,$F8 ; $A7DA
        FCB     $20,$50,$8F,$20,$50,$8F,$20,$50,$8F,$40,$A0,$1F ; $A7E6
        FCB     $02,$85,$78,$00,$20,$DF,$00,$00,$FF,$08,$14,$E3 ; $A7F2
        FCB     $00,$10,$EF,$00,$20,$DF,$42,$A5,$18,$00,$01,$FE ; $A7FE
        FCB     $80,$41,$3E,$01,$12,$EC,$00,$80,$7F,$04,$0A,$F1 ; $A80A
        FCB     $40,$A0,$1F,$40,$A0,$1F,$40,$A1,$1E,$80,$41,$3E ; $A816
        FCB     $04,$0A,$F1,$00,$40,$BF,$00,$00,$FF,$10,$28,$C7 ; $A822
        FCB     $00,$20,$DF,$00,$41,$BE,$84,$4A,$31,$01,$02,$FC ; $A82E
        FCB     $00,$82,$7D,$02,$25,$D8,$00,$00,$FF,$08,$14,$E3 ; $A83A
        FCB     $80,$41,$3E,$80,$41,$3E,$81,$42,$3C,$00,$82,$7D ; $A846
        FCB     $08,$14,$E3,$00,$80,$7F,$00,$00,$FF,$20,$50,$8F ; $A852
        FCB     $00,$40,$BF,$01,$82,$7C,$08,$94,$63,$02,$05,$F8 ; $A85E
        FCB     $00,$04,$FB,$04,$4A,$B1,$00,$00,$FF,$10,$29,$C6 ; $A86A
        FCB     $F8,$98,$98,$98,$98,$98,$F8,$38,$78,$D8,$18,$18 ; $A876
        FCB     $18,$18,$F8,$98,$18,$30,$40,$80,$F8,$F8,$18,$18 ; $A882
        FCB     $78,$18,$18,$F8,$38,$58,$98,$F8,$18,$18,$18,$F8 ; $A88E
        FCB     $C0,$C0,$F8,$08,$08,$F8,$F8,$C0,$C0,$F8,$C8,$C8 ; $A89A
        FCB     $F8,$F8,$18,$18,$30,$60,$C0,$C0,$F8,$C8,$C8,$70 ; $A8A6
        FCB     $C8,$C8,$F8,$F8,$C8,$C8,$F8,$08,$08,$F8,$00,$00 ; $A8B2

loc_A8BE:
        JSR    >wait_monitor_tick                   ; $A8BE
        LDX    #$A8CC                      ; $A8C1
        LDY    #$A8D4                      ; $A8C4
        JSR    >sub_5A9B                   ; $A8C8
        RTS                                ; $A8CB
        FCB    $19,$1A,$1B,$1C,$1D,$1E,$1F,$20
        FCB    $FF,$FF,$FF,$7F,$FE,$FF,$FF,$FF
        FCB    $FF,$FF,$FF,$7F,$FE,$FF,$FF,$FF
        FCB    $FF,$FF,$FF,$7F,$FE,$FF,$FF,$FF
        FCB    $FF,$EE,$FF,$7F,$FE,$7F,$FE,$FF
        FCB    $FF,$EE,$FF,$7F,$FE,$00,$00,$FF
        FCB    $47,$EA,$FF,$7F,$FE,$FF,$FF,$FF
        FCB    $83,$EA,$FF,$00,$00,$00,$00,$FF
        FCB    $47,$F5,$FF,$FF,$FF,$FF,$FF,$FF
        FCB    $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF
        FCB    $47,$FF,$FF,$FF,$FF,$FF,$FF,$FF
        FCB    $83,$E3,$7F,$FF,$FF,$FF,$FF,$FF
        FCB    $47,$EA,$7F,$FF,$FF,$FF,$FF,$FF
        FCB    $FF,$EB,$7F,$FF,$FF,$FF,$FF,$FF
        FCB    $47,$EB,$7F,$FF,$FF,$FF,$FF,$FF
        FCB    $83,$E2,$3F,$FF,$FF,$FF,$FF,$FF
        FCB    $47,$FF,$FF,$FF
        FCB    $FF,$FF,$FF,$FF
; Each run contains the first character and its count. The top count
; bit selects a repeated character instead of an ascending sequence.
write_hud_template:
        LDX    #$BE00
        LDY    #hud_runs
hud_run:
        LDD    ,Y++
        BEQ    hud_template_done
        TSTB
        BMI    hud_repeat_count
hud_sequence:
        STA    ,X+
        INCA
        DECB
        BNE    hud_sequence
        BRA    hud_run
hud_repeat_count:
        ANDB   #$7F
hud_repeat:
        STA    ,X+
        DECB
        BNE    hud_repeat
        BRA    hud_run
hud_template_done:
        RTS
hud_runs:
        FDB    $2081,$1406,$2081,$0410,$1A02,$2086
        FDB    $7F88,$1C01,$7F86,$1E02,$7F86,$1D01,$7F88,0
        ZMB    $A994-*

ACTORLIST:
        FCB     $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ; $A994
        FCB     $00,$00,$00,$00,$00,$00,$00,$00,$30,$38,$7F,$7F ; $A9A0
        FCB     $00,$00,$80,$E0,$00,$00,$00,$00,$00,$00,$00,$00 ; $A9AC
        FCB     $00,$00,$00,$00,$30,$38,$7F,$7F,$03,$03,$87,$E7 ; $A9B8
        FCB     $00,$80,$F8,$FE,$00,$00,$00,$00,$00,$00,$00,$00 ; $A9C4
        FCB     $30,$38,$7F,$7F,$03,$03,$87,$E7,$00,$80,$F8,$FE ; $A9D0
        FCB     $30,$38,$7F,$7F,$00,$00,$80,$E0,$FF,$00,$00,$00 ; $A9DC
        FCB     $80,$00,$02,$00,$08,$10,$20,$20,$80,$30,$02,$30 ; $A9E8
        FCB     $00 ; $A9F4

; Reset the overlay shadow buffers before generating the next active map.
reset_overlay_shadows:
        LDX    #$AD32                      ; $A9F5
        LDD    #$FFFF                      ; $A9F8

loc_A9FB:
        STD    ,X++                        ; $A9FB
        CMPX   #$AE32                      ; $A9FD
        BNE    loc_A9FB                    ; $AA00
        LDX    #$AD32                      ; $AA02
        LDY    #$ADB2                      ; $AA05
        LDU    #$ACF3                      ; $AA09

loc_AA0C:
        LDB    ,U+                         ; $AA0C
        CMPB   #$FF                        ; $AA0E
        BEQ    loc_AA18                    ; $AA10
        STB    B,X                         ; $AA12
        STB    B,Y                         ; $AA14
        BRA    loc_AA0C                    ; $AA16

loc_AA18:
        LDX    #$AE32                      ; $AA18
        LDD    #$0000                      ; $AA1B

loc_AA1E:
        STD    ,X++                        ; $AA1E
        CMPX   #$AEB2                      ; $AA20
        BNE    loc_AA1E                    ; $AA23
        STA    <$A8                        ; $AA25
        LDA    #$01                        ; $AA27
        STA    <$A5                        ; $AA29
        RTS                                ; $AA2B

sub_AA2C:
        LDD    <$14                        ; $AA2C
        CMPD   <$A8                        ; $AA2E
        BNE    loc_AA36                    ; $AA31
        CLR    <$A4                        ; $AA33
        RTS                                ; $AA35

loc_AA36:
        STD    <$A8                        ; $AA36
        JMP    >loc_61F6                   ; $AA38
; Reclaim the superseded terrain setup between the two live entries.
write_wave_digit:
        ASLA
        LDX    #small_wave_digits
        LDD    A,X
        TFR    Y,X
write_small_wave_row:
        PSHS   A
        ANDA   #$E0
        CMPX   #$A925
        LBEQ   position_wave_tens
        JSR    >spill_wave_units
wave_row_in_position:
        COMA
        STA    ,Y
        PULS   A
        JSR    >shift_wave_stream
        LEAY   <<8,Y
        TSTA
        BNE    write_small_wave_row
        RTS
        ZMB    $AA60-*
loc_AA60:
        LDX    #$AE32                      ; $AA60
        LDU    #$AEB2                      ; $AA63
        LDY    <$14                        ; $AA66
        JSR    >sub_B2E9                   ; $AA69
        LDY    <$16                        ; $AA6C
        JSR    >sub_B2E9                   ; $AA6F
        CLR    <$A4                        ; $AA72
        LDX    #$ACC9                      ; $AA74
        STX    <$A6                        ; $AA77
        LDY    #$AEB2                      ; $AA79
        LDU    #$AEF2                      ; $AA7D
        LDX    #$AD32                      ; $AA80

loc_AA83:
        LDB    ,Y+                         ; $AA83
        LDA    B,X                         ; $AA85
        BPL    loc_AA8C                    ; $AA87
        JSR    >sub_AC5E                   ; $AA89

loc_AA8C:
        STA    ,U+                         ; $AA8C
        LDB    ,Y+                         ; $AA8E
        LDA    B,X                         ; $AA90
        BPL    loc_AA97                    ; $AA92
        JSR    >sub_AC5E                   ; $AA94

loc_AA97:
        STA    ,U+                         ; $AA97
        LDB    ,Y+                         ; $AA99
        LDA    B,X                         ; $AA9B
        BPL    loc_AAA2                    ; $AA9D
        JSR    >sub_AC5E                   ; $AA9F

loc_AAA2:
        STA    ,U+                         ; $AAA2
        LDB    ,Y+                         ; $AAA4
        LDA    B,X                         ; $AAA6
        BPL    loc_AAAD                    ; $AAA8
        JSR    >sub_AC5E                   ; $AAAA

loc_AAAD:
        STA    ,U+                         ; $AAAD
        CMPY   #$AEF2                      ; $AAAF
        BNE    loc_AA83                    ; $AAB3
        JMP    >loc_AABD                   ; $AAB5
        FCB     $8C,$AE,$F2,$26,$C6 ; $AAB8

loc_AABD:
        CLR    <$9C                        ; $AABD

loc_AABF:
        LDA    <$9C                        ; $AABF
        CMPA   <$A4                        ; $AAC1
        LBCC   loc_AC5D                    ; $AAC3
        LDU    #$AF86                      ; $AAC7
        CLR    <$1C                        ; $AACA
        CLR    <$9D                        ; $AACC
        LDA    #$31                        ; $AACE
        TST    <$AC                        ; $AAD0
        BEQ    loc_AAD6                    ; $AAD2
        LDA    #$1D                        ; $AAD4

loc_AAD6:
        STA    <$AE                        ; $AAD6

loc_AAD8:
        LDB    <$9C                        ; $AAD8
        LDX    #$AF32                      ; $AADA
        LDA    B,X                         ; $AADD
        STA    ,U+                         ; $AADF
        LDX    #$AF5C                      ; $AAE1
        LDB    B,X                         ; $AAE4
        STB    <$1B                        ; $AAE6
        ASLB                               ; $AAE8
        LDX    #$B199                      ; $AAE9
        ABX                                ; $AAEC
        LDD    ,X                          ; $AAED
        STD    <$9A                        ; $AAEF
        LDB    <$9C                        ; $AAF1
        LDX    #$B16F                      ; $AAF3
        LDB    B,X                         ; $AAF6
        ASLB                               ; $AAF8
        LDX    #$B199                      ; $AAF9
        ABX                                ; $AAFC
        LDA    ,X                          ; $AAFD
        CMPA   <$9A                        ; $AAFF
        BCC    loc_AB05                    ; $AB01
        STA    <$9A                        ; $AB03

loc_AB05:
        LDA    <<$1,X                      ; $AB05
        CMPA   <$9B                        ; $AB07
        BLS    loc_AB0D                    ; $AB09
        STA    <$9B                        ; $AB0B

loc_AB0D:
        LDA    <$9A                        ; $AB0D
        COMA                               ; $AB0F
        STA    ,U+                         ; $AB10
        LDB    <$9B                        ; $AB12
        SUBB   <$9A                        ; $AB14
        INCB                               ; $AB16
        STB    ,U+                         ; $AB17
        ADDB   <$1C                        ; $AB19
        STB    <$1C                        ; $AB1B
        LDB    <$1B                        ; $AB1D
        ASLB                               ; $AB1F
        LDX    #$AFAE                      ; $AB20
        ABX                                ; $AB23
        LDX    ,X                          ; $AB24
        LDB    <$9A                        ; $AB26
        ASLB                               ; $AB28
        ASLB                               ; $AB29
        ASLB                               ; $AB2A
        ABX                                ; $AB2B
        STX    ,U++                        ; $AB2C
        INC    <$9C                        ; $AB2E
        INC    <$9D                        ; $AB30
        LDA    <$9C                        ; $AB32
        CMPA   <$A4                        ; $AB34
        BEQ    loc_AB46                    ; $AB36
        LDA    <$1C                        ; $AB38
        CMPA   <$AE                        ; $AB3A
        BCC    loc_AB46                    ; $AB3C
        LDA    <$9D                        ; $AB3E
        CMPA   #$08                        ; $AB40
        LBCS   loc_AAD8                    ; $AB42

loc_AB46:
        TFR    U,D                         ; $AB46
        STD    <$A6                        ; $AB48
        JSR    >sub_B384                   ; $AB4A
        JSR    >sub_B8CC                   ; $AB4D
        JSR    >hud_scroll_delay
        LBRA   loc_AABF                    ; $AB53

sub_AB56:
        ORCC   #$50                        ; $AB56
        LDY    #$AF86                      ; $AB58

loc_AB5C:
        LDA    ,Y+                         ; $AB5C
        STA    >$BE38                      ; $AB5E
        LDA    #$03                        ; $AB61
        STA    >PIA_PORT_B                 ; $AB63
        LDD    ,Y++                        ; $AB66
        LDX    ,Y++                        ; $AB68
        TSTB                               ; $AB6A
        BEQ    loc_AB95                    ; $AB6B
        STB    <$9A                        ; $AB6D
        SUBA   <$9A                        ; $AB6F
        STA    <$9A                        ; $AB71
        LDA    <<-$4,Y                     ; $AB73
        LSRB                               ; $AB75
        BCC    loc_AB7C                    ; $AB76
        LEAX   <<-$8,X                     ; $AB78
        BRA    loc_AB85                    ; $AB7A

loc_AB7C:
        STA    >PIA_PORT_A                 ; $AB7C
        LDB    ,X                          ; $AB7F
        STB    >$E238                      ; $AB81
        DECA                               ; $AB84

loc_AB85:
        STA    >PIA_PORT_A                 ; $AB85
        LDB    <<$8,X                      ; $AB88
        STB    >$E238                      ; $AB8A
        LEAX   <$10,X                      ; $AB8D
        DECA                               ; $AB90
        CMPA   <$9A                        ; $AB91
        BNE    loc_AB7C                    ; $AB93

loc_AB95:
        JMP    >loc_AC22                   ; $AB95

sub_AB98:
        PSHS   X,B                         ; $AB98
        LDX    #$5D52                      ; $AB9A
        CLRB                               ; $AB9D

loc_AB9E:
        CMPA   B,X                         ; $AB9E
        BEQ    loc_ABD0                    ; $ABA0
        INCB                               ; $ABA2
        CMPB   #$08                        ; $ABA3
        BNE    loc_AB9E                    ; $ABA5
        LDX    #$7DAA                      ; $ABA7
        CLRB                               ; $ABAA

loc_ABAB:
        CMPA   B,X                         ; $ABAB
        BEQ    loc_ABB6                    ; $ABAD
        INCB                               ; $ABAF
        CMPB   #$08                        ; $ABB0
        BNE    loc_ABAB                    ; $ABB2
        BRA    loc_ABBD                    ; $ABB4

loc_ABB6:
        LDX    #$5D52                      ; $ABB6
        TST    B,X                         ; $ABB9
        BMI    loc_ABCE                    ; $ABBB

loc_ABBD:
        LDX    #$5D52                      ; $ABBD
        CLRB                               ; $ABC0

loc_ABC1:
        TST    B,X                         ; $ABC1
        BMI    loc_ABCE                    ; $ABC3
        INCB                               ; $ABC5
        CMPB   #$08                        ; $ABC6
        BNE    loc_ABC1                    ; $ABC8
        ORCC   #$01                        ; $ABCA
        PULS   B,X,PC                      ; $ABCC

loc_ABCE:
        STA    B,X                         ; $ABCE

loc_ABD0:
        TFR    B,A                         ; $ABD0
        ADDA   #$58                        ; $ABD2
        ANDCC  #$FE                        ; $ABD4
        PULS   B,X,PC                      ; $ABD6

loc_ABD8:
        PSHS   Y                           ; $ABD8
        JSR    >sub_B5C0                   ; $ABDA
        STY    >$5D5C                      ; $ABDD
        PULS   X                           ; $ABE1
        CMPX   >$5D5C                      ; $ABE3
        BEQ    loc_AC05                    ; $ABE6
        LDA    <<$3,U                      ; $ABE8
        ANDA   #$0C                        ; $ABEA
        LSRA                               ; $ABEC
        STA    >$5D61                      ; $ABED

loc_ABF0:
        LDA    <<$2,X                      ; $ABF0
        SUBA   #$58                        ; $ABF2
        ASLA                               ; $ABF4
        ASLA                               ; $ABF5
        ASLA                               ; $ABF6
        ORA    >$5D61                      ; $ABF7
        ORA    #$80                        ; $ABFA
        STA    <<$2,X                      ; $ABFC
        LEAX   <<$3,X                      ; $ABFE
        CMPX   >$5D5C                      ; $AC00
        BNE    loc_ABF0                    ; $AC03

loc_AC05:
        RTS                                ; $AC05

sub_AC06:
        CLRB                               ; $AC06

loc_AC07:
        LDX    #$5D52                      ; $AC07
        LDA    B,X                         ; $AC0A
        BMI    loc_AC1C                    ; $AC0C
        LDX    #$7DAA                      ; $AC0E
        CMPA   B,X                         ; $AC11
        BEQ    loc_AC1C                    ; $AC13
        PSHS   B                           ; $AC15
        JSR    >sub_B560                   ; $AC17
        PULS   B                           ; $AC1A

loc_AC1C:
        INCB                               ; $AC1C
        CMPB   #$08                        ; $AC1D
        BNE    loc_AC07                    ; $AC1F
        RTS                                ; $AC21

loc_AC22:
        LDD    #$07FF
        STA    >PIA_PORT_B
        CMPY   <$A6
        LBNE   loc_AB5C
        STB    >PIA_PORT_A
        JSR    >hud_resting_cells
        STA    >$BE38                      ; $AC35
        ANDCC  #$BF                        ; $AC38
        RTS                                ; $AC3A

; Eight dynamic patterns. The tags at $7DAA still track PCG $58..$5F.
; Generation and both mask consumers use 16 consecutive bytes per slot.
; B = 0..7. The caller restores B and reloads X, the writer consumes Y.
pattern_bank EQU $7DB2
pattern_end  EQU pattern_bank+128
sub_AC3B:
        TFR    B,A
        ASLA
        ASLA
        ASLA
        ASLA
        LDY    #pattern_bank
        LEAY   A,Y
        TFR    B,A
        ADDA   #$58
        JMP    >loc_9FC4
finish_window:
        LDB    #sub_5AF7-$5A00
        STB    >sprite_commit_call+2
        JMP    >sub_5AF7
        ZMB    $AC59-*

        FCB     $AB,$81,$AB,$78 ; $AC59

loc_AC5D:
        RTS                                ; $AC5D

sub_AC5E:
        PSHS   U,Y                         ; $AC5E
        STB    <$1B                        ; $AC60
        LDY    <$A6                        ; $AC62
        LDX    #$ADB2                      ; $AC65
        LDU    #$AE32                      ; $AC68

loc_AC6B:
        CMPY   #$ACF2                      ; $AC6B
        BEQ    loc_AC89                    ; $AC6F
        LDB    ,Y+                         ; $AC71
        LDA    B,X                         ; $AC73
        CMPA   #$58                        ; $AC75
        BEQ    loc_AC83                    ; $AC77
        LDA    A,U                         ; $AC79
        SUBA   <$A5                        ; $AC7B
        BEQ    loc_AC6B                    ; $AC7D
        CMPA   #$FF                        ; $AC7F
        BEQ    loc_AC6B                    ; $AC81

loc_AC83:
        STY    <$A6                        ; $AC83
        JMP    >loc_6CF5                   ; $AC86

loc_AC89:
        LDA    #$20                        ; $AC89
        PULS   Y,U                         ; $AC8B
        LDX    #$AD32                      ; $AC8D
        RTS                                ; $AC90
        FCB     $6C,$F5,$04,$D6,$A4,$8E,$B1,$6F,$A7,$85 ; $AC91

loc_AC9B:
        LDX    #$AD32                      ; $AC9B
        LDB    #$FF                        ; $AC9E
        STB    A,X                         ; $ACA0
        PULS   B                           ; $ACA2
        LDX    #$ADB2                      ; $ACA4
        LDA    <$1B                        ; $ACA7
        STA    B,X                         ; $ACA9
        LDX    #$AD32                      ; $ACAB
        STB    A,X                         ; $ACAE
        LDA    <$A4                        ; $ACB0
        LDX    #$AF32                      ; $ACB2
        STB    A,X                         ; $ACB5
        LDX    #$AF5C                      ; $ACB7
        LDB    <$1B                        ; $ACBA
        STB    A,X                         ; $ACBC
        INC    <$A4                        ; $ACBE
        LDX    #$AD32                      ; $ACC0
        LDA    B,X                         ; $ACC3
        PULS   Y,U                         ; $ACC5
        RTS                                ; $ACC7
        FCB     $39,$24,$26,$28,$25,$23,$2B,$21,$4E,$2A,$34,$27 ; $ACC8
        FCB     $35,$37,$38,$36,$29,$33,$4D,$4F,$54,$22,$56,$57 ; $ACD4
        FCB     $53,$55,$4C,$2C,$4B,$3D,$4A,$3C,$3B,$49,$52,$47 ; $ACE0
        FCB     $39,$3A,$46,$2E,$2D,$48,$50,$00,$01,$02,$03,$20 ; $ACEC
        FCB     $21,$22,$23,$24,$25,$26,$27,$28,$29,$2A,$2B,$2C ; $ACF8
        FCB     $2D,$2E,$30,$31,$32,$33,$34,$35,$36,$37,$38,$39 ; $AD04
        FCB     $3A,$3B,$3C,$3D,$3E,$3F,$40,$41,$42,$43,$44,$45 ; $AD10
        FCB     $46,$47,$48,$49,$4A,$4B,$4C,$4D,$4E,$4F,$50,$51 ; $AD1C
        FCB     $52,$53,$54,$55,$56,$57,$60,$6C,$FF,$FF,$00,$01 ; $AD28
        FCB     $02,$03,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $AD34
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $AD40
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$20,$21,$22,$23,$24,$25 ; $AD4C
        FCB     $26,$27,$28,$29,$2A,$2B,$2C,$2D,$2E,$FF,$30,$31 ; $AD58
        FCB     $32,$33,$34,$35,$36,$37,$38,$39,$3A,$3B,$3C,$3D ; $AD64
        FCB     $3E,$3F,$40,$41,$42,$43,$44,$45,$46,$47,$48,$49 ; $AD70
        FCB     $4A,$4B,$4C,$4D,$4E,$4F,$50,$51,$52,$53,$54,$55 ; $AD7C
        FCB     $56,$57,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$60,$FF ; $AD88
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$6C,$FF ; $AD94
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $ADA0
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $ADAC
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $ADB8
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $ADC4
        FCB     $FF,$FF,$FF,$21,$22,$23,$24,$25,$26,$27,$28,$29 ; $ADD0
        FCB     $2A,$2B,$2C,$2D,$2E,$FF,$FF,$FF,$FF,$33,$34,$35 ; $ADDC
        FCB     $36,$37,$38,$39,$3A,$3B,$3C,$3D,$FF,$FF,$FF,$FF ; $ADE8
        FCB     $FF,$FF,$FF,$FF,$46,$47,$48,$49,$4A,$4B,$4C,$4D ; $ADF4
        FCB     $4E,$4F,$50,$FF,$52,$53,$54,$55,$56,$57,$FF,$FF ; $AE00
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $AE0C
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $AE18
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $AE24
        FCB     $FF,$FF,$00,$00,$7B,$63,$01,$07,$0F,$1F,$3E,$3C ; $AE30
        FCB     $3E,$3F,$3D,$3C,$7F,$7F,$E0,$F8,$FC,$FE,$3E,$1F ; $AE3C
        FCB     $0F,$1F,$3E,$FE,$FC,$F8,$E0,$00,$7F,$7F,$03,$0F ; $AE48
        FCB     $1F,$3F,$3E,$7C,$7F,$7C,$3E,$3F,$1F,$0F,$03,$00 ; $AE54
        FCB     $7F,$7F,$C0,$F0,$F8,$FC,$7C,$3E,$FE,$00,$7C,$FC ; $AE60
        FCB     $F8,$F0,$C0,$00,$7F,$7F,$07,$1F,$3F,$7F,$7C,$F8 ; $AE6C
        FCB     $F0,$F8,$7C,$7F,$3F,$1F,$07,$00,$7B,$63,$80,$E0 ; $AE78
        FCB     $F0,$F8,$7D,$3D,$7D,$FC,$BC,$3C,$7F,$7F,$0F,$3F ; $AE84
        FCB     $7F,$FF,$F9,$F0,$E0,$F0,$F9,$FF,$7F,$3F,$0F,$00 ; $AE90
        FCB     $3B,$D7,$C1,$E3,$F3,$FB,$79,$78,$F8,$FB,$F9,$78 ; $AE9C
        FCB     $00,$6F,$EF,$F8,$FC,$C0,$E0,$F0,$F8,$FC,$3E,$1E ; $AEA8
        FCB     $FE,$FC,$F0,$00,$40,$37,$F0,$F9,$7F,$1F,$06,$00 ; $AEB4
        FCB     $71,$DF,$F1,$F3,$F7,$F3,$F1,$F0,$E6,$E7,$83,$01 ; $AEC0
        FCB     $00,$6F,$EF,$F0,$F8,$80,$C0,$E0,$F0,$F8,$7C,$3C ; $AECC
        FCB     $FC,$F8,$E0,$00,$00,$04,$1F,$00,$04,$FF,$00,$07 ; $AED8
        FCB     $F8,$FE,$FF,$00,$04,$01,$00,$04,$E1,$82,$04,$3C ; $AEE4
        FCB     $00,$FF,$00,$04,$F1,$FE,$04,$F8,$7C,$7F,$3F,$1F ; $AEF0
        FCB     $07,$00,$FF,$DE,$04,$7C,$F8,$F0,$E0,$80,$00,$E1 ; $AEFC
        FCB     $00,$07,$FC,$FE,$FF,$00,$04,$FC,$00,$04,$3F,$00 ; $AF08
        FCB     $07,$F0,$FC,$FE,$00,$04,$03,$00,$04,$C3,$00,$03 ; $AF14
        FCB     $C0,$E0,$80,$00,$1F,$A0,$10,$FF,$E0,$FF,$BB,$73 ; $AF20
        FCB     $FF,$7F,$1F,$0F,$07,$0F,$1F,$7F,$FF,$FE,$F8,$E8 ; $AF2C
        FCB     $5C,$81,$C1,$E1,$F1,$E1,$C1,$81,$01,$A8,$50,$FF ; $AF38
        FCB     $FC,$FF,$FC,$FF,$A8,$50,$FF,$00,$FF,$00,$FF,$A8 ; $AF44
        FCB     $50,$E1,$01,$81,$01,$F1,$A4,$20,$FF,$FC,$FF,$FC ; $AF50
        FCB     $A4,$20,$FF,$00,$FF,$00,$A4,$20,$F1,$01,$C1,$01 ; $AF5C
        FCB     $81,$80,$FF,$FD,$FC,$FE,$7F,$81,$C1,$E1,$F1,$F9 ; $AF68
        FCB     $FD,$FF,$7F,$3F,$1F,$0F,$07,$03,$01,$80,$00,$FC ; $AF74
        FCB     $80,$00,$3F,$A0,$10,$FF,$C0,$FF,$9B,$67,$FF,$3F ; $AF80
        FCB     $1F,$0F,$1F,$3F,$FF,$FE,$FC,$F0,$E8,$58,$03,$83 ; $AF8C
        FCB     $C3,$E3,$C3,$83,$03,$A8,$50,$FF,$F8,$FF,$F8,$FF ; $AF98
        FCB     $A0,$10,$C3,$03,$E3,$00,$00,$00,$00,$00,$77,$DB ; $AFA4
        FCB     $77,$DC,$77,$DD,$77,$DE,$77,$DF,$77,$E0,$77,$E1 ; $AFB0
        FCB     $78,$62,$78,$63,$78,$64,$78,$65,$78,$66,$78,$67 ; $AFBC
        FCB     $78,$68,$78,$69,$78,$EA,$78,$EB,$78,$EC,$78,$ED ; $AFC8
        FCB     $78,$EE,$78,$EF,$78,$F0,$78,$F1,$79,$72,$79,$73 ; $AFD4
        FCB     $79,$74,$79,$75,$79,$76,$79,$77,$79,$78,$79,$79 ; $AFE0
        FCB     $79,$FA,$77,$DA,$79,$FB,$79,$FC,$79,$FD,$79,$FE ; $AFEC
        FCB     $79,$FF,$7A,$00,$7A,$01,$7A,$82,$7A,$83,$7A,$84 ; $AFF8
        FCB     $7A,$85,$7A,$86,$7A,$87,$7A,$88,$7A,$89,$7B,$0A ; $B004
        FCB     $7B,$0B,$7B,$0C,$7B,$0D,$7B,$0E,$7B,$0F,$7B,$10 ; $B010
        FCB     $7B,$11,$7B,$92,$7B,$93,$7B,$94,$7B,$95,$7B,$96 ; $B01C
        FCB     $7B,$97,$7B,$98,$7B,$99,$7C,$1A,$7C,$1B,$7C,$1C ; $B028
        FCB     $7C,$1D,$7C,$1E,$7C,$1F,$7C,$20,$7C,$21,$7C,$A2 ; $B034
        FCB     $7C,$A3,$7C,$A4,$7C,$A5,$7C,$A6,$7C,$A7,$7C,$A8 ; $B040
        FCB     $7C,$A9,$7D,$2A,$7D,$2B,$7D,$2C,$7D,$2D,$7D,$2E ; $B04C
        FCB     $7D,$2F,$7D,$30,$7D,$31,$FF,$FF,$FF,$FF,$FF,$FF ; $B058
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $B064
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $B070
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FE ; $B07C
        FCB     $FC,$F8,$F0,$E0,$C1,$83,$FF,$FF,$FF,$FF,$FF,$FF ; $B088
        FCB     $FF,$FF,$FE,$FD,$FB,$F7,$EF,$DF,$BE,$7D,$FF,$FF ; $B094
        FCB     $FF,$FF,$FF,$FF,$FF,$FE,$FD,$FB,$F7,$EF,$DF,$BF ; $B0A0
        FCB     $7F,$FE,$FF,$FF,$FF,$FF,$FF,$FF,$FE,$FD,$FB,$F7 ; $B0AC
        FCB     $EF,$DF,$BF,$7F,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FE ; $B0B8
        FCB     $FD,$FB,$F7,$EF,$DF,$BF,$7F,$FF,$FF,$FF,$FF,$FF ; $B0C4
        FCB     $FF,$FF,$FE,$FD,$FB,$F7,$EF,$DF,$BF,$7F,$FF,$FF ; $B0D0
        FCB     $FF,$FF,$FF,$FF,$FF,$FE,$FD,$FB,$F7,$EF,$DF,$BF ; $B0DC
        FCB     $7F,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FE,$FD,$FB,$F7 ; $B0E8
        FCB     $EF,$DF,$BF,$7F,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FE ; $B0F4
        FCB     $FD,$FB,$F7,$EF,$DF,$BF,$7F,$FF,$FF,$FF,$FF,$FF ; $B100
        FCB     $FF,$FF,$FE,$FD,$FB,$F7,$EF,$DF,$BF,$7F,$FF,$FF ; $B10C
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FD,$FB,$F7,$EF,$DF,$BF ; $B118
        FCB     $7F,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FB,$F7 ; $B124
        FCB     $EF,$DF,$BF,$7F,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; $B130
        FCB     $FF,$FF,$F7,$EF,$DF,$BF,$7F,$FF,$FF,$FF,$FF,$FF ; $B13C
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$EF,$DF,$BF,$7F,$FF,$FF ; $B148
        FCB     $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$3F,$3A ; $B154
        FCB     $FF,$2E,$39,$41,$38,$FF,$36,$2F,$30,$3E,$FF,$3C ; $B160
        FCB     $33,$31,$32,$3E,$FF,$30,$33,$3C,$2F,$FF,$3D,$37 ; $B16C
        FCB     $2B,$3C,$3E,$20,$2C,$39,$37,$2C,$FF,$32,$43,$3A ; $B178
        FCB     $2F,$3C,$3D,$3A,$2B,$2D,$2F,$FF ; $B184

loc_B18C:
        LDU    #$7742                      ; $B18C
        LDX    #$BE96                      ; $B18F
        JMP    >loc_508F                   ; $B192
        FCB     $5E ; $B195
; Archived jump to $5008, which is a text stream in this target's cold image.
; Its live reachability is unestablished. Preserve the bytes and inspect
; the workspace phase before treating this as a usable entry.
        JMP    >text_push_escape           ; $B196
        FCB     $0F,$0F,$0E,$0F,$0D,$0F,$0C,$0F,$0B,$0F,$0A,$0F ; $B199
        FCB     $09,$0F,$08,$0F,$07,$0E,$06,$0D,$05,$0C,$04,$0B ; $B1A5
        FCB     $03,$0A,$02,$09,$02,$08,$02,$07,$02,$06,$02,$05 ; $B1B1
        FCB     $02,$04,$02,$04,$02,$05,$02,$06,$02,$07,$02,$08 ; $B1BD
        FCB     $02,$09,$03,$0A,$04,$0B,$05,$0C,$06,$0D,$07,$0E ; $B1C9
        FCB     $08,$0E,$09,$0E,$0F,$00,$0A,$0E,$0A,$0E,$09,$0E ; $B1D5
        FCB     $08,$0E,$06,$0C,$06,$0B,$06,$0A,$06,$0A,$06,$0B ; $B1E1
        FCB     $06,$0C,$08,$0F,$09,$0F,$0A,$0F,$0B,$0F,$0C,$0F ; $B1ED
        FCB     $0D,$0F,$0E,$0F,$0F,$0F,$0A,$0F,$0A,$0F,$0A,$0E ; $B1F9
        FCB     $0A,$0E,$0A,$0F,$0A,$0F,$01,$08,$00,$07,$00,$06 ; $B205
        FCB     $00,$05,$00,$04,$00,$03,$00,$02,$00,$01,$00,$00 ; $B211
        FCB     $00,$00,$00,$01,$00,$02,$00,$03,$00,$04,$00,$05 ; $B21D
        FCB     $00,$06,$00,$07,$01,$08,$04,$0A,$05,$0A,$06,$0A ; $B229
        FCB     $07,$0A,$08,$0A,$09,$0A,$0A,$0A,$09,$0A,$08,$0A ; $B235
        FCB     $07,$0A,$06,$0A,$05,$0A,$04,$0A ; $B241

sub_B249:
        JSR    >ACTORADDR                  ; $B249
        CMPX   #$BF80                      ; $B24C
        BCS    loc_B280                    ; $B24F
        PSHS   X                           ; $B251
        LDY    <$25                        ; $B253
        LDU    #$AF32                      ; $B256
        LDB    #$20                        ; $B259

loc_B25B:
        LDA    ,Y+                         ; $B25B
        STA    ,U+                         ; $B25D
        LDA    ,Y+                         ; $B25F
        STA    ,U+                         ; $B261
        DECB                               ; $B263
        BNE    loc_B25B                    ; $B264
        LDY    #$AF32                      ; $B266
        STY    <$25                        ; $B26A
        PULS   X                           ; $B26D
        JSR    >sub_B281                   ; $B26F
        JSR    >P7LOWER                    ; $B272
        BCC    loc_B280                    ; $B275
        LEAX   <$20,X                      ; $B277
        LEAY   <$20,Y                      ; $B27A
        JSR    >sub_B281                   ; $B27D

loc_B280:
        RTS                                ; $B280

sub_B281:
        CMPX   #$BFA0                      ; $B281
        BCS    loc_B280                    ; $B284
        CMPX   #$BFE0                      ; $B286
        BCC    loc_B280                    ; $B289
        PSHS   Y,X                         ; $B28B
        TFR    X,D                         ; $B28D
        ANDB   #$1F                        ; $B28F
        CMPX   #$BFC0                      ; $B291
        BCS    loc_B29A                    ; $B294
        LDX    <$16                        ; $B296
        BRA    loc_B29C                    ; $B298

loc_B29A:
        LDX    <$14                        ; $B29A

loc_B29C:
        ABX                                ; $B29C
        LDA    <$39                        ; $B29D
        CMPA   #$01                        ; $B29F
        BNE    loc_B2AC                    ; $B2A1
        LEAY   <<$1,Y                      ; $B2A3
        LDB    ,X                          ; $B2A5
        JSR    >sub_B2C4                   ; $B2A7
        BRA    loc_B2C2                    ; $B2AA

loc_B2AC:
        PSHS   Y,X                         ; $B2AC
        LDB    ,X                          ; $B2AE
        JSR    >sub_B2C4                   ; $B2B0
        PULS   X,Y                         ; $B2B3
        LDA    <$39                        ; $B2B5
        CMPA   #$02                        ; $B2B7
        BEQ    loc_B2C2                    ; $B2B9
        LEAY   <<$1,Y                      ; $B2BB
        LDB    <<$1,X                      ; $B2BD
        JSR    >sub_B2C4                   ; $B2BF

loc_B2C2:
        PULS   X,Y,PC                      ; $B2C2

sub_B2C4:
        CMPB   #$20                        ; $B2C4
        BEQ    loc_B280                    ; $B2C6
        CMPB   #$60                        ; $B2C8
        BEQ    loc_B2D0                    ; $B2CA
        CMPB   #$6C                        ; $B2CC
        BNE    loc_B2D2                    ; $B2CE

loc_B2D0:
        LDB    #$51                        ; $B2D0

loc_B2D2:
        ASLB                               ; $B2D2
        LDX    #$AFAE                      ; $B2D3
        ABX                                ; $B2D6
        LDX    ,X                          ; $B2D7
        LDB    #$10                        ; $B2D9

loc_B2DB:
        LDA    ,Y                          ; $B2DB
        ANDA   ,X                          ; $B2DD
        STA    ,Y                          ; $B2DF
        LEAY   <<$2,Y                      ; $B2E1
        LEAX   <<$8,X                      ; $B2E3
        DECB                               ; $B2E5
        BNE    loc_B2DB                    ; $B2E6
        RTS                                ; $B2E8

sub_B2E9:
        LDA    <$A5                        ; $B2E9
        BSR    sub_B2F1                    ; $B2EB
        BSR    sub_B2F1                    ; $B2ED
        BSR    sub_B2F1                    ; $B2EF

sub_B2F1:
        LDB    ,Y+                         ; $B2F1
        STA    B,X                         ; $B2F3
        STB    ,U+                         ; $B2F5
        LDB    ,Y+                         ; $B2F7
        STA    B,X                         ; $B2F9
        STB    ,U+                         ; $B2FB
        LDB    ,Y+                         ; $B2FD
        STA    B,X                         ; $B2FF
        STB    ,U+                         ; $B301
        LDB    ,Y+                         ; $B303
        STA    B,X                         ; $B305
        STB    ,U+                         ; $B307
        LDB    ,Y+                         ; $B309
        STA    B,X                         ; $B30B
        STB    ,U+                         ; $B30D
        LDB    ,Y+                         ; $B30F
        STA    B,X                         ; $B311
        STB    ,U+                         ; $B313
        LDB    ,Y+                         ; $B315
        STA    B,X                         ; $B317
        STB    ,U+                         ; $B319
        LDB    ,Y+                         ; $B31B
        STA    B,X                         ; $B31D
        STB    ,U+                         ; $B31F
        RTS                                ; $B321

loc_B322:
        STB    >PIA_PORT_A                 ; $B322
        LDA    ,Y+                         ; $B325
        STA    ,U                          ; $B327
        NOP                                ; $B329
        DECB                               ; $B32A
        STB    >PIA_PORT_A                 ; $B32B
        LDA    ,Y+                         ; $B32E
        STA    ,U                          ; $B330
        NOP                                ; $B332
        DECB                               ; $B333
        STB    >PIA_PORT_A                 ; $B334
        LDA    ,Y+                         ; $B337
        STA    ,U                          ; $B339
        NOP                                ; $B33B
        DECB                               ; $B33C
        STB    >PIA_PORT_A                 ; $B33D
        LDA    ,Y+                         ; $B340
        STA    ,U                          ; $B342
        NOP                                ; $B344
        DECB                               ; $B345
        CMPB   #$EF                        ; $B346
        BNE    loc_B322                    ; $B348
        JMP    >loc_6689                   ; $B34A

sub_B34D:
        TST    <$A2                        ; $B34D
        BEQ    loc_B356                    ; $B34F
        LEAS   <<$2,S                      ; $B351
        JMP    >loc_6713                   ; $B353

loc_B356:
        JMP    >loc_7F94                   ; $B356

sub_B359:
        TST    <$A2                        ; $B359
        BEQ    loc_B373                    ; $B35B
        LDX    #$8CFA                      ; $B35D
        LDB    #$08                        ; $B360

loc_B362:
        CMPA   B,X                         ; $B362
        BEQ    loc_B36A                    ; $B364
        DECB                               ; $B366
        BPL    loc_B362                    ; $B367
        RTS                                ; $B369

loc_B36A:
        LDX    #$BEEB                      ; $B36A
        ABX                                ; $B36D
        PSHS   U,X,D                       ; $B36E
        JMP    >loc_7FBA                   ; $B370

loc_B373:
        JMP    >sub_6665                   ; $B373
        FCB     $12,$12 ; $B376

sub_B378:
        LDA    #$7F                        ; $B378
        LDY    #$7FF2                      ; $B37A
        JSR    >sub_6665                   ; $B37E
        JMP    >loc_8759                   ; $B381

sub_B384:
        PSHS   A,CC                        ; $B384
        CLR    <$21                        ; $B386
        TST    <$B1                        ; $B388
        BNE    loc_B39E                    ; $B38A
        TST    <$AC                        ; $B38C
        BNE    loc_B39E                    ; $B38E
        LDA    <$9D                        ; $B390
        CMPA   #$03                        ; $B392
        BHI    loc_B39E                    ; $B394
        LDA    <$1C                        ; $B396
        CMPA   #$18                        ; $B398
        BHI    loc_B39E                    ; $B39A
        INC    <$21                        ; $B39C

loc_B39E:
        PULS   CC,A                        ; $B39E
        JMP    >wait_monitor_tick                   ; $B3A0

loc_B3A3:
        LDY    #$6902                      ; $B3A3
        LDB    #$10                        ; $B3A7
        JMP    >loc_6C47                   ; $B3A9

sub_B3AC:
        TST    <$67                        ; $B3AC
        BNE    loc_B416                    ; $B3AE
        LDA    <$07                        ; $B3B0
        BITA   #$10                        ; $B3B2
        BNE    loc_B416                    ; $B3B4
        LDA    <$08                        ; $B3B6
        ANDA   #$03                        ; $B3B8
        BEQ    loc_B416                    ; $B3BA
        DECA                               ; $B3BC
        ASLA                               ; $B3BD
        ASLA                               ; $B3BE
        ASLA                               ; $B3BF
        ADDA   <$2E                        ; $B3C0
        TST    <$06                        ; $B3C2
        BEQ    loc_B3C8                    ; $B3C4
        ADDA   #$18                        ; $B3C6

loc_B3C8:
        LDB    #$02                        ; $B3C8
        MUL                                ; $B3CA
        LDX    #$B4A0                      ; $B3CB
        LEAX   D,X                         ; $B3CE
        LDA    <$05                        ; $B3D0
        ANDA   #$0F                        ; $B3D2
        ADDA   #$02                        ; $B3D4
        STA    <$1B                        ; $B3D6
        ANDA   #$0F                        ; $B3D8
        LDB    #$0A                        ; $B3DA
        MUL                                ; $B3DC
        LDU    #$7732                      ; $B3DD
        LEAU   D,U                         ; $B3E0
        LDA    <$1B                        ; $B3E2
        CMPA   #$10                        ; $B3E4
        BCS    loc_B3EA                    ; $B3E6
        LEAU   <<$4,U                      ; $B3E8

loc_B3EA:
        TST    <$06                        ; $B3EA
        BNE    loc_B3F0                    ; $B3EC
        LEAU   <<$2,U                      ; $B3EE

loc_B3F0:
        LDB    #$03                        ; $B3F0

loc_B3F2:
        JSR    >sub_6EB5                   ; $B3F2
        BRA    loc_B3FE                    ; $B3F5

loc_B3F7:
        LDY    #$BB7A                      ; $B3F7
        JMP    >loc_BB8A                   ; $B3FB

loc_B3FE:
        INC    <$1B                        ; $B3FE
        LDA    <$1B                        ; $B400
        CMPA   #$10                        ; $B402
        BNE    loc_B411                    ; $B404
        LDU    #$7736                      ; $B406
        TST    <$06                        ; $B409
        BNE    loc_B413                    ; $B40B
        LEAU   <<$2,U                      ; $B40D
        BRA    loc_B413                    ; $B40F

loc_B411:
        LEAU   <<$A,U                      ; $B411

loc_B413:
        DECB                               ; $B413
        BNE    loc_B3F2                    ; $B414

loc_B416:
        RTS                                ; $B416

sub_B417:
        LDY    #$8A52                      ; $B417

loc_B41B:
        CMPY   <$3A                        ; $B41B
        BNE    loc_B421                    ; $B41E
        RTS                                ; $B420

loc_B421:
        LDD    ,Y++                        ; $B421
        SUBD   <$0C                        ; $B423
        CMPD   #$0004                      ; $B425
        BCS    loc_B43D                    ; $B429
        CMPD   #$0020                      ; $B42B
        BCS    loc_B49A                    ; $B42F
        CMPD   #$0024                      ; $B431
        BCC    loc_B49A                    ; $B435
        TST    <$78                        ; $B437
        BEQ    loc_B49A                    ; $B439
        SUBB   #$1C                        ; $B43B

loc_B43D:
        LDU    #$7732                      ; $B43D
        LEAU   B,U                         ; $B440
        LDA    ,Y                          ; $B442
        CMPA   #$58                        ; $B444
        BCS    loc_B49A                    ; $B446
        CMPA   #$60                        ; $B448
        BCS    loc_B47C                    ; $B44A
        CMPA   #$61                        ; $B44C
        BCS    loc_B49A                    ; $B44E
        CMPA   #$69                        ; $B450
        BCC    loc_B49A                    ; $B452
        LDX    <$23                        ; $B454
        SUBA   ,X                          ; $B456
        CMPA   #$04                        ; $B458
        BCC    loc_B49A                    ; $B45A
        LDX    <$25                        ; $B45C
        BITA   #$02                        ; $B45E
        BEQ    loc_B465                    ; $B460
        LEAX   <$20,X                      ; $B462

loc_B465:
        ANDA   #$01                        ; $B465
        LEAX   A,X                         ; $B467
        PSHS   Y                           ; $B469
        LDA    #$10                        ; $B46B

loc_B46D:
        LDB    ,U                          ; $B46D
        ANDB   ,X                          ; $B46F
        STB    ,U                          ; $B471
        LEAU   <<$A,U                      ; $B473
        LEAX   <<$2,X                      ; $B475
        DECA                               ; $B477
        BNE    loc_B46D                    ; $B478
        BRA    loc_B494                    ; $B47A

loc_B47C:
        ; Glyph $58..$5F shifted left four gives signed -128..-16.
        ASLA
        ASLA
        ASLA
        ASLA
        LDX    #pattern_end
        LEAX   A,X
        PSHS   Y
        LDA    #16
mask_pattern_row:
        LDB    ,U
        ANDB   ,X+
        STB    ,U
        LEAU   <<10,U
        DECA
        BNE    mask_pattern_row

loc_B494:
        LDA    #$01                        ; $B494
        STA    <$76                        ; $B496
        PULS   Y                           ; $B498

loc_B49A:
        LEAY   <<$1,Y                      ; $B49A
        JMP    >loc_B41B                   ; $B49C
        FCB     $39,$40,$00,$20,$00,$10,$00,$08,$00,$04,$00,$02 ; $B49F
        FCB     $00,$01,$00,$00,$80,$60,$00,$30,$00,$18,$00,$0C ; $B4AB
        FCB     $00,$06,$00,$03,$00,$01,$80,$00,$C0,$20,$00,$10 ; $B4B7
        FCB     $00,$08,$00,$04,$00,$02,$00,$01,$00,$00,$80,$00 ; $B4C3
        FCB     $40,$02,$00,$01,$00,$00,$80,$00,$40,$00,$20,$00 ; $B4CF
        FCB     $10,$00,$08,$00,$04,$06,$00,$03,$00,$01,$80,$00 ; $B4DB
        FCB     $C0,$00,$60,$00,$30,$00,$18,$00,$0C,$04,$00,$02 ; $B4E7
        FCB     $00,$01,$00,$00,$80,$00,$40,$00,$20,$00,$10,$00 ; $B4F3
        FCB     $08,$C1,$94,$94,$C1,$D5,$B6,$77,$FF,$FF,$FF,$FF ; $B4FF
        FCB     $FF,$FF,$FF,$7F,$FF,$C1,$9C,$9C,$C1,$D5,$B6,$77 ; $B50B
        FCB     $FF,$83,$7B,$4B,$4B,$7B,$07,$FF,$FF,$C7,$83,$29 ; $B517
        FCB     $01,$29,$83,$C7,$FF,$FF,$D7,$83,$C7,$BB,$FF,$FF ; $B523
        FCB     $FF,$E3,$C1,$00,$A2,$FF,$FF,$FF,$FF,$FF,$FF,$7F ; $B52F
        FCB     $FF,$FF,$FF,$FF,$FF,$01,$01,$03,$02,$01,$01,$02 ; $B53B
        FCB     $02,$01,$01,$03,$02,$01,$01,$03,$02,$01,$01,$03 ; $B547
        FCB     $02,$01,$01,$03,$02,$01,$01,$01,$02,$01,$01,$01 ; $B553
        FCB     $02 ; $B55F

sub_B560:
        STA    >$5D5F
        LDU    #pattern_bank
        LDA    #16
        MUL
        LEAU   B,U
        LDB    >$5D5F
        JSR    >sub_9061
        NOP

loc_B572:
        LDA    >$5D5F                      ; $B572
        TFR    A,B                         ; $B575
        ANDA   #$06                        ; $B577
        ASLA                               ; $B579
        ADDA   #$04                        ; $B57A
        BITB   #$01                        ; $B57C
        BEQ    loc_B582                    ; $B57E
        SUBA   #$10                        ; $B580

loc_B582:
        NEGA                               ; $B582
        TFR    A,B                         ; $B583
        LDY    #$0010                      ; $B585

loc_B589:
        LDA    #$FF                        ; $B589
        CMPB   <$1B                        ; $B58B
        BCC    loc_B591                    ; $B58D
        LDA    B,X                         ; $B58F

loc_B591:
        STA    ,U+
        INCB
        LEAY   <<-1,Y
        BNE    loc_B589
        RTS
        ZMB    $B59B-*

loc_B59B:
        STY    >$5D5C                      ; $B59B
        LDY    #$91AB                      ; $B59F
        LDX    #$8A52                      ; $B5A3

loc_B5A6:
        JSR    >sub_5DA2                   ; $B5A6
        NOP                                ; $B5A9
        BCC    loc_B5B6                    ; $B5AA
        LDD    ,Y++                        ; $B5AC
        STD    ,X++                        ; $B5AE
        LDA    ,Y+                         ; $B5B0
        STA    ,X+                         ; $B5B2
        BRA    loc_B5A6                    ; $B5B4

loc_B5B6:
        STX    <$3A                        ; $B5B6
        JSR    >sub_AC06                   ; $B5B8
        JMP    >loc_5645                   ; $B5BB
        FCB     $00,$00 ; $B5BE

sub_B5C0:
        PSHS   X                           ; $B5C0
        LDB    <<$4,U                      ; $B5C2
        DECB                               ; $B5C4
        ASLB                               ; $B5C5
        LDX    #$B6A1                      ; $B5C6
        JSR    >sub_5B67                   ; $B5C9
        PULS   X                           ; $B5CC
        PSHS   B                           ; $B5CE
        LDB    <$39                        ; $B5D0
        CMPB   #$01                        ; $B5D2
        BEQ    loc_B5E0                    ; $B5D4
        JSR    >loc_57FB                   ; $B5D6
        NOP                                ; $B5D9
        CMPB   #$02                        ; $B5DA
        BEQ    loc_B5E8                    ; $B5DC
        LEAX   <<$1,X                      ; $B5DE

loc_B5E0:
        LDA    ,S                          ; $B5E0
        BEQ    loc_B5E8                    ; $B5E2
        JSR    >loc_57FB                   ; $B5E4
        NOP                                ; $B5E7

loc_B5E8:
        PULS   A                           ; $B5E8
        RTS                                ; $B5EA
        FCB     $00,$96,$00,$96,$00,$FA,$03,$E8,$00,$96,$00,$C8 ; $B5EB

sub_B5F7:
        PSHS   U,Y                         ; $B5F7
        LDX    #$8991                      ; $B5F9
        LDA    #$03                        ; $B5FC
        PSHS   A                           ; $B5FE

loc_B600:
        TST    <<$4,X                      ; $B600
        BNE    loc_B631                    ; $B602
        PSHS   X                           ; $B604
        TFR    U,D                         ; $B606
        CMPD   ,S                          ; $B608
        PULS   X                           ; $B60B
        BEQ    loc_B631                    ; $B60D
        LDD    ,U                          ; $B60F
        ADDD   #$0008                      ; $B611
        ANDA   #$07                        ; $B614
        STD    ,X                          ; $B616
        LDA    #$03                        ; $B618
        STA    <<$2,X                      ; $B61A
        LDA    <<$3,U                      ; $B61C
        STA    <<$3,X                      ; $B61E
        LDA    #$05                        ; $B620
        STA    <<$4,X                      ; $B622
        LDD    ,U                          ; $B624
        ADDD   #$0010                      ; $B626
        ANDA   #$07                        ; $B629
        STD    ,U                          ; $B62B
        DEC    ,S                          ; $B62D
        BEQ    loc_B638                    ; $B62F

loc_B631:
        LEAX   <<$5,X                      ; $B631
        CMPX   #$89BE                      ; $B633
        BNE    loc_B600                    ; $B636

loc_B638:
        PULS   A                           ; $B638
        PULS   Y,U                         ; $B63A
        RTS                                ; $B63C

loc_B63D:
        LDA    #$3C                        ; $B63D
        STA    <$6A                        ; $B63F
        JSR    >sub_A149                   ; $B641
        NOP                                ; $B644
        LDD    ,U                          ; $B645
        ADDD   #$0003                      ; $B647
        ANDA   #$07                        ; $B64A
        STD    <$6B                        ; $B64C
        LDD    #$0000                      ; $B64E
        STD    <$6E                        ; $B651
        CLR    <$70                        ; $B653
        LDA    <<$3,U                      ; $B655
        ADDA   #$08                        ; $B657
        STA    <$6D                        ; $B659
        RTS                                ; $B65B

loc_B65C:
        TST    <$6A                        ; $B65C
        BEQ    loc_B6A0                    ; $B65E
        LDD    <$6E                        ; $B660
        BNE    loc_B6A0                    ; $B662
        TST    <$70                        ; $B664
        BNE    loc_B6A0                    ; $B666
        TST    <$5E                        ; $B668
        BEQ    loc_B683                    ; $B66A
        LDA    <$2A                        ; $B66C
        SUBA   <$6D                        ; $B66E
        ADDA   #$02                        ; $B670
        CMPA   #$05                        ; $B672
        BCC    loc_B683                    ; $B674
        LDD    <$6B                        ; $B676
        SUBD   <$62                        ; $B678
        ANDA   #$07                        ; $B67A
        TSTA                               ; $B67C
        BNE    loc_B683                    ; $B67D
        CMPB   <$66                        ; $B67F
        BCS    loc_B69E                    ; $B681

loc_B683:
        TST    <$7A                        ; $B683
        BEQ    loc_B6A0                    ; $B685
        LDA    <$85                        ; $B687
        SUBA   <$6D                        ; $B689
        ADDA   #$02                        ; $B68B
        CMPA   #$05                        ; $B68D
        BCC    loc_B6A0                    ; $B68F
        LDD    <$6B                        ; $B691
        SUBD   <$7E                        ; $B693
        ANDA   #$07                        ; $B695
        TSTA                               ; $B697
        BNE    loc_B6A0                    ; $B698
        CMPB   <$82                        ; $B69A
        BCC    loc_B6A0                    ; $B69C

loc_B69E:
        CLR    <$6A                        ; $B69E

loc_B6A0:
        RTS                                ; $B6A0
        FCB     $58,$59,$5A,$59,$5B,$00,$5C,$00,$5D,$00,$5E,$5F ; $B6A1

sub_B6AD:
        LDA    <$07                        ; $B6AD
        BITA   #$40                        ; $B6AF
        BNE    loc_B6B7                    ; $B6B1
        CLR    >$B856                      ; $B6B3
        RTS                                ; $B6B6

loc_B6B7:
        TST    >$B856                      ; $B6B7
        BNE    loc_B6CE                    ; $B6BA
        INC    >$B856                      ; $B6BC
        TST    <$67                        ; $B6BF
        BNE    loc_B6CE                    ; $B6C1
        TST    <$9E                        ; $B6C3
        BEQ    loc_B6CE                    ; $B6C5
        TST    >$B855                      ; $B6C7
        BEQ    loc_B6CE                    ; $B6CA
        BRA    loc_B6CF                    ; $B6CC

loc_B6CE:
        RTS                                ; $B6CE

loc_B6CF:
        JSR    >sub_A0B7                   ; $B6CF
        CLR    >$B858                      ; $B6D2
        NOP                                ; $B6D5
        NOP                                ; $B6D6
        LDU    #$898C                      ; $B6D7
        LDY    #$B89A                      ; $B6DA

loc_B6DE:
        LDA    <<$4,U                      ; $B6DE
        LBEQ   loc_B739                    ; $B6E0
        CMPA   #$07                        ; $B6E4
        LBEQ   loc_B739                    ; $B6E6
        BRA    loc_B6F4                    ; $B6EA

loc_B6EC:
        BNE    loc_B6F0                    ; $B6EC
        LDA    #$61                        ; $B6EE

loc_B6F0:
        LDB    #$59                        ; $B6F0
        RTS                                ; $B6F2
        FCB     $45 ; $B6F3

loc_B6F4:
        LDD    ,U                          ; $B6F4
        JSR    >PROJECT                    ; $B6F6
        BCS    loc_B739                    ; $B6F9
        LDD    ,U                          ; $B6FB
        STD    ,Y                          ; $B6FD
        LDA    <<$3,U                      ; $B6FF
        STA    <<$3,Y                      ; $B701
        LEAY   <<$5,Y                      ; $B703
        INC    >$B858                      ; $B705
        LDB    <<$4,U                      ; $B708
        DECB                               ; $B70A
        ASLB                               ; $B70B
        LDX    #$B5EB                      ; $B70C
        LDD    B,X                         ; $B70F
        ADDD   <$A0                        ; $B711
        STD    <$A0                        ; $B713
        INC    <$27                        ; $B715
        JSR    >sub_88B0                   ; $B717
        JMP    >loc_B739                   ; $B71A

loc_B71D:
        LDA    <<$2,U                      ; $B71D
        ANDA   #$0F                        ; $B71F
        STA    <<$2,U                      ; $B721
        LDA    <<$3,U                      ; $B723
        ADDA   #$07                        ; $B725
        STA    <<$3,U                      ; $B727
        CMPA   #$D8                        ; $B729
        BCC    loc_B733                    ; $B72B
        LDA    <<$2,U                      ; $B72D
        ORA    #$80                        ; $B72F
        STA    <<$2,U                      ; $B731

loc_B733:
        LDA    #$07                        ; $B733
        STA    <<$4,U                      ; $B735
        RTS                                ; $B737
        FCB     $41 ; $B738

loc_B739:
        LEAU   <<$5,U                      ; $B739
        CMPU   #$89BE                      ; $B73B
        BNE    loc_B6DE                    ; $B73F
        TFR    U,D                         ; $B741
        TST    <$6A                        ; $B743
        BEQ    loc_B752                    ; $B745
        LDD    <$6B                        ; $B747
        SUBD   <$03                        ; $B749
        ANDA   #$07                        ; $B74B
        TSTA                               ; $B74D
        BNE    loc_B752                    ; $B74E
        CLR    <$6A                        ; $B750

loc_B752:
        LDA    #$0E                        ; $B752
        STA    >$B857                      ; $B754

sub_B757:
        JSR    >wait_monitor_tick                   ; $B757
        NOP                                ; $B75A
        NOP                                ; $B75B
        NOP                                ; $B75C
        LDD    #$A0A0                      ; $B75D
        JSR    >sub_B76F                   ; $B760
        JSR    >wait_monitor_tick                   ; $B763
        LDD    #$2020                      ; $B766
        JSR    >sub_B76F                   ; $B769
        CLR    <$0A                        ; $B76C
        RTS                                ; $B76E

sub_B76F:
        TFR    D,X                         ; $B76F
        TFR    D,Y                         ; $B771
        LDU    #$C000                      ; $B773

loc_B776:
        PSHU   Y,X,D                       ; $B776
        PSHU   Y,X,D                       ; $B778
        PSHU   Y,X,D                       ; $B77A
        PSHU   Y,X,D                       ; $B77C
        PSHU   Y,X,D                       ; $B77E
        PSHU   Y,X,D                       ; $B780
        PSHU   Y,X,D                       ; $B782
        TFR    U,D                         ; $B784
        CMPD   #$BE5C                      ; $B786
        BEQ    loc_B790                    ; $B78A
        TFR    X,D                         ; $B78C
        BRA    loc_B776                    ; $B78E

loc_B790:
        TFR    X,D                         ; $B790
        PSHU   Y,X,D                       ; $B792
        PSHU   Y,X,D                       ; $B794
        PSHU   Y,X,D                       ; $B796
        PSHU   Y,X,D                       ; $B798
        PSHU   X,D                         ; $B79A
        RTS                                ; $B79C

sub_B79D:
        JMP    >loc_6505                   ; $B79D
        FCB     $98,$08,$98,$04 ; $B7A0
        LDB    <$08                        ; $B7A4
        EORB   >MON_TOCKS                  ; $B7A6
        EORB   <$05                        ; $B7A9
        BITA   #$07                        ; $B7AB
        BEQ    loc_B7C1                    ; $B7AD
        LSRA                               ; $B7AF
        LSRA                               ; $B7B0
        LSRA                               ; $B7B1
        ANDA   #$07                        ; $B7B2
        STD    <$03                        ; $B7B4
        TFR    B,A                         ; $B7B6
        ANDA   #$7F                        ; $B7B8
        ADDA   #$30                        ; $B7BA
        STA    <$05                        ; $B7BC
        JMP    >loc_7F42                   ; $B7BE

loc_B7C1:
        CLR    <$68                        ; $B7C1
        JMP    >loc_8B14                   ; $B7C3
        LDB    <<$0,X                      ; $B7C6
        ANDCC  #$BF                        ; $B7C8
        RTS                                ; $B7CA

loc_B7CB:
        TST    >$B857                      ; $B7CB
        LBEQ   loc_6B77                    ; $B7CE
        LDA    >$B858                      ; $B7D2
        LBEQ   loc_6B77                    ; $B7D5
        STA    >$B859                      ; $B7D9
        PSHS   U                           ; $B7DC
        LDA    <$46                        ; $B7DE
        PSHS   A                           ; $B7E0
        LDD    <$59                        ; $B7E2
        PSHS   D                           ; $B7E4
        LDA    <$5C                        ; $B7E6
        PSHS   A                           ; $B7E8
        LDU    #$B89A                      ; $B7EA

loc_B7ED:
        PSHS   U                           ; $B7ED
        JSR    >sub_9090                   ; $B7EF
        LDA    >$B857                      ; $B7F2
        STA    <$46                        ; $B7F5
        JSR    >sub_90A8                   ; $B7F7
        LDY    #$91AB                      ; $B7FA

loc_B7FE:
        CMPY   <$4C                        ; $B7FE
        BEQ    loc_B833                    ; $B801
        LDX    ,Y++                        ; $B803
        LDA    ,Y+                         ; $B805
        LDB    ,X                          ; $B807
        CMPB   #$20                        ; $B809
        BNE    loc_B7FE                    ; $B80B
        STA    ,X                          ; $B80D
        TFR    X,D                         ; $B80F
        CMPA   #$BE                        ; $B811
        BNE    loc_B824                    ; $B813
        LDA    >title_keys                 ; $B815
        EORA   #$80                        ; $B818
        LDU    #$BA5F                      ; $B81A
        STB    A,U                         ; $B81D
        INC    >title_keys                 ; $B81F
        BRA    loc_B7FE                    ; $B822

loc_B824:
        LDA    >$B9DE                      ; $B824
        EORA   #$7F                        ; $B827
        LDU    #$BA13                      ; $B829
        STB    A,U                         ; $B82C
        INC    >$B9DE                      ; $B82E
        BRA    loc_B7FE                    ; $B831

loc_B833:
        PULS   U                           ; $B833
        LEAU   <<$5,U                      ; $B835
        DEC    >$B859                      ; $B837
        BNE    loc_B7ED                    ; $B83A
        JMP    >loc_6B5E                   ; $B83C

loc_B83F:
        LDA    <$67                        ; $B83F
        ORA    <$46                        ; $B841
        ORA    >$B857                      ; $B843
        BNE    loc_B854                    ; $B846
        TST    <$BA                        ; $B848
        LBNE   loc_A001                    ; $B84A
        JMP    >loc_6C38                   ; $B84E
        FCB     $7E,$67,$E7 ; $B851

loc_B854:
        RTS                                ; $B854
        FCB     $03,$00,$00,$00,$00 ; $B855

loc_B85A:
        LDA    <$67                        ; $B85A
        BPL    loc_B86B                    ; $B85C
        COMA                               ; $B85E
        ADDA   #$90                        ; $B85F
        ASLA                               ; $B861
        CMPA   #$0F                        ; $B862
        BCS    loc_B869                    ; $B864
        CLR    <$67                        ; $B866
        CLRA                               ; $B868

loc_B869:
        STA    <$46                        ; $B869

loc_B86B:
        CLR    <$5E                        ; $B86B
        CLR    <$7A                        ; $B86D
        CLR    <$89                        ; $B86F
        JMP    >P8BSTEP                    ; $B871

loc_B874:
        CLR    <$07                        ; $B874
        JSR    >loc_5CA3                   ; $B876
        LDA    #$8F                        ; $B879
        STA    <$67                        ; $B87B
        JMP    >sub_B757                   ; $B87D

sub_B880:
        LDB    >MON_TOCKS                  ; $B880
        ANDB   #$77                        ; $B883
        ORB    #$80                        ; $B885
        CLRA                               ; $B887
        LDX    #$898C                      ; $B888

loc_B88B:
        STD    ,X                          ; $B88B
        ADDD   #$00C8                      ; $B88D
        LEAX   <<$5,X                      ; $B890
        CMPX   #$89BE                      ; $B892
        BNE    loc_B88B                    ; $B895
        JMP    >loc_6736                   ; $B897
        FCB     $00,$00,$00,$00,$00,$00,$00,$0D,$D0,$9F,$99,$9F ; $B89A
        FCB     $9A,$99,$00,$0C,$10,$3F,$0C,$00,$5C,$C6,$00,$9E ; $B8A6
        FCB     $AE,$32,$01,$7C,$91,$AB,$00,$78,$A6,$96,$00,$50 ; $B8B2
        FCB     $50,$47,$00,$04,$50,$07,$00,$01,$00,$00,$00,$00 ; $B8BE
        FCB     $00,$00 ; $B8CA

sub_B8CC:
        TST    <$AC                        ; $B8CC
        BEQ    loc_B8E2                    ; $B8CE
        CLR    <$AC                        ; $B8D0
        LDY    <$25                        ; $B8D2
        LDX    <$23                        ; $B8D5
        JSR    >P7LOWER                    ; $B8D7
        BCS    loc_B8DF                    ; $B8DA
        JMP    >sub_5748                   ; $B8DC

loc_B8DF:
        JMP    >sub_5807                   ; $B8DF

loc_B8E2:
        RTS                                ; $B8E2

sub_B8E3:
        LDD    <$AA                        ; $B8E3
        SUBD   ,U                          ; $B8E5
        ANDA   #$07                        ; $B8E7
        PSHS   D                           ; $B8E9
        ADDD   #$0040                      ; $B8EB
        ANDA   #$07                        ; $B8EE
        CMPD   #$0081                      ; $B8F0
        BCC    loc_B900                    ; $B8F4
        LDB    <$05                        ; $B8F6
        JSR    >sub_B90F                   ; $B8F8
        JSR    >sub_B90F                   ; $B8FB
        BRA    loc_B90B                    ; $B8FE

loc_B900:
        LDB    <<$1,U                      ; $B900
        EORB   <$08                        ; $B902
        ANDB   #$7F                        ; $B904
        ADDB   #$40                        ; $B906
        JSR    >sub_B90F                   ; $B908

loc_B90B:
        PULS   D,PC                        ; $B90B
        FCB     $12,$12 ; $B90D

sub_B90F:
        CMPB   <<$3,U                      ; $B90F
        BEQ    loc_B91A                    ; $B911
        BCS    loc_B918                    ; $B913
        INC    <<$3,U                      ; $B915
        RTS                                ; $B917

loc_B918:
        DEC    <<$3,U                      ; $B918

loc_B91A:
        RTS                                ; $B91A

loc_B91B:
        BSR    sub_B90F                    ; $B91B
        LDB    <<$2,U                      ; $B91D
        SEX                                ; $B91F
        RTS                                ; $B920
        FCB     $64 ; $B921

loc_B922:
        CMPB   #$51                        ; $B922
        BEQ    loc_B951                    ; $B924
        LDY    #$89DA                      ; $B926
        CMPB   #$60                        ; $B92A
        BEQ    loc_B930                    ; $B92C
        LEAY   <<$1,Y                      ; $B92E

loc_B930:
        NOP                                ; $B930
        NOP                                ; $B931
        NOP                                ; $B932
        NOP                                ; $B933
        NOP                                ; $B934
        NOP                                ; $B935
        NOP                                ; $B936
        PSHS   U                           ; $B937
        LEAU   <$14,U                      ; $B939
        LDB    #$08                        ; $B93C

loc_B93E:
        LDA    ,Y                          ; $B93E
        ANDA   ,U                          ; $B940
        STA    ,U                          ; $B942
        LEAY   <<$2,Y                      ; $B944
        LEAU   <<$A,U                      ; $B946
        DECB                               ; $B948
        BNE    loc_B93E                    ; $B949
        PULS   U                           ; $B94B
        LDA    #$01                        ; $B94D
        STA    <$76                        ; $B94F

loc_B951:
        JMP    >P8GNEXT                    ; $B951

loc_B954:
        ; B = low byte of $BFA0..$BFDF. Signed B+$AF12 = $AEB2..$AEF1.
        LDX    #$AF12
        LDB    B,X
        CLRA
        ASLB
        ROLA
        LDX    #$AFAE
        LDX    D,X
        LDA    ,S
        ASLA
        ASLA
        ASLA
        ASLA
        LDU    #pattern_end
        JMP    >loc_B3A3

        JSR    >reset_overlay_shadows      ; $B96D
        LDA    #$51                        ; $B970
        STA    >$AD9E                      ; $B972
        RTS                                ; $B975
        FCB     $50,$20 ; $B976

reset_cached_glyph:
        LDA    #$7F                        ; $B978
        STA    <$14,Y                      ; $B97A
        JSR    >sub_5748                   ; $B97D
        LDA    #$FF                        ; $B980
        STA    >$77EE                      ; $B982
        RTS                                ; $B985

loc_B986:
        LDX    <$23                        ; $B986
        LDA    ,X                          ; $B988
        EORA   #$04                        ; $B98A
        ADDA   <$1B                        ; $B98C
        INC    <$1B                        ; $B98E
        LEAY   <<-$10,Y                    ; $B990
        JMP    >loc_A298                   ; $B992
        FCB     $FF,$FF,$FF ; $B995

loc_B998:
        JSR    >reset_overlay_shadows      ; $B998
        LDA    #$FF                        ; $B99B
        STA    >$AD82                      ; $B99D
        STA    >$AE02                      ; $B9A0
        JSR    >wait_monitor_tick                   ; $B9A3
        LDX    #$B976                      ; $B9A6
        LDY    #$77DA                      ; $B9A9
        JMP    >reset_cached_glyph         ; $B9AD
        FCB     $39 ; $B9B0

sub_B9B1:
        LDB    <<$1,U                      ; $B9B1
        LSRB                               ; $B9B3
        BITB   #$40                        ; $B9B4
        BEQ    loc_B9B9                    ; $B9B6
        COMB                               ; $B9B8

loc_B9B9:
        ANDB   #$3F                        ; $B9B9
        ADDB   #$84                        ; $B9BB
        CMPA   #$01                        ; $B9BD
        BEQ    loc_B9C3                    ; $B9BF
        SUBB   #$34                        ; $B9C1

loc_B9C3:
        JMP    >loc_B91B                   ; $B9C3
        FCB     $12,$12,$12 ; $B9C6

loc_B9C9:
        LDD    ,X                          ; $B9C9
        STD    >$898C                      ; $B9CB
        LDD    <<$2,X                      ; $B9CE
        STD    >$898E                      ; $B9D0
        LDA    <<$4,X                      ; $B9D3
        STA    >$8990                      ; $B9D5
        CLR    <<$4,X                      ; $B9D8
        RTS                                ; $B9DA
        FCB     $8C,$39 ; $B9DB

; Detect key 1 for redefinition, then scan gameplay actions and Space.
; A start action restores the normal scanner call before discarding cold assets.
title_keys:
        JSR    >scan_key_matrix            ; $B9DD
        CMPA   #$01                        ; $B9E0
        LBEQ   redefine_keys               ; $B9E2
        JSR    >sub_A6BF                   ; $B9E6
        LDA    <$07                        ; $B9E9
        BITA   #$20                        ; $B9EB
        BEQ    loc_B9F8                    ; $B9ED
        LDX    #scan_play_keys                      ; $B9EF
        STX    >title_input_target                      ; $B9F2
        JMP    >restore_title_byline       ; $B9F5

loc_B9F8:
        RTS                                ; $B9F8

; Walk the two halves of each PIA keyboard row under an interrupt mask.
; Return the glyph index or no-key result and restore the selection.
scan_key_matrix:
        ORCC   #$50                        ; $B9F9
        PSHS   X                           ; $B9FB
        LDX    #$BA2F                      ; $B9FD
        LDB    #$FE                        ; $BA00

loc_BA02:
        STB    <$28                        ; $BA02
        STB    >PIA_PORT_A                 ; $BA04
        LDA    #$0F                        ; $BA07

loc_BA09:
        STA    <$2A                        ; $BA09
        STA    >PIA_PORT_B                 ; $BA0B
        LDA    #$10                        ; $BA0E

loc_BA10:
        BITA   >PIA_PORT_B                 ; $BA10
        BEQ    loc_BA26                    ; $BA13
        LEAX   <<$1,X                      ; $BA15
        ASLA                               ; $BA17
        BNE    loc_BA10                    ; $BA18
        LDA    <$2A                        ; $BA1A
        SUBA   #$08                        ; $BA1C
        BPL    loc_BA09                    ; $BA1E
        ASLB                               ; $BA20
        INCB                               ; $BA21
        BCS    loc_BA02                    ; $BA22
        BRA    loc_BA28                    ; $BA24

loc_BA26:
        STA    <$29                        ; $BA26

loc_BA28:
        JSR    >loc_6FA9                   ; $BA28
        LDA    ,X                          ; $BA2B
        PULS   X,PC                        ; $BA2D
        FCB     $FF,$21,$FF,$FF,$FF,$FF,$36,$3A,$FF,$2A,$FF,$FF ; $BA2F
        FCB     $FF,$33,$35,$39,$26,$29,$27,$FF,$FF,$34,$3F,$31 ; $BA3B
        FCB     $3E,$28,$25,$FF,$FF,$FF,$32,$43,$3C,$41,$FF,$24 ; $BA47
        FCB     $FF,$FF,$2D,$30,$2F,$3B,$FF,$01,$FF,$37,$2E,$38 ; $BA53
        FCB     $40,$2B,$FF,$02,$46,$FF,$42,$FF,$2C,$3D,$FF,$FF ; $BA5F
        FCB     $FF,$FF,$44,$FF,$00 ; $BA6B

loc_BA70:
        BSR    wait_key_release                    ; $BA70

loc_BA72:
        JSR    >sub_A696                   ; $BA72
        CMPA   #$02                        ; $BA75
        LBEQ   return_to_cold_title                    ; $BA77
        CMPA   #$03                        ; $BA7B
        BCS    loc_BA72                    ; $BA7D
        CMPA   #$FF                        ; $BA7F
        BEQ    loc_BA70                    ; $BA81
        JMP    >loc_68B1                   ; $BA83

wait_key_release:
        JSR    >sub_5021                   ; $BA86
        TSTA                               ; $BA89
        BNE    wait_key_release                    ; $BA8A
        RTS                                ; $BA8C
        FCB     $FF,$44,$FF,$00,$00,$00 ; $BA8D

loc_BA93:
        LDA    #$01                        ; $BA93
        STA    <$76                        ; $BA95
        LDA    <$42                        ; $BA97
        CMPA   #$01                        ; $BA99
        LBEQ   loc_8ED4                    ; $BA9B
        LDB    #$03                        ; $BA9F
        MUL                                ; $BAA1
        STB    <$1C                        ; $BAA2
        LDA    #$20                        ; $BAA4
        SUBA   <$1C                        ; $BAA6
        STA    <$1C                        ; $BAA8
        LDA    #$0A                        ; $BAAA
        SUBA   <$42                        ; $BAAC
        ADDA   <$2E                        ; $BAAE
        CMPA   <$1C                        ; $BAB0
        BLS    loc_BAB6                    ; $BAB2
        LDA    <$1C                        ; $BAB4

loc_BAB6:
        PSHS   A                           ; $BAB6
        LDA    <$42                        ; $BAB8
        PSHS   A                           ; $BABA

loc_BABC:
        LDA    <$05                        ; $BABC
        ADDA   #$07                        ; $BABE
        ANDA   #$0F                        ; $BAC0
        STA    <$1B                        ; $BAC2
        LDB    #$0A                        ; $BAC4
        MUL                                ; $BAC6
        LDU    #$7732                      ; $BAC7
        LEAU   D,U                         ; $BACA
        LDA    <$05                        ; $BACC
        ANDA   #$0F                        ; $BACE
        CMPA   #$09                        ; $BAD0
        BCS    loc_BAD6                    ; $BAD2
        LEAU   <<$4,U                      ; $BAD4

loc_BAD6:
        LDA    <<$1,S                      ; $BAD6
        LSRA                               ; $BAD8
        LSRA                               ; $BAD9
        LSRA                               ; $BADA
        LEAU   A,U                         ; $BADB
        PSHS   A                           ; $BADD
        LDA    <<$2,S                      ; $BADF
        ANDA   #$07                        ; $BAE1
        ASLA                               ; $BAE3
        ASLA                               ; $BAE4
        ASLA                               ; $BAE5
        LDX    #$BB30                      ; $BAE6
        LEAX   A,X                         ; $BAE9
        CLRA                               ; $BAEB
        PSHS   A                           ; $BAEC

loc_BAEE:
        LDA    ,S                          ; $BAEE
        LDB    #$04                        ; $BAF0
        CMPA   #$04                        ; $BAF2
        BNE    loc_BAFA                    ; $BAF4
        LDA    #$03                        ; $BAF6
        BRA    loc_BAFD                    ; $BAF8

loc_BAFA:
        BCS    loc_BAFD                    ; $BAFA
        CLRA                               ; $BAFC

loc_BAFD:
        ASLA                               ; $BAFD
        LDD    A,X                         ; $BAFE
        ANDA   ,U                          ; $BB00
        ANDB   <<$1,U                      ; $BB02
        STD    ,U                          ; $BB04
        INC    <$1B                        ; $BB06
        LDA    <$1B                        ; $BB08
        CMPA   #$10                        ; $BB0A
        BNE    loc_BB17                    ; $BB0C
        LDU    #$7736                      ; $BB0E
        LDA    <<$1,S                      ; $BB11
        LEAU   A,U                         ; $BB13
        BRA    loc_BB19                    ; $BB15

loc_BB17:
        LEAU   <<$A,U                      ; $BB17

loc_BB19:
        INC    ,S                          ; $BB19
        LDA    ,S                          ; $BB1B
        CMPA   #$08                        ; $BB1D
        BCS    loc_BAEE                    ; $BB1F
        LEAS   <<$2,S                      ; $BB21
        LDA    <<$1,S                      ; $BB23
        ADDA   #$03                        ; $BB25
        STA    <<$1,S                      ; $BB27
        DEC    ,S                          ; $BB29
        BNE    loc_BABC                    ; $BB2B
        LEAS   <<$2,S                      ; $BB2D
        RTS                                ; $BB2F
        FCB     $3F,$FF,$BF,$FF,$9F,$FF,$1F,$FF,$9F,$FF,$DF,$FF ; $BB30
        FCB     $CF,$FF,$8F,$FF,$CF,$FF,$EF,$FF,$E7,$FF,$C7,$FF ; $BB3C
        FCB     $E7,$FF,$F7,$FF,$F3,$FF,$E3,$FF,$F3,$FF,$FB,$FF ; $BB48
        FCB     $F9,$FF,$F1,$FF,$F9,$FF,$FD,$FF,$FC,$FF,$F8,$FF ; $BB54
        FCB     $FC,$FF,$FE,$FF,$FE,$7F,$FC,$7F,$FE,$7F,$FF,$7F ; $BB60
        FCB     $FF,$3F,$FE,$3F,$C6,$05,$A6,$80,$A7,$A0,$5A,$26 ; $BB6C
        FCB     $F9,$39,$FF,$FF,$FF,$FF,$CF,$EF,$E7,$C7,$C7,$CF ; $BB78
        FCB     $CF,$CF,$FF,$FF,$FF,$FF ; $BB84

loc_BB8A:
        JSR    >sub_B359                   ; $BB8A
        JMP    >clear_screen               ; $BB8D

; Match the normal monitor's FIRQ latch cycle while its video scan is disabled.
; With zero rows MON 3.0a skips the scan path that normally clears the latch.
begin_display_transition:
        CLR    >MON_LINES
transition_tick:
        PSHS   D,CC
        BSR    rearm_transition_firq
        LDA    >MON_TOCKS
        ANDCC  #$BF
transition_tick_wait:
        CMPA   >MON_TOCKS
        BEQ    transition_tick_wait
        BSR    rearm_transition_firq
        PULS   D,CC,PC
rearm_transition_firq:
        LDD    #$363E
        STA    >$E603
        STB    >$E603
        RTS
        ZMB    $BBAF-*
; Both paths measured 1811 cycles from $9F1B to $6B14 in the MON 3.0a replay.
; The shared path counts the completed marker transfer towards the delay.
; Preserve return flags from sub_56C8 through the one-shot stub at $5AF3.
sync_sprite_commit:
        ; Z still reports $56CA on no change. A completed marker upload
        ; returns NZ from STD $BE38 ($7F7F or $2020). BRA/JSR/JMP keep CC.
        ; Only the latter has just waited and restored PIA B and A.
        BNE    shared_marker_tick
        JSR    >sub_9F0F
        LDB    #254
        BRA    sprite_commit_window
shared_marker_tick:
        LDB    #205
sprite_commit_window:
        NOP
        DECB
        BNE    sprite_commit_window
        JMP    >finish_window

; During menu construction, start each group of eight glyphs just after
; the monitor tick. The borrowed screen cell is restored between groups.
install_high_score_overlay EQU draw_key_menu_rules
menu_font_upload:
        BITA   #$07
        BNE    menu_font_transfer
        JSR    >transition_tick
menu_font_transfer:
        JMP    >loc_7FBA
arm_fall_commit:
        LDB    #sprite_commit_stub-$5A00
        STB    >sprite_commit_call+2
        JMP    >loc_57FB

        ZMB    $BBF1-*

CODEPTR:
        FCB     $00,$00 ; $BBF1

DATAPTR:
        FCB     $00,$00 ; $BBF3

TERR0:
        FCB     $00,$00 ; $BBF5

TERR1:
        FCB     $00,$00 ; $BBF7

VEL:
        FCB     $00 ; $BBF9

FRAC:
        FCB     $00 ; $BBFA

OLDFACE:
        FCB     $00 ; $BBFB

ROWPHASE:
        FCB     $00 ; $BBFC

ROWCOUNT:
        FCB     $00 ; $BBFD

ESLOT:
        FCB     $00,$00 ; $BBFE

; The title records encode sequential glyph runs as a high-bit count
; followed by the first character. Zero ends a row, and a zero address
; ends the screen. The font that follows remains at its original address.
copy_title_sequence:
        ANDA   #$7F
        TFR    A,B
        LDA    ,Y+
title_sequence_character:
        STA    ,X+
        INCA
        DECB
        BNE    title_sequence_character
        JMP    >copy_title_text

title_screen_runs:
        FDB    $BEAA
        FCB    $8C,$21,0
        FDB    $BEC3
        FCB    $84,$2D,$2E,$2E,$31,$32,$2E,$33,$2E,$83,$34,$30,$37,$38,$2E,$39,$3A,$2E,$2E,$3B,$2E,$2E,$3C,0
        FDB    $BEE3
        FCB    $8A,$3D,$83,$41,$88,$47,$42,$84,$4F,0
        FDB    $BF68
        FCB    $88,$53,$20,$87,$5B,0
        FDB    0

; Align the erase and paint for an actor that passed projection.
; X is scratch here. A and B still describe the selected glyphs.
arm_alien_commit:
        TST    >MON_LINES
        BEQ    alien_commit_ready
        LDX    #sprite_commit_stub
        STX    >sprite_commit_call+1
alien_commit_ready:
        RTS
queue_lander_aligned:
        BSR    arm_alien_commit
        JMP    >loc_7F8B
queue_primary_actor_aligned:
        BSR    arm_alien_commit
        JMP    >sub_557B
        ZMB    $BC5C-*
        FCB    $C3,$83,$B3,$83
        FCB     $FF,$F1,$E3,$C3,$93,$F3,$FF,$FF,$83,$B3,$F3,$E7 ; $BC60
        FCB     $DF,$BF,$83,$FF,$DB,$83,$F3,$C3,$F3,$83,$FF,$F9 ; $BC6C
        FCB     $E3,$D3,$B3,$83,$F3,$FF,$DB,$83,$9F,$83,$FB,$83 ; $BC78
        FCB     $FF,$DB,$83,$9F,$83,$9B,$83,$FF,$DD,$83,$F3,$E7 ; $BC84
        FCB     $CF,$9F,$FF,$DB,$83,$9B,$C7,$9B,$83,$FF,$DB,$83 ; $BC90
        FCB     $9B,$83,$FB,$83,$FF,$D9,$83,$B3,$83,$B3,$FF,$DB ; $BC9C
        FCB     $83,$B3,$83,$B3,$83,$FF,$C3,$83,$9F,$83,$FF,$C3 ; $BCA8
        FCB     $87,$B3,$87,$FF,$DB,$83,$9F,$87,$9F,$83,$FF,$D9 ; $BCB4
        FCB     $83,$9F,$87,$9F,$FF,$DB,$83,$9F,$93,$9B,$83,$FF ; $BCC0
        FCB     $99,$9B,$83,$9B,$FF,$81,$9F,$FF,$87,$F3,$B3,$83 ; $BCCC
        FCB     $FF,$FF,$BB,$B7,$AF,$8F,$AF,$B7,$BB,$FF,$83,$9F ; $BCD8
        FCB     $83,$FF,$C9,$01,$29,$39,$FF,$C1,$83,$9B,$FF,$C3 ; $BCE4
        FCB     $83,$9B,$83,$FF,$D9,$83,$9B,$83,$9F,$FF,$C7,$83 ; $BCF0
        FCB     $9B,$93,$83,$F7,$DD,$83,$9B,$83,$97,$9B,$FF,$DB ; $BCFC
        FCB     $83,$9F,$83,$F3,$83,$FF,$C1,$81,$E7,$FF,$83,$9B ; $BD08
        FCB     $83,$FF,$87,$BB,$D7,$EF,$FF,$83,$95,$EB,$FF,$BD ; $BD14
        FCB     $BB,$D7,$EF,$D7,$BB,$FF,$B1,$BB,$D7,$EF,$FF,$FB ; $BD20
        FCB     $83,$F7,$EF,$DF,$BF,$83,$FF ; $BD2C

draw_platform_marker:
; Upper platform-render entry. Earlier native patches moved part of its
; work to the reclaimed lower routine. Monitor loading uses its own stack.
        LDA    >$684B                      ; $BD33
        BNE    loc_BD39                    ; $BD36
        INCA                               ; $BD38

loc_BD39:
        PSHS   A                           ; $BD39
        CMPA   #$02                        ; $BD3B
        BCS    platform_draw_rows                    ; $BD3D
        TFR    X,D                         ; $BD3F
        ANDB   #$1F                        ; $BD41
        ADDB   ,S                          ; $BD43
        SUBB   #$1F                       ; excess beyond the right edge
        BLS    platform_draw_rows
        NEGB
        LEAX   B,X

platform_draw_rows:
        JMP    >draw_platform_rows

commit_key_bindings EQU assign_commit
wave_test_mode EQU $508D
resident_wait_release:
        JSR    >wait_monitor_tick
        JSR    >resident_scan_key_matrix
        TSTA
        BNE    resident_wait_release
wave_test_done:
        RTS

; Gameplay-only test shortcut. The normal wave transition unwinds this call.
scan_with_wave_test:
        JSR    >sub_86D4
        BCC    wave_test_done
        BSR    resident_wait_release
        INC    <wave_test_mode
        JMP    >loc_6C38

        IFNE    *-$BD65
        ERROR   image_size_mismatch
        ENDC
