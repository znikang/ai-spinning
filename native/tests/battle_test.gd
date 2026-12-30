extends SceneTree
const Battle = preload("res://scripts/battle.gd")
var failures: int = 0

func check(condition: bool, text: String) -> void:
	if not condition:
		failures += 1
		push_error(text)

func _initialize() -> void:
	var battle = Battle.new()
	# Every top and arena combination must finish, keep finite state and conserve bounds.
	var rounds: int = 0
	for arena in range(3):
		for a in range(4):
			for b in range(4):
				for direction in [-1,1]:
					battle.arena = arena
					battle.launch([32.0,28.0*direction],[a,b])
					for tick in range(120*180):
						battle.step(1.0/120.0)
						if battle.phase == "done":
							break
					check(battle.phase=="done","Round did not finish: %d/%d/%d/%d" % [a,b,arena,direction])
					check(battle.winner in [-1,0,1],"Invalid winner")
					for o in battle.tops:
						check(is_finite(o.p.x) and is_finite(o.p.y) and is_finite(o.w),"Non-finite physics state")
						check(o.w>=0.0 and o.w<=50.0,"Spin bounds violated")
						check(o.out or o.p.length()<=1.031,"Top escaped without ring-out")
					rounds += 1
	# Launch clamps untrusted inputs; both tops stopping in the same step is a draw.
	battle.launch([1000.0,-1000.0],[-10,100])
	check(battle.tops[0].w==50.0 and battle.tops[1].kind==3,"Launch bounds")
	battle.phase = "fight"
	battle.tops[0].w = 0.0
	battle.tops[1].w = 0.0
	battle.step(1.0/120.0)
	check(battle.winner==-1,"Simultaneous stop should draw")
	battle.reset(2)
	check(battle.tops.is_empty() and battle.phase=="ready" and battle.arena==2,"Reset clears battle")
	# Exact overlap must resolve without NaN or a permanently stuck collision.
	battle.launch([30,30],[0,0])
	battle.tops[0].p = Vector2.ZERO
	battle.tops[1].p = Vector2.ZERO
	battle.collide()
	check(battle.tops[0].p.distance_to(battle.tops[1].p)>0.38,"Overlap resolution")
	print("Physics: %d complete rounds, edge cases, %d failures" % [rounds,failures])
	quit(1 if failures else 0)
