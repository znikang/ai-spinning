extends SceneTree
const Battle = preload("res://scripts/battle.gd")
var failures: int = 0
func _initialize() -> void:
	var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/web-physics.json"))
	var worst: float = 0.0
	var checkpoints: int = 0
	for example in fixture.cases:
		var battle = Battle.new()
		battle.arena = int(example.arena)
		battle.launch(example.powers,example.kinds)
		battle.rng.seed = int(fixture.seed)
		var frame: int = 0
		for expected in example.trace:
			while frame<int(expected.frame):
				# Exercise the real 120 Hz host clock; the Web frame is split over two ticks.
				battle.step(1.0/120.0)
				battle.step(1.0/120.0)
				frame += 1
			if battle.phase!=expected.phase or battle.winner!=int(expected.winner):
				failures += 1
				push_error("Web phase/result mismatch: arena %d, kinds %s, frame %d" % [battle.arena,example.kinds,frame])
			for i in range(2):
				var o: Dictionary = battle.tops[i]
				var actual: Array = [o.p.x,o.p.y,o.v.x,o.v.y,o.w,o.angle,o.air,o.rail,o.out,o.fall_time]
				for field in range(actual.size()):
					if field==8:
						if actual[field]!=expected.tops[i][field]:failures += 1
					else:
						var delta: float = absf(float(actual[field])-float(expected.tops[i][field]))
						worst = maxf(worst,delta)
						if delta>0.003:
							failures += 1
							push_error("Web trace mismatch: arena %d, kinds %s, frame %d, top %d, field %d: %.6f" % [battle.arena,example.kinds,frame,i,field,delta])
			checkpoints += 1
	print("Web golden physics: %d checkpoints; worst error %.7f; %d failures" % [checkpoints,worst,failures])
	quit(1 if failures else 0)
