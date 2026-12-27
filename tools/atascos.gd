extends Node
## Busca infectados atascados en el motín del penal: suelta oleadas con el jugador en varios sitios y apunta los que
## llevan 10 s sin avanzar lejos de él.  godot --headless --fixed-fps 60 res://tools/atascos.tscn -- [segundos por sitio]
const SPOTS := {
	"patio": Vector3(0, 0, 8),
	"pabellon_abajo": Vector3(-5, 0, -3),
	"pabellon_arriba": Vector3(-5, 2.8, -2),
	"armeria": Vector3(0, 0, -20),
	"despacho": Vector3(20, 0, 6),
	"almacen": Vector3(-20, 0, 6),
}

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var secs := float(args[0]) if args.size() > 0 else 60.0
	GS.testing = true
	GS.forced_hour = 12.0
	GS.forced_rain = 0
	GS.save_path = "user://atascos.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.dev_prison_solo = true
	GS.current_map = "penal"
	var w: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(w)
	for i in 10:
		await get_tree().process_frame
	var pr = w.prison
	var total := 0
	var t0 := Time.get_ticks_msec()
	for name in SPOTS:
		if OS.get_environment("SITIO") != "" and OS.get_environment("SITIO") != name:
			continue
		var at: Vector3 = SPOTS[name]
		var spot: Vector3 = at
		w.player.global_position = spot
		w.player.floor_y = spot.y
		w.player.reset_physics_interpolation()
		for c in pr.enemies.duplicate():
			if is_instance_valid(c):
				c.queue_free()
		pr.enemies.clear()
		await get_tree().physics_frame
		pr.queue.clear()
		pr.phase = "wave"
		pr.wave = 2
		for k in 30:
			pr._spawn("infectado" if k % 3 else "acechador", false)
		var hist := {}
		var frames := int(secs * 60)
		for f in frames:
			GS.health = 100.0
			w.player.global_position = spot
			w.player.velocity = Vector3.ZERO
			if f % 300 == 0:
				for c in pr.enemies.filter(func(e): return is_instance_valid(e)):
					if c.hp > 0.0:
						var id: int = c.get_instance_id()
						if not hist.has(id):
							hist[id] = []
						hist[id].append(c.global_position)
			await get_tree().physics_frame
		var stuck := []
		for c in pr.enemies.filter(func(e): return is_instance_valid(e)):
			if c.hp <= 0.0:
				continue
			var h: Array = hist.get(c.get_instance_id(), [])
			if h.size() < 3:
				continue
			var moved: float = Vector2(h[-1].x - h[-3].x, h[-1].z - h[-3].z).length()
			var far: float = Vector2(c.global_position.x - spot.x, c.global_position.z - spot.z).length()
			if moved < 1.0 and far > 4.5:
				var near := []
				var sp := PhysicsShapeQueryParameters3D.new()
				var sph := SphereShape3D.new()
				sph.radius = 1.0
				sp.shape = sph
				sp.transform = Transform3D(Basis(), c.global_position + Vector3(0, 0.6, 0))
				sp.exclude = [c.get_rid()]
				for r in c.get_world_3d().direct_space_state.intersect_shape(sp, 6):
					var o: Node = r["collider"]
					if o is CharacterBody3D:
						continue
					var extra := ""
					if o.get_script():
						extra = " " + str(o.get("style"))
					near.append(o.name + ("<" + o.get_parent().name + ">" if o.get_parent() else "") + " @(%.1f,%.1f)%s" % [o.global_position.x, o.global_position.z, extra])
				stuck.append("\n   (%.1f, %.1f, %.1f) a %.0f m %s v=%s rv=%s sm=%s tgt=%s aware=%s called=%.0f lost=%.1f wall=%s wp=%s steer=%.2f follow=%.1f climb=%.1f cerca=%s" % [c.global_position.x, c.global_position.y,
					c.global_position.z, far, c.kind, str(c.velocity), str(c.get_real_velocity()), str(c._special_move), str(c._target.name) if c._target and is_instance_valid(c._target) else "-", str(c.aware), c._called, c._lost, str(c._wall.name) if c._wall and is_instance_valid(c._wall) else "-", str(c._nav_wp), c._steer_ang, c._follow_t, c._climb, str(near)])
		var watch: Array = pr.enemies.filter(func(e): return is_instance_valid(e) and e.hp > 0.0 and hist.has(e.get_instance_id()) and (hist[e.get_instance_id()] as Array).size() >= 3 \
			and Vector2(hist[e.get_instance_id()][-1].x - hist[e.get_instance_id()][-3].x, hist[e.get_instance_id()][-1].z - hist[e.get_instance_id()][-3].z).length() < 1.0 \
			and Vector2(e.global_position.x - spot.x, e.global_position.z - spot.z).length() > 4.5)
		if not watch.is_empty() and OS.get_environment("SEGUIR") != "":
			var e = watch[int(OS.get_environment("CUAL")) if OS.get_environment("CUAL") != "" else 0] if watch.size() > (int(OS.get_environment("CUAL")) if OS.get_environment("CUAL") != "" else 0) else watch[0]
			for f in 240:
				if not is_instance_valid(e):
					break
				w.player.global_position = spot
				if f % 12 == 0:
					print("   seguir (%.2f, %.2f) wp=%s v=%s sm=%s steer=%.2f follow=%.2f lunge=%.2f" % [e.global_position.x, e.global_position.z, str(e._nav_wp), str(e.velocity), str(e._special_move), e._steer_ang, e._follow_t, e._lunge])
				await get_tree().physics_frame
		total += stuck.size()
		print("ATASCOS %s: %d de %d  %s" % [name, stuck.size(), pr.enemies.size(), str(stuck)])
	print("ATASCOS TOTAL: %d  (%.0f s de reloj)" % [total, (Time.get_ticks_msec() - t0) / 1000.0])
	get_tree().quit()
