extends Node
## Camera frames and decoded payloads stay on-device and are discarded after scanning.
signal decoded(text: String)
signal failed(text: String)
signal preview(image: Image)
const Camera = preload("res://addons/NativeCameraPlugin/NativeCamera.gd")
const Decoder = preload("res://addons/QRPlugin/QR.gd")
var active: bool = false
var camera_node: Node
var decoder_node: Node
var android_decoder: Object
var waiting_decode: bool = false
var waiting_permission: bool = false
var last_scan: int = 0
var decode_started: int = 0
var decode_generation: int = -1
var decoder_blocked: bool = false
var generation: int = 0

func _ready() -> void:
	if not Engine.has_singleton("NativeCameraPlugin"):
		return
	camera_node = Camera.new()
	add_child(camera_node)
	camera_node.camera_permission_granted.connect(func(): waiting_permission = false; _start_feed())
	camera_node.camera_permission_denied.connect(func():
		waiting_permission = false
		stop()
		failed.emit("未允許相機；請到系統設定開啟相機權限，或手動輸入房主 IP"))
	camera_node.frame_available.connect(_frame)
	if OS.get_name() == "Android" and Engine.has_singleton("SpinningHotspot"):
		android_decoder = Engine.get_singleton("SpinningHotspot")
		android_decoder.qr_scanned.connect(_decoded_android)
	elif Engine.has_singleton("QRPlugin"):
		decoder_node = Decoder.new()
		add_child(decoder_node)
		decoder_node.qr_detected.connect(_decoded)
		decoder_node.qr_scan_failed.connect(func(_error): waiting_decode = false)

func available() -> bool:
	return not decoder_blocked and camera_node != null and (decoder_node != null or android_decoder != null)

func start() -> void:
	if not available():
		failed.emit("這個版本尚未載入原生掃碼元件，請重新編譯 App，或手動輸入 IP")
		return
	generation += 1
	active = true
	if camera_node.has_camera_permission():
		_start_feed()
	else:
		waiting_permission = true
		camera_node.request_camera_permission()

func _start_feed() -> void:
	if not active:
		return
	var cameras: Array = camera_node.get_all_cameras()
	if cameras.is_empty():
		stop()
		failed.emit("找不到可用相機，請手動輸入 IP")
		return
	var selected = cameras[0]
	for candidate in cameras:
		if not candidate.is_front_facing():
			selected = candidate
			break
	var request := FeedRequest.new().set_camera_id(selected.get_camera_id()).set_width(1280).set_height(720).set_rotation(90).set_frames_to_skip(2).set_grayscale(false)
	camera_node.start(request)
	var current: int = generation
	get_tree().create_timer(8.0).timeout.connect(func():
		if active and generation == current and last_scan == 0:
			stop()
			failed.emit("相機未提供影像，請重新開啟掃碼或手動輸入 IP"))

func stop() -> void:
	generation += 1
	active = false
	last_scan = 0
	if is_instance_valid(camera_node):
		camera_node.stop()

func _frame(info: FrameInfo) -> void:
	if not active:
		return
	var image: Image = info.get_image()
	if image == null or image.is_empty():
		return
	preview.emit(image)
	var now := Time.get_ticks_msec()
	if waiting_decode and now-decode_started > 2000:
		decoder_blocked = true
		stop()
		failed.emit("掃碼回應逾時，請重新開啟遊戲，或手動輸入 IP")
		return
	if waiting_decode or now-last_scan < 200:
		return
	last_scan = now
	decode_started = now
	decode_generation = generation
	waiting_decode = true
	if android_decoder:
		android_decoder.decode_qr(image.get_data(),image.get_width(),image.get_height(),generation)
	else:
		decoder_node.scan_qr_image(image)

func _decoded_android(text: String, request_generation: int) -> void:
	_finish_decode(text,request_generation)

func _decoded(text: String) -> void:
	_finish_decode(text,decode_generation)

func _finish_decode(text: String, request_generation: int) -> void:
	if request_generation != decode_generation:
		return
	waiting_decode = false
	if active and request_generation == generation and not text.is_empty():
		stop()
		decoded.emit(text)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and active:
		camera_node.stop()
	elif what == NOTIFICATION_APPLICATION_RESUMED and active and not waiting_permission:
		_start_feed()

func _exit_tree() -> void:
	stop()
