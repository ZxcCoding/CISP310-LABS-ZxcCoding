# Lab 9 — Floating-Point Arithmetic

**Name:** [Your name]

**Date:** December 10, 2026

## Question 1

a. ST(0) = 138.1666...

b. Stack depth = 1.

c. Integer division removes the fractional part.

## Question 2

a. IDIV has an error of 0.666..., while FISTP has an error of 0.333....

b. IDIV truncates toward zero. FISTP rounds to the nearest integer by default.

## Question 3

a. FIST stores 3566, and all three checks still pass.

b. ST(0) contains 3565.666..., and the stack depth is 1.

c. The ninth run fails because the FPU stack can hold only eight values.

## Question 4

a. sumTemp = 0 and validCount = 0.

b. FISTP stores -2147483648 (80000000h) with the default masked exceptions.

c. The guard skips division, leaving avgC_x100 unchanged.

## Conclusion

I learned how to perform floating-point calculations and manage the FPU stack using FILD and FISTP.