extends Node
## Capturas: construir (mover, mejorar toda la casa, hormigón armado) y apuntar con armas a distancia.
##   xvfb-run ... res://tools/build_aim_shots.tscn -- <carpeta>

var out := "/tmp/construir"
var w: Node3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	GS.save_path = "user://build_aim_save.json"
	GS.testing = true
	GS.forced_hour = 12.0
	GS.forced_rain = 0
	get_window().size = Vector2i(1280, 720)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	SFX.settings["dev_free_build"] = true
	w = load("res://scenes/main.tscn").instantiate()
	add_child(w)
	await _wait(10)
	for c in get_tree().get_nodes_in_group("creature"):
		c.queue_free()
	var base: Node3D = w.base
	var pp := Vector3(-14, 0, -14)
	# una casita de 2 x 2 con un banco y un baúl
	for i in [2, 3]:
		for j in [2, 3]:
			base.place("cimiento", Vector2i(i, j), 0, 0, pp)
	base.place("pared", Vector2i(2, 2), 0, 0, pp)
	base.place("pared", Vector2i(3, 2), 0, 0, pp)
	base.place("pared", Vector2i(2, 2), 3, 0, pp)
	base.place("pared", Vector2i(2, 3), 3, 0, pp)
	base.place("banco_trabajo", Vector2i(2, 2), 0, 0, pp)
	base.place("baul_madera", Vector2i(3, 2), 0, 0, pp)
	w.hud.build_btn.pressed.emit()
	await _wait(4)
	await _shot("1_menu_construir")
	w.hud.close_panels()
	# mover el baúl
	w._on_build_selected("move", "")
	_stand(base.cell_center(Vector2i(3, 2)) + Vector3(0, 0, 1.6))
	await _wait(6)
	await _shot("2_mover_elegir")
	w.confirm_build()
	_stand(base.cell_center(Vector2i(3, 3)) + Vector3(0, 0, 1.6))
	w.build_rot = 1
	await _wait(6)
	await _shot("3_mover_llevando")
	w.confirm_build()
	w.exit_build()
	# mejorar toda la casa
	w._on_build_selected("upgrade_all", "")
	_stand(Vector3(6, 0, 9))
	await _wait(6)
	await _shot("4_mejorar_toda_la_casa")
	w.confirm_build()
	w.confirm_build()
	w.exit_build()
	await _wait(6)
	await _shot("5_casa_hormigon")
	# apuntar: dos infectados, se elige el lejano tocándolo
	SFX.settings["dev_free_build"] = false
	GS.hand = GS.make_item("pistola")
	GS.hand["mag"] = 7
	GS.add_item("bala_9mm", 24)
	_stand(Vector3(4, 0, 14))
	var mk := func(off: Vector3) -> Node3D:
		var c = load("res://scripts/world/creature.gd").new()
		c.setup("infectado")
		c.data = c.data.duplicate()
		c.data["speed"] = 0.0
		w.add_child(c)
		c.global_position = w.player.global_position + off
		return c
	var a: Node3D = mk.call(Vector3(-1.5, 0, -4))
	var b: Node3D = mk.call(Vector3(3, 0, -7))
	await _wait(6)
	await _shot("6_apuntar_al_cercano")
	w.pick_aim(w.camera.unproject_position(b.global_position + Vector3(0, 0.8, 0)))
	await _wait(6)
	await _shot("7_apuntar_tocando_otro")
	get_tree().quit()


func _stand(p: Vector3) -> void:
	w.player.global_position = p
	w.player._visual.rotation.y = 0.0
	w.player.reset_physics_interpolation()


func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("captura ", name)
