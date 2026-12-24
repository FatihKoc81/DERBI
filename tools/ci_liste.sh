R() { n=$1; s=$2; shift 2; timeout 900 env DERBI_MOBILE=1 "$@" xvfb-run -a -s "-screen 0 2400x1080x24" godot --rendering-driver vulkan --rendering-method mobile --resolution 2400x1080 --path native --script res://scripts/$s.gd > shots/$IS/$n.txt 2>&1; }
case $IS in
goruntu) R mac2 _perf_ab SAHNE=mac Q=2;;
calim) R toren2 _perf_ab SAHNE=toren Q=2;;
hizeski) R mac1 _perf_ab SAHNE=mac Q=1; R toren1 _perf_ab SAHNE=toren Q=1;;
hizyeni) R mac2w _perf_ab SAHNE=mac Q=2 TOD=0;;
esac
