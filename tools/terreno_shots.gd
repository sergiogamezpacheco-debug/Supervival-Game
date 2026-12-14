extends Node
## Propuestas de suelo por zona: foto del suelo actual y de la propuesta ("prop_<zona>" de data/terrains.json),
## con la cámara del juego, una al lado de otra.
##   xvfb-run ... res://tools/terreno_shots.tscn -- <dir> [zona ...]

func _shot() -> Image:
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


func _view(w: Node3D, id: String) -> Image:
	for c in get_tree().get_nodes_in_group("creature"):
		c.process_mode = Node.PROCESS_MODE_DISABLED
	w.hud.visible = false
	var sp: Array = DB.maps[id].get("spawn", [0, 44])
	var spv := Vector3(float(sp[0]), 0, float(sp[1]))
	var inward := -spv.normalized() if spv.length() > 1.0 else Vector3(0, 0, -1)
	var target := spv + inward * 14.0
	var cam := Camera3D.new()
	cam.fov = 50
	cam.far = 160
	w.add_child(cam)
	cam.global_position = target + Vector3(0, 13.0, 8.5) * 1.15
	cam.look_at(target, Vector3.UP)
	cam.make_current()
	return await _shot()


func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	var out: String = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var zones: Array = args.slice(1)
	if zones.is_empty():
		for k in DB.terrains:
			if str(k).begins_with("prop_"):
				zones.append(str(k).substr(5))
	GS.save_path = "user://terreno_shots.json"
	GS.testing = true
	GS.forced_hour = 12.0
	GS.forced_rain = 0
	get_window().size = Vector2i(1280, 720)
	for id in zones:
		var imgs: Array = []
		for variant in [false, true]:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
			GS.new_game()
			GS.current_map = id
			if variant:
				DB.maps[id]["terrain"] = "prop_" + id
			else:
				DB.maps[id].erase("terrain")
			var w: Node3D = load("res://scenes/main.tscn").instantiate()
			add_child(w)
			for i in 8:
				await get_tree().process_frame
			imgs.append(await _view(w, id))
			w.queue_free()
			for i in 4:
				await get_tree().process_frame
		var sheet := Image.create(1280, 360, false, Image.FORMAT_RGB8)
		for k in 2:
			var im: Image = imgs[k]
			im.convert(Image.FORMAT_RGB8)
			im.resize(640, 360)
			sheet.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(k * 640, 0))
		sheet.save_png("%s/%s.png" % [out, id])
		print("foto ", id)
	get_tree().quit(0)
