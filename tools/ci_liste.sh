case $IS in
goruntu) git fetch -q --depth 1 origin f8565446 2>/dev/null; git clone -q --depth 2 https://github.com/fatihkoc81/derbi ../e2 2>/dev/null || { git fetch -q --depth 3 origin main; git worktree add -f ../e2 FETCH_HEAD~1; }; cp native/scripts/_portre.gd ../e2/native/scripts/; godot --headless --editor --path ../e2/native --quit >/dev/null 2>&1
run2() { n=$1; P=$2; shift 2; mkdir -p shots/$IS/$n; timeout 300 env DERBI_MOBILE=1 SHOT_DIR=$PWD/shots/$IS/$n N=4 SADE=0 "$@" xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver vulkan --rendering-method mobile --resolution 1280x720 --path $P --script res://scripts/_portre.gd > shots/$IS/$n/log.txt 2>&1; }
(cd ../e2; git log --oneline -1) > shots/$IS/surum.txt; [ "$(git -C ../e2 log --format=%s -1 | grep -c 3.32)" = 1 ] && git -C ../e2 checkout -q HEAD~1 -- native && git -C ../e2 status --short | head -3 >> shots/$IS/surum.txt
godot --headless --editor --path ../e2/native --quit >/dev/null 2>&1
for t in "0 0" "3 0" "5 0"; do set -- $t; run2 e$1$2 ../e2/native TAKIM=$1 BAS=$2 & run2 y$1$2 native TAKIM=$1 BAS=$2 & wait; done;;
calim) run2() { :; }; run gul _portre TAKIM=5 BAS=0 N=4 SADE=0 EXPR=0.1,0.8,0.95,0 UZAK=0.8 & run gul2 _portre TAKIM=0 BAS=4 N=4 SADE=0 EXPR=0.1,0.8,0.95,0 UZAK=0.8 & wait;;
hiz*) echo yok > shots/$IS/log.txt;;
esac
