P() { n=$1; d=$2; shift 2; timeout 240 env DERBI_MOBILE=1 YALNIZ=1 N=15 "$@" xvfb-run -a -s "-screen 0 2400x1080x24" godot --rendering-driver vulkan --rendering-method mobile --resolution 2400x1080 --path $d --script res://scripts/_perf_ab.gd 2>&1 | grep -E "hepsi|SCRIPT" | sed "s/^/$n /" >> shots/$IS/log.txt; }
S() { n=$1; s=$2; shift 2; mkdir -p shots/$IS/$n; timeout 300 env DERBI_MOBILE=1 SHOT_DIR=$PWD/shots/$IS/$n "$@" xvfb-run -a -s "-screen 0 1600x720x24" godot --rendering-driver vulkan --rendering-method mobile --resolution 1600x720 --path ${KOK:-native} --script res://scripts/$s.gd 2>&1 | grep -E "SCRIPT|kam" >> shots/$IS/log.txt; }
F() { n=$1; shift; mkdir -p shots/$IS; timeout 640 env DERBI_MOBILE=1 "$@" xvfb-run -a -s "-screen 0 1600x720x24" godot --rendering-driver vulkan --rendering-method mobile --resolution 1600x720 --fixed-fps 30 --write-movie /tmp/$n.avi --path native --script res://scripts/_film.gd 2>&1 | grep -E "SCRIPT|Invalid" -A3 >> shots/$IS/log.txt; sudo apt-get install -y -qq ffmpeg >/dev/null 2>&1; ffmpeg -y -loglevel error -i /tmp/$n.avi -an -c:v libx264 -crf 20 -preset slow -pix_fmt yuv420p shots/$IS/$n.mp4; rm -f /tmp/$n.avi; }
D() { timeout 300 env DERBI_MOBILE=1 xvfb-run -a -s "-screen 0 800x720x24" godot --rendering-driver vulkan --rendering-method mobile --resolution 800x720 --fixed-fps 30 --write-movie /tmp/$1.avi --path $2 --script res://scripts/_donus_film.gd 2>&1 | grep -E "SCRIPT|Invalid" -A3 >> shots/$IS/log.txt; }
sed -i 's/compress\/mode=2/compress\/mode=0/' {native,eski}/assets/saha/*.import {native,eski}/assets/players/tex/*.import; timeout 200 godot --headless --path native --import >/dev/null 2>&1; mkdir -p shots/$IS
timeout 200 godot --headless --path eski --import >/dev/null 2>&1
case $IS in
goruntu) KOK=eski; S yuz_eski _portre UZAK=1.6 FOV=13 N=8 S=640 TOD=0 BEKLE=14 & S el_eski _jest_shot EL=1.12 LISTE=1,2,4,15 BEKLE=10 & wait;;
calim) KOK=native; S yuz_yeni _portre UZAK=1.6 FOV=13 N=8 S=640 TOD=0 BEKLE=14 & S el_yeni _jest_shot EL=1.12 LISTE=1,2,4,15 BEKLE=10 & wait;;
hizeski) F gol _film BOLUM=gol TOD=2 Q=2;;
hizyeni) KOK=native; S mac _mac_shot & S ad _look_shot & wait;;
esac
