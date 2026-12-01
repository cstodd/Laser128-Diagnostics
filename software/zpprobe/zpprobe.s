; ZPPROBE: for the 128EX. Writes a pattern to one page and reads it back, for page 0 and two control pages,
; at 1 and 3.6 MHz, reading back at once or after 1 or 10 video frames, and (page 0) with absolute,X or
; zero page,X addressing. Asks: is zero page special at 3.6 MHz, and does the memory lose its contents?
; The screen routines (HOME, COUT, PRINTI, PRDEC, GETKEY ...) are taken from ../ramdiag/ramdiag.s by build.py.
; Runs at $2000 (a ProDOS system file); uses zero page only while printing, never while a page is probed.

        .org $2000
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
        LDA $C082          ; ROM in the language card (not used, but a known state)
        LDA $03F3          ; spoil the power-up byte: Ctrl-Reset reboots
        EOR #$5A
        STA $03F4
AGAIN:  JSR HOME
        JSR PRINTI
        .aschi "ZPPROBE (128EX)  PATTERN WRITE/READ"
        .byte $8D
        .aschi "DELAY IN VIDEO FRAMES (1/60 S)"
        .byte $8D,$8D
        .aschi "PAGE MODE  MHZ DELAY ERRS FIRST-LAST RD"
        .byte $8D,0
        STZ TI
NEXTT:  LDA TI
        CMP #NTEST
        BCS DONE
        JSR PROBE
        JSR PRLINE
        INC TI
        BRA NEXTT
DONE:   JSR PRINTI
        .byte $8D
        .aschi "ANY KEY: AGAIN  CTRL-RESET: QUIT"
        .byte $8D,0
WAITK:  JSR GETKEY
        JMP AGAIN

; one probe: test TI. No zero page and no stack used between the speed change and the read-back.
PROBE:  LDX TI
        LDA TPAGE,X
        STA PG
        STA W1+2
        STA R1+2
        LDA TMODE,X
        STA MODE
        LDA TDELAY,X
        STA DLY
        LDA TSPEED,X
        STA $C074
        STZ CNT
        STZ CNT+1
        STZ FOUND
        LDA MODE
        BNE PZW
        LDX #0             ; write, absolute,X
PW1:    TXA
        EOR PG
        EOR #$A5
W1:     STA $0100,X
        INX
        BNE PW1
        BRA PDLY
PZW:    LDX #0             ; write, zero page,X (page 0 only)
PZ1:    TXA
        EOR #$A5
        STA $00,X
        INX
        BNE PZ1
PDLY:   LDY DLY            ; wait DLY frames on the VBL flag (registers and I/O only)
        BEQ PREAD
DL1:    LDX #0
DL2:    BIT $C019          ; wait for bit 7 high, with a timeout
        BMI DL3
        INX
        BNE DL2
DL3:    LDX #0
DL4:    BIT $C019          ; then for the falling edge
        BPL DL5
        INX
        BNE DL4
DL5:    DEY
        BNE DL1
PREAD:  LDX #0
PR1:    TXA
        EOR PG
        EOR #$A5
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
        INC FOUND
PR4:    INX
        BNE PR1
        STZ $C074          ; back to 1 MHz
        RTS

; "$00 ABS  3.6    10   140 $74-$FF    00"
PRLINE: JSR PRINTI
        .aschi "$"
        .byte 0
        LDA PG
        JSR PRBYTE
        LDA MODE
        BNE PL1
        JSR PRINTI
        .aschi "  ABS  "
        .byte 0
        BRA PL2
PL1:    JSR PRINTI
        .aschi "  ZP,X "
        .byte 0
PL2:    LDX TI
        LDA TSPEED,X
        BNE PL3
        JSR PRINTI
        .aschi "1  "
        .byte 0
        BRA PL4
PL3:    JSR PRINTI
        .aschi "3.6"
        .byte 0
PL4:    LDA DLY
        STA NUM
        STZ NUM+1
        LDA #1
        STA PADF
        JSR PRINTI
        .aschi " "
        .byte 0
        JSR PRDEC
        LDA CNT
        STA NUM
        LDA CNT+1
        STA NUM+1
        JSR PRDEC
        LDA FOUND
        BEQ PL5
        JSR PRINTI
        .aschi " $"
        .byte 0
        LDA FIRSTO
        JSR PRBYTE
        JSR PRINTI
        .aschi "-$"
        .byte 0
        LDA LASTO
        JSR PRBYTE
        JSR PRINTI
        .aschi "    "
        .byte 0
        LDA FREAD
        JSR PRBYTE
PL5:    JMP CROUT

; the probes: page, mode (0 absolute,X, 1 zero page,X), speed ($C074), delay (frames)
NTEST = 10
TPAGE:  .byte $00,$00,$00,$00,$00,$00,$03,$03,$40,$40
TMODE:  .byte 0,0,0,0,1,1,0,0,0,0
TSPEED: .byte $00,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0
TDELAY: .byte 0,0,1,10,0,10,0,10,0,10

TI:     .byte 0
PG:     .byte 0
MODE:   .byte 0
DLY:    .byte 0
CNT:    .byte 0,0
FOUND:  .byte 0
FIRSTO: .byte 0
LASTO:  .byte 0
FREAD:  .byte 0
TEXP:   .byte 0
CROW:   .byte 0
CCOL:   .byte 0
