extends SceneTree
const Lan = preload("res://scripts/lan.gd")
var lan: Node
var guest_mode: bool = false
var received: bool = false
var finished: bool = false

func _initialize() -> void:
	guest_mode = "guest" in OS.get_cmdline_user_args()
	call_deferred("start")

func start() -> void:
	lan = Lan.new()
	lan.name = "LAN"
	root.add_child(lan)
	lan.opponent_changed.connect(func(on):
		if on and guest_mode:
			lan.send_launch(NAN,2)
			lan.send_launch(99.0,2)
			lan.send_launch(30.0,99)
			lan.send_launch(30.0,2))
	lan.launch_received.connect(func(power,kind):
		if power != 30.0 or kind != 2:
			fail("Invalid launch payload")
		received = true)
	lan.state_received.connect(func(data):
		if data.get("test") == 42:
			finished = true
			print("LAN guest: handshake, launch and authoritative snapshot OK")
			lan.close()
			quit())
	lan.opponent_changed.connect(func(on):
		if not guest_mode and received and not on:
			finished = true
			print("LAN host: launch validation, snapshot and disconnect OK")
			quit())
	var error: Error = lan.join("127.0.0.1") if guest_mode else lan.host()
	if error != OK:
		fail("Unable to open test peer")
	var timer := Timer.new()
	timer.wait_time = 12.0
	timer.one_shot = true
	root.add_child(timer)
	timer.timeout.connect(func():
		if not finished: fail("LAN test timeout"))
	timer.start()

func _process(_dt: float) -> bool:
	if lan and not guest_mode and received:
		lan.send_state({"test":42})
	return false

func fail(text: String) -> void:
	push_error(text)
	quit(1)
