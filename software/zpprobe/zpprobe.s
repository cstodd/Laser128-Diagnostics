; ZPPROBE 5: all of ZPPROBE 2's and 3's lines in one screen, 50 runs each (ZPPROBE 4 is ZPHUNT). WT = frames
; waited between the write and the read-back (as in ZPPROBE 2). FIRST = first bad offset of the first failed run.
; History: ZPPROBE 2 (owner, Sharp chip in U8) failed about 1 run in 20-30, always on one
; line: page 0 written with zero page,X at 3.6 MHz right after exercising the language card; the read-back found
; the page's old contents. This version runs each line NRUNS (50) times, pre-fills the page with the complement of
; the pattern (at 1 MHz) so every write that doesn't land shows, and re-reads the first bad byte at 1 MHz:
; W = still wrong (the write didn't land), R = right on re-read (the read was wrong).
; Each line changes one thing from the failing case. Language card before the write (LC column):
;   - nothing; Y fill and check $D000-$FFFF (as ZPPROBE 2); R only read $D000-$FFFF; S only switch it
;   (two reads of $C083, then $C082).
; Runs at $A000 (loader in build.py). Screen and frame routines come from ../ramdiag/ramdiag.s via build.py.
; No zero page and no stack are used between setting the speed and reading back.

START:  SEI
        CLD
        LDX #$FF
        TXS
        STA $C000          ; 80STORE, RAMRD, RAMWRT, ALTZP off
        STA $C002
        STA $C004
        STA $C008
        STA $C00C
        STA $C00E
        LDA $C082
        LDA $03F3          ; spoil the power-up byte: Ctrl-Reset reboots
        EOR #$5A
        STA $03F4
AGAIN:  JSR HOME
        JSR PRINTI
        .aschi "ZPPROBE 5 (128EX): EACH LINE 50 RUNS"
        .byte $8D
        .aschi "FL: RUNS THAT FAILED. LC: LANGUAGE CARD"
        .byte $8D
        .aschi "1ST: Y FILL R READ S SWITCH. WT: WAIT"
        .byte $8D
        .aschi "W: WRITE LOST  R: READ WRONG (RE-READ)"
        .byte $8D,$8D
        .aschi "PG MODE MHZ SD LC WT FL  ERRS FRST RD"
        .byte $8D,0
        STZ TI
NEXTT:  LDA TI
        CMP #NTEST
        BCS DONE
        JSR LINE
        JSR PRLINE
        INC TI
        BRA NEXTT
DONE:   JSR PRINTI
        .byte $8D
        .aschi "ANY KEY: AGAIN  CTRL-RESET: QUIT"
        .byte $8D,0
WAITK:  JSR GETKEY
        JMP AGAIN

; one line: NRUNS probes; count failed runs and errors; keep the first failure's details
LINE:   STZ FAILS
        STZ TOTAL
        STZ TOTAL+1
        STZ GOT
        LDA NRUNS
        STA RUNS
LN1:    JSR PROBE
        LDA CNT
        ORA CNT+1
        BEQ LN3
        INC FAILS
        LDA TOTAL
        CLC
        ADC CNT
        STA TOTAL
        LDA TOTAL+1
        ADC CNT+1
        STA TOTAL+1
        BCC LN2
        LDA #$FF
        STA TOTAL
        STA TOTAL+1
LN2:    LDA GOT
        BNE LN3
        INC GOT
        LDA FIRSTO
        STA GFIRST
        LDA LASTO
        STA GLAST
        LDA FREAD
        STA GREAD
        LDA VERD
        STA GVERD
LN3:    DEC RUNS
        BNE LN1
        RTS

; one probe of test TI
PROBE:  LDX TI
        LDA TPAGE,X
        STA PG
        STA W0+2
        STA W1+2
        STA R1+2
        STA RR+2
        LDA TMODE,X
        STA MODE
        LDA TSEED,X
        STA SEED
        LDA TLC,X
        STA LCF
        LDA TDELAY,X
        STA DLY
        STZ CNT
        STZ CNT+1
        STZ FOUND
        STZ $C074          ; pre-fill with the complement, at 1 MHz
        LDX #0
PF1:    TXA
        EOR PG
        EOR SEED
        EOR #$FF
W0:     STA $0100,X
        INX
        BNE PF1
        LDX TI
        LDA TSPEED,X
        STA $C074
        LDA LCF            ; the language card, first
        BEQ PNOLC
        CMP #3
        BNE PL0
        LDA $C083          ; S: switch only
        LDA $C083
        LDA $C082
        BRA PNOLC
PL0:    CMP #2
        BNE PLY
        LDA $C080          ; R: read $D000-$FFFF (RAM, bank 2), no writes
        LDY #$D0
PLR1:   STY LR1+2
        LDX #0
LR1:    LDA $D000,X
        INX
        BNE LR1
        INY
        BNE PLR1
        LDA $C082
        BRA PNOLC
PLY:    LDA $C083          ; Y: fill and check $D000-$FFFF (bank 2)
        LDA $C083
        LDY #$D0
PLC1:   STY LC1+2
        STY LC2+2
        LDX #0
PLC2:   TXA
LC1:    STA $D000,X
LC2:    CMP $D000,X
        INX
        BNE PLC2
        INY
        BNE PLC1
        LDA $C082
PNOLC:  LDA MODE
        BNE PZW
        LDX #0             ; write, absolute,X
PW1:    TXA
        EOR PG
        EOR SEED
W1:     STA $0100,X
        INX
        BNE PW1
        BRA PDLY
PZW:    LDX #0             ; write, zero page,X (page 0 only)
PZ1:    TXA
        EOR SEED
        STA $00,X
        INX
        BNE PZ1
PDLY:   LDY DLY            ; wait DLY frames on the VBL flag (registers and I/O only)
        BEQ PREAD
DL1:    LDX #0
DL2:    BIT $C019
        BMI DL3
        INX
        BNE DL2
DL3:    LDX #0
DL4:    BIT $C019
        BPL DL5
        INX
        BNE DL4
DL5:    DEY
        BNE DL1
PREAD:  LDX #0
PR1:    TXA
        EOR PG
        EOR SEED
        STA TEXP
        LDA MODE
        BNE PR2
R1:     LDA $0100,X
        BRA PR3
PR2:    LDA $00,X
PR3:    CMP TEXP
        BEQ PR4
        INC CNT
        BNE PR5
        INC CNT+1
PR5:    STX LASTO
        LDY FOUND
        BNE PR4
        STX FIRSTO
        STA FREAD
        LDY TEXP
        STY FEXP
        INC FOUND
PR4:    INX
        BNE PR1
        STZ $C074          ; 1 MHz
        LDA FOUND          ; re-read the first bad byte at 1 MHz
        BEQ PRX
        LDA FIRSTO
        STA RR+1
RR:     LDA $0100
        LDX #$D7           ; "W": still wrong
        CMP FEXP
        BNE PRV
        LDX #$D2           ; "R": right now
PRV:    STX VERD
PRX:    RTS

; "00 ZP,X 3.6 5A Y  7  1234 $CE-$FF 31 W"
PRLINE: LDA PG
        JSR PRBYTE
        LDA MODE
        BNE PL1
        JSR PRINTI
        .aschi " ABS "
        .byte 0
        BRA PL2
PL1:    JSR PRINTI
        .aschi " ZP,X"
        .byte 0
PL2:    LDX TI
        LDA TSPEED,X
        BNE PL3
        JSR PRINTI
        .aschi " 1  "
        .byte 0
        BRA PL4
PL3:    CMP #$80
        BNE PL3A
        JSR PRINTI
        .aschi " 2.3"
        .byte 0
        BRA PL4
PL3A:   JSR PRINTI
        .aschi " 3.6"
        .byte 0
PL4:    JSR PRINTI
        .aschi " "
        .byte 0
        LDA SEED
        JSR PRBYTE
        JSR PRINTI
        .aschi " "
        .byte 0
        LDX LCF
        LDA LCCH,X
        JSR COUT
        LDA DLY
        STA NUM
        STZ NUM+1
        JSR PRINTI
        .aschi " "
        .byte 0
        LDA DLY
        CMP #10
        BCS PL3B
        JSR PRINTI
        .aschi " "
        .byte 0
PL3B:   STZ PADF
        JSR PRDEC
        LDA FAILS
        STA NUM
        STZ NUM+1
        JSR PRINTI
        .aschi " "
        .byte 0
        LDA FAILS
        CMP #10
        BCS PL4A
        JSR PRINTI
        .aschi " "
        .byte 0
PL4A:   STZ PADF
        JSR PRDEC
        LDA TOTAL
        STA NUM
        LDA TOTAL+1
        STA NUM+1
        LDA #1
        STA PADF
        JSR PRINTI
        .aschi " "
        .byte 0
        JSR PRDEC
        LDA GOT
        BEQ PL5
        JSR PRINTI
        .aschi " $"
        .byte 0
        LDA GFIRST
        JSR PRBYTE
        JSR PRINTI
        .aschi " "
        .byte 0
        LDA GREAD
        JSR PRBYTE
        JSR PRINTI
        .aschi " "
        .byte 0
        LDA GVERD
        JSR COUT
PL5:    JMP CROUT

; the lines: page, mode (0 absolute,X, 1 zero page,X), speed ($C074), seed, language card first
; (0 - 1 Y 2 R 3 S), wait before the read-back (frames)
NTEST = 16
TPAGE:  .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$03,$40,$40,$00
TMODE:  .byte 1,0,1,0,1,1,1,1,1,1,1,0,0,0,0,0
TSPEED: .byte $C0,$C0,$C0,$C0,$00,$80,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$00
TSEED:  .byte $5A,$5A,$5A,$5A,$5A,$5A,$A5,$5B,$5A,$5A,$5A,$A5,$5A,$5A,$5A,$A5
TLC:    .byte 1,1,0,0,1,1,1,1,2,3,1,0,1,1,0,0
TDELAY: .byte 0,0,0,0,0,0,0,0,0,0,10,10,0,0,10,0
LCCH:   .aschi "-YRS"

NRUNS:  .byte 50
TI:     .byte 0
PG:     .byte 0
MODE:   .byte 0
SEED:   .byte 0
LCF:    .byte 0
DLY:    .byte 0
RUNS:   .byte 0
FAILS:  .byte 0
TOTAL:  .byte 0,0
GOT:    .byte 0
GFIRST: .byte 0
GLAST:  .byte 0
GREAD:  .byte 0
GVERD:  .byte 0
CNT:    .byte 0,0
FOUND:  .byte 0
FIRSTO: .byte 0
LASTO:  .byte 0
FREAD:  .byte 0
FEXP:   .byte 0
VERD:   .byte 0
TEXP:   .byte 0
CROW:   .byte 0
CCOL:   .byte 0
