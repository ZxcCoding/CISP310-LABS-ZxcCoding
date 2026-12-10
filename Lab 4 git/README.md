# Lab 4 — The Packet Loop

## Description

In this lab, I used branching and looping instructions to process eight telemetry packets. The program checks the synchronization byte and checksum of each packet. Only valid packets are used to calculate temperature and battery statistics.

## Program Results

| Result | Value |
|---|---:|
| Valid packets | 6 |
| Minimum temperature | -73 |
| Maximum temperature | 382 |
| Maximum battery voltage | 4100 mV |
| Low battery count | 2 |

All five self-checks passed.

## Experiment — Signed and Unsigned Comparisons

**Prediction:**

If I replace JBE with JLE in the battery comparison, I expect the program to produce the same results with the current packet data.

**Actual result:**

After replacing JBE with JLE, I built and ran the program. All five checks still passed. The maximum battery voltage remained 4100 mV, and the other results did not change.

**Explanation:**

JBE is used for unsigned comparisons, while JLE is used for signed comparisons. The battery values are zero-extended into a 32-bit register. Therefore, both instructions produce the same result with this data. However, JBE is the correct instruction because battery voltage is unsigned.

## Reflection — Minimum Temperature

The minimum temperature is initialized to the largest signed 32-bit integer. This allows the first valid temperature to replace the initial value.

If the minimum temperature were initialized to zero, the program would still find the correct minimum of -73 with the current data. However, if all temperatures were positive, the minimum would incorrectly remain zero.

Temperature values require signed comparisons because they can be negative. Battery values require unsigned comparisons because they cannot be negative.

## Conclusion

In this lab, I learned how to use conditional jumps, nested loops, and signed and unsigned comparisons. I also learned why packet validation and correct initial values are important when calculating statistics.