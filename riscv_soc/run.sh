#!/usr/bin/env bash
# Build the firmware and run rvsoc in simulation.
#   bash run.sh fw     -> compile firmware (RISC-V GCC, rv32i)
#   bash run.sh rtl    -> RTL simulation (picorv32 RTL)
#   bash run.sh gl     -> gate-level simulation with the post-route netlist of the hardened chip
#   bash run.sh all    -> all of the above + compare RTL vs GL outputs
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
B="${BUILD:-$HOME/vsd/rvsoc_build}"
RES="$HERE/results"
PDK_ROOT="$(realpath "${PDK_ROOT:-$HOME/.ciel}")"
PICORV32_RTL="${PICORV32_RTL:-$HOME/vsd/OpenLane/designs/ci/picorv32a/src/picorv32a.v}"
GL_NETLIST="${GL_NETLIST:-$HOME/vsd/OpenLane/designs/picorv32a/runs/final/results/final/verilog/gl/picorv32.v}"
SCL="$PDK_ROOT/sky130A/libs.ref/sky130_fd_sc_hd/verilog"
mkdir -p "$B" "$RES"
CC=riscv64-unknown-elf

fw () {
  for f in start.S main.c link.ld makehex.py; do tr -d '\r' < "$HERE/fw/$f" > "$B/$f"; done
  $CC-gcc -march=rv32i -mabi=ilp32 -O2 -nostdlib -ffreestanding -fno-builtin -Wall \
      -T "$B/link.ld" -o "$B/firmware.elf" "$B/start.S" "$B/main.c"
  $CC-objcopy -O binary "$B/firmware.elf" "$B/firmware.bin"
  python3 "$B/makehex.py" "$B/firmware.bin" "$B/firmware.hex"
  $CC-objdump -d "$B/firmware.elf" > "$RES/firmware.lst"
  $CC-size "$B/firmware.elf" | tee "$RES/firmware_size.txt"
  echo "instructions used: $(awk -F'\t' 'NF>=3{split($3,a," ");print a[1]}' "$RES/firmware.lst" | sort | uniq -c | sort -rn | wc -l) distinct opcodes" >> "$RES/firmware_size.txt"
  cp "$B/firmware.hex" "$RES/firmware.hex"
}

src () { tr -d '\r' < "$1" > "$B/$(basename "$1")"; echo "$B/$(basename "$1")"; }

rtl () {
  iverilog -g2012 -o "$B/rtl.vvp" -DFW="\"$B/firmware.hex\"" -DOUT="\"$B/rtl\"" \
      "$(src "$HERE/tb/tb_rvsoc.v")" "$(src "$HERE/rtl/rvsoc.v")" "$PICORV32_RTL"
  ( cd "$B" && /usr/bin/time -f "RTL sim wall time: %e s" vvp -n rtl.vvp ) 2>&1 | tee "$RES/rtl_sim.log"
  cp "$B/rtl_uart.log" "$RES/rtl_uart.log"; cp "$B/rtl_gpio.log" "$RES/rtl_gpio.log"
}

gl () {
  iverilog -g2012 -o "$B/gl.vvp" -DGL -DFUNCTIONAL -DUNIT_DELAY=#1 -DUSE_POWER_PINS \
      -DFW="\"$B/firmware.hex\"" -DOUT="\"$B/gl\"" \
      "$SCL/primitives.v" "$SCL/sky130_fd_sc_hd.v" "$(src "$HERE/tb/gl_cells.v")" \
      "$GL_NETLIST" "$(src "$HERE/tb/tb_rvsoc.v")" "$(src "$HERE/rtl/rvsoc.v")"
  ( cd "$B" && /usr/bin/time -f "GL sim wall time: %e s" vvp -n gl.vvp ) 2>&1 | tee "$RES/gl_sim.log"
  cp "$B/gl_uart.log" "$RES/gl_uart.log"; cp "$B/gl_gpio.log" "$RES/gl_gpio.log"
}

compare () {
  if diff -q "$RES/rtl_uart.log" "$RES/gl_uart.log" >/dev/null && diff -q "$RES/rtl_gpio.log" "$RES/gl_gpio.log" >/dev/null; then
    echo "RTL and gate-level outputs are IDENTICAL (UART text, GPIO trace and cycle count)" | tee "$RES/compare.txt"
  else
    echo "RTL and gate-level outputs DIFFER" | tee "$RES/compare.txt"
    diff "$RES/rtl_uart.log" "$RES/gl_uart.log" | tee -a "$RES/compare.txt" || true
  fi
}

case "${1:-all}" in
  fw) fw ;; rtl) rtl ;; gl) gl ;; compare) compare ;;
  all) fw; rtl; gl; compare ;;
esac
