extends SceneTree
func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	var values: Array = []
	for i in range(5000):values.append(rng.randf())
	FileAccess.open(OS.get_environment("SPINNING_RANDOM_TAPE"),FileAccess.WRITE).store_string(JSON.stringify(values))
	quit()
