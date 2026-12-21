extends SceneTree
## Saca las mallas de piel (ya simplificadas) a un JSON para que tools/cuerpo/ropa.py corte las prendas encima:
##   godot --headless -s res://tools/cuerpo/exportar_ropa.gd -- <dir>
## Y con `montar` como segundo argumento convierte lo que deja ropa.py en assets/characters/cuerpo/ropa/<cuerpo>.res.

const DIR := "res://assets/characters/cuerpo/"
const BODIES := {"m": "hombre.scn", "f": "mujer.scn", "m_delgado": "infectados/m_delgado.scn", "m_normal": "infectados/m_normal.scn",
	"m_musculado": "infectados/m_musculado.scn", "f_delgado": "infectados/f_delgado.scn"}

## Triángulos con que se queda la ropa de los infectados (por prenda; las demás, la mitad).
const LIGHT := {"chaleco": 0.34, "casco_obra": 0.6, "gorra": 0.6, "botas": 0.6, "zapatillas": 0.6}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 1 and args[1] == "montar":
		_montar(args[0])
	else:
		_sacar(args[0])
	quit()


func _sacar(dir: String) -> void:
	for id in BODIES:
		var sc: Node3D = (load(DIR + BODIES[id]) as PackedScene).instantiate()
		var sk: Skeleton3D = sc.find_children("*", "Skeleton3D", true, false)[0]
		var piel: MeshInstance3D = sk.get_node("Piel")
		var a := piel.mesh.surface_get_arrays(0)
		var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var st := SurfaceTool.new()      # la tela va lisa: le basta con la mitad de triángulos que a la piel
		st.create_from(piel.mesh, 0)
		ids = st.generate_lod(1.0, int(ids.size() * 0.5 / 3.0) * 3)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var v3 := PackedFloat32Array()
		for p in vs:
			v3.append_array([p.x, p.y, p.z])
		var u2 := PackedFloat32Array()
		for p in uv:
			u2.append_array([p.x, p.y])
		var heads := {}
		for b in sk.get_bone_count():
			var o := sk.get_bone_global_rest(b).origin
			heads[sk.get_bone_name(b)] = [o.x, o.y, o.z]
		var binds: Array = []
		for i in piel.skin.get_bind_count():
			binds.append(String(piel.skin.get_bind_name(i)))
		var f := FileAccess.open(dir.path_join("piel_%s.json" % id), FileAccess.WRITE)
		f.store_string(JSON.stringify({"v": v3, "uv": u2, "bones": a[Mesh.ARRAY_BONES], "weights": a[Mesh.ARRAY_WEIGHTS], "idx": ids, "heads": heads, "binds": binds}))
		print("  piel ", id, " ", ids.size() / 3, " triángulos")
		sc.free()


## ropa_<cuerpo>.bin: por prenda, cabecera JSON (tamaños) y los arrays seguidos.
func _montar(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR + "ropa"))
	for id in BODIES:
		var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("ropa_%s.json" % id)))
		var bin := FileAccess.get_file_as_bytes(dir.path_join("ropa_%s.bin" % id))
		var total := 0
		for g in meta:
			var d: Dictionary = meta[g]
			var at := int(d["at"])
			var n := int(d["n"])
			var t := int(d["i"])
			var fl := bin.slice(at, at + n * 48).to_float32_array()     # pos3 nor3 uv2 peso4
			at += n * 48
			var bo := bin.slice(at, at + n * 16).to_int32_array()
			at += n * 16
			var co := bin.slice(at, at + n * 4)
			at += n * 4
			var ix := bin.slice(at, at + t * 4).to_int32_array()
			var vs := PackedVector3Array()
			var ns := PackedVector3Array()
			var uv := PackedVector2Array()
			var we := PackedFloat32Array()
			var cs := PackedColorArray()
			for k in n:
				var q := k * 12
				vs.append(Vector3(fl[q], fl[q + 1], fl[q + 2]))
				ns.append(Vector3(fl[q + 3], fl[q + 4], fl[q + 5]))
				uv.append(Vector2(fl[q + 6], fl[q + 7]))
				we.append_array([fl[q + 8], fl[q + 9], fl[q + 10], fl[q + 11]])
				cs.append(Color8(co[k * 4], co[k * 4 + 1], co[k * 4 + 2], co[k * 4 + 3]))
			var arr: Array = []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = vs
			arr[Mesh.ARRAY_NORMAL] = ns
			arr[Mesh.ARRAY_TEX_UV] = uv
			arr[Mesh.ARRAY_COLOR] = cs
			arr[Mesh.ARRAY_BONES] = bo
			arr[Mesh.ARRAY_WEIGHTS] = we
			arr[Mesh.ARRAY_INDEX] = ix
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			if "_" in id:      # infectados: hay decenas a la vez, su ropa va simplificada
				m = _aligerar(m, LIGHT.get(g, 0.5))
			total += m.surface_get_array_index_len(0) / 3
			ResourceSaver.save(m, DIR + "ropa/%s_%s.res" % [id, g], ResourceSaver.FLAG_COMPRESS)
		_tapar(id, meta)
		print("  ropa ", id, ": ", meta.size(), " prendas, ", total, " triángulos")


## Apunta en el UV2 de la piel qué prendas tapan cada vértice (un bit por prenda, CuerpoC.HIDE): el shader la encoge debajo.
func _tapar(id: String, meta: Dictionary) -> void:
	var path: String = DIR + BODIES[id]
	var sc: Node3D = (load(path) as PackedScene).instantiate()
	var piel: MeshInstance3D = sc.find_children("Piel", "MeshInstance3D", true, false)[0]
	var a := piel.mesh.surface_get_arrays(0)
	var n: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var bits := PackedInt32Array()
	bits.resize(n)
	for k in CuerpoC.HIDE.size():
		var t: Array = meta.get(CuerpoC.HIDE[k], {}).get("tapa", [])
		for v in t.size():
			if int(t[v]) == 1:
				bits[v] |= 1 << k
	# si dos vértices están en el mismo sitio (costura de la textura), los mismos bits
	var uv2 := PackedVector2Array()
	for v in n:
		uv2.append(Vector2(float(bits[v]), 0.0))
	a[Mesh.ARRAY_TEX_UV2] = uv2
	for k in [Mesh.ARRAY_COLOR, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
		a[k] = null    # canales del glTF original que el juego no usa
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	if m.get_surface_count() != 1:
		push_error("no se pudo rehacer la piel de " + id)
		return
	piel.mesh = m
	var ps := PackedScene.new()
	ps.pack(sc)
	ResourceSaver.save(ps, path, ResourceSaver.FLAG_COMPRESS)
	sc.free()


func _aligerar(m: ArrayMesh, keep: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.create_from(m, 0)
	var ids := st.generate_lod(1.0, int(m.surface_get_array_index_len(0) * keep / 3.0) * 3)
	if ids.is_empty():
		return m
	var a := m.surface_get_arrays(0)
	var remap := {}
	var used: Array = []
	var ix := PackedInt32Array()
	for v in ids:
		if not remap.has(v):
			remap[v] = used.size()
			used.append(v)
		ix.append(remap[v])
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]:
		var src: Variant = a[k]
		var dst: Variant = src.duplicate()
		dst.resize(used.size())
		for i in used.size():
			dst[i] = src[used[i]]
		out[k] = dst
	var bo := PackedInt32Array()
	var we := PackedFloat32Array()
	for v in used:
		for q in 4:
			bo.append(a[Mesh.ARRAY_BONES][v * 4 + q])
			we.append(a[Mesh.ARRAY_WEIGHTS][v * 4 + q])
	out[Mesh.ARRAY_BONES] = bo
	out[Mesh.ARRAY_WEIGHTS] = we
	out[Mesh.ARRAY_INDEX] = ix
	var r := ArrayMesh.new()
	r.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return r
