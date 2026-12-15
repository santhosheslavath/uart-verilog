IVERILOG ?= iverilog
VVP      ?= vvp
GTKWAVE  ?= gtkwave
PYTHON   ?= python3

# Paths & sources
RTL_SRCS  := rtl/uart_tx.v rtl/uart_rx.v
TB_SRC    := tb/uart_tb.v
SRCS      := $(RTL_SRCS) $(TB_SRC)
PY_RUNNER := run_sim.py
SWEEP_CPB ?= 4 8 16 64

SIM_DIR  := sim
SIM_BIN  := $(SIM_DIR)/uart_sim.vvp
VCD_FILE := $(SIM_DIR)/uart.vcd
GTKW_CFG := $(SIM_DIR)/uart.gtkw

# Compiler flags
IVFLAGS  := -g2012 -Wall

.PHONY: all compile sim wave clean py-sim py-sweep

all: sim

$(SIM_DIR):
	mkdir -p $(SIM_DIR)

compile: $(SIM_BIN)

$(SIM_BIN): $(SRCS) | $(SIM_DIR)
	$(IVERILOG) $(IVFLAGS) -o $@ $(SRCS)

$(VCD_FILE): $(SIM_BIN)
	$(VVP) $<

sim: $(VCD_FILE)

wave: $(VCD_FILE)
	$(GTKWAVE) $(VCD_FILE) $(GTKW_CFG) &

py-sim:
	$(PYTHON) $(PY_RUNNER)

py-sweep:
	$(PYTHON) $(PY_RUNNER) --sweep $(SWEEP_CPB)

clean:
	rm -f $(SIM_BIN) $(VCD_FILE) sim/check sim/uart_sim