class_name NavRooms
## Mapa de habitaciones de un edificio grande (pabellón del penal): los infectados no tienen navegación, así que
## dentro del edificio van de habitación en habitación por sus puertas y la escalera. La distribución lleva
## "rooms" ([id, planta (0, 1; -1 = tramo de escalera), x0, z0, x1, z1] en coordenadas de la casa) y "links"
## ([a, b, x, z]: hueco de paso entre a y b; "out" = fuera). world.nav_goal() usa next_point().


static func layout_of(house: Node3D) -> Dictionary:
	return RouteBuilder.LAYOUTS.get(str(house.get_meta("layout", "")), {})


## Habitación en la que está un punto del mundo ("out" si está fuera del edificio).
static func room_of(house: Node3D, gp: Vector3) -> String:
	var lay := layout_of(house)
	var half: Vector2 = house.get_meta("half")
	var lp := house.to_local(gp)
	if absf(lp.x) > half.x + 0.1 or absf(lp.z) > half.y + 0.1:
		return "out"
	var h := float(lay.get("upper", {}).get("h", 2.8))
	var level := 1 if lp.y > h * 0.5 else 0
	var best := "out"
	var best_d := INF
	for r in lay.get("rooms", []):
		var rl := int(r[1])
		var x0 := float(r[2])
		var z0 := float(r[3])
		var x1 := float(r[4])
		var z1 := float(r[5])
		if rl == -1:   # tramo de escalera: vale en cualquier planta
			if lp.x >= x0 - 0.05 and lp.x <= x1 + 0.05 and lp.z >= z0 and lp.z <= z1 and lp.y > 0.25 and lp.y < h - 0.25:
				return str(r[0])
			continue
		if rl != level:
			continue
		var dx := maxf(maxf(x0 - lp.x, lp.x - x1), 0.0)
		var dz := maxf(maxf(z0 - lp.z, lp.z - z1), 0.0)
		var d := dx * dx + dz * dz
		if d < best_d:
			best_d = d
			best = str(r[0])
	return best


## Centro de una habitación (coordenadas de la casa) o Vector2.INF si no existe ("out").
static func room_center(lay: Dictionary, id: String) -> Vector2:
	for r in lay.get("rooms", []):
		if str(r[0]) == id:
			return Vector2((float(r[2]) + float(r[4])) / 2.0, (float(r[3]) + float(r[5])) / 2.0)
	return Vector2.INF


## Distancia por fuera de un punto `p` (coordenadas de la casa) a un hueco `q` de la fachada: hasta la fachada y luego
## pegado a ella por el lado más corto (si la línea recta no cruza el edificio, la recta).
static func outside_dist(half: Vector2, p: Vector2, q: Vector2) -> float:
	var straight := p.distance_to(q)
	var mid := (p + q) * 0.5
	var mid2 := p.lerp(q, 0.25)
	var mid3 := p.lerp(q, 0.75)
	var cross := false
	for m in [mid, mid2, mid3]:
		if absf(m.x) < half.x - 0.3 and absf(m.y) < half.y - 0.3:
			cross = true
	if not cross:
		return straight
	var pb := Vector2(clampf(p.x, -half.x, half.x), clampf(p.y, -half.y, half.y))
	if absf(p.x) < half.x and absf(p.y) < half.y:   # (dentro no debería pasar)
		return straight
	var per := 2.0 * (half.x + half.y) * 2.0
	var s1 := _perim(half, pb)
	var s2 := _perim(half, q)
	var along := absf(s1 - s2)
	return p.distance_to(pb) + minf(along, per - along)


## Posición a lo largo del contorno del rectángulo (0 en la esquina -x,-z, sentido horario).
static func _perim(half: Vector2, p: Vector2) -> float:
	var w := half.x * 2.0
	var d := half.y * 2.0
	var x := clampf(p.x, -half.x, half.x) + half.x
	var z := clampf(p.y, -half.y, half.y) + half.y
	var dl := [z, d - z, x, w - x]   # distancia a cada lado: -x, +x, -z, +z
	var side := 0
	for i in 4:
		if float(dl[i]) < float(dl[side]):
			side = i
	match side:
		2: return x                     # lado -z, de -x a +x
		1: return w + z                 # lado +x, de -z a +z
		3: return w + d + (w - x)       # lado +z, de +x a -x
		_: return 2.0 * w + d + (d - z) # lado -x, de +z a -z


## ¿Este hueco es una ventana (hay que saltarla)? Las ventanas cuestan más: se va por las puertas si se puede.
static func is_window(lay: Dictionary, l: Array) -> bool:
	for b in lay.get("barricades", []):
		if str(b[5]) == "ventana" and absf(float(b[0]) - float(l[2])) < 0.2 and absf(float(b[1]) - float(l[3])) < 0.2:
			return true
	return false


## Siguiente punto (en el mundo) para ir de `from` a `to` por dentro del edificio; Vector3.INF si están en la misma
## habitación (o los dos fuera) o no hay camino. Camino más corto por los huecos (Dijkstra; las ventanas cuentan
## 6 m más). Ya en el hueco, el punto pasa al otro lado (si no, se quedaba parado en el umbral: seguía contando como
## la habitación de antes y el siguiente punto era el mismo hueco).
static func next_point(house: Node3D, from: Vector3, to: Vector3) -> Vector3:
	var a := room_of(house, from)
	var b := room_of(house, to)
	if a == b:
		return Vector3.INF
	var lay := layout_of(house)
	var links: Array = lay.get("links", [])
	var lf := house.to_local(from)
	var lt := house.to_local(to)
	var start := Vector2(lf.x, lf.z)
	var goal := Vector2(lt.x, lt.z)
	# nodos = huecos; distancia desde `from` hasta cada hueco de su habitación
	var dist := {}
	var prev := {}
	var done := {}
	var half: Vector2 = house.get_meta("half")
	for k in links.size():
		var l: Array = links[k]
		if str(l[0]) == a or str(l[1]) == a:
			var lp2 := Vector2(float(l[2]), float(l[3]))
			# desde fuera, rodeando el edificio (no a través de él)
			var dd := outside_dist(half, start, lp2) if a == "out" else start.distance_to(lp2)
			dist[k] = dd + (6.0 if is_window(lay, l) else 0.0)
			prev[k] = -1
	var best_k := -1
	var best_total := INF
	while true:
		var cur := -1
		var cd := INF
		for k in dist:
			if not done.has(k) and float(dist[k]) < cd:
				cd = float(dist[k])
				cur = k
		if cur == -1:
			break
		done[cur] = true
		var lc: Array = links[cur]
		var pc := Vector2(float(lc[2]), float(lc[3]))
		for side in [str(lc[0]), str(lc[1])]:
			if side == b:
				var tot := cd + (outside_dist(half, goal, pc) if b == "out" else pc.distance_to(goal))
				if tot < best_total:
					best_total = tot
					best_k = cur
		for k in links.size():
			if done.has(k):
				continue
			var l: Array = links[k]
			# comparte habitación con el hueco actual (y no por fuera dos veces: "out" no es un pasillo)
			var shared := ""
			for s1 in [str(lc[0]), str(lc[1])]:
				if s1 != "out" and (s1 == str(l[0]) or s1 == str(l[1])):
					shared = s1
			if shared == "":
				continue
			var nd := cd + pc.distance_to(Vector2(float(l[2]), float(l[3]))) + (6.0 if is_window(lay, l) else 0.0)
			if nd < float(dist.get(k, INF)):
				dist[k] = nd
				prev[k] = cur
	if best_k == -1:
		return Vector3.INF
	var first := best_k
	while int(prev[first]) != -1:
		first = int(prev[first])
	var lk: Array = links[first]
	var gp := Vector2(float(lk[2]), float(lk[3]))
	if start.distance_to(gp) < 0.8:   # ya en el hueco: al otro lado
		var other := str(lk[1]) if str(lk[0]) == a else str(lk[0])
		var c_other := room_center(lay, other)
		var dir := Vector2.ZERO
		var stair := func(id: String) -> bool: return lay.get("rooms", []).any(func(r): return str(r[0]) == id and int(r[1]) == -1)
		if stair.call(a):
			dir = (gp - room_center(lay, a)).normalized()   # saliendo de la escalera: sigue en su sentido
		elif other != "" and stair.call(other):
			dir = (c_other - gp).normalized()   # entrando en la escalera: hacia dentro
		else:
			# normal de la pared en la que está el hueco (borde de la habitación de este lado o, desde fuera, de la otra)
			# de las dos habitaciones, la que tiene el hueco más pegado a su borde dice qué pared es
			var along_z := true
			var best_e := INF
			for r in lay.get("rooms", []):
				if str(r[0]) == a or str(r[0]) == other:
					var ez := minf(absf(gp.y - float(r[3])), absf(gp.y - float(r[5])))
					var ex := minf(absf(gp.x - float(r[2])), absf(gp.x - float(r[4])))
					if minf(ez, ex) < best_e:
						best_e = minf(ez, ex)
						along_z = ez < ex
			var ref := c_other if c_other != Vector2.INF else gp + (gp - room_center(lay, a))
			if along_z:
				dir = Vector2(0.0, signf(ref.y - gp.y) if absf(ref.y - gp.y) > 0.01 else 1.0)
			else:
				dir = Vector2(signf(ref.x - gp.x) if absf(ref.x - gp.x) > 0.01 else 1.0, 0.0)
		gp += dir * 1.3
	return house.to_global(Vector3(gp.x, 0.0, gp.y))
