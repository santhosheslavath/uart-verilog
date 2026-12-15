# UART in Verilog (`uart-verilog`)

A parameterized 8N1-style (8 data bits, no parity, 1 stop bit) UART transmitter and receiver implemented in Verilog HDL with a self-checking loopback testbench and a `Makefile` workflow for Icarus Verilog (`iverilog` / `vvp`) and GTKWave.

## Repository Structure

```text
uart-verilog/
├── rtl/
│   ├── uart_tx.v
│   └── uart_rx.v
├── sim/
│   └── uart.gtkw       # GTKWave signal layout (uart.vcd & .vvp generated at runtime)
├── tb/
│   └── uart_tb.v
├── .gitignore
├── Makefile
├── README.md
└── run_sim.py          # Python runner for single-run & multi-baud sweep checks
```

## Architecture & Design

- **`rtl/uart_tx.v` (`uart_tx`)**: Implements a 4-state FSM (`IDLE` -> `START` -> `DATA` -> `STOP`) with a 16-bit clock counter (`clk_cnt`) and 3-bit bit index (`bit_idx`). Holds `tx` high (`1'b1`) when idle, drives a `0` start bit, shifts out `tx_data[7:0]` LSB-first over `CLKS_PER_BIT` cycles per bit, drives a `1` stop bit, and pulses `tx_done` for one clock cycle upon completion.
- **`rtl/uart_rx.v` (`uart_rx`)**: Passes the asynchronous `rx` input through a 2-stage flip-flop synchronizer (`rx_sync1`, `rx_sync2`) reset to `1'b1`. Detects a falling edge to `0` in `IDLE`, verifies `rx_sync2 == 1'b0` at mid-bit `(CLKS_PER_BIT - 1) / 2` in `START`, samples each of the 8 data bits into `shift` every `CLKS_PER_BIT` cycles in `DATA`, and asserts a 1-cycle `rx_valid` pulse with `rx_data` in `STOP` if `rx_sync2 == 1'b1`.
- **`tb/uart_tb.v` (`uart_tb`)**: Instantiates `uart_tx` and `uart_rx` with a 100 MHz clock (`#5 clk = ~clk`), loops `u_tx.tx` directly into `u_rx.rx` via `line`, sends 8 test bytes (`8'h55`, `8'hAA`, `8'h00`, `8'hFF`, `8'h3C`, `8'hA5`, `8'h01`, `8'h80`) via `send_and_check`, dumps waveforms to `sim/uart.vcd`, checks for mismatches, and includes a `#2000000` timeout watchdog.

```text
+-------------------------------------------------------------------+
|                             uart_tb                               |
|                                                                   |
|  clk, rst, tx_start, tx_data[7:0]                                 |
|        |                                                          |
|        v                                                          |
|  +-----------+    line (tx -> rx)    +-----------+                |
|  |  uart_tx  | -------------------> |  uart_rx  | ---> rx_data[7:0]
|  +-----------+                      +-----------+ ---> rx_valid   |
|     |       |                                                     |
|  tx_busy  tx_done                                                 |
+-------------------------------------------------------------------+
```

## Parameters

Both `uart_tx` and `uart_rx` expose a single parameter:

| Parameter | Default | Description |
| :--- | :--- | :--- |
| `CLKS_PER_BIT` | `16` | Number of `clk` cycles per UART bit period (`round(F_clk / BAUD_RATE)`). For example, at a 100 MHz clock (`100_000_000` Hz), `CLKS_PER_BIT = 16` corresponds to a `6.25 Mbps` bit rate (`100_000_000 / 16`), while `115200` baud would require `CLKS_PER_BIT = 868`. |

## Module Interfaces

### `uart_tx` (`rtl/uart_tx.v`)

| Port | Direction | Width | Active / Notes |
| :--- | :--- | :--- | :--- |
| `clk` | `input` | `1` | System clock (rising-edge triggered) |
| `rst` | `input` | `1` | Synchronous active-high reset |
| `tx_start` | `input` | `1` | Active-high pulse to latch `tx_data` and start a frame in `IDLE` |
| `tx_data` | `input` | `8` | Parallel byte to transmit (LSB sent first) |
| `tx` | `output` | `1` | Serial UART output (`1'b1` idle/stop, `1'b0` start bit) |
| `tx_busy` | `output` | `1` | High (`1'b1`) while transmitting `START`, `DATA`, or `STOP` |
| `tx_done` | `output` | `1` | Single-cycle pulse (`1'b1`) at completion of `STOP` bit |

### `uart_rx` (`rtl/uart_rx.v`)

| Port | Direction | Width | Active / Notes |
| :--- | :--- | :--- | :--- |
| `clk` | `input` | `1` | System clock (rising-edge triggered) |
| `rst` | `input` | `1` | Synchronous active-high reset |
| `rx` | `input` | `1` | Asynchronous serial UART input (synchronized via 2 FFs) |
| `rx_data` | `output` | `8` | Received byte latched on a valid stop bit |
| `rx_valid` | `output` | `1` | Single-cycle pulse (`1'b1`) when a valid byte is received |

## Simulation & Build Steps

The root `Makefile` compiles `rtl/uart_tx.v`, `rtl/uart_rx.v`, and `tb/uart_tb.v` with `iverilog -g2012 -Wall` into `sim/uart_sim.vvp` and executes it with `vvp` to generate `sim/uart.vcd`.

1. **Clone the repository**
   ```bash
   git clone [https://github.com/santhosheslavath/uart-verilog.git](https://github.com/santhosheslavath/uart-verilog.git)
   cd uart-verilog
   ```

2. **Compile and run the testbench**
   ```bash
   make sim
   ```
   *(Running `make` alone also runs the default `all` -> `sim` target.)*

3. **Compile only**
   ```bash
   make compile
   ```

4. **View waveforms in GTKWave**
   ```bash
   make wave
   ```
   Opens `sim/uart.vcd` using `sim/uart.gtkw` (generating `sim/uart.vcd` first if needed).

5. **Run simulations via Python (`run_sim.py` / `make py-sim` / `make py-sweep`)**
   ```bash
   python3 run_sim.py
   python3 run_sim.py --clks-per-bit 16
   python3 run_sim.py --wave
   python3 run_sim.py --sweep 4 8 16 64
   make py-sim
   make py-sweep
   ```

6. **Clean build and simulation artifacts**
   ```bash
   make clean
   ```
   Removes `sim/uart_sim.vvp`, `sim/uart.vcd`, and any stray `sim/check` or `sim/uart_sim` binaries while preserving `sim/uart.gtkw`.