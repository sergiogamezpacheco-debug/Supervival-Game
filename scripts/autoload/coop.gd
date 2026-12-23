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

const SEND_EVERY := 0.17
const GET_EVERY := 0.17
const GIFTS_EVERY := 2.5
const GONE_AFTER := 12.0          # s sin que cambie su sello: se ha ido
const MIN_TOGETHER := 600.0       # s jugando juntos para validar la invitación
const QUICK := ["¡Hola!", "¡Ven aquí!", "¡Cuidado!", "¡Gracias!", "Te sigo", "Necesito ayuda", "Vamos al refugio", "¡Buena!"]
const CODE_CHARS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

var room := ""
var is_host := false
var uid := ""
var players: Dictionary = {}      # uid -> estado (los otros)
var seen_t: Dictionary = {}       # uid -> [último sello, hora local en que cambió]
var together := 0.0
var validated := false
var status := ""
var fake = null                   # pruebas: Dictionary compartido que hace de base de datos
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
			var w: Array = await _req(HTTPClient.METHOD_PUT, "rooms/%s" % code, {"host": uid, "t": Time.get_unix_time_from_system(),
				"players": {uid: my_state()}})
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
	if others >= 2:
		return "La sala está llena"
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
	room_changed.emit()
	if host:
		await _req(HTTPClient.METHOD_DELETE, "rooms/%s" % code)
	else:
		await _req(HTTPClient.METHOD_DELETE, "rooms/%s/players/%s" % [code, uid])
	GS.trace("cooperativo: fuera de la sala %s" % code)


func _enter(code: String, host: bool) -> void:
	room = code
	is_host = host
	players.clear()
	seen_t.clear()
	together = 0.0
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
	var st := {"n": GS.player_name, "inv": Cloud.invite_code(), "z": GS.current_map, "p": [snappedf(p.x, 0.01), snappedf(p.z, 0.01), snappedf(ry, 0.01)],
		"m": snappedf(moving, 0.1), "a": act, "h": str(GS.hand.get("id", "")) if GS.hand is Dictionary else "", "hp": int(GS.health), "lv": GS.level,
		"lk": GS.look, "of": GS.outfit, "tt": GS.title_name(), "fr": GS.frame_id if GS.frame_ok(GS.frame_id) else "madera", "k": _stamp, "w": Time.get_unix_time_from_system()}
	if say_msg != "" and Time.get_unix_time_from_system() - say_t < 8.0:
		st["s"] = {"m": say_msg, "t": say_t}
	return st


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
		players[u] = st
		present.append(u)
	for u in players.keys():
		if not u in present:
			GS.message.emit("%s se ha ido" % str(players[u].get("n", "Tu amigo")))
			players.erase(u)
	return present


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
					GS.message.emit("La sala se ha cerrado")
					room = ""
					players.clear()
					room_changed.emit()
					return
			apply_players(d)
		elif str(r[1]).strip_edges() == "null" and not is_host:
			GS.message.emit("La sala se ha cerrado")
			room = ""
			players.clear()
			room_changed.emit()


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
