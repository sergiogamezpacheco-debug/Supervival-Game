extends Node
## Fotos de los asaltos al refugio: casa con valla de pinchos y puesto de vigía, aviso, coche blindado embistiendo,
## Chatarreros rompiendo paredes, pared rota, asalto de noche, ventana del vigía y Construir → Reparar.
##   xvfb-run ... res://tools/asalto_shots.tscn -- <dir>

var out := "/tmp"
var w: Node3D
var base: Node3D


func _shot(path: String) -> void:
	for i in 14:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("foto ", path)


func _cam(from: Vector3, at: Vector3, fov := 50.0) -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = fov
	cam.far = 500
	add_child(cam)
	cam.global_position = from
	cam.look_at(at, Vector3.UP)
	cam.make_current()
	return cam


## Casa de 3x3 casillas (x e z de -2 a 4) con puerta al sur, valla de pinchos delante y torre de vigía.
func _house() -> Node3D:
	var cells: Array = []
	for i in range(-1, 2):
		for j in range(-1, 2):
			cells.append(Vector2i(i, j))
	for c in cells:
		base._spawn_structure("cimiento", 1, base.ckey(c))
	for c in cells:
		for sd in 4:
			var e: Vector3i = base.edge_of(c, sd)
			var ec: Array = base.edge_cells(e)
			var other: Vector2i = ec[0] if ec[1] == c else ec[1]
			if other in cells or base.edges.has(base.ekey(e)):
				continue
			var door: bool = c == Vector2i(0, 1) and sd == 2
			base._spawn_structure("puerta" if door else "pared", 1 if not door else 0, base.ekey(e))
	for i in range(-2, 4):   # valla de pinchos delante de la puerta, a dos casillas
		base._spawn_structure("valla_pinchos", 0 if i % 2 == 0 else 1, base.ekey(base.edge_of(Vector2i(i, 4), 0)))
	var st: Node3D = base._spawn_station("puesto_vigia", 1, base.ckey(Vector2i(3, 3)), 0)
	st.fuel = 24.0
	base._spawn_station("banco_trabajo", 1, base.ckey(Vector2i(-1, -1)), 0)
	base._spawn_station("hoguera", 1, base.ckey(Vector2i(-3, 2)), 0)
	return st


func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	out = args[0] if args.size() > 0 else "/tmp"
	GS.save_path = "user://asalto_shots.json"
	GS.testing = true
	GS.test_events = true
	GS.forced_hour = 12.0
	GS.forced_rain = 0
	get_window().size = Vector2i(1280, 720)
	GS.new_game()
	GS.invulnerable = 9999.0
	GS.missions = {"asedio_chatarreros": {"state": "done", "t": GS.now()}}
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.current_map = "refugio"
	w = load("res://scenes/main.tscn").instantiate()
	add_child(w)
	for i in 10:
		await get_tree().process_frame
	for c in get_tree().get_nodes_in_group("creature"):
		c.global_position = Vector3(42, 0, 42)
		c.home = c.global_position
	base = w.base
	var tower := _house()
	w.player.global_position = Vector3(1, 0.2, 1)
	w.player.reset_physics_interpolation()
	# 1: la casa preparada
	w.hud.visible = false
	var cam := _cam(Vector3(12, 11, 20), Vector3(1, 1, 3), 50)
	await _shot("%s/1_refugio_defensas.png" % out)
	cam.queue_free()
	w.camera.make_current()
	w.hud.visible = true
	# 2: aviso y cuenta atrás
	w.start_raid(0)
	w._raid["dir"] = 0.0   # para las fotos, por el sur (la puerta y los pinchos)
	w._raid["far"] = 40.0
	await _shot("%s/2_aviso_asalto.png" % out)
	# 3: el coche embiste la pared oeste
	w._update_raid(30.0)
	w._update_raid(1.0)
	var car: Node3D = get_tree().get_nodes_in_group("vehicle")[0]
	car.global_position = Vector3(-10.0, 0, 1.0)
	car.goal = Vector3(1.0, 0, 1.0)
	car._visual.rotation.y = -PI / 2.0
	car.reset_physics_interpolation()
	var west: Node3D = base.edges.get(base.ekey(base.edge_of(Vector2i(-1, 0), 3)))
	for i in 240:
		await get_tree().physics_frame
		if west.hp < west.max_hp() and car._ram_back > 0.0:
			break
	for i in 4:
		await get_tree().physics_frame
	w.hud.visible = false
	cam = _cam(Vector3(-9, 6, 10), Vector3(-4, 1, 1), 50)
	await _shot("%s/3_coche_embiste.png" % out)
	# 4: los Chatarreros contra la valla y las paredes
	for c in get_tree().get_nodes_in_group("creature"):
		if c.get_meta("event", "") == "raid" and not c.is_in_group("vehicle"):
			c.hp = 9999.0
	for k in 3:
		var r: Node3D = w._spawn_event_zombie(["chatarrero", "chatarrero_escopeta", "chatarrero"][k], Vector3(-1.0 + k * 2.0, 0, 13.0), "raid")
		r.aware = true
		r._called = 90.0
		r.hp = 9999.0
	for i in 260:
		await get_tree().physics_frame
	cam.global_position = Vector3(8, 6, 17)
	cam.look_at(Vector3(0, 1, 7), Vector3.UP)
	await _shot("%s/4_chatarreros_valla.png" % out)
	# 5: pared rota
	if is_instance_valid(west):
		west.take_hit(99999.0)
	car.take_damage(99999.0)
	for i in 30:
		await get_tree().physics_frame
	cam.global_position = Vector3(-8, 4.5, 5)
	cam.look_at(Vector3(-2, 1, 1), Vector3.UP)
	await _shot("%s/5_pared_rota.png" % out)
	cam.queue_free()
	w.camera.make_current()
	w.hud.visible = true
	for c in get_tree().get_nodes_in_group("creature"):
		if c.get_meta("event", "") == "raid":
			c.take_damage(999999.0)
	for i in 3:
		await get_tree().process_frame
	w._raid = {}
	# 6: ventana del puesto de vigía
	w.hud.open_station(tower)
	await _shot("%s/6_puesto_vigia.png" % out)
	w.hud.close_panels()
	# 7: Construir → Reparar
	base.edges.values()[2].take_hit(180.0)
	w.hud._toggle(w.hud._build_panel)
	await _shot("%s/7_menu_construir.png" % out)
	w.hud.close_panels()
	var dmg: Node3D = base.edges.get(base.ekey(base.edge_of(Vector2i(0, -1), 0)))
	dmg.take_hit(220.0)
	w.player.global_position = Vector3(1, 0.2, -0.2)
	w.player.rotation.y = 0.0
	if w.player.has_method("face_to"):
		w.player.face_to(Vector3(1, 0, -3))
	w.player.reset_physics_interpolation()
	w._pick_build("repair", "") if w.has_method("_pick_build") else w.hud._pick_build("repair", "")
	await _shot("%s/8_reparar.png" % out)
	w.exit_build()
	# 9: asalto de noche
	GS.forced_hour = 23.0
	w.start_raid(1)
	w._raid["dir"] = 0.0
	w._raid["far"] = 40.0
	w._update_raid(30.0)
	w._update_raid(1.0)
	w._update_raid(36.0)
	for c in get_tree().get_nodes_in_group("creature"):
		if c.get_meta("event", "") == "raid":
			c.hp = 9999.0
			if not c.is_in_group("vehicle"):
				c.global_position = Vector3(randf_range(-8, 8), 0, randf_range(12, 20))
	var car2: Array = get_tree().get_nodes_in_group("vehicle")
	if not car2.is_empty():
		car2[0].global_position = Vector3(1.0, 0, 16.0)
		car2[0].goal = Vector3(1.0, 0, 1.0)
		car2[0]._visual.rotation.y = 0.0
		car2[0].reset_physics_interpolation()
	for i in 100:
		await get_tree().physics_frame
	w.player.global_position = Vector3(1, 0.2, 3)
	w.player.reset_physics_interpolation()
	await _shot("%s/9_asalto_noche.png" % out)
	get_tree().quit()
