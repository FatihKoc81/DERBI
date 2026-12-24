F() { n=$1; shift; mkdir -p shots/$IS; timeout 760 env DERBI_MOBILE=1 "$@" xvfb-run -a -s "-screen 0 1600x720x24" godot --rendering-driver vulkan --rendering-method mobile --resolution 1600x720 --fixed-fps 30 --write-movie /tmp/$n.avi --path native --script res://scripts/_film.gd > shots/$IS/$n.txt 2>&1; sudo apt-get install -y -qq ffmpeg >/dev/null 2>&1; ffmpeg -y -loglevel error -i /tmp/$n.avi -an -c:v libx264 -crf 21 -preset slow -pix_fmt yuv420p shots/$IS/$n.mp4; rm -f /tmp/$n.avi; }
sed -i 's/compress\/mode=2/compress\/mode=0/' native/assets/saha/*.import native/assets/players/tex/*.import; timeout 200 godot --headless --path native --import >/dev/null 2>&1
case $IS in
goruntu) F toren BOLUM=toren TOD=2;;
calim) F gol BOLUM=gol TOD=2;;
hizeski) F yagmur BOLUM=yagmur TOD=2;;
esac
