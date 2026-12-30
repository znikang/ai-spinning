extends Node3D
const Battle = preload("res://scripts/battle.gd")
const Lan = preload("res://scripts/lan.gd")
const PairingUI = preload("res://scripts/pairing_ui.gd")
var pairing_ui: Node
var battle = Battle.new()
var lan: Node
var camera: Camera3D
var bowl: Node3D
var top_models: Array = []
var model_kinds: Array = [-1, -1]
var pad_meshes: Array = []
var kind: int = 0
var arena: int = 0
var drag: int = -1
var last_angle: float = 0.0
var last_motion: float = 0.0
var power: float = 0.0
var submitted: bool = false
var powers: Array = [0.0, 0.0]
var kinds: Array = [0, 0]
var rpm: Label
var message: Label
var network_message: Label
var room: Label
var score: Label
var ip: LineEdit
var kind_button: Button
var arena_button: Button
var hotspot_button: Button
var reset_button: Button
var wins: Array = [0, 0]
var result_counted: bool = false
var send_elapsed: float = 0.0
var last_hits: int = 0
var remote_state: Dictionary = {}
var hotspot: Object
var app_paused: bool = false

func _ready() -> void:
	lan = Lan.new()
	lan.name = "LAN"
	add_child(lan)
	build_world()
	build_ui()
	pairing_ui = PairingUI.new()
	pairing_ui.lan = lan
	add_child(pairing_ui)
	pairing_ui.message.connect(func(text): network_message.text = text)
	pairing_ui.join_requested.connect(join_address)
	lan.status_changed.connect(func(text): network_message.text = text)
	lan.opponent_changed.connect(func(_connected): reset_match(false))
	lan.launch_received.connect(func(p, k):
		if battle.phase == "ready" and powers[1] == 0.0:
			powers[1] = p
			kinds[1] = k
			start_if_ready())
	lan.state_received.connect(func(data): remote_state = data)
	lan.round_reset.connect(func(value): arena = value; build_bowl(); reset_match(false))
	if Engine.has_singleton("SpinningHotspot"):
		hotspot = Engine.get_singleton("SpinningHotspot")
		hotspot.hotspot_ready.connect(func(ssid, passphrase, security):
			room.text = "熱點：%s\n密碼：%s\n請對手先掃 Wi-Fi 碼，再掃房間碼" % [ssid, passphrase]
			pairing_ui.set_hotspot(ssid,passphrase,security)
			get_tree().create_timer(1.5).timeout.connect(func(): update_addresses())
			hotspot_button.disabled = false)
		hotspot.hotspot_error.connect(func(text): network_message.text = text; hotspot_button.disabled = false)
	reset_match(false)
	get_viewport().size_changed.connect(layout_camera)
	layout_camera()

func material(color: Color, metal: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metal
	mat.roughness = 0.32 if metal > 0 else 0.65
	return mat

func mesh(parent: Node3D, shape: Mesh, mat: Material, height: float = 0.0) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = shape
	item.material_override = mat
	item.position.y = height
	parent.add_child(item)
	return item

func cylinder(parent: Node3D, top: float, bottom: float, height: float, y: float, mat: Material, segments: int = 32) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height
	shape.radial_segments = segments
	return mesh(parent, shape, mat, y)

func ring(parent: Node3D, radius: float, thickness: float, y: float, mat: Material) -> void:
	var shape := TorusMesh.new()
	shape.inner_radius = radius-thickness
	shape.outer_radius = radius+thickness
	shape.rings = 64
	shape.ring_segments = 8
	mesh(parent,shape,mat,y)

func build_world() -> void:
	var environment := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color("0a1020")
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("a8c7ff")
	settings.ambient_light_energy = 0.55
	settings.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.environment = settings
	add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-52,-28,0)
	light.light_energy = 1.8
	add_child(light)
	camera = Camera3D.new()
	camera.position = Vector3(0,3.4,4.2)
	add_child(camera)
	camera.look_at(Vector3.ZERO)
	camera.position -= camera.basis.y*0.2
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	build_bowl()
	for i in range(2):
		top_models.append(null)

func layout_camera() -> void:
	var viewport := get_viewport().get_visible_rect().size
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = maxf(3.25,3.1*viewport.x/maxf(viewport.y,1.0))

func build_bowl() -> void:
	if bowl:
		remove_child(bowl)
		bowl.queue_free()
	bowl = Node3D.new()
	add_child(bowl)
	pad_meshes.clear()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for radial in range(20):
		for segment in range(80):
			var r0: float = float(radial)/20.0*1.25
			var r1: float = float(radial+1)/20.0*1.25
			var a0: float = float(segment)/80.0*TAU
			var a1: float = float(segment+1)/80.0*TAU
			var points := [Vector3(cos(a0)*r0,floor_y(r0),sin(a0)*r0),Vector3(cos(a1)*r0,floor_y(r0),sin(a1)*r0),Vector3(cos(a0)*r1,floor_y(r1),sin(a0)*r1),Vector3(cos(a1)*r1,floor_y(r1),sin(a1)*r1)]
			for index in [0,1,2,1,3,2]:
				surface.add_vertex(points[index])
	surface.generate_normals()
	var mat := material([Color("244568"),Color("42396b"),Color("175b56")][arena],0.2)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh(bowl,surface.commit(),mat)
	ring(bowl,1.26,0.04,floor_y(1.26),material(Color("b4d5f1"),0.7))
	if Battle.ARENAS[arena].rail:
		ring(bowl,0.78,0.009,floor_y(0.78)+0.008,material(Color("f5c866")))
	for i in range(3):
		var pad := Node3D.new()
		bowl.add_child(pad)
		var p := Vector2.from_angle(-PI/2.0+i*TAU/3.0)*0.5
		pad.position = Vector3(p.x,floor_y(0.5)+0.014,p.y)
		var normal := Vector3(-2.0*Battle.ARENAS[arena].height*p.x/1.2,1.0,-2.0*Battle.ARENAS[arena].height*p.y/1.2).normalized()
		pad.basis = Basis(Quaternion(Vector3.UP,normal))
		ring(pad,0.13,0.015,0.0,material([Color("ffd358"),Color("51eda0"),Color("dd87ff")][i]))
		pad_meshes.append(pad)

func floor_y(radius: float) -> float:
	return Battle.ARENAS[arena].height*radius*radius/1.2

func make_top(index: int, selected: int) -> void:
	if top_models[index]:
		remove_child(top_models[index])
		top_models[index].queue_free()
	var root := Node3D.new()
	add_child(root)
	top_models[index] = root
	model_kinds[index] = selected
	var paint := material(Color("ff762f") if index == 0 else Color("419eff"),0.4)
	var steel := material(Color("d0deec"),0.8)
	var dark := material(Color("182332"),0.3)
	cylinder(root,0.06,0.015,0.09,0.045,steel)
	cylinder(root,0.18,0.06,0.09,0.135,dark)
	cylinder(root,0.205,0.19,0.05,0.2,steel)
	var teeth: int = [3,3,6,12][selected]
	for i in range(teeth):
		var blade := Node3D.new()
		root.add_child(blade)
		blade.rotation.y = i*TAU/teeth
		var shape := BoxMesh.new()
		shape.size = [Vector3(0.22,0.07,0.12),Vector3(0.27,0.07,0.08),Vector3(0.12,0.1,0.12),Vector3(0.07,0.05,0.05)][selected]
		var part := mesh(blade,shape,paint,0.25)
		part.position.x = 0.12
		part.rotation.y = -0.35 if selected == 1 else 0.0
	cylinder(root,0.11,0.15,0.07,0.29,steel,8)
	cylinder(root,0.09,0.11,0.05,0.35,paint,8)
	if selected == 3:
		ring(root,0.205,0.023,0.25,steel)
	var accent := BoxMesh.new()
	accent.size = Vector3(0.14,0.015,0.025)
	mesh(root,accent,material(Color("fff1cb")),0.38)

func label(text: String, size: int = 20) -> Label:
	var item := Label.new()
	item.text = text
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.add_theme_font_size_override("font_size",size)
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item

func button(text: String, callback: Callable) -> Button:
	var item := Button.new()
	item.text = text
	item.custom_minimum_size.y = 48
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.add_theme_font_size_override("font_size",18)
	item.pressed.connect(callback)
	return item

func build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left",20)
	margin.add_theme_constant_override("margin_right",20)
	margin.add_theme_constant_override("margin_top",52)
	margin.add_theme_constant_override("margin_bottom",32)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(margin)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation",8)
	margin.add_child(column)
	column.add_child(label("陀螺對撞戰",30))
	rpm = label("0 RPM",44)
	column.add_child(rpm)
	message = label("快速畫圈蓄力，放手發射",19)
	column.add_child(message)
	score = label("橘色 0 : 0 藍色",17)
	column.add_child(score)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)
	var choices := HBoxContainer.new()
	column.add_child(choices)
	kind_button = button("陀螺：平衡型",func():
		kind = (kind+1)%4
		kind_button.text = "陀螺："+Battle.TYPES[kind].name)
	choices.add_child(kind_button)
	arena_button = button("場地：標準盤",func():
		arena = (arena+1)%3
		arena_button.text = "場地："+Battle.ARENAS[arena].name
		build_bowl()
		reset_match(true))
	choices.add_child(arena_button)
	reset_button = button("下一場／重置",func(): reset_match(true))
	column.add_child(reset_button)
	var row := HBoxContainer.new()
	column.add_child(row)
	row.add_child(button("單人",func():
		lan.close()
		if hotspot: hotspot.stop_hotspot()
		pairing_ui.clear_hotspot()
		room.text = ""
		network_message.text = "單人練習"
		reset_match(false)))
	row.add_child(button("開房",func():
		pairing_ui.open_host()
		update_addresses()))
	row.add_child(button("手動加入",func(): join_address(ip.text)))
	row.add_child(button("掃碼加入",func(): pairing_ui.open_scanner()))
	ip = LineEdit.new()
	ip.placeholder_text = "輸入房主 IP，例如 192.168.1.20"
	ip.custom_minimum_size.y = 44
	ip.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	column.add_child(ip)
	room = label("",16)
	column.add_child(room)
	hotspot_button = button("沒有 Wi-Fi？開手機熱點",func():
		if hotspot:
			hotspot_button.disabled = true
			network_message.text = "正在開熱點，首次使用請允許鄰近裝置權限"
			pairing_ui.prepare_hotspot()
			hotspot.start_hotspot()
		else:
			network_message.text = "請到系統設定手動開啟個人熱點，讓對手連上後再開房"
			room.text = lan.addresses())
	column.add_child(hotspot_button)
	network_message = label("單人練習 · 區網對戰不需要網際網路",16)
	column.add_child(network_message)
	column.add_child(button("隱私權與授權",show_about))

func show_about() -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "隱私權與授權 · 1.0.0"
	dialog.min_size = Vector2i(440,500)
	var text := RichTextLabel.new()
	text.custom_minimum_size = Vector2(400,420)
	text.text = "陀螺對撞戰不含廣告、帳號、追蹤或分析 SDK，不將遊戲資料傳送到外部伺服器。\n\n掃碼使用相機權限，影像只在本機解碼，不保存、不上傳。\n\n雙人對戰只在同一個 Wi-Fi／手機熱點傳送蓄力、陀螺選擇及戰況。IP、熱點名稱與密碼僅用於當次連線，不保存、不上傳。Android 13 以上開熱點會要求鄰近裝置權限；舊版 Android 要求定位權限僅供系統開啟熱點使用。iOS 連線需要區域網路權限。拒絕權限不影響單人遊戲。\n\n切到背景會結束連線與 App 建立的熱點，回到前景後請重新開房。\n\n問題回報：https://github.com/znikang/ai-spinning/issues\n\nGodot Engine 授權：\n"+Engine.get_license_text()+"\n\nNoto Sans TC（SIL Open Font License 1.1）：\n"+FileAccess.get_file_as_string("res://fonts/OFL.txt")+"\n\nQR 元件授權：\n"+FileAccess.get_file_as_string("res://vendor/qrcode/LICENSE")+FileAccess.get_file_as_string("res://addons/QRPlugin/LICENSE")+FileAccess.get_file_as_string("res://addons/NativeCameraPlugin/LICENSE")+FileAccess.get_file_as_string("res://licenses/ZXing.txt")
	dialog.add_child(text)
	add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered_ratio(0.9)

func join_address(address: String) -> void:
	if lan.join(address) == OK:
		ip.text = address
		remote_state.clear()
		reset_match(false)

func update_addresses() -> void:
	if hotspot and hotspot.is_active():
		room.text += "\n房主 IP："+lan.addresses()
	else:
		room.text = "房主 IP："+lan.addresses()

func reset_match(broadcast: bool) -> void:
	drag = -1
	power = 0.0
	submitted = false
	powers = [0.0,0.0]
	kinds = [kind,0]
	battle.reset(arena)
	remote_state.clear()
	result_counted = false
	last_hits = 0
	if message:
		message.text = "你是%s色，快速畫圈蓄力，放手發射" % ("藍" if lan.role == "guest" else "橘")
	if broadcast:
		lan.reset_round(arena)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		app_paused = true
		drag = -1
		power = 0.0
		if lan:
			lan.close()
			reset_match(false)
		if hotspot:
			hotspot.stop_hotspot()
	elif what == NOTIFICATION_APPLICATION_RESUMED and app_paused:
		app_paused = false
		if network_message:
			network_message.text = "已回到前景；為避免不同步，連線對戰請重新開房"

func phase() -> String:
	if lan.role == "guest":
		return remote_state.get("phase","ready")
	return battle.phase

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and drag == -1 and phase() == "ready" and not submitted:
			if lan.role != "solo" and lan.opponent == 0:
				message.text = "請先等待對手連線"
				return
			drag = event.index
			last_angle = pointer_angle(event.position)
			last_motion = Time.get_ticks_msec()/1000.0
			power = 0.0
		elif not event.pressed and event.index == drag:
			drag = -1
			if event.canceled:
				power = 0.0
				return
			if Time.get_ticks_msec()/1000.0-last_motion > 0.15:
				power = 0.0
			if absf(power) < 4.0:
				message.text = "轉速不夠，再畫快一點"
			else:
				submit_launch(clampf(power,-50.0,50.0))
	elif event is InputEventScreenDrag and event.index == drag:
		var now: float = Time.get_ticks_msec()/1000.0
		var dt: float = now-last_motion
		if dt < 0.008:
			return
		var angle := pointer_angle(event.position)
		var delta := wrapf(angle-last_angle,-PI,PI)
		power = lerpf(power,delta/dt,1.0-exp(-dt/0.15))
		last_angle = angle
		last_motion = now

func pointer_angle(position: Vector2) -> float:
	var center := get_viewport().get_visible_rect().size*Vector2(0.5,0.46)
	return (position-center).angle()

func submit_launch(value: float) -> void:
	submitted = true
	if lan.role == "guest":
		lan.send_launch(value,kind)
		message.text = "已準備，等待房主發射"
	else:
		powers[0] = value
		kinds[0] = kind
		if lan.role == "solo":
			powers[1] = randf_range(18.0,42.0)*(-1.0 if randf()<0.5 else 1.0)
			kinds[1] = randi_range(0,3)
		start_if_ready()

func start_if_ready() -> void:
	if absf(powers[0]) >= 4.0 and absf(powers[1]) >= 4.0:
		battle.arena = arena
		battle.launch(powers,kinds)
		message.text = "發射！"
	else:
		message.text = "等待另一位玩家蓄力發射"

func _physics_process(dt: float) -> void:
	if lan.role != "guest":
		battle.step(dt)
		send_elapsed += dt
		if send_elapsed >= 0.05:
			send_elapsed = 0.0
			lan.send_state(battle.snapshot())

func _process(dt: float) -> void:
	if not rpm:
		return
	if drag != -1 and Time.get_ticks_msec()/1000.0-last_motion > 0.1:
		power *= exp(-dt*8.0)
	var state: Dictionary = remote_state if lan.role == "guest" else battle.snapshot()
	var current: String = state.get("phase","ready")
	var actual_arena: int = state.get("arena",arena)
	if arena != actual_arena:
		arena = actual_arena
		build_bowl()
	var values: Array = state.get("tops",[])
	for i in range(2):
		var selected: int = int(values[i][5]) if values.size()==2 else (kind if i == (1 if lan.role == "guest" else 0) else 0)
		if model_kinds[i] != selected:
			make_top(i,selected)
		var root: Node3D = top_models[i]
		var p := Vector2(-0.6 if i==0 else 0.6,0.0)
		var angle: float = Time.get_ticks_msec()*0.001
		var height: float = 0.0
		var tilt: float = 0.0
		if values.size()==2:
			var v: Array = values[i]
			p = Vector2(v[0],v[1])
			angle = v[3]
			height = sin(float(v[4])/0.6*PI)*0.45
			if current == "drop":
				height += 0.55*(1.0-pow(minf(state.get("elapsed",0.0)/0.6,1.0),2.0))
			tilt = clampf(1.0-float(v[2])/9.0,0.0,1.0)*0.5
			if bool(v[6]):
				height += 0.25
				tilt = 1.2
		root.position = Vector3(p.x,floor_y(p.length())+height,p.y)
		root.rotation = Vector3(sin(angle*0.1)*tilt,-angle,cos(angle*0.1)*tilt)
	var player: int = 1 if lan.role == "guest" else 0
	var spin: float = absf(power) if drag != -1 else (float(values[player][2]) if values.size()==2 else 0.0)
	rpm.text = "%d RPM" % roundi(spin/TAU*60.0*30.0)
	if current == "done":
		var winner: int = state.get("winner",-1)
		if not result_counted:
			result_counted = true
			if winner >= 0:
				wins[winner] += 1
		message.text = "平手！" if winner == -1 else ("你贏了！" if winner==player else "對手獲勝，再挑戰一次！")
	score.text = "橘色 %d : %d 藍色" % wins
	kind_button.disabled = current != "ready" or submitted or drag != -1
	arena_button.disabled = current != "ready" or submitted or drag != -1 or lan.role == "guest"
	reset_button.disabled = lan.role == "guest"
	arena_button.text = "場地："+Battle.ARENAS[arena].name
	for i in range(3):
		var cooldowns: Array = state.get("pads",[0,0,0])
		pad_meshes[i].scale = Vector3.ONE*(0.55 if cooldowns[i]>0 else 1.0)
	if battle.hits > last_hits:
		last_hits = battle.hits
		Input.vibrate_handheld(18)
