extends SceneTree

func _initialize() -> void:
	call_deferred("check_fonts")

func check_fonts() -> void:
	var font: FontFile = load("res://fonts/NotoSansTC-Regular.otf")
	# Reproduce a device with no usable system fallback: every glyph must be bundled.
	font.allow_system_fallback = false
	var checked: Dictionary = {}
	for path in ["res://scripts/main.gd", "res://scripts/battle.gd", "res://scripts/lan.gd", "res://scripts/pairing_ui.gd", "res://scripts/qr_scanner.gd"]:
		for ch in FileAccess.get_file_as_string(path):
			var code: int = ch.unicode_at(0)
			if code >= 0x3000 and not checked.has(code):
				checked[code] = true
				if not font.has_char(code):
					push_error("Bundled font missing glyph: "+ch)
					quit(1)
					return
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var controls: int = verify_controls(scene, font)
	scene.show_about()
	await process_frame
	controls += verify_controls(scene, font)
	print("Bundled Traditional Chinese font: %d unique characters; %d controls verified without system fallback" % [checked.size(),controls])
	quit()

func verify_controls(node: Node, expected: Font) -> int:
	var count: int = 0
	if node is Control:
		if node.get_theme_font("font") != expected:
			push_error("Control is not using bundled font: "+str(node.get_path()))
			quit(1)
		count += 1
	for child in node.get_children():
		count += verify_controls(child, expected)
	return count
