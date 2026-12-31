extends Node3D
const Battle = preload("res://scripts/battle.gd")
const Lan = preload("res://scripts/lan.gd")
const PairingUI = preload("res://scripts/pairing_ui.gd")
const SnapshotBuffer = preload("res://scripts/snapshot_buffer.gd")
const SNAPSHOT_INTERVAL: float = 1.0/30.0
var snapshot_buffer = SnapshotBuffer.new()
var sync_time: float = 0.0
var round_serial: int = 0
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
var charge_angle: float = 0.0
var gesture_serial: int = 0
var preview_elapsed: float = 0.0
var remote_preview_angle: float = 0.0
var remote_preview_target: float = 0.0
var remote_preview_kind: int = 0
var remote_preview_gesture: int = -1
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
var lobby: AcceptDialog
var lobby_status: Label
var mode_badge: Label
var power_meter: ProgressBar
var arena_caption: Label
var visual_tilts: Array = [null,null]
var precession: Array = [0.0,0.0]
var rest_time: Array = [0.0,0.0]
var view_zoom: float = 1.0
var seen_impact: int = 0
var camera_shake: float = 0.0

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
	lan.preview_received.connect(receive_preview)
	lan.state_received.connect(receive_state)
	lan.round_reset.connect(receive_reset)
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
	settings.background_color = Color("0a1220")
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("a8c7ff")
	settings.ambient_light_energy = 0.75
	settings.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.environment = settings
	add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-52,-28,0)
	light.light_energy = 1.65
	add_child(light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30,130,0)
	fill.light_color = Color("83c8e0")
	fill.light_energy = 0.7
	add_child(fill)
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
	if not camera:
		return
	var viewport := get_viewport().get_visible_rect().size
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = maxf(3.25,3.1*viewport.x/maxf(viewport.y,1.0))*view_zoom
	# The rim, not the world origin, defines the apparent center of every bowl.
	var focus := Vector3(0,floor_y(1.26),0)
	camera.position = focus+Vector3(0,3.4,4.2)
	camera.look_at(focus)
	var vertical_span: float = camera.size*viewport.y/maxf(viewport.x,1.0)
	camera.position += camera.basis.y*(0.42-0.5)*vertical_span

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
	var mat := material([Color("42556b"),Color("504e6c"),Color("3c6266")][arena],0.35)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh(bowl,surface.commit(),mat)
	var graphite := material(Color("182638"),0.65)
	var steel := material(Color("9eb6c5"),0.8)
	var ivory := material(Color("b6c7d0"),0.3)
	# Open annular wall: it must never cover the concave playing surface.
	var wall := SurfaceTool.new()
	wall.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(96):
		var a0: float = i*TAU/96.0
		var a1: float = (i+1)*TAU/96.0
		var corners := [Vector3(cos(a0)*1.29,floor_y(1.26)-0.11,sin(a0)*1.29),Vector3(cos(a1)*1.29,floor_y(1.26)-0.11,sin(a1)*1.29),Vector3(cos(a0)*1.29,floor_y(1.26),sin(a0)*1.29),Vector3(cos(a1)*1.29,floor_y(1.26),sin(a1)*1.29)]
		for j in [0,2,1,1,2,3]: wall.add_vertex(corners[j])
	wall.generate_normals()
	graphite.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh(bowl,wall.commit(),graphite)
	ring(bowl,1.29,0.025,floor_y(1.26)-0.11,graphite)
	ring(bowl,1.26,0.065,floor_y(1.26),graphite)
	ring(bowl,1.24,0.012,floor_y(1.26)+0.035,steel)
	ring(bowl,1.31,0.012,floor_y(1.26)+0.008,steel)
	for i in range(48):
		var tick := Node3D.new()
		bowl.add_child(tick)
		tick.rotation.y = i*TAU/48.0
		var shape := BoxMesh.new()
		shape.size = Vector3(0.047,0.012,0.012 if i%4 else 0.026)
		var color := Color("f5b84d") if i<24 else Color("58cce3")
		var mark := mesh(tick,shape,material(color if i%4==0 else Color("687b8e")),floor_y(1.26)+0.045)
		mark.position.x = 1.275
	for radius in [0.3,0.95,1.13]:
		ring(bowl,radius,0.003,floor_y(radius)+0.006,ivory)
	if Battle.ARENAS[arena].rail:
		ring(bowl,0.78,0.008,floor_y(0.78)+0.008,material(Color("c5a66b"),0.4))
	var logo := Label3D.new()
	logo.text = "S / B"
	logo.font = load("res://fonts/NotoSansTC-Regular.otf")
	logo.font_size = 64
	logo.pixel_size = 0.0014
	logo.modulate = Color("7b92a9")
	logo.outline_size = 0
	logo.rotation.x = -PI/2.0
	logo.position.y = 0.008
	bowl.add_child(logo)
	for i in range(3):
		var pad := Node3D.new()
		bowl.add_child(pad)
		var p := Vector2.from_angle(-PI/2.0+i*TAU/3.0)*0.5
		pad.position = Vector3(p.x,floor_y(0.5)+0.014,p.y)
		var normal := Vector3(-2.0*Battle.ARENAS[arena].height*p.x/1.2,1.0,-2.0*Battle.ARENAS[arena].height*p.y/1.2).normalized()
		pad.basis = Basis(Quaternion(Vector3.UP,normal))
		ring(pad,0.105,0.008,0.0,material([Color("f5b84d"),Color("6ce0d0"),Color("ae9cdf")][i]))
		ring(pad,0.125,0.002,0.0,material(Color("8b9eaf")))
		pad_meshes.append(pad)
	layout_camera()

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
	var tilt := Node3D.new()
	root.add_child(tilt)
	visual_tilts[index] = tilt
	var color := Color("f39438") if index == 0 else Color("27bad7")
	var paint := material(color,0.55)
	var highlight := material(color.lightened(0.28),0.35)
	var steel := material(Color("c9d5df"),0.85)
	var dark := material(Color("182637"),0.65)
	cylinder(tilt,0.045,0.012,0.07,0.035,steel)
	cylinder(tilt,0.145,0.05,0.09,0.115,dark)
	cylinder(tilt,0.19,0.145,0.035,0.177,steel)
	ring(tilt,0.185,0.018,0.205,dark)
	# A beveled, swept crown gives each class its own silhouette.
	var count: int = [3,3,6,12][selected]
	var crown := SurfaceTool.new()
	crown.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(96):
		var a0: float = i*TAU/96.0
		var a1: float = (i+1)*TAU/96.0
		var r0: float = crown_radius(a0,count,selected)
		var r1: float = crown_radius(a1,count,selected)
		var points := [Vector3(cos(a0)*r0,0.225,sin(a0)*r0),Vector3(cos(a1)*r1,0.225,sin(a1)*r1),Vector3(cos(a0)*r0*0.88,0.275,sin(a0)*r0*0.88),Vector3(cos(a1)*r1*0.88,0.275,sin(a1)*r1*0.88),Vector3(cos(a0)*0.105,0.285,sin(a0)*0.105),Vector3(cos(a1)*0.105,0.285,sin(a1)*0.105)]
		for j in [0,2,1,1,2,3,2,4,3,3,4,5]: crown.add_vertex(points[j])
	crown.generate_normals()
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh(tilt,crown.commit(),paint)
	ring(tilt,0.162,0.013,0.28,steel)
	for i in range(count):
		var blade := Node3D.new()
		tilt.add_child(blade)
		blade.rotation.y = i*TAU/count+0.22
		var shape := BoxMesh.new()
		shape.size = Vector3(0.095 if selected!=3 else 0.05,0.017,0.035)
		var part := mesh(blade,shape,steel,0.28)
		part.position.x = 0.19
		part.rotation.y = -0.48
	cylinder(tilt,0.115,0.135,0.035,0.303,dark,12)
	cylinder(tilt,0.09,0.115,0.035,0.333,highlight,6)
	cylinder(tilt,0.065,0.09,0.018,0.359,steel,6)
	cylinder(tilt,0.042,0.042,0.01,0.373,paint,6)
	var emblem := BoxMesh.new()
	emblem.size = Vector3(0.07,0.008,0.016)
	var stripe := mesh(tilt,emblem,material(Color("fff0c9")),0.382)
	stripe.rotation.y = 0.4

func crown_radius(angle: float, count: int, selected: int) -> float:
	var wave: float = fposmod(angle*count/TAU,1.0)
	var tooth: float = pow(1.0-wave,0.7) if selected==1 else (0.5+0.5*cos(wave*TAU))
	return 0.205+tooth*[0.067,0.095,0.05,0.025][selected]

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

func panel_style(fill: String, border: String = "29354b", radius: int = 20) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(fill)
	style.border_color = Color(border)
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	return style

func quiet_label(text: String, size: int = 14) -> Label:
	var item := label(text,size)
	item.add_theme_color_override("font_color",Color("8e9db5"))
	return item

func accent_button(item: Button) -> void:
	item.add_theme_stylebox_override("normal",panel_style("f5b84d","ffd488",14))
	item.add_theme_stylebox_override("hover",panel_style("ffcc70","ffe1a8",14))
	item.add_theme_stylebox_override("pressed",panel_style("d99a36","ffd488",14))
	for state in ["font_color","font_hover_color","font_pressed_color"]:
		item.add_theme_color_override(state,Color("162033"))

func build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right"]:
		margin.add_theme_constant_override("margin_"+edge,24)
	margin.add_theme_constant_override("margin_top",48)
	margin.add_theme_constant_override("margin_bottom",24)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(margin)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation",14)
	margin.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var brand := VBoxContainer.new()
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand.add_theme_constant_override("separation",0)
	header.add_child(brand)
	var eyebrow := quiet_label("SPIN  /  BATTLE ARENA",12)
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	brand.add_child(eyebrow)
	var title := label("陀螺競技場",30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	brand.add_child(title)
	var info := button("說明",show_about)
	info.size_flags_horizontal = Control.SIZE_SHRINK_END
	info.custom_minimum_size = Vector2(66,44)
	header.add_child(info)
	var hud := PanelContainer.new()
	hud.add_theme_stylebox_override("panel",panel_style("131e30","2c3d56",18))
	column.add_child(hud)
	var hud_row := HBoxContainer.new()
	hud.add_child(hud_row)
	var spin_info := VBoxContainer.new()
	spin_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin_info.add_theme_constant_override("separation",0)
	hud_row.add_child(spin_info)
	mode_badge = quiet_label("P1  /  橘色陀螺",12)
	mode_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	spin_info.add_child(mode_badge)
	rpm = label("0 RPM",34)
	rpm.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	rpm.add_theme_color_override("font_color",Color("ffd184"))
	spin_info.add_child(rpm)
	var match_info := VBoxContainer.new()
	match_info.custom_minimum_size.x = 108
	match_info.alignment = BoxContainer.ALIGNMENT_CENTER
	hud_row.add_child(match_info)
	match_info.add_child(quiet_label("橘色  /  藍色",12))
	score = label("0  :  0",25)
	match_info.add_child(score)
	arena_caption = quiet_label("ARENA 01  /  標準盤",12)
	column.add_child(arena_caption)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel",panel_style("131e30","2c3d56",24))
	column.add_child(card)
	var controls := VBoxContainer.new()
	controls.add_theme_constant_override("separation",12)
	card.add_child(controls)
	var hint := HBoxContainer.new()
	controls.add_child(hint)
	message = label("快速畫圈蓄力，放手發射",17)
	message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.add_child(message)
	power_meter = ProgressBar.new()
	power_meter.show_percentage = false
	power_meter.custom_minimum_size.y = 4
	power_meter.max_value = 50
	power_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls.add_child(power_meter)
	var choices := HBoxContainer.new()
	choices.add_theme_constant_override("separation",10)
	controls.add_child(choices)
	kind_button = button("陀螺：平衡型",func():
		kind = (kind+1)%4
		kind_button.text = "陀螺："+Battle.TYPES[kind].name)
	choices.add_child(kind_button)
	arena_button = button("場地：標準盤",func():
		arena = (arena+1)%3
		build_bowl()
		reset_match(true))
	choices.add_child(arena_button)
	reset_button = button("開始下一場  →",func(): reset_match(true))
	reset_button.custom_minimum_size.y = 54
	accent_button(reset_button)
	controls.add_child(reset_button)
	var online := button("好友對戰    /    開房・掃碼加入",open_lobby)
	online.custom_minimum_size.y = 50
	controls.add_child(online)
	network_message = quiet_label("單人練習 · 與電腦對戰",13)
	network_message.autowrap_mode = TextServer.AUTOWRAP_OFF
	network_message.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(network_message)
	build_lobby()

func build_lobby() -> void:
	lobby = AcceptDialog.new()
	lobby.title = "好友對戰"
	lobby.ok_button_text = "返回競技場"
	add_child(lobby)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(400,570)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lobby.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",14)
	scroll.add_child(column)
	column.add_child(label("和朋友，一較高下",26))
	column.add_child(quiet_label("連上相同 Wi-Fi 或手機熱點
開房後，讓朋友掃描房間碼即可加入。",16))
	var host := button("建立房間  /  顯示 QR code",func():
		lobby.hide()
		pairing_ui.open_host()
		update_addresses())
	accent_button(host)
	column.add_child(host)
	column.add_child(button("掃碼加入朋友的房間",func():
		lobby.hide()
		pairing_ui.open_scanner()))
	hotspot_button = button("沒有 Wi-Fi？使用手機熱點",func():
		if hotspot:
			hotspot_button.disabled = true
			network_message.text = "正在開熱點，首次使用請允許鄰近裝置權限"
			pairing_ui.prepare_hotspot()
			hotspot.start_hotspot()
		else:
			network_message.text = "請先到系統設定開啟個人熱點，再建立房間"
			room.text = lan.addresses())
	column.add_child(hotspot_button)
	column.add_child(HSeparator.new())
	column.add_child(quiet_label("也可以輸入房主 IP 加入",14))
	ip = LineEdit.new()
	ip.placeholder_text = "例如 192.168.1.20"
	ip.custom_minimum_size.y = 48
	ip.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	column.add_child(ip)
	column.add_child(button("使用 IP 加入",func(): join_address(ip.text)))
	room = quiet_label("",14)
	column.add_child(room)
	lobby_status = quiet_label("",15)
	column.add_child(lobby_status)
	column.add_child(button("回到單人練習",func():
		lan.close()
		if hotspot: hotspot.stop_hotspot()
		pairing_ui.clear_hotspot()
		room.text = ""
		network_message.text = "單人練習 · 與電腦對戰"
		reset_match(false)
		lobby.hide()))

func open_lobby() -> void:
	lobby.popup_centered_ratio(0.9)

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
	snapshot_buffer.clear()
	if lan.role != "guest":
		round_serial += 1
	drag = -1
	power = 0.0
	charge_angle = 0.0
	preview_elapsed = 0.0
	remote_preview_angle = 0.0
	remote_preview_target = 0.0
	remote_preview_kind = 0
	remote_preview_gesture = -1
	submitted = false
	powers = [0.0,0.0]
	kinds = [kind,0]
	battle.reset(arena)
	remote_state.clear()
	result_counted = false
	last_hits = 0
	seen_impact = 0
	camera_shake = 0.0
	precession = [0.0,0.0]
	rest_time = [0.0,0.0]
	view_zoom = 1.0
	layout_camera()
	if message:
		message.text = "在場內畫圈蓄力，放手發射"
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
			charge_angle = 0.0
			gesture_serial += 1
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
		charge_angle += delta
		last_angle = angle
		last_motion = now

func pointer_center() -> Vector2:
	# Track the visible launch positions after an arena or aspect-ratio change.
	return camera.unproject_position(Vector3(0,floor_y(0.6),0))

func pointer_angle(position: Vector2) -> float:
	return (position-pointer_center()).angle()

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

func receive_state(data: Dictionary) -> void:
	if snapshot_buffer.push(data,Time.get_ticks_usec()*0.000001):
		remote_state = data
		var preview = data.get("preview",[])
		if data.phase == "ready" and preview is Array and preview.size()==3:
			set_remote_preview(float(preview[0]),int(preview[1]),int(preview[2]))

func set_remote_preview(angle: float, selected_kind: int, gesture: int) -> void:
	if not is_finite(angle) or absf(angle)>100000.0 or selected_kind<0 or selected_kind>3 or gesture<0:
		return
	if gesture != remote_preview_gesture:
		remote_preview_angle = angle
	remote_preview_target = angle
	remote_preview_kind = selected_kind
	remote_preview_gesture = gesture

func receive_preview(angle: float, selected_kind: int, gesture: int, round_id: int) -> void:
	if lan.role=="host" and battle.phase=="ready" and round_id==round_serial and powers[1]==0.0:
		set_remote_preview(angle,selected_kind,gesture)

func receive_reset(value: int) -> void:
	var minimum_round: int = int(remote_state.get("round",-1))+1
	arena = value
	build_bowl()
	reset_match(false)
	snapshot_buffer.clear(minimum_round)

func _physics_process(dt: float) -> void:
	if lan.role != "guest":
		sync_time += dt
		battle.step(dt)
		if lan.role == "host" and lan.opponent:
			send_elapsed += dt
			if send_elapsed+0.000001 >= SNAPSHOT_INTERVAL:
				send_elapsed = maxf(0.0,send_elapsed-SNAPSHOT_INTERVAL)
				var packet: Dictionary = battle.snapshot()
				packet["server_time"] = sync_time
				packet["round"] = round_serial
				if battle.phase=="ready":
					packet["preview"] = [charge_angle,kind,gesture_serial]
				lan.send_state(packet)

	elif lan.opponent and phase()=="ready" and not submitted and remote_state.has("round"):
		preview_elapsed += dt
		if preview_elapsed+0.000001>=SNAPSHOT_INTERVAL:
			preview_elapsed = maxf(0.0,preview_elapsed-SNAPSHOT_INTERVAL)
			lan.send_preview(charge_angle,kind,gesture_serial,int(remote_state["round"]))

func _process(dt: float) -> void:
	if not rpm:
		return
	if drag != -1 and Time.get_ticks_msec()/1000.0-last_motion > 0.1:
		power *= exp(-dt*8.0)
	var state: Dictionary = snapshot_buffer.sample(Time.get_ticks_usec()*0.000001) if lan.role == "guest" else battle.snapshot()
	var current: String = state.get("phase","ready")
	var actual_arena: int = state.get("arena",arena)
	if arena != actual_arena:
		arena = actual_arena
		build_bowl()
	var values: Array = state.get("tops",[])
	var player: int = 1 if lan.role == "guest" else 0
	remote_preview_angle = lerpf(remote_preview_angle,remote_preview_target,1.0-exp(-dt*35.0))
	for i in range(2):
		var selected: int = int(values[i][5]) if values.size()==2 else (kind if i == player else (remote_preview_kind if lan.role!="solo" else 0))
		if model_kinds[i] != selected:
			make_top(i,selected)
		var root: Node3D = top_models[i]
		var p := Vector2(-0.6 if i==0 else 0.6,0.0)
		var angle: float = charge_angle if i == player else (remote_preview_angle if lan.role!="solo" else 0.0)
		var height: float = 0.0
		var tilt: float = 0.0
		var tilt_x: float = 0.0
		var tilt_z: float = 0.0
		if values.size()==2:
			var v: Array = values[i]
			p = Vector2(v[0],v[1])
			angle = v[3]
			height = sin(float(v[4])/0.6*PI)*0.45
			if current == "drop":
				height += 0.55*(1.0-pow(minf(state.get("elapsed",0.0)/0.6,1.0),2.0))
			var down: bool = float(v[2])<=0.0 and current in ["fight","done"]
			var weak: float = maxf(0.0,1.0-float(v[2])/9.0) if float(v[2])>0.0 else 0.0
			if down:
				rest_time[i] += dt
				var direction: float = float(v[10]) if v.size()>10 else 1.0
				angle += direction*7.0*(1.0-exp(-rest_time[i]*3.0))/3.0
				tilt = 0.62+0.1*exp(-rest_time[i]*4.0)*sin(rest_time[i]*22.0)
			else:
				rest_time[i] = 0.0
				precession[i] += dt*(5.0+weak*7.0)
				tilt = weak*weak*0.5
			tilt_x = cos(precession[i])*tilt
			tilt_z = sin(precession[i])*tilt
			if bool(v[6]):
				var fall: float = float(v[9]) if v.size()>9 else 0.7
				var progress: float = minf(fall/0.7,1.0)
				height = floor_y(minf(p.length(),1.25))*(1.0-progress)+sin(progress*PI)*0.8+progress*0.14-floor_y(minf(p.length(),1.25))
				tilt_x = fall*13.0 if progress<1.0 else 1.35
				tilt_z = fall*7.0 if progress<1.0 else 0.0
				tilt = 0.0
		root.position = Vector3(p.x,floor_y(minf(p.length(),1.25))+height+sin(tilt)*0.12,p.y)
		root.rotation = Vector3(0,-angle,0)
		# Keep the wobble in world space rather than spinning it with the rotor.
		visual_tilts[i].quaternion = Quaternion(Vector3.UP,angle)*Quaternion.from_euler(Vector3(tilt_x,0,tilt_z))*Quaternion(Vector3.UP,-angle)
	var is_out: bool = values.size()==2 and (bool(values[0][6]) or bool(values[1][6]))
	view_zoom = lerpf(view_zoom,1.38 if is_out else 1.0,minf(1.0,dt*5.0))
	layout_camera()
	camera_shake *= exp(-dt*14.0)
	var impact: Array = state.get("impact",[0,0.0])
	if int(impact[0])>seen_impact:
		seen_impact = int(impact[0])
		camera_shake = minf(9.0,float(impact[1])*5.0)
		Input.vibrate_handheld(roundi(8.0+float(impact[1])*12.0))
	if camera_shake>0.3:
		var pixels_to_world: float = camera.size/maxf(get_viewport().get_visible_rect().size.x,1.0)
		camera.h_offset = sin(Time.get_ticks_msec()*0.17)*camera_shake*pixels_to_world
		camera.v_offset = cos(Time.get_ticks_msec()*0.13)*camera_shake*pixels_to_world
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
	var spin: float = absf(power) if drag != -1 else (float(values[player][2]) if values.size()==2 else 0.0)
	rpm.text = "%d RPM" % roundi(spin/TAU*60.0*30.0)
	if current == "done":
		var winner: int = state.get("winner",-1)
		if not result_counted:
			result_counted = true
			if winner >= 0:
				wins[winner] += 1
		message.text = "平手！" if winner == -1 else ("你贏了！" if winner==player else "對手獲勝，再挑戰一次！")
	score.text = "%d  :  %d" % wins
	mode_badge.text = "P2  /  藍色陀螺" if player == 1 else "P1  /  橘色陀螺"
	mode_badge.add_theme_color_override("font_color",Color("65d9ed") if player == 1 else Color("f5b84d"))
	power_meter.value = spin
	lobby_status.text = network_message.text
	reset_button.text = "再挑戰一次  →" if current == "done" else "重新準備  →"
	kind_button.disabled = current != "ready" or submitted or drag != -1
	arena_button.disabled = current != "ready" or submitted or drag != -1 or lan.role == "guest"
	reset_button.disabled = lan.role == "guest"
	arena_button.text = "場地："+Battle.ARENAS[arena].name
	arena_caption.text = "ARENA 0%d  /  %s" % [arena+1,Battle.ARENAS[arena].name]
	for i in range(3):
		var cooldowns: Array = state.get("pads",[0,0,0])
		pad_meshes[i].scale = Vector3.ONE*(0.55 if cooldowns[i]>0 else 1.0)
