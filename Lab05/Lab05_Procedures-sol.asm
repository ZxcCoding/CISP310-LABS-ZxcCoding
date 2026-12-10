; =============================================================================
;  CISP 310 - Lab 5: Procedures & the Stack                     (SOLUTION)       
;  File: Lab05_Procedures.asm         Rover Telemetry Project, Part 5 of 10
;
;  THE STORY SO FAR: Lab 4 works, but it is one big block of code. Real
;  software is built from PROCEDURES - small named pieces you can call again
;  and again. Tonight you build them BY HAND, one small step at a time, so
;  next week (Lab 6), when MASM starts writing this code for you, you can
;  read every line it writes.
;
;  THE ONE IDEA TONIGHT: the stack is just memory with a bookmark (ESP).
;      PUSH x   ->  ESP goes DOWN 4 bytes, then x is written there
;      POP  r   ->  value is read into r, then ESP goes UP 4 bytes
;      CALL p   ->  PUSH the return address, then jump to p
;      RET      ->  POP the return address, jump back to it
;  Every TODO tonight is one of those four moves, used on purpose.
;
;  THE CONTRACT (stdcall) - how caller and procedure cooperate:
;      caller   : push arguments (LAST argument first), then CALL
;      procedure: push ebp / mov ebp, esp           <- builds the "frame"
;                 1st argument = [ebp+8], 2nd argument = [ebp+12]
;                 result goes in EAX
;                 RET n, where n = 4 x (number of arguments)
;      EBX, ESI, EDI, EBP : procedure must give them back UNCHANGED
;      EAX, ECX, EDX      : procedure may destroy them
;
;  YOUR WORK: 6 small TODOs, about 14 lines in total. Do them IN ORDER -
;  each one flips its own check to PASS. Use Ctrl+F to find "TODO n".
;
;      TODO 1  main           swap two registers using the stack   (4 lines)
;      TODO 2  Pkt_GetTemp    read the argument, read the temp     (2 lines)
;      TODO 3  main           call Pkt_GetTemp for packet 1        (2 lines)
;      TODO 4  SumValidTemps  load its two arguments               (2 lines)
;      TODO 5  SumValidTemps  put three POPs in the right order    (3 lines)
;      TODO 6  SumValidTemps  return AND clean up the arguments    (1 line)
;
;  Each TODO is fenced like this. Delete any placeholder line inside:
;      ; vvv YOUR CODE HERE (TODO n) vvv
;      ; ^^^ END TODO n ^^^
;
;  Author:            Igor Shumskii
;  Date:              10/23/2026
;
;  VS PROJECT CHECKLIST (same as Labs 2-4):
;   [1] Platform = x86      [2] Build Customizations: masm checked
;   [3] .asm Item Type = Microsoft Macro Assembler
;   [4] Linker > System > SubSystem = Console
;   [5] Linker > Advanced > Entry Point = EMPTY  (the END line decides)
; =============================================================================

.686
.model flat, stdcall
option casemap:none
.stack 4096

includelib kernel32.lib
includelib msvcrt.lib
includelib legacy_stdio_definitions.lib

printf PROTO C :PTR SBYTE, :VARARG

; =====================================================================
;  SELF-CHECK HARNESS  (instructor-provided -- DO NOT EDIT)
;  You will learn how MACROs work in Chapter 6. Until then all you
;  need to know: mCHECK compares one of your results with the expected
;  value and prints PASS or FAIL.  It destroys EAX, ECX, EDX.
; =====================================================================
CheckEq  PROTO C :PTR BYTE, :DWORD, :DWORD
Summary  PROTO C

mCHECK MACRO nameText:REQ, actualMem:REQ, expectedVal:REQ
    LOCAL nm
    .data
nm  BYTE nameText, 0
    .code
    INVOKE CheckEq, ADDR nm, actualMem, expectedVal
ENDM

; =============================================================================
.data
;                SYNC  ID   FLAGS TEMlo TEMhi BATlo BAThi CHK
packets     BYTE 0A5h, 01h, 13h, 0F2h, 0FFh, 5Eh, 0Fh, 0E9h   ; 0  temp -14
            BYTE 0A5h, 02h, 21h, 0D7h, 00h,  04h, 10h, 4Dh    ; 1  temp 215
            BYTE 0A5h, 03h, 01h, 7Eh,  01h,  88h, 0Eh, 42h    ; 2  temp 382
            BYTE 0A5h, 04h, 15h, 0B7h, 0FFh, 0EAh, 0Bh, 97h   ; 3  temp -73
            BYTE 0A5h, 05h, 35h, 78h,  00h,  0AEh, 0Bh, 0F0h  ; 4  temp 120
            BYTE 5Ah,  06h, 01h, 00h,  00h,  68h,  10h, 0DCh  ; 5  BAD SYNC
            BYTE 0A5h, 07h, 09h, 0FFh, 00h,  28h,  0Fh, 16h   ; 6  BAD CHECKSUM
            BYTE 0A5h, 08h, 03h, 0C7h, 00h,  10h,  0Eh, 6Bh   ; 7  temp 199
NUM_PACKETS EQU 8
PACKET_SIZE EQU 8
SYNC_BYTE   EQU 0A5h

; ---- Your results (0CCCCCCCCh = "not written yet") -------------------------
swapA       DWORD  0CCCCCCCCh    ; TODO 1  -> 222  (EAX after the swap)
swapB       DWORD  0CCCCCCCCh    ; TODO 1  -> 111  (EBX after the swap)
temp0       SDWORD 0CCCCCCCCh    ; TODO 2  -> -14  Pkt_GetTemp(packet 0)
temp1       SDWORD 0CCCCCCCCh    ; TODO 3  -> 215  Pkt_GetTemp(packet 1)
sumValid    SDWORD 0CCCCCCCCh    ; TODO 4  -> 829  SumValidTemps(packets, 8)
regsKept    DWORD  0CCCCCCCCh    ; TODO 5  -> 3    EBX, ESI, EDI all survived
espDelta    DWORD  0CCCCCCCCh    ; TODO 6  -> 0    bytes left behind on stack

; ---- Scratch used by the given code ----------------------------------------
isValid0    DWORD  ?
isValid5    DWORD  ?
espA        DWORD  ?
espB        DWORD  ?
espBefore   DWORD  ?
ebxAfter    DWORD  ?
esiAfter    DWORD  ?
ediAfter    DWORD  ?

fmtTitle  BYTE "=== Lab 5: Procedures & the Stack ===",10,10,0
fmtPush   BYTE "[1] push moved ESP from %08X to %08X (%d bytes down)",10,0
fmtSwap   BYTE "[1] after the swap: EAX=%d  EBX=%d",10,0
fmtValid  BYTE "    given: Pkt_IsValid(packet 0)=%u  Pkt_IsValid(packet 5)=%u",10,0
fmtTemps  BYTE "[2] Pkt_GetTemp(packet 0) = %d",10
          BYTE "[3] Pkt_GetTemp(packet 1) = %d",10,0
fmtSum    BYTE "[4] SumValidTemps(packets, 8) = %d",10,0
fmtRegs   BYTE "[5] after the call: EBX=%08X ESI=%08X EDI=%08X",10
          BYTE "                  want  BBBBBBBB     55555555     DDDDDDDD",10,0
fmtEsp    BYTE "[6] ESP leaked %d bytes",10,10,0

; =============================================================================
.code

main PROC C USES ebx esi edi
    INVOKE printf, ADDR fmtTitle

    ; =================================================================
    ;  PART 1 - THE STACK IS JUST MEMORY
    ; =================================================================
    ;  DEMO (given): watch ESP move. Predict on your handout FIRST.
    mov  espA, esp                ; ESP before
    push 12345678h                ; ESP goes down 4, value written there
    mov  espB, esp                ; ESP after
    pop  eax                      ; take it back off (ESP goes up 4)
    mov  eax, espA
    sub  eax, espB                ; how far did ESP move?
    INVOKE printf, ADDR fmtPush, espA, espB, eax

    mov  eax, 111
    mov  ebx, 222
    ; -------------------------------------------------------------------
    ;  TODO 1 of 6: swap EAX and EBX using ONLY the stack (4 lines).
    ;  The last value pushed is the first one popped (LIFO), so:
    ;      push eax          ; stack: 111
    ;      push ebx          ; stack: 111, 222  (222 on top)
    ;      pop  eax          ; EAX = 222        (top comes off first)
    ;      pop  ebx          ; EBX = 111
    ;  Notice: four instructions, ESP ends exactly where it started.
    ; -------------------------------------------------------------------
    ; vvv TODO 1 (solution) vvv
    push eax
    push ebx
    pop  eax
    pop  ebx
    ; ^^^ END TODO 1 ^^^
    mov  swapA, eax
    mov  swapB, ebx
    INVOKE printf, ADDR fmtSwap, swapA, swapB

    ; =================================================================
    ;  PART 2/3 - CALLING A PROCEDURE BY HAND
    ;  Read these given calls first. Every call is the same 2 steps:
    ;      push <argument>       (the address of a packet)
    ;      call <procedure>      (the answer comes back in EAX)
    ;  The procedure's "RET 4" removes the argument - nothing to clean.
    ; =================================================================
    push OFFSET packets                     ; given: packet 0
    call Pkt_IsValid
    mov  isValid0, eax                      ; -> 1 (good packet)

    push OFFSET packets + 5*PACKET_SIZE     ; given: packet 5
    call Pkt_IsValid                        ; the assembler adds 5*8
    mov  isValid5, eax                      ; -> 0 (bad sync byte)

    push OFFSET packets                     ; given: packet 0
    call Pkt_GetTemp                        ; (TODO 2 writes its body)
    mov  temp0, eax                         ; -> -14

    ; -------------------------------------------------------------------
    ;  TODO 3 of 6: now YOU make a call. Same procedure, different
    ;  argument -> different answer. Call Pkt_GetTemp for PACKET 1
    ;  (2 lines). Copy the pattern from the given calls above:
    ;      push OFFSET packets + 1*PACKET_SIZE
    ;      call Pkt_GetTemp
    ;  (Do TODO 2 first - until the body is written, every temp is 0.)
    ; -------------------------------------------------------------------
    ; vvv TODO 3 (solution) vvv
    push OFFSET packets + 1*PACKET_SIZE
    call Pkt_GetTemp
    ; ^^^ END TODO 3 ^^^
    mov  temp1, eax                         ; -> 215

    INVOKE printf, ADDR fmtValid, isValid0, isValid5
    INVOKE printf, ADDR fmtTemps, temp0, temp1

    ; =================================================================
    ;  PART 4/5/6 - A PROCEDURE WITH TWO ARGUMENTS (given call)
    ;  We load "sentinel" values into the protected registers. If the
    ;  procedure keeps its promise, they come back unchanged. We also
    ;  photograph ESP before and after to catch any stack leak.
    ; =================================================================
    mov  ebx, 0BBBBBBBBh          ; sentinels: B for EBX ...
    mov  esi, 55555555h           ; ... 5 looks like S for ESI ...
    mov  edi, 0DDDDDDDDh          ; ... D for EDI

    mov  espBefore, esp           ; photograph ESP
    push NUM_PACKETS              ; 2nd argument pushed FIRST
    push OFFSET packets           ; 1st argument pushed LAST -> [ebp+8]
    call SumValidTemps
    mov  sumValid, eax

    mov  ebxAfter, ebx            ; did the protected registers survive?
    mov  esiAfter, esi
    mov  ediAfter, edi

    mov  eax, espBefore           ; ESP before minus ESP after:
    sub  eax, esp                 ;   0 = the procedure cleaned up
    mov  espDelta, eax
    mov  esp, espBefore           ; harness: repair any leak so we can go on

    ; ---- count survivors (given) ----------------------------------------
    xor  eax, eax
    cmp  ebxAfter, 0BBBBBBBBh
    jne  rk1
    inc  eax
rk1:
    cmp  esiAfter, 55555555h
    jne  rk2
    inc  eax
rk2:
    cmp  ediAfter, 0DDDDDDDDh
    jne  rk3
    inc  eax
rk3:
    mov  regsKept, eax

    INVOKE printf, ADDR fmtSum, sumValid
    INVOKE printf, ADDR fmtRegs, ebxAfter, esiAfter, ediAfter
    INVOKE printf, ADDR fmtEsp, espDelta

    ; =====================================================================
    ;  SELF-CHECK (do not edit)
    ; =====================================================================
    mCHECK <"swapA">,    swapA,    222
    mCHECK <"swapB">,    swapB,    111
    mCHECK <"temp0">,    temp0,    -14
    mCHECK <"temp1">,    temp1,    215
    mCHECK <"sumValid">, sumValid, 829
    mCHECK <"regsKept">, regsKept, 3
    mCHECK <"espDelta">, espDelta, 0
    INVOKE Summary

    xor  eax, eax
    ret
main ENDP

; ---------------------------------------------------------------------------
;  Pkt_GetTemp(pPkt) -> EAX = signed temperature, in tenths of a degree C
;  One argument: the ADDRESS of an 8-byte packet.
;
;  After "push ebp / mov ebp, esp" the stack looks like this:
;      [ebp+8]  pPkt            <- the argument the caller pushed
;      [ebp+4]  return address  <- pushed by CALL
;      [ebp+0]  caller's EBP    <- pushed by us, EBP now points here
; ---------------------------------------------------------------------------
Pkt_GetTemp PROC
    push ebp                      ; frame: save caller's EBP ...
    mov  ebp, esp                 ; ... and set our landmark
    ; -------------------------------------------------------------------
    ;  TODO 2 of 6: two lines.
    ;   (a) copy the argument (an address) into a register:
    ;      mov   edx, [ebp+8]               ; EDX = address of the packet
    ;   (b) read the temperature THROUGH that address - this is your
    ;       Lab 2 instruction, with [edx+3] instead of pkt[3]:
    ;      movsx eax, WORD PTR [edx+3]      ; EAX = signed temperature
    ;  (EDX is a scratch register - the contract lets us destroy it.)
    ; -------------------------------------------------------------------
    ; vvv TODO 2 (solution) vvv
    mov   edx, [ebp+8]            ; EDX = address of the packet
    movsx eax, WORD PTR [edx+3]   ; EAX = signed temperature
    ; ^^^ END TODO 2 ^^^
    pop  ebp                      ; undo the frame
    ret  4                        ; pop return address, THEN drop 1 argument
Pkt_GetTemp ENDP

; ---------------------------------------------------------------------------
;  Pkt_IsValid(pPkt) -> EAX = 1 if sync byte AND checksum are good, else 0
;  (GIVEN - READ IT, DON'T CHANGE IT.) This is your Lab 4 packet check,
;  wrapped in a frame. Compare it with Pkt_GetTemp: same frame, same
;  [ebp+8], same RET 4. The middle is the only part that changed.
;  It also saves ECX and EDX. The contract does not require that - it is
;  just polite - so callers must NEVER count on it (see SumValidTemps).
; ---------------------------------------------------------------------------
Pkt_IsValid PROC
    push ebp
    mov  ebp, esp
    push ecx                      ; optional courtesy saves
    push edx
    mov  edx, [ebp+8]             ; EDX = address of the packet

    cmp  BYTE PTR [edx], SYNC_BYTE    ; Lab 4, TODO 1: sync check
    jne  iv_bad
    xor  eax, eax                     ; Lab 4, TODO 2: checksum in AL
    mov  ecx, PACKET_SIZE
iv_sum:
    add  al, BYTE PTR [edx]
    inc  edx
    loop iv_sum
    test al, al
    jnz  iv_bad
    mov  eax, 1                       ; valid
    jmp  iv_done
iv_bad:
    xor  eax, eax                     ; invalid
iv_done:
    pop  edx                      ; restore in REVERSE order of the pushes
    pop  ecx
    pop  ebp
    ret  4
Pkt_IsValid ENDP

; ---------------------------------------------------------------------------
;  SumValidTemps(pArr, count) -> EAX = sum of temperatures of VALID packets
;  Two arguments. The caller pushed count first and pArr last, so:
;      [ebp+12]  count            <- 2nd argument
;      [ebp+8]   pArr             <- 1st argument (pushed last, nearest)
;      [ebp+4]   return address
;      [ebp+0]   caller's EBP
;      [ebp-4]   caller's EBX     <- the three saves below
;      [ebp-8]   caller's ESI
;      [ebp-12]  caller's EDI     <- ESP points here
;
;  This procedure CALLS other procedures inside a loop. A called procedure
;  may destroy EAX, ECX, EDX - so the loop keeps its values in EBX, ESI,
;  EDI, which every procedure must give back unchanged. Using them means
;  WE must save them first and restore them at the end.
; ---------------------------------------------------------------------------
SumValidTemps PROC
    push ebp
    mov  ebp, esp
    push ebx                      ; save the three protected registers
    push esi                      ;   we are about to use
    push edi
    ; -------------------------------------------------------------------
    ;  TODO 4 of 6: load the two arguments into the loop registers
    ;  (2 lines). Look at the stack picture above:
    ;      mov  esi, [ebp+8]                ; ESI = pArr  (walks the packets)
    ;      mov  ebx, [ebp+12]               ; EBX = count (packets left)
    ; -------------------------------------------------------------------
    ; vvv TODO 4 (solution) vvv
    mov  esi, [ebp+8]             ; ESI = pArr
    mov  ebx, [ebp+12]            ; EBX = count
    ; ^^^ END TODO 4 ^^^
    xor  edi, edi                 ; EDI = running sum = 0
sv_loop:
    test ebx, ebx                 ; packets left?
    jz   sv_done
    push esi                      ; given: Pkt_IsValid(this packet)
    call Pkt_IsValid
    test eax, eax
    jz   sv_skip                  ; bad packet -> don't add it
    push esi                      ; given: Pkt_GetTemp(this packet)
    call Pkt_GetTemp
    add  edi, eax                 ; sum += temperature
sv_skip:
    add  esi, PACKET_SIZE         ; next packet
    dec  ebx
    jmp  sv_loop
sv_done:
    mov  eax, edi                 ; result goes in EAX
    ; -------------------------------------------------------------------
    ;  TODO 5 of 6: the three POPs below are in the WRONG order. Run the
    ;  starter and look at line [5]: the caller's EBX and EDI came back
    ;  SWAPPED. A stack gives things back in REVERSE order, so the pops
    ;  must mirror the pushes at the top of this procedure:
    ;      pushed:  ebx, esi, edi      ->     pop:  edi, esi, ebx
    ;  Rearrange the three lines (3 lines).
    ; -------------------------------------------------------------------
    ; vvv TODO 5 (solution) vvv
    pop  edi                      ; reverse of push ebx/esi/edi
    pop  esi
    pop  ebx
    ; ^^^ END TODO 5 ^^^
    pop  ebp
    ; -------------------------------------------------------------------
    ;  TODO 6 of 6: two DWORD arguments were pushed by the caller, 4 bytes
    ;  each. RET must pop the return address AND throw away those 8 bytes:
    ;      ret  8
    ;  The placeholder "ret" leaves them behind - line [6] measures it.
    ; -------------------------------------------------------------------
    ; vvv TODO 6 (solution) vvv
    ret  8                        ; pop return address + 2 args
    ; ^^^ END TODO 6 ^^^
SumValidTemps ENDP

; =====================================================================
;  Self-check implementation (DO NOT EDIT below this line)
; =====================================================================
.data
chkTotal  DWORD 0
chkFail   DWORD 0
fmtPass   BYTE "  PASS   %-22s  got %d (0x%08X)", 10, 0
fmtFail   BYTE "* FAIL   %-22s  got %d (0x%08X), expected %d (0x%08X)", 10, 0
fmtAllOk  BYTE 10, ">>> ALL %d CHECKS PASSED -- lab complete!", 10, 0
fmtBad    BYTE 10, ">>> %d of %d checks failing -- keep going.", 10, 0

.code
CheckEq PROC C pName:PTR BYTE, actualVal:DWORD, expectVal:DWORD
    inc  chkTotal
    mov  eax, actualVal
    cmp  eax, expectVal
    jne  ce_fail
    INVOKE printf, ADDR fmtPass, pName, eax, eax
    ret
ce_fail:
    inc  chkFail
    INVOKE printf, ADDR fmtFail, pName, eax, eax, expectVal, expectVal
    ret
CheckEq ENDP

Summary PROC C
    mov  eax, chkFail
    test eax, eax
    jnz  sm_bad
    INVOKE printf, ADDR fmtAllOk, chkTotal
    ret
sm_bad:
    INVOKE printf, ADDR fmtBad, chkFail, chkTotal
    ret
Summary ENDP

END
