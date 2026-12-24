sed -i 's/compress\/mode=2/compress\/mode=0/' native/assets/saha/*.import; timeout 200 godot --headless --path native --import >/dev/null 2>&1
R() { n=$1; s=$2; shift 2; timeout 700 env DERBI_MOBILE=1 "$@" xvfb-run -a -s "-screen 0 2400x1080x24" godot --rendering-driver vulkan --rendering-method mobile --resolution 2400x1080 --path native --script res://scripts/$s.gd > shots/$IS/$n.txt 2>&1; }
case $IS in
hizyeni) R mac2 _perf_ab SAHNE=mac Q=2 N=9; R toren2 _perf_ab SAHNE=toren Q=2 N=7;;
esac
