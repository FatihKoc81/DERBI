case $IS in
goruntu) run goal0 _look_shot PART=goal TOD=0 & run line1 _look_shot PART=line TOD=1 & wait; run play2 _look_shot PART=play TOD=2 & run face _face_shot ROT=10 SET=0 EXPR=0.1,0.6,0.8,0 & wait;;
calim) run skill _skill_shot MV=roulette,elastico & run skill2 _skill_shot MV=ballroll,stepover & wait;;
hizeski) git fetch -q --depth 1 origin main && git worktree add -f ../eski FETCH_HEAD; godot --headless --editor --path ../eski/native --quit >/dev/null 2>&1; D=../eski/native; olc;;
hizyeni) D=native; olc;;
esac
# 2
