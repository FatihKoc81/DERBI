run f0 _face_shot ROT=0 SET=0 &
run line0 _look_shot PART=line TOD=0 &
run play0 _look_shot PART=play TOD=0 &
run goal0 _look_shot PART=goal TOD=0 &
wait
run play2 _look_shot PART=play TOD=2 &
run line2 _look_shot PART=line TOD=2 &
