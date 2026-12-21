extends Node
## Lámina de los infectados (todos los tipos) y los Chatarreros, junto al superviviente, de frente, de espaldas y de cerca.
##   xvfb-run godot --audio-driver Dummy --rendering-driver opengl3 res://tools/infectados_shots.tscn -- <dir> [tipo…]
## Con `mundo` en vez de los tipos: una horda alrededor del jugador en el bosque, de día y de noche, con la cámara del juego.

var out := "/tmp/infectados"
var vp: SubViewport
var cam: Camera3D
var stage: Node3D


func _ready() -> void:
	GS.testing = true
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	if args.size() > 1 and args[1] == "mundo":
		await _world()
		get_tree().quit()
		return
	CharacterModel.use_disk = false
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("59605a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9cfd6")
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	for d in [[Vector3(-38, 150, 0), 1.35], [Vector3(-20, -60, 0), 0.35]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = d[0]
		l.light_energy = d[1]
		vp.add_child(l)
	cam = Camera3D.new()
	vp.add_child(cam)
	stage = Node3D.new()
	vp.add_child(stage)
	await _sheet(args)
	get_tree().quit()


func _sheet(args: PackedStringArray) -> void:
	if args.size() > 1:
		for k in args.slice(1):
			_clear()
			await _add(k, 0.0, 0.35)
			var h := _tall(k)
			await _shot("cerca_%s" % k, Vector2i(620, 860), Vector3(0, h * 0.62, -h * 1.75), Vector3(0, h * 0.5, 0))
			await _shot("cara_%s" % k, Vector2i(620, 620), Vector3(0, h * 0.86, -h * 0.72), Vector3(0, h * 0.8, 0))
	else:
		var rows := [["infectado", "corredora", "minero", "soldado", "gritona", "acechador"],
			["purulento", "blindado", "ahogado", "mutante", "acorazado"],
			["yo", "capataz", "sargento", "capitan_ahogado", "mutante_alfa", "coloso"],
			["yo", "chatarrero", "chatarrera", "jefe_chatarrero"]]
		for r in rows.size():
			for view in 2:
				_clear()
				var n: int = rows[r].size()
				var gap := 1.75 if r == 2 else 1.3
				for i in n:
					await _add(rows[r][i], ((n - 1) / 2.0 - i) * gap, 0.3 if view == 0 else PI + 0.5)
				var wide := n * gap
				await _shot("fila%d_%s" % [r + 1, ["frente", "espalda"][view]], Vector2i(1500, 720 if r != 2 else 620), Vector3(0, 1.5, -wide * 1.12 - 1.0), Vector3(0, 0.95 if r != 2 else 1.35, 0), 24.0 if r != 2 else 26.0)


func _tall(k: String) -> float:
	return Infected.top(k) if Infected.has(k) else 1.8


func _clear() -> void:
	for c in stage.get_children():
		stage.remove_child(c)
		c.queue_free()


func _add(k: String, x: float, ry: float) -> void:
	var c: CharacterModel
	if Infected.has(k):
		c = Infected.build(k)
	elif Npc.LOOKS.has(k):
		c = Npc.make_model(k)
	else:
		c = CharacterModel.new({"sex": "m", "hair": 4}, {}, {"torso": "camiseta", "piernas": "pantalon_cargo", "pies": "botas"})
	c.position.x = x
	c.rotation.y = ry
	stage.add_child(c)
	await get_tree().process_frame
	if Infected.has(k):
		Infected.pose(c, 0.9, 0.6, 0.0, 1.0 if k == "gritona" else 0.0, 0.8)
	else:
		c.animate_walk(0.0, 0.0)
		c.animate_idle(0.5, 1.0)


func _shot(file: String, size: Vector2i, eye: Vector3, target: Vector3, fov := 30.0) -> void:
	vp.size = size
	cam.fov = fov
	cam.position = eye
	cam.look_at(target, Vector3.UP)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png("%s/%s.png" % [out, file])


func _world() -> void:
	GS.save_path = "user://infectados_save.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.forced_rain = 0
	GS.forced_hour = 12.0
	get_window().size = Vector2i(1280, 720)
	GS.new_game()
	GS.created = true
	GS.current_map = "bosque"
	GS.outfit = {"torso": "chaqueta_piel", "piernas": "pantalon_cargo", "pies": "botas"}
	var w: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(w)
	for i in 10:
		await get_tree().process_frame
	for c in get_tree().get_nodes_in_group("creature"):
		c.process_mode = Node.PROCESS_MODE_DISABLED
		c.visible = false
	var p: Node3D = w.player
	var ring := ["infectado", "corredora", "infectado", "soldado", "gritona", "minero", "mutante", "coloso", "acechador", "purulento", "chatarrero", "chatarrero_tirador"]
	for i in ring.size():
		var z: Node3D = w.CreatureScript.new()
		z.setup(ring[i])
		var a := TAU * i / ring.size()
		z.home = p.global_position + Vector3(cos(a) * 4.6, 0, sin(a) * 2.9 - 0.3)
		z.position = z.home
		w.add_child(z)
		z.process_mode = Node.PROCESS_MODE_DISABLED
		await get_tree().process_frame
		z._face(p.global_position - z.position)
		if Infected.has(ring[i]):
			Infected.pose(z._model, i * 0.9, 0.7, 0.0, 0.0, i * 0.7)
			z._model._sync_pose()   # parado (sin _process): copiar la pose a mano
	for i in 4:
		await get_tree().physics_frame
	get_tree().call_group("creature", "reset_physics_interpolation")
	for d in [["dia", 12.0], ["noche", 0.5]]:
		GS.forced_hour = d[1]
		for i in 40:
			for c in get_tree().get_nodes_in_group("creature"):   # los que llegan solos (de noche) no pintan nada aquí
				if c.process_mode != Node.PROCESS_MODE_DISABLED:
					c.queue_free()
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/mundo_%s.png" % [out, d[0]])
