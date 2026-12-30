# UVM test

Simple UVM test: 100 random bytes into pcs_tx, checked coming out of pcs_rx.

- design.sv - pcs_tx / pcs_rx
- testbench.sv - item, sequence, driver, monitor, scoreboard, env, test
- tables_8b10b.svh - 8b/10b tables, generated, do not edit

Needs a UVM simulator (Verilator with UVM, or EDA Playground). Icarus cannot run UVM.
Not yet run - first run is the real check.

Still to add: constraints (K-chars, error injection), functional coverage, assertions, more tests.
