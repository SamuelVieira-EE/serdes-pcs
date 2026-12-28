# Run from the project root in an [OSS CAD Suite] PowerShell window.
New-Item -ItemType Directory -Force build | Out-Null
yosys -q -p "read_verilog -sv -Irtl rtl/prbs.sv rtl/pcs.sv rtl/pcs_core.sv fpga/top.sv; synth_gowin -top top -json build/fpga.json"
if ($LASTEXITCODE) { exit 1 }
nextpnr-himbaechel --json build/fpga.json --write build/fpga_pnr.json --device GW1NR-LV9QN88PC6/I5 --vopt family=GW1N-9C --vopt cst=fpga/tangnano9k.cst --freq 27
if ($LASTEXITCODE) { exit 1 }
gowin_pack -d GW1N-9C -o build/fpga.fs build/fpga_pnr.json
