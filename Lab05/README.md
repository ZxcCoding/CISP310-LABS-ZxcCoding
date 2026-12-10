# Lab 5 — Procedures and the Stack

## Description

In this lab, I used procedures, stack operations, and registers to process telemetry packets.

## Q1. Why do we use EBP?

EBP allows us to access arguments even when ESP changes.

## Q2. Why do we preserve registers?

We save registers so the procedure does not change values needed by the caller.

## Q3. Why do we restore registers in reverse order?

The stack uses LIFO. The last value pushed must be the first value popped.

## Q4. What does RET 4 do?

It returns to the caller and removes 4 bytes of arguments from the stack.

## Q5. Why is espDelta zero?

It means the stack was cleaned up correctly.

## Conclusion

I learned how to use procedures, pass arguments, and manage the stack. All seven checks passed.