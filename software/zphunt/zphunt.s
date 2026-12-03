; ZPHUNT (ZPPROBE 4): for the 128EX. Where do the lost writes go?
; ZPPROBE 3 (Sharp chip in U8): at 3.6 MHz, right after a heavy language-card fill, zero page,X writes to main
; RAM stop landing from a random point to the end of the loop. ZPHUNT repeats that case until it fails, with
; marker bytes ($C3) everywhere it can check, and then lists every byte that changed:
;   MAIN  $0200-$03FF, $0800-$93FF, $A800-$BFFF (marker $C3)
;   CODE  this program, $A000-$A7FF, against a copy kept at $9800-$9FFF (then restored)
;   LC2   language card bank 2, $D000-$FFFF (the exercise leaves each byte = its address's low byte)
;   LC1   language card bank 1, $D000-$DFFF (marker)
;   AUX   aux $0000-$01FF (marker), copied to $9400-$95FF for checking
; The lost bytes would be (offset ^ $5A), so a change at offset X holding X^$5A is a lost write found.
; Runs at $A000 (loader in build.py); screen routines from ../ramdiag/ramdiag.s via build.py.

MARK = $C3
; variables at $9600-$96FF: outside the program ($A000-$A7FF), its copy ($9800-$9FFF), the aux copy
; ($9400-$95FF) and the marker areas, so the program check sees only code and constants
MAXATT = $9600     ; attempts before giving up (255; the build's model checks patch it)
ATT = $9601
FP = $9602
LPG = $9603
FOUND = $9604
FIRSTO = $9605
LASTO = $9606
KIND = $9607
AREA = $9608
VAL = $9609
NLIST = $960A
LI = $960B
CROW = $960C
CCOL = $960D
CNTS = $9610       ; 5 x 2
LIST = $9620       ; 12 x 4
PTR = $06          ; scan and copy pointers (used only outside the test phase)
CPP = $08
SEED = $5A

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
        LDA MAXDEF
        STA MAXATT
        LDA #$C0           ; self-modified operands: the values every attempt leaves them with,
        STA MF1+2          ; so they never show as changes in the program
        LDA #$E0
        STA MF2+2
        LDA #$FF
        STA LC1+2
        STA LC2+2
        STZ PTR            ; keep a copy of this program at $9800-$9FFF
        LDA #$A0
        STA PTR+1
        STZ CPP
        LDA #$98
        STA CPP+1
        LDX #8
        LDY #0
CP0:    LDA (PTR),Y
        STA (CPP),Y
        INY
        BNE CP0
        INC PTR+1
        INC CPP+1
        DEX
        BNE CP0

HUNT:   LDX #$FF
        TXS
        JSR HOME
        JSR PRINTI
        .aschi "ZPHUNT (128EX): WHERE DO WRITES GO?"
        .byte $8D,$8D
        .aschi "HUNTING: ZP,X AT 3.6 MHZ AFTER THE"
        .byte $8D
        .aschi "LANGUAGE CARD, UP TO 255 ATTEMPTS..."
        .byte $8D,0
        STZ ATT

; ---- one attempt (no zero page and no stack between the speed change and the read-back)
ATTEMPT:
        INC ATT
        LDA MAXATT
        CMP ATT
        BCS AT0            ; ATT <= MAXATT
        JMP NOFAIL
AT0:    STZ $C074          ; markers, at 1 MHz
        LDX #0
AT1:    LDA MAREAS,X       ; main areas: pairs of first page, last page + 1; 0 ends
        BEQ AT3
        STA MF1+2
        LDA MAREAS+1,X
        STA LPG
AT2:    LDY #0
        LDA #MARK
MF1:    STA $0200,Y
        INY
        BNE MF1
        INC MF1+2
        LDA MF1+2
        CMP LPG
        BNE AT2
        INX
        INX
        BRA AT1
AT3:    LDA $C08B          ; language card bank 1 marker
        LDA $C08B
        LDA #$D0
        STA MF2+2
AT4:    LDY #0
        LDA #MARK
MF2:    STA $D000,Y
        INY
        BNE MF2
        INC MF2+2
        LDA MF2+2
        CMP #$E0
        BNE AT4
        LDA $C082
        STA $C009          ; aux zero page and stack marker (ALTZP on: no stack use here)
        LDY #0
        LDA #MARK
AT5:    STA $0000,Y
        STA $0100,Y
        INY
        BNE AT5
        STA $C008
        LDX #0             ; page 0: the complement of the pattern
AT6:    TXA
        EOR #SEED
        EOR #$FF
        STA $0000,X
        INX
        BNE AT6
        LDA #$C0           ; 3.6 MHz
        STA $C074
        LDA $C083          ; fill and check the language card, bank 2 (as ZPPROBE)
        LDA $C083
        LDY #$D0
AT7:    STY LC1+2
        STY LC2+2
        LDX #0
AT8:    TXA
LC1:    STA $D000,X
LC2:    CMP $D000,X
        INX
        BNE AT8
        INY
        BNE AT7
        LDA $C082
        LDX #0             ; the zero page,X writes
AT9:    TXA
        EOR #SEED
        STA $00,X
        INX
        BNE AT9
        STZ $C074          ; 1 MHz; check page 0 with absolute reads
        STZ FOUND
        LDX #0
AT10:   TXA
        EOR #SEED
        CMP $0000,X
        BEQ AT11
        LDY FOUND
        BNE AT10A
        STX FIRSTO
        INC FOUND
AT10A:  STX LASTO
AT11:   INX
        BNE AT10
        LDA FOUND
        BNE FAILED
        JMP ATTEMPT

NOFAIL: JSR PRINTI
        .byte $8D
        .aschi "NO FAILURE IN 255 ATTEMPTS."
        .byte $8D,0
        JMP ASK

; ---- a failure: look everywhere for changed bytes
FAILED: STA $C009          ; copy aux pages 0 and 1 to $9400 first (no stack while ALTZP is on)
        LDY #0
FA1:    LDA $0000,Y
        STA $9400,Y
        LDA $0100,Y
        STA $9500,Y
        INY
        BNE FA1
        STA $C008
        LDX #$FF
        TXS
        STZ NLIST
        LDX #9
FA2:    STZ CNTS,X
        DEX
        BPL FA2
        LDX #0             ; main areas, against the marker
FA3:    LDA MAREAS,X
        BEQ FA4
        STA FP
        LDA MAREAS+1,X
        STA LPG
        PHX
        STZ KIND           ; compare with MARK
        LDA #0
        STA AREA
        JSR SCAN
        PLX
        INX
        INX
        BRA FA3
FA4:    LDA #$A0           ; the program against its copy
        STA FP
        LDA #$A8
        STA LPG
        LDA #2
        STA KIND
        LDA #1
        STA AREA
        JSR SCAN
        LDA $C080          ; language card bank 2: each byte = low byte of its address
        LDA #$D0
        STA FP
        STZ LPG
        LDA #1
        STA KIND
        LDA #2
        STA AREA
        JSR SCAN
        LDA $C088          ; bank 1: the marker
        LDA #$D0
        STA FP
        LDA #$E0
        STA LPG
        STZ KIND
        LDA #3
        STA AREA
        JSR SCAN
        LDA $C082
        LDA #$94           ; aux pages 0 and 1 (copied to $9400-$95FF)
        STA FP
        LDA #$96
        STA LPG
        STZ KIND
        LDA #4
        STA AREA
        JSR SCAN
        STZ PTR            ; restore the program from its copy (only bytes that changed)
        LDA #$A0
        STA PTR+1
        STZ CPP
        LDA #$98
        STA CPP+1
        LDX #8
        LDY #0
FA5:    LDA (CPP),Y
        CMP (PTR),Y
        BEQ RS1
        STA (PTR),Y
RS1:    INY
        BNE FA5
        INC PTR+1
        INC CPP+1
        DEX
        BNE FA5
        JSR REPORT
ASK:    JSR PRINTI
        .byte $8D
        .aschi "ANY KEY: HUNT AGAIN"
        .byte $8D,0
WAITK:  JSR GETKEY
        JMP HUNT

; Scan pages FP..LPG-1 (LPG 0 = to $FFFF). KIND 0: expect MARK; 1: expect the low byte; 2: expect the copy at
; page - $08 (program $A0xx against $98xx). Changed bytes are counted per AREA and the first 12 are listed.
SCAN:   STZ PTR            ; zero-page pointers here: no self-modified code in the program's own pages
        STZ CPP
        LDA FP
SC1:    STA PTR+1
        SEC
        SBC #$08
        STA CPP+1
        LDY #0
SR:     LDA (PTR),Y
        STA VAL
        LDA KIND
        BEQ SC2
        CMP #1
        BEQ SC3
        LDA (CPP),Y        ; KIND 2: the copy
        BRA SC4
SC2:    LDA #MARK
        BRA SC4
SC3:    TYA
SC4:    CMP VAL
        BEQ SC5
        JSR RECORD
SC5:    INY
        BNE SR
        LDA PTR+1
        INC A
        CMP LPG
        BNE SC1
        RTS

; count the change in AREA; list it (area, address, value) if fewer than 12 are listed
RECORD: PHX              ; (offset in Y, page in PTR+1; keeps X and Y)
        PHY
        LDA AREA
        ASL A
        TAX
        INC CNTS,X
        BNE RC1
        INC CNTS+1,X
RC1:    LDA NLIST
        CMP #12
        BCS RC2
        ASL A
        ASL A
        TAX
        LDA AREA
        STA LIST,X
        PLA
        PHA
        STA LIST+1,X
        LDA PTR+1
        STA LIST+2,X
        LDA VAL
        STA LIST+3,X
        INC NLIST
RC2:    PLY
        PLX
        RTS

REPORT: JSR PRINTI
        .byte $8D
        .aschi "ATTEMPT "
        .byte 0
        LDA ATT
        STA NUM
        STZ NUM+1
        STZ PADF
        JSR PRDEC
        JSR PRINTI
        .aschi " FAILED: PAGE 0 $"
        .byte 0
        LDA FIRSTO
        JSR PRBYTE
        JSR PRINTI
        .aschi "-$"
        .byte 0
        LDA LASTO
        JSR PRBYTE
        JSR PRINTI
        .byte $8D
        .aschi "CHANGED ELSEWHERE:"
        .byte $8D,0
        LDX #0
RP1:    PHX
        JSR PRINTI
        .aschi " "
        .byte 0
        PLX
        PHX
        JSR PRAREA
        JSR PRINTI
        .aschi " "
        .byte 0
        PLX
        PHX
        TXA
        ASL A
        TAX
        LDA CNTS,X
        STA NUM
        LDA CNTS+1,X
        STA NUM+1
        STZ PADF
        JSR PRDEC
        PLX
        INX
        CPX #3
        BNE RP1A
        JSR CROUT
RP1A:   CPX #5
        BNE RP1
        JSR PRINTI
        .byte $8D,$8D
        .aschi "FIRST CHANGES (WHERE=NEW VALUE):"
        .byte $8D,0
        LDA NLIST
        BNE RP2
        JSR PRINTI
        .aschi " NONE: THE WRITES WENT NOWHERE WE LOOK"
        .byte $8D,0
        RTS
RP2:    STZ LI
RP3:    LDA LI
        CMP NLIST
        BCC RP4
        JMP CROUT
RP4:    ASL A
        ASL A
        TAY
        PHY
        LDX LIST,Y
        JSR PRAREA
        JSR PRINTI
        .aschi " $"
        .byte 0
        PLY
        PHY
        LDA LIST,Y         ; aux entries were read from the $9400 copy: show the real address
        CMP #4
        BNE RP5
        LDA LIST+2,Y
        SEC
        SBC #$94
        BRA RP6
RP5:    LDA LIST+2,Y
RP6:    JSR PRBYTE
        PLY
        PHY
        LDA LIST+1,Y
        JSR PRBYTE
        JSR PRINTI
        .aschi "="
        .byte 0
        PLY
        LDA LIST+3,Y
        JSR PRBYTE
        LDA LI
        AND #1
        BEQ RP7
        JSR CROUT
        BRA RP8
RP7:    JSR PRINTI
        .aschi "   "
        .byte 0
RP8:    INC LI
        BRA RP3

; area name for X: MAIN CODE LC2 LC1 AUX
PRAREA: LDA #<ANAMES
        STA PP
        LDA #>ANAMES
        STA PP+1
        JMP PRNTH

MAREAS: .byte $02,$04,$08,$94,$A8,$C0,0
ANAMES: .aschi "MAIN"
        .byte 0
        .aschi "CODE"
        .byte 0
        .aschi "LC2 "
        .byte 0
        .aschi "LC1 "
        .byte 0
        .aschi "AUX "
        .byte 0

MAXDEF: .byte 255          ; copied to MAXATT at start (the model checks patch this byte)
