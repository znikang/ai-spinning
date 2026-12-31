extends Node
## Two native game clients over the same Wi-Fi / phone hotspot. No internet service.
signal status_changed(text: String)
signal opponent_changed(connected: bool)
signal launch_received(power: float, kind: int)
signal state_received(data: Dictionary)
signal preview_received(angle: float, kind: int, gesture: int, round_id: int)
signal round_reset(arena: int)
const PORT: int = 28741
const PROTOCOL: int = preload("res://scripts/pairing.gd").VERSION
var role: String = "solo"
var opponent: int = 0
var peer: ENetMultiplayerPeer
var connecting: bool = false
var connect_time: float = 0.0
var snapshot_sequence: int = 0

func _ready() -> void:
	multiplayer.peer_connected.connect(_connected)
	multiplayer.peer_disconnected.connect(_disconnected)
	multiplayer.connected_to_server.connect(func():
		connecting = false
		_hello.rpc_id(1, PROTOCOL)
		status_changed.emit("已連到房主，正在確認版本…"))
	multiplayer.connection_failed.connect(func(): close(); status_changed.emit("連線失敗，請確認兩台手機連上同一個 Wi-Fi／熱點"))
	multiplayer.server_disconnected.connect(func(): close(); status_changed.emit("房主已離線，已返回單人模式"))

func _process(dt: float) -> void:
	if connecting:
		connect_time += dt
		if connect_time > 12.0:
			close()
			status_changed.emit("連線逾時，請確認網址與區域網路權限")

func host() -> Error:
	close()
	peer = ENetMultiplayerPeer.new()
	var error := peer.create_server(PORT, 1)
	if error != OK:
		status_changed.emit("無法開房，請稍後再試")
		return error
	multiplayer.multiplayer_peer = peer
	role = "host"
	status_changed.emit("等待另一台手機加入；請對手在遊戲內掃描房間 QR code")
	return OK

func join(address: String) -> Error:
	var value := address.strip_edges()
	if not value.is_valid_ip_address() or value == "0.0.0.0":
		status_changed.emit("請輸入房主畫面上的 IP 位址")
		return ERR_INVALID_PARAMETER
	close()
	peer = ENetMultiplayerPeer.new()
	var error := peer.create_client(value, PORT)
	if error != OK:
		status_changed.emit("無法加入，請檢查 IP 位址")
		return error
	multiplayer.multiplayer_peer = peer
	role = "guest"
	connecting = true
	connect_time = 0.0
	status_changed.emit("連線中…")
	return OK

func close() -> void:
	if peer:
		peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	peer = null
	role = "solo"
	opponent = 0
	connecting = false
	opponent_changed.emit(false)

func _connected(_id: int) -> void:
	pass # Wait for the application protocol handshake before accepting inputs.

@rpc("any_peer", "call_remote", "reliable")
func _hello(version: int) -> void:
	if role != "host":
		return
	var sender := multiplayer.get_remote_sender_id()
	if version != PROTOCOL:
		peer.disconnect_peer(sender)
		return
	opponent = sender
	_welcome.rpc_id(sender, PROTOCOL)
	opponent_changed.emit(true)
	status_changed.emit("對手已加入，雙方畫圈後放手即可發射")

@rpc("authority", "call_remote", "reliable")
func _welcome(version: int) -> void:
	if role == "guest" and version == PROTOCOL:
		opponent = 1
		opponent_changed.emit(true)
		status_changed.emit("已加入，雙方畫圈後放手即可發射")

func _disconnected(id: int) -> void:
	if id == opponent:
		opponent = 0
		opponent_changed.emit(false)
		status_changed.emit("對手已離線，這一場已取消")

func send_launch(power: float, kind: int) -> void:
	if role == "guest" and opponent == 1:
		_submit.rpc_id(1, power, kind)

@rpc("any_peer", "call_remote", "reliable")
func _submit(power: float, kind: int) -> void:
	if role != "host" or multiplayer.get_remote_sender_id() != opponent:
		return
	if not is_finite(power) or absf(power) < 4.0 or absf(power) > 50.0 or kind < 0 or kind > 3:
		return
	launch_received.emit(power, kind)

func send_preview(angle: float, kind: int, gesture: int, round_id: int) -> void:
	if role == "guest" and opponent == 1:
		_preview.rpc_id(1,angle,kind,gesture,round_id)

@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func _preview(angle: float, kind: int, gesture: int, round_id: int) -> void:
	if role != "host" or multiplayer.get_remote_sender_id() != opponent:
		return
	if not is_finite(angle) or absf(angle)>100000.0 or kind<0 or kind>3 or gesture<0 or round_id<0:
		return
	preview_received.emit(angle,kind,gesture,round_id)

func send_state(data: Dictionary) -> void:
	if role == "host" and opponent:
		snapshot_sequence += 1
		data["sequence"] = snapshot_sequence
		if not data.has("server_time"):
			data["server_time"] = Time.get_ticks_usec()*0.000001
		_state.rpc_id(opponent, data)

@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _state(data: Dictionary) -> void:
	if role == "guest":
		state_received.emit(data)

func reset_round(arena: int) -> void:
	if role == "host" and opponent:
		_reset.rpc_id(opponent, arena)

@rpc("authority", "call_remote", "reliable")
func _reset(arena: int) -> void:
	if role == "guest":
		round_reset.emit(clampi(arena, 0, 2))

func address_list() -> PackedStringArray:
	var out: PackedStringArray = []
	for address in IP.get_local_addresses():
		if preload("res://scripts/pairing.gd").is_lan_ip(address):
			out.append(address)
	return out

func addresses() -> String:
	var out := address_list()
	return " / ".join(out) if not out.is_empty() else "尚未取得區網 IP，請先連上 Wi-Fi／開啟熱點"
