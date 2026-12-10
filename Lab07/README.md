# Lab 7 — Flags, Masks & Shifts

**Name:** [Your name]

**Date:** December 9, 2026

## Question 1

a. Before SHR: `0011 0101`

After SHR: `0000 0011`

b. The original bits 7–4 moved to bits 3–0. AND is not needed because SHR removes the lower four bits, and the upper bits were already zero.

## Question 2

a. XOR flips bits instead of setting them to a specific value. The result depends on the original mode.

To set the mode to SCIENCE (2):

```
and eax, 0FFFFFF0Fh
or eax, 20h
```

AND clears the old mode, and OR sets the new mode without changing the lower four bits.

For flags4 = 35h, the result is 25h (`0010 0101`).
