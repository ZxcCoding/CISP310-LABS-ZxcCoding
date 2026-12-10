# Lab 8 — The Byte Stream

**Name:** [Your name]

**Date:** December 10, 2026

## Question 1 — REPNE SCASB

### a.

- TODO 1: EAX is 6 before DEC and 5 after. DEC removes the matching byte from the count to get its offset.
- StrLen: ECX is 22 before DEC and 21 after. DEC removes the null terminator from the string length.

### b. Backward search

Expected streamOff = 68.

The search moves backward into deadAir instead of forward through the stream. It does not find A5h, and ECX reaches 0.

The self-check should report FAIL for streamOff.

## Question 2 — IntToDec

### a.

- Pushed: 4, 