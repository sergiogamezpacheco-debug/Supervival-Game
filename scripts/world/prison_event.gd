class_name PrisonEvent
extends Node
## Motín en el Penal (mega evento cooperativo, data/prison.json). Vive como hijo del mundo en la zona "penal".
## Fases: prep (armarse, máx. 3 min; el anfitrión puede pulsar ¡LISTOS!) → wave (oleada n) → break (descanso con caja
## de suministros) → … → won / lost → end (cofre, economato e informe). Lo lleva el anfitrión (o el que juega solo
## con DESARROLLO «Probar el Penal»): oleadas, jefes al azar con rasgos, generador, preso. Los invitados siguen su
## estado (net/net_apply: va en el estado del anfitrión, "pe") y ven sus criaturas (copias de Coop).
## Caído: con 0 de vida no mueres (GS.downable): te quedas tumbado y quieto down_time s; un compañero te levanta (Companion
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
var start_wave := 0   # oleada por la que se empieza (0 = la 1), la elige el anfitrión en la preparación
var level := 1   # dificultad elegida por el anfitrión (índice de "levels" en prison.json; 1 = Normal)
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
var _level_btn: Button
var _wave_btn: Button
var _down_box: ColorRect
var _down_lbl: Label
var _rng := RandomNumberGenerator.new()
var _pool: Array = []
var _seen_bk := ""
var _paid_waves := -1
var _ended := false
var _gate_cd := 0.0
var _econ: Node3D = null
var barricades: Array = []   # verja del perímetro y huecos de los edificios que se tapian (Barricade)
var fence: Array = []        # los paneles de la verja (también están en barricades)
var _fence_rect := Rect2()
var _work := {}              # tapiando: {i, t, len, op}
var _trap_seq := 0         # anfitrión: números de las trampas y minas (para los invitados)
var _booms: Array = []     # anfitrión: explosiones recientes [id, x, z, objeto, fx, fz, segundos]
var _boom_seq := 0
var _seen_booms := {}      # invitado: explosiones ya mostradas
var _pending := {}           # invitado: barricada -> {op, t, n} hecha aquí y aún sin confirmar por el anfitrión
var _work_tick := 0.0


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
	_clear_bags.call_deferred()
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


## Invitado que llegó antes que el anfitrión (o mientras cargaba): deja su motín y copia el del anfitrión;
## fuera sus infectados y sus trampas sueltas, que nadie más veía.
func _become_follower() -> void:
	follower = true
	for c in enemies:
		if is_instance_valid(c):
			c.queue_free()
	enemies.clear()
	queue.clear()
	bosses.clear()
	for tp in get_tree().get_nodes_in_group("trap"):
		if not tp.replica:
			tp._gone = true
			tp.remove_from_group("trap")
			tp.remove_from_group("mine")
			tp.remove_from_group("interactable")
			tp.queue_free()
	GS.trace("motín: el anfitrión ya está; pasas a seguir su partida")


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
## Datos del nivel elegido (cuántos salen, su vida, su daño y el premio).
func level_cfg() -> Dictionary:
	var lv: Array = cfg().get("levels", [])
	return lv[clampi(level, 0, lv.size() - 1)] if not lv.is_empty() else {}


## Anfitrión, durante la preparación: cambia el nivel (da la vuelta).
func set_level(i: int) -> void:
	var n := (cfg().get("levels", []) as Array).size()
	if n == 0 or phase != "prep" or follower:
		return
	level = posmod(i, n)
	if _level_btn:
		_level_btn.text = level_text()
	GS.message.emit("Nivel del motín: %s" % str(level_cfg().get("name", "")))


## Anfitrión, durante la preparación: oleada por la que se empieza (da la vuelta).
func set_start_wave(i: int) -> void:
	var n := (cfg().get("waves", []) as Array).size()
	if n == 0 or phase != "prep" or follower:
		return
	start_wave = posmod(i, n)
	if _wave_btn:
		_wave_btn.text = wave_text()
	GS.message.emit("El motín empieza en la oleada %d" % (start_wave + 1))


func wave_text() -> String:
	return "OLEADA: %d  ▸" % (start_wave + 1)


func level_text() -> String:
	return "NIVEL: %s  ▸" % str(level_cfg().get("name", "")).to_upper()


func ready_now() -> void:
	if phase == "prep" and not follower:
		t = 0.0


# ------------------------------------------------------------------ bucle

func _process(delta: float) -> void:
	if GS.downed:
		_update_down(delta)
	_update_revive(delta)
	_update_work(delta)
	_update_windows(delta)
	if follower and not _pending.is_empty():
		_update_pending(delta)
	_refresh_ui()
	if not follower and Coop.is_guest() and Coop.players.has(Coop.host_uid) \
			and str(Coop.players[Coop.host_uid].get("z", "")) == str(cfg().get("zone", "penal")):
		_become_follower()
	if follower:
		if not Coop.players.has(Coop.host_uid) and phase != "end":   # el anfitrión se ha ido: se acaba para ti
			_finish(false)
		return
	match phase:
		"prep":
			t -= delta
			if t <= 0.0:
				_start_wave(start_wave)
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
	var mult := float(cfg().get("players_mult", {}).get(str(players), 1.0)) * float(level_cfg().get("count", 1.0))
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
	SFX.play("sirena", -2.0, 0.0)
	if w.hud:
		w.hud.show_boss_title("OLEADA %d" % (i + 1), "de %d" % waves.size(), 2.2)
	GS.trace("motín: oleada %d (%d enemigos)" % [i + 1, queue.size()])


func _update_wave(delta: float) -> void:
	_wave_t += delta
	_spawn_t -= delta
	var alive := _alive()
	if int(_wave_t * 2.0) != int((_wave_t - delta) * 2.0):   # en el motín siempre saben dónde estáis (si no, se quedaban quietos buscando)
		for c in alive:
			c.aware = true
			c._called = maxf(float(c._called), 30.0)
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
	var lc := level_cfg()
	if float(lc.get("hp", 1.0)) != 1.0 or float(lc.get("dmg", 1.0)) != 1.0:   # nivel del motín
		c.data = (c.data as Dictionary).duplicate(true)
		c.data["health"] = float(c.data.get("health", 70)) * float(lc.get("hp", 1.0))
		c.data["attack_damage"] = float(c.data.get("attack_damage", 10)) * float(lc.get("dmg", 1.0))
		c.hp = float(c.data["health"])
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
		var c = b["node"]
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
	var rm := float(level_cfg().get("reward", 1.0))
	GS.add_xp(roundi(float(rw.get("xp_wave", 60)) * rm))
	GS.add_item(str(cfg().get("coin", "ficha_penal")), maxi(1, roundi(float(rw.get("coins_wave", 2)) * rm)))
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
	_build_fence()
	for hh in get_tree().get_nodes_in_group("casa"):
		var lay := NavRooms.layout_of(hh)
		var h := float(lay.get("upper", {}).get("h", 2.8))
		var list: Array = lay.get("barricades", [])
		if list.is_empty() and lay.has("door"):   # resto de edificios del penal: su puerta también se tapia
			var hs: Vector2 = hh.get_meta("half")
			var dr: Array = lay["door"]
			list = [[(float(dr[0]) + float(dr[1])) / 2.0, -hs.y, 0, float(dr[1]) - float(dr[0]), 0, "puerta"]]
		for b in list:
			var bar := Barricade.new()
			bar.ev = self
			bar.idx = barricades.size()
			bar.width = float(b[3])
			bar.level = int(b[4])
			bar.style = str(b[5]) if (b as Array).size() > 5 else "puerta"
			w.add_child(bar)
			bar.global_position = hh.to_global(Vector3(float(b[0]), h if int(b[4]) == 1 else 0.0, float(b[1])))
			bar.global_rotation.y = hh.global_rotation.y + deg_to_rad(float(b[2]))
			bar.refresh()
			barricades.append(bar)


## Verja del perímetro: paneles de ~4 m con vida (los rompedores los tiran a golpes y queda un boquete que se tapia).
## La cancela de la entrada es más dura y va electrificada con el generador. Algunos boquetes ya vienen abiertos
## (siempre los mismos: semilla del mapa, para que coincidan en toda la sala).
func _build_fence() -> void:
	var pc: Dictionary = w.map.get("prison", {})
	if pc.is_empty():
		return
	var r: Array = pc.get("rect", [-30, -30, 30, 24])
	var x0 := float(r[0])
	var z0 := float(r[1])
	var x1 := float(r[2])
	var z1 := float(r[3])
	_fence_rect = Rect2(x0, z0, x1 - x0, z1 - z0)
	var gate: Array = pc.get("gate", [-4, 4])
	var gx0 := float(gate[0]) - 0.6
	var gx1 := float(gate[1]) + 0.6
	var runs: Array = [   # [desde, hasta, fijo, a lo largo de x, cancela]
		[x0, x1, z0, true, false], [z0, z1, x0, false, false], [z0, z1, x1, false, false],
		[x0, gx0, z1, true, false], [gx0, gx1, z1, true, true], [gx1, x1, z1, true, false]]
	var candidates: Array = []
	for run in runs:
		var a := float(run[0]) + (1.3 if not bool(run[4]) and absf(float(run[0]) - (x0 if bool(run[3]) else z0)) < 0.1 else 0.0)
		var b := float(run[1]) - (1.3 if not bool(run[4]) and absf(float(run[1]) - (x1 if bool(run[3]) else z1)) < 0.1 else 0.0)
		var n := maxi(1, int(ceil((b - a) / 4.2)))
		var ln := (b - a) / n
		for k in n:
			var mid := a + (k + 0.5) * ln
			var bar := Barricade.new()
			bar.ev = self
			bar.idx = barricades.size()
			bar.width = ln - 0.04
			bar.style = "verja"
			bar.gate = bool(run[4])
			bar.intact = true
			w.add_child(bar)
			bar.global_position = Vector3(mid, 0, float(run[2])) if bool(run[3]) else Vector3(float(run[2]), 0, mid)
			bar.global_rotation.y = 0.0 if bool(run[3]) else PI / 2.0
			bar.set_built(true)
			barricades.append(bar)
			fence.append(bar)
			if not bar.gate and k > 0 and k < n - 1:
				candidates.append(bar)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(w.map.get("seed", 1)) * 31 + 7
	for k in mini(int(cfg().get("holes", 6)), candidates.size()):
		var bar: Barricade = candidates.pop_at(rng.randi() % candidates.size())
		bar.intact = false
		bar.set_built(false)


## ¿Está el punto dentro de la verja? (margen > 0 = más hacia dentro)
func inside_fence(p: Vector3, margin := 0.0) -> bool:
	return _fence_rect.size != Vector2.ZERO and _fence_rect.grow(-margin).has_point(Vector2(p.x, p.z))


## Infectados de fuera que van a por alguien de dentro: al boquete abierto más cercano (si hay alguno a mano);
## si no, Vector3.INF y van derechos a la verja, que tiran a golpes.
func fence_goal(from: Vector3, to: Vector3) -> Vector3:
	if fence.is_empty() or inside_fence(from, -0.7) or not inside_fence(to, 0.5):
		return Vector3.INF
	var best := Vector3.INF
	var best_d := 38.0
	var center := Vector3(_fence_rect.get_center().x, 0, _fence_rect.get_center().y)
	for f in fence:
		if f.built:
			continue
		var p: Vector3 = f.global_position
		var d := Vector2(p.x - from.x, p.z - from.z).length() + 0.35 * Vector2(p.x - to.x, p.z - to.z).length()
		if d < best_d:
			best_d = d
			var nrm: Vector3 = f.global_basis.z
			if nrm.dot(center - p) < 0.0:
				nrm = -nrm
			best = p + nrm * 1.4
	return best


## Tapiar (o reforzar o quitar): lo paga quien lo hace; tarda unos segundos con su gesto (puerta 5 s, ventana 3 s).
## Si es un invitado, al terminar se lo pide al anfitrión.
func barricade_action(i: int) -> void:
	if i < 0 or i >= barricades.size() or not _work.is_empty():
		return
	var b: Barricade = barricades[i]
	if b.built and b.hp >= b.hp_max() - 0.5:
		if b.style == "verja":
			return
		b.set_built(false)   # quitar los tablones para pasar
		SFX.play("golpe", -4.0)
		if follower:
			Coop.send_req(Coop.host_uid, {"t": "barr", "b": i, "op": "abrir"})
			_pending[i] = {"op": "abrir", "t": 0.0, "n": 0}
		return
	var op := "reforzar" if b.built else "atrancar"
	var cost: Dictionary = cfg().get("work_cost", {}).get("reforzar" if b.built else b.style, {"madera": 4})
	if not GS.build_has(cost):
		var need: Array = []
		for k in cost:
			need.append("%d de %s" % [int(cost[k]), DB.item_name(str(k)).to_lower()])
		GS.message.emit("Necesitas " + ", ".join(need))
		return
	var ln := float(cfg().get("work", {}).get("reforzar" if b.built else b.style, 5.0))
	_work = {"i": i, "t": 0.0, "len": ln, "op": op, "cost": cost, "n": 0}
	_work_tick = 0.0
	if w.player:
		var to_b: Vector3 = b.global_position - w.player.global_position
		w.player._face(to_b)
		w.player.move_input = Vector2.ZERO
	b.work = 0.0
	b.refresh()


## Mientras se tapia: martillazos, tablones que van apareciendo y la barra en el cartel. Caer al suelo lo corta.
func _update_work(delta: float) -> void:
	if _work.is_empty():
		return
	var i := int(_work["i"])
	var b: Barricade = barricades[i]
	var moved: bool = w.player != null and (w.player.move_input.length() > 0.3 or w.player.vaulting())
	if GS.downed or not is_instance_valid(b) or moved:   # moverse (o caer) corta el trabajo; no se ha pagado nada
		_work = {}
		if is_instance_valid(b):
			b.work = -1.0
			b.refresh()
		if w.player:
			w.player.gesture_t = 0.0
		if moved:
			GS.message.emit("Has dejado de tapiar")
		return
	_work["t"] = float(_work["t"]) + delta
	_work_tick -= delta
	if _work_tick <= 0.0:   # martillazo: un golpe de brazo cada poco, como si pulsaras el botón una y otra vez
		_work_tick = HAMMER_EVERY
		_work["n"] = int(_work["n"]) + 1
		if w.player:
			w.player._face(b.global_position - w.player.global_position)
			w.player.gesture(HAMMER_CLIPS[int(_work["n"]) % HAMMER_CLIPS.size()], HAMMER_EVERY)
		get_tree().create_timer(HAMMER_EVERY * 0.45).timeout.connect(func(): SFX.play("golpe", -6.0, 0.15))
	var pr := clampf(float(_work["t"]) / float(_work["len"]), 0.0, 1.0)
	if not b.built and int(pr * 5.0) != int(b.work * 5.0):
		b.work = pr
		b.refresh()
	b.work = pr
	if pr < 1.0:
		return
	var op := str(_work["op"])
	var cost: Dictionary = _work.get("cost", {})
	_work = {}
	b.work = -1.0
	if not GS.build_pay(cost):   # se paga al terminar (si has gastado la madera mientras, no se hace)
		b.refresh()
		GS.message.emit("Te falta madera")
		return
	if op == "reforzar":
		b.hp = b.hp_max()
	else:
		b.intact = false
		b.set_built(true)
	SFX.play("golpe")
	GS.message.emit({"puerta": "Puerta tapiada", "ventana": "Ventana tapiada", "verja": "Boquete tapiado"}.get(b.style, "Tapiado") if op != "reforzar" else "Reforzado")
	if follower:
		Coop.send_req(Coop.host_uid, {"t": "barr", "b": i, "op": op})
		_pending[i] = {"op": op, "t": 0.0, "n": 0}


## Invitado: lo que ha tapiado y el anfitrión aún no ha confirmado. Mientras tanto se queda como está aquí (si no, el
## estado viejo del anfitrión lo deshacía al momento y parecía que se cancelaba); si no llega, se vuelve a pedir.
func _update_pending(delta: float) -> void:
	for i in _pending.keys():
		var pd: Dictionary = _pending[i]
		pd["t"] = float(pd["t"]) + delta
		if float(pd["t"]) >= 2.5:
			pd["t"] = 0.0
			pd["n"] = int(pd["n"]) + 1
			if int(pd["n"]) > 4:   # el anfitrión no lo acepta: manda lo suyo
				_pending.erase(i)
			else:
				Coop.send_req(Coop.host_uid, {"t": "barr", "b": i, "op": str(pd["op"]), "k": int(pd["n"])})


## ¿El estado del anfitrión (vida, entera) ya recoge lo que hizo aquí el invitado?
func _pending_done(i: int, hpv: float) -> bool:
	var op := str(_pending[i]["op"])
	if op == "abrir":
		return hpv <= 0.0
	if op == "reforzar":
		return hpv >= barricades[i].hp_max() - 1.0
	return hpv > 0.0


var _win_t := 0.0
const HAMMER_EVERY := 0.55
const HAMMER_CLIPS := ["Sword_Regular_A", "Sword_Regular_B"]


## Ventanas bajas sin tapiar: el antepecho no deja pasar andando; se saltan. El jugador salta solo al empujar contra
## una; los infectados (en el anfitrión) la saltan si a quien persiguen está al otro lado.
func _update_windows(delta: float) -> void:
	var p: Node3D = w.player
	if p and not GS.downed and not p.vaulting() and p.move_input.length() > 0.3:
		var mv := Vector3(p.move_input.x, 0, p.move_input.y).normalized()
		for b in barricades:
			if b.style != "ventana" or b.built:
				continue
			var lp: Vector3 = b.to_local(p.global_position)
			if absf(lp.z) < 0.95 and absf(lp.x) < b.width / 2.0 - 0.1 and absf(lp.y) < 0.6:
				var side := -signf(lp.z) if lp.z != 0.0 else 1.0
				if mv.dot(b.global_basis.z * side) > 0.55:
					p.vault(b.to_global(Vector3(lp.x, 0, side * 1.0)))
					break
	if follower:
		return
	_win_t -= delta
	if _win_t > 0.0:
		return
	_win_t = 0.15
	for b in barricades:
		if b.style != "ventana" or b.built:
			continue
		for c in get_tree().get_nodes_in_group("creature"):
			if c.get("puppet") or float(c.get("hp")) <= 0.0 or c.climbing():
				continue
			var lp: Vector3 = b.to_local(c.global_position)
			if absf(lp.z) > 1.15 or absf(lp.x) > b.width / 2.0 or absf(lp.y) > 0.6:
				continue
			var tgt = c.get("_target")
			if tgt == null or not is_instance_valid(tgt):
				tgt = c.get("_player")
			if tgt == null or not is_instance_valid(tgt) or not c.get("aware"):
				continue
			var tz: float = b.to_local(tgt.global_position).z
			var wp: Vector3 = c.get("_nav_wp") if c.get("_nav_wp") != null else Vector3.INF
			var to_win: bool = wp != Vector3.INF and Vector2(wp.x - b.global_position.x, wp.z - b.global_position.z).length() < 1.6
			if signf(tz) != signf(lp.z) or to_win:   # al otro lado está quien persigue, o su camino pasa por la ventana
				c.vault(b.to_global(Vector3(clampf(lp.x, -0.3, 0.3), 0, -signf(lp.z) * 1.2)))


## Lo que se está tapiando (para el cartel): "Tapiando… 60 %" o "".
func work_text() -> String:
	if _work.is_empty():
		return ""
	return "%s… %d %%" % ["Reforzando" if str(_work["op"]) == "reforzar" else "Tapiando", int(float(_work["t"]) / float(_work["len"]) * 100.0)]


## Anfitrión: lo que ha hecho un invitado (ya lo pagó él).
func barricade_remote(i: int, op: String) -> void:
	if i < 0 or i >= barricades.size():
		return
	var b: Barricade = barricades[i]
	match op:
		"atrancar":
			b.intact = false
			b.set_built(true)
		"reforzar":
			b.hp = b.hp_max()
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
		var coins := roundi(float(rw.get("coins_boss", 5)) * int(result["bosses_killed"]) * float(level_cfg().get("reward", 1.0)))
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
	lines.append("Oleada alcanzada: %d de %d · nivel %s" % [int(result["wave"]), waves.size(), str(level_cfg().get("name", ""))])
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
	var d := {"ph": phase, "w": wave, "t": int(ceil(t)), "g": gen_on, "bk": "|".join(boss_names), "lv": level, "sw": start_wave,
		"bc": barricades.map(func(b): return (int(ceil(b.hp)) if b.built else 0) * 2 + (1 if b.intact else 0))}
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
	var tr: Array = []   # trampas y minas puestas (las ven todos)
	for t in get_tree().get_nodes_in_group("trap"):
		if t.replica:
			continue
		if t.net_id == 0:
			_trap_seq += 1
			t.net_id = _trap_seq
		tr.append([t.net_id, snappedf(t.global_position.x, 0.05), snappedf(t.global_position.z, 0.05), snappedf(t.rotation.y, 0.05),
			t.item, 1 if t.armed > 0.0 else 0, t.placed_by, snappedf(t.global_position.y, 0.05)])
	d["tr"] = tr
	var now := Time.get_ticks_msec() / 1000.0
	_booms = _booms.filter(func(b): return now - float(b[6]) < 1.5)
	if not _booms.is_empty():
		d["bx"] = _booms.map(func(b): return b.slice(0, 6) + [b[7]])
	if phase == "end":
		d["r"] = result
	return d


## El penal empieza limpio: fuera bolsas de muertos que hubieran quedado guardadas de otra vez (las de los jugadores no).
func _clear_bags() -> void:
	for b in get_tree().get_nodes_in_group("bag"):
		if not b.get("is_player_bag"):
			b.queue_free()
	for tp in get_tree().get_nodes_in_group("trap"):   # ni trampas de otra vez
		if not tp.replica and tp.net_id == 0:
			tp.remove_from_group("trap")
			tp.remove_from_group("mine")
			tp.remove_from_group("interactable")
			tp.queue_free()


## Anfitrión: una mina ha estallado (para que los invitados vean la explosión y les dañe si les pilla).
func note_boom(pos: Vector3, item: String, fwd: Vector3) -> void:
	_boom_seq += 1
	_booms.append([_boom_seq, snappedf(pos.x, 0.05), snappedf(pos.z, 0.05), item, snappedf(fwd.x, 0.01), snappedf(fwd.z, 0.01), Time.get_ticks_msec() / 1000.0,
		snappedf(pos.y, 0.05)])


## Anfitrión: un invitado pone una trampa o mina.
func trap_remote(q: Dictionary) -> void:
	var item := str(q.get("it", ""))
	if str(DB.item(item).get("type", "")) != "trap":
		return
	var t: Node3D = w.spawn_trap(Vector3(float(q.get("x", 0)), float(q.get("y", 0.0)), float(q.get("z", 0))), int(q.get("u", 4)), float(q.get("r", 0)), item)
	t.placed_by = str(q.get("own", ""))
	var md: Dictionary = DB.item(item).get("mine", {})
	if not md.is_empty():
		t.armed = float(md.get("arm", 2.0))


## Anfitrión: un invitado ha recogido o desarmado una (él ya se la ha quedado).
func untrap_remote(id: int) -> void:
	for t in get_tree().get_nodes_in_group("trap"):
		if t.net_id == id and not t.replica:
			t._gone = true
			t.remove_from_group("interactable")
			t.remove_from_group("trap")
			t.remove_from_group("mine")
			t.queue_free()


## Invitado: copia las trampas y minas del anfitrión, y enseña sus explosiones.
func _apply_traps(d: Dictionary) -> void:
	var have := {}
	for t in get_tree().get_nodes_in_group("trap"):
		if t.replica:
			have[t.net_id] = t
		elif t.net_id == 0 and not t._gone:   # las tuyas de antes de entrar no valen aquí
			t.queue_free()
	var keep := {}
	for e in d.get("tr", []):
		var id := int(e[0])
		keep[id] = true
		var t: Node3D = have.get(id)
		if t == null:
			t = w.spawn_trap(Vector3(float(e[1]), float(e[7]) if (e as Array).size() > 7 else 0.0, float(e[2])), 1, float(e[3]), str(e[4]))
			t.replica = true
			t.net_id = id
		t.armed = 1.0 if int(e[5]) == 1 else 0.0
		t.placed_by = str(e[6]) if (e as Array).size() > 6 else ""
	for id in have:
		if not keep.has(id) and is_instance_valid(have[id]):
			have[id].queue_free()
	for b in d.get("bx", []):
		var bid := int(b[0])
		if _seen_booms.has(bid):
			continue
		_seen_booms[bid] = true
		var md: Dictionary = DB.item(str(b[3])).get("mine", {})
		w.explosion_seen(Vector3(float(b[1]), float(b[6]) if (b as Array).size() > 6 else 0.0, float(b[2])), md, Vector3(float(b[4]), 0, float(b[5])))


## Invitado: copia el estado del anfitrión.
func net_apply(d: Dictionary) -> void:
	if not follower or _ended:
		return
	if d.has("tr"):
		_apply_traps(d)
	level = int(d.get("lv", level))
	start_wave = int(d.get("sw", start_wave))
	var ph := str(d.get("ph", phase))
	var nw := int(d.get("w", wave))
	if nw > wave and nw >= 0:   # empieza una oleada nueva
		for k in range(maxi(wave, 0), nw):
			if k >= 0 and k < nw:
				_pay_wave(k)
		wave = nw
		var wv: Dictionary = (cfg().get("waves", []) as Array)[wave]
		GS.message.emit(str(wv.get("msg", "Oleada %d" % (wave + 1))))
		SFX.play("sirena", -2.0, 0.0)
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
		var hpv := float(int(bc[i]) >> 1)
		var whole := int(bc[i]) & 1 == 1
		if _pending.has(i):
			if not _pending_done(i, hpv):
				continue   # aún no le ha llegado al anfitrión: se queda como lo dejaste
			_pending.erase(i)
		if (hpv > 0.0) != b.built or whole != b.intact:
			b.intact = whole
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
	# Arriba, a la izquierda del minimapa (y de su arco con la hora): no tapa avisos, controles ni el centro.
	_ready_btn.anchor_left = 1.0
	_ready_btn.anchor_right = 1.0
	_ready_btn.offset_right = -(16.0 + 190.0 + 64.0 + 14.0)
	_ready_btn.offset_left = _ready_btn.offset_right - 200.0
	_ready_btn.offset_top = 18
	_ready_btn.offset_bottom = 62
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
	# nivel y oleada de inicio (solo el anfitrión, en la preparación): debajo de ¡LISTOS!, se tocan para cambiarlos
	_level_btn = _option_btn(68, level_text())
	_level_btn.pressed.connect(func(): set_level(level + 1))
	_wave_btn = _option_btn(110, wave_text())
	_wave_btn.pressed.connect(func(): set_start_wave(start_wave + 1))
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


func _option_btn(top: float, text: String) -> Button:
	var b := Button.new()
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.offset_right = _ready_btn.offset_right
	b.offset_left = _ready_btn.offset_left
	b.offset_top = top
	b.offset_bottom = top + 36
	b.add_theme_font_size_override("font_size", 15)
	b.add_to_group("joy_block")
	b.focus_mode = Control.FOCUS_NONE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.08, 0.06, 0.85)
	sb.border_color = Color("f3d27a")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_color_override("font_color", Color("f3d27a"))
	b.text = text
	_ui.add_child(b)
	return b


func _refresh_ui() -> void:
	_banner.text = status_text()
	var sub := ""
	if phase == "prep":
		sub = "Armería al norte · almacén al oeste · tarjeta en el despacho del alcaide (este)"
		if follower:
			sub += "\nNivel: %s · empieza en la oleada %d (lo elige el anfitrión)" % [str(level_cfg().get("name", "")), start_wave + 1]
	elif phase == "wave" and not follower:
		sub = "Quedan %d" % (_alive().size() + queue.size())
	if not gen_on and phase in ["wave", "break"]:
		sub += ("  ·  " if sub != "" else "") + "GENERADOR APAGADO"
	if work_text() != "":
		sub = work_text()
	if revive_target != null:
		sub = "Levantando a %s… %d%%" % [Coop.name_of(str(revive_target.uid)), int(revive_t / float(cfg().get("revive_time", 3.0)) * 100.0)]
	_sub.text = sub
	var hid: bool = w.hud != null and w.hud.any_panel_open()
	_ready_btn.visible = phase == "prep" and not follower and not hid   # con la mochila u otra ventana abierta no tapa su botón de salir
	_level_btn.visible = _ready_btn.visible
	_wave_btn.visible = _ready_btn.visible
	_level_btn.text = level_text()
	_wave_btn.text = wave_text()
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


## Hueco que se tapia con tablones o panel de la verja del perímetro (los infectados rompedores lo tiran a golpes).
## style: "puerta" | "ventana" | "verja". Un panel de verja entero (intact) aguanta más; roto deja un boquete.
class Barricade extends StaticBody3D:
	var ev: Node
	var idx := 0
	var width := 1.2
	var level := 0
	var style := "puerta"
	var intact := false
	var gate := false
	var built := false
	var hp := 0.0
	var max_hp := 400.0
	var work := -1.0          # progreso mientras se tapia (0..1); -1 = nada
	var kind := "barricada"
	var _mesh: Node3D
	var _cs: CollisionShape3D

	func _ready() -> void:
		add_to_group("structure")
		add_to_group("interactable")
		if style == "verja":
			add_to_group("prison_fence")
		_cs = CollisionShape3D.new()
		_cs.shape = BoxShape3D.new()
		add_child(_cs)
		refresh()

	func hp_max() -> float:
		var t: Dictionary = PrisonEvent.cfg().get("hp", {})
		if style == "verja" and intact:
			return float(t.get("cancela" if gate else "verja_entera", 700))
		return float(t.get(style, 400))

	func set_built(on: bool) -> void:
		built = on
		max_hp = hp_max()
		hp = max_hp if on else 0.0
		refresh()

	func refresh() -> void:
		if _cs == null:
			return
		var sill := style == "ventana" and not built   # ventana sin tapiar: el antepecho no deja pasar andando (se salta)
		var hh := 2.7 if style == "verja" else (1.0 if sill else 2.2)
		(_cs.shape as BoxShape3D).size = Vector3(width, hh, 0.35)
		_cs.position.y = hh / 2.0
		collision_layer = 1 if built or sill else 0
		_cs.disabled = not (built or sill)
		if _mesh:
			_mesh.queue_free()
			_mesh = null
		var n := Node3D.new()
		var wood := Color("7a5a38")
		var iron := Color("4a4f53")
		if style == "verja":
			var post_h := 2.7
			for x in [-width / 2.0, width / 2.0]:   # postes (siempre, aunque esté roto)
				n.add_child(Builder.part(Builder.cyl(0.06, 0.07, post_h), iron.darkened(0.1), Vector3(x, post_h / 2.0, 0)))
			if built and intact:
				for y in [0.12, 1.35, 2.55]:
					n.add_child(Builder.part(Builder.box(Vector3(width, 0.06, 0.06)), iron, Vector3(0, y, 0)))
				var step := 0.09 if gate else 0.16
				var k := -width / 2.0 + step
				while k < width / 2.0 - 0.03:   # tela metálica (o barrotes en la cancela)
					n.add_child(Builder.part(Builder.box(Vector3(0.025 if not gate else 0.05, 2.45, 0.02)), iron.lightened(0.15), Vector3(k, 1.33, 0)))
					k += step
				var kk := -width / 2.0 + 0.2
				while kk < width / 2.0:   # concertina arriba
					var ring := Builder.part(Builder.cyl(0.2, 0.2, 0.025), Color("8d9196"), Vector3(kk, 2.85, 0))
					ring.rotation.z = PI / 2.0
					n.add_child(ring)
					kk += 0.42
				if gate:
					n.add_child(Builder.part(Builder.box(Vector3(0.7, 0.4, 0.03)), Color("d9b52c"), Vector3(0, 1.6, -0.05)))
			elif not built:   # boquete: tela arrancada y doblada en el suelo
				var torn := Builder.part(Builder.box(Vector3(width * 0.6, 0.05, 1.2)), iron.lightened(0.1), Vector3(-width * 0.12, 0.05, 0.6))
				torn.rotation.y = 0.3
				n.add_child(torn)
				n.add_child(Builder.part(Builder.box(Vector3(width, 0.06, 0.06)), iron, Vector3(0, 2.55, 0)))
		var boards := 0
		var max_b := 6 if style == "verja" else (4 if style == "puerta" else 3)
		if built and not intact:
			boards = max_b
		elif not built and work >= 0.0:
			boards = int(ceil(work * max_b))
		var top := 2.4 if style == "verja" else 2.0
		var base := 0.95 if style == "ventana" else 0.3
		for k in boards:   # tablones cruzados y clavados
			var y := base + (top - base) * (float(k) + 0.5) / float(max_b)
			var pl := Builder.part(Builder.box(Vector3(width + 0.2, 0.2, 0.06)), wood.darkened(0.06 * (k % 2)), Vector3(0, y, 0.12))
			pl.rotation.z = (0.08 if k % 2 == 0 else -0.07)
			n.add_child(pl)
		if boards > 0 and style != "verja":
			for x in [-width / 2.0 + 0.08, width / 2.0 - 0.08]:
				n.add_child(Builder.part(Builder.box(Vector3(0.12, top + 0.1, 0.12)), wood.darkened(0.25), Vector3(x, (top + 0.1) / 2.0, 0.05)))
		if n.get_child_count() > 0:
			_mesh = Builder.merge(n)
			add_child(_mesh)
		else:
			n.free()

	func take_hit(dmg: float, _from: Node3D = null) -> void:
		if not built:
			return
		hp -= dmg
		if hp <= 0.0:
			var was_fence := style == "verja"
			intact = false
			set_built(false)
			SFX.play("golpe")
			GS.message.emit("¡Han abierto un boquete en la verja!" if was_fence else ("¡Han roto una ventana tapiada!" if style == "ventana" else "¡Han roto una puerta tapiada!"))

	func can_interact() -> bool:
		if ev == null or GS.downed:
			return false
		if style == "verja" and built and hp >= hp_max() - 0.5:
			return false
		return true

	func action_label() -> String:
		var cost: Dictionary = PrisonEvent.cfg().get("work_cost", {})
		if not built:
			var c := int(cost.get(style, {}).get("madera", 4))
			return {"puerta": "Tapiar puerta", "ventana": "Tapiar ventana", "verja": "Tapiar boquete"}.get(style, "Tapiar") + " (%d madera)" % c
		if hp < hp_max() - 0.5:
			return "Reforzar (%d madera)" % int(cost.get("reforzar", {}).get("madera", 2))
		return "Quitar tablones"

	func interact(_by: Node3D) -> void:
		ev.barricade_action(idx)
