extends SceneTree
const Pairing = preload("res://scripts/pairing.gd")
var scene: Node
var guest: bool = false
var charging: bool = false
var began: int = 0
var remote_moves: int = 0
var previous: float = 0.0
var saw_peer: bool = false

func _initialize() -> void:
	Engine.max_fps = 120
	guest = "guest" in OS.get_cmdline_user_args()
	call_deferred("start")

func point(angle: float) -> Vector2:
	return scene.pointer_center()+Vector2.from_angle(angle)*100.0

func start() -> void:
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	var addresses: PackedStringArray = scene.lan.address_list()
	if addresses.is_empty():
		push_error("Peer charging test requires private IPv4")
		quit(1)
		return
	scene.lan.opponent_changed.connect(func(connected):
		if connected:
			scene.kind = 2 if guest else 1
			var down := InputEventScreenTouch.new()
			down.index = 7
			down.position = point(0.0)
			down.pressed = true
			scene._unhandled_input(down)
			began = Time.get_ticks_msec()
			charging = true
		elif not guest and saw_peer:
			print("LAN host: observed guest gesture rotation and selected top before launch")
			quit())
	if guest: scene.pairing_ui._scanned(Pairing.room_code(addresses[0]))
	else: scene.pairing_ui.open_host()
	var timer := Timer.new()
	timer.wait_time = 12.0
	timer.one_shot = true
	root.add_child(timer)
	timer.timeout.connect(func(): push_error("Peer charging preview timeout"); quit(1))
	timer.start()

func _process(_dt: float) -> bool:
	if not scene or not charging: return false
	var seconds: float = (Time.get_ticks_msec()-began)/1000.0
	var move := InputEventScreenDrag.new()
	move.index = 7
	move.position = point(seconds*(-1.5 if guest else 1.2))
	scene._unhandled_input(move)
	var other: int = 0 if guest else 1
	var top: Node3D = scene.top_models[other]
	if top:
		if absf(top.rotation.y-previous)>0.00001: remote_moves += 1
		previous = top.rotation.y
		var direction_ok: bool = top.rotation.y<-0.5 if guest else top.rotation.y>0.5
		if direction_ok and remote_moves>12 and scene.model_kinds[other]==(1 if guest else 2):
			saw_peer = true
	if not guest and saw_peer:
		var before: float = scene.remote_preview_target
		scene.receive_preview(99.0,3,999,scene.round_serial-1)
		if scene.remote_preview_target!=before:
			push_error("Old-round charging packet was accepted")
			quit(1)
	if guest and seconds>=1.2:
		if not saw_peer:
			push_error("Guest did not observe host charging rotation")
			quit(1)
		else:
			print("LAN guest: observed host charging rotation; local gesture remained responsive")
			scene.lan.close()
			quit()
	return false
