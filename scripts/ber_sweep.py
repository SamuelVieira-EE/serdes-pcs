import subprocess, matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
rows = []
for p, n in [(0,10_000_000),(100,100_000),(1000,200_000),(10_000,1_000_000),
             (100_000,10_000_000),(1_000_000,100_000_000 // 5)]:
    r = subprocess.run(["vvp","build/ber",f"+P={p}",f"+N={n}"],capture_output=True,text=True).stdout.split()
    bits, errs, up = int(r[1]), int(r[2]), float(r[3])
    rows.append((1/p if p else 0, bits, errs, errs/3/bits, up))
print("injected,bits,raw_errors,measured(raw/3),locked_fraction")
for r in rows: print(",".join(f"{v:.6g}" for v in r))
x = [r[0] for r in rows[1:]]
plt.loglog(x, [r[3] for r in rows[1:]], "o-", label="measured (raw/3)")
plt.loglog(x, x, "--", label="ideal"); plt.xlabel("Injected BER"); plt.ylabel("Measured BER")
plt.grid(True, which="both"); plt.legend(); plt.savefig("ber_sweep.png", dpi=200)
