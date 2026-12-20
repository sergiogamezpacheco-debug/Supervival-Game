extends Node
## Hornea las pieles de los personajes que salen siempre iguales (infectados de cada tipo, vecinos de cada oficio,
## Chatarreros…) en assets/baked/personajes/<firma>.res. El juego las carga en vez de montarlas (CharacterModel
## caché de pieles): las zonas cargan varias veces más rápido. Recorre todas las zonas y caminos y además crea a
## mano cada tipo de infectado y cada oficio de Npc.LOOKS. CI lo pasa antes de exportar el APK.
##   godot --headless res://tools/bake_personajes.tscn

const OUT := "res://assets/baked/personajes/"


func _ready() -> void:
	GS.testing = true
	GS.forced_rain = 0
	GS.forced_hour = 12.0
	GS.save_path = "user://bake_personajes.json"
	var dir := ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(dir)
	for f in DirAccess.get_files_at(dir):   # se rehace entera: nada viejo
		DirAccess.remove_absolute(dir + "/" + f)
	CharacterModel.use_disk = false
	CharacterModel.bake_to = OUT
	var holder := Node3D.new()
	add_child(holder)
	for kind in Infected.KINDS:
		var c := Infected.build(kind)
		holder.add_child(c)
		Infected.dress(c)
		c.merge_parts()
	for role in Npc.LOOKS:
		holder.add_child(Npc.make_model(role))
	await get_tree().process_frame
	var zones: Array = DB.maps.keys() + DB.routes.keys()
	for id in zones:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
		GS.new_game()
		GS.current_map = str(id)
		var w: Node3D = load("res://scenes/main.tscn").instantiate()
		add_child(w)
		for i in 3:
			await get_tree().process_frame
		w.queue_free()
		await get_tree().process_frame
	var files := DirAccess.get_files_at(dir)
	var size := 0
	for f in files:
		size += FileAccess.get_file_as_bytes(dir + "/" + f).size()
	print("pieles horneadas: %d (%.1f MB)" % [files.size(), size / 1048576.0])
	get_tree().quit()
