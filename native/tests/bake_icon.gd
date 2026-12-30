extends SceneTree
func _initialize() -> void:
	var image := Image.new()
	var error := image.load_svg_from_string(FileAccess.get_file_as_string("res://icon.svg"))
	if error != OK:
		quit(1)
		return
	image.convert(Image.FORMAT_RGB8)
	image.save_png("res://icon.png")
	quit()
