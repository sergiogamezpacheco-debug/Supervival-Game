extends Node3D
## Escena principal: carga un mapa de data/maps.json (de momento el Refugio),
## genera recursos, criaturas y la zona de construcción, y coordina el modo
## construir, la muerte, la reaparición y el guardado automático.

const PlayerScript := preload("res://scripts/world/player.gd")
const ResourceScript := preload("res://scripts/world/resource_node.gd")
const CreatureScript := preload("res://scripts/world/creature.gd")
const BagScript := preload("res://scripts/world/bag.gd")
const WellScript := preload("res://scripts/world/well.gd")
const BaseScript := preload("res://scripts/world/base.gd")
const HudScript := preload("res://scripts/ui/hud.gd")
const ContainerScript := preload("res://scripts/world/container.gd")
const CreatorScript := preload("res://scripts/ui/character_creator.gd")
const DayNightScript := preload("res://scripts/world/daynight.gd")
const StationScript := preload("res://scripts/world/station.gd")

signal travelled(to_map: String)

var _route_pois: Dictionary = {}   # tipo de punto de interés del camino -> dónde quedó
var _houses_n := 0   # casas de zona ya montadas (clave de sus muebles)
var _health_t := 0.0   # cada minuto apunta fps y memoria en el registro
var SPAWN := Vector3(1, 0, 1)

var map_id := "refugio"
var map: Dictionary = {}
var route: Dictionary = {}     # andando por un camino (data/routes.json); vacío en las zonas
var _arriving := false
var player: CharacterBody3D
var hud: CanvasLayer
var camera: Camera3D
var base: Node3D
var rng := RandomNumberGenerator.new()
var _placed: Array[Vector3] = []
var _keepout: Array = []    # [Vector3 centro, radio] zonas sin recursos (edificios)
var _respawns: Array = []   # [{ "c": criatura, "t": segundos }]
var _death_timer := 0.0
var _autosave := 0.0
var _houses: Array = []      # casas de los caminos (para esconder el tejado al entrar)
var _upper_houses: Array = []   # las que tienen segunda planta (meta "upper")
var _nav: Array = []            # edificios con mapa de habitaciones (pabellón del penal): los infectados van por puertas y escalera
var _dirty := -1.0   # segundos desde que cambió la mochila sin guardar (-1 = nada pendiente)
var _half := 45.0

# Modo construir
var build_mode := ""        # "" | place | upgrade | upgrade_all | repair | repair_all | demolish | move (elegir) | moving (llevándolo)
var _moving: Node3D = null  # banco o mueble que se está cambiando de sitio
var horse_node: Node3D = null    # tu caballo en esta zona (GS.horse)
var dog_node: Node3D = null      # tu perro en esta zona (GS.dog) o el perro herido de un camino
var _stalls: Array = []          # cuadra de La Atalaya: dónde va cada caballo
var _camp_gate: Node3D = null   # puerta de los supervivientes (Base Centinela)
var _town_gate: Node3D = null   # puerta del poblado (TownGate): cerrada si no se fían de ti
var _town_warn_cd := 0.0
var _town_shot_cd := 0.0
var _event: Dictionary = {}     # encuentro en marcha (data/events.json): {"id", "allies", "zombies", "saved"}
var _rescue: Dictionary = {}    # rescate de una misión en este camino: {"id", "ally", "zombies", "near"}
var aim_lock: Node3D = null   # criatura elegida tocándola: el arco o el arma le apuntan a ella
var _aim_ring: MeshInstance3D  # aro bajo la criatura a la que se apunta
var build_id := ""
var build_rot := 0
var _ghost: Node3D
var _ghost_key := ""
var _build_cell := Vector2i.ZERO
var _build_side := 0
var _build_ok := false
var creator: CanvasLayer = null
var daynight: Node
var _env: Environment
var _sun: DirectionalLight3D
var _was_night := false
var _night_check := 0.0
var _clock_t := 0.0


const FireScript := preload("res://scripts/world/fire.gd")
const TrapScript := preload("res://scripts/world/trap.gd")


# ------------------------------------------------------------- escenas (data/escenas.json)
var cine: Cutscene = null
var _visiting := ""
var prison: PrisonEvent = null   # Motín en el Penal (solo en la zona "penal")   # dueño del refugio que se cargó (GS.visit_base al llegar)
var cine_focus: Variant = null   # la cámara mira aquí en vez de al jugador
var cine_zoom := 1.0
var _boss_said := {}             # jefes ya presentados en esta visita (la segunda vez solo una frase)


var _scene_queue: Array = []


## Pide una escena para cuando no haya ventanas abiertas ni otra escena (la lanza _process).
func queue_scene(id: String, ctx := {}) -> void:
	if not DB.scenes.has(id) or (not bool(DB.scenes[id].get("repeat", false)) and GS.scenes_seen.has(id)):
		return
	_scene_queue.append([id, ctx])


func _scene_tick() -> void:
	if GS.pending_scene != "":   # pedida antes de recargar la zona (faro encendido, barco arreglado)
		queue_scene(GS.pending_scene)
		GS.pending_scene = ""
	if _scene_queue.is_empty() or GS.loading or (cine and is_instance_valid(cine)) or hud.any_panel_open() or GS.dead:
		return
	var e: Array = _scene_queue.pop_front()
	play_cutscene(str(e[0]), e[1])


## ¿Esta escena se puede ver con el ajuste «Escenas»? (todas / solo jefes / ninguna)
func scene_allowed(id: String) -> bool:
	var sc: Dictionary = DB.scenes.get(id, {})
	if sc.is_empty():
		return false
	match str(SFX.settings.get("scenes", "todas")):
		"ninguna":
			return false
		"solo jefes":
			return bool(sc.get("boss", false))
	return true


## Lanza una escena (si existe, está permitida y, si es de una vez, no se ha visto). Devuelve la escena o null.
func play_cutscene(id: String, ctx := {}) -> Cutscene:
	var sc: Dictionary = DB.scenes.get(id, {})
	if GS.testing and not GS.test_scenes:
		return null
	if not scene_allowed(id) or (not bool(sc.get("repeat", false)) and GS.scenes_seen.has(id)):
		return null
	if cine and is_instance_valid(cine):
		return null
	if not bool(sc.get("repeat", false)):
		GS.scenes_seen[id] = true
	cine = Cutscene.new()
	cine.setup(self, id, sc.get("steps", []), ctx)
	GS.cine = true
	hud.cine_show(true)
	cine.finished.connect(func():
		GS.cine = false
		cine = null
		if is_instance_valid(hud):
			hud.cine_show(false))
	add_child(cine)
	GS.trace("escena %s" % id)
	_dirty = maxf(_dirty, 0.0)
	return cine


## Efectos de las escenas que no son un paso simple.
func cine_fx(fx: String, ctx: Dictionary, st: Dictionary) -> void:
	var tgt: Variant = ctx.get("target")
	var at: Vector3 = (tgt as Node3D).global_position if tgt is Node3D and is_instance_valid(tgt) else player.global_position
	if st.has("x"):
		at = Vector3(float(st["x"]), float(st.get("y", 0.0)), float(st.get("z", 0.0)))
	match fx:
		"rods_on":   # las barras del reactor se encienden una a una
			var k := 0
			for r in get_tree().get_nodes_in_group("reactor_rod"):
				if r.alive():
					r.visible = false
					get_tree().create_timer(0.35 * k + 0.2).timeout.connect(func():
						if is_instance_valid(r):
							r.visible = true
							SFX.play("geiger", -6.0))
					k += 1
		"dust", "sparks", "smoke", "splash":
			_puff(at + Vector3(0, 0.3, 0), fx)
		"rise":   # sale del agua o del suelo
			if tgt is Node3D and is_instance_valid(tgt):
				var n := tgt as Node3D
				var y0 := n.global_position.y
				n.global_position.y = y0 - 2.2
				create_tween().tween_property(n, "global_position:y", y0, float(st.get("t", 1.5)))
				_puff(at, "splash")
		"turn":   # se da la vuelta despacio hacia ti
			if tgt is Node3D and is_instance_valid(tgt) and tgt.get("_visual"):
				var v: Node3D = tgt._visual
				var goal := v.rotation.y
				v.rotation.y = goal + PI
				create_tween().tween_property(v, "rotation:y", goal, float(st.get("t", 1.2)))
		"roar":
			if tgt is Node3D and is_instance_valid(tgt):
				tgt.set("_attack_t", 1.0)
				SFX.play("grunido", 2.0, 0.0)
		"cheer":   # todos los vecinos levantan los brazos
			for n in get_tree().get_nodes_in_group("npc"):
				n.cine_clip = "Yes" if randf() < 0.5 else "Dance_Loop"
				n.cine_to = null
				n.cine_t = float(st.get("t", 3.0))
		"arrest":   # el chivato se va con un guardia y ya no vuelve
			GS.cleared["preso|aguador"] = true
		"fade_glow":
			if tgt is Node3D and is_instance_valid(tgt):
				for l in (tgt as Node).find_children("*", "OmniLight3D", true, false):
					create_tween().tween_property(l, "light_energy", 0.0, 1.5)
		"sink":
			if tgt is Node3D and is_instance_valid(tgt):
				create_tween().tween_property(tgt, "global_position:y", (tgt as Node3D).global_position.y - 1.8, 2.0)
				_puff(at, "splash")
		"horizon":   # la cámara mira hacia donde llega la horda
			cine_focus = player.global_position + Vector3(0, 0, 16)
		"loco":
			if is_instance_valid(_loco):
				cine_focus = _loco.global_position
				_puff(_loco.global_position + Vector3(-2.5, 4.0, -1.9), "smoke")


## Nube de polvo, chispas, humo o salpicadura (partículas que se borran solas).
func _puff(at: Vector3, kind: String) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 40 if kind != "sparks" else 26
	p.lifetime = 1.6 if kind != "sparks" else 0.6
	p.explosiveness = 0.85
	p.direction = Vector3.UP
	p.spread = 70.0 if kind != "smoke" else 20.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.5 if kind != "smoke" else 2.0
	p.gravity = Vector3(0, -6.0, 0) if kind in ["sparks", "splash"] else Vector3(0, 0.6, 0)
	var m := SphereMesh.new()
	m.radius = 0.12 if kind != "sparks" else 0.03
	m.height = m.radius * 2.0
	m.radial_segments = 6
	m.rings = 3
	var col := {"dust": Color(0.6, 0.53, 0.42, 0.7), "smoke": Color(0.2, 0.2, 0.22, 0.75), "sparks": Color(1.0, 0.75, 0.3), "splash": Color(0.7, 0.85, 0.95, 0.8)}
	var mt := Builder.mat(col.get(kind, Color.WHITE), 2.0 if kind == "sparks" else 0.0).duplicate()
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.vertex_color_use_as_albedo = true
	m.material = mt
	p.mesh = m
	var ramp := Gradient.new()   # se desvanece al final de su vida
	ramp.set_color(0, Color(1, 1, 1, 0.9))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = ramp
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.5 if kind != "sparks" else 1.0
	add_child(p)
	p.global_position = at
	get_tree().create_timer(3.0).timeout.connect(p.queue_free)


## Alguien de la sala propone viajar: ventana para aceptar o no (con la energía que te cuesta).
func _on_vote() -> void:
	var v: Dictionary = Coop.vote
	if v.is_empty() or bool(v.get("go", false)) or str(v.get("by", "")) == Coop.uid or (v.get("yes", {}) as Dictionary).has(Coop.uid):
		return
	var dest := str(v.get("dest", ""))
	var dn := ("Refugio de " + Coop.name_of(dest.trim_prefix("refugio@"))) if dest.begins_with("refugio@") else DB.map_name(dest)
	hud.open_speech("vecina", str(v.get("name", "")), "¿Viajamos?", "%s propone ir a %s. Te cuesta %d de energía de viaje (tienes %d)." % [
		str(v.get("name", "")), dn, int(v.get("cost", 0)), int(GS.travel_energy_now())],
		[["No", func(): Coop.answer_vote(false)], ["Sí, vamos", func(): Coop.answer_vote(true)]])


func _on_mission_scene(id: String) -> void:
	queue_scene("mision_" + id)


## Comer, beber o curarse: el personaje hace el gesto (sin escena).
func _on_item_gesture(id: String) -> void:
	var d := DB.item(id)
	if d.has("food") or d.has("water"):
		player.gesture("Consume", 1.3)
	elif d.has("heal") or d.has("cure_poison") or d.has("rad_cure"):
		player.gesture("Interact", 1.1)   # se venda o se pincha


## Gesto al fabricar en un banco (según el banco).
func craft_gesture(station_id: String) -> void:
	var clip := "Interact"
	if station_id in ["hoguera", "cocina", "horno", "fundicion", "compostadora", "destileria"]:
		clip = "Fixing_Kneeling"
	elif station_id == "huerto":
		clip = "Farm_PlantSeed"
	player.gesture(clip, 1.2)


## Jefes: la primera vez que te ve, su presentación; después solo una frase tuya.
func boss_seen(c: Node3D) -> void:
	var kind := str(c.get("kind"))
	if _boss_said.has(kind):
		return
	_boss_said[kind] = true
	if play_cutscene("jefe_" + kind, {"target": c}) == null:
		var again := str(DB.scenes.get("jefe_" + kind, {}).get("again", ""))
		if again != "":
			player.say(again, 2.5)
	SFX.threat = 2


## Jefe abatido: cámara lenta un momento y, si tiene, su caída propia.
func boss_died(c: Node3D) -> void:
	var kind := str(c.get("kind"))
	if play_cutscene("muerte_" + kind, {"target": c}) == null:
		play_cutscene("muerte_jefe", {"target": c})


static func is_boss(kind: String) -> bool:
	return kind in DB.achievements.get("bosses", []) or kind == "capitan_ahogado"


# ------------------------------------------------- cooperativo: criaturas comunes (las manda el anfitrión)

var _puppets: Dictionary = {}   # invitado: id -> copia de la criatura del anfitrión
var _puppet_mode := false
var _net_next := 0


## Anfitrión: las criaturas cerca de alguno de la sala.
func mob_states() -> Dictionary:
	var near: Array[Vector3] = [player.global_position]
	for cp in get_tree().get_nodes_in_group("companion"):
		near.append(cp.global_position)
	var out := {}
	for c in get_tree().get_nodes_in_group("creature"):
		if c.is_in_group("vehicle") or not c.is_inside_tree() or c.is_queued_for_deletion():
			continue
		if c.hp <= 0.0 and not c.dying():
			continue
		if not c.visible and c.hp > 0.0:
			continue
		var close := false
		for p in near:
			if c.global_position.distance_squared_to(p) < 50.0 * 50.0:
				close = true
				break
		if not close:
			continue
		if c.net_id == 0:
			_net_next += 1
			c.net_id = _net_next
		out[str(c.net_id)] = c.net_state()
	return out


func mob_by_id(id: int) -> Node3D:
	for c in get_tree().get_nodes_in_group("creature"):
		if c.net_id == id and not c.is_queued_for_deletion():
			return c
	return null


## Invitado: pone, mueve y quita las copias según lo que manda el anfitrión.
func sync_mobs(mb: Dictionary) -> void:
	if not _puppet_mode:
		_puppet_mode = true
		for c in get_tree().get_nodes_in_group("creature"):
			if c.get("puppet") != true and not c.is_in_group("vehicle"):
				c.park()
	var seen := {}
	for k in mb:
		var a: Array = mb[k]
		var id := int(k)
		seen[id] = true
		var c = _puppets.get(id)
		if c == null or not is_instance_valid(c) or c.is_queued_for_deletion():
			if int(a[5]) & 2 or not DB.creatures.has(str(a[0])):
				continue
			c = CreatureScript.new()
			c.puppet = true
			c.net_id = id
			c.setup(str(a[0]))
			c.position = Vector3(float(a[1]), 0, float(a[2]))
			c.home = c.position
			c.killed.connect(_on_creature_killed)
			add_child(c)
			_puppets[id] = c
		elif c.hp <= 0.0 and not (int(a[5]) & 2):
			c.revive()
		c.net_apply(a)
	for id in _puppets.keys():
		if not seen.has(id):
			var c = _puppets[id]
			if is_instance_valid(c) and c.hp > 0.0:
				c.queue_free()
			_puppets.erase(id)


## Cada segundo: si ya no manda el anfitrión (se ha ido de la zona o de la sala), vuelven las criaturas propias.
func _check_puppets() -> void:
	if _puppet_mode and not Coop.mobs_from_host():
		_puppet_mode = false
		for id in _puppets:
			if is_instance_valid(_puppets[id]):
				_puppets[id].queue_free()
		_puppets.clear()
		for c in get_children():
			if c.get("parked") == true:
				c.unpark()


## Altura del suelo en un punto (pisos de arriba y escaleras de las casas de dos plantas). Para criaturas y compañeros.
func floor_y_for(gp: Vector3) -> float:
	var fy := 0.0
	for hh in _upper_houses:
		if is_instance_valid(hh):
			var y: float = RouteBuilder.floor_at(hh, gp)
			if y >= 0.0:
				fy = maxf(fy, y)
	return fy


## Por dónde ir de `from` a `to` si alguno está dentro de un edificio con habitaciones (INF = derecho).
func nav_goal(from: Vector3, to: Vector3) -> Vector3:
	if prison != null:   # penal: los de fuera van a los boquetes de la verja
		var fg: Vector3 = prison.fence_goal(from, to)
		if fg != Vector3.INF:
			return fg
	for hh in _nav:
		if is_instance_valid(hh):
			var p: Vector3 = NavRooms.next_point(hh, from, to)
			if p != Vector3.INF:
				return p
	return Vector3.INF


## ---- Rodear edificios por fuera (zonas con habitaciones, p. ej. el penal) ----
## Las criaturas no tienen navegación: por fuera, si un edificio corta la línea hasta su objetivo, van por sus
## esquinas (grafo de visibilidad con las esquinas de cada casa a 1,2 m) y a las casas sin habitaciones se entra por
## su puerta. Las esquinas que se ven entre sí se calculan una vez por zona (`_obst_graph`).
var _obst: Array = []         # [casa, mitad (Vector2), puerta local (Vector2) o INF si tiene habitaciones]
var _obst_nodes: Array = []   # esquinas en el mundo (Vector2)
var _obst_vis: Array = []     # _obst_vis[i] = índices de esquinas visibles desde la i
var _obst_for: Array = []


func _obst_graph() -> void:
	if _obst_for == _houses:
		return
	_obst_for = _houses.duplicate()
	_obst.clear()
	_obst_nodes.clear()
	for hh in _houses:
		if not is_instance_valid(hh) or not hh.has_meta("half"):
			continue
		var half: Vector2 = hh.get_meta("half")
		var lay: Dictionary = NavRooms.layout_of(hh)
		var door := Vector2.INF
		if lay.get("rooms", []).is_empty():
			var dr: Array = lay.get("door", [-0.6, 0.6])
			door = Vector2((float(dr[0]) + float(dr[1])) / 2.0, -half.y)
		_obst.append([hh, half, door])
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var gp: Vector3 = hh.to_global(Vector3(sx * (half.x + 1.2), 0, sz * (half.y + 1.2)))
				var p2 := Vector2(gp.x, gp.z)
				if _inside_obst(p2, 0.3) == -1:
					_obst_nodes.append(p2)
	_obst_vis.clear()
	for i in _obst_nodes.size():
		var vis := []
		for j in _obst_nodes.size():
			if i != j and _seg_clear(_obst_nodes[i], _obst_nodes[j], -1, -1):
				vis.append(j)
		_obst_vis.append(vis)


## Índice del edificio que contiene el punto (con margen), o -1.
func _inside_obst(p: Vector2, pad: float) -> int:
	for k in _obst.size():
		var hh: Node3D = _obst[k][0]
		if not is_instance_valid(hh):
			continue
		var lp := hh.to_local(Vector3(p.x, 0, p.y))
		var half: Vector2 = _obst[k][1]
		if absf(lp.x) < half.x + pad and absf(lp.z) < half.y + pad:
			return k
	return -1


## ¿El tramo a-b no atraviesa ningún edificio (salvo `skip_a`/`skip_b`)? Casas algo encogidas: rozar la pared no cuenta.
func _seg_clear(a: Vector2, b: Vector2, skip_a: int, skip_b: int) -> bool:
	for k in _obst.size():
		if k == skip_a or k == skip_b:
			continue
		var hh: Node3D = _obst[k][0]
		if not is_instance_valid(hh):
			continue
		var la := hh.to_local(Vector3(a.x, 0, a.y))
		var lb := hh.to_local(Vector3(b.x, 0, b.y))
		# con el grosor del que anda (+0,4 m); si un extremo ya está pegado a la pared, solo cuenta meterse dentro
		var h0: Vector2 = _obst[k][1]
		var pad := 0.4
		for lp in [la, lb]:
			if absf(lp.x) < h0.x + 0.4 and absf(lp.z) < h0.y + 0.4:
				pad = -0.05
		var half: Vector2 = h0 + Vector2(pad, pad)
		# Liang-Barsky contra el rectángulo de la casa
		var t0 := 0.0
		var t1 := 1.0
		var dx := lb.x - la.x
		var dz := lb.z - la.z
		var ok := true
		for e in [[-dx, la.x + half.x], [dx, half.x - la.x], [-dz, la.z + half.y], [dz, half.y - la.z]]:
			var pp: float = e[0]
			var qq: float = e[1]
			if absf(pp) < 0.00001:
				if qq < 0.0:
					ok = false
					break
			else:
				var r := qq / pp
				if pp < 0.0:
					t0 = maxf(t0, r)
				else:
					t1 = minf(t1, r)
				if t0 > t1:
					ok = false
					break
		if ok:
			return false
	return true


## Siguiente punto por fuera para ir de `from` a `to` (Vector3.INF = se puede ir derecho).
func outdoor_goal(from: Vector3, to: Vector3) -> Vector3:
	_obst_graph()
	if _obst.is_empty():
		return Vector3.INF
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	var ka := _inside_obst(a, -0.3)
	var kb := _inside_obst(b, -0.3)
	# casas sin habitaciones: por su puerta (dentro, a la puerta y fuera; fuera, a la puerta y dentro)
	if ka != -1 and ka != kb and _obst[ka][2] != Vector2.INF:
		var hh: Node3D = _obst[ka][0]
		var dp: Vector2 = _obst[ka][2]
		var inn: Vector3 = hh.to_global(Vector3(dp.x, 0, dp.y + 0.6))
		if a.distance_to(Vector2(inn.x, inn.z)) > 0.6:
			return inn
		return hh.to_global(Vector3(dp.x, 0, dp.y - 1.3))
	if kb != -1 and ka != kb and _obst[kb][2] != Vector2.INF:
		var hh2: Node3D = _obst[kb][0]
		var dp2: Vector2 = _obst[kb][2]
		var outp: Vector3 = hh2.to_global(Vector3(dp2.x, 0, dp2.y - 1.0))
		if a.distance_to(Vector2(outp.x, outp.z)) < 0.7:
			return hh2.to_global(Vector3(dp2.x, 0, dp2.y + 1.0))
		b = Vector2(outp.x, outp.z)
		kb = -1
	if ka != -1:
		return Vector3.INF   # dentro de un edificio con habitaciones: eso lo lleva NavRooms
	if _seg_clear(a, b, -1, kb):
		return Vector3(b.x, 0, b.y) if b != Vector2(to.x, to.z) else Vector3.INF
	# A* por las esquinas
	var n := _obst_nodes.size()
	var g := {}
	var came := {}
	var open := []
	for i in n:
		if _seg_clear(a, _obst_nodes[i], -1, -1):
			g[i] = a.distance_to(_obst_nodes[i])
			came[i] = -1
			open.append(i)
	var closed := {}
	var best := -1
	var best_f := INF
	while not open.is_empty():
		var cur := -1
		var cf := INF
		for i in open:
			var f: float = float(g[i]) + (_obst_nodes[i] as Vector2).distance_to(b)
			if f < cf:
				cf = f
				cur = i
		open.erase(cur)
		closed[cur] = true
		if _seg_clear(_obst_nodes[cur], b, -1, kb):
			var tot: float = float(g[cur]) + (_obst_nodes[cur] as Vector2).distance_to(b)
			if tot < best_f:
				best_f = tot
				best = cur
			if cf >= best_f:
				break
		for j in _obst_vis[cur]:
			if closed.has(j):
				continue
			var nd: float = float(g[cur]) + (_obst_nodes[cur] as Vector2).distance_to(_obst_nodes[j])
			if nd < float(g.get(j, INF)):
				g[j] = nd
				came[j] = cur
				if not open.has(j):
					open.append(j)
	if best == -1:
		return Vector3.INF
	while int(came[best]) != -1:
		best = int(came[best])
	var wp: Vector2 = _obst_nodes[best]
	return Vector3(wp.x, 0, wp.y)


## Invitado en el penal: monta las defensas del anfitrión.
func load_shared_base(list: Array) -> void:
	if base == null:
		return
	if build_mode != "":
		exit_build()
	base.clear_all()
	GS.remote_apply = true
	base.load_list(list)
	GS.remote_apply = false


## Monta (o vuelve a montar al cambiar) la foto del refugio de un amigo de la sala.
func load_visit_base(list: Array) -> void:
	if base == null or _visiting == "":
		return
	if build_mode != "":
		exit_build()
	base.clear_all()
	GS.remote_apply = true   # (si trae piezas antiguas, sus materiales no son tuyos)
	base.load_list(list)
	GS.remote_apply = false
	var mode := Coop.storage_mode()
	for st in base.objects.values():
		st.remote_owner = _visiting
		st.remote_mode = mode
	_unstick()


## Si te has quedado dentro de una pared o un mueble (al llegar, o porque alguien ha construido encima), sales al hueco libre más cercano.
func _unstick() -> void:
	if player == null or not player.is_inside_tree():
		return
	var shape := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.6
	shape.shape = cap
	shape.collision_mask = 1
	shape.exclude = [player.get_rid()]
	var space := get_world_3d().direct_space_state
	var p0 := player.global_position
	for r: float in [0.0, 0.7, 1.2, 1.8, 2.5, 3.3, 4.2, 5.5]:
		for a: int in range(1 if r == 0.0 else 12):
			var p: Vector3 = p0 + Vector3(cos(a * TAU / 12.0), 0, sin(a * TAU / 12.0)) * r
			if base:
				p.y = base.floor_height(p)
			shape.transform = Transform3D(Basis(), p + Vector3(0, 0.95, 0))
			if space.intersect_shape(shape, 1).is_empty():
				if r > 0.0:
					player.global_position = p
					player.reset_physics_interpolation()
					GS.trace("jugador atascado: movido %.1f m" % r)
				return


func _unstick_later() -> void:
	for i in 2:
		await get_tree().physics_frame
	if is_inside_tree():
		_unstick()


## Golpe que no viene de una criatura (fuego amigo).
func hurt_player(dmg: float, msg := "") -> void:
	GS.damage(dmg)
	player.hurt_flash()
	if msg != "":
		GS.message.emit(msg)


## Invitado recién llegado a la sala: aparece donde está el anfitrión.
func goto_host(st: Dictionary) -> void:
	var z := str(st.get("z", ""))
	var p: Array = st.get("p", [0, 0, 0])
	var visit := ""
	if z.begins_with("refugio@"):
		visit = z.trim_prefix("refugio@")
		if visit == Coop.uid:
			visit = ""
		else:
			await Coop.fetch_snapshot(visit)
		z = "refugio"
	if not DB.maps.has(z):
		return
	GS.message.emit("Vas junto a %s" % str(st.get("n", "el anfitrión")))
	go_floor(z, Vector3(float(p[0]) + 1.5, 0, float(p[1]) + 1.0), visit)


## Al abrir el juego tras un rato (más de `away_min` s): resumen de lo que han hecho las estaciones del refugio.
func away_lines(since: float) -> Array:
	var out: Array = []
	for s in get_tree().get_nodes_in_group("station"):
		if s.has_method("away_lines") and is_ancestor_of(s):
			out.append_array(s.away_lines(since))
	var cv := GS.caravan_today()
	if cv != "" and DB.routes.has(cv):
		out.append("La caravana de Ruperto ha acampado hoy en %s" % str(DB.routes[cv].get("name", cv)))
	return out


func _away_report() -> void:
	if GS.testing and not GS.test_away:
		return
	if map_id != "refugio" or GS.away < float(DB.bal("away_min", 600.0)) or hud == null:
		return
	var lines := away_lines(GS.away_from)
	hud.open_away(GS.away, lines)
	GS.trace("resumen al volver: %s fuera, %d líneas" % [GS.span_text(GS.away), lines.size()])
	GS.away = 0.0


func _ready() -> void:
	add_to_group("world")
	# Movimiento suave aunque la pantalla vaya a más (o menos) de 60 fps: el jugador y las
	# criaturas se dibujan interpolados entre pasos de física; lo que se mueve en _process
	# (cámara, interfaz, efectos) no se interpola.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	randomize()
	GS.mark(GS.STEP_ZONE)
	GS.loading = true
	var t0 := Time.get_ticks_msec()
	var world := GS.load_game()
	map_id = GS.current_map
	GS.trace("cargando zona %s" % map_id)
	route = DB.routes.get(map_id, {})
	if route.is_empty():
		map = DB.maps.get(map_id, {})
		if map.has("bunker"):
			map = map.duplicate(true)   # sus criaturas salen de la cuadrícula (_spawn_prefabs)
	else:
		# andando por un camino entre dos zonas (cada vez cambia: no se guarda)
		map = {"name": route.get("name", map_id), "size": float(route["length"]) * 2.0 + 80.0, "seed": hash(map_id),
			"spawn": [0, -4], "night": {"type": "infectado", "count": 2}}
	var sp: Array = map.get("spawn", [1, 1])
	SPAWN = Vector3(float(sp[0]), 0, float(sp[1]))
	rng.seed = int(map.get("seed", 1337))
	_half = float(map.get("size", 90)) / 2.0
	_build_environment()

	hud = HudScript.new()
	add_child(hud)
	hud.build_selected.connect(_on_build_selected)
	hud.build_action.connect(_on_build_action)
	hud.travel_requested.connect(travel_to)
	hud.walk_requested.connect(walk_to)
	hud.edit_look_requested.connect(open_creator)
	hud.new_game_requested.connect(new_game)
	hud.missions_changed.connect(_on_missions_changed)
	hud.set_location(map_id)

	player = PlayerScript.new()
	player.position = SPAWN
	player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	add_child(player)
	hud.add_minimap(self)

	var base_half := float(map.get("base_half", 0))
	if base_half > 0.0 or float(map.get("defense_half", 0)) > 0.0:
		base = BaseScript.new(base_half if base_half > 0.0 else float(map["defense_half"]))
		if base_half <= 0.0:   # pueblo: defensas para la mega horda
			base.town = map_id
			base.load_town_mask(map_id)
		add_child(base)
		base.drop_items.connect(func(pos: Vector3, items: Array): spawn_bag(pos, items, false))
		base.changed.connect(func(): _dirty = maxf(_dirty, 0.0))

	if route.is_empty():
		_spawn_prefabs()
		GS.trace("  edificios y cajas")
		_spawn_resources(base_half + 2.0 if base_half > 0.0 else 5.0)
		GS.trace("  recursos")
		_spawn_creatures()
		GS.trace("  criaturas")
		_houses = get_tree().get_nodes_in_group("casa")
		_upper_houses = _houses.filter(func(hh): return hh.has_meta("upper"))
		_nav = _houses.filter(func(hh): return not NavRooms.layout_of(hh).get("rooms", []).is_empty())
	else:
		_build_route()
		GS.trace("  camino montado")
	_spawn_horse()
	_spawn_dog()
	_spawn_caravan()
	_caravan_rumor()
	spawn_mission_items()

	GS.died.connect(_on_player_died)
	GS.inventory_changed.connect(func(): _dirty = maxf(_dirty, 0.0))
	if not world.is_empty() and route.is_empty():
		_load_world(world)
	if map_id == "refugio":
		_unstick_later()
	daynight = DayNightScript.new()
	daynight.indoor = bool(map.get("indoor", false))   # búnker: siempre a oscuras, con linterna y sin lluvia
	add_child(daynight)
	daynight.setup(_env, _sun, player)
	_update_clock()
	_spawn_people()
	if not GS.pending_drop.is_empty():
		spawn_bag(player.global_position + Vector3(1.2, 0, 0.6), GS.pending_drop, true)
		GS.pending_drop = []
		GS.message.emit("Ahora llevas 8 bolsillos: lo que no cabía está en una bolsa a tu lado")
	camera.global_position = player.global_position + CAM_OFF * zoom()
	_update_camera(1.0)
	GS.message.emit(str(map.get("name", "")))
	GS.visit(map_id)
	apply_view_ranges(self)
	for sec in [["central_reactor", "reactor"], ["barco_maquinas", "barco"], ["mina_2", "mina"]]:   # logros: secretos del valle
		if map_id == sec[0]:
			GS.stat_mark("secrets", sec[1])
	GS.trace("zona %s lista en %d ms" % [map_id, Time.get_ticks_msec() - t0])
	GS.trace(load("res://scripts/ui/settings_screen.gd").graphics_line())
	GS.loaded()
	_away_report.call_deferred()
	if not Coop.host_seen.is_connected(goto_host):
		Coop.host_seen.connect(goto_host)
	if not Coop.vote_changed.is_connected(_on_vote):
		Coop.vote_changed.connect(_on_vote)
	if not GS.mission_done.is_connected(_on_mission_scene):
		GS.mission_done.connect(_on_mission_scene)
	if not GS.item_used.is_connected(_on_item_gesture):
		GS.item_used.connect(_on_item_gesture)
	if not Coop.friend_said.is_connected(_on_friend_said):
		Coop.friend_said.connect(_on_friend_said)
	if hud and hud.tutorial:   # consejo de primera vez de la zona (si es un camino, no)
		hud.tutorial.tip("zona:" + map_id)
	if GS.zone_change:
		GS.zone_change = false
		_warmup.call_deferred()
	if not GS.created and not GS.testing:
		open_creator()
	if not GS.testing:
		_auto_report.call_deferred()


## Si la partida anterior se colgó y Firebase está configurado, manda ese registro solo (una vez por cuelgue).
func _auto_report() -> void:
	if not Cloud.configured() or not bool(SFX.settings.get("cloud_reports", true)) or not FileAccess.file_exists(GS.HANG_LOG):
		return
	var mark := str(FileAccess.get_modified_time(GS.HANG_LOG))
	var st := Cloud._load_state()
	if str(st.get("hang_sent", "")) == mark:
		return
	var why: String = await Cloud.send_log(get_tree(), FileAccess.get_file_as_string(GS.HANG_LOG), true)
	if why == "":
		st["hang_sent"] = mark
		Cloud._save_state()
		GS.trace("cuelgue anterior enviado")


## Recién llegado de otra zona: sigue la pantalla de carga mientras se dibuja una vez cada material de la zona
## delante de la cámara (tapado por la pantalla). Así el móvil prepara los efectos ahora y no da tirones la primera
## vez que aparece cada cosa. El juego queda en pausa mientras tanto.
func _warmup() -> void:
	if hud == null:
		return
	hud.show_loading("", map_id)
	hud.loading.process_mode = Node.PROCESS_MODE_ALWAYS
	hud.loading.set_progress(0.55, "Preparando efectos")
	get_tree().paused = true
	var t0 := Time.get_ticks_msec()
	var mats := warmup_materials()
	var holder := Node3D.new()
	holder.name = "Precarga"
	holder.process_mode = Node.PROCESS_MODE_ALWAYS
	camera.add_child(holder)
	holder.position = Vector3(0, 0, -2.0)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.04, 0.04)
	var per := 24
	var i := 0
	while i < mats.size():
		for c in holder.get_children():
			c.queue_free()
		for k in per:
			if i >= mats.size():
				break
			var mi := MeshInstance3D.new()
			mi.mesh = quad
			mi.material_override = mats[i]
			mi.position = Vector3(-0.5 + (k % 6) * 0.2, -0.3 + (k / 6) * 0.15, 0)
			holder.add_child(mi)
			i += 1
		hud.loading.set_progress(0.55 + 0.45 * float(i) / maxf(mats.size(), 1.0), "Preparando efectos")
		await get_tree().process_frame
	await get_tree().process_frame
	holder.queue_free()
	GS.trace("  efectos preparados: %d materiales en %d ms" % [mats.size(), Time.get_ticks_msec() - t0])
	get_tree().paused = false
	if hud.loading:
		var tw: Tween = hud.loading.create_tween()
		tw.tween_property(hud.loading, "modulate:a", 0.0, 0.25)
		await tw.finished
	hud.hide_loading()


## Materiales distintos que usa la zona (mallas y mallas repetidas), para la precarga.
func warmup_materials() -> Array:
	var seen := {}
	var out: Array = []
	for g in find_children("*", "GeometryInstance3D", true, false):
		var list: Array = []
		if g.material_override:
			list.append(g.material_override)
		var mesh: Mesh = null
		if g is MeshInstance3D:
			mesh = (g as MeshInstance3D).mesh
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
			mesh = (g as MultiMeshInstance3D).multimesh.mesh
		if mesh:
			for si in mesh.get_surface_count():
				var m := mesh.surface_get_material(si)
				if m:
					list.append(m)
		for m in list:
			if m is Material and not seen.has(m):
				seen[m] = true
				out.append(m)
	return out


## Primer arranque: pantalla de creación del superviviente (el juego espera).
func open_creator() -> void:
	creator = CreatorScript.new()
	add_child(creator)
	get_tree().paused = true
	GS.ticks = 0   # el mundo espera: que el vigilante no lo tome por un cuelgue
	creator.finished.connect(func():
		get_tree().paused = false
		creator.queue_free()
		creator = null
		save()
		GS.message.emit("Bienvenido, %s" % GS.player_name))


## Borra la partida y empieza de cero (ajustes).
func new_game() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	get_tree().paused = false
	if get_tree().current_scene == self:
		get_tree().reload_current_scene()


# ------------------------------------------------------------ construcción

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("2c3a2e")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b8c4b0")
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_light_color = Color("3b4a3c")
	env.fog_density = 0.012
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_env = env

	var sun := DirectionalLight3D.new()
	_sun = sun
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)

	if not route.is_empty():
		camera = Camera3D.new()
		camera.fov = 50
		camera.far = 120
		camera.near = 0.5   # la cámara va a ≥8 m: más precisión de profundidad (menos destellos en el móvil)
		add_child(camera)
		return   # el camino trae su propio suelo (RouteBuilder)
	env.fog_density = float(map.get("fog", 0.012))
	# suelo: una sola malla con shader (antes 40 parches planos a la misma altura que se pisaban y daban destellos)
	var theme := Terrain.theme_for(map)
	add_child(Terrain.ground(_half * 2.0 + 30.0, theme))
	if theme.has("scatter"):   # matas, piedrecitas, hojas… (con su propio generador: no mueve el resto)
		var srng := RandomNumberGenerator.new()
		srng.seed = hash(map_id + "detalle")
		var tmask := Terrain.mask(map_id)
		var bh := float(map.get("base_half", 0)) + 1.0   # el refugio (lo que construye el jugador) va limpio
		Terrain.scatter(self, _half, theme, srng, func(p: Vector3) -> bool:
			return water_depth(p) == 0 and not Terrain.masked(tmask, p) and not (bh > 1.0 and absf(p.x) < bh and absf(p.z) < bh))
	for i in 200:   # los parches gastaban 200 números del generador: se gastan igual para no mover árboles ni rocas
		rng.randf()
	camera = Camera3D.new()
	camera.fov = 50
	camera.far = 120
	camera.near = 0.5   # la cámara va a ≥8 m: más precisión de profundidad (menos destellos en el móvil)
	add_child(camera)


func _free_spot(min_dist: float, avoid_center: float, square := true) -> Vector3:
	for attempt in 60:
		var p := Vector3(rng.randf_range(-_half + 2, _half - 2), 0, rng.randf_range(-_half + 2, _half - 2))
		var rel := p - SPAWN
		var inside := maxf(absf(rel.x), absf(rel.z)) < avoid_center if square else rel.length() < avoid_center
		if inside:
			continue
		var ok := water_depth(p) == 0   # nada de árboles ni infectados en el agua
		for k in _keepout:
			if p.distance_to(k[0]) < float(k[1]):
				ok = false
				break
		if not ok:
			continue
		for q in _placed:
			if p.distance_to(q) < min_dist:
				ok = false
				break
		if ok:
			_placed.append(p)
			return p
	var fallback := Vector3(_half - 3, 0, rng.randf_range(-_half + 3, _half - 3))
	_placed.append(fallback)
	return fallback


## Agua de las marismas (maps.json "water"): círculos [x, z, radio] de agua honda y poco honda,
## islotes secos dentro y una pasarela de tablas. 0 = seco, 1 = poco honda, 2 = honda.
func water_depth(p: Vector3) -> int:
	var w: Dictionary = map.get("water", {})
	if w.is_empty():
		return 0
	for c in w.get("islands", []):
		if Vector2(p.x - float(c[0]), p.z - float(c[1])).length() < float(c[2]):
			return 0
	var bw: Array = w.get("boardwalk", [])
	if bw.size() == 2 and _on_segment(p, bw[0], bw[1], 1.0):
		return 0
	for r in w.get("dry", []):   # muelles, pasarela y cubierta del barco (Puerto)
		if _in_rect(p, r):
			return 0
	for c in w.get("deep", []):
		if Vector2(p.x - float(c[0]), p.z - float(c[1])).length() < float(c[2]):
			return 2
	if _in_rect(p, w.get("sea", [])):
		return 2
	for c in w.get("shallow", []):
		if Vector2(p.x - float(c[0]), p.z - float(c[1])).length() < float(c[2]):
			return 1
	if _in_rect(p, w.get("sea_shallow", [])):
		return 1
	return 0


static func _in_rect(p: Vector3, r: Array) -> bool:
	return r.size() == 4 and p.x >= float(r[0]) and p.x <= float(r[2]) and p.z >= float(r[1]) and p.z <= float(r[3])


static func _on_segment(p: Vector3, a: Array, b: Array, half_w: float) -> bool:
	var pa := Vector2(p.x - float(a[0]), p.z - float(a[1]))
	var ab := Vector2(float(b[0]) - float(a[0]), float(b[1]) - float(a[1]))
	var t := clampf(pa.dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
	return (pa - ab * t).length() < half_w


static func _disc(r: float, h: float) -> CylinderMesh:
	var c := Builder.cyl(r, r, h)
	c.radial_segments = 40
	return c


func _build_water() -> void:
	var w: Dictionary = map.get("water", {})
	if w.is_empty():
		return
	var node := Node3D.new()
	node.name = "Agua"
	add_child(node)
	var shallow := Color("5a8476")
	var deep := Color("2f5a62")
	for k in [["sea_shallow", Color("5f9a94"), 0.035], ["sea", Color("2a5a6e"), 0.05]]:   # el mar (Puerto): rectángulos
		var r: Array = w.get(k[0], [])
		if r.size() == 4:
			var size := Vector3(float(r[2]) - float(r[0]) + 60.0, 0.04, float(r[3]) - float(r[1]) + (60.0 if k[0] == "sea" else 0.0))
			var ctr := Vector3((float(r[0]) + float(r[2])) / 2.0, float(k[2]), (float(r[1]) + float(r[3])) / 2.0 + (30.0 if k[0] == "sea" else 0.0))
			node.add_child(Builder.part(Builder.box(size), k[1], ctr))
			if k[0] == "sea_shallow":   # espuma en la orilla
				node.add_child(Builder.part(Builder.box(Vector3(size.x, 0.045, 0.5)), Color("e6efe9"), Vector3(ctr.x, 0.04, float(r[1]) + 0.25)))
	for c in w.get("shallow", []):
		node.add_child(Builder.part(_disc(float(c[2]), 0.04), shallow, Vector3(float(c[0]), 0.03, float(c[1]))))
		node.add_child(Builder.part(_disc(float(c[2]) + 0.6, 0.02), Color("4a4630"), Vector3(float(c[0]), 0.015, float(c[1]))))
	for c in w.get("deep", []):
		node.add_child(Builder.part(_disc(float(c[2]), 0.04), deep, Vector3(float(c[0]), 0.05, float(c[1]))))
	for c in w.get("islands", []):
		node.add_child(Builder.part(_disc(float(c[2]) + 0.2, 0.2), Color("5a5a3a"), Vector3(float(c[0]), 0.08, float(c[1]))))
	# juncos y eneas en las orillas
	var rr := RandomNumberGenerator.new()
	rr.seed = int(map.get("seed", 1))
	for c in w.get("shallow", []):
		var rad := float(c[2])
		for k in int(rad * 1.6):
			var a := rr.randf() * TAU
			var d := rad + rr.randf_range(-1.2, 0.8)
			var base := Vector3(float(c[0]) + cos(a) * d, 0, float(c[1]) + sin(a) * d)
			for i in 4:
				var h := rr.randf_range(0.7, 1.4)
				var reed := Builder.part(Builder.box(Vector3(0.04, h, 0.04)), Color("7a8a4a").darkened(rr.randf() * 0.2), base + Vector3(rr.randf_range(-0.3, 0.3), h / 2.0, rr.randf_range(-0.3, 0.3)))
				reed.rotation.z = rr.randf_range(-0.2, 0.2)
				node.add_child(reed)
				if i == 0:
					node.add_child(Builder.part(Builder.box(Vector3(0.07, 0.2, 0.07)), Color("5a3e26"), reed.position + Vector3(0, h / 2.0 - 0.1, 0)))
	# pasarela de tablas (llega hasta el agua honda; el islote queda al otro lado)
	var bw: Array = w.get("boardwalk", [])
	if bw.size() == 2:
		var a := Vector3(float(bw[0][0]), 0, float(bw[0][1]))
		var b := Vector3(float(bw[1][0]), 0, float(bw[1][1]))
		var n := int(a.distance_to(b) / 0.45)
		var dir := (b - a).normalized()
		for k in n:
			var pl := Builder.part(Builder.box(Vector3(1.6, 0.06, 0.38)), Color("7a5a3a").darkened(0.08 * (k % 3)), a + dir * (k * 0.45) + Vector3(0, 0.22, 0))
			pl.rotation.y = atan2(dir.x, dir.z)
			node.add_child(pl)
		for k in int(n / 4) + 1:
			for sd in [-0.75, 0.75]:
				var post_p: Vector3 = a + dir * (k * 1.8) + dir.cross(Vector3.UP) * sd
				node.add_child(Builder.part(Builder.cyl(0.06, 0.06, 0.6), Color("4a3a26"), post_p + Vector3(0, 0.2, 0)))
	Builder.merge(node)
	_keepout.append_array(w.get("deep", []).map(func(c): return [Vector3(float(c[0]), 0, float(c[1])), float(c[2]) + 1.0]))


## Lo recogido sale volando del suelo a la mochila (icono del objeto y cantidad).
func fly_icon(item_id: String, from: Vector3, qty := 1) -> void:
	var tex := DB.item_icon(item_id)
	if tex == null or player == null:
		return
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.no_depth_test = true
	sp.pixel_size = 0.55 / float(maxi(tex.get_width(), 1))
	sp.render_priority = 10
	add_child(sp)
	sp.global_position = from + Vector3(0, 0.4, 0)
	if qty > 1:
		var l := Label3D.new()
		l.text = "+%d" % qty
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.font_size = 48
		l.pixel_size = 0.006
		l.outline_size = 10
		l.position = Vector3(0.3, -0.2, 0)
		sp.add_child(l)
	var tw := sp.create_tween()
	tw.tween_property(sp, "global_position", from + Vector3(0, 1.4, 0), 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(k: float):
		if is_instance_valid(player):
			sp.global_position = (from + Vector3(0, 1.4, 0)).lerp(player.global_position + Vector3(0, 1.2, 0), k)
			sp.scale = Vector3.ONE * lerpf(1.0, 0.4, k), 0.0, 1.0, 0.35)
	tw.tween_callback(sp.queue_free)


var _edge_cd := 0.0


## Al llegar andando al borde de la zona se abre el mapa (para ir a otro sitio, andando o viajando);
## el jugador vuelve un paso atrás para que no se abra otra vez sin querer.
func _check_zone_edge(delta: float) -> void:
	if map.get("indoor", false):
		return   # bajo tierra no hay borde: se sale por la escalera
	_edge_cd = maxf(_edge_cd - delta, 0.0)
	var p: Vector3 = player.global_position
	var lim := _half - 1.2
	if _edge_cd > 0.0 or hud.any_panel_open() or build_mode != "":
		return
	if absf(p.x) < lim and absf(p.z) < lim:
		return
	_edge_cd = 2.5
	var back := Vector3(-signf(p.x) if absf(p.x) >= lim else 0.0, 0, -signf(p.z) if absf(p.z) >= lim else 0.0)
	player.global_position = p + back * 2.0
	player.reset_physics_interpolation()
	GS.trace("borde de la zona %s: se abre el mapa" % map_id)
	hud.open_map()


var _last_dry := Vector3.ZERO
var _water_msg := 0.0


## Cada fotograma: el agua frena y en la honda no se entra sin traje de buzo.
func _update_water(delta: float) -> void:
	var d := water_depth(player.global_position)
	_water_msg = maxf(_water_msg - delta, 0.0)
	if d == 2 and not GS.can_dive():
		player.global_position = _last_dry
		player.velocity = Vector3.ZERO
		if _water_msg <= 0.0:
			_water_msg = 3.0
			GS.message.emit("El agua cubre demasiado: necesitas un traje de buzo")
		d = 1
	elif d < 2:
		_last_dry = player.global_position
	player.terrain_mult = 1.0 if d == 0 else float(DB.bal("water_deep_speed" if d == 2 else "water_shallow_speed", 0.7))


func _spawn_prefabs() -> void:
	_town_refill_check()   # antes de los muebles: si el pueblo se ha vuelto a llenar, sus casas también
	_build_water()
	_build_radiation()
	if map.has("railyard"):   # Estación de tren y andén de la Central: vías, andén, vagones
		_keepout.append_array(RailYard.build(self, map["railyard"]))
	if map.has("plant"):   # Central Nuclear: reactor, torres de refrigeración, turbinas, valla
		_keepout.append_array(NuclearPlant.build(self, map["plant"]))
	if map.has("town"):   # Valdecruces: calles, plaza, barricadas, autobús, campanario
		_keepout.append_array(GhostTown.build(self, map["town"]))
	_spawn_train()
	if map.has("bunker"):   # planta del búnker: paredes, puertas con tarjeta, escaleras, cajas y quién la guarda
		var bk: Dictionary = Bunker.build(self, map["bunker"], map_id)
		for cb in bk["containers"]:
			_zone_container(str(cb[0]), cb[1], str(cb[2]), rng)
		for rs in bk.get("resources", []):   # mina: vetas en su casilla
			var node := ResourceScript.new()
			node.setup(str(rs[0]))
			node.position = rs[1]
			node.rotation.y = rng.randf_range(0, TAU)
			add_child(node)
		var bd: Variant = GS.cleared.get("barras|" + map_id)
		var broken: Array = bd["list"] if bd is Dictionary and GS.now() - float(bd.get("t", 0.0)) < float(DB.bal("rods_reset_seconds", 86400)) else []
		var ri := 0
		for rp in bk.get("rods", []):   # sótano del reactor: barras que curan al guardián (rotas, se quedan rotas un día)
			var rod := ReactorRod.new()
			rod.name = "Barra%d" % ri
			if ri in broken:
				rod.hp = 0.0
			rod.position = rp
			add_child(rod)
			_keepout.append([rod.position, 1.5])
			ri += 1
		_caveins.clear()
		for cv in bk.get("caveins", []):
			_caveins.append({"p": cv, "t": rng.randf_range(4.0, 12.0), "warn": -1.0})
		var crs: Array = map.get("creatures", []).duplicate()
		for e in bk["enemies"]:
			crs.append({"type": e[0], "at": [e[1].x, e[1].z], "exact": true, "respawn": map.get("respawn", [86400, 108000])})
		map["creatures"] = crs
	if map.has("harbor"):   # Puerto de la Caleta: muelles, barco, faro, barcas y sitios de pesca
		var hcfg: Dictionary = (map["harbor"] as Dictionary).duplicate()
		if map.get("repairs", {}).has("faro"):
			hcfg["lit"] = GS.repair_done("faro")
		if map.get("repairs", {}).has("barco"):
			hcfg["ship_fixed"] = GS.repair_done("barco")
		_keepout.append_array(Harbor.build(self, hcfg))
		if hcfg.get("lit", false) and map.get("repairs", {}).has("faro"):
			_lighthouse_beam(hcfg.get("lighthouse", [0, 0]))
		for f in map["harbor"].get("fish", []):
			var spot := FishSpot.new()
			spot.position = Vector3(float(f[0]), 0, float(f[1]))
			add_child(spot)
	if map.has("bunker_hatch"):   # Base Centinela: la escotilla que baja al búnker
		var hp_: Array = map["bunker_hatch"]
		var hatch := BunkerStairs.new()
		hatch.setup_hatch(str(map.get("bunker_to", "bunker_1")), str(map.get("hatch_style", "bunker")))
		hatch.position = Vector3(float(hp_[0]), 0, float(hp_[1]))
		add_child(hatch)
		_keepout.append([hatch.position, 4.0])
	# poblado amurallado (La Atalaya): empalizada, torres con arqueros, casas, huertos
	if map.has("settlement"):
		var marks: Array = []
		_keepout.append_array(Settlement.build(self, map["settlement"], marks, map_id, false))
		for g in get_tree().get_nodes_in_group("town_gate"):
			_town_gate = g
		var k := 0
		for m in marks:   # muebles de las casas del poblado: se registran y se rellenan cada día
			if DB.containers.has(str(m.get_meta("tipo"))):
				_zone_container(str(m.get_meta("tipo")), (m as Node3D).global_transform, "%s|p%d" % [map_id, k], rng)
			k += 1
			m.queue_free()
		if map["settlement"].has("stable"):   # cuadra con caballos (se cogen con confianza)
			_stalls = Settlement.build_stable(self, map["settlement"]["stable"])
			_keepout.append([Vector3(float(map["settlement"]["stable"]["pos"][0]), 0, float(map["settlement"]["stable"]["pos"][1])), 6.0])
			_fill_stable()
		var sto: Array = map["settlement"].get("storage", [])
		if sto.size() == 3:   # tu baúl en el poblado: lo que guardas se queda para siempre
			var tf := Transform3D(Basis(Vector3.UP, float(sto[2]) * PI / 2.0), Vector3(float(sto[0]), 0, float(sto[1])))
			_zone_container("baul_atalaya", tf, "%s|baul" % map_id, rng)
	if map.has("raider_town"):   # El Desguace: el pueblo de los Chatarreros
		_keepout.append_array(RaiderTown.build(self, map["raider_town"]))
	if map.has("prison"):   # Penal de Sierra Quebrada (Motín en el Penal)
		_keepout.append_array(Prison.build(self, map["prison"]))
	if map.has("camp"):   # Base Centinela: valla con un tramo caído, puerta cerrada y torres
		Settlement.build_camp(self, map["camp"])
		var sv: Dictionary = map["camp"].get("survivors", {})
		if not sv.is_empty():   # recinto de los supervivientes: se abre al limpiar la base
			_camp_gate = Settlement.build_survivors(self, sv, map_id, bool(GS.cleared.get(map_id, false)))
			var ars: Array = sv.get("arsenal", [])
			if ars.size() == 3:
				_zone_container("arsenal_centinela", Transform3D(Basis(Vector3.UP, float(ars[2]) * PI / 2.0), Vector3(float(ars[0]), 0, float(ars[1]))), "%s|arsenal" % map_id, rng)
	# casas por dentro con sus muebles registrables (barracones, puesto de mando...)
	for h in map.get("houses", []):
		var lay := str(h[0])
		var hn := Node3D.new()
		hn.position = Vector3(float(h[1]), 0, float(h[2]))
		hn.rotation_degrees.y = float(h[3]) * 90.0
		add_child(hn)
		var hs := RouteBuilder.layout_size(lay)
		var casa := RouteBuilder.house(hn, hs.x, hs.y, Color(str(h[4])) if h.size() > 4 else Color("b9a684"),
			Color(str(h[5])) if h.size() > 5 else Color("7a3a2a"), false, lay)
		_keepout.append([hn.position, maxf(hs.x, hs.y) * 0.75])
		var mk := 0
		for m in casa.find_children("*", "Marker3D", true, false):
			if m.has_meta("tipo") and DB.containers.has(str(m.get_meta("tipo"))):
				_zone_container(str(m.get_meta("tipo")), (m as Node3D).global_transform, "%s|h%d.%d" % [map_id, _houses_n, mk], rng)
			mk += 1
			m.queue_free()
		_houses_n += 1
	# quien te pide arreglar algo (Marina, la farera; Andrés, el patrón)
	var reps: Dictionary = map.get("repairs", {})
	for rk in reps:
		var rc: Dictionary = reps[rk]
		var rp: Array = rc.get("npc", {}).get("pos", [0, 0])
		var spot := RepairSpot.new()
		spot.setup(str(rk), rc)
		spot.position = Vector3(float(rp[0]), 0, float(rp[1]))
		add_child(spot)
		_keepout.append([spot.position, 2.5])
	# puestos de los comerciantes (estaciones de cambio, fuera de la construcción)
	for st in map.get("stations", []):
		if st.has("needs_repair") and not GS.repair_done(str(st["needs_repair"])):
			continue   # el mercader del muelle no vuelve hasta que se enciende el faro
		var sp: Array = st.get("pos", [0, 0])
		var node := StationScript.new()
		node.stage = DB.station_phases(str(st["id"])).size()
		node.setup(str(st["id"]), int(st.get("level", 1)), "z|%s" % st["id"], int(st.get("rot", 0)))
		node.position = Vector3(float(sp[0]), 0, float(sp[1]))
		add_child(node)
		_keepout.append([node.position, 3.0])
	for pf in map.get("prefabs", []):
		var pos_a: Array = pf.get("pos", [0, 0])
		var pos := Vector3(float(pos_a[0]), 0, float(pos_a[1]))
		var rot := int(pf.get("rot", 0))
		var kind := str(pf.get("type", ""))
		var node: Node3D
		if kind == "pozo":
			node = WellScript.new()
			node.add_to_group("obstacle")
		elif kind != "":   # "" = solo contenedores sueltos (coche abandonado, superviviente muerto)
			node = Builder.prefab(kind)
		if node:
			node.position = pos
			node.rotation_degrees.y = rot * 90.0
			add_child(node)
		_keepout.append([pos, 2.5 if kind == "pozo" else (6.5 if kind != "" else 4.0)])
		for c in pf.get("containers", []):
			var off: Array = c.get("offset", [0, 0])
			var local := Vector3(float(off[0]), 0, float(off[1])).rotated(Vector3.UP, deg_to_rad(rot * 90.0))
			var box := ContainerScript.new()
			box.setup(str(c["type"]), rng)
			box.position = pos + local
			box.rotation_degrees.y = rot * 90.0
			add_child(box)


func _spawn_resources(avoid: float) -> void:
	var res: Dictionary = map.get("resources", {})
	for kind in res:
		if not DB.resources.has(kind):
			push_error("Recurso desconocido en el mapa: %s" % kind)
			continue
		for i in int(res[kind]):
			var node := ResourceScript.new()
			node.setup(str(kind))
			node.position = _free_spot(2.2, avoid)
			node.rotation.y = rng.randf_range(0, TAU)
			add_child(node)


func _spawn_creatures() -> void:
	var gi := -1
	for g in map.get("creatures", []):
		gi += 1
		var kind := str(g["type"])
		if not DB.creatures.has(kind):
			push_error("Criatura desconocida en el mapa: %s" % kind)
			continue
		var size: Array = g.get("size", [1, 1])
		var points: Array = []
		if g.get("on_towers", false):   # vigías en lo alto de las torres del Desguace
			for t in map.get("raider_town", {}).get("towers", []):
				points.append([float(t[0]), float(t[1]), 5.1])
		var ngroups := points.size() if not points.is_empty() else int(g.get("groups", 1))
		if g.get("horde", false) and town_empty():
			continue   # pueblo limpio: las hordas no vuelven hasta que se llene
		for i in ngroups:
			var center := _free_spot(3.0, float(g.get("min_dist", 20)), false)
			if g.has("at"):   # un sitio fijo (el sargento guarda la puerta de los supervivientes)
				center = Vector3(float(g["at"][0]), 0, float(g["at"][1]))
			if g.has("area"):   # dentro de un rectángulo (los Chatarreros dentro de su muralla)
				var ar: Array = g["area"]
				center = Vector3(rng.randf_range(float(ar[0]), float(ar[2])), 0, rng.randf_range(float(ar[1]), float(ar[3])))
			if not points.is_empty():
				center = Vector3(float(points[i][0]), float(points[i][2]), float(points[i][1]))
			for j in (1 if not points.is_empty() else rng.randi_range(int(size[0]), int(size[1]))):
				var c := CreatureScript.new()
				c.setup(kind)
				c.home = center if not points.is_empty() or g.get("exact", false) else center + Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2))
				c.position = c.home
				c.killed.connect(_on_creature_killed)
				add_child(c)
				if g.get("horde", false):
					c.set_meta("horde", true)
					c.add_to_group("horde")
				if g.has("respawn"):
					# vuelve con el reloj real (también con el juego cerrado): ver _on_creature_killed
					var rkey := "%d_%d" % [gi, j] if points.is_empty() else "%d_t%d" % [gi, i]
					c.set_meta("respawn_key", rkey)
					c.set_meta("respawn_range", g["respawn"])
					var left := float(GS.dead_until.get(GS.current_map, {}).get(rkey, 0.0)) - GS.now()
					if left > 0.0:
						c.visible = false
						c.process_mode = Node.PROCESS_MODE_DISABLED
						_respawns.append({"c": c, "t": left})


func spawn_bag(pos: Vector3, items: Array, is_player: bool, pile := false) -> Node3D:
	var bag := BagScript.new()
	bag.setup(items, is_player, pile)
	bag.position = Vector3(pos.x, 0, pos.z)
	add_child(bag)
	return bag


# ------------------------------------------------------------------- bucle

var _ride_last := Vector3.INF
var _companions: Dictionary = {}   # uid -> Companion (amigos de la sala en esta zona)


## Juego con un amigo: crea, mueve y quita su personaje según lo que llega de la sala (Coop.players).
func update_companions() -> void:
	var here: Dictionary = {}
	var mine := Coop.zone_key()
	for u in Coop.players:
		var st: Dictionary = Coop.players[u]
		var z := str(st.get("z", ""))
		if z != mine and not (z == GS.current_map and GS.current_map != "refugio"):
			continue
		here[u] = true
		var c: Companion = _companions.get(u)
		if c == null or not is_instance_valid(c):
			c = Companion.new()
			c.setup(u, st)
			add_child(c)
			_companions[u] = c
		c.apply(st)
	for u in _companions.keys():
		if not here.has(u):
			if is_instance_valid(_companions[u]):
				_companions[u].queue_free()
			_companions.erase(u)


func _on_friend_said(who: String, msg: String) -> void:
	for c in _companions.values():
		if is_instance_valid(c) and str(Coop.players.get(c.uid, {}).get("n", "")) == who:
			c.show_say(msg)
var _caveins: Array = []   # mina: techos que se derrumban [{p, t (s hasta el aviso), warn (s hasta que caen)}]
const CAVEIN_RADIUS := 2.2
const CAVEIN_DAMAGE := 25.0


## Mina: cada pocos segundos un techo agrietado cruje (aviso y temblor de cámara) y, al poco, caen piedras.
## Si el jugador sigue debajo pierde vida. Solo se activan con el jugador cerca (no gastan si no).
func _update_caveins(delta: float) -> void:
	if _caveins.is_empty() or player == null:
		return
	for cv in _caveins:
		var near := Vector2(player.global_position.x - cv["p"].x, player.global_position.z - cv["p"].z).length()
		if cv["warn"] >= 0.0:
			cv["warn"] -= delta
			if cv["warn"] <= 0.0:
				cv["warn"] = -1.0
				cv["t"] = rng.randf_range(10.0, 18.0)
				_cavein_fall(cv["p"])
				if near < CAVEIN_RADIUS and not GS.dead:
					GS.damage(CAVEIN_DAMAGE)
					GS.message.emit("¡Te han caído piedras encima!")
			continue
		if near > 9.0:
			continue
		cv["t"] -= delta
		if cv["t"] <= 0.0:
			cv["warn"] = 1.4
			SFX.play("golpe", -6.0)
			if near < 6.0:
				GS.message.emit("¡Cruje el techo! Apártate")
				player.shake = maxf(player.shake, 0.35)


func _cavein_fall(p: Vector3) -> void:
	SFX.play("golpe")
	for k in 6:
		var r := Builder.part(Builder.sphere(rng.randf_range(0.12, 0.25), rng.randf_range(0.2, 0.4)), Color("6d6158"),
			p + Vector3(rng.randf_range(-1.4, 1.4), 2.6, rng.randf_range(-1.4, 1.4)))
		add_child(r)
		var tw := create_tween()
		tw.tween_property(r, "position:y", 0.08, 0.35 + rng.randf() * 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_interval(2.5)
		tw.tween_callback(r.queue_free)
var _friends_t := 20.0


## Logro Jinete: metros recorridos a caballo.
func _track_ride() -> void:
	if not GS.horse_mounted() or player == null:
		_ride_last = Vector3.INF
		return
	var p := player.global_position
	if _ride_last != Vector3.INF:
		var d := p.distance_to(_ride_last)
		if d < 5.0:
			GS.stats["horse_m"] = float(GS.stats.get("horse_m", 0.0)) + d
	_ride_last = p


func _process(delta: float) -> void:
	GS.mark(GS.STEP_TICK)
	GS.ticks += 1
	GS.tick(delta)
	_track_ride()
	_update_mega(delta)
	if Coop.in_room():
		update_companions()
	_update_caveins(delta)

	if GS.dead:
		_death_timer -= delta
		if _death_timer <= 0.0:
			_respawn_player()
	else:
		player.move_input = hud.joystick.value
		SFX.listener = player.global_position
		# con un arma en la mano: abajo la mano (fija) y encima el arma; sin arma, el botón grande lo hace todo
		var wpn_btn: Control = hud.weapon_button()
		var free: bool = not hud.any_panel_open() and not GS.downed
		player.action_held = wpn_btn.held and wpn_btn.visible and free
		player.grab_held = GS.hand != null and hud.action_button.held and free
		wpn_btn.set_charge(player.draw_progress())   # arco tensándose: línea roja en el borde
		if wpn_btn != hud.action_button:
			hud.action_button.set_charge(-1.0)
		player.position.x = clampf(player.position.x, -_half, _half)
		player.position.z = clampf(player.position.z, -_half, _half)
		if not route.is_empty():
			_check_route_exit()
		if not _houses.is_empty():
			_update_houses()
		if map.has("water"):
			_update_water(delta)
		_update_radiation(delta)
		if route.is_empty():
			_check_zone_edge(delta)
		if _town_gate:
			_town_guard(delta)
		# suelo bajo los pies: cimientos del refugio, piso de arriba de las casas y adarve de los pueblos
		var fy: float = base.floor_height(player.global_position) if base else 0.0
		for hh in _upper_houses:
			var y: float = RouteBuilder.floor_at(hh, player.global_position)
			if y >= 0.0:
				fy = maxf(fy, y)
		if not _walk.is_empty():
			fy = maxf(fy, Settlement.walk_height(_walk, player.global_position))
		player.floor_y = fy
		GS.mark(GS.STEP_TARGET)
		var t := find_target()
		player.target = t
		hud.refresh_grab(self)
		var label: String = "" if t == null else t.action_label()
		if GS.hand_ranged() and (t == null or t.is_in_group("creature")):
			if player.reload_t > 0.0:
				label = "Recargando"
			elif GS.mag() <= 0 and GS.can_reload():
				label = "Recargar"
			else:
				label = "Disparar"   # también sin objetivo: dispara hacia delante
		hud.set_action(label, player.action_info())
		_update_aim_ring()
		_update_fishing(delta)
		var rs := rad_status()
		if rs == "":
			rs = town_status()
		if rs == "" and GS.buff_left("adrenalina") > 0.0:
			var bl := GS.buff_left("adrenalina")
			rs = "Adrenalina %d:%02d" % [int(bl / 60.0), int(fmod(bl, 60.0))]
		if rs == "":
			rs = weather_status()
		hud.set_status("En el suelo" if GS.downed else "Envenenado" if GS.poison > 0.0 else (rs if rs != "" else (raid_status() if not _raid.is_empty() else (mega_status() if not _mega.is_empty() else fish_status()))))

	hud.refresh_detonate(get_tree().get_nodes_in_group("mine").filter(func(m): return m.is_remote() and m.mine_mine()).size() if get_tree().has_group("mine") else 0)
	if build_mode == "trap":
		_update_trap_place()
	elif build_mode != "":
		_update_build()

	GS.mark(GS.STEP_NIGHT)
	daynight.update(delta)
	_night_check -= delta
	if _night_check <= 0.0:
		_night_check = 1.0
		_update_night()
		_check_camp_cleared()
		_update_encounters()
		_update_siege(1.0)
		_update_raid(1.0)
		_update_ambush()
		_update_weather(1.0)
		update_auto_quality(1.0)
		GS.solo_tick()
		GS.ach_check()
		GS.bunker_tick()
		_mega_tick()
		_market_tick()
		SFX.threat = threat_level()
		_scene_tick()
		_check_puppets()
		if _convoy and is_instance_valid(_convoy) and _convoy.storage.all(func(x): return x == null):   # convoy vaciado: hasta mañana
			GS.cleared["convoy|%d" % Calendar.day_index()] = GS.now()
			_convoy = null
		_friends_t -= 1.0
		if _friends_t <= 0.0 and not GS.testing:   # amigos validados y copia en la nube: cada 5 minutos (solo con Firebase)
			_friends_t = 300.0
			Cloud.sync_friends(get_tree())
			Cloud.auto_backup(get_tree())
		for st in get_tree().get_nodes_in_group("station"):
			if st.is_watch():
				st.hire_check()
			elif st.has_plots():
				st._refresh_plants()
		# La comida de los cofres también se estropea (las conservas no)
		for st in get_tree().get_nodes_in_group("station"):
			if st.is_chest():
				GS.spoil(st.storage)
	_clock_t -= delta
	if _clock_t <= 0.0:
		_clock_t = 0.5
		_update_clock()

	for entry in _respawns.duplicate():
		entry["t"] = float(entry["t"]) - delta
		if float(entry["t"]) <= 0.0:
			_respawns.erase(entry)
			if is_instance_valid(entry["c"]) and not entry["c"].is_queued_for_deletion():   # (en la sala las del invitado se quitan)
				entry["c"].revive()

	_autosave += delta
	# Lo que entra o sale de la mochila se guarda enseguida (al pararte, o a los 3 s como mucho):
	# si el móvil cierra el juego de golpe no se pierde lo recogido.
	if _dirty >= 0.0:
		_dirty += delta
		if (_dirty >= 0.5 and player.move_input.length() < 0.1) or _dirty >= 3.0:
			_dirty = -1.0
			_autosave = 0.0
			save()
	# Se guarda con el jugador parado (guardar a mitad de carrera da un tirón); si no para, igualmente al rato
	var every := float(DB.bal("autosave_seconds", 15))
	if _autosave >= every and (player.move_input.length() < 0.1 or _autosave >= every * 4.0):
		_autosave = 0.0
		save()

	_health_t += delta
	if _health_t >= 60.0:   # una línea por minuto en el registro: si algo va a peor con el tiempo, se ve
		_health_t = 0.0
		GS.trace(health_line())
	GS.mark(GS.STEP_CAMERA)
	_update_camera(delta)
	GS.mark(GS.STEP_UI)


# ------------------------------------------------------------- rendimiento

## Lo pequeño (árboles, rocas, muebles, criaturas) deja de dibujarse (y de dar sombra) lejos de la cámara.
## Los trozos grandes ya fundidos (suelo, edificios) no se tocan.
static func apply_view_ranges(root: Node) -> int:
	var far := float(DB.bal("decor_view", 90.0))
	var n := 0
	for g in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if gi.visibility_range_end > 0.0 or gi.get_aabb().size.length() > float(DB.bal("decor_max_size", 9.0)):
			continue
		gi.visibility_range_end = far
		gi.visibility_range_end_margin = 4.0
		n += 1
	return n


var _fps_acc := 0.0
var _fps_n := 0
var _auto_hold := 0.0      # tras bajar la calidad no se vuelve a subir en un rato
var _auto_good := 0.0      # segundos seguidos yendo sobrado


## Calidad automática (ajuste «auto»): mira los FPS cada segundo; si va lento 8 s baja un escalón,
## si va sobrado 90 s sube uno. Se apunta en el registro.
func update_auto_quality(dt: float, fps := -1.0) -> void:
	if (GS.testing and fps < 0.0) or str(SFX.settings.get("quality", "auto")) != "auto" or GS.loading or get_tree().paused:
		_fps_acc = 0.0
		_fps_n = 0
		return
	_auto_hold = maxf(_auto_hold - dt, 0.0)
	_fps_acc += Engine.get_frames_per_second() if fps < 0.0 else fps
	_fps_n += 1
	var target := float(SFX.settings.get("fps", 60))
	var lv := str(SFX.settings.get("auto_level", "medio"))
	var order := ["bajo", "medio", "alto"]
	var i := order.find(lv)
	if _fps_n >= 8:
		var avg := _fps_acc / _fps_n
		_fps_acc = 0.0
		_fps_n = 0
		if avg < target * float(DB.bal("auto_slow", 0.72)) and i > 0:
			_set_auto_level(order[i - 1], avg)
			_auto_hold = 300.0
			_auto_good = 0.0
		elif avg > target * 0.95:
			_auto_good += 8.0
			if _auto_good >= 90.0 and _auto_hold <= 0.0 and i < order.size() - 1:
				_set_auto_level(order[i + 1], avg)
				_auto_good = 0.0
		else:
			_auto_good = 0.0


func _set_auto_level(lv: String, avg: float) -> void:
	GS.trace("calidad automática: %s -> %s (%.0f fps)" % [SFX.settings.get("auto_level", "medio"), lv, avg])
	SFX.settings["auto_level"] = lv
	SFX.save_settings()
	load("res://scripts/ui/settings_screen.gd").apply_graphics(self)


func health_line() -> String:
	return "estado: %d fps · memoria %.0f MB · vídeo %.0f MB · %d nodos · %d objetos dibujados · %d criaturas" % [
		Engine.get_frames_per_second(), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), get_tree().get_nodes_in_group("creature").size()]


var hand_target: Node3D = null   # con un arma en la mano: lo que se puede coger o abrir (botón de la mano)


func find_target() -> Node3D:
	hand_target = null
	var hand_d := INF
	var reach := float(DB.bal("interact_range", 2.2))
	var weapon_reach := float(GS.hand_data().get("reach", 0.0)) if GS.hand != null else 0.0   # lanza de acero: llega más lejos
	var best: Node3D = null
	var best_d := INF
	var best_enemy: Node3D = null
	var best_enemy_d := INF
	for n in get_tree().get_nodes_in_group("interactable"):
		var node := n as Node3D
		if node == null or not node.is_inside_tree() or not node.visible:
			continue
		if not node.can_interact():
			continue
		var d := Vector2(node.global_position.x - player.global_position.x,
			node.global_position.z - player.global_position.z).length()
		if absf(node.global_position.y - player.global_position.y) > 1.6:
			continue   # en otro piso (casa de dos plantas)
		var extra := 0.0
		if node.has_method("interact_reach"):
			extra = node.interact_reach()
		elif node.is_in_group("resource"):
			extra = float(node.data.get("radius", 0.0))
		elif node is StaticBody3D:
			extra = 0.8
		if node.is_in_group("enemy"):
			extra += weapon_reach
		elif GS.hand != null and not node.is_in_group("creature"):
			# con un arma en la mano lo que se coge o se abre va al botón de la mano (abajo, fijo); el del arma
			# (encima) solo ataca o dispara: así disparar junto a un cofre no lo abre
			if d <= reach + extra and d < hand_d:
				hand_d = d
				hand_target = node
			continue
		if d > reach + extra:
			continue
		if node.is_in_group("enemy"):
			if d < best_enemy_d:
				best_enemy_d = d
				best_enemy = node
		elif d < best_d:
			best_d = d
			best = node
	if GS.hand_throws() or GS.hand_ranged():
		# la criatura que has tocado tiene preferencia mientras siga viva y a tiro
		var rng0 := aim_range()
		if aim_lock != null:
			if not is_instance_valid(aim_lock) or not aim_lock.is_inside_tree() or not aim_lock.can_interact() \
					or _flat_dist(aim_lock) > rng0 * 1.3:
				aim_lock = null
			elif _flat_dist(aim_lock) <= rng0:
				return aim_lock
	if best_enemy == null and (GS.hand_throws() or GS.hand_ranged()):
		# Con un molotov, un arco o un arma de fuego se apunta a la criatura más cercana a tiro
		# (también a los animales que huyen: conejos, ciervos)
		var rng := aim_range()
		for n in get_tree().get_nodes_in_group("creature"):
			var node := n as Node3D
			if node == null or not node.is_inside_tree() or not node.visible or not node.can_interact():
				continue
			var d := Vector2(node.global_position.x - player.global_position.x,
				node.global_position.z - player.global_position.z).length()
			if not GS.hand_ranged() and absf(node.global_position.y - player.global_position.y) > 1.6:
				continue   # cuerpo a cuerpo: no a lo que está en otra planta
			if d <= rng and d < best_enemy_d:
				# con arma de fuego o arco, no se apunta a lo que está detrás de una pared
				if GS.hand_ranged() and shot_wall(player.global_position + Vector3(0, 1.35, 0), node.global_position + Vector3(0, 1.0, 0)) != Vector3.INF:
					continue
				best_enemy_d = d
				best_enemy = node
	return best_enemy if best_enemy != null else best


## Alcance del arco, el arma de fuego o el molotov que llevas.
func aim_range() -> float:
	return GS.hand_stat("range", 10.0) if GS.hand_ranged() else float(DB.bal("throw_range", 11.0))


func _flat_dist(n: Node3D) -> float:
	return Vector2(n.global_position.x - player.global_position.x, n.global_position.z - player.global_position.z).length()


## Tocar una criatura en la pantalla con un arma a distancia (o un molotov): pasa a ser el objetivo.
## Devuelve la criatura elegida o null.
func pick_aim(screen_pos: Vector2) -> Node3D:
	if camera == null or not (GS.hand_ranged() or GS.hand_throws()):
		return null
	var best: Node3D = null
	var best_d := float(DB.bal("aim_pick_px", 110.0))
	for n in get_tree().get_nodes_in_group("creature"):
		var c := n as Node3D
		if c == null or not c.is_inside_tree() or not c.visible or not c.can_interact():
			continue
		var wp := c.global_position + Vector3(0, 0.8, 0)
		if camera.is_position_behind(wp):
			continue
		var d := camera.unproject_position(wp).distance_to(screen_pos)
		if d < best_d:
			best_d = d
			best = c
	if best:
		aim_lock = best
		SFX.play("clic", -6.0)
		if _flat_dist(best) > aim_range():
			GS.message.emit("Está lejos: acércate para tenerlo a tiro")
	return best


func _update_aim_ring() -> void:
	var t: Node3D = player.target
	var show := (GS.hand_ranged() or GS.hand_throws()) and t != null and is_instance_valid(t) and t.is_in_group("creature") and build_mode == ""
	if not show:
		if _aim_ring:
			_aim_ring.visible = false
		return
	if _aim_ring == null:
		_aim_ring = MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.62
		tm.outer_radius = 0.74
		tm.rings = 24
		tm.ring_segments = 6
		_aim_ring.mesh = tm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.no_depth_test = true
		_aim_ring.material_override = mat
		_aim_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_aim_ring)
	_aim_ring.visible = true
	_aim_ring.global_position = Vector3(t.global_position.x, t.global_position.y + 0.06, t.global_position.z)
	_aim_ring.scale = Vector3.ONE * (1.0 + 0.06 * sin(Time.get_ticks_msec() * 0.008))
	(_aim_ring.material_override as StandardMaterial3D).albedo_color = Color(0.95, 0.15, 0.1, 0.85) if t == aim_lock else Color(1.0, 0.75, 0.2, 0.7)


# ------------------------------------------------------- molotov y trampas

## Lanza lo que llevas en la mano (molotov) hacia una criatura.
func throw_at(t: Node3D) -> Node3D:
	if not GS.hand_throws() or t == null:
		return null
	var d := DB.item(str(GS.hand["id"]))
	var f := FireScript.new()
	f.from = player.global_position + Vector3(0, 1.4, 0)
	f.to = Vector3(t.global_position.x, player.floor_y, t.global_position.z)
	f.radius = float(d.get("fire_radius", 2.6))
	f.duration = float(d.get("fire_time", 5.0))
	f.dps = float(d.get("damage", 14))
	add_child(f)
	GS.spend_hand()
	SFX.play("lanzar")
	player.make_noise(float(DB.bal("noise_hit", 9.0)))
	return f


# ------------------------------------------------------------- disparar

## Dispara el arma de la mano al objetivo. Devuelve "" si salió el tiro, o "jam" (encasquillada),
## "empty" (cargador vacío) o "no". El daño de las balas es al momento; las flechas vuelan.
func shoot(t: Node3D, dir := Vector3.ZERO) -> String:
	if not GS.hand_ranged():
		return "no"
	if t != null and not is_instance_valid(t):
		t = null
	if t == null and dir == Vector3.ZERO:
		return "no"
	var d := GS.hand_data()
	if GS.mag() <= 0:
		return "empty"
	if randf() < GS.jam_chance():
		GS.message.emit("¡Se ha encasquillado!")
		SFX.play("encasquillado")
		return "jam"
	var loaded := GS.loaded_ammo()
	var ad := DB.item(loaded)
	GS.use_round()
	var rng := GS.hand_stat("range", 10.0)
	if t == null:
		# sin objetivo: el tiro sale hacia delante y da a la primera criatura que haya en la línea
		dir.y = 0.0
		dir = dir.normalized()
		t = _first_on_line(dir, rng)
	var fwd := (t.global_position - player.global_position) if t else dir * rng
	fwd.y = 0.0
	var dist := fwd.length()
	fwd = fwd.normalized() if dist > 0.01 else Vector3.FORWARD
	var from := player.global_position + Vector3(0, 1.35, 0) + fwd * 0.55
	var to := (t.global_position + Vector3(0, 1.0, 0)) if t else player.global_position + Vector3(0, 1.1, 0) + fwd * rng
	var wall := shot_wall(from, to)   # paredes y tablones paran la bala (la verja entera, no)
	if wall != Vector3.INF:
		to = wall
		t = null
	var dmg := GS.hand_damage() * float(d.get("pellets", 1)) * float(ad.get("dmg_mult", 1.0)) * GS.mod_mult("dmg_mult")
	if bool(d.get("falloff", false)):   # perdigones: de cerca todo, de lejos poco
		dmg *= lerpf(1.0, float(DB.bal("shot_falloff_min", 0.35)), clampf(dist / maxf(rng, 1.0), 0.0, 1.0))
	var ammo := str(d.get("ammo", ""))
	var arrow := ammo == "flecha" or ammo == "virote"
	GS.wear_hand()
	player.make_noise(GS.hand_stat("noise", 20.0) * (0.6 if player.crouching else 1.0))
	if arrow:
		SFX.play("arco")
		var fly := _shot_line(from, to, true)
		var ttime := clampf(dist / 30.0, 0.08, 0.5)
		var tw := create_tween()
		tw.tween_property(fly, "position", to, ttime).from(from)
		tw.tween_callback(func():
			fly.queue_free()
			var hit_pos := Vector3(to.x, player.floor_y, to.z)
			if wall != Vector3.INF:
				SFX.play("golpe", -10.0)
			if t != null and is_instance_valid(t):
				hit_pos = t.global_position
				_shot_hit(t, dmg)
			if randf() < float(d.get("recover", 0.0)):
				drop_pile(ammo, 1, hit_pos))
	else:
		if GS.hand_mods().has("silenciador"):
			SFX.play("disparo_silenciado")
		else:
			SFX.play("disparo_escopeta" if d.has("pellets") else ("disparo_fusil" if float(d.get("range", 0)) >= 20.0 else "disparo"))
		var line := _shot_line(from, to, false)
		get_tree().create_timer(0.06).timeout.connect(line.queue_free)
		if not GS.hand_mods().has("silenciador"):
			_muzzle_flash(from)
		if wall != Vector3.INF:
			SFX.play("golpe", -12.0, 0.3)
		if t:
			var behind: Node3D = _first_on_line(fwd, rng, t) if int(ad.get("pierce", 0)) > 0 else null
			if behind and shot_wall(from, behind.global_position + Vector3(0, 1.0, 0)) != Vector3.INF:
				behind = null
			_shot_hit(t, dmg)
			if behind:   # bala perforante: atraviesa y da al que va detrás (con algo menos de daño)
				_shot_hit(behind, dmg * float(DB.bal("pierce_mult", 0.6)))
			if ad.has("burn"):
				ignite_at(t.global_position, ad["burn"])
		if str(d.get("eject", "")) == "shot" and randf() < float(DB.bal("casing_keep", 0.85)):
			keep_casings(str(d["casing"]), 1)
	return ""


## Cartucho incendiario: el suelo arde donde da ({radius, time, dps}).
func ignite_at(pos: Vector3, b: Dictionary) -> Node3D:
	var f := FireScript.new()
	f.quiet = true
	f.from = Vector3(pos.x, player.floor_y, pos.z)
	f.radius = float(b.get("radius", 1.4))
	f.duration = float(b.get("time", 4.0))
	f.dps = float(b.get("dps", 8.0))
	add_child(f)
	return f


## ¿Hay una pared, un tablón o un mueble entre el arma y el blanco? Devuelve dónde da la bala (o Vector3.INF si pasa).
## Lo bajo y pegado al que dispara (el antepecho de una ventana o tronera, a menos de 1,3 m y por debajo del arma) no
## cuenta, y la verja entera tampoco
## (es tela metálica: la bala pasa).
func shot_wall(from: Vector3, to: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = [player.get_rid()]
	var a := from
	for k in 4:
		var q := PhysicsRayQueryParameters3D.create(a, to, 1 | RouteBuilder.SHOT_LAYER)
		q.exclude = ex
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return Vector3.INF
		var col: Object = hit["collider"]
		var pos: Vector3 = hit["position"]
		# lo bajo y pegado a ti (antepecho de una ventana o tronera, sacos) no para la bala; una pared a tu lado sí
		var low_near: bool = Vector2(pos.x - from.x, pos.z - from.z).length() < 1.3 and _low_shape(hit, from.y)
		var see_through: bool = not (col is StaticBody3D) or (col as Node).is_in_group("creature") \
			or ((col as Node).is_in_group("prison_fence") and col.get("intact") == true) or low_near
		if not see_through:
			return pos
		ex.append((col as CollisionObject3D).get_rid())
	return Vector3.INF


## ¿Lo que ha tocado el tiro es algo bajo (antepecho, sacos: caja de 1,2 m como mucho y con el borde de arriba por
## debajo del arma)? Las paredes enteras y el forjado, no.
func _low_shape(hit: Dictionary, gun_y: float) -> bool:
	var col := hit.get("collider") as CollisionObject3D
	if col == null or col.name == "Forjado":
		return false
	var owner_id := col.shape_find_owner(int(hit.get("shape", 0)))
	var cs := col.shape_owner_get_owner(owner_id) as CollisionShape3D
	if cs == null or not (cs.shape is BoxShape3D):
		return false
	var sz: Vector3 = (cs.shape as BoxShape3D).size * cs.global_basis.get_scale()
	return sz.y <= 1.2 and cs.global_position.y + sz.y / 2.0 < gun_y - 0.15


## Primera criatura a lo largo de un tiro sin objetivo (a menos de 0,8 m de la línea).
func _first_on_line(dir: Vector3, rng: float, skip: Node3D = null) -> Node3D:
	var best: Node3D = null
	var best_along := INF
	for n in get_tree().get_nodes_in_group("creature"):
		var c := n as Node3D
		if c == null or c == skip or not c.is_inside_tree() or not c.can_interact():
			continue
		var to := c.global_position - player.global_position
		to.y = 0.0
		var along := to.dot(dir)
		if along <= 0.0 or along > rng:
			continue
		if (to - dir * along).length() < 0.8 and along < best_along:
			best_along = along
			best = c
	return best


func _shot_hit(t: Node3D, dmg: float) -> void:
	if t.has_method("hit_by_shot"):
		t.hit_by_shot(dmg, player.global_position)
	elif t.has_method("take_damage"):
		t.take_damage(dmg)


## Al recargar el revólver o la recortada caen los casquillos de los tiros hechos.
func drop_spent() -> void:
	if GS.hand == null:
		return
	var n := int(GS.hand.get("spent", 0))
	GS.hand["spent"] = 0
	var keep := 0
	for i in n:
		if randf() < float(DB.bal("casing_keep", 0.85)):
			keep += 1
	if keep > 0 and GS.hand_data().has("casing"):
		keep_casings(str(GS.hand_data()["casing"]), keep)


## Los casquillos ya no se recogen al disparar: se encuentran en armarios, mesillas y aparadores de las casas.
func keep_casings(_id: String, _n: int) -> void:
	pass


## Deja en el suelo casquillos o flechas, juntándolos en el montón más cercano.
func drop_pile(id: String, n: int, pos: Vector3) -> Node3D:
	var r := float(DB.bal("pile_radius", 3.0))
	for b in get_tree().get_nodes_in_group("pile"):
		if is_instance_valid(b) and not b.is_queued_for_deletion() and Vector2(b.position.x - pos.x, b.position.z - pos.z).length() < r:
			b.add_items(id, n)
			return b
	return spawn_bag(pos, [GS.make_item(id, n)], false, true)


func _shot_line(from: Vector3, to: Vector3, arrow: bool) -> Node3D:
	var m := MeshInstance3D.new()
	var seg_len := from.distance_to(to)
	var c := CylinderMesh.new()
	c.top_radius = 0.015 if arrow else 0.02
	c.bottom_radius = c.top_radius
	c.height = 0.7 if arrow else seg_len
	c.radial_segments = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("6b4a2b") if arrow else Color(1.0, 0.9, 0.55)
	c.material = mat
	m.mesh = c
	add_child(m)
	if arrow:
		m.global_position = from
	else:
		m.global_position = (from + to) * 0.5
	if from.distance_to(to) > 0.01:
		m.look_at(to, Vector3.UP)
		m.rotate_object_local(Vector3.RIGHT, PI / 2.0)
	return m


func _muzzle_flash(at: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.8, 0.45)
	l.light_energy = 2.5
	l.omni_range = 5.0
	add_child(l)
	l.global_position = at
	get_tree().create_timer(0.05).timeout.connect(l.queue_free)


func spawn_trap(pos: Vector3, uses: int, rot_y := 0.0, item := "trampa_pinchos") -> Node3D:
	var t := TrapScript.new()
	t.uses = uses
	t.item = item
	add_child(t)
	t.global_position = pos
	t.rotation.y = rot_y
	return t


## Coloca en el suelo, delante de ti, la trampa de la casilla i del inventario.
## Baúles, estanterías y armarios: se colocan desde la mochila con el modo construir (gastan el mueble).
func place_furniture(station_id: String) -> String:
	hud.close_panels()
	if base == null:
		GS.message.emit("Solo se puede colocar en el refugio")
		return "Solo se puede colocar en el refugio"
	_on_build_selected("place", station_id)
	GS.message.emit("Elige dónde poner %s y confirma" % DB.station_name(station_id).to_lower())
	return ""


func place_trap(i: int) -> String:
	var s = GS.slots[i] if i >= 0 and i < GS.slots.size() else null
	if s == null or str(DB.item(str(s["id"])).get("type", "")) != "trap":
		GS.message.emit("Eso no es una trampa")
		return "Eso no es una trampa"
	hud.close_panels()
	_cancel_move()
	build_mode = "trap"   # como en el refugio: una sombra delante de ti, la giras y confirmas
	build_id = str(s["id"])
	build_rot = 0
	_trap_slot = i
	_ghost_key = ""
	GS.message.emit("Elige dónde poner %s y confirma" % DB.item_name(build_id).to_lower())
	if hud.tutorial and not DB.item(build_id).get("mine", {}).is_empty():
		hud.tutorial.tip("sistema:minas")
	return ""


var _trap_slot := -1


## Dónde quedaría la trampa o mina que estás colocando y si se puede: [pos, giro, motivo ("" = sí)].
func trap_spot() -> Array:
	var pos: Vector3 = player.global_position + player.facing() * 1.6
	# suelo del sitio: cimientos del refugio o la planta de una casa (arriba se queda arriba)
	pos.y = maxf(base.floor_height(pos) if base else 0.0, floor_y_for(Vector3(pos.x, player.global_position.y, pos.z)))
	var rot: float = player._visual.rotation.y + build_rot * PI / 4.0
	var d := DB.item(build_id)
	var md: Dictionary = d.get("mine", {})
	var why := ""
	var s = GS.slots[_trap_slot] if _trap_slot >= 0 and _trap_slot < GS.slots.size() else null
	if s == null or str(s["id"]) != build_id:
		why = "Ya no la llevas"
	for t in get_tree().get_nodes_in_group("trap"):
		var gap := 2.0 if (not md.is_empty() or t.is_in_group("mine")) else 1.4
		if why == "" and (t as Node3D).global_position.distance_to(pos) < gap:
			why = "Muy cerca de otra trampa o mina"
	if why == "" and bool(md.get("remote", false)):
		var n := get_tree().get_nodes_in_group("mine").filter(func(m): return m.is_remote() and m.mine_mine()).size()
		if n >= int(md.get("max", 3)):
			why = "Ya tienes %d cargas puestas" % n
	if why == "" and absf(pos.y - player.floor_y) > 0.6:
		why = "Ahí no llegas"   # al otro lado de la barandilla, del hueco de la escalera o desde arriba a la calle
	if why == "":   # no dentro de una pared ni de un mueble
		var q := PhysicsShapeQueryParameters3D.new()
		var sp := SphereShape3D.new()
		sp.radius = 0.25
		q.shape = sp
		q.transform = Transform3D(Basis(), pos + Vector3(0, 0.35, 0))
		q.collision_mask = 1
		q.exclude = [player.get_rid()]
		for hit in get_world_3d().direct_space_state.intersect_shape(q, 4):
			if hit["collider"] is StaticBody3D:
				why = "Ahí no cabe"
				break
	return [pos, rot, why]


func _update_trap_place() -> void:
	var spot := trap_spot()
	_build_ok = spot[2] == ""
	var text := "%s — gírala y confirma" % DB.item_name(build_id)
	if bool(DB.item(build_id).get("mine", {}).get("cone", 0.0)):
		text = "%s — la flecha marca hacia dónde dispara" % DB.item_name(build_id)
	if spot[2] != "":
		text += "\n" + str(spot[2])
	hud.set_build_info(true, "trap", text, _build_ok)
	var key := "trap|%s|%s" % [build_id, _build_ok]
	if key != _ghost_key:
		_ghost_key = key
		if _ghost:
			_ghost.queue_free()
		_ghost = MineModels.build(build_id) if MineModels.has(build_id) else StationModels.trap()
		if MineModels.has(build_id):
			_ghost.scale = Vector3.ONE * MineModels.WORLD_SCALE
		if bool(DB.item(build_id).get("mine", {}).get("cone", 0.0)):   # abanico del cono en el suelo
			var fan := Builder.part(Builder.box(Vector3(0.08, 0.02, 3.0)), Color.WHITE, Vector3(0, 0.03, -1.6))
			_ghost.add_child(fan)
		elif not DB.item(build_id).get("mine", {}).is_empty():   # radio de la explosión
			var rr := float(DB.item(build_id)["mine"].get("radius", 3.0))
			var ring := Builder.part(Builder.cyl(rr, rr, 0.02), Color.WHITE, Vector3(0, 0.02, 0))
			_ghost.add_child(ring)
		Builder.tint(_ghost, Builder.ghost_mat(_build_ok))
		add_child(_ghost)
	_ghost.global_position = spot[0]
	_ghost.rotation.y = spot[1]


func _confirm_trap() -> bool:
	var spot := trap_spot()
	if spot[2] != "":
		GS.message.emit(str(spot[2]))
		return false
	var s = GS.slots[_trap_slot]
	var d := DB.item(build_id)
	var uses := int(s.get("dur", int(d.get("durability", 4))))
	if prison != null and prison.follower:   # motín en grupo: la pone el anfitrión (así la ven todos y hiere a sus criaturas)
		Coop.send_req(Coop.host_uid, {"t": "trap", "x": spot[0].x, "y": spot[0].y, "z": spot[0].z, "r": spot[1], "it": build_id, "u": uses, "own": Coop.uid})
	else:
		var t := spawn_trap(spot[0], uses, spot[1], build_id)
		t.placed_by = Coop.uid if Coop.room != "" else ""
		if not d.get("mine", {}).is_empty():
			t.armed = float(d["mine"].get("arm", 2.0))
	if not d.get("mine", {}).is_empty():
		player.gesture("Interact", 0.8)
		SFX.play("golpe", -10.0)
	s["qty"] = int(s["qty"]) - 1
	if int(s["qty"]) <= 0:
		GS.slots[_trap_slot] = null
	GS.inventory_changed.emit()
	GS.message.emit("Mina colocada" if not d.get("mine", {}).is_empty() else "Trampa colocada")
	exit_build()
	return true


## Explosión de una mina: daña a criaturas (y a ti, a medias) en su radio o en su cono, sin atravesar paredes y sin
## romperlas; fogonazo, humo, marca en el suelo, sacudida y un ruido que atrae a los infectados de alrededor.
## Las minas que pille saltan también (en cadena).
func explosion(pos: Vector3, b: Dictionary, fwd := Vector3.FORWARD, src: Node3D = null) -> int:
	var r := float(b.get("radius", 3.0))
	var dmg := float(b.get("damage", 90.0))
	var cone := deg_to_rad(float(b.get("cone", 0.0)))
	var hit_n := 0
	var center := pos + Vector3(0, 0.5, 0)
	var reach := func(p: Vector3) -> float:   # 0 = fuera; si no, cuánto le llega (1 en el centro, menos al borde)
		var to := p - pos
		to.y = 0.0
		var dd := to.length()
		if dd > r or absf(p.y - pos.y) > 2.0:
			return 0.0
		if cone > 0.0 and dd > 0.3 and fwd.dot(to / dd) < cos(cone / 2.0):
			return 0.0
		var wall := shot_wall(center, p + Vector3(0, 1.0, 0)) if is_inside_tree() else Vector3.INF
		if wall != Vector3.INF and wall.distance_to(center) < dd - 0.3:
			return 0.0
		var core := float(b.get("core", 1.5))   # a menos de esto, todo el daño; luego baja hasta "edge" en el borde
		return 1.0 if dd <= core else lerpf(1.0, float(b.get("edge", 0.4)), clampf((dd - core) / maxf(r - core, 0.1), 0.0, 1.0))
	for c in get_tree().get_nodes_in_group("creature"):
		var node := c as Node3D
		if node == null or not node.visible or float(node.get("hp")) <= 0.0:
			continue
		var f: float = reach.call(node.global_position)
		if f <= 0.0:
			continue
		node.take_damage(dmg * f, f > 0.8, false, "golpe")
		hit_n += 1
		if float(b.get("stun", 0.0)) > 0.0 and node.get("slow_t") != null:
			node.slow_t = float(b["stun"])
			node.slow_mult = 0.05
	if not GS.dead and player:
		var fp: float = reach.call(player.global_position)
		if fp > 0.0:
			hurt_player(dmg * fp * float(DB.bal("mine_self_mult", 0.5)), "¡Te ha alcanzado la explosión!")
	# ruido: los de alrededor van a ver qué ha sido
	for c in get_tree().get_nodes_in_group("creature"):
		var node := c as Node3D
		if node and float(node.get("hp")) > 0.0 and node.global_position.distance_to(pos) < float(DB.bal("mine_noise", 25.0)) \
				and node.has_method("behavior") and node.behavior() == "aggressive":
			node.aware = true
			node.set("_last_known", pos)
			node.set("_lost", 0.0)
	# en cadena
	for m in get_tree().get_nodes_in_group("mine"):
		if m != src and is_instance_valid(m) and (m as Node3D).global_position.distance_to(pos) <= r:
			get_tree().create_timer(0.15).timeout.connect(func():
				if is_instance_valid(m):
					m.explode())
	_explosion_fx(pos, r, cone, fwd)
	if prison != null and not prison.follower and src != null:
		prison.note_boom(pos, str(src.get("item")), fwd)
	return hit_n


## Invitado del motín: una mina del anfitrión ha estallado. Solo se ve (sus criaturas ya las daña él) y, si te pilla,
## te hace lo tuyo.
func explosion_seen(pos: Vector3, b: Dictionary, fwd: Vector3) -> void:
	var r := float(b.get("radius", 3.0))
	var cone := deg_to_rad(float(b.get("cone", 0.0)))
	if not GS.dead and player:
		var to := player.global_position - pos
		to.y = 0.0
		var dd := to.length()
		var in_cone := cone <= 0.0 or dd < 0.3 or fwd.dot(to / maxf(dd, 0.001)) >= cos(cone / 2.0)
		if dd <= r and in_cone and absf(player.global_position.y - pos.y) < 2.0 \
				and shot_wall(pos + Vector3(0, 0.5, 0), player.global_position + Vector3(0, 1.0, 0)) == Vector3.INF:
			var core := float(b.get("core", 1.5))
			var f := 1.0 if dd <= core else lerpf(1.0, float(b.get("edge", 0.4)), clampf((dd - core) / maxf(r - core, 0.1), 0.0, 1.0))
			hurt_player(float(b.get("damage", 90.0)) * f * float(DB.bal("mine_self_mult", 0.5)), "¡Te ha alcanzado la explosión!")
	_explosion_fx(pos, r, cone, fwd)


func _explosion_fx(pos: Vector3, r: float, cone: float, fwd: Vector3) -> void:
	SFX.play_at("explosion", pos, 4.0, 0.08)
	if player:
		var dd := player.global_position.distance_to(pos)
		player.shake = maxf(player.shake, clampf(0.6 - dd / 40.0, 0.0, 0.6))
	var fx := Node3D.new()
	add_child(fx)
	fx.global_position = pos
	var light := OmniLight3D.new()   # fogonazo
	light.light_color = Color(1.0, 0.7, 0.35)
	light.light_energy = 6.0
	light.omni_range = r * 2.5
	light.position.y = 1.0
	fx.add_child(light)
	var ball := Builder.part(_round_sphere(0.6), Color(1.0, 0.62, 0.2), Vector3(0, 0.6, 0))
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(1.0, 0.65, 0.2, 0.95)
	bm.emission_enabled = true
	bm.emission = Color(1.0, 0.5, 0.15)
	bm.emission_energy_multiplier = 3.0
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ball.material_override = bm
	if cone > 0.0:   # metralla: la bola sale estirada hacia delante
		ball.position = Vector3(fwd.x, 0.15, fwd.z) * 1.2 + Vector3(0, 0.5, 0)
	fx.add_child(ball)
	var smoke: Array = []
	for k in 6:   # humo
		var pf := Builder.part(_round_sphere(0.5), Color(0.25, 0.24, 0.23), Vector3(randf_range(-0.6, 0.6), 0.5 + randf() * 0.5, randf_range(-0.6, 0.6)))
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.36, 0.34, 0.32, 0.55)
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pf.material_override = sm
		fx.add_child(pf)
		smoke.append(pf)
	var tw := fx.create_tween().set_parallel(true)
	tw.tween_property(light, "light_energy", 0.0, 0.35)
	tw.tween_property(ball, "scale", Vector3.ONE * (r * 0.9), 0.25)
	tw.tween_property(bm, "albedo_color:a", 0.0, 0.35)
	for pf in smoke:
		tw.tween_property(pf, "position", pf.position + Vector3(randf_range(-1, 1), 2.5 + randf() * 1.5, randf_range(-1, 1)), 2.2)
		tw.tween_property(pf, "scale", Vector3.ONE * (2.0 + randf() * 1.5), 2.2)
		tw.tween_property(pf.material_override, "albedo_color:a", 0.0, 2.2)
	tw.chain().tween_callback(fx.queue_free)
	var disc := CylinderMesh.new()   # marca negra en el suelo (redonda, no muy grande)
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.01
	disc.radial_segments = 24
	disc.rings = 1
	var mark := Builder.part(disc, Color(0.08, 0.07, 0.06), pos + Vector3(0, 0.025, 0))
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.06, 0.05, 0.04, 0.45)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mark.material_override = mm
	add_child(mark)
	var tw2 := mark.create_tween()
	tw2.tween_interval(20.0)
	tw2.tween_property(mm, "albedo_color:a", 0.0, 5.0)
	tw2.tween_callback(mark.queue_free)


## Esfera redonda (la de Builder es de pocas caras: el humo se veía en hexágonos).
static func _round_sphere(r: float) -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	return sm


## Tus cargas con detonador puestas en esta zona.
func remote_charges() -> Array:
	return get_tree().get_nodes_in_group("mine").filter(func(m): return is_instance_valid(m) and m.is_remote() and m.mine_mine())


## Botón DETONAR: hace saltar todas las cargas a la vez (con un pitido antes).
func detonate() -> int:
	var list := remote_charges()
	if list.is_empty():
		return 0
	SFX.play("clic", -2.0)
	if prison != null and prison.follower:   # las tuyas son copias: las detona el anfitrión
		Coop.send_req(Coop.host_uid, {"t": "det", "own": Coop.uid})
		return list.size()
	for m in list:
		m.explode()
	return list.size()


## Anfitrión del motín: detona las cargas de un invitado.
func detonate_for(uid: String) -> int:
	var list := get_tree().get_nodes_in_group("mine").filter(func(m): return is_instance_valid(m) and not m.replica and m.is_remote() and m.placed_by == uid)
	for m in list:
		m.explode()
	return list.size()


## Distancia de la cámara (1 = la de antes). Se cambia pellizcando con dos dedos o en Ajustes.
const CAM_OFF := Vector3(0, 13.0, 8.5)
const ZOOM_MIN := 0.55
const ZOOM_MAX := 1.3
var _pinch := {}       # dedo -> posición (solo los que no llevan el joystick)
var _pinch_d := 0.0


func zoom() -> float:
	return clampf(float(SFX.settings.get("zoom", 0.85)), ZOOM_MIN, ZOOM_MAX)


func set_zoom(z: float) -> void:
	SFX.settings["zoom"] = clampf(z, ZOOM_MIN, ZOOM_MAX)


func _unhandled_input(ev: InputEvent) -> void:
	if hud == null or hud.any_panel_open():
		_pinch.clear()
		return
	if ev is InputEventScreenTouch:
		if ev.pressed and ev.index != hud.joystick._touch and _pinch.is_empty() and build_mode == "":
			if pick_aim(ev.position) == null:   # tocar una criatura: apuntar a ella
				pick_horse(ev.position)          # tocar tu caballo: su ventana
		if ev.pressed and ev.index != hud.joystick._touch:
			_pinch[ev.index] = ev.position
		else:
			_pinch.erase(ev.index)
		_pinch_d = 0.0
	elif ev is InputEventScreenDrag and _pinch.has(ev.index):
		_pinch[ev.index] = ev.position
		if _pinch.size() == 2:
			var p: Array = _pinch.values()
			var d: float = (p[0] as Vector2).distance_to(p[1])
			if _pinch_d > 0.0 and d > 1.0:
				set_zoom(zoom() * _pinch_d / d)   # separar los dedos acerca
			_pinch_d = d
	elif ev is InputEventMagnifyGesture:
		set_zoom(zoom() / ev.factor)
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			set_zoom(zoom() * 0.92)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			set_zoom(zoom() * 1.08)


func _update_camera(delta: float) -> void:
	var off := CAM_OFF * zoom() * cine_zoom
	var want: Vector3 = (cine_focus if cine_focus is Vector3 else player.get_global_transform_interpolated().origin) + off
	camera.global_position = camera.global_position.lerp(want, clampf(delta * 6.0, 0.0, 1.0))
	camera.look_at(camera.global_position - off, Vector3.UP)
	if player.shake > 0.0:
		var k: float = player.shake * 0.6
		camera.global_position += Vector3(randf_range(-k, k), randf_range(-k, k) * 0.5, randf_range(-k, k))


# ------------------------------------------------------------- noche

func _update_clock() -> void:
	hud.set_clock(GS.clock_text(), GS.is_night(), GS.raining())


## Al caer la noche aparecen infectados alrededor; al amanecer se van los lejanos.
func _update_night() -> void:
	var night := GS.is_night()
	if night and not _was_night:
		spawn_night()
		if not bool(map.get("indoor", false)):
			queue_scene("primera_noche")
	elif not night and _was_night:
		for c in get_tree().get_nodes_in_group("night_spawn"):
			if not c.visible or c.global_position.distance_to(player.global_position) > 10.0:
				c.queue_free()
	_was_night = night


func spawn_night() -> void:
	if town_empty():
		return   # el pueblo limpio sigue vacío también de noche
	var cfg: Dictionary = map.get("night", {})
	var kinds: Array = cfg.get("types", [cfg.get("type", "infectado")])
	var count := int(cfg.get("count", DB.bal("night_extra", 3)))
	if count <= 0 or rng.randf() > float(cfg.get("chance", 1.0)):
		return
	for i in count:
		var kind := str(kinds[i % kinds.size()])
		if not DB.creatures.has(kind):
			continue
		var ang := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(14.0, 22.0)
		var pos := player.global_position + Vector3(cos(ang), 0.0, sin(ang)) * dist
		pos.x = clampf(pos.x, -_half + 1.0, _half - 1.0)
		pos.z = clampf(pos.z, -_half + 1.0, _half - 1.0)
		if not route.is_empty():   # dentro del pasillo
			var cx := RouteBuilder.center_x(route, pos.z)
			pos.x = clampf(pos.x, cx - RouteBuilder.HALF + 1.5, cx + RouteBuilder.HALF - 1.5)
			pos.z = clampf(pos.z, -float(route["length"]) + 6.0, -6.0)
		var c := CreatureScript.new()
		c.setup(kind)
		c.home = player.global_position.lerp(pos, 0.4)
		c.position = pos
		c.add_to_group("night_spawn")
		c.killed.connect(_on_creature_killed)
		add_child(c)
	GS.message.emit("Cae la noche: se oyen pasos entre los árboles…")


# --------------------------------------------------------------- construir

func _on_build_selected(mode: String, id: String) -> void:
	if base == null:
		GS.message.emit("Aquí no se puede construir")
		return
	_cancel_move()
	build_mode = mode
	build_id = id
	build_rot = 0
	_ghost_key = ""


## Soltar sin colocar: lo que se estaba moviendo vuelve a verse donde estaba.
func _cancel_move() -> void:
	if _moving and is_instance_valid(_moving):
		_moving.visible = true
	_moving = null


func _on_build_action(action: String) -> void:
	match action:
		"rotate":
			build_rot = (build_rot + 1) % (8 if build_mode == "trap" else 4)
			_ghost_key = ""
		"confirm":
			confirm_build()
		"exit":
			exit_build()


func exit_build() -> void:
	_cancel_move()
	build_mode = ""
	build_id = ""
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	hud.set_build_info(false, "", "", false)


func _is_door(id: String) -> bool:
	return DB.structures.has(id) and str(DB.structures[id]["kind"]) == "door"


## Casilla y lado apuntados: 1,6 m delante del jugador.
func build_target() -> Array:
	var front: Vector3 = player.global_position + player.facing() * 1.6
	var c: Vector2i = base.cell_of(front)
	var side: int = base.nearest_side(c, front)
	if build_mode == "place" and base.is_edge_piece(build_id) and not _is_door(build_id):
		side = posmod(side + build_rot, 4)
	return [c, side]


func _update_build() -> void:
	var tgt := build_target()
	_build_cell = tgt[0]
	_build_side = tgt[1]
	var text := ""
	var pos := Vector3.ZERO
	var rot_y := 0.0
	var mesh_key := ""
	match build_mode:
		"place", "moving":
			var why: String = base.check_place(build_id, _build_cell, _build_side, player.global_position, build_rot, _moving)
			var cost: Dictionary = base.place_cost(build_id) if build_mode == "place" else {}
			_build_ok = why == "" and GS.build_has(cost)
			if build_mode == "moving":
				text = "Llevando %s: elige dónde dejarlo" % DB.station_name(build_id).to_lower()
			else:
				text = "%s — %s" % [base.piece_name(build_id), DB.cost_text(cost)]
			if why != "":
				text += "\n" + why
			if base.is_edge_piece(build_id):
				var e: Vector3i = base.edge_of(_build_cell, _build_side)
				pos = base.edge_center(e) + Vector3(0, 0.12, 0)
				rot_y = (0.0 if e.z == 0 else 90.0) + (180.0 if _is_door(build_id) and build_rot & 2 else 0.0)
			else:
				pos = base.cell_center(_build_cell)
				pos.y = base.floor_height(pos) if DB.stations.has(build_id) else 0.0
				rot_y = build_rot * 90.0 if DB.stations.has(build_id) else 0.0
			mesh_key = "%s|%s|%s|%d" % [build_id, _build_ok, rot_y, build_rot]
		"upgrade_all":
			var list: Array = base.upgrade_all_list()
			var why: String = base.upgrade_all_check(list)
			_build_ok = why == ""
			if list.is_empty():
				text = "Toda la casa está al máximo"
			else:
				var n0: Node3D = list[0]
				text = "Mejorar toda la casa: %d piezas → %s\n%s" % [list.size(),
					str(DB.structure_tier(n0.id, n0.tier + 1).get("name", "")).split(" de ")[-1], DB.cost_text(base.upgrade_all_cost(list))]
				if why != "" and why != "Faltan materiales":
					text += "\n" + why
			mesh_key = "all|%d|%d" % [list.size(), list[0].tier if not list.is_empty() else -1]
		"repair_all":
			var rl: Array = base.damaged_list()
			var rc: Dictionary = base.repair_all_cost(rl)
			_build_ok = not rl.is_empty() and GS.build_has(rc)
			text = "No hay nada que reparar" if rl.is_empty() else "Reparar %d piezas dañadas\n%s" % [rl.size(), DB.cost_text(rc)]
			mesh_key = "rep|%d" % rl.size()
		"repair":
			var rn: Node3D = base.target_at(_build_cell, _build_side)
			if rn != null and not rn.is_in_group("structure"):
				rn = null
			if rn == null:
				_build_ok = false
				text = "Acércate a la pared, puerta o valla que quieras reparar"
			elif not rn.damaged():
				_build_ok = false
				text = "%s no tiene daños" % rn.display_name()
			else:
				var rcost: Dictionary = base.repair_cost(rn)
				_build_ok = GS.build_has(rcost)
				text = "Reparar %s (%d%%)\n%s" % [rn.display_name(), roundi(100.0 * rn.hp / rn.max_hp()), DB.cost_text(rcost)]
				pos = rn.global_position
				rot_y = rn.rotation_degrees.y
			mesh_key = "sel|repair|%s" % (rn.get_instance_id() if rn else 0)
		"move":
			var c: Vector2i = _build_cell
			var n: Node3D = base.objects.get(base.ckey(c))
			_build_ok = n != null
			text = ("Mover %s: tócalo con COGER" % n.display_name()) if n else "Acércate al banco o mueble que quieras mover"
			if n:
				pos = n.global_position
				rot_y = n.rotation_degrees.y
			mesh_key = "sel|move|%s" % (n.get_instance_id() if n else 0)
		"upgrade", "demolish":
			var n: Node3D = base.target_at(_build_cell, _build_side)
			if n == null:
				_build_ok = false
				text = "Acércate a lo que quieras %s" % ("mejorar" if build_mode == "upgrade" else "desmontar")
			elif build_mode == "upgrade":
				var cost: Dictionary = base.upgrade_cost(n)
				if cost.is_empty():
					_build_ok = false
					text = "%s ya está al máximo" % n.display_name()
				else:
					_build_ok = GS.build_has(cost)
					text = "%s → %s\n%s" % [n.display_name(), base.upgrade_name(n), DB.cost_text(cost)]
			else:
				var why: String = base.can_demolish(n)
				_build_ok = why == ""
				var refund: Dictionary = base.refund_of(n)
				var parts := PackedStringArray()
				for id in refund:
					parts.append("%s %d" % [DB.item_name(str(id)), int(refund[id])])
				text = "Desmontar %s (recuperas %s)" % [n.display_name(), ", ".join(parts) if parts.size() > 0 else "nada"]
				if why != "":
					text += "\n" + why
			if n:
				pos = n.global_position
				rot_y = n.rotation_degrees.y
			mesh_key = "sel|%s|%s" % [build_mode, n.get_instance_id() if n else 0]
	hud.set_build_info(true, build_mode, text, _build_ok)
	_update_ghost(mesh_key, pos, rot_y)


func _update_ghost(mesh_key: String, pos: Vector3, rot_y: float) -> void:
	if mesh_key != _ghost_key:
		_ghost_key = mesh_key
		if _ghost:
			_ghost.queue_free()
			_ghost = null
		if build_mode == "upgrade_all":
			_ghost = _upgrade_all_marks()
		elif build_mode == "repair_all":
			_ghost = _upgrade_all_marks(base.damaged_list(), Color(0.35, 0.95, 0.45, 0.35))
		elif build_mode == "place" or build_mode == "moving":
			if DB.structures.has(build_id):
				var gk := str(DB.structures[build_id]["kind"])
				if gk == "spikes":
					gk = str(DB.structure_tier(build_id, 0).get("style", gk))
				_ghost = Builder.structure_mesh(gk, Color.WHITE, _is_door(build_id) and build_rot & 1 == 1)
			else:
				_ghost = Builder.station_mesh(build_id, 1)
			Builder.tint(_ghost, Builder.ghost_mat(_build_ok))
		elif not mesh_key.ends_with("|0"):
			_ghost = Node3D.new()
			var col := Color(1.0, 0.85, 0.2, 0.35) if build_mode == "upgrade" else (Color(0.3, 0.7, 1.0, 0.35) if build_mode == "move" else (Color(0.35, 0.95, 0.45, 0.35) if build_mode == "repair" else Color(1.0, 0.25, 0.2, 0.35)))
			_ghost.add_child(Builder.part(Builder.box(Vector3(2.2, 2.9, 2.2)), col, Vector3(0, 1.45, 0), 0.5))
		if _ghost:
			add_child(_ghost)
	if _ghost and build_mode != "upgrade_all" and build_mode != "repair_all":
		_ghost.global_position = pos
		_ghost.rotation_degrees.y = rot_y


## Mejorar (o reparar) toda la casa: un recuadro amarillo (verde) sobre cada pieza que se va a tocar.
func _upgrade_all_marks(list: Variant = null, col := Color(1.0, 0.85, 0.2, 0.35)) -> Node3D:
	var g := Node3D.new()
	for n in (base.upgrade_all_list() if list == null else list):
		var m := Builder.part(Builder.box(Vector3(2.1, 0.08, 2.1) if n.kind == "foundation" else Vector3(2.1, 2.8, 0.3)),
			col, Vector3.ZERO, 0.5)
		m.position = n.global_position + Vector3(0, 0.2 if n.kind == "foundation" else 1.5, 0)
		m.rotation = n.global_rotation
		g.add_child(m)
	return g


func confirm_build() -> bool:
	if build_mode == "trap":
		return _confirm_trap()
	if build_mode == "" or base == null:
		return false
	var tgt := build_target()
	var c: Vector2i = tgt[0]
	var side: int = tgt[1]
	var done := false
	var remote := GS.visit_base if (GS.visit_base != "" and map_id == "refugio") else (Coop.host_uid if map_id == "penal" and Coop.is_guest() and Coop.players.has(Coop.host_uid) else "")
	if remote != "":   # refugio de otro de la sala (o defensas del penal del anfitrión): se hace aquí (lo pagas tú) y se le manda
		if map_id == "refugio" and not Coop.can_build_here():
			GS.message.emit("El anfitrión no deja construir en refugios ajenos")
			return false
		var tn: Node3D = null
		match build_mode:
			"place":
				done = base.place(build_id, c, side, build_rot, player.global_position) != null
			"upgrade":
				tn = base.target_at(c, side)
				done = tn != null and base.upgrade(tn)
			"upgrade_all":
				done = base.upgrade_all()
			"repair":
				tn = base.target_at(c, side)
				done = tn != null and tn.is_in_group("structure") and base.repair(tn)
			"repair_all":
				done = base.repair_all()
			"demolish":
				tn = base.target_at(c, side)
				if tn != null and tn.is_in_group("station"):
					GS.message.emit("Los bancos y muebles de otro no se pueden desmontar")
					return false
				done = tn != null and base.demolish(tn)
			_:
				GS.message.emit("En un refugio ajeno no se pueden mover muebles")
				return false
		if done:
			Coop.send_req(remote, {"t": "bop", "m": build_mode, "id": build_id, "c": [c.x, c.y], "side": side, "rot": build_rot, "z": map_id})
		_ghost_key = ""
		return done
	match build_mode:
		"place":
			done = base.place(build_id, c, side, build_rot, player.global_position) != null
		"upgrade":
			var n: Node3D = base.target_at(c, side)
			done = n != null and base.upgrade(n)
		"upgrade_all":
			done = base.upgrade_all()
		"repair":
			var rn: Node3D = base.target_at(c, side)
			done = rn != null and rn.is_in_group("structure") and base.repair(rn)
		"repair_all":
			done = base.repair_all()
		"move":
			# coger: se esconde donde estaba y se lleva como fantasma
			var m: Node3D = base.objects.get(base.ckey(c))
			if m:
				_moving = m
				m.visible = false
				build_mode = "moving"
				build_id = m.id
				build_rot = m.rot
			_ghost_key = ""
			return false
		"moving":
			if _moving and is_instance_valid(_moving) and base.move_station(_moving, c, build_rot, player.global_position):
				_moving.visible = true
				_moving = null
				build_mode = "move"
				build_id = ""
				done = true
		"demolish":
			var n2: Node3D = base.target_at(c, side)
			done = n2 != null and base.demolish(n2)
	_ghost_key = ""
	if done:
		save()
	return done


# ------------------------------------------------------------------- viajar

func enemies_near(radius: float) -> bool:
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.visible and e.hp > 0.0 and e.global_position.distance_to(player.global_position) < radius:
			return true
	return false


## Viaja a otra zona. Devuelve "" si sale bien o el motivo si no.
## Objeto clave que hay que llevar para viajar a una zona ("a|b" = cualquiera de ellos).
func has_key_item(id: String) -> bool:
	var k := str(DB.maps.get(id, {}).get("key_item", ""))
	if k == "":
		return true
	for alt in k.split("|"):
		if GS.count(alt) > 0:
			return true
	return false


## Zona de la que "estás" a efectos del mapa (en un camino, la de salida).
func here_id() -> String:
	if map.has("bunker"):   # plantas de abajo (búnker, barco, reactor): la zona de arriba
		var up := str(map["bunker"].get("up", "centinela"))
		for _k in 6:
			if not DB.maps.get(up, {}).has("bunker"):
				break
			up = str(DB.maps[up]["bunker"].get("up", "centinela"))
		return up
	return map_id if route.is_empty() else (GS.route_from if GS.route_from != "" else str(route["from"]))


## Lo que impide ir a una zona (vale para el viaje rápido y para ir andando), o "".
func _travel_block(id: String) -> String:
	if id == map_id:
		return "Ya estás aquí"
	if bool(DB.maps.get(id, {}).get("no_travel", false)):   # al Penal solo se va con el motín
		var pw := PrisonEvent.can_start() if id == "penal" else "Aún no se puede ir a ese lugar"
		if pw != "":
			return pw
		if GS.dead:
			return "Estás muerto"
		return ""
	if not DB.maps.has(id):
		return "Aún no se puede ir a ese lugar"
	if GS.dead:
		return "Estás muerto"
	if DB.map_piece(id) > GS.map_pieces:
		return "Te falta ese trozo del mapa"
	if GS.level < DB.map_unlock(id):
		return "Necesitas nivel %d para ir allí" % DB.map_unlock(id)
	if not has_key_item(id):
		return "Para ir allí necesitas %s" % str(DB.maps[id].get("key_text", DB.maps[id].get("key_item", "")))
	if bool(DB.maps[id].get("needs_train", false)) and not GS.rail_fixed():
		return "La vía a %s está cortada: arregla antes el tren de la Estación" % str(DB.maps[id].get("name", id))
	if enemies_near(10.0):
		return "Hay enemigos cerca: aléjate antes de viajar"
	return ""


## Ir andando a una zona vecina por su camino (sin gastar energía).
func walk_to(id: String) -> String:
	var why := _travel_block(id)
	var rid := DB.route_between(here_id(), id)
	if why == "" and rid == "":
		why = "No hay camino directo hasta allí"
	if why == "" and not route.is_empty():
		why = "Ya vas por un camino"
	if why != "":
		GS.message.emit(why)
		return why
	if build_mode != "":
		exit_build()
	save()
	GS.route_from = map_id
	GS.current_map = rid
	GS.save_game({})
	travelled.emit(rid)
	if get_tree().current_scene == self:
		_change_zone()
	return ""


func _build_route() -> void:
	var root := Node3D.new()
	root.name = "Camino"
	add_child(root)
	var info := RouteBuilder.build(root, route, randi())
	_route_pois = info.get("pois", {})
	# si vienes del final del camino, apareces allí
	SPAWN = info["exit"] if GS.route_from == str(route["to"]) else info["spawn"]
	player.position = SPAWN
	player.reset_physics_interpolation()
	for r in info["resources"]:
		if not DB.resources.has(str(r[0])):
			continue
		var node := ResourceScript.new()
		node.setup(str(r[0]))
		node.position = r[1]
		node.rotation.y = rng.randf_range(0, TAU)
		add_child(node)
	# muebles de las casas: lo que se dejó dentro se recuerda un día (reloj real); luego se rellenan
	var refill := float(DB.bal("house_refill_seconds", 86400))
	for f in info.get("containers", []):
		if not DB.containers.has(str(f[0])):
			continue
		var key := "%s|%s" % [map_id, f[2]]
		var saved: Dictionary = GS.route_loot.get(key, {})
		var fresh := not saved.is_empty() and GS.now() - float(saved.get("t", 0.0)) < refill
		var box := ContainerScript.new()
		box.setup(str(f[0]), rng, saved.get("items") if fresh else null)
		box.loot_key = key
		box.opened_t = float(saved.get("t", 0.0)) if fresh else 0.0
		add_child(box)
		box.global_transform = f[1]
	_houses = get_tree().get_nodes_in_group("casa")
	for c in info["creatures"]:
		if not DB.creatures.has(str(c[0])):
			continue
		var cr := CreatureScript.new()
		cr.setup(str(c[0]))
		cr.home = c[1]
		cr.position = c[1]
		cr.killed.connect(_on_creature_killed)
		add_child(cr)


## Al llegar a un extremo del camino entras en esa zona.
## Cambio de zona: aviso de «Cargando…» (se dibuja antes de que el móvil se ponga a montar la
## zona nueva) y queda apuntado en el registro.
func _change_zone() -> void:
	stop_fishing()
	_raid_abandon()
	_horse_follows()
	_leave_encounters()
	GS.mark(GS.STEP_ZONE)
	GS.loading = true
	GS.trace("cambio de zona -> %s" % GS.current_map)
	GS.event("cambio de zona -> %s" % GS.current_map)
	set_process(false)
	set_physics_process(false)
	if hud:
		hud.show_loading("", GS.current_map)
	GS.zone_change = true
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _check_route_exit() -> void:
	var L := float(route["length"])
	if player.position.z > 1.5:
		_route_arrive(str(route["from"]))
	elif player.position.z < -L - 1.5:
		_route_arrive(str(route["to"]))


func _route_arrive(dest: String) -> void:
	if _arriving:
		return
	_arriving = true
	GS.trace("final del camino %s: entras en %s (z=%.1f)" % [map_id, dest, player.position.z])
	var st: Dictionary = GS.maps_state.get(dest, {})
	st.erase("player")   # apareces en la entrada de la zona
	GS.route_from = ""
	GS.current_map = dest
	GS.save_game(st)
	travelled.emit(dest)
	if get_tree().current_scene == self:
		_change_zone()


## Viaje rápido desde el mapa: gasta energía de viaje (se recarga con el tiempo).
## Viaje rápido. En una sala con más gente se propone y viajan todos cuando aceptan (cada uno paga su energía).
func travel_to(id: String) -> String:
	var zone := "refugio" if id.begins_with("refugio@") else id
	if Coop.in_room() and not Coop.players.is_empty():
		var why0 := _travel_block(zone)
		if why0 == "Ya estás aquí" and zone == "refugio" and id != Coop.zone_key():
			why0 = ""
		if why0 != "":
			GS.message.emit(why0)
			return why0
		var cost0 := DB.travel_energy_cost(here_id(), zone)
		if GS.travel_energy_now() < cost0:
			why0 = "Te falta energía de viaje (%d de %d)" % [int(GS.travel_energy_now()), cost0]
			GS.message.emit(why0)
			return why0
		Coop.propose_travel(id, cost0)
		hud.close_panels()
		GS.message.emit("Esperando a que acepten los demás…")
		return ""
	return travel_now(id)


## Viaja ya (sin votación): lo usan el viaje en solitario y la salida de una votación aceptada por todos.
## "refugio@<uid>" = el refugio de alguien de la sala (su foto, con los permisos del anfitrión).
func travel_now(id: String) -> String:
	if map_id == "penal" and id != "penal":
		PrisonEvent.strip_loans()
	var new_visit := ""
	if id.begins_with("refugio@"):
		var owner := id.trim_prefix("refugio@")
		new_visit = "" if owner == Coop.uid or owner == "" else owner
		id = "refugio"
	var why := _travel_block(id)
	if why == "Ya estás aquí" and id == "refugio" and new_visit != _visiting:   # de un refugio de la sala a otro
		why = ""
	if why != "":
		GS.message.emit(why)
		return why
	var cost := DB.travel_energy_cost(here_id(), id)
	if not GS.spend_travel_energy(cost):
		why = "Te falta energía de viaje (%d de %d): ve andando por el camino o espera a que se recargue" % [int(GS.travel_energy_now()), cost]
		GS.message.emit(why)
		return why
	if build_mode != "":
		exit_build()
	if route.is_empty():
		save()
	GS.route_from = ""
	GS.visit_base = new_visit if id == "refugio" else ""   # (después de guardar: si no, tu refugio no se guardaría)
	GS.visit_pos = null
	if id == "penal":
		_reset_penal()
	var dest: Dictionary = GS.maps_state.get(id, {})
	if GS.visit_base == "":
		dest.erase("player")   # al llegar apareces en la entrada de la zona
	GS.current_map = id
	GS.save_game(dest)
	travelled.emit(id)
	if get_tree().current_scene == self:
		_change_zone()
	return ""


## Escaleras del búnker y su escotilla: cambia de planta y apareces en `at`.
## at = Vector3.INF: donde se quedó la última vez. visit: uid del refugio de la sala al que vas ("" = el tuyo; null = no cambia).
## Cada motín empieza de cero para todos: estanterías llenas, sin trampas, sin bolsas y sin defensas.
func _reset_penal() -> void:
	GS.maps_state.erase("penal")
	for k in GS.route_loot.keys():
		if str(k).begins_with("penal|"):
			GS.route_loot.erase(k)


func go_floor(id: String, at: Vector3, visit = null) -> void:
	if not DB.maps.has(id):
		return
	if build_mode != "":
		exit_build()
	hud.close_panels()
	save()
	GS.route_from = ""
	if visit != null:
		GS.visit_base = str(visit)
	if id != "refugio":
		GS.visit_base = ""
	if id == "penal" and map_id != "penal":   # también al ir junto al anfitrión: el penal empieza limpio para todos
		_reset_penal()
	var dest: Dictionary = GS.maps_state.get(id, {})
	if id == "refugio" and GS.visit_base != "":   # refugio de un amigo: tu refugio guardado no se toca
		GS.visit_pos = null if at == Vector3.INF else [at.x, at.z]
	elif at != Vector3.INF:
		dest["player"] = [at.x, at.z]
	GS.current_map = id
	GS.save_game(dest)
	GS.trace("cambio de planta o tren: a %s" % id)
	travelled.emit(id)
	if get_tree().current_scene == self:
		_change_zone()


# ------------------------------------------------------- muerte y botín

func _on_player_died() -> void:
	if build_mode != "":
		exit_build()
	hud.close_panels()
	var items := GS.take_all_items()
	if not items.is_empty():
		spawn_bag(player.global_position, items, true)
	hud.show_death(true)
	_death_timer = 2.5
	if str(SFX.settings.get("scenes", "todas")) != "ninguna":
		cine_focus = player.global_position
		create_tween().tween_property(self, "cine_zoom", 1.9, 2.4)
	save()


func _respawn_player() -> void:
	cine_focus = null
	cine_zoom = 1.0
	hud.show_death(false)
	GS.reset_stats()
	if map_id != "refugio":
		# Se reaparece siempre en el refugio. La mochila se queda en la zona.
		save()
		var dest: Dictionary = GS.maps_state.get("refugio", {})
		dest.erase("player")
		GS.current_map = "refugio"
		GS.save_game(dest)
		travelled.emit("refugio")
		if get_tree().current_scene == self:
			_change_zone()
		return
	player.global_position = SPAWN
	player.reset_physics_interpolation()
	camera.global_position = SPAWN + CAM_OFF * zoom()


func _on_creature_killed(c: Node3D) -> void:
	if c.is_in_group("vehicle"):   # coche blindado: quedan sus restos para registrarlos
		_vehicle_destroyed(c)
		GS.mission_kill(map_id, c.kind)
		GS.message.emit("¡%s destruido!" % str(c.data.get("name", "Coche")))
		GS.add_xp(int(c.data.get("xp", 100)))
		return
	var loot: Array = c.roll_loot(rng)
	loot.append_array(horde_drops(c))
	if not loot.is_empty() and map_id != "penal":   # en el motín no sueltan bolsas (se amontonaban)
		spawn_bag(c.global_position, loot, false)
	GS.stat_add("kills")   # logros: cazador y jefes
	if c.get("puppet") == true:   # criatura del anfitrión: cada uno se lleva su botín y su experiencia; lo demás lo lleva él
		_puppets.erase(c.net_id)
		c.start_dying(true)
		GS.add_xp(maxi(1, int(c.data.get("xp", round(float(c.data.get("health", 20)) * DB.xp_value("kill_default_per_hp", 0.25))))))
		return
	if c.get_meta("event", "") == "mega" and not _mega.is_empty():
		_mega["killed"] = int(_mega["killed"]) + 1
	if str(c.kind) in (DB.achievements.get("bosses", []) as Array):
		GS.stat_mark("bosses", str(c.kind))
	if is_boss(str(c.kind)):
		boss_died.call_deferred(c)
	var gone := c.is_in_group("night_spawn") or c.has_meta("horde")   # los de la noche y las hordas no vuelven
	if c.has_method("start_dying"):
		c.start_dying(gone)   # cae al suelo, se queda un momento y se hunde
	else:
		c.visible = false
		c.process_mode = Node.PROCESS_MODE_DISABLED
		if gone:
			c.queue_free()
	if c.is_in_group("night_spawn"):
		pass
	elif c.has_meta("respawn_key"):
		# grupos con "respawn": [mín, máx] s de reloj real (el refugio: casi no vuelven)
		var r: Array = c.get_meta("respawn_range")
		var secs := rng.randf_range(float(r[0]), float(r[1]))
		if GS.current_map.begins_with(GS.BUNKER_PREFIX) and GS.bunker_left() > 0.0:
			secs = GS.bunker_left() + 5.0   # en la incursión no vuelven: vuelven todos al reponerse
		if not GS.dead_until.has(GS.current_map):
			GS.dead_until[GS.current_map] = {}
		GS.dead_until[GS.current_map][str(c.get_meta("respawn_key"))] = GS.now() + secs
		_respawns.append({"c": c, "t": secs})
	else:
		_respawns.append({"c": c, "t": float(c.data.get("respawn", 45))})
	if c.has_meta("event") or c.has_meta("horde"):   # los del encuentro, del rescate y de las hordas no vuelven
		_respawns = _respawns.filter(func(e): return e["c"] != c)
	if c.has_meta("horde"):
		_check_town_cleared()
	if c.behavior() != "passive":
		GS.mission_kill(map_id, c.kind)   # misiones de limpiar esta zona o este camino (o de cazar)
	var xp_kill: int = int(c.data.get("xp", round(float(c.data.get("health", 20)) * DB.xp_value("kill_default_per_hp", 0.25))))
	xp_kill = int(round(xp_kill * event_xp_mult(c)))
	GS.add_xp(maxi(1, xp_kill))


# ---------------------------------------------------------------- caballo

## Caballos de la cuadra: los que quedan (el tuyo, si está aquí descansando, en el primer establo).
func _fill_stable() -> void:
	for h in get_tree().get_nodes_in_group("horse"):
		if h.mode == "stall":
			h.queue_free()
	var mine_home := GS.has_horse() and str(GS.horse.get("where", "")) == "stable"
	var coats := [1, 2, 3, 0]
	var free := int(DB.bal("stable_horses", 3)) - (1 if GS.has_horse() else 0)
	for i in mini(_stalls.size(), int(DB.bal("stable_horses", 3))):
		var mine := i == 0 and mine_home
		if i == 0 and GS.has_horse() and not mine_home:
			continue   # su establo está vacío: el caballo va contigo
		if not mine and free <= 0:
			continue
		if not mine:
			free -= 1
		var h := Horse.new("stall", int(GS.horse.get("coat", 0)) if mine else int(coats[i % coats.size()]))
		h.stall_mine = mine
		add_child(h)
		h.global_transform = _stalls[i]


## Tu caballo aparece a tu lado al entrar en la zona en la que está.
func _spawn_horse() -> void:
	if not GS.horse_here(map_id):
		return
	horse_node = Horse.new("follow", int(GS.horse.get("coat", 0)))
	add_child(horse_node)
	var p: Vector3 = player.global_position
	horse_node.global_position = p if GS.horse_mounted() else p + Vector3(1.6, 0, 1.2)
	horse_node.reset_physics_interpolation()


# ------------------------------------------------------------------ pesca

var _fish: Dictionary = {}       # pescando: {"spot", "t" (s hasta que pique), "bite" (s para tirar), "from", "rod", "line"}


## Botón de acción sobre un sitio de pesca: lanzar o, si ya pica, tirar.
func fish_action(spot: Node3D) -> void:
	if not _fish.is_empty() and _fish["spot"] == spot:
		_reel()
		return
	var i := GS.best_tool("rod")
	if i < 0:
		GS.message.emit("Necesitas una caña de pescar (se hace en el banco de trabajo)")
		SFX.play("error", -6.0)
		return
	if spot.stock <= 0:
		GS.message.emit("Aquí ya no pican: prueba en otro sitio")
		return
	stop_fishing()
	_fish = {"spot": spot, "t": rng.randf_range(float(DB.bal("fish_wait_min", 3.0)), float(DB.bal("fish_wait_max", 7.0))),
		"bite": 0.0, "from": player.global_position}
	spot.set_fishing(true)
	var to: Vector3 = spot.global_position - player.global_position
	if player.has_method("face_to"):
		player.face_to(spot.global_position)
	elif player.get("_visual"):
		player._visual.rotation.y = atan2(-to.x, -to.z)
	var rod := Builder.tool_mesh("cana_pescar")
	rod.rotation_degrees = Vector3(-35, 0, 0)
	if player.get("_visual") and player._visual.hand:
		player._visual.hand.add_child(rod)
	_fish["rod"] = rod
	var line := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.006
	cm.bottom_radius = 0.006
	cm.height = 1.0
	cm.radial_segments = 3
	line.mesh = cm
	line.material_override = Builder.mat(Color("e8e8e0"))
	add_child(line)
	_fish["line"] = line
	SFX.play("lanzar", -8.0)
	GS.message.emit("Lanzas el anzuelo… cuando se hunda el corcho, toca ¡TIRA!")


func stop_fishing() -> void:
	if _fish.is_empty():
		return
	if is_instance_valid(_fish["spot"]):
		_fish["spot"].set_fishing(false)
	for k in ["rod", "line"]:
		if _fish.has(k) and is_instance_valid(_fish[k]):
			_fish[k].queue_free()
	_fish = {}


# ------------------------------------------------------------ tren de la Estación
var _loco: Node3D = null


## La locomotora sale en la zona donde la dejaste (la Estación al principio, averiada).
func _spawn_train() -> void:
	var tc: Dictionary = map.get("train", {})
	if tc.is_empty() or GS.rail_at() != map_id:
		return
	var lp: Array = tc.get("loco", [0, 0])
	var loco := Locomotive.new()
	loco.position = Locomotive.node_pos(Vector3(float(lp[0]), 0, float(lp[1])))
	add_child(loco)
	loco.setup()
	_loco = loco


## Coste de una fase con lo que llevas: «bomba de inyección 0/1, componentes 3/6».
func _cost_line(cost: Dictionary) -> String:
	var out: Array = []
	for k in cost:
		out.append("%s %d/%d" % [DB.item_name(str(k)).to_lower(), mini(GS.count(str(k)), int(cost[k])), int(cost[k])])
	return ", ".join(out)


## Hablar con Teodoro, el maquinista: qué falta para arreglar el tren o, ya arreglado, el viaje.
## Una barra del reactor rota: se recuerda (hasta que el guardián reaparezca) para que no vuelva a curarle.
func rod_broken(rod: Node3D) -> void:
	var key := "barras|" + map_id
	var bd: Variant = GS.cleared.get(key)
	var fresh: bool = bd is Dictionary and GS.now() - float(bd.get("t", 0.0)) < float(DB.bal("rods_reset_seconds", 86400))
	var list: Array = bd["list"] if fresh else []
	var idx := int(str(rod.name).trim_prefix("Barra"))
	if not idx in list:
		list.append(idx)
	GS.cleared[key] = {"t": bd["t"] if fresh else GS.now(), "list": list}
	_dirty = maxf(_dirty, 0.0)


## Haz del faro arreglado: gira despacio y se ve de noche.
func _lighthouse_beam(p: Array) -> void:
	var pivot := Node3D.new()
	pivot.name = "HazFaro"
	pivot.position = Vector3(float(p[0]), 9.5, float(p[1]))
	add_child(pivot)
	var beam := Builder.part(Builder.cyl(0.4, 2.2, 14.0), Color(1.0, 0.93, 0.65, 0.18), Vector3(0, 0, -7.5), 1.5)
	beam.rotation_degrees.x = 90.0
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if beam.material_override is StandardMaterial3D:
		var mt: StandardMaterial3D = (beam.material_override as StandardMaterial3D).duplicate()
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		beam.material_override = mt
	pivot.add_child(beam)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.9, 0.6)
	l.omni_range = 9.0
	l.light_energy = 1.4
	pivot.add_child(l)
	var tw := create_tween().set_loops()
	tw.tween_property(pivot, "rotation:y", TAU, 8.0).from(0.0)


## Arreglar por fases (faro, barco): habla quien lo pide, dice qué le falta y se entrega con «Entregar».
func repair_dialog(key: String) -> void:
	var c := GS.repair_cfg(key)
	if c.is_empty():
		return
	if hud.tutorial:
		hud.tutorial.tip("sistema:reparar")
	var npc: Dictionary = c.get("npc", {})
	var who := str(npc.get("name", ""))
	var role := str(npc.get("role", "vecina"))
	var stages: Array = c.get("stages", [])
	var text := ""
	var buttons: Array = []
	if c.has("needs") and not GS.repair_done(str(c["needs"])):
		text = str(c.get("hello", "")) + "\n\nPero sin %s encendido nadie se arriesga a salir. Habla primero con quien lo cuida." % str(GS.repair_cfg(str(c["needs"])).get("name", "")).to_lower()
		buttons = [["Adiós", null]]
	elif not GS.repair_done(key):
		var sd: Dictionary = stages[GS.repair_stage(key)]
		if GS.repair_stage(key) == 0:
			text = str(c.get("hello", "")) + " "
		text += "%s\n\nFase %d de %d · %s. Me hace falta: %s." % [str(sd.get("say", "")), GS.repair_stage(key) + 1, stages.size(),
			str(sd.get("name", "")), _cost_line(sd.get("cost", {}))]
		buttons = [["Luego vuelvo", null], ["Entregar", func(): _repair_give(key)]]
	else:
		text = str(c.get("done_say", "Gracias por todo."))
		buttons = [["Adiós", null]]
		for d in c.get("dests", []):
			var dest := str(d)
			if DB.maps.has(dest):
				buttons.append(["Llévame a %s" % str(DB.maps[dest].get("name", dest)), func(): sail_to(dest)])
	hud.open_speech(role, who, str(c.get("name", "")), text, buttons)


func _repair_give(key: String) -> void:
	var c := GS.repair_cfg(key)
	var why := GS.repair_do(key)
	if why != "":
		GS.message.emit(why)
		SFX.play("error")
		return
	SFX.play("fabricar")
	if GS.repair_done(key):
		GS.message.emit("¡%s arreglado!" % str(c.get("name", key)))
		SFX.play("nivel", -4.0)
		GS.solo_tick()
		GS.pending_scene = "reparado_" + key
		go_floor.call_deferred(map_id, player.global_position)   # se vuelve a montar: faro encendido, barco arreglado, mercader
		return
	else:
		GS.message.emit("%s: fase %d de %d hecha" % [str(c.get("name", key)), GS.repair_stage(key), (c.get("stages", []) as Array).size()])
	repair_dialog.call_deferred(key)


## El barco arreglado te lleva por la costa sin gastar energía de viaje.
func sail_to(dest: String) -> void:
	if not GS.repair_done("barco"):
		return
	GS.message.emit("Zarpáis hacia %s" % str(DB.maps[dest].get("name", dest)))
	SFX.play("bocina")
	var sp: Array = DB.maps[dest].get("spawn", [0, 0])
	go_floor(dest, Vector3(float(sp[0]), 0, float(sp[1])))


func train_dialog(loco: Node3D = null) -> void:
	if loco == null:
		loco = _loco
	var stages := GS.rail_stages()
	var text := ""
	var buttons: Array = []
	if not GS.rail_fixed():
		var st: Dictionary = stages[GS.rail_stage()]
		if not GS.rail.get("met", false):
			GS.rail["met"] = true
			text = "Soy Teodoro, conducía esta máquina antes de todo esto. Si la ponemos en marcha, la vía llega hasta la Central Nuclear. "
		text += "%s\n\nFase %d de %d · %s. Me hace falta: %s." % [str(st.get("say", "")), GS.rail_stage() + 1, stages.size(),
			str(st.get("name", "")), _cost_line(st.get("cost", {}))]
		buttons = [["Luego vuelvo", null], ["Entregar", func(): _train_repair(loco)]]
	else:
		var n := GS.rail_refuel()   # lo que traigas de combustible va al depósito
		if n > 0:
			SFX.play("beber")
			text = "Echo al depósito los %d bidones que traes. " % n
		var trip := int(GS.rail_cfg().get("trip", 3))
		text += "Depósito: %d de %d de combustible; cada viaje gasta %d. " % [GS.rail_fuel(), int(GS.rail_cfg().get("tank", 30)), trip]
		text += "¿Adónde vamos?" if GS.rail_fuel() >= trip else "Así no llegamos: tráeme combustible (se destila en la destilería)."
		buttons = [["Adiós", null]]
		if GS.rail_fuel() >= trip:
			for d in map.get("train", {}).get("dests", []):
				var dest := str(d)
				if DB.maps.has(dest):
					buttons.append([train_label(dest), func(): train_go(dest)])
	hud.open_speech("maquinista", "Teodoro", "La locomotora", text, buttons)


## Botón del destino: «A la Central», «A Valdecruces», «A la Estación».
func train_label(dest: String) -> String:
	match dest:
		"central":
			return "A la Central"
		"estacion":
			return "A la Estación"
	return "A %s" % str(DB.maps.get(dest, {}).get("name", dest))


func _train_repair(loco: Node3D) -> void:
	var name_ := str(GS.rail_stages()[mini(GS.rail_stage(), GS.rail_stages().size() - 1)].get("name", ""))
	var why := GS.rail_repair()
	if why != "":
		GS.message.emit(why)
		SFX.play("error")
		return
	SFX.play("fabricar")
	GS.message.emit("Tren: %s listo" % name_.to_lower() if not GS.rail_fixed() else "¡El tren está arreglado!")
	GS.trace("tren: fase %d de %d" % [GS.rail_stage(), GS.rail_stages().size()])
	if loco and is_instance_valid(loco):
		loco.refresh()
	save()
	if GS.rail_fixed():
		SFX.play("bocina")
	call_deferred("train_dialog", loco)


## Subirse al tren: gasta combustible del depósito (no energía de viaje) y apareces en el andén del otro lado.
func train_go(dest: String) -> String:
	var why := ""
	var trip := int(GS.rail_cfg().get("trip", 3))
	if not GS.rail_fixed():
		why = "El tren aún no está arreglado"
	elif GS.rail_fuel() < trip:
		why = "Falta combustible en el depósito (%d de %d)" % [GS.rail_fuel(), trip]
	elif not DB.maps.has(dest) or not DB.maps[dest].has("train"):
		why = "El tren no va a ese sitio"
	elif GS.level < DB.map_unlock(dest):
		why = "Necesitas nivel %d para ir allí" % DB.map_unlock(dest)
	elif DB.map_piece(dest) > GS.map_pieces:
		why = "Te falta ese trozo del mapa"
	if why != "":
		GS.message.emit(why)
		SFX.play("error")
		return why
	var cs := play_cutscene("tren", {})
	if cs:
		cs.finished.connect(func(): _train_depart(dest, trip))
		return ""
	_train_depart(dest, trip)
	return ""


func _train_depart(dest: String, trip: int) -> void:
	GS.rail["fuel"] = GS.rail_fuel() - trip
	GS.rail["at"] = dest
	SFX.play("bocina")
	GS.message.emit("El tren arranca hacia %s" % str(DB.maps[dest].get("name", dest)))
	var lp: Array = DB.maps[dest]["train"].get("loco", [0, 0])
	go_floor(dest, Locomotive.platform_spot(Vector3(float(lp[0]), 0, float(lp[1]))))


# ------------------------------------------------------------ Valdecruces: se vacía y se vuelve a llenar
## Clave en GS.cleared con la hora (unix) a la que el pueblo se vuelve a llenar.
static func town_key(id: String) -> String:
	return "vacio|%s" % id


## El pueblo está limpio (las hordas no salen) hasta que pase su hora.
func town_empty() -> bool:
	return map.has("cycle") and float(GS.cleared.get(town_key(map_id), 0.0)) > GS.now()


## Infectados de las hordas que quedan en pie.
func horde_left() -> int:
	return get_tree().get_nodes_in_group("horde").filter(func(c): return is_instance_valid(c) and c.hp > 0.0).size()


## Al entrar: si ya pasó la hora, el pueblo se ha vuelto a llenar (hordas y casas con el botín nuevo).
func _town_refill_check() -> void:
	var key := town_key(map_id)
	if not map.has("cycle") or not GS.cleared.has(key) or float(GS.cleared[key]) > GS.now():
		return
	GS.cleared.erase(key)
	for k in GS.route_loot.keys():
		if str(k).begins_with(map_id + "|") and not GS.route_loot[k].get("keep", false):
			GS.route_loot.erase(k)
	GS.trace("%s se vuelve a llenar" % map_id)
	GS.message.emit("%s se ha vuelto a llenar de infectados… y de cosas que saquear" % str(map.get("name", map_id)))


func _check_town_cleared() -> void:
	if not map.has("cycle") or town_empty() or horde_left() > 0:
		return
	var cyc: Dictionary = map["cycle"]
	var r: Array = cyc.get("refill", [14400, 28800])
	if Calendar.is_weekly("horda"):   # semana de la horda: vuelven antes
		var rm := float(Calendar.weekly().get("refill_mult", 0.5))
		r = [float(r[0]) * rm, float(r[1]) * rm]
	var secs := rng.randf_range(float(r[0]), float(r[1]))
	GS.cleared[town_key(map_id)] = GS.now() + secs
	GS.add_xp(int(cyc.get("xp", 150)))
	SFX.play("nivel")
	GS.message.emit("¡%s está limpio! Quedará vacío unas %d horas" % [str(map.get("name", map_id)), roundi(secs / 3600.0)])
	GS.trace("%s limpio durante %d s" % [map_id, int(secs)])
	_dirty = 0.1


## Línea de estado en el pueblo: cuántos quedan cuando ya son pocos.
var _town_n := -1
var _town_t := 0.0


func town_status() -> String:
	if not map.has("cycle") or town_empty():
		return ""
	_town_t -= get_process_delta_time()
	if _town_t <= 0.0 or _town_n < 0:
		_town_t = 0.5
		_town_n = horde_left()
	var n := _town_n
	return "Quedan %d infectados en el pueblo" % n if n > 0 and n <= 6 else ""


# ------------------------------------------------------------ radiación (Central Nuclear)
var _geiger_t := 0.0
var _rad_warned := false


## Dosis por segundo en `p`: la de fondo de la zona y la de los charcos calientes (más en el centro).
func rad_at(p: Vector3) -> float:
	var rc: Dictionary = map.get("radiation", {})
	if rc.is_empty():
		return 0.0
	var dose := float(rc.get("base", 0.0))
	for s in rc.get("spots", []):
		var d := Vector2(p.x - float(s[0]), p.z - float(s[1])).length()
		if d < float(s[2]):
			dose += float(s[3]) * (1.0 - d / float(s[2]) * 0.6)
	return dose


func _update_radiation(delta: float) -> void:
	GS.rad_rate = rad_at(player.global_position)
	if GS.rad_rate > 0.0 and GS.has_geiger():
		# el contador chasquea más deprisa cuanto más dosis
		_geiger_t -= delta
		if _geiger_t <= 0.0:
			SFX.play("geiger")
			_geiger_t = randf_range(0.15, 1.0) / (0.4 + GS.rad_rate * (1.0 - GS.rad_protection()) * 6.0)
	var harm := float(DB.bal("rad_harm", 40.0))
	if GS.rad > harm and not _rad_warned:
		_rad_warned = true
		queue_scene("radiacion")
		GS.message.emit("La radiación te está quitando vida: tómate unas pastillas de yodo y aléjate de los charcos")
	elif GS.rad < harm - 10.0:
		_rad_warned = false


# ------------------------------------------------------------ tiempo y abrigo

var _cold_warned := false
var _heat_warned := false
var _thunder_t := 6.0


## Frío y calor del superviviente (cada segundo): temperatura, ropa y fuegos cerca. Tormenta: truenos.
func _update_weather(dt: float) -> void:
	if GS.storming() and not bool(map.get("indoor", false)) and not GS.scenes_seen.has("tormenta"):
		queue_scene("tormenta")
	var t := float(GS.temperature())
	var near := near_fire()
	var feel := t + GS.warmth() + (float(DB.bal("fire_warmth", 20.0)) if near else 0.0)
	GS.cold = maxf(float(DB.bal("cold_limit", 6.0)) - feel, 0.0)
	var hot := t + GS.warmth() * float(DB.bal("warm_in_heat", 0.4)) - GS.wear_bonus("cool")
	GS.heat = maxf(hot - float(DB.bal("heat_limit", 27.0)), 0.0)
	if GS.cold > 0.0 and not _cold_warned:
		_cold_warned = true
		GS.message.emit("Tienes frío: abrígate o acércate a un fuego")
	elif GS.cold <= 0.0:
		_cold_warned = false
	if GS.heat > 0.0 and not _heat_warned:
		_heat_warned = true
		GS.message.emit("Hace mucho calor: tendrás más sed. Un sombrero de paja ayuda")
	elif GS.heat <= 0.0:
		_heat_warned = false
	if GS.storming() and not bool(map.get("indoor", false)):
		_thunder_t -= dt
		if _thunder_t <= 0.0:
			_thunder_t = randf_range(7.0, 18.0)
			daynight.flash = 1.0
			get_tree().create_timer(randf_range(0.4, 1.6)).timeout.connect(func(): SFX.play("trueno"))


## Hay un fuego encendido cerca (hoguera o cocina con fuego, molotov ardiendo, antorcha en la mano).
func near_fire() -> bool:
	if GS.hand != null and str(GS.hand.get("id", "")) == "antorcha":
		return true
	var r := float(DB.bal("fire_reach", 4.0))
	for st in get_tree().get_nodes_in_group("station"):
		if st.burns() and st.fuel > 0.0 and st.global_position.distance_to(player.global_position) < r:
			return true
	for f in get_tree().get_nodes_in_group("fire"):
		if f.burning and f.global_position.distance_to(player.global_position) < r:
			return true
	return false


## Línea de estado del tiempo: frío, calor o tormenta ("" si no pasa nada).
func weather_status() -> String:
	if GS.cold > 0.0:
		return "Frío %d°%s" % [GS.temperature(), "  · te estás helando" if GS.cold > float(DB.bal("cold_harm", 8.0)) else ""]
	if GS.heat > 0.0:
		return "Calor %d°%s" % [GS.temperature(), "  · golpe de calor" if GS.heat > float(DB.bal("heat_harm", 8.0)) else ""]
	if GS.storming() and not bool(map.get("indoor", false)):
		return "Tormenta"
	return ""


## Texto de la radiación para la línea de estado ("" si no hay). Con contador Geiger se ve la dosis exacta.
func rad_status() -> String:
	if GS.rad < 1.0 and GS.rad_rate <= 0.0:
		return ""
	if GS.has_geiger():
		var t := "Radiación %d" % int(GS.rad)
		if GS.rad_rate > 0.0:
			t += "  +%s/s" % String.num(GS.rad_rate * (1.0 - GS.rad_protection()), 2).replace(".", ",")
		return t
	return "Radiación %s (sin contador Geiger)" % ("alta" if GS.rad > 60.0 else "media" if GS.rad > 30.0 else "baja")


## Charcos radiactivos: discos verdes que brillan (los de "spots").
func _build_radiation() -> void:
	GS.rad_rate = 0.0
	var rc: Dictionary = map.get("radiation", {})
	if rc.is_empty() or map.has("bunker"):
		return
	var node := Node3D.new()
	node.name = "Radiacion"
	add_child(node)
	for s in rc.get("spots", []):
		var p := Vector3(float(s[0]), 0, float(s[1]))
		var r := float(s[2])
		node.add_child(Builder.part(_disc(r * 0.45, 0.03), Color("4fbf3a"), p + Vector3(0, 0.03, 0), 0.7))
		node.add_child(Builder.part(_disc(r * 0.75, 0.02), Color("3f6a34"), p + Vector3(0, 0.02, 0)))
		node.add_child(Builder.part(_disc(r, 0.015), Color("5a5c40"), p + Vector3(0, 0.012, 0)))


func fish_status() -> String:
	if _fish.is_empty():
		return ""
	return "¡Pica! ¡Tira!" if float(_fish["bite"]) > 0.0 else "Pescando…"


func _update_fishing(delta: float) -> void:
	if _fish.is_empty():
		return
	var spot: Node3D = _fish["spot"]
	if not is_instance_valid(spot) or GS.dead or player.global_position.distance_to(_fish["from"]) > 0.8 or GS.best_tool("rod") < 0:
		stop_fishing()
		return
	# sedal de la punta de la caña al corcho
	if _fish.has("rod") and is_instance_valid(_fish["rod"]) and _fish["rod"].is_inside_tree():
		var a: Vector3 = _fish["rod"].to_global(Vector3(0, 2.05, 0))
		var b: Vector3 = spot.bobber.global_position + Vector3(0, 0.15, 0)
		var ln: MeshInstance3D = _fish["line"]
		ln.global_position = (a + b) / 2.0
		ln.scale = Vector3(1, maxf(a.distance_to(b), 0.01), 1)
		if a.distance_to(b) > 0.01:
			ln.look_at(b, Vector3.UP if absf((b - a).normalized().dot(Vector3.UP)) < 0.99 else Vector3.RIGHT)
			ln.rotate_object_local(Vector3.RIGHT, PI / 2.0)
	if float(_fish["bite"]) > 0.0:
		_fish["bite"] = float(_fish["bite"]) - delta
		if float(_fish["bite"]) <= 0.0:
			spot.biting = false
			_fish["t"] = rng.randf_range(float(DB.bal("fish_wait_min", 3.0)), float(DB.bal("fish_wait_max", 7.0)))
			GS.message.emit("Se ha escapado… vuelve a esperar")
		return
	_fish["t"] = float(_fish["t"]) - delta
	if float(_fish["t"]) <= 0.0:
		_fish["bite"] = float(DB.bal("fish_window", 1.5))
		spot.biting = true
		SFX.play("clic", -2.0)
		SFX.vibrate(60)


## Tirar: si pica, sacas el pez (a veces una lubina, a veces basura); si no, se asusta.
func _reel() -> void:
	var spot: Node3D = _fish["spot"]
	if float(_fish["bite"]) <= 0.0:
		_fish["t"] = rng.randf_range(float(DB.bal("fish_wait_min", 3.0)), float(DB.bal("fish_wait_max", 7.0)))
		GS.message.emit("Demasiado pronto: el pez se ha asustado")
		return
	var roll := rng.randf()
	var id := "pescado"
	if roll < float(DB.bal("fish_junk", 0.1)):
		id = "lata_vacia" if rng.randf() < 0.5 else "botella_vacia"
	elif roll < float(DB.bal("fish_junk", 0.1)) + float(DB.bal("fish_big", 0.2)):
		id = "pescado_grande"
	var left := GS.add_item(id, 1)
	if left > 0:
		spawn_bag(player.global_position + player.facing() * -0.8, [GS.make_item(id, left)], false)
	fly_icon(id, spot.global_position)
	GS.wear_slot_item(GS.best_tool("rod"))
	GS.add_xp(int(DB.xp_value("fish", 6)))
	if id.begins_with("pescado"):
		GS.stat_add("fish")
	SFX.play("recoger")
	GS.message.emit("¡Has sacado %s!" % DB.item_name(id).to_lower() if id.begins_with("pescado") else "Solo era %s…" % DB.item_name(id).to_lower())
	spot.stock -= 1
	spot.biting = false
	_fish["bite"] = 0.0
	_fish["t"] = rng.randf_range(float(DB.bal("fish_wait_min", 3.0)), float(DB.bal("fish_wait_max", 7.0)))
	_dirty = 0.1
	if spot.stock <= 0:
		GS.message.emit("Ya no pican más aquí")
		stop_fishing()


# ------------------------------------------------------------------ caravana

## La caravana de Ruperto: algunos días acampa en un camino (GS.caravan_today). Carro con mostrador (estación
## "caravana", ofertas que cambian cada día), la mula, una hoguera y el buhonero.
func _spawn_caravan(force := false) -> Node3D:
	if route.is_empty():
		return null
	if not force and not GS.dev_caravan_next:
		if GS.testing and not GS.test_events:
			return null
		if GS.caravan_today() != map_id:
			return null
	GS.dev_caravan_next = false
	var z := -float(route["length"]) * 0.55
	var cx := RouteBuilder.center_x(route, z)
	var at := Vector3(cx + 4.2, 0, z)
	for n in get_tree().get_nodes_in_group("resource"):   # despeja el sitio
		if (n as Node3D).global_position.distance_to(at) < 7.0:
			n.queue_free()
	var st := StationScript.new()
	st.stage = DB.station_phases("caravana").size()
	st.setup("caravana", 1, "z|caravana", 1)   # el mostrador mira al camino
	st.position = at
	st.add_to_group("caravan")
	add_child(st)
	var mule := HorseModel.new(2, false)
	mule.position = at + Vector3(0.6, 0, -3.4)
	mule.rotation.y = PI * 0.08
	add_child(mule)
	var npc := Npc.new("buhonero", {"name": "Ruperto", "work": "idle"})
	npc.position = at + Vector3(-1.9, 0, 0.9)
	npc.rotation.y = PI / 2.0
	add_child(npc)
	queue_scene("caravana", {"target": npc})
	var fire := Node3D.new()
	fire.position = at + Vector3(-0.8, 0, 3.2)
	for k in 4:
		var log_ := Builder.part(Builder.cyl(0.07, 0.07, 0.8), Color("5e3b1f"), Vector3(0, 0.08, 0))
		log_.rotation = Vector3(PI / 2.0, k * PI / 4.0, 0)
		fire.add_child(log_)
	fire.add_child(Builder.part(Builder.sphere(0.2, 0.35), Color(1.0, 0.55, 0.15), Vector3(0, 0.2, 0), 3.0))
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.7, 0.4)
	l.light_energy = 1.2
	l.omni_range = 6.0
	l.position = Vector3(0, 0.8, 0)
	fire.add_child(l)
	add_child(fire)
	GS.message.emit("La caravana de Ruperto ha acampado en este camino")
	GS.trace("caravana en %s" % map_id)
	return st


## Una vez al día, al llegar a cualquier zona: dónde está hoy la caravana.
func _caravan_rumor() -> void:
	if GS.testing and not GS.test_events:
		return
	var day := int(GS.now() / 86400.0)
	if GS.caravan_told == day:
		return
	var rid := GS.caravan_today()
	if rid == "" or rid == map_id:
		return
	GS.caravan_told = day
	GS.message.emit("Dicen que hoy la caravana de Ruperto está en: %s" % str(DB.routes[rid].get("name", rid)))


# ------------------------------------------------------------------ perro

## Tu perro te acompaña a todas partes (salvo si lo has dejado guardando el refugio). Sin perro, en los caminos
## puede salir uno herido (`dog_route_chance`).
func _spawn_dog() -> void:
	if not GS.has_dog():
		if not route.is_empty():
			_maybe_hurt_dog()
		return
	var stay := bool(GS.dog.get("stay", false))
	if stay and map_id != "refugio":
		return
	if bool(GS.dog.get("down", false)):   # al cambiar de zona se recupera un poco y te alcanza
		GS.dog["down"] = false
		GS.dog["health"] = maxf(float(GS.dog.get("health", 0.0)), float(DB.bal("dog_recover", 25.0)))
	dog_node = Dog.new("stay" if stay else "follow")
	add_child(dog_node)
	dog_node.global_position = Vector3(3, 0, 3) if stay else player.global_position + Vector3(-1.4, 0, 1.2)
	dog_node.reset_physics_interpolation()


## Perro herido junto al camino (con una venda y carne se viene contigo).
func _maybe_hurt_dog(force := false) -> Node3D:
	if GS.has_dog() or route.is_empty():
		return null
	if not force and not GS.dev_dog_next:
		if GS.testing and not GS.test_events:
			return null
		if GS.level < int(DB.bal("dog_level", 3)) or randf() > float(DB.bal("dog_route_chance", 0.35)):
			return null
	GS.dev_dog_next = false
	var z := -float(route["length"]) * 0.45
	var d := Dog.new("hurt")
	add_child(d)
	d.global_position = Vector3(RouteBuilder.center_x(route, z) + 2.2, 0, z)
	d.reset_physics_interpolation()
	dog_node = d
	GS.trace("perro herido en el camino %s" % map_id)
	return d


## «Rastrear» (ventana del perro): elige un sitio libre cerca y el perro va a escarbar.
func dog_track() -> String:
	var why := GS.dog_can_track(map_id)
	if why == "" and (dog_node == null or not is_instance_valid(dog_node) or not dog_node.alive()):
		why = "Tu perro no está aquí"
	if why != "":
		GS.message.emit(why)
		return why
	dog_node.track(_dig_spot())
	GS.message.emit("%s olfatea el suelo y sale corriendo…" % str(GS.dog["name"]))
	return ""


func _dig_spot() -> Vector3:
	var space := get_world_3d().direct_space_state
	var p0: Vector3 = player.global_position
	var shape := SphereShape3D.new()
	shape.radius = 1.0
	for i in 40:
		var p: Vector3
		if not route.is_empty():
			var L := float(route["length"])
			var z := clampf(p0.z - rng.randf_range(8.0, 22.0) * (1.0 if rng.randf() < 0.7 else -1.0), -L + 6.0, -6.0)
			p = Vector3(RouteBuilder.center_x(route, z) + rng.randf_range(-2.5, 2.5), 0, z)
		else:
			var a := rng.randf() * TAU
			var r := rng.randf_range(10.0, 24.0)
			p = p0 + Vector3(cos(a) * r, 0, sin(a) * r)
			if absf(p.x) > _half - 4.0 or absf(p.z) > _half - 4.0:
				continue
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.transform = Transform3D(Basis(), p + Vector3(0, 1.1, 0))
		q.collision_mask = 1
		if space.intersect_shape(q, 1).is_empty():
			return p
	return p0 + player.facing() * 4.0


## El perro ha escarbado: queda un alijo enterrado para registrarlo (uno por zona y día).
func dog_found(spot: Vector3) -> void:
	queue_scene("perro_rastreo", {"target": dog_node})
	GS.dog["dug"][map_id] = GS.now()
	_zone_container("alijo_enterrado", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(spot.x, 0, spot.z)), "%s|alijo" % map_id, rng)
	SFX.play("recoger")
	GS.message.emit("¡%s ha desenterrado algo! Regístralo" % str(GS.dog.get("name", "Tu perro")))
	GS.add_xp(int(DB.xp_value("dog_found", 15)))
	GS.trace("perro: alijo en %s" % map_id)
	_dirty = 0.1


## Ventana del perro: «Quédate en el refugio» / «Ven conmigo».
func dog_stay(stay: bool) -> void:
	if not GS.has_dog():
		return
	GS.dog["stay"] = stay
	var n := str(GS.dog["name"])
	if dog_node and is_instance_valid(dog_node) and dog_node.alive():
		if stay and map_id != "refugio":
			GS.message.emit("%s vuelve al refugio a guardarlo" % n)
			dog_node.queue_free()
			dog_node = null
		else:
			dog_node.mode = "stay" if stay else "follow"
			GS.message.emit(("%s se queda guardando el refugio" if stay else "%s se viene contigo") % n)
	_dirty = 0.1


func mount_horse() -> void:
	if horse_node == null or not is_instance_valid(horse_node) or GS.horse_mounted():
		return
	player.global_position = Vector3(horse_node.global_position.x, player.floor_y, horse_node.global_position.z)
	player.reset_physics_interpolation()
	player.crouching = false
	GS.horse["mounted"] = true
	queue_scene("caballo")
	SFX.play("recoger")
	GS.inventory_changed.emit()


func dismount_horse() -> void:
	if not GS.horse_mounted():
		return
	GS.horse["mounted"] = false
	if horse_node and is_instance_valid(horse_node):
		var f: Vector3 = player.facing()
		horse_node.dismount_at(player.global_position, Vector3(f.z, 0, -f.x))
	GS.inventory_changed.emit()


## «Mandar a la cuadra»: se va (en La Atalaya, vuelve a su establo).
func send_horse_home() -> void:
	GS.horse_to_stable()
	if horse_node and is_instance_valid(horse_node):
		horse_node.queue_free()
		horse_node = null
	if not _stalls.is_empty():
		_fill_stable()
	_dirty = 0.1


## Al cambiar de zona, tu caballo viene contigo si vas montado o lo tienes cerca.
func _horse_follows() -> void:
	if DB.maps.get(GS.current_map, {}).has("bunker") or map.has("bunker"):
		return   # el caballo no baja al búnker: espera arriba
	if GS.horse_here(map_id) and map_id != GS.current_map:
		if GS.horse_mounted() or (horse_node and is_instance_valid(horse_node) and horse_node.global_position.distance_to(player.global_position) < 25.0):
			GS.horse["where"] = GS.current_map


## Tocar el caballo en la pantalla abre su ventana.
func pick_horse(screen_pos: Vector2) -> bool:
	if horse_node == null or not is_instance_valid(horse_node) or camera == null:
		return false
	var wp: Vector3 = horse_node.global_position + Vector3(0, 1.2, 0)
	if camera.is_position_behind(wp):
		return false
	if camera.unproject_position(wp).distance_to(screen_pos) < float(DB.bal("horse_pick_px", 90.0)):
		hud.open_horse()
		return true
	return false


## Base Centinela: sin infectados en la base, los supervivientes abren su recinto (para siempre).
func _check_camp_cleared() -> void:
	if _camp_gate == null or _camp_gate.is_open:
		return
	if _camp_gate.remaining() > 0:
		return
	GS.cleared[map_id] = true
	_camp_gate.open()
	SFX.play("nivel")
	GS.message.emit("¡Base limpia! Los supervivientes abren la puerta del recinto")
	GS.add_xp(int(DB.xp_value("camp_cleared", 150)))
	_dirty = 0.1


# ---------------------------------------------------------------- guardado

func world_dict() -> Dictionary:
	var bags: Array = []
	for b in get_tree().get_nodes_in_group("bag"):
		if is_instance_valid(b) and not b.is_queued_for_deletion() and not b.items.is_empty():
			bags.append(b.to_dict())
	return {
		"map": map_id,
		"player": [player.global_position.x, player.global_position.z],
		"bags": bags,
		"base": base.to_list() if base else [],
		# el penal empieza limpio cada motín: sus trampas no se guardan (las copias de un invitado tampoco)
		"traps": [] if map_id == "penal" else get_tree().get_nodes_in_group("trap").filter(func(t): return not t.is_queued_for_deletion() and not t.replica).map(func(t): return t.to_dict()),
	}


func _load_world(w: Dictionary) -> void:
	var p: Array = w.get("player", [SPAWN.x, SPAWN.z])
	if not GS.dead:
		player.position = Vector3(float(p[0]), 0, float(p[1]))
		player.reset_physics_interpolation()
	for b in w.get("bags", []):
		var pos: Array = b.get("pos", [0, 0])
		var items: Array = b.get("items", [])
		for it in items:
			it["qty"] = int(it["qty"])
			if it.has("dur"):
				it["dur"] = int(it["dur"])
		spawn_bag(Vector3(float(pos[0]), 0, float(pos[1])), items, bool(b.get("player", false)), bool(b.get("pile", false)))
	_visiting = GS.visit_base if map_id == "refugio" else ""
	if base and map_id == "refugio" and GS.visit_base != "":   # refugio de alguien de la sala: su foto
		load_visit_base(Coop.bases.get(GS.visit_base, []))
		GS.message.emit("Refugio de %s" % Coop.name_of(GS.visit_base))
	elif base:
		base.load_list(w.get("base", []))
		if map_id == "refugio" and not Coop.pending_builds.is_empty():   # lo que construyeron otros mientras no estabas
			for q in Coop.pending_builds:
				base.place_remote(str(q["id"]), Vector2i(int(q["c"][0]), int(q["c"][1])), int(q.get("side", 0)), int(q.get("rot", 0)))
			Coop.pending_builds.clear()
	for t in ([] if map_id == "penal" else w.get("traps", [])):
		var tp: Array = t.get("pos", [0, 0])
		var tpos := Vector3(float(tp[0]), 0, float(tp[1]))
		tpos.y = base.floor_height(tpos) if base else 0.0
		spawn_trap(tpos, int(t.get("uses", 4)), float(t.get("rot", 0.0)), str(t.get("item", "trampa_pinchos")))


# ------------------------------------------------------------- misiones

## Pone en su sitio lo que piden las misiones activas de «ir a buscar» (si estás en esa zona o camino
## y aún no lo llevas). Sale en un bulto con bengala.
func spawn_mission_items() -> void:
	for id in GS.active_missions():
		var m: Dictionary = DB.missions[id]
		if str(m.get("type", "")) != "fetch" or GS.count(str(m["item"])) > 0:
			continue
		var already := false
		for c in get_tree().get_nodes_in_group("mission_item"):
			if c.get_meta("mission", "") == id:
				already = true
		if already:
			continue
		var tf: Variant = mission_spot(m.get("place", {}))
		if tf == null:
			continue
		var box := ContainerScript.new()
		box.setup("mision", RandomNumberGenerator.new(), [GS.make_item(str(m["item"]))])
		box.add_to_group("mission_item")
		box.set_meta("mission", id)
		add_child(box)
		box.global_transform = tf
		GS.trace("misión %s: objeto puesto" % id)


## Tras aceptar o entregar en la ventana de hablar: objeto en su sitio, recompensa que no cabe al suelo.
func _on_missions_changed() -> void:
	spawn_mission_items()
	_spawn_escorts()
	_check_siege()
	_mega_setup()
	_market_setup()
	_spawn_ambushes()
	if str(map.get("event", "")) == "prison" and prison == null:
		prison = PrisonEvent.new()
		add_child(prison)
	# escoltas de misiones ya entregadas: se despiden y se van
	for a in get_tree().get_nodes_in_group("ally"):
		var mid := str(a.info.get("mission", ""))
		if mid != "" and a.mode == "follow" and not mid in GS.active_missions():
			a.say("¡Hasta la próxima!", 2.0)
			a.leave_to(Vector3(a.global_position.x * 0.3, 0, -10.0))
	if not GS.pending_drop.is_empty():
		spawn_bag(player.global_position + Vector3(1.2, 0, 0.6), GS.pending_drop, true)
		GS.pending_drop = []
		GS.message.emit("Lo que no cabía en la mochila está en una bolsa a tu lado")
	for n in get_tree().get_nodes_in_group("npc"):
		if n.has_method("refresh_mark"):
			n.refresh_mark()
	_dirty = maxf(_dirty, 0.0)


## Dónde está el sitio de una misión en el mapa o camino cargado (null si no es aquí).
func mission_spot(place: Dictionary) -> Variant:
	if place.has("route"):
		if route.is_empty() or str(place["route"]) != map_id or not _route_pois.has(str(place.get("poi", ""))):
			return null
		var off: Array = place.get("offset", [0, 0])
		var ptf: Transform3D = _route_pois[str(place["poi"])]
		return Transform3D(ptf.basis, ptf * Vector3(float(off[0]), 0, float(off[1])))
	if place.has("map") and route.is_empty() and str(place["map"]) == map_id:
		var pa: Array = place.get("pos", [0, 0])
		return Transform3D(Basis.IDENTITY, Vector3(float(pa[0]), 0, float(pa[1])))
	return null


## Mueble registrable de una zona: lo que se dejó dentro se recuerda (un día; el baúl propio, siempre).
func _zone_container(kind: String, tf: Transform3D, key: String, rng: RandomNumberGenerator) -> Node3D:
	var refill := float(DB.bal("house_refill_seconds", 86400))
	var saved: Dictionary = GS.route_loot.get(key, {})
	var keep := bool(DB.containers.get(kind, {}).get("keep", false))
	var fresh := not saved.is_empty() and (keep or GS.now() - float(saved.get("t", 0.0)) < refill)
	var box := ContainerScript.new()
	box.setup(kind, rng, saved.get("items") if fresh else null)
	box.loot_key = key
	box.opened_t = float(saved.get("t", 0.0)) if fresh else 0.0
	add_child(box)
	box.global_transform = tf
	return box


func save() -> void:
	GS.mark(GS.STEP_SAVE)
	_save_route_loot()
	if map_id == "refugio" and _visiting != "":   # el refugio cargado es la foto de un amigo: tu refugio no se toca
		GS.save_game({}, true)
		return
	GS.save_game(world_dict() if route.is_empty() else {})


## Camino: lo que queda en los muebles ya registrados (y se olvida lo que lleva más de un día).
func _save_route_loot() -> void:
	var refill := float(DB.bal("house_refill_seconds", 86400))
	for k in GS.route_loot.keys():
		if not GS.route_loot[k].get("keep", false) and GS.now() - float(GS.route_loot[k].get("t", 0.0)) >= refill:
			GS.route_loot.erase(k)
	for c in get_tree().get_nodes_in_group("container"):
		if c.get("loot_key") != null and c.loot_key != "" and c.opened_t > 0.0:
			GS.route_loot[c.loot_key] = {"t": c.opened_t, "items": c.storage.duplicate(true)}
			if c.data.get("keep", false):
				GS.route_loot[c.loot_key]["keep"] = true


## Dentro de una casa se esconden el tejado y lo alto de las paredes para ver las habitaciones.
func _update_houses() -> void:
	var p: Vector3 = player.global_position
	for h in _houses:
		if not is_instance_valid(h):
			continue
		var lp: Vector3 = h.to_local(p)
		var half: Vector2 = h.get_meta("half")
		var inside := absf(lp.x) < half.x + 0.2 and absf(lp.z) < half.y + 0.2
		if h.get_node("Tejado").visible == inside:
			h.get_node("Tejado").visible = not inside
			h.get_node("Alto").visible = not inside
		if h.has_meta("upper"):
			# dos plantas: abajo se quita también el piso de arriba; arriba solo el tejado y lo alto de sus paredes
			var upstairs := inside and lp.y > float(h.get_meta("upper")["h"]) * 0.5
			h.get_node("Alto2").visible = not inside
			h.get_node("Planta2").visible = not inside or upstairs
			h.get_node("Alto").visible = not inside or upstairs
			# muebles registrables y vecinos de arriba van aparte de la casa: se esconden con su planta
			if not h.has_meta("up_nodes"):
				var ups: Array = []
				for n in get_tree().get_nodes_in_group("container") + get_tree().get_nodes_in_group("npc"):
					var nl: Vector3 = h.to_local((n as Node3D).global_position)
					if absf(nl.x) < half.x and absf(nl.z) < half.y and nl.y > float(h.get_meta("upper")["h"]) * 0.5:
						ups.append(n)
				h.set_meta("up_nodes", ups)
			for n in h.get_meta("up_nodes"):
				if is_instance_valid(n):
					n.visible = h.get_node("Planta2").visible


func _notification(what: int) -> void:
	# Android: al salir del juego (inicio, apps recientes) llega antes FOCUS_OUT que PAUSED, y PAUSED
	# a veces ya no da tiempo: se guarda con cualquiera de los dos.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if player != null:
			save()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# Botón Atrás de Android: cierra la ventana abierta (nunca sale del juego de golpe)
		if hud != null and hud.any_panel_open():
			hud.close_panels()
		elif build_mode != "":
			exit_build()


func _exit_tree() -> void:
	GS.ticks = 0   # sin mundo no hay lógica que vigilar


# ------------------------------------------------- mega horda (Calendar.siege_*, MegaHorde)

var _walk: Dictionary = {}     # adarve del pueblo (Settlement.walk_spec)
var _mega: Dictionary = {}     # asedio en directo
var _post: Node3D = null       # puesto de provisiones de la plaza


## Al entrar en una zona: informe pendiente, aviso del jueves, puesto de provisiones en el pueblo amenazado.
func _mega_setup() -> void:
	if map.has("settlement") and bool(map["settlement"].get("walk", false)):
		_walk = Settlement.walk_spec(map["settlement"], map_id)
	_mega_resolve_pending()
	var sg := MegaHorde.sync()
	var town := str(sg.get("town", ""))
	var phase := Calendar.siege_phase()
	if phase == "prep" and not bool(sg.get("warned", false)) and not GS.testing:
		sg["warned"] = true
		var ld: Array = MegaHorde.cfg().get("leaders", {}).get(town, ["lider", "La jefa del pueblo"])
		var txt := "Viene una mega horda hacia %s. Llegará el viernes a las %d:00. Necesitamos armas, munición, medicinas y comida en el puesto de provisiones de la plaza, y defensas delante de la muralla. Sube al adarve por las escaleras para ayudarnos." % [DB.map_name(town), int(MegaHorde.cfg().get("hour", 20))]
		if hud:
			hud.open_speech(str(ld[0]), str(ld[1]), "¡MEGA HORDA EL VIERNES!", txt, [["ENTENDIDO", func(): hud.close_panels()]])
	if map_id == town and (phase == "prep" or phase == "live") and not bool(sg.get("done", false)):
		_spawn_post()
		if hud and hud.tutorial:
			hud.tutorial.tip("sistema:mega_horda")
	if sg.has("report") and not bool(sg.get("report_seen", false)) and hud and not GS.testing:
		hud.open_siege_report(sg["report"])


## Puesto de provisiones (estación con huecos) en la plaza; su contenido vive en GS.siege["stock"].
func _spawn_post() -> void:
	var sc: Dictionary = map["settlement"]
	var fire: Array = sc.get("fire", [0, -6])
	_post = StationScript.new()
	_post.stage = DB.station_phases("provisiones").size()
	_post.setup("provisiones", 1, "z|provisiones", 0)
	_post.position = Vector3(float(fire[0]) + 3.5, 0, float(fire[1]) + 3.0)
	add_child(_post)
	_post.storage = GS.siege.get("stock", []).duplicate(true)
	var slots := int(DB.stations["provisiones"].get("storage", 24))
	while _post.storage.size() < slots:
		_post.storage.append(null)
	_keepout.append([_post.position, 3.0])


## Lo que hay en el puesto pasa a GS.siege (cada segundo y antes de guardar).
func _post_sync() -> void:
	if _post and is_instance_valid(_post):
		GS.siege["stock"] = _post.storage.filter(func(x): return x != null).duplicate(true)


## Semana anterior sin resolver, o el asedio ya pasó y no estabas: se calcula (MegaHorde.resolve).
func _mega_resolve_pending() -> void:
	var sg: Dictionary = GS.siege
	if sg.is_empty() or bool(sg.get("done", false)):
		return
	var old_week := str(sg.get("key", "")) != Calendar.siege_key()
	if old_week or Calendar.siege_phase() == "after":
		var town := str(sg.get("town", ""))
		var pts := int(sg.get("defense_pts", 0))
		var rep := MegaHorde.resolve(town, sg.get("stock", []), pts, hash(str(sg.get("key", ""))))
		sg["done"] = true
		sg["report"] = rep
		sg["report_seen"] = false
		sg["stock"] = []
		GS.trace("mega horda %s resuelta sin ti: %s" % [town, rep["result"]])
		if old_week:   # el informe de la semana pasada se queda para enseñarlo; el estado nuevo empieza limpio
			var keep := sg.duplicate(true)
			GS.siege = {"key": Calendar.siege_key(), "town": Calendar.siege_town(), "stock": [], "warned": false, "done": false,
				"report": keep["report"], "report_seen": false, "old_report": true}


## Cada segundo: guardar el puesto, contar las defensas construidas y empezar el asedio si toca y estás aquí.
func _mega_tick() -> void:
	if GS.siege.is_empty():
		return
	_post_sync()
	if base and base.town != "" and base.town == str(GS.siege.get("town", "")):
		var pts := 0
		for st in get_tree().get_nodes_in_group("structure"):
			pts += 2 if str(DB.structures.get(str(st.get("id")), {}).get("kind", "")) == "spikes" else 1
		GS.siege["defense_pts"] = pts
	if _mega.is_empty() and map_id == str(GS.siege.get("town", "")) and Calendar.siege_phase() == "live" and not bool(GS.siege.get("done", false)):
		start_mega()


## Empieza el asedio en directo: defensores al adarve con las armas que llevaste y aviso de 20 s.
func start_mega() -> void:
	if not _mega.is_empty() or _walk.is_empty():
		return
	queue_scene("mega_horda")
	_post_sync()
	var town := map_id
	var sup := MegaHorde.supplies(GS.siege.get("stock", []))
	var ds := MegaHorde.defenders(town, sup)
	var pools := {}
	var npcs: Array = []
	var segs: Array = _walk["segs"]
	var per := int(ceil(ds.size() / 2.0))
	for i in ds.size():
		var sg: Array = segs[i / per] if i / per < segs.size() else segs[segs.size() - 1]
		var k := i % per
		var x := lerpf(float(sg[0]) + 0.6, float(sg[1]) - 0.6, (k + 0.5) / per)
		var at := str(DB.item(str(ds[i]["weapon"])).get("ammo", "flecha"))
		if not pools.has(at):
			var pool := AmmoPool.new()
			pool.fuel = float(sup["ammo"].get(at, 0)) + (30.0 * ds.size() if at in ["flecha", "virote"] or at == "bala_rifle" and town == "villamuralla" else 0.0)
			add_child(pool)
			pools[at] = pool
		var n := Npc.new("arquero")
		n.weapon = str(ds[i]["weapon"])
		n.reach = 26.0
		n.ammo_src = pools[at]
		n.position = Vector3(x, float(_walk["h"]) + 0.05, (float(_walk["z_out"]) + float(_walk["z_in"])) / 2.0)
		n.rotation.y = PI   # mira hacia fuera (al sur)
		n.set_meta("defender", i)
		add_child(n)
		npcs.append(n)
	_mega = {"phase": "wait", "t": 20.0, "elapsed": 0.0, "wave": 0, "enemies": [], "npcs": npcs, "ds": ds, "sup": sup,
		"meds": int(sup["meds"]), "climb": {}, "killed": 0, "pools": pools, "z": MegaHorde.total_zombies()}
	GS.message.emit("¡La mega horda está llegando a %s! Subid al adarve" % DB.map_name(town))
	SFX.play("gritos", -2.0)
	GS.trace("mega horda en directo en %s (%d defensores)" % [town, ds.size()])


func _update_mega(delta: float) -> void:
	if _mega.is_empty():
		return
	if _mega["phase"] == "wait":
		_mega["t"] = float(_mega["t"]) - delta
		if float(_mega["t"]) <= 0.0:
			_mega["phase"] = "run"
			GS.message.emit("¡Ya están aquí!")
		return
	_mega["elapsed"] = float(_mega["elapsed"]) + delta
	var cfg := MegaHorde.cfg()
	var waves: Array = cfg.get("waves", [])
	var z1 := float(map["settlement"]["rect"][3])
	while int(_mega["wave"]) < waves.size() and float(_mega["elapsed"]) >= float(waves[int(_mega["wave"])].get("t", 0)):
		var wv: Dictionary = waves[int(_mega["wave"])].duplicate(true)
		var reach_z := minf(z1 + 26.0, _half - 4.0)
		wv["from"] = [[-16, reach_z], [0, reach_z + 2.0], [16, reach_z]]
		var before := (_mega["enemies"] as Array).size()
		_spawn_wave(wv, _mega["enemies"], "mega")
		for e in (_mega["enemies"] as Array).slice(before):
			if is_instance_valid(e):
				e.breaker = true
				e.home = Vector3(0, 0, z1 + 1.0)   # van a por la muralla
		_mega["wave"] = int(_mega["wave"]) + 1
	# los que llegan a la muralla trepan y hieren al defensor más cercano (las armas cuerpo a cuerpo lo frenan)
	var dmg := float(cfg.get("climb_damage", 12)) * (0.6 if int(_mega["sup"]["melee"]) >= 3 else 1.0)
	var climb: Dictionary = _mega["climb"]
	for e in _alive_list(_mega["enemies"]):
		var p: Vector3 = e.global_position
		if p.z < z1 or p.z > z1 + 2.6:
			continue
		var best: Node3D = null
		var bd := 6.0
		for n in _mega["npcs"]:
			if is_instance_valid(n) and float(n.hp) > 0.0 and absf(n.global_position.x - p.x) < bd:
				bd = absf(n.global_position.x - p.x)
				best = n
		if best == null:
			continue
		var id: int = e.get_instance_id()
		climb[id] = float(climb.get(id, 0.0)) + delta
		if float(climb[id]) >= 2.0:
			climb[id] = 0.0
			best.take_hit(dmg)
			if float(best.hp) > 0.0 and float(best.hp) < 45.0 and int(_mega["meds"]) > 0:   # le curan con lo que llevaste
				_mega["meds"] = int(_mega["meds"]) - 1
				best.hp = 100.0
	var alive_npcs := (_mega["npcs"] as Array).filter(func(n): return is_instance_valid(n) and float(n.hp) > 0.0)
	var all_spawned := int(_mega["wave"]) >= waves.size()
	var over := all_spawned and _alive_list(_mega["enemies"]).is_empty()
	if over or alive_npcs.is_empty() or float(_mega["elapsed"]) > float(cfg.get("time_limit", 480)):
		_finish_mega()


func _finish_mega() -> void:
	var ds: Array = _mega["ds"]
	var npc_kills := 0
	for i in ds.size():
		var n: Node3D = _mega["npcs"][i] if i < (_mega["npcs"] as Array).size() else null
		if n and is_instance_valid(n):
			ds[i]["kills"] = int(n.kills)
			npc_kills += int(n.kills)
			ds[i]["status"] = "caído" if float(n.hp) <= 0.0 else ("herido" if float(n.hp) < 60.0 else "vivo")
	var killed := int(_mega["killed"])
	var rep := MegaHorde.make_report(map_id, ds, int(_mega["z"]), killed, maxi(0, killed - npc_kills), _mega["sup"], int(GS.siege.get("defense_pts", 0)), true)
	for e in _alive_list(_mega["enemies"]):   # los que quedan se retiran
		e.queue_free()
	for n in _mega["npcs"]:
		if is_instance_valid(n):
			n.queue_free()
	for pl in (_mega["pools"] as Dictionary).values():
		pl.queue_free()
	_mega = {}
	GS.siege["done"] = true
	GS.siege["report"] = rep
	GS.siege["report_seen"] = false
	GS.siege["stock"] = []
	if _post and is_instance_valid(_post):
		_post.queue_free()
		_post = null
	GS.trace("mega horda en directo terminada: %s (%d/%d)" % [rep["result"], killed, int(rep["zombies"])])
	SFX.play("nivel")
	if hud:
		hud.open_siege_report(rep)
	_dirty = 0.1


## Lo que sale en la línea de estado durante el asedio.
func mega_status() -> String:
	if _mega.is_empty():
		return ""
	if _mega["phase"] == "wait":
		return "Mega horda en %d s" % int(_mega["t"])
	return "Mega horda: %d infectados · oleada %d" % [_alive_list(_mega["enemies"]).size(), int(_mega["wave"])]


# ------------------------------------------------- música según el peligro (SFX.threat)

## 0 tranquilo, 1 tensión (algo te ha visto cerca), 2 peligro: 4 o más persiguiéndote, un jefe que te ha visto,
## asedio, asalto al refugio o mega horda en marcha.
func threat_level() -> int:
	if GS.dead or player == null:
		return 0
	if not _mega.is_empty() and _mega.get("phase", "") != "wait":
		return 2
	if not _raid.is_empty() and _raid.get("phase", "") != "wait":
		return 2
	if not _siege.is_empty() and _siege.get("phase", "") == "run":
		return 2
	var near := 0
	var bosses: Array = DB.achievements.get("bosses", [])
	var pp := player.global_position
	for c in get_tree().get_nodes_in_group("creature"):
		if not c.visible or float(c.get("hp")) <= 0.0 or not bool(c.get("aware")) or not c.has_method("behavior"):
			continue
		if c.behavior() == "passive":
			continue
		var d := pp.distance_to(c.global_position)
		if str(c.get("kind")) in bosses and d < 30.0:
			return 2
		if d < 22.0:
			near += 1
	return 2 if near >= 4 else (1 if near > 0 else 0)


# ------------------------------------------------- gran mercado (Calendar.market_*, Market)

var _stall: Node3D = null


func _market_setup() -> void:
	var m := Market.sync()
	if map_id != Calendar.market_town() or not Calendar.market_active() or not map.has("settlement"):
		return
	var fire: Array = map["settlement"].get("fire", [0, -6])
	var c := Vector3(float(fire[0]), 0, float(fire[1]))
	Market.decorate(self, c)
	var ex := StationScript.new()
	ex.stage = DB.station_phases("mercado_" + map_id).size()
	ex.setup("mercado_" + map_id, 1, "z|mercado", 2)
	ex.position = c + Vector3(-6.5, 0, 2.5)
	add_child(ex)
	_stall = StationScript.new()
	_stall.stage = DB.station_phases("puesto_jugador").size()
	_stall.setup("puesto_jugador", 1, "z|puesto_jugador", 2)
	_stall.position = c + Vector3(6.5, 0, 2.5)
	add_child(_stall)
	_stall.storage = m.get("stall", []).duplicate(true)
	while _stall.storage.size() < int(DB.stations["puesto_jugador"].get("storage", 6)):
		_stall.storage.append(null)
	for p in [ex.position, _stall.position]:
		_keepout.append([p, 3.0])
	# tablón de LO MÁS BUSCADO
	var board := Node3D.new()
	board.name = "TablonDemanda"
	board.position = c + Vector3(0, 0, 6.5)
	board.add_child(Builder.part(Builder.box(Vector3(2.6, 1.6, 0.1)), Color("8a6a44"), Vector3(0, 1.7, 0)))
	for x in [-1.2, 1.2]:
		board.add_child(Builder.part(Builder.box(Vector3(0.12, 2.5, 0.12)), Color("5a3d22"), Vector3(x, 1.25, 0)))
	var txt := Label3D.new()
	var names: Array = Market.demand().map(func(i): return DB.item_name(str(i)))
	txt.text = "LO MÁS BUSCADO\n" + "\n".join(names)
	txt.font_size = 40
	txt.pixel_size = 0.006
	txt.modulate = Color("f3ead2")
	txt.outline_size = 8
	txt.position = Vector3(0, 1.75, 0.07)
	board.add_child(txt)
	add_child(board)
	if hud and hud.tutorial:
		hud.tutorial.tip("sistema:mercado")
	if not GS.events.has("mercado_aviso|" + str(m["key"])):
		GS.events["mercado_aviso|" + str(m["key"])] = true
		GS.message.emit("¡Hoy hay gran mercado y verbena en %s!" % DB.map_name(map_id))


func _market_tick() -> void:
	if _stall and is_instance_valid(_stall):
		GS.market["stall"] = _stall.storage.filter(func(x): return x != null).duplicate(true)
	var n := Market.simulate()
	if n > 0:
		if _stall and is_instance_valid(_stall):   # lo vendido desaparece del puesto
			var st: Array = GS.market["stall"].duplicate(true)
			while st.size() < _stall.storage.size():
				st.append(null)
			_stall.storage = st
		GS.message.emit("Mercado: has vendido %d cosas en tu puesto" % n)


## Tu puesto: alquilarlo, cobrar lo vendido o abrirlo para dejar cosas.
func market_stall_dialog(st: Node3D) -> void:
	var m := Market.sync()
	var dem := ", ".join(Market.demand().map(func(i): return DB.item_name(str(i))))
	if not bool(m.get("rented", false)):
		var fee := int(Market.cfg().get("fee", 15))
		hud.open_speech("mercader", "Encargado del mercado", "TU PUESTO EN LA VERBENA",
			"Por %d monedas de La Atalaya te dejo este puesto todo el fin de semana. Lo que pongas se irá vendiendo solo, en %s. Lo que más se busca: %s." % [fee, DB.item_name(Market.coin(map_id)), dem],
			[["ALQUILAR", func():
				var why := Market.rent()
				GS.message.emit("¡Puesto alquilado! Pon lo que quieras vender" if why == "" else why)
				if why == "":
					hud.open_station(st)
				else:
					hud.close_panels()], ["AHORA NO", func(): hud.close_panels()]])
		return
	var earn := floori(float(m.get("earn", 0.0)))
	var sold := 0
	for k in m.get("sold", {}):
		sold += int(m["sold"][k])
	hud.open_speech("mercader", "Encargado del mercado", "TU PUESTO",
		"Llevas vendidas %d cosas. Tienes %d %s por cobrar. Lo que más se busca: %s." % [sold, earn, DB.item_name(Market.coin(map_id)), dem],
		[["COBRAR", func():
			var c := Market.collect()
			GS.message.emit("Cobras %d %s" % [c, DB.item_name(Market.coin(map_id))] if c > 0 else "Aún no hay nada que cobrar")
			hud.close_panels()], ["VER PUESTO", func(): hud.open_station(st)]])


# ------------------------------------------------- eventos de la semana (data/calendar.json, Calendar)

var _convoy: Node3D = null


## Multiplicador de experiencia por eventos: semana de la horda (infectados) y fin de semana cooperativo (con tu amigo).
func event_xp_mult(c: Node3D = null) -> float:
	var m := 1.0
	if Calendar.is_weekly("horda") and c != null and Infected.KINDS.has(str(c.kind)):
		m *= float(Calendar.weekly().get("xp_mult", 1.5))
	if Calendar.coop_weekend() and Coop.in_room() and not Coop.friend().is_empty():
		m *= float(DB.calendar.get("coop_weekend", {}).get("xp_mult", 1.5))
	return m


## Semana de la horda: los infectados sueltan además algún objeto (sin créditos).
func horde_drops(c: Node3D) -> Array:
	if not Calendar.is_weekly("horda") or not Infected.KINDS.has(str(c.kind)):
		return []
	var ev := Calendar.weekly()
	if rng.randf() >= float(ev.get("drop_chance", 0.3)):
		return []
	var d: Array = ev.get("drops", [])
	if d.is_empty():
		return []
	var pick: Array = d[rng.randi() % d.size()]
	return [GS.make_item(str(pick[0]), rng.randi_range(int(pick[1]), int(pick[2])))]


## Al cargar una zona: el convoy perdido (si hoy está aquí) y el desprendimiento de la fiebre del mineral.
## El aviso del convoy sale una vez al día, estés donde estés.
func _spawn_weekly() -> void:
	var ev := Calendar.weekly()
	match str(ev.get("id", "")):
		"convoy":
			var zone := convoy_zone()
			var day := Calendar.day_index()
			if not GS.events.has("convoy_aviso|%d" % day):
				GS.events["convoy_aviso|%d" % day] = true
				GS.message.emit("Convoy perdido: hoy hay un camión militar volcado en %s" % DB.map_name(zone))
			if map_id == zone and not GS.cleared.has("convoy|%d" % day):
				_spawn_convoy(day)
		"fiebre":
			if map_id == str(ev.get("zone", "")):
				_spawn_landslide(ev)


## Zona del convoy de hoy (rota por días entre las de la lista).
static func convoy_zone() -> String:
	var zs: Array = Calendar.weekly().get("zones", [])
	return str(zs[posmod(Calendar.day_index(), zs.size())]) if not zs.is_empty() else ""


func _spawn_convoy(day: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = day * 7919 + hash(map_id)
	var old := rng.state
	rng.seed = r.seed
	var p := _free_spot(4.0, 14.0)
	rng.state = old
	var box := ContainerScript.new()
	box.setup("convoy_militar", rng)
	box.loot_key = "convoy|%d" % day
	box.name = "Convoy"
	box.add_to_group("convoy")
	add_child(box)
	box.global_position = p
	box.rotation.y = r.randf_range(0, TAU)
	_convoy = box
	_keepout.append([p, 6.0])
	# chatarreros que también lo buscan y algún infectado atraído por el ruido
	var guards := ["chatarrero", "chatarrero_tirador", "chatarrero_escopeta", "chatarrero"]
	for i in guards.size():
		var a := TAU * float(i) / guards.size() + r.randf()
		var cr := _spawn_event_zombie(guards[i], p + Vector3(cos(a), 0, sin(a)) * r.randf_range(5.0, 8.0), "convoy")
		if cr:
			cr.home = cr.position
	for i in 3:
		var a2 := r.randf() * TAU
		_spawn_event_zombie("infectado", p + Vector3(cos(a2), 0, sin(a2)) * r.randf_range(9.0, 13.0), "convoy")
	GS.trace("convoy perdido en %s (%.0f, %.0f)" % [map_id, p.x, p.z])


## Fiebre del mineral: montón de rocas del desprendimiento y vetas ricas alrededor.
func _spawn_landslide(ev: Dictionary) -> void:
	var sp: Array = ev.get("spot", [0, 0])
	var c := Vector3(float(sp[0]), 0, float(sp[1]))
	var r := RandomNumberGenerator.new()
	r.seed = Calendar.week_index() * 31 + 7
	var n := Node3D.new()
	n.name = "Desprendimiento"
	for k in 14:
		var rr := Builder.part(Builder.sphere(r.randf_range(0.4, 1.2), r.randf_range(0.5, 1.5)), Color("7d6e5e").darkened(r.randf() * 0.25),
			c + Vector3(r.randf_range(-3.5, 3.5), r.randf_range(0.1, 0.6), r.randf_range(-1.5, -4.5)))
		n.add_child(rr)
	add_child(Builder.merge(n))
	var veins: Array = ev.get("veins", ["veta_hierro_rica"])
	for i in veins.size():
		var a := PI * 0.15 + PI * 0.7 * float(i) / maxf(1.0, veins.size() - 1.0)
		var node := ResourceScript.new()
		node.setup(str(veins[i]))
		node.position = c + Vector3(cos(a) * 4.5, 0, sin(a) * 3.0 + 1.0)
		node.rotation.y = r.randf() * TAU
		node.add_to_group("landslide")
		add_child(node)
	_keepout.append([c, 7.0])


# ------------------------------------------------- poblados cerrados, encuentros y escoltas

## Al cargar la zona: escoltas de tus misiones, rescates de este camino y encuentros (data/events.json).
func _spawn_people() -> void:
	_spawn_escorts()
	_spawn_rescues()
	if route.is_empty():
		_spawn_events()
		_event_alerts()
		_spawn_weekly()
	_check_arrivals()
	_spawn_ambushes()
	_spawn_map_wreck()
	_check_siege()


## Puerta del poblado. Con confianza la abres y la cierras tú (botón al acercarte); si te alejas con ella abierta, se
## cierra sola. Con confianza 0 está cerrada: aviso al acercarte y, si sigues, disparan desde las torres.
func _town_guard(delta: float) -> void:
	var cfg: Dictionary = map.get("settlement", {})
	var r: Array = cfg.get("rect", [-24, -28, 24, 20])
	var pp := player.global_position
	var d: float = pp.distance_to(_town_gate.center)
	if _town_gate.is_open and d > float(DB.bal("gate_autoclose_dist", 14.0)) and not _siege_running():
		_town_gate.close()
	var inside := pp.x > float(r[0]) and pp.x < float(r[2]) and pp.z > float(r[1]) and pp.z < float(r[3])
	if GS.trust_of(map_id) > 0 or inside:
		return
	_town_warn_cd = maxf(_town_warn_cd - delta, 0.0)
	_town_shot_cd = maxf(_town_shot_cd - delta, 0.0)
	if d < float(DB.bal("town_warn_dist", 20.0)) and _town_warn_cd <= 0.0:
		_town_warn_cd = 6.0
		GS.message.emit("«¡ALTO! No te conocemos. Da media vuelta o disparamos»")
		SFX.play("error", -4.0)
	if d < float(DB.bal("town_shoot_dist", 11.0)) and _town_shot_cd <= 0.0 and not GS.dead:
		_town_shot_cd = float(DB.bal("town_shot_every", 1.4))
		var best: Node3D = null
		var bd := INF
		for a in get_tree().get_nodes_in_group("archer"):
			var ad: float = a.global_position.distance_to(pp)
			if ad < bd:
				bd = ad
				best = a
		if best:
			best.shoot_player(player)
		GS.hit(float(cfg.get("guard_damage", 22)))
		if player.has_method("hurt_flash"):
			player.hurt_flash()
		GS.message.emit("¡Te disparan desde las torres! Aléjate de la puerta")


## Encuentros: supervivientes en apuros (al entrar en una de sus zonas, si toca). Solo uno a la vez.
func _spawn_events() -> void:
	if GS.testing and not GS.test_events:
		return
	for id in DB.events:
		if not GS.event_check(str(id), map_id):
			continue
		var e: Dictionary = DB.events[id]
		var dr: Array = e.get("dist", [22, 34])
		var c := _encounter_spot(float(dr[0]), float(dr[1]))
		var allies: Array = []
		var k := 0
		for ainfo in e.get("allies", []):
			var inf: Dictionary = (ainfo as Dictionary).duplicate()
			inf["event"] = str(id)
			if not inf.has("armor"):
				inf["armor"] = float(DB.bal("event_ally_armor", 0.35))
			if inf.has("weapon") and not inf.has("damage_event"):
				inf["damage"] = float(inf.get("damage", 20.0)) * float(DB.bal("event_ally_damage", 0.3))
			var a := Ally.new(inf, str(inf.get("mode", "flee")))
			add_child(a)
			a.global_position = c + Vector3(-1.2 + 2.4 * k, 0, 0.8 * k)
			a.home = a.global_position
			a.reset_physics_interpolation()
			allies.append(a)
			k += 1
		var zs: Array = []
		var n := 0
		for z in e.get("zombies", []):
			for i in int(z[1]):
				var ang := rng.randf_range(0.0, TAU)
				var cr := _spawn_event_zombie(str(z[0]), c + Vector3(cos(ang), 0, sin(ang)) * rng.randf_range(6.0, 10.0), str(id))
				if cr:
					cr.prey = allies[n % allies.size()] if not allies.is_empty() else null
					zs.append(cr)
				n += 1
		_event = {"id": str(id), "allies": allies, "zombies": zs, "saved": false}
		GS.trace("encuentro %s en %s" % [id, map_id])
		GS.message.emit("Se oyen gritos de ayuda cerca…")
		return


## Avisos de encuentros ("alert" en events.json): al pisar esa zona se oyen gritos, el personaje se para a escuchar,
## lo dice y queda apuntado en las misiones del mapa (La Atalaya → gritos en la arboleda: Nico).
func _event_alerts() -> void:
	if GS.testing and not GS.test_events:
		return
	for id in DB.events:
		var e: Dictionary = DB.events[id]
		if str(e.get("alert", {}).get("zone", "")) != map_id or not GS.event_alert_due(str(id)):
			continue
		GS.events["aviso|" + str(id)] = {"done": true}
		var mid := str(e["alert"].get("mission", ""))
		if mid != "" and DB.missions.has(mid) and not GS.missions.has(mid):
			GS.start_mission(mid)
		GS.trace("aviso del encuentro %s en %s" % [id, map_id])
		alert_scene(str(e["alert"].get("say", "Se oyen gritos…")))
		return


## Gritos a lo lejos: el personaje se para, mira a un lado y a otro y dice de dónde vienen.
func alert_scene(text: String) -> void:
	player.play_scene("escuchar", 4.2)
	SFX.play("gritos")
	get_tree().create_timer(1.4).timeout.connect(func():
		if is_instance_valid(player):
			SFX.play("gritos", -4.0)
			player.say(text, 4.5))
	get_tree().create_timer(2.8).timeout.connect(func(): SFX.play("gritos", -9.0))


## El superviviente muerto con un trozo de mapa: te agachas a mirarlo, lo dices y luego se abre.
func map_piece_scene(box: Node3D) -> void:
	var to := box.global_position - player.global_position
	to.y = 0.0
	if to.length() > 0.1:
		player._face(to)
	player.play_scene("Fixing_Kneeling", 2.6)
	SFX.play("recoger", -8.0)
	get_tree().create_timer(0.8).timeout.connect(func():
		if is_instance_valid(player):
			player.say("Vaya, parece una parte del mapa", 3.5))
	get_tree().create_timer(2.4).timeout.connect(func():
		if is_instance_valid(box) and is_instance_valid(player) and not GS.dead:
			box.interact(player))


## Un sitio libre a cierta distancia de donde apareces (dentro de la zona y lejos de los edificios).
func _encounter_spot(dmin: float, dmax: float) -> Vector3:
	var from := player.global_position
	var best := from + Vector3(0, 0, -dmin)
	for t in 30:
		var ang := rng.randf_range(0.0, TAU)
		var p := from + Vector3(cos(ang), 0, sin(ang)) * rng.randf_range(dmin, dmax)
		if absf(p.x) > _half - 8.0 or absf(p.z) > _half - 8.0:
			continue
		var ok := true
		for ko in _keepout:
			if p.distance_to(ko[0]) < float(ko[1]) + 3.0:
				ok = false
		if base and absf(p.x) < float(map.get("base_half", 0)) + 4.0 and absf(p.z) < float(map.get("base_half", 0)) + 4.0:
			ok = false
		if ok:
			return p
		best = p
	return Vector3(clampf(best.x, -_half + 8, _half - 8), 0, clampf(best.z, -_half + 8, _half - 8))


func _spawn_event_zombie(kind: String, pos: Vector3, tag: String) -> Node3D:
	if not DB.creatures.has(kind):
		return null
	var cr := CreatureScript.new()
	cr.setup(kind)
	cr.home = pos
	cr.position = pos
	cr.set_meta("event", tag)
	cr.breaker = tag == "raid"   # los del asalto rompen las paredes que les cortan el paso
	cr.killed.connect(_on_creature_killed)
	add_child(cr)
	cr.reset_physics_interpolation()
	return cr


func _alive_list(list: Array) -> Array:
	return list.filter(func(n): return is_instance_valid(n) and n.is_inside_tree() and (n.alive() if n is Ally else float(n.hp) > 0.0))


## Cada segundo: ¿has salvado a los del encuentro o al del rescate? ¿han caído?
func _update_encounters() -> void:
	if not _event.is_empty() and not _event["saved"]:
		var e: Dictionary = DB.events.get(_event["id"], {})
		var allies := _alive_list(_event["allies"])
		if allies.is_empty():
			GS.event_fail(_event["id"])
			GS.message.emit("No has llegado a tiempo…")
			GS.trace("encuentro %s: han caído" % _event["id"])
			_event = {}
		elif _alive_list(_event["zombies"]).is_empty():
			_event["saved"] = true
			for a in allies:
				a.mode = "safe"
				a.add_to_group("interactable")
				a.say(str(e.get("saved", "¡Gracias!")), 4.0)
			var town := str(e.get("town", ""))
			if int(e.get("trust", 0)) > 0:
				GS.add_trust(town, int(e["trust"]))
				GS.message.emit("+%d confianza con %s" % [int(e["trust"]), str(DB.world_map.get(town, {}).get("name", town))])
			GS.add_xp(int(e.get("xp", 50)))
			if not e.has("mission"):
				GS.event_done(_event["id"])
			_dirty = 0.1
			GS.trace("encuentro %s: salvados" % _event["id"])
	if not _rescue.is_empty() and not _rescue.get("saved", false):
		var dani: Node3D = _rescue["ally"]
		if not is_instance_valid(dani) or not dani.alive():
			GS.message.emit("%s no ha resistido… Vuelve a intentarlo" % str(_rescue["name"]))
			_rescue = {}
			return
		if not _rescue["near"] and player.global_position.distance_to(dani.global_position) < 34.0:
			_rescue["near"] = true   # hasta que llegas, los infectados solo le rodean
			for z in _alive_list(_rescue["zombies"]):
				z.prey = dani
		if _rescue["near"] and _alive_list(_rescue["zombies"]).is_empty():
			_rescue["saved"] = true
			dani.mode = "safe"
			dani.add_to_group("interactable")
			dani.say("¡Gracias! ¡Leo, Vera!", 4.0)


## Te vas de la zona: si había alguien pidiendo ayuda y no le has salvado, cuenta como perdido.
func _leave_encounters() -> void:
	if not _event.is_empty() and not _event["saved"]:
		GS.event_fail(_event["id"])
	_event = {}
	_rescue = {}
	_siege = {}
	_ambush = {}


## Escoltas de tus misiones en curso: aparecen contigo en cada zona o camino.
func _spawn_escorts() -> void:
	var here: Array = []
	for a in get_tree().get_nodes_in_group("ally"):
		here.append(str(a.info.get("id", "")))
	var slot := 0
	for mid in GS.active_missions():
		for g in GS.mission_guards(mid):
			if str(g.get("id", "")) in here:
				continue
			var inf: Dictionary = (g as Dictionary).duplicate()
			inf["mission"] = mid
			var a := Ally.new(inf, "follow")
			a.slot = slot
			add_child(a)
			var f: Vector3 = player.facing()
			a.global_position = player.global_position - f * (1.6 + slot) + Vector3(f.z, 0, -f.x) * (1.4 if slot % 2 == 0 else -1.4)
			a.reset_physics_interpolation()
			a.died.connect(func(_x): GS.guard_died(mid, str(inf.get("id", ""))); _dirty = 0.1)
			here.append(str(inf.get("id", "")))
			slot += 1


## Rescates de misiones en este camino (Dani en el refugio de montaña): él y los infectados que le rodean.
func _spawn_rescues() -> void:
	for mid in GS.active_missions():
		var m: Dictionary = DB.missions[mid]
		if str(m.get("type", "")) != "rescue" or bool(GS.missions[mid].get("rescued", false)):
			continue
		var tf: Variant = mission_spot(m.get("place", {}))
		if tf == null:
			continue
		var rs: Dictionary = m.get("rescue", {})
		var inf := rs.duplicate()
		inf["rescue_of"] = mid
		inf.erase("siege")
		if not inf.has("armor"):
			inf["armor"] = 0.5
		var a := Ally.new(inf, "wait")
		add_child(a)
		var c: Vector3 = (tf as Transform3D).origin
		if m.get("trail", false) and route.is_empty():
			_make_trail(player.global_position, c)
		a.global_position = c
		a.home = c
		a.reset_physics_interpolation()
		var zs: Array = []
		for z in rs.get("siege", []):
			for i in int(z[1]):
				var ang := rng.randf_range(0.0, TAU)
				var cr := _spawn_event_zombie(str(z[0]), c + Vector3(cos(ang), 0, sin(ang)) * rng.randf_range(3.5, 6.0), "rescate")
				if cr:
					zs.append(cr)
		_rescue = {"id": mid, "ally": a, "zombies": zs, "near": false, "name": str(rs.get("name", ""))}
		GS.trace("rescate %s puesto" % mid)
		return


## «Hablar» con un superviviente ya a salvo.
func ally_talk(a: Node3D) -> void:
	var info: Dictionary = a.info
	if info.has("rescue_of"):
		var mid := str(info["rescue_of"])
		if not a.has_meta("cine"):
			a.set_meta("cine", true)
			var sid := "rescate_" + mid if DB.scenes.has("rescate_" + mid) else "rescate"
			var cs := play_cutscene(sid, {"target": a})
			if cs:
				cs.finished.connect(func(): if is_instance_valid(a): ally_talk(a))
				return
		var m: Dictionary = DB.missions[mid]
		var town := str(m.get("town", ""))
		var tname := str(DB.world_map.get(town, {}).get("name", town))
		var rs: Dictionary = m.get("rescue", {})
		if m.get("bring_home", false):
			var btns: Array = []
			if m.has("reward_free"):   # el preso: devolverle o dejarle ir
				btns = [[str(rs.get("free_button", "DEJARLE IR")), _rescue_free.bind(mid, a)], [str(rs.get("home_button", "VUELVE CONMIGO")), _rescue_follow.bind(mid, a)]]
			else:
				btns = [[str(rs.get("home_button", "VAMOS A CASA")), _rescue_follow.bind(mid, a)]]
			hud.open_speech(str(info.get("role", "")), a.display_name(), str(m.get("where", "")), str(rs.get("talk", "")), btns)
			return
		hud.open_speech(str(info.get("role", "patrulla")), a.display_name(), str(m.get("where", "")),
			str(rs.get("thanks", "Creí que no salía de esta. Gracias, de verdad. Leo, Vera… vámonos a casa. Y tú vienes con nosotros: en %s hay que conocer a quien nos ha salvado.")).replace("%s", tname),
			[["IR A %s" % tname.to_upper(), finish_rescue.bind(mid)]])
		return
	if info.has("event"):
		var eid := str(info["event"])
		var e: Dictionary = DB.events.get(eid, {})
		var town := str(e.get("town", ""))
		var tname := str(DB.world_map.get(town, {}).get("name", town))
		if e.has("mission"):
			hud.open_speech(str(info.get("role", "")), a.display_name(), tname, str(e.get("talk", "")),
				[["AHORA NO", null], ["VAMOS A POR ÉL", accept_event_mission.bind(eid)]])
		else:
			hud.open_speech(str(info.get("role", "")), a.display_name(), tname, str(e.get("talk", "")),
				[["SUERTE", _event_allies_leave]])


## Los del encuentro se despiden y se van (Nico vuelve a La Atalaya).
func _event_allies_leave() -> void:
	for x in _event.get("allies", []):
		if is_instance_valid(x) and x.alive():
			x.leave_to(x.global_position + (x.global_position - player.global_position).normalized() * 30.0)


## Aceptas ir con la patrulla: el encuentro queda hecho y ellos pasan a ser tus escoltas.
func accept_event_mission(eid: String) -> void:
	var mid := str(DB.events[eid]["mission"])
	GS.event_done(eid)
	if GS.mission_state(mid) != "done":
		GS.start_mission(mid)
	var slot := 0
	for x in _event.get("allies", []):
		if not is_instance_valid(x) or not x.alive():
			continue
		var gid := str(x.info.get("id", ""))
		x.info["mission"] = mid
		x.info.erase("event")
		x.info["armor"] = 1.0
		for g in DB.missions[mid].get("guards", []):   # vuelven a pelear con todo
			if str(g.get("id", "")) == gid:
				x.info["damage"] = float(g.get("damage", 20.0))
		x.mode = "follow"
		x.slot = slot
		x.remove_from_group("interactable")
		x.died.connect(func(_y): GS.guard_died(mid, gid); _dirty = 0.1)
		slot += 1
	# los que cayeron en el encuentro tampoco vienen
	for g in GS.missions.get(mid, {}).get("guards", []):
		var alive := false
		for x in _event.get("allies", []):
			if is_instance_valid(x) and x.alive() and str(x.info.get("id", "")) == str(g.get("id", "")):
				alive = true
		if not alive:
			g["dead"] = true
	_event = {}
	_on_missions_changed()


## Dani a salvo: misión cumplida (recompensa y confianza) y te llevan a su pueblo sin gastar energía.
func finish_rescue(mid: String) -> void:
	GS.missions[mid]["rescued"] = true
	GS.deliver_mission(mid)
	_on_missions_changed()
	var town := str(DB.missions[mid].get("town", ""))
	if not DB.maps.has(town) or get_tree().current_scene != self:
		GS.current_map = town if DB.maps.has(town) else GS.current_map
		return
	_rescue = {}
	GS.route_from = ""
	var dest: Dictionary = GS.maps_state.get(town, {})
	dest.erase("player")
	GS.current_map = town
	GS.save_game(dest)
	travelled.emit(town)
	_change_zone()


## Rescatado que hay que llevar a casa: te sigue (como escolta: si muere, la misión fracasa).
func _rescue_follow(mid: String, a: Node3D) -> void:
	var st: Dictionary = GS.missions[mid]
	st["rescued"] = true
	var inf: Dictionary = a.info
	var g := {"id": str(inf.get("id", "")), "name": str(inf.get("name", "")), "role": str(inf.get("role", "")), "hp": float(inf.get("hp", 100)), "vip": true}
	var gs: Array = st.get("guards", [])
	gs.append(g)
	st["guards"] = gs
	inf["mission"] = mid
	inf.erase("rescue_of")
	a.mode = "follow"
	a.slot = gs.size()
	a.remove_from_group("interactable")
	a.died.connect(func(_x): GS.guard_died(mid, str(g["id"])); _dirty = 0.1)
	a.say("Vamos", 2.0)
	_rescue = {}
	GS.inventory_changed.emit()
	_dirty = 0.1


## El preso: le dejas ir. Misión cumplida con lo que te da él (y menos confianza con su pueblo).
func _rescue_free(mid: String, a: Node3D) -> void:
	GS.missions[mid]["rescued"] = true
	GS.missions[mid]["choice"] = "free"
	GS.deliver_mission(mid)
	a.leave_to(a.global_position + (a.global_position - player.global_position).normalized() * 30.0)
	_rescue = {}
	_on_missions_changed()


## Gotas de sangre desde donde apareces hasta el herido (vecino desaparecido).
func _make_trail(from: Vector3, to: Vector3) -> void:
	var n := Node3D.new()
	n.name = "Rastro"
	add_child(n)
	var d := from.distance_to(to)
	var steps := int(d / 2.6)
	for i in range(1, steps):
		var p := from.lerp(to, float(i) / steps) + Vector3(sin(i * 1.7) * 0.6, 0.02, cos(i * 1.3) * 0.6)
		var drop := Builder.part(Builder.cyl(0.13 + 0.05 * (i % 3), 0.13 + 0.05 * (i % 3), 0.01), Color("6a1410"), p)
		n.add_child(drop)
		if i % 4 == 0:
			n.add_child(Builder.part(Builder.cyl(0.07, 0.07, 0.01), Color("6a1410"), p + Vector3(0.35, 0, 0.2)))


## Al llegar a una zona: ¿llevas a quien escoltabas (caravana, doctora) o al rescatado a su casa? Misión cumplida.
func _check_arrivals() -> void:
	for mid in GS.active_missions():
		var m: Dictionary = DB.missions[mid]
		var st: Dictionary = GS.missions[mid]
		var dest := ""
		if str(m.get("type", "")) == "escort":
			dest = str(m.get("place", {}).get("map", ""))
		elif str(m.get("type", "")) == "rescue" and m.get("bring_home", false) and bool(st.get("rescued", false)):
			dest = str(m.get("home", m.get("town", "")))
		if dest == "" or dest != map_id or not route.is_empty():
			continue
		if not GS.mission_guards(mid).any(func(g): return bool(g.get("vip", false))):
			continue
		st["arrived"] = true
		for a in get_tree().get_nodes_in_group("ally"):
			if str(a.info.get("mission", "")) == mid and bool(GS.mission_guards(mid).filter(func(g): return str(g["id"]) == str(a.info.get("id", ""))).any(func(g): return g.get("vip", false))):
				a.say(str(m.get("arrive_say", "¡Hemos llegado!")), 4.0)
		if m.get("auto", false):
			GS.deliver_mission(mid)
		GS.trace("misión %s: llegada a %s" % [mid, map_id])
	_on_missions_changed()


# ------------------------------------------------------------- coches blindados y asedios

var _siege: Dictionary = {}     # asedio en marcha: {"id", "phase" wait|run, "t", "elapsed", "wave", "enemies", "lost"}
var _ambush: Dictionary = {}    # exploración con emboscada: {"id", "pos", "triggered", "enemies", "marker"}
var _raid: Dictionary = {}      # asalto al refugio: {"phase" wait|run, "t", "elapsed", "wave", "enemies", "night", "dir", "car", "goal"}
var _raid_here := 0.0           # segundos en el refugio (nada más llegar no hay asalto)


func _siege_running() -> bool:
	return not _siege.is_empty()


## Coche blindado: llega a `to` desde `from`; al llegar baja su tripulación (que se apunta en `list`).
func spawn_car(from: Vector3, to: Vector3, crew: Array, carries_map: bool, tag: String, list: Array) -> Node3D:
	var car := ArmoredCar.new()
	car.setup("coche_blindado")
	car.goal = to
	car.carries_map = carries_map and GS.map_pieces < 3
	car.crew = crew
	car.rams = tag == "raid"
	car.position = from
	car.home = from
	car.set_meta("event", tag)
	car.set_meta("list", list)
	car.killed.connect(_on_creature_killed)
	car.arrived_at.connect(_car_arrived)
	add_child(car)
	car.reset_physics_interpolation()
	list.append(car)
	return car


func _car_arrived(car: Node3D) -> void:
	if car.get_meta("crew_out", false) or float(car.hp) <= 0.0:
		return
	car.set_meta("crew_out", true)
	var list: Array = car.get_meta("list", [])
	var back: Vector3 = car._visual.global_basis.z
	var k := 0
	for cw in car.crew:
		for i in int(cw[1]):
			var side := -1.0 if k % 2 == 0 else 1.0
			var p: Vector3 = car.global_position + back * 3.2 + Vector3(back.z, 0, -back.x) * side * (1.4 + 0.6 * (k / 2))
			var cr := _spawn_event_zombie(str(cw[0]), p, str(car.get_meta("event", "")))
			if cr:
				cr.aware = true
				cr._called = 90.0
				list.append(cr)
			k += 1


## Destruido: sus restos se registran (el de mando lleva el trozo III del mapa; se recuerda dónde quedó).
func _vehicle_destroyed(c: Node3D) -> void:
	var tf := Transform3D(Basis(Vector3.UP, c._visual.rotation.y), Vector3(c.global_position.x, 0, c.global_position.z))
	var box := _wreck(tf, c.carries_map)
	SFX.play("reventar", 2.0)
	_muzzle_flash(c.global_position + Vector3(0, 1.6, 0))
	if c.carries_map:
		GS.message.emit("El coche de mando lleva algo dentro: ¡regístralo!")
		for mid in GS.missions:   # por si te vas sin registrarlo: los restos se quedan donde cayeron
			if DB.missions.has(mid) and str(DB.missions[mid].get("type", "")) == "defend":
				GS.missions[mid]["wreck"] = [map_id, tf.origin.x, tf.origin.z, c._visual.rotation.y]
	c.remove_from_group("creature")
	c.remove_from_group("enemy")
	c.queue_free()
	_dirty = 0.1
	if box:
		GS.trace("coche blindado destruido (mapa: %s)" % str(c.carries_map))


func _wreck(tf: Transform3D, with_map: bool) -> Node3D:
	var box := ContainerScript.new()
	box.setup("restos_blindado", rng)
	if with_map:
		box.storage[0] = GS.make_item("trozo_mapa_3")
		box._build_flare()
		box.set_process(true)
	add_child(box)
	box.global_transform = tf
	return box


## Restos del coche de mando aún sin registrar (te fuiste): siguen ahí con el mapa.
func _spawn_map_wreck() -> void:
	if GS.map_pieces >= 3 or not route.is_empty():
		return
	for mid in GS.missions:
		var w: Array = GS.missions[mid].get("wreck", [])
		if w.size() == 4 and str(w[0]) == map_id:
			_wreck(Transform3D(Basis(Vector3.UP, float(w[3])), Vector3(float(w[1]), 0, float(w[2]))), true)
			return


## Asedio (misión "defend" en esta zona): cuenta atrás, oleadas y coches; se gana sin enemigos en pie.
func _check_siege() -> void:
	if not _siege.is_empty() or not route.is_empty():
		return
	for mid in GS.active_missions():
		var m: Dictionary = DB.missions[mid]
		if str(m.get("type", "")) != "defend" or str(m.get("place", {}).get("map", "")) != map_id or bool(GS.missions[mid].get("won", false)):
			continue
		var sg: Dictionary = m.get("siege", {})
		_siege = {"id": mid, "phase": "wait", "t": float(sg.get("delay", 12)), "elapsed": 0.0, "wave": 0, "enemies": [], "lost": 0}
		for a in get_tree().get_nodes_in_group("archer"):
			if not a.died.is_connected(_on_defender_died):
				a.died.connect(_on_defender_died)
		GS.message.emit(str(sg.get("warn", "¡Se acercan!")))
		SFX.play("grito", -4.0)
		GS.trace("asedio %s: empieza en %d s" % [mid, int(_siege["t"])])
		return


func _on_defender_died(_n: Node3D) -> void:
	if not _siege.is_empty():
		_siege["lost"] = int(_siege["lost"]) + 1
		GS.message.emit("¡Ha caído un vigía de las torres!")


func _update_siege(dt: float) -> void:
	if _siege.is_empty():
		return
	var m: Dictionary = DB.missions.get(_siege["id"], {})
	var sg: Dictionary = m.get("siege", {})
	if _siege["phase"] == "wait":
		_siege["t"] = float(_siege["t"]) - dt
		if float(_siege["t"]) <= 0.0:
			_siege["phase"] = "run"
			GS.message.emit(str(sg.get("start", "¡Ya están aquí!")))
			queue_scene("asedio_inicio")
		return
	_siege["elapsed"] = float(_siege["elapsed"]) + dt
	var waves: Array = sg.get("waves", [])
	while int(_siege["wave"]) < waves.size() and float(_siege["elapsed"]) >= float(waves[int(_siege["wave"])].get("t", 0)):
		_spawn_wave(waves[int(_siege["wave"])], _siege["enemies"], "siege")
		_siege["wave"] = int(_siege["wave"]) + 1
	if int(_siege["wave"]) >= waves.size() and _alive_list(_siege["enemies"]).is_empty():
		var st: Dictionary = GS.missions[_siege["id"]]
		st["won"] = true
		st["lost"] = int(_siege["lost"])
		GS.message.emit(str(sg.get("win", "¡Habéis resistido!")))
		queue_scene("asedio_fin")
		SFX.play("nivel")
		GS.add_xp(int(sg.get("xp", 150)))
		GS.trace("asedio %s ganado (vigías caídos: %d)" % [_siege["id"], int(_siege["lost"])])
		_siege = {}
		GS.inventory_changed.emit()
		_dirty = 0.1


# ------------------------------------------------------------ asaltos al refugio

## Asaltos de los Chatarreros a tu refugio ("raid" en maps.json): tras rechazarlos en La Atalaya, cada pocas horas
## reales vuelven, de día o de noche (de noche traen infectados detrás). Un coche blindado embiste tus paredes y su
## tripulación y los de a pie rompen lo que les corte el paso. Si te vas o caes, rompen unas piezas y se marchan.
func raid_unlocked() -> bool:
	var cfg: Dictionary = map.get("raid", {})
	if cfg.is_empty() or base == null:
		return false
	var after := str(cfg.get("after", ""))
	if after != "" and str(GS.missions.get(after, {}).get("state", "")) != "done":
		return false
	return GS.level >= int(cfg.get("min_level", 1))


func raid_active() -> bool:
	return not _raid.is_empty()


## Lo que sale en la línea de estado: cuenta atrás o enemigos que quedan.
func raid_status() -> String:
	if _raid.is_empty():
		return ""
	if _raid["phase"] == "wait":
		return "Asalto en %d s" % maxi(int(ceil(float(_raid["t"]))), 0)
	return "Asalto: quedan %d" % _alive_list(_raid["enemies"]).size()


func _update_raid(dt: float) -> void:
	if _raid.is_empty():
		_check_raid(dt)
		return
	var cfg: Dictionary = map.get("raid", {})
	if GS.dead:
		_raid_abandon(true)
		return
	if _raid["phase"] == "wait":
		_raid["t"] = float(_raid["t"]) - dt
		var left := int(ceil(float(_raid["t"])))
		if left == 10:
			GS.message.emit("¡Diez segundos! Ciérrate bien")
		if float(_raid["t"]) <= 0.0:
			_raid["phase"] = "run"
			GS.message.emit(str(cfg.get("start", "¡Ya están aquí!")))
			queue_scene("asalto")
			SFX.play("grito", -4.0)
		return
	_raid["elapsed"] = float(_raid["elapsed"]) + dt
	var waves: Array = cfg.get("night" if _raid["night"] else "day", [])
	while int(_raid["wave"]) < waves.size() and float(_raid["elapsed"]) >= float(waves[int(_raid["wave"])].get("t", 0)):
		_spawn_wave(_raid_wave(waves[int(_raid["wave"])]), _raid["enemies"], "raid")
		_raid["wave"] = int(_raid["wave"]) + 1
	if int(_raid["wave"]) >= waves.size() and _alive_list(_raid["enemies"]).is_empty():
		GS.raid["won"] = int(GS.raid.get("won", 0)) + 1
		GS.message.emit(str(cfg.get("win", "¡Has rechazado el asalto!")))
		SFX.play("nivel")
		GS.add_xp(int(cfg.get("xp", 150)))
		GS.add_credits(int(cfg.get("credits", 1)))
		GS.trace("asalto al refugio rechazado (%s)" % ("noche" if _raid["night"] else "día"))
		_raid = {}
		_dirty = 0.1


## ¿Toca asalto? Cada segundo en el refugio: desbloqueado, pasado el tiempo y con paredes que asaltar.
func _check_raid(dt: float) -> void:
	var cfg: Dictionary = map.get("raid", {})
	if cfg.is_empty() or not route.is_empty() or GS.dead or GS.loading:
		return
	if GS.testing and not GS.test_events:
		return
	_raid_here += dt
	if not raid_unlocked():
		return
	if not GS.raid.has("next"):   # el primero, un rato después de desbloquearse
		var f: Array = cfg.get("first", [1200, 2400])
		GS.raid["next"] = GS.now() + rng.randf_range(float(f[0]), float(f[1]))
		_dirty = 0.1
		return
	if GS.now() < float(GS.raid["next"]) or _raid_here < float(cfg.get("grace", 45)):
		return
	if _raid_walls().size() < int(cfg.get("min_walls", 4)):
		GS.raid["next"] = GS.now() + 1800.0   # aún no hay casa que asaltar
		return
	start_raid()


## Paredes, puertas y vallas del refugio (lo que se puede asaltar).
func _raid_walls() -> Array:
	var out: Array = []
	if base:
		for k in base.edges:
			if is_instance_valid(base.edges[k]) and not base.edges[k].is_queued_for_deletion():
				out.append(base.edges[k])
	return out


## Empieza un asalto ya (también desde Ajustes > DESARROLLO). `night` -1 = según la hora; 0 día; 1 noche.
func start_raid(night := -1) -> bool:
	var cfg: Dictionary = map.get("raid", {})
	if cfg.is_empty() or base == null or not _raid.is_empty() or not route.is_empty():
		return false
	var is_night: bool = GS.is_night() if night < 0 else night == 1
	var goal := _raid_goal()
	var side := _raid_side(goal)
	_raid = {"phase": "wait", "t": float(cfg.get("delay", 30)), "elapsed": 0.0, "wave": 0, "enemies": [],
		"night": is_night, "dir": side[0], "far": side[1], "goal": goal}
	var e: Array = cfg.get("every", [10800, 21600])
	GS.raid["next"] = GS.now() + rng.randf_range(float(e[0]), float(e[1]))
	GS.raid["count"] = int(GS.raid.get("count", 0)) + 1
	GS.message.emit(str(cfg.get("warn_night" if is_night else "warn_day", "¡Vienen a por tu refugio!")))
	SFX.play("grito", -6.0)
	GS.trace("asalto al refugio: empieza en %d s (%s, desde %d°)" % [int(_raid["t"]), "noche" if is_night else "día", roundi(rad_to_deg(float(side[0])))])
	_dirty = 0.1
	return true


## Hacia dónde va el coche: el centro de tus paredes (o del refugio si no hay).
func _raid_goal() -> Vector3:
	var walls := _raid_walls()
	if walls.is_empty():
		return Vector3.ZERO
	var c := Vector3.ZERO
	for w in walls:
		c += (w as Node3D).global_position
	c /= float(walls.size())
	return Vector3(c.x, 0, c.z)


## Por qué lado entran: el de los cuatro con el camino más despejado de árboles y rocas hasta la casa.
## Devuelve [ángulo, metros libres desde la casa].
func _raid_side(goal: Vector3) -> Array:
	var best := [0.0, 0.0]
	var angles := [0.0, PI / 2.0, PI, -PI / 2.0]
	angles.shuffle()
	for a in angles:
		var dir := Vector3(sin(a), 0, cos(a))
		var free := _free_run(goal, dir, 42.0)
		if free > float(best[1]) + 0.5:
			best = [a, free]
	return best


## Metros libres desde `from` hacia `dir` (rayos a la altura del coche, a los dos lados); las piezas del refugio,
## los bancos y las criaturas no cuentan.
func _free_run(from: Vector3, dir: Vector3, max_d: float) -> float:
	var space := get_world_3d().direct_space_state
	var side := Vector3(dir.z, 0, -dir.x)
	var best := max_d
	for off in [-1.1, 0.0, 1.1]:
		var a := from + side * float(off) + Vector3(0, 0.9, 0)
		var b := a + dir * max_d
		var excl: Array[RID] = []
		for i in 12:
			var q := PhysicsRayQueryParameters3D.create(a, b, 1)
			q.exclude = excl
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				break
			var col: Object = hit.get("collider")
			if col is Node and ((col as Node).is_in_group("structure") or (col as Node).is_in_group("station") or (col as Node).is_in_group("creature") or (col as Node).is_in_group("player")):
				excl.append(hit["rid"])
				continue
			best = minf(best, (hit["position"] as Vector3 - a).length())
			break
	return best


## La oleada del lado elegido: los puntos de maps.json (escritos desde el norte) girados; el coche, hacia tu casa.
func _raid_wave(w: Dictionary) -> Dictionary:
	var ang := float(_raid["dir"])
	var goal: Vector3 = _raid["goal"]
	var out := w.duplicate(true)
	var froms: Array = []
	var lim := float(_half) - 3.0
	for f in w.get("from", []):
		var p := _rot_xz(Vector2(float(f[0]), float(f[1])), ang)
		froms.append([clampf(goal.x + p.x, -lim, lim), clampf(goal.z + p.y, -lim, lim)])
	if not froms.is_empty():
		out["from"] = froms
	var cars: Array = []
	for cd in w.get("cars", []):
		var c: Dictionary = (cd as Dictionary).duplicate(true)
		var fa: Array = cd.get("from", [0, 42])
		var dir := Vector3(sin(ang), 0, cos(ang))
		var reach := 6.0   # nunca dentro de la casa: más allá de la pared más lejana
		for wl in _raid_walls():
			reach = maxf(reach, ((wl as Node3D).global_position - goal).length() + 5.0)
		var dist := clampf(minf(Vector2(float(fa[0]), float(fa[1])).length(), float(_raid["far"]) - 3.0), reach, float(_half) - 3.0)
		var start := goal + dir * dist
		c["from"] = [clampf(start.x, -lim, lim), clampf(start.z, -lim, lim)]
		c["to"] = [goal.x, goal.z]
		cars.append(c)
	if not cars.is_empty():
		out["cars"] = cars
	return out


static func _rot_xz(p: Vector2, ang: float) -> Vector2:
	# (0, z) apunta hacia +Z; el lado elegido apunta hacia (sin a, cos a)
	return Vector2(p.x * cos(ang) + p.y * sin(ang), -p.x * sin(ang) + p.y * cos(ang))


## Te vas o caes en pleno asalto: rompen unas piezas (las más cercanas a por donde venían), dañan otras y se van.
func _raid_abandon(fell := false) -> void:
	if _raid.is_empty():
		return
	var cfg: Dictionary = map.get("raid", {})
	var running: bool = _raid["phase"] == "run"
	var enemies: Array = _raid["enemies"]
	var dir := Vector3(sin(float(_raid["dir"])), 0, cos(float(_raid["dir"])))
	var from: Vector3 = (_raid["goal"] as Vector3) + dir * 40.0
	_raid = {}
	for e in _alive_list(enemies):
		e.queue_free()
	if not running:
		GS.trace("asalto al refugio: te has ido antes de que llegaran")
		return
	var walls := _raid_walls()
	walls.sort_custom(func(a, b): return a.global_position.distance_to(from) < b.global_position.distance_to(from))
	var broken := 0
	for i in walls.size():
		var w: Node3D = walls[i]
		if i < int(cfg.get("leave_breaks", 2)):
			w.take_hit(w.hp + 1.0)
			broken += 1
		elif i < int(cfg.get("leave_breaks", 2)) * 3:
			w.take_hit(w.hp * 0.5)
	GS.message.emit("Has caído: los Chatarreros han destrozado parte del refugio y se han ido" if fell else str(cfg.get("left", "Los Chatarreros han destrozado parte del refugio")))
	GS.trace("asalto al refugio: abandonado (%d piezas rotas)" % broken)
	if base:
		save()


## Una oleada: infectados o Chatarreros a pie desde `from` (al azar entre esos puntos) y coches.
func _spawn_wave(w: Dictionary, list: Array, tag: String) -> void:
	var froms: Array = w.get("from", [[0, float(_half) - 4.0]])
	var k := 0
	for sp in w.get("spawn", []):
		for i in int(sp[1]):
			var f: Array = froms[k % froms.size()]
			var p := Vector3(float(f[0]) + rng.randf_range(-3.0, 3.0), 0, float(f[1]) + rng.randf_range(-3.0, 3.0))
			var cr := _spawn_event_zombie(str(sp[0]), p, tag)
			if cr:
				cr.aware = true
				cr._called = 120.0
				list.append(cr)
			k += 1
	for cd in w.get("cars", []):
		var fa: Array = cd["from"]
		var ta: Array = cd["to"]
		spawn_car(Vector3(float(fa[0]), 0, float(fa[1])), Vector3(float(ta[0]), 0, float(ta[1])), cd.get("crew", []), bool(cd.get("map", false)), tag, list)
	if w.has("msg"):
		GS.message.emit(str(w["msg"]))


## Exploraciones ("explore"): una columna de humo marca el sitio; al llegar, emboscada; sin enemigos, explorado.
func _spawn_ambushes() -> void:
	if not _ambush.is_empty():
		return
	for mid in GS.active_missions():
		var m: Dictionary = DB.missions[mid]
		if str(m.get("type", "")) != "explore" or bool(GS.missions[mid].get("explored", false)):
			continue
		var tf: Variant = mission_spot(m.get("place", {}))
		if tf == null:
			continue
		var pos: Vector3 = (tf as Transform3D).origin
		var mk := Node3D.new()
		mk.name = "Exploracion"
		add_child(mk)
		mk.global_position = pos
		mk.add_child(Builder.part(Builder.cyl(0.9, 0.35, 7.0), Color(0.75, 0.72, 0.68, 0.32), Vector3(0, 3.5, 0)))
		mk.add_child(Builder.part(Builder.cyl(0.4, 0.5, 0.25), Color("3a3430"), Vector3(0, 0.12, 0)))
		mk.add_child(Builder.part(Builder.box(Vector3(0.45, 0.15, 0.45)), Color(1.0, 0.45, 0.15), Vector3(0, 0.3, 0), 2.0))
		_ambush = {"id": mid, "pos": pos, "triggered": false, "enemies": [], "marker": mk}
		GS.trace("exploración %s: sitio marcado" % mid)
		return


func _update_ambush() -> void:
	if _ambush.is_empty() or GS.dead:
		return
	var m: Dictionary = DB.missions.get(_ambush["id"], {})
	if not _ambush["triggered"]:
		if player.global_position.distance_to(_ambush["pos"]) > float(m.get("radius", 11.0)):
			return
		_ambush["triggered"] = true
		var pp := player.global_position
		var k := 0
		for a in m.get("ambush", []):
			for i in int(a[1]):
				var ang := rng.randf_range(0.0, TAU)
				if str(a[0]) == "coche_blindado":
					var dir := Vector3(cos(ang), 0, sin(ang))
					spawn_car(pp + dir * 32.0, pp + dir * 10.0, m.get("crew", [["chatarrero", 2]]), false, "ambush", _ambush["enemies"])
				else:
					var p := pp + Vector3(cos(ang), 0, sin(ang)) * rng.randf_range(10.0, 15.0)
					p.x = clampf(p.x, -_half + 2.0, _half - 2.0)
					p.z = clampf(p.z, -_half + 2.0, _half - 2.0) if route.is_empty() else p.z
					var cr := _spawn_event_zombie(str(a[0]), p, "ambush")
					if cr:
						cr.aware = true
						cr._called = 60.0
						_ambush["enemies"].append(cr)
				k += 1
		GS.message.emit(str(m.get("ambush_msg", "¡Emboscada!")))
		SFX.play("grito", -4.0)
		if m.has("hurt_guard"):   # los Chatarreros hieren a tu acompañante: protégele hasta acabar
			for a in get_tree().get_nodes_in_group("ally"):
				if str(a.info.get("id", "")) == str(m["hurt_guard"]) and a.info.get("mission", "") == _ambush["id"]:
					a.hp = maxf(a.hp * float(m.get("hurt_left", 0.3)), 1.0)
					get_tree().create_timer(1.2).timeout.connect(func(): GS.message.emit(str(m.get("hurt_msg", "¡Han herido a tu acompañante!"))))
		return
	if _alive_list(_ambush["enemies"]).is_empty():
		GS.missions[_ambush["id"]]["explored"] = true
		GS.message.emit("Zona explorada: %s. Vuelve a contarlo" % str(m.get("title", "")))
		SFX.play("nivel", -4.0)
		if is_instance_valid(_ambush["marker"]):
			_ambush["marker"].queue_free()
		_ambush = {}
		GS.inventory_changed.emit()
		_dirty = 0.1
