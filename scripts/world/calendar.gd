class_name Calendar
## Eventos por fecha y hora reales del móvil (data/calendar.json):
##   semanal   rotación horda / convoy / fiebre del mineral (de lunes a domingo, semana del año % 3)
##   fin de semana cooperativo (viernes desde las 15:00 hasta el domingo)
##   mega horda: aviso el jueves, preparación jueves y viernes hasta las 20:00, asedio el viernes a las 20:00
##               (pueblos alternos por semana); sábado y domingo, el informe
##   gran mercado: primer sábado y domingo de cada mes (pueblo alterno por mes)
## En pruebas se fija la fecha con GS.forced_date (diccionario como Time.get_datetime_dict_from_system()).

const WEEKDAYS := ["domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado"]


static func cfg() -> Dictionary:
	return DB.calendar


## Fecha y hora local (o la fijada en pruebas).
static func dt() -> Dictionary:
	if GS.forced_date is Dictionary and not GS.forced_date.is_empty():
		var d: Dictionary = GS.forced_date.duplicate()
		var u := Time.get_unix_time_from_datetime_dict(d)
		var full := Time.get_datetime_dict_from_unix_time(u)   # recalcula el día de la semana
		return full
	return Time.get_datetime_dict_from_system()


## Segundos «locales» desde 1970 (la hora del móvil tratada como si fuera UTC: sirve para restar fechas).
static func local_unix(d: Dictionary = {}) -> int:
	if d.is_empty():
		d = dt()
	return Time.get_unix_time_from_datetime_dict(d)


static func day_index(d: Dictionary = {}) -> int:
	return floori(local_unix(d) / 86400.0)


## Semana (empieza el lunes).
static func week_index(d: Dictionary = {}) -> int:
	return floori((day_index(d) + 3) / 7.0)


## 1 = lunes … 7 = domingo.
static func weekday(d: Dictionary = {}) -> int:
	if d.is_empty():
		d = dt()
	var w := int(d["weekday"])
	return 7 if w == 0 else w


static func hour_f(d: Dictionary = {}) -> float:
	if d.is_empty():
		d = dt()
	return float(d["hour"]) + float(d["minute"]) / 60.0


## Segundos hasta el próximo lunes a las 00:00.
static func week_left() -> int:
	var d := dt()
	var start := (week_index(d) + 1) * 7 - 3   # día del próximo lunes
	return start * 86400 - local_unix(d)


# ------------------------------------------------------------ semanal

static func weekly() -> Dictionary:
	var l: Array = cfg().get("weekly", [])
	if l.is_empty():
		return {}
	return l[posmod(week_index(), l.size())]


static func weekly_id() -> String:
	return str(weekly().get("id", ""))


static func is_weekly(id: String) -> bool:
	return weekly_id() == id


# ------------------------------------------------------------ fin de semana cooperativo

static func coop_weekend() -> bool:
	var wd := weekday()
	var from := float(cfg().get("coop_weekend", {}).get("from_hour", 15))
	return wd == 6 or wd == 7 or (wd == 5 and hour_f() >= from)


# ------------------------------------------------------------ mega horda

static func siege_town(d: Dictionary = {}) -> String:
	var towns: Array = cfg().get("siege", {}).get("towns", ["atalaya", "villamuralla"])
	return str(towns[posmod(week_index(d), towns.size())])


static func siege_key(d: Dictionary = {}) -> String:
	return "w%d" % week_index(d)


## "none" (lunes a miércoles) | "prep" (jueves y viernes antes de la hora) | "live" (viernes desde la hora,
## unas horas) | "after" (después: informe).
static func siege_phase(d: Dictionary = {}) -> String:
	if d.is_empty():
		d = dt()
	var sc: Dictionary = cfg().get("siege", {})
	var hour := float(sc.get("hour", 20))
	var wd := weekday(d)
	var h := hour_f(d)
	if wd == 4 or (wd == 5 and h < hour):
		return "prep"
	if wd == 5 and h < hour + float(sc.get("live_hours", 4)):
		return "live"
	if wd >= 5:
		return "after"
	return "none"


## Segundos que faltan para el asedio de esta semana (negativo si ya pasó).
static func siege_left(d: Dictionary = {}) -> int:
	if d.is_empty():
		d = dt()
	var friday := (week_index(d)) * 7 - 3 + 4   # lunes + 4 = viernes
	var at := friday * 86400 + int(float(cfg().get("siege", {}).get("hour", 20)) * 3600.0)
	return at - local_unix(d)


# ------------------------------------------------------------ gran mercado

## ¿Hoy es el primer fin de semana del mes (sábado 1-7 y su domingo)?
static func market_day(d: Dictionary = {}) -> bool:
	if d.is_empty():
		d = dt()
	var wd := weekday(d)
	var day := int(d["day"])
	return (wd == 6 and day <= 7) or (wd == 7 and day >= 2 and day <= 8)


static func market_active(d: Dictionary = {}) -> bool:
	if d.is_empty():
		d = dt()
	if not market_day(d):
		return false
	return weekday(d) == 7 or hour_f(d) >= float(cfg().get("market", {}).get("from_hour", 10))


static func market_town(d: Dictionary = {}) -> String:
	if d.is_empty():
		d = dt()
	var towns: Array = cfg().get("market", {}).get("towns", ["atalaya", "villamuralla"])
	return str(towns[posmod(int(d["month"]) + int(d["year"]) * 12, towns.size())])


static func market_key(d: Dictionary = {}) -> String:
	if d.is_empty():
		d = dt()
	return "m%d-%02d" % [int(d["year"]), int(d["month"])]


## Próximo día de mercado (diccionario de fecha) buscando hasta 40 días.
static func next_market() -> Dictionary:
	var u := local_unix()
	for k in 41:
		var d := Time.get_datetime_dict_from_unix_time(u + k * 86400)
		if market_day(d) and weekday(d) == 6:
			return d
	return {}


static func date_text(d: Dictionary) -> String:
	if d.is_empty():
		return "—"
	return "%s %d" % [WEEKDAYS[int(d["weekday"])], int(d["day"])]


## 2 d 4 h / 5 h 12 min / 8 min
static func left_text(secs: int) -> String:
	if secs <= 0:
		return "ya"
	var dd := secs / 86400
	var hh := (secs % 86400) / 3600
	var mm := (secs % 3600) / 60
	if dd > 0:
		return "%d d %d h" % [dd, hh]
	if hh > 0:
		return "%d h %02d min" % [hh, mm]
	return "%d min" % maxi(1, mm)
