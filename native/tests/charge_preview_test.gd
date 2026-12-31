extends SceneTree
var scene: Node
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, text: String) -> void:
	if not condition:
		failures += 1
		push_error(text)

func point(angle: float) -> Vector2:
	return scene.pointer_center()+Vector2.from_angle(angle)*100.0

func touch(angle: float) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 7
	event.position = point(angle)
	event.pressed = true
	scene._unhandled_input(event)

func move(angle: float) -> void:
	scene.last_motion = Time.get_ticks_msec()/1000.0-0.016
	var event := InputEventScreenDrag.new()
	event.index = 7
	event.position = point(angle)
	scene._unhandled_input(event)
	scene._process(0.0)

func run() -> void:
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	touch(0.0)
	move(PI/2.0)
	check(absf(scene.top_models[0].rotation.y+PI/2.0)<0.001,"Orange top follows clockwise charging gesture")
	check(absf(scene.top_models[1].rotation.y)<0.001,"Opponent does not follow local gesture")
	move(PI/4.0)
	check(absf(scene.top_models[0].rotation.y+PI/4.0)<0.001,"Reversing gesture reverses preview")
	scene.reset_match(false)
	touch(PI-0.1)
	move(-PI+0.1)
	check(absf(scene.charge_angle-0.2)<0.001,"Crossing angle seam uses short gesture delta")
	scene.reset_match(false)
	scene._process(0.5)
	check(absf(scene.top_models[0].rotation.y)<0.001,"Reset stops preview spin")
	scene.lan.role = "guest"
	scene.lan.opponent = 1
	touch(0.0)
	move(PI/2.0)
	check(absf(scene.top_models[1].rotation.y+PI/2.0)<0.001,"Blue guest top responds without a host packet")
	check(absf(scene.top_models[0].rotation.y)<0.001,"Host preview remains still")
	scene.receive_state({"phase":"ready","arena":0,"winner":-2,"elapsed":0.0,"pads":[0.0,0.0,0.0],"tops":[],"sequence":1,"server_time":1.0,"round":1})
	scene._process(0.0)
	check(absf(scene.top_models[1].rotation.y+PI/2.0)<0.001,"Ready snapshot cannot overwrite guest charge preview")
	scene.lan.close()
	print("Gesture-driven charging preview: %d failures" % failures)
	quit(1 if failures else 0)
