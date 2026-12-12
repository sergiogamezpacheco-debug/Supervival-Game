class_name Cloud
extends RefCounted
## Firebase sin servidor propio (plan gratuito Spark): usuario anónimo, registro de errores y guardado en la nube.
## La configuración va en data/info.json > "firebase" (project_id, api_key, database_url). Sin ella todo
## devuelve «Falta configurar Firebase» y el juego sigue igual. Reglas recomendadas en docs/firebase.md.
##   /logs/<id de jugador>/<marca>   registros enviados (escritura sí, lectura no)
##   /saves/<código de recuperación> partida en la nube (el código se apunta para recuperarla en otro móvil)

const STATE := "user://cloud.json"
const MAX_LOG := 60000

static var _state: Dictionary = {}


static func config() -> Dictionary:
	return DB.info.get("firebase", {})


static func configured() -> bool:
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
