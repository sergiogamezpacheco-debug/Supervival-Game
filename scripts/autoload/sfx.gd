extends Node
## Sonido: efectos, ambiente (viento, grillos, lluvia) y música. También guarda
## todos los ajustes del jugador (sonido, gráficos, cuenta…) en user://settings.json.
## Música por capas (tools/sonidos/musica.py): piezas de exploración de cada tipo de zona con silencios entre
## una y otra; encima, la capa de tensión (te han visto) y la de peligro (persecución grande, jefes, asedios),
## según `threat`, que pone world cada medio segundo. Aviso al pasar a peligro y fanfarria al salir de él.

const PATH := "res://assets/audio/%s.wav"
const PATH_OGG := "res://assets/audio/%s.ogg"
const LOOPS := ["viento", "grillos", "lluvia", "olas", "pajaros", "musica_tension", "musica_combate"]
const MUSICS := ["musica", "musica_refugio", "musica_poblado", "musica_peligro", "musica_bunker"]   # tipos de zona
const PIECES := {"musica": ["musica", "musica_2"], "musica_refugio": ["musica_refugio"], "musica_poblado": ["musica_poblado"],
	"musica_peligro": ["musica_peligro"], "musica_bunker": ["musica_bunker"]}
const MUSIC_DB := -16.0          # volumen de la pieza de exploración
const GAP := [45.0, 120.0]       # silencio entre piezas (s)
var threat := 0                  # 0 tranquilo, 1 tensión, 2 peligro
var music_piece := ""            # pieza que suena ("" en silencio)
var music_gap := 0.0             # silencio que queda antes de la próxima pieza
var _music: AudioStreamPlayer
var _music_cat := ""
var _music_i := 0
var _threat_was := 0
var _danger_t := 0.0             # cuánto lleva el peligro (la fanfarria solo si duró)
var _alert_cd := 0.0

const DEFAULTS := {
	"master": 1.0, "music": 0.6, "sfx": 0.8, "ambience": 0.7, "mute": false, "vibration": "en silencio", "tap_sound": "madera", "scenes": "todas",
	"language": "es", "notifications": true,
	"quality": "auto", "auto_level": "medio", "shadows": true, "fps": 60, "render_scale": 1.0, "brightness": 1.0,
	"damage_numbers": true, "show_fps": false, "minimap": true, "zoom": 0.85,
	"renderer": "opengl", "dev_free_build": false, "dev_prison_any": false, "player_id": "", "last_access": 0.0,
	"cloud_auto": true, "cloud_reports": true, "news_seen": "", "survey_done": false,
}
var settings := DEFAULTS.duplicate()
var previous_access := 0.0     # último acceso anterior a esta sesión (unix)
var settings_path := "user://settings.json"
var played: Array = []          # últimos efectos (para los tests)
var _streams: Dictionary = {}
var _pool: Array = []
var _next := 0
var _loops: Dictionary = {}
var _t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Musica", "Efectos", "Ambiente"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	load_settings()
	# Último acceso (el ID de jugador lo crea load_settings)
	previous_access = float(settings.get("last_access", 0.0))
	settings["last_access"] = Time.get_unix_time_from_system()
	save_settings()
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "Efectos"
		add_child(p)
		_pool.append(p)
	for id in LOOPS:
		var st := _stream(id)
		if st == null:
			continue
		var lp: AudioStream = st.duplicate()
		if lp is AudioStreamWAV:
			lp.loop_mode = AudioStreamWAV.LOOP_FORWARD
			lp.loop_end = int(lp.get_length() * lp.mix_rate)
		elif lp is AudioStreamOggVorbis:
			lp.loop = true
		var p := AudioStreamPlayer.new()
		p.stream = lp
		p.bus = "Musica" if id.begins_with("musica") else "Ambiente"
		p.volume_db = -60.0
		add_child(p)
		_loops[id] = p
	_music = AudioStreamPlayer.new()
	_music.bus = "Musica"
	_music.volume_db = MUSIC_DB
	add_child(_music)
	_music.finished.connect(func():
		music_piece = ""
		music_gap = randf_range(GAP[0], GAP[1]))
	# Todos los botones hacen clic
	get_tree().node_added.connect(func(n: Node):
		if n is Button:
			n.pressed.connect(func(): play("clic", -8.0)))
	GS.message.connect(func(text: String):
		if text.begins_with("¡Se rompió"):
			play("romper")
		elif text.begins_with("Faltan") or text.ends_with("lleno"):
			play("error", -6.0))
	GS.died.connect(func(): play("muerte"))
	apply()


func _stream(id: String) -> AudioStream:
	if not _streams.has(id):
		var path := PATH_OGG % id
		if not ResourceLoader.exists(path):
			path = PATH % id
		_streams[id] = load(path) if ResourceLoader.exists(path) else null
	return _streams[id]


## Reproduce un efecto. pitch_var: variación aleatoria del tono.
## Sonidos del ajuste «Sonido al tocar».
const TAP_SOUNDS := {"madera": "clic_madera", "suave": "clic_suave", "clásico": "clic"}


func play(id: String, db := 0.0, pitch_var := 0.08) -> void:
	if id == "clic":      # toque de pantalla: el que se haya elegido en Ajustes > Audio
		var k := str(settings.get("tap_sound", "madera"))
		if k == "ninguno":
			return
		id = TAP_SOUNDS.get(k, "clic_madera")
	played.append(id)
	if played.size() > 40:
		played.pop_front()
	var st := _stream(id)
	if st == null or _pool.is_empty():
		return
	var p: AudioStreamPlayer = _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = st
	p.volume_db = db
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()


## Vibración: "no", "en silencio" (solo con el móvil en silencio o vibración) o "siempre".
func vibrate(ms: int) -> void:
	if not OS.has_feature("mobile") or not should_vibrate():
		return
	Input.vibrate_handheld(ms)


func should_vibrate() -> bool:
	match str(settings.get("vibration", "en silencio")):
		"siempre":
			return true
		"en silencio":
			return phone_silent()
	return false


var _silent_t := -100.0
var _silent := false


## El móvil está en silencio o en vibración (AudioManager.getRingerMode() != NORMAL). Se mira cada 5 s.
## Si no se puede saber (no es Android), cuenta el volumen del juego a cero o silenciado.
func phone_silent() -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _silent_t < 5.0:
		return _silent
	_silent_t = now
	_silent = bool(settings.get("mute", false)) or float(settings.get("master", 1.0)) <= 0.0
	if OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime"):
		var rt: Object = Engine.get_singleton("AndroidRuntime")
		var ctx: Object = rt.call("getApplicationContext") if rt else null
		var am: Object = ctx.call("getSystemService", "audio") if ctx else null
		if am:
			_silent = int(am.call("getRingerMode")) != 2   # 2 = RINGER_MODE_NORMAL
	return _silent


## Ambiente según la hora y el tiempo.
func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	var day := GS.daylight()
	var rain := GS.raining()
	_update_music(0.5)
	var map: Dictionary = DB.maps.get(GS.current_map, {})
	if map.get("indoor", false):   # búnker: ni viento, ni grillos, ni lluvia
		_fade("viento", -40.0)
		for a in ["grillos", "lluvia", "olas", "pajaros"]:
			_fade(a, -60.0)
		return
	_fade("viento", (-22.0 if day > 0.5 else -30.0) + (6.0 if GS.storming() else 0.0))
	var calm := str(DB.world_map.get(GS.current_map, {}).get("level", "")) in ["verde", "hogar", "segura"] or GS.current_map == "refugio"
	_fade("grillos", -60.0 if day > 0.5 or rain or not calm else -30.0)   # suaves y solo en sitios tranquilos
	_fade("lluvia", (-8.0 if GS.storming() else -12.0) if rain else -60.0)
	_fade("olas", -16.0 if map.has("harbor") or map.has("sea") else -60.0)
	_fade("pajaros", -24.0 if day > 0.6 and not rain and str(DB.world_map.get(GS.current_map, {}).get("level", "")) in ["verde", "hogar", "segura"] else -60.0)


## Música de cada zona: refugio, poblados, zonas peligrosas, plantas bajo tierra y la de siempre para el resto.
## Se puede fijar con "music" en maps.json.
func music_for(map_id: String) -> String:
	var map: Dictionary = DB.maps.get(map_id, {})
	if map.has("music"):
		return str(map["music"])
	if map.get("indoor", false):
		return "musica_bunker"
	var danger := str(DB.world_map.get(map_id, {}).get("level", ""))
	if map_id == "refugio" or danger == "hogar":
		return "musica_refugio"
	if danger == "segura" or map.has("settlement"):
		return "musica_poblado"
	if danger in ["roja", "radiactiva"]:
		return "musica_peligro"
	return "musica"


## Música: la pieza de la zona (con silencios entre piezas) y las capas de tensión y peligro encima.
func _update_music(dt: float) -> void:
	var cat := music_for(GS.current_map)
	if cat != _music_cat:   # zona de otro tipo: su música enseguida
		_music_cat = cat
		_music_i = 0
		music_gap = 0.0
		if _music and _music.playing:
			_music.stop()
		music_piece = ""
	_alert_cd = maxf(_alert_cd - dt, 0.0)
	if threat >= 2:
		_danger_t += dt
		if _threat_was < 2 and _alert_cd <= 0.0:
			play("aviso_peligro", -4.0, 0.0)
			_alert_cd = 40.0
	elif _threat_was >= 2:
		if _danger_t > 12.0:
			play("victoria", -6.0, 0.0)
		_danger_t = 0.0
	_threat_was = threat
	# capas: el peligro tapa la exploración; la tensión la deja por debajo
	_fade("musica_tension", -14.0 if threat == 1 else -60.0, 10.0)
	_fade("musica_combate", -12.0 if threat >= 2 else -60.0, 14.0 if threat >= 2 else 5.0)
	if _music == null:
		return
	var want := MUSIC_DB - (8.0 if threat == 1 else 0.0) - (40.0 if threat >= 2 else 0.0)
	_music.volume_db = move_toward(_music.volume_db, want, 4.0)
	if not _music.playing:
		music_gap = maxf(music_gap - dt, 0.0)
		if music_gap <= 0.0 and threat < 2:
			var list: Array = PIECES.get(cat, [cat])
			var id := str(list[_music_i % list.size()])
			_music_i += 1
			var st := _stream(id)
			if st:
				_music.stream = st
				_music.volume_db = want
				_music.play()
				music_piece = id
			else:
				music_gap = GAP[0]


func _fade(id: String, db: float, step := 6.0) -> void:
	if not _loops.has(id):
		return
	var p: AudioStreamPlayer = _loops[id]
	p.volume_db = move_toward(p.volume_db, db, step)
	if p.volume_db > -55.0 and not p.playing:
		p.play()
	elif p.volume_db <= -55.0 and p.playing:
		p.stop()


# ------------------------------------------------------------- ajustes

func apply() -> void:
	for d in [["Master", "master"], ["Musica", "music"], ["Efectos", "sfx"], ["Ambiente", "ambience"]]:
		var i := AudioServer.get_bus_index(d[0])
		if i < 0:
			continue
		var v := clampf(float(settings[d[1]]), 0.0, 1.0)
		var off: bool = v <= 0.01 or (d[0] == "Master" and bool(settings["mute"]))
		AudioServer.set_bus_mute(i, off)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.01)))


func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	apply()
	save_settings()


func save_settings() -> void:
	var f := FileAccess.open(settings_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(settings))


func load_settings() -> void:
	if not FileAccess.file_exists(settings_path):
		for k in DEFAULTS:
			if not settings.has(k):
				settings[k] = DEFAULTS[k]
		if str(settings.get("player_id", "")) == "":
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			settings["player_id"] = "SUPERVIVIENTE#%06d" % rng.randi_range(0, 999999)
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(settings_path))
	if d is Dictionary:
		for k in settings:
			if d.has(k):
				settings[k] = d[k]
	for k in DEFAULTS:
		if not settings.has(k):
			settings[k] = DEFAULTS[k]
	if typeof(settings["vibration"]) == TYPE_BOOL:   # antes era sí/no: ahora por defecto solo en silencio
		settings["vibration"] = "en silencio" if settings["vibration"] else "no"
	# ID de jugador: se crea una vez y se guarda
	if str(settings.get("player_id", "")) == "":
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		settings["player_id"] = "SUPERVIVIENTE#%06d" % rng.randi_range(0, 999999)
		save_settings()
