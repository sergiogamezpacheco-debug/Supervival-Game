extends Node
## Fotos de las armas a distancia: apuntar, disparar (con el montón de casquillos) y recargar.
## xvfb-run ... godot ... res://tools/gun_shots.tscn -- <dir> [arma...]
const CreatureScript := preload("res://scripts/world/creature.gd")

func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp/armas"
	var guns: Array = args.slice(1) if args.size() > 1 else ["pistola", "fusil_asalto", "arco_recurvo"]
	DirAccess.make_dir_recursive_absolute(out)
	GS.testing = true
	GS.forced_hour = 12.0
	GS.forced_rain = 0
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var world: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(world)
	for i in 5: await get_tree().process_frame
	for c in get_tree().get_nodes_in_group("creature"):
		c.queue_free()
	world.set_zoom(0.55)
	world.player.global_position = Vector3(6, 0, 8)
	world.player.reset_physics_interpolation()
	for gid in guns:
		GS.hand = GS.make_item(gid)
		GS.hand["mag"] = GS.mag_size()
		GS.add_item(str(GS.hand_data()["ammo"]), 30)
		var z := CreatureScript.new()
		z.setup("infectado")
		world.add_child(z)
		z.global_position = world.player.global_position + Vector3(0, 0, -6)
		z.data = z.data.duplicate()
		z.data["speed"] = 0.0
		z.hp = 9999.0
		for i in 20: await get_tree().physics_frame
		world.hud.action_button.held = true
		for i in 4: await get_tree().physics_frame
		await _shot("%s/%s_disparo.png" % [out, gid])
		for i in 40: await get_tree().physics_frame
		await _shot("%s/%s_apuntar.png" % [out, gid])
		world.hud.action_button.held = false
		GS.hand["mag"] = 0
		world.player.start_reload()
		for i in 30: await get_tree().physics_frame
		await _shot("%s/%s_recarga.png" % [out, gid])
		for i in 200: await get_tree().physics_frame
		z.queue_free()
		print("arma ", gid, " cargador ", GS.mag(), " montones ", get_tree().get_nodes_in_group("pile").size())
	get_tree().quit()
