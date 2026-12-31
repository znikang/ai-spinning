extends RefCounted
const Encoder = preload("res://vendor/qrcode/qr_code.gd")
const PORT: int = 28741
const VERSION: int = 2
const PREFIX := "aispinning://join?"

static func is_lan_ip(value: String) -> bool:
	if not value.is_valid_ip_address() or ":" in value:
		return false
	var parts := value.split(".")
	if parts.size() != 4:
		return false
	return parts[0] == "10" or (parts[0] == "192" and parts[1] == "168") or (parts[0] == "172" and int(parts[1]) >= 16 and int(parts[1]) <= 31)

static func room_code(address: String) -> String:
	if not is_lan_ip(address):
		return ""
	return PREFIX+"v="+str(VERSION)+"&ip="+address+"&port="+str(PORT)

static func parse_room(text: String) -> Dictionary:
	if text.length() > 160 or not text.begins_with(PREFIX):
		return {}
	var values: Dictionary = {}
	for item in text.trim_prefix(PREFIX).split("&"):
		var pair := item.split("=",true,1)
		if pair.size() != 2 or values.has(pair[0]) or pair[0] not in ["v","ip","port"]:
			return {}
		values[pair[0]] = pair[1]
	if values.size() != 3 or values.get("v") != str(VERSION) or values.get("port") != str(PORT) or not is_lan_ip(values.get("ip","")):
		return {}
	return {"ip":values.ip,"port":PORT}

static func wifi_escape(text: String) -> String:
	var value := text.replace("\\","\\\\")
	for special in [";",",",":","\""]:
		value = value.replace(special,"\\"+special)
	return value

static func wifi_code(ssid: String, password: String, security: String = "wpa2") -> String:
	return "WIFI:T:%s;S:%s;P:%s;;" % ["SAE" if security == "sae" else "WPA",wifi_escape(ssid),wifi_escape(password)]

static func qr_image(text: String) -> Image:
	if text.is_empty() or text.to_utf8_buffer().size() > 512:
		return null
	var encoder = Encoder.new()
	encoder.error_correct_level = Encoder.ErrorCorrectionLevel.MEDIUM
	var modules: Array = encoder.get_data(text)
	encoder.free()
	var count: int = modules.size()
	var scale: int = 8
	var image := Image.create((count+8)*scale,(count+8)*scale,false,Image.FORMAT_RGB8)
	image.fill(Color.WHITE)
	for y in range(count):
		for x in range(count):
			if modules[y][x]:
				image.fill_rect(Rect2i((x+4)*scale,(y+4)*scale,scale,scale),Color.BLACK)
	return image
