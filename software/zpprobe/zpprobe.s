; ZPPROBE 2: for the 128EX. Writes a pattern (offset ^ page ^ seed) to one page and reads it back, to find out
; why RAMDIAG's zero-page test read whole bytes as $00 from $0074 up at 3.6 MHz with a Sharp chip in U8, while
; ZPPROBE 1 (code at $2000, seed $A5) saw nothing. This version runs from $A000 like RAMDIAG's slot B, uses
; RAMDIAG's seeds ($5A, $5B), can exercise the main language card first (as RAMDIAG does just before zero page),
; and checks whether a write to $0074 changes the CPU speed (does $0074 reach the speed register $C074?).
; The screen routines (HOME, COUT, PRINTI, PRDEC, GETKEY, FRAME ...) come from ../ramdiag/ramdiag.s via build.py.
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
        .aschi "ZPPROBE 2 (128EX), CODE AT $A000"
        .byte $8D
        .aschi "WT: WAIT IN FRAMES. LC: LANG. CARD 1ST"
        .byte $8D,$8D
        .aschi "PG MODE MHZ SD WT LC ERRS FIRST-LAST RD"
        .byte $8D,0
        STZ TI
NEXTT:  LDA TI
        CMP #NTEST
        BCS SPDCHK
        JSR PROBE
        JSR PRLINE
        INC TI
        BRA NEXTT

; Does a write to $0074 reach the speed register? Frame counts at 3.6 MHz: as set, after $0074 = $2E (that
; value in $C074 would mean 1 MHz), and after $0074 = $FF.
SPDCHK: JSR PRINTI
        .byte $8D
        .aschi "FRAME AT 3.6 MHZ, THEN AFTER WRITING"
        .byte $8D
        .aschi "$0074=2E AND $0074=FF:"
        .byte 0
        LDA #$C0
        STA $C074
        JSR FRAME
        JSR PRF
        LDA #$C0
        STA $C074
        LDA #$2E
        STA $0074
        JSR FRAME
        JSR PRF
        LDA #$C0
        STA $C074
        LDA #$FF
        STA $0074
        JSR FRAME
        JSR PRF
        STZ $C074
        JSR PRINTI
        .byte $8D,$8D
        .aschi "ANY KEY: AGAIN  CTRL-RESET: QUIT"
        .byte $8D,0
WAITK:  JSR GETKEY
        JMP AGAIN

PRF:    STZ $C074          ; print the count in NUM at 1 MHz
        LDA #1
        STA PADF
        JMP PRDEC

; one probe: test TI
PROBE:  LDX TI
        LDA TPAGE,X
        STA PG
        STA W1+2
        STA R1+2
        LDA TMODE,X
        STA MODE
        LDA TDELAY,X
        STA DLY
        LDA TSEED,X
        STA SEED
        LDA TLC,X
        STA LCF
        LDA TSPEED,X
        STA $C074
        STZ CNT
        STZ CNT+1
        STZ FOUND
        LDA LCF
        BEQ PNOLC
        LDA $C083          ; exercise the main language card: fill and read $D000-$FFFF (bank 2)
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
        INC FOUND
PR4:    INX
        BNE PR1
        STZ $C074          ; back to 1 MHz
        RTS

; "00 ABS  3.6 5A 10 Y   139 $74-$FF 00"
PRLINE: LDA PG
        JSR PRBYTE
        LDA MODE
        BNE PL1
        JSR PRINTI
        .aschi " ABS  "
        .byte 0
        BRA PL2
PL1:    JSR PRINTI
        .aschi " ZP,X "
        .byte 0
PL2:    LDX TI
        LDA TSPEED,X
        BNE PL3
        JSR PRINTI
        .aschi "1   "
        .byte 0
        BRA PL4
PL3:    JSR PRINTI
        .aschi "3.6 "
        .byte 0
PL4:    LDA SEED
        JSR PRBYTE
        LDA DLY
        STA NUM
        STZ NUM+1
        STZ PADF
        JSR PRINTI
        .aschi " "
        .byte 0
        LDA DLY
        CMP #10
        BCS PL4A
        JSR PRINTI
        .aschi " "
        .byte 0
PL4A:   JSR PRDEC
        LDA LCF
        BEQ PL4B
        JSR PRINTI
        .aschi " Y "
        .byte 0
        BRA PL4C
PL4B:   JSR PRINTI
        .aschi " - "
        .byte 0
PL4C:   LDA CNT
        STA NUM
        LDA CNT+1
        STA NUM+1
        LDA #1
        STA PADF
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
        .aschi " "
        .byte 0
        LDA FREAD
        JSR PRBYTE
PL5:    JMP CROUT

; the probes: page, mode (0 absolute,X, 1 zero page,X), speed ($C074), seed, delay (frames), language card first
NTEST = 11
TPAGE:  .byte $00,$00,$00,$00,$00,$00,$00,$00,$03,$40,$40
TMODE:  .byte 0,0,0,0,0,0,1,1,0,0,0
TSPEED: .byte $00,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0,$C0
TSEED:  .byte $A5,$A5,$5A,$5B,$5A,$5A,$5A,$5A,$5A,$5A,$5A
TDELAY: .byte 0,0,0,0,10,0,0,0,0,0,10
TLC:    .byte 0,0,0,0,0,1,0,1,0,0,0

TI:     .byte 0
PG:     .byte 0
MODE:   .byte 0
DLY:    .byte 0
SEED:   .byte 0
LCF:    .byte 0
CNT:    .byte 0,0
FOUND:  .byte 0
FIRSTO: .byte 0
LASTO:  .byte 0
FREAD:  .byte 0
TEXP:   .byte 0
CROW:   .byte 0
CCOL:   .byte 0
