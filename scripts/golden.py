import sys
s, out = 0x7F, ""
for _ in range(254):
    out += str(s >> 6)
    s = ((s << 1) & 0x7F) | ((s >> 6) ^ (s >> 5)) & 1
ok = open("build/prbs_bits.txt").read() == out
print("golden model:", "match" if ok else "MISMATCH")
sys.exit(0 if ok else 1)
