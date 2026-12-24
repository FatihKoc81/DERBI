R() { n=$1; s=$2; shift 2; mkdir -p shots/$IS/$n; timeout 500 env DERBI_MOBILE=1 SHOT_DIR=$PWD/shots/$IS/$n "$@" xvfb-run -a -s "-screen 0 2400x1080x24" godot --rendering-driver vulkan --rendering-method mobile --resolution 2400x1080 --path native --script res://scripts/$s.gd > shots/$IS/$n/log.txt 2>&1; }
case $IS in
goruntu) R q2 _toren_shot Q=2 TOD=2 AN="2 5 8.2 11.5 14.4";;
calim) R q1 _toren_shot Q=1 TOD=2 AN="5 8.2 14.4"; R q0 _toren_shot Q=0 TOD=2 AN="5 8.2";;
hizeski) R goal _look_shot PART=goal TOD=2 Q=2; R gun _toren_shot Q=2 TOD=0 AN="5 14.4";;
hizyeni) R mac2 _perf_ab SAHNE=mac Q=2 N=9; R toren2 _perf_ab SAHNE=toren Q=2 N=9;;
esac
