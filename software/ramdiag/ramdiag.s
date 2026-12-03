; RAMDIAG milestone 2: model detection, menu, and all 128K of system RAM at every speed.
; The build prepends zp.s and appends engine.s, the kernel image (KIMG, KPAGES) and the relocation table.
; Assembled twice (org $1000 and $A000); RELOC copies the program between the two 8K slots.
; Regions, tested in this order at each speed (RTYPE: 0 engine here, 1 language card, 2 zero page/stack,
; 3 aux via the kernel):
;   0 main $3000-$BFFF   (program in slot A, $1000-$2FFF)
;   1 main $0800-$9FFF   (program in slot B, $A000-$BFFF)
;   2 main $0200-$07FF   (includes the text screen: short, so the status is garbage only briefly)
;   3 main language card ($D000 bank 2, $D000 bank 1, $E000-$FFFF)
;   4 main $0000-$01FF   (no zero page, no stack: see RGZP)
;   5 aux $0000-$01FF
;   6 aux language card  (ALTZP on)
;   7 aux $0200-$BFFF    (kernel in the main language card, RAMRD/RAMWRT on)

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
        .aschi "RAMDIAG M3"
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
        LDA #$5A
        STA SEED
        JSR FIRSTSP
MAINLOOP:
        LDX #$FF
        TXS
        STA $C002          ; normal memory: RAMRD, RAMWRT, ALTZP off, ROM in the language card
        STA $C004
        STA $C008
        LDA $C082
        LDX REGION
        LDA NEEDH,X
        BEQ ML1            ; either slot will do
        CMP #>BASE
        BEQ ML1
        JMP RELOC          ; A = the slot this region needs; continues at MAINLOOP there
ML1:    STZ MODE
        JSR SHOWSTAT
        LDX SPIDX
        LDA #1
        STA TESTED,X
        JSR SETSPD
        LDX REGION
        LDA RBANK,X
        STA BANKV
        STZ ZTAG
        LDA RTYPE,X
        BEQ MT0
        CMP #1
        BEQ MT1
        CMP #2
        BEQ MT2
        JSR RGAUX
        BRA AFTER
MT0:    JSR RGMAIN
        BRA AFTER
MT1:    JSR RGLC
        BRA AFTER
MT2:    JMP RGZP           ; no stack: it comes back to AFTER by JMP
AFTER:  LDX #$FF
        TXS
        STA $C002
        STA $C004
        STA $C008
        LDA $C082
        JSR SLOW
        LDA STOPF
        BNE STOPPED
        INC REGION
        LDA REGION
        CMP #NREG
        BNE ML0
        STZ REGION
        JSR NEXTSPD
        BCC ML0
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
        BNE ML0
        INC PASSN+1
ML0:    JMP MAINLOOP
ML5:    LDA #1             ; done
        BRA ENDRUN
STOPPED:
        LDA #2
ENDRUN: STA MODE
        JSR SLOW
        JSR SHOWSTAT
RESULTWAIT:
        JSR GETKEY
        CMP #$45           ; E
        BNE RW1
        JSR SHOWLOG
        JSR GETKEY
        JSR SHOWSTAT
        BRA RESULTWAIT
RW1:    JMP MENU

; the error log: the first 20 errors (the first 4 of each region and speed)
SHOWLOG:
        JSR HOME
        JSR PRINTI
        .aschi "ERROR LOG: THE FIRST 20 ERRORS"
        .byte $8D,$8D,0
        LDA LOGN
        BNE SG0
        JSR PRINTI
        .aschi "NONE"
        .byte $8D,0
SG0:    STZ LI
SG1:    LDA LI
        CMP LOGN
        BCC SG2
        JSR PRINTI
        .byte $8D
        .aschi "ANY KEY: BACK"
        .byte 0
        RTS
SG2:    ASL A
        ASL A
        ASL A
        SEC
        SBC LI
        STA LOFF
        TAX
        LDA LOG,X
        AND #1
        BNE SG3
        JSR PRINTI
        .aschi "MAIN $"
        .byte 0
        BRA SG4
SG3:    JSR PRINTI
        .aschi "AUX  $"
        .byte 0
SG4:    LDX LOFF
        LDA LOG+2,X
        JSR PRBYTE
        LDX LOFF
        LDA LOG+1,X
        JSR PRBYTE
        JSR PRINTI
        .aschi " "
        .byte 0
        LDX LOFF
        LDA LOG+6,X
        CLC
        ADC #3
        TAX
        JSR PRSPD
        JSR PRINTI
        .aschi " "
        .byte 0
        LDA #<TNAMES
        STA PP
        LDA #>TNAMES
        STA PP+1
        LDX LOFF
        LDA LOG+5,X
        DEC A
        TAX
        JSR PRNTH
        JSR PRINTI
        .aschi " W "
        .byte 0
        LDX LOFF
        LDA LOG+3,X
        JSR PRBYTE
        JSR PRINTI
        .aschi " R "
        .byte 0
        LDX LOFF
        LDA LOG+4,X
        JSR PRBYTE
        LDX LOFF
        LDA LOG,X
        LSR A
        AND #3
        BEQ SG5
        PHA
        JSR PRINTI
        .aschi " LC"
        .byte 0
        PLA
        ORA #$B0
        JSR COUT
SG5:    JSR CROUT
        INC LI
        JMP SG1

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

; ---------------------------------------------------------------- region handlers
; engine inputs from the image's state; clears the engine's results
EPREP:  LDA SEED
        STA SEEDZ
        LDA PASSKIND
        STA KIND
        STZ EXECNOW
        LDX #BLKLEN-1
EP1:    STZ EBLK,X
        DEX
        BPL EP1
        RTS

; after the engine (C = stopped): copy its results out of zero page (whichever one is mapped) and merge
POST:   BCC PO1
        LDA #1
        STA STOPF
PO1:    LDX #BLKLEN-1
PO2:    LDA EBLK,X
        STA ZBLK,X
        DEX
        BPL PO2
        JMP MERGE

; 0: main RAM below or above the program
RGMAIN: LDX REGION
        LDA RLO,X
        STA LOP
        LDA RHI,X
        STA HIP
        JSR EPREP
        JSR ETEST
        JMP POST

; 1: a language card (BANKV 0 main, 1 aux): $D000 bank 2, $D000 bank 1, $E000-$FFFF
RGLC:   STZ SUBI
LS1:    LDX SUBI
        LDA SUBSW,X
        BNE LS2
        LDA $C083          ; read and write RAM, $D000 bank 2
        LDA $C083
        BRA LS3
LS2:    LDA $C08B          ; read and write RAM, $D000 bank 1
        LDA $C08B
LS3:    LDA BANKV
        BEQ LS4
        STA $C009          ; ALTZP on: aux zero page, stack and language card
LS4:    LDX SUBI
        LDA SUBLO,X
        STA LOP
        LDA SUBHI,X
        STA HIP
        LDA SUBTAG,X
        STA ZTAG
        JSR EPREP
        JSR ETEST
        JSR POST
        STA $C008
        LDA $C082
        LDA STOPF
        BNE LS5
        INC SUBI
        LDA SUBI
        CMP #3
        BNE LS1
LS5:    STZ ZTAG
        RTS

; 3: aux $0200-$BFFF: copy the kernel into the main language card and run it there
RGAUX:  LDA $C083          ; read and write RAM, $D000 bank 2
        LDA $C083
        LDA #<KIMG
        STA PTR
        LDA #>KIMG
        STA PTR+1
        STZ PP
        LDA #$D0
        STA PP+1
        LDX #KPAGES
        LDY #0
RA1:    LDA (PTR),Y
        STA (PP),Y
        INY
        BNE RA1
        INC PTR+1
        INC PP+1
        DEX
        BNE RA1
        LDX REGION
        LDA RLO,X
        STA LOP
        LDA RHI,X
        STA HIP
        JSR EPREP
        JSR $D000          ; KENTRY
        JSR POST
        LDA $C082
        RTS

; Add ZBLK to the counters for bank BANKV at speed SPIDX; keep the first failure (tagged with ZTAG).
MERGE:  LDA BANKV          ; index = bank*12 + nibble*6 + speed*2
        ASL A
        CLC
        ADC BANKV
        ASL A
        ASL A
        STA MTMP
        LDA SPIDX
        ASL A
        CLC
        ADC MTMP
        TAX
        LDA ERRS,X
        CLC
        ADC ZC0
        STA ERRS,X
        LDA ERRS+1,X
        ADC ZC0+1
        STA ERRS+1,X
        BCC MG1
        LDA #$FF
        STA ERRS,X
        STA ERRS+1,X
MG1:    TXA
        CLC
        ADC #6
        TAX
        LDA ERRS,X
        CLC
        ADC ZC1
        STA ERRS,X
        LDA ERRS+1,X
        ADC ZC1+1
        STA ERRS+1,X
        BCC MG2
        LDA #$FF
        STA ERRS,X
        STA ERRS+1,X
MG2:    LDX BANKV
        LDA BITSM,X
        ORA ZBITS
        STA BITSM,X
        LDA ZFV
        BEQ MG4
        LDA FIRSTV
        BNE MG4
        INC FIRSTV
        LDA ZFAD
        STA FADDR
        LDA ZFAD+1
        STA FADDR+1
        LDA ZFWR
        STA FWR
        LDA ZFRD
        STA FRD
        LDA SPIDX
        STA FSPD
        LDA BANKV
        STA FBANK
        LDA ZFX
        BEQ MG3
        LDA #$80
MG3:    ORA ZTAG
        STA FTAG
MG4:    LDA BANKV          ; whole-byte errors per bank
        ASL A
        TAX
        LDA BOTHS,X
        CLC
        ADC ZBOTH
        STA BOTHS,X
        LDA BOTHS+1,X
        ADC ZBOTH+1
        STA BOTHS+1,X
        BCC MG5
        LDA #$FF
        STA BOTHS,X
        STA BOTHS+1,X
MG5:    STZ MI             ; append the region's logged errors to LOG (7 bytes each, up to 20)
MG6:    LDA MI
        CMP ZLOGN
        BCS MG7
        LDA LOGN
        CMP #20
        BCS MG7
        ASL A
        ASL A
        ASL A
        SEC
        SBC LOGN
        TAX
        LDA MI
        ASL A
        ASL A
        CLC
        ADC MI
        TAY
        LDA ZTAG
        ASL A
        ORA BANKV
        STA LOG,X          ; flags: bit 0 aux, bits 1-2 language-card bank
        LDA ZLOG,Y
        STA LOG+1,X
        LDA ZLOG+1,Y
        STA LOG+2,X
        LDA ZLOG+2,Y
        STA LOG+3,X
        LDA ZLOG+3,Y
        STA LOG+4,X
        LDA ZLOG+4,Y
        STA LOG+5,X
        LDA SPIDX
        STA LOG+6,X
        INC LOGN
        INC MI
        BRA MG6
MG7:    RTS

; ---------------------------------------------------------------- zero page and stack (no stack used)
; 2 and 3: pages 0 and 1 of main (BANKV 0) or aux (ALTZP on). The address test and March C- as in the
; engine, but indexed by X through instructions whose page byte is patched (Z1-Z8), with all state in the
; program, and every "call" made with JMP. Entered by JMP; leaves by JMP AFTER.
RGZP:   LDA SEED
        STA ZSEED
        LDA PASSKIND
        STA ZKIND
        LDX #BLKLEN-1
RZ1:    STZ ZBLK,X
        DEX
        BPL RZ1
        STZ ZPAGE
        LDA BANKV
        BEQ ZPG
        STA $C009          ; ALTZP on
ZPG:    LDA ZPAGE
        STA Z1+2
        STA Z2+2
        STA Z3+2
        STA Z4+2
        STA Z5+2
        STA Z6+2
        STA Z7+2
        STA Z8+2
        STZ ZSTEP
ZNEXT:  LDX ZSTEP
        LDA ZKIND
        BNE ZN1
        CPX #2             ; quick: address test only
        BEQ ZPDONE
ZN1:    LDA ZSOP,X
        BEQ ZPDONE
        STA ZOP
        LDA ZSR,X
        STA ZEXPV
        LDA ZSW,X
        STA ZW
        INC ZSTEP
        LDA ZOP
        CMP #1
        BEQ ZOP1
        CMP #2
        BNE ZN2
        JMP ZOP2
ZN2:    CMP #3
        BNE ZN3
        JMP ZOP3
ZN3:    CMP #4
        BNE ZN4
        JMP ZOP4
ZN4:    CMP #5
        BNE ZN5
        JMP ZOP5
ZN5:    JMP ZOP6
ZPDONE: LDA ZPAGE
        BNE ZPFIN
        INC ZPAGE
        JMP ZPG
ZPFIN:  STA $C008          ; ALTZP off
        LDX #$FF
        TXS
        LDA $C000
        BPL ZF1
        STA $C010
        LDA #1
        STA STOPF
ZF1:    JSR MERGE
        JMP AFTER

ZOP1:   LDX #0             ; write the address pattern
ZW1:    TXA
        EOR ZPAGE
        EOR ZSEED
Z1:     STA $0100,X
        INX
        BNE ZW1
        JMP ZNEXT

ZOP2:   LDA #<ZR2
        STA ZERET
        LDA #>ZR2
        STA ZERET+1
        LDX #0             ; check the address pattern
ZR1:    TXA
        EOR ZPAGE
        EOR ZSEED
        STA ZEXPV
Z2:     LDA $0100,X
        CMP ZEXPV
        BEQ ZR2
        JMP ZERR
ZR2:    INX
        BNE ZR1
        JMP ZNEXT

ZOP3:   LDA ZW             ; fill
        LDX #0
Z3:     STA $0100,X
        INX
        BNE Z3
        JMP ZNEXT

ZOP4:   LDA #<ZU2          ; up: read and check, then write
        STA ZERET
        LDA #>ZU2
        STA ZERET+1
        LDX #0
Z4:     LDA $0100,X
        CMP ZEXPV
        BEQ ZU2
        JMP ZERR
ZU2:    LDA ZW
Z5:     STA $0100,X
        INX
        BNE Z4
        JMP ZNEXT

ZOP5:   LDA #<ZD2          ; down
        STA ZERET
        LDA #>ZD2
        STA ZERET+1
        LDX #$FF
Z6:     LDA $0100,X
        CMP ZEXPV
        BEQ ZD2
        JMP ZERR
ZD2:    LDA ZW
Z7:     STA $0100,X
        DEX
        CPX #$FF
        BNE Z6
        JMP ZNEXT

ZOP6:   LDA #<ZV2          ; verify
        STA ZERET
        LDA #>ZV2
        STA ZERET+1
        LDX #0
Z8:     LDA $0100,X
        CMP ZEXPV
        BEQ ZV2
        JMP ZERR
ZV2:    INX
        BNE Z8
        JMP ZNEXT

; A = read, ZEXPV = expected, X = offset: record into ZBLK, keep X, return through ZERET
ZERR:   STA ZRV
        EOR ZEXPV
        STA ZXR
        ORA ZBITS
        STA ZBITS
        LDA ZXR
        AND #$0F
        BEQ ZE1
        INC ZC0
        BNE ZE1
        INC ZC0+1
        BNE ZE1
        DEC ZC0
        DEC ZC0+1
ZE1:    LDA ZXR
        AND #$F0
        BEQ ZE2
        INC ZC1
        BNE ZE2
        INC ZC1+1
        BNE ZE2
        DEC ZC1
        DEC ZC1+1
ZE2:    LDA ZFV
        BNE ZE3
        INC ZFV
        STX ZFAD
        LDA ZPAGE
        STA ZFAD+1
        LDA ZEXPV
        STA ZFWR
        LDA ZRV
        STA ZFRD
ZE3:    LDA ZXR            ; both halves wrong
        AND #$0F
        BEQ ZE4
        LDA ZXR
        AND #$F0
        BEQ ZE4
        INC ZBOTH
        BNE ZE4
        INC ZBOTH+1
        BNE ZE4
        DEC ZBOTH
        DEC ZBOTH+1
ZE4:    LDA ZLOGN          ; log the first 4
        CMP #4
        BCS ZE5
        ASL A
        ASL A
        CLC
        ADC ZLOGN
        TAY
        TXA
        STA ZLOG,Y
        LDA ZPAGE
        STA ZLOG+1,Y
        LDA ZEXPV
        STA ZLOG+2,Y
        LDA ZRV
        STA ZLOG+3,Y
        LDA #4
        STA ZLOG+4,Y
        INC ZLOGN
ZE5:    JMP (ZERET)

; ---------------------------------------------------------------- relocation
; A = destination page ($10 or $A0). Copies 32 pages, adds the page delta to every byte listed in RTAB,
; and jumps to MAINLOOP in the new copy.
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
        LDX #32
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

; ---------------------------------------------------------------- results screen
SHOWSTAT:
        JSR HOME
        JSR PRINTI
        .aschi "RAMDIAG M3  "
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
        .aschi "  "
        .byte 0
        LDA #<RNAMES
        STA PP
        LDA #>RNAMES
        STA PP+1
        LDX REGION
        JSR PRNTH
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
        LDX #0             ; rows: main 0-3, main 4-7, aux 0-3, aux 4-7
SH5:    PHX
        CPX #2
        BCS SH5A
        JSR PRINTI
        .aschi "MAIN "
        .byte 0
        BRA SH5B
SH5A:   JSR PRINTI
        .aschi "AUX  "
        .byte 0
SH5B:   PLX
        PHX
        JSR PRCHIP
        PLX
        PHX
        TXA
        AND #1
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
        TXA                ; counter index = (row*3 + speed)*2
        ASL A
        STA T0
        TXA
        CLC
        ADC T0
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
        CPX #4
        BEQ SH5X
        JMP SH5
SH5X:   JSR PRINTI
        .byte $8D
        .aschi "FAILED BITS: MAIN $"
        .byte 0
        LDA BITSM
        JSR PRBYTE
        JSR PRINTI
        .aschi "  AUX $"
        .byte 0
        LDA BITSM+1
        JSR PRBYTE
        JSR PRINTI
        .byte $8D
        .aschi "WHOLE-BYTE ERRORS: MAIN "
        .byte 0
        LDA BOTHS
        STA NUM
        LDA BOTHS+1
        STA NUM+1
        STZ PADF
        JSR PRDEC
        JSR PRINTI
        .aschi " AUX "
        .byte 0
        LDA BOTHS+2
        STA NUM
        LDA BOTHS+3
        STA NUM+1
        JSR PRDEC
        JSR CROUT
        LDA FIRSTV
        BNE SH11
        JSR PRINTI
        .aschi "NO ERRORS"
        .byte $8D,0
        JMP SH12
SH11:   JSR PRINTI
        .aschi "FIRST ERROR: "
        .byte 0
        LDA FBANK
        BNE SH11A
        JSR PRINTI
        .aschi "MAIN $"
        .byte 0
        BRA SH11B
SH11A:  JSR PRINTI
        .aschi "AUX $"
        .byte 0
SH11B:  LDA FADDR+1
        JSR PRBYTE
        LDA FADDR
        JSR PRBYTE
        JSR PRINTI
        .aschi " "
        .byte 0
        LDX FSPD
        JSR PRSPD
        JSR CROUT
        LDA FTAG
        BPL SH11C
        JSR PRINTI
        .aschi "CODE FETCH: WANTED "
        .byte 0
        BRA SH11D
SH11C:  JSR PRINTI
        .aschi "WROTE "
        .byte 0
SH11D:  LDA FWR
        JSR PRBYTE
        LDA FTAG
        BPL SH11E
        JSR PRINTI
        .aschi " GOT "
        .byte 0
        BRA SH11F
SH11E:  JSR PRINTI
        .aschi " READ "
        .byte 0
SH11F:  LDA FRD
        JSR PRBYTE
        LDA FTAG
        AND #3
        BEQ SH11G
        PHA
        JSR PRINTI
        .aschi " LC BANK "
        .byte 0
        PLA
        ORA #$B0
        JSR COUT
SH11G:  JSR CROUT
SH12:   LDA MODE           ; the diagnosis, on the final screen
        BEQ SH12A
        JSR CROUT
        JSR DIAG
SH12A:  JSR CROUT
        LDA MODE
        BNE SH13
        JSR PRINTI
        .aschi "ANY KEY: STOP"
        .byte 0
        BRA SH15
SH13:   CMP #1
        BNE SH14
        JSR PRINTI
        .aschi "DONE.  E: ERROR LOG  OTHER KEY: MENU"
        .byte 0
        BRA SH15
SH14:   JSR PRINTI
        .aschi "STOPPED. E: ERROR LOG  OTHER KEY: MENU"
        .byte 0
SH15:   JSR PRINTI
        .byte $8D
        .aschi "CTRL-RESET: QUIT (RAM IS OVERWRITTEN)"
        .byte $8D,0
        RTS

; ---------------------------------------------------------------- diagnosis (milestone 3)
; From the counts: at which tested speeds there were errors (FSP, bits 1/2/4 = 1/2.3/3.6 MHz), which rows (chips)
; have errors, and which banks show whole-byte errors (WMASK: both chips failing and whole-byte errors at least a
; quarter of the larger chip's count; on the 128EX a slow chip makes a whole bank fail, so no chip is named then).
DIAG:   STZ FSP
        STZ TSP
        STZ SROW
        STZ WMASK
        STZ DGR
DG1:    LDX DGR            ; RT[row] = errors over all speeds (saturating)
        STZ RTLO,X
        STZ RTHI,X
        STZ DGS
DG2:    LDA DGR            ; X = (row*3 + speed)*2
        ASL A
        CLC
        ADC DGR
        CLC
        ADC DGS
        ASL A
        TAX
        LDA ERRS,X
        ORA ERRS+1,X
        BEQ DG4
        LDY DGS
        LDA BITTAB,Y
        ORA FSP
        STA FSP
        LDY DGR
        LDA RTLO,Y
        CLC
        ADC ERRS,X
        STA RTLO,Y
        LDA RTHI,Y
        ADC ERRS+1,X
        STA RTHI,Y
        BCC DG4
        LDA #$FF
        STA RTLO,Y
        STA RTHI,Y
DG4:    INC DGS
        LDA DGS
        CMP #3
        BNE DG2
        INC DGR
        LDA DGR
        CMP #4
        BNE DG1
        LDX #2             ; TSP: the speeds tested
DG5:    LDA TESTED,X
        BEQ DG6
        LDA BITTAB,X
        ORA TSP
        STA TSP
DG6:    DEX
        BPL DG5
        LDA FSP
        BNE DG7
        JSR PRINTI
        .aschi "DIAGNOSIS: NO ERRORS FOUND."
        .byte $8D,0
        RTS
DG7:    STZ DGB            ; whole-byte banks
DG8:    LDA DGB
        ASL A
        TAY                ; Y = the bank's first row
        LDA RTLO,Y
        ORA RTHI,Y
        BEQ DG10
        LDA RTLO+1,Y
        ORA RTHI+1,Y
        BEQ DG10
        LDA RTLO,Y         ; M = the larger row count
        STA MLO
        LDA RTHI,Y
        STA MHI
        LDA RTHI+1,Y
        CMP MHI
        BCC DG9
        BNE DG8A
        LDA RTLO+1,Y
        CMP MLO
        BCC DG9
DG8A:   LDA RTLO+1,Y
        STA MLO
        LDA RTHI+1,Y
        STA MHI
DG9:    LDA DGB            ; W = whole-byte errors x 4
        ASL A
        TAX
        LDA BOTHS,X
        STA WLO
        LDA BOTHS+1,X
        STA WHI
        ASL WLO
        ROL WHI
        BCS DGW
        ASL WLO
        ROL WHI
        BCS DGW
        LDA WHI            ; W >= M: a whole-byte bank
        CMP MHI
        BCC DG10
        BNE DGW
        LDA WLO
        CMP MLO
        BCC DG10
DGW:    LDX DGB
        LDA BITTAB,X
        ORA WMASK
        STA WMASK
DG10:   INC DGB
        LDA DGB
        CMP #2
        BEQ DG10X
        JMP DG8
DG10X:
        LDX #0             ; SROW: chips with errors, outside whole-byte banks
DG11:   LDA RTLO,X
        ORA RTHI,X
        BEQ DG12
        TXA
        LSR A
        TAY
        LDA BITTAB,Y
        AND WMASK
        BNE DG12
        LDA BITTAB,X
        ORA SROW
        STA SROW
DG12:   INX
        CPX #4
        BNE DG11
        JSR PRINTI         ; line 1: when
        .aschi "DIAGNOSIS: ERRORS "
        .byte 0
        LDA FSP
        AND #1
        BEQ DGL1
        JMP DGA            ; at 1 MHz
DGL1:   LDA TSP
        AND #1
        BNE DGL2
        JMP DGU            ; 1 MHz not tested
DGL2:
        LDA #1
        STA TIMING
        LDA FSP
        CMP #4
        BNE DGT1
        JSR PRINTI
        .aschi "ONLY AT 3.6 MHZ"
        .byte $8D,0
        JMP DGP
DGT1:   CMP #2
        BNE DGT2
        JSR PRINTI
        .aschi "ONLY AT 2.3 MHZ"
        .byte $8D,0
        JMP DGP
DGT2:   JSR PRINTI
        .aschi "ONLY ABOVE 1 MHZ"
        .byte $8D,0
        JMP DGP
DGA:    STZ TIMING
        LDA TSP
        CMP #1
        BNE DGA1
        JSR PRINTI
        .aschi "AT 1 MHZ"
        .byte $8D,0
        JMP DGP
DGA1:   JSR PRINTI
        .aschi "AT 1 MHZ TOO"
        .byte $8D,0
        JMP DGP
DGU:    LDA #2
        STA TIMING
        JSR PRINTI
        .aschi "(1 MHZ NOT TESTED)"
        .byte $8D,0
DGP:    LDA WMASK          ; whole-byte banks
        BNE DGP0
        JMP DGS1
DGP0:
        JSR PRINTI
        .aschi "WHOLE BYTES IN "
        .byte 0
        LDA WMASK
        CMP #2
        BEQ DGW2
        JSR PRINTI
        .aschi "MAIN"
        .byte 0
        LDA WMASK
        CMP #3
        BNE DGW3
        JSR PRINTI
        .aschi " AND "
        .byte 0
DGW2:   JSR PRINTI
        .aschi "AUX"
        .byte 0
DGW3:   JSR PRINTI
        .aschi ":"
        .byte $8D,0
        LDA TIMING
        CMP #1
        BNE DGW4
        JSR PRINTI
        .aschi "RAM TOO SLOW OR TIMING: TRY -10 RAM."
        .byte $8D,0
        JMP DGS1
DGW4:   CMP #2
        BEQ DGW5
        JSR PRINTI
        .aschi "NOT ONE CHIP: BUFFER, ADDRESS, CONTROL."
        .byte $8D,0
        JMP DGS1
DGW5:   JSR PRINTI
        .aschi "NOT ONE CHIP. TEST AT 1 MHZ TOO."
        .byte $8D,0
DGS1:   LDA SROW           ; single chips
        BNE DGS2
        RTS
DGS2:   LDX #0             ; exactly one chip?
        LDY #0
DGS3:   LSR A
        BCC DGS4
        INY
        STX DGR            ; (the last one found)
DGS4:   INX
        CPX #4
        BNE DGS3
        CPY #1
        BEQ DGS5
        JSR PRINTI
        .aschi "IN SEVERAL CHIPS: "
        .byte 0
        LDA TIMING
        CMP #1
        BNE DGS2A
        JSR PRINTI
        .aschi "RAM TOO SLOW."
        .byte $8D,0
        RTS
DGS2A:  JSR PRINTI
        .aschi "SEE THE COUNTS."
        .byte $8D,0
        RTS
DGS5:   JSR PRINTI
        .aschi "IN "
        .byte 0
        LDA DGR
        CMP #2
        BCS DGS6
        JSR PRINTI
        .aschi "MAIN "
        .byte 0
        BRA DGS7
DGS6:   JSR PRINTI
        .aschi "AUX "
        .byte 0
DGS7:   LDX DGR
        JSR PRCHIPT
        JSR PRINTI
        .aschi " ONLY:"
        .byte $8D,0
        LDA TIMING
        CMP #1
        BNE DGS8
        JSR PRINTI
        .aschi "THAT CHIP IS TOO SLOW. TRY A -10 PART."
        .byte $8D,0
        RTS
DGS8:   CMP #2
        BEQ DGS9
        JSR PRINTI
        .aschi "REPLACE THAT CHIP (FAILED BITS $"
        .byte 0
        LDA DGR
        LSR A
        TAX
        LDA BITSM,X
        LDY DGR            ; only this chip's half of the bank's failed bits
        LDX NIBMSK,Y
        STX MLO
        AND MLO
        JSR PRBYTE
        JSR PRINTI
        .aschi ")."
        .byte $8D,0
        RTS
DGS9:   JSR PRINTI
        .aschi "TEST AT 1 MHZ TOO TO TELL MORE."
        .byte $8D,0
        RTS

; chip name for row X without trailing spaces, or "BITS 0-3" / "BITS 4-7" if the model's map is unknown
PRCHIPT:
        LDA MODEL
        ASL A
        ASL A
        STA T0
        TXA
        CLC
        ADC T0
        ASL A
        ASL A
        TAY
        LDA CHIPS,Y
        CMP #$A0
        BNE PCT1
        TXA
        AND #1
        BNE PCT0
        JSR PRINTI
        .aschi "BITS 0-3"
        .byte 0
        RTS
PCT0:   JSR PRINTI
        .aschi "BITS 4-7"
        .byte 0
        RTS
PCT1:   LDX #4
PCT2:   LDA CHIPS,Y
        CMP #$A0
        BEQ PCT3
        JSR COUT
        INY
        DEX
        BNE PCT2
PCT3:   RTS

; X = next column index; C=1 when X is past the last speed column
NSPEEDS:
        LDA ACCEL
        BNE NP1
        CPX #1
        BRA NP2
NP1:    CPX #3
NP2:    RTS                ; CPX sets C when X >= limit

; ---------------------------------------------------------------- screen output
; Written straight into text page 1. The tests overwrite zero page, the stack and the screen holes, where
; the ROM's output routines keep their state, so RAMDIAG never calls the ROM. COUT keeps A, X and Y.
HOME:   LDA $C051          ; text, page 1, 40 columns, primary characters
        LDA $C054
        STA $C00C
        STA $C000
        STA $C00E
        LDX #0
        LDA #$A0
HM1:    STA $0400,X
        STA $0500,X
        STA $0600,X
        STA $0700,X
        INX
        BNE HM1
        STZ CROW
        STZ CCOL
        RTS

CROUT:  LDA #$8D
COUT:   PHA
        PHY
        CMP #$8D
        BEQ CO2
        LDY CROW
        CPY #24
        BCS CO3            ; below the screen: dropped
        PHA
        LDA ROWLO,Y
        STA SCRP
        LDA ROWHI,Y
        STA SCRP+1
        PLA
        LDY CCOL
        STA (SCRP),Y
        INC CCOL
        LDA CCOL
        CMP #40
        BCC CO3
CO2:    STZ CCOL
        INC CROW
CO3:    PLY
        PLA
        RTS

PRBYTE: PHA
        LSR A
        LSR A
        LSR A
        LSR A
        JSR PRHEX
        PLA
        AND #$0F
PRHEX:  ORA #$B0
        CMP #$BA
        BCC PH1
        ADC #6             ; C=1: +7, "A"-"F"
PH1:    JMP COUT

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

; chip name for row X (0 main bits 0-3, 1 main 4-7, 2 aux 0-3, 3 aux 4-7) on this model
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
NREG = 8
VSTR:   .aschi "Version "
FCODE:  .byte $00,$40,$80,$C0
SPCODE: .byte $00,$80,$C0
; per region: handler type, bank, slot needed ($00 either), pages (types 0 and 3)
RTYPE:  .byte 0,0,0,1,2,2,1,3
RBANK:  .byte 0,0,0,0,0,1,1,1
NEEDH:  .byte $10,$A0,0,0,0,0,0,0
RLO:    .byte $30,$08,$02,0,0,0,0,$02
RHI:    .byte $C0,$A0,$08,0,0,0,0,$C0
; language card parts: switch (0 bank 2, 1 bank 1), pages, first-error tag
SUBSW:  .byte 0,1,1
SUBLO:  .byte $D0,$D0,$E0
SUBHI:  .byte $E0,$E0,$00
SUBTAG: .byte 2,1,0
; zero page/stack sequence: op (1 write address, 2 check address, 3 fill, 4 up, 5 down, 6 verify), read, write
ZSOP:   .byte 1,2,3,4,4,5,5,6,3,4,4,5,5,6,0
ZSR:    .byte 0,0,0,$00,$FF,$00,$FF,$00,0,$55,$AA,$55,$AA,$55,0
ZSW:    .byte 0,0,$00,$FF,$00,$FF,$00,0,$55,$AA,$55,$AA,$55,0,0
BITTAB: .byte 1,2,4,8
NIBMSK: .byte $0F,$F0,$0F,$F0
ROWLO:  .byte $00,$80,$00,$80,$00,$80,$00,$80,$28,$A8,$28,$A8,$28,$A8,$28,$A8
        .byte $50,$D0,$50,$D0,$50,$D0,$50,$D0
ROWHI:  .byte $04,$04,$05,$05,$06,$06,$07,$07,$04,$04,$05,$05,$06,$06,$07,$07
        .byte $04,$04,$05,$05,$06,$06,$07,$07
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
TNAMES: .aschi "ADDR "
        .byte 0
        .aschi "MARCH"
        .byte 0
        .aschi "CODE "
        .byte 0
        .aschi "ZP   "
        .byte 0
RNAMES: .aschi "MAIN $3000-$BFFF"
        .byte 0
        .aschi "MAIN $0800-$9FFF"
        .byte 0
        .aschi "MAIN $0200-$07FF (SCREEN)"
        .byte 0
        .aschi "MAIN LANGUAGE CARD"
        .byte 0
        .aschi "MAIN $0000-$01FF"
        .byte 0
        .aschi "AUX $0000-$01FF"
        .byte 0
        .aschi "AUX LANGUAGE CARD"
        .byte 0
        .aschi "AUX $0200-$BFFF"
        .byte 0
; per model: main bits 0-3, main bits 4-7, aux bits 0-3, aux bits 4-7 (machines.md)
CHIPS:  .aschi "U65 U66 U67 U68 "
        .aschi "U36 U35 U39 U40 "
        .aschi "U8  U9  U7  U10 "
        .aschi "U8? U9? U7? U10?"
        .aschi "                "

; ---------------------------------------------------------------- state (moves with the code)
FSP:    .byte 0            ; diagnosis work
TSP:    .byte 0
SROW:   .byte 0
WMASK:  .byte 0
DGR:    .byte 0
DGS:    .byte 0
DGB:    .byte 0
MLO:    .byte 0
MHI:    .byte 0
WLO:    .byte 0
WHI:    .byte 0
TIMING: .byte 0
RTLO:   .res 4
RTHI:   .res 4
CROW:   .byte 0            ; output position
CCOL:   .byte 0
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
BANKV:  .byte 0            ; bank of the region being tested
ZTAG:   .byte 0            ; first-error tag for it (1, 2: language card bank)
SUBI:   .byte 0
MTMP:   .byte 0
; zero page/stack test state (all outside pages 0 and 1)
ZSEED:  .byte 0
ZKIND:  .byte 0
ZPAGE:  .byte 0
ZSTEP:  .byte 0
ZOP:    .byte 0
ZW:     .byte 0
ZEXPV:  .byte 0
ZRV:    .byte 0
ZXR:    .byte 0
ZERET:  .res 2
; results of one region, same layout as EBLK
ZBLK:
ZC0:    .res 2
ZC1:    .res 2
ZBITS:  .byte 0
ZFV:    .byte 0
ZFAD:   .res 2
ZFWR:   .byte 0
ZFRD:   .byte 0
ZFX:    .byte 0
ZBOTH:  .res 2
ZLOGN:  .byte 0
ZLOG:   .res 20
MI:     .byte 0
LI:     .byte 0
LOFF:   .byte 0
LOG:    .res 140           ; 20 x (flags, address low, high, written, read, test, speed)
; cleared by RUN (RESN bytes from ERRS)
ERRS:   .res 24            ; 16-bit counts, index (bank*2+nibble)*3+speed
BITSM:  .res 2             ; failed bits: main, aux
TESTED: .res 3
FIRSTV: .byte 0
FADDR:  .res 2
FWR:    .byte 0
FRD:    .byte 0
FSPD:   .byte 0
FBANK:  .byte 0
FTAG:   .byte 0            ; bit 7: execution test; 1, 2: language card bank
PASSN:  .res 2
PASSKIND: .byte 0
REGION: .byte 0
STOPF:  .byte 0
BOTHS:  .res 4             ; whole-byte errors: main, aux
LOGN:   .byte 0
RESEND:
RESN = 47
