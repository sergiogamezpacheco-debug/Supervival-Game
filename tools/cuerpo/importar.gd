extends SceneTree
## Convierte los glTF del cuerpo C (ya adelgazados) en recursos del juego:
##   assets/characters/cuerpo/hombre.scn, mujer.scn  (Armature > Skeleton3D > Piel, Ojos, Cejas)
##   assets/characters/cuerpo/pelo/<id>.res + <id>_skin.res  (peinados y barba, con huesos por nombre)
##   assets/characters/cuerpo/infectados/<sexo>_<complexión>.scn y pelo/<id>_ligero.res: lo mismo con menos triángulos
##   (en una horda hay decenas a la vez y se ven de lejos).
## Lo lanza tools/cuerpo/preparar.sh:  godot --headless -s res://tools/cuerpo/importar.gd -- <carpeta temporal>

const OUT := "res://assets/characters/cuerpo/"
const BODIES := {"hombre": "hombre.gltf", "mujer": "mujer.gltf"}
const HAIRS := {"rapado": "Hair_Buzzed", "raya": "Hair_SimpleParted", "barba": "Hair_Beard",
	"rapado_f": "Hair_BuzzedFemale", "melena": "Hair_Long", "monos": "Hair_Buns",
	"media": "Hair_Long"}   # media = melena cortada a la altura de la mandíbula (corto de mujer)

const INFECTED := ["m_delgado", "m_normal", "m_musculado", "f_delgado"]
## Parte de los triángulos que se queda cada malla de los infectados.
const KEEP := {"Piel": 0.36, "Ojos": 0.2, "Cejas": 0.3}
const HAIR_KEEP := {"raya": 0.4, "barba": 0.4, "melena": 0.45, "rapado": 0.35, "media": 0.45}   # los que llevan


func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + "infectados"))
	var todo := {}
	for id in BODIES:
		todo[id] = BODIES[id]
	for id in INFECTED:
		todo["infectados/" + id] = "inf_%s.gltf" % id
	for id in todo:
		var sc := _load(dir.path_join(todo[id]))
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
			if String(id).begins_with("infectados/"):
				(mi as MeshInstance3D).mesh = _light(m, KEEP[String(mi.name)])
				print("  ", mi.name, " ", m.surface_get_array_index_len(0) / 3, " -> ", (mi as MeshInstance3D).mesh.surface_get_array_index_len(0) / 3,
					" tris, ", (mi as MeshInstance3D).mesh.surface_get_array_len(0), " vértices")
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
		if id == "media":
			m = _bob(m, sk.get_bone_global_rest(sk.find_bone("Head")).origin.y + BOB_CUT)
		ResourceSaver.save(m, OUT + "pelo/" + id + ".res", ResourceSaver.FLAG_COMPRESS)
		if HAIR_KEEP.has(id):
			ResourceSaver.save(_light(m, HAIR_KEEP[id]), OUT + "pelo/" + id + "_ligero.res", ResourceSaver.FLAG_COMPRESS)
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


## Copia con menos triángulos (el simplificador de Godot) y sin los vértices que ya no se usan. Solo guarda lo que
## usa el juego: posición, normal, tangente, UV, huesos y pesos.
func _light(m: ArrayMesh, keep: float) -> ArrayMesh:
	var a := m.surface_get_arrays(0)
	var st := SurfaceTool.new()
	st.create_from(m, 0)
	var n: int = m.surface_get_array_index_len(0)
	var ids := st.generate_lod(1.0, int(n * keep / 3.0) * 3)
	if ids.is_empty():
		ids = a[Mesh.ARRAY_INDEX]
	var remap := {}
	var out_i := PackedInt32Array()
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var tg := PackedFloat32Array()
	var uv := PackedVector2Array()
	var bo := PackedInt32Array()
	var we := PackedFloat32Array()
	var per: int = (a[Mesh.ARRAY_BONES] as PackedInt32Array).size() / (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for i in ids:
		if not remap.has(i):
			remap[i] = vs.size()
			vs.append(a[Mesh.ARRAY_VERTEX][i])
			ns.append(a[Mesh.ARRAY_NORMAL][i])
			uv.append(a[Mesh.ARRAY_TEX_UV][i])
			if a[Mesh.ARRAY_TANGENT] != null:
				tg.append_array((a[Mesh.ARRAY_TANGENT] as PackedFloat32Array).slice(i * 4, i * 4 + 4))
			for k in per:
				bo.append(a[Mesh.ARRAY_BONES][i * per + k])
				we.append(a[Mesh.ARRAY_WEIGHTS][i * per + k])
		out_i.append(remap[i])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	if not tg.is_empty():
		arr[Mesh.ARRAY_TANGENT] = tg
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_BONES] = bo
	arr[Mesh.ARRAY_WEIGHTS] = we
	arr[Mesh.ARRAY_INDEX] = out_i
	var r := ArrayMesh.new()
	r.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, 0 if per == 4 else Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	return r


const BOB_CUT := 0.045   # altura del corte respecto al hueso de la cabeza (m): a media oreja, por detrás algo más


## Melena cortada: fuera los triángulos que cuelgan por debajo de `cut` (por detrás algo más arriba, como una media melena).
func _bob(m: ArrayMesh, cut: float) -> ArrayMesh:
	var a := m.surface_get_arrays(0)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	for t in range(0, ids.size(), 3):
		var c := (vs[ids[t]] + vs[ids[t + 1]] + vs[ids[t + 2]]) / 3.0
		var lim := cut + clampf(-c.z * 0.4, 0.0, 0.03)
		if c.y >= lim:
			keep.append_array(ids.slice(t, t + 3))
	a[Mesh.ARRAY_INDEX] = keep
	var r := ArrayMesh.new()
	r.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return r
