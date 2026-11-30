extends Node3D
## Capturas del caballo (cuatro capas, de lado y de frente, al paso y al galope) y del jinete.
##   xvfb-run ... res://tools/horse_shots.tscn -- <carpeta>

func _ready() -> void:
	var out := "/tmp/caballo"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	get_window().size = Vector2i(1280, 720)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("8fa87a")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.7)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	var cam := Camera3D.new()
	add_child(cam)
	if args.size() > 1 and args[1] == "icono":
		# cabeza del caballo para el círculo del HUD (fondo transparente; luego recortar.py --contorno)
		get_viewport().transparent_bg = true
		env.environment.background_mode = Environment.BG_CLEAR_COLOR
		var hh := HorseModel.new(0, false)
		add_child(hh)
		cam.fov = 24
		cam.position = Vector3(2.3, 2.0, -1.9)
		cam.look_at(Vector3(0, 1.76, -1.3))
		get_window().size = Vector2i(512, 512)
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/caballo.png" % out)
		get_tree().quit()
		return
	var horses: Array = []
	for i in 4:
		var h := HorseModel.new(i, i != 3)
		h.position = Vector3(-4.5 + i * 3.0, 0, 0)
		h.rotation.y = 0.5 if i > 0 else 0.0
		add_child(h)
		horses.append(h)
	# jinete sobre el primero
	var rider := CharacterModel.new({"sex": "m", "skin": 1, "hair": 1}, {}, {"torso": "chaqueta_piel", "piernas": "pantalon_cargo", "pies": "botas"})
	horses[0].add_child(rider)
	await get_tree().process_frame
	rider.position.y = HorseModel.BACK_H - rider.hip_height() + 0.08
	rider.animate_ride(0.0)
	var h0: Vector3 = horses[0].position
	for view in [["jinete", h0 + Vector3(3.6, 2.2, -2.2), h0 + Vector3(0, 1.3, 0)], ["lado", h0 + Vector3(-4.2, 1.5, 0.3), h0 + Vector3(0, 1.1, 0)],
			["fila", Vector3(0, 3.2, -11), Vector3(0, 1.0, 0)], ["arriba", Vector3(0, 9, 7), Vector3(0, 0.5, 0)]]:
		cam.position = view[1]
		cam.look_at(view[2])
		for k in [["quieto", 0.0, 0.0], ["paso", 1.0, 0.0], ["galope", 1.0, 1.0]]:
			for h in horses:
				h.animate(1.3, k[1], k[2])
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, view[0], k[0]])
	get_tree().quit()
