extends Node
const Pairing = preload("res://scripts/pairing.gd")
const Scanner = preload("res://scripts/qr_scanner.gd")
signal join_requested(address: String)
signal message(text: String)
var lan: Node
var scanner: Node
var room_dialog: AcceptDialog
var scan_dialog: AcceptDialog
var room_texture: TextureRect
var address_label: Label
var address_picker: OptionButton
var tabs: TabContainer
var scan_preview: TextureRect
var hotspot_ssid: String = ""
var hotspot_password: String = ""
var hotspot_security: String = "wpa2"
var before_hotspot: PackedStringArray = []
var refresh_generation: int = 0

func _ready() -> void:
	scanner = Scanner.new()
	add_child(scanner)
	scanner.decoded.connect(_scanned)
	scanner.failed.connect(func(text): close_scanner(); message.emit(text))
	scanner.preview.connect(func(image):
		if is_instance_valid(scan_preview):
			scan_preview.texture = ImageTexture.create_from_image(image))
	lan.opponent_changed.connect(func(connected):
		if connected: close_room())

func text_label(text: String, size: int = 19) -> Label:
	var item := Label.new()
	item.text = text
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_font_size_override("font_size",size)
	return item

func picture() -> TextureRect:
	var item := TextureRect.new()
	item.custom_minimum_size = Vector2(300,300)
	item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return item

func new_dialog(title: String) -> AcceptDialog:
	var dialog := AcceptDialog.new()
	dialog.title = title
	dialog.ok_button_text = "關閉"
	dialog.min_size = Vector2i(420,600)
	add_child(dialog)
	return dialog

func open_host() -> void:
	if lan.role != "host" and lan.host() != OK:
		return
	show_room()

func close_room() -> void:
	if is_instance_valid(room_dialog):
		room_dialog.queue_free()
	room_dialog = null

func show_room(preferred: String = "") -> void:
	if lan.role != "host":
		return
	var previous_tab: int = tabs.current_tab if is_instance_valid(tabs) else 0
	close_room()
	room_dialog = new_dialog("掃碼加入陀螺對戰")
	room_dialog.confirmed.connect(close_room)
	room_dialog.canceled.connect(close_room)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",10)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(380,520)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	room_dialog.add_child(scroll)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	column.add_child(text_label("兩台手機都需安裝原生版遊戲，並連上同一個 Wi-Fi／熱點"))
	tabs = TabContainer.new()
	column.add_child(tabs)
	if not hotspot_ssid.is_empty():
		var wifi := VBoxContainer.new()
		wifi.name = "① 連上熱點"
		tabs.add_child(wifi)
		wifi.add_child(text_label("先用手機系統相機掃這個 Wi-Fi 碼，連上熱點"))
		var image := picture()
		image.texture = ImageTexture.create_from_image(Pairing.qr_image(Pairing.wifi_code(hotspot_ssid,hotspot_password,hotspot_security)))
		wifi.add_child(image)
		wifi.add_child(text_label("名稱：%s\n密碼：%s" % [hotspot_ssid,hotspot_password],17))
		wifi.add_child(text_label("連上後切換到「② 加入房間」"))
	var room := VBoxContainer.new()
	room.name = "② 加入房間" if not hotspot_ssid.is_empty() else "房間 QR code"
	tabs.add_child(room)
	room.add_child(text_label("對手在遊戲內按「掃碼加入」，對準下方房間碼"))
	address_picker = OptionButton.new()
	address_picker.custom_minimum_size.y = 44
	room.add_child(address_picker)
	room_texture = picture()
	room.add_child(room_texture)
	address_label = text_label("",17)
	room.add_child(address_label)
	var addresses: PackedStringArray = lan.address_list()
	for address in addresses:
		address_picker.add_item(address)
	var pick: int = maxi(0,addresses.find(preferred))
	address_picker.item_selected.connect(func(index): _select_address(addresses[index]))
	if addresses.is_empty():
		address_label.text = "尚未取得區網 IP，請先連上 Wi-Fi／建立熱點再重新開啟"
		address_picker.disabled = true
	else:
		address_picker.select(pick)
		_select_address(addresses[pick])
	var refresh := Button.new()
	refresh.text = "重新取得位址"
	refresh.custom_minimum_size.y = 44
	refresh.pressed.connect(func(): show_room())
	column.add_child(refresh)
	tabs.current_tab = mini(previous_tab,tabs.get_tab_count()-1)
	var size: Vector2 = get_viewport().get_visible_rect().size
	room_dialog.popup_centered(Vector2i(mini(500,int(size.x*0.95)),mini(700,int(size.y*0.9))))

func _select_address(address: String) -> void:
	var image := Pairing.qr_image(Pairing.room_code(address))
	room_texture.texture = ImageTexture.create_from_image(image) if image else null
	address_label.text = "房主：%s\n若連不上，可切換上方其他位址再掃碼" % address

func prepare_hotspot() -> void:
	before_hotspot = lan.address_list()

func set_hotspot(ssid: String, password: String, security: String) -> void:
	hotspot_ssid = ssid
	hotspot_password = password
	hotspot_security = security
	open_host()
	refresh_generation += 1
	var generation: int = refresh_generation
	for attempt in range(15):
		await get_tree().create_timer(0.3).timeout
		if generation != refresh_generation or lan.role != "host":
			return
		for address in lan.address_list():
			if address not in before_hotspot:
				if is_instance_valid(room_dialog): show_room(address)
				return
	message.emit("熱點已建立；若無法加入，請在房間碼上方切換其他 IP")

func clear_hotspot() -> void:
	refresh_generation += 1
	hotspot_ssid = ""
	hotspot_password = ""
	hotspot_security = "wpa2"
	close_room()

func open_scanner() -> void:
	if not scanner.available():
		message.emit("此平台未載入原生掃碼元件，請用手機版遊戲掃碼，或手動輸入 IP")
		return
	close_room()
	close_scanner()
	scan_dialog = new_dialog("掃描房間 QR code")
	scan_dialog.confirmed.connect(close_scanner)
	scan_dialog.canceled.connect(close_scanner)
	var column := VBoxContainer.new()
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(380,520)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scan_dialog.add_child(scroll)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	column.add_child(text_label("對準朋友遊戲中的房間碼；相機影像僅在本機處理"))
	scan_preview = picture()
	scan_preview.custom_minimum_size.y = 430
	scan_preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	column.add_child(scan_preview)
	var size: Vector2 = get_viewport().get_visible_rect().size
	scan_dialog.popup_centered(Vector2i(mini(500,int(size.x*0.95)),mini(700,int(size.y*0.9))))
	scanner.start()

func close_scanner() -> void:
	if scanner:
		scanner.stop()
	if is_instance_valid(scan_dialog):
		scan_dialog.queue_free()
	scan_dialog = null
	scan_preview = null

func _scanned(text: String) -> void:
	close_scanner()
	var target := Pairing.parse_room(text)
	if target.is_empty():
		message.emit("這是 Wi-Fi 碼，請用系統相機連網後，再掃遊戲的房間碼" if text.begins_with("WIFI:") else "不是有效的陀螺房間碼，請掃朋友遊戲中的 QR code")
		return
	join_requested.emit(target.ip)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		clear_hotspot()
