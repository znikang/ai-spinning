extends SceneTree
const Pairing = preload("res://scripts/pairing.gd")
var scene: Node
var guest: bool = false
var saw_fight: bool = false

func _initialize() -> void:
	guest = "guest" in OS.get_cmdline_user_args()
	call_deferred("start")

func start() -> void:
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	var addresses: PackedStringArray = scene.lan.address_list()
	if addresses.is_empty():
		push_error("QR integration test requires an active private IPv4 interface")
		quit(1)
		return
	scene.lan.opponent_changed.connect(func(connected):
		if connected: scene.submit_launch(34.0 if guest else 30.0)
		elif saw_fight and not guest:
			print("LAN host: QR-joined guest launch reached authoritative battle")
			quit())
	if guest:
		scene.pairing_ui._scanned(Pairing.room_code(addresses[0]))
	else:
		scene.pairing_ui.open_host()
	var timer := Timer.new()
	timer.wait_time = 12.0
	timer.one_shot = true
	root.add_child(timer)
	timer.timeout.connect(func(): push_error("QR end-to-end test timed out"); quit(1))
	timer.start()

func _process(_dt: float) -> bool:
	if scene:
		if guest and scene.remote_state.get("phase") == "fight":
			print("LAN guest: decoded room QR joined and received battle snapshot")
			scene.lan.close()
			quit()
		elif not guest and scene.battle.phase == "fight":
			saw_fight = true
	return false
