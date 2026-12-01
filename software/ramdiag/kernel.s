; The kernel: the engine at $D000 in the main language card (bank 2), entered with LOP/HIP/SEEDZ/KIND set
; and EBLK cleared. With RAMRD and RAMWRT on, all data accesses to $0200-$BFFF go to aux RAM, including
; the execution test's code fetches; this code, zero page and the stack stay in main memory.
KENTRY: STA $C003          ; RAMRD on
        STA $C005          ; RAMWRT on
        JSR ETEST
        PHP
        STA $C002
        STA $C004
        PLP
        RTS
