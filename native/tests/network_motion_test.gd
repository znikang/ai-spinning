extends SceneTree
const Pairing = preload("res://scripts/pairing.gd")
var scene: Node
var guest: bool = false
var saw_fight: bool = false
var start_time: int = 0
var packets: int = 0
var moves: int = 0
var previous: Vector3
var has_previous: bool = false

func _initialize() -> void:
	Engine.max_fps = 120
	guest = "guest" in OS.get_cmdline_user_args()
	call_deferred("start")

func start() -> void:
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	var addresses: PackedStringArray = scene.lan.address_list()
	if addresses.is_empty():
		push_error("Motion integration test requires a private IPv4 interface")
		quit(1)
		return
	scene.lan.state_received.connect(func(data):
		if guest and data.get("phase")=="fight": packets += 1)
	scene.lan.opponent_changed.connect(func(connected):
		if connected: scene.submit_launch(34.0 if guest else 30.0)
		elif saw_fight and not guest:
			print("LAN host: authoritative simulation and disconnect OK")
			quit())
	if guest:
		scene.pairing_ui._scanned(Pairing.room_code(addresses[0]))
	else:
		scene.pairing_ui.open_host()
	var timer := Timer.new()
	timer.wait_time = 12.0
	timer.one_shot = true
	root.add_child(timer)
	timer.timeout.connect(func(): push_error("Motion test timeout"); quit(1))
	timer.start()

func _process(_dt: float) -> bool:
	if not scene: return false
	if not guest:
		if scene.battle.phase=="fight": saw_fight = true
		return false
	if scene.remote_state.get("phase")!="fight": return false
	var now := Time.get_ticks_msec()
	if start_time==0: start_time = now
	var model: Node3D = scene.top_models[0]
	if model:
		if has_previous and model.position.distance_to(previous)>0.00001: moves += 1
		previous = model.position
		has_previous = true
	if now-start_time>=1200:
		if moves<=packets+15:
			push_error("Guest must render between packets: %d moves / %d packets" % [moves,packets])
			quit(1)
			return false
		print("LAN guest: %d moving frames from %d snapshots; render interpolation OK" % [moves,packets])
		scene.lan.close()
		quit()
	return false
