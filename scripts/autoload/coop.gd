extends Node
## Juego con un amigo en tiempo real (fase 1), por Firebase Realtime Database (sin servidor propio):
##   /rooms/<sala>               {host: uid, t}
##   /rooms/<sala>/players/<uid> estado de cada jugador ~6 veces por segundo: nombre, código de invitación, zona,
##                               posición y giro, si se mueve o golpea, arma en la mano, vida, nivel, aspecto, último mensaje
##   /rooms/<sala>/gifts/<uid>/<id> regalos pendientes {from, name, id, qty}
## Cada uno juega su propio mundo; cuando estáis en la misma zona veis al otro (world crea un `Companion`).
## Las conexiones van por HTTPClient con keep-alive (sin un apretón TLS por petición). En pruebas el «transporte» es
## un diccionario en memoria (`fake`), compartido por dos instancias para simular a los dos jugadores.
## Validar amigo (logro Amistad): el invitado, tras MIN_TOGETHER s jugando en la misma sala que quien le invitó,
## escribe /invites/<código>/<uid> (las reglas comprueban que el que invitó está en esa sala).

signal room_changed
signal friend_said(name: String, msg: String)
signal vote_changed              # alguien propone viajar (o se cancela)
signal cfg_changed               # el anfitrión cambió los ajustes de la sala
signal host_seen(state: Dictionary)   # el invitado ve por primera vez al anfitrión: va a su lado

const SEND_EVERY := 0.17
const GET_EVERY := 0.17
const GIFTS_EVERY := 2.5
const GONE_AFTER := 12.0          # s sin que cambie su sello: se ha ido
const MIN_TOGETHER := 600.0       # s jugando juntos para validar la invitación
const QUICK := ["¡Hola!", "¡Ven aquí!", "¡Cuidado!", "¡Gracias!", "Te sigo", "Necesito ayuda", "Vamos al refugio", "¡Buena!"]
const CODE_CHARS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const META_EVERY := 1.0           # ajustes, progreso del anfitrión, votación de viaje y misiones de la sala
const REQ_EVERY := 1.2            # peticiones a tu refugio (coger, dejar, construir) y golpes (fuego amigo)
const SNAP_EVERY := 1.0           # mira si tu refugio ha cambiado (y manda la foto nueva para los que lo visitan)
const REQ_KEEP := 5.0             # s que va una petición dentro de tu estado (se repite hasta que el otro la ve)
const LOBBY_EVERY := 25.0         # salas públicas: anuncio
const PROG_EVERY := 4.0           # el anfitrión manda su progreso
const VOTE_TIMEOUT := 60.0
const MAX_PLAYERS := 4
const STORAGE := ["no", "mirar", "si"]
## Ajustes de la sala (los pone el anfitrión; todo apagado al crearla).
const CFG_DEFAULT := {"public": false, "ff": false, "storage": "no", "build": false}
## Lo que el invitado toma prestado del anfitrión mientras está en la sala (mapa, zonas, misiones…).
const SHARED := ["map_pieces", "visited", "repairs", "rail", "cleared", "missions", "trust"]

var room := ""
var is_host := false
var uid := ""
var players: Dictionary = {}      # uid -> estado (los otros)
var seen_t: Dictionary = {}       # uid -> [último sello, hora local en que cambió]
var together := 0.0
var validated := false
var status := ""
var fake = null                   # pruebas: Dictionary compartido que hace de base de datos
var cfg: Dictionary = CFG_DEFAULT.duplicate()
var host_uid := ""
var vote: Dictionary = {}         # {id, dest, by, name, cost, t, yes: {uid: bool}, go}
var backup: Dictionary = {}       # invitado: su propio progreso, guardado mientras usa el del anfitrión
var bases: Dictionary = {}        # fotos de refugios de la sala (uid -> lista de piezas)
var _prog: Dictionary = {}       # último progreso recibido del anfitrión
var _outbox: Array = []           # peticiones que van en mi estado (llegan en ~0,2 s): golpes, cofres, obras
var _handled: Dictionary = {}     # "uid|id" -> hora: peticiones ya hechas
var _req_n := 0
var _bv_loaded: Dictionary = {}   # versión de la foto de cada refugio que tengo montada
var _fetching := false
var pending_builds: Array = []    # obras que han pedido otros en tu refugio mientras no estabas en él
var _vote_done := ""
var _done_seen: Dictionary = {}
var _joined_at := 0.0
var _met_host := false
var _meta_t := 0.0
var _req_t := 0.0
var _snap_t := 0.0
var _lobby_t := 0.0
var _prog_t := 0.0
var _snap_sent := ""
var _snap_going := ""
var _penal_sent := ""             # versión de las defensas del penal subidas (anfitrión)
var _penal_loaded := ""
var say_msg := ""
var say_t := 0.0
var _send_t := 0.0
var _get_t := 0.0
var _gift_t := 0.0
var _stamp := 0
var _conn_send: _Conn
var _conn_get: _Conn
var _token := ""
var _token_t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func online() -> bool:
	return fake != null or Cloud.configured()


func in_room() -> bool:
	return room != ""


## El otro jugador de la sala (estado) o {} si no hay nadie.
func friend() -> Dictionary:
	for u in players:
		return players[u]
	return {}


func friend_uid() -> String:
	for u in players:
		return u
	return ""


static func new_code() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var c := ""
	for i in 6:
		c += CODE_CHARS[rng.randi_range(0, CODE_CHARS.length() - 1)]
	return c


# ------------------------------------------------------------ sala

func create_room() -> String:
	if not online():
		return "Falta configurar Firebase"
	if not await _auth():
		return "Sin conexión"
	for attempt in 4:
		var code := new_code()
		var r: Array = await _req(HTTPClient.METHOD_GET, "rooms/%s/host" % code)
		if int(r[0]) == 200 and str(r[1]).strip_edges() == "null":
			cfg = CFG_DEFAULT.duplicate()
			var w: Array = await _req(HTTPClient.METHOD_PUT, "rooms/%s" % code, {"host": uid, "t": Time.get_unix_time_from_system(),
				"players": {uid: my_state()}, "meta": {"cfg": cfg}})
			if int(w[0]) != 200:
				return "No se pudo crear la sala (%d)" % int(w[0])
			_enter(code, true)
			return ""
	return "No se pudo crear la sala"


func join_room(code: String) -> String:
	code = code.strip_edges().to_upper()
	if code.length() != 6:
		return "El código de la sala tiene 6 letras y números"
	if not online():
		return "Falta configurar Firebase"
	if not await _auth():
		return "Sin conexión"
	var r: Array = await _req(HTTPClient.METHOD_GET, "rooms/%s" % code)
	var d = JSON.parse_string(str(r[1])) if int(r[0]) == 200 else null
	if not d is Dictionary:
		return "Esa sala no existe"
	var others := 0
	for u in (d.get("players", {}) as Dictionary):
		if u != uid and Time.get_unix_time_from_system() - float(d["players"][u].get("w", 0.0)) < 60.0:
			others += 1
	if others >= MAX_PLAYERS - 1:
		return "La sala está llena"
	host_uid = str(d.get("host", ""))
	if (d.get("meta", {}) as Dictionary).get("cfg") is Dictionary:
		cfg = CFG_DEFAULT.merged(d["meta"]["cfg"], true)
	var w: Array = await _req(HTTPClient.METHOD_PUT, "rooms/%s/players/%s" % [code, uid], my_state())
	if int(w[0]) != 200:
		return "No se pudo entrar (%d)" % int(w[0])
	_enter(code, false)
	return ""


func leave_room() -> void:
	if room == "":
		return
	var code := room
	var host := is_host
	room = ""
	players.clear()
	seen_t.clear()
	status = ""
	_restore_own()
	vote = {}
	bases.clear()
	_go_home()
	room_changed.emit()
	if host:
		# primero lo que depende de la sala (las reglas miran quién es el anfitrión), luego la sala
		await _req(HTTPClient.METHOD_DELETE, "lobby/%s" % code)
		await _req(HTTPClient.METHOD_DELETE, "basesnap/%s" % code)
		await _req(HTTPClient.METHOD_DELETE, "rooms/%s" % code)
	else:
		await _req(HTTPClient.METHOD_DELETE, "rooms/%s/players/%s" % [code, uid])
		await _req(HTTPClient.METHOD_DELETE, "basesnap/%s/%s" % [code, uid])
	GS.trace("cooperativo: fuera de la sala %s" % code)


## Fuera de la sala: si estabas en el refugio de otro, vuelves al tuyo (donde lo dejaste).
func _go_home() -> void:
	var vw := get_tree().get_first_node_in_group("world") if is_inside_tree() else null
	if vw and vw.map_id == "refugio" and vw._visiting != "":
		vw.go_floor("refugio", Vector3.INF, "")
	GS.visit_base = ""
	GS.visit_pos = null


## El anfitrión ha cerrado la sala.
func _closed() -> void:
	GS.message.emit("La sala se ha cerrado")
	room = ""
	players.clear()
	seen_t.clear()
	_restore_own()
	vote = {}
	bases.clear()
	_go_home()
	room_changed.emit()


func _enter(code: String, host: bool) -> void:
	room = code
	is_host = host
	if host:
		host_uid = uid
	players.clear()
	seen_t.clear()
	together = 0.0
	vote = {}
	_vote_done = ""
	_done_seen = {}
	_met_host = host
	_joined_at = Time.get_unix_time_from_system()
	_meta_t = 0.0
	_snap_t = 0.0
	_lobby_t = 0.0
	_snap_sent = ""
	status = "Sala %s" % code
	GS.trace("cooperativo: en la sala %s (%s)" % [code, "anfitrión" if host else "invitado"])
	room_changed.emit()


# ------------------------------------------------------------ estado

## Lo que ve el otro de mí.
func my_state() -> Dictionary:
	_stamp += 1
	var w := get_tree().get_first_node_in_group("world") if is_inside_tree() else null
	var p := Vector3.ZERO
	var ry := 0.0
	var moving := 0.0
	var act := 0
	if w and w.player:
		p = w.player.global_position
		var f: Vector3 = w.player.facing()
		ry = atan2(-f.x, -f.z)
		moving = Vector2(w.player.velocity.x, w.player.velocity.z).length()
		act = 1 if float(w.player.get("_swing_t")) >= 0.0 else 0
	var st := {"n": GS.player_name, "inv": Cloud.invite_code(), "z": zone_key(), "p": [snappedf(p.x, 0.01), snappedf(p.z, 0.01), snappedf(ry, 0.01), snappedf(p.y, 0.01)],
		"m": snappedf(moving, 0.1), "a": act, "h": str(GS.hand.get("id", "")) if GS.hand is Dictionary else "", "hp": int(GS.health), "lv": GS.level,
		"lk": GS.look, "of": GS.outfit, "tt": GS.title_name(), "fr": GS.frame_id if GS.frame_ok(GS.frame_id) else "madera", "k": _stamp, "w": Time.get_unix_time_from_system()}
	if say_msg != "" and Time.get_unix_time_from_system() - say_t < 8.0:
		st["s"] = {"m": say_msg, "t": say_t}
	if w and w.player and w.player.has_method("net_anim"):
		var an: Dictionary = w.player.net_anim()
		if not an.is_empty():
			st["an"] = an
	if w and w.player:
		st["v"] = [snappedf(w.player.velocity.x, 0.1), snappedf(w.player.velocity.z, 0.1)]
	var now := Time.get_unix_time_from_system()
	_outbox = _outbox.filter(func(q): return now - float(q["at"]) < REQ_KEEP)
	if not _outbox.is_empty():
		st["rq"] = _outbox
	if _snap_sent != "":
		st["bv"] = _snap_sent
	if is_host and w and w.has_method("mob_states") and _someone_here():   # las criaturas son las del anfitrión
		st["mb"] = w.mob_states()
	if GS.downed:
		st["dn"] = 1
	if is_host and w and w.get("prison") != null and w.prison != null:
		st["pe"] = w.prison.net()
		var rs = w.prison.reserve_list()
		if rs != null:
			st["rs"] = rs
	if _penal_sent != "":
		st["pv"] = _penal_sent
	return st


## ¿Hay alguien de la sala en mi misma zona?
func _someone_here() -> bool:
	var z := zone_key()
	for u in players:
		if str(players[u].get("z", "")) == z:
			return true
	return false


## Invitado en la misma zona que el anfitrión: las criaturas las manda él.
func mobs_from_host() -> bool:
	return is_guest() and players.has(host_uid) and str(players[host_uid].get("z", "")) == zone_key()


## Golpe a una criatura del anfitrión (copia en mi partida).
func mob_hit(id: int, dmg: float) -> void:
	send_req(host_uid, {"t": "mhit", "id": id, "dmg": snappedf(dmg, 0.1)})


## Aplica lo que llega de la sala (sin mí). Devuelve los uid que están.
func apply_players(d: Dictionary) -> Array:
	var now := Time.get_ticks_msec() / 1000.0
	var present: Array = []
	for u in d:
		if u == uid or not d[u] is Dictionary:
			continue
		var st: Dictionary = d[u]
		var k := int(st.get("k", 0))
		var prev: Array = seen_t.get(u, [-1, now])
		if k != int(prev[0]):
			seen_t[u] = [k, now]
			# mensaje nuevo
			var s: Dictionary = st.get("s", {})
			var old_s: Dictionary = players.get(u, {}).get("s", {})
			if not s.is_empty() and float(s.get("t", 0)) != float(old_s.get("t", -1)):
				friend_said.emit(str(st.get("n", "Amigo")), str(s.get("m", "")))
				GS.message.emit("%s: %s" % [str(st.get("n", "Amigo")), str(s.get("m", ""))])
		if now - float(seen_t[u][1]) > GONE_AFTER:
			players.erase(u)
			continue
		if not players.has(u):
			GS.message.emit("%s se ha unido a la sala" % str(st.get("n", "Tu amigo")))
			_join_notice(str(st.get("n", "Tu amigo")))
		if u == host_uid and not _met_host:
			_met_host = true
			host_seen.emit(st)
		players[u] = st
		present.append(u)
		for q in st.get("rq", []):
			if q is Dictionary and str(q.get("to", "")) == uid:
				var hk := "%s|%s" % [u, str(q.get("i", ""))]
				if not _handled.has(hk):
					_handled[hk] = now
					var q2: Dictionary = q.duplicate()
					q2["from"] = u
					q2["name"] = str(st.get("n", "Amigo"))
					handle_req(q2)
		if u == host_uid and st.has("pe"):   # motín en el penal: el invitado sigue al anfitrión
			var wp := get_tree().get_first_node_in_group("world") if is_inside_tree() else null
			if wp and wp.prison and str(st.get("z", "")) == zone_key():
				wp.prison.net_apply(st["pe"])
				if st.has("rs"):
					wp.prison.reserve_apply(st["rs"])
		if u == host_uid and st.has("mb") and mobs_from_host():
			var w := get_tree().get_first_node_in_group("world") if is_inside_tree() else null
			if w and w.has_method("sync_mobs"):
				w.sync_mobs(st["mb"])
	for hk in _handled.keys():
		if now - float(_handled[hk]) > 60.0:
			_handled.erase(hk)
	for u in players.keys():
		if not u in present:
			GS.message.emit("%s se ha ido" % str(players[u].get("n", "Tu amigo")))
			players.erase(u)
	return present


## Aviso grande cuando entra alguien en la sala (y, si se puede, el motín del penal).
func _join_notice(nm: String) -> void:
	SFX.play("nivel", -8.0)
	var w := get_tree().get_first_node_in_group("world") if is_inside_tree() else null
	if w and w.hud and w.hud.has_method("show_join"):
		var sub := ""
		if is_host and PrisonEvent.can_start() == "":
			sub = "Motín en el Penal disponible: JUGAR CON AMIGO > MOTÍN EN EL PENAL"
		w.hud.show_join("%s HA ENTRADO EN LA SALA" % nm.to_upper(), sub)


func say(i: int) -> void:
	if i < 0 or i >= QUICK.size():
		return
	say_msg = QUICK[i]
	say_t = Time.get_unix_time_from_system()
	var w := get_tree().get_first_node_in_group("world")
	if w and w.player and w.player.has_method("say"):
		w.player.say(say_msg, 3.0)
	_send_t = 0.0


# ------------------------------------------------------------ regalos

## Regala parte de un montón de la mochila al amigo de la sala. "" si se envió.
func gift(slot: int, qty: int) -> String:
	var fu := friend_uid()
	if room == "" or fu == "":
		return "No hay nadie en la sala"
	var st = GS.slots[slot] if slot >= 0 and slot < GS.slots.size() else null
	if st == null:
		return "Nada que regalar"
	var id := str(st["id"])
	qty = clampi(qty, 1, int(st.get("qty", 1)))
	GS.remove_item(id, qty)
	var gid := "%d%04d" % [int(Time.get_unix_time_from_system() * 1000.0), randi() % 10000]
	var r: Array = await _req(HTTPClient.METHOD_PUT, "rooms/%s/gifts/%s/%s" % [room, fu, gid], {"from": uid, "name": GS.player_name, "id": id, "qty": qty})
	if int(r[0]) != 200:
		GS.add_item(id, qty)   # no llegó: se devuelve
		return "No se pudo enviar el regalo"
	GS.message.emit("Has regalado %d de %s a %s" % [qty, DB.item_name(id), str(friend().get("n", "tu amigo"))])
	return ""


## Recoge los regalos que te han hecho (primero los borra de la sala; si no se puede, no los da: nada se duplica).
func claim_gifts() -> int:
	if room == "":
		return 0
	var r: Array = await _req(HTTPClient.METHOD_GET, "rooms/%s/gifts/%s" % [room, uid])
	var d = JSON.parse_string(str(r[1])) if int(r[0]) == 200 else null
	if not d is Dictionary:
		return 0
	var n := 0
	for gid in d:
		var g: Dictionary = d[gid]
		var del: Array = await _req(HTTPClient.METHOD_DELETE, "rooms/%s/gifts/%s/%s" % [room, uid, gid])
		if int(del[0]) != 200:
			continue
		var qty := int(g["qty"])
		if Calendar.coop_weekend():   # fin de semana cooperativo: los regalos llegan dobles
			qty *= int(DB.calendar.get("coop_weekend", {}).get("gift_mult", 2))
		g["qty"] = qty
		var left := GS.add_item(str(g["id"]), qty)
		if left > 0:
			var w := get_tree().get_first_node_in_group("world")
			if w:
				w.spawn_bag(w.player.global_position + Vector3(1.0, 0, 0.5), [{"id": str(g["id"]), "qty": left}], false)
		GS.message.emit("%s te ha regalado %d de %s" % [str(g.get("name", "Tu amigo")), int(g["qty"]), DB.item_name(str(g["id"]))])
		n += 1
	return n


# ------------------------------------------------------------ bucle

func _process(delta: float) -> void:
	if room == "":
		return
	_send_t -= delta
	_get_t -= delta
	_gift_t -= delta
	if _send_t <= 0.0 and (_conn_send == null or _conn_send.idle()) :
		_send_t = SEND_EVERY
		_send_state()
	if _get_t <= 0.0 and (_conn_get == null or _conn_get.idle()):
		_get_t = GET_EVERY
		_poll_players()
	if _gift_t <= 0.0:
		_gift_t = GIFTS_EVERY
		claim_gifts()
	_meta_t -= delta
	if _meta_t <= 0.0:
		_meta_t = META_EVERY
		poll_meta()
	_snap_t -= delta
	if _snap_t <= 0.0:
		_snap_t = SNAP_EVERY
		push_snapshot()
		_check_visit_base()
		push_penal()
		_check_penal()
	if is_host:
		_prog_t -= delta
		if _prog_t <= 0.0:
			_prog_t = PROG_EVERY
			push_progress()
		_lobby_t -= delta
		if _lobby_t <= 0.0:
			_lobby_t = LOBBY_EVERY
			update_lobby()
		_check_vote()
	if _conn_send:
		_conn_send.poll()
	if _conn_get:
		_conn_get.poll()
	# jugando juntos: cuenta para validar la invitación
	var f := friend()
	if not f.is_empty():
		together += delta
		if not validated and together >= MIN_TOGETHER and Cloud.invited_by() != "" and str(f.get("inv", "")) == Cloud.invited_by():
			validated = true
			Cloud.validate_invite_with(get_tree(), room, friend_uid())


func _send_state() -> void:
	await _req(HTTPClient.METHOD_PUT, "rooms/%s/players/%s" % [room, uid], my_state(), _conn_send_get())


func _poll_players() -> void:
	var code := room
	var r: Array = await _req(HTTPClient.METHOD_GET, "rooms/%s/players" % code, null, _conn_get_get())
	if code != room:
		return
	if int(r[0]) == 200:
		var d = JSON.parse_string(str(r[1]))
		if d is Dictionary:
			if not d.has(uid) and room != "":   # nos han sacado (el anfitrión cerró la sala)
				if not is_host:
					_closed()
					return
			apply_players(d)
		elif str(r[1]).strip_edges() == "null" and not is_host:
			_closed()


# ------------------------------------------------------------ zona, refugios y progreso compartido

## Zona en la que estoy, como la ven los demás: los refugios llevan el dueño ("refugio@<uid>").
func zone_key() -> String:
	if GS.current_map == "refugio":
		return "refugio@" + (GS.visit_base if GS.visit_base != "" else uid)
	return GS.current_map


func is_guest() -> bool:
	return in_room() and not is_host


## Nombre de alguien de la sala (o «tú»).
func name_of(u: String) -> String:
	if u == uid:
		return GS.player_name
	return str(players.get(u, {}).get("n", "Amigo"))


## Lo que el anfitrión comparte de su partida con los invitados.
func host_progress() -> Dictionary:
	var out := {}
	for k in SHARED:
		out[k] = GS.get(k)
	return out


func push_progress() -> void:
	if is_host and room != "":
		await _req(HTTPClient.METHOD_PUT, "rooms/%s/meta/prog" % room, host_progress())


## Invitado: usa el mapa, las zonas y las misiones del anfitrión (lo suyo queda guardado y vuelve al salir).
func apply_progress(p: Dictionary) -> void:
	if is_host or p.is_empty():
		return
	_prog = p
	if backup.is_empty():
		for k in SHARED:
			backup[k] = JSON.parse_string(JSON.stringify(GS.get(k)))
	for k in SHARED:
		if p.has(k):
			var v = p[k]
			if k == "map_pieces":
				v = int(v)
			elif not v is Dictionary:
				v = {}
			GS.set(k, v)


## Tras cargar la partida (cambio de zona) vuelve a poner el progreso del anfitrión.
func reapply() -> void:
	if is_host or _prog.is_empty():
		return
	for k in SHARED:
		if _prog.has(k):
			var v = _prog[k]
			GS.set(k, int(v) if k == "map_pieces" else (v if v is Dictionary else {}))


func _restore_own() -> void:
	if backup.is_empty():
		return
	for k in backup:
		var v = backup[k]
		GS.set(k, int(v) if k == "map_pieces" else v)
	backup = {}
	_prog = {}
	GS.inventory_changed.emit()


## Valor propio de un campo compartido (para guardar la partida del invitado sin mezclarla con la del anfitrión).
func own(k: String, current):
	return backup[k] if backup.has(k) else current


func set_cfg(k: String, v) -> void:
	if not is_host:
		return
	cfg[k] = v
	cfg_changed.emit()
	if room != "":
		await _req(HTTPClient.METHOD_PUT, "rooms/%s/meta/cfg" % room, cfg)
		if k == "public":
			update_lobby()


## Ajustes, progreso, misiones cumplidas y votación de viaje.
func poll_meta() -> void:
	var code := room
	if code == "":
		return
	var r: Array = await _req(HTTPClient.METHOD_GET, "rooms/%s/meta" % code)
	if code != room or int(r[0]) != 200:
		return
	var d = JSON.parse_string(str(r[1]))
	if not d is Dictionary:
		d = {}
	if not is_host and d.get("cfg") is Dictionary:
		var nc: Dictionary = CFG_DEFAULT.merged(d["cfg"], true)
		if nc != cfg:
			cfg = nc
			cfg_changed.emit()
	if not is_host and d.get("prog") is Dictionary:
		apply_progress(d["prog"])
	if not is_host and d.get("done") is Dictionary:
		for mid in d["done"]:
			var e: Dictionary = d["done"][mid]
			if _done_seen.has(mid) or float(e.get("t", 0.0)) < _joined_at:
				_done_seen[mid] = true
				continue
			_done_seen[mid] = true
			_share_reward(str(mid), e.get("reward", {}))
	var nv: Dictionary = d.get("vote", {}) if d.get("vote") is Dictionary else {}
	if nv.get("id", "") != vote.get("id", "") or nv.get("yes", {}) != vote.get("yes", {}) or nv.get("go", false) != vote.get("go", false):
		vote = nv
		vote_changed.emit()
	if not vote.is_empty() and bool(vote.get("go", false)) and str(vote["id"]) != _vote_done:
		_vote_done = str(vote["id"])
		_go_travel(str(vote["dest"]))


## Misión de la sala cumplida por el anfitrión: el invitado también cobra.
func _share_reward(mid: String, reward: Dictionary) -> void:
	for k in reward:
		if str(k) == "creditos":
			GS.add_credits(int(reward[k]))
		elif DB.items.has(str(k)):
			var left := GS.add_item(str(k), int(reward[k]))
			if left > 0:
				var w := get_tree().get_first_node_in_group("world")
				if w:
					w.spawn_bag(w.player.global_position + Vector3(0.8, 0, 0.6), [{"id": str(k), "qty": left}], false)
	GS.message.emit("Misión de la sala cumplida: %s" % str(DB.missions.get(mid, {}).get("title", mid)))


## El anfitrión avisa de cada misión que entrega (con su premio) para que los invitados cobren.
func mission_done(id: String) -> void:
	if is_host and room != "" and not players.is_empty():
		await _req(HTTPClient.METHOD_PUT, "rooms/%s/meta/done/%s" % [room, id], {"reward": DB.missions.get(id, {}).get("reward", {}),
			"t": Time.get_unix_time_from_system()})


# ------------------------------------------------------------ viajar todos juntos

## Proponer un viaje: todos tienen que aceptar (cada uno paga su energía). "" si se ha propuesto.
func propose_travel(dest: String, cost: int) -> String:
	if room == "" or players.is_empty():
		return "no"
	if not vote.is_empty() and not bool(vote.get("go", false)) and Time.get_unix_time_from_system() - float(vote.get("t", 0.0)) < VOTE_TIMEOUT:
		return "Ya hay un viaje propuesto"
	vote = {"id": "%d%03d" % [int(Time.get_unix_time_from_system()), randi() % 1000], "dest": dest, "by": uid, "name": GS.player_name,
		"cost": cost, "t": Time.get_unix_time_from_system(), "yes": {uid: true}, "go": false}
	vote_changed.emit()
	await _req(HTTPClient.METHOD_PUT, "rooms/%s/meta/vote" % room, vote)
	return ""


func answer_vote(yes: bool) -> void:
	if vote.is_empty() or room == "":
		return
	if yes and not GS.travel_energy_now() >= float(vote.get("cost", 0)):
		GS.message.emit("Te falta energía de viaje para ir")
		yes = false
	(vote["yes"] as Dictionary)[uid] = yes
	vote_changed.emit()
	await _req(HTTPClient.METHOD_PUT, "rooms/%s/meta/vote/yes/%s" % [room, uid], yes)


## Quien propuso (o el anfitrión) da la salida cuando han dicho que sí todos los que están; un no la cancela.
func _check_vote() -> void:
	if vote.is_empty() or bool(vote.get("go", false)) or room == "":
		return
	var yes: Dictionary = vote.get("yes", {})
	for u in yes:
		if not bool(yes[u]):
			GS.message.emit("%s no quiere ir" % name_of(str(u)))
			vote = {}
			vote_changed.emit()
			await _req(HTTPClient.METHOD_DELETE, "rooms/%s/meta/vote" % room)
			return
	if Time.get_unix_time_from_system() - float(vote.get("t", 0.0)) > VOTE_TIMEOUT:
		GS.message.emit("Nadie ha contestado: viaje cancelado")
		vote = {}
		vote_changed.emit()
		await _req(HTTPClient.METHOD_DELETE, "rooms/%s/meta/vote" % room)
		return
	var all := bool(yes.get(uid, false))   # el anfitrión y todos los que están en la sala
	for u in players:
		all = all and bool(yes.get(u, false))
	if all:
		vote["go"] = true
		await _req(HTTPClient.METHOD_PUT, "rooms/%s/meta/vote/go" % room, true)


func _go_travel(dest: String) -> void:
	var w := get_tree().get_first_node_in_group("world")
	if w == null:
		return
	if dest.begins_with("refugio@"):
		await fetch_snapshot(dest.trim_prefix("refugio@"))
	w.travel_now(dest)


# ------------------------------------------------------------ refugios de la sala

func own_base_list() -> Array:
	var w := get_tree().get_first_node_in_group("world")
	if w and w.map_id == "refugio" and GS.visit_base == "" and w.base:
		return w.base.to_list()
	return GS.maps_state.get("refugio", {}).get("base", [])


func push_snapshot(force := false) -> void:
	if room == "":
		return
	if players.is_empty() and not force:
		return
	var lst := own_base_list()
	if lst.is_empty() and _snap_sent != "":   # no estoy en mi refugio: la última foto sigue valiendo
		return
	var h := str(hash(JSON.stringify(lst)))
	if (h == _snap_sent or h == _snap_going) and not force:
		return
	_snap_going = h
	var r: Array = await _req(HTTPClient.METHOD_PUT, "basesnap/%s/%s" % [room, uid], {"n": GS.player_name, "base": lst})
	if int(r[0]) == 200:
		_snap_sent = h   # (la versión solo se anuncia cuando la foto ya está subida)
	_snap_going = ""


func fetch_snapshot(owner: String) -> Array:
	var r: Array = await _req(HTTPClient.METHOD_GET, "basesnap/%s/%s" % [room, owner])
	var d = JSON.parse_string(str(r[1])) if int(r[0]) == 200 else null
	bases[owner] = d.get("base", []) if d is Dictionary else []
	return bases[owner]


## Permisos de un invitado en un refugio que no es suyo: "no" | "mirar" | "si".
func storage_mode() -> String:
	return str(cfg.get("storage", "no")) if GS.visit_base != "" else "si"


func can_build_here() -> bool:
	return GS.visit_base == "" or is_host or bool(cfg.get("build", false))


# ------------------------------------------------------------ peticiones (al dueño del refugio)

func send_req(to: String, d: Dictionary) -> void:
	if room == "" or to == "":
		return
	_req_n += 1
	d["to"] = to
	d["i"] = "%d-%d" % [int(Time.get_unix_time_from_system()) % 100000, _req_n]
	d["at"] = Time.get_unix_time_from_system()
	_outbox.append(d)


## Lo que te piden: golpes de fuego amigo, bajas para tus misiones, coger o dejar en tus cofres y obras en tu refugio.
func handle_req(q: Dictionary) -> void:
	var w := get_tree().get_first_node_in_group("world")
	match str(q.get("t", "")):
		"hit":
			if bool(cfg.get("ff", false)) and w and not GS.dead:
				w.hurt_player(float(q.get("dmg", 0.0)), "%s te ha dado" % str(q.get("name", "")))
		"revive":   # un compañero te levanta (motín del penal)
			if w and w.get("prison") != null and w.prison != null:
				w.prison.revived_by(str(q.get("name", "Tu compañero")))
		"barr":   # un invitado ha atrancado, reforzado o quitado una barricada del pabellón
			if is_host and w and w.get("prison") != null and w.prison != null:
				w.prison.barricade_remote(int(q.get("b", -1)), str(q.get("op", "")))   # "i" es el id de la petición
		"trap":   # un invitado pone una trampa o mina en el motín
			if is_host and w and w.get("prison") != null and w.prison != null:
				w.prison.trap_remote(q)
		"untrap":   # un invitado recoge o desarma una
			if is_host and w and w.get("prison") != null and w.prison != null:
				w.prison.untrap_remote(int(q.get("id", 0)))
		"det":   # un invitado toca DETONAR
			if is_host and w and w.has_method("detonate_for"):
				w.detonate_for(str(q.get("own", "")))
		"gen":   # un invitado ha reparado el generador del penal
			if is_host and w and w.get("prison") != null and w.prison != null:
				w.prison._set_gen(true)
		"mob":   # te ha golpeado una criatura del anfitrión
			if w and not GS.dead:
				GS.hit(float(q.get("dmg", 0.0)))
				if q.has("poison"):
					GS.poison_for(float(q["poison"]))
				if q.has("rad"):
					GS.rad = minf(GS.rad + float(q["rad"]) * (1.0 - GS.rad_protection()), 100.0)
				if w.player and w.player.has_method("hurt_flash"):
					w.player.hurt_flash()
		"mhit":   # un invitado golpea a una de mis criaturas
			if is_host and w and w.has_method("mob_by_id"):
				var c = w.mob_by_id(int(q.get("id", 0)))
				if c and c.hp > 0.0:
					c.take_damage(float(q.get("dmg", 0.0)), false, false, "")
		"kill":
			if is_host:
				GS.mission_kill(str(q.get("map", "")), str(q.get("kind", "")))
		"give":   # lo que has cogido de su cofre (o lo que no cabía en él)
			var lft := GS.add_item(str(q.get("id", "")), int(q.get("qty", 0)))
			if lft > 0 and w:
				w.spawn_bag(w.player.global_position + Vector3(0.8, 0, 0.5), [GS.make_item(str(q["id"]), lft)], true)
			GS.message.emit("+%d %s" % [int(q.get("qty", 0)), DB.item_name(str(q.get("id", "")))])
		"take":
			var got := _chest_take(str(q.get("key", "")), int(q.get("slot", -1)), str(q.get("id", "")), int(q.get("qty", 0)))
			if got > 0:
				send_req(str(q["from"]), {"t": "give", "id": str(q["id"]), "qty": got})
		"put":
			var left := _chest_put(str(q.get("key", "")), str(q.get("id", "")), int(q.get("qty", 0)))
			if left > 0:   # no cabía: se le devuelve
				send_req(str(q["from"]), {"t": "give", "id": str(q["id"]), "qty": left})
		"build", "bop":
			if w and w.map_id == "penal" and str(q.get("z", "")) == "penal" and is_host and w.base:   # defensas del penal
				apply_bop(w, q)
				push_penal.call_deferred()
			elif w and w.map_id == "refugio" and GS.visit_base == "" and w.base:
				apply_bop(w, q)
				push_snapshot.call_deferred()
			else:
				pending_builds.append(q)


## Obra que ha hecho otro de la sala en tu refugio (ya la pagó él): poner, mejorar, reparar o desmontar.
func apply_bop(w: Node, q: Dictionary) -> void:
	var b = w.base
	var m := str(q.get("m", "place"))
	var c := Vector2i(int(q.get("c", [0, 0])[0]), int(q.get("c", [0, 0])[1]))
	var side := int(q.get("side", 0))
	GS.remote_apply = true
	var n: Node3D = null if m in ["place", "upgrade_all", "repair_all"] else b.target_at(c, side)
	match m:
		"place":
			b.place_remote(str(q["id"]), c, side, int(q.get("rot", 0)))
		"upgrade":
			if n:
				b.upgrade(n)
		"upgrade_all":
			b.upgrade_all()
		"repair":
			if n and n.is_in_group("structure"):
				b.repair(n)
		"repair_all":
			b.repair_all()
		"demolish":
			if n and n.is_in_group("structure"):
				b.demolish(n)
	GS.remote_apply = false
	GS.message.emit("%s ha hecho obra en tu refugio" % str(q.get("name", "")))


## Anfitrión en el penal: sube las defensas cuando cambian (los invitados las montan con su versión, "pv").
func push_penal() -> void:
	var w := get_tree().get_first_node_in_group("world") if is_inside_tree() else null
	if not is_host or players.is_empty() or w == null or w.map_id != "penal" or w.base == null:
		return
	var lst: Array = w.base.to_list()
	var h := str(hash(JSON.stringify(lst)))
	if h == _penal_sent or h == _snap_going:
		return
	_snap_going = h
	var r: Array = await _req(HTTPClient.METHOD_PUT, "basesnap/%s/penal" % room, {"n": "penal", "base": lst})
	if int(r[0]) == 200:
		_penal_sent = h
	_snap_going = ""


## Invitado en el penal: si cambian las defensas del anfitrión, se vuelven a montar.
func _check_penal() -> void:
	var w := get_tree().get_first_node_in_group("world") if is_inside_tree() else null
	if not is_guest() or _fetching or w == null or w.map_id != "penal" or not players.has(host_uid):
		return
	var pv := str(players[host_uid].get("pv", ""))
	if pv == "" or pv == _penal_loaded:
		return
	_fetching = true
	var r: Array = await _req(HTTPClient.METHOD_GET, "basesnap/%s/penal" % room)
	_fetching = false
	if int(r[0]) != 200:
		return
	var d = JSON.parse_string(str(r[1]))
	if d is Dictionary and w.map_id == "penal":
		_penal_loaded = pv
		w.load_shared_base(d.get("base", []))


## Visitando el refugio de otro: si su foto ha cambiado (ha construido alguien), se vuelve a montar.
func _check_visit_base() -> void:
	if GS.visit_base == "" or _fetching or not players.has(GS.visit_base):
		return
	var owner := GS.visit_base
	var bv := str(players[owner].get("bv", ""))
	if bv == "" or bv == str(_bv_loaded.get(owner, "")):
		return
	_fetching = true
	var lst: Array = await fetch_snapshot(owner)
	_fetching = false
	_bv_loaded[owner] = bv
	var w := get_tree().get_first_node_in_group("world")
	if w and GS.visit_base == owner and w._visiting == owner:
		w.load_visit_base(lst)


func _send_gift(to: String, id: String, qty: int, from_name: String) -> void:
	var gid := "%d%04d" % [int(Time.get_unix_time_from_system() * 1000.0), randi() % 10000]
	await _req(HTTPClient.METHOD_PUT, "rooms/%s/gifts/%s/%s" % [room, to, gid], {"from": uid, "name": from_name, "id": id, "qty": qty})


## El cofre de mi refugio con esa clave: la estación si estoy en él, o su copia guardada.
func _chest_storage(key: String) -> Array:
	for st in get_tree().get_nodes_in_group("station"):   # cajón de la reserva del penal (no va en el refugio)
		if str(st.get("key")) == key and not str(key).contains(","):
			return st.storage
	var w := get_tree().get_first_node_in_group("world")
	if w and w.map_id == "refugio" and GS.visit_base == "" and w.base and w.base.objects.has(key):
		return w.base.objects[key].storage
	for e in GS.maps_state.get("refugio", {}).get("base", []):
		if str(e.get("key", "")) == key and e.get("storage") is Array:
			return e["storage"]
	return []


func _chest_take(key: String, slot: int, id: String, qty: int) -> int:
	var st := _chest_storage(key)
	if slot < 0 or slot >= st.size() or st[slot] == null or str(st[slot]["id"]) != id:
		return 0
	var n := mini(qty, int(st[slot].get("qty", 1)))
	st[slot]["qty"] = int(st[slot].get("qty", 1)) - n
	if int(st[slot]["qty"]) <= 0:
		st[slot] = null
	GS.inventory_changed.emit()
	return n


func _chest_put(key: String, id: String, qty: int) -> int:
	var st := _chest_storage(key)
	var cap := int(DB.item(id).get("stack", 1))
	for i in st.size():
		if qty <= 0:
			break
		if st[i] != null and str(st[i]["id"]) == id and int(st[i].get("qty", 1)) < cap:
			var add := mini(cap - int(st[i]["qty"]), qty)
			st[i]["qty"] = int(st[i]["qty"]) + add
			qty -= add
	for i in st.size():
		if qty <= 0:
			break
		if st[i] == null:
			var add := mini(cap, qty)
			st[i] = {"id": id, "qty": add}
			qty -= add
	GS.inventory_changed.emit()
	return qty


## Fuego amigo: golpe a otro de la sala (le llega a él y se lo resta allí).
func hit(to: String, dmg: float) -> void:
	if bool(cfg.get("ff", false)):
		await send_req(to, {"t": "hit", "dmg": snappedf(dmg, 0.1)})


# ------------------------------------------------------------ salas públicas

func update_lobby() -> void:
	if not is_host or room == "":
		return
	if bool(cfg.get("public", false)):
		await _req(HTTPClient.METHOD_PUT, "lobby/%s" % room, {"n": GS.player_name, "lv": GS.level, "c": players.size() + 1,
			"t": Time.get_unix_time_from_system()})
	else:
		await _req(HTTPClient.METHOD_DELETE, "lobby/%s" % room)


## Salas públicas con sitio, las más recientes primero: [{code, n, lv, c}]
func list_lobby() -> Array:
	if not online() or not await _auth():
		return []
	var r: Array = await _req(HTTPClient.METHOD_GET, "lobby")
	var d = JSON.parse_string(str(r[1])) if int(r[0]) == 200 else null
	var out: Array = []
	if d is Dictionary:
		var now := Time.get_unix_time_from_system()
		for code in d:
			var e: Dictionary = d[code]
			if now - float(e.get("t", 0.0)) < LOBBY_EVERY * 3.0 and int(e.get("c", 1)) < MAX_PLAYERS and code != room:
				out.append({"code": code, "n": str(e.get("n", "")), "lv": int(e.get("lv", 1)), "c": int(e.get("c", 1)), "t": float(e.get("t", 0.0))})
	out.sort_custom(func(a, b): return a["t"] > b["t"])
	return out


# ------------------------------------------------------------ transporte

func _auth() -> bool:
	if fake != null:
		if uid == "":
			uid = "u" + str(randi() % 100000)
		return true
	_token = await Cloud.token(get_tree())
	uid = str(Cloud._load_state().get("uid", ""))
	_token_t = Time.get_unix_time_from_system()
	return _token != "" and uid != ""


func _conn_send_get() -> _Conn:
	if fake == null and _conn_send == null:
		_conn_send = _Conn.new(_host())
	return _conn_send


func _conn_get_get() -> _Conn:
	if fake == null and _conn_get == null:
		_conn_get = _Conn.new(_host())
	return _conn_get


func _host() -> String:
	return str(Cloud.config().get("database_url", "")).replace("https://", "").trim_suffix("/")


## Petición a la base de datos: [código, texto]. Con `fake` se resuelve en memoria; si no, por la conexión dada
## (keep-alive) o por Cloud._http.
func _req(method: int, path: String, body = null, conn: _Conn = null) -> Array:
	if fake != null:
		return _fake_req(method, path, body)
	if Time.get_unix_time_from_system() - _token_t > 3000.0:
		await _auth()
	var q := "/%s.json?auth=%s" % [path, _token]
	var payload := "" if body == null else JSON.stringify(body)
	if conn != null:
		return await conn.request(method, q, payload)
	return await Cloud._http(get_tree(), "https://" + _host() + q, method, payload)


func _fake_req(method: int, path: String, body) -> Array:
	var keys := path.split("/")
	var node = fake
	for k in keys.slice(0, keys.size() - 1):
		if not node is Dictionary:
			return [200, "null"]
		if not node.has(k):
			if method == HTTPClient.METHOD_GET or method == HTTPClient.METHOD_DELETE:
				return [200, "null"]
			node[k] = {}
		node = node[k]
	var last := keys[keys.size() - 1]
	match method:
		HTTPClient.METHOD_GET:
			return [200, JSON.stringify(node.get(last)) if node is Dictionary and node.has(last) else "null"]
		HTTPClient.METHOD_PUT:
			node[last] = JSON.parse_string(JSON.stringify(body))
			return [200, JSON.stringify(body)]
		HTTPClient.METHOD_DELETE:
			if node is Dictionary:
				node.erase(last)
			return [200, "null"]
	return [400, ""]


## Conexión HTTPS persistente: una petición cada vez, en cola; se reabre sola si se cae.
class _Conn:
	signal done(code: int, text: String)
	var http := HTTPClient.new()
	var host := ""
	var queue: Array = []
	var cur: Array = []
	var resp := PackedByteArray()
	var sent := false
	var started := 0.0

	func _init(h: String) -> void:
		host = h

	func idle() -> bool:
		return cur.is_empty() and queue.is_empty()

	func request(method: int, path: String, body: String) -> Array:
		var mine := [method, path, body, null]
		queue.append(mine)
		while true:
			var res = await done
			if res is Array and res[0] == mine:
				return [res[1], res[2]]
		return [0, ""]

	func poll() -> void:
		var st := http.get_status()
		if not cur.is_empty() and Time.get_ticks_msec() / 1000.0 - started > 8.0:   # atascada: se corta y se reabre
			http.close()
			_finish(0, "")
			return
		if st in [HTTPClient.STATUS_DISCONNECTED, HTTPClient.STATUS_CONNECTION_ERROR, HTTPClient.STATUS_CANT_CONNECT,
				HTTPClient.STATUS_CANT_RESOLVE, HTTPClient.STATUS_TLS_HANDSHAKE_ERROR]:
			if st != HTTPClient.STATUS_DISCONNECTED and not cur.is_empty():
				_finish(0, "")
			if cur.is_empty() and queue.is_empty():
				return
			http.connect_to_host(host, 443, TLSOptions.client())
			return
		http.poll()
		st = http.get_status()
		if st == HTTPClient.STATUS_BODY:
			var chunk := http.read_response_body_chunk()
			if chunk.size() > 0:
				resp.append_array(chunk)
			return
		if st == HTTPClient.STATUS_CONNECTED:
			if not cur.is_empty() and sent:
				_finish(http.get_response_code(), resp.get_string_from_utf8())
				return
			if cur.is_empty() and not queue.is_empty():
				cur = queue.pop_front()
				resp = PackedByteArray()
				sent = true
				started = Time.get_ticks_msec() / 1000.0
				var err := http.request(cur[0], cur[1], ["Content-Type: application/json", "Connection: keep-alive"], cur[2])
				if err != OK:
					_finish(0, "")

	func _finish(code: int, text: String) -> void:
		var c := cur
		cur = []
		sent = false
		done.emit([c, code, text])
