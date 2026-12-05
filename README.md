\# Memory BIST: March Test Engine with Fault Injection



A Memory Built-In Self-Test (MBIST) controller written in Verilog, tested against \*\*2,704 injected SRAM faults\*\* to compare three March algorithms: MATS+, March X and March C-.



Simulated with \*\*Icarus Verilog\*\* and \*\*GTKWave\*\*.



\## Results



| Fault type | Faults injected | MATS+ (5N) | March X (6N) | March C- (10N) |

|---|---|---|---|---|

| Stuck-at (SAF) | 32 | 100% | 100% | 100% |

| Transition (TF) | 32 | 84.4% | 100% | 100% |

| Inversion coupling (CFin) | 480 | 75.0% | 100% | 100% |

| Idempotent coupling (CFid) | 960 | 44.3% | 57.2% | 100% |

| State coupling (CFst) | 960 | 50.0% | 62.5% | 100% |

| Address decoder (AF) | 240 | 100% | 100% | 100% |

| \*\*Total\*\* | \*\*2,704\*\* | \*\*57.8%\*\* | \*\*71.5%\*\* | \*\*100%\*\* |



!\[Fault coverage table](images/coverage\_table.png)



\## What the project does



1\. \*\*SRAM model\*\*: a 16 x 1-bit memory that can be made to behave like a faulty memory. It supports six fault types: SAF, TF, AF, CFin, CFid and CFst.

2\. \*\*MBIST controller (RTL)\*\*: a programmable March test engine with

&#x20;  - an FSM (IDLE, LOAD, RUN, DONE)

&#x20;  - a March step table, where each step is stored as 8 bits (address order, number of operations, operations)

&#x20;  - an up/down address counter

&#x20;  - a comparator that records the first failing address and March step

3\. \*\*Fault campaign\*\*: a testbench that injects every possible single fault, one at a time, and runs all three algorithms on each one (8,112 BIST runs in total).



\## March algorithms implemented



| Algorithm | March elements | Test length |

|---|---|---|

| MATS+ | {⇕(w0); ⇑(r0,w1); ⇓(r1,w0)} | 5N |

| March X | {⇕(w0); ⇑(r0,w1); ⇓(r1,w0); ⇕(r0)} | 6N |

| March C- | {⇕(w0); ⇑(r0,w1); ⇑(r1,w0); ⇓(r0,w1); ⇓(r1,w0); ⇕(r0)} | 10N |



\## Example: why the direction of a March test matters



Fault: CFid <↓;0>. When cell 3 is written from 1 to 0, cell 9 is forced to 0.



\- \*\*March X misses it.\*\* Its only falling write, ⇓(r1,w0), runs in descending order. It reads cell 9 before cell 3 falls, so the corruption is never observed.

\- \*\*March C- catches it.\*\* Its ⇑(r1,w0) element runs in ascending order. Cell 3 falls first, then the read of cell 9 expects 1 and gets 0. The MBIST reports a failure at address 9 in step M2.

\- With the two cells swapped (aggressor 9, victim 3), March X catches the fault too.



!\[Waveform: March X misses the fault, March C- catches it](images/waveform.png)



\## Repository structure



The project was built in seven steps. Each folder is a complete, runnable stage.



| Folder | Contents |

|---|---|

| `step1` | Basic 16-cell SRAM with a write/read testbench |

| `step2` | MBIST controller running MATS+ on the fault-free SRAM |

| `step3` | Stuck-at fault injection |

| `step4` | Programmable MBIST: MATS+, March X, March C- |

| `step5` | All six fault types, one example of each |

| `step6` | Full fault campaign: 2,704 faults, coverage table |

| `step7` | Single coupling-fault waveform (March X vs March C-) |



\## How to run



Requires \[Icarus Verilog](https://bleyer.org/icarus/) (GTKWave is included in the Windows installer).



```

cd step6

iverilog -g2012 -o sim design.sv testbench.sv

vvp sim

```



To view a waveform (for example, Step 7):



```

cd step7

iverilog -g2012 -o sim design.sv testbench.sv

vvp sim

gtkwave dump.vcd step7.gtkw

```



Steps 3 to 5 accept optional command-line fault settings, for example:



```

vvp sim +VIC=7 +VAL=1                              (step 3/4: cell 7 stuck-at-1)

vvp sim +FT=4 +AGG=9 +VIC=3 +TRIG=0 +VAL=0         (step 5: CFid, aggressor 9, victim 3)

```



\## Limitations and next steps



\- The memory is bit-oriented (16 x 1). Word-oriented memories need data backgrounds.

\- Only single faults are injected, not linked or multiple faults.

\- The MBIST records only the first failing address. Full diagnosis and redundancy repair (BISR) are possible extensions.



\## Author



Shreya Metri, M.Tech VLSI Design and Embedded Systems, MSRIT Bangalore

