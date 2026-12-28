IV = iverilog -g2012 -I rtl
all: tables
	-mkdir build
	$(IV) -o build/prbs rtl/prbs.sv tb/tb_prbs.sv && vvp build/prbs
	$(IV) -o build/link rtl/pcs.sv tb/tb_link.sv && vvp build/link
	$(IV) -o build/fifo rtl/async_fifo.sv tb/tb_fifo.sv && vvp build/fifo
ber:
	-mkdir build
	$(IV) -o build/ber rtl/prbs.sv tb/tb_ber.sv && python scripts/ber_sweep.py
tables:
	python scripts/gen_8b10b.py
extra:
	-mkdir build
	$(IV) -o build/extra rtl/prbs.sv rtl/pcs.sv rtl/async_fifo.sv tb/tb_extra.sv && vvp build/extra
	python scripts/golden.py
cocotb:
	python scripts/run_cocotb.py
board:
	-mkdir build
	$(IV) -o build/top rtl/prbs.sv rtl/pcs.sv rtl/axi_lite_regs.sv rtl/pcs_core.sv fpga/top.sv tb/tb_top.sv && vvp build/top
