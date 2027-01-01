extends SceneTree
const Main = preload("res://scripts/main.gd")

func _initialize() -> void:
	call_deferred("render")

func render() -> void:
	var directory: String = OS.get_environment("SPINNING_STORE_SCREENSHOTS")
	if directory.is_empty():
		push_error("Set SPINNING_STORE_SCREENSHOTS to an existing absolute directory")
		quit(1)
		return
	for device in [{"name":"iphone","size":Vector2i(1179,2556)},{"name":"ipad","size":Vector2i(2064,2752)}]:
		var dimensions: Vector2i = device.size
		var outer := SubViewport.new()
		outer.size = dimensions
		outer.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(outer)
		var inner := SubViewport.new()
		var scale: float = minf(dimensions.x/540.0,dimensions.y/960.0)
		inner.size = Vector2i(roundi(540*scale),roundi(960*scale))
		inner.size_2d_override = Vector2i(540,960)
		inner.size_2d_override_stretch = true
		inner.own_world_3d = true
		inner.msaa_3d = Viewport.MSAA_4X
		inner.gui_embed_subwindows = true
		inner.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(inner)
		var background := ColorRect.new()
		background.size = Vector2(dimensions)
		background.color = Color.BLACK
		outer.add_child(background)
		var picture := TextureRect.new()
		picture.position = (Vector2(dimensions)-Vector2(inner.size))*0.5
		picture.size = Vector2(inner.size)
		picture.texture = inner.get_texture()
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		outer.add_child(picture)
		var game = Main.new()
		inner.add_child(game)
		await process_frame
		game.set_process(false)
		game.set_physics_process(false)
		for shot in range(3):
			game.arena = 1 if shot==1 else 0
			game.build_bowl()
			game.reset_match(false)
			game.kind = 2 if shot==1 else 1
			game.kind_button.text = "陀螺："+Main.Battle.TYPES[game.kind].name
			if shot<2:
				game.battle.launch([36.0,-32.0],[game.kind,0 if shot==1 else 2])
				game.battle.rng.seed = 47
				game.submitted = true
				game.message.text = "發射！"
				for frame in range(60):
					game.battle.step(1.0/60.0)
					game._process(1.0/60.0)
			else:
				game._process(0.0)
				game.open_lobby()
			game.camera_shake = 0.0
			game.camera.h_offset = 0.0
			game.camera.v_offset = 0.0
			for frame in range(6):await process_frame
			await RenderingServer.frame_post_draw
			var image := outer.get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			var path: String = directory+"/"+device.name+"-"+str(shot+1)+".png"
			var result := image.save_png(path)
			print("Native gameplay render %s: %dx%d RGB; result %d" % [path,image.get_width(),image.get_height(),result])
			if result!=OK:
				quit(1)
				return
			if shot==2:game.lobby.hide()
		outer.queue_free()
		inner.queue_free()
		await process_frame
	quit()
