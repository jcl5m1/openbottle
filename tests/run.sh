#!/bin/bash
# DirectX 11 test in the "test" bottle, 64- and 32-bit: checks memory and what is really on screen.
set -euo pipefail
cd "$(dirname "$0")/.."; mkdir -p build; fail=0
[ build/uihelper -nt tools/uihelper.swift ] || swiftc -O -o build/uihelper tools/uihelper.swift
bin/openbottle path test >/dev/null 2>&1 || bin/openbottle create test
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
for a in x86_64 i686; do
  exe=build/d3d11_smoke-$a.exe
  vendor/llvm-mingw/bin/$a-w64-mingw32-clang -O1 -o $exe tests/d3d11_smoke.c -ld3d11 -ldxgi -ldxguid -luuid
  perl -e 'alarm 60; exec @ARGV' bin/openbottle run test cmd /c "set OB_HOLD=480&& Z:$(echo "$PWD/$exe" | tr / '\\')" > $tmp/out 2>&1 & pid=$!
  color=none
  for _ in $(seq 1 60); do
    if grep -q "resize ok" $tmp/out 2>/dev/null; then
      sleep 1; tools/ui.py --title "OpenBottle test" shot $tmp/s.png 2>/dev/null && color=$(build/uihelper pixel $tmp/s.png 0.5 0.9); break
    fi; sleep 0.25
  done
  wait $pid || true
  read -r r g b <<< "${color/none/0 0 0}"
  if grep -q PASS $tmp/out && [ $r -gt 200 ] && [ $g -lt 100 ] && [ $b -gt 200 ]; then echo "$a: pass (screen colour $color)"
  else echo "$a: FAIL (screen colour $color)"; cat $tmp/out; fail=1; fi
done
exit $fail
