; =============================================================================
;  CISP 310 - Lab 9: Real Numbers at Last (x87 FPU)            (STUDENT STARTER)
;  File: Lab09_FloatingPoint.asm      Rover Telemetry Project, Part 9 of 10
;
;  THE STORY SO FAR: In Lab 3, integer division threw away fractions. The
;  mean temperature came out 13.8 when the truth is 13.8166..., and the mean
;  battery came out 3565 when the truth is 3565.67. Tonight the FPU (the
;  floating-point unit) keeps the fractions and ROUNDS the answers.
;
;  Author:            Igor Shumskii
;  Date:              12/1/2026
;
;  ---------------------------------------------------------------------------
;  NOTES 1 - THE FPU IS A STACK, AND YOU TALK TO THE TOP
;  ---------------------------------------------------------------------------
;  The FPU has 8 slots for real numbers. You do not name them like EAX/EBX.
;  They are a STACK. The top is called ST(0), and almost every instruction
;  works on ST(0).
;
;      empty stack        after  fild sumTemp       after  fistp avgC_x100
;      (depth 0)          (depth 1)                 (depth 0)
;                         +-----------+
;                         |   829.0   | <- ST(0)
;      -----------        +-----------+             -----------
;
;  "Depth" = how many numbers are on the stack right now. 8 is the maximum.
;
;  ---------------------------------------------------------------------------
;  NOTES 2 - TONIGHT'S INSTRUCTIONS (read the name like a code)
;  ---------------------------------------------------------------------------
;      F = FPU instruction      I = the memory operand is an INTEGER
;      P = POP when finished
;
;      FILD  mem   push    an INTEGER from memory (converted to real) depth +1
;      FIDIV mem   ST(0) = ST(0) / INTEGER in memory                  depth same
;      FDIV  mem   ST(0) = ST(0) / REAL    in memory                  depth same
;      FMUL  mem   ST(0) = ST(0) * REAL    in memory                  depth same
;      FADD  mem   ST(0) = ST(0) + REAL    in memory                  depth same
;      FISTP mem   store ST(0) to memory as a ROUNDED integer, POP    depth -1
;
;  WHICH DIVIDE? Look at how the operand was declared in .data:
;      vCount  DWORD 6      -> an integer -> FIDIV vCount
;      rTen    REAL8 10.0   -> a real     -> FDIV  rTen
;  The bytes of the integer 6 and the bytes of the real 6.0 are completely
;  different. Pick the wrong instruction and the FPU reads the right bytes
;  the wrong way: no error message, just an absurd answer.
;
;  WHY rTen AND NOT JUST 10: FPU instructions cannot take a constant written
;  in the instruction ("fdiv 10" does not exist). Every constant must live
;  in memory, so .data has rTen, rHundred, rNine, rFive and rThirtyTwo.
;
;  ---------------------------------------------------------------------------
;  NOTES 3 - THE GOLDEN RULE: PUSH - WORK - POP
;  ---------------------------------------------------------------------------
;  Every push (FILD) needs a matching pop (FISTP). Each TODO tonight is:
;
;      FILD  ...     push one number       depth 0 -> 1
;      ...           do the arithmetic     depth stays 1
;      FISTP ...     store AND pop         depth 1 -> 0
;
;  This is Lab 5's rule (every PUSH needs its POP) on new hardware. Break it
;  and nothing happens at first. But the stack only has 8 slots: the 9th
;  push has nowhere to go and silently becomes garbage.
;
;  ---------------------------------------------------------------------------
;  NOTES 4 - ROUND vs TRUNCATE (why tonight's answers beat Lab 3's)
;  ---------------------------------------------------------------------------
;      IDIV  TRUNCATES: it drops the fraction.        3565.67 -> 3565
;      FISTP ROUNDS to the nearest integer.           3565.67 -> 3566
;
;  ---------------------------------------------------------------------------
;  NOTES 5 - WHY THE RESULTS ARE STORED "x100"
;  ---------------------------------------------------------------------------
;  We want to print 13.82, but printf's %d (and your Lab 8 IntToDec) only
;  print INTEGERS. So we use Lab 3's trick: scale first. Multiply by 100,
;  store the integer 1382, and let the given display code split it into
;  13 and 82 with IDIV by 100.
;
;  ---------------------------------------------------------------------------
;  HOW THIS LAB USES THE EARLIER ONES (and feeds the last one)
;  ---------------------------------------------------------------------------
;      Lab 3   computed these same three answers with integers: 13.8, 29.5,
;              3565. Tonight's messages print them next to yours.
;      Lab 3   IDIV by 100 splits a scaled integer for display (given code).
;      Lab 5   every PUSH needs its POP -> every FILD needs its FISTP.
;      Lab 6   decided which packets are valid. 6 of the 8 passed, so the
;              sums below cover 6 packets and vCount is 6.
;      Lab 8   packet 0's raw temperature is still -14 (tenths of a degree).
;      Lab 10  needs this same push-work-pop pattern again.
;
;  WORK IN THIS ORDER, and build + run after each one:
;      TODO 1 (5 lines) -> TODO 2 (7 lines) -> TODO 3 (3 lines)
;  Each TODO turns one FAIL into a PASS. The handout shows exactly what the
;  screen should say after every step.
; =============================================================================

.686                              ; allow Pentium Pro (and later) instructions
.xmm                              ; also allow SSE/SSE2 (XMM) - used by the BONUS only
.model flat, stdcall              ; 32-bit flat memory; stdcall is the default convention
option casemap:none               ; names are case-sensitive (printf is not Printf)
.stack 4096                       ; reserve 4096 bytes for the CPU stack

includelib kernel32.lib           ; Windows system library
includelib msvcrt.lib             ; C runtime library (startup code, printf)
includelib legacy_stdio_definitions.lib   ; where modern Visual Studio keeps printf

printf PROTO C :PTR SBYTE, :VARARG    ; tell MASM how printf is called so INVOKE works

; =====================================================================
;  SELF-CHECK HARNESS  (instructor-provided -- DO NOT EDIT)
;  mCHECK compares one of your results with the expected value and
;  prints PASS or FAIL.  It destroys EAX, ECX, EDX.
;
;  How to read the macro (Chapter 6): each use stores the check's name
;  as a 0-terminated string in .data under a private label (LOCAL nm),
;  switches back to .code, and calls CheckEq(name, actual, expected).
; =====================================================================
CheckEq  PROTO C :PTR BYTE, :DWORD, :DWORD    ; (name, actual, expected) -> prints PASS/FAIL
Summary  PROTO C                              ; prints the final "ALL n CHECKS PASSED" line

mCHECK MACRO nameText:REQ, actualMem:REQ, expectedVal:REQ
    LOCAL nm
    .data
nm  BYTE nameText, 0
    .code
    INVOKE CheckEq, ADDR nm, actualMem, expectedVal
ENDM

; =============================================================================
.data                             ; everything below is DATA (variables and constants)
; ---- Inputs: INTEGERS (use FILD to push them, FIDIV to divide by them) -----
sumTemp     SDWORD 829           ; sum of the 6 valid temperatures, in tenths of a degree C
sumBatt     DWORD  21394         ; sum of the 6 valid battery readings, in mV
vCount      DWORD  6             ; how many packets were valid (Lab 6)
temp0       SDWORD -14           ; packet 0's temperature: -14 tenths = -1.4 C

; ---- Constants: REALS (use FDIV / FMUL / FADD with them) -------------------
;  REAL8 = an 8-byte real number, the same thing C calls a double.
rTen        REAL8  10.0          ; tenths -> whole degrees
rHundred    REAL8  100.0         ; degrees -> hundredths (the "x100" in the names)
rNine       REAL8  9.0           ; F = C * 9 / 5 + 32
rFive       REAL8  5.0           ;         ^   ^
rThirtyTwo  REAL8  32.0          ;                 ^

; ---- Your results (0CCCCCCCCh means "not written yet") ---------------------
avgC_x100   SDWORD 0CCCCCCCCh    ; TODO 1: mean temp, C x100   -> 1382 (13.82 C)
tempF_x100  SDWORD 0CCCCCCCCh    ; TODO 2: packet 0 in F, x100 -> 2948 (29.48 F)
avgBatt_mV  SDWORD 0CCCCCCCCh    ; TODO 3: mean battery, mV    -> 3566

; ---- Messages (given) -------------------------------------------------------
;  %d = signed integer, %u = unsigned integer, %02u = at least 2 digits (07, 82)
;  10 = the newline character, 0 = end of the string
fmtTitle    BYTE "=== Lab 9: Real Numbers at Last ===",10,10,0
fmtAvgC     BYTE "mean temperature : %d.%02u C   (integer math said 13.8)",10,0
fmtF        BYTE "packet 0         : %d.%02u F   (integer math said 29.5)",10,0
fmtBatt     BYTE "mean battery     : %u mV     (integer math said 3565)",10,10,0
fmtSSE      BYTE "SSE2 bonus       : %u mV     (same answer, no stack)",10,10,0

; =============================================================================
.code                             ; everything below is CODE (instructions)
main PROC C USES ebx esi edi      ; C convention; save/restore the registers C expects kept
    INVOKE printf, ADDR fmtTitle  ; print the title line

    ; -------------------------------------------------------------------
    ;  TODO 1 (5 lines): the mean temperature, in hundredths of a degree.
    ;
    ;  THE IDEA: push the sum, divide by the count, fix the units, store.
    ;  One push at the top, one pop at the bottom (NOTES 3).
    ;
    ;  THE UNITS: sumTemp is in TENTHS of a degree (829 = 82.9 degrees).
    ;      / 6    gives the mean, still in tenths       138.1666...
    ;      / 10   turns tenths into degrees              13.81666...
    ;      * 100  turns degrees into hundredths        1381.666...
    ;      FISTP  rounds to the nearest integer        1382  -> prints 13.82
    ;
    ;  RECIPE (the comment tracks ST(0) and the depth after each line):
    ;      fild  sumTemp      ; ST0 = 829.0        depth 1  (push; integer -> real)
    ;      fidiv vCount       ; ST0 = 138.1666...  depth 1  (vCount is an INTEGER: FIDIV)
    ;      fdiv  rTen         ; ST0 = 13.81666...  depth 1  (rTen is a REAL: FDIV)
    ;      fmul  rHundred     ; ST0 = 1381.666...  depth 1
    ;      fistp avgC_x100    ; memory = 1382      depth 0  (round, store, POP)
    ;
    ;  LOOK AT LINE 2: the .1666... is exactly what Lab 3's IDIV threw away.
    ; -------------------------------------------------------------------
    ; >>> TODO 1 (5 lines): write them between these two markers >>>
    fild  sumTemp              ; Load temperature sum onto the FPU stack
    fidiv vCount               ; Divide by the number of valid packets
    fdiv  rTen                 ; Convert tenths into degrees Celsius
    fmul  rHundred             ; Scale by 100 to preserve two decimal places
    fistp avgC_x100            ; Round, store the result, and pop the stack
    ; <<< end TODO 1 <<<
    mov  eax, avgC_x100           ; EAX = 1382 (display code, given)
    cdq                           ; sign-extend EAX into EDX:EAX (Lab 3: IDIV divides EDX:EAX)
    mov  ebx, 100                 ; divisor: 100 hundredths in one degree
    idiv ebx                      ; EAX = 13 (whole degrees), EDX = 82 (hundredths)
    INVOKE printf, ADDR fmtAvgC, eax, edx     ; prints "13.82"

    ; -------------------------------------------------------------------
    ;  TODO 2 (7 lines): packet 0 in Fahrenheit:  F = C * 9 / 5 + 32
    ;
    ;  THE IDEA: the same push - work - pop, with more work in the middle.
    ;  temp0 is -14 TENTHS, so the first job is to make it degrees C.
    ;  Every constant here is a REAL, so every instruction is the plain
    ;  F form (FDIV, FMUL, FADD). The only I's are in the push and the pop.
    ;
    ;  RECIPE, in three small groups:
    ;      fild  temp0        ; ST0 =  -14.0   depth 1   (push)
    ;      fdiv  rTen         ; ST0 =   -1.4   depth 1   tenths -> degrees C
    ;
    ;      fmul  rNine        ; ST0 =  -12.6   depth 1   C * 9
    ;      fdiv  rFive        ; ST0 =   -2.52  depth 1       / 5
    ;      fadd  rThirtyTwo   ; ST0 =   29.48  depth 1           + 32 = degrees F
    ;
    ;      fmul  rHundred     ; ST0 = 2948.0   depth 1   degrees -> hundredths
    ;      fistp tempF_x100   ; memory = 2948  depth 0   (round, store, POP)
    ;
    ;  LOOK AT LINE 4: Lab 3 did this divide with IDIV on tenths. -126 / 5
    ;  is -25.2, IDIV kept only -25, and that lost 0.2 tenths is the 0.02 F
    ;  between Lab 3's 29.5 and tonight's 29.48.
    ; -------------------------------------------------------------------
    ; >>> TODO 2 (7 lines): write them between these two markers >>>    
    fild  temp0                ; Load the original temperature in tenths
    fdiv  rTen                 ; Convert tenths into degrees Celsius
    fmul  rNine                ; Multiply Celsius by 9
    fdiv  rFive                ; Divide by 5 without losing the fraction
    fadd  rThirtyTwo           ; Add 32 to complete Fahrenheit conversion
    fmul  rHundred             ; Preserve two decimal places
    fistp tempF_x100           ; Round, store the result, and pop the stack

    ; <<< end TODO 2 <<<
    mov  eax, tempF_x100          ; EAX = 2948 (display code, given)
    cdq                           ; sign-extend into EDX:EAX for IDIV
    mov  ebx, 100                 ; divisor: 100 hundredths in one degree
    idiv ebx                      ; EAX = 29 (whole degrees), EDX = 48 (hundredths)
    INVOKE printf, ADDR fmtF, eax, edx        ; prints "29.48"

    ; -------------------------------------------------------------------
    ;  TODO 3 (3 lines): the mean battery, rounded to the nearest millivolt.
    ;
    ;  THE IDEA: the shortest push - work - pop there is. No unit changes:
    ;  mV in, mV out.
    ;
    ;      21394 / 6 = 3565.666...
    ;      Lab 3's IDIV truncated:  3565     (off by 0.67 mV)
    ;      FISTP rounds:            3566     (off by 0.33 mV - the closer one)
    ;
    ;  RECIPE:
    ;      fild  sumBatt      ; ST0 = 21394.0     depth 1   (push)
    ;      fidiv vCount       ; ST0 = 3565.666... depth 1   (vCount is an INTEGER)
    ;      fistp avgBatt_mV   ; memory = 3566     depth 0   (round, store, POP)
    ;
    ;  THE TRAP: type FIST (no P) and all the checks still pass. FIST stores
    ;  without popping, so the 3565.666... stays on the stack: depth 1, a
    ;  leak. The LEAK DEMO below shows what leaks cost. Do it after 3 of 3.
    ; -------------------------------------------------------------------

    ; ---- LEAK DEMO, part 1 of 2 (optional; after ALL 3 CHECKS PASSED) ----
    ;  Remove the ";" from the next four lines. They push 8 numbers and
    ;  never pop them, so the stack is FULL before your TODO 3 runs. Your
    ;  FILD is then push number 9. Predict avgBatt_mV, then build and run.
;    mov  ecx, 8                  ; 8 = every slot the FPU stack has
;leak:
;    fild vCount                  ; push ... and never pop
;    loop leak                    ; ECX times: the stack is now full (depth 8)

    ; >>> TODO 3 (3 lines): write them between these two markers >>>
    fild  sumBatt              ; Load the sum of valid battery readings
    fidiv vCount               ; Calculate the average without truncation
    fistp avgBatt_mV           ; Round to the nearest mV and pop the stack
    ; <<< end TODO 3 <<<

    ; ---- LEAK DEMO, part 2 of 2: remove the ";" from the next line too ----
;    finit                        ; reset the FPU (empty stack) before calling anyone else
    INVOKE printf, ADDR fmtBatt, avgBatt_mV   ; prints "3566 mV"

    ; -------------------------------------------------------------------
    ;  BONUS (optional): the same mean battery in SSE2 - the way 64-bit
    ;  code does floating point today. No stack, just registers XMM0-XMM7.
    ;  Remove the ";" from the five lines below, build, and run.
    ;  (The .xmm line at the top of this file is what lets MASM accept
    ;  these instructions.) Week 13 goes deeper.
    ; -------------------------------------------------------------------
;    cvtsi2sd xmm0, sumBatt       ; convert integer 21394 to a double in XMM0
;    cvtsi2sd xmm1, vCount        ; convert integer 6 to a double in XMM1
;    divsd    xmm0, xmm1          ; XMM0 = 21394.0 / 6.0 = 3565.666...
;    cvtsd2si eax, xmm0           ; convert back to an integer, ROUNDED like FISTP: 3566
;    INVOKE printf, ADDR fmtSSE, eax          ; prints "3566 mV"

    ; =====================================================================
    ;  SELF-CHECK (do not edit)
    ; =====================================================================
    mCHECK <"avgC_x100">,  avgC_x100,  1382   ; TODO 1
    mCHECK <"tempF_x100">, tempF_x100, 2948   ; TODO 2
    mCHECK <"avgBatt_mV">, avgBatt_mV, 3566   ; TODO 3
    INVOKE Summary                ; print "ALL 3 CHECKS PASSED" or how many are failing

    xor  eax, eax                 ; return 0 from main = "no error"
    ret                           ; back to the C runtime, which ends the program
main ENDP                         ; end of main

; =====================================================================
;  Self-check implementation (DO NOT EDIT below this line)
; =====================================================================
.data                             ; the harness's own data
chkTotal  DWORD 0                 ; how many checks have run
chkFail   DWORD 0                 ; how many of them failed
;  The four messages below: %-22s = a name padded to 22 columns,
;  %d = decimal, %08X = 8 hex digits, 10 = newline, 0 = end of string.
fmtPass   BYTE "  PASS   %-22s  got %d (0x%08X)", 10, 0
fmtFail   BYTE "* FAIL   %-22s  got %d (0x%08X), expected %d (0x%08X)", 10, 0
fmtAllOk  BYTE 10, ">>> ALL %d CHECKS PASSED -- lab complete!", 10, 0
fmtBad    BYTE 10, ">>> %d of %d checks failing -- keep going.", 10, 0

.code                             ; the harness's own code
;  CheckEq(name, actual, expected): prints one PASS or FAIL line.
CheckEq PROC C pName:PTR BYTE, actualVal:DWORD, expectVal:DWORD
    inc  chkTotal                 ; one more check has run
    mov  eax, actualVal           ; EAX = the value you produced
    cmp  eax, expectVal           ; same as the expected value?
    jne  ce_fail                  ; no -> report FAIL
    INVOKE printf, ADDR fmtPass, pName, eax, eax    ; yes -> PASS (decimal and hex)
    ret                           ; done
ce_fail:                          ; jump target: the values differ
    inc  chkFail                  ; count the failure
    INVOKE printf, ADDR fmtFail, pName, eax, eax, expectVal, expectVal  ; got vs expected
    ret                           ; done
CheckEq ENDP                      ; end of CheckEq

;  Summary(): prints the final line after all the checks have run.
Summary PROC C
    mov  eax, chkFail             ; EAX = number of failed checks
    test eax, eax                 ; is it zero?
    jnz  sm_bad                   ; no -> print how many are failing
    INVOKE printf, ADDR fmtAllOk, chkTotal          ; yes -> the victory line
    ret                           ; done
sm_bad:                           ; jump target: at least one check failed
    INVOKE printf, ADDR fmtBad, chkFail, chkTotal   ; "n of m checks failing"
    ret                           ; done
Summary ENDP                      ; end of Summary

END                               ; end of the source file (no entry point named here)
