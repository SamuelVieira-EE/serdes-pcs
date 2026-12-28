IV = iverilog -g2012 -I rtl
all: tables
	if not exist build mkdir build
	$(IV) -o build/prbs rtl/prbs.sv tb/tb_prbs.sv && vvp build/prbs
	$(IV) -o build/link rtl/pcs.sv tb/tb_link.sv && vvp build/link
	$(IV) -o build/fifo rtl/async_fifo.sv tb/tb_fifo.sv && vvp build/fifo
ber:
	if not exist build mkdir build
	$(IV) -o build/ber rtl/prbs.sv tb/tb_ber.sv && python scripts/ber_sweep.py
tables:
	python scripts/gen_8b10b.py
