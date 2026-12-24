run goal0 _look_shot PART=goal TOD=0 &
run line1 _look_shot PART=line TOD=1 &
run play2 _look_shot PART=play TOD=2 &
run face _face_shot ROT=10 SET=0 EXPR=0.1,0.6,0.8,0 &
wait
run skill _skill_shot MV=roulette,elastico,ballroll,stepover &
wait
git fetch -q --depth 1 origin main && git worktree add -f ../eski FETCH_HEAD -q
godot --headless --editor --path ../eski/native --quit >/dev/null 2>&1
mkdir -p shots/olcum
for d in ../eski/native native ../eski/native native; do for q in 1; do Q=$q N=700 timeout 200 xvfb-run -a -s "-screen 0 640x360x24" godot --rendering-driver vulkan --rendering-method mobile --resolution 640x360 --path $d --script res://scripts/_hitch_test.gd 2>&1 | grep -E 'yükleme|ortanca|TAKILMA' | sed "s#^#$d Q$q #" >> shots/olcum/log.txt; done; done
for d in ../eski/native native; do for q in 0 1 2; do Q=$q timeout 200 xvfb-run -a -s "-screen 0 640x360x24" godot --rendering-driver vulkan --rendering-method mobile --resolution 640x360 --path $d --script res://scripts/_gpu_stats.gd 2>&1 | grep GPU | sed "s#^#$d #" >> shots/olcum/log.txt; done; done
