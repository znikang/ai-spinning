extends SceneTree
func _initialize() -> void:
	call_deferred("capture")
func capture() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.pairing_ui.open_host()
	for i in range(15): await process_frame
	await RenderingServer.frame_post_draw
	var output := OS.get_environment("SPINNING_QR_SCREENSHOT")
	if not output.is_empty(): root.get_texture().get_image().save_png(output)
	scene.pairing_ui.close_room()
	scene.lan.close()
	print("QR room dialog and scene: OK")
	quit()
