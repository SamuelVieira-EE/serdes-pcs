# SerDes PCS
PRBS7 -> 8b/10b -> serializer -> comma alignment -> decoder -> PRBS checker, with AXI-Lite registers.

| Command | What it runs |
|---|---|
| `make all` | PRBS, TX->RX link, async FIFO |
| `make extra` | golden model, no false lock, FIFO churn, byte x disparity coverage |
| `make cocotb` | AXI-Lite registers, PRBS through the PCS, error injection, lock loss/recovery |
| `make board` | FPGA top with a simulated jumper, decodes its UART |
| `make ber` | BER sweep (PRBS -> injector -> checker, not through 8b/10b) |

Needs Icarus, Python, `pip install cocotb matplotlib`.

## Board (Tang Nano 9K)
`.\fpga\build.ps1`, then `openFPGALoader -b tangnano9k build/fpga.fs`.
Jumper pin 25 (TX) to pin 26 (RX). LED0 comma lock, LED1 PRBS lock, LED2 heartbeat.
S1 injects light errors, S2 heavy. UART 115200: lock, errors, bits (hex).
27 Mbit/s, one clock domain. **Not yet run on hardware.**

## Notes
- Bit order: code[9] = 'a', sent first.
- Checker is self-synchronizing: one flipped PRBS bit counts 3 errors.
- Through 8b/10b, one line error can corrupt several decoded bits, so ERR_COUNT there is not line BER.
- Every 16th symbol is a K28.5 so the receiver can align.

## Not done
UVM (needs a UVM-capable simulator), concurrent SVA (checks are immediate assertions),
async FIFO integration into the PCS, PLL/two-clock operation, hardware loopback run.
