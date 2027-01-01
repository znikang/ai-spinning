extends SceneTree
const Main = preload("res://scripts/main.gd")
var size := Vector2i(3840,1646)

func _initialize() -> void:
	if OS.get_environment("SPINNING_STORE_VARIANT")=="search":size = Vector2i(3840,2560)
	call_deferred("render")

func render() -> void:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var game = Main.new()
	viewport.add_child(game)
	await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.set_process_unhandled_input(false)
	for child in game.get_children():
		if child is CanvasLayer:child.visible = false
	game.make_top(0,1)
	game.make_top(1,2)
	for i in range(2):
		var model: Node3D = game.top_models[i]
		model.scale = Vector3.ONE*1.48
		model.position = Vector3(-0.38 if i==0 else 0.38,0.12,-0.10)
		model.rotation = Vector3(0.10 if i==0 else -0.05,-0.7 if i==0 else 0.6,-0.18 if i==0 else 0.18)
	var camera: Camera3D = game.camera
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = 4.8
	var focus := Vector3(0,0.60,0)
	camera.position = focus+Vector3(0,3.4,4.2)
	camera.look_at(focus)
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	# Thin accent orbits remain secondary to the original game models.
	for i in range(2):
		var mat: StandardMaterial3D = game.material(Color("f5b84d") if i==0 else Color("58cce3"),0.5)
		var path := SurfaceTool.new()
		path.begin(Mesh.PRIMITIVE_TRIANGLES)
		var center := Vector3(-0.38 if i==0 else 0.38,0.17,-0.1)
		for n in range(60):
			var a0: float = n/60.0*PI*1.5+(0.4 if i==0 else 3.4)
			var a1: float = (n+1)/60.0*PI*1.5+(0.4 if i==0 else 3.4)
			var vertices := [center+Vector3(cos(a0)*0.52,0,sin(a0)*0.52),center+Vector3(cos(a1)*0.52,0,sin(a1)*0.52),center+Vector3(cos(a0)*0.53,0,sin(a0)*0.53),center+Vector3(cos(a1)*0.53,0,sin(a1)*0.53)]
			for index in [0,1,2,1,3,2]:path.add_vertex(vertices[index])
		path.generate_normals()
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		game.mesh(game,path.commit(),mat)
	var layer := CanvasLayer.new()
	viewport.add_child(layer)
	var title := Label.new()
	title.text = "陀螺對撞戰"
	title.position = Vector2(1197,500+(size.y-1646)*0.5)
	title.size = Vector2(1446,150)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font",load("res://fonts/NotoSansTC-Regular.otf"))
	title.add_theme_font_size_override("font_size",126)
	title.add_theme_color_override("font_color",Color("f0f3f8"))
	title.add_theme_color_override("font_shadow_color",Color("050a12"))
	title.add_theme_constant_override("shadow_offset_y",5)
	layer.add_child(title)
	for frame in range(8):await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	var output: String = OS.get_environment("SPINNING_STORE_HEADER")
	if output.is_empty():
		push_error("Set SPINNING_STORE_HEADER to an absolute PNG output path")
		quit(1)
		return
	var error := image.save_png(output)
	print("App Store header: %dx%d, RGB PNG; result %d" % [image.get_width(),image.get_height(),error])
	quit(0 if error==OK else 1)
