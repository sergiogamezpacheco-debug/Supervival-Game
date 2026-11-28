extends Node
## Partida larga simulada (andar, recoger, abrir ventanas) para ver si algo crece con el tiempo.
## godot --headless --fixed-fps 60 res://tools/soak.tscn -- <mapa> <minutos>

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var map_id: String = args[0] if args.size() > 0 else "refugio"
	var minutes := float(args[1]) if args.size() > 1 else 10.0
	GS.testing = true
	GS.hitch_ms = 120
	GS.forced_rain = 0
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.current_map = map_id
	var world: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(world)
	await get_tree().process_frame
	var hud = world.hud
	var frames := int(minutes * 3600)
	var t0 := Time.get_ticks_msec()
	var worst := 0
	var last := Time.get_ticks_msec()
	for f in frames:
		var ang := f / 240.0
		hud.joystick.value = Vector2(cos(ang), sin(ang)) * (1.0 if (f / 600) % 3 != 2 else 0.0)
		hud.action_button.held = (f / 120) % 2 == 0
		if f % 1800 == 900:
			hud.craft_btn.pressed.emit()
			await get_tree().process_frame
			var cp = hud._craft_panel
			for i in mini(cp.entries.size() if "entries" in cp else 0, 8):
				cp._show(i)
				await get_tree().process_frame
			hud.close_panels()
		if f % 1800 == 1300:
			hud.inv_btn.pressed.emit()
			for i in 20: await get_tree().process_frame
			hud.close_panels()
		await get_tree().physics_frame
		var now := Time.get_ticks_msec()
		worst = maxi(worst, now - last)
		last = now
		if f % 900 == 0:
			print("  vídeo %.1f MB  texturas %.1f MB  buffers %.1f MB  objetos dibujados %d  llamadas %d" % [
				Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
				Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
				Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0,
				Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
		if f % 3600 == 0:
			print("min %d  nodos %d  objetos %d  recursos %d  mem %.1f MB  peor fotograma %d ms  pos %s  criaturas %d" % [f / 3600,
				Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT),
				Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
				worst, world.player.global_position.round(), get_tree().get_nodes_in_group("creature").size()])
			worst = 0
	print("fin en %d s reales" % ((Time.get_ticks_msec() - t0) / 1000))
	get_tree().quit()
