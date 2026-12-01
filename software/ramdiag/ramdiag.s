; RAMDIAG milestone 1: model detection, menu, main RAM $0200-$BFFF at every speed.
; Assembled twice (org $1000 and $B000); build.py makes the relocation table RTAB from the
; difference, so the program can copy itself between the two slots (RELOC) and test the other.
; Slot A ($1000-$1FFF) tests $2000-$BFFF; slot B ($B000-$BFFF) tests $0200-$AFFF.
; Zero page and stack are not tested yet (milestone 2); this version uses them.

PTR = $06          ; 2: test pointer
EXP = $08          ; expected value
WV = $09           ; value to write
JV = $19           ; 2: jump vector (RELOC)
DSTH = $1B         ; RELOC destination page
DELTA = $1C        ; RELOC page delta
NUM = $CE          ; 2: number to print
T2 = $D7           ; PRDEC leading-digit flag
T0 = $E3           ; temp
PP = $EB           ; 2: print / copy pointer
LOP = $ED          ; first page of the region
HIP = $EE          ; last page + 1
SEEDZ = $EF        ; address-test seed
RV = $FA           ; value read
XR = $FB           ; read XOR expected
PA = $FC           ; March pattern a
PB = $FD           ; March pattern b
PADF = $FE         ; PRDEC: 1 = pad to 5 characters

HOME = $FC58
COUT = $FDED
CROUT = $FD8E
PRBYTE = $FDDA
INIT = $FB2F
SETKBD = $FE89
SETVID = $FE93

BASE:
START:
        SEI
        CLD
        LDX #$FF
        TXS
        STA $C000          ; 80STORE off
        STA $C002          ; RAMRD off
        STA $C004          ; RAMWRT off
        STA $C008          ; ALTZP off
        STA $C00C          ; 80 columns off
        STA $C00E          ; ALTCHARSET off
        LDA $C082          ; language card: read ROM
        LDA $C051          ; text
        LDA $C054          ; page 1
        LDA $03F3          ; spoil the power-up byte: Ctrl-Reset reboots
        EOR #$5A
        STA $03F4
        JSR INIT
        JSR SETKBD
        JSR SETVID
        JSR DETECT
        JMP MENU

; ---------------------------------------------------------------- detection
DETECT:
        STA $C007          ; INTCXROM: $C800-$CFFF = main ROM bank (as the ROM's own banner code does)
        STZ PTR
        LDA #$CE
        STA PTR+1
DS1:    LDY #7
DS2:    LDA (PTR),Y
        CMP VSTR,Y
        BNE DSN
        DEY
        BPL DS2
        LDY #8
        LDX #0
DS3:    LDA (PTR),Y
        CMP #$8D
        BEQ DS4
        STA VERS,X
        INY
        INX
        CPX #5
        BNE DS3
DS4:    STZ VERS,X
        BRA DS5
DSN:    INC PTR
        BNE DS1
DS5:    STA $C006          ; INTCXROM off
        LDA #4             ; unknown until proven otherwise
        STA MODEL
        LDA VERS
        CMP #$B2           ; "2": 2.x
        BEQ DORIG
        CMP #$B3           ; "3": 3.0 original, 3.3/3.5 New Laser 128
        BNE DC4
        LDA VERS+2
        CMP #$B0
        BEQ DORIG
        LDA #1
        STA MODEL
        BRA DREG
DC4:    CMP #$B4           ; "4": New Laser 128 or 128EX, by timing
        BEQ DCAND
        CMP #$B6
        BNE DNOREG         ; unknown ROM: no $C074 writes
        LDA VERS+2
        CMP #$B1           ; 6.1: EX/2
        BNE DCAND
        LDA #3
        STA MODEL
        BRA DREG
DCAND:  LDA #5             ; candidate: decided below
        STA MODEL
DREG:   LDA #1
        STA HASREG
        LDX #0
DT1:    LDA FCODE,X
        STA $C074
        PHX
        JSR FRAME
        PLX
        TXA
        ASL A
        TAY
        LDA NUM
        STA FRAMES,Y
        LDA NUM+1
        STA FRAMES+1,Y
        INX
        CPX #4
        BNE DT1
        STZ $C074          ; 1 MHz
        LDA FRAMES+5       ; count at $80 (2.3 MHz) >= $0700: accelerator (the ROM's $CE4F rule)
        CMP #$FF
        BEQ DT2            ; timed out
        CMP #$07
        BCC DT2
        LDA #1
        STA ACCEL
DT2:    LDA MODEL
        CMP #5
        BNE DT3
        LDA ACCEL
        CLC
        ADC #1             ; 1 New Laser 128, 2 128EX
        STA MODEL
DT3:    RTS
DORIG:  STZ MODEL
DNOREG: JSR FRAME          ; no speed register: one count at the current speed
        LDA NUM
        STA FRAMES
        LDA NUM+1
        STA FRAMES+1
        RTS

; Count one frame of the VBL flag with the ROM's 12-cycle loop. NUM = count, $FFFF on timeout.
FRAME:  LDX #0
        LDY #0
FW1:    BIT $C019          ; wait for bit 7 high (outside VBL)
        BMI FW2
        INX
        BNE FW1
        INY
        BNE FW1
        BRA FTO
FW2:    LDX #0
        LDY #0
FW3:    BIT $C019          ; wait for the falling edge
        BPL FW4
        INX
        BNE FW3
        INY
        BNE FW3
        BRA FTO
FW4:    LDX #0
        LDY #0
FC1:    INX
        BNE FC2
        INY
        BEQ FTO
FC2:    BIT $C019
        BPL FC1
FC3:    INX
        BNE FC4
        INY
        BEQ FTO
FC4:    BIT $C019
        BMI FC3
        STX NUM
        STY NUM+1
        RTS
FTO:    LDA #$FF
        STA NUM
        STA NUM+1
        RTS

; ---------------------------------------------------------------- menu
MENU:   LDX #$FF
        TXS
        JSR HOME
        JSR PRINTI
        .aschi "RAMDIAG M1 (MAIN RAM ONLY)"
        .byte $8D,0
        JSR PRMODEL
        JSR PRINTI
        .byte $8D
        .aschi "ROM VERSION "
        .byte 0
        JSR PRVERS
        JSR CROUT
        JSR CROUT
        LDA HASREG
        BEQ MN2
        JSR PRINTI
        .aschi "FRAME COUNT AT $C074 = 00/40/80/C0:"
        .byte $8D,0
        LDX #0
MN1:    PHX
        JSR PRINTI
        .aschi " "
        .byte 0
        TXA
        ASL A
        TAX
        JSR PRFRAME
        PLX
        INX
        CPX #4
        BNE MN1
        JSR PRINTI
        .byte $8D
        .aschi "ACCELERATOR: "
        .byte 0
        LDA ACCEL
        JSR PRYESNO
        BRA MN3
MN2:    JSR PRINTI
        .aschi "FRAME COUNT: "
        .byte 0
        LDX #0
        JSR PRFRAME
        JSR PRINTI
        .aschi " (NO SPEED CONTROL)"
        .byte 0
MN3:    JSR CROUT
        JSR CROUT
        JSR PRINTI
        .aschi "S  SPEEDS: "
        .byte 0
        LDA ACCEL
        BEQ MN4
        LDA SPDSEL
        BEQ MN5
        TAX
        DEX
        JSR PRSPD
        BRA MN6
MN5:    JSR PRINTI
        .aschi "ALL"
        .byte 0
        BRA MN6
MN4:    LDX #0
        JSR PRSPD
MN6:    JSR PRINTI
        .byte $8D
        .aschi "T  TESTS:  "
        .byte 0
        LDA TSEL
        BNE MN7
        JSR PRINTI
        .aschi "QUICK, THEN FULL"
        .byte 0
        BRA MN8
MN7:    JSR PRINTI
        .aschi "QUICK ONLY"
        .byte 0
MN8:    JSR PRINTI
        .byte $8D
        .aschi "L  LOOP:   "
        .byte 0
        LDA LOOPF
        BEQ MN9
        JSR PRINTI
        .aschi "ON (ANY KEY STOPS)"
        .byte 0
        BRA MN10
MN9:    JSR PRINTI
        .aschi "OFF (STOP WHEN DONE)"
        .byte 0
MN10:   JSR PRINTI
        .byte $8D,$8D
        .aschi "RETURN: START"
        .byte $8D,0
MK:     JSR GETKEY
        CMP #$0D
        BEQ RUN
        CMP #$53           ; S
        BNE MK2
        LDA ACCEL
        BEQ MK
        LDA SPDSEL
        INC A
        AND #3
        STA SPDSEL
        JMP MENU
MK2:    CMP #$54           ; T
        BNE MK3
        LDA TSEL
        EOR #1
        STA TSEL
        JMP MENU
MK3:    CMP #$4C           ; L
        BNE MK
        LDA LOOPF
        EOR #1
        STA LOOPF
        JMP MENU

; ---------------------------------------------------------------- run control
RUN:    LDX #RESN-1
RN1:    STZ ERRS,X         ; clear all results
        DEX
        BPL RN1
        LDA #1
        STA PASSN
        STZ PASSKIND
        LDA #$5A
        STA SEED
        JSR FIRSTSP
MAINLOOP:
        LDX #$FF
        TXS
        LDX REGION
        LDA NEEDH,X
        CMP #>BASE
        BEQ ML1
        JMP RELOC          ; A = the slot this region needs; continues at MAINLOOP there
ML1:    STZ MODE
        JSR SHOWSTAT
        LDX SPIDX
        LDA #1
        STA TESTED,X
        JSR SETSPD
        JSR TESTRGN
        PHP
        JSR SLOW
        PLP
        BCS STOPPED
        INC REGION
        LDA REGION
        CMP #2
        BNE MAINLOOP
        STZ REGION
        JSR NEXTSPD
        BCC MAINLOOP
        INC SEED           ; a pass is done
        LDA PASSKIND
        BNE ML3
        LDA TSEL           ; after the quick pass: full passes, unless "quick only"
        BNE ML3
        LDA #1
        STA PASSKIND
        BRA ML4
ML3:    LDA LOOPF
        BEQ ML5
ML4:    INC PASSN          ; another pass follows
        BNE ML6
        INC PASSN+1
ML6:    JMP MAINLOOP
ML5:    LDA #1             ; done
        BRA ENDRUN
STOPPED:
        LDA #2
ENDRUN: STA MODE
        JSR SLOW
        JSR SHOWSTAT
RESULTWAIT:
        JSR GETKEY
        JMP MENU

FIRSTSP:
        STZ SPIDX
        LDA ACCEL
        BEQ FS1
        LDA SPDSEL
        BEQ FS1
        DEC A
        STA SPIDX
FS1:    RTS

NEXTSPD:                   ; C=1 when all selected speeds are done
        LDA ACCEL
        BEQ NS2
        LDA SPDSEL
        BNE NS2
        INC SPIDX
        LDA SPIDX
        CMP #3
        BCC NS1
        STZ SPIDX
NS2:    SEC
        RTS
NS1:    CLC
        RTS

SETSPD: LDA ACCEL
        BEQ SS1
        LDX SPIDX
        LDA SPCODE,X
        STA $C074
SS1:    RTS

SLOW:   LDA ACCEL
        BEQ SL1
        STZ $C074
SL1:    RTS

; ---------------------------------------------------------------- relocation
; A = destination page ($10 or $B0). Copies 16 pages, adds the page delta to every byte listed
; in RTAB, and jumps to MAINLOOP in the new copy.
RELOC:  STA DSTH
        SEC
        SBC #>BASE
        STA DELTA
        STZ PTR
        LDA #>BASE
        STA PTR+1
        STZ PP
        LDA DSTH
        STA PP+1
        LDX #16
        LDY #0
RC1:    LDA (PTR),Y
        STA (PP),Y
        INY
        BNE RC1
        INC PTR+1
        INC PP+1
        DEX
        BNE RC1
        LDA #<RTAB
        STA PTR
        LDA #>RTAB
        STA PTR+1
RP1:    LDY #1
        LDA (PTR),Y
        CMP #$FF
        BEQ RPD
        CLC
        ADC DSTH
        STA PP+1
        DEY
        LDA (PTR),Y
        STA PP
        LDA (PP)
        CLC
        ADC DELTA
        STA (PP)
        LDA PTR
        CLC
        ADC #2
        STA PTR
        BCC RP1
        INC PTR+1
        BRA RP1
RPD:    LDA #<MAINLOOP
        STA JV
        LDA #>MAINLOOP
        CLC
        ADC DELTA
        STA JV+1
        JMP ($19)

; ---------------------------------------------------------------- the tests
; Test pages LOP..HIP-1 of the current region. C=1 if stopped by a key.
TESTRGN:
        LDX REGION
        LDA RLO,X
        STA LOP
        LDA RHI,X
        STA HIP
        LDA SEED
        STA SEEDZ
        JSR EWADDR
        BCS TRX
        JSR ERADDR
        BCS TRX
        LDA PASSKIND
        BEQ TRX            ; quick pass: address test only (C=0)
        STZ PA
        LDA #$FF
        STA PB
        JSR MARCH
        BCS TRX
        LDA #$55
        STA PA
        LDA #$AA
        STA PB
        JSR MARCH
TRX:    RTS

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

; read and check the address pattern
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

; A = value read at (PTR),Y, EXP = expected. Counts per chip (bits 0-3, bits 4-7) and speed,
; ORs the failed bits, keeps the first failure. Keeps Y.
ERRREC: PHX
        STA RV
        EOR EXP
        STA XR
        ORA BITSM
        STA BITSM
        LDA SPIDX
        ASL A
        TAX
        LDA XR
        AND #$0F
        BEQ ER1
        JSR INC16X
ER1:    LDA XR
        AND #$F0
        BEQ ER2
        TXA
        CLC
        ADC #6
        TAX
        JSR INC16X
ER2:    LDA FIRSTV
        BNE ER3
        INC FIRSTV
        STY FADDR
        LDA PTR+1
        STA FADDR+1
        LDA EXP
        STA FWR
        LDA RV
        STA FRD
        LDA SPIDX
        STA FSPD
ER3:    PLX
        RTS

INC16X: INC ERRS,X         ; saturates at 65535
        BNE IX1
        INC ERRS+1,X
        BNE IX1
        DEC ERRS,X
        DEC ERRS+1,X
IX1:    RTS

KEYCHK: LDA $C000
        BPL KC1
        STA $C010
        SEC
        RTS
KC1:    CLC
        RTS

; ---------------------------------------------------------------- results screen
SHOWSTAT:
        JSR HOME
        JSR PRINTI
        .aschi "RAMDIAG M1  "
        .byte 0
        JSR PRMODEL
        JSR PRINTI
        .byte $8D
        .aschi "ROM "
        .byte 0
        JSR PRVERS
        JSR PRINTI
        .aschi "   PASS "
        .byte 0
        LDA PASSN
        STA NUM
        LDA PASSN+1
        STA NUM+1
        STZ PADF
        JSR PRDEC
        LDA PASSKIND
        BNE SH1
        JSR PRINTI
        .aschi " QUICK"
        .byte 0
        BRA SH2
SH1:    JSR PRINTI
        .aschi " FULL"
        .byte 0
SH2:    JSR CROUT
        LDA MODE
        BNE SH3
        JSR PRINTI
        .aschi "NOW: "
        .byte 0
        LDX SPIDX
        JSR PRSPD
        JSR PRINTI
        .aschi " MAIN $"
        .byte 0
        LDX REGION
        LDA RLO,X
        JSR PRBYTE
        JSR PRINTI
        .aschi "00-$"
        .byte 0
        LDX REGION
        LDA RHI,X
        DEC A
        JSR PRBYTE
        JSR PRINTI
        .aschi "FF"
        .byte 0
SH3:    JSR PRINTI
        .byte $8D,$8D
        .aschi "CHIP         "
        .byte 0
        LDX #0
SH4:    PHX
        JSR PRINTI
        .aschi " "
        .byte 0
        TXA
        CLC
        ADC #3
        TAX
        JSR PRSPD          ; entries 3-5: speed names right-aligned, 7 wide
        PLX
        INX
        JSR NSPEEDS
        BCC SH4
        JSR CROUT
        LDX #0             ; rows: main bits 0-3, main bits 4-7
SH5:    PHX
        JSR PRINTI
        .aschi "MAIN "
        .byte 0
        JSR PRCHIP
        PLX
        PHX
        TXA
        BNE SH6
        JSR PRINTI
        .aschi " 0-3"
        .byte 0
        BRA SH7
SH6:    JSR PRINTI
        .aschi " 4-7"
        .byte 0
SH7:    LDY #0             ; speed columns
SH8:    PHY
        LDA TESTED,Y
        BNE SH9
        JSR PRINTI
        .aschi "       -"
        .byte 0
        BRA SH10
SH9:    PLY
        PLX
        PHX
        PHY
        TXA                ; counter index = (nib*3 + speed)*2
        ASL A
        STA T0
        TXA
        CLC
        ADC T0             ; nib*3
        STA T0
        TYA
        CLC
        ADC T0
        ASL A
        TAX
        LDA ERRS,X
        STA NUM
        LDA ERRS+1,X
        STA NUM+1
        JSR PRINTI
        .aschi "   "
        .byte 0
        LDA #1
        STA PADF
        JSR PRDEC
SH10:   PLY
        INY
        TYA
        TAX
        JSR NSPEEDS
        TXA
        TAY
        BCC SH8
        JSR CROUT
        PLX
        INX
        CPX #2
        BNE SH5
        JSR PRINTI
        .aschi "AUX: NOT TESTED IN THIS VERSION"
        .byte $8D,$8D
        .aschi "FAILED BITS: $"
        .byte 0
        LDA BITSM
        JSR PRBYTE
        JSR CROUT
        LDA FIRSTV
        BNE SH11
        JSR PRINTI
        .aschi "NO ERRORS"
        .byte 0
        BRA SH12
SH11:   JSR PRINTI
        .aschi "FIRST $"
        .byte 0
        LDA FADDR+1
        JSR PRBYTE
        LDA FADDR
        JSR PRBYTE
        JSR PRINTI
        .aschi " "
        .byte 0
        LDX FSPD
        JSR PRSPD
        JSR PRINTI
        .aschi " WROTE "
        .byte 0
        LDA FWR
        JSR PRBYTE
        JSR PRINTI
        .aschi " READ "
        .byte 0
        LDA FRD
        JSR PRBYTE
SH12:   JSR PRINTI
        .byte $8D,$8D,0
        LDA MODE
        BNE SH13
        JSR PRINTI
        .aschi "ANY KEY: STOP"
        .byte 0
        BRA SH15
SH13:   CMP #1
        BNE SH14
        JSR PRINTI
        .aschi "DONE.  ANY KEY: MENU"
        .byte 0
        BRA SH15
SH14:   JSR PRINTI
        .aschi "STOPPED.  ANY KEY: MENU"
        .byte 0
SH15:   JSR PRINTI
        .byte $8D
        .aschi "CTRL-RESET: QUIT (RAM IS OVERWRITTEN)"
        .byte $8D,0
        RTS

; X = next column index; C=1 when X is past the last speed column
NSPEEDS:
        LDA ACCEL
        BNE NP1
        CPX #1
        BRA NP2
NP1:    CPX #3
NP2:    RTS                ; CPX sets C when X >= limit

; ---------------------------------------------------------------- printing helpers
PRINTI: PLA                ; print the zero-terminated string after the JSR
        STA PP
        PLA
        STA PP+1
PI1:    INC PP
        BNE PI2
        INC PP+1
PI2:    LDA (PP)
        BEQ PI3
        JSR COUT
        BRA PI1
PI3:    LDA PP+1
        PHA
        LDA PP
        PHA
        RTS

; print string number X of the zero-separated list at PP
PRNTH:  LDY #0
PN1:    CPX #0
        BEQ PN3
PN2:    LDA (PP),Y
        INY
        CMP #0
        BNE PN2
        DEX
        BRA PN1
PN3:    LDA (PP),Y
        BEQ PN4
        JSR COUT
        INY
        BRA PN3
PN4:    RTS

PRMODEL:
        LDA #<MNAMES
        STA PP
        LDA #>MNAMES
        STA PP+1
        LDX MODEL
        BRA PRNTH

PRSPD:  LDA #<SNAMES
        STA PP
        LDA #>SNAMES
        STA PP+1
        BRA PRNTH

; chip name for main bits 0-3 (X=0) or 4-7 (X=1) on this model
PRCHIP: LDA MODEL
        ASL A
        ASL A
        STA T0
        TXA
        CLC
        ADC T0
        ASL A
        ASL A
        TAX
        LDY #4
PC1:    LDA CHIPS,X
        JSR COUT
        INX
        DEY
        BNE PC1
        RTS

PRVERS: LDX #0
PV1:    LDA VERS,X
        BEQ PV2
        JSR COUT
        INX
        BRA PV1
PV2:    CPX #0
        BNE PV3
        LDA #$BF           ; "?"
        JSR COUT
PV3:    RTS

PRYESNO:
        BEQ PY1
        JSR PRINTI
        .aschi "YES"
        .byte 0
        RTS
PY1:    JSR PRINTI
        .aschi "NO"
        .byte 0
        RTS

; X = 2*index into FRAMES: 5-wide count, or " NONE" on timeout
PRFRAME:
        LDA FRAMES,X
        STA NUM
        LDA FRAMES+1,X
        STA NUM+1
        AND NUM
        CMP #$FF
        BNE PF1
        JSR PRINTI
        .aschi " NONE"
        .byte 0
        RTS
PF1:    LDA #1
        STA PADF
        BRA PRDEC

; NUM in decimal; PADF=1: right-aligned in 5 characters, else no padding
PRDEC:  STZ T2
        LDX #0
PD1:    LDY #0
PD2:    LDA NUM
        SEC
        SBC DLO,X
        STA T0
        LDA NUM+1
        SBC DHI,X
        BCC PD3
        STA NUM+1
        LDA T0
        STA NUM
        INY
        BRA PD2
PD3:    CPX #4
        BEQ PD4
        TYA
        ORA T2
        BNE PD4
        LDA PADF
        BEQ PD5
        LDA #$A0
        BRA PD6
PD4:    LDA #1
        STA T2
        TYA
        ORA #$B0
PD6:    JSR COUT
PD5:    INX
        CPX #5
        BNE PD1
        RTS

GETKEY: LDA $C000
        BPL GETKEY
        STA $C010
        AND #$7F
        CMP #$61
        BCC GK1
        AND #$DF
GK1:    RTS

; ---------------------------------------------------------------- tables
VSTR:   .aschi "Version "
FCODE:  .byte $00,$40,$80,$C0
SPCODE: .byte $00,$80,$C0
NEEDH:  .byte $10,$B0
RLO:    .byte $20,$02
RHI:    .byte $C0,$B0
DLO:    .byte $10,$E8,$64,$0A,$01
DHI:    .byte $27,$03,$00,$00,$00
MNAMES: .aschi "ORIGINAL LASER 128"
        .byte 0
        .aschi "NEW LASER 128"
        .byte 0
        .aschi "LASER 128EX"
        .byte 0
        .aschi "LASER 128EX/2"
        .byte 0
        .aschi "UNKNOWN MODEL"
        .byte 0
SNAMES: .aschi "1 MHZ"
        .byte 0
        .aschi "2.3 MHZ"
        .byte 0
        .aschi "3.6 MHZ"
        .byte 0
        .aschi "  1 MHZ"
        .byte 0
        .aschi "2.3 MHZ"
        .byte 0
        .aschi "3.6 MHZ"
        .byte 0
; per model: main bits 0-3, main bits 4-7, aux bits 0-3, aux bits 4-7 (machines.md)
CHIPS:  .aschi "U65 U66 U67 U68 "
        .aschi "U36 U35 U39 U40 "
        .aschi "U8  U9  U7  U10 "
        .aschi "U8? U9? U7? U10?"
        .aschi "                "

; ---------------------------------------------------------------- state (moves with the code)
MODEL:  .byte 0            ; 0 original, 1 New 128, 2 128EX, 3 EX/2, 4 unknown
HASREG: .byte 0
ACCEL:  .byte 0
VERS:   .res 6
FRAMES: .res 8             ; frame counts at $C074 = $00, $40, $80, $C0
SPDSEL: .byte 0            ; 0 all, 1-3 one speed
TSEL:   .byte 0            ; 0 quick then full, 1 quick only
LOOPF:  .byte 1
SEED:   .byte 0
SPIDX:  .byte 0
MODE:   .byte 0            ; 0 running, 1 done, 2 stopped
; cleared by RUN (RESN bytes from ERRS)
ERRS:   .res 24            ; 16-bit counts, index (bank*2+nibble)*3+speed
BITSM:  .res 2             ; failed bits: main, aux
TESTED: .res 3
FIRSTV: .byte 0
FADDR:  .res 2
FWR:    .byte 0
FRD:    .byte 0
FSPD:   .byte 0
PASSN:  .res 2
PASSKIND: .byte 0
REGION: .byte 0
RESEND:
RESN = 39
