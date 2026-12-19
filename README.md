# RV64IM Processor — Five-Stage In-Order Microarchitecture

A SystemVerilog implementation of a 64-bit RISC-V processor featuring a five-stage, single-issue, in-order pipeline, machine-mode CSR support, an optimized instruction-fetch frontend, and a transaction-aware memory subsystem.

This project focuses on the design and implementation of processor microarchitecture, from architectural specification and RTL development to simulation-based verification and performance analysis.

The objective was not just to implement an instruction set, but to understand how microarchitectural decisions influence pipeline utilization, execution latency, memory behavior, and overall processor performance.

---

## Architecture at a Glance

| Feature | Implementation |
|---|---|
| ISA | RV64IM + Zicsr |
| XLEN | 64 bits |
| Pipeline | Five stages: IF, ID, EX, MEM, WB |
| Issue model | Single-issue, in-order |
| Instruction fetch | Multiple outstanding transactions |
| Branch prediction | BTB and Return Address Stack |
| Hazard management | Forwarding, interlocks, stall and flush control |
| Multiplication | Optimized multiplication datapath |
| Division | Radix-4 restoring divider with early-out |
| Memory subsystem | Separate instruction and data interfaces |
| Store handling | Post-retirement store buffer |
| Privileged support | Machine-mode CSR operations, traps and MRET |

## Microarchitecture

### 1. Instruction Fetch Frontend

The frontend was developed to reduce instruction-fetch latency and prevent the processor pipeline from unnecessarily waiting for individual memory responses.

Key features:

- Multiple outstanding instruction-fetch transactions.
- Fetch response tracking and in-order instruction delivery.
- Fetch FIFO to decouple memory responses from downstream pipeline stages.
- Branch Target Buffer (BTB) for branch prediction.
- Return Address Stack (RAS) for return-address prediction.
- Redirect handling and wrong-path response management.

The frontend separates instruction request generation, response tracking, and instruction delivery, allowing fetch activity to continue while earlier transactions are outstanding.

### 2. Pipeline Control and Hazard Management

The processor uses a five-stage pipeline with explicit handling of data dependencies, control-flow changes, and execution backpressure.

Implemented mechanisms:

- EX-stage operand forwarding.
- Load-use hazard detection.
- CSR dependency interlocking.
- Pipeline stall and hold control.
- Redirect and flush management.
- Inter-stage pipeline register control.
- Coordination between memory backpressure and execution-unit latency.

A key design consideration was ensuring that pipeline control decisions remain consistent when multiple events compete to control pipeline progression.

### 3. Execution Unit — RV64IM

The execution datapath supports RV64I integer operations and the RV64M multiplication and division extensions.

**Multiplication**
- Optimized multiplication datapath.
- Dedicated multiplication pipeline.

**Division**
- Radix-4 restoring division.
- Two quotient-bit iterations per active iteration cycle.
- Leading-zero-based early termination.
- Signed and unsigned division handling.
- Divide-by-zero and arithmetic edge-case handling.

The iterative division implementation reduces the number of iterations required compared with a one-quotient-bit-per-cycle approach.

### 4. Memory Subsystem

The memory subsystem uses separate instruction and data request/response interfaces.

Implemented features:

- Instruction and data memory wrappers.
- Request/response transaction management.
- Response tracking and transaction association.
- Load and store formatting.
- Address-alignment and access checks.
- Post-retirement store buffering.

**Store buffer**

A store buffer was introduced to decouple store retirement from the subsequent draining of stores to data memory.

This allows the processor to make progress without requiring every store to complete its external memory transaction before retirement, while preserving the required store ordering and memory-dependency behavior.

### 5. Privileged Architecture

Machine-mode privileged functionality includes:

- CSR read, write, set, and clear operations.
- Machine-mode CSR register file.
- Exception detection and arbitration.
- Trap entry and control transfer.
- Machine-mode return using MRET.
- Cycle and instruction-retirement counters.

The CSR and trap logic is integrated with pipeline control to handle exceptional control-flow transitions.

---

## Performance Analysis

Performance optimization was driven by observing actual pipeline behavior rather than relying only on the theoretical throughput of a five-stage pipeline.

The development process involved examining:

- Instruction-fetch stalls.
- Data dependencies and forwarding.
- Memory transaction latency.
- Multiplier and divider execution latency.
- Pipeline redirects and control-flow penalties.
- Retirement activity and CPI.

Architectural changes were then evaluated against the resulting simulation behavior.

### Measured CPI

| Workload | Measured CPI |
|---|---:|
| Directed verification workload | 2.36 |
| Tight-loop benchmark | 1.00005 |

These are measurements from two different workloads and instruction mixes. They are not interchangeable and do not represent a universal processor CPI.

The tight-loop result demonstrates near-one-cycle average retirement spacing for that particular benchmark. It should not be interpreted as evidence that every instruction workload achieves the same throughput.

---

## Verification

The project includes a directed SystemVerilog testbench:

`tb/tb_rv64im_full.sv`

The testbench constructs and initializes its own instruction image and checks architectural results and selected microarchitectural behavior.

### Verification coverage

| Area | Tested functionality |
|---|---|
| Integer execution | Arithmetic and logical operations |
| Word operations | RV64 word instructions |
| M extension | Multiplication, division, remainder and edge cases |
| Memory | Loads and stores |
| Control flow | Conditional branches and jumps |
| Hazard handling | Forwarding and pipeline dependencies |
| CSR | Read, write, set and clear operations |
| Exceptions | ECALL, exception and trap handling |
| Privileged control | MRET |
| Memory transactions | Request/response accounting and request stability |
| Architectural state | Register and memory result checking |

The testbench also records microarchitectural activity, including forwarding events, redirects, memory requests, and multiplier/divider stall cycles.

**Verification status:** Directed simulation-based regression. The project does not yet claim exhaustive RISC-V ISA compliance, formal verification, or constrained-random verification.

---

## Design and Development Approach

The processor evolved through an iterative microarchitecture-driven development process.

1. **Architectural specification** — Defined the instruction-set scope, pipeline organization, execution behavior, and memory interfaces.
2. **Microarchitectural design** — Established pipeline responsibilities, datapath organization, control flow, and dependency handling.
3. **RTL implementation** — Translated the design into modular SystemVerilog components.
4. **RTL review and debugging** — Inspected control paths, transaction behavior, and module interactions.
5. **Simulation and performance analysis** — Evaluated architectural correctness and identified performance bottlenecks.
6. **Microarchitectural refinement** — Modified selected structures and control mechanisms based on observed stalls and execution behavior.
7. **Regression testing** — Re-evaluated the modified design against the directed testbench.

An important part of this project was learning that a functionally correct pipeline does not automatically produce an efficient microarchitecture. Performance depends heavily on how the frontend, execution units, memory subsystem, and pipeline-control mechanisms interact.

---

## Repository Structure

```text
RV64IM_Processor/
│
├── rtl/
│   ├── common/       # Common datapath components
│   ├── control/      # Pipeline control and event arbitration
│   ├── csr_trap/     # CSR, exception and trap logic
│   ├── ex_stage/     # ALU, branch and execution datapath
│   ├── fpga/         # FPGA integration top
│   ├── hazard/       # Forwarding and hazard detection
│   ├── id_stage/     # Decode and register file
│   ├── if_stage/     # Fetch frontend, BTB, RAS and FIFO
│   ├── mem/          # Instruction/data memory subsystem
│   ├── mem_stage/    # LSU, formatting and store buffer
│   ├── muldiv/       # Multiplication and division units
│   ├── pipe_regs/    # Pipeline registers
│   ├── pkg/          # SystemVerilog packages
│   ├── wb_stage/     # Writeback and retirement
│   ├── rv64im_core.sv
│   └── rv64im_soc.sv
│
├── tb/
│   └── tb_rv64im_full.sv
│
├── program_imem.mem
├── RV64IM_Zicsr_5_Stage_Inorder.xpr
├── .gitignore
└── README.md
```

---

## Running the Project

The repository includes the Xilinx Vivado project.

1. Clone the repository:

   ```bash
   git clone https://github.com/SARATHIselvam/RV64IM_Processor.git
   ```

2. Open `RV64IM_Zicsr_5_Stage_Inorder.xpr` in Xilinx Vivado.

3. Run the behavioral simulation using `tb/tb_rv64im_full.sv` as the testbench.

4. Inspect the simulation transcript, regression checks, and waveform activity.

The testbench initializes instruction and data memories directly. The root-level `program_imem.mem` is retained as a separate Vivado memory initialization file.

---

## Current Scope and Future Work

This repository represents an ongoing processor design, RTL implementation, and verification project.

Potential next steps include:

- Expand directed verification and introduce constrained-random testing.
- Develop a more comprehensive ISA compliance test strategy.
- Extend verification of privileged and interrupt behavior.
- Investigate further frontend and memory-system optimizations.
- Perform synthesis and timing analysis.
- Evaluate area, timing, and implementation trade-offs.
- Explore RTL-to-GDS physical-design implementation.

---

## Author

**Sarathi Selvam D**

Electronics and Communication Engineering  
Sri Venkateswara College of Engineering

[GitHub](https://github.com/SARATHIselvam) · [LinkedIn](https://linkedin.com/in/sarathi-selvam-d/)

---

*An ongoing exploration of computer architecture, microarchitecture, RTL design, and processor performance optimization.*
