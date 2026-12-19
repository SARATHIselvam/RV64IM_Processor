\# RV64IM 5-Stage In-Order Processor



A SystemVerilog implementation of an RV64IM processor with machine-mode CSR support, built around a five-stage, single-issue, in-order pipeline.



This project explores processor microarchitecture, RTL design, hazard management, memory transactions, control-flow handling, and performance optimization.



\## Architecture Overview



\- \*\*ISA:\*\* RV64IM with Zicsr machine-mode CSR support

\- \*\*Pipeline:\*\* Five stages — IF, ID, EX, MEM, WB

\- \*\*Execution:\*\* Single-issue, in-order

\- \*\*Control flow:\*\* Branches, jumps, redirects, and pipeline flushes

\- \*\*Memory interface:\*\* Separate instruction and data memory request/response interfaces

\- \*\*M-extension:\*\* Iterative division and optimized multiplication

\- \*\*CSR and traps:\*\* Machine-mode CSR operations, exceptions, trap handling, and MRET



\## Microarchitectural Features



\### Instruction Fetch



\- Multiple outstanding instruction fetch transactions.

\- Fetch response tracking and instruction ordering.

\- Fetch queue to decouple instruction responses from downstream pipeline stages.

\- Branch Target Buffer (BTB) and Return Address Stack (RAS) support.

\- Redirect and wrong-path response handling.



\### Pipeline and Hazard Management



\- Data forwarding paths to reduce unnecessary stalls.

\- Load-use hazard detection.

\- Operand availability and pipeline backpressure handling.

\- Control-flow redirect and pipeline flush management.

\- Inter-stage pipeline register control.



\### Execution Unit



\- RV64I integer operations.

\- RV64M multiplication and division operations.

\- Optimized multiplication implementation.

\- Radix-4 restoring division with early-out support.



\### Memory Subsystem



\- Separate instruction and data memory interfaces.

\- Request/response transaction handling.

\- Load and store operation support.

\- Post-retirement store buffering to decouple store retirement from memory draining.



\### Privileged Operations



\- Machine-mode CSR registers and instructions.

\- Exception and trap handling.

\- Machine-mode return (MRET).

\- Cycle and instruction-retirement counters.



\## Verification



The project includes a directed SystemVerilog testbench that constructs and loads its own instruction image.



The regression covers:



\- Integer arithmetic and logical operations.

\- RV64 word operations.

\- RV64M arithmetic, including division edge cases.

\- Load and store operations.

\- Conditional branches and jump instructions.

\- Data forwarding and pipeline hazards.

\- CSR read/write/set/clear operations.

\- ECALL, exceptions, trap handling, and MRET.

\- Memory transaction accounting and request stability.

\- Register and memory result checking.



The testbench also records useful microarchitectural activity, including forwarding events, multiplier/divider stall cycles, redirects, traps, and memory requests.



\*\*Verification scope:\*\* Directed simulation-based regression. This is not yet an exhaustive ISA-compliance, formal-verification, or constrained-random verification environment.



\## Performance Measurements



Two workloads were measured independently:



| Workload | Measured CPI |

|---|---:|

| Directed verification workload | 2.36 |

| Tight-loop benchmark | 1.00005 |



These measurements correspond to different instruction mixes and execution conditions. They should not be interpreted as a universal CPI for the processor.



Performance analysis involved examining pipeline stalls, fetch behavior, memory dependencies, and execution-unit latency, followed by targeted microarchitectural changes.



\## Project Structure



```text

RV64IM\_Zicsr\_5\_Stage\_Inorder/

├── rtl/

│   ├── common/

│   ├── control/

│   ├── csr\_trap/

│   ├── ex\_stage/

│   ├── fpga/

│   ├── hazard/

│   ├── id\_stage/

│   ├── if\_stage/

│   ├── mem/

│   ├── mem\_stage/

│   ├── muldiv/

│   ├── pipe\_regs/

│   ├── pkg/

│   └── wb\_stage/

├── tb/

│   └── tb\_rv64im\_full.sv

├── program\_imem.mem

├── RV64IM\_Zicsr\_5\_Stage\_Inorder.xpr

├── .gitignore

└── README.md

```



\## Running the Project



1\. Open `RV64IM\_Zicsr\_5\_Stage\_Inorder.xpr` using Xilinx Vivado.

2\. Run the behavioral simulation using the supplied testbench.

3\. Inspect the regression summary and waveform activity.



The testbench initializes the instruction and data memories directly. The root-level `program\_imem.mem` is retained as a separate Vivado memory initialization file.



\## Future Work



\- Expand verification with additional directed and randomized scenarios.

\- Improve architectural performance and investigate further CPI reductions.

\- Perform synthesis and timing analysis.

\- Evaluate area and timing trade-offs.

\- Explore physical-design implementation.



\---



\*\*Status:\*\* Ongoing processor design, RTL implementation, and verification project.
