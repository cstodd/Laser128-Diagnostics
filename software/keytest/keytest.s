; KEYTEST: the Laser 128 keyboard, key by key (docs/keyboard-video-design.md).
; Guided test: each key flashes on a map; press it. Per key: OK, DOUBLE (more than one code from one press: a
; second code while the key is still held, within BOUNCE frames, or within TAIL frames of release), WRONG (another
; code), NONE (nothing within NONEWAIT frames: skipped), STUCK (still held after MAXHOLD frames). Time is counted
; in video frames from the VBL flag $C019. $C010 bit 7 = a key is held (Tech Ref v1 Table 6.3).
; Free mode: shows every code, its key names, whether a key is held and the Apple keys, and counts doubles.
; build.py adds: the zero-page names, the key tables (NSTEPS, SKEY, SKIND, SE1, SE2, SPROMPT, SSHORT; NKEYS, KX,
; KY, KLEN, KOFF, KLAB), the code-name table (CNAMES) and RAMDIAG's screen routines. Runs at $2000. Calls no ROM routine.

NONEWAIT = 600     ; 10 s
BOUNCE = 30        ; a second code within 0.5 s of the press, key still held, is a bounce
TAIL = 6           ; a code within 0.1 s after release is a bounce too
MAXHOLD = 300      ; held 5 s: stuck
FIRSTROW = 3       ; the map: screen rows 3-8
PROMPTROW = 11

START:  SEI
        CLD
        LDX #$FF
        TXS
        STA $C000          ; 80STORE, RAMRD, RAMWRT, ALTZP off; 40 columns
        STA $C002
        STA $C004
        STA $C008
        STA $C00C
        STA $C00F          ; alternate characters: MouseText (triangles, arrows) and inverse lower case
        LDA $C082
        LDA $03F3          ; spoil the power-up byte: Ctrl-Reset reboots
        EOR #$5A
        STA $03F4
MENU:   LDX #$FF
        TXS
        STX FLKEY          ; no key flashing
        JSR KHOME
        JSR PRINTI
        .aschi "KEYTEST: THE LASER 128 KEYBOARD"
        .byte $8D,$8D
        .aschi "TURN CAPS LOCK OFF (LIGHT OUT)."
        .byte $8D,$8D
        .aschi "PRESS EACH KEY WHEN IT FLASHES ON THE"
        .byte $8D
        .aschi "MAP, ONCE, FOR ABOUT HALF A SECOND."
        .byte $8D
        .aschi "A KEY THAT DOES NOTHING IS SKIPPED"
        .byte $8D
        .aschi "AFTER 10 SECONDS. A WRONG KEY DOESN'T"
        .byte $8D
        .aschi "COUNT: JUST PRESS THE RIGHT ONE."
        .byte $8D,$8D
        .aschi "RETURN: START THE TEST"
        .byte $8D
        .aschi "F:      FREE MODE (SHOW EVERY KEY)"
        .byte $8D,$8D
        .aschi "CTRL-RESET: QUIT"
        .byte $8D,0
MN1:    JSR GETKEY
        CMP #$0D
        BEQ GUIDED
        CMP #$46           ; F
        BNE MN1
        JMP FREE

; ---------------------------------------------------------------- guided test
GUIDED: JSR KHOME
        JSR PRINTI
        .aschi "KEYTEST: PRESS THE FLASHING KEY"
        .byte $8D,0
        LDX #0             ; the map, all keys normal
GD1:    STX KI
        LDA #0
        JSR DRAWKEY
        LDX KI
        INX
        CPX #NKEYS
        BNE GD1
        LDX #NSTEPS-1      ; clear the results
GD2:    STZ RES,X
        STZ RGOT,X
        STZ REXTRA,X
        DEX
        BPL GD2
        STZ STEP
        STZ RETRIES
GD3:    JSR DOSTEP
        INC STEP
        LDA STEP
        CMP #NSTEPS
        BNE GD3
        JMP SUMMARY

;the screen cleared, alternate characters on (RAMDIAG's HOME selects the primary set)
KHOME:  JSR HOME
        STA $C00F
        RTS

; draw map key X: A = 0 normal, 1 inverse. Flashing is done in software (TICK), because the alternate
; character set, which has MouseText, has no flashing characters.
DRAWKEY:
        STA DMODE
        LDA KY,X
        STA DROW
        LDA KX,X
        STA DCOL
        LDA KLEN,X
        STA DLEN
        LDA KOFF,X         ; label offset in KLAB
        STA DOFF
DK1:    LDY DOFF
        LDA KLAB,Y
        JSR CHARMODE
        LDY DROW
        LDX DCOL
        JSR PUTAT
        INC DOFF
        INC DCOL
        DEC DLEN
        BNE DK1
        RTS

; A = label byte -> screen code for DMODE (0 normal, 1 inverse). Bytes below $80 are MouseText glyphs, shown
; as they are (there is no inverse MouseText; their labels carry a blank that turns inverse instead).
CHARMODE:
        CMP #$80
        BCC CM9
        LDX DMODE
        BEQ CM9
        AND #$7F
        CMP #$40           ; inverse: $20-$3F stays
        BCC CM9
        CMP #$60           ; $60-$7F stays (inverse lower case and ` in the alternate set)
        BCS CM9
        AND #$1F           ; $40-$5F -> $00-$1F
CM9:    RTS

; store A at column X, row Y of text page 1
PUTAT:  PHA
        LDA ROWLO,Y
        STA SCRP
        LDA ROWHI,Y
        STA SCRP+1
        TXA
        TAY
        PLA
        STA (SCRP),Y
        RTS

; one step of the guided test. A wrong code doesn't end the step: it is shown, and the test waits for the right
; key again (a slip mustn't throw the test off). The step ends as WRONG only if 10 s pass after a wrong code with
; no right one. Kind 3 (CAPS LOCK) never looks at $C010: a latched CAPS LOCK may read as a held key.
DOSTEP: LDX STEP
        LDA SKEY,X
        STA KI
        LDA SKIND,X
        STA KIND
        LDA #PROMPTROW     ; the prompt
        STA CROW
        STZ CCOL
        JSR CLRLINES
        LDA #PROMPTROW
        STA CROW
        STZ CCOL
        JSR PRINTI
        .aschi "KEY "
        .byte 0
        LDA STEP
        INC A
        STA NUM
        STZ NUM+1
        STZ PADF
        JSR PRDEC
        JSR PRINTI
        .aschi " OF "
        .byte 0
        LDA #NSTEPS
        STA NUM
        JSR PRDEC
        JSR PRINTI
        .aschi ": PRESS"
        .byte $8D,0
        LDX STEP
        LDA SPROMPTL,X
        STA PP
        LDA SPROMPTH,X
        STA PP+1
        LDX #0
        JSR PRNTH
        JSR CROUT
        STZ WRONGN
        LDX KI             ; the key flashes (TICK)
        STX FLKEY
        STZ FLCNT
        LDA #1
        STA FLPH
        JSR DRAWKEY
        STZ FRAMES
        STZ FRAMES+1
        LDA KIND
        CMP #3
        BEQ DS2
DS1:    JSR TICK           ; wait until no key is held (up to 3 s)
        LDA FRAMES
        CMP #180
        BCS DS2
        JSR HELD
        BMI DS1
DS2:    BIT $C010          ; clear the strobe
DSW:    STZ FRAMES         ; (again after a wrong key: 10 s more)
        STZ FRAMES+1
        STZ EXTRA
        STZ HOLDF
        LDA #$FF
        STA GOT
DS3:    JSR TICK           ; wait for the press
        LDA FRAMES+1
        CMP #>NONEWAIT
        BCC DS4
        LDA FRAMES
        CMP #<NONEWAIT
        BCC DS4
        LDA WRONGN         ; time's up: WRONG if a wrong code came, else NONE
        BEQ DS3B
        LDA WRONGC
        STA GOT
        LDA #2
        JMP DSEND
DS3B:   LDA #4
        JMP DSEND
DS4:    LDA KIND
        CMP #1
        BEQ DS5
        CMP #2
        BEQ DS5
        LDA $C000
        BMI DS4D
        JMP DS3
DS4D:   AND #$7F
        STA GOT
        LDX STEP
        CMP SE1,X
        BEQ DS6
        CMP SE2,X
        BEQ DS6
        STA WRONGC         ; a wrong code: say so, wait for the key to be let go, then wait again
        INC WRONGN
        INC RETRIES
        BNE DS4A
        DEC RETRIES        ; (stays at 255)
DS4A:   BIT $C010
        JSR SHOWWRONG
        STZ FRAMES
        STZ FRAMES+1
DS4B:   JSR TICK
        LDA FRAMES         ; at least 1/3 s
        CMP #20
        BCC DS4B
        LDA KIND
        CMP #3
        BEQ DS4C
        LDA FRAMES+1       ; at most about 4 s
        BNE DS4C
        JSR HELD
        BMI DS4B
DS4C:   BIT $C010
        JMP DSW
DS5:    JSR APPLE
        BMI DS5A
        JMP DS3
DS5A:
        LDA #$80           ; the Apple key is down
        STA ALAST
DS6:    BIT $C010          ; clear the strobe
        STZ FRAMES
        STZ FRAMES+1
        LDA KIND
        CMP #3
        BNE DS7
DS6A:   JSR TICK           ; CAPS LOCK steps: no hold time; count codes in the next 1/3 s
        JSR NEWCODE
        BCC DS6B
        INC EXTRA
DS6B:   LDA FRAMES
        CMP #20
        BCC DS6A
        BRA DS13
DS7:    JSR TICK           ; while held: count extra codes
        LDA FRAMES+1
        CMP #>MAXHOLD
        BCC DS8
        LDA FRAMES
        CMP #<MAXHOLD
        BCC DS8
        LDA #5             ; STUCK
        JMP DSEND
DS8:    JSR NEWCODE
        BCC DS9
        LDA FRAMES+1       ; within BOUNCE frames of the press: a bounce
        BNE DS9
        LDA FRAMES
        CMP #BOUNCE
        BCS DS9
        INC EXTRA
DS9:    JSR HELD
        BMI DS7
        LDA FRAMES         ; released: the hold time
        STA HOLDF
        STZ FRAMES
        STZ FRAMES+1
DS10:   JSR TICK           ; TAIL frames after release
        JSR NEWCODE
        BCC DS11
        INC EXTRA
DS11:   LDA FRAMES
        CMP #TAIL
        BCC DS10
DS13:   LDA EXTRA          ; the verdict (the code is right to get here)
        BEQ DS14
        LDA #3             ; DOUBLE
        BRA DSEND
DS14:   LDA #1             ; OK
DSEND:  LDX STEP
        STA RES,X
        LDA GOT
        STA RGOT,X
        LDA EXTRA
        STA REXTRA,X
        LDA #$FF           ; stop flashing
        STA FLKEY
        LDA RES,X          ; the map: inverse when OK, normal otherwise
        CMP #1
        BEQ DSE1
        LDA #0
DSE1:   LDX KI
        JSR DRAWKEY
        LDY #PROMPTROW+3   ; feedback line
        JSR CLRROW
        LDA #PROMPTROW+3
        STA CROW
        STZ CCOL
        JSR PRINTI
        .aschi "LAST: "
        .byte 0
        LDX STEP
        JSR PRSHORT
        JSR PRINTI
        .aschi " "
        .byte 0
        LDX STEP
        LDA RES,X
        JSR PRRES
        LDX STEP
        LDA RES,X
        CMP #1
        BNE DSE2
        LDA HOLDF
        BEQ DSE2
        JSR PRINTI
        .aschi ", HELD "
        .byte 0
        LDA HOLDF
        STA NUM
        STZ NUM+1
        STZ PADF
        JSR PRDEC
        JSR PRINTI
        .aschi "/60 S"
        .byte 0
DSE2:   RTS

; "WRONG KEY $xx" on the line below the prompt, with the names of the keys that send it
SHOWWRONG:
        LDY #PROMPTROW+2
        JSR CLRROW
        LDA #PROMPTROW+2
        STA CROW
        STZ CCOL
        JSR PRINTI
        .aschi "WRONG KEY $"
        .byte 0
        LDA WRONGC
        JSR PRBYTE
        JSR PRINTI
        .aschi ": TRY AGAIN (10 S: SKIP)"
        .byte 0
        RTS

; N flag: a key (or this step's Apple key) is held now. Reading $C010 also clears the strobe, so NEWCODE is
; always checked first.
HELD:   LDA KIND
        BEQ HC
        CMP #3
        BNE APPLE
HC:     LDA $C010
        RTS
APPLE:  CMP #1
        BNE AP2
        LDA $C061          ; open Apple
        RTS
AP2:    LDA $C062          ; closed Apple
        RTS

; C=1 if a new code (or a new press of this step's Apple key) arrived
NEWCODE:
        LDA KIND
        BEQ NC0
        CMP #3
        BNE NC2
NC0:    LDA $C000
        BPL NC1
        BIT $C010
        SEC
        RTS
NC1:    CLC
        RTS
NC2:    JSR APPLE          ; Apple key: a new press = up then down again
        AND #$80
        CMP ALAST
        STA ALAST
        BEQ NC1
        CMP #$80
        BNE NC1
        SEC
        RTS

; count video frames: one per falling edge of $C019 bit 7
TICK:   LDA $C019
        AND #$80
        CMP VLAST
        BEQ TK1
        STA VLAST
        CMP #0
        BNE TK1
        INC FRAMES
        BNE TK0
        INC FRAMES+1
TK0:    LDA FLKEY          ; flash the key being asked for: 16 frames each way
        BMI TK1
        INC FLCNT
        LDA FLCNT
        CMP #16
        BCC TK1
        STZ FLCNT
        PHX
        PHY
        LDA FLPH
        EOR #1
        STA FLPH
        LDX FLKEY
        JSR DRAWKEY
        PLY
        PLX
TK1:    RTS

; clear rows PROMPTROW..PROMPTROW+2 (the LAST line below stays until the next verdict)
CLRLINES:
        LDY #PROMPTROW
CL1:    JSR CLRROW
        INY
        CPY #PROMPTROW+3
        BNE CL1
        RTS

; clear row Y (Y kept)
CLRROW: LDX #39
CL2:    LDA #$A0
        PHY
        JSR PUTAT
        PLY
        DEX
        BPL CL2
        RTS

; short name of step X (for the summary and feedback)
PRSHORT:
        LDA SSHORTL,X
        STA PP
        LDA SSHORTH,X
        STA PP+1
        LDX #0
        JMP PRNTH

; result A: 1 OK, 2 WRONG, 3 DOUBLE, 4 NONE, 5 STUCK
PRRES:  TAX
        DEX
        LDA #<RNAMES
        STA PP
        LDA #>RNAMES
        STA PP+1
        JMP PRNTH

; ---------------------------------------------------------------- summary
SUMMARY:
        JSR CLRLINES
        LDY #PROMPTROW+3
        JSR CLRROW
        LDA #PROMPTROW-1
        STA CROW
        STZ CCOL
        LDX #4             ; counts per result
SM1:    STZ RCNT,X
        DEX
        BPL SM1
        LDX #0
SM2:    LDA RES,X
        DEC A
        TAY
        LDA RCNT,Y
        INC A
        STA RCNT,Y
        INX
        CPX #NSTEPS
        BNE SM2
        JSR PRINTI
        .aschi "DONE: "
        .byte 0
        LDA RCNT
        STA NUM
        STZ NUM+1
        STZ PADF
        JSR PRDEC
        JSR PRINTI
        .aschi " OF "
        .byte 0
        LDA #NSTEPS
        STA NUM
        JSR PRDEC
        JSR PRINTI
        .aschi " OK (INVERSE ON THE MAP)."
        .byte $8D,0
        LDA #2             ; then each kind of problem
        STA SRES
SM3:    LDA SRES
        TAX
        LDA RCNT-1,X
        BNE SM3A
        JMP SM7
SM3A:
        JSR PRRESN
        JSR PRINTI
        .aschi ":"
        .byte 0
        LDX #0
SM4:    STX SI
        LDA RES,X
        CMP SRES
        BEQ SM4A
        JMP SM6
SM4A:
        LDA CCOL           ; wrap before the line is full
        CMP #32
        BCC SM5
        JSR CROUT
        JSR PRINTI
        .aschi "  "
        .byte 0
SM5:    JSR PRINTI
        .aschi " "
        .byte 0
        LDX SI
        JSR PRSHORT
        LDA SRES
        CMP #2             ; WRONG: =code
        BNE SM5A
        JSR PRINTI
        .aschi "="
        .byte 0
        LDX SI
        LDA RGOT,X
        JSR PRBYTE
SM5A:   LDA SRES
        CMP #3             ; DOUBLE: (extra codes)
        BNE SM6
        JSR PRINTI
        .aschi "("
        .byte 0
        LDX SI
        LDA REXTRA,X
        INC A
        STA NUM
        STZ NUM+1
        STZ PADF
        JSR PRDEC
        JSR PRINTI
        .aschi ")"
        .byte 0
SM6:    LDX SI
        INX
        CPX #NSTEPS
        BNE SM4
        JSR CROUT
SM7:    INC SRES
        LDA SRES
        CMP #6
        BEQ SM8
        JMP SM3
SM8:    LDA RETRIES        ; wrong keys that were then pressed right
        BEQ SM9
        JSR PRINTI
        .aschi "WRONG KEYS RETRIED: "
        .byte 0
        LDA RETRIES
        STA NUM
        STZ NUM+1
        STZ PADF
        JSR PRDEC
        JSR CROUT
SM9:    JSR PRINTI
        .byte $8D
        .aschi "ANY KEY: MENU   CTRL-RESET: QUIT"
        .byte 0
SMWAIT: JSR GETKEY
        JMP MENU

PRRESN: LDA SRES           ; result name for SRES, upper case
        JMP PRRES

; ---------------------------------------------------------------- free mode
FREE:   JSR KHOME
        JSR PRINTI
        .aschi "FREE MODE: PRESS ANY KEY"
        .byte $8D
        .aschi "CTRL-RESET: QUIT"
        .byte $8D,$8D,0
        STZ PRESSES
        STZ PRESSES+1
        STZ DOUBLES
        STZ DOUBLES+1
        STZ KIND
        STZ FRAMES
        STZ FRAMES+1
        LDA #$FF
        STA PRESSF
FR1:    JSR TICK
        JSR FRSTAT         ; held / Apple keys, live
        LDA $C000
        BPL FR1
        AND #$7F
        STA GOT
        BIT $C010
        LDA PRESSF         ; a second code within BOUNCE frames of the last press, key held: a double
        BNE FR2
        LDA FRAMES+1
        BNE FR2
        LDA FRAMES
        CMP #BOUNCE
        BCS FR2
        INC DOUBLES
        BNE FR3
        INC DOUBLES+1
        BRA FR3
FR2:    INC PRESSES
        BNE FR2A
        INC PRESSES+1
FR2A:   STZ PRESSF
        STZ FRAMES
        STZ FRAMES+1
FR3:    LDA #4             ; show the code and its names
        STA CROW
        STZ CCOL
        JSR PRINTI
        .aschi "CODE $"
        .byte 0
        LDA GOT
        JSR PRBYTE
        JSR PRINTI
        .aschi "                                "
        .byte $8D,0
        LDA #5
        STA CROW
        STZ CCOL
        JSR PRINTI
        .aschi "                                       "
        .byte 0
        LDA #5
        STA CROW
        STZ CCOL
        LDA GOT            ; key names for this code (table generated from Tech Ref Table 6.2)
        ASL A
        TAX
        LDA CNAMES,X
        STA PP
        LDA CNAMES+1,X
        STA PP+1
        LDX #0
        JSR PRNTH
        LDA #8
        STA CROW
        STZ CCOL
        JSR PRINTI
        .aschi "PRESSES "
        .byte 0
        LDA PRESSES
        STA NUM
        LDA PRESSES+1
        STA NUM+1
        STZ PADF
        JSR PRDEC
        JSR PRINTI
        .aschi "   DOUBLES "
        .byte 0
        LDA DOUBLES
        STA NUM
        LDA DOUBLES+1
        STA NUM+1
        JSR PRDEC
        JSR PRINTI
        .aschi "     "
        .byte 0
        JMP FR1

; row 10: key held, Apple keys (live). A held key also releases PRESSF's double window when it is let go.
FRSTAT: LDA #10
        STA CROW
        STZ CCOL
        JSR PRINTI
        .aschi "KEY HELD: "
        .byte 0
        LDA $C000          ; don't clear a waiting code: only look at $C010 when no code waits
        BMI FS0
        LDA $C010
        BMI FS1
        LDA #1             ; released: the next code starts a new press
        STA PRESSF
FS0:    JSR PRINTI
        .aschi "NO "
        .byte 0
        BRA FS2
FS1:    JSR PRINTI
        .aschi "YES"
        .byte 0
FS2:    JSR PRINTI
        .aschi "  APPLES: "
        .byte 0
        LDA $C061
        JSR PRUPDN
        JSR PRINTI
        .aschi " "
        .byte 0
        LDA $C062
        JSR PRUPDN
        LDA #11            ; $C063: SHIFT on a //e with the shift-key wire; unknown on a Laser
        STA CROW
        STZ CCOL
        JSR PRINTI
        .aschi "$C063 (SHIFT?): "
        .byte 0
        LDA $C063
PRUPDN: BMI PU1
        JSR PRINTI
        .aschi "UP  "
        .byte 0
        RTS
PU1:    JSR PRINTI
        .aschi "DOWN"
        .byte 0
        RTS

RNAMES: .aschi "OK"
        .byte 0
        .aschi "WRONG"
        .byte 0
        .aschi "DOUBLE"
        .byte 0
        .aschi "NONE"
        .byte 0
        .aschi "STUCK"
        .byte 0

; ---------------------------------------------------------------- variables
KI:     .byte 0
STEP:   .byte 0
KIND:   .byte 0
GOT:    .byte 0
EXTRA:  .byte 0
HOLDF:  .byte 0
FRAMES: .byte 0,0
VLAST:  .byte 0
ALAST:  .byte 0
DMODE:  .byte 0
DROW:   .byte 0
DCOL:   .byte 0
DLEN:   .byte 0
DOFF:   .byte 0
SRES:   .byte 0
SI:     .byte 0
RCNT:   .byte 0,0,0,0,0
PRESSES: .byte 0,0
DOUBLES: .byte 0,0
PRESSF: .byte 0
FLKEY:  .byte $FF
FLCNT:  .byte 0
FLPH:   .byte 0
WRONGN: .byte 0
WRONGC: .byte 0
RETRIES: .byte 0
CROW:   .byte 0
CCOL:   .byte 0
