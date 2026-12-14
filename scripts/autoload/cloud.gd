class_name Cloud
extends RefCounted
## Firebase sin servidor propio (plan gratuito Spark): usuario anónimo, registro de errores y guardado en la nube.
## La configuración va en data/info.json > "firebase" (project_id, api_key, database_url). Sin ella todo
## devuelve «Falta configurar Firebase» y el juego sigue igual. Reglas recomendadas en docs/firebase.md.
##   /logs/<id de jugador>/<marca>   registros enviados (escritura sí, lectura no)
##   /saves/<código de recuperación> partida en la nube (el código se apunta para recuperarla en otro móvil)

const STATE := "user://cloud.json"
const MAX_LOG := 60000
const AUTO_EVERY := 1200.0   # copia automática de la partida: como mucho cada 20 minutos (si ha cambiado)

static var _state: Dictionary = {}
static var test_net := false   # en tests y herramientas (GS.testing) la nube va apagada salvo que se pida


static func config() -> Dictionary:
	return DB.info.get("firebase", {})


static func configured() -> bool:
	if GS.testing and not test_net:
		return false
	var c := config()
	return str(c.get("api_key", "")) != "" and str(c.get("database_url", "")) != ""


static func _load_state() -> Dictionary:
	if _state.is_empty() and FileAccess.file_exists(STATE):
		var d = JSON.parse_string(FileAccess.get_file_as_string(STATE))
		if d is Dictionary:
			_state = d
	return _state


static func _save_state() -> void:
	var f := FileAccess.open(STATE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_state))


## Código para recuperar la partida en otro móvil (se crea una vez: 10 letras y números sin los que se confunden).
static func recovery_code() -> String:
	var s := _load_state()
	if str(s.get("code", "")) == "":
		var abc := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var c := ""
		for i in 10:
			c += abc[rng.randi_range(0, abc.length() - 1)]
		s["code"] = c
		_save_state()
	return str(s["code"])


## Petición HTTP con un HTTPRequest de usar y tirar colgado del árbol. Devuelve [código, cuerpo] (código 0 = sin red).
static func _http(tree: SceneTree, url: String, method: int, body := "") -> Array:
	var req := HTTPRequest.new()
	req.timeout = 15.0
	tree.root.add_child(req)
	var err := req.request(url, ["Content-Type: application/json"], method, body)
	if err != OK:
		req.queue_free()
		return [0, ""]
	var res: Array = await req.request_completed
	req.queue_free()
	return [int(res[1]), (res[3] as PackedByteArray).get_string_from_utf8()]


## Token de usuario anónimo (se pide una vez y se renueva con el refresh token). "" si no se pudo.
static func token(tree: SceneTree) -> String:
	if not configured():
		return ""
	var s := _load_state()
	var key := str(config()["api_key"])
	if s.has("id_token") and Time.get_unix_time_from_system() < float(s.get("expires", 0)) - 60.0:
		return str(s["id_token"])
	var r: Array
	if s.has("refresh"):
		r = await _http(tree, "https://securetoken.googleapis.com/v1/token?key=" + key, HTTPClient.METHOD_POST,
			JSON.stringify({"grant_type": "refresh_token", "refresh_token": s["refresh"]}))
		if int(r[0]) == 200:
			var d = JSON.parse_string(str(r[1]))
			s["id_token"] = d.get("id_token", "")
			s["refresh"] = d.get("refresh_token", s["refresh"])
			s["expires"] = Time.get_unix_time_from_system() + float(d.get("expires_in", 3600))
			_save_state()
			return str(s["id_token"])
	r = await _http(tree, "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=" + key, HTTPClient.METHOD_POST,
		JSON.stringify({"returnSecureToken": true}))
	if int(r[0]) != 200:
		GS.trace("nube: no se pudo entrar (%d)" % int(r[0]))
		return ""
	var d2 = JSON.parse_string(str(r[1]))
	s["id_token"] = d2.get("idToken", "")
	s["refresh"] = d2.get("refreshToken", "")
	s["uid"] = d2.get("localId", "")
	s["expires"] = Time.get_unix_time_from_system() + float(d2.get("expiresIn", 3600))
	_save_state()
	return str(s["id_token"])


static func _db(path: String, tok: String) -> String:
	return "%s/%s.json?auth=%s" % [str(config()["database_url"]).trim_suffix("/"), path, tok]


## Manda el registro (partida actual y anterior). "" si llegó, o el motivo.
static func send_log(tree: SceneTree, text: String, hang := false) -> String:
	if not configured():
		return "Falta configurar Firebase"
	var tok: String = await token(tree)
	if tok == "":
		return "Sin conexión"
	var player := str(SFX.settings.get("player_id", "")).replace("#", "-")
	var stamp := Time.get_datetime_string_from_system(true).replace(":", "-")
	var body := {"t": Time.get_unix_time_from_system(), "version": str(ProjectSettings.get_setting("application/config/version", "")),
		"device": "%s %s" % [OS.get_name(), OS.get_model_name()], "gpu": RenderingServer.get_video_adapter_name(),
		"hang": hang, "log": text.right(MAX_LOG)}
	var r: Array = await _http(tree, _db("logs/%s/%s" % [player, stamp], tok), HTTPClient.METHOD_PUT, JSON.stringify(body))
	return "" if int(r[0]) == 200 else "No se pudo enviar (%d)" % int(r[0])


## Fase beta: informe de un fallo escrito por el jugador, con el final del registro y (opcional) una captura JPG.
static func send_report(tree: SceneTree, text: String, shot: PackedByteArray = PackedByteArray()) -> String:
	if not configured():
		return "Falta configurar Firebase"
	var tok: String = await token(tree)
	if tok == "":
		return "Sin conexión"
	var player := str(SFX.settings.get("player_id", "")).replace("#", "-")
	var stamp := Time.get_datetime_string_from_system(true).replace(":", "-")
	var log := ""
	if FileAccess.file_exists("user://logs/godot.log"):
		log = FileAccess.get_file_as_string("user://logs/godot.log").right(20000)
	var body := {"t": Time.get_unix_time_from_system(), "version": str(ProjectSettings.get_setting("application/config/version", "")),
		"device": "%s %s" % [OS.get_name(), OS.get_model_name()], "zone": GS.current_map, "level": GS.level,
		"text": text.left(1500), "log": log}
	if shot.size() > 0 and shot.size() < 85000:
		body["shot"] = Marshalls.raw_to_base64(shot)
	var r: Array = await _http(tree, _db("reports/%s/%s" % [player, stamp], tok), HTTPClient.METHOD_PUT, JSON.stringify(body))
	return "" if int(r[0]) == 200 else "No se pudo enviar (%d)" % int(r[0])


## Fase beta: opinión (1-5 estrellas y comentario).
static func send_feedback(tree: SceneTree, stars: int, text: String) -> String:
	if not configured():
		return "Falta configurar Firebase"
	var tok: String = await token(tree)
	if tok == "":
		return "Sin conexión"
	var player := str(SFX.settings.get("player_id", "")).replace("#", "-")
	var stamp := Time.get_datetime_string_from_system(true).replace(":", "-")
	var body := {"t": Time.get_unix_time_from_system(), "version": str(ProjectSettings.get_setting("application/config/version", "")),
		"stars": clampi(stars, 1, 5), "text": text.left(1500), "level": GS.level, "hours": int(float(GS.stats.get("play_s", 0)) / 3600.0)}
	var r: Array = await _http(tree, _db("feedback/%s/%s" % [player, stamp], tok), HTTPClient.METHOD_PUT, JSON.stringify(body))
	return "" if int(r[0]) == 200 else "No se pudo enviar (%d)" % int(r[0])


## Captura de la pantalla en JPG pequeño (640 de ancho) para el informe.
static func screenshot(vp: Viewport) -> PackedByteArray:
	if DisplayServer.get_name() == "headless":   # sin pantalla (pruebas): no hay imagen que sacar
		return PackedByteArray()
	var img := vp.get_texture().get_image()
	if img == null or img.is_empty():
		return PackedByteArray()
	img.convert(Image.FORMAT_RGB8)
	img.resize(640, int(640.0 * img.get_height() / maxf(1.0, img.get_width())))
	return img.save_jpg_to_buffer(0.6)


## Sube la partida guardada con el código de recuperación.
static func upload_save(tree: SceneTree) -> String:
	if not configured():
		return "Falta configurar Firebase"
	if not FileAccess.file_exists(GS.save_path):
		return "Aún no hay partida guardada"
	var tok: String = await token(tree)
	if tok == "":
		return "Sin conexión"
	var body := {"t": Time.get_unix_time_from_system(), "version": str(ProjectSettings.get_setting("application/config/version", "")),
		"data": FileAccess.get_file_as_string(GS.save_path)}
	var r: Array = await _http(tree, _db("saves/" + recovery_code(), tok), HTTPClient.METHOD_PUT, JSON.stringify(body))
	if int(r[0]) == 200:
		_load_state()["uploaded"] = body["t"]
		_save_state()
		return ""
	return "No se pudo subir (%d)" % int(r[0])


## Baja la partida de un código (el tuyo o el de tu otro móvil) y la deja como partida guardada.
static func download_save(tree: SceneTree, code: String) -> String:
	if not configured():
		return "Falta configurar Firebase"
	code = code.strip_edges().to_upper()
	if code.length() != 10:
		return "El código tiene 10 letras y números"
	var tok: String = await token(tree)
	if tok == "":
		return "Sin conexión"
	var r: Array = await _http(tree, _db("saves/" + code, tok), HTTPClient.METHOD_GET)
	if int(r[0]) != 200 or str(r[1]) == "null":
		return "No hay ninguna partida con ese código"
	var d = JSON.parse_string(str(r[1]))
	if not d is Dictionary or not (JSON.parse_string(str(d.get("data", ""))) is Dictionary):
		return "La partida de la nube está dañada"
	if FileAccess.file_exists(GS.save_path):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(GS.save_path), ProjectSettings.globalize_path(GS.save_path + ".antes_de_la_nube"))
	var f := FileAccess.open(GS.save_path, FileAccess.WRITE)
	if f == null:
		return "No se pudo escribir la partida"
	f.store_string(str(d["data"]))
	_load_state()["code"] = code   # a partir de ahora este móvil sube con ese mismo código
	_save_state()
	return ""


# ------------------------------------------------------------ lanzamiento: copia automática, estado y borrar

## Hora (unix) de la última copia subida; 0 si nunca.
static func last_upload() -> float:
	return float(_load_state().get("uploaded", 0.0))


## Copia automática (ajuste "cloud_auto"): sube la partida si cambió y pasaron AUTO_EVERY segundos. "" si subió.
static func auto_backup(tree: SceneTree) -> String:
	if not configured() or not bool(SFX.settings.get("cloud_auto", true)) or not FileAccess.file_exists(GS.save_path):
		return "no"
	var now := Time.get_unix_time_from_system()
	if now - last_upload() < AUTO_EVERY or float(FileAccess.get_modified_time(GS.save_path)) <= last_upload():
		return "no"
	var why: String = await upload_save(tree)
	GS.trace("nube: copia automática %s" % ("subida" if why == "" else why))
	return why


## Comprueba la conexión (entra con el usuario anónimo). "" si va bien, o el motivo.
static func check(tree: SceneTree) -> String:
	if not configured():
		return "Falta configurar Firebase"
	var tok: String = await token(tree)
	return "" if tok != "" else "Sin conexión"


## «Hace 5 min», «hace 3 h», «nunca».
static func ago(t: float) -> String:
	if t <= 0.0:
		return "nunca"
	var d := Time.get_unix_time_from_system() - t
	if d < 90.0:
		return "hace un momento"
	if d < 5400.0:
		return "hace %d min" % int(d / 60.0)
	if d < 172800.0:
		return "hace %d h" % int(d / 3600.0)
	return "hace %d días" % int(d / 86400.0)


## Borra lo que este móvil tiene en la nube: la partida (código de recuperación) y su apunte de amigo validado.
## Los registros de errores se borran pidiéndolo a soporte (no llevan datos personales). "" si fue bien.
static func delete_cloud(tree: SceneTree) -> String:
	if not configured():
		return "Falta configurar Firebase"
	var tok: String = await token(tree)
	if tok == "":
		return "Sin conexión"
	var s := _load_state()
	var r: Array = await _http(tree, _db("saves/" + recovery_code(), tok), HTTPClient.METHOD_DELETE)
	if int(r[0]) != 200:
		return "No se pudo borrar (%d)" % int(r[0])
	if invited_by() != "" and bool(s.get("validated", false)):
		await _http(tree, _db("invites/%s/%s" % [invited_by(), str(s.get("uid", "x"))], tok), HTTPClient.METHOD_DELETE)
	s.erase("uploaded")
	s.erase("validated")
	_save_state()
	return ""


# ------------------------------------------------------------ amigos (logro Amistad)
##   /invites/<código de invitación>/<uid del amigo> = {t, level}   amigo validado (llegó al nivel de validación)

## Código de invitación del jugador (6 letras y números; se crea una vez).
static func invite_code() -> String:
	var s := _load_state()
	if str(s.get("invite", "")) == "":
		var abc := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var c := ""
		for i in 6:
			c += abc[rng.randi_range(0, abc.length() - 1)]
		s["invite"] = c
		_save_state()
	return str(s["invite"])


## Código del amigo que te invitó ("" si ninguno).
static func invited_by() -> String:
	return str(_load_state().get("invited_by", ""))


## Apunta el código de quien te invitó. Solo una vez y nunca el tuyo. "" si vale, o el motivo.
static func set_invited_by(code: String) -> String:
	code = code.strip_edges().to_upper()
	if code.length() != 6:
		return "El código de invitación tiene 6 letras y números"
	if code == invite_code():
		return "Ese es tu propio código"
	if invited_by() != "":
		return "Ya pusiste el código de un amigo"
	_load_state()["invited_by"] = code
	_save_state()
	return ""


## Nivel que tiene que alcanzar el invitado para que cuente como amigo validado.
static func validation_level() -> int:
	return int(DB.achievements.get("friend_level", 5))


## Cuenta los amigos validados con tu código y lo deja en GS.friends (los créditos los da GS.ach_check). -1 si falla.
static func count_friends(tree: SceneTree) -> int:
	if not configured():
		return -1
	var tok: String = await token(tree)
	if tok == "":
		return -1
	var r: Array = await _http(tree, _db("invites/" + invite_code(), tok) + "&shallow=true", HTTPClient.METHOD_GET)
	if int(r[0]) != 200:
		return -1
	var d = JSON.parse_string(str(r[1]))
	var n: int = (d as Dictionary).size() if d is Dictionary else 0
	GS.friends = maxi(GS.friends, n)
	return n


## Invitado: tras jugar MIN_TOGETHER s en la misma sala que quien te invitó (Coop), se apunta como amigo validado.
## Las reglas comprueban que el que invitó está en esa sala con ese código: así no basta con escribir un número.
static func validate_invite_with(tree: SceneTree, room: String, with_uid: String) -> String:
	var s := _load_state()
	if invited_by() == "" or bool(s.get("validated", false)) or GS.level < validation_level():
		return ""
	if not configured():
		return "Falta configurar Firebase"
	var tok: String = await token(tree)
	if tok == "":
		return "Sin conexión"
	var me := str(s.get("uid", "x"))
	var body := {"t": Time.get_unix_time_from_system(), "level": GS.level, "room": room, "with": with_uid}
	# las dos cosas a la vez: el apunte en la lista del que invitó y /validated/<uid> (una sola vez en la vida)
	var both := {"invites/%s/%s" % [invited_by(), me]: body, "validated/%s" % me: invited_by()}
	var r: Array = await _http(tree, _db("", tok), HTTPClient.METHOD_PATCH, JSON.stringify(both))
	if int(r[0]) == 200:
		s["validated"] = true
		_save_state()
		GS.message.emit("¡Ya cuentas como amigo validado de quien te invitó!")
		return ""
	GS.trace("nube: no se pudo validar la invitación (%d)" % int(r[0]))
	return "No se pudo validar (%d)" % int(r[0])


## Cuenta tus amigos validados (desde world cada pocos minutos y al abrir los logros).
static func sync_friends(tree: SceneTree) -> void:
	if not configured():
		return
	await count_friends(tree)
