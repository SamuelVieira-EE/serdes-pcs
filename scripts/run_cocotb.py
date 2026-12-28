import sys
from pathlib import Path
from cocotb_tools.runner import get_runner

root = Path(__file__).resolve().parent.parent
r = get_runner("icarus")
r.build(sources=[root / "rtl" / f for f in ("prbs.sv", "pcs.sv", "axi_lite_regs.sv", "pcs_core.sv")],
        includes=[root / "rtl"], hdl_toplevel="pcs_top", build_dir=root / "build" / "cocotb",
        always=True, timescale=("1ns", "1ps"))
res = r.test(hdl_toplevel="pcs_top", test_module="test_pcs", test_dir=root / "tb",
             build_dir=root / "build" / "cocotb")
from cocotb_tools.check_results import get_results
tests, fails = get_results(res)
sys.exit(1 if fails or not tests else 0)
