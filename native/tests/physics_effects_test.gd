extends SceneTree
const Battle = preload("res://scripts/battle.gd")
var failures: int = 0
func check(ok: bool, text: String) -> void:
	if not ok:
		failures += 1
		push_error(text)
func _initialize() -> void:
	var battle = Battle.new()
	battle.launch([30.0,30.0],[0,0])
	battle.phase = "fight"
	battle.tops[0].p = Vector2(1.02,0)
	battle.tops[0].v = Vector2(4,0)
	battle.tops[0].air = 0.4
	battle.move_top(battle.tops[0],1.0/60.0)
	check(battle.tops[0].out and battle.tops[0].air==0.0,"An airborne top can leave the bowl like Web")
	check(absf(battle.tops[0].v.length()-1.3)<0.0001,"Ring-out starts with Web escape velocity")
	battle.phase = "done"
	var before: Vector2 = battle.tops[0].p
	battle.step(1.0/60.0)
	check(battle.tops[0].fall_time>0 and battle.tops[0].p.distance_to(before)>0,"Result cannot freeze the losing top mid-fall")
	for i in range(120):battle.step(1.0/60.0)
	check(battle.tops[0].p.length()<=1.5501 and battle.tops[0].v==Vector2.ZERO,"Escaped top settles within bounds")
	battle.launch([30.0,30.0],[0,0])
	battle.phase = "fight"
	battle.impact(2.0)
	before = battle.tops[0].p
	battle.step(1.0/60.0)
	check(battle.tops[0].p==before and battle.snapshot().paused,"Strong impact holds physics and tells the guest")
	for i in range(6):battle.step(1.0/60.0)
	check(battle.tops[0].p.distance_to(before)>0,"Physics resumes after impact pause")
	battle.launch([0.0,30.0],[0,0])
	battle.tops[0].v = Vector2(0.5,0.5)
	battle.move_top(battle.tops[0],1.0/360.0)
	check(battle.tops[0].v==Vector2.ZERO,"Stopped top no longer slides")
	print("Web impact pause, airborne ring-out, post-result fall and rest: %d failures" % failures)
	quit(1 if failures else 0)
