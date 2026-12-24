#!/bin/bash
# Build and run the DirectX 11 test in the "test" bottle (64- and 32-bit).
set -euo pipefail
cd "$(dirname "$0")/.."; mkdir -p build; fail=0
bin/openbottle path test >/dev/null 2>&1 || bin/openbottle create test
for a in x86_64 i686; do
  vendor/llvm-mingw/bin/$a-w64-mingw32-clang -O1 -o build/d3d11_smoke-$a.exe tests/d3d11_smoke.c -ld3d11 -ldxgi -ldxguid -luuid
  out=$(perl -e 'alarm 60; exec @ARGV' bin/openbottle run test build/d3d11_smoke-$a.exe 2>&1) || true
  case $out in *PASS*) echo "$a: pass";; *) echo "$a: FAIL"; echo "$out"; fail=1;; esac
done
exit $fail
