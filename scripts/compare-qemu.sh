#!/bin/sh
# Run in the scope repository root after a build. QEMU is only a reference.
set -eu
command -v qemu-system-riscv32 >/dev/null 2>&1 || { echo 'qemu-system-riscv32 required for this check' >&2; exit 1; }
runner=.lin/bin/scope
if [ ! -x "$runner" ]; then runner=.lin/bin/scope.exe; fi
elf=.lin/bin/scope.elf
mkdir -p .lin/tmp
out=$(mktemp -d .lin/tmp/compare.XXXXXXXX)
printf h > "$out/key"
"$runner" "$elf" --keys h --frames 3 --ppm "$out/lin.ppm" --stats

# Wait for the first frozen acquisition before asking the monitor to copy the display.
{
  i=0
  while ! grep -q 'hold=1' "$out/serial.log" 2>/dev/null && [ "$i" -lt 100 ]; do
    sleep 0.05
    i=$((i + 1))
  done
  sleep 0.3
  echo "screendump $out/qemu.ppm"
  sleep 0.2
  echo quit
} | timeout 12 qemu-system-riscv32 -machine virt -m 64M -bios none -kernel "$elf" \
    -device ramfb -display none -monitor stdio \
    -chardev "file,id=uart0,path=$out/serial.log,input-path=$out/key" \
    -serial chardev:uart0 > "$out/monitor.log"
grep 'hold=1' "$out/serial.log"
cmp "$out/lin.ppm" "$out/qemu.ppm"
sha256sum "$out/lin.ppm" "$out/qemu.ppm"
echo 'Lin RV32 and QEMU produced identical frames.'
