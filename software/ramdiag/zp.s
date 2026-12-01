; Zero page and ROM addresses shared by the main program, the engine and the kernel.
PTR = $06          ; 2: test pointer
EXP = $08          ; expected value
WV = $09           ; value to write
JV = $19           ; 2: RELOC jump vector
DSTH = $1B         ; RELOC destination page
KIND = $1D         ; engine: 0 quick (address test), 1 full
EXECNOW = $1E      ; engine: 1 while checking an execution-test result
DELTA = $1F        ; RELOC page delta
EBLK = $60         ; engine results, BLKLEN bytes (same layout as ZBLK):
EC0 = $60          ;   2: errors in bits 0-3
EC1 = $62          ;   2: errors in bits 4-7
EBITS = $64        ;   failed bits
EFV = $65          ;   1 = first failure recorded
EFAD = $66         ;   2: its address
EFWR = $68         ;   value written (or the execution test's expected result)
EFRD = $69         ;   value read
EFX = $6A          ;   1 = it was the execution test
EBOTH = $6B        ;   2: errors with both halves of the byte wrong
ELOGN = $6D        ;   number of logged errors (up to 4 per region)
ELOG = $6E         ;   20: 4 x (address low, high, written, read, test)
BLKLEN = 34
ETYPE = $82        ; engine: test running (1 address, 2 March, 3 code fetch)
EXA = $83          ; execution test: next immediate value
EXV2 = $84         ; execution test: expected result
NUM = $CE          ; 2: number to print
T2 = $D7           ; PRDEC leading-digit flag
T0 = $E3           ; temp
PP = $EB           ; 2: print / copy pointer
LOP = $ED          ; first page of the region
HIP = $EE          ; last page + 1 ($00 = $100)
SEEDZ = $EF        ; address-test seed
RV = $FA           ; value read
XR = $FB           ; read XOR expected
PA = $FC           ; March pattern a
PB = $FD           ; March pattern b
PADF = $FE         ; PRDEC: 1 = pad to 5 characters
SCRP = $E0          ; 2: screen pointer (own output routine; RAMDIAG never calls the ROM)
