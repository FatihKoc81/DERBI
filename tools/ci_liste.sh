P() { n=$1; d=$2; shift 2; timeout 300 env DERBI_MOBILE=1 YALNIZ=1 N=15 "$@" xvfb-run -a -s "-screen 0 2400x1080x24" godot --rendering-driver vulkan --rendering-method mobile --resolution 2400x1080 --path $d --script res://scripts/_perf_ab.gd 2>&1 | grep -E "hepsi|SCRIPT" | sed "s/^/$n /" >> shots/$IS/hiz.txt; }
F() { n=$1; shift; mkdir -p shots/$IS; timeout 760 env DERBI_MOBILE=1 "$@" xvfb-run -a -s "-screen 0 1600x720x24" godot --rendering-driver vulkan --rendering-method mobile --resolution 1600x720 --fixed-fps 30 --write-movie /tmp/$n.avi --path native --script res://scripts/_film.gd > shots/$IS/$n.txt 2>&1; sudo apt-get install -y -qq ffmpeg >/dev/null 2>&1; ffmpeg -y -loglevel error -i /tmp/$n.avi -an -c:v libx264 -crf 21 -preset slow -pix_fmt yuv420p shots/$IS/$n.mp4; rm -f /tmp/$n.avi; }
sed -i 's/compress\/mode=2/compress\/mode=0/' native/assets/saha/*.import native/assets/players/tex/*.import; timeout 200 godot --headless --path native --import >/dev/null 2>&1
case $IS in

calim) F gol BOLUM=gol TOD=2;;
hizeski|hizyeni) godot --headless --editor --path eski --quit >/dev/null 2>&1; [ $IS = hizeski ] && T="TOD=2" || T="TOD=0"
 P eski_mac eski SAHNE=mac Q=2 $T; P yeni_mac native SAHNE=mac Q=2 $T; P eski_toren eski SAHNE=toren Q=2 $T; P yeni_toren native SAHNE=toren Q=2 $T; P eski_mac eski SAHNE=mac Q=2 $T; P yeni_mac native SAHNE=mac Q=2 $T;;
esac
