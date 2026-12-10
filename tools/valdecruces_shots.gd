extends Node
## Fotos de Valdecruces: el pueblo desde arriba, la plaza con la horda, la iglesia, una barricada, perros y ratas
## de cerca y el tren en el apeadero.
##   xvfb-run ... res://tools/valdecruces_shots.tscn -- <dir>

var out := "/tmp"
var w: Node3D


func _shot(path: String) -> void:
	for i in 14:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("foto ", path)


func _zone(id: String) -> void:
	if w:
		w.queue_free()
		for i in 3:
			await get_tree().process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.current_map = id
	w = load("res://scenes/main.tscn").instantiate()
	add_child(w)
	for i in 10:
		await get_tree().process_frame
	for i in 3:
		await get_tree().physics_frame   # que se vistan (llagas, púas)
	for c in get_tree().get_nodes_in_group("creature"):
		c.set_physics_process(false)
		if c._model is CharacterModel:
			Infected.dress(c._model)


func _put(p: Vector3) -> void:
	w.player.global_position = p
	w.player.reset_physics_interpolation()
	w.camera.global_position = p + w.CAM_OFF * w.zoom()


func _air(from: Vector3, to: Vector3, path: String) -> void:
	w.hud.visible = false
	var cam := Camera3D.new()
	cam.fov = 50
	cam.far = 400
	add_child(cam)
	cam.global_position = from
	cam.look_at(to, Vector3.UP)
	cam.make_current()
	await _shot(path)
	cam.queue_free()
	w.camera.make_current()
	w.hud.visible = true


func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	out = args[0] if args.size() > 0 else "/tmp"
	GS.save_path = "user://valdecruces_shots.json"
	GS.testing = true
	GS.forced_hour = 12.0
	GS.forced_rain = 0
	get_window().size = Vector2i(1280, 720)
	GS.new_game()
	GS.invulnerable = 99999.0
	GS.map_pieces = 3
	GS.rail = {"stage": 4, "fuel": 20, "at": "valdecruces"}
	await _zone("valdecruces")
	# la horda se junta en la plaza para la foto
	var k := 0
	for c in get_tree().get_nodes_in_group("horde"):
		c.global_position = Vector3(-6 + (k % 6) * 2.2, 0, 3 + (k / 6) * 2.0)
		k += 1
	await _air(Vector3(0, 70, 78), Vector3(0, 0, -2), "%s/1_valdecruces.png" % out)
	_put(Vector3(2, 0, 14))
	await _shot("%s/2_plaza_horda.png" % out)
	await _air(Vector3(8, 9, 40), Vector3(-12, 3, 28), "%s/3_iglesia.png" % out)
	await _air(Vector3(50, 7, 10), Vector3(56, 1, 0), "%s/4_barricada.png" % out)
	var dogs := get_tree().get_nodes_in_group("creature").filter(func(c): return c.kind == "perro_salvaje")
	if not dogs.is_empty():
		var dp: Vector3 = dogs[0].global_position
		await _air(dp + Vector3(1.5, 1.6, 2.5), dp + Vector3(0, 0.5, 0), "%s/5_perros.png" % out)
	var rats := get_tree().get_nodes_in_group("creature").filter(func(c): return c.kind == "rata")
	if not rats.is_empty():
		var rp: Vector3 = rats[0].global_position
		await _air(rp + Vector3(0.6, 0.8, 1.2), rp + Vector3(0, 0.1, 0), "%s/6_ratas.png" % out)
	await _air(Vector3(22, 7, -38), Vector3(6, 2, -52), "%s/7_apeadero.png" % out)
	_put(Vector3(-28, 0, -3))
	await _shot("%s/8_farmacia.png" % out)
	get_tree().quit()
