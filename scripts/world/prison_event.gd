class_name PrisonEvent
extends Node
## Motín en el Penal (mega evento cooperativo, data/prison.json). Vive como hijo del mundo en la zona "penal".
## Fases: prep (armarse, máx. 3 min; el anfitrión puede pulsar ¡LISTOS!) → wave (oleada n) → break (descanso con caja
## de suministros) → … → won / lost → end (cofre, economato e informe). Lo lleva el anfitrión (o el que juega solo
## con DESARROLLO «Probar el Penal»): oleadas, jefes al azar con rasgos, generador, preso. Los invitados siguen su
## estado (net/net_apply: va en el estado del anfitrión, "pe") y ven sus criaturas (copias de Coop).
## Caído: con 0 de vida no mueres (GS.downable): te arrastras down_time s; un compañero te levanta (Companion
## «Levantar», req "revive"); si se acaba el tiempo quedas fuera hasta el siguiente descanso. Si caen todos, se acaba.

const GATE := Rect2(-5.0, 19.0, 10.0, 8.0)   # valla eléctrica de la entrada (x, z, ancho, largo)

var w: Node3D
var phase := "prep"
var t := 0.0
var wave := -1               # oleada en curso (0 = la primera)
var follower := false        # invitado: no lleva el evento, copia el del anfitrión
var queue: Array = []        # [tipo, es_jefe] pendientes de salir
var enemies: Array = []
var bosses: Array = []       # [{node, kind, affix, t, hp_seen, last_hit, pack, phase2}]
var boss_names: Array = []   # para el informe
var gen_on := true
var drop_pos := Vector3.INF
var preso: Node3D = null
var stats := {"downs": 0, "kills": 0}
var result: Dictionary = {}
var players := 1
var down_t := 0.0            # caído: lo que queda para quedar fuera
var out := false             # fuera de combate hasta el siguiente descanso
var revive_target: Node3D = null
var revive_t := 0.0
var _spawn_t := 0.0
var _wave_t := 0.0
var _gen: Node3D
var _lights: Array = []
var _drop: Node3D = null
var _ui: CanvasLayer
var _banner: Label
var _sub: Label
var _ready_btn: Button
var _down_box: ColorRect
var _down_lbl: Label
var _rng := RandomNumberGenerator.new()
var _pool: Array = []
var _seen_bk := ""
var _paid_waves := -1
var _ended := false
var _gate_cd := 0.0
var _econ: Node3D = null
var barricades: Array = []   # huecos del pabellón que se pueden atrancar (Barricade)


static func cfg() -> Dictionary:
	return DB.prison


## ¿Se puede empezar el motín? "" o el motivo (lo mira world._travel_block antes de ir al Penal).
static func can_start() -> String:
	if GS.dev_prison_solo:
		return ""
	if bool(SFX.settings.get("dev_prison_any", false)):   # DESARROLLO: también solo en la sala (y sin límite diario)
		return ""
	if not Coop.in_room() or Coop.players.is_empty():
		return "El Motín en el Penal es para 2 a 4 jugadores: entra en una sala con amigos"
	if not Coop.is_host:
		return ""   # el invitado va cuando lo decide el anfitrión (votación del viaje)
	if int(GS.prison.get("day", -1)) == Calendar.day_index() and int(GS.prison.get("runs", 0)) >= 1:
		return "Ya habéis hecho el motín hoy: vuelve mañana"
	return ""


## Jugadores que cuentan para el tamaño de las oleadas (tú y los de la sala que están en el Penal).
static func player_count() -> int:
	var n := 1
	for u in Coop.players:
		if str(Coop.players[u].get("z", "")) == cfg().get("zone", "penal"):
			n += 1
	return clampi(n, 1, 4)


func _ready() -> void:
	name = "Motin"
	w = get_parent()
	_rng.randomize()
	follower = Coop.is_guest() and Coop.players.has(Coop.host_uid)
	players = maxi(player_count(), Coop.players.size() + 1 if Coop.in_room() else 1)
	t = float(cfg().get("prep", 180))
	GS.downable = true
	GS.downed = false
	if not GS.went_down.is_connected(_on_down):
		GS.went_down.connect(_on_down)
	_build_generator()
	_build_barricades.call_deferred()
	_build_ui()
	_pool = (cfg().get("bosses", []) as Array).duplicate()
	_pool.shuffle()
	var day := Calendar.day_index()
	if int(GS.prison.get("day", -1)) != day:
		GS.prison["day"] = day
		GS.prison["runs"] = 0
	if follower and int(GS.prison.get("runs", 0)) >= 1 and not GS.dev_prison_solo and not bool(SFX.settings.get("dev_prison_any", false)):
		set_meta("no_rewards", true)   # ya lo hizo hoy: ayuda, pero sin premio
	GS.prison["runs"] = int(GS.prison.get("runs", 0)) + 1
	_block_cells.call_deferred()
	if w.hud and w.hud.tutorial:
		w.hud.tutorial.tip.call_deferred("sistema:motin")
	GS.message.emit("Motín en el Penal: tenéis %d s para armaros. Armería al norte, almacén al oeste, despacho del alcaide al este." % int(t))
	GS.trace("motín en el penal: %d jugadores%s" % [players, " (invitado)" if follower else ""])


func _exit_tree() -> void:
	GS.downable = false
	GS.downed = false
	GS.dev_prison_solo = false
	strip_loans()


# ------------------------------------------------------------------ preparación y construcción

## Casillas del patio donde no se construye: edificios, estaciones, generador, focos y lo de fuera del muro.
func _block_cells() -> void:
	var b = w.base
	if b == null:
		return
	b.blocked.clear()
	var rects: Array = []
	for h in w.map.get("houses", []):
		var hs: Vector2 = RouteBuilder.layout_size(str(h[0]))
		var rot := int(h[3]) % 2
		var sx := hs.y if rot == 1 else hs.x
		var sz := hs.x if rot == 1 else hs.y
		rects.append(Rect2(float(h[1]) - sx / 2.0 - 1.2, float(h[2]) - sz / 2.0 - 1.2, sx + 2.4, sz + 2.4))
	var dots: Array = []
	for st in w.map.get("stations", []):
		dots.append(Vector2(float(st["pos"][0]), float(st["pos"][1])))
	var pc: Dictionary = w.map.get("prison", {})
	for lp in pc.get("lights", []):
		dots.append(Vector2(float(lp[0]), float(lp[1])))
	var gp: Array = pc.get("generator", [-14, -17])
	dots.append(Vector2(float(gp[0]), float(gp[1])))
	var n := int(ceil(b.half / b.cell)) + 1
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			var c := Vector2i(i, j)
			var p: Vector3 = b.cell_center(c)
			var q := Vector2(p.x, p.z)
			var bad: bool = absf(q.x) > 27.5 or q.y < -27.5 or q.y > 21.5
			for r in rects:
				if (r as Rect2).has_point(q):
					bad = true
			for d in dots:
				if q.distance_to(d) < 2.4:
					bad = true
			if bad:
				b.blocked[b.ckey(c)] = true


## ¿Se puede construir ahora? (preparación y descansos)
func build_open() -> String:
	if phase == "prep" or phase == "break":
		return ""
	return "Solo se construye antes de que empiece y entre oleadas"


## Botón ¡LISTOS!: el anfitrión empieza ya.
func ready_now() -> void:
	if phase == "prep" and not follower:
		t = 0.0


# ------------------------------------------------------------------ bucle

func _process(delta: float) -> void:
	if GS.downed:
		_update_down(delta)
	_update_revive(delta)
	_refresh_ui()
	if follower:
		if not Coop.players.has(Coop.host_uid) and phase != "end":   # el anfitrión se ha ido: se acaba para ti
			_finish(false)
		return
	match phase:
		"prep":
			t -= delta
			if t <= 0.0:
				_start_wave(0)
		"wave":
			_update_wave(delta)
		"break":
			t -= delta
			if t <= 0.0:
				_start_wave(wave + 1)
	if phase in ["wave", "break"]:
		_update_bosses(delta)
		_update_gate(delta)
		_check_lost()


func _start_wave(i: int) -> void:
	var waves: Array = cfg().get("waves", [])
	if i >= waves.size():
		_finish(true)
		return
	wave = i
	phase = "wave"
	_wave_t = 0.0
	_spawn_t = 1.0
	var wv: Dictionary = waves[i]
	var mult := float(cfg().get("players_mult", {}).get(str(players), 1.0))
	queue.clear()
	for sp in wv.get("spawn", []):
		var n := maxi(1, roundi(float(sp[1]) * mult))
		for k in n:
			queue.append([str(sp[0]), false])
	queue.shuffle()
	var nb := int(wv.get("boss", 0))
	var at := mini(6, queue.size())
	for k in nb:
		if _pool.is_empty():
			_pool = (cfg().get("bosses", []) as Array).duplicate()
			_pool.shuffle()
		queue.insert(at, [str(_pool.pop_back()), true])
	if wv.has("final"):
		queue.insert(at, [str(wv["final"]), true])
	if str(wv.get("task", "")) == "generator":
		_set_gen(false)
	if str(wv.get("task", "")) == "rescue":
		_spawn_preso()
	if _drop and is_instance_valid(_drop):
		drop_pos = Vector3.INF
	GS.message.emit(str(wv.get("msg", "Oleada %d" % (i + 1))))
	SFX.play("gritos", -2.0)
	if w.hud:
		w.hud.show_boss_title("OLEADA %d" % (i + 1), "de %d" % waves.size(), 2.2)
	GS.trace("motín: oleada %d (%d enemigos)" % [i + 1, queue.size()])


func _update_wave(delta: float) -> void:
	_wave_t += delta
	_spawn_t -= delta
	var alive := _alive()
	if _spawn_t <= 0.0 and not queue.is_empty():
		_spawn_t = float(cfg().get("trickle", 2.5))
		var room := int(cfg().get("cap", 34)) - alive.size()
		var k := 0
		while k < 4 and room > 0 and not queue.is_empty():
			var e: Array = queue.pop_front()
			_spawn(str(e[0]), bool(e[1]))
			k += 1
			room -= 1
	if queue.is_empty() and (alive.is_empty() or _wave_t > float(cfg().get("wave_time", 170))):
		_end_wave()


func _alive() -> Array:
	enemies = enemies.filter(func(n): return is_instance_valid(n) and n.is_inside_tree() and float(n.hp) > 0.0)
	return enemies


func _spawn_points() -> Array:
	var pts: Array = cfg().get("from", [[0, 40]]).duplicate()
	var wv: Dictionary = (cfg().get("waves", []) as Array)[maxi(wave, 0)]
	if bool(wv.get("sewer", false)):
		pts.append(cfg().get("sewer", [-24, -25]))
	return pts


func _spawn(kind: String, boss: bool) -> Node3D:
	var pts := _spawn_points()
	var f: Array = pts[_rng.randi() % pts.size()]
	var p := Vector3(float(f[0]) + _rng.randf_range(-3.0, 3.0), 0, float(f[1]) + _rng.randf_range(-2.0, 2.0))
	var c: Node3D = w._spawn_event_zombie(kind, p, "prison")
	if c == null:
		return null
	c.aware = true
	c._called = 300.0
	c.breaker = true
	c.home = Vector3(0, 0, 4)
	enemies.append(c)
	if boss:
		_make_boss(c)
	return c


## Jefe: más vida según los jugadores, un rasgo al azar, su jauría si la trae y su cartel.
func _make_boss(c: Node3D) -> void:
	c.data = (c.data as Dictionary).duplicate(true)
	var hpm := 1.0 + float(cfg().get("boss_hp_per_player", 0.5)) * float(players - 1)
	c.data["health"] = float(c.data.get("health", 500)) * hpm
	c.hp = float(c.data["health"])
	var affs: Array = (cfg().get("affixes", {}) as Dictionary).keys()
	var aff := str(affs[_rng.randi() % affs.size()]) if not affs.is_empty() else ""
	if str(c.kind) == "recluso_1":
		aff = ""   # el final ya tiene sus dos fases
	if aff == "acorazado":
		c.data["shot_mult"] = 0.5
	var info := {"node": c, "kind": str(c.kind), "affix": aff, "t": 0.0, "hp_seen": c.hp, "quiet": 0.0, "pack": [], "phase2": false,
		"speed0": float(c.data.get("speed", 2.0)), "dmg0": float(c.data.get("attack_damage", 20))}
	if c.data.has("pack"):
		var pk: Dictionary = c.data["pack"]
		for k in int(pk.get("n", 4)):
			var d: Node3D = w._spawn_event_zombie(str(pk.get("kind", "perro_salvaje")), c.global_position + Vector3(_rng.randf_range(-3, 3), 0, _rng.randf_range(-3, 3)), "prison")
			if d:
				d.aware = true
				d._called = 300.0
				enemies.append(d)
				(info["pack"] as Array).append(d)
	bosses.append(info)
	var nm := str(c.data.get("name", c.kind))
	var an := str(cfg().get("affixes", {}).get(aff, {}).get("name", ""))
	boss_names.append(nm + ((" (%s)" % an.to_lower()) if an != "" else ""))
	_show_boss(nm, aff)


func _show_boss(nm: String, aff: String) -> void:
	var a: Dictionary = cfg().get("affixes", {}).get(aff, {})
	if w.hud:
		w.hud.show_boss_title(nm.to_upper(), ("%s: %s" % [str(a["name"]), str(a["desc"])]) if not a.is_empty() else "Jefe del motín", 3.0)
	SFX.play("aviso_peligro", -2.0)


func _update_bosses(delta: float) -> void:
	for b in bosses:
		var c: Node3D = b["node"]
		if not is_instance_valid(c) or float(c.hp) <= 0.0:
			if not bool(b.get("dead", false)):
				b["dead"] = true
				var bs: Dictionary = GS.stats.get("penal_bosses", {}) if GS.stats.get("penal_bosses") is Dictionary else {}
				bs[str(b["kind"])] = true
				GS.stats["penal_bosses"] = bs
				result["bosses_killed"] = int(result.get("bosses_killed", 0)) + 1
			continue
		b["t"] = float(b["t"]) + delta
		var hpf: float = float(c.hp) / maxf(float(c.data.get("health", 1.0)), 1.0)
		if float(c.hp) < float(b["hp_seen"]) - 0.01:
			b["quiet"] = 0.0
		else:
			b["quiet"] = float(b["quiet"]) + delta
		b["hp_seen"] = float(c.hp)
		match str(b["affix"]):
			"rabioso":
				c.data["speed"] = float(b["speed0"]) * (1.5 if hpf < 0.4 else 1.0)
			"invocador", "":
				pass
			"incendiario":
				if fmod(float(b["t"]), 5.0) < delta:
					var fz = w.ignite_at(c.global_position, {"radius": 1.6, "time": 6.0, "dps": 7.0})
					if fz is Node:
						fz.set_meta("ev_shared", true)
			"regenerador":
				if float(b["quiet"]) > 5.0:
					c.hp = minf(float(c.hp) + float(c.data["health"]) * 0.02 * delta, float(c.data["health"]))
					b["hp_seen"] = float(c.hp)
		var summon: Dictionary = c.data.get("summon", {})
		if str(b["affix"]) == "invocador" and summon.is_empty():
			summon = {"kind": "infectado", "n": 3, "every": 20}
		if not summon.is_empty() and fmod(float(b["t"]), float(summon.get("every", 20))) < delta and float(b["t"]) > 2.0:
			for k in int(summon.get("n", 3)):
				var z: Node3D = w._spawn_event_zombie(str(summon.get("kind", "infectado")), c.global_position + Vector3(_rng.randf_range(-3, 3), 0, _rng.randf_range(-3, 3)), "prison")
				if z:
					z.aware = true
					z._called = 300.0
					enemies.append(z)
			GS.message.emit("%s suelta a más infectados" % str(c.data.get("name", "El jefe")))
		var ph2: Dictionary = c.data.get("phase2", {})
		if not ph2.is_empty() and not bool(b["phase2"]) and hpf <= float(ph2.get("at", 0.5)):
			b["phase2"] = true
			c.data["speed"] = float(b["speed0"]) * float(ph2.get("speed", 1.5))
			c.data["attack_damage"] = float(b["dmg0"]) * float(ph2.get("damage", 1.4))
			c.breaker = true
			if w.hud:
				w.hud.show_boss_title("¡HA ROTO LAS CADENAS!", str(c.data.get("name", "")), 2.4)
			SFX.play("gritos")
		if not (b["pack"] as Array).is_empty() and not bool(b.get("enraged", false)):
			if (b["pack"] as Array).all(func(d): return not is_instance_valid(d) or float(d.hp) <= 0.0):
				b["enraged"] = true
				c.data["speed"] = float(b["speed0"]) * 1.4
				c.data["attack_damage"] = float(b["dmg0"]) * 2.0
				GS.message.emit("¡El perro de presa se enfurece!")


func _end_wave() -> void:
	var waves: Array = cfg().get("waves", [])
	_pay_wave(wave)
	if wave >= waves.size() - 1:
		_finish(true)
		return
	phase = "break"
	t = float(cfg().get("break", 35))
	out = false
	if GS.downed:
		_revive("Te levantas en el descanso")
	var nxt: Dictionary = waves[wave + 1]
	if not bool(nxt.get("no_drop", false)):
		_spawn_drop(Vector3(_rng.randf_range(-12.0, 12.0), 0, _rng.randf_range(-6.0, 14.0)))
	GS.message.emit("Oleada %d superada. Descanso: reparad y recoged la caja de suministros" % (wave + 1))
	SFX.play("victoria", -6.0)


## Cada oleada superada: experiencia y fichas (a cada uno en su partida).
func _pay_wave(i: int) -> void:
	if i <= _paid_waves:
		return
	_paid_waves = i
	if _no_rewards():
		return
	var rw: Dictionary = cfg().get("rewards", {})
	GS.add_xp(int(rw.get("xp_wave", 60)))
	GS.add_item(str(cfg().get("coin", "ficha_penal")), int(rw.get("coins_wave", 2)))
	var best := int(GS.stats.get("penal_wave", 0))
	GS.stats["penal_wave"] = maxi(best, i + 1)


## Invitado que ya hizo su motín de hoy: ayuda, pero sin premio.
func _no_rewards() -> bool:
	return follower and bool(get_meta("no_rewards", false))


func _spawn_drop(p: Vector3) -> void:
	drop_pos = p
	if _drop and is_instance_valid(_drop):
		_drop.queue_free()
	_drop = w._zone_container("caja_suministros_penal", Transform3D(Basis(), p), "penal|caja|%d" % wave, _rng)
	GS.message.emit("¡Cae una caja de suministros en el patio! (la bengala)")


# ------------------------------------------------------------------ generador, valla eléctrica y preso

func _build_generator() -> void:
	var gp: Array = w.map.get("prison", {}).get("generator", [-14, -17])
	_gen = Gen.new()
	_gen.ev = self
	_gen.position = Vector3(float(gp[0]), 0, float(gp[1]))
	w.add_child(_gen)
	for lp in w.map.get("prison", {}).get("lights", []):
		var l := OmniLight3D.new()
		l.position = Vector3(float(lp[0]), 5.6, float(lp[1]))
		l.omni_range = 13.0
		l.light_energy = 1.4
		l.light_color = Color("fff1c8")
		w.add_child(l)
		_lights.append(l)
	_set_gen(true)


func _set_gen(on: bool) -> void:
	gen_on = on
	for l in _lights:
		l.visible = on
	if _gen:
		_gen.refresh()
	if not on:
		GS.message.emit("¡Se ha ido la luz! Reparad el generador (3 chatarra) para encender focos y la valla eléctrica")


## Repararlo (lo hace el que lo toca; si es un invitado, se lo pide al anfitrión).
func repair_gen() -> void:
	if gen_on:
		return
	var cost: Dictionary = cfg().get("generator_cost", {"chatarra": 3})
	for k in cost:
		if GS.count(str(k)) < int(cost[k]):
			GS.message.emit("Necesitas %d %s" % [int(cost[k]), DB.item_name(str(k)).to_lower()])
			return
	for k in cost:
		GS.remove_item(str(k), int(cost[k]))
	if follower:
		Coop.send_req(Coop.host_uid, {"t": "gen"})
	_set_gen(true)
	GS.message.emit("Generador en marcha: focos y valla eléctrica encendidos")
	SFX.play("nivel", -6.0)


## Valla eléctrica de la entrada: con el generador en marcha quema a lo que pasa por la cancela.
func _update_gate(delta: float) -> void:
	if not gen_on:
		return
	_gate_cd -= delta
	if _gate_cd > 0.0:
		return
	_gate_cd = 0.5
	for c in _alive():
		var p: Vector3 = c.global_position
		if GATE.has_point(Vector2(p.x, p.z)):
			c.take_damage(float(cfg().get("gate_damage", 6)), false, false, "")


func _spawn_preso() -> void:
	if preso and is_instance_valid(preso):
		return
	var inf := {"id": "preso_penal", "name": "Preso atrincherado", "role": "preso", "weapon": "pistola" if not follower else "", "hp": 160, "damage": 14.0 if not follower else 0.0,
		"say": "¡Sacadme de aquí y os cubro!"}
	preso = Ally.new(inf, "wait")
	w.add_child(preso)
	preso.global_position = Vector3(19.0, 0, -12.5)
	preso.home = preso.global_position
	preso.reset_physics_interpolation()
	GS.message.emit("Un preso pide ayuda desde una celda del Módulo B (al este)")


func _update_preso() -> void:
	if preso == null or not is_instance_valid(preso) or preso.mode != "wait" or w.player == null:
		return
	if preso.global_position.distance_to(w.player.global_position) < 2.6:
		preso.mode = "follow"
		preso.say("¡Gracias! Os cubro las espaldas.", 3.0)
		GS.message.emit("El preso se une a la defensa")


# ------------------------------------------------------------------ pabellón: atrancar puertas

func _build_barricades() -> void:
	for hh in get_tree().get_nodes_in_group("casa"):
		var lay := NavRooms.layout_of(hh)
		if not lay.has("barricades"):
			continue
		var h := float(lay.get("upper", {}).get("h", 2.8))
		for b in lay["barricades"]:
			var bar := Barricade.new()
			bar.ev = self
			bar.idx = barricades.size()
			bar.width = float(b[3])
			bar.level = int(b[4])
			w.add_child(bar)
			bar.global_position = hh.to_global(Vector3(float(b[0]), h if int(b[4]) == 1 else 0.0, float(b[1])))
			bar.global_rotation.y = hh.global_rotation.y + deg_to_rad(float(b[2]))
			bar.refresh()
			barricades.append(bar)


## Atrancar o reforzar (lo paga quien lo hace; si es un invitado, se lo pide al anfitrión).
func barricade_action(i: int) -> void:
	var b: Barricade = barricades[i]
	var cost := {"madera": 4} if not b.built else {"madera": 2}
	if b.built and b.hp >= b.max_hp - 0.5:
		b.set_built(false)   # quitarla para pasar
		if follower:
			Coop.send_req(Coop.host_uid, {"t": "barr", "i": i, "op": "abrir"})
		return
	for k in cost:
		if GS.count(k) < int(cost[k]):
			GS.message.emit("Necesitas %d de madera" % int(cost[k]))
			return
	for k in cost:
		GS.remove_item(k, int(cost[k]))
	var op := "reforzar" if b.built else "atrancar"
	if b.built:
		b.hp = b.max_hp
	else:
		b.set_built(true)
	SFX.play("golpe")
	if follower:
		Coop.send_req(Coop.host_uid, {"t": "barr", "i": i, "op": op})


## Anfitrión: lo que ha hecho un invitado (ya lo pagó él).
func barricade_remote(i: int, op: String) -> void:
	if i < 0 or i >= barricades.size():
		return
	var b: Barricade = barricades[i]
	match op:
		"atrancar":
			b.set_built(true)
		"reforzar":
			b.hp = b.max_hp
		"abrir":
			b.set_built(false)


# ------------------------------------------------------------------ caído y levantarse

func _on_down() -> void:
	if phase in ["won", "lost", "end"]:
		return
	down_t = float(cfg().get("down_time", 25))
	stats["downs"] = int(stats["downs"]) + 1
	GS.message.emit("¡Estás en el suelo! Un compañero puede levantarte (%d s)" % int(down_t))
	SFX.play("gemido", -4.0)


func _update_down(delta: float) -> void:
	if out:
		return
	down_t -= delta
	if down_t <= 0.0:
		out = true
		GS.message.emit("Fuera de combate hasta el próximo descanso")


func _revive(msg: String) -> void:
	GS.downed = false
	out = false
	GS.health = maxf(GS.health, float(cfg().get("revive_hp", 35)))
	GS.stats_changed.emit()
	GS.message.emit(msg)


## Te levanta un compañero (req "revive").
func revived_by(who: String) -> void:
	if GS.downed:
		_revive("%s te ha levantado" % who)


## Mantenerse junto a un compañero caído revive_time segundos lo levanta.
func start_revive(cp: Node3D) -> void:
	if GS.downed:
		return
	revive_target = cp
	revive_t = 0.0


func _update_revive(delta: float) -> void:
	_update_preso()
	if revive_target == null:
		return
	if not is_instance_valid(revive_target) or not bool(revive_target.get("downed")) or w.player.global_position.distance_to(revive_target.global_position) > 2.2:
		revive_target = null
		return
	revive_t += delta
	if revive_t >= float(cfg().get("revive_time", 3.0)):
		Coop.send_req(str(revive_target.uid), {"t": "revive"})
		GS.message.emit("Has levantado a %s" % Coop.name_of(str(revive_target.uid)))
		revive_target = null


## Si estáis todos en el suelo durante una oleada, se acaba.
func _check_lost() -> void:
	if not GS.downed:
		return
	for cp in get_tree().get_nodes_in_group("companion"):
		if not bool(cp.get("downed")):
			return
	_finish(false)


# ------------------------------------------------------------------ final

func _finish(won: bool) -> void:
	if _ended:
		return
	_ended = true
	phase = "end"
	var waves: Array = cfg().get("waves", [])
	var reached := wave + 1 if won else maxi(wave, 0)
	if won:
		reached = waves.size()
	result = {"won": won, "wave": reached, "bosses": boss_names.duplicate(), "bosses_killed": int(result.get("bosses_killed", 0)), "downs": int(stats["downs"])}
	for c in _alive():   # los que quedan se retiran
		c.queue_free()
	queue.clear()
	GS.downed = false
	GS.downable = false
	if GS.health <= 0.0:
		GS.health = 20.0
	_rewards()
	_report()


## Al acabar: fichas de los jefes, cofre según la oleada, logros y el economato abierto.
func _rewards() -> void:
	var rw: Dictionary = cfg().get("rewards", {})
	if not _no_rewards():
		var coins := int(rw.get("coins_boss", 5)) * int(result["bosses_killed"])
		if coins > 0:
			GS.add_item(str(cfg().get("coin", "ficha_penal")), coins)
		var chest := ""
		for e in rw.get("chest", []):
			if int(result["wave"]) >= int(e[0]):
				chest = str(e[1])
				break
		if chest != "":
			_zone_chest(chest)
		GS.stats["penal_wave"] = maxi(int(GS.stats.get("penal_wave", 0)), int(result["wave"]))
		if bool(result["won"]) and int(result["downs"]) == 0:
			GS.stats["penal_flawless"] = int(GS.stats.get("penal_flawless", 0)) + 1
		GS.prison["best"] = maxi(int(GS.prison.get("best", 0)), int(result["wave"]))
	_econ = load("res://scripts/world/station.gd").new()
	_econ.stage = DB.station_phases("economato").size()
	_econ.setup("economato", 1, "z|economato", 2)
	_econ.position = Vector3(-4.0, 0, -15.5)
	w.add_child(_econ)


func _zone_chest(id: String) -> void:
	var p := Vector3(4.0, 0, -15.0)
	GS.route_loot.erase("penal|cofre")
	w._zone_container(id, Transform3D(Basis(), p), "penal|cofre", _rng)


func _report() -> void:
	var waves: Array = cfg().get("waves", [])
	var lines: Array = []
	lines.append("¡HABÉIS AGUANTADO EL MOTÍN!" if bool(result["won"]) else "El penal ha caído.")
	lines.append("Oleada alcanzada: %d de %d" % [int(result["wave"]), waves.size()])
	if not (result["bosses"] as Array).is_empty():
		lines.append("Jefes: " + ", ".join(result["bosses"]))
	lines.append("Veces en el suelo: %d" % int(result["downs"]))
	if _no_rewards():
		lines.append("Ya hiciste el motín hoy: esta vez sin premio.")
	else:
		lines.append("Recompensas: fichas del economato y el cofre junto a la armería. El economato ha abierto su ventanilla.")
	lines.append("Las armas de la armería eran prestadas: se devuelven al salir del penal.")
	GS.trace("motín terminado: %s, oleada %d" % ["victoria" if bool(result["won"]) else "derrota", int(result["wave"])])
	if w.hud:
		w.hud.open_speech("carcelero", "Penal de Sierra Quebrada", "MOTÍN EN EL PENAL", "\n".join(lines),
			[["SEGUIR AQUÍ", func(): w.hud.close_panels()], ["VOLVER AL REFUGIO", func(): w.hud.close_panels(); w.travel_now("refugio")]])
	SFX.play("victoria" if bool(result["won"]) else "gemido")


## Al salir del penal: se devuelven las armas prestadas de la armería (mochila y mano).
static func strip_loans() -> int:
	var n := 0
	for i in GS.slots.size():
		var s = GS.slots[i]
		if s != null and bool(s.get("loan", false)):
			GS.slots[i] = null
			n += 1
	if GS.hand is Dictionary and bool((GS.hand as Dictionary).get("loan", false)):
		GS.hand = null
		GS.look_changed.emit()
		n += 1
	if n > 0:
		GS.inventory_changed.emit()
		GS.message.emit("Has devuelto %d arma%s prestada%s del penal" % [n, "" if n == 1 else "s", "" if n == 1 else "s"])
	return n


# ------------------------------------------------------------------ cooperativo

## Lo que manda el anfitrión en su estado.
func net() -> Dictionary:
	var d := {"ph": phase, "w": wave, "t": int(ceil(t)), "g": gen_on, "bk": "|".join(boss_names),
		"bc": barricades.map(func(b): return int(ceil(b.hp)) if b.built else 0)}
	if preso and is_instance_valid(preso):
		d["ps"] = [snappedf(preso.global_position.x, 0.05), snappedf(preso.global_position.z, 0.05), 1 if preso.mode != "wait" else 0]
	var fx: Array = []
	for f in get_tree().get_nodes_in_group("fire"):
		if f.get_meta("ev_shared", false):
			fx.append([snappedf(f.global_position.x, 0.1), snappedf(f.global_position.z, 0.1)])
	if not fx.is_empty():
		d["fx"] = fx
	if drop_pos != Vector3.INF:
		d["dp"] = [snappedf(drop_pos.x, 0.1), snappedf(drop_pos.z, 0.1)]
	if phase == "end":
		d["r"] = result
	return d


## Invitado: copia el estado del anfitrión.
func net_apply(d: Dictionary) -> void:
	if not follower or _ended:
		return
	var ph := str(d.get("ph", phase))
	var nw := int(d.get("w", wave))
	if nw > wave and nw >= 0:   # empieza una oleada nueva
		for k in range(maxi(wave, 0), nw):
			if k >= 0 and k < nw:
				_pay_wave(k)
		wave = nw
		var wv: Dictionary = (cfg().get("waves", []) as Array)[wave]
		GS.message.emit(str(wv.get("msg", "Oleada %d" % (wave + 1))))
		if str(wv.get("task", "")) == "rescue":
			_spawn_preso()
		if w.hud:
			w.hud.show_boss_title("OLEADA %d" % (wave + 1), "de %d" % (cfg().get("waves", []) as Array).size(), 2.2)
	if ph == "break" and phase == "wave":
		_pay_wave(wave)
		out = false
		if GS.downed:
			_revive("Te levantas en el descanso")
	phase = ph
	t = float(d.get("t", t))
	if bool(d.get("g", true)) != gen_on:
		gen_on = bool(d.get("g", true))
		for l in _lights:
			l.visible = gen_on
		if _gen:
			_gen.refresh()
	var bk := str(d.get("bk", ""))
	if bk != _seen_bk:
		var old := _seen_bk.split("|", false)
		var now := bk.split("|", false)
		if now.size() > old.size():
			var nm := now[now.size() - 1]
			if w.hud:
				w.hud.show_boss_title(nm.to_upper(), "Jefe del motín", 3.0)
		_seen_bk = bk
		boss_names = Array(now)
	var bc: Array = d.get("bc", [])
	for i in mini(bc.size(), barricades.size()):
		var b: Barricade = barricades[i]
		var hpv := float(bc[i])
		if (hpv > 0.0) != b.built:
			b.set_built(hpv > 0.0)
		if hpv > 0.0:
			b.hp = hpv
	if d.has("ps"):
		var ps: Array = d["ps"]
		if preso == null or not is_instance_valid(preso):
			_spawn_preso()
		preso.mode = "wait"   # en el invitado solo se ve: lo mueve el anfitrión
		preso.home = Vector3(float(ps[0]), 0, float(ps[1]))
		preso.global_position = preso.global_position.lerp(Vector3(float(ps[0]), preso.global_position.y, float(ps[1])), 0.5)
	_sync_fires(d.get("fx", []))
	if d.has("dp"):
		var dp: Array = d["dp"]
		var np := Vector3(float(dp[0]), 0, float(dp[1]))
		if np.distance_to(drop_pos) > 0.5:
			_spawn_drop(np)
	if ph == "end" and d.has("r"):
		_ended = true
		result = (d["r"] as Dictionary).duplicate(true)
		GS.downed = false
		GS.downable = false
		_rewards()
		_report()


## Invitado: los fuegos del jefe incendiario del anfitrión (queman también aquí; a sus copias no).
var _fires: Dictionary = {}


func _sync_fires(list: Array) -> void:
	var seen := {}
	for f in list:
		var k := "%d,%d" % [int(float(f[0]) * 2.0), int(float(f[1]) * 2.0)]
		seen[k] = true
		if not _fires.has(k) or not is_instance_valid(_fires[k]):
			_fires[k] = w.ignite_at(Vector3(float(f[0]), 0, float(f[1])), {"radius": 1.6, "time": 6.0, "dps": 7.0})
	for k in _fires.keys():
		if not seen.has(k):
			_fires.erase(k)


# ------------------------------------------------------------------ reserva común

func _reserve() -> Node3D:
	for st in get_tree().get_nodes_in_group("station"):
		if str(st.get("id")) == "reserva_penal":
			return st
	return null


## Anfitrión: lo que hay en el cajón (para los invitados).
func reserve_list():
	var r := _reserve()
	if r == null:
		return null
	return r.storage.map(func(x): return x if x == null else {"id": x["id"], "qty": int(x.get("qty", 1))})


## Invitado: el cajón es el del anfitrión (coger y dejar se le pide a él).
func reserve_apply(list: Array) -> void:
	var r := _reserve()
	if r == null:
		return
	r.remote_owner = Coop.host_uid
	r.remote_mode = "si"
	for i in mini(list.size(), r.storage.size()):
		var x = list[i]
		r.storage[i] = null if x == null else GS.make_item(str(x["id"]), int(x.get("qty", 1)))


# ------------------------------------------------------------------ interfaz

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 4
	add_child(_ui)
	var box := VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.offset_left = -250
	box.offset_right = 250
	box.offset_top = 172
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(box)
	_banner = Label.new()
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_font_size_override("font_size", 28)
	_banner.add_theme_color_override("font_color", Color("f3d27a"))
	_banner.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02))
	_banner.add_theme_constant_override("outline_size", 10)
	box.add_child(_banner)
	_sub = Label.new()
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.add_theme_font_size_override("font_size", 17)
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD
	_sub.custom_minimum_size = Vector2(500, 0)
	_sub.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02))
	_sub.add_theme_constant_override("outline_size", 8)
	box.add_child(_sub)
	_ready_btn = Button.new()
	_ready_btn.text = "¡LISTOS! EMPEZAR"
	# Abajo a la izquierda, pegado a la esquina: no tapa los avisos ni el centro de la pantalla.
	# El joystick no coge los toques que caen encima (grupo "joy_block").
	_ready_btn.anchor_top = 1.0
	_ready_btn.anchor_bottom = 1.0
	_ready_btn.offset_left = 14
	_ready_btn.offset_right = 214
	_ready_btn.offset_top = -58
	_ready_btn.offset_bottom = -14
	_ready_btn.add_theme_font_size_override("font_size", 17)
	_ready_btn.add_to_group("joy_block")
	_ready_btn.focus_mode = Control.FOCUS_NONE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("8c1c12")
	sb.set_corner_radius_all(10)
	for st in ["normal", "hover", "pressed", "focus"]:
		_ready_btn.add_theme_stylebox_override(st, sb)
	_ready_btn.pressed.connect(ready_now)
	_ui.add_child(_ready_btn)
	_down_box = ColorRect.new()
	_down_box.color = Color(0.5, 0.0, 0.0, 0.28)
	_down_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_down_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_down_box.visible = false
	_ui.add_child(_down_box)
	_down_lbl = Label.new()
	_down_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_down_lbl.offset_left = -400
	_down_lbl.offset_right = 400
	_down_lbl.offset_top = 120
	_down_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_down_lbl.add_theme_font_size_override("font_size", 30)
	_down_lbl.add_theme_constant_override("outline_size", 10)
	_down_lbl.add_theme_color_override("font_outline_color", Color(0.1, 0, 0))
	_down_box.add_child(_down_lbl)


func status_text() -> String:
	var waves: Array = cfg().get("waves", [])
	match phase:
		"prep":
			return "PREPARACIÓN %d:%02d" % [int(t) / 60, int(t) % 60]
		"wave":
			return "OLEADA %d / %d" % [wave + 1, waves.size()]
		"break":
			return "DESCANSO %d s · siguiente: oleada %d" % [int(t), wave + 2]
		"end":
			return "MOTÍN TERMINADO · oleada %d" % int(result.get("wave", 0))
	return ""


func _refresh_ui() -> void:
	_banner.text = status_text()
	var sub := ""
	if phase == "prep":
		sub = "Armería al norte · almacén al oeste · tarjeta en el despacho del alcaide (este)"
	elif phase == "wave" and not follower:
		sub = "Quedan %d" % (_alive().size() + queue.size())
	if not gen_on and phase in ["wave", "break"]:
		sub += ("  ·  " if sub != "" else "") + "GENERADOR APAGADO"
	if revive_target != null:
		sub = "Levantando a %s… %d%%" % [Coop.name_of(str(revive_target.uid)), int(revive_t / float(cfg().get("revive_time", 3.0)) * 100.0)]
	_sub.text = sub
	_ready_btn.visible = phase == "prep" and not follower
	var hid: bool = w.hud != null and w.hud.any_panel_open()
	_banner.get_parent().visible = not hid
	_down_box.visible = GS.downed
	if GS.downed:
		_down_lbl.text = ("FUERA DE COMBATE · te levantas en el descanso" if out else "EN EL SUELO · %d s · que te levante un compañero" % int(ceil(down_t)))


## Generador del penal: se toca para repararlo.
class Gen extends StaticBody3D:
	var ev: Node
	var _mesh: Node3D

	func _ready() -> void:
		add_to_group("interactable")
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(1.9, 1.3, 1.1)
		cs.shape = b
		cs.position.y = 0.65
		add_child(cs)
		refresh()

	func refresh() -> void:
		if _mesh:
			_mesh.queue_free()
		_mesh = Builder.merge(Prison.generator_mesh(ev == null or bool(ev.gen_on)))
		add_child(_mesh)

	func can_interact() -> bool:
		return ev != null and not bool(ev.gen_on)

	func action_label() -> String:
		return "Reparar generador"

	func interact(_by: Node3D) -> void:
		ev.repair_gen()


## Hueco del pabellón que se puede atrancar con tablones (los infectados rompedores lo tiran a golpes).
class Barricade extends StaticBody3D:
	var ev: Node
	var idx := 0
	var width := 1.2
	var level := 0
	var built := false
	var hp := 0.0
	var max_hp := 320.0
	var kind := "barricada"
	var _mesh: Node3D
	var _cs: CollisionShape3D

	func _ready() -> void:
		add_to_group("structure")
		add_to_group("interactable")
		_cs = CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(width, 2.2, 0.35)
		_cs.shape = b
		_cs.position.y = 1.1
		add_child(_cs)
		refresh()

	func set_built(on: bool) -> void:
		built = on
		hp = max_hp if on else 0.0
		refresh()

	func refresh() -> void:
		if _cs == null:
			return
		collision_layer = 1 if built else 0
		_cs.disabled = not built
		if _mesh:
			_mesh.queue_free()
			_mesh = null
		if built:
			var n := Node3D.new()
			var wood := Color("7a5a38")
			for k in 4:   # tablones cruzados y clavados
				var pl := Builder.part(Builder.box(Vector3(width + 0.2, 0.18, 0.06)), wood.darkened(0.06 * (k % 2)), Vector3(0, 0.4 + k * 0.48, 0.12))
				pl.rotation.z = (0.12 if k % 2 == 0 else -0.1)
				n.add_child(pl)
			for x in [-width / 2.0 + 0.08, width / 2.0 - 0.08]:
				n.add_child(Builder.part(Builder.box(Vector3(0.12, 2.1, 0.12)), wood.darkened(0.25), Vector3(x, 1.05, 0.05)))
			_mesh = Builder.merge(n)
			add_child(_mesh)

	func take_hit(dmg: float, _from: Node3D = null) -> void:
		if not built:
			return
		hp -= dmg
		if hp <= 0.0:
			set_built(false)
			SFX.play("golpe")
			GS.message.emit("¡Han roto una barricada del pabellón!")

	func can_interact() -> bool:
		return ev != null and not GS.downed

	func action_label() -> String:
		if not built:
			return "Atrancar (4 madera)"
		return "Reforzar (2 madera)" if hp < max_hp - 0.5 else "Quitar barricada"

	func interact(_by: Node3D) -> void:
		ev.barricade_action(idx)
