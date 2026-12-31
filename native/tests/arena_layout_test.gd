extends SceneTree
var failures: int = 0
var scene: Node
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, text: String) -> void:
	if not ok:
		failures += 1
		push_error(text)
func run() -> void:
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	for size in [Vector2i(540,960),Vector2i(540,1170),Vector2i(768,1024)]:
		root.size = size
		await process_frame
		var previous := Vector2.INF
		for selected in [0,1,2,0]:
			scene.arena = selected
			scene.build_bowl()
			scene.reset_match(false)
			scene._process(0.0)
			var center: Vector2 = scene.camera.unproject_position(Vector3(0,scene.floor_y(1.26),0))
			var viewport: Vector2 = root.get_visible_rect().size
			check(center.distance_to(viewport*Vector2(0.5,0.42))<0.02,"Arena rim stays anchored at every aspect ratio")
			if previous!=Vector2.INF:check(center.distance_to(previous)<0.02,"Switching arenas cannot shift the stage")
			previous = center
			var input_center: Vector2 = scene.pointer_center()
			check(absf(scene.pointer_angle(input_center+Vector2(100,0)))<0.001,"Charging center follows visible launch positions")
			check(absf(scene.pointer_angle(input_center+Vector2(0,100))-PI/2.0)<0.001,"Clockwise charging remains aligned")
	print("Arena layout: standard/deep/flat/repeat at phone, tall phone and tablet ratios: %d failures" % failures)
	quit(1 if failures else 0)
