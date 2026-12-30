extends SceneTree
const Pairing = preload("res://scripts/pairing.gd")
var failures: int = 0

func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)

func _initialize() -> void:
	for address in ["192.168.1.20","10.0.0.2","172.20.10.1"]:
		var text := Pairing.room_code(address)
		check(Pairing.parse_room(text).get("ip")==address,"Room QR round-trip")
	for text in ["https://example.com/","aispinning://join?v=2&ip=192.168.1.20&port=28741","aispinning://join?v=1&ip=8.8.8.8&port=28741","aispinning://join?v=1&ip=127.0.0.1&port=28741","aispinning://join?v=1&ip=192.168.1.20&port=80","aispinning://join?v=1&ip=192.168.1.20&port=28741&ip=10.0.0.2","aispinning://join?v=1&ip=192.168.1.20&port=28741&extra=1","WIFI:T:WPA;S:test;P:password;;"]:
		check(Pairing.parse_room(text).is_empty(),"Reject unrelated or invalid room code")
	for address in ["0.0.0.0","192.168.1.999","172.32.0.1","::1","8.8.8.8"]:
		check(Pairing.room_code(address).is_empty(),"Reject non-LAN address")
	check(Pairing.wifi_code('Wi;Fi:家','a\\b,c"d')=='WIFI:T:WPA;S:Wi\\;Fi\\:家;P:a\\\\b\\,c\\"d;;',"Wi-Fi reserved characters escaped")
	check(Pairing.wifi_code('wifi','password','sae').begins_with('WIFI:T:SAE;'),"WPA3 QR security")
	var directory := OS.get_environment("SPINNING_QR_FIXTURES")
	if not directory.is_empty():
		DirAccess.make_dir_recursive_absolute(directory)
		var codes := {"room":Pairing.room_code("192.168.1.20"),"wifi":Pairing.wifi_code('Wi;Fi:家','a\\b,c"d'),"wifi-sae":Pairing.wifi_code('AndroidShare','test-password','sae')}
		for key in codes:
			var image := Pairing.qr_image(codes[key])
			check(image!=null and not image.is_empty(),"QR image generated")
			image.save_png(directory+"/"+key+".png")
			var file := FileAccess.open(directory+"/"+key+".txt",FileAccess.WRITE)
			file.store_string(codes[key])
	print("Pairing payload validation, Wi-Fi escaping and QR images: %d failures" % failures)
	quit(1 if failures else 0)
