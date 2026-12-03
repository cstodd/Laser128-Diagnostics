; VIDTEST: the Laser 128 display (docs/keyboard-video-design.md).
; A sequence of test screens that advances by itself (about 4 s each; any key holds a screen, any key again goes
; on), then a sweep of all display memory (text and hi-res, pages 1 and 2, main and aux) that the CPU reads back,
; then a results screen; then again. Writes the screen itself and calls no ROM routine. Runs at $6000 (the hi-res
; pages are $2000-$5FFF). 80STORE stays off throughout, so PAGE2 always means display page 2 and aux memory is
; reached with RAMWRT (writes) and RAMRD (reads, from a routine copied to page 1: AUXCMP).
; build.py adds: RAMDIAG's screen routines, the mode setters (M_...), the screen images, line and row tables,
; and SEQ, the sequence of screens and sweeps.

VP = $F0           ; display row pointer
SP2 = $F2          ; source pointer
EXP = $F4          ; main pattern: even, odd column
XA = $F6           ; aux pattern: even, odd column
NBAD = $F8         ; wrong bytes in one row
YROW = $F9
RT = $FC           ; graphics row table
SCREENT = 240      ; frames per screen (4 s)
AUXCMP = $0140     ; AUXR runs here: page 1 is not switched by RAMRD

START:  SEI
        CLD
        LDX #$FF
        TXS
        STA $C000          ; 80STORE off
        STA $C002          ; RAMRD, RAMWRT, ALTZP off
        STA $C004
        STA $C008
        LDA $C082          ; ROM, language card off
        LDA $03F3          ; spoil the power-up byte: Ctrl-Reset reboots
        EOR #$5A
        STA $03F4
        LDX #AUXRL-1
ST1:    LDA AUXR,X
        STA AUXCMP,X
        DEX
        BPL ST1
; the list of screens (ESC comes back here from anywhere: a fresh start, counts cleared)
MENU:   LDX #$FF
        TXS
        STA $C002
        STA $C004
        STX MONOST         ; monitor setting not asked yet
        LDX #15            ; error counts, main and aux
ST2:    STZ ERRM,X
        DEX
        BPL ST2
        STZ PASS
        STZ PASS+1
        JSR M_T40P
        JSR HOME
        JSR PRINTI
        .aschi "VIDTEST: THE LASER 128 DISPLAY"
        .byte $8D,$8D
        .aschi "THE SCREENS CHANGE BY THEMSELVES, ABOUT"
        .byte $8D
        .aschi "4 SECONDS EACH. ANY KEY HOLDS A SCREEN,"
        .byte $8D
        .aschi "ANY KEY AGAIN GOES ON. ESC: THIS LIST."
        .byte $8D,$8D
        .aschi " 1 40 COLUMNS: ALL 256 CHARACTERS"
        .byte $8D
        .aschi " 2 THE SAME, MOUSETEXT SET"
        .byte $8D
        .aschi " 3 80 COLUMNS: AUX AND MAIN"
        .byte $8D
        .aschi " 4 THE SAME, MOUSETEXT SET"
        .byte $8D
        .aschi " 5 LO-RES: 16 COLORS, 4 TEXT LINES"
        .byte $8D
        .aschi " 6 LO-RES CHECKERBOARD"
        .byte $8D
        .aschi " 7 HI-RES: 8 COLOR BARS, 4 TEXT LINES"
        .byte $8D
        .aschi " 8 HI-RES ONE-DOT GRID"
        .byte $8D
        .aschi " 9 HI-RES AND TEXT PAGE 2: COLOR BANDS"
        .byte $8D
        .aschi "10 DOUBLE HI-RES: 16 COLOR BARS"
        .byte $8D
        .aschi "11 MEMORY SWEEP (ABOUT 40 S), RESULTS"
        .byte $8D,$8D
        .aschi "IT ASKS FOR MONOCHROME FOR THE TEXT, AND"
        .byte $8D
        .aschi "COLOR FOR THE GRAPHICS."
        .byte $8D,$8D
        .aschi "STARTS IN 10 S (ANY KEY: NOW)."
        .byte $8D
        .aschi "CTRL-RESET: QUIT."
        .byte 0
        LDX #0             ; 10 s, or a key
IW1:    LDA #200
        STA WN
IW2:    JSR NEXTFR
        LDA $C000
        BMI IW3
        DEC WN
        BNE IW2
        INX
        CPX #3
        BNE IW1
IW3:    BIT $C010
        LDA #20            ; let the key go
        JSR FRAMESN
        BIT $C010

PASSL:  INC PASS
        BNE PL1
        INC PASS+1
PL1:    JMP SEQ            ; the screens and the sweep (build.py); it ends with JMP RESULTS

; ---------------------------------------------------------------- results
RESULTS:
        JSR M_T40P
        JSR HOME
        JSR PRINTI
        .aschi "VIDTEST: PASS "
        .byte 0
        LDA PASS
        STA NUM
        LDA PASS+1
        STA NUM+1
        STZ PADF
        JSR PRDEC
        JSR PRINTI
        .aschi " DONE"
        .byte $8D,$8D
        .aschi "DISPLAY MEMORY READ BACK BY THE CPU:"
        .byte $8D
        .aschi "WRONG BYTES, ALL PASSES SO FAR"
        .byte $8D,$8D
        .aschi "               MAIN    AUX"
        .byte $8D,0
        STZ RA
RS1:    LDA #<ANAMES
        STA PP
        LDA #>ANAMES
        STA PP+1
        LDX RA
        JSR PRNTH
        LDA #15
        STA CCOL
        LDA RA
        ASL A
        TAX
        JSR PRCNT
        LDA #23
        STA CCOL
        LDA RA
        ASL A
        CLC
        ADC #8
        TAX
        JSR PRCNT
        JSR CROUT
        INC RA
        LDA RA
        CMP #4
        BNE RS1
        JSR PRINTI
        .byte $8D
        .aschi "A NUMBER MEANS A RAM FAULT: RUN"
        .byte $8D
        .aschi "RAMDIAG. A SCREEN THAT LOOKED WRONG"
        .byte $8D
        .aschi "WHILE THIS SAYS OK POINTS AT THE VIDEO"
        .byte $8D
        .aschi "SIDE (ON A 128EX, ALSO THE SHADOW VIDEO"
        .byte $8D
        .aschi "RAM U35/U36)."
        .byte $8D,$8D
        .aschi "NEXT PASS IN 10 S. ANY KEY: HOLD."
        .byte $8D
        .aschi "ESC: THE LIST.  CTRL-RESET: QUIT."
        .byte 0
RESWAIT:
        STZ SKIP
        LDA #200
        JSR WAITF
        LDA SKIP
        BNE RW1
        LDA #200
        JSR WAITF
        LDA SKIP
        BNE RW1
        LDA #200
        JSR WAITF
RW1:    JMP PASSL

; error count X (ERRM,X): OK or the number
PRCNT:  LDA ERRM,X
        STA NUM
        LDA ERRM+1,X
        STA NUM+1
        ORA NUM
        BNE PC1
        JSR PRINTI
        .aschi "OK"
        .byte 0
        RTS
PC1:    STZ PADF
        JMP PRDEC

ANAMES: .aschi "TEXT PAGE 1"
        .byte 0
        .aschi "TEXT PAGE 2"
        .byte 0
        .aschi "HI-RES PAGE 1"
        .byte 0
        .aschi "HI-RES PAGE 2"
        .byte 0

; ---------------------------------------------------------------- timing and keys
; show screen A for SCREENT frames (SHOWN: the model looks at the screen here)
SHOW:   STA SCRN
        STZ SKIP
SHOWN:  LDA #SCREENT
; wait A frames (1-255); a key holds; after the hold, SKIP is set and the wait ends
WAITF:  STA WN
WF1:    JSR NEXTFR
        JSR KEYCHK
        LDA SKIP
        BNE WF9
        DEC WN
        BNE WF1
WF9:    RTS

; a key: hold until another key (each debounced), then SKIP = 1
KEYCHK: LDA $C000
        BPL KC9
        CMP #$9B           ; ESC: back to the list
        BEQ TOMENU
        BIT $C010
        LDA #30
        JSR FRAMESN
        BIT $C010
KC1:    LDA $C000
        BPL KC1
        CMP #$9B
        BEQ TOMENU
        BIT $C010
        LDA #20
        JSR FRAMESN
        BIT $C010
        LDA #1
        STA SKIP
KC9:    RTS
TOMENU: BIT $C010
        JMP MENU

; ask for the monitor setting A (0 monochrome, 1 color) unless it was the last asked; wait for a key
PROMPT: CMP MONOST
        BNE PR0
        RTS
PR0:    STA MONOST
        JSR M_T40P
        JSR HOME
        LDA #10
        STA CROW
        LDA MONOST
        BNE PR1
        JSR PRINTI
        .aschi "PLEASE SET THE MONITOR TO MONOCHROME"
        .byte $8D
        .aschi "FOR CLARITY (TEXT SCREENS NEXT)."
        .byte 0
        BRA PR2
PR1:    JSR PRINTI
        .aschi "PLEASE SET THE MONITOR BACK TO COLOR"
        .byte $8D
        .aschi "(GRAPHICS SCREENS NEXT)."
        .byte 0
PR2:    JSR PRINTI
        .byte $8D,$8D
        .aschi "THEN PRESS A KEY TO CONTINUE."
        .byte $8D
        .aschi "ESC: THE LIST."
        .byte 0
        BIT $C010
PRWAIT: LDA $C000
        BPL PRWAIT
        CMP #$9B
        BNE PR3
        JMP TOMENU
PR3:    BIT $C010
        LDA #20            ; let the key go
        JSR FRAMESN
        BIT $C010
        RTS

; wait A frames, keys ignored
FRAMESN:
        STA HN
FN1:    JSR NEXTFR
        DEC HN
        BNE FN1
        RTS

; the next video frame: $C019 bit 7 high, then low (works on all four models: C019TEST)
NEXTFR: LDA $C019
        BPL NEXTFR
NF2:    LDA $C019
        BMI NF2
        RTS

; ---------------------------------------------------------------- drawing
; copy text rows CR0..CR1-1 from SP2 (40 bytes a row) to text page CPG (0: page 1, 4: page 2), aux if CAUX
CPYT:   LDA CR0
        STA YROW
CT1:    LDX YROW
        LDA ROWLO,X
        STA VP
        LDA ROWHI,X
        CLC
        ADC CPG
        STA VP+1
        LDA CAUX
        BEQ CT2
        STA $C005          ; aux: only zero-page variables are written until $C004
CT2:    LDY #39
CT3:    LDA (SP2),Y
        STA (VP),Y
        DEY
        BPL CT3
        STA $C004
        CLC
        LDA SP2
        ADC #40
        STA SP2
        BCC CT4
        INC SP2+1
CT4:    INC YROW
        LDA YROW
        CMP CR1
        BNE CT1
        RTS

; fill hi-res page GPG ($00 page 1, $20 page 2): row y gets line (RT),y; with GDBL, aux gets line (RT),y + 1
GFILL:  STZ YROW
GF1:    LDY YROW
        LDA (RT),Y
        TAX
        LDA LNLO,X
        STA SP2
        LDA LNHI,X
        STA SP2+1
        LDX YROW
        LDA HLO,X
        STA VP
        LDA HHI,X
        CLC
        ADC GPG
        STA VP+1
        LDY #39
GF2:    LDA (SP2),Y
        STA (VP),Y
        DEY
        BPL GF2
        LDA GDBL
        BEQ GF4
        LDY YROW
        LDA (RT),Y
        TAX
        LDA LNLO+1,X
        STA SP2
        LDA LNHI+1,X
        STA SP2+1
        STA $C005
        LDY #39
GF3:    LDA (SP2),Y
        STA (VP),Y
        DEY
        BPL GF3
        STA $C004
GF4:    INC YROW
        LDA YROW
        CMP #192
        BNE GF1
        RTS

; ---------------------------------------------------------------- the memory sweep
; WIPE: fill the page row by row in screen order (WFPR frames a row, so the eye can follow the edge), main with
; EXP and, with WDBL, aux with XA (even/odd columns); then read every row back and add the wrong bytes to
; ERRM+WAREA (main) and ERRM+8+WAREA (aux). WKIND 0 text (24 rows, ROWLO), 1 hi-res (192 rows, HLO); WPG is
; added to the row's high byte (text page 2: 4; hi-res page 2: $20).
WIPE:   STZ YROW
WP1:    JSR ROWADR
        LDA WDBL
        BEQ WP2
        STA $C005
        LDY #39
WP1A:   TYA
        AND #1
        TAX
        LDA XA,X
        STA (VP),Y
        DEY
        BPL WP1A
        STA $C004
WP2:    LDY #39
WP2A:   TYA
        AND #1
        TAX
        LDA EXP,X
        STA (VP),Y
        DEY
        BPL WP2A
        LDA WFPR
        STA WN2
WP3:    JSR NEXTFR
        JSR KEYCHK
        DEC WN2
        BNE WP3
        INC YROW
        LDA YROW
        CMP WROWS
        BNE WP1
        STZ YROW           ; read back
WP4:    JSR ROWADR
        STZ NBAD
        JSR MAINCMP
        LDX WAREA
        JSR ADDERR
        LDA WDBL
        BEQ WP5
        STZ NBAD
        JSR AUXCMP
        LDA WAREA
        CLC
        ADC #8
        TAX
        JSR ADDERR
WP5:    INC YROW
        LDA YROW
        CMP WROWS
        BNE WP4
        RTS

ROWADR: LDX YROW
        LDA WKIND
        BNE RA2
        LDA ROWLO,X
        STA VP
        LDA ROWHI,X
        BRA RA3
RA2:    LDA HLO,X
        STA VP
        LDA HHI,X
RA3:    CLC
        ADC WPG
        STA VP+1
        RTS

ADDERR: CLC
        LDA ERRM,X
        ADC NBAD
        STA ERRM,X
        BCC AE1
        INC ERRM+1,X
AE1:    RTS

MAINCMP:
        LDY #39
MC1:    TYA
        AND #1
        TAX
        LDA (VP),Y
        CMP EXP,X
        BEQ MC2
        INC NBAD
MC2:    DEY
        BPL MC1
        RTS

; copied to AUXCMP ($0140): the same with RAMRD on. It must run from page 0 or 1, which RAMRD doesn't switch.
AUXR:   STA $C003
        LDY #39
AR1:    TYA
        AND #1
        TAX
        LDA (VP),Y
        CMP XA,X
        BEQ AR2
        INC NBAD
AR2:    DEY
        BPL AR1
        STA $C002
        RTS
AUXRE:
AUXRL = AUXRE-AUXR

; ---------------------------------------------------------------- variables
PASS:   .byte 0,0
ERRM:   .byte 0,0,0,0,0,0,0,0
ERRA:   .byte 0,0,0,0,0,0,0,0
SCRN:   .byte 0
MONOST: .byte $FF
SKIP:   .byte 0
WN:     .byte 0
WN2:    .byte 0
HN:     .byte 0
RA:     .byte 0
CR0:    .byte 0
CR1:    .byte 0
CPG:    .byte 0
CAUX:   .byte 0
GPG:    .byte 0
GDBL:   .byte 0
WKIND:  .byte 0
WPG:    .byte 0
WDBL:   .byte 0
WFPR:   .byte 0
WROWS:  .byte 0
WAREA:  .byte 0
CROW:   .byte 0
CCOL:   .byte 0
