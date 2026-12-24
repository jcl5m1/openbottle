#!/bin/bash
# Combine Wine, the patched Mac driver and DXMT into runtime/<name>.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd); v=$root/vendor
src="$v/wine-devel-11.23/Wine Devel.app/Contents/Resources/wine"
dxmt=$v/dxmt-0.81/v0.81
out=$root/runtime/wine-11.23-dxmt-0.81
[ -e "$out" ] && { echo "Already exists: $out" >&2; exit 1; }
mkdir -p "$root/runtime"
cp -cR "$src" "$out"          # APFS clone: takes almost no extra space
cp "$v/wine-build/dlls/winemac.drv/winemac.so" "$out/lib/wine/x86_64-unix/winemac.so"
cp "$v/wine-build/dlls/kernelbase/x86_64-windows/kernelbase.dll" "$out/lib/wine/x86_64-windows/"
cp "$dxmt/x86_64-unix/winemetal.so" "$out/lib/wine/x86_64-unix/"
for arch in x86_64 i386; do
  for dll in d3d11 dxgi d3d10core winemetal; do
    cp "$dxmt/$arch-windows/$dll.dll" "$out/lib/wine/$arch-windows/"
  done
done
echo "Runtime ready: $out"
