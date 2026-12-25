S() { n=$1; s=$2; shift 2; mkdir -p shots/$IS/$n; timeout 300 env DERBI_MOBILE=1 SHOT_DIR=$PWD/shots/$IS/$n "$@" xvfb-run -a -s "-screen 0 1600x720x24" godot --rendering-driver vulkan --rendering-method mobile --resolution 1600x720 --path native --script res://scripts/$s.gd 2>&1 | grep -E "SCRIPT|kam" >> shots/$IS/log.txt; }
sed -i 's/compress\/mode=2/compress\/mode=0/' native/assets/saha/*.import native/assets/players/tex/*.import; timeout 200 godot --headless --path native --import >/dev/null 2>&1; mkdir -p shots/$IS
case $IS in
goruntu) S gsfb _beden_shot & S arin _beden_shot EV=EN/Arsenal DEP=IT/Inter & wait; S riv _beden_shot EV=AR/"River Plate" DEP=ES/"Real Madrid";;
calim) S an _an_shot TOD=0 YAG=0;;
hizeski) S portre _portre UZAK=2.6 FOV=9 BAS=0;;
hizyeni) S mac _mac_shot DOK=0 Q=1 TOD=2 ANLAR=orta,yakin,ceza,yakinkose;;
esac
