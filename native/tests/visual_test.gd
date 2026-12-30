extends SceneTree

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.submit_launch(36.0)
	for i in range(120):
		await process_frame
	await RenderingServer.frame_post_draw
	var path: String = OS.get_environment("SPINNING_SCREENSHOT")
	if not path.is_empty():
		root.get_texture().get_image().save_png(path)
	print("Native scene, input launch and rendering: OK")
	quit()
