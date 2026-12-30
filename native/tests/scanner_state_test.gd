extends SceneTree
const Scanner = preload("res://scripts/qr_scanner.gd")
var received: Array = []
func _initialize() -> void:
	var scanner = Scanner.new()
	scanner.decoded.connect(func(value): received.append(value))
	scanner.active = true
	scanner.generation = 4
	scanner.decode_generation = 4
	scanner.waiting_decode = true
	scanner.stop()
	# A cancelled frame arriving while the next scan is open must not join a stale room.
	scanner.active = true
	scanner.generation += 1
	scanner._finish_decode("old-room",4)
	assert(received.is_empty())
	assert(not scanner.waiting_decode)
	scanner.decode_generation = scanner.generation
	scanner.waiting_decode = true
	scanner._finish_decode("current-room",scanner.generation)
	assert(received==["current-room"])
	assert(not scanner.active)
	scanner.free()
	print("QR scanner cancellation and delayed-frame isolation: OK")
	quit()
