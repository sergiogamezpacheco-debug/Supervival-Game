extends Node
## Estado del jugador (autoload "GS"): inventario, mano, hambre/sed/vida y guardado.

signal inventory_changed
signal stats_changed
signal message(text: String)
signal died
signal look_changed            # ropa o físico: hay que rehacer el modelo
signal xp_gained(amount: int)
signal leveled_up(new_level: int, unlocks: Array, reward: Dictionary)
signal mission_done(id: String)   # misión entregada (escenas de data/escenas.json)
signal item_used(id: String)      # comida, bebida, vendas… (gesto del personaje)
signal went_down                  # Motín en el Penal: con 0 de vida quedas en el suelo (no mueres)

var save_path := "user://save.json"

var slots: Array = []          # cada casilla: null o {"id", "qty", "dur"}
var hand: Variant = null       # objeto equipado (herramienta/arma) o null
var health := 100.0
var food := 100.0
var water := 100.0
var dead := false
var time_offset := 0.0         # solo para tests: adelanta el reloj
var stats: Dictionary = {}      # contadores para los logros (kills, crafted, harvests, fish, horse_m, built…)
var ach: Dictionary = {}        # medallas conseguidas por logro ({id: 0..3})
var title_id := ""              # título elegido (id del logro con oro que lo da; "" = sin título)
var frame_id := "madera"        # marco del retrato elegido (achievements.json > frames)
var tutorial: Dictionary = {}   # tutorial guiado: {step, done, seen{consejo: true}, base} (scripts/ui/tutorial.gd)
var test_tutorial := false
var forced_date: Dictionary = {}
var market: Dictionary = {}        # gran mercado de este mes: {key, town, rented, stall, earn, sold, bought, last} (Market)
var siege: Dictionary = {}         # mega horda de esta semana: {key, town, stock, warned, done, report, report_seen} (MegaHorde)   # pruebas: fecha y hora fijas para los eventos (Calendar.dt)      # en pruebas el tutorial va apagado salvo que se pida
var friends := 0                # amigos validados (de Firebase); cada uno da créditos
var credits := 0                 # créditos: moneda exclusiva (asaltos, misiones entre pueblos); reinician habilidades
var blueprints: Dictionary = {}   # planos aprendidos ({plano_id: true}): las recetas con "blueprint" los piden
var skill_ranks: Dictionary = {}  # rangos de las habilidades ({constructor: 2, ...})
var buffs: Dictionary = {}       # efectos con tiempo: {id: {"until": unix, ...multiplicadores}} (adrenalina)
var poison := 0.0              # segundos de veneno que quedan
var _spoil_timer := 0.0
var current_map := "refugio"   # zona en la que está el jugador
var _launched := false          # ya se cargó la partida una vez desde que se abrió el juego
var maps_state: Dictionary = {} # estado guardado de cada zona (refugio, bolsas…)
# Aspecto del superviviente (se elige al crear el personaje)
var look := {"sex": "m", "skin": 1, "hair": 1, "hair_color": 1, "eyes": 0, "eye_color": 0, "nose": 0, "mouth": 1}
var physique := {"fuerza": 0.0, "resistencia": 0.0}
var outfit := {"cabeza": "", "torso": "", "piernas": "", "pies": "", "manos": "", "espalda": ""}
const WEAR_SLOTS := ["cabeza", "torso", "piernas", "pies", "manos", "espalda"]
const WEAR_NAMES := {"cabeza": "Cabeza", "torso": "Torso", "piernas": "Piernas", "pies": "Pies", "manos": "Manos", "espalda": "Espalda"}
var worn: Dictionary = {}      # ranura -> objeto puesto ({"id","qty","dur"}) o null
var created := false           # ya se ha creado el personaje (primer arranque)
var player_name := "Superviviente"
var stamina := 100.0           # aguante para correr
var level := 1                 # nivel del superviviente (1-100)
var xp := 0                    # experiencia dentro del nivel actual
var visited: Dictionary = {}   # zonas ya visitadas (dan XP la primera vez)
var visit_base := ""             # cooperativo: uid del dueño del refugio que visitas ("" = el tuyo)
var visit_pos = null              # dónde apareces en ese refugio ([x, z]; null = la entrada)
var prison: Dictionary = {}       # Motín en el Penal: {day, runs, best}
var downable := false             # en el motín: con 0 de vida se queda caído en vez de morir
var downed := false
var dev_prison_solo := false      # DESARROLLO: probar el motín sin sala
var remote_apply := false         # aplicando una obra que ha hecho (y pagado) otro de la sala: gratis y sin devolver nada
var map_pieces := 1             # trozos del mapa cosidos (1 al empezar, 2 y 3 se encuentran)
var map_marks: Array = []       # marcas propias en el mapa en papel: [[x, y], ...] (0-1 del mapa entero)
var map_news := 0               # trozo recién cosido que aún no se ha explicado al abrir el mapa (0 = nada)
var travel_energy := 100.0      # energía de viaje rápido al guardar
var travel_energy_t := 0.0      # hora (unix) de ese valor: se recarga con el tiempo real
var route_from := ""            # andando por un camino: de qué zona saliste
var trust: Dictionary = {}       # confianza con cada poblado (0-100): {"atalaya": 12}
var events: Dictionary = {}      # encuentros (data/events.json): {id: {"done": bool, "wait": entradas que faltan}}
var horse: Dictionary = {}       # tu caballo de La Atalaya (vacío si no tienes): ver horse_* más abajo
var cleared: Dictionary = {}     # zonas limpiadas para siempre: {"centinela": true} (abre el recinto de los supervivientes)
var missions: Dictionary = {}    # misiones: {id: {"state": "active"|"done", "t": unix de cuando se acabó}}
var route_loot: Dictionary = {}  # muebles registrados en los caminos: clave -> {"t": unix, "items": [...]}
var dead_until: Dictionary = {}  # mapa -> {criatura: hora (unix) en que vuelve} (grupos con "respawn")
var train_ready: Dictionary = {} # ejercicio -> hora (unix) en que se puede volver a entrenar
var testing := false           # los tests no muestran la pantalla de creación
var dog: Dictionary = {}         # tu perro: {"name", "coat", "health", "stay", "down", "dug": {zona: unix}} (vacío si no tienes)
var raid: Dictionary = {}        # asaltos al refugio: {"next": unix del próximo, "count": cuántos, "won": rechazados}
var scenes_seen: Dictionary = {}  # escenas ya vistas (data/escenas.json): {id: true}
var cine := false                 # hay una escena en marcha: criaturas quietas, sin controles
var pending_scene := ""           # escena para cuando acabe de cargar la zona (faro encendido…)
var repairs: Dictionary = {}     # cosas que se arreglan por fases ("repairs" en maps.json: faro, barco): {clave: fases hechas}
var rail: Dictionary = {}        # tren de la Estación: {"stage": fases reparadas, "fuel": combustible en el depósito, "at": zona donde está}
var rad := 0.0                   # radiación acumulada (0-100): la Central Nuclear
var test_events := false
var test_away := false
var test_scenes := false      # tests: dejar que salgan las escenas        # tests: enseñar el resumen al volver
var dev_dog_next := false        # Ajustes > DESARROLLO: perro herido en el próximo camino
var dev_caravan_next := false    # Ajustes > DESARROLLO: la caravana en el próximo camino
var caravan_told := -1           # día (unix/86400) en que ya se avisó de dónde está la caravana       # en los tests, los encuentros (supervivientes en apuros) solo salen si se pide
var pending_drop: Array = []
var invulnerable := 0.0         # segundos sin recibir golpes (esquivando)
var forced_hour := -1.0        # >= 0: hora fija (tests y capturas)
var forced_weather := ""       # pruebas: "" según el reloj, "normal", "ola_frio", "ola_calor"
var forced_storm := -1         # -1 según el reloj, 0 no, 1 tormenta (solo si llueve)
var cold := 0.0                # grados de frío que pasas (lo pone world cada segundo; 0 = a gusto)
var heat := 0.0                # grados de calor de más
var forced_rain := -1          # -1 según el reloj, 0 seco, 1 lloviendo   # objetos de partidas antiguas que ya no caben (se dejan en una bolsa)

var _food_timer := 0.0
var _water_timer := 0.0


## Confianza con un poblado (sube al comerciar; abre mejor género).
# ------------------------------------------------------------------ misiones
# Las dan los vecinos de los poblados (Npc con "missions"). fetch: el objeto aparece en el sitio
# indicado mientras la misión está activa; bring: se entregan cosas de la mochila. Ver docs/misiones.md.

## available | locked | active | ready | cooldown | done
func mission_state(id: String) -> String:
	var m: Dictionary = DB.missions.get(id, {})
	if m.is_empty():
		return "done"
	var st: Dictionary = missions.get(id, {})
	match str(st.get("state", "")):
		"active":
			return "ready" if mission_complete(id) else "active"
		"done":
			var rep_s := float(m.get("repeat", 0))
			if rep_s <= 0.0:
				return "done"
			if now() - float(st.get("t", 0.0)) < rep_s:
				return "cooldown"
	if trust_of(str(m.get("town", ""))) < int(m.get("min_trust", 0)):
		return "locked"
	if map_pieces < int(m.get("piece", 0)):   # el sitio está en un trozo de mapa que aún no tienes
		return "locked"
	for prev in m.get("after", []):   # misiones que hay que haber hecho antes
		if str(missions.get(str(prev), {}).get("state", "")) != "done":
			return "locked"
	var nt: Dictionary = m.get("needs_trust", {})   # confianza con varios pueblos (el asalto conjunto)
	for t in nt:
		if trust_of(str(t)) < int(nt[t]):
			return "locked"
	if m.has("after_n"):   # haber hecho al menos n de una lista
		var an: Dictionary = m["after_n"]
		var done_n := 0
		for prev in an.get("of", []):
			done_n += 1 if str(missions.get(str(prev), {}).get("state", "")) == "done" else 0
		if done_n < int(an.get("n", 1)):
			return "locked"
	var nd: Dictionary = m.get("needs", {})   # haber pisado una zona, tener perro…
	if nd.has("visited") and not visited.has(str(nd["visited"])):
		return "locked"
	if nd.get("dog", false) and not has_dog():
		return "locked"
	if m.get("hidden", false):         # solo se activa desde un encuentro (no la ofrece nadie)
		return "locked"
	return "available"


## ¿Está hecho lo que pide? (traer cosas, limpiar una zona o rescatar a alguien)
func mission_complete(id: String) -> bool:
	var m: Dictionary = DB.missions.get(id, {})
	var st: Dictionary = missions.get(id, {})
	match str(m.get("type", "")):
		"clear":
			return int(st.get("kills", 0)) >= int(m.get("kill", 1))
		"rescue":   # salvarle; si hay que llevarle a casa ("bring_home"), además llegar con él (o dejarle ir)
			if not bool(st.get("rescued", false)):
				return false
			return not m.get("bring_home", false) or bool(st.get("arrived", false)) or str(st.get("choice", "")) == "free"
		"defend":   # asedio: resistir hasta acabar con todos
			return bool(st.get("won", false))
		"explore":  # llegar al sitio y salir vivo de la emboscada
			return bool(st.get("explored", false))
		"escort":   # llegar a `place.map` con la persona a la que escoltas viva
			return bool(st.get("arrived", false))
		"event":    # aviso de un encuentro (gritos en la arboleda): se cumple al salvarles
			return bool(events.get(str(m.get("event", "")), {}).get("done", false))
		"visit":    # misión en solitario: llegar a una zona
			return visited.has(str(m.get("place", {}).get("map", "")))
		"pieces":   # misión en solitario: reunir trozos de mapa
			return map_pieces >= int(m.get("pieces", 2))
		"repair":   # arreglar algo por fases (el faro, el barco)
			return repair_done(str(m.get("repair", "")))
		"choice":   # se resuelve al hablar con quien la da (elegir bien)
			return true
	return mission_has_items(id)


## Un enemigo menos en `map_id`: cuenta para las misiones de limpiar esa zona (o ese camino). Con "kill_kind"
## solo cuentan los de ese tipo (jabalíes, el jefe de los Chatarreros); sin "place" valen en cualquier sitio.
func mission_kill(map_id: String, kind := "") -> void:
	if Coop.is_guest() and Coop.host_uid != "":   # invitado: las bajas cuentan para las misiones del anfitrión
		Coop.send_req(Coop.host_uid, {"t": "kill", "map": map_id, "kind": kind})
	for id in active_missions():
		var m: Dictionary = DB.missions[id]
		if str(m.get("type", "")) != "clear":
			continue
		if m.has("kill_kind") and str(m["kill_kind"]) != kind:
			continue
		var place: Dictionary = m.get("place", {})
		if not place.is_empty() and str(place.get("map", place.get("route", ""))) != map_id:
			continue
		var st: Dictionary = missions[id]
		st["kills"] = int(st.get("kills", 0)) + 1
		if int(st["kills"]) == int(m.get("kill", 1)):
			message.emit("%s: ¡hecho! Vuelve a contarlo" % str(m.get("title", id)))
			inventory_changed.emit()


## Escoltas de una misión: los que siguen vivos.
func mission_guards(id: String) -> Array:
	var out: Array = []
	for g in missions.get(id, {}).get("guards", []):
		if not bool(g.get("dead", false)):
			out.append(g)
	return out


func guard_died(id: String, gid: String) -> void:
	var who := "un escolta"
	var vip := false
	for g in missions.get(id, {}).get("guards", []):
		if str(g.get("id", "")) == gid:
			g["dead"] = true
			who = str(g.get("name", who))
			vip = bool(g.get("vip", false))
	if vip:   # era a quien escoltabas: la misión fracasa (se puede volver a pedir)
		fail_mission(id, "%s ha muerto" % who)
		return
	message.emit("Ha caído %s: ganarás menos confianza" % who)


## La misión sale mal (muere a quien escoltabas): se borra y se puede volver a aceptar.
func fail_mission(id: String, why: String) -> void:
	missions.erase(id)
	message.emit("%s. Misión fracasada: %s" % [why, str(DB.missions.get(id, {}).get("title", id))])
	SFX.play("error", -4.0)
	inventory_changed.emit()


## Confianza que da al entregarla: menos por cada escolta muerto.
func mission_trust(id: String) -> int:
	var m: Dictionary = DB.missions.get(id, {})
	var st: Dictionary = missions.get(id, {})
	var dead := 0
	for g in st.get("guards", []):
		if bool(g.get("dead", false)) and not bool(g.get("vip", false)):
			dead += 1
	var base := float(m.get("trust_free", m.get("trust", 0))) if str(st.get("choice", "")) == "free" else float(m.get("trust", 0))
	var loss := float(m.get("lose_per_guard", 0.35)) * dead + float(m.get("lose_per_defender", 0.08)) * int(st.get("lost", 0))
	return int(round(base * maxf(0.2, 1.0 - loss)))


func mission_needs(id: String) -> Dictionary:
	var m: Dictionary = DB.missions.get(id, {})
	if str(m.get("type", "")) in ["clear", "rescue", "defend", "explore", "escort", "event", "repair", "choice", "visit", "pieces"]:
		return {}
	if str(m.get("type", "")) == "fetch":
		return {str(m["item"]): 1}
	return m.get("items", {})


func mission_has_items(id: String) -> bool:
	return has_cost(mission_needs(id))


func accept_mission(id: String) -> bool:
	if mission_state(id) != "available":
		return false
	if Coop.is_guest():
		message.emit("En la sala, las misiones las acepta y entrega el anfitrión")
		return false
	start_mission(id)
	return true


## La pone en marcha (también desde un encuentro, aunque nadie la ofrezca): con sus escoltas si lleva.
func start_mission(id: String) -> void:
	var st := {"state": "active", "t0": now()}
	var gs: Array = []
	for g in DB.missions[id].get("guards", []):
		var cp: Dictionary = (g as Dictionary).duplicate()
		cp["dead"] = false
		gs.append(cp)
	if not gs.is_empty():
		st["guards"] = gs
	missions[id] = st
	message.emit("Misión: %s" % str(DB.missions[id].get("title", id)))
	inventory_changed.emit()   # el mundo pone el objeto en su sitio y se guarda la partida


## Entrega: quita lo pedido, da la recompensa (lo que no quepa va al suelo) y la confianza.
func deliver_mission(id: String) -> bool:
	if mission_state(id) != "ready":
		return false
	if Coop.is_guest():
		message.emit("En la sala, las misiones las entrega el anfitrión (tú también cobras)")
		return false
	var m: Dictionary = DB.missions[id]
	pay(mission_needs(id))
	var free := str(missions.get(id, {}).get("choice", "")) == "free"
	var reward: Dictionary = m.get("reward_free", {}) if free else m.get("reward", {})
	for k in reward:
		if str(k) == "creditos":   # moneda exclusiva: no va a la mochila
			add_credits(int(reward[k]))
			continue
		if str(k).begins_with("perro_"):   # habilidad de tu perro (entrenamiento)
			dog_learn(str(k).trim_prefix("perro_"))
			continue
		var left := add_item(str(k), int(reward[k]))
		if left > 0:
			pending_drop.append(make_item(str(k), left))
	var tr := mission_trust(id)
	add_trust(str(m.get("town", "")), tr)
	if tr < int(m.get("trust", 0)) and not free:
		message.emit("Por los caídos ganas menos confianza (+%d de %d)" % [tr, int(m.get("trust", 0))])
	var other: Dictionary = m.get("trust_other_free" if free else "trust_other", {})
	for t in other:   # confianza con otro pueblo (dejar ir al preso: La Atalaya se entera)
		add_trust(str(t), int(other[t]))
	missions[id] = {"state": "done", "t": now()}
	for k in m.get("sets", []):   # consecuencias que se quedan (el chivato detenido)
		cleared[str(k)] = true
	if free:
		missions[id]["choice"] = "free"   # el preso que dejaste ir no vuelve a su celda
	add_xp(int(DB.xp_value("mission", 40)))
	message.emit("Misión cumplida: %s" % str(m.get("title", id)))
	mission_done.emit(id)
	Coop.mission_done(id)
	SFX.play("nivel", -6.0)
	inventory_changed.emit()
	return true


## Pone o quita una marca en el mapa (si hay una a menos de `near` se quita). Máximo 6: la más vieja se borra.
func toggle_map_mark(p: Vector2, near := 0.025) -> bool:
	for i in map_marks.size():
		var m: Array = map_marks[i]
		if Vector2(float(m[0]), float(m[1])).distance_to(p) < near:
			map_marks.remove_at(i)
			return false
	map_marks.append([snappedf(p.x, 0.001), snappedf(p.y, 0.001)])
	while map_marks.size() > int(DB.bal("map_marks_max", 6)):
		map_marks.remove_at(0)
	return true


## Línea corta de una misión activa para la lista de objetivos del HUD.
func objective_line(id: String) -> String:
	var m: Dictionary = DB.missions.get(id, {})
	var t := str(m.get("title", id))
	var left := mission_time_left(id)
	if left >= 0.0 and mission_state(id) == "active":
		t += " · quedan %d:%02d" % [int(left) / 60, int(left) % 60]
	if mission_state(id) == "ready":
		return t + ": ¡hecha! Vuelve a entregarla" if not bool(m.get("auto", false)) else t + ": ¡hecha!"
	match str(m.get("type", "")):
		"clear":
			return "%s: %d/%d" % [t, int(missions.get(id, {}).get("kills", 0)), int(m.get("kill", 1))]
		"bring":
			var have := 0
			var need := 0
			for k in m.get("items", {}):
				need += int(m["items"][k])
				have += mini(count(str(k)), int(m["items"][k]))
			return "%s: %d/%d" % [t, have, need]
	return t + ((" · " + str(m["where"])) if m.has("where") else "")


## Segundos que quedan de una misión con "time_limit" (-1 si no tiene o no está en marcha; 0 si se acabó).
func mission_time_left(id: String) -> float:
	var m: Dictionary = DB.missions.get(id, {})
	var st: Dictionary = missions.get(id, {})
	if not m.has("time_limit") or str(st.get("state", "")) != "active":
		return -1.0
	return maxf(float(m["time_limit"]) - (now() - float(st.get("t0", now()))), 0.0)


## Misión de elegir: `k` es la opción elegida. Bien: se entrega. Mal: pierdes confianza y se puede volver a intentar.
func mission_choose(id: String, k: int) -> bool:
	var m: Dictionary = DB.missions.get(id, {})
	var opts: Array = m.get("options", [])
	if k < 0 or k >= opts.size() or mission_state(id) != "ready":
		return false
	if bool(opts[k].get("right", false)):
		return deliver_mission(id)
	add_trust(str(m.get("town", "")), int(m.get("wrong_trust", -5)))
	fail_mission(id, "Te has equivocado")
	return false


# ---------------------------------------------------- reparaciones por fases (faro y barco del puerto)

## Datos de una reparación ("repairs" de cualquier zona de maps.json).
func repair_cfg(key: String) -> Dictionary:
	for z in DB.maps:
		var rp: Dictionary = DB.maps[z].get("repairs", {})
		if rp.has(key):
			return rp[key]
	return {}


func repair_stage(key: String) -> int:
	return int(repairs.get(key, 0))


func repair_done(key: String) -> bool:
	var c := repair_cfg(key)
	return not c.is_empty() and repair_stage(key) >= (c.get("stages", []) as Array).size()


## Entrega lo de la fase siguiente. "" si ha ido bien; si no, el motivo.
func repair_do(key: String) -> String:
	var c := repair_cfg(key)
	if c.is_empty():
		return "No hay nada que arreglar"
	if c.has("needs") and not repair_done(str(c["needs"])):
		return "Primero hay que arreglar %s" % str(repair_cfg(str(c["needs"])).get("name", c["needs"])).to_lower()
	if repair_done(key):
		return "%s ya está arreglado" % str(c.get("name", key))
	var sd: Dictionary = c["stages"][repair_stage(key)]
	var cost: Dictionary = sd.get("cost", {})
	if not build_has(cost):
		return "Te falta: %s" % missing_text(cost)
	build_pay(cost)
	repairs[key] = repair_stage(key) + 1
	add_xp(int(sd.get("xp", 50)))
	stat_add("repairs", 1)
	inventory_changed.emit()
	return ""


## Misiones en solitario ("solo": true, sin nadie que las dé): se aceptan solas en cuanto se puede y se
## cumplen solas al terminar. Se mira al cambiar de zona, al conseguir un trozo y cada poco desde world.
func solo_tick() -> void:
	for id in active_missions():   # misiones con tiempo límite: si se acaba, fracasa
		if mission_time_left(id) == 0.0 and mission_state(id) == "active":
			fail_mission(id, "Se acabó el tiempo")
	for id in DB.missions:
		var m: Dictionary = DB.missions[id]
		if not bool(m.get("solo", false)):
			continue
		var st := mission_state(str(id))
		if st == "available":
			start_mission(str(id))
			st = mission_state(str(id))
		if st == "ready":
			deliver_mission(str(id))


# ------------------------------------------------------------ búnker: abierto 24 h y rejugable

const BUNKER_KEY := "bunker|ciclo"
const BUNKER_PREFIX := "bunker_"


## Segundos que dura una incursión al búnker desde que se abre la primera puerta.
func bunker_span() -> float:
	return float(DB.bal("bunker_open_seconds", 86400))


## Segundos que quedan de la incursión abierta (0 si no hay ninguna).
func bunker_left() -> float:
	if not cleared.has(BUNKER_KEY):
		return 0.0
	return maxf(0.0, float(cleared[BUNKER_KEY]) + bunker_span() - now())


## Al abrir una puerta del búnker: empieza la incursión (si no había) y todo queda abierto hasta que acabe.
func bunker_start() -> void:
	if bunker_left() <= 0.0:
		cleared[BUNKER_KEY] = now()


## Acabada la incursión (y con el jugador fuera), el búnker se cierra y se repone entero: puertas, tarjetas,
## guardianes, cajas, taquillas y la cámara acorazada. Devuelve true si se ha repuesto.
func bunker_tick() -> bool:
	if not cleared.has(BUNKER_KEY) or bunker_left() > 0.0 or current_map.begins_with(BUNKER_PREFIX):
		return false
	bunker_reset()
	message.emit("El búnker se ha cerrado y se ha repuesto: puedes volver a bajar")
	return true


func bunker_reset() -> void:
	cleared.erase(BUNKER_KEY)
	for k in cleared.keys():
		if str(k).begins_with(BUNKER_PREFIX):
			cleared.erase(k)
	for k in dead_until.keys():
		if str(k).begins_with(BUNKER_PREFIX):
			dead_until.erase(k)
	for k in route_loot.keys():
		if str(k).begins_with(BUNKER_PREFIX):
			route_loot.erase(k)
	trace("búnker repuesto")


## «abierto: quedan 13 h 20 min» / «cerrado» (para la escotilla).
func bunker_status() -> String:
	var left := bunker_left()
	if left <= 0.0:
		return ""
	var h := int(left / 3600.0)
	var m := int(fmod(left, 3600.0) / 60.0)
	return "abierto: quedan %d h %02d min" % [h, m] if h > 0 else "abierto: quedan %d min" % maxi(1, m)


# ------------------------------------------------------------ logros

signal achievement(id: String, tier: int)


func stat_add(key: String, n := 1) -> void:
	stats[key] = stats.get(key, 0) + n


## Valor actual de un contador de logro ("stat" en achievements.json).
func ach_value(stat: String) -> float:
	if stat.begins_with("mission:"):
		return 1.0 if str(missions.get(stat.substr(8), {}).get("state", "")) == "done" else 0.0
	match stat:
		"map_pieces":
			return map_pieces
		"zones_visited":
			var n := 0
			for z in DB.world_map:
				n += 1 if visited.has(z) and not str(z).begins_with("_") else 0
			return n
		"raids_won":
			return int(raid.get("won", 0))
		"trust_max":
			return maxf(trust_of("atalaya"), trust_of("villamuralla"))
		"trust_min":
			return minf(trust_of("atalaya"), trust_of("villamuralla"))
		"blueprints":
			return blueprints.size()
		"friends":
			return friends
		"bosses", "secrets", "days", "penal_bosses":
			return (stats.get(stat, {}) as Dictionary).size() if stats.get(stat) is Dictionary else 0.0
	return float(stats.get(stat, 0))


## "n" de una medalla ("all" = todos los que hay de esa cosa).
func ach_need(t: Dictionary) -> float:
	if str(t["n"]) != "all":
		return float(t["n"])
	match str(t["stat"]):
		"zones_visited":
			var n := 0
			for z in DB.world_map:
				n += 0 if str(z).begins_with("_") else 1
			return n
		"bosses":
			return (DB.achievements.get("bosses", []) as Array).size()
		"secrets":
			return (DB.achievements.get("secrets", {}) as Dictionary).size()
		"blueprints":
			var ids := {}
			for r in DB.recipes:
				if r.has("blueprint"):
					ids[r["blueprint"]] = true
			return ids.size()
	return 1.0


## Marca algo único (jefe abatido, secreto, día jugado) en un contador tipo conjunto.
func stat_mark(key: String, what: String) -> void:
	if not stats.get(key) is Dictionary:
		stats[key] = {}
	stats[key][what] = true


## Mira los logros y da las medallas nuevas: plata 1 crédito, oro 5 (y "per_unit" por cada amigo nuevo).
## Medallas conseguidas en total (bronce, plata y oro cuentan una cada una).
func medal_count() -> int:
	var n := 0
	for k in ach:
		n += int(ach[k])
	return n


## Títulos que puedes llevar: uno por cada logro con oro. [{id, name}]
func titles_unlocked() -> Array:
	var out: Array = []
	var list: Dictionary = DB.achievements.get("list", {})
	for k in list:
		if int(ach.get(k, 0)) >= 3:
			out.append({"id": k, "name": str(list[k].get("title", list[k].get("name", k)))})
	return out


func title_name(id := title_id) -> String:
	var a: Dictionary = DB.achievements.get("list", {}).get(id, {})
	return str(a.get("title", "")) if not a.is_empty() and int(ach.get(id, 0)) >= 3 else ""


## Marcos del retrato que tienes según las medallas. [{id, name, medals, color}]
func frames_unlocked() -> Array:
	var out: Array = []
	for f in DB.achievements.get("frames", []):
		if f.has("ach"):   # marco de un logro concreto (barrotes: las 12 oleadas del motín)
			if int(ach.get(str(f["ach"]), 0)) >= int(f.get("tier", 3)):
				out.append(f)
		elif medal_count() >= int(f.get("medals", 0)):
			out.append(f)
	return out


## Color de un marco (el elegido si lo tienes; si no, madera).
func frame_color(id := frame_id) -> Color:
	for f in DB.achievements.get("frames", []):
		if str(f["id"]) == id:
			return Color(str(f.get("color", "8a5a32")))
	return Color("8a5a32")


func frame_ok(id: String) -> bool:
	for f in frames_unlocked():
		if str(f["id"]) == id:
			return true
	return false


func ach_check() -> void:
	stat_mark("days", Time.get_date_string_from_system())
	var list: Dictionary = DB.achievements.get("list", {})
	var tc: Array = DB.achievements.get("tier_credits", [0, 1, 5])
	for id in list:
		var a: Dictionary = list[id]
		var got := int(ach.get(id, 0))
		var tiers: Array = a["tiers"]
		while got < tiers.size() and ach_value(str(tiers[got]["stat"])) >= ach_need(tiers[got]):
			got += 1
			ach[id] = got
			var cr: int = int((a.get("credits", tc) as Array)[got - 1])
			message.emit("Logro: %s (%s)%s" % [str(a["name"]), ["bronce", "plata", "oro"][got - 1], (" +%d créditos" % cr) if cr > 0 else ""])
			if cr > 0:
				credits += cr
			achievement.emit(str(id), got)
			SFX.play("nivel", -4.0)
		if a.has("per_unit"):   # amigos: créditos por cada uno validado
			var paid := int(stats.get("paid_" + str(id), 0))
			var have := int(ach_value(str(tiers[0]["stat"])))
			if have > paid:
				var c2 := (have - paid) * int(a["per_unit"])
				credits += c2
				stats["paid_" + str(id)] = have
				message.emit("¡%d amigo%s validado%s! +%d créditos" % [have - paid, "" if have - paid == 1 else "s", "" if have - paid == 1 else "s", c2])


func add_credits(n: int) -> void:
	credits += n
	message.emit("+%d crédito%s (tienes %d)" % [n, "" if n == 1 else "s", credits])
	stats_changed.emit()


## Planos: la receta pide uno aprendido (en las pruebas, todos aprendidos salvo con test_blueprints).
var test_blueprints := false


## Prendas teñidas que llevas puestas (ropa de preso, antidisturbios): {modelo: color}.
func outfit_tints() -> Dictionary:
	var out := {}
	for k in worn:
		var it = worn[k]
		if it != null:
			var d := DB.item(str(it["id"]))
			if d.has("tint"):
				out[str(d.get("model", it["id"]))] = Color(str(d["tint"]))
	return out


func has_blueprint(id: String) -> bool:
	if id == "" or current_map == "penal":   # el banco de armas del penal deja hacer de todo durante el motín
		return true
	if testing and not test_blueprints:
		return true
	if bool(SFX.settings.get("dev_free_build", false)):   # DESARROLLO: desbloquear todo (sin planos)
		return true
	return blueprints.has(id)


func recipe_blueprint(r: Dictionary) -> String:
	var b := str(r.get("blueprint", ""))
	return "" if has_blueprint(b) else b


## Leer un plano: lo aprendes para siempre y el papel se gasta.
func learn_blueprint(i: int) -> String:
	var s = slots[i]
	if s == null:
		return ""
	var id := str(s["id"])
	if blueprints.has(id):
		return "Ya te sabes este plano"
	blueprints[id] = true
	s["qty"] = int(s["qty"]) - 1
	if int(s["qty"]) <= 0:
		slots[i] = null
	var names: Array = []
	for r in DB.recipes:
		if str(r.get("blueprint", "")) == id:
			names.append(DB.item_name(str(r["result"])).to_lower())
	message.emit("Plano aprendido: ya puedes fabricar %s" % ", ".join(names))
	SFX.play("nivel", -6.0)
	inventory_changed.emit()
	return ""


func active_missions() -> Array:
	var out: Array = []
	for id in missions:
		if str(missions[id].get("state", "")) == "active" and DB.missions.has(id):
			out.append(id)
	return out


func trust_of(town: String) -> int:
	return int(trust.get(town, 0))


func add_trust(town: String, n: int) -> void:
	var before := trust_of(town)
	trust[town] = clampi(before + n, 0, int(DB.bal("trust_max", 100)))
	if trust_of(town) / 10 > before / 10:
		message.emit("La confianza de %s sube a %d" % [str(DB.world_map.get(town, {}).get("name", town)), trust_of(town)])


## Apunte en el registro (user://logs/godot.log; se ve en Ajustes > Registro de errores).
func trace(msg: String) -> void:
	print("[%s] %s" % [Time.get_time_string_from_system(), msg])


## Reloj real (sigue corriendo con el juego cerrado: las estaciones fabrican igual).
## Resumen al volver: segundos que ha estado cerrado el juego y desde cuándo (lo pone load_game al abrirlo).
var away := 0.0
var away_from := 0.0


## «3 h 20 min», «2 días y 4 h»…
static func span_text(sec: float) -> String:
	var m := int(sec / 60.0)
	if m < 60:
		return "%d min" % maxi(m, 1)
	var h := m / 60
	if h < 24:
		return "%d h %d min" % [h, m % 60] if m % 60 > 0 else "%d h" % h
	var d := h / 24
	return ("%d día" % d if d == 1 else "%d días" % d) + (" y %d h" % (h % 24) if h % 24 > 0 else "")


func now() -> float:
	return Time.get_unix_time_from_system() + time_offset


func _ready() -> void:
	new_game()
	RenderingServer.frame_pre_draw.connect(func(): mark(STEP_DRAW))
	RenderingServer.frame_post_draw.connect(func():
		draws += 1
		mark(STEP_FRAME))
	message.connect(func(t: String): event("aviso: " + t))
	_watchdog = Thread.new()
	_watchdog.start(_watch)
	keep_hang_log()


# ------------------------------------------------------------ vigilante de cuelgues
# Cada parte del bucle apunta en qué está (mark). Si un paso tarda mucho se apunta un «tirón» en el
# registro con su nombre, y un hilo aparte avisa si el juego lleva varios segundos sin avanzar
# (y si luego se recupera): así la captura del registro dice dónde se queda pillado el móvil.
const STEP_FRAME := 0
const STEP_DRAW := 1
const STEP_TICK := 2
const STEP_TARGET := 3
const STEP_NIGHT := 4
const STEP_SAVE := 5
const STEP_CAMERA := 6
const STEP_PLAYER := 7
const STEP_PHYSICS := 8
const STEP_UI := 9
const STEP_INVENTORY := 10
const STEP_ZONE := 11
const STEP_MINIMAP := 12
const STEP_CREATURES := 13
const STEP_RECIPES := 14
const STEP_NAMES := ["física y scripts", "dibujar la pantalla", "reloj, hambre y sed", "buscar con qué interactuar",
	"día y noche", "guardar la partida", "cámara", "jugador", "física (criaturas y choques)", "interfaz",
	"interfaz: mochila y ventanas", "cambio de zona", "minimapa", "criaturas", "ventana de recetas"]

var step := STEP_FRAME
var last_hitch := ""        # último tirón apuntado (lo miran los tests)
var hangs := 0              # veces que el vigilante ha visto el juego parado
var _step_t := 0
var _watchdog: Thread
var _watch_run := true
var _away := false          # app en segundo plano: no avanza y no es un cuelgue
var hitch_ms := 700         # a partir de cuánto se apunta un tirón
var loading := false        # montando una zona (world._ready / cambio de zona)
var zone_change := false    # se viene de otra zona: la nueva sigue con la pantalla de carga y prepara los efectos


func mark(code: int) -> void:
	var t := Time.get_ticks_usec()
	if loading:   # cargar una zona tarda lo suyo: no es un tirón (ya lo dice «zona … lista en N ms»)
		step = STEP_ZONE
		_step_t = t
		return
	var took := (t - _step_t) / 1000
	if _step_t > 0 and took >= hitch_ms and not _away:
		last_hitch = "tirón de %d ms en: %s" % [took, STEP_NAMES[step]]
		trace(last_hitch)
	step = code
	_step_t = t


## Godot solo guarda unas pocas partidas en el registro y al abrir el juego dos veces la que se
## quedó pillada deja de salir. Si una partida anterior apuntó un cuelgue o un tirón, se copia aparte
## (user://logs/cuelgue.txt) y se queda ahí hasta que haya otro más nuevo.
const HANG_LOG := "user://logs/cuelgue.txt"

func keep_hang_log() -> String:
	var dir := "user://logs"
	if not DirAccess.dir_exists_absolute(dir):
		return ""
	var files: Array = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".log") and f != "godot.log":
			files.append(f)
	files.sort()
	var saved := ""
	if FileAccess.file_exists(HANG_LOG):
		saved = FileAccess.get_file_as_string(HANG_LOG).get_slice("\n", 0).trim_prefix("# ")
	for i in range(files.size() - 1, -1, -1):
		var f: String = files[i]
		if f <= saved:
			break
		var txt := FileAccess.get_file_as_string("%s/%s" % [dir, f])
		if txt.contains("CUELGUE") or txt.contains("tirón de"):
			var out := FileAccess.open(HANG_LOG, FileAccess.WRITE)
			if out:
				out.store_string("# %s\n%s" % [f, txt])
				out.close()
			return f
	return ""


## Suavizado de bordes (MSAA): en el móvil con OpenGL (Compatibility) se apaga siempre. En el Adreno 735 del
## usuario dejaba la imagen congelada aunque el juego siguiera; con la calidad BAJO (sin MSAA) dejó de pasar.
func msaa(want: int, mobile_gl := -1) -> int:
	var m := (OS.has_feature("mobile") and RenderingServer.get_current_rendering_method() == "gl_compatibility") if mobile_gl < 0 else mobile_gl == 1
	return Viewport.MSAA_DISABLED if m else want


## Ajustes > Desarrollo > «Desbloquear todo: sin materiales ni planos»: construir, colocar, obras, mejoras y fabricar
## (a mano y en los bancos) no gastan nada, para probar. Los niveles se respetan; comerciar y el fuego no cambian.
func free_build() -> bool:
	return remote_apply or bool(SFX.settings.get("dev_free_build", false))


func build_has(cost: Dictionary) -> bool:
	return free_build() or has_cost(cost)


func build_pay(cost: Dictionary) -> bool:
	return free_build() or pay(cost)


func loaded() -> void:
	loading = false
	step = STEP_FRAME
	_step_t = Time.get_ticks_usec()


## Últimas cosas que han pasado (avisos, ventanas, acciones, lluvia…). Si el vigilante ve algo raro
## las vuelca en el registro para saber qué se estaba haciendo justo antes.
var _events := PackedStringArray()
var _ev_lock := Mutex.new()
var draws := 0     # fotogramas dibujados (frame_post_draw)
var ticks := 0     # vueltas de la lógica del mundo (world._process)


func event(text: String) -> void:
	_ev_lock.lock()
	_events.append("[%s] %s" % [Time.get_time_string_from_system(), text])
	if _events.size() > 25:
		_events.remove_at(0)
	_ev_lock.unlock()


func _dump_events() -> void:
	_ev_lock.lock()
	var copy := _events.duplicate()
	_ev_lock.unlock()
	print("   lo último que pasó:")
	for e in copy:
		print("     " + e)


func _watch() -> void:
	print("[%s] vigilante en marcha" % Time.get_time_string_from_system())
	var last_f := Engine.get_process_frames()
	var last_d := draws
	var last_t := ticks
	var still_f := 0
	var still_d := 0
	var still_t := 0
	var bad := ""
	while _watch_run:
		OS.delay_msec(250)
		var f := Engine.get_process_frames()
		var d := draws
		var t := ticks
		still_f = 0 if f != last_f else still_f + 1
		still_d = 0 if d != last_d or d == 0 else still_d + 1   # sin pantalla (tests) no cuenta
		still_t = 0 if t != last_t or loading or t == 0 else still_t + 1
		last_f = f
		last_d = d
		last_t = t
		var now_bad := ""
		var secs := 0.0
		if still_f >= 16:
			now_bad = "CUELGUE: el juego no avanza (parado en: %s)" % STEP_NAMES[step]
			secs = still_f * 0.25
		elif still_d >= 12:
			now_bad = "PANTALLA CONGELADA: el juego sigue pero no se dibuja (último paso: %s)" % STEP_NAMES[step]
			secs = still_d * 0.25
		elif still_t >= 12:
			now_bad = "LÓGICA PARADA: se dibuja pero el mundo no avanza (último paso: %s)" % STEP_NAMES[step]
			secs = still_t * 0.25
		if now_bad != "" and bad == "":
			hangs += 1
			print("[%s] %s%s" % [Time.get_time_string_from_system(), now_bad, " · app en segundo plano" if _away else ""])
			_dump_events()
		elif now_bad == "" and bad != "":
			print("[%s] vuelve a ir bien" % Time.get_time_string_from_system())
		bad = now_bad
		if secs > 0.0 and int(secs * 4) % 40 == 0:   # cada 10 s sigue apuntando que sigue mal
			print("[%s]   sigue igual tras %.0f s" % [Time.get_time_string_from_system(), secs])


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_away = true
		event("la app pierde el foco" if what == NOTIFICATION_APPLICATION_FOCUS_OUT else "la app pasa a segundo plano")
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		_away = false
		_step_t = 0
		event("la app vuelve")
	elif what == NOTIFICATION_PREDELETE or what == NOTIFICATION_EXIT_TREE:
		_watch_run = false
		if _watchdog and _watchdog.is_started():
			_watchdog.wait_to_finish()


func new_game() -> void:
	current_map = "refugio"
	maps_state = {}
	look = {"sex": "m", "skin": 1, "hair": 1, "hair_color": 1, "eyes": 0, "eye_color": 0, "nose": 0, "mouth": 1}
	physique = {"fuerza": 0.0, "resistencia": 0.0}
	outfit = {"cabeza": "", "torso": "", "piernas": "", "pies": "", "manos": "", "espalda": ""}
	worn = {}
	for k in WEAR_SLOTS:
		worn[k] = null
	created = false
	player_name = "Superviviente"
	train_ready = {}
	slots.clear()
	slots.resize(int(DB.bal("inventory_slots", 20)))
	hand = null
	# En los tests todo está desbloqueado salvo que el test fije el nivel
	level = DB.max_level() if testing else 1
	xp = 0
	visited = {"refugio": true}
	map_pieces = 3 if testing else 1
	map_news = 0
	map_marks = []
	travel_energy = float(DB.bal("travel_energy_max", 100))
	travel_energy_t = now()
	route_from = ""
	dead_until = {}
	route_loot = {}
	trust = {}
	missions = {}
	cleared = {}
	horse = {}
	events = {}
	raid = {}
	rail = {}
	rad = 0.0
	dog = {}
	reset_stats()
	inventory_changed.emit()


func reset_stats() -> void:
	health = max_health()
	food = float(DB.bal("max_food", 100))
	water = float(DB.bal("max_water", 100))
	dead = false
	poison = 0.0
	buffs = {}
	skill_ranks = {}
	credits = 0
	blueprints = {}
	stats = {}
	ach = {}
	tutorial = {"step": 0, "done": testing and not test_tutorial, "seen": {}}
	siege = {}
	market = {}
	friends = 0
	rad = 0.0
	stamina = max_stamina()
	_food_timer = 0.0
	_water_timer = 0.0
	stats_changed.emit()


# ---------------------------------------------------------------- stats

func tick(delta: float) -> void:
	stats["play_s"] = float(stats.get("play_s", 0.0)) + delta   # tiempo jugado (encuesta de la beta)
	invulnerable = maxf(invulnerable - delta, 0.0)
	if dead:
		return
	_food_timer += delta
	_water_timer += delta
	# con frío el cuerpo gasta más comida; con calor, más agua
	var food_step := float(DB.bal("food_decay_seconds", 7.0)) / (1.0 + cold * float(DB.bal("cold_food_per_degree", 0.06)))
	var water_step := float(DB.bal("water_decay_seconds", 5.0)) / (1.0 + heat * float(DB.bal("heat_water_per_degree", 0.08)))
	var changed := false
	while _food_timer >= food_step:
		_food_timer -= food_step
		food = maxf(food - 1.0, 0.0)
		changed = true
	while _water_timer >= water_step:
		_water_timer -= water_step
		water = maxf(water - 1.0, 0.0)
		changed = true
	_spoil_timer -= delta
	if _spoil_timer <= 0.0:
		_spoil_timer = float(DB.bal("spoil_check_seconds", 2.0))
		var rotten := spoil(slots)
		if not rotten.is_empty():
			message.emit("Se ha estropeado: %s" % ", ".join(rotten).to_lower())
			inventory_changed.emit()
	if poison > 0.0:
		poison = maxf(poison - delta, 0.0)
		damage(float(DB.bal("poison_damage_per_second", 1.5)) * delta)
		if dead:
			return
	horse_tick(delta)
	rad_tick(delta)
	# helándote o con un golpe de calor fuerte pierdes vida poco a poco
	if cold > float(DB.bal("cold_harm", 8.0)):
		damage(float(DB.bal("cold_damage_per_second", 0.25)) * delta)
	if heat > float(DB.bal("heat_harm", 8.0)):
		damage(float(DB.bal("heat_damage_per_second", 0.2)) * delta)
	if dead:
		return
	if food <= 0.0 or water <= 0.0:
		damage(float(DB.bal("starving_damage_per_second", 1.0)) * delta)
	elif changed:
		stats_changed.emit()


func damage(amount: float) -> void:
	if dead or downed:
		return
	health = maxf(health - amount, 0.0)
	stats_changed.emit()
	if health <= 0.0:
		if downable:   # motín del penal: al suelo, a esperar a que te levanten
			downed = true
			went_down.emit()
			return
		dead = true
		died.emit()


func poison_for(seconds: float) -> void:
	if dead:
		return
	if poison <= 0.0:
		message.emit("¡Te han envenenado! Una venda lo cura")
	poison = maxf(poison, seconds)
	stats_changed.emit()


func heal(amount: float) -> void:
	health = minf(health + amount, max_health())
	stats_changed.emit()


func drink(amount: float) -> void:
	water = minf(water + amount, float(DB.bal("max_water", 100)))
	stats_changed.emit()


func eat(amount: float) -> void:
	food = minf(food + amount, float(DB.bal("max_food", 100)))
	stats_changed.emit()


# ------------------------------------------------------------ inventario

func make_item(id: String, qty: int = 1) -> Dictionary:
	var it := {"id": id, "qty": qty}
	var data := DB.item(id)
	if data.has("durability"):
		it["dur"] = int(data["durability"])
	if data.has("spoil"):
		it["rot"] = now() + float(data["spoil"])   # momento en que se estropea
	return it


## Al juntar comida en un montón se queda la fecha de la más vieja.
static func merge_rot(s: Dictionary, rot: float) -> void:
	if s.has("rot") and rot > 0.0:
		s["rot"] = minf(float(s["rot"]), rot)


## Añade objetos. Devuelve lo que NO cupo. rot: cuándo se estropea (comida); -1 = recién hecha.
func add_item(id: String, qty: int, dur: int = -1, rot: float = -1.0) -> int:
	var max_stack := DB.stack_size(id)
	var left := qty
	var data := DB.item(id)
	if str(data.get("type", "")) == "map_piece":
		add_map_piece(int(data.get("piece", 2)))   # no va a la mochila: se cose al mapa
		return 0
	if rot < 0.0 and data.has("spoil"):
		rot = now() + float(data["spoil"])
	if max_stack > 1:
		for s in slots:
			if left <= 0:
				break
			if s != null and s["id"] == id and int(s["qty"]) < max_stack:
				var add := mini(max_stack - int(s["qty"]), left)
				s["qty"] = int(s["qty"]) + add
				merge_rot(s, rot)
				left -= add
	for i in slots.size():
		if left <= 0:
			break
		if slots[i] == null:
			var add := mini(max_stack, left)
			var it := make_item(id, add)
			if dur >= 0 and it.has("dur"):
				it["dur"] = dur
			if rot > 0.0 and it.has("rot"):
				it["rot"] = rot
			slots[i] = it
			left -= add
	if left != qty:
		inventory_changed.emit()
	return left


const SORT_ORDER := ["weapon", "tool", "wear", "mod", "ammo", "consumable", "resource", "trap", "storage"]


## Ordena la mochila: junta los montones repetidos y pone primero armas y herramientas, luego ropa,
## munición, comida y materiales (por nombre dentro de cada grupo).
func sort_slots() -> void:
	var stacks := merge_stacks(slots)
	for i in slots.size():
		slots[i] = stacks[i] if i < stacks.size() else null
	inventory_changed.emit()


static func merge_stacks(list: Array) -> Array:
	var stacks: Array = []
	for s in list:
		if s == null:
			continue
		var id := str(s["id"])
		var mx := DB.stack_size(id)
		var left := int(s["qty"])
		if mx > 1:
			for t in stacks:
				if left <= 0:
					break
				if t["id"] == id and int(t["qty"]) < mx:
					var add := mini(mx - int(t["qty"]), left)
					t["qty"] = int(t["qty"]) + add
					GS.merge_rot(t, float(s.get("rot", -1.0)))
					left -= add
		if left > 0:
			var c: Dictionary = (s as Dictionary).duplicate(true)
			c["qty"] = left
			stacks.append(c)
	stacks.sort_custom(func(a, b):
		var ta := SORT_ORDER.find(str(DB.item(str(a["id"])).get("type", "")))
		var tb := SORT_ORDER.find(str(DB.item(str(b["id"])).get("type", "")))
		ta = ta if ta >= 0 else 99
		tb = tb if tb >= 0 else 99
		if ta != tb:
			return ta < tb
		var na := DB.item_name(str(a["id"]))
		var nb := DB.item_name(str(b["id"]))
		return na < nb if na != nb else int(a["qty"]) > int(b["qty"]))
	return stacks


## Filtros del inventario: tipos de objeto de cada pestaña.
const FILTERS := {"Todo": [], "Materiales": ["resource"], "Comida": ["consumable"], "Equipo": ["weapon", "tool", "wear", "mod", "ammo", "trap"]}


static func matches_filter(it: Variant, filter: String) -> bool:
	var types: Array = FILTERS.get(filter, [])
	if types.is_empty() or it == null:
		return true
	return str(DB.item(str(it["id"])).get("type", "")) in types


func add_stack(it: Dictionary) -> int:
	if DB.stack_size(str(it["id"])) <= 1 and (it.has("mods") or it.has("mag") or it.has("ammo") or it.has("spent") or it.has("loan")):
		# arma con accesorios o balas metidas: se guarda tal cual (add_item la dejaría como nueva)
		for i in slots.size():
			if slots[i] == null:
				slots[i] = it.duplicate(true)
				inventory_changed.emit()
				return 0
		return int(it["qty"])
	return add_item(str(it["id"]), int(it["qty"]), int(it.get("dur", -1)), float(it.get("rot", -1.0)))


# ------------------------------------------------------------ mapa y viajes

## Un trozo de mapa nuevo: se cose al tuyo y abre las zonas de esa parte.
func add_map_piece(n: int) -> void:
	if n <= map_pieces:
		return
	map_pieces = n
	map_news = n   # al abrir el mapa se explica lo que hay de nuevo
	message.emit("Has encontrado un trozo del mapa (%s): ya está cosido al tuyo" % ["", "I", "II", "III"][clampi(n, 0, 3)])
	inventory_changed.emit()


## Energía de viaje ahora (se recarga sola con el tiempo real, también con el juego cerrado).
func travel_energy_now() -> float:
	var mx := float(DB.bal("travel_energy_max", 100))
	var per_s := float(DB.bal("travel_energy_per_hour", 20)) / 3600.0
	return minf(mx, travel_energy + maxf(now() - travel_energy_t, 0.0) * per_s)


func spend_travel_energy(n: float) -> bool:
	var e := travel_energy_now()
	if e < n:
		return false
	travel_energy = e - n
	travel_energy_t = now()
	return true


## Comida caducada de una lista de casillas (mochila o cofre): se vuelve comida podrida.
## Las conservas no llevan "spoil" y no caducan. Devuelve los nombres de lo estropeado.
func spoil(arr: Array) -> PackedStringArray:
	var out := PackedStringArray()
	var t := now()
	for i in arr.size():
		var s = arr[i]
		if s != null and s.has("rot") and t >= float(s["rot"]):
			out.append(DB.item_name(str(s["id"])))
			arr[i] = {"id": "comida_podrida", "qty": int(s["qty"])}
	return out


## Segundos que le quedan a una comida antes de estropearse (-1 = no caduca).
func spoil_left(it: Dictionary) -> float:
	return maxf(float(it["rot"]) - now(), 0.0) if it.has("rot") else -1.0


func count(id: String) -> int:
	var n := 0
	for s in slots:
		if s != null and s["id"] == id:
			n += int(s["qty"])
	return n


func remove_item(id: String, qty: int) -> bool:
	if count(id) < qty:
		return false
	var left := qty
	for i in range(slots.size() - 1, -1, -1):
		var s = slots[i]
		if left <= 0:
			break
		if s != null and s["id"] == id:
			var take := mini(int(s["qty"]), left)
			s["qty"] = int(s["qty"]) - take
			left -= take
			if int(s["qty"]) <= 0:
				slots[i] = null
	inventory_changed.emit()
	return true


func free_slots() -> int:
	var n := 0
	for s in slots:
		if s == null:
			n += 1
	return n


func can_craft(r: Dictionary) -> bool:
	return build_has(r.get("cost", {}))


func has_cost(cost: Dictionary) -> bool:
	for id in cost:
		if count(str(id)) < int(cost[id]):
			return false
	return true


## Cobra un coste. Devuelve false (sin cobrar nada) si falta algo.
func pay(cost: Dictionary) -> bool:
	if not has_cost(cost):
		return false
	for id in cost:
		remove_item(str(id), int(cost[id]))
	return true


func craft(recipe_id: String) -> bool:
	var r := DB.recipe(recipe_id)
	if r.is_empty() or str(r.get("station", "")) != "":
		return false
	if level < DB.recipe_unlock(r):
		message.emit("Se desbloquea en el nivel %d" % DB.recipe_unlock(r))
		return false
	if not can_craft(r):
		message.emit("Faltan materiales")
		return false
	var result := str(r["result"])
	var qty := int(r.get("qty", 1))
	if free_slots() == 0 and count(result) == 0:
		message.emit("Inventario lleno")
		return false
	SFX.play("fabricar", -4.0)
	build_pay(r["cost"])
	var left := add_item(result, qty)
	if left > 0:
		message.emit("Inventario lleno: se perdió parte del objeto")
	message.emit("Fabricado: %s" % DB.item_name(result))
	add_xp(craft_xp(r))
	stat_add("crafted", int(r.get("qty", 1)))
	return true


# ---------------------------------------------------------------- niveles

## XP por fabricar: según lo que tarda la receta (las manuales dan 1).
func craft_xp(r: Dictionary) -> int:
	var t := float(r.get("time", 0))
	return clampi(int(t / 10.0 * DB.xp_value("craft_per_10s", 1)), 1, int(DB.xp_value("craft_max", 15)))


func has_level(lv: int) -> bool:
	return level >= lv


func xp_needed() -> int:
	return DB.xp_to_next(level)


func xp_progress() -> float:
	if level >= DB.max_level():
		return 1.0
	return clampf(float(xp) / float(xp_needed()), 0.0, 1.0)


## Suma experiencia y sube de nivel las veces que haga falta.
func add_xp(amount: int) -> void:
	if amount <= 0 or level >= DB.max_level():
		return
	xp += amount
	xp_gained.emit(amount)
	while level < DB.max_level() and xp >= xp_needed():
		xp -= xp_needed()
		level += 1
		health = 100.0   # subir de nivel cura del todo
		var reward := level_reward(level)
		for id in reward:
			var left := add_item(str(id), int(reward[id]))
			if left > 0:
				pending_drop.append(make_item(str(id), left))
		SFX.play("nivel", 0.0, 0.0)
		leveled_up.emit(level, DB.unlocks_at(level), reward)
	if level >= DB.max_level():
		xp = 0
	stats_changed.emit()


## Recompensa al llegar a un nivel: las de levels.json; cada 5 niveles algo siempre.
func level_reward(lv: int) -> Dictionary:
	var r: Dictionary = DB.levels.get("rewards", {})
	if r.has(str(lv)):
		return r[str(lv)]
	if lv % 10 == 0:
		return DB.levels.get("reward_default_milestone", {})
	return {}


## Primera visita a una zona.
func visit(map_id: String) -> void:
	if not visited.has(map_id):
		visited[map_id] = true
		add_xp(int(DB.xp_value("zone_first", 40)))


# ------------------------------------------------------------------- peso

func carry_weight() -> float:
	var w := 0.0
	for it in slots:
		if it != null:
			w += DB.weight(str(it["id"])) * int(it["qty"])
	for k in worn:
		if worn[k] != null:
			w += DB.weight(str(worn[k]["id"]))
	if hand != null:
		w += DB.weight(str(hand["id"]))
	return w


## Peso que aguantas sin ir sobrecargado: base + fuerza. La mochila no cuenta
## (la mochila solo da huecos; el peso solo frena y cansa).
func carry_capacity() -> float:
	return float(DB.bal("carry_base", 35.0)) + float(physique["fuerza"]) * float(DB.bal("carry_per_fuerza", 15.0))


func overloaded() -> bool:
	return load_ratio() > 1.0


## Cuántos huecos de la mochila están ocupados (anillo del botón de inventario).
func slot_fill() -> float:
	if slots.is_empty():
		return 0.0
	return 1.0 - float(free_slots()) / float(slots.size())


func use_slot(i: int) -> void:
	var s = slots[i]
	if s == null:
		return
	var data := DB.item(str(s["id"]))
	match str(data.get("type", "")):
		"consumable":
			item_used.emit(str(s["id"]))
			SFX.play("beber" if data.has("water") and not data.has("food") else "comer")
			if data.has("food"):
				eat(float(data["food"]))
			if data.has("water"):
				drink(float(data["water"]))
			if data.has("heal"):
				var h := float(data["heal"])
				if h >= 0.0:
					heal(h)
				else:
					damage(-h)
			if bool(data.get("cure_poison", false)) and poison > 0.0:
				poison = 0.0
				message.emit("Veneno curado")
			if data.has("rad_cure"):
				rad = maxf(rad - float(data["rad_cure"]), 0.0)
				message.emit("Radiación: %d" % int(rad))
			if data.has("stamina"):
				stamina = minf(max_stamina(), stamina + float(data["stamina"]) * max_stamina() / 100.0)
			if data.has("buff"):
				var b: Dictionary = (data["buff"] as Dictionary).duplicate()
				b["until"] = now() + float(b.get("seconds", 60))
				buffs[str(b.get("id", s["id"]))] = b
			s["qty"] = int(s["qty"]) - 1
			if int(s["qty"]) <= 0:
				slots[i] = null
			message.emit("Usado: %s" % DB.item_name(str(s["id"])))
			# Botellas, cantimplora: queda el envase vacío
			if data.has("empty") and add_item(str(data["empty"]), 1) > 0:
				message.emit("No cabe: %s" % DB.item_name(str(data["empty"])).to_lower())
			inventory_changed.emit()
		"tool", "weapon":
			equip_slot(i)
		"mod":
			var why := mount_mod(i)
			if why != "":
				message.emit(why)
		"blueprint":
			var why2 := learn_blueprint(i)
			if why2 != "":
				message.emit(why2)
		"wear":
			wear_slot(i)


func equip_slot(i: int) -> void:
	var s = slots[i]
	if s == null:
		return
	var t := str(DB.item(str(s["id"])).get("type", ""))
	if t == "tool":
		message.emit("Las herramientas se usan solas desde el inventario")
		return
	if t != "weapon":
		return
	slots[i] = hand  # intercambia con lo que llevabas en la mano
	hand = s
	message.emit("Equipado: %s" % DB.item_name(str(s["id"])))
	inventory_changed.emit()


func unequip() -> void:
	if hand == null:
		return
	if add_stack(hand) == 0:
		hand = null
		inventory_changed.emit()
	else:
		message.emit("Inventario lleno")


func drop_slot(i: int) -> Variant:
	var s = slots[i]
	slots[i] = null
	inventory_changed.emit()
	return s


## Arma arrojadiza en la mano (molotov): se lanza en vez de golpear.
func hand_throws() -> bool:
	return hand != null and bool(DB.item(str(hand["id"])).get("throw", false))


## Gasta una unidad de lo que llevas en la mano (lo lanzado).
func spend_hand() -> void:
	if hand == null:
		return
	hand["qty"] = int(hand.get("qty", 1)) - 1
	if int(hand["qty"]) <= 0:
		hand = null
	inventory_changed.emit()


# ------------------------------------------------------------ armas a distancia
# El arma en la mano guarda su cargador en "mag" (balas metidas) y, en las que sueltan los
# casquillos al recargar (revólver, recortada), los disparados en "spent". La munición suelta
# va en la mochila; recargar la pasa al cargador. Ver docs/armas.md.

func hand_ranged() -> bool:
	return hand != null and bool(hand_data().get("ranged", false))


func mag_size() -> int:
	return roundi(float(hand_data().get("mag", 0)) * mod_mult("mag_mult")) if hand_ranged() else 0


## Accesorios montados en el arma de la mano ({hueco: id}: silenciador, mira, cargador). Ver docs/armas.md.
func hand_mods() -> Dictionary:
	return hand.get("mods", {}) if hand != null else {}


## Producto de un multiplicador ("noise_mult", "range_mult", "mag_mult", "dmg_mult") de los accesorios.
func mod_mult(key: String) -> float:
	var m := 1.0
	var mods := hand_mods()
	for slot in mods:
		m *= float(DB.item(str(mods[slot])).get(key, 1.0))
	return m


## Dato del arma de la mano con sus accesorios aplicados (range, noise).
func hand_stat(key: String, fallback: float) -> float:
	return float(hand_data().get(key, fallback)) * mod_mult(key + "_mult")


## Accesorios que admite un arma (huecos por id del accesorio).
func mod_fits(mod_id: String, weapon_id: String) -> bool:
	return weapon_id in (DB.item(mod_id).get("fits", []) as Array)


## Monta el accesorio de la mochila en el arma de la mano (el que hubiera en ese hueco vuelve a la mochila).
func mount_mod(i: int) -> String:
	var s = slots[i]
	if s == null:
		return ""
	var mid := str(s["id"])
	var md := DB.item(mid)
	if hand == null or not mod_fits(mid, str(hand["id"])):
		var names: Array = []
		for w in md.get("fits", []):
			names.append(DB.item_name(str(w)).to_lower())
		return "Saca a la mano el arma donde montarlo: %s" % ", ".join(names)
	var slot := str(md.get("mod", mid))
	var mods: Dictionary = hand.get("mods", {}).duplicate()
	var old := str(mods.get(slot, ""))
	s["qty"] = int(s["qty"]) - 1
	if int(s["qty"]) <= 0:
		slots[i] = null
	if old != "":
		add_item(old, 1)
	mods[slot] = mid
	hand["mods"] = mods
	_fit_mag()
	message.emit("%s montado en %s" % [DB.item_name(mid), DB.item_name(str(hand["id"])).to_lower()])
	SFX.play("recargar")
	inventory_changed.emit()
	return ""


## Quita todos los accesorios del arma de la mano y los devuelve a la mochila.
func unmount_mods() -> void:
	if hand == null or hand_mods().is_empty():
		return
	for slot in hand_mods():
		add_item(str(hand_mods()[slot]), 1)
	hand.erase("mods")
	_fit_mag()
	message.emit("Accesorios guardados en la mochila")
	inventory_changed.emit()


## Si el cargador ya no cabe (se quitó el ampliado), las balas que sobran vuelven a la mochila.
func _fit_mag() -> void:
	if hand_ranged() and mag() > mag_size():
		add_item(loaded_ammo(), mag() - mag_size())
		hand["mag"] = mag_size()


## Munición que admite el arma de la mano: la normal y las especiales ("ammo_alt").
func ammo_types() -> Array:
	if not hand_ranged():
		return []
	return [str(hand_data().get("ammo", ""))] + (hand_data().get("ammo_alt", []) as Array)


## La munición que hay ahora en el cargador.
func loaded_ammo() -> String:
	return str(hand.get("ammo", hand_data().get("ammo", ""))) if hand_ranged() else ""


## Vacía el cargador y lo llena con la munición elegida (especial o la normal).
func load_ammo(id: String) -> String:
	if not hand_ranged() or not id in ammo_types():
		return "No sirve para el arma que llevas en la mano"
	if count(id) <= 0:
		return "No tienes %s" % DB.item_name(id).to_lower()
	if id != loaded_ammo() and mag() > 0:
		add_item(loaded_ammo(), mag())
		hand["mag"] = 0
	if id == str(hand_data().get("ammo", "")):
		hand.erase("ammo")
	else:
		hand["ammo"] = id
	reload_hand()
	message.emit("Cargado: %s" % DB.item_name(id).to_lower())
	return ""


func mag() -> int:
	return int(hand.get("mag", 0)) if hand_ranged() else 0


func ammo_id() -> String:
	if not hand_ranged():
		return ""
	# munición especial: cuando se acaba (sin balas en la mochila ni en el cargador) vuelve a la normal
	if hand.has("ammo") and (mag() > 0 or count(str(hand["ammo"])) > 0):
		return str(hand["ammo"])
	return str(hand_data().get("ammo", ""))


func ammo_left() -> int:
	return count(ammo_id()) if hand_ranged() else 0


func can_reload() -> bool:
	return hand_ranged() and mag() < mag_size() and ammo_left() > 0


## Pasa munición de la mochila al cargador. Devuelve cuántas ha metido.
func reload_hand() -> int:
	if not can_reload():
		return 0
	if hand.has("ammo") and ammo_id() != str(hand["ammo"]):
		hand.erase("ammo")
		message.emit("Se acabó la munición especial: cargas la normal")
	var n := mini(mag_size() - mag(), ammo_left())
	remove_item(ammo_id(), n)
	hand["mag"] = mag() + n
	inventory_changed.emit()
	return n


## Gasta una bala del cargador (y apunta el casquillo si cae al recargar). false si no quedaba.
func use_round() -> bool:
	if mag() <= 0:
		return false
	hand["mag"] = mag() - 1
	if str(hand_data().get("eject", "")) == "reload":
		hand["spent"] = int(hand.get("spent", 0)) + 1
	return true


## Probabilidad de que se encasquille: solo las armas de fuego gastadas (por debajo del 30 %).
func jam_chance() -> float:
	if not hand_ranged() or str(hand_data().get("casing", "")) == "" or not hand.has("dur"):
		return 0.0
	var frac := float(hand["dur"]) / maxf(float(hand_data().get("durability", 1)), 1.0)
	var below := float(DB.bal("jam_below", 0.3))
	if frac >= below:
		return 0.0
	return float(DB.bal("jam_max", 0.15)) * (1.0 - frac / below)


func hand_data() -> Dictionary:
	if hand == null:
		return {}
	return DB.item(str(hand["id"]))


func hand_tool() -> String:
	return str(hand_data().get("tool", ""))


## La mejor herramienta del inventario para un trabajo ("axe", "pickaxe"):
## la que más recoge y, a igualdad, la más gastada (para no dejarla a medias).
## Devuelve la casilla o -1.
func best_tool(kind: String) -> int:
	var best := -1
	var best_mult := 0
	var best_dur := 1 << 30
	for i in slots.size():
		var s = slots[i]
		if s == null:
			continue
		var d := DB.item(str(s["id"]))
		if str(d.get("type", "")) != "tool" or str(d.get("tool", "")) != kind:
			continue
		var m := int(d.get("gather_mult", 1))
		var dur := int(s.get("dur", 0))
		if m > best_mult or (m == best_mult and dur < best_dur):
			best = i
			best_mult = m
			best_dur = dur
	return best


## Gasta 1 de durabilidad del objeto de una casilla. Se rompe al llegar a 0.
func wear_slot_item(i: int) -> void:
	var s = slots[i]
	if s == null or not s.has("dur"):
		return
	s["dur"] = int(s["dur"]) - 1
	if int(s["dur"]) <= 0:
		message.emit("¡Se rompió %s!" % DB.item_name(str(s["id"])))
		slots[i] = null
	inventory_changed.emit()


func hand_damage() -> float:
	var d := hand_data()
	var base := float(DB.bal("fist_damage", 6))
	if not d.is_empty():
		base = float(d.get("damage", base))
		# arma cuerpo a cuerpo muy gastada (por debajo del 30 %): pega menos
		if not bool(d.get("ranged", false)) and hand.has("dur") and float(hand["dur"]) < float(d.get("durability", 1)) * float(DB.bal("jam_below", 0.3)):
			base *= float(DB.bal("worn_melee_mult", 0.8))
	if bool(d.get("ranged", false)):
		return base * skill_mult("ranged_damage")   # las balas no dependen de la fuerza
	return base * (1.0 + float(physique["fuerza"]) * float(DB.bal("strength_damage_bonus", 0.4))) * skill_mult("melee_damage")


## Gasta 1 de durabilidad del objeto en la mano. Se rompe al llegar a 0.
func wear_hand() -> void:
	if hand == null or not hand.has("dur"):
		return
	hand["dur"] = int(hand["dur"]) - 1
	if int(hand["dur"]) <= 0:
		message.emit("¡Se rompió %s!" % DB.item_name(str(hand["id"])))
		hand = null
	inventory_changed.emit()


## Vacía mochila, mano y ropa (al morir). Devuelve la lista de objetos.
func take_all_items() -> Array:
	var out: Array = []
	for i in slots.size():
		if slots[i] != null:
			out.append(slots[i])
			slots[i] = null
	if hand != null:
		out.append(hand)
		hand = null
	var had_clothes := false
	for k in WEAR_SLOTS:
		if worn[k] != null:
			out.append(worn[k])
			worn[k] = null
			had_clothes = true
	_resize_bag()
	if had_clothes:
		_sync_outfit()
	inventory_changed.emit()
	return out


# ----------------------------------------------------------------- ropa

## Se pone la prenda de la casilla i (la que llevaba vuelve a la mochila).
func wear_slot(i: int) -> bool:
	var s = slots[i]
	if s == null:
		return false
	var data := DB.item(str(s["id"]))
	if str(data.get("type", "")) != "wear":
		return false
	var slot := str(data.get("slot", ""))
	if not worn.has(slot):
		return false
	var old = worn[slot]
	if old != null and int(DB.item(str(old["id"])).get("bag_slots", 0)) > 0 and not _bag_extra_empty(int(DB.item(str(old["id"])).get("bag_slots", 0)) - int(data.get("bag_slots", 0))):
		message.emit("Vacía primero los huecos de la mochila")
		return false
	slots[i] = old
	worn[slot] = s
	_resize_bag()
	_sync_outfit()
	message.emit("Te pones: %s" % DB.item_name(str(s["id"])))
	inventory_changed.emit()
	return true


## Se quita la prenda de una ranura y la guarda en la mochila.
func take_off(slot: String) -> bool:
	var it = worn.get(slot, null)
	if it == null:
		return false
	var extra := int(DB.item(str(it["id"])).get("bag_slots", 0))
	if extra > 0 and not _bag_extra_empty(extra):
		message.emit("Vacía primero los huecos de la mochila")
		return false
	if free_slots() - extra < 1:
		message.emit("Inventario lleno")
		return false
	worn[slot] = null
	_resize_bag()
	add_stack(it)
	_sync_outfit()
	message.emit("Te quitas: %s" % DB.item_name(str(it["id"])))
	inventory_changed.emit()
	return true


func _first_free() -> int:
	for i in slots.size():
		if slots[i] == null:
			return i
	return -1


## Nivel de la mochila puesta: 0 sin mochila, 1 lona, 2 excursión, 3 táctica.
func bag_level() -> int:
	var it = worn.get("espalda")
	if it == null:
		return 0
	return clampi(int(DB.item(str(it["id"])).get("bag_slots", 0)) / 8, 0, 3)


func bag_size() -> int:
	var n := int(DB.bal("inventory_slots", 20))
	for k in WEAR_SLOTS:
		if worn.get(k) != null:
			n += int(DB.item(str(worn[k]["id"])).get("bag_slots", 0))
	return n


## Los últimos "extra" huecos están vacíos (se pueden quitar con la mochila).
func _bag_extra_empty(extra: int) -> bool:
	for i in range(maxi(slots.size() - extra, 0), slots.size()):
		if slots[i] != null:
			return false
	return true


func _resize_bag() -> void:
	var n := bag_size()
	if slots.size() > n:
		# lo que quede en los huecos que desaparecen se recoloca si cabe
		var spill: Array = []
		for i in range(n, slots.size()):
			if slots[i] != null:
				spill.append(slots[i])
		slots.resize(n)
		for it in spill:
			add_stack(it)
	elif slots.size() < n:
		slots.resize(n)


func _sync_outfit() -> void:
	for k in WEAR_SLOTS:
		outfit[k] = "" if worn.get(k) == null else str(DB.item(str(worn[k]["id"])).get("model", worn[k]["id"]))
	look_changed.emit()


## Defensa total (% de daño que se evita).
func armor() -> float:
	var a := 0.0
	for k in WEAR_SLOTS:
		if worn.get(k) != null:
			a += float(DB.item(str(worn[k]["id"])).get("armor", 0))
	return minf(a, float(DB.bal("max_armor", 60)))


## Llevas puesto algo para meterte en el agua honda (traje de buzo).
func can_dive() -> bool:
	return wear_bonus("dive") > 0.0


func wear_bonus(key: String) -> float:
	var v := 0.0
	for k in WEAR_SLOTS:
		if worn.get(k) != null:
			v += float(DB.item(str(worn[k]["id"])).get(key, 0))
	return v


## Golpe de un enemigo: la ropa reduce el daño y se desgasta.
func hit(amount: float) -> void:
	if dead or downed or invulnerable > 0.0:
		return
	var reduced := amount * (1.0 - armor() / 100.0)
	var broke := false
	for k in WEAR_SLOTS:
		var it = worn.get(k)
		if it != null and it.has("dur"):
			it["dur"] = int(it["dur"]) - 1
			if int(it["dur"]) <= 0:
				message.emit("¡Se rompió %s!" % DB.item_name(str(it["id"])))
				worn[k] = null
				broke = true
	if broke:
		_resize_bag()
		_sync_outfit()
		inventory_changed.emit()
	damage(reduced)


# ------------------------------------------------------------ reparar

## Objetos gastados que se reparan en una estación: herramientas y armas en el
## banco de trabajo, ropa en la mesa de costura. Cada uno: {"where", "i"/"slot", "item"}.
func damaged_items(station_id: String) -> Array:
	var types := ["wear"] if station_id == "mesa_costura" else (["weapon"] if station_id == "banco_armas" else ["tool", "weapon"])
	var out: Array = []
	var check := func(it, ref: Dictionary):
		if it == null or not it.has("dur"):
			return
		var d := DB.item(str(it["id"]))
		if not types.has(str(d.get("type", ""))):
			return
		if int(it["dur"]) < int(d.get("durability", 0)):
			ref["item"] = it
			out.append(ref)
	check.call(hand, {"where": "hand"})
	for k in WEAR_SLOTS:
		check.call(worn.get(k), {"where": "worn", "slot": k})
	for i in slots.size():
		check.call(slots[i], {"where": "slot", "i": i})
	return out


## Coste de reparar: parte de la receta, según lo gastado que esté.
func repair_cost(it: Dictionary) -> Dictionary:
	var id := str(it["id"])
	var d := DB.item(id)
	var mx := float(d.get("durability", 1))
	var worn_frac := clampf(1.0 - float(it.get("dur", mx)) / mx, 0.0, 1.0)
	var frac := float(DB.bal("repair_fraction", 0.4)) * worn_frac
	var base: Dictionary = DB.recipe(id).get("cost", {})
	if base.is_empty():   # objetos que solo se encuentran
		base = {"tela": 5, "cuerda": 2} if str(d.get("type", "")) == "wear" else {"madera": 5, "piedra": 5}
	var cost := {}
	for k in base:
		var kd := DB.item(str(k))
		if str(kd.get("type", "")) in ["wear", "tool", "weapon"]:
			continue    # no se gasta otra prenda o herramienta para reparar
		cost[k] = maxi(1, ceili(float(base[k]) * frac))
	return cost


func repair(ref: Dictionary) -> String:
	var it: Dictionary = ref["item"]
	var cost := repair_cost(it)
	if not pay(cost):
		return "Faltan materiales: %s" % DB.cost_text(cost)
	it["dur"] = int(DB.item(str(it["id"])).get("durability", it["dur"]))
	message.emit("%s reparado" % DB.item_name(str(it["id"])))
	inventory_changed.emit()
	return ""


# ------------------------------------------------------- día, noche y tiempo

## Hora del día (0..24). El día dura "day_seconds" segundos reales y sigue el reloj
## aunque el juego esté cerrado (como las estaciones).
func hour() -> float:
	if forced_hour >= 0.0:
		return forced_hour
	var day := float(DB.bal("day_seconds", 1440))
	return fposmod(now() / day, 1.0) * 24.0


## 1 a pleno día, 0 de noche, con amanecer y anochecer de dos horas.
func daylight() -> float:
	var h := hour()
	var dawn := float(DB.bal("dawn_hour", 6.0))
	var dusk := float(DB.bal("dusk_hour", 21.0))
	return minf(smoothstep(dawn - 1.0, dawn + 1.0, h), 1.0 - smoothstep(dusk - 1.0, dusk + 1.0, h))


func is_night() -> bool:
	return daylight() < 0.5


## Lluvia: cada "weather_window" segundos se decide (igual para todos los mapas).
func raining() -> bool:
	if forced_rain >= 0:
		return forced_rain == 1
	if weather_front() == "ola_calor":
		return false   # con ola de calor no llueve
	var w := floori(now() / float(DB.bal("weather_window", 300)))
	var r := RandomNumberGenerator.new()
	r.seed = hash("lluvia%d" % w)
	return r.randf() < float(DB.bal("rain_chance", 0.22))


## Frente del tiempo: cada "front_seconds" (3 días del juego) toca normal, ola de frío u ola de calor.
func weather_front() -> String:
	if forced_weather != "":
		return forced_weather
	var w := floori(now() / float(DB.bal("front_seconds", 4320)))
	var r := RandomNumberGenerator.new()
	r.seed = hash("frente%d" % w)
	var x := r.randf()
	if x < float(DB.bal("cold_wave_chance", 0.14)):
		return "ola_frio"
	if x < float(DB.bal("cold_wave_chance", 0.14)) + float(DB.bal("heat_wave_chance", 0.14)):
		return "ola_calor"
	return "normal"


## Tormenta: parte de las lluvias vienen con truenos y rayos.
func storming() -> bool:
	if not raining():
		return false
	if forced_storm >= 0:
		return forced_storm == 1
	var w := floori(now() / float(DB.bal("weather_window", 300)))
	var r := RandomNumberGenerator.new()
	r.seed = hash("tormenta%d" % w)
	return r.randf() < float(DB.bal("storm_chance", 0.3))


## Nombre del tiempo para el HUD y el mapa.
func weather_name() -> String:
	if storming():
		return "Tormenta"
	match weather_front():
		"ola_frio":
			return "Ola de frío" + (" y lluvia" if raining() else "")
		"ola_calor":
			return "Ola de calor"
	return "Lluvia" if raining() else "Despejado"


## Abrigo y frescor de la ropa puesta ("warm" y "cool" en items.json).
func warmth() -> float:
	return wear_bonus("warm")


## Adelanta el reloj hasta la hora pedida (para pruebas y para dormir más adelante).
func set_hour(h: float) -> void:
	var day := float(DB.bal("day_seconds", 1440))
	time_offset += fposmod(h - hour(), 24.0) / 24.0 * day


## Temperatura del ambiente (°C): sube de día y baja de noche, la lluvia enfría y cada
## zona tiene su ajuste ("temp" en maps.json).
func temperature() -> int:
	var h := hour()
	var t := 14.0 + 7.0 * sin(TAU * (h - 9.0) / 24.0)
	if raining():
		t -= 7.0 if storming() else 5.0
	match weather_front():
		"ola_frio":
			t -= float(DB.bal("cold_wave_temp", 14))
		"ola_calor":
			t += float(DB.bal("heat_wave_temp", 13))
	t += float(DB.maps.get(current_map, {}).get("temp", 0))
	if bool(DB.maps.get(current_map, {}).get("indoor", false)):
		t = lerpf(t, 15.0, 0.7)   # bajo tierra la temperatura apenas cambia
	return roundi(t)


func clock_text() -> String:
	var h := hour()
	return "%02d:%02d" % [floori(h), floori(fmod(h, 1.0) * 60.0)]


# ------------------------------------------------------- físico y aguante

## Fracción de la mochila ocupada (0..1).
## Peso que llevas respecto a lo que aguantas (1 = al límite).
func load_ratio() -> float:
	return carry_weight() / maxf(carry_capacity(), 1.0)


func max_stamina() -> float:
	return float(DB.bal("stamina_base", 100)) + float(physique["resistencia"]) * float(DB.bal("stamina_per_resistencia", 60))


## Aguante que se gasta por segundo corriendo: más cuanto más peso llevas, y con
## sobrecarga se dispara (cada 10 % de más, un 15 % más de gasto).
func stamina_drain() -> float:
	var r := load_ratio()
	var d := float(DB.bal("stamina_drain", 5.0)) * (1.0 + float(DB.bal("stamina_drain_load", 1.2)) * r)
	if r > 1.0:
		d *= 1.0 + (r - 1.0) * float(DB.bal("overload_run_mult", 1.5))
	return d * (1.0 - float(physique["resistencia"]) * 0.45) * buff_mult("stamina_drain") * skill_mult("stamina_drain")


# ------------------------------------------------------------ habilidades

func max_health() -> float:
	return float(DB.bal("max_health", 100)) * skill_mult("max_health")


func skill_points_total() -> int:
	return int(level / maxi(int(DB.skills.get("points_every", 2)), 1))


func skill_points_used() -> int:
	var n := 0
	for k in skill_ranks:
		n += int(skill_ranks[k])
	return n


func skill_points() -> int:
	return maxi(skill_points_total() - skill_points_used(), 0)


func skill_rank(id: String) -> int:
	return int(skill_ranks.get(id, 0))


## Sube un rango. "" o el motivo.
func skill_up(id: String) -> String:
	var sk: Dictionary = DB.skills.get("skills", {}).get(id, {})
	if sk.is_empty():
		return "No existe"
	if skill_rank(id) >= int(sk.get("max", 5)):
		return "Ya está al máximo"
	if skill_points() <= 0:
		return "No te quedan puntos: subes uno cada %d niveles" % int(DB.skills.get("points_every", 2))
	skill_ranks[id] = skill_rank(id) + 1
	health = minf(health, max_health())
	message.emit("%s: rango %d" % [str(sk["name"]), skill_rank(id)])
	stats_changed.emit()
	return ""


## Devuelve todos los puntos para repartirlos otra vez: cuesta créditos ("reset_cost" en skills.json).
func skills_reset() -> String:
	var cost := int(DB.skills.get("reset_cost", 1))
	if skill_points_used() == 0:
		return "No hay nada que reiniciar"
	if credits < cost:
		return "Reiniciar cuesta %d crédito%s: se ganan en asaltos y misiones entre pueblos" % [cost, "" if cost == 1 else "s"]
	credits -= cost
	skill_ranks = {}
	health = minf(health, max_health())
	message.emit("Habilidades reiniciadas (-%d crédito%s)" % [cost, "" if cost == 1 else "s"])
	stats_changed.emit()
	return ""


## Multiplicador de las habilidades para una clave ("craft_time", "build_cost", "melee_damage"...).
func skill_mult(key: String) -> float:
	var m := 1.0
	var all: Dictionary = DB.skills.get("skills", {})
	for id in skill_ranks:
		var per: Dictionary = all.get(id, {}).get("per", {})
		if per.has(key):
			m += float(per[key]) * int(skill_ranks[id])
	return maxf(m, 0.1)


## Coste de una estructura con el carpintero (cada material redondeado, al menos 1).
func structure_cost(cost: Dictionary) -> Dictionary:
	var m := skill_mult("build_cost")
	if is_equal_approx(m, 1.0):
		return cost
	var out := {}
	for k in cost:
		out[k] = maxi(1, roundi(float(cost[k]) * m))
	return out


## Multiplicador de los efectos activos (la adrenalina: "stamina_drain" 0,5 = la energía se gasta la mitad).
func buff_mult(key: String) -> float:
	var m := 1.0
	for k in buffs.keys():
		var b: Dictionary = buffs[k]
		if now() >= float(b.get("until", 0)):
			buffs.erase(k)
			continue
		m *= float(b.get(key, 1.0))
	return m


## Segundos que le quedan a un efecto (0 si no está).
func buff_left(id: String) -> float:
	return maxf(float(buffs.get(id, {}).get("until", 0)) - now(), 0.0)


## Velocidad relativa: a partir de media carga vas más lento, y mucho más con sobrecarga.
## La fuerza reduce el castigo; las zapatillas ayudan.
func speed_factor() -> float:
	var f := 1.0 + wear_bonus("speed")
	var r := load_ratio()
	var pen := 0.0
	if r > 0.5:
		pen += minf(r - 0.5, 0.5) / 0.5 * 0.25
	if r > 1.0:
		pen += minf(r - 1.0, 0.7) * 0.5
	pen *= 1.0 - float(physique["fuerza"]) * 0.5
	return maxf(f - pen, 0.35)


func exercise(stat: String, amount: float) -> void:
	if not physique.has(stat):
		return
	var before := float(physique[stat])
	var v := minf(before + amount * (1.0 - before * 0.8), 1.0)
	physique[stat] = v
	# El cuerpo se rehace por escalones para no reconstruir el modelo cada golpe.
	if floori(v * 20.0) != floori(before * 20.0):
		message.emit("%s +%d%%" % ["Fuerza" if stat == "fuerza" else "Resistencia", roundi(v * 100.0)])
		look_changed.emit()


## Entrena en el gimnasio. Devuelve "" si se pudo o el motivo si no.
func train(stat: String, gym_level: int) -> String:
	if not physique.has(stat):
		return "Ejercicio desconocido"
	var lv := DB.station_level("gimnasio", gym_level)
	var wait := float(train_ready.get(stat, 0.0)) - now()
	if wait > 0.0:
		return "Descansa %d s antes de volver a entrenar" % ceili(wait)
	var fc := float(DB.bal("train_food", 8))
	var wc := float(DB.bal("train_water", 10))
	if food < fc or water < wc:
		return "Necesitas comer y beber para entrenar"
	if float(physique[stat]) >= 1.0:
		return "Ya estás al máximo"
	food -= fc
	water -= wc
	train_ready[stat] = now() + float(lv.get("cooldown", 90))
	var before := float(physique[stat])
	physique[stat] = minf(before + float(lv.get("gain", 0.03)) * (1.0 - before * 0.5), 1.0)
	stats_changed.emit()
	message.emit("%s %d%% → %d%%" % ["Fuerza" if stat == "fuerza" else "Resistencia", roundi(before * 100.0), roundi(float(physique[stat]) * 100.0)])
	look_changed.emit()
	return ""


# --------------------------------------------------------------- guardado

func to_dict() -> Dictionary:
	return {
		"version": 1,
		"seen": now(),
		"slots": slots,
		"hand": hand,
		"health": health,
		"food": food,
		"water": water,
		"look": look,
		"physique": physique,
		"worn": worn,
		"created": created,
		"name": player_name,
		"train_ready": train_ready,
		"level": level,
		"xp": xp,
		"visited": Coop.own("visited", visited),   # en una sala de invitado se guarda lo suyo, no lo del anfitrión
		"map_pieces": Coop.own("map_pieces", map_pieces),
		"map_news": map_news,
		"map_marks": map_marks,
		"buffs": buffs,
		"skills": skill_ranks,
		"credits": credits,
		"prison": prison,
		"stats": stats,
		"ach": ach,
		"title": title_id,
		"frame": frame_id,
		"friends": friends,
		"tutorial": tutorial,
		"siege": siege,
		"market": market,
		"blueprints": blueprints,
		"travel_energy": travel_energy_now(),
		"travel_energy_t": now(),
		"route_from": route_from,
		"dead_until": dead_until,
		"route_loot": route_loot,
		"trust": Coop.own("trust", trust),
		"missions": Coop.own("missions", missions),
		"cleared": Coop.own("cleared", cleared),
		"horse": horse,
		"events": events,
		"raid": raid,
		"rail": Coop.own("rail", rail),
		"repairs": Coop.own("repairs", repairs),
		"scenes": scenes_seen,
		"rad": rad,
		"dog": dog,
	}


func from_dict(d: Dictionary) -> void:
	new_game()
	var saved: Array = d.get("slots", [])
	var extra := 0
	for k in d.get("worn", {}):
		var it2 = d["worn"][k]
		if it2 != null:
			extra += int(DB.item(str(it2.get("id", ""))).get("bag_slots", 0))
	slots.resize(slots.size() + extra)
	# Se colocan en orden; lo que ya no cabe (partidas de cuando había 20 huecos) va a una bolsa.
	pending_drop = []
	for i in saved.size():
		var s = saved[i]
		if s == null or not DB.items.has(str(s.get("id", ""))):
			continue
		s["qty"] = int(s["qty"])
		if s.has("dur"):
			s["dur"] = int(s["dur"])
		if i < slots.size() and slots[i] == null:
			slots[i] = s
		elif _first_free() >= 0:
			slots[_first_free()] = s
		else:
			pending_drop.append(s)
	var h = d.get("hand", null)
	if h != null and DB.items.has(str(h.get("id", ""))):
		h["qty"] = int(h["qty"])
		if h.has("dur"):
			h["dur"] = int(h["dur"])
		hand = h
	for k in d.get("look", {}):
		look[k] = d["look"][k] if typeof(d["look"][k]) == TYPE_STRING else int(d["look"][k])
	for k in d.get("physique", {}):
		physique[k] = float(d["physique"][k])
	var w: Dictionary = d.get("worn", {})
	for k in WEAR_SLOTS:
		var it = w.get(k, null)
		if it != null and DB.items.has(str(it.get("id", ""))):
			it["qty"] = 1
			if it.has("dur"):
				it["dur"] = int(it["dur"])
			worn[k] = it
	created = bool(d.get("created", false))
	# Antes las herramientas iban en la mano; ahora solo las armas.
	if hand != null and str(DB.item(str(hand["id"])).get("type", "")) == "tool":
		var t = hand
		hand = null
		if add_stack(t) > 0:
			pending_drop.append(t)
	player_name = str(d.get("name", player_name))
	for k in d.get("train_ready", {}):
		train_ready[k] = float(d["train_ready"][k])
	# Partidas de antes de los niveles: se empieza en el 12 para no perder lo que ya tenías
	level = clampi(int(d.get("level", 12)), 1, DB.max_level())
	xp = int(d.get("xp", 0))
	visited = d.get("visited", {"refugio": true})
	# Partidas de antes de las piezas: si ya habías ido al pinar o a la cantera, tienes la pieza II
	map_pieces = clampi(int(d.get("map_pieces", 2 if (visited.has("bosque") or visited.has("cantera")) else 1)), 1, 3)
	map_news = int(d.get("map_news", 0))
	map_marks = d.get("map_marks", [])
	buffs = d.get("buffs", {})
	skill_ranks = d.get("skills", {})
	credits = int(d.get("credits", 0))
	prison = d.get("prison", {}) if d.get("prison") is Dictionary else {}
	stats = d.get("stats", {})
	ach = d.get("ach", {})
	title_id = str(d.get("title", ""))
	frame_id = str(d.get("frame", "madera"))
	friends = int(d.get("friends", 0))
	siege = d.get("siege", {})
	market = d.get("market", {})
	if d.has("tutorial"):
		tutorial = d["tutorial"]
	else:   # partida de antes del tutorial: no se enseña y las zonas ya pisadas no dan consejo
		tutorial = {"step": 0, "done": true, "seen": {}}
		for z in visited:
			tutorial["seen"]["zona:" + str(z)] = true
	blueprints = d.get("blueprints", {})
	travel_energy = float(d.get("travel_energy", travel_energy))
	travel_energy_t = float(d.get("travel_energy_t", now()))
	route_from = str(d.get("route_from", ""))
	dead_until = d.get("dead_until", {}) if d.get("dead_until") is Dictionary else {}
	route_loot = d.get("route_loot", {}) if d.get("route_loot") is Dictionary else {}
	trust = d.get("trust", {}) if d.get("trust") is Dictionary else {}
	missions = d.get("missions", {}) if d.get("missions") is Dictionary else {}
	cleared = d.get("cleared", {}) if d.get("cleared") is Dictionary else {}
	raid = d.get("raid", {}) if d.get("raid") is Dictionary else {}
	rail = d.get("rail", {}) if d.get("rail") is Dictionary else {}
	repairs = d.get("repairs", {}) if d.get("repairs") is Dictionary else {}
	scenes_seen = d.get("scenes", {}) if d.get("scenes") is Dictionary else {}
	rad = float(d.get("rad", 0.0))
	dog = d.get("dog", {}) if d.get("dog") is Dictionary else {}
	horse = d.get("horse", {}) if d.get("horse") is Dictionary else {}
	events = d.get("events", {}) if d.get("events") is Dictionary else {}
	if not horse.is_empty():
		var hs: Array = horse.get("slots", [])
		for k in hs.size():
			if hs[k] != null:
				hs[k]["qty"] = int(hs[k]["qty"])
	_resize_bag()
	_sync_outfit()
	health = float(d.get("health", health))
	food = float(d.get("food", food))
	water = float(d.get("water", water))
	if health <= 0.0:
		reset_stats()
	inventory_changed.emit()
	stats_changed.emit()


## Guarda la partida. "world" es el estado de la zona actual.
## keep_map: no tocar la zona guardada (la que se ve es el refugio de un amigo).
func save_game(world: Dictionary, keep_map := false) -> void:
	if not keep_map:
		maps_state[current_map] = world
	var d := to_dict()
	d["maps"] = maps_state
	d["current_map"] = current_map
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		push_error("No se pudo guardar en %s" % save_path)
		return
	f.store_string(JSON.stringify(d))


## Carga la partida. Devuelve el bloque "world" (o {} si no había partida).
func load_game() -> Dictionary:
	if not FileAccess.file_exists(save_path):
		_launched = true   # partida nueva: ya ha arrancado (si no, el primer camino te devolvería al refugio)
		return {}
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	from_dict(parsed)
	maps_state = parsed.get("maps", {})
	if maps_state.is_empty() and parsed.has("world"):
		maps_state = {"refugio": parsed["world"]}   # partidas de la versión 0.1.1
	current_map = str(parsed.get("current_map", "refugio"))
	if not DB.maps.has(current_map) and not DB.routes.has(current_map):
		current_map = "refugio"
	# Al abrir el juego siempre se empieza en el refugio (la zona en la que estabas se guarda)
	if not _launched:
		_launched = true
		away_from = float(parsed.get("seen", 0.0))   # para el resumen de lo que ha pasado mientras no estabas
		away = maxf(now() - away_from, 0.0) if away_from > 0.0 else 0.0
		if current_map != "refugio":
			var w: Dictionary = maps_state.get("refugio", {})
			w.erase("player")
			maps_state["refugio"] = w
			current_map = "refugio"
	if Coop.is_guest():   # el progreso de la partida guardada es el tuyo: en la sala manda el del anfitrión
		Coop.reapply()
	if current_map == "refugio" and visit_base != "":   # refugio de un amigo: nada de lo tuyo (bolsas, trampas)
		return {"player": visit_pos, "visit": true} if visit_pos != null else {"visit": true}
	return maps_state.get(current_map, {})


# --------------------------------------------------------------------- caballo
# GS.horse = {"name", "coat", "health", "food", "water", "energy" (0-100), "slots" (alforjas),
#             "where": id de la zona donde está o "stable" (en su cuadra de La Atalaya), "mounted"}

const HORSE_NAMES := ["Tormenta", "Canela", "Lucero", "Azabache"]


# ------------------------------------------------------------------ caravana

## Caminos por los que puede pasar la caravana: los que unen dos zonas a las que ya puedes ir.
func caravan_routes() -> Array:
	var out: Array = []
	for id in DB.routes:
		var r: Dictionary = DB.routes[id]
		if DB.maps.has(str(r.get("from", ""))) and DB.maps.has(str(r.get("to", ""))) and int(r.get("part", 1)) <= maxi(map_pieces, 1):
			if DB.maps[str(r["from"])].get("needs_train", false) or DB.maps[str(r["to"])].get("needs_train", false):
				continue   # la vía de la Central: no se puede ir hasta arreglar el tren
			out.append(str(id))
	out.sort()
	return out


## Algunos días (`caravan_chance`) la caravana de Ruperto acampa en uno de esos caminos todo el día real. "" si hoy no.
func caravan_today(day := -1) -> String:
	if day < 0:
		day = int(now() / 86400.0)
	var rr := RandomNumberGenerator.new()
	rr.seed = hash("caravana%d" % day)
	if rr.randf() > float(DB.bal("caravan_chance", 0.6)):
		return ""
	var rs := caravan_routes()
	return "" if rs.is_empty() else str(rs[rr.randi() % rs.size()])


## Las ofertas raras de hoy (cambian cada día): ids de "offer" de sus recetas.
func caravan_offers(day := -1, station := "caravana") -> Array:
	if day < 0:
		day = int(now() / 86400.0)
	var pool: Array = []
	for r in DB.recipes:
		if str(r.get("station", "")) == station and r.has("offer") and not str(r["offer"]) in pool:
			pool.append(str(r["offer"]))
	pool.sort()
	var rr := RandomNumberGenerator.new()
	rr.seed = hash("ofertas%d" % day) if station == "caravana" else hash("ofertas%s%d" % [station, day])
	for i in range(pool.size() - 1, 0, -1):
		var j := rr.randi_range(0, i)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	return pool.slice(0, int(DB.stations.get(station, {}).get("rotate", 5)))


# ------------------------------------------------------------------ perro

const DOG_NAMES := ["Canelo", "Nala", "Trueno", "Chispa", "Bruno", "Luna", "Tizón", "Rayo"]


# ------------------------------------------------------------ radiación (Central Nuclear)
var rad_rate := 0.0   # dosis por segundo donde estás ahora (la pone world cada fotograma; 0 fuera de la Central)


## Lo que te protege la ropa (traje NBQ, máscara de gas): 0 = nada, 0,9 como mucho.
func rad_protection() -> float:
	return clampf(wear_bonus("rad"), 0.0, 0.9)


## La dosis se acumula en `rad` (0-100) y baja sola lejos de la radiación. Pasado `rad_harm` te va quitando vida.
func rad_tick(delta: float) -> void:
	if rad_rate > 0.0:
		rad = minf(rad + rad_rate * (1.0 - rad_protection()) * delta, 100.0)
	elif rad > 0.0:
		rad = maxf(rad - float(DB.bal("rad_decay", 0.04)) * delta, 0.0)
	var harm := float(DB.bal("rad_harm", 40.0))
	if rad > harm:
		damage((rad - harm) / (100.0 - harm) * float(DB.bal("rad_damage", 1.2)) * delta)


## Llevas un contador Geiger en la mochila: ves la dosis y suenan los chasquidos.
func has_geiger() -> bool:
	return best_tool("geiger") >= 0


# ------------------------------------------------------------ tren de la Estación
## Configuración (maps.json > estacion > "train"): fases de reparación, depósito y lo que gasta cada viaje.
func rail_cfg() -> Dictionary:
	return DB.maps.get("estacion", {}).get("train", {})


func rail_stages() -> Array:
	return rail_cfg().get("stages", [])


func rail_stage() -> int:
	return int(rail.get("stage", 0))


func rail_fixed() -> bool:
	var ok := rail_stage() >= rail_stages().size()
	if ok and not (stats.get("secrets", {}) as Dictionary).has("tren"):
		stat_mark("secrets", "tren")
	return ok


func rail_fuel() -> int:
	return int(rail.get("fuel", 0))


## Zona donde está ahora el tren (se queda donde lo dejaste).
func rail_at() -> String:
	return str(rail.get("at", "estacion"))


## Repara la fase que toca con lo que llevas. Devuelve "" o por qué no se puede.
func rail_repair() -> String:
	if rail_fixed():
		return "El tren ya está arreglado"
	var st: Dictionary = rail_stages()[rail_stage()]
	var cost: Dictionary = st.get("cost", {})
	if not build_has(cost):
		return "Te falta: %s" % missing_text(cost)
	build_pay(cost)
	rail["stage"] = rail_stage() + 1
	rail["fuel"] = rail_fuel() + int(st.get("fuel", 0))
	add_xp(int(st.get("xp", 40)))
	inventory_changed.emit()
	return ""


## Echa al depósito todo el combustible que lleves (hasta llenarlo). Devuelve cuánto ha entrado.
func rail_refuel() -> int:
	var room := int(rail_cfg().get("tank", 30)) - rail_fuel()
	var n := mini(count("combustible"), room)
	if n <= 0:
		return 0
	remove_item("combustible", n)
	rail["fuel"] = rail_fuel() + n
	return n


## Lo que falta de un coste, para los avisos («2 bomba de inyección, 3 componentes»).
func missing_text(cost: Dictionary) -> String:
	var out: Array = []
	for k in cost:
		var falta := int(cost[k]) - count(str(k))
		if falta > 0:
			out.append("%d %s" % [falta, DB.item_name(str(k)).to_lower()])
	return ", ".join(out)


func has_dog() -> bool:
	return not dog.is_empty()


func adopt_dog(coat: int) -> void:
	dog = {"name": DOG_NAMES[randi() % DOG_NAMES.size()], "coat": coat, "health": float(DB.bal("dog_heal", 50.0)),
		"stay": false, "down": false, "dug": {}}
	trace("perro adoptado: %s" % dog["name"])


## ¿Puede rastrear aquí hoy? "" o el motivo.
func dog_can_track(map_id: String) -> String:
	if not has_dog():
		return "No tienes perro"
	var m: Dictionary = DB.maps.get(map_id, {})
	if m.has("base_half") or m.has("settlement") or m.has("bunker"):
		return "Aquí no hay nada que rastrear"
	if now() - float(dog.get("dug", {}).get(map_id, -1e12)) < float(DB.bal("dog_track_seconds", 86400)) * (0.5 if dog_has("olfato") else 1.0):
		return "%s ya ha rastreado esta zona hoy" % str(dog["name"])
	return ""


## Habilidades de tu perro (misiones de Lucas): "olfato" rastrea dos veces al día, "piel_dura" le hacen menos daño.
func dog_learn(skill: String) -> void:
	if not has_dog():
		return
	var sk: Array = dog.get("skills", [])
	if not skill in sk:
		sk.append(skill)
	dog["skills"] = sk
	message.emit("%s ha aprendido algo nuevo" % str(dog.get("name", "Tu perro")))


func dog_has(skill: String) -> bool:
	return has_dog() and skill in dog.get("skills", [])


func has_horse() -> bool:
	return not horse.is_empty()


func horse_mounted() -> bool:
	return has_horse() and bool(horse.get("mounted", false))


func horse_here(map_id: String) -> bool:
	return has_horse() and str(horse.get("where", "")) == map_id


## Coger un caballo de la cuadra (el de la capa `coat`). Pide confianza con el poblado.
func take_horse(coat: int, map_id: String, town := "atalaya") -> String:
	var need := int(DB.bal("horse_trust", 20))
	if trust_of(town) < need:
		return "Necesitas confianza %d con %s (tienes %d)" % [need, str(DB.world_map.get(town, {}).get("name", town)), trust_of(town)]
	if has_horse() and str(horse.get("where", "")) != "stable":
		return "Ya tienes un caballo contigo"
	if not has_horse():
		var n := int(DB.bal("horse_slots", 12))
		var sl: Array = []
		sl.resize(n)
		horse = {"name": HORSE_NAMES[posmod(coat, HORSE_NAMES.size())], "coat": coat, "health": 100.0, "food": 100.0,
			"water": 100.0, "energy": 100.0, "slots": sl, "where": map_id, "mounted": false}
	else:
		horse["where"] = map_id
	message.emit("%s viene contigo" % str(horse["name"]))
	inventory_changed.emit()
	return ""


## Mandarlo a su cuadra (con lo que lleve en las alforjas): allí come, bebe y descansa.
func horse_to_stable() -> void:
	if not has_horse():
		return
	horse["mounted"] = false
	horse["where"] = "stable"
	message.emit("%s vuelve a la cuadra de La Atalaya" % str(horse["name"]))
	inventory_changed.emit()


func horse_stat(k: String) -> float:
	return float(horse.get(k, 0.0)) if has_horse() else 0.0


## Hambre y sed van bajando; en la cuadra se recupera todo. Sin comida o agua pierde vida y,
## si se queda sin vida, se escapa a la cuadra.
func horse_tick(delta: float) -> void:
	if not has_horse():
		return
	if str(horse.get("where", "")) == "stable":
		var r := float(DB.bal("horse_stable_regen", 0.5)) * delta
		for k in ["health", "food", "water", "energy"]:
			horse[k] = minf(float(horse[k]) + r, 100.0)
		return
	horse["food"] = maxf(float(horse["food"]) - delta / float(DB.bal("horse_food_decay", 45.0)), 0.0)
	horse["water"] = maxf(float(horse["water"]) - delta / float(DB.bal("horse_water_decay", 32.0)), 0.0)
	if float(horse["food"]) <= 0.0 or float(horse["water"]) <= 0.0:
		horse["health"] = maxf(float(horse["health"]) - delta * float(DB.bal("horse_starve_damage", 0.4)), 0.0)
		if float(horse["health"]) <= 0.0:
			horse["health"] = 30.0
			horse_to_stable()
			message.emit("%s estaba agotado y ha vuelto solo a la cuadra" % str(horse["name"]))
	elif float(horse["health"]) < 100.0:
		horse["health"] = minf(float(horse["health"]) + delta * 0.05, 100.0)


## Gasto o descanso de la energía: montado y moviéndose gasta (galopando, el doble); si no, se recupera.
func horse_energy(delta: float, moving: bool, gallop: bool) -> void:
	if not has_horse():
		return
	if horse_mounted() and moving:
		horse["energy"] = maxf(float(horse["energy"]) - delta * float(DB.bal("horse_energy_drain", 1.2)) * (2.2 if gallop else 1.0), 0.0)
	else:
		horse["energy"] = minf(float(horse["energy"]) + delta * float(DB.bal("horse_energy_regen", 2.0)), 100.0)


## Velocidad montado: el caballo va mucho más rápido, y agotado solo un poco más que a pie.
func horse_speed_mult(gallop: bool) -> float:
	if float(horse.get("energy", 0.0)) <= 0.0:
		return float(DB.bal("horse_tired_mult", 1.1))
	return float(DB.bal("horse_speed", 1.7)) * (float(DB.bal("horse_gallop", 1.35)) if gallop else 1.0)


## Dar de comer (o de beber): lo primero que tengas en la mochila de su tabla. Devuelve el mensaje.
func horse_give(kind: String) -> String:
	if not has_horse():
		return ""
	var table: Dictionary = DB.bal("horse_food" if kind == "food" else "horse_drink", {})
	var stat := "food" if kind == "food" else "water"
	if float(horse[stat]) >= 99.5:
		return "%s no quiere más" % str(horse["name"])
	for id in table:
		if count(str(id)) > 0:
			remove_item(str(id), 1)
			var empty := str(DB.item(str(id)).get("empty", ""))
			if empty != "":
				add_item(empty, 1)
			horse[stat] = minf(float(horse[stat]) + float(table[id]), 100.0)
			inventory_changed.emit()
			return "%s: %s (+%d %s)" % [str(horse["name"]), DB.item_name(str(id)).to_lower(), int(table[id]), "hambre" if kind == "food" else "sed"]
	var names: Array = []
	for id in table:
		names.append(DB.item_name(str(id)).to_lower())
	return "No llevas nada para %s: %s" % ["darle de comer" if kind == "food" else "darle de beber", ", ".join(names)]


## Alforjas: de la mochila al caballo (juntando montones) y al revés.
func horse_put(i: int) -> void:
	if not has_horse() or i < 0 or i >= slots.size() or slots[i] == null:
		return
	var it: Dictionary = slots[i]
	var hs: Array = horse["slots"]
	var left := int(it["qty"])
	var mx := DB.stack_size(str(it["id"]))
	for k in hs.size():
		if left <= 0:
			break
		if hs[k] != null and str(hs[k]["id"]) == str(it["id"]) and not it.has("dur") and int(hs[k]["qty"]) < mx:
			var n := mini(mx - int(hs[k]["qty"]), left)
			hs[k]["qty"] = int(hs[k]["qty"]) + n
			left -= n
	for k in hs.size():
		if left <= 0:
			break
		if hs[k] == null:
			var cp: Dictionary = it.duplicate()
			cp["qty"] = left
			hs[k] = cp
			left = 0
	if left == int(it["qty"]):
		message.emit("Las alforjas están llenas")
		return
	if left > 0:
		it["qty"] = left
	else:
		slots[i] = null
	inventory_changed.emit()


func horse_take(k: int) -> void:
	if not has_horse():
		return
	var hs: Array = horse["slots"]
	if k < 0 or k >= hs.size() or hs[k] == null:
		return
	var it: Dictionary = hs[k]
	var left := add_item(str(it["id"]), int(it["qty"]), int(it.get("dur", -1)), float(it.get("rot", -1.0)))
	if left >= int(it["qty"]):
		message.emit("No cabe en la mochila")
		return
	if left > 0:
		it["qty"] = left
	else:
		hs[k] = null
	inventory_changed.emit()


# ------------------------------------------------------------------ encuentros (data/events.json)

## "ready" si toca que aparezca al entrar en `map_id`, "" si no. Cuenta las entradas que faltan.
func event_check(id: String, map_id: String) -> bool:
	var e: Dictionary = DB.events.get(id, {})
	if e.is_empty() or not map_id in e.get("zones", []):
		return false
	var st: Dictionary = events.get(id, {})
	if bool(st.get("done", false)):
		return false
	var need: Dictionary = e.get("needs", {})
	if need.has("trust_max") and trust_of(str(e.get("town", ""))) > int(need["trust_max"]):
		return false
	if map_pieces < int(need.get("map_pieces", 0)):
		return false
	if need.has("visited") and not visited.has(str(need["visited"])):
		return false   # Nico no sale hasta que hayas pisado La Atalaya (y oído los gritos)
	if int(st.get("wait", 0)) > 0:
		st["wait"] = int(st["wait"]) - 1
		events[id] = st
		return false
	return true


## Murieron sin que los salvaras: vuelven a aparecer a la tercera vez que entres en una de sus zonas.
func event_fail(id: String) -> void:
	events[id] = {"done": false, "wait": int(DB.events.get(id, {}).get("retry_visits", 3)) - 1}


func event_done(id: String) -> void:
	events[id] = {"done": true}
	for mid in active_missions():   # el aviso de ese encuentro (en las misiones del mapa) se cumple solo
		var m: Dictionary = DB.missions[mid]
		if str(m.get("type", "")) == "event" and str(m.get("event", "")) == id:
			deliver_mission(mid)


## ¿Se puede dar ya el aviso de este encuentro (gritos)? Igual que event_check pero sin mirar la zona ni las esperas.
func event_alert_due(id: String) -> bool:
	var e: Dictionary = DB.events.get(id, {})
	if e.is_empty() or not e.has("alert") or bool(events.get(id, {}).get("done", false)) or events.has("aviso|" + id):
		return false
	var need: Dictionary = e.get("needs", {})
	if need.has("trust_max") and trust_of(str(e.get("town", ""))) > int(need["trust_max"]):
		return false
	return map_pieces >= int(need.get("map_pieces", 0))
