P() { n=$1; d=$2; shift 2; timeout 300 env DERBI_MOBILE=1 YALNIZ=1 N=11 "$@" xvfb-run -a -s "-screen 0 2400x1080x24" godot --rendering-driver vulkan --rendering-method mobile --resolution 2400x1080 --path $d --script res://scripts/_perf_ab.gd 2>&1 | grep -E "hepsi|ölçek|SCRIPT" | sed "s/^/$n /" >> shots/$IS/hiz.txt; }
R() { n=$1; s=$2; shift 2; mkdir -p shots/$IS/$n; timeout 500 env DERBI_MOBILE=1 SHOT_DIR=$PWD/shots/$IS/$n "$@" xvfb-run -a -s "-screen 0 2400x1080x24" godot --rendering-driver vulkan --rendering-method mobile --resolution 2400x1080 --path native --script res://scripts/$s.gd > shots/$IS/$n/log.txt 2>&1; }
case $IS in
hizeski|hizyeni) sed -i 's/compress\/mode=2/compress\/mode=0/' native/assets/saha/*.import; timeout 200 godot --headless --path native --import >/dev/null 2>&1; godot --headless --editor --path eski --quit >/dev/null 2>&1; [ $IS = hizeski ] && T="TOD=2" || T="TOD=0"
 for k in 1 2; do P eski_mac eski SAHNE=mac Q=2 $T; P yeni_mac native SAHNE=mac Q=2 $T; done; P eski_toren eski SAHNE=toren Q=2 $T; P yeni_toren native SAHNE=toren Q=2 $T; P yeni_mac_q1 native SAHNE=mac Q=1 $T; P eski_mac_q1 eski SAHNE=mac Q=1 $T;;
goruntu) R su2 _su_shot TOD=2 Q=2; R su0 _su_shot TOD=0 Q=2;;
calim) R play _look_shot PART=play TOD=2 Q=2;;
esac
