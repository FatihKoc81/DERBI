case $IS in
goruntu) for b in 0 4; do run p$b _portre TAKIM=0 BAS=$b N=4 SADE=0 & done; wait; run p8 _portre TAKIM=3 BAS=0 N=4 SADE=0 & run g2 _portre TAKIM=3 BAS=4 N=4 SADE=0 TOD=2 & wait;;
calim) run line0 _look_shot PART=line TOD=0 & run goal0 _look_shot PART=goal TOD=0 & wait; run play0 _look_shot PART=play TOD=0;;
hizeski) git fetch -q --depth 1 origin main && git worktree add -f ../eski FETCH_HEAD; godot --headless --editor --path ../eski/native --quit >/dev/null 2>&1; for k in 1 2; do for D in ../eski/native native; do cp native/scripts/_hitch_test.gd $D/scripts/ 2>/dev/null; echo "== $D" >> shots/$IS/log.txt; Q=1 N=260 GOL=60 G _hitch_test | grep -E 'yükleme|ortanca|derleme' >> shots/$IS/log.txt; done; done;;
esac
