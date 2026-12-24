#!/bin/bash
# Patch Wine's Mac driver for DXMT and build only that file. Needs Xcode and `brew install bison`.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd); v=$root/vendor; src=$v/wine-src/wine-11.23
[ -f "$src/dlls/winemac.drv/dxmt.c" ] || patch -d "$src" -p1 < "$root/patches/0001-winemac-dxmt-interface.patch"
export PATH="$(brew --prefix bison)/bin:/usr/bin:/bin:/usr/sbin:/sbin:$v/llvm-mingw/bin"
mkdir -p "$v/wine-build"; cd "$v/wine-build"
[ -f Makefile ] || arch -x86_64 "$src/configure" --enable-win64 --disable-tests --without-freetype \
  --without-x --without-gstreamer --without-gnutls --without-sdl --without-vulkan \
  CC="/usr/bin/clang -arch x86_64" CXX="/usr/bin/clang++ -arch x86_64"
make -j"$(sysctl -n hw.ncpu)" dlls/winemac.drv/winemac.so
nm -gU dlls/winemac.drv/winemac.so | grep -q macdrv_functions && echo "Driver ready"
