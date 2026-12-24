case $IS in
goruntu) run line1 _look_shot PART=line TOD=1 & run play2 _look_shot PART=play TOD=2 & wait;;
hizeski) git fetch -q --depth 1 origin main && git worktree add -f ../eski FETCH_HEAD; godot --headless --editor --path ../eski/native --quit >/dev/null 2>&1; D=../eski/native; olc;;
hizyeni) D=native; olc;;
esac
