class_name Cutscene
extends Node
## Escena corta (2-6 s) hecha con lo que hay: cámara que se acerca, el personaje o un vecino haciendo una animación de
## la librería, bocadillos, título grande, temblor, cámara lenta y algún efecto. Los pasos vienen de data/escenas.json
## (ver su "_doc"). La lanza `world.play_cutscene(id, ctx)`; tocar la pantalla la salta.
##
## ctx: {"target": nodo (jefe, vecino…), "at": Vector3, "npc": {id: nodo}}

signal finished

var id := ""
var steps: Array = []
var ctx: Dictionary = {}
var world: Node3D
var skipped := false
var _time_scale := 1.0


func setup(p_world: Node3D, p_id: String, p_steps: Array, p_ctx: Dictionary) -> void:
	world = p_world
	id = p_id
	steps = p_steps
	ctx = p_ctx
	name = "Escena_" + id
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_run()


func skip() -> void:
	skipped = true


func _run() -> void:
	for st in steps:
		if skipped or not is_inside_tree():
			break
		await _step(st as Dictionary)
	_end()


func _end() -> void:
	Engine.time_scale = 1.0
	if world and is_instance_valid(world):
		world.cine_focus = null
		world.cine_zoom = 1.0
	finished.emit()
	queue_free()


## Espera `s` segundos de verdad (sin contar la cámara lenta) o hasta que se salte.
func _wait(s: float) -> void:
	var end := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < end and not skipped and is_inside_tree():
		await get_tree().process_frame


func _node(who: String) -> Node3D:
	match who:
		"", "player":
			return world.player
		"target":
			var t: Variant = ctx.get("target")
			return t if t is Node3D and is_instance_valid(t) else null
	if who.begins_with("npc:"):
		var nid := who.trim_prefix("npc:")
		var given: Dictionary = ctx.get("npc", {})
		if given.has(nid) and is_instance_valid(given[nid]):
			return given[nid]
		for n in world.get_tree().get_nodes_in_group("npc"):
			if str(n.get("info").get("id", "")) == nid:
				return n
	return null


func _pos(v: Variant) -> Variant:
	if v is Dictionary:   # sitio fijo de la zona {"x", "z"}
		return Vector3(float(v.get("x", 0)), float(v.get("y", 0)), float(v.get("z", 0)))
	if v is String:
		var n := _node(v)
		return n.global_position if n else null
	if v is Array and v.size() >= 2:   # [x, z] relativos al objetivo (o al jugador)
		var base: Node3D = _node("target") if _node("target") else world.player
		return base.global_position + Vector3(float(v[0]), 0, float(v[1]))
	return null


func _step(st: Dictionary) -> void:
	var t := float(st.get("t", 0.0))
	if st.has("cam"):   # cámara hacia alguien o algo; "zoom" < 1 = más cerca
		var p: Variant = _pos(st["cam"])
		if p is Vector3:
			world.cine_focus = p
		world.cine_zoom = float(st.get("zoom", 0.6))
	if st.has("say"):
		var n := _node(str(st.get("who", "player")))
		if n and n.has_method("say"):
			n.say(str(st["say"]), maxf(t, 2.5))
		elif n:
			world.hud.show_message(str(st["say"]))
	if st.has("anim"):
		var who := str(st.get("who", "player"))
		var n := _node(who)
		var dur := maxf(t, 1.0)
		if n == world.player:
			world.player.play_scene(str(st["anim"]), dur)
		elif n and n.has_method("cine_act"):
			n.cine_act(str(st["anim"]), dur)
		elif n and "cine_clip" in n:
			n.cine_clip = str(st["anim"])
			n.cine_to = null
			n.cine_t = dur
	if st.has("walk"):   # un vecino anda hasta [x, z] (relativo a él)
		var n := _node(str(st.get("who", "")))
		if n and "cine_to" in n:
			var w: Array = st["walk"]
			n.cine_to = n.global_position + Vector3(float(w[0]), 0, float(w[1]))
			n.cine_clip = ""
			n.cine_t = maxf(t, 1.0) + 0.5
	if st.has("face"):   # que alguien mire a otro
		var a := _node(str(st.get("who", "target")))
		var b: Variant = _pos(st["face"])
		if a and b is Vector3:
			var d: Vector3 = (b as Vector3) - a.global_position
			if a.has_method("_face"):
				a._face(d)
			elif a.get("model"):
				a.model.rotation.y = atan2(-d.x, -d.z)
	if st.has("title"):
		world.hud.show_boss_title(str(st["title"]), str(st.get("sub", "")), maxf(t, 2.5))
	if st.has("shake"):
		world.player.shake = maxf(world.player.shake, float(st["shake"]))
	if st.has("sound"):
		SFX.play(str(st["sound"]), float(st.get("db", 0.0)))
	if st.has("slow"):
		Engine.time_scale = float(st["slow"])
	if st.has("tint"):
		world.hud.flash_tint(Color(str(st["tint"])), maxf(t, 0.6))
	if st.has("fade"):   # pantalla a negro y vuelta (dormir)
		world.hud.flash_tint(Color(0, 0, 0, 1), maxf(t, 1.0))
	if st.has("fx") and world.has_method("cine_fx"):
		world.cine_fx(str(st["fx"]), ctx, st)
	if st.has("hide"):
		var n := _node(str(st["hide"]))
		if n:
			n.visible = false
	if t > 0.0:
		await _wait(t)
	if st.has("slow"):
		Engine.time_scale = 1.0
