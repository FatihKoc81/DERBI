#!/bin/bash
# Telefonun çizicisiyle (Mobile / Vulkan, yazılım) görüntü alır. $1: iş
IS=$1; mkdir -p shots/$IS; rm -rf shots/$IS/*
run() { n=$1; s=$2; shift 2; mkdir -p shots/$IS/$n; timeout 300 env DERBI_MOBILE=1 SHOT_DIR=$PWD/shots/$IS/$n "$@" xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver vulkan --rendering-method mobile --resolution 1280x720 --path native --script res://scripts/$s.gd > shots/$IS/$n/log.txt 2>&1; }
G() { timeout 260 xvfb-run -a -s "-screen 0 640x360x24" godot --rendering-driver vulkan --rendering-method mobile --resolution 640x360 --path $D --script res://scripts/$1.gd 2>&1; }
olc() { cp native/scripts/_hitch_test.gd $D/scripts/ 2>/dev/null; for r in 1 2; do Q=1 N=260 GOL=60 G _hitch_test | grep -E 'yükleme|ortanca|TAKILMA' >> shots/$IS/log.txt; done; }
. tools/ci_liste.sh
wait
