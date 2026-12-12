extends Node
## Prueba de rendimiento por zona: carga cada zona, deja que se asiente y mide lo que tarda la lógica
## (proceso y física por fotograma), nodos, mallas y criaturas. Escribe una tabla en Markdown y avisa
## de las zonas que se pasan del presupuesto («LENTA»). En CI va al resumen del trabajo.
##   godot --headless --fixed-fps 60 res://tools/perf_zonas.tscn -- [salida.md] [zona ...]

const BUDGET_MS := 4.0     # lógica por fotograma en el PC (el móvil va ~3-4 veces más lento y además dibuja)
const SAMPLES := 240

var rows: Array = []


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://perf_zonas.md"
	var only: Array = args.slice(1)
	GS.testing = true
	GS.forced_rain = 0
	GS.forced_hour = 12.0
	GS.save_path = "user://perf_zonas.json"
	var zones: Array = []
	for id in DB.maps:
		if only.is_empty() or only.has(id):
			zones.append(str(id))
	for id in zones:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
		GS.new_game()
		GS.current_map = id
		var t0 := Time.get_ticks_msec()
		var w: Node3D = load("res://scenes/main.tscn").instantiate()
		add_child(w)
		var load_ms := Time.get_ticks_msec() - t0
		for i in 60:
			await get_tree().physics_frame
		var times: Array = []
		var last := Time.get_ticks_usec()
		for i in SAMPLES:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			times.append((now - last) / 1000.0)
			last = now
		times.sort()
		var avg := 0.0
		for t in times:
			avg += float(t)
		avg /= times.size()
		var p95: float = times[int(times.size() * 0.95)]
		var worst: float = times[times.size() - 1]
		var meshes := w.find_children("*", "GeometryInstance3D", true, false).size()
		rows.append({"id": id, "name": str(DB.maps[id].get("name", id)), "load": load_ms, "avg": avg, "p95": p95, "worst": worst, "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), "meshes": meshes,
			"creatures": get_tree().get_nodes_in_group("creature").size()})
		print("zona %s: %.2f ms de media, %.2f ms p95, %.1f ms el peor" % [id, avg, p95, worst])
		w.queue_free()
		for i in 3:
			await get_tree().process_frame
	var md := PackedStringArray(["## Rendimiento por zona (lógica, sin dibujar)", "",
		"| Zona | Carga | Media | p95 | Peor | Nodos | Mallas | Criaturas | |", "|---|---|---|---|---|---|---|---|---|"])
	var slow := 0
	rows.sort_custom(func(a, b): return a["p95"] > b["p95"])
	for r in rows:
		var bad: bool = float(r["p95"]) > BUDGET_MS
		slow += 1 if bad else 0
		md.append("| %s | %d ms | %.1f ms | %.1f ms | %.1f ms | %d | %d | %d | %s |" % [r["name"], r["load"], r["avg"], r["p95"], r["worst"],
			r["nodes"], r["meshes"], r["creatures"], "LENTA" if bad else "ok"])
	md.append("")
	md.append("Tiempo de pared por fotograma sin dibujar (--headless --fixed-fps 60). Presupuesto p95: %.0f ms. Zonas lentas: %d de %d." % [BUDGET_MS, slow, rows.size()])
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f:
		f.store_string("\n".join(md) + "\n")
	print("\n".join(md))
	get_tree().quit(0)
