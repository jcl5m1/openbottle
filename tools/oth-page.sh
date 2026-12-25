#!/bin/bash
# over the hill: oth-page.sh play | world | graphics [basic|advanced] | resume
cd "$(dirname "$0")/.."; ui() { python3 tools/ui.py "$@"; }
case $1 in
  play) ui --timeout 8 click "SINGLE PLAYER"
        for i in $(seq 1 20); do ui --timeout 1 wait "SINGLE PLAYER" >/dev/null 2>&1 || break; sleep 1; done; sleep 6;;
  world) # main menu -> first region -> first area -> staging -> cabin on the map
        ui --timeout 30 click "SINGLE PLAYER" && ui --timeout 10 wait REGION && ui key enter && ui --timeout 10 wait AREA && sleep 1 && ui key enter &&
        ui --timeout 40 wait STAGING && sleep 2 && ui key enter && ui --timeout 10 wait "Point of Interest" && sleep 1 || exit 1
        ui moveto 0.48 0.49; sleep .3; ui moveto 0.495 0.5; sleep 1; ui clickat 0.5 0.5; sleep 8
        ui key space 0.15;;   # handbrake off
  graphics) ui --timeout 1 wait RESUME >/dev/null 2>&1 || { ui key esc; sleep 1.2; }
        ui --timeout 6 click SETTINGS && sleep 1 && ui --timeout 6 click GRAPHICS && sleep 1
        [ "$2" = advanced ] && { ui key e; sleep 1; }; true;;
  resume) for i in 1 2 3; do ui key esc; sleep 0.9; done;;
esac
