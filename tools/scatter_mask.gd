extends Node
## Máscara de detalle del suelo: casillas de 1 m donde NO se ponen matas/piedras (calles, plazas, casas, andenes,
## muelles, el refugio…). Se calcula construyendo cada zona y pasando sus mallas a una cuadrícula; se guarda en
## data/terrain_masks.json (bits comprimidos). Volver a ejecutar si cambia la distribución de una zona (hay test).
##   godot --headless res://tools/scatter_mask.tscn [-- zona ...]

const SKIP_GROUPS := ["creature", "npc", "player", "ally", "dog", "horse"]
var min_top := 0.004   # lo que no llega a esta altura no tapa (con --build, 0,3 m: calles y suelos sí se pueden pisar)


func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	var build := "--build" in args   # máscara de construcción de los pueblos: solo lo que tiene altura (casas, muralla, muebles)
	args.erase("--build")
	if build:
		min_top = 0.3
		if args.is_empty():
			for id in DB.maps:
				if DB.maps[id].has("defense_half"):
					args.append(str(id))
	GS.testing = true
	GS.forced_hour = 12.0
	GS.forced_rain = 0
	GS.save_path = "user://mask.json"
	var out_path := "res://data/build_masks.json" if build else "res://data/terrain_masks.json"
	var out: Dictionary = {}
	if FileAccess.file_exists(out_path):
		out = JSON.parse_string(FileAccess.get_file_as_string(out_path))
	var zones: Array = args
	if zones.is_empty():
		for id in DB.maps:
			var t = DB.maps[id].get("terrain", null)
			if t is String and DB.terrains.get(t, {}).has("scatter"):
				zones.append(str(id))
	for id in zones:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
		GS.new_game()
		GS.current_map = id
		var w: Node3D = load("res://scenes/main.tscn").instantiate()
		add_child(w)
		for i in 4:
			await get_tree().physics_frame
		var half: float = w._half
		var n := int(ceil(half * 2.0))
		var bits := PackedByteArray()
		bits.resize(n * n)
		bits.fill(0)
		for g in w.find_children("*", "GeometryInstance3D", true, false):
			if _skip(g):
				continue
			if g is MeshInstance3D and g.mesh:
				_raster_mesh(g.mesh, g.global_transform, bits, n, half)
			elif g is MultiMeshInstance3D and g.multimesh and g.multimesh.mesh:
				var mm: MultiMesh = g.multimesh
				for k in mm.instance_count:
					var ab: AABB = (g.global_transform * mm.get_instance_transform(k)) * mm.mesh.get_aabb()
					if ab.position.y < 1.2 and ab.end.y > min_top:
						_mark_rect(bits, n, half, ab.position.x, ab.position.z, ab.end.x, ab.end.z)
		var blocked := 0
		for b in bits:
			blocked += b
		out[id] = {"half": half, "n": n, "size": bits.size(), "bits": Marshalls.raw_to_base64(bits.compress(FileAccess.COMPRESSION_DEFLATE))}
		print("máscara %s: %d×%d, %d%% tapado" % [id, n, n, int(100.0 * blocked / bits.size())])
		w.queue_free()
		for i in 3:
			await get_tree().process_frame
	var f := FileAccess.open(ProjectSettings.globalize_path(out_path), FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " "))
	f.close()
	get_tree().quit(0)


func _skip(g: Node) -> bool:
	if not g.is_visible_in_tree() or g is Label3D or g is Sprite3D or g is GPUParticles3D or g is CPUParticles3D:
		return true
	if str(g.name) == "Suelo" or str(g.name).begins_with("Detalle_") or g.is_in_group("structure"):
		return true
	var p: Node = g
	while p != null:
		for grp in SKIP_GROUPS:
			if p.is_in_group(grp):
				return true
		if p is SubViewport:
			return true
		p = p.get_parent()
	return false


func _raster_mesh(mesh: Mesh, xf: Transform3D, bits: PackedByteArray, n: int, half: float) -> void:
	var ab: AABB = xf * mesh.get_aabb()
	if ab.position.y > 1.2 or ab.end.y < min_top:
		return
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var count := idx.size() if idx.size() > 0 else v.size()
		var t := 0
		while t + 2 < count:
			var a: Vector3 = xf * v[idx[t] if idx.size() > 0 else t]
			var b: Vector3 = xf * v[idx[t + 1] if idx.size() > 0 else t + 1]
			var c: Vector3 = xf * v[idx[t + 2] if idx.size() > 0 else t + 2]
			t += 3
			var lo := minf(a.y, minf(b.y, c.y))
			var hi := maxf(a.y, maxf(b.y, c.y))
			if lo > 1.2 or hi < min_top:
				continue
			_raster_tri(bits, n, half, Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z))


func _raster_tri(bits: PackedByteArray, n: int, half: float, a: Vector2, b: Vector2, c: Vector2) -> void:
	var x0 := clampi(floori(minf(a.x, minf(b.x, c.x)) + half), 0, n - 1)
	var x1 := clampi(floori(maxf(a.x, maxf(b.x, c.x)) + half), 0, n - 1)
	var z0 := clampi(floori(minf(a.y, minf(b.y, c.y)) + half), 0, n - 1)
	var z1 := clampi(floori(maxf(a.y, maxf(b.y, c.y)) + half), 0, n - 1)
	var area := (b - a).cross(c - a)
	if absf(area) < 0.05 or (x1 - x0 + 1) * (z1 - z0 + 1) <= 2:
		for i in range(x0, x1 + 1):   # triángulos de canto (paredes) o pequeños: su caja
			for j in range(z0, z1 + 1):
				bits[j * n + i] = 1
		return
	for i in range(x0, x1 + 1):
		for j in range(z0, z1 + 1):
			if bits[j * n + i]:
				continue
			var p := Vector2(i - half + 0.5, j - half + 0.5)
			var d1 := (b - a).cross(p - a)
			var d2 := (c - b).cross(p - b)
			var d3 := (a - c).cross(p - c)
			var neg := d1 < -0.01 or d2 < -0.01 or d3 < -0.01
			var pos := d1 > 0.01 or d2 > 0.01 or d3 > 0.01
			if not (neg and pos):
				bits[j * n + i] = 1


func _mark_rect(bits: PackedByteArray, n: int, half: float, ax: float, az: float, bx: float, bz: float) -> void:
	for i in range(clampi(floori(ax + half), 0, n - 1), clampi(floori(bx + half), 0, n - 1) + 1):
		for j in range(clampi(floori(az + half), 0, n - 1), clampi(floori(bz + half), 0, n - 1) + 1):
			bits[j * n + i] = 1
