#!/usr/bin/env python3
"""Plot UART TX and GPIO activity of rvsoc from a VCD (top-level signals only)."""
import sys
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

vcd, out = sys.argv[1], sys.argv[2]
ids, changes, t = {}, {}, 0
with open(vcd) as f:
    for line in f:
        line = line.strip()
        if line.startswith("$var"):
            p = line.split()
            ids.setdefault(p[3], p[4])
        elif line.startswith("#"):
            t = int(line[1:])
        elif line and line[0] in "01xz" and line[1:] in ids:
            changes.setdefault(ids[line[1:]], []).append((t, line[0]))
        elif line.startswith("b"):
            v, i = line[1:].split()
            if i in ids:
                changes.setdefault(ids[i], []).append((t, v))

def steps(name, conv):
    xs, ys = [], []
    for tt, v in changes[name]:
        try:
            y = conv(v)
        except ValueError:
            continue
        xs.append(tt / 1e6); ys.append(y)       # ps -> us
    return xs, ys

ux, uy = steps("uart_tx", int)
gx, gy = steps("gpio_out", lambda v: int(v, 2))
end_us = max(ux[-1], gx[-1]) * 1.02

fig, axs = plt.subplots(3, 1, figsize=(11, 7.5), gridspec_kw={"height_ratios": [1, 1, 1.2]})
axs[0].step(ux, uy, where="post", lw=0.6)
axs[0].set_xlim(0, end_us); axs[0].set_yticks([0, 1])
axs[0].set_title("UART TX line — whole firmware run (each burst is one printed line)")

# zoom: first three characters ("\r", "\n", "=")
first = next(x for x, y in zip(ux, uy) if y == 0)
win = 3 * 10 * 16 * 20e-3                      # 3 chars x 10 bits x 16 clk x 20 ns
axs[1].step(ux, uy, where="post", lw=1.2)
axs[1].set_xlim(first - 0.2, first + win + 0.2); axs[1].set_yticks([0, 1])
axs[1].set_title("UART TX zoom — first three bytes 0x0D '\\r', 0x0A '\\n', 0x3D '=' (8N1, 16 clocks/bit)")

axs[2].step(gx, gy, where="post", lw=1.2, color="tab:green")
axs[2].set_xlim(0, end_us); axs[2].set_ylim(-10, 270)
axs[2].set_yticks([0, 0x80, 0xA5, 0xFF]); axs[2].set_yticklabels(["0x00", "0x80", "0xA5", "0xFF"])
axs[2].set_title("GPIO_OUT — walking-one LED pattern, echo of switches (0xA5), PASS pattern (0xFF)")
axs[2].set_xlabel("time (µs) @ 50 MHz")
for a in axs:
    a.grid(alpha=0.3)
fig.tight_layout()
fig.savefig(out, dpi=140)
print("wrote", out)
