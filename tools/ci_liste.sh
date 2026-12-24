case $IS in
goruntu) for b in 0 4; do run p$b _portre TAKIM=0 BAS=$b N=4 SADE=0 & done; wait; run p8 _portre TAKIM=3 BAS=0 N=4 SADE=0 & run g2 _portre TAKIM=3 BAS=4 N=4 SADE=0 TOD=2 & wait;;
calim) run line0 _look_shot PART=line TOD=0 & run goal0 _look_shot PART=goal TOD=0 & wait; run play0 _look_shot PART=play TOD=0;;
hizeski) git fetch -q --depth 1 origin main && git worktree add -f ../eski FETCH_HEAD; godot --headless --editor --path ../eski/native --quit >/dev/null 2>&1; D=../eski/native; olc;;
hizyeni) D=native; olc;;
esac
