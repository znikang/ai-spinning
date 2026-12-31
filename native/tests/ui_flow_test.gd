extends SceneTree
var scene: Node
var failures: int = 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, text: String) -> void:
	if not ok:
		failures += 1
		push_error(text)
func run() -> void:
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var center: Vector2 = scene.camera.unproject_position(Vector3.ZERO)
	check(scene.rpm.get_global_rect().end.y<center.y-100,"HUD leaves the arena visible")
	check(scene.reset_button.get_global_rect().position.y>center.y+120,"Primary controls leave the gesture area visible")
	check(not scene.lobby.visible,"Network settings are tucked away by default")
	scene.open_lobby()
	await process_frame
	check(scene.lobby.visible and scene.ip.is_visible_in_tree(),"Manual IP is available in the friends panel")
	scene.lobby.hide()
	scene.kind_button.pressed.emit()
	scene._process(0.0)
	check(scene.kind==1 and scene.model_kinds[0]==1,"Top choice changes the actual 3D model")
	scene.arena_button.pressed.emit()
	scene._process(0.0)
	check(scene.arena==1 and scene.battle.arena==1 and scene.pad_meshes.size()==3,"Arena selection rebuilds a playable arena")
	scene.submit_launch(36.0)
	scene._process(0.0)
	check(scene.kind_button.disabled and scene.arena_button.disabled,"Choices are locked during battle")
	scene.reset_button.pressed.emit()
	scene._process(0.0)
	check(scene.phase()=="ready" and not scene.kind_button.disabled,"Primary action prepares the next round")
	print("Redesigned UI: arena clearance, lobby, class, arena, battle and reset: %d failures" % failures)
	quit(1 if failures else 0)
