P() { n=$1; d=$2; shift 2; timeout 240 env DERBI_MOBILE=1 YALNIZ=1 N=15 "$@" xvfb-run -a -s "-screen 0 2400x1080x24" godot --rendering-driver vulkan --rendering-method mobile --resolution 2400x1080 --path $d --script res://scripts/_perf_ab.gd 2>&1 | grep -E "hepsi|SCRIPT" | sed "s/^/$n /" >> shots/$IS/log.txt; }
S() { n=$1; s=$2; shift 2; mkdir -p shots/$IS/$n; timeout 300 env DERBI_MOBILE=1 SHOT_DIR=$PWD/shots/$IS/$n "$@" xvfb-run -a -s "-screen 0 1600x720x24" godot --rendering-driver vulkan --rendering-method mobile --resolution 1600x720 --path native --script res://scripts/$s.gd 2>&1 | grep -E "SCRIPT|kam" >> shots/$IS/log.txt; }
F() { n=$1; shift; mkdir -p shots/$IS; timeout 640 env DERBI_MOBILE=1 "$@" xvfb-run -a -s "-screen 0 1600x720x24" godot --rendering-driver vulkan --rendering-method mobile --resolution 1600x720 --fixed-fps 30 --write-movie /tmp/$n.avi --path native --script res://scripts/_film.gd 2>&1 | grep -E "SCRIPT|Invalid" -A3 >> shots/$IS/log.txt; sudo apt-get install -y -qq ffmpeg >/dev/null 2>&1; ffmpeg -y -loglevel error -i /tmp/$n.avi -an -c:v libx264 -crf 20 -preset slow -pix_fmt yuv420p shots/$IS/$n.mp4; rm -f /tmp/$n.avi; }
sed -i 's/compress\/mode=2/compress\/mode=0/' native/assets/saha/*.import native/assets/players/tex/*.import; timeout 200 godot --headless --path native --import >/dev/null 2>&1
case $IS in
goruntu) S mac _mac_shot DOK=1 Q=1 TOD=2 & S boy _boy_shot Q=1 TOD=2 & wait; S toren _toren_shot AN="2 5.5 9 12" Q=1 & S gun _mac_shot DOK=1 Q=1 TOD=0 ANLAR=orta,ceza & wait; S yagmur _mac_shot HAVA=1 Q=1 TOD=2 ANLAR=orta,ceza & S aksam _mac_shot Q=2 TOD=1 ANLAR=orta,ceza & wait;;
calim) F mac BOLUM=mac TOD=2 Q=1 SURE=660;;
hizyeni) F gol BOLUM=gol TOD=2 Q=1;;
hizeski) godot --headless --editor --path eski --quit >/dev/null 2>&1; for r in 1 2; do P eski-mac eski SAHNE=mac Q=1 TOD=2; P yeni-mac native SAHNE=mac Q=1 TOD=2; done; P eski-mac-Y eski SAHNE=mac Q=2 TOD=2; P yeni-mac-Y native SAHNE=mac Q=2 TOD=2;;
esac
