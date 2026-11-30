#!/usr/bin/env python3
"""Plot an ngspice `wrdata` file containing v(A) and v(Y) (time, A, time, Y columns)."""
import sys
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

src, out = sys.argv[1], sys.argv[2]
t, a, y = [], [], []
with open(src) as f:
    for line in f:
        c = line.split()
        if len(c) >= 4:
            t.append(float(c[0]) * 1e9)
            a.append(float(c[1]))
            y.append(float(c[3]))

fig, ax = plt.subplots(figsize=(10, 4.5))
ax.plot(t, a, label="Input A", linewidth=1.4)
ax.plot(t, y, label="Output Y", linewidth=1.4)
for lvl, txt in ((0.66, "20%"), (1.65, "50%"), (2.64, "80%")):
    ax.axhline(lvl, color="grey", linestyle=":", linewidth=0.8)
    ax.text(t[-1], lvl, f" {txt}", va="center", fontsize=8, color="grey")
ax.set_xlabel("Time (ns)")
ax.set_ylabel("Voltage (V)")
ax.set_title("sky130_inv transient response (VDD = 3.3 V, Cload = 2 fF)")
ax.grid(alpha=0.3)
ax.legend(loc="upper right")
fig.tight_layout()
fig.savefig(out, dpi=150)
print("wrote", out)
