import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, FallingEdge, ReadOnly, RisingEdge

CTRL, STATUS, ERR, BITS, INJECT = 0x00, 0x04, 0x08, 0x0C, 0x10

async def reset(d):
    cocotb.start_soon(Clock(d.clk, 10, unit="ns").start())
    for s in ("awvalid", "wvalid", "arvalid", "serial_in", "awaddr", "araddr", "wdata"):
        getattr(d, s).value = 0
    d.wstrb.value, d.bready.value, d.rready.value, d.rst_n.value = 0xF, 1, 1, 0
    await ClockCycles(d.clk, 5)
    await FallingEdge(d.clk)
    d.rst_n.value = 1

async def write(d, addr, val):
    await FallingEdge(d.clk)
    d.awaddr.value, d.wdata.value, d.awvalid.value, d.wvalid.value = addr, val, 1, 1
    await RisingEdge(d.clk)
    await FallingEdge(d.clk)
    d.awvalid.value, d.wvalid.value = 0, 0
    assert d.bvalid.value == 1, "no write response"

async def read(d, addr):
    await FallingEdge(d.clk)
    d.araddr.value, d.arvalid.value = addr, 1
    await RisingEdge(d.clk)
    await FallingEdge(d.clk)
    d.arvalid.value = 0
    assert d.rvalid.value == 1, "no read data"
    return int(d.rdata.value)

def no_assert_fails(d):
    assert int(d.core.assert_fails.value) == 0

@cocotb.test()
async def registers(d):
    await reset(d)
    for a in (CTRL, STATUS, ERR, BITS, INJECT):
        assert await read(d, a) == 0
    await write(d, INJECT, 0x12345678)
    assert await read(d, INJECT) == 0x12345678
    await write(d, ERR, 99)            # read only
    assert await read(d, ERR) == 0

@cocotb.test()
async def prbs_through_pcs(d):
    await reset(d)
    await write(d, CTRL, 0b111)
    await ClockCycles(d.clk, 100_000)
    assert await read(d, STATUS) == 0b111, "did not lock"
    assert await read(d, ERR) == 0
    assert await read(d, BITS) > 70_000    # 8 payload bits per 10 line bits
    no_assert_fails(d)

@cocotb.test()
async def errors_lock_loss_recovery(d):
    await reset(d)
    await write(d, CTRL, 0b111)
    await ClockCycles(d.clk, 2000)
    await write(d, INJECT, 1000)
    await ClockCycles(d.clk, 50_000)
    errs = await read(d, ERR)
    assert errs > 0, "injected errors not counted"
    d._log.info("1 flip per 1000 line bits: %d errors in %d bits", errs, await read(d, BITS))
    await write(d, INJECT, 7)
    lost = False
    for _ in range(200):
        await ClockCycles(d.clk, 100)
        lost = lost or (await read(d, STATUS) & 0b110) != 0b110
    assert lost, "heavy errors never dropped lock"
    await write(d, INJECT, 0)
    await ClockCycles(d.clk, 5000)
    assert await read(d, STATUS) == 0b111, "did not recover"
    before = await read(d, ERR)
    await ClockCycles(d.clk, 20_000)
    assert await read(d, ERR) == before
    no_assert_fails(d)

@cocotb.test()
async def no_lock_on_dead_line(d):
    await reset(d)
    await write(d, CTRL, 0b011)        # external input, held at 0
    await ClockCycles(d.clk, 5000)
    assert await read(d, STATUS) == 0b001
