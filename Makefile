IVERILOG ?= iverilog
VVP      ?= vvp
GTKWAVE  ?= gtkwave

# Paths & sources
RTL_SRCS := rtl/uart_tx.v rtl/uart_rx.v
TB_SRC   := tb/uart_tb.v
SRCS     := $(RTL_SRCS) $(TB_SRC)

SIM_DIR  := sim
SIM_BIN  := $(SIM_DIR)/uart_sim.vvp
VCD_FILE := $(SIM_DIR)/uart.vcd
GTKW_CFG := $(SIM_DIR)/uart.gtkw

# Compiler flags
IVFLAGS  := -g2012 -Wall

.PHONY: all compile sim wave clean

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

clean:
	rm -f $(SIM_BIN) $(VCD_FILE) sim/check sim/uart_sim