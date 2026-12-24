#!/bin/bash
# Download pinned, checksummed components into vendor/ (skips those already unpacked).
set -euo pipefail
v=$(cd "$(dirname "$0")/.." && pwd)/vendor; mkdir -p "$v/downloads"
get() { # dir sha256 url [tar options]
  local dir=$v/$1 sum=$2 url=$3 file; file=$v/downloads/${url##*/}; shift 3
  [ -n "$(ls -A "$dir" 2>/dev/null)" ] && return
  [ -f "$file" ] || curl -fsSL --retry 3 -o "$file" "$url"
  echo "$sum  $file" | shasum -a 256 -c -
  mkdir -p "$dir"; tar -xf "$file" -C "$dir" "$@"
}
gh=https://github.com
get wine-devel-11.23 65b8b5c9a3efce2c9048e3f1210d2e16800266fd641b4ed608a74332fad23a40 $gh/Gcenx/macOS_Wine_builds/releases/download/11.23/wine-devel-11.23-macos-x64.tar.xz & a=$!
get wine-src b3eeee8837383b3eefb65e5b95851a2568d1dc54702cb100207dd0082b1a227f https://dl.winehq.org/wine/source/11.x/wine-11.23.tar.xz & b=$!
get dxmt-0.81 476e59eccd974c3dc74510ea8a9d8d923684414ff1a67c3c76d919cc05eccbe3 $gh/3Shain/dxmt/releases/download/v0.81/dxmt-v0.81.tar.gz & c=$!
get llvm-mingw b4351e7d29b9b0a706802a29e9006b0c617e06608d8d781d521d463c783bf46c $gh/mstorsjo/llvm-mingw/releases/download/20261215/llvm-mingw-20261215-ucrt-macos-universal.tar.xz --strip-components 1 & d=$!
wait $a; wait $b; wait $c; wait $d
