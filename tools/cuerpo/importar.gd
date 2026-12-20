extends SceneTree
## Convierte los glTF del cuerpo C (ya adelgazados) en recursos del juego:
##   assets/characters/cuerpo/hombre.scn, mujer.scn  (Armature > Skeleton3D > Piel, Ojos, Cejas)
##   assets/characters/cuerpo/pelo/<id>.res + <id>_skin.res  (peinados y barba, con huesos por nombre)
## Lo lanza tools/cuerpo/preparar.sh:  godot --headless -s res://tools/cuerpo/importar.gd -- <carpeta temporal>

const OUT := "res://assets/characters/cuerpo/"
const BODIES := {"hombre": "hombre.gltf", "mujer": "mujer.gltf"}
const HAIRS := {"rapado": "Hair_Buzzed", "raya": "Hair_SimpleParted", "barba": "Hair_Beard",
	"rapado_f": "Hair_BuzzedFemale", "melena": "Hair_Long", "monos": "Hair_Buns"}


func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	for id in BODIES:
		var sc := _load(dir.path_join(BODIES[id]))
		var sk: Skeleton3D = sc.find_children("*", "Skeleton3D", true, false)[0]
		for n in sc.find_children("*", "AnimationPlayer", true, false):
			n.get_parent().remove_child(n)
			n.free()
		for mi in sk.find_children("*", "MeshInstance3D", false, false):
			var m: ArrayMesh = (mi as MeshInstance3D).mesh
			var mn := m.surface_get_material(0).resource_name if m.surface_get_material(0) else ""
			mi.name = "Cejas" if mn.begins_with("MI_Hair") else ("Ojos" if mn.begins_with("MI_Eyes") else "Piel")
			for s in m.get_surface_count():
				m.surface_set_material(s, null)
			_name_binds((mi as MeshInstance3D).skin, sk)
		_own(sc, sc)
		var ps := PackedScene.new()
		ps.pack(sc)
		print(id, " -> ", ResourceSaver.save(ps, OUT + id + ".scn", ResourceSaver.FLAG_COMPRESS), " huesos ", sk.get_bone_count())
	for id in HAIRS:
		var sc := _load(dir.path_join(HAIRS[id] + ".gltf"))
		var sk: Skeleton3D = sc.find_children("*", "Skeleton3D", true, false)[0]
		var mi: MeshInstance3D = sk.find_children("*", "MeshInstance3D", false, false)[0]
		var m: ArrayMesh = mi.mesh
		for s in m.get_surface_count():
			m.surface_set_material(s, null)
		_name_binds(mi.skin, sk)
		ResourceSaver.save(m, OUT + "pelo/" + id + ".res", ResourceSaver.FLAG_COMPRESS)
		ResourceSaver.save(mi.skin, OUT + "pelo/" + id + "_skin.res")
		print(id, " tris ", m.surface_get_array_index_len(0) / 3)
	quit()


func _load(path: String) -> Node:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var e := doc.append_from_file(path, st)
	assert(e == OK, path)
	return doc.generate_scene(st)


## Los huesos del peinado se buscan por nombre en el esqueleto del cuerpo.
func _name_binds(skin: Skin, sk: Skeleton3D) -> void:
	for i in skin.get_bind_count():
		if String(skin.get_bind_name(i)) == "":
			skin.set_bind_name(i, sk.get_bone_name(skin.get_bind_bone(i)))


func _own(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root
		_own(c, root)
