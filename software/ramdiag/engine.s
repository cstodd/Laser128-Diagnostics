; ---------------------------------------------------------------- test engine
; Assembled twice: inside the relocatable main program, and at $D000 as the kernel (kernel.s), which runs
; from the language card so it can test aux $0200-$BFFF with RAMRD and RAMWRT on. It uses only zero page and
; its own code: inputs LOP, HIP, SEEDZ, KIND; results in EBLK. C=1 if a key stopped it.

ETEST:  LDA #1
        STA ETYPE
        JSR EWADDR
        BCS ETX
        JSR ERADDR
        BCS ETX
        LDA KIND
        BEQ ETX            ; quick: address test only (C=0)
        LDA #2
        STA ETYPE
        STZ PA
        LDA #$FF
        STA PB
        JSR MARCH
        BCS ETX
        LDA #$55
        STA PA
        LDA #$AA
        STA PB
        JSR MARCH
        BCS ETX
        LDA #3
        STA ETYPE
        JSR EEXEC
ETX:    RTS

; March C-: w(a); up r(a)w(b); up r(b)w(a); down r(a)w(b); down r(b)w(a); r(a)
MARCH:  LDA PA
        STA WV
        JSR EFILL
        BCS MRX
        LDA PA
        STA EXP
        LDA PB
        STA WV
        JSR EUP
        BCS MRX
        LDA PB
        STA EXP
        LDA PA
        STA WV
        JSR EUP
        BCS MRX
        LDA PA
        STA EXP
        LDA PB
        STA WV
        JSR EDOWN
        BCS MRX
        LDA PB
        STA EXP
        LDA PA
        STA WV
        JSR EDOWN
        BCS MRX
        LDA PA
        STA EXP
        JSR EVER
MRX:    RTS

; write the address pattern: low ^ high ^ seed
EWADDR: STZ PTR
        LDA LOP
        STA PTR+1
EWA1:   LDY #0
EWA2:   TYA
        EOR PTR+1
        EOR SEEDZ
        STA (PTR),Y
        INY
        BNE EWA2
        JSR KEYCHK
        BCS EWAX
        INC PTR+1
        LDA PTR+1
        CMP HIP
        BNE EWA1
        CLC
EWAX:   RTS

ERADDR: STZ PTR
        LDA LOP
        STA PTR+1
ERA1:   LDY #0
ERA2:   TYA
        EOR PTR+1
        EOR SEEDZ
        STA EXP
        LDA (PTR),Y
        CMP EXP
        BEQ ERA3
        JSR ERRREC
ERA3:   INY
        BNE ERA2
        JSR KEYCHK
        BCS ERAX
        INC PTR+1
        LDA PTR+1
        CMP HIP
        BNE ERA1
        CLC
ERAX:   RTS

EFILL:  STZ PTR
        LDA LOP
        STA PTR+1
EFI1:   LDY #0
        LDA WV
EFI2:   STA (PTR),Y
        INY
        BNE EFI2
        JSR KEYCHK
        BCS EFIX
        INC PTR+1
        LDA PTR+1
        CMP HIP
        BNE EFI1
        CLC
EFIX:   RTS

; ascending: read and check EXP, then write WV
EUP:    STZ PTR
        LDA LOP
        STA PTR+1
EUP1:   LDY #0
EUP2:   LDA (PTR),Y
        CMP EXP
        BEQ EUP3
        JSR ERRREC
EUP3:   LDA WV
        STA (PTR),Y
        INY
        BNE EUP2
        JSR KEYCHK
        BCS EUPX
        INC PTR+1
        LDA PTR+1
        CMP HIP
        BNE EUP1
        CLC
EUPX:   RTS

; descending: the same from the top byte down
EDOWN:  STZ PTR
        LDA HIP
        STA PTR+1
        DEC PTR+1
EDN1:   LDY #$FF
EDN2:   LDA (PTR),Y
        CMP EXP
        BEQ EDN3
        JSR ERRREC
EDN3:   LDA WV
        STA (PTR),Y
        DEY
        CPY #$FF
        BNE EDN2
        JSR KEYCHK
        BCS EDNX
        DEC PTR+1
        LDA PTR+1
        CMP LOP
        BCS EDN1
        CLC
EDNX:   RTS

EVER:   STZ PTR
        LDA LOP
        STA PTR+1
EVE1:   LDY #0
EVE2:   LDA (PTR),Y
        CMP EXP
        BEQ EVE3
        JSR ERRREC
EVE3:   INY
        BNE EVE2
        JSR KEYCHK
        BCS EVEX
        INC PTR+1
        LDA PTR+1
        CMP HIP
        BNE EVE1
        CLC
EVEX:   RTS

; Execution test: fill each page with 127 x EOR #v and RTS, call it, and check the result. Wrong code
; fetches change A (or crash: the screen then still shows the region being tested).
EEXEC:  STZ PTR
        LDA LOP
        STA PTR+1
EXE1:   LDA PTR+1
        EOR SEEDZ
        STA EXA
        STZ EXV2
        LDY #0
EXE2:   LDA #$49           ; EOR #imm
        STA (PTR),Y
        INY
        LDA EXA
        STA (PTR),Y
        EOR EXV2
        STA EXV2
        LDA EXA
        CLC
        ADC #$4B
        STA EXA
        INY
        CPY #254
        BNE EXE2
        LDA #$60           ; RTS
        STA (PTR),Y
        INY
        STA (PTR),Y
        STZ EXJ+1
        LDA PTR+1
        STA EXJ+2
        LDA #0
EXJ:    JSR $FFFF          ; operand set above
        CMP EXV2
        BEQ EXE3
        PHA
        LDA EXV2
        STA EXP
        LDA #1
        STA EXECNOW
        PLA
        LDY #0
        JSR ERRREC
        STZ EXECNOW
EXE3:   JSR KEYCHK
        BCS EXEX
        INC PTR+1
        LDA PTR+1
        CMP HIP
        BNE EXE1
        CLC
EXEX:   RTS

; A = value read at (PTR),Y, EXP = expected: count per nibble (saturating), OR the bits, keep the first.
; Keeps X and Y.
ERRREC: STA RV
        EOR EXP
        STA XR
        ORA EBITS
        STA EBITS
        LDA XR
        AND #$0F
        BEQ ER1
        INC EC0
        BNE ER1
        INC EC0+1
        BNE ER1
        DEC EC0
        DEC EC0+1
ER1:    LDA XR
        AND #$F0
        BEQ ER2
        INC EC1
        BNE ER2
        INC EC1+1
        BNE ER2
        DEC EC1
        DEC EC1+1
ER2:    LDA EFV
        BNE ER3
        INC EFV
        STY EFAD
        LDA PTR+1
        STA EFAD+1
        LDA EXP
        STA EFWR
        LDA RV
        STA EFRD
        LDA EXECNOW
        STA EFX
ER3:    LDA XR             ; both halves wrong: not one chip's data
        AND #$0F
        BEQ ER4
        LDA XR
        AND #$F0
        BEQ ER4
        INC EBOTH
        BNE ER4
        INC EBOTH+1
        BNE ER4
        DEC EBOTH
        DEC EBOTH+1
ER4:    LDA ELOGN          ; log the first 4 errors of the region
        CMP #4
        BCS ER5
        PHX
        ASL A
        ASL A
        CLC
        ADC ELOGN
        TAX
        STY ELOG,X
        LDA PTR+1
        STA ELOG+1,X
        LDA EXP
        STA ELOG+2,X
        LDA RV
        STA ELOG+3,X
        LDA ETYPE
        STA ELOG+4,X
        INC ELOGN
        PLX
ER5:    RTS

KEYCHK: LDA $C000
        BPL KC1
        STA $C010
        SEC
        RTS
KC1:    CLC
        RTS
