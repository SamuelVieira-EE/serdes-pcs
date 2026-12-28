# SerDes PCS

SerDes PCS in SystemVerilog. Simulation only for now.

## What it does
- PRBS7 generator and checker, period 127
- 8b/10b encode and decode, K28.5 comma, running disparity
- TX: byte to 8b/10b to serial
- RX: serial to comma alignment to byte, hunt, check, lock
- Async FIFO with Gray pointers and 2 flop synchronizers for clock crossing
- BER sweep with error injection

## Files
- rtl/prbs.sv - PRBS generator and checker
- rtl/pcs.sv - TX and RX
- rtl/tables_8b10b.svh - 8b/10b tables, made by script
- rtl/async_fifo.sv - async FIFO
- tb/tb_prbs.sv - PRBS test
- tb/tb_link.sv - TX to RX link test, all offsets, noise, lock drop
- tb/tb_fifo.sv - FIFO test
- tb/tb_ber.sv - BER test
- scripts/gen_8b10b.py - makes the tables
- scripts/ber_sweep.py - runs BER sweep, makes plot
- ber_sweep.png - BER plot
- Makefile - test commands

## Test it
Needs Icarus Verilog, Make, Python, matplotlib.
```
make
make ber
```
Tests pass on my laptop: prbs 0 failures, link 0 failures, fifo 0 failures, 10016 pushed and popped.

Bit order: code[9] is a, sent first. Checker is self synchronizing, 1 wire error counts as 3, so BER is raw divided by 3. BER sweep is PRBS to injector to checker, not through 8b/10b yet.

## Not done yet
- AXI-Lite registers
- PRBS through the PCS
- UVM, SVA, coverage, cocotb, CI
- Tang Nano top, pins, PLL, UART, loopback on board

## Tools
SystemVerilog, Icarus Verilog, Python, matplotlib
