#!/bin/bash
# Telefonun çizicisiyle (Mobile / Vulkan, yazılım) görüntü alır.
rm -rf shots; mkdir -p shots
run() { n=$1; s=$2; shift 2; mkdir -p shots/$n; timeout 200 env DERBI_MOBILE=1 SHOT_DIR=$PWD/shots/$n "$@" xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver vulkan --rendering-method mobile --resolution 1280x720 --path native --script res://scripts/$s.gd > shots/$n/log.txt 2>&1; }
. tools/ci_liste.sh
wait
