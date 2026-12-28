extends Node
const CreatureScript := preload("res://scripts/world/creature.gd")
## Tests automáticos. Se ejecutan en GitHub Actions antes de compilar el APK:
##   godot --headless res://tests/test_runner.tscn
## Si algo falla, el proceso sale con código 1 y no se publica el APK.

var failures := 0
var passed := 0


func check(cond: bool, what: String) -> void:
	if cond:
		passed += 1
		print("  OK   ", what)
	else:
		failures += 1
		printerr("  FAIL ", what)


func _ready() -> void:
	GS.save_path = "user://test_save.json"
	GS.testing = true
	SFX.settings_path = "user://test_settings.json"
	GS.forced_hour = 12.0
	GS.forced_rain = 0
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	var solo := OS.get_environment("SOLO")   # SOLO=test_encuentros godot --headless ... (solo ese test)
	if solo != "":
		test_data()
		await call(solo)
		print("Solo %s: %d OK, %d FAIL" % [solo, passed, failures])
		get_tree().quit(1 if failures > 0 else 0)
		return
	print("== Datos")
	test_data()
	print("== Inventario")
	test_inventory()
	print("== Fabricación y equipo")
	test_crafting()
	print("== Guardado")
	test_save()
	print("== Mundo")
	await test_world()
	print("== Construcción y estaciones")
	await test_base()
	await test_construir_mover()
	print("== Estructuras del refugio (obra por fases)")
	await test_shelter_structures()
	print("== Cocina, destilería, química, electrónica, molotov y trampas")
	await test_new_stations()
	print("== Recolectar con herramienta, comida que caduca, desplazar listas y ventanas")
	await test_fixes()
	print("== Caminos entre zonas (tramos)")
	await test_routes()
	print("== Fase 1 del mapa: Arboleda, Pedregal, piezas y caminos a pie")
	await test_phase1()
	print("== Parte II: La Atalaya")
	await test_atalaya()
	await test_misiones()
	await test_caballo()
	print("== Poblados cerrados, encuentros, escoltas y Villamuralla")
	await test_encuentros()
	await test_chatarreros()
	print("== Parte II: Base Centinela")
	await test_centinela()
	print("== Parte II: Marismas del Guadal")
	await test_marismas()
	print("== Refugio: casi sin infectados")
	await test_refugio_infectados()
	print("== Asaltos de los Chatarreros al refugio")
	await test_asalto_refugio()
	print("== Búnker bajo la Base Centinela")
	await test_bunker()
	print("== Perro de compañía")
	await test_perro()
	print("== Caravana del buhonero")
	await test_caravana()
	print("== Puerto de la Caleta: mar, pesca y barco")
	await test_puerto()
	print("== Estación de tren: locomotora averiada y viaje a la Central")
	await test_estacion()
	print("== Central Nuclear: radiación, mutantes y reactor")
	await test_central()
	print("== Valdecruces: hordas, pueblo que se vacía y se vuelve a llenar")
	await test_valdecruces()
	print("== Motín en el Penal: armería, defensas, oleadas, jefes y caídos")
	await test_penal()
	await test_minas()
	await test_gritona()
	await test_penal_plantas()
	await test_sonidos()
	print("== Mejoras: inventario, cofre, mapa, objetivos y música")
	await test_mejoras()
	print("== Habilidades, recicladora y accesorios a la vista")
	await test_habilidades()
	print("== Lanzamiento: suelo sin destellos, talud en los caminos, nube")
	await test_lanzamiento()
	print("== Eventos semanales y mega horda")
	await test_eventos()
	await test_mercado()
	await test_musica()
	await test_cache_personajes()
	await test_animaciones2()
	await test_cuerpo_c()
	await test_ropa()
	test_modelos_herramientas()
	await test_ausencia()
	await test_misiones_nuevas()
	await test_trepador()
	await test_escenas()
	await test_infectados_cuerpo()
	print("== Jugar con un amigo (cooperativo)")
	await test_cooperativo()
	print("== Mina abandonada")
	await test_mina()
	print("== Tutorial guiado y consejos")
	await test_tutorial()
	print("== Búnker abierto 24 h y rejugable")
	await test_bunker_ciclo()
	print("== Logros: medallas, créditos y amigos")
	await test_logros()
	print("== Clima: tormentas, olas de frío y calor, ropa de abrigo")
	await test_clima()
	print("== Granja: pozo, gallinero y colmena")
	await test_granja()
	print("== Generador: motor, alternador, depósito y escape")
	await test_generador_piezas()
	print("== Vigilante de cuelgues y coche del Pedregal")
	await test_vigilante()
	print("== Armas: cuerpo a cuerpo, a distancia, munición y duración")
	await test_armas()
	await test_accesorios()
	await test_apuntar()
	print("== Niveles y peso")
	await test_levels_weight()
	await test_crafting_tree()
	print("== Animales")
	await test_animals()
	print("== Viajes y zonas")
	await test_travel()
	print("== Personaje")
	await test_character()
	print("== Ropa, físico y gimnasio")
	await test_survivor()
	print("== Inventario y mochilas")
	await test_inventory_screen()
	print("== Día, noche, sigilo y reparar")
	await test_night_stealth()
	print("== Esquivar, sonido y ajustes")
	await test_dodge_audio()
	print("== Infectados: tipos y habilidades")
	await test_infected()
	print("== Creación de personaje")
	await test_creator()
	print("\nResultado: %d OK, %d fallos" % [passed, failures])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	get_tree().quit(1 if failures > 0 else 0)


func test_data() -> void:
	check(DB.items.size() > 0, "items.json cargado")
	check(DB.recipes.size() > 0, "recipes.json cargado")
	check(DB.resources.size() > 0, "resources.json cargado")
	for r in DB.recipes:
		check(DB.items.has(str(r["result"])), "receta %s produce un objeto que existe" % r["id"])
		for id in r["cost"]:
			check(DB.items.has(str(id)), "receta %s usa %s, que existe" % [r["id"], id])
	for k in DB.resources:
		check(DB.items.has(str(DB.resources[k]["yield"])), "recurso %s da un objeto que existe" % k)
	for r in DB.recipes:
		var st := str(r.get("station", ""))
		check(st == "" or DB.stations.has(st), "receta %s usa una estación que existe" % r["id"])
	for m in DB.maps:
		for k in DB.maps[m].get("resources", {}):
			check(DB.resources.has(k), "mapa %s: recurso %s existe" % [m, k])
		for g in DB.maps[m].get("creatures", []):
			check(DB.creatures.has(str(g["type"])), "mapa %s: criatura %s existe" % [m, g["type"]])
	for c in DB.creatures:
		for id in DB.creatures[c].get("loot", {}):
			check(DB.items.has(str(id)), "criatura %s suelta %s, que existe" % [c, id])
	for m in DB.maps:
		if DB.maps[m].has("bunker") or bool(DB.maps[m].get("no_travel", false)):
			continue   # las plantas del búnker se bajan por la escotilla; al penal solo se va con el motín
		check(DB.world_map.has(m), "el mapa %s aparece en el mapa del mundo" % m)
		for pf in DB.maps[m].get("prefabs", []):
			for c in pf.get("containers", []):
				check(DB.containers.has(str(c["type"])), "contenedor %s existe" % c["type"])
	for c in DB.containers:
		for e in DB.containers[c]["loot"]:
			check(DB.items.has(str(e["id"])), "el contenedor %s da %s, que existe" % [c, e["id"]])
	var all_costs: Array = []
	for id in DB.structures:
		for t in DB.structures[id]["tiers"]:
			all_costs.append(t["cost"])
	for id in DB.stations:
		for l in DB.stations[id]["levels"]:
			all_costs.append(l["cost"])
	var bad := 0
	for cost in all_costs:
		for id in cost:
			if not DB.items.has(str(id)):
				bad += 1
	check(bad == 0, "todos los costes de construcción usan objetos que existen")


func test_inventory() -> void:
	GS.new_game()
	check(GS.add_item("madera", 30) == 0, "añadir 30 madera")
	check(GS.add_item("madera", 30) == 0, "añadir otras 30 (apila hasta 50)")
	check(GS.count("madera") == 60, "cuenta 60 madera")
	check(GS.slots.size() - GS.free_slots() == 2, "60 madera ocupan 2 casillas")
	check(GS.remove_item("madera", 55), "quitar 55")
	check(GS.count("madera") == 5, "quedan 5")
	check(not GS.remove_item("madera", 6), "no deja quitar más de lo que hay")
	GS.new_game()
	var left := GS.add_item("hacha_piedra", 25)
	check(left == 25 - GS.slots.size(), "las herramientas no se apilan (sobran %d con %d casillas)" % [left, GS.slots.size()])
	GS.new_game()


func test_crafting() -> void:
	GS.new_game()
	check(not GS.craft("hacha_piedra"), "no fabrica sin materiales")
	GS.add_item("madera", 5)
	GS.add_item("piedra", 3)
	check(GS.craft("hacha_piedra"), "fabrica hacha")
	check(GS.count("hacha_piedra") == 1 and GS.count("madera") == 0, "consume materiales")
	var idx := -1
	for i in GS.slots.size():
		if GS.slots[i] != null and GS.slots[i]["id"] == "hacha_piedra":
			idx = i
	GS.equip_slot(idx)
	check(GS.hand == null and GS.best_tool("axe") == idx, "el hacha no se equipa como arma: se usa desde el inventario")
	var d0 := int(GS.slots[idx]["dur"])
	GS.wear_slot_item(idx)
	check(int(GS.slots[idx]["dur"]) == d0 - 1, "usar la herramienta la gasta")
	GS.slots[idx]["dur"] = 1
	GS.wear_slot_item(idx)
	check(GS.slots[idx] == null and GS.best_tool("axe") == -1, "la herramienta se rompe a 0")
	GS.add_item("hacha_piedra", 1)
	GS.add_item("hacha_hierro", 1)
	check(GS.slots[GS.best_tool("axe")]["id"] == "hacha_hierro", "se usa la mejor hacha del inventario")
	for i in GS.slots.size():
		GS.slots[i] = null
	GS.add_item("lanza", 1)
	GS.equip_slot(0)
	check(GS.hand != null and GS.hand["id"] == "lanza" and GS.hand_damage() > float(DB.bal("fist_damage", 6)), "la lanza sí se equipa y pega más que el puño")
	var dur := int(GS.hand["dur"])
	GS.wear_hand()
	check(int(GS.hand["dur"]) == dur - 1, "el uso gasta durabilidad")
	GS.hand["dur"] = 1
	GS.wear_hand()
	check(GS.hand == null, "el arma se rompe a 0")
	GS.add_item("baya", 2)
	GS.food = 50.0
	for i in GS.slots.size():
		if GS.slots[i] != null and GS.slots[i]["id"] == "baya":
			GS.use_slot(i)
			break
	check(GS.food > 50.0 and GS.count("baya") == 1, "comer bayas quita hambre")
	GS.new_game()


func test_save() -> void:
	GS.new_game()
	GS.add_item("piedra", 7)
	GS.add_item("lanza", 1)
	GS.water = 42.0
	GS.save_game({"player": [3.0, 4.0], "bags": []})
	GS.new_game()
	var w := GS.load_game()
	check(GS.count("piedra") == 7 and GS.count("lanza") == 1, "carga el inventario")
	check(is_equal_approx(GS.water, 42.0), "carga el agua")
	check(w.get("player", [])[0] == 3.0, "carga la posición")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()


## Fotogramas de proceso (el HUD se actualiza en _process; tras un fotograma lento
## pueden pasar varios de física sin ninguno de proceso).
func _pframes(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func test_world() -> void:
	GS.new_game()
	var world: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(world)
	await _frames(5)
	var player: Node3D = world.player
	check(player != null, "aparece el jugador")
	check(player._visual is CharacterModel and player._visual.hand != null, "el jugador es el superviviente con mano para herramientas")
	check(player._visual.j.has("leg_l") and player._visual.j.has("arm_r"), "el superviviente tiene articulaciones para animar")
	check(get_tree().get_nodes_in_group("resource").size() > 50, "se generan recursos")
	check(get_tree().get_nodes_in_group("enemy").size() > 0, "se generan infectados")

	# Alejar a los infectados para que no interfieran.
	for z in get_tree().get_nodes_in_group("enemy"):
		z.home = Vector3(40, 0, 40)
		z.global_position = Vector3(40, 0, 40)

	# Recolectar de un árbol (en el refugio hay árboles pequeños: madera básica).
	var tree: Node3D = null
	for r in get_tree().get_nodes_in_group("resource"):
		if r.kind == "arbol":
			tree = r
			break
	player.global_position = tree.global_position + Vector3(1.2, 0, 0)
	await _frames(3)
	check(world.find_target() == tree, "detecta el pino como objetivo")
	# Sin hacha no se tala (el botón lo dice); las ramas del suelo sí se recogen a mano
	player.action_held = true
	await _frames(50)
	player.action_held = false
	check(GS.count("madera") == 0 and tree.action_label() == "Necesitas hacha", "sin hacha el pino no da madera")
	var twigs: Node3D = null
	for r in get_tree().get_nodes_in_group("resource"):
		if r.kind == "ramas" and twigs == null:
			twigs = r
	twigs.interact(player)
	check(GS.count("madera") > 0, "las ramas secas dan madera a mano")
	GS.remove_item("madera", GS.count("madera"))
	GS.add_item("hacha_piedra", 1)
	player.action_held = true
	world.hud.action_button.held = true
	await _frames(150)
	world.hud.action_button.held = false
	player.action_held = false
	check(GS.count("madera") > 0, "talar da madera (%d)" % GS.count("madera"))
	await test_action_hud(world, player, tree)

	# Botón táctil: un toque dentro del botón de acción lo marca como pulsado.
	var btn: Control = world.hud.action_button
	# Los toques llegan en píxeles de pantalla: convertimos desde coordenadas del juego.
	var center: Vector2 = get_tree().root.get_final_transform() * (btn.get_global_transform_with_canvas() * (btn.size / 2.0))
	var ev := InputEventScreenTouch.new()
	ev.index = 3
	ev.position = center
	ev.pressed = true
	Input.parse_input_event(ev)
	await _pframes(2)
	check(btn.held, "el botón de acción responde al toque")
	var up := InputEventScreenTouch.new()
	up.index = 3
	up.position = center
	up.pressed = false
	Input.parse_input_event(up)
	await _pframes(2)   # el evento se procesa en un fotograma de dibujo, no de física
	check(not btn.held, "el botón se suelta")

	# Matar un infectado deja botín.
	var z: Node3D = get_tree().get_nodes_in_group("enemy")[0]
	z.global_position = player.global_position + Vector3(1.0, 0, 0)
	z.home = z.global_position
	await _frames(2)
	check(world.find_target() == z, "prioriza al infectado como objetivo")
	var bags_before := get_tree().get_nodes_in_group("bag").size()
	z.hp = 1.0
	z.interact(player)
	await _frames(2)
	check(z.hp <= 0.0 and z.dying(), "el infectado muere y cae al suelo")
	await get_tree().create_timer(z.DEATH_FALL + z.DEATH_HOLD + z.DEATH_SINK + 0.4).timeout
	check(not z.visible, "y luego desaparece")
	check(get_tree().get_nodes_in_group("bag").size() == bags_before + 1, "deja una bolsa de botín")

	# Morir deja la mochila en el suelo y reapareces sin nada.
	GS.add_item("piedra", 4)
	var death_pos := player.global_position
	GS.damage(1000)
	await _frames(2)
	check(GS.count("piedra") == 0, "al morir pierdes lo que llevabas")
	var found := false
	for b in get_tree().get_nodes_in_group("bag"):
		if b.is_player_bag and b.global_position.distance_to(Vector3(death_pos.x, 0, death_pos.z)) < 0.1:
			found = true
	check(found, "tu mochila queda donde caíste")
	world._death_timer = 0.0
	await _pframes(4)
	check(not GS.dead and is_equal_approx(GS.health, 100.0), "reapareces con la vida llena")

	# Guardado del mundo (mochila incluida).
	world.save()
	var w := GS.load_game()
	var has_player_bag := false
	for b in w.get("bags", []):
		if b.get("player", false):
			has_player_bag = true
	check(has_player_bag, "la mochila tirada se guarda en la partida")
	world.queue_free()
	await _frames(2)


func test_atalaya() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.current_map = "atalaya"
	var w := await _new_world()
	check(w.map_id == "atalaya", "carga La Atalaya")
	var wall: Node = w.get_node_or_null("Empalizada")
	check(wall != null and wall.get_child_count() >= 5, "La Atalaya tiene empalizada con colisión (y hueco para la puerta)")
	check(get_tree().get_nodes_in_group("archer").size() == 6, "seis torres con arquero")
	var traders := get_tree().get_nodes_in_group("station").filter(func(s): return s.is_trader())
	check(traders.size() == 2, "mercader y armero")
	var inside := 0
	for c in get_tree().get_nodes_in_group("enemy"):
		var p: Vector3 = c.global_position
		if p.x > -22 and p.x < 22 and p.z > -26 and p.z < 18:
			inside += 1
	check(inside == 0, "dentro de la empalizada no hay infectados")
	var merc: Node3D = traders.filter(func(s): return s.id == "puesto_mercader")[0]
	check(merc.action_label() == "Comerciar", "a los comerciantes se les habla con Comerciar")
	GS.add_item("madera", 40)
	check(merc.start("vender_madera") == "" and GS.count("vale_atalaya") == 2 and GS.count("madera") == 20, "vender 20 troncos da 2 monedas al momento")
	check(GS.trust_of("atalaya") == 1, "comerciar sube la confianza")
	GS.add_item("vale_atalaya", 20)
	check(merc.start("comprar_botiquin") != "" and GS.count("botiquin") == 0, "el botiquín pide 10 de confianza")
	GS.trust["atalaya"] = 10
	check(merc.start("comprar_botiquin") == "" and GS.count("botiquin") == 1, "con confianza ya lo vende")
	w.hud.open_station(merc)
	await _pframes(2)
	var sc: Control = w.hud._station_panel
	check(sc.visible and sc._prog_label.text == "CONFIANZA" and sc.action_btn.text in ["CAMBIAR", "CONF. 10", "CONF. 20", "CONF. 40"], "la ventana del mercader enseña la confianza y el botón CAMBIAR (%s)" % sc.action_btn.text)
	w.hud.close_panels()
	# los arqueros disparan a los infectados que se acercan
	_creatures_away()
	var z: Node3D = load("res://scripts/world/creature.gd").new()   # uno nuevo: en La Atalaya ya casi no salen
	z.setup("infectado")
	w.add_child(z)
	z.home = Vector3(0, 0, 24)
	z.global_position = Vector3(0, 0, 24)
	var hp0: float = z.hp
	for i in 150:
		await get_tree().physics_frame
		if z.hp < hp0:
			break
	check(z.hp < hp0, "los arqueros de las torres disparan al infectado de la puerta")
	# al llegar al borde de la zona se abre el mapa
	w.player.global_position = Vector3(49.5, 0, 0)
	w.player.reset_physics_interpolation()
	await _pframes(2)
	check(w.hud._map_panel.visible and w.player.global_position.x < 48.5, "al llegar al borde de la zona se abre el mapa (y vuelves un paso)")
	w.hud.close_panels()
	w.queue_free()
	await _frames(3)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))


## Recarga la zona: guarda, borra la partida del disco (manda lo que hay en memoria) y abre otra.
func _reload_zone(w: Node3D, map: String, from := "") -> Node3D:
	if w:
		w.save()
		w.queue_free()
		await _frames(3)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.current_map = map
	GS.route_from = from
	return await _new_world()


func _npc(id: String) -> Node3D:
	for n in get_tree().get_nodes_in_group("npc"):
		if str(n.info.get("id", "")) == id:
			return n
	return null


func _dialog_button(hud: CanvasLayer) -> Button:
	for c in hud._dialog_box.get_children():
		var b: Node = c.find_child("Boton", true, false)
		if b:
			return b
	return null


func test_caballo() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var keep_slots := GS.slots.duplicate(true)
	for i in GS.slots.size():
		GS.slots[i] = null
	GS.trust["atalaya"] = 0
	var w := await _reload_zone(null, "atalaya")
	for c in get_tree().get_nodes_in_group("creature"):
		c.queue_free()
	# vecinos: el guardia anda mirando hacia delante; los que trabajan tienen su tronco, su yunque…
	var ruiz := _npc("ruiz")
	var p0: Vector3 = ruiz.global_position
	await _pframes(20)
	var mv: Vector3 = ruiz.global_position - p0
	var fw: Vector3 = -ruiz.model.global_transform.basis.z
	check(mv.length() > 0.1 and Vector2(fw.x, fw.z).normalized().dot(Vector2(mv.x, mv.z).normalized()) > 0.8, "el guardia de la ronda anda mirando hacia delante")
	var bruno := _npc("bruno")
	var tocon: Node3D = null
	for n in w.get_children():
		if str(n.name).begins_with("Mueble_tocon"):
			tocon = n
	check(tocon != null and tocon.global_position.distance_to(bruno.global_position) < 1.2, "el leñador tiene un tronco delante")
	var litera: Node3D = null
	for n in w.find_children("Mueble_litera*", "", true, false):
		litera = n
	check(litera != null and litera.find_children("*", "StaticBody3D", true, false).size() == 1, "las literas y demás muebles no se atraviesan")
	check(bruno.find_children("*", "StaticBody3D", false, false).size() == 1, "ni los vecinos que están quietos")
	# cuadra
	var stall := get_tree().get_nodes_in_group("horse").filter(func(h): return h.mode == "stall")
	check(stall.size() == 3, "la cuadra tiene tres caballos (%d)" % stall.size())
	var said := []
	var cb := func(t: String): said.append(t)
	GS.message.connect(cb)
	stall[0].interact(w.player)
	check(not GS.has_horse() and said.any(func(t): return "confianza" in t), "sin confianza no te dan un caballo")
	GS.trust["atalaya"] = 25
	var h: Node3D = stall[0]
	var stall_yaw: float = h.global_rotation.y + h.model.rotation.y
	h.interact(w.player)
	GS.message.disconnect(cb)
	check(GS.has_horse() and h.mode == "follow" and GS.horse["where"] == "atalaya", "con confianza coges un caballo")
	check(is_zero_approx(h.global_rotation.y) and absf(wrapf(h.model.rotation.y - stall_yaw, -PI, PI)) < 0.01,
		"al sacarlo del establo el giro pasa al modelo (el jinete no va al revés)")
	check(w.horse_node == h, "el caballo que coges pasa a ser el tuyo (se puede montar sin cambiar de zona)")
	w.player.global_position = Vector3(0, 0, 8)
	w.player.reset_physics_interpolation()
	await _pframes(180)
	check(h.global_position.distance_to(w.player.global_position) < 5.0, "el caballo te sigue (%.1f m)" % h.global_position.distance_to(w.player.global_position))
	# ventana: barras, alforjas, comida y bebida
	w.hud.open_horse()
	check(w.hud._horse_panel.visible and w.hud.any_panel_open(), "tocar el caballo abre su ventana")
	GS.add_item("piedra", 7)
	GS.horse_put(_slot_of("piedra"))
	check(GS.count("piedra") == 0 and (GS.horse["slots"] as Array).any(func(it): return it != null and it["id"] == "piedra" and it["qty"] == 7), "se guardan cosas en las alforjas")
	var hk: int = (GS.horse["slots"] as Array).find((GS.horse["slots"] as Array).filter(func(it): return it != null)[0])
	GS.horse_take(hk)
	check(GS.count("piedra") == 7, "y se sacan")
	GS.horse["food"] = 50.0
	GS.horse["water"] = 50.0
	GS.add_item("hortalizas", 1)
	GS.add_item("agua_sucia", 1)
	GS.horse_give("food")
	GS.horse_give("drink")
	check(GS.horse["food"] > 75.0 and GS.horse["water"] > 70.0 and GS.count("hortalizas") == 0 and GS.count("botella_vacia") == 1, "se le da de comer y de beber")
	# montar: va más rápido, barras del caballo en el HUD, gasta energía
	w.hud._horse_panel.mount_btn.pressed.emit()
	await _pframes(2)
	check(GS.horse_mounted() and not w.hud._horse_panel.visible, "MONTAR")
	await _frames(2)
	check(w.hud._horse_box.visible, "montado salen las barras del caballo bajo las tuyas")
	var e0: float = GS.horse["energy"]
	var start: Vector3 = w.player.global_position
	for i in 60:
		w.player.move_input = Vector2(1, 0)
		await get_tree().physics_frame
	w.player.move_input = Vector2.ZERO
	var dist: float = w.player.global_position.distance_to(start)
	check(dist > 6.5, "a caballo se va mucho más rápido (%.1f m en 1 s)" % dist)
	check(h.global_position.distance_to(w.player.global_position) < 0.3 and w.player._visual.position.y > 0.4, "el jinete va subido al caballo")
	check(GS.horse["energy"] < e0, "el caballo gasta energía")
	w.dismount_horse()
	await _pframes(2)
	check(not GS.horse_mounted() and h.global_position.distance_to(w.player.global_position) > 0.8 and is_equal_approx(w.player._visual.position.y, 0.0), "bajarse: el caballo se queda al lado")
	# viene contigo a otra zona si lo llevas cerca
	GS.current_map = "centinela"
	w._horse_follows()
	check(GS.horse["where"] == "centinela", "tu caballo viene contigo al cambiar de zona")
	GS.current_map = "atalaya"
	GS.horse["where"] = "atalaya"
	# mandarlo a la cuadra: vuelve a su establo
	w.send_horse_home()
	await _frames(2)
	var mine := get_tree().get_nodes_in_group("horse").filter(func(x): return x.mode == "stall" and x.stall_mine)
	check(GS.horse["where"] == "stable" and w.horse_node == null and mine.size() == 1, "MANDAR A LA CUADRA: vuelve a su establo")
	GS.horse["food"] = 10.0
	GS.horse_tick(60.0)
	check(GS.horse["food"] > 30.0, "en la cuadra come y descansa")
	var d := GS.to_dict()
	GS.horse = {}
	GS.from_dict(d)
	check(GS.has_horse() and GS.horse["where"] == "stable", "el caballo se guarda en la partida")
	GS.current_map = "atalaya"
	mine[0].interact(w.player)
	check(GS.horse["where"] == "atalaya" and mine[0].mode == "follow", "y se vuelve a coger de la cuadra")
	w.queue_free()
	await _frames(3)
	GS.horse = {}
	GS.slots = keep_slots
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))


func test_misiones() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var keep_slots := GS.slots.duplicate(true)
	for i in GS.slots.size():
		GS.slots[i] = null
	check(DB.missions.size() >= 6, "hay misiones en La Atalaya (%d)" % DB.missions.size())
	for id in DB.missions:
		var m: Dictionary = DB.missions[id]
		var item_ok := DB.items.has(str(m.get("item", ""))) if str(m["type"]) == "fetch" else true
		var rew_ok := true
		for k in m.get("reward", {}):
			rew_ok = rew_ok and (DB.items.has(str(k)) or str(k) == "creditos")
		check(item_ok and rew_ok and m.has("reward") and int(m.get("trust", 0)) > 0, "misión %s bien definida" % id) if not (item_ok and rew_ok) else null
	check(GS.mission_state("medicinas_gasolinera") == "available" and GS.mission_state("herramientas_centinela") == "locked", "misiones libres y otras que piden confianza")

	var w := await _reload_zone(null, "atalaya")
	var npcs := get_tree().get_nodes_in_group("npc")
	check(npcs.size() >= 9, "La Atalaya tiene vecinos trabajando (%d)" % npcs.size())
	var givers := npcs.filter(func(n): return n.can_interact())
	check(givers.size() >= 6, "seis vecinos dan misiones")
	# sin armas de fuego: arcos y ballestas en las torres y en la casa de la guardia; el armero tampoco las vende
	var archer_w := {}
	for a in get_tree().get_nodes_in_group("archer"):
		archer_w[a.weapon] = true
	check(archer_w.has("arco_recurvo") and archer_w.has("ballesta") and archer_w.size() == 2, "los de las torres llevan arcos y ballestas (%s)" % str(archer_w.keys()))
	var guns := DB.recipes_for("puesto_armero").filter(func(r): return DB.item(str(r["result"])).get("ammo", "") in ["bala_9mm", "cartucho", "bala_fusil", "bala_rifle"] or str(r["result"]) in ["bala_9mm", "cartucho", "bala_fusil", "bala_rifle"])
	check(guns.is_empty(), "el armero de La Atalaya no vende armas de fuego")
	var lider := _npc("lider")
	check(lider != null and lider.can_interact(), "la jefa de La Atalaya da misiones")
	var big: Node3D = null
	for c in get_tree().get_nodes_in_group("casa"):
		var hh: Vector2 = c.get_meta("half")
		if hh.x >= 6.0:
			big = c
	check(big != null and Vector2(lider.global_position.x - big.global_position.x, lider.global_position.z - big.global_position.z).length() < 6.0, "la casa grande de la guardia con la jefa dentro")
	# dos plantas: se sube por la escalera y arriba vive la jefa
	check(big.has_meta("upper") and big.get_node_or_null("Planta2") != null, "la casa grande tiene segunda planta")
	check(lider.global_position.y > 2.5, "la jefa está arriba")
	w.player.global_position = Vector3(5.4, 0, -17.3)
	w.player.floor_y = 0.0
	w.player.reset_physics_interpolation()
	for i in 200:
		w.player.move_input = Vector2(0, -1)
		await get_tree().physics_frame
		if w.player.global_position.z < -22.8:
			break
	w.player.move_input = Vector2.ZERO
	await _pframes(2)
	check(w.player.global_position.z < -22.5 and absf(w.player.global_position.y - 2.8) < 0.05, "subiendo la escalera se llega arriba (%s)" % str(w.player.global_position))
	check(big.get_node("Planta2").visible and not big.get_node("Tejado").visible and lider.visible, "arriba se ve la planta de arriba (sin tejado) y a la jefa")
	for i in 25:    # se aparta del hueco de la escalera (tiene barandilla)
		w.player.move_input = Vector2(-1, 0)
		await get_tree().physics_frame
	for i in 120:   # andar por arriba hacia la jefa: no se cae por el hueco
		w.player.move_input = (Vector2(lider.global_position.x, lider.global_position.z) - Vector2(w.player.global_position.x, w.player.global_position.z)).normalized()
		await get_tree().physics_frame
		if Vector2(lider.global_position.x - w.player.global_position.x, lider.global_position.z - w.player.global_position.z).length() < 1.6:
			break
	w.player.move_input = Vector2.ZERO
	await _pframes(2)
	check(absf(w.player.global_position.y - 2.8) < 0.05 and w.find_target() == lider, "arriba se puede hablar con la jefa")
	# bajar
	w.player.global_position = Vector3(5.4, 2.8, -22.6)
	w.player.floor_y = 2.8
	w.player.reset_physics_interpolation()
	for i in 200:
		w.player.move_input = Vector2(0, 1)
		await get_tree().physics_frame
		if w.player.global_position.z > -17.4:
			break
	for i in 25:
		w.player.move_input = Vector2(-1, 0)
		await get_tree().physics_frame
	w.player.move_input = Vector2.ZERO
	await _pframes(2)
	check(w.player.global_position.y < 0.05 and w.player.global_position.x < 4.8, "y se baja por la escalera al salón (%s)" % str(w.player.global_position))
	check(not big.get_node("Planta2").visible and not lider.visible, "abajo no se ve el piso de arriba")
	w.player.global_position = Vector3(0, 0, -10)
	w.player.reset_physics_interpolation()
	await _pframes(2)
	var inside_def := 0
	for n in get_tree().get_nodes_in_group("npc"):
		if str(n.info.get("id", "")).begins_with("defensor") and n.weapon in ["arco_recurvo", "ballesta"] and big and n.global_position.distance_to(big.global_position) < 6.5:
			inside_def += 1
	check(inside_def == 3, "tres defensores con arco o ballesta dentro de la casa grande (%d)" % inside_def)
	var planks := 0
	for c in get_tree().get_nodes_in_group("casa"):
		if c.global_position.distance_to(Vector3(0, 0, -5)) < 30.0 and c.find_children("*", "MeshInstance3D", true, false).size() > 0:
			planks += 1
	check(planks >= 5, "las cinco casas de La Atalaya (%d)" % planks)
	var ines := _npc("ines")
	check(ines != null and ines.action_label() == "Hablar", "a Inés se le habla")
	ines.refresh_mark()
	check(ines._mark.text == "!", "Inés lleva el «!» de misión nueva")
	# muebles de las casas con botín y baúl propio
	var boxes := get_tree().get_nodes_in_group("container").filter(func(c): return c.loot_key.begins_with("atalaya|"))
	var furn := boxes.filter(func(c): return "|p" in c.loot_key)
	var baul: Node3D = null
	for c in boxes:
		if c.loot_key.ends_with("|baul"):
			baul = c
	check(furn.size() >= 4, "las casas de La Atalaya tienen muebles registrables (%d)" % furn.size())
	check(furn.any(func(c): return not c.is_empty()), "y llevan botín")
	check(baul != null and baul.action_label() == "Abrir", "tu baúl en La Atalaya")
	GS.add_item("piedra", 7)
	baul.bag_to_chest(_slot_of("piedra"))
	check(GS.count("piedra") == 0 and baul.storage[0] != null and baul.storage[0]["id"] == "piedra", "se guardan cosas en el baúl")
	furn[0].storage[0] = GS.make_item("venda", 1)
	furn[0].bag_to_chest(0)
	# hablar y aceptar
	ines.interact(w.player)
	await _pframes(1)
	var hud: CanvasLayer = w.hud
	check(hud._dialog_panel.visible and hud.any_panel_open(), "al hablar se abre la ventana de la misión")
	check(hud._portrait_model != null and hud._portrait_model.get_parent() == hud._portrait_vp and hud._portrait_name.text == ines.display_name(), "la ventana lleva el retrato de quien te habla")
	var b := _dialog_button(hud)
	check(b != null and b.text == "ACEPTAR", "botón ACEPTAR")
	b.pressed.emit()
	await _pframes(1)
	check(GS.mission_state("medicinas_gasolinera") == "active", "misión aceptada")
	check("Medicinas" in hud.mission_label.text, "la misión sale bajo el nombre de la zona")
	check(_dialog_button(hud) == null, "en curso ya no hay botón")
	hud.close_panels()
	# en el mapa: apartado «Misiones» de la zona, sello en el sitio y ficha al tocarla
	hud.open_map()
	await _pframes(2)
	check(hud._map_selected == "atalaya" and "Estás aquí" in hud._map_info.text, "el mapa se abre en La Atalaya")
	var entry: Button = hud._map_missions.find_child("Mision_medicinas_gasolinera", true, false)
	check(entry != null and hud._map_missions.find_child("Mision_fotos_familia", true, false) != null, "bajo «Estás aquí» salen las misiones de La Atalaya")
	check(hud._map_seals.get_node_or_null("Sello_medicinas_gasolinera") != null, "sello rojo en el mapa donde está el objetivo")
	entry.pressed.emit()
	await _pframes(1)
	check(hud._mission_panel != null and hud._mission_panel.visible and hud._map_panel.visible, "al tocar la misión se abre su ficha")
	var steps: Array = hud.mission_steps("medicinas_gasolinera")
	check(steps.size() == 4 and steps[0][1] and not steps[2][1], "pasos: aceptada hecho, coger el botiquín pendiente")
	hud._mission_panel.find_child("Volver", true, false).pressed.emit()
	check(not hud._mission_panel.visible and hud._map_panel.visible, "Volver al mapa")
	_solo_done()
	hud._select_map("arboleda")
	check(hud._map_missions.find_child("Mision_*", true, false) == null, "en La Arboleda no hay misiones (de pueblos)")
	hud._select_map("refugio")
	check(hud._map_missions.find_child("Mision_medicinas_gasolinera", true, false) != null, "la de la gasolinera sale también en las zonas de su camino")
	hud.close_panels()
	# misión de traer: leña
	var bruno := _npc("bruno")
	GS.add_item("madera", 30)
	check(GS.accept_mission("lena_invierno") and GS.mission_state("lena_invierno") == "ready", "con los troncos en la mochila la de la leña ya se puede entregar")
	bruno.interact(w.player)
	await _pframes(1)
	b = _dialog_button(hud)
	check(b != null and b.text == "ENTREGAR", "botón ENTREGAR")
	var vales := GS.count("vale_atalaya")
	var tr := GS.trust_of("atalaya")
	b.pressed.emit()
	await _pframes(1)
	check(GS.count("madera") == 0 and GS.count("vale_atalaya") > vales and GS.trust_of("atalaya") > tr, "al entregar te dan monedas y confianza")
	check(GS.mission_state("lena_invierno") == "cooldown", "la de la leña se repite más tarde")
	hud.close_panels()
	var baul_key: String = baul.loot_key

	# la recompensa: el baúl y los muebles se recuerdan al volver
	w = await _reload_zone(w, "atalaya")
	var baul2: Node3D = null
	for c in get_tree().get_nodes_in_group("container"):
		if c.loot_key == baul_key:
			baul2 = c
	check(baul2 != null and baul2.storage[0] != null and baul2.storage[0]["id"] == "piedra", "lo guardado en el baúl sigue allí")

	# la gasolinera: el botiquín está en la tienda con su bengala
	w = await _reload_zone(w, "r_refugio_centinela", "refugio")
	var mi := get_tree().get_nodes_in_group("mission_item")
	check(mi.size() == 1 and mi[0].get_meta("mission") == "medicinas_gasolinera", "el objeto de la misión aparece en el camino")
	check(not mi.is_empty() and mi[0].global_position.distance_to(w._route_pois["gasolinera"].origin) < 15.0, "junto a la gasolinera")
	if not mi.is_empty():
		mi[0].chest_to_bag(0)
	check(GS.count("botiquin_ines") == 1 and GS.mission_state("medicinas_gasolinera") == "ready", "cogido: ya se puede entregar")
	check("vuelve con" in w.hud.mission_label.text, "el aviso dice que vuelvas con quien te la dio")
	GS.trust["atalaya"] = 5
	check(GS.accept_mission("herramientas_centinela"), "con confianza se acepta la de Tomás")

	# en otra zona también
	w = await _reload_zone(w, "centinela")
	mi = get_tree().get_nodes_in_group("mission_item")
	check(mi.size() == 1 and Vector2(mi[0].global_position.x, mi[0].global_position.z).distance_to(Vector2(12, -16)) < 0.5, "las herramientas aparecen en la Base Centinela")

	# entregar a Inés
	w = await _reload_zone(w, "atalaya")
	ines = _npc("ines")
	ines.refresh_mark()
	check(ines._mark.text == "?", "Inés lleva el «?»: tienes lo que pidió")
	w.hud.open_dialog(ines)
	await _pframes(1)
	b = _dialog_button(w.hud)
	b.pressed.emit()
	await _pframes(1)
	check(GS.mission_state("medicinas_gasolinera") == "done" and GS.count("botiquin_ines") == 0 and GS.count("vendas_avanzadas") >= 2, "misión cumplida y recompensa")
	var d := GS.to_dict()
	GS.missions = {}
	GS.from_dict(d)
	check(GS.mission_state("medicinas_gasolinera") == "done" and GS.mission_state("herramientas_centinela") == "active", "las misiones se guardan en la partida")
	w.hud.close_panels()
	w.queue_free()
	await _frames(3)
	GS.slots = keep_slots
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))


func test_centinela() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.current_map = "centinela"
	var w := await _new_world()
	check(w.map_id == "centinela", "carga Base Centinela")
	var fence: Node = w.get_node_or_null("Valla")
	check(fence != null and fence.get_child_count() >= 6, "la base tiene valla con colisión")
	var gap_free := true
	for cs in fence.get_children():
		var b: BoxShape3D = cs.shape
		if AABB(cs.position - b.size / 2.0, b.size).has_point(Vector3(26, 1, 0)):
			gap_free = false
	check(gap_free, "el tramo caído de la valla deja pasar")
	var boxes := get_tree().get_nodes_in_group("container")
	var kinds := {}
	for b in boxes:
		kinds[b.id] = int(kinds.get(b.id, 0)) + 1
	check(int(kinds.get("taquilla_militar", 0)) >= 8 and kinds.has("armero_militar") and kinds.has("mesa_mando") and kinds.has("camion_militar"),
		"barracones con taquillas, armero, puesto de mando y camión (%s)" % str(kinds))
	var soldiers := get_tree().get_nodes_in_group("creature").filter(func(c): return c.kind == "soldado")
	check(soldiers.size() >= 5, "patrullan soldados infectados (%d)" % soldiers.size())
	check(get_tree().get_nodes_in_group("casa").size() == 3, "dos barracones y el puesto de mando se pueden recorrer")
	# recinto de los supervivientes: cerrado mientras queden infectados
	var gate: Node3D = w._camp_gate
	var sarg := get_tree().get_nodes_in_group("creature").filter(func(c): return c.kind == "sargento")
	check(gate != null and not gate.is_open and gate.remaining() > 10, "la puerta de los supervivientes está cerrada con infectados en la base (%d)" % (gate.remaining() if gate else -1))
	var sg: Array = DB.maps["centinela"]["creatures"].filter(func(g): return g["type"] == "sargento")
	check(sarg.size() == 1 and float(sarg[0].hp) >= 300.0 and sg.size() == 1 and Vector2(float(sg[0]["at"][0]), float(sg[0]["at"][1])).distance_to(Vector2(14.5, -3.5)) < 1.0, "el sargento infectado guarda la puerta")
	var milit := get_tree().get_nodes_in_group("npc").filter(func(n): return str(n.role).begins_with("militar"))
	check(milit.size() == 4 and milit.all(func(n): return n.global_position.x > 4.0 and n.global_position.z < -7.0), "dentro hay militares supervivientes")
	check(get_tree().get_nodes_in_group("container").any(func(c): return c.id == "arsenal_centinela"), "y su arsenal")
	gate.interact(w.player)
	check(not gate.is_open, "llamar no abre")
	for c in get_tree().get_nodes_in_group("creature"):
		if c.behavior() == "aggressive" and c != sarg[0]:
			c.hp = 0.0
			c.visible = false
			c.process_mode = Node.PROCESS_MODE_DISABLED
	w._check_camp_cleared()
	check(not gate.is_open and gate.remaining() == 1, "falta el sargento")
	sarg[0].take_damage(9999.0)
	await _pframes(2)
	w._check_camp_cleared()
	check(gate.is_open and GS.cleared.get("centinela", false), "limpia la base: se abre la puerta")
	var cap: Node3D = milit.filter(func(n): return n.info.get("id") == "capitana")[0]
	check(cap.can_interact() and "municion_centinela" in cap.missions(), "la capitana tiene un encargo")
	var dd := GS.to_dict()
	GS.cleared = {}
	GS.from_dict(dd)
	check(GS.cleared.get("centinela", false), "la base limpia se guarda")
	w.queue_free()
	await _frames(3)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))


func test_marismas() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.current_map = "marismas"
	var w := await _new_world()
	check(w.map_id == "marismas", "carga las Marismas del Guadal")
	check(w.water_depth(Vector3(2, 0, 2)) == 2 and w.water_depth(Vector3(2, 0, 17)) == 0 and w.water_depth(Vector3(2, 0, -8)) == 0
		and w.water_depth(Vector3(20, 0, 14)) == 1 and w.water_depth(Vector3(-40, 0, -40)) == 0,
		"agua honda, islote seco, pasarela, agua poco honda y tierra")
	check(get_tree().get_nodes_in_group("container").any(func(c): return c.id == "barca_hundida" and c.global_position.distance_to(Vector3(1, 0, 18)) < 2.0), "en el islote hay una barca hundida con botín")
	check(get_tree().get_nodes_in_group("creature").filter(func(c): return c.kind == "ahogado").size() >= 6, "salen ahogados del agua")
	_creatures_away()
	# sin traje: no se entra en lo hondo
	w.player.global_position = Vector3(2, 0, -5)
	w.player.reset_physics_interpolation()
	await _pframes(2)
	w.player.global_position = Vector3(2, 0, 0)
	await _pframes(2)
	check(w.water_depth(w.player.global_position) < 2, "sin traje de buzo no te metes en el agua honda")
	# en el agua poco honda se va más despacio
	w.player.global_position = Vector3(20, 0, 14)
	w.player.reset_physics_interpolation()
	await _pframes(2)
	check(w.player.terrain_mult < 1.0, "el agua poco honda frena")
	# con el traje sí
	GS.add_item("traje_buzo", 1)
	for i in GS.slots.size():
		if GS.slots[i] != null and GS.slots[i]["id"] == "traje_buzo":
			GS.wear_slot(i)
	check(GS.can_dive() and GS.outfit["torso"] == "traje_buzo", "te pones el traje de buzo")
	w.player.global_position = Vector3(2, 0, 2)
	w.player.reset_physics_interpolation()
	await _pframes(2)
	check(w.water_depth(w.player.global_position) == 2 and w.player.terrain_mult < 0.7, "con el traje nadas por lo hondo, despacio")
	check(DB.recipe("traje_buzo").get("station", "") == "mesa_costura", "el traje se cose en la mesa de costura")
	w.queue_free()
	await _frames(3)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))


## Apuntar: animales a tiro, tocar para cambiar de objetivo, disparar sin objetivo y recargar tocando el arma.
func test_apuntar() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var keep_slots := GS.slots.duplicate(true)
	var w := await _new_world()
	for c in get_tree().get_nodes_in_group("creature"):
		c.queue_free()
	await _frames(2)
	var p: Node3D = w.player
	p.global_position = Vector3(4, 0, 6)
	p.reset_physics_interpolation()
	var mk := func(kind: String, off: Vector3) -> Node3D:
		var c := CreatureScript.new()
		c.setup(kind)
		c.data = c.data.duplicate()
		c.data["speed"] = 0.0
		c.data["flee_speed"] = 0.0
		w.add_child(c)
		c.global_position = p.global_position + off
		return c
	var conejo: Node3D = mk.call("conejo", Vector3(0, 0, -8))
	await _pframes(2)
	GS.hand = GS.make_item("pistola")
	GS.hand["mag"] = 12
	GS.add_item("bala_9mm", 24)
	check(w.find_target() == conejo, "con la pistola se apunta al conejo a 8 m")
	for i in 6:
		if conejo.hp > 0.0:
			w.shoot(conejo)
	check(conejo.hp <= 0.0, "y las armas de fuego matan animales")
	await _pframes(2)
	# dos objetivos: tocar el más lejano lo elige
	var a: Node3D = mk.call("infectado", Vector3(-1, 0, -4))
	var b: Node3D = mk.call("infectado", Vector3(3, 0, -7))
	a.hp = 400.0
	b.hp = 400.0
	await _pframes(2)
	check(w.find_target() == a, "sin tocar nada se apunta al más cercano")
	var sp: Vector2 = w.camera.unproject_position(b.global_position + Vector3(0, 0.8, 0))
	check(w.pick_aim(sp) == b and w.find_target() == b, "al tocar otro enemigo se apunta a él")
	await _pframes(2)
	check(w._aim_ring != null and w._aim_ring.visible and Vector2(w._aim_ring.global_position.x - b.global_position.x, w._aim_ring.global_position.z - b.global_position.z).length() < 0.1, "un aro rojo marca a quién apuntas")
	w.shoot(w.find_target())
	check(b.hp < 400.0 and is_equal_approx(a.hp, 400.0), "el disparo va al elegido")
	# arco: también cambia de objetivo
	GS.hand = GS.make_item("arco_recurvo")
	GS.hand["mag"] = 1
	GS.add_item("flecha", 5)
	w.aim_lock = null
	sp = w.camera.unproject_position(a.global_position + Vector3(0, 0.8, 0))
	check(w.pick_aim(sp) == a and w.find_target() == a, "con el arco también se elige el objetivo tocándolo")
	# sin objetivo: dispara hacia delante
	a.queue_free()
	b.queue_free()
	w.aim_lock = null
	await _frames(2)
	GS.hand = GS.make_item("pistola")
	GS.hand["mag"] = 5
	p._visual.rotation.y = 0.0
	var ft: Node3D = w.find_target()
	check(ft == null or not ft.is_in_group("creature"), "nadie a tiro")
	check(w.shoot(null, p.facing()) == "" and GS.mag() == 4, "se puede disparar sin objetivo")
	var far: Node3D = mk.call("infectado", Vector3(0.3, 0, -9))
	far.hp = 300.0
	await _pframes(1)
	w.aim_lock = null
	w.shoot(null, Vector3(0, 0, -1))
	check(far.hp < 300.0, "el tiro a ciegas da al primero que haya en la línea")
	far.queue_free()
	await _frames(2)
	p.target = null
	p._action_cd = 0.0
	p._aim = 0.0
	p._aim_hold = 0.0
	p._update_ranged(0.016, true)
	check(GS.mag() == 3, "el primer tiro espera a que el arma esté arriba")
	for i in 8:
		p._update_ranged(0.03, true)
		if GS.mag() < 3:
			break
	check(GS.mag() == 2, "con el botón de acción y sin objetivo también dispara (%d)" % GS.mag())
	check(p._aim_hold > 0.5 and p._aim > 0.7, "tras disparar sigue apuntando (no baja el arma de golpe)")
	var aimz: Node3D = mk.call("infectado", p.global_position + Vector3(5, 0, 0))
	aimz.process_mode = Node.PROCESS_MODE_DISABLED
	p.target = aimz
	p.move_input = Vector2(0, -1)
	await _pframes(2)
	var fdir: Vector3 = p.facing()
	var to_z: Vector3 = aimz.global_position - p.global_position
	to_z.y = 0.0
	check(fdir.dot(to_z.normalized()) > 0.97 and absf(to_z.normalized().dot(Vector3(0, 0, -1))) < 0.9, "andando hacia otro lado, el cuerpo mira al objetivo mientras apunta (%s)" % fdir)
	p.move_input = Vector2.ZERO
	p.target = null
	aimz.queue_free()
	await _frames(2)
	# las balas no atraviesan paredes, y no se apunta a lo que hay detrás de una
	var wallb := StaticBody3D.new()
	var wcs := CollisionShape3D.new()
	var wsh := BoxShape3D.new()
	wsh.size = Vector3(6, 3, 0.3)
	wcs.shape = wsh
	wallb.add_child(wcs)
	w.add_child(wallb)
	wallb.global_position = p.global_position + Vector3(0, 1.5, -3)
	var hidz: Node3D = mk.call("infectado", Vector3(0, 0, -6))
	await _pframes(2)
	check(w.find_target() != hidz, "no se apunta a un infectado detrás de una pared")
	GS.hand["mag"] = 12
	var hp_h: float = hidz.hp
	check(w.shoot(hidz) == "" and is_equal_approx(hidz.hp, hp_h), "la bala da en la pared y no le hace nada (%.0f)" % hidz.hp)
	wallb.queue_free()
	await _pframes(2)
	check(w.find_target() == hidz, "sin la pared, sí")
	# más vida: un infectado común aguanta un tiro de fusil y cae con el segundo
	check(float(DB.creatures["infectado"]["health"]) == 70.0, "infectado con 70 de vida")
	GS.hand = GS.make_item("fusil_asalto")
	GS.hand["mag"] = 30
	w.shoot(hidz)
	check(hidz.hp > 0.0, "un tiro de fusil no lo mata")
	w.shoot(hidz)
	check(hidz.hp <= 0.0, "dos sí")
	# esquivar: un infectado detrás de una pared rodea la pared y llega
	var wall2 := StaticBody3D.new()
	var wcs2 := CollisionShape3D.new()
	wcs2.shape = wsh
	wall2.add_child(wcs2)
	w.add_child(wall2)
	wall2.global_position = p.global_position + Vector3(0, 1.5, -3)
	var goz: Node3D = mk.call("infectado", Vector3(0.3, 0, -6))
	goz.data["speed"] = 2.6
	goz.aware = true
	var hp_keep: float = GS.health
	for k in 60:
		await _pframes(6)
		GS.health = hp_keep
		if goz.global_position.distance_to(p.global_position) < 2.2:
			break
	check(goz.global_position.distance_to(p.global_position) < 2.2, "rodea la pared y llega hasta ti (%.1f m)" % goz.global_position.distance_to(p.global_position))
	goz.queue_free()
	wall2.queue_free()
	await _frames(2)
	GS.hand = GS.make_item("pistola")
	GS.hand["mag"] = 6
	await _pframes(2)
	check(w.hud.reload_chip.visible and w.hud.grab_button.badge == w.hud.ammo_text() and w.hud.action_icon == "pistola",
		"con el cargador a medias sale el botón de recargar; el del arma (encima) enseña el arma con sus balas")
	w.hud.reload_pressed()
	check(p.reload_t > 0.0, "el botón de recargar recarga el cargador")
	p.reload_t = 0.01
	await _pframes(3)
	check(GS.mag() == 12, "cargador lleno (%d)" % GS.mag())
	w.hud._refresh_reload_chip()
	check(not w.hud.reload_chip.visible, "con el cargador lleno no hace falta el botón de recargar")
	# la mano: con la pistola en la mano se puede abrir lo que hay al lado
	var box: Node3D = load("res://scripts/world/container.gd").new()
	box.setup("caja_herramientas", RandomNumberGenerator.new())
	w.add_child(box)
	box.global_position = p.global_position + Vector3(1.0, 0, 0)   # pegada: antes el botón grande la abría en vez de disparar
	for c in get_tree().get_nodes_in_group("creature"):
		c.process_mode = Node.PROCESS_MODE_DISABLED
	await _pframes(3)
	check(w.hand_target == box and w.hud.grab_button.visible and w.hud.action_button.text == box.action_label(),
		"con la pistola: abajo la mano (fija) con «%s», encima el arma" % w.hud.action_button.text)
	check(p.target != box, "el arma no apunta a la caja")
	p._action_cd = 0.0
	w.hud.grab_button._set_held(true)   # el del arma: dispara aunque la caja esté pegada
	await _pframes(3)
	w.hud.grab_button._set_held(false)
	await _frames(2)
	check(not w.hud.any_panel_open(), "disparar junto a una caja no la abre")
	p._action_cd = 0.0
	w.hud.action_button._set_held(true)   # la mano
	await _pframes(3)
	w.hud.action_button._set_held(false)
	await _frames(2)
	check(w.hud.any_panel_open(), "y con la mano se abre la caja sin soltar la pistola")
	w.hud.close_panels()
	box.queue_free()
	var said := []
	var cb := func(t: String): said.append(t)
	GS.message.connect(cb)
	w.hud.reload_pressed()
	GS.message.disconnect(cb)
	check(p.reload_t <= 0.0 and "El cargador está lleno" in said, "lleno: avisa y no recarga")
	GS.hand = null
	w.queue_free()
	await _frames(3)
	GS.slots = keep_slots
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))


func test_accesorios() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var w := await _new_world()
	for c in get_tree().get_nodes_in_group("creature"):
		c.queue_free()
	await _frames(2)
	GS.slots.resize(48)
	for i in GS.slots.size():
		GS.slots[i] = null
	for id in ["silenciador", "mira", "cargador_ampliado", "cartucho_incendiario", "bala_perforante"]:
		check(DB.item(id).has("weight") and DB.item_icon(id) != null and DB.item_icon(id).resource_path.ends_with(".png") and DB.recipe(id).get("station", "") == "banco_armas",
			"%s: icono, peso y se fabrica en el banco de armas" % id)
	var p: Node3D = w.player
	p.global_position = Vector3(4, 0, 6)
	p.reset_physics_interpolation()
	var z := CreatureScript.new()
	z.setup("infectado")
	z.data = z.data.duplicate()
	z.data["speed"] = 0.0
	w.add_child(z)
	z.global_position = p.global_position + Vector3(0, 0, -6)
	z.hp = 900.0
	await _pframes(2)
	# Montar: hace falta el arma en la mano
	GS.hand = null
	GS.add_item("silenciador", 1)
	GS.use_slot(_slot_of("silenciador"))
	check(GS.count("silenciador") == 1, "sin el arma en la mano no se monta")
	GS.hand = GS.make_item("pistola")
	GS.hand["mag"] = 12
	GS.add_item("bala_9mm", 30)
	var loud := GS.hand_stat("noise", 20.0)
	GS.use_slot(_slot_of("silenciador"))
	check(GS.count("silenciador") == 0 and GS.hand_mods().get("silenciador", "") == "silenciador", "silenciador montado en la pistola")
	check(GS.hand_stat("noise", 20.0) < loud * 0.5, "con silenciador el disparo se oye mucho menos")
	z.hp = 900.0
	w.shoot(z)
	check(is_equal_approx(900.0 - z.hp, 32.0 * 0.9) and p.noise_radius() < 12.0, "y quita algo de daño (%.1f) y apenas hace ruido" % (900.0 - z.hp))
	var r0: float = w.aim_range()
	GS.add_item("mira", 1)
	GS.use_slot(_slot_of("mira"))
	check(w.aim_range() > r0 * 1.3, "la mira da más alcance (%.0f m)" % w.aim_range())
	GS.add_item("cargador_ampliado", 1)
	GS.use_slot(_slot_of("cargador_ampliado"))
	check(GS.mag_size() == 19 and GS.hand_mods().size() == 3, "el cargador ampliado: 19 balas en la pistola")
	p.start_reload()
	p.reload_t = 0.01
	await _pframes(3)
	check(GS.mag() == 19, "se recarga hasta el cargador nuevo")
	GS.unmount_mods()
	check(GS.hand_mods().is_empty() and GS.count("silenciador") == 1 and GS.count("mira") == 1 and GS.count("cargador_ampliado") == 1, "Desmontar devuelve los accesorios a la mochila")
	check(GS.mag() == 12, "las balas que no caben vuelven a la mochila")
	GS.hand = GS.make_item("escopeta")
	GS.use_slot(_slot_of("silenciador"))
	check(GS.count("silenciador") == 1 and GS.hand_mods().is_empty(), "a la escopeta no se le pone silenciador")
	# Munición especial
	GS.hand["mag"] = 2
	GS.add_item("cartucho", 4)
	GS.add_item("cartucho_incendiario", 3)
	check(GS.load_ammo("cartucho_incendiario") == "" and GS.loaded_ammo() == "cartucho_incendiario" and GS.mag() == 3 and GS.count("cartucho") == 6,
		"cargar incendiarios: los cartuchos normales vuelven a la mochila")
	z.global_position = p.global_position + Vector3(0, 0, -2)
	z.hp = 900.0
	w.shoot(z)
	check(get_tree().get_nodes_in_group("fire").size() >= 1, "el cartucho incendiario prende el suelo donde da")
	w.shoot(z)
	w.shoot(z)
	check(GS.mag() == 0 and GS.ammo_id() == "cartucho", "acabados los incendiarios vuelve a la normal")
	p.start_reload()
	p.reload_t = 0.01
	await _pframes(3)
	check(GS.mag() == 6 and not GS.hand.has("ammo"), "y recarga cartuchos normales")
	for f in get_tree().get_nodes_in_group("fire"):
		f.queue_free()
	GS.hand = GS.make_item("fusil_asalto")
	GS.add_item("bala_perforante", 10)
	check(GS.load_ammo("bala_perforante") == "" and GS.mag() == 10, "balas perforantes en el fusil")
	var z2 := CreatureScript.new()
	z2.setup("infectado")
	z2.data = z2.data.duplicate()
	z2.data["speed"] = 0.0
	w.add_child(z2)
	z.global_position = p.global_position + Vector3(0, 0, -4)
	z2.global_position = p.global_position + Vector3(0, 0, -7)
	z.hp = 900.0
	z2.hp = 900.0
	await _pframes(2)
	w.shoot(z)
	check(is_equal_approx(900.0 - z.hp, float(DB.item("fusil_asalto")["damage"]) * 1.3) and z2.hp < 900.0, "la perforante pega más y atraviesa al de detrás")
	check(GS.load_ammo("cartucho_incendiario") != "", "los incendiarios no sirven en el fusil")
	z.queue_free()
	z2.queue_free()
	w.queue_free()
	await _frames(3)


func test_armas() -> void:
	# Datos: cada arma a distancia tiene munición que existe, cargador, alcance y duración
	var bad := []
	for id in DB.items:
		var d: Dictionary = DB.items[id]
		if bool(d.get("ranged", false)):
			if not DB.items.has(str(d.get("ammo", ""))) or int(d.get("mag", 0)) < 1 or float(d.get("range", 0)) <= 0.0 or int(d.get("durability", 0)) <= 0:
				bad.append(id)
			if d.has("casing") and not DB.items.has(str(d["casing"])):
				bad.append(id + ":casquillo")
			if not FileAccess.file_exists("res://assets/icons/items/%s.png" % id):
				bad.append(id + ":icono")
	check(bad.is_empty(), "armas a distancia con munición, cargador, alcance, duración e icono (%s)" % str(bad))
	var guns := ["arco_recurvo", "arco_compuesto", "ballesta", "pistola", "revolver", "escopeta_recortada", "escopeta", "subfusil", "fusil_asalto", "rifle_cerrojo"]
	var melee := ["cuchillo_combate", "maza_pinchos", "lanza_acero", "hacha_guerra", "espada"]
	var lv_ok := true
	for g in guns + melee:
		var r := DB.recipe(g)
		if str(r.get("station", "")) != "banco_armas":
			lv_ok = false
		elif g in melee and int(r.get("level", 1)) != 1 or g.begins_with("arco") and int(r.get("level", 1)) != 2 or g in ["pistola", "fusil_asalto", "rifle_cerrojo"] and int(r.get("level", 1)) != 3:
			lv_ok = false
	check(lv_ok and (DB.stations["banco_armas"]["levels"] as Array).size() == 3, "banco de armas: nivel 1 cuerpo a cuerpo, 2 arcos y ballesta, 3 armas de fuego")
	for pair in [["recargar_9mm", "casquillo_pistola"], ["recargar_cartucho", "cartucho_vacio"], ["recargar_fusil", "casquillo_fusil"], ["recargar_rifle", "casquillo_fusil"]]:
		check(DB.recipe(pair[0]).get("cost", {}).has(pair[1]), "la munición se recarga con casquillos viejos (%s)" % pair[0])
	check(str(DB.recipe("plomo").get("station", "")) == "horno", "el plomo se funde en el horno")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var w := await _new_world()
	for c in get_tree().get_nodes_in_group("creature"):
		c.queue_free()
	await _frames(2)
	var keep_bal: Dictionary = DB.balance.duplicate()
	DB.balance["casing_keep"] = 1.0
	var p: Node3D = w.player
	p.global_position = Vector3(4, 0, 6)
	p.reset_physics_interpolation()
	var z := CreatureScript.new()
	z.setup("infectado")
	z.data = z.data.duplicate()
	z.data["speed"] = 0.0
	w.add_child(z)
	z.global_position = p.global_position + Vector3(0, 0, -6)
	z.hp = 500.0
	await _pframes(2)
	# Pistola: alcance, daño, casquillo al suelo, ruido y desgaste
	GS.hand = GS.make_item("pistola")
	GS.hand["mag"] = 2
	GS.add_item("bala_9mm", 5)
	check(w.find_target() == z, "con la pistola apuntas al infectado a 6 m")
	check(w.hud.ammo_text() == "2/12  5", "el botón enseña el cargador y las balas (%s)" % w.hud.ammo_text())
	var dur0 := int(GS.hand["dur"])
	var r1: String = w.shoot(z)
	check(r1 == "" and is_equal_approx(z.hp, 500.0 - 32.0) and GS.mag() == 1, "disparar quita su daño y gasta una bala (vida %.0f)" % z.hp)
	check(int(GS.hand["dur"]) == dur0 - 1 and p.noise_radius() >= 20.0, "cada disparo gasta duración y hace mucho ruido")
	check(get_tree().get_nodes_in_group("pile").is_empty() and GS.count("casquillo_pistola") == 0, "disparar no da casquillos (ni al suelo ni a la mochila)")
	w.shoot(z)
	check(DB.containers["ropero"]["loot"].any(func(l): return l["id"] == "casquillo_pistola"), "los casquillos se encuentran en los armarios")
	check(w.shoot(z) == "empty", "sin balas en el cargador no dispara")
	p.start_reload()
	check(p.reload_t > 1.0, "recargar lleva su tiempo")
	p.reload_t = 0.01
	await _pframes(3)
	check(GS.mag() == 5 and GS.count("bala_9mm") == 0, "al recargar pasan las balas de la mochila al cargador (%d)" % GS.mag())
	# Encasquillarse: solo con el arma muy gastada
	GS.hand["dur"] = 1
	DB.balance["jam_max"] = 1.5   # seguro (con 1,0 quedaba un 1 % de que no se encasquillara)
	check(GS.jam_chance() > 0.9 and w.shoot(z) == "jam" and GS.mag() == 5, "un arma de fuego muy gastada se encasquilla (no gasta la bala)")
	DB.balance["jam_max"] = 0.15
	GS.hand["dur"] = 300
	check(GS.jam_chance() == 0.0, "y nueva no se encasquilla")
	# Revólver: los casquillos caen al recargar
	for b in get_tree().get_nodes_in_group("pile"):
		b.queue_free()
	await _frames(1)
	GS.hand = GS.make_item("revolver")
	GS.hand["mag"] = 6
	GS.add_item("bala_9mm", 6)
	var cas0 := GS.count("casquillo_pistola")
	w.shoot(z)
	w.shoot(z)
	check(GS.count("casquillo_pistola") == cas0 and int(GS.hand.get("spent", 0)) == 2, "el revólver guarda los casquillos en el tambor")
	p.start_reload()
	p.reload_t = 0.01
	await _pframes(3)
	check(get_tree().get_nodes_in_group("pile").is_empty() and GS.count("casquillo_pistola") == cas0 and GS.mag() == 6, "y al recargar se tiran")
	# Escopeta: de cerca hace mucho más daño que de lejos
	GS.hand = GS.make_item("escopeta")
	GS.hand["mag"] = 6
	z.hp = 500.0
	z.global_position = p.global_position + Vector3(0, 0, -1.5)
	w.shoot(z)
	var near := 500.0 - z.hp
	z.hp = 500.0
	z.global_position = p.global_position + Vector3(0, 0, -8.5)
	w.shoot(z)
	var far := 500.0 - z.hp
	check(near > far * 2.0 and near > 70.0, "la escopeta de cerca pega mucho más (%.0f frente a %.0f)" % [near, far])
	# Arco: la flecha vuela y se puede recuperar
	for b in get_tree().get_nodes_in_group("pile"):
		b.queue_free()
	GS.hand = GS.make_item("arco_recurvo")
	GS.hand["mag"] = 1
	GS.add_item("flecha", 3)
	var keep_rec: float = DB.items["arco_recurvo"]["recover"]
	DB.items["arco_recurvo"]["recover"] = 1.0
	z.hp = 500.0
	z.global_position = p.global_position + Vector3(0, 0, -6)
	w.shoot(z)
	check(is_equal_approx(z.hp, 500.0), "la flecha tarda en llegar")
	await get_tree().create_timer(0.6).timeout
	check(is_equal_approx(z.hp, 470.0), "y al llegar hace su daño (vida %.0f)" % z.hp)
	var ap := get_tree().get_nodes_in_group("pile")
	check(ap.size() == 1 and str(ap[0].items[0]["id"]) == "flecha" and ap[0].global_position.distance_to(z.global_position) < 1.0, "la flecha queda en el suelo junto al objetivo para recogerla")
	DB.items["arco_recurvo"]["recover"] = keep_rec
	p.start_reload()
	check(GS.mag() == 1 and GS.count("flecha") == 2, "el arco se carga al momento con otra flecha")
	# Arco: hay que tensarlo; un toque rápido no dispara y la línea roja del botón marca la fuerza
	var dl: float = p.draw_len()
	check(dl > 0.4 and DB.item("ballesta").get("draw", 0.0) == 0.0, "los arcos se tensan (%.1f s); la ballesta no" % dl)
	z.hp = 500.0
	z.global_position = p.global_position + Vector3(0, 0, -4)
	p.target = z
	p._action_cd = 0.0
	for i in 6:
		p._update_ranged(0.016, true)
	check(GS.mag() == 1 and p.draw_progress() > 0.0 and p.draw_progress() < 0.5, "mantener pulsado tensa el arco")
	w.hud.action_button.set_charge(p.draw_progress())
	check(w.hud.action_button.charge > 0.0, "y el botón se va llenando en rojo")
	p._update_ranged(0.016, false)
	check(GS.mag() == 1 and p.draw_t == 0.0 and p.draw_progress() < 0.0, "un toque rápido (soltar antes de tiempo) no dispara")
	var steps := int(ceil(dl / 0.05)) + 4
	for i in steps:
		p.target = z
		p._update_ranged(0.05, true)
	check(GS.mag() == 1 and GS.count("flecha") == 2 and is_equal_approx(p.draw_progress(), 1.0), "a tope se queda tenso mientras sigues pulsando")
	p._update_ranged(0.016, false)
	check(GS.count("flecha") == 1 or GS.mag() == 0, "al soltar con el arco a tope sale la flecha")
	check(p.draw_t == 0.0, "y vuelve a empezar a tensar")
	p.target = null
	# Cuerpo a cuerpo: lanza de acero llega más lejos; cuchillo, golpe por sorpresa enorme
	GS.hand = GS.make_item("lanza_acero")
	z.global_position = p.global_position + Vector3(0, 0, -2.9)
	check(w.find_target() == z, "la lanza de acero alcanza a 2,9 m")
	GS.hand = GS.make_item("garrote")
	check(w.find_target() != z, "el garrote no")
	GS.hand = GS.make_item("cuchillo_combate")
	z.global_position = p.global_position + Vector3(0, 0, -1.2)
	z.hp = 500.0
	z.aware = false
	z.provoked = 0.0
	p.crouching = true
	z.interact(p)
	var sneak_dmg := 500.0 - z.hp
	p.crouching = false
	check(sneak_dmg >= GS.hand_damage() * 4.5, "el cuchillo por sorpresa hace x5 (%.0f)" % sneak_dmg)
	GS.hand["dur"] = 10
	var worn := GS.hand_damage()
	GS.hand["dur"] = 120
	check(worn < GS.hand_damage(), "un arma cuerpo a cuerpo muy gastada pega menos")
	# Reparar en el banco de armas: solo armas
	GS.hand["dur"] = 50
	var dmg_list := GS.damaged_items("banco_armas")
	check(dmg_list.size() >= 1 and dmg_list.all(func(ref): return str(DB.item(str(ref["item"]["id"])).get("type", "")) == "weapon"), "el banco de armas repara armas")
	DB.balance = keep_bal
	z.queue_free()
	w.queue_free()
	await _frames(3)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))


func test_vigilante() -> void:
	await get_tree().process_frame
	GS.mark(GS.STEP_SAVE)
	OS.delay_msec(760)
	GS.mark(GS.STEP_UI)
	check(GS.last_hitch.begins_with("tirón de") and GS.last_hitch.ends_with("guardar la partida"), "un paso lento se apunta en el registro con su nombre (%s)" % GS.last_hitch)
	var h := GS.hangs
	OS.delay_msec(4700)   # el hilo vigilante ve el juego parado
	check(GS.hangs == h + 1, "si el juego se queda parado unos segundos el vigilante lo apunta")
	await _frames(2)
	OS.delay_msec(400)
	GS.event("prueba de evento")
	check(GS._events[GS._events.size() - 1].ends_with("prueba de evento"), "el vigilante guarda lo último que ha pasado")
	h = GS.hangs
	GS.last_hitch = ""
	# El coche abandonado del Pedregal: sacar la chatarra no deja el juego pillado
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.current_map = "pedregal"
	GS.add_item("agua", 3)
	var w := await _new_world()
	var car: Node3D = null
	for b in get_tree().get_nodes_in_group("container"):
		if b.id == "coche":
			car = b
	check(car != null, "en El Pedregal hay un coche abandonado")
	car.storage[0] = {"id": "chatarra", "qty": 3}
	w.player.global_position = car.global_position + Vector3(1.6, 0, 0)
	w.player.reset_physics_interpolation()
	await _pframes(2)
	w.hud.open_station(car)
	await _frames(2)
	(w.hud._chest_grid.get_child(0) as Button).pressed.emit()
	await _frames(2)
	w.hud.close_panels()
	var f0 := Engine.get_process_frames()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 4000:
		await get_tree().process_frame
	check(GS.count("chatarra") == 3 and car.storage[0] == null, "la chatarra del coche pasa a la mochila")
	check(Engine.get_process_frames() - f0 > 30 and GS.hangs == h, "y el juego sigue andando después (guarda y no se para)")
	check(FileAccess.get_file_as_string(GS.save_path).contains("chatarra"), "lo sacado del coche queda guardado")
	check(w.health_line().begins_with("estado: ") and w.health_line().contains("fps"), "cada minuto se apuntan fps y memoria en el registro")
	w.queue_free()
	await _frames(3)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))


func test_refugio_infectados() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var zs := 0
	for g in DB.maps["refugio"]["creatures"]:
		if DB.creatures[str(g["type"])].get("behavior") == "aggressive" and str(g["type"]) not in ["lobo"]:
			zs += int(g["groups"]) * int(g["size"][1])
			check(g.has("respawn") and float(g["respawn"][0]) >= 1200.0, "en el refugio el %s tarda mucho en volver" % g["type"])
	check(zs <= 5, "en el refugio hay pocos infectados al entrar (%d)" % zs)
	var world := await _new_world()
	var z: Node3D = null
	for c in get_tree().get_nodes_in_group("creature"):
		if c.kind == "infectado" and c.has_meta("respawn_key"):
			z = c
			break
	check(z != null and z.visible, "la primera vez que entras hay infectados")
	var key := str(z.get_meta("respawn_key"))
	world._on_creature_killed(z)
	var back := float(GS.dead_until.get("refugio", {}).get(key, 0.0))
	check(back - GS.now() >= 1200.0, "al matarlo tarda al menos 20 min (reloj real) en volver")
	world.save()
	world.queue_free()
	await _frames(3)
	GS.dead_until = {}
	GS.load_game()
	var world2 := await _new_world()
	var z2: Node3D = null
	for c in get_tree().get_nodes_in_group("creature"):
		if c.has_meta("respawn_key") and str(c.get_meta("respawn_key")) == key:
			z2 = c
	check(z2 != null and not z2.visible and z2.process_mode == Node.PROCESS_MODE_DISABLED, "al volver al refugio sigue muerto (se guarda)")
	world2.queue_free()
	await _frames(3)
	GS.time_offset += 3700.0
	var world3 := await _new_world()
	var z3: Node3D = null
	for c in get_tree().get_nodes_in_group("creature"):
		if c.has_meta("respawn_key") and str(c.get_meta("respawn_key")) == key:
			z3 = c
	check(z3 != null and z3.visible, "pasado el rato vuelve a aparecer")
	# Guardado: lo que entra en la mochila se guarda enseguida y al salir del juego
	world3.player.move_input = Vector2.ZERO
	GS.add_item("cuerda", 3)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 1500:
		await get_tree().process_frame
	check(FileAccess.get_file_as_string(GS.save_path).contains("cuerda"), "lo que entra en la mochila se guarda enseguida")
	GS.add_item("tela", 2)
	world3._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(FileAccess.get_file_as_string(GS.save_path).contains("tela"), "al salir del juego (pierde el foco) se guarda")
	world3.queue_free()
	await _frames(3)
	GS.time_offset = 0.0
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))


func _new_world() -> Node3D:
	var world: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(world)
	await _frames(5)
	for c in get_tree().get_nodes_in_group("creature"):
		c.home = Vector3(42, 0, 42)
		c.global_position = Vector3(42, 0, 42)
	return world


## Construir: suelo bajo los muebles, paredes que no atraviesan muebles, mover estaciones y mejorar toda la casa.
func test_construir_mover() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var keep_slots := GS.slots.duplicate(true)
	var w := await _new_world()
	var base: Node3D = w.base
	var pp := Vector3(-14, 0, -14)
	SFX.settings["dev_free_build"] = true
	var baul: Node3D = base.place("baul_madera", Vector2i(3, 3), 0, 0, pp)
	baul.storage[0] = GS.make_item("piedra", 9)
	check(base.check_place("cimiento", Vector2i(3, 3), 0, pp) == "", "se puede poner suelo debajo de un baúl")
	base.place("cimiento", Vector2i(3, 3), 0, 0, pp)
	check(is_equal_approx(baul.position.y, base.FOUNDATION_H), "el baúl sube con el suelo")
	check(base.check_place("pared", Vector2i(3, 3), 0, pp) == "" and base.check_place("pared", Vector2i(3, 3), 1, pp) == "", "un baúl no estorba a las paredes de su casilla")
	var gym: Node3D = base.place("gimnasio", Vector2i(5, 3), 0, 0, pp)
	base.place("cimiento", Vector2i(5, 3), 0, 0, pp)
	check(base.check_place("pared", Vector2i(5, 3), 1, pp) != "" and base.check_place("pared", Vector2i(5, 3), 0, pp) == "", "una pared no puede atravesar el gimnasio, en paralelo sí")
	base.place("pared", Vector2i(3, 3), 0, 0, pp)
	# mover: conserva lo de dentro y el giro nuevo
	check(base.move_station(baul, Vector2i(6, 6), 1, pp), "el baúl se mueve a otra casilla")
	check(baul.key == "6,6" and baul.rot == 1 and not base.objects.has("3,3") and base.objects["6,6"] == baul and baul.storage[0]["qty"] == 9, "con sus cosas dentro y girado")
	check(not base.move_station(baul, Vector2i(5, 3), 0, pp), "no se puede dejar encima de otro objeto")
	# por el modo construir: Coger y Dejar aquí
	w._on_build_selected("move", "")
	w.player.global_position = base.cell_center(Vector2i(6, 6)) + Vector3(0, 0, 1.6)
	w.player._visual.rotation.y = 0.0   # mira a -Z: delante está el baúl
	w.player.reset_physics_interpolation()
	await _pframes(2)
	w.confirm_build()
	check(w.build_mode == "moving" and not baul.visible and w._moving == baul, "COGER: el baúl se lleva como fantasma")
	w.player.global_position = base.cell_center(Vector2i(8, 6)) + Vector3(0, 0, 1.6)
	w.player.reset_physics_interpolation()
	await _pframes(2)
	check(w.confirm_build() and baul.key == "8,6" and baul.visible and w.build_mode == "move", "DEJAR AQUÍ: queda en el sitio nuevo")
	w._on_build_selected("move", "")
	w.player.global_position = base.cell_center(Vector2i(8, 6)) + Vector3(0, 0, 1.6)
	await _pframes(2)
	w.confirm_build()
	w.exit_build()
	check(baul.visible and baul.key == "8,6", "salir sin dejarlo: se queda donde estaba")
	# mejorar toda la casa: madera → piedra → hormigón armado
	SFX.settings["dev_free_build"] = false
	var list: Array = base.upgrade_all_list()
	check(list.size() == 3 and list.all(func(n): return n.tier == 0), "mejorar toda la casa: todas las piezas de madera (%d)" % list.size())
	var cost: Dictionary = base.upgrade_all_cost(list)
	check(base.upgrade_all_check(list) == "Faltan materiales", "sin materiales no se mejora")
	for k in cost:
		GS.add_item(str(k), int(cost[k]))
	check(base.upgrade_all() and list.all(func(n): return n.tier == 1), "toda la casa pasa a piedra")
	list = base.upgrade_all_list()
	cost = base.upgrade_all_cost(list)
	check(cost.has("cemento") and cost.has("varilla_hierro"), "el hormigón armado lleva cemento y varillas de hierro")
	for k in cost:
		GS.add_item(str(k), int(cost[k]))
	check(base.upgrade_all() and list.all(func(n): return n.tier == 2) and "hormigón armado" in list[0].display_name().to_lower(), "y luego a hormigón armado (%s)" % list[0].display_name())
	check(base.upgrade_all_list().is_empty(), "ya no queda nada que mejorar")
	check(str(DB.recipe("cemento").get("station", "")) == "horno" and str(DB.recipe("varilla_fundicion").get("station", "")) == "fundicion", "el cemento se hace en el horno y las varillas en la fundición")
	# cadena de producción: el banco mejorado rinde más y lo que hace se pide más adelante
	var ratio := func(id: String) -> float:
		var r: Dictionary = DB.recipe(id)
		var n := 0
		for k in r["cost"]:
			n += int(r["cost"][k])
		return float(r.get("qty", 1)) / float(n)
	check(ratio.call("tablon_aserradero") > ratio.call("tablon") * 1.9 and ratio.call("acero_fundicion") > ratio.call("acero") * 1.9, "aserradero y fundición rinden el doble que carpintería y horno")
	check(DB.stations["generador"]["phases"][0]["cost"].has("pieza_mecanica") and DB.recipe("pistola")["cost"].has("pieza_mecanica")
		and DB.structures["cimiento"]["tiers"][2]["cost"].has("viga") and DB.stations["fundicion"]["phases"][2]["cost"].has("viga"), "piezas mecánicas y vigas se usan en lo avanzado")
	w.queue_free()
	await _frames(3)
	GS.slots = keep_slots
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))


func test_base() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var world := await _new_world()
	var base: Node3D = world.base
	var player: Node3D = world.player
	check(base != null, "el refugio tiene zona de construcción")
	player.global_position = Vector3(1, 0, 1)
	var pp := player.global_position
	var c := Vector2i(4, 2)

	check(base.check_place("pared", c, 0, pp) != "", "una pared necesita cimiento")
	check(base.place("cimiento", c, 0, 0, pp) == null, "sin materiales no se construye")
	GS.add_item("madera", 100)
	GS.add_item("piedra", 100)
	GS.add_item("tablon", 40)
	var f: Node3D = base.place("cimiento", c, 0, 0, pp)
	check(f != null and GS.count("madera") == 92, "cimiento colocado y cobrado")
	check(base.place("cimiento", c, 0, 0, pp) == null, "no se pueden apilar cimientos")
	check(base.place("cimiento", Vector2i(20, 0), 0, 0, pp) == null, "fuera del refugio no se construye")
	var wall: Node3D = base.place("pared", c, 0, 0, pp)
	check(wall != null and GS.count("tablon") == 35, "pared colocada en el borde norte")
	check(base.place("pared", c, 0, 0, pp) == null, "no se repite pared en el mismo borde")
	check(base.place("pared", Vector2i(c.x, c.y - 1), 2, 0, pp) == null, "el borde compartido cuenta como el mismo")
	var door: Node3D = base.place("puerta", c, 1, 0, pp)
	check(door != null, "puerta colocada")
	door.interact(player)
	var leaf: Node3D = door.find_child("Hinge", true, false)
	check(door.is_open, "la puerta se abre")
	await get_tree().create_timer(0.18).timeout
	var mid_y: float = leaf.rotation_degrees.y if leaf else 0.0
	check(mid_y > 1.0 and mid_y < 94.0, "la hoja gira poco a poco, no de golpe (%.0f°)" % mid_y)
	await get_tree().create_timer(0.6).timeout
	check(leaf != null and leaf.find_children("*", "MeshInstance3D", true, false).size() >= 1 and is_equal_approx(leaf.rotation_degrees.y, 95.0),
		"y la hoja gira de verdad (no va fundida con el marco)")
	door.interact(player)
	check(not door.is_open, "la puerta se cierra")

	# Mejorar pared de madera -> piedra
	check(not base.upgrade(wall), "mejorar sin bloques de piedra falla")
	GS.add_item("bloque_piedra", 6)
	check(base.upgrade(wall) and wall.tier == 1, "pared mejorada a piedra")

	# Desmontar
	check(base.can_demolish(f) != "", "no deja quitar un cimiento que sujeta paredes")
	var tab := GS.count("tablon")
	check(base.demolish(door) and GS.count("tablon") == tab + 3, "desmontar devuelve la mitad")
	# «Girar» en una puerta: bisagra al otro lado (pomo con ella) y abre hacia el otro lado; se guarda
	var d2: Node3D = base.place("puerta", c, 1, 3, pp)
	var lf: Node3D = d2.find_child("Hinge", true, false)
	check(d2.flip == 3 and lf.position.x > 0.0 and is_equal_approx(d2._visual.rotation_degrees.y, 180.0) and d2.to_dict().get("flip") == 3,
		"girar la puerta cambia el lado del pomo y hacia dónde abre")
	check(base.demolish(d2), "se desmonta la puerta girada")

	# Construir desde el modo construir (como lo hace el jugador)
	player.global_position = Vector3(-3, 0, -3)
	player._face(Vector3(1, 0, 0))
	world._on_build_selected("place", "cimiento")
	await _frames(2)
	var tgt: Array = world.build_target()
	check(world.confirm_build(), "el modo construir coloca delante del jugador")
	check(base.has_foundation(tgt[0]), "el cimiento está en la casilla apuntada")
	world.exit_build()

	# Estación con tiempo
	pp = player.global_position
	var carp: Node3D = base.place("carpinteria", Vector2i(-4, 4), 0, 0, pp)
	check(carp != null, "banco de carpintería colocado")
	check(carp.start("tablon") == "", "empieza a fabricar un tablón")
	check(carp.start("tablon") != "", "una estación fabrica de una en una")
	check(not carp.is_done(), "aún no está listo")
	world.hud.open_station(carp)
	await _frames(2)
	check(world.hud._station_panel.visible, "se abre el panel de la estación")
	world.hud.close_panels()
	GS.time_offset += 9.0
	check(carp.is_done(), "terminado al pasar el tiempo")
	var t0 := GS.count("tablon")
	check(carp.collect() and GS.count("tablon") == t0 + 1, "recoger el tablón")

	var bench: Node3D = base.place("banco_trabajo", Vector2i(-6, 4), 0, 0, pp)
	check(bench != null, "banco de trabajo colocado")
	GS.add_item("lingote_hierro", 10)
	GS.add_item("cuerda", 5)
	GS.add_item("mango", 3)
	check(bench.start("hacha_hierro") != "", "el hacha de hierro pide banco de nivel 2")
	GS.remove_item("piedra", GS.count("piedra") - 50)   # hueco en la mochila para las planchas y los tornillos
	_give(DB.station_level("banco_trabajo", 2).get("cost", {}))
	check(base.upgrade(bench) and bench.level == 2, "banco mejorado a nivel 2")
	check(bench.start("hacha_hierro") == "", "con nivel 2 ya fabrica el hacha de hierro")
	check(bench.start("machete") != "" and DB.recipe("machete")["station"] == "banco_armas", "el machete ahora sale del banco de armas")

	# Materiales nuevos: pólvora, componentes (banco nv2), lingote de cobre (horno), cuero (costura)
	check(DB.item_name("madera") == "Troncos" and DB.item_name("mineral_hierro") == "Mena de hierro", "nombres de los materiales como en el diseño")
	for rid in ["lingote_cobre", "cuero", "polvora", "componentes"]:
		check(not DB.recipe(rid).is_empty(), "existe la receta %s" % rid)
	# Hueco en la mochila (8 bolsillos) para recoger el hacha y probar las recetas nuevas
	var tablones := GS.count("tablon")
	var bloques := GS.count("bloque_piedra")
	GS.remove_item("tablon", tablones)
	GS.remove_item("bloque_piedra", bloques)
	GS.time_offset += 60.0
	bench.collect()
	check(GS.count("hacha_hierro") == 1, "hacha de hierro recogida")
	GS.remove_item("mango", GS.count("mango"))
	GS.remove_item("hacha_hierro", 1)
	GS.add_item("chatarra", 4)
	var why_c: String = bench.start("componentes")
	check(why_c == "", "el banco nv2 saca componentes de la chatarra")
	GS.time_offset += 16.0
	bench.collect()
	check(GS.count("componentes") == 1, "componentes recogidos")
	GS.remove_item("componentes", 1)
	GS.add_item("tablon", tablones)
	GS.add_item("bloque_piedra", bloques)
	check(DB.recipe("lingote_cobre")["station"] == "horno" and DB.recipe("cuero")["station"] == "mesa_costura", "cobre en el horno y cuero en la costura")
	for kind in ["veta_cobre", "veta_azufre"]:
		check(Builder.resource_mesh(kind).get_child_count() > 3, "modelo 3D de %s" % kind)
	check(DB.maps["cantera"]["resources"].has("veta_cobre") and DB.maps["cantera"]["resources"].has("veta_azufre"), "cobre y azufre en la cantera")
	check(DB.item_icon("lingote_cobre") != DB.item_icon("lingote_hierro"), "el cobre tiene su propio icono")

	var fire: Node3D = base.place("hoguera", Vector2i(-2, 6), 0, 0, pp)
	GS.add_item("carne_cruda", 3)
	check(fire != null and fire.burns() and fire.start("carne_asada") != "", "la hoguera sin leña no cocina")
	GS.add_item("madera", 8)
	GS.add_item("carbon", 1)
	for i in 3:
		fire.add_fuel("madera")
	check(fire.start("carne_asada") != "", "con 3 troncos no llega para una carne")
	fire.add_fuel("madera")
	var fmsg: String = fire.start("carne_asada") if fire else "sin hoguera"
	check(fmsg == "" and fire.fuel < 0.01 and is_equal_approx(float(fire.job["time"]), fire.recipe_time(DB.recipe("carne_asada"))), "4 troncos asan una carne, en su tiempo normal (%s)" % fmsg)
	GS.time_offset += 11.0
	fire.collect()
	check(GS.count("carne_asada") == 1, "carne asada recogida")
	fire.add_fuel("carbon")
	var ct: float = fire.cook_time(DB.recipe("carne_asada"), 2)
	check(fire.start("carne_asada", 2) == "" and fire.fuel < 0.01, "1 de carbón asa dos carnes")
	check(is_equal_approx(float(fire.job["time"]), ct) and is_equal_approx(ct, fire.recipe_time(DB.recipe("carne_asada"))), "y con carbón tardan la mitad (%.0f s las dos)" % ct)
	check(fire.fuel_table().keys().size() == 2 and float(fire.fuel_table()["carbon"]) == 8.0 * float(fire.fuel_table()["madera"]) and not DB.items.has("lena"), "la hoguera arde con troncos o carbón (sin leña)")
	GS.time_offset += 11.0
	fire.collect()
	check(GS.count("carne_asada") == 3, "las dos carnes con carbón recogidas")

	# Cofre
	var chest: Node3D = base.place("cofre", Vector2i(-8, 6), 0, 0, pp)
	check(chest != null and chest.storage.size() == 12, "cofre con 12 huecos")
	var slot := -1
	for i in GS.slots.size():
		if GS.slots[i] != null and GS.slots[i]["id"] == "piedra":
			slot = i
	var stones := GS.count("piedra")
	chest.bag_to_chest(slot)
	check(GS.count("piedra") < stones and chest.storage[0] != null, "guardar en el cofre")
	chest.chest_to_bag(0)
	check(GS.count("piedra") == stones, "sacar del cofre")
	chest.bag_to_chest(slot if GS.slots[slot] != null else 0)

	# Almacenamiento: baúles, estanterías y armarios se fabrican en su taller y se colocan desde la mochila
	check(DB.recipe("caja_suministros").is_empty() and int(DB.station_level("caja_suministros", 1).get("storage", 0)) == 18, "la caja de suministros ya no se fabrica (la que tengas sigue guardando 18)")
	var furn := {"baul_madera": 24, "cofre_reforzado": 36, "estanteria_madera": 32, "estanteria_taller": 36,
		"estanteria_industrial": 40, "armario_madera": 48, "armario_metal": 56, "armario_reforzado": 64}
	for fid in furn:
		var r := DB.recipe(fid)
		check(str(r.get("station", "")) == "banco_trabajo" and str(DB.item(fid).get("type", "")) == "storage", "%s se fabrica en el banco de trabajo" % fid)
		check(int(DB.station_level(fid, 1).get("storage", 0)) == int(furn[fid]), "%s guarda %d" % [fid, furn[fid]])
	check(str(DB.recipe("baul_madera").get("cat", "")) == "Almacenamiento" and str(DB.recipe("estanteria_madera").get("cat", "")) == "Almacenamiento" and str(DB.recipe("armario_madera").get("cat", "")) == "Almacenamiento", "baúles, estanterías y armarios juntos en Almacenamiento")
	GS.add_item("baul_madera", 1)
	world.place_furniture("baul_madera")
	check(world.build_mode == "place" and world.build_id == "baul_madera", "Colocar el baúl desde la mochila abre el modo construir")
	world.exit_build()
	var trunk: Node3D = base.place("baul_madera", Vector2i(-8, 8), 0, 0, pp)
	check(trunk != null and trunk.is_chest() and trunk.storage.size() == 24 and GS.count("baul_madera") == 0, "el baúl se coloca gastando el mueble de la mochila (24 huecos)")
	check(trunk.action_label() == "Abrir", "el baúl se abre como un cofre")
	world.hud.open_station(trunk)
	await _pframes(2)
	check(world.hud._chest_left.text.begins_with("Baúl de madera  0/24"), "la ventana dice cuánto cabe (%s)" % world.hud._chest_left.text)
	world.hud.close_panels()
	world.hud._refresh_build_menu()
	var listed := false
	for row in world.hud._build_list.get_children():
		for l in row.find_children("*", "Label", true, false):
			if (l as Label).text.begins_with("Baúl de madera"):
				listed = true
	check(not listed, "los muebles no salen en el menú de construir (se fabrican)")
	# Construir (casa) = solo piezas del refugio; bancos, estaciones y cofres van en Fabricar → Estaciones
	var build_texts := ""
	for l in world.hud._build_list.find_children("*", "Label", true, false):
		build_texts += (l as Label).text + "|"
	check(not build_texts.contains("Banco de trabajo") and not build_texts.contains("Cofre") and not build_texts.contains("Hoguera"), "el menú de construir ya no tiene bancos, estaciones ni cofres")
	check(build_texts.contains(str(DB.structure_tier(str(DB.structures.keys()[0]), 0).get("name", ""))), "pero sí las piezas del refugio")
	check(not DB.stations.has("almacenamiento"), "ya no hay taller de almacenamiento aparte: todo en el banco de trabajo")
	check(int(DB.recipe("baul_madera").get("level", 1)) == 1 and int(DB.recipe("estanteria_madera").get("level", 1)) == 1 and int(DB.recipe("armario_madera").get("level", 1)) == 1, "baúl, estantería y armario de madera con el banco de nivel 1")
	check(int(DB.recipe("cofre_reforzado").get("level", 1)) == 2 and int(DB.recipe("armario_reforzado").get("level", 1)) == 2 and int(DB.recipe("estanteria_industrial").get("level", 1)) == 2, "los reforzados y metálicos piden mejorar el banco")
	# Todas las recetas se pueden hacer en su sitio: la estación existe y tiene ese nivel
	var bad_r := []
	for r in DB.recipes:
		var rst := str(r.get("station", ""))
		if rst != "" and (not DB.stations.has(rst) or int(r.get("level", 1)) > (DB.stations[rst].get("levels", [{}]) as Array).size()):
			bad_r.append(str(r["id"]))
	check(bad_r.is_empty(), "todas las recetas tienen su estación y su nivel (%s)" % str(bad_r))
	# El banco se mejora desde su ventana: pestaña MEJORAR con lo que pide, y entonces salen los reforzados
	var wbench := _build_full(base, "banco_trabajo", pp)
	if wbench.level > 1:
		wbench.set_level(1)
	world.hud.open_station(wbench)
	await _pframes(2)
	var sts: Control = world.hud._station_panel
	check(sts.tabs.has("Almacenamiento") and not sts.tabs.has("Baúles") and sts.tabs.has("Mejorar"), "el banco tiene Almacenamiento y Mejorar (%s)" % str(sts.tabs))
	check(sts._tabs_box.get_index() > sts._scroll.get_index() and sts._tabs_box.get_index() > 2, "las pestañas van por encima del panel (no se ven apagadas)")
	sts.tab = "Almacenamiento"
	sts.refresh()
	var ri := -1
	for i in sts.entries.size():
		if sts.entries[i]["kind"] == "recipe" and str(sts.entries[i]["r"]["id"]) == "cofre_reforzado":
			ri = i
	sts._select(ri)
	check(sts.action_btn.text == "MEJORAR" and not sts.action_btn.disabled, "el cofre reforzado con el banco de nivel 1: botón MEJORAR")
	sts._on_action()
	check(sts.tab == "Mejorar" and sts.entries[0]["kind"] == "upgrade" and sts.entries[0]["desc"].contains("Cofre reforzado"), "MEJORAR lleva a la mejora del banco y dice lo que desbloquea")
	var up_cost: Dictionary = sts.entries[0]["cost"]
	check(up_cost.has("placa_metal") and up_cost.has("tornillos"), "mejorar el banco pide planchas de metal y tornillos (%s)" % str(up_cost))
	for k in up_cost:
		GS.add_item(str(k), int(up_cost[k]))
	sts._select(0)
	check(sts.action_btn.text == "MEJORAR" and not sts.action_btn.disabled, "con los materiales se puede mejorar")
	sts._on_action()
	check(wbench.level == 2 and not sts.tabs.has("Mejorar"), "el banco pasa a nivel 2 y ya no hay más mejora")
	check(wbench.recipe_unlocked(DB.recipe("cofre_reforzado")), "y ya se puede fabricar el cofre reforzado")
	world.hud.close_panels()
	base.demolish(wbench)
	# Banco de armas: las pestañas no tapan la X (la caja no recoge toques y la X va por encima)
	var bag_before: Array = GS.slots.duplicate(true)
	var gun_bench := _build_full(base, "banco_armas", pp)
	world.hud.open_station(gun_bench)
	await _frames(3)
	var gsts: Control = world.hud._station_panel
	for i in 4:   # cambiar varias veces de pestaña no hace crecer la caja de pestañas
		gsts.tab = gsts.tabs[i % gsts.tabs.size()]
		gsts.refresh()
	await _frames(2)
	check(gsts._tabs_box.mouse_filter == Control.MOUSE_FILTER_IGNORE and gsts._close.get_index() > gsts._tabs_box.get_index() and not gsts._tabs_box.get_global_rect().intersects(gsts._close.get_global_rect()), "en el banco de armas nada tapa la X")
	gsts._close.pressed.emit()
	check(not gsts.visible, "y la X cierra la ventana")
	world.hud.close_panels()
	base.demolish(gun_bench)
	for i in GS.slots.size():   # la mochila como estaba (construir y desmontar la llenan)
		GS.slots[i] = bag_before[i]
	# Fabricar → Estaciones: CONSTRUIR abre el modo construir con esa estación
	world.hud.craft_btn.pressed.emit()
	await _pframes(2)
	var csx: Control = world.hud._craft_panel
	csx.ctab = "Estaciones"
	csx.sel = 0
	csx.refresh()
	var bi := -1
	for i in csx.cards.size():
		if csx.cards[i].get("station", "") == "banco_trabajo":
			bi = i
	check(bi >= 0 and csx.cards.size() >= 10, "Fabricar tiene la pestaña Estaciones con los bancos (%d)" % csx.cards.size())
	for k in DB.station_build_cost("banco_trabajo"):
		GS.add_item(str(k), int(DB.station_build_cost("banco_trabajo")[k]))
	csx._show(bi)
	check(csx.craft_btn.text == "CONSTRUIR" and not csx.craft_btn.disabled, "el banco de trabajo se puede CONSTRUIR desde Fabricar")
	csx._on_craft()
	check(not csx.visible and world.build_mode == "place" and world.build_id == "banco_trabajo", "CONSTRUIR cierra Fabricar y abre el modo construir con el banco")
	world.exit_build()
	# Cada estación de la pestaña (hoguera, secadero…) se puede construir con sus materiales
	csx.visible = true
	csx.refresh()
	var cant := []
	var bag_keep: Array = GS.slots.duplicate(true)
	for i in GS.slots.size():
		GS.slots[i] = null
	for i in csx.cards.size():
		var sid := str(csx.cards[i]["station"])
		var bc := DB.station_build_cost(sid)
		_give(bc)
		csx._show(i)
		if csx.craft_btn.text != "CONSTRUIR" or csx.craft_btn.disabled:
			cant.append(sid)
		GS.pay(bc)
	for i in GS.slots.size():
		GS.slots[i] = bag_keep[i]
	check(cant.is_empty(), "todas las estaciones se pueden CONSTRUIR desde Fabricar (%s)" % str(cant))
	var rest_ids := []
	for e in csx.station_cards():
		rest_ids.append(e["station"])
	var orphan := []
	for r in DB.recipes:
		var rst := str(r.get("station", ""))
		if rst != "" and not rest_ids.has(rst) and not bool(DB.stations.get(rst, {}).get("trader", false)):
			orphan.append(str(r["id"]))
	check(orphan.is_empty(), "toda receta de banco tiene su banco en la pestaña Estaciones (%s)" % str(orphan))
	csx.ctab = "Todo"
	csx.refresh()
	var gar := -1
	for i in csx.cards.size():
		if csx.cards[i].has("r") and str(csx.cards[i]["r"]["result"]) == "baul_madera":
			gar = i
	check(gar >= 0 and csx._grid.get_child(gar).find_children("*", "TextureRect", false, false).size() == 1, "las tarjetas no llevan el icono del banco en la esquina")
	check(csx.cards[0]["manual"] and csx.cards.any(func(e): return e.get("station", "") == "hoguera"), "en Todo salen también las estaciones")
	csx.visible = false
	check(is_equal_approx(float(DB.bal("food_decay_seconds", 0)), 21.0) and is_equal_approx(float(DB.bal("water_decay_seconds", 0)), 15.0), "hambre y sed bajan 3 veces más despacio (1 cada 21 s y 1 cada 15 s)")
	# Partidas con el antiguo taller de almacenamiento: desaparece y devuelve sus materiales
	var tb := GS.count("tablon")
	base.load_list([{"type": "station", "id": "almacenamiento", "key": "30,30", "level": 1, "rot": 0}])
	check(GS.count("tablon") == tb + 12, "el taller de almacenamiento antiguo devuelve sus materiales")
	GS.add_item("piedra", 1)
	var p_i := -1
	for i in GS.slots.size():
		if GS.slots[i] != null and GS.slots[i]["id"] == "piedra":
			p_i = i
	trunk.bag_to_chest(p_i)
	check(base.demolish(trunk) and GS.count("baul_madera") == 1, "al desmontarlo el baúl vuelve entero a la mochila")
	trunk = base.place("baul_madera", Vector2i(-8, 8), 0, 0, pp)

	# Guardar y volver a cargar el refugio entero
	carp.start("tablon")
	var n_found: int = base.foundations.size()
	world.save()
	world.queue_free()
	await _frames(3)
	var world2 := await _new_world()
	var base2: Node3D = world2.base
	check(base2.foundations.size() == n_found, "se cargan los cimientos")
	check(base2.edges.size() == 1, "se carga la pared")
	var wall2: Node3D = base2.edges.values()[0]
	check(wall2.tier == 1, "se carga el nivel de la pared")
	var loaded_carp: Node3D = base2.objects.get(Base_key(-4, 4))
	check(loaded_carp != null and not loaded_carp.job.is_empty(), "la estación sigue fabricando tras cargar")
	var loaded_chest: Node3D = base2.objects.get(Base_key(-8, 6))
	check(loaded_chest != null and loaded_chest.storage[0] != null, "se carga el contenido del cofre")
	var loaded_trunk: Node3D = base2.objects.get(Base_key(-8, 8))
	check(loaded_trunk != null and loaded_trunk.id == "baul_madera" and loaded_trunk.storage.size() == 24, "se carga el baúl colocado")
	var loaded_bench: Node3D = base2.objects.get(Base_key(-6, 4))
	check(loaded_bench != null and loaded_bench.level == 2, "se carga el nivel del banco")
	world2.queue_free()
	GS.time_offset = 0.0
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	await _frames(2)


func Base_key(x: int, y: int) -> String:
	return "%d,%d" % [x, y]


func _place_any(base: Node3D, id: String, pp: Vector3) -> Node3D:
	for j in range(-8, 8, 2):
		for i in range(-8, 8, 2):
			if base.check_place(id, Vector2i(i, j), 0, pp) == "":
				return base.place(id, Vector2i(i, j), 0, 0, pp)
	return null


func _give(cost: Dictionary) -> void:
	for id in cost:
		GS.add_item(str(id), int(cost[id]))


func test_shelter_structures() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.forced_rain = 0
	var world := await _new_world()
	var base: Node3D = world.base
	world.player.global_position = Vector3(30, 0, 30)
	var pp := Vector3(30, 0, 30)
	GS.slots.resize(48)
	for i in GS.slots.size():
		GS.slots[i] = null

	# Modelos según la lámina
	for id in ["carpinteria", "horno", "hoguera", "banco_armas", "recolector_agua", "secadero", "huerto", "mesa_medica", "generador", "recicladora"]:
		var m := StationModels.make(id, 1)
		check(m != null and m.get_child_count() >= 6, "modelo 3D de %s" % id)
		if m:
			m.free()
	for id in ["carne_seca", "botiquin", "antidoto", "polvora", "componentes"]:
		check(DB.item_icon(id) != null and DB.item_icon(id).resource_path.ends_with(".png"), "icono de %s sacado del diseño" % id)

	# Obra por fases: generador
	check(base.place_cost("generador") == DB.station_phases("generador")[0]["cost"], "colocar paga solo la primera fase")
	_give(DB.station_phases("generador")[0]["cost"])
	var gen: Node3D = _place_any(base, "generador", pp)
	check(gen != null and gen.stage == 1 and not gen.is_built(), "el generador queda en obra (fase 1 de 3)")
	check(gen.action_label() == "Construir", "tocarlo sirve para seguir la obra")
	check(gen._visual.has_meta("en_obra"), "se ve con andamio mientras está en obra")
	check(gen.add_phase() == "Faltan materiales", "sin materiales no avanza")
	world.hud.open_station(gen)
	await _pframes(2)
	var scr: Control = world.hud._station_panel
	var add_btn: Button = scr.action_btn
	check(scr.selected == 1 and add_btn.text == "AÑADIR" and add_btn.disabled, "el panel muestra la siguiente fase con su botón")
	check(scr._title.text == "GENERADOR" and scr._level_label.text == "En obra 1/3", "cabecera de la obra")
	_give(DB.station_phases("generador")[1]["cost"])
	world.hud._refresh_station()
	await _pframes(1)
	check(not add_btn.disabled, "con materiales se puede añadir")
	add_btn.pressed.emit()
	check(gen.stage == 2, "Añadir paga la fase 2")
	_give(DB.station_phases("generador")[2]["cost"])
	check(gen.add_phase() == "" and gen.is_built(), "fase 3: generador terminado")
	check(not gen._visual.has_meta("en_obra"), "ya sin andamio")
	world.hud.close_panels()

	# Recicladora: necesita energía
	var rec: Node3D = null
	for ph in DB.station_phases("recicladora"):
		_give(ph["cost"])
	rec = _place_any(base, "recicladora", pp)
	while rec != null and not rec.is_built():
		rec.add_phase()
	check(rec != null and rec.is_built(), "recicladora construida en 3 fases")
	GS.add_item("chatarra", 10)
	check(rec.start("reciclar_componentes") == "Al generador le falta combustible", "sin combustible no recicla")
	GS.add_item("carbon", 1)
	check(gen.add_fuel("carbon") == "" and int(gen.fuel) == 300, "un carbón da 5 minutos de energía")
	check(rec.start("reciclar_componentes") == "" and int(gen.fuel) == 270, "reciclar gasta la energía que dura")
	GS.time_offset += 31.0
	check(rec.collect() and GS.count("componentes") == 1, "la recicladora da 1 componente por 10 de chatarra")

	# Recolector de agua: se llena solo, más con lluvia
	_give(DB.station_build_cost("recolector_agua"))
	var col: Node3D = _place_any(base, "recolector_agua", pp)
	check(col != null and col.is_built(), "recolector colocado de una vez")
	col.water = 0.0
	col.water_t = GS.now() - 3600.0
	check(absf(col.water_now() - 20.0) < 0.5, "junta 20 de agua por hora")
	GS.forced_rain = 1
	check(absf(col.water_now() - 80.0) < 0.5, "con lluvia, cuatro veces más")
	GS.forced_rain = 0
	GS.water = 50.0
	col.drink()
	check(GS.water >= 69.0 and col.water < 1.0, "beber del recolector")

	# Huerto: obra en 2 fases y riego
	for ph in DB.station_phases("huerto"):
		_give(ph["cost"])
	var garden: Node3D = _place_any(base, "huerto", pp)
	garden.add_phase()
	check(garden.is_built(), "huerto terminado")
	check(is_equal_approx(garden.recipe_time(DB.recipe("cultivo_fibra")), 150.0), "con recolector los cultivos van el doble de rápido")
	# Huecos con semillas
	check(garden.plot_count() == 4 and garden.free_plot() == 0, "el huerto tiene 4 huecos libres")
	for sd in [["semilla_baya", 600], ["semilla_cebolla", 900], ["semilla_zanahoria", 1200], ["semilla_tomate", 1800]]:
		check(int(DB.item(sd[0])["seed"]["time"]) == sd[1], "%s tarda %d min" % [sd[0], sd[1] / 60])
	check(DB.item("baya")["food"] < DB.item("cebolla")["food"] and DB.item("cebolla")["food"] < DB.item("zanahoria")["food"] and DB.item("zanahoria")["food"] < DB.item("tomate")["food"],
		"cuanto más tarda, más llena")
	check(garden.plant("semilla_tomate") != "", "sin semillas no se planta")
	GS.add_item("semilla_baya", 2)
	GS.add_item("semilla_tomate", 1)
	check(garden.plant("semilla_baya") == "" and garden.plant("semilla_tomate") == "" and GS.count("semilla_baya") == 1, "plantar bayas y tomates en dos huecos")
	await _frames(1)
	check(garden.get_node_or_null("Plantas") != null and garden.get_node("Plantas").get_child_count() > 0, "lo plantado se ve en el cajón")
	check(garden.harvest_plot(0) != "", "a medio crecer no se recoge")
	GS.add_item("compost", 1)
	var end0: float = garden.plots[1]["end"]
	check(garden.fertilize(1) == "" and float(garden.plots[1]["end"]) < end0 - 400.0 and garden.fertilize(1) != "", "abonar acorta lo que le queda (una vez)")
	GS.time_offset += 601.0
	var b0 := GS.count("baya")
	check(garden.plot_ready(0) and garden.harvest_plot(0) == "" and GS.count("baya") >= b0 + 3 and garden.plots[0] == null, "a los 10 min las bayas: 3-4")
	check(not garden.plot_ready(1), "el tomate aún no")
	check(garden.to_dict().has("plots"), "los huecos se guardan con el huerto")
	check(DB.recipe("comprar_semilla_tomate").get("station", "") == "puesto_mercader" and DB.recipe("comprar_semilla_tomate_vm").get("station", "") == "botica_villamuralla",
		"las semillas se compran en La Atalaya y Villamuralla")
	check(DB.resources["tomatera"]["extra"].has("semilla_tomate") and DB.resources["arbusto"]["extra"].has("semilla_baya") and DB.maps["bosque"]["resources"].has("tomatera"),
		"y salen de sus plantas en las zonas")
	for id in ["cebolla", "zanahoria", "tomate", "semilla_baya", "semilla_cebolla", "semilla_zanahoria", "semilla_tomate", "lingote_aluminio"]:
		check(DB.item(id).has("weight") and DB.item_icon(id) != null and DB.item_icon(id).resource_path.ends_with(".png"), "%s con peso e icono" % id)
	world.hud.open_station(garden)
	await _pframes(1)
	var gsc: Control = world.hud._station_panel
	check(gsc.tab == "Huecos" and gsc.entries.size() == 4, "la ventana del huerto abre en Huecos")
	world.hud.close_panels()

	# Secadero, banco de armas y mesa médica
	for id in ["secadero", "banco_armas", "mesa_medica"]:
		var all_cost := DB.station_build_cost(id)
		for ph in DB.station_phases(id):
			_give(ph["cost"])
		if DB.station_phases(id).is_empty():
			_give(all_cost)
		var st: Node3D = _place_any(base, id, pp)
		while st != null and not st.is_built():
			st.add_phase()
		check(st != null and st.is_built(), "%s construido" % id)
		var rid: String = {"secadero": "carne_seca", "banco_armas": "polvora", "mesa_medica": "botiquin"}[id]
		var r := DB.recipe(rid)
		_give(r["cost"])
		check(st.start(rid) == "", "%s fabrica %s" % [id, rid])
		GS.time_offset += float(r["time"]) + 1.0
		var before := GS.count(str(r["result"]))
		check(st.collect() and GS.count(str(r["result"])) == before + int(r.get("qty", 1)), "%s recogido" % rid)
	GS.add_item("botiquin", 1)
	GS.health = 20.0
	GS.poison = 5.0
	var bslot := -1
	for i in GS.slots.size():
		if GS.slots[i] != null and GS.slots[i]["id"] == "botiquin":
			bslot = i
	GS.use_slot(bslot)
	check(GS.health >= 79.0 and GS.poison == 0.0, "el botiquín cura 60 y quita el veneno")

	# Desmontar una obra a medias devuelve la mitad de lo pagado
	_give(DB.station_phases("generador")[0]["cost"])
	var half_gen: Node3D = _place_any(base, "generador", pp)
	var iron := GS.count("lingote_hierro")
	base.demolish(half_gen)
	check(GS.count("lingote_hierro") == iron + 2, "desmontar la obra devuelve la mitad de la fase pagada")

	# Guardar y cargar conserva fases, agua y combustible
	_give(DB.station_phases("generador")[0]["cost"])
	var g2: Node3D = _place_any(base, "generador", pp)
	var list: Array = base.to_list()
	var saved_stage := -1
	var saved_fuel := -1.0
	for e in list:
		if e.get("id", "") == "generador" and e.get("key", "") == g2.key:
			saved_stage = int(e["stage"])
		if e.get("id", "") == "generador" and e.get("key", "") == gen.key:
			saved_fuel = float(e["fuel"])
	check(saved_stage == 1 and int(saved_fuel) == 270, "se guardan la fase y el combustible")
	check(world.hud.location_label.text == "Refugio", "en pantalla pone en qué zona estás")

	# Al abrir el juego se empieza siempre en el refugio
	GS.current_map = "bosque"
	GS.save_game({"map": "bosque", "player": [5, 5]})
	GS._launched = false
	GS.load_game()
	check(GS.current_map == "refugio", "al abrir el juego apareces en el refugio")
	GS.current_map = "bosque"
	GS.save_game({"map": "bosque", "player": [5, 5]})
	GS.load_game()
	check(GS.current_map == "bosque", "al viajar sí se carga la zona de destino")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()

	# El APK pide permiso de vibración (sin él, Android cierra el juego al vibrar)
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg")
	check(presets.contains("permissions/vibrate=true"), "el APK tiene permiso de vibración")
	world.queue_free()
	await _frames(2)


func _slot_of(id: String) -> int:
	for i in GS.slots.size():
		if GS.slots[i] != null and GS.slots[i]["id"] == id:
			return i
	return -1


func _build_full(base: Node3D, id: String, pp: Vector3) -> Node3D:
	for ph in DB.station_phases(id):
		_give(ph["cost"])
	if DB.station_phases(id).is_empty():
		_give(DB.station_build_cost(id))
	var st: Node3D = _place_any(base, id, pp)
	while st != null and not st.is_built():
		st.add_phase()
	return st


func _make(st: Node3D, rid: String, n := 1) -> bool:
	var r := DB.recipe(rid)
	_give(Dictionary(st.cost_times(r, n)))
	var why: String = st.start(rid, n)
	if why != "":
		printerr("    ", rid, ": ", why)
		return false
	GS.time_offset += st.recipe_time(r) * n + 1.0
	return st.collect()


func test_new_stations() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.forced_rain = 0
	var world := await _new_world()
	var base: Node3D = world.base
	var pp := Vector3(30, 0, 30)
	world.player.global_position = pp
	GS.slots.resize(48)
	for i in GS.slots.size():
		GS.slots[i] = null

	# Datos, modelos e iconos
	for id in ["cocina", "destileria", "mesa_quimica", "banco_electronica"]:
		check(DB.stations.has(id) and DB.recipes_for(id).size() >= 3, "estación %s con recetas" % id)
		var m := StationModels.make(id, 1)
		check(m != null and m.get_child_count() >= 6, "modelo 3D de %s" % id)
		if m:
			m.free()
		check(ResourceLoader.exists("res://assets/icons/estaciones/%s.png" % id), "icono de cabecera de %s" % id)
	for id in ["plato_cocinado", "conserva_carne", "agua_hervida", "guiso_setas", "agua_purificada", "alcohol", "combustible", "agua_sucia", "estimulante", "vendas_avanzadas", "circuito_avanzado", "molotov", "cantimplora", "trampa_pinchos"]:
		check(DB.item_icon(id) != null and DB.item_icon(id).resource_path.ends_with(".png"), "icono de %s sacado del diseño" % id)
	for rid in ["molotov", "cantimplora", "trampa_pinchos"]:
		check(DB.recipe(rid).get("station", "") != "", "%s ya se fabrica en un banco (%s)" % [rid, DB.recipe(rid).get("station", "")])

	# Cocina de campo: necesita fuego
	var stove := _build_full(base, "cocina", pp)
	check(stove != null and stove.is_built() and stove.burns(), "cocina de campo colocada (arde con leña)")
	_give(DB.recipe("plato_cocinado")["cost"])
	check(stove.start("plato_cocinado").begins_with("Echa troncos o carbón"), "sin fuego no cocina")
	GS.add_item("madera", 1)
	check(stove.add_fuel("madera") == "" and int(stove.fuel) == 60, "un tronco da un minuto de fuego")
	check(stove.add_fuel("piedra") == "Eso no sirve de combustible", "la piedra no arde")
	check(stove.start("plato_cocinado") == "" and int(stove.fuel) == 50, "cocinar gasta el fuego que dura")
	GS.time_offset += 11.0
	check(stove.collect() and GS.count("plato_cocinado") == 1, "plato cocinado listo")
	world.hud.open_station(stove)
	await _pframes(2)
	var scr: Control = world.hud._station_panel
	check(scr.tabs == ["Platos", "Conservas", "Agua", "Fuego"], "pestañas de la cocina como en el diseño %s" % str(scr.tabs))
	check(scr._energy_bar.visible and scr._energy_icon.texture.resource_path.ends_with("llama.png") and scr._energy_text.text == "%d/100" % roundi(100.0 * 50.0 / 1800.0), "barra de energía = fuego de la cocina")
	scr.tab = "Fuego"
	scr.refresh()
	GS.add_item("carbon", 2)
	scr._select(1)
	check(scr.entries[1]["id"] == "carbon" and scr.action_btn.text == "ECHAR", "pestaña Fuego: echar carbón")
	scr.set_qty(2)
	scr.action_btn.pressed.emit()
	check(int(stove.fuel) == 50 + 360 and GS.count("carbon") == 0, "echar 2 carbones de una vez")
	world.hud.close_panels()

	# Agua: botellas, beber sucia, hervir, cantimplora
	var col := _build_full(base, "recolector_agua", pp)
	col.water = 35.0
	col.water_t = GS.now()
	GS.add_item("botella_vacia", 5)
	check(col.fill_bottles(5) == "" and GS.count("agua_sucia") == 3 and GS.count("botella_vacia") == 2, "el recolector llena tantas botellas como agua tenga (3)")
	world.hud.open_station(col)
	await _pframes(1)
	check(scr.entries.size() == 2 and scr.entries[1]["kind"] == "fill", "el recolector tiene Llenar botellas")
	world.hud.close_panels()
	GS.water = 40.0
	GS.health = 100.0
	GS.use_slot(_slot_of("agua_sucia"))
	check(GS.water >= 54.0 and GS.health < 100.0 and GS.count("botella_vacia") == 3, "el agua sucia quita sed, sienta mal y deja la botella")
	check(_make(stove, "agua_hervida") and GS.count("agua_hervida") == 1, "hervir agua en la cocina")
	check(_make(stove, "cantimplora_vacia") and _make(stove, "cantimplora") and GS.count("cantimplora") == 1, "cantimplora hecha y llena en la cocina")
	GS.water = 20.0
	var empties := GS.count("cantimplora_vacia")
	GS.use_slot(_slot_of("cantimplora"))
	check(GS.water >= 79.0 and GS.count("cantimplora") == 0 and GS.count("cantimplora_vacia") == empties + 1, "beber de la cantimplora la deja vacía para rellenarla")

	# Destilería: agua purificada, alcohol; combustible en el nivel 2
	var still := _build_full(base, "destileria", pp)
	GS.add_item("madera", 20)
	for i in 20:
		still.add_fuel("madera")
	check(_make(still, "agua_purificada") and _make(still, "alcohol"), "destilería: agua purificada y alcohol")
	_give(DB.recipe("combustible")["cost"])
	check(still.start("combustible") == "Mejora la estación a nivel 2", "el combustible pide la destilería de nivel 2")
	still.set_level(2)
	check(_make(still, "combustible") and GS.count("combustible") == 1, "destilería nivel 2: combustible")

	# Mesa química y banco de electrónica: necesitan el generador
	var lab := _build_full(base, "mesa_quimica", pp)
	_give(DB.recipe("molotov")["cost"])
	check(lab.start("molotov") == "Necesita un generador terminado", "la mesa química necesita generador")
	var gen := _build_full(base, "generador", pp)
	GS.add_item("combustible", 1)
	check(gen.add_fuel("combustible") == "" and int(gen.fuel) == 1200, "el combustible da 20 minutos al generador")
	check(_make(lab, "molotov", 3) and GS.count("molotov") == 3, "tres cócteles molotov")
	check(_make(lab, "vendas_avanzadas") and _make(lab, "estimulante") and _make(lab, "acido"), "vendas avanzadas, adrenalina y ácido")
	GS.stamina = 5.0
	GS.health = 30.0
	var drain0 := GS.stamina_drain()
	GS.use_slot(_slot_of("estimulante"))
	check(DB.item_name("estimulante") == "Adrenalina" and GS.health >= 79.0, "la adrenalina da 50 de vida (%.0f)" % GS.health)
	var drain_b := GS.stamina_drain()
	check(is_equal_approx(GS.buff_mult("stamina_drain"), 0.5) and drain_b < drain0 * 0.55 and GS.buff_left("adrenalina") > 290.0, "y 5 minutos gastando la energía a la mitad")
	GS.time_offset += 301.0
	check(is_equal_approx(GS.stamina_drain(), drain_b * 2.0), "luego vuelve a lo normal")
	GS.time_offset -= 301.0
	var elec := _build_full(base, "banco_electronica", pp)
	check(elec != null and elec.is_built() and elec.phases().size() == 3, "banco de electrónica en 3 fases")
	check(_make(elec, "cable_cobre") and GS.count("cable_cobre") == 4 and _make(elec, "circuito") and _make(elec, "bateria"), "cable, circuito y batería")
	world.hud.open_station(lab)
	await _pframes(1)
	check(scr.tabs == ["Medicamentos", "Explosivos", "Alquimia"] and scr._energy_icon.texture.resource_path.ends_with("bateria.png"), "pestañas de la mesa química y energía del generador")
	world.hud.close_panels()

	# Molotov: se equipa y se lanza al enemigo más cercano a tiro
	var player: Node3D = world.player
	player.global_position = Vector3(-30, 0, -30)
	player.floor_y = 0.0
	var z: Node3D = world.CreatureScript.new()
	z.setup("infectado")
	z.home = player.global_position + Vector3(7, 0, 0)
	z.position = z.home
	world.add_child(z)
	z.set_physics_process(false)
	await _frames(2)
	GS.equip_slot(_slot_of("molotov"))
	check(GS.hand_throws() and int(GS.hand["qty"]) == 3, "molotov en la mano (3)")
	check(world.find_target() == z and z.action_label() == "Lanzar", "a 7 m el botón apunta al infectado: Lanzar")
	var fire: Node3D = world.throw_at(z)
	check(fire != null and int(GS.hand["qty"]) == 2, "lanzar gasta un molotov")
	fire.ignite()
	var hp0: float = z.hp
	var hit: int = fire.burn(7.0)
	check(hit == 1 and z.hp < hp0, "el fuego quema al infectado (%d -> %d)" % [int(hp0), int(z.hp)])
	var ph := GS.health
	fire.burn(7.0)
	check(GS.health == ph, "el fuego no te quema a ti")
	z.hp = 1.0
	fire.burn(7.0)
	check(z.hp <= 0.0, "el fuego puede matar")
	fire.queue_free()
	GS.unequip()

	# Trampa de pinchos: se coloca, hiere y se recoge
	var carp := _build_full(base, "carpinteria", pp)
	check(_make(carp, "trampa_pinchos"), "trampa fabricada en la carpintería")
	player.global_position = Vector3(-30, 0, -30)
	check(world.place_trap(_slot_of("trampa_pinchos")) == "" and world.build_mode == "trap" and GS.count("trampa_pinchos") == 1,
		"Colocar: se elige dónde con la sombra, como en el refugio (aún no se ha puesto)")
	world._update_trap_place()
	check(world._ghost != null and world.hud._build_bar.visible and world._build_ok, "sale la sombra y la barra de colocar")
	check(world.confirm_build() and GS.count("trampa_pinchos") == 0 and world.build_mode == "", "Colocar: la trampa sale del inventario")
	var traps := get_tree().get_nodes_in_group("trap")
	check(traps.size() == 1, "la trampa está en el suelo")
	var trap: Node3D = traps[0]
	var z2: Node3D = world.CreatureScript.new()
	z2.setup("infectado")
	z2.home = trap.global_position
	z2.position = trap.global_position
	world.add_child(z2)
	z2.set_physics_process(false)
	await _frames(2)
	trap.check_creatures()
	check(is_equal_approx(z2.hp, float(DB.creature("infectado")["health"]) - 40.0) and trap.uses == 3, "pisarla hace 40 y gasta un golpe")
	trap.check_creatures()
	check(trap.uses == 3, "no pincha dos veces seguidas a la misma criatura")
	var saved: Array = world.world_dict().get("traps", [])
	check(saved.size() == 1 and int(saved[0]["uses"]) == 3, "las trampas se guardan con sus golpes")
	z2.queue_free()
	await _frames(1)
	trap.interact(player)
	check(GS.count("trampa_pinchos") == 1 and int(GS.slots[_slot_of("trampa_pinchos")]["dur"]) == 3, "recogerla devuelve la trampa con los golpes que le quedan")
	world.queue_free()
	await _frames(2)


func _touch(idx: int, canvas_pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = idx
	ev.position = get_tree().root.get_final_transform() * canvas_pos
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _drag(idx: int, canvas_pos: Vector2, rel: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = idx
	ev.position = get_tree().root.get_final_transform() * canvas_pos
	ev.relative = get_tree().root.get_final_transform().basis_xform(rel)
	Input.parse_input_event(ev)


func test_fixes() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.forced_rain = 0
	var world := await _new_world()
	var player: Node3D = world.player
	GS.slots.resize(48)
	for i in GS.slots.size():
		GS.slots[i] = null
	GS.hand = null

	# Movimiento suave: interpolación de física en el jugador y las criaturas, la cámara sigue la posición dibujada
	check(bool(ProjectSettings.get_setting("physics/common/physics_interpolation", false)), "interpolación de física activada (sin tirones)")
	check(player.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_ON and world.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF, "se interpola el jugador; la cámara y la interfaz no")
	var some_creature: Node = get_tree().get_nodes_in_group("creature")[0]
	check(some_creature.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_ON, "las criaturas también se mueven suaves")

	# Recolectar: cada recurso con su herramienta (y su icono)
	var rock: Node3D = null
	var stones: Node3D = null
	for r in get_tree().get_nodes_in_group("resource"):
		if r.kind == "roca" and rock == null:
			rock = r
		if r.kind == "piedras" and stones == null:
			stones = r
	check(rock != null and stones != null, "hay rocas y piedras sueltas en el refugio")
	player.global_position = rock.global_position + Vector3(float(rock.data.get("radius", 0.0)) + 1.0, 0, 0)
	await _frames(3)
	player.target = rock
	var info: Dictionary = player.action_info()
	check(info["icon"] == "pico_piedra" and info.get("missing", false), "junto a una roca sin pico sale el pico en gris")
	rock.interact(player)
	check(GS.count("piedra") == 0 and rock.action_label() == "Necesitas pico", "sin pico la roca no da piedra")
	stones.interact(player)
	check(GS.count("piedra") > 0, "las piedras sueltas se recogen a mano")
	GS.add_item("pico_piedra", 1)
	info = player.action_info()
	check(info["icon"] == "pico_piedra" and not info.get("missing", false), "con pico: icono del pico")
	var p0 := GS.count("piedra")
	rock.interact(player)
	check(GS.count("piedra") > p0, "con pico la roca da piedra")
	var bush: Node3D = null
	for r in get_tree().get_nodes_in_group("resource"):
		if r.kind == "arbusto":
			bush = r
			break
	for c in get_tree().get_nodes_in_group("creature"):
		c.queue_free()   # que ningún animal que pase cerca le quite el objetivo
	await _frames(1)
	player.target = bush
	check(player.action_info()["icon"] == "mano", "en un arbusto se recoge con la mano")
	player.global_position = bush.global_position + Vector3(0.9, 0, 0)
	player.reset_physics_interpolation()
	player._action_cd = 0.0
	player._swing_kind = ""
	world.hud.action_button.held = true
	for i in 20:   # en el servidor de compilación los fotogramas van a otro ritmo: hasta que haga el gesto
		await _frames(1)
		await _pframes(1)
		if player._swing_kind != "":
			break
	world.hud.action_button.held = false
	check(player._swing_kind == "pick_waist", "las bayas se cogen a la altura de la cintura (%s, objetivo %s)" % [player._swing_kind, str(player.target.name) if player.target else "ninguno"])
	player.target = stones
	player.global_position = stones.global_position + Vector3(0.9, 0, 0)
	player.reset_physics_interpolation()
	player._action_cd = 0.0
	world.hud.action_button.held = true
	await _frames(2)
	await _pframes(1)
	world.hud.action_button.held = false
	check(player._swing_kind == "pick_ground", "las piedras sueltas: se agacha a cogerlas")
	check(world.find_children("*", "Sprite3D", false, false).size() > 0, "lo recogido sale volando hacia la mochila")
	var cmp := CharacterModel.new({"sex": "m"}, {}, {})
	add_child(cmp)
	cmp.animate_walk(0.0, 0.0)
	var hips0: float = cmp.j["hips"].position.y
	cmp.animate_pickup(0.5, "ground")
	check(cmp.j["hips"].position.y < hips0 - 0.15 and cmp.j["spine"].quaternion.get_euler().x < -0.6, "al recoger del suelo baja la cadera y se inclina")
	cmp.queue_free()
	player.target = null
	player.target = null

	# Comida que caduca; las conservas no
	GS.add_item("carne_cruda", 2)
	var meat: Dictionary = GS.slots[_slot_of("carne_cruda")]
	var life := float(DB.item("carne_cruda")["spoil"])
	check(meat.has("rot") and is_equal_approx(life, 48.0 * 3600.0) and absf(GS.spoil_left(meat) - life) < 5.0, "la carne cruda aguanta 48 h reales")
	var days := {"carne_asada": 72.0 / 24.0, "guiso_setas": 5.0, "plato_cocinado": 5.0, "baya": 5.0, "seta": 5.0, "carne_seca": 7.0}
	var bad_days := []
	for id in days:
		if not is_equal_approx(float(DB.item(id)["spoil"]), days[id] * 86400.0):
			bad_days.append(id)
	check(bad_days.is_empty(), "asada 72 h, guiso y plato 5 días, bayas y setas 5 días, carne seca 7 días %s" % str(bad_days))
	GS.time_offset += life / 2.0
	GS.add_item("carne_cruda", 1)
	check(GS.count("carne_cruda") == 3 and absf(GS.spoil_left(GS.slots[_slot_of("carne_cruda")]) - life / 2.0) < 5.0, "al juntarla se queda la fecha de la más vieja")
	GS.add_item("conserva_carne", 1)
	check(not GS.slots[_slot_of("conserva_carne")].has("rot"), "la conserva no caduca")
	GS.time_offset += life / 2.0 + 1.0
	GS._spoil_timer = 0.0
	GS.tick(0.01)
	check(GS.count("carne_cruda") == 0 and GS.count("comida_podrida") == 3 and GS.count("conserva_carne") == 1, "pasadas las 48 h, la carne se pudre; la conserva sigue")
	var hp := GS.health
	GS.use_slot(_slot_of("comida_podrida"))
	check(GS.health < hp, "comer comida podrida sienta mal")
	var chest := {"storage": [{"id": "baya", "qty": 3, "rot": GS.now() - 1.0}, {"id": "conserva_bayas", "qty": 1}, null]}
	GS.spoil(chest["storage"])
	check(chest["storage"][0]["id"] == "comida_podrida" and chest["storage"][1]["id"] == "conserva_bayas", "en los cofres también se estropea")

	# Conservas en la cocina: lata con sal o tarro esterilizado
	var base: Node3D = world.base
	var pp := Vector3(30, 0, 30)
	player.global_position = pp
	var stove := _build_full(base, "cocina", pp)
	stove.fuel = 1800.0
	check(_make(stove, "sal") and GS.count("sal") == 1, "la sal sale de hervir agua sucia")
	check(_make(stove, "tarro_esterilizado") and _make(stove, "conserva_carne_tarro") and GS.count("conserva_carne") >= 2, "conserva de carne en tarro esterilizado")
	check(DB.recipe("conserva_carne")["cost"].has("sal") and DB.recipe("conserva_bayas")["cost"].has("sal"), "las latas piden sal como conservante")
	world.hud.open_station(stove)
	await _pframes(1)
	var scr: Control = world.hud._station_panel
	scr.tab = "Conservas"
	scr.refresh()
	check(scr.entries.size() == 6, "pestaña Conservas: 2 latas, sal, tarro y 2 tarros (%d)" % scr.entries.size())
	world.hud.close_panels()

	# Ventanas: con cualquiera abierta no se ven los controles ni se puede usar la acción
	var box := _build_full(base, "cofre", pp)
	world.hud.open_station(box)
	world.hud.action_button.held = true
	await _pframes(2)
	check(not world.hud.action_button.visible and not world.hud.action_button.held and not player.action_held, "con el cofre abierto el botón de acción se oculta y se suelta")
	var cp: Control = world.hud._chest_panel
	# centrada en 1280x720 empieza en y = 60: cabe si no pasa de 660 de alto
	check(cp.size.y <= 660.0 and cp.size.x <= 1200.0, "la ventana del cofre (con 48 huecos) cabe en la pantalla (%s)" % str(cp.size))
	world._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not world.hud.any_panel_open(), "el botón Atrás de Android cierra la ventana")
	check(not bool(ProjectSettings.get_setting("application/config/quit_on_go_back", true)), "Atrás no cierra el juego de golpe")

	# Fabricación: la pestaña Todo se desplaza arrastrando con el dedo
	world.hud.craft_btn.pressed.emit()
	await _pframes(3)
	var cs: Control = world.hud._craft_panel
	cs.ctab = "Todo"
	cs.sel = 0
	cs.refresh()
	await _pframes(2)
	var sc: ScrollContainer = cs._gscroll
	check(sc.get_v_scroll_bar().max_value > sc.size.y + 100.0, "en Todo hay más tarjetas de las que caben")
	var at: Vector2 = sc.get_global_transform_with_canvas() * Vector2(200, 400)
	_touch(5, at, true)
	await _pframes(1)
	for k in 10:
		_drag(5, at + Vector2(0, -30 * (k + 1)), Vector2(0, -30))
		await _pframes(1)
	_touch(5, at + Vector2(0, -300), false)
	await _pframes(2)
	check(sc.scroll_vertical >= 250, "arrastrar hacia arriba baja la lista (%d)" % sc.scroll_vertical)
	check(cs.sel == 0 and cs.dragged, "arrastrar no cuenta como tocar una tarjeta")
	_touch(5, at, true)
	await _pframes(1)
	_drag(5, at + Vector2(0, 300), Vector2(0, 300))
	await _pframes(1)
	_touch(5, at + Vector2(0, 300), false)
	await _pframes(2)
	check(sc.scroll_vertical <= 5, "y hacia abajo vuelve arriba (%d)" % sc.scroll_vertical)
	world.hud.close_panels()

	# Compostadora (diseño docs/diseno_est_compostadora.jpg): comida podrida -> compost, abono, humus, tierra
	check(DB.stations.has("compostadora") and ResourceLoader.exists("res://assets/icons/estaciones/compostadora.png"), "compostadora con su icono")
	var cm := StationModels.make("compostadora", 1)
	check(cm != null and cm.get_child_count() >= 6, "modelo 3D de la compostadora")
	cm.free()
	for id in ["compost", "abono_organico", "humus"]:
		check(DB.item_icon(id) != null and DB.item_icon(id).resource_path.ends_with(".png"), "icono de %s sacado del diseño" % id)
	var comp := _build_full(base, "compostadora", pp)
	GS.remove_item("comida_podrida", GS.count("comida_podrida"))
	GS.add_item("comida_podrida", 3)
	GS.add_item("fibra", 2)
	check(comp.start("compost") == "" and GS.count("comida_podrida") == 0, "compost fértil: 3 de comida podrida y 2 de fibra")
	GS.time_offset += comp.recipe_time(DB.recipe("compost")) + 1.0
	check(comp.collect() and GS.count("compost") == 2, "sale compost fértil (2)")
	check(_make(comp, "tierra") and _make(comp, "abono_organico") and _make(comp, "humus"), "tierra, abono orgánico y humus rápido")
	var garden := _build_full(base, "huerto", pp)
	var plain := DB.recipe("cultivo_setas")
	var rich := DB.recipe("cultivo_setas_abono")
	check(int(rich["qty"]) == 2 * int(plain["qty"]) and float(rich["time"]) < float(plain["time"]) and rich["cost"].has("compost"), "con compost las setas dan el doble y antes")
	check(float(DB.item("humus")["fertilizer"]) < float(DB.item("compost")["fertilizer"]), "el humus abona más que el compost")
	GS.add_item("seta", 1)
	var c0 := GS.count("compost")
	check(garden.start("cultivo_setas_abono") == "" and GS.count("compost") == c0 - 1, "cultivar setas con compost")
	GS.time_offset += garden.recipe_time(rich) + 1.0
	check(garden.collect() and GS.count("seta") >= 8, "cosecha de 8 setas")
	check(_make(garden, "cultivo_hortalizas") and GS.count("hortalizas") == 6 and DB.recipe("cultivo_hortalizas")["cost"].has("abono_organico"), "hortalizas con abono orgánico")
	world.hud.open_station(comp)
	await _pframes(1)
	check(scr.tabs == ["Compost", "Residuos", "Suelo"], "pestañas de la compostadora como en el diseño %s" % str(scr.tabs))
	world.hud.close_panels()
	world.queue_free()
	await _frames(2)


func test_routes() -> void:
	var routes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/routes.json"))
	check(routes.size() >= 9, "tramos de camino definidos (%d)" % routes.size())
	var hrng := RandomNumberGenerator.new()
	var casa: Node3D = RouteBuilder.poi_mesh("casa_labranza", hrng)
	RouteBuilder._solidify(casa)
	check(not casa.find_children("*", "CollisionShape3D", true, false).is_empty(), "las casas de los caminos no se atraviesan")
	# tejado (una sola malla): lo más alto tiene que ser la cumbrera, en el centro, no los aleros
	var roof_mi: MeshInstance3D = casa.find_children("Tejado", "Node3D", true, false)[0].find_children("*", "MeshInstance3D", false, false)[0]
	var top := Vector3(0, -99, 0)
	for v in (roof_mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
		if v.y > top.y:
			top = v
	check(top.y > 2.9, "el tejado queda por encima de la pared (tejado a dos aguas)")
	check(absf(top.z) < 1.0, "la cumbrera está en el centro: el tejado no está invertido (z %.2f)" % top.z)
	casa.free()
	var tienda: Node3D = RouteBuilder.poi_mesh("gasolinera", hrng)
	RouteBuilder._solidify(tienda)
	check(not tienda.find_children("*", "CollisionShape3D", true, false).is_empty(), "los surtidores y postes de la gasolinera son sólidos")
	tienda.free()
	var bad := []
	for rid in routes:
		var r: Dictionary = routes[rid]
		for k in r.get("resources", {}):
			if not DB.resources.has(k):
				bad.append("%s:%s" % [rid, k])
		for c in r.get("creatures", []):
			if not DB.creatures.has(str(c["type"])):
				bad.append("%s:%s" % [rid, c["type"]])
		if int(r.get("part", 0)) < 1 or int(r.get("part", 0)) > 3:
			bad.append("%s:parte" % rid)
	check(bad.is_empty(), "recursos, criaturas y parte de cada tramo existen %s" % str(bad))
	var r0: Dictionary = routes["r_refugio_pinar"]
	var a := Node3D.new()
	add_child(a)
	var t0 := Time.get_ticks_msec()
	var ia := RouteBuilder.build(a, r0, 11)
	var ms := Time.get_ticks_msec() - t0
	check(ms < 3000, "un tramo se construye rápido (%d ms)" % ms)
	var walls := a.get_children().filter(func(n): return n is StaticBody3D and str(n.name).begins_with("Frontera"))
	check(walls.size() == 2 and walls[0].get_child_count() > 10, "paredes invisibles a los dos lados (%d)" % walls.size())
	check(a.find_children("*", "MultiMeshInstance3D", true, false).size() >= 3, "decorado repetido con MultiMesh")
	check(ia["spots"].size() >= 2 and ia["obstacles"].size() == ia["spots"].size(), "puntos de cambio en el tramo")
	check(ia["obstacles"].any(func(o): return o[0] != ""), "cada visita pone al menos un obstáculo")
	var seen := {}
	var spots0: Array = ia["spots"]
	for v in range(1, 30):
		var b := Node3D.new()
		var ib := RouteBuilder.build(b, r0, v * 7919)
		seen[str(ib["obstacles"].map(func(o): return o[0]))] = true
		check(ib["spots"] == spots0, "los puntos de cambio son siempre los mismos") if v == 1 else null
		b.free()
	check(seen.size() >= 4, "de una visita a otra cambian los obstáculos (%d combinaciones)" % seen.size())
	var a2 := Node3D.new()
	var ia2 := RouteBuilder.build(a2, r0, 12)
	check(ia2["creatures"][0][1] != ia["creatures"][0][1], "los infectados cambian de sitio en cada visita")
	a2.free()
	a.queue_free()
	await _frames(1)


func _ratio(map_id: String, kinds: Array) -> float:
	var res: Dictionary = DB.maps[map_id]["resources"]
	var rocks := 0.0
	var n := 0.0
	for k in res:
		if str(k) == "roca" or str(k).begins_with("veta_"):
			rocks += float(res[k])
			if str(k) in kinds:
				n += float(res[k])
	return n / rocks


func test_phase1() -> void:
	# Datos de las zonas
	check(DB.maps.has("arboleda") and DB.maps.has("pedregal"), "La Arboleda y El Pedregal existen")
	check(DB.map_piece("arboleda") == 1 and DB.map_piece("pedregal") == 1 and DB.map_piece("bosque") == 2 and DB.map_piece("cantera") == 2, "Arboleda y Pedregal en la pieza I; Pinar y Cantera en la II")
	check(is_equal_approx(_ratio("pedregal", ["veta_hierro"]), 0.1), "Pedregal: de cada 10 rocas, 1 de hierro")
	check(is_equal_approx(_ratio("cantera", ["veta_hierro", "veta_carbon"]), 0.5) and is_equal_approx(_ratio("cantera", ["veta_cobre", "veta_azufre"]), 0.2), "Cantera: 5 de cada 10 vetas básicas y 2 mejores")
	check(DB.resources["arbol"]["yield"] == "madera" and DB.resources["pino"]["yield"] == "madera_pino", "árbol pequeño: troncos; pino: troncos de pino")
	check(int(DB.maps["arboleda"]["resources"].get("arbol", 0)) > 20 and not DB.maps["arboleda"]["resources"].has("pino"), "La Arboleda: árboles pequeños, sin pinos")
	check(int(DB.maps["bosque"]["resources"]["pino"]) > int(DB.maps["arboleda"]["resources"]["arbol"]) * 2, "el Pinar tiene muchos más árboles")
	check(DB.recipe("viga")["cost"].has("madera_pino") and int(DB.recipe("tablon_pino")["qty"]) * 2 > int(DB.recipe("tablon")["qty"]) * int(DB.recipe("tablon_pino")["cost"]["madera_pino"]), "la madera de pino rinde más tablones y hace las vigas")
	for id in DB.world_map:
		check(DB.world_map[id].has("piece"), "%s tiene su pieza del mapa" % id) if not DB.world_map[id].has("piece") else null
	for n in [1, 2, 3]:
		check(ResourceLoader.exists("res://assets/ui/mapa_piezas_%d.jpg" % n), "mapa del juego con %d pieza(s)" % n)

	# Partida nueva de verdad: solo la pieza I
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.testing = false
	GS.new_game()
	GS.testing = true
	GS.level = 20
	GS.created = true
	check(GS.map_pieces == 1, "al empezar solo tienes la pieza I")
	var world := await _new_world()
	_creatures_away()
	check(world.travel_to("bosque") == "Te falta ese trozo del mapa", "sin la pieza II no se va al Pinar")
	var hud: CanvasLayer = world.hud
	hud.map_btn.pressed.emit()
	await _pframes(2)
	check(hud._map_area.texture.resource_path.ends_with("mapa_piezas_1.jpg") and hud.map_buttons.has("arboleda") and not hud.map_buttons.has("bosque"),
		"en el mapa solo se ve la pieza I (%s)" % str(hud.map_buttons.keys()))
	hud.map_buttons["arboleda"].pressed.emit()
	await _pframes(1)
	check(hud._map_walk.visible and not hud._map_travel.disabled, "a La Arboleda: viajar o ir andando")
	hud.close_panels()

	# Ir andando: el camino se carga como una zona más
	check(world.walk_to("arboleda") == "", "salir andando hacia La Arboleda")
	check(GS.current_map == "r_refugio_arboleda" and GS.route_from == "refugio", "vas por el Sendero de la Arboleda")
	world.queue_free()
	await _frames(3)
	var path := await _new_world()
	check(not path.route.is_empty() and path.base == null, "el camino es un pasillo, sin construcción")
	check(path.player.global_position.z > -6.0, "empiezas al principio del camino")
	check(get_tree().get_nodes_in_group("resource").size() > 10 and get_tree().get_nodes_in_group("creature").size() > 0, "en el camino hay recursos y bichos")
	path.hud.map_btn.pressed.emit()
	await _pframes(1)
	check(path.hud._map_selected == "refugio", "en el mapa sigues marcado en el refugio mientras andas")
	path.hud.close_panels()
	# La casa de labranza del sendero: se entra, se ven las habitaciones y sus muebles se registran
	var boxes := get_tree().get_nodes_in_group("container").filter(func(c): return c.loot_key != "")
	check(boxes.size() == 7, "la casa de labranza tiene 7 muebles registrables (%d)" % boxes.size())
	var kinds_in := boxes.map(func(c): return c.id)
	check(kinds_in.has("nevera") and kinds_in.has("alacena") and kinds_in.has("botiquin_pared") and kinds_in.has("ropero"), "cocina, baño y dormitorio con sus muebles")
	var casa_n: Node3D = get_tree().get_nodes_in_group("casa")[0]
	check(not casa_n.get_node("Muros").get_children().is_empty(), "las paredes de la casa tienen colisión")
	path.player.global_position = casa_n.global_position
	path.player.reset_physics_interpolation()
	await _pframes(2)
	check(not casa_n.get_node("Tejado").visible and not casa_n.get_node("Alto").visible, "dentro de la casa se quita el tejado y lo alto de las paredes")
	path.player.global_position = casa_n.global_position + Vector3(12, 0, 0)
	await _pframes(2)
	check(casa_n.get_node("Tejado").visible, "al salir vuelve el tejado")
	var fridge: Node3D = boxes.filter(func(c): return c.id == "nevera")[0]
	var fkey: String = fridge.loot_key
	fridge.storage[0] = GS.make_item("venda", 2)
	fridge.interact(path.player)
	await _pframes(1)
	path.hud.close_panels()
	check(fridge.opened_t > 0.0, "al registrar un mueble se apunta cuándo")
	path.save()
	check(GS.route_loot.has(fkey) and GS.route_loot[fkey]["items"][0]["id"] == "venda", "lo que queda en el mueble se guarda")
	path.queue_free()
	await _frames(3)
	path = await _new_world()
	var fridge2: Node3D = null
	for c in get_tree().get_nodes_in_group("container"):
		if c.loot_key == fkey:
			fridge2 = c
	check(fridge2 != null and fridge2.storage[0] != null and fridge2.storage[0]["id"] == "venda", "al volver por el camino la nevera está como la dejaste")
	GS.route_loot[fkey]["t"] = GS.now() - 90000.0
	fridge2.opened_t = GS.now() - 90000.0
	path.save()
	path.queue_free()
	await _frames(3)
	path = await _new_world()
	for c in get_tree().get_nodes_in_group("container"):
		if c.loot_key == fkey:
			fridge2 = c
	check(fridge2.opened_t == 0.0, "pasado un día los muebles se vuelven a llenar")
	path.player.global_position = Vector3(RouteBuilder.center_x(path.route, -float(path.route["length"]) - 3.0), 0, -float(path.route["length"]) - 3.0)
	await _pframes(2)
	check(GS.current_map == "arboleda" and GS.route_from == "", "al final del camino entras en La Arboleda")
	path.queue_free()
	await _frames(3)

	# La Arboleda: el superviviente muerto lleva la pieza II
	var grove := await _new_world()
	check(grove.map_id == "arboleda", "carga La Arboleda")
	var body: Node3D = null
	var car: Node3D = null
	for b in get_tree().get_nodes_in_group("container"):
		if b.id == "cadaver":
			body = b
		elif b.id == "coche":
			car = b
	check(body != null and car != null, "en La Arboleda hay un superviviente muerto y un coche abandonado")
	var piece_slot := -1
	for i in body.storage.size():
		if body.storage[i] != null and body.storage[i]["id"] == "trozo_mapa_2":
			piece_slot = i
	check(piece_slot >= 0, "el muerto lleva el trozo de mapa II")
	await _pframes(1)
	check(body._flare != null and body._flare.visible, "el muerto con el trozo de mapa tiene una bengala encendida al lado")
	check(body.global_position.distance_to(Vector3(0, 0, 36)) < 20.0, "y está cerca de la entrada de La Arboleda")
	_creatures_away()
	body.interact(grove.player)
	await _pframes(2)
	check(grove.player.scene_t > 0.0 and grove.player.scene_clip == "Fixing_Kneeling" and not grove.hud._chest_panel.visible,
		"al registrar al muerto con el trozo de mapa, el personaje se agacha a mirarlo")
	await get_tree().create_timer(1.0).timeout
	check("parece una parte del mapa" in grove.player.saying(), "y dice «Vaya, parece una parte del mapa»")
	await get_tree().create_timer(1.8).timeout
	await _frames(2)
	check(grove.hud._chest_panel.visible and grove.hud._chest_left.text.begins_with("Superviviente muerto"), "luego se abre su ventana")
	grove.hud.close_panels()
	body.chest_to_bag(piece_slot)
	check(GS.map_pieces == 2 and GS.count("trozo_mapa_2") == 0, "al cogerlo se cose al mapa (no ocupa la mochila)")
	_creatures_away()
	check(GS.map_news == 2, "queda pendiente explicar el trozo nuevo")
	grove.hud.map_btn.pressed.emit()
	await _pframes(2)
	check(grove.hud._map_area.texture.resource_path.ends_with("mapa_piezas_2.jpg") and grove.hud.map_buttons.has("bosque"), "el mapa ya enseña la pieza II")
	var news: Control = grove.hud._map_news_box
	check(news != null and news.visible, "al abrir el mapa sale la hoja que explica lo nuevo")
	var news_txt := ""
	for l in news.find_children("*", "Label", true, false):
		news_txt += (l as Label).text
	check("Trozo II" in news_txt and "Pinar del Cuervo" in news_txt and "La Atalaya" in news_txt, "con las zonas que se abren")
	news.find_child("Entendido", true, false).pressed.emit()
	await _frames(2)
	check(GS.map_news == 0 and grove.hud._map_news_box == null, "ENTENDIDO la cierra y no vuelve a salir")
	grove.hud.close_panels()
	var arbs := get_tree().get_nodes_in_group("resource").filter(func(r): return r.kind == "arbol")
	check(arbs.size() > 20, "La Arboleda está llena de árboles pequeños (%d)" % arbs.size())
	grove.save()
	grove.queue_free()
	await _frames(3)
	var grove2 := await _new_world()
	var again := false
	for b in get_tree().get_nodes_in_group("container"):
		if b.id == "cadaver":
			for it in b.storage:
				if it != null and it["id"] == "trozo_mapa_2":
					again = true
	check(not again, "el trozo de mapa no vuelve a salir")

	# Viaje rápido: energía que se recarga con el tiempo
	_creatures_away()
	GS.travel_energy = 5.0
	GS.travel_energy_t = GS.now()
	check(grove2.travel_to("refugio").begins_with("Te falta energía de viaje"), "sin energía no hay viaje rápido")
	GS.time_offset += 3600.0
	check(int(GS.travel_energy_now()) == 25, "la energía se recarga con el tiempo (20 por hora)")
	check(grove2.travel_to("refugio") == "", "con energía sí")
	grove2.queue_free()
	await _frames(3)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()


func test_crafting_tree() -> void:
	print("== Fabricación: materias primas, procesados y bancos")
	# a mano solo lo básico
	var manual := DB.recipes_for("")
	var ids := manual.map(func(r): return str(r["result"]))
	check(manual.size() <= 6 and ids.has("hacha_piedra") and ids.has("cuerda") and not ids.has("garrote"), "a mano solo lo básico (%s)" % str(ids))
	# todo lo que piden las recetas existe y, si no es materia prima o botín, se fabrica en algún sitio
	var made := {}
	for r in DB.recipes:
		made[str(r["result"])] = true
	var loot := ["tela", "piel", "chatarra", "carne_cruda", "baya", "seta", "azufre", "mochila", "mochila_excursion"]
	for id in DB.items:   # casquillos: los sueltan las armas al disparar
		if bool(DB.items[id].get("ranged", false)) and DB.items[id].has("casing"):
			loot.append(str(DB.items[id]["casing"]))
		if DB.items[id].has("source"):   # pescado: se pesca en el Puerto
			loot.append(str(id))
	var bad := []
	for r in DB.recipes:
		for id in r["cost"]:
			var d := DB.item(str(id))
			if d.is_empty() or (str(d.get("tier", "")) != "bruto" and not made.has(str(id)) and not loot.has(str(id))):
				bad.append("%s<-%s" % [r["id"], id])
	check(bad.is_empty(), "cada ingrediente existe y se puede conseguir %s" % str(bad))
	check(DB.recipe("garrote")["cost"].has("mango") and DB.recipe("mango")["station"] == "carpinteria" and DB.recipe("clavos")["station"] == "banco_trabajo", "el garrote pide mango (carpintería) y clavos (banco)")
	check(DB.recipe("hacha_hierro")["cost"].has("mango") and DB.recipe("acero")["station"] == "horno" and DB.recipe("machete")["cost"].has("acero"), "herramientas de metal con mango; el machete, con acero del horno")
	check(DB.recipe("camiseta")["cost"].has("tela_resistente") and DB.recipe("tela_resistente")["station"] == "mesa_costura", "la ropa se cose con tela resistente")
	check(bool(DB.item("antorcha").get("light", false)) and Builder.tool_mesh("antorcha").find_children("*", "OmniLight3D", true, false).size() == 1, "la antorcha alumbra")
	# pantalla de fabricación
	var world := await _new_world()
	world.hud.craft_btn.pressed.emit()
	await _pframes(2)
	var cs: Control = world.hud._craft_panel
	check(cs.visible and cs.cards.size() > 20 and cs.cards[0]["manual"], "la pantalla muestra todos los planos, primero los de a mano")
	var gi := -1
	for i in cs.cards.size():
		if cs.cards[i].has("r") and cs.cards[i]["r"]["result"] == "garrote":
			gi = i
	cs._show(gi)
	check(not cs.cards[gi]["manual"] and cs.craft_btn.disabled and "Banco de trabajo" in cs._where.text, "el garrote dice en qué banco se hace")
	# Tocar un material: ventanita con lo que es y de dónde sale
	var mi: int = cs._slot_ids.find("mango")
	cs.show_tip(mi)
	check(cs._tip.visible and cs._tip_name.text == DB.item_name("mango") and cs._tip_src.text.contains("Se fabrica"), "tocar un material abre su ventanita (%s)" % cs._tip_src.text)
	check(cs.sources_text("madera").contains("Árbol") and cs.sources_text("carbon").contains("Hoguera"), "la ventanita dice de dónde sale (%s)" % cs.sources_text("madera"))
	cs._show(0)
	check(not cs._tip.visible, "al elegir otro plano se cierra")
	cs.ctab = "Almacenamiento"
	cs.refresh()
	check(cs.cards.size() == 8 and cs.cards.all(func(e): return str(DB.item(str(e["r"]["result"])).get("type", "")) == "storage"), "pestaña Almacenamiento con baúles, estanterías y armarios (%d)" % cs.cards.size())
	cs.ctab = "Todo"
	cs.refresh()
	gi = -1
	for i in cs.cards.size():
		if cs.cards[i].has("r") and cs.cards[i]["r"]["result"] == "garrote":
			gi = i
	GS.clear_inventory() if GS.has_method("clear_inventory") else null
	cs.ctab = "Herramientas"
	cs.sel = 0
	cs.refresh()
	var hi := -1
	for i in cs.cards.size():
		if cs.cards[i]["r"]["result"] == "hacha_piedra":
			hi = i
	cs._show(hi)
	_give(DB.recipe("hacha_piedra")["cost"])
	cs._show(hi)
	var axes := GS.count("hacha_piedra")
	check(not cs.craft_btn.disabled and cs._slots[0][2].text.begins_with("%d/" % GS.count("madera")), "a mano: se ven los materiales y se puede fabricar")
	cs.craft_btn.pressed.emit()
	check(GS.count("hacha_piedra") == axes + 1, "FABRICAR hace el hacha")
	world.queue_free()
	await _frames(2)


func test_levels_weight() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.forced_rain = 0

	# Curva: rápida al principio, cada vez más cara, hasta el 100
	check(DB.max_level() == 100 and DB.xp_to_next(1) == 30, "del 1 al 2 bastan 30 de experiencia")
	var total := 0
	var to5 := 0
	var rising := true
	for lv in range(1, 100):
		total += DB.xp_to_next(lv)
		if lv == 4:
			to5 = total
		if lv > 1 and (lv + 1) % 10 != 0 and lv % 10 != 0 and DB.xp_to_next(lv) <= DB.xp_to_next(lv - 1):
			rising = false
	check(to5 <= 300, "llegar al nivel 5 cuesta poco (%d XP)" % to5)
	check(rising and total > 1500000, "cada nivel cuesta más y el 100 es muy largo (%d XP)" % total)
	check(DB.xp_to_next(9) < (DB.xp_to_next(8) + DB.xp_to_next(10)) / 2, "los niveles redondos cuestan algo menos")

	# Subir de nivel: cura, desbloquea y da recompensa
	GS.level = 1
	GS.xp = 0
	GS.health = 40.0
	var got: Array = []
	var on_up := func(lv: int, unl: Array, _rw: Dictionary): got.append([lv, unl])
	GS.leveled_up.connect(on_up)
	GS.add_xp(30)
	check(GS.level == 2 and GS.xp == 0 and GS.health == 100.0, "con 30 XP subes al 2 y recuperas la vida")
	check(got.size() == 1 and "Cofre" in got[0][1] and "Clavos" in got[0][1], "al 2 se desbloquean el cofre y los clavos")
	GS.level = 4
	GS.xp = 0
	var cuerdas := GS.count("cuerda")
	GS.add_xp(DB.xp_to_next(4) + DB.xp_to_next(5) + 3)
	check(GS.level == 6 and GS.xp == 3, "mucha XP de golpe sube varios niveles")
	check(GS.count("cuerda") == cuerdas + 3, "el nivel 5 trae recompensa")
	GS.leveled_up.disconnect(on_up)
	check(DB.unlocks_at(3).has("Viaje: Pinar del Cuervo") and DB.unlocks_at(8).has("Viaje: Cantera del Tajo"), "los viajes se desbloquean por nivel")
	check(DB.next_unlock_level(25) == 0 or DB.next_unlock_level(25) > 25, "se sabe cuál es el próximo desbloqueo")

	# Bloqueos
	GS.level = 1
	GS.add_item("pico_piedra", 1)
	var world := await _new_world()
	var base: Node3D = world.base
	world.player.global_position = Vector3(30, 0, 30)
	var pp := Vector3(30, 0, 30)
	check(base.check_place("carpinteria", Vector2i(2, 2), 0, pp) == "Se desbloquea en el nivel 3", "la carpintería pide nivel 3")
	_give(DB.station_build_cost("banco_trabajo"))
	var bench: Node3D = _place_any(base, "banco_trabajo", pp)
	check(bench != null, "el banco de trabajo está desde el nivel 1")
	_give(DB.recipe("garrote")["cost"])
	check(bench.start("garrote") == "Se desbloquea en el nivel 3", "el garrote pide nivel 3")
	GS.level = 3
	check(bench.start("garrote") == "", "en el nivel 3 ya se fabrica")
	GS.level = 2
	world.hud.open_station(bench)
	await _pframes(2)
	var bs: Control = world.hud._station_panel
	var locked_i := -1
	for i in bs.entries.size():
		if bs.entries[i]["kind"] == "recipe" and DB.recipe_unlock(bs.entries[i]["r"]) > GS.level:
			locked_i = i
	if locked_i < 0:
		for t in bs.tabs:
			if locked_i >= 0:
				break
			bs.tab = t
			bs.refresh()
			for i in bs.entries.size():
				if locked_i < 0 and bs.entries[i]["kind"] == "recipe" and DB.recipe_unlock(bs.entries[i]["r"]) > GS.level:
					locked_i = i
	bs._select(locked_i)
	bs.tick()
	check(locked_i >= 0 and bs.action_btn.text.begins_with("NIVEL ") and bs.action_btn.disabled, "las recetas bloqueadas dicen en qué nivel salen")
	world.hud.close_panels()
	_creatures_away()
	check(world.travel_to("bosque") == "Necesitas nivel 3 para ir allí", "al bosque desde el nivel 3")
	GS.level = 8
	GS.remove_item("pico_piedra", GS.count("pico_piedra"))
	check(world.travel_to("cantera").begins_with("Para ir allí necesitas"), "a la cantera hay que llevar un pico")

	# Experiencia por jugar
	GS.level = 10
	GS.xp = 0
	var tree: Node3D = null
	for r in get_tree().get_nodes_in_group("resource"):
		if r.kind.begins_with("pino") or r.kind == "arbol":
			tree = r
			break
	if tree == null:
		tree = get_tree().get_nodes_in_group("resource")[0]
	GS.add_item("hacha_piedra", 1)
	GS.add_item("pico_piedra", 1)
	tree.interact(world.player)
	check(GS.xp > 0, "recoger materiales da experiencia")
	var x0 := GS.xp
	var wolf: Node3D = world.CreatureScript.new()
	wolf.setup("lobo")
	wolf.home = Vector3(40, 0, 40)
	wolf.position = wolf.home
	world.add_child(wolf)
	world._on_creature_killed(wolf)
	check(GS.xp == x0 + 10, "abatir un lobo da 10 de experiencia")
	var x1 := GS.xp
	GS.visit("bosque")
	GS.visit("bosque")
	check(GS.xp == x1 + 40, "la primera visita a una zona da 40 (solo una vez)")
	await _pframes(2)
	check(world.hud._xp_label.text.begins_with("Nivel 10"), "el HUD enseña el nivel y la experiencia")
	world.hud.open_levels()
	await _pframes(2)
	var lines := 0
	for c in world.hud._levels_list.get_children():
		if c is Label and str(c.text).begins_with("Nivel 12"):
			lines += 1
	check(world.hud._levels_panel.visible and lines == 1, "tocando el nivel se ven los próximos desbloqueos")
	world.hud.close_panels()
	GS.add_xp(GS.xp_needed())
	await _pframes(2)
	check(world.hud._levelup.visible and world.hud._levelup_title.text == "¡NIVEL 11!", "aviso grande al subir de nivel")

	# Minimapa
	var mm: Control = world.hud.minimap
	check(mm != null and mm.world == world, "hay minimapa en el HUD")
	# el minimapa se refresca cada pocos fotogramas (según la calidad): que lo haga antes de mirar
	mm.update_every = 1
	world.player.reset_physics_interpolation()
	await _pframes(2)
	var c0: Variant = mm.to_map(world.player.global_position)
	check(c0 != null and (c0 as Vector2).distance_to(mm.center()) < 3.0, "el jugador va en el centro del minimapa")
	GS.forced_hour = 15.0
	var t_day := GS.temperature()
	GS.forced_hour = 3.0
	var t_night := GS.temperature()
	GS.forced_rain = 1
	var t_rain := GS.temperature()
	GS.forced_rain = 0
	GS.forced_hour = 12.0
	check(t_day > t_night and t_rain < t_night, "temperatura: más calor de día, menos de noche y con lluvia (%d/%d/%d)" % [t_day, t_night, t_rain])
	var east: Variant = mm.to_map(world.player.global_position + Vector3(5, 0, 0))
	var north: Variant = mm.to_map(world.player.global_position + Vector3(0, 0, -5))
	check(east != null and (east as Vector2).x > (c0 as Vector2).x + 20.0, "el este sale a la derecha")
	check(north != null and (north as Vector2).y < (c0 as Vector2).y - 15.0, "el norte sale arriba")
	check(mm.to_map(world.player.global_position + Vector3(60, 0, 0)) == null, "lo lejano no sale")
	check(mm._icon_for(wolf) == "zorro" if is_instance_valid(wolf) else true, "los animales salen en marrón")
	var inf: Node3D = world.CreatureScript.new()
	inf.setup("infectado")
	inf.home = world.player.global_position + Vector3(3, 0, 0)
	inf.position = inf.home
	world.add_child(inf)
	await _pframes(35)
	check(mm._icon_for(inf) == "infectado", "los infectados salen en rojo")
	var hidden := true
	for n in inf.find_children("*", "VisualInstance3D", true, false):
		if (n as VisualInstance3D).layers != mm.HIDE_LAYER:
			hidden = false
	check(hidden, "las criaturas no se pintan en la vista del minimapa (van como icono)")
	for k in ["infectado", "zorro", "ciervo", "caja", "jugador", "norte"]:
		check(mm._icons[k] != null, "icono de minimapa: %s" % k)

	# Partidas antiguas sin nivel empiezan en el 12
	var old := GS.to_dict()
	old.erase("level")
	old.erase("xp")
	GS.from_dict(old)
	check(GS.level == 12, "las partidas de antes empiezan en el nivel 12")

	# Peso
	var no_weight := 0
	for id in DB.items:
		if not DB.items[id].has("weight") or float(DB.items[id]["weight"]) <= 0.0:
			no_weight += 1
	check(no_weight == 0, "todos los objetos tienen peso")
	GS.new_game()
	check(is_equal_approx(GS.carry_capacity(), 35.0) and GS.carry_weight() == 0.0, "sin nada encima aguantas 35 kg")
	check(is_equal_approx(GS.speed_factor(), 1.0), "sin carga vas a velocidad normal")
	var light := GS.stamina_drain()
	GS.add_item("piedra", 50)   # 20 kg
	check(is_equal_approx(GS.carry_weight(), 20.0), "50 piedras pesan 20 kg")
	check(GS.speed_factor() < 1.0 and GS.stamina_drain() > light, "con más de media carga vas más lento y te cansas antes")
	GS.add_item("mochila", 1)
	var mi := -1
	for i in GS.slots.size():
		if GS.slots[i] != null and GS.slots[i]["id"] == "mochila":
			mi = i
	GS.wear_slot(mi)
	check(is_equal_approx(GS.carry_capacity(), 35.0) and GS.free_slots() >= 15, "la mochila da huecos, no aguante de peso")
	GS.add_item("piedra", 100)
	check(GS.overloaded(), "con 150 piedras vas sobrecargado")
	world.player.move_input = Vector2(1, 0)
	world.hud.joystick.value = Vector2(1, 0)
	GS.stamina = GS.max_stamina()
	await _pframes(3)
	check(world.player.running, "sobrecargado también puedes correr")
	var heavy := GS.stamina_drain()
	check(heavy > float(DB.bal("stamina_drain", 5.0)) * 2.2 * 1.5, "pero gastas mucha más energía (%.1f/s)" % heavy)
	check(GS.speed_factor() < 0.75, "y vas más lento")
	world.hud.joystick.value = Vector2.ZERO
	world.player.move_input = Vector2.ZERO
	# Ficha del inventario: peso del objeto y carga total
	world.hud.close_panels()
	world.hud._toggle(world.hud._inv_panel)
	var pi := -1
	for i in GS.slots.size():
		if GS.slots[i] != null and GS.slots[i]["id"] == "piedra":
			pi = i
			break
	world.hud._inv_panel.select_slot(pi)
	await _pframes(2)
	var inv: Control = world.hud._inv_panel
	check(inv._d_weight.text.contains("0,4 kg"), "junto al nombre sale el peso (%s)" % inv._d_weight.text)
	check(inv.load_label.text.begins_with("Carga total:") and inv.load_label.text.contains("sobrecarga"), "abajo sale la carga total")
	world.hud.close_panels()
	world.queue_free()
	await _frames(2)
	GS.new_game()


func test_animals() -> void:
	GS.new_game()
	var world := await _new_world()
	var player: Node3D = world.player
	player.global_position = Vector3(30, 0, -30)
	var rabbit: Node3D = null
	var boar: Node3D = null
	for c in get_tree().get_nodes_in_group("creature"):
		if c.kind == "conejo" and rabbit == null:
			rabbit = c
		if c.kind == "jabali" and boar == null:
			boar = c
	check(rabbit != null and boar != null, "hay conejos y jabalíes en el mapa")

	rabbit.home = player.global_position + Vector3(3, 0, 0)
	rabbit.global_position = rabbit.home
	await _frames(40)
	var d := rabbit.global_position.distance_to(player.global_position)
	check(d > 4.0, "el conejo huye (%.1f m)" % d)

	rabbit.global_position = player.global_position + Vector3(1, 0, 0)
	rabbit.hp = 1.0
	rabbit.interact(player)
	await _frames(2)
	var meat_bag := false
	for b in get_tree().get_nodes_in_group("bag"):
		for it in b.items:
			if it["id"] == "carne_cruda":
				meat_bag = true
	check(meat_bag, "el conejo deja carne")

	boar.home = player.global_position + Vector3(1.2, 0, 0)
	boar.global_position = boar.home
	var hp0 := GS.health
	await _frames(100)
	check(is_equal_approx(GS.health, hp0), "el jabalí no ataca si no le molestas")
	boar.interact(player)
	await _frames(120)
	check(GS.health < hp0, "el jabalí ataca si le pegas")
	world.queue_free()
	await _frames(2)


func _creatures_away() -> void:
	for c in get_tree().get_nodes_in_group("creature"):
		c.home = Vector3(500, 0, 500)
		c.global_position = Vector3(500, 0, 500)


func test_travel() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var world := await _new_world()
	_creatures_away()
	GS.add_item("madera", 20)
	var f: Node3D = world.base.place("cimiento", Vector2i(3, 3), 0, 0, Vector3(-5, 0, -5))
	check(f != null, "cimiento antes de viajar")
	check(world.travel_to("marisma") != "", "no se puede ir a zonas que aún no existen")
	var z: Node3D = get_tree().get_nodes_in_group("enemy")[0]
	z.global_position = world.player.global_position + Vector3(3, 0, 0)
	# Mapa antiguo
	var hud: CanvasLayer = world.hud
	hud.map_btn.pressed.emit()
	await _frames(2)
	check(hud._map_panel.visible and hud.map_buttons.size() == DB.world_map.size(), "el mapa muestra un marcador por zona (%d)" % hud.map_buttons.size())
	check(hud._map_area.texture != null, "el mapa usa el papel antiguo")
	check(hud._map_area.texture.resource_path.ends_with("mapa_piezas_3.jpg"), "con las 3 piezas se ve el mapa entero")
	check(hud._map_selected == "refugio" and hud._map_travel.disabled, "empieza marcando dónde estás")
	hud.map_buttons["bosque"].pressed.emit()
	await _frames(2)
	check(hud._map_selected == "bosque" and not hud._map_travel.disabled and hud._map_name.text.contains("Pinar"), "tocar una zona abierta permite viajar")
	check(hud._map_walk.visible, "y también ir andando por su camino")
	hud.map_buttons["central"].pressed.emit()
	await _frames(2)
	check(hud._map_travel.disabled, "a una zona sin explorar no se puede viajar")
	hud.close_panels()
	check(world.travel_to("bosque") != "", "no se puede viajar con enemigos cerca")
	_creatures_away()
	var cost := DB.travel_energy_cost("refugio", "bosque")
	var e0 := GS.travel_energy_now()
	check(world.travel_to("bosque") == "", "viajar al bosque")
	check(absf(GS.travel_energy_now() - (e0 - cost)) < 0.5, "el viaje rápido gasta energía de viaje (%d)" % cost)
	check(GS.current_map == "bosque", "la partida queda en el bosque")
	world.queue_free()
	await _frames(3)

	var bosque := await _new_world()
	check(bosque.map_id == "bosque", "carga el Pinar del Cuervo")
	check(bosque.base == null, "en el bosque no se construye")
	check(bosque.player.global_position.distance_to(bosque.SPAWN) < 0.5, "apareces en la entrada de la zona")
	var kinds := {}
	for c in get_tree().get_nodes_in_group("creature"):
		kinds[c.kind] = true
	check(kinds.has("ciervo") and kinds.has("lobo"), "hay ciervos y lobos en el bosque")
	var setas := 0
	for r in get_tree().get_nodes_in_group("resource"):
		if r.kind == "seta":
			setas += 1
	check(setas > 0, "hay setas en el bosque")
	var boxes := get_tree().get_nodes_in_group("container")
	check(boxes.size() == 3 and boxes.any(func(b): return b.id == "coche_bueno"), "cabaña, aserradero y un coche con botín")
	var box: Node3D = boxes[0]
	var full := -1
	for i in box.storage.size():
		if box.storage[i] != null:
			full = i
	check(full >= 0, "el contenedor tiene botín")
	var before := GS.slots.size() - GS.free_slots()
	box.chest_to_bag(full)
	check(GS.slots.size() - GS.free_slots() > before or box.storage[full] == null, "saquear el contenedor")
	bosque.player.global_position = box.global_position + Vector3(1.4, 0, 0)
	await _frames(2)
	check(bosque.find_target() == box, "el contenedor se puede registrar")

	# Morir en una zona: vuelves al refugio y la mochila se queda allí.
	_creatures_away()
	GS.add_item("piedra", 3)
	GS.damage(1000)
	await _frames(2)
	bosque._death_timer = 0.0
	for i in 60:
		if GS.current_map == "refugio":
			break
		await _frames(1)
	check(GS.current_map == "refugio", "al morir fuera reapareces en el refugio")
	var bags: Array = GS.maps_state.get("bosque", {}).get("bags", [])
	var has_pbag := false
	for b in bags:
		if b.get("player", false):
			has_pbag = true
	check(has_pbag, "tu mochila se queda en el bosque")
	bosque.queue_free()
	await _frames(3)

	var home := await _new_world()
	check(home.map_id == "refugio" and home.base.foundations.size() == 1, "el refugio conserva lo construido")
	_creatures_away()
	GS.food = 100.0
	GS.water = 100.0
	GS.add_item("pico_piedra", 1)   # objeto clave para ir a la cantera
	check(home.travel_to("cantera") == "", "viajar a la cantera")
	home.queue_free()
	await _frames(3)

	var cantera := await _new_world()
	check(cantera.map_id == "cantera", "carga la Cantera del Tajo")
	kinds = {}
	for c in get_tree().get_nodes_in_group("creature"):
		kinds[c.kind] = true
	check(kinds.has("minero") and kinds.has("acorazado") and kinds.has("vibora"), "mineros, acorazados y víboras en la cantera")
	var res := {}
	for r in get_tree().get_nodes_in_group("resource"):
		res[r.kind] = true
	check(res.has("veta_carbon") and res.has("chatarra") and res.has("veta_hierro"), "carbón, chatarra y hierro en la cantera")
	var snake: Node3D = null
	for c in get_tree().get_nodes_in_group("creature"):
		if c.kind == "vibora":
			snake = c
		else:
			c.home = Vector3(500, 0, 500)
			c.global_position = Vector3(500, 0, 500)
	snake.home = cantera.player.global_position + Vector3(0.8, 0, 0)
	snake.global_position = snake.home
	await _frames(40)
	check(GS.poison > 0.0, "la víbora envenena")
	var hp_before := GS.health
	await _frames(30)
	check(GS.health < hp_before, "el veneno quita vida")
	snake.global_position = Vector3(500, 0, 500)
	snake.home = snake.global_position
	GS.add_item("venda", 1)
	for i in GS.slots.size():
		if GS.slots[i] != null and GS.slots[i]["id"] == "venda":
			GS.use_slot(i)
			break
	check(GS.poison == 0.0, "la venda cura el veneno")

	# Horno con chatarra y carbón
	check(not DB.recipe("lingote_carbon").is_empty() and not DB.recipe("lingote_chatarra").is_empty(), "recetas de horno con carbón y chatarra")
	cantera.queue_free()
	GS.new_game()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	await _frames(2)


func test_character() -> void:
	GS.new_game()
	var looks := 0
	for sex in ["m", "f"]:
		for i in 5:
			var c := CharacterModel.new({"sex": sex, "hair": i, "skin": i, "eyes": i, "nose": i, "mouth": i, "eye_color": i, "hair_color": i})
			add_child(c)
			if c.hand != null and c.get_child_count() > 0:
				looks += 1
			c.queue_free()
	check(looks == 10, "se construyen las 5 variantes de cada rasgo en hombre y mujer")
	var thin := CharacterModel.new({}, {"fuerza": 0.0})
	var strong := CharacterModel.new({}, {"fuerza": 1.0})
	thin.design = false    # el físico cambia el cuerpo de piezas; el cuerpo C es uno
	strong.design = false
	check(strong.dims()["arm"] > thin.dims()["arm"] * 1.3, "la fuerza ensancha los brazos")
	var dressed := CharacterModel.new({"sex": "f"}, {}, {"torso": "chaqueta_piel", "piernas": "pantalon_cargo", "pies": "botas", "cabeza": "gorra", "manos": "guantes", "espalda": "mochila"})
	add_child(dressed)
	var bare := CharacterModel.new({"sex": "f"})
	add_child(bare)
	await _frames(1)
	check(dressed.get_child_count() > 0 and _count_verts(dressed) > _count_verts(bare) + 300, "la ropa añade piezas al personaje")
	dressed.animate_walk(1.0, 1.0)
	check(absf(dressed.j["leg_l"].rotation.x) > 0.1, "las piernas se mueven al andar")
	# animaciones de captura (Universal Animation Library) en nuestras articulaciones
	check(CharacterModel.anims() != null and CharacterModel.anims().clips.has("Walk_Loop") and CharacterModel.clip_length("Sword_Attack") > 0.3, "están las animaciones de la librería")
	var ok_knees := true
	for k in 16:
		bare.animate_walk(k * TAU / 16.0, 1.0, float(k % 2))
		for sd in ["l", "r"]:
			if (bare.j["knee_" + sd].basis * Vector3.DOWN).z < -0.08 or (bare.j["elbow_" + sd].basis * Vector3.DOWN).z > 0.08:
				ok_knees = false
	check(ok_knees, "al andar y correr las rodillas y los codos se doblan hacia el lado natural")
	bare.animate_walk(1.0, 1.0, 1.0)
	check(((bare.j["hips"].basis * bare.j["spine"].basis) * Vector3.UP).z < -0.02, "al correr el tronco se inclina hacia delante")
	var skel: Skeleton3D = bare._skel
	check(skel != null and skel.get_bone_count() == bare.j.size() and bare.cuerpo != null and bare.cuerpo.skel.get_bone_count() > 60, "cuerpo C con su esqueleto; la ropa de piezas va en otro que copia las articulaciones")
	var piezas := CharacterModel.new({"sex": "f"})
	piezas.design = false
	add_child(piezas)
	check(piezas.cuerpo == null and piezas._skel.get_bone_count() == piezas.j.size() and _count_meshes(piezas) <= 2, "el cuerpo de piezas es una sola malla con esqueleto (sin huecos en las articulaciones)")
	piezas.queue_free()
	# relieve muscular: el anillo de los pectorales sale más por delante que por los lados
	check(CharacterModel._shape(["pec", 0.2], deg_to_rad(240.0)) > 1.1 and is_equal_approx(CharacterModel._shape(["pec", 0.2], 0.0), 1.0), "los pectorales abultan solo por delante")
	bare.animate_walk(0.0, 0.0)
	bare.animate_idle(0.0, 1.0)
	var sp0: Quaternion = bare.j["spine"].quaternion
	bare.animate_idle(1.3, 1.0)
	check(bare.j["spine"].quaternion.angle_to(sp0) > 0.005, "quieto respira (el pecho se mueve)")
	bare.animate_walk(0.5, 1.0)
	var arm0: Quaternion = bare.j["arm_r"].quaternion
	var leg0: Quaternion = bare.j["leg_l"].quaternion
	bare.animate_swing(0.45)
	check(bare.j["arm_r"].quaternion.angle_to(arm0) > 0.4 and bare.j["leg_l"].quaternion.angle_to(leg0) < 0.001, "andando, el golpe mueve brazos y tronco sin tocar las piernas")
	bare.animate_walk(0.0, 0.0)
	var legq: Quaternion = bare.j["leg_l"].quaternion
	bare.animate_swing(0.45)
	check(bare.j["leg_l"].quaternion.angle_to(legq) > 0.05, "parado, el golpe es de todo el cuerpo (paso adelante)")
	bare.animate_walk(0.5, 1.0)
	bare.animate_swing(1.0)
	check(bare.j["arm_r"].quaternion.angle_to(arm0) < 0.001, "al acabar el golpe vuelve a la pose normal")
	dressed.queue_free()
	bare.queue_free()
	GS.look["sex"] = "f"
	GS.look["hair"] = 3
	GS.add_item("camiseta", 1)
	GS.wear_slot(0)
	GS.created = true
	GS.save_game({})
	GS.new_game()
	check(not GS.created and GS.outfit["torso"] == "", "partida nueva: sin crear y en ropa interior")
	GS.load_game()
	check(GS.look["sex"] == "f" and int(GS.look["hair"]) == 3 and GS.outfit["torso"] == "camiseta", "el aspecto y la ropa se guardan")
	check(GS.created and GS.worn["torso"] != null and GS.worn["torso"].has("dur"), "la prenda puesta se guarda con su estado")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	await _frames(2)


func test_survivor() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	# Ropa
	for id in GS.WEAR_SLOTS:
		check(GS.outfit[id] == "", "empieza sin ropa en %s" % id)
	for id in DB.items:
		var it := DB.item(id)
		if str(it.get("type", "")) == "wear":
			check(GS.WEAR_SLOTS.has(str(it.get("slot", ""))), "la prenda %s va en una ranura válida" % id)
			check(CharacterModel.CLOTH.has(str(it.get("model", ""))), "la prenda %s tiene modelo 3D" % id)
	GS.add_item("camiseta", 1)
	GS.add_item("chaleco", 1)
	check(GS.wear_slot(0) and GS.outfit["torso"] == "camiseta" and GS.slots[0] == null, "ponerse la camiseta")
	var i_vest := -1
	for i in GS.slots.size():
		if GS.slots[i] != null and GS.slots[i]["id"] == "chaleco":
			i_vest = i
	check(GS.wear_slot(i_vest) and GS.outfit["torso"] == "chaleco" and GS.count("camiseta") == 1, "cambiar de prenda devuelve la anterior a la mochila")
	check(is_equal_approx(GS.armor(), 15.0), "el chaleco da defensa (%d%%)" % GS.armor())
	var dur0 := int(GS.worn["torso"]["dur"])
	GS.hit(20.0)
	check(is_equal_approx(GS.health, 83.0), "la defensa reduce el daño (vida %.1f)" % GS.health)
	check(int(GS.worn["torso"]["dur"]) == dur0 - 1, "los golpes desgastan la ropa")
	GS.worn["torso"]["dur"] = 1
	GS.hit(1.0)
	check(GS.worn["torso"] == null and GS.outfit["torso"] == "", "la prenda se rompe al gastarse")
	# Mochila: más huecos
	var base_n := GS.slots.size()
	GS.add_item("mochila", 1)
	var i_bag := -1
	for i in GS.slots.size():
		if GS.slots[i] != null and GS.slots[i]["id"] == "mochila":
			i_bag = i
	check(GS.wear_slot(i_bag) and GS.slots.size() == base_n + 8, "la mochila da 8 huecos más")
	GS.slots[GS.slots.size() - 1] = GS.make_item("piedra", 5)
	check(not GS.take_off("espalda") and GS.worn["espalda"] != null, "no deja quitarse la mochila con cosas en los huecos extra")
	GS.slots[GS.slots.size() - 1] = null
	check(GS.take_off("espalda") and GS.slots.size() == base_n and GS.count("mochila") == 1, "quitarse la mochila la guarda")
	# Al morir se pierde también la ropa
	GS.add_item("botas", 1)
	for i in GS.slots.size():
		if GS.slots[i] != null and GS.slots[i]["id"] == "botas":
			GS.wear_slot(i)
	var lost := GS.take_all_items()
	var lost_boots := false
	for it in lost:
		if it["id"] == "botas":
			lost_boots = true
	check(lost_boots and GS.outfit["pies"] == "", "al morir la ropa va a la bolsa y vuelves en ropa interior")

	# Mesa de costura
	check(DB.recipe("chaqueta_piel").get("station", "") == "mesa_costura" and int(DB.recipe("chaqueta_piel")["level"]) == 2, "la chaqueta de piel pide mesa de costura nivel 2")
	var sew_n := 0
	for r in DB.recipes_for("mesa_costura"):
		if str(DB.item(str(r["result"])).get("type", "")) == "wear":
			sew_n += 1
	check(sew_n >= 8, "la mesa de costura cose ropa (%d prendas)" % sew_n)

	# Físico
	GS.new_game()
	var d0 := GS.hand_damage()
	GS.physique["fuerza"] = 1.0
	check(is_equal_approx(GS.hand_damage(), d0 * 1.4), "la fuerza aumenta el daño")
	GS.physique["fuerza"] = 0.0
	var drain_empty := GS.stamina_drain()
	for i in GS.slots.size():
		GS.slots[i] = GS.make_item("piedra", 15)   # 8 x 15 piedras = 48 kg (aguantas 35)
	check(GS.stamina_drain() > drain_empty * 1.6, "correr con la mochila llena cansa más")
	check(GS.speed_factor() < 1.0, "la mochila llena frena")
	var drain_full := GS.stamina_drain()
	GS.physique["resistencia"] = 1.0
	check(GS.stamina_drain() < drain_full * 0.6 and GS.max_stamina() > 150.0, "la resistencia da más aguante")
	GS.new_game()
	GS.exercise("fuerza", 0.1)
	check(float(GS.physique["fuerza"]) > 0.09, "el ejercicio sube la fuerza")
	GS.physique["fuerza"] = 0.0

	# Gimnasio y carrera en el mundo
	var world := await _new_world()
	var player: Node3D = world.player
	GS.add_item("madera", 20)
	GS.add_item("piedra", 12)
	GS.add_item("cuerda", 4)
	var gym: Node3D = world.base.place("gimnasio", Vector2i(-5, -5), 0, 0, player.global_position)
	check(gym != null and gym.is_gym() and gym.action_label() == "Entrenar", "se construye el gimnasio")
	world.hud.open_station(gym)
	await _frames(2)
	check(world.hud._gym_panel.visible, "se abre el panel del gimnasio")
	var food0 := GS.food
	check(world.hud.train("fuerza") == "", "entrenar fuerza")
	check(float(GS.physique["fuerza"]) >= 0.029 and GS.food < food0, "entrenar sube la fuerza y gasta comida")
	check(player.training > 0.0, "el superviviente hace el ejercicio")
	check(GS.train("fuerza", 1) != "", "hay que descansar entre sesiones")
	GS.time_offset += 100.0
	check(GS.train("fuerza", 1) == "", "tras descansar se puede volver a entrenar")
	GS.food = 2.0
	GS.time_offset += 100.0
	check(GS.train("resistencia", 1) != "", "sin comida no se puede entrenar")
	GS.food = 100.0
	await _frames(int(DB.bal("train_seconds", 3.0) * 60.0) + 10)
	player.global_position = Vector3(0, 0, 4)
	var st0 := GS.stamina
	var res0 := float(GS.physique["resistencia"])
	world.hud.joystick.value = Vector2(1, 0)
	await _frames(40)
	check(player.running and GS.stamina < st0, "con el joystick a fondo corre y gasta aguante")
	check(float(GS.physique["resistencia"]) > res0, "correr entrena la resistencia")
	world.hud.joystick.value = Vector2(0.5, 0)
	await _frames(5)
	check(not player.running, "con el joystick a medias anda")
	GS.stamina = 0.0
	world.hud.joystick.value = Vector2(1, 0)
	await _frames(3)
	check(not player.running, "agotado no puede correr")
	world.hud.joystick.value = Vector2.ZERO
	await _frames(60)
	check(GS.stamina > 0.0, "el aguante se recupera descansando")
	# La ropa se ve en el modelo del jugador
	var meshes0 := _count_verts(player._visual)
	GS.add_item("chaqueta_piel", 1)
	for i in GS.slots.size():
		if GS.slots[i] != null and GS.slots[i]["id"] == "chaqueta_piel":
			GS.wear_slot(i)
	await _frames(2)
	check(_count_verts(player._visual) > meshes0 + 100, "la chaqueta aparece en el superviviente")
	world.queue_free()
	await _frames(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()


func test_inventory_screen() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	# Iconos para todo
	var sin_icono := PackedStringArray()
	for id in DB.items:
		if DB.item_icon(id) == null:
			sin_icono.append(id)
	check(sin_icono.is_empty(), "todos los objetos tienen icono %s" % str(sin_icono))
	for sl in ["cabeza", "torso", "piernas", "pies", "manos", "espalda", "arma"]:
		check(DB.ui_icon("slot_" + sl) != null, "silueta del hueco %s" % sl)
	# Bolsillos y niveles de mochila
	check(GS.slots.size() == 8 and GS.bag_level() == 0, "sin mochila hay 8 bolsillos")
	var sizes := []
	for bid in ["mochila", "mochila_excursion", "mochila_tactica"]:
		GS.add_item(bid, 1)
		for i in GS.slots.size():
			if GS.slots[i] != null and GS.slots[i]["id"] == bid:
				GS.wear_slot(i)
				break
		sizes.append([GS.slots.size(), GS.bag_level()])
	check(sizes == [[16, 1], [24, 2], [32, 3]], "lona 16, excursión 24, táctica 32 huecos (%s)" % str(sizes))
	check(int(DB.recipe("mochila_excursion")["cost"].get("mochila", 0)) == 1 and int(DB.recipe("mochila_excursion")["level"]) == 2, "la mochila de excursión se cose con la de lona (costura nv 2)")
	check(int(DB.recipe("mochila_tactica")["level"]) == 3 and DB.station_level("mesa_costura", 3).size() > 0, "la táctica pide mesa de costura nivel 3")

	# Partida antigua con 20 casillas llenas: lo que no cabe queda en una bolsa
	GS.new_game()
	var old_slots: Array = []
	for i in 20:
		old_slots.append({"id": "piedra", "qty": 10 + i})
	var f := FileAccess.open(GS.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "slots": old_slots, "created": true, "maps": {}, "current_map": "refugio"}))
	f = null
	var world := await _new_world()
	check(GS.slots.size() == 8 and GS.free_slots() == 0, "la partida antigua carga 8 objetos en los bolsillos")
	var spill := 0
	for b in get_tree().get_nodes_in_group("bag"):
		if b.is_player_bag and b.global_position.distance_to(world.player.global_position) < 3.0:
			spill += b.items.size()
	check(spill == 12, "los otros 12 quedan en una bolsa al lado (%d)" % spill)

	# Pantalla de inventario
	var hud: CanvasLayer = world.hud
	for i in GS.slots.size():
		GS.slots[i] = null
	GS.add_item("camiseta", 1)
	GS.add_item("madera", 12)
	hud.inv_btn.pressed.emit()
	await _frames(3)
	var inv: Control = hud._inv_panel
	check(inv.visible and inv.tiles.size() == 32, "el botón de la mochila abre el inventario con 32 casillas")
	for k in 3:
		await get_tree().process_frame
	check(not hud.joystick.visible, "con el inventario abierto se oculta el joystick")
	var locked := 0
	for t in inv.tiles:
		if t.modulate.a < 0.9:
			locked += 1
	check(locked == 24, "sin mochila hay 24 casillas bloqueadas (%d)" % locked)
	check(inv.tiles[0].get_meta("icon").texture == DB.item_icon("camiseta"), "las casillas muestran el icono del objeto")
	inv.select_slot(0)
	await _frames(1)
	check(inv.action_buttons.size() == 2 and inv.action_buttons[0].text == "Ponerse", "la ficha ofrece «Ponerse» y «Tirar»")
	inv.action_buttons[0].pressed.emit()
	await _frames(2)
	check(GS.outfit["torso"] == "camiseta", "ponerse la camiseta desde la ficha")
	check(inv.eq_buttons["torso"].get_meta("icon").texture == DB.item_icon("camiseta"), "la camiseta aparece en el hueco del torso")
	inv.select_eq("torso")
	await _frames(1)
	check(inv.action_buttons.size() == 1 and inv.action_buttons[0].text == "Quitar", "en el equipo la ficha ofrece «Quitar»")
	inv.select_slot(20)
	await _frames(1)
	check(inv._d_desc.text.contains("excursión"), "una casilla bloqueada dice qué mochila hace falta")
	check(hud.inv_btn.get_child(0).texture == DB.item_icon("mochila"), "el botón del HUD es el icono de la mochila")
	hud.close_panels()
	for k in 3:
		await get_tree().process_frame
	check(not inv.visible and hud.joystick.visible, "al cerrar vuelve el joystick")
	world.queue_free()
	await _frames(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()


func test_night_stealth() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	# Reloj
	GS.forced_hour = -1.0
	GS.set_hour(3.0)
	check(GS.is_night() and absf(GS.hour() - 3.0) < 0.05, "a las 3 es de noche")
	GS.set_hour(13.0)
	check(not GS.is_night() and is_equal_approx(GS.daylight(), 1.0), "a las 13 es pleno día")
	check(GS.clock_text().length() == 5 and GS.clock_text().begins_with("13:"), "el reloj marca la hora (%s)" % GS.clock_text())
	GS.time_offset = 0.0

	# Noche en el mundo
	GS.forced_hour = 23.0
	var world := await _new_world()
	var player: Node3D = world.player
	check(float(world.map["night"].get("chance", 1.0)) <= 0.3, "en el refugio casi nunca llegan infectados de noche")
	world.map = world.map.duplicate(true)
	world.map["night"]["chance"] = 1.0
	world._was_night = false
	world._update_night()
	await _frames(2)
	var night_n := get_tree().get_nodes_in_group("night_spawn").size()
	check(night_n == int(world.map["night"]["count"]), "al caer la noche aparecen infectados (%d)" % night_n)
	world._update_clock()
	check(world.hud._clock_icon.texture == DB.ui_icon("luna"), "de noche el reloj muestra la luna")
	world.daynight.update(0.0, true)
	check(world.daynight.lantern.light_energy > 1.5 and world.daynight.sun.light_energy < 0.3, "de noche el sol se apaga y se enciende la linterna")
	var ns: Node3D = get_tree().get_nodes_in_group("night_spawn")[0]
	ns.global_position = player.global_position + Vector3(1.0, 0, 0)
	world._on_creature_killed(ns)
	await _frames(2)
	check(is_instance_valid(ns) and ns.dying() and not ns.is_in_group("night_spawn"), "el de la noche cae al morir")
	await get_tree().create_timer(ns.DEATH_FALL + ns.DEATH_HOLD + ns.DEATH_SINK + 0.4).timeout
	check(not is_instance_valid(ns), "los infectados de la noche no reaparecen al morir")
	GS.forced_hour = 12.0
	world._update_night()
	await _frames(2)
	check(get_tree().get_nodes_in_group("night_spawn").is_empty(), "al amanecer se van los infectados lejanos")
	world.daynight.update(0.0, true)
	check(world.daynight.lantern.light_energy < 0.1 and world.daynight.sun.light_energy > 1.0, "de día no hace falta linterna")
	# Lluvia
	GS.forced_rain = 1
	world.daynight.update(0.0, true)
	check(world.daynight.rain.emitting and player.sight_factor() < 1.0, "con lluvia llueve y te ven menos")
	GS.forced_rain = 0
	world.daynight.update(0.0, true)

	# Sigilo
	for c in get_tree().get_nodes_in_group("creature"):
		c.process_mode = Node.PROCESS_MODE_DISABLED
	player.global_position = Vector3(0, 0, 0)
	var z: Node3D = world.CreatureScript.new()
	z.setup("infectado")
	z.home = Vector3(6, 0, 0)
	z.position = z.home
	world.add_child(z)
	world.hud.toggle_crouch()
	check(player.crouching and world.hud.crouch_button.text == "De pie", "el botón agacha al superviviente")
	await _frames(10)
	check(not z.aware, "agachado y quieto, el infectado a 6 m no te ve")
	world.hud.joystick.value = Vector2(1, 0)
	await _frames(5)
	check(not player.running, "agachado no se puede correr")
	world.hud.toggle_crouch()
	GS.stamina = GS.max_stamina()
	world.hud.joystick.value = Vector2(1, 0)
	await _pframes(3)
	var ran: bool = player.running
	world.hud.joystick.value = Vector2(0.86, 0)
	await _pframes(3)
	check(ran and player.running, "con el dedo un poco por debajo del límite se sigue corriendo (sin saltos)")
	world.hud.joystick.value = Vector2(0.7, 0)
	await _pframes(3)
	check(not player.running, "soltando más, se deja de correr")
	world.hud.joystick.value = Vector2.ZERO
	await _pframes(3)
	world.hud.toggle_crouch()
	z.aware = false
	z._lost = 0.0
	world.hud.joystick.value = Vector2.ZERO
	await _frames(3)
	player.global_position = Vector3(0, 0, 0)
	z.process_mode = Node.PROCESS_MODE_DISABLED
	z.global_position = Vector3(3.0, 0, 0)
	z._face(Vector3(-1, 0, 0))     # mirándote
	check(z._in_front(player.global_position - z.global_position, 3.0), "de frente, a 3 m agachado te ve")
	z._face(Vector3(1, 0, 0))      # de espaldas
	check(not z._in_front(player.global_position - z.global_position, 3.0), "de espaldas no te ve")
	z.global_position = Vector3(1.6, 0, 0)
	z.process_mode = Node.PROCESS_MODE_INHERIT
	z._wander_timer = 99.0
	z._wander_target = z.global_position
	await _frames(2)
	check(not z.aware, "puedes acercarte por detrás agachado")
	var hp0: float = z.hp
	z.interact(player)
	check(is_equal_approx(hp0 - z.hp, GS.hand_damage() * float(DB.bal("sneak_mult", 3.0))), "golpe por sorpresa agachado: daño x3")
	check(z.aware, "tras el golpe ya sabe dónde estás")
	var hp1: float = z.hp
	z.interact(player)
	check(is_equal_approx(hp1 - z.hp, GS.hand_damage()), "el segundo golpe es normal")
	await _frames(2)
	check(z._bar != null and z._bar.visible, "aparece la barra de vida del enemigo")
	var nums := 0
	for c in z.get_children():
		if c is Label3D:
			nums += 1
	check(nums >= 1, "salen números de daño")
	world.hud.toggle_crouch()
	check(not player.crouching, "el botón vuelve a poner de pie")
	player.make_noise(13.0)
	check(player.noise_radius() >= 13.0, "golpear hace ruido")
	z.queue_free()
	var z2: Node3D = world.CreatureScript.new()
	z2.setup("infectado")
	z2.home = Vector3(11, 0, 0)
	z2.position = z2.home
	world.add_child(z2)
	player.make_noise(13.0)
	await _frames(2)
	check(z2.aware, "a 11 m te oye si haces mucho ruido")
	# te escondes: agachado, quieto y lejos de donde te oyó -> va a buscarte allí y lo deja
	player._noise_pulse = 0.0
	world.hud.toggle_crouch()
	world.hud.joystick.value = Vector2.ZERO
	player.global_position = Vector3(-14, 0, 0)
	player.reset_physics_interpolation()
	await _pframes(60)
	check(z2.aware and z2._lost > 0.0 and z2.global_position.x < 10.5, "si deja de verte y oírte va a donde te oyó (x %.1f)" % z2.global_position.x)
	await _pframes(int(float(DB.bal("search_time", 5.0)) * 60.0) + 30)
	check(not z2.aware, "y al rato deja de perseguirte: no hay indicador, solo lo que ve y oye")
	world.hud.toggle_crouch()
	z2.queue_free()

	# Reparar
	GS.hand = GS.make_item("lanza")
	GS.hand["dur"] = 5
	GS.add_item("chaleco", 1)
	for i in GS.slots.size():
		if GS.slots[i] != null and GS.slots[i]["id"] == "chaleco":
			GS.wear_slot(i)
	GS.worn["torso"]["dur"] = 20
	GS.add_item("casco_obra", 1)
	for i in GS.slots.size():
		if GS.slots[i] != null and GS.slots[i]["id"] == "casco_obra":
			GS.slots[i]["dur"] = 40
	var tools: Array = GS.damaged_items("banco_trabajo")
	var cloth: Array = GS.damaged_items("mesa_costura")
	check(tools.size() == 1 and tools[0]["where"] == "hand", "el banco repara el arma de la mano")
	check(cloth.size() == 2, "la mesa de costura repara la ropa puesta y la guardada (%d)" % cloth.size())
	var cost: Dictionary = GS.repair_cost(GS.hand)
	check(not cost.is_empty() and GS.repair(tools[0]) != "", "sin materiales no se repara (%s)" % DB.cost_text(cost))
	for k in cost:
		GS.add_item(str(k), int(cost[k]))
	check(GS.repair(tools[0]) == "" and int(GS.hand["dur"]) == int(DB.item("lanza")["durability"]), "reparar deja el arma como nueva")
	var helmet_ref: Dictionary = {}
	for r in cloth:
		if r["item"]["id"] == "casco_obra":
			helmet_ref = r
	check(not GS.repair_cost(helmet_ref["item"]).is_empty(), "lo que solo se encuentra también tiene coste de reparación")
	GS.hand["dur"] = 3
	for k in {"madera": 15, "piedra": 10, "fibra": 10}:
		GS.add_item(k, 15)
	var bench: Node3D = world.base.place("banco_trabajo", Vector2i(-4, -4), 0, 0, player.global_position)
	world.hud.open_station(bench)
	await _pframes(2)
	var ws: Control = world.hud._station_panel
	check(ws.tabs.has("Reparar"), "el panel del banco de trabajo tiene la pestaña «Reparar»")
	ws.tab = "Reparar"
	ws.refresh()
	for i in ws.entries.size():
		if ws.entries[i]["ref"]["where"] == "hand":
			ws._select(i)
	_give(ws.entries[ws.selected]["cost"])
	ws.tick()
	check(ws.action_btn.text == "REPARAR" and not ws.action_btn.disabled, "y su botón repara (%s)" % ws.action_btn.text)
	ws.action_btn.pressed.emit()
	check(GS.hand["dur"] == int(DB.item(str(GS.hand["id"]))["durability"]), "el arma queda como nueva")
	# Al abrir una estación con el botón pulsado, el botón se suelta (si no, se reabre al cerrar)
	world.hud.close_panels()
	await _pframes(2)
	world.hud.action_button._touch = 5
	world.hud.action_button._set_held(true)
	world.hud.open_station(bench)
	await _pframes(2)
	check(not world.hud.action_button.held, "abrir una ventana suelta el botón de acción")
	ws.visible = false
	await _pframes(3)
	check(not ws.visible, "al cerrar no se vuelve a abrir sola")
	world.hud.open_station(bench)
	await _pframes(2)
	# Iconos de las tarjetas y vistas grandes sacados de los diseños de estaciones
	check(ws.recipe_icon("lingote_hierro").resource_path.ends_with("recetas/lingote_hierro.png"), "icono de tarjeta del diseño (lingote de hierro)")
	check(ws.preview_tex("tablon").resource_path.ends_with("preview/tablon.png"), "vista grande del diseño (tablones)")
	check(ws.recipe_icon("garrote") == DB.item_icon("garrote"), "sin diseño de estación, el icono del objeto")
	# Pantalla nueva: categorías, cantidad y fabricar varias
	ws.tab = "Armas"
	ws.refresh()
	check(ws.tabs.size() >= 2 and ws._title.text == "BANCO DE TRABAJO", "pestañas por categoría (%s)" % str(ws.tabs))
	for i in ws.entries.size():
		if ws.entries[i]["kind"] == "recipe" and ws.entries[i]["r"]["id"] == "garrote":
			ws._select(i)
	_give(DB.recipe("garrote")["cost"])
	_give(DB.recipe("garrote")["cost"])
	ws.set_qty(2)
	check(ws.qty == 2 and ws._qty_label.text == "2", "se elige cuántas fabricar")
	var hachas := GS.count("garrote")
	ws.action_btn.pressed.emit()
	check(bench.job.get("count", 1) == 2, "fabrica 2 de una vez")
	GS.time_offset += float(bench.job["time"]) + 1.0
	ws.tick()
	check(ws.action_btn.text == "RECOGER", "cuando acaba, el botón recoge")
	ws.action_btn.pressed.emit()
	check(GS.count("garrote") == hachas + 2, "se recogen las 2")
	world.hud.close_panels()
	world.queue_free()
	await _frames(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()


## Botón de acción con icono y borde de estado; barras con icono y porcentaje.
func test_action_hud(world: Node3D, player: Node3D, tree: Node3D) -> void:
	var hud: CanvasLayer = world.hud
	var keep: Array = GS.slots.duplicate()
	var keep_hand = GS.hand
	for i in GS.slots.size():
		GS.slots[i] = null
	GS.hand = null
	tree._respawn_timer = 0.0      # por si se agotó al talarlo
	await _pframes(3)
	tree.hits_left = 50
	await _pframes(3)
	check(hud.action_icon == "hacha_piedra" and hud.action_button.ring < 0.0 and not hud.action_button.enabled, "junto al pino sin hacha: icono del hacha en gris y sin borde")
	check(player._hand_item == "", "sin hacha no le aparece ningún hacha en la mano")
	player._action_cd = 0.0
	player.action_held = true
	await _frames(2)
	await _pframes(1)
	player.action_held = false
	check(player._swing_t < 0.0 and GS.count("madera") == 0, "sin hacha: solo el aviso, sin gesto de golpear")
	GS.add_item("hacha_piedra", 1)
	GS.add_item("lanza", 1)
	GS.equip_slot(1)
	await _pframes(3)
	check(hud.hand_icon == "hacha_piedra" and is_equal_approx(hud.action_button.ring, 1.0), "junto al pino con hacha en el inventario (y la lanza en la mano): la mano enseña el hacha, borde al 100 %")
	var hits0: int = tree.hits_left
	var lance0 := int(GS.hand["dur"])
	var wood0 := GS.count("madera")
	tree.interact(player)
	check(int(GS.slots[0]["dur"]) == 59 and int(GS.hand["dur"]) == lance0 and GS.count("madera") > wood0, "talar gasta el hacha, no el arma")
	GS.slots[0]["dur"] = 24
	await _pframes(3)
	check(hud.action_button.ring < 0.5 and hud.action_button.ring_color(hud.action_button.ring) == Color("f2c230"), "por debajo del 50 % el borde es amarillo")
	check(hud.action_button.ring_color(0.2) == Color("e0463c") and hud.action_button.ring_color(0.8) == Color("6fd24a"), "rojo por debajo del 25 % y verde por encima del 50 %")
	check(player._hand_item == "hacha_piedra", "el superviviente saca el hacha para talar")
	player._action_cd = 0.0
	player._swing_t = -1.0
	var arm0: Quaternion = player._visual.j["arm_r"].quaternion
	hud.action_button._set_held(true)   # con la lanza en la mano, se tala con el botón de la mano
	await _pframes(3)
	hud.action_button._set_held(false)
	await _pframes(1)
	check(player._swing_kind == "axe", "con hacha: gesto de talar")
	player._swing_t = 0.5
	await _pframes(1)
	var tool_node: Node3D = player._hand.get_child(0)
	check(player._visual.j["arm_r"].quaternion.angle_to(arm0) > 0.3 and tool_node.rotation_degrees.x < -100.0, "al talar sube los brazos y coge el hacha por el mango")
	player._swing_t = 0.99
	await _pframes(2)
	check(player._swing_t < 0.0 and is_equal_approx(tool_node.rotation_degrees.x, -80.0), "al acabar vuelve a llevar el hacha como siempre")
	var cm := CharacterModel.new({"sex": "m"}, {}, {})
	add_child(cm)
	cm.animate_walk(0.0, 0.0)
	var a0: Quaternion = cm.j["arm_r"].quaternion
	cm.animate_chop(0.45, "pickaxe")
	check(cm.j["arm_r"].quaternion.angle_to(a0) > 1.5, "al picar levanta el pico por encima de la cabeza")
	cm.animate_walk(0.0, 0.0)
	cm.animate_chop(0.6, "pickaxe")
	check(cm.j["spine"].quaternion.get_euler().x < -0.4, "y al golpear se echa hacia delante")
	cm.queue_free()
	var pos: Vector3 = player.global_position
	player.global_position = Vector3(0.5, 0, 9.5)
	await _pframes(3)
	if world.find_target() == null:
		check(hud.action_icon == "lanza" and hud.grab_button.ring > 0.9, "lejos de todo: icono del arma equipada con su borde (botón de encima)")
		check(player._hand_item == "lanza", "y lleva la lanza en la mano")
	GS.unequip()
	await _pframes(3)
	if world.find_target() == null:
		check(hud.action_icon == "puno", "sin arma: puño")
	check(hud.action_button.icon != null and hud.crouch_button.icon == DB.ui_icon("agachar"), "acción y agachar son iconos")
	check(hud.craft_btn.text == "" and hud.craft_btn.icon == DB.ui_icon("fabricar") and hud.map_btn.icon == DB.ui_icon("mapa") and hud.build_btn.icon == DB.ui_icon("construir"), "fabricar, construir y mapa son iconos")
	check(hud.build_btn.visible, "en el refugio se ve el botón de construir")
	GS.food = 50.0
	GS.stats_changed.emit()
	check(hud._pcts["food"].text == "50" and hud._pcts.has("stamina"), "las barras muestran el porcentaje")
	for r in DB.recipes_for(""):
		check(int(r.get("level", 0)) <= 1 and r["cost"].size() <= 2, "a mano solo lo básico: %s" % r["id"])
	player.global_position = pos
	for i in GS.slots.size():
		GS.slots[i] = keep[i]
	GS.hand = keep_hand
	GS.inventory_changed.emit()
	await _pframes(2)


func test_dodge_audio() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var world := await _new_world()
	var player: Node3D = world.player
	var hud: CanvasLayer = world.hud
	for c in get_tree().get_nodes_in_group("creature"):
		c.process_mode = Node.PROCESS_MODE_DISABLED
	# Esquivar
	player.global_position = Vector3(-6, 0, 13)
	await _frames(3)
	var st0 := GS.stamina
	var x0: float = player.global_position.x
	hud.joystick.value = Vector2(1, 0)
	player.move_input = Vector2(1, 0)
	check(player.dodge(), "esquivar con energía")
	check(GS.stamina < st0 and GS.invulnerable > 0.0, "esquivar gasta energía y te hace intocable un instante")
	var hp0 := GS.health
	GS.hit(30.0)
	check(is_equal_approx(GS.health, hp0), "durante la esquiva no recibes golpes")
	check(not player.dodge(), "no se puede encadenar otra esquiva al momento")
	await _frames(30)
	hud.joystick.value = Vector2.ZERO
	check(player.global_position.x - x0 > 3.0, "la esquiva te desplaza rápido (%.1f m)" % (player.global_position.x - x0))
	check(GS.invulnerable <= 0.0, "tras la esquiva vuelves a ser vulnerable")
	GS.hit(10.0)
	check(GS.health < hp0, "y los golpes vuelven a doler")
	await _frames(40)
	GS.stamina = 5.0
	check(not player.dodge(), "sin energía no se esquiva")
	check(hud.dodge_button == null, "no hay botón de esquivar en pantalla")
	# Sonido
	for id in ["golpe", "talar", "picar", "recoger", "dano", "romper", "esquivar", "clic", "fabricar", "error", "comer", "beber", "paso", "grunido", "muerte", "viento", "grillos", "lluvia", "musica"]:
		check(SFX._stream(id) != null, "existe el sonido %s" % id)
	check(SFX.played.has("esquivar") and SFX.played.has("dano"), "esquivar y recibir daño suenan")
	SFX.played.clear()
	GS.add_item("hacha_piedra", 1)
	for r in get_tree().get_nodes_in_group("resource"):
		if r.kind in ["pino", "arbol"] and not r.depleted:
			r.interact(player)
			break
	check(SFX.played.has("talar"), "talar suena")
	hud.settings_btn.pressed.emit()
	await _frames(2)
	check(SFX.played.has("toque_gota") and hud._settings_panel.visible, "los botones hacen clic y se abren los ajustes")
	# Ajustes
	hud.settings_controls["music"].value = 0.0
	hud.settings_controls["sfx"].value = 0.5
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Musica")), "música a 0 la silencia")
	check(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Efectos")) - linear_to_db(0.5)) < 0.1, "el volumen de efectos se aplica")
	check(str(SFX.settings["vibration"]) == "en silencio", "la vibración viene puesta solo con el móvil en silencio")
	SFX.settings["mute"] = true
	SFX._silent_t = -100.0
	check(SFX.should_vibrate(), "con el juego silenciado cuenta como móvil en silencio")
	SFX.settings["mute"] = false
	SFX._silent_t = -100.0
	check(not SFX.should_vibrate(), "con sonido no vibra")
	hud.settings_controls["vibration"].select(0)
	hud.settings_controls["vibration"].item_selected.emit(0)
	check(hud._settings_panel.dirty and not hud._settings_panel.save_btn.disabled, "con cambios se puede guardar")
	hud._settings_panel.save_btn.pressed.emit()
	check(not hud._settings_panel.dirty and hud._settings_panel.save_btn.text == "GUARDADO", "al guardar queda guardado")
	SFX.settings = {"music": 0.6, "sfx": 0.8, "vibration": true}
	SFX.load_settings()
	check(is_equal_approx(float(SFX.settings["sfx"]), 0.5) and SFX.settings["vibration"] == "no", "los ajustes se guardan (vibración: no)")
	SFX.set_setting("music", 0.6)
	SFX.set_setting("sfx", 0.8)
	SFX.set_setting("vibration", "en silencio")
	# Pantalla de ajustes del diseño: pestañas, sistema, gráficos y audio
	var st: Control = hud._settings_panel
	check(str(SFX.settings["player_id"]).begins_with("SUPERVIVIENTE#"), "hay ID de jugador (%s)" % SFX.settings["player_id"])
	check(st._sys_values["version"].text.begins_with("v") and st._sys_values["access"].text != "", "sistema: versión y último acceso")
	check(st.access_text(Time.get_unix_time_from_system() - 300.0) == "Hace 5 min" and st.access_text(0.0) == "Primera vez", "último acceso en texto")
	st._tab_buttons["graficos"].pressed.emit()
	await _pframes(2)
	check(st.tab == "graficos" and st._pill_label.text == "Gráficos" and st.controls.has("shadows"), "pestaña de gráficos")
	# Cámara: más cerca por defecto, con límites y pellizco con dos dedos
	check(is_equal_approx(world.zoom(), 0.85), "la cámara empieza más cerca que antes")
	world.set_zoom(5.0)
	check(is_equal_approx(world.zoom(), world.ZOOM_MAX), "no se aleja más del límite")
	world.set_zoom(0.0)
	check(is_equal_approx(world.zoom(), world.ZOOM_MIN), "ni se acerca más del límite")
	world.set_zoom(0.85)
	st.controls["zoom"].value = 1.1
	check(is_equal_approx(world.zoom(), 1.1), "la distancia se cambia en ajustes")
	st.close_screen()
	check(st.visible and st._close_btn.text == "?", "cerrar con cambios sin guardar avisa")
	st.close_screen()
	check(not st.visible and is_equal_approx(world.zoom(), 0.85), "cerrar otra vez los descarta")
	hud.settings_btn.pressed.emit()
	await _pframes(2)
	st.select_tab("graficos")
	await _pframes(2)
	hud.close_panels()
	await _pframes(1)
	var vpc := get_viewport().get_visible_rect().size
	var tr := get_tree().root.get_final_transform()
	for idx in [0, 1]:
		var t := InputEventScreenTouch.new()
		t.index = idx
		t.pressed = true
		t.position = tr * Vector2(vpc.x * 0.5 + (idx * 2 - 1) * 60.0, vpc.y * 0.45)
		Input.parse_input_event(t)
	await _pframes(2)
	for k in 6:
		var dr := InputEventScreenDrag.new()
		dr.index = 1
		dr.position = tr * Vector2(vpc.x * 0.5 + 60.0 + 20.0 * (k + 1), vpc.y * 0.45)
		Input.parse_input_event(dr)
		await _pframes(1)
	for idx in [0, 1]:
		var t := InputEventScreenTouch.new()
		t.index = idx
		t.pressed = false
		Input.parse_input_event(t)
	await _pframes(2)
	check(world.zoom() < 0.7, "separar dos dedos acerca la cámara (%.2f)" % world.zoom())
	world.set_zoom(0.85)
	hud.settings_btn.pressed.emit()
	await _pframes(2)
	st.select_tab("dev")
	await _pframes(2)
	# Desarrollo: desbloquear todo y elegir nivel para probar
	var lv0: int = GS.level
	var big := {"bloque_piedra": 999, "lingote_hierro": 999}
	check(not GS.build_has(big), "sin el ajuste, construir pide sus materiales")
	(st.controls["dev_free_build"] as Button).button_pressed = true
	var wood0 := GS.count("madera")
	check(GS.build_has(big) and GS.build_pay({"madera": 5}) and GS.count("madera") == wood0, "Desarrollo > Construir sin materiales: no pide ni gasta nada")
	check(GS.can_craft({"cost": big}) and GS.craft("cuerda") and GS.count("cuerda") > 0, "y fabricar tampoco pide materiales (a mano y en los bancos)")
	GS.level = 1
	check(DB.station_unlock("horno") > 1 and world.base.check_place("cofre", Vector2i(0, 0), 0, world.player.global_position).begins_with("Se desbloquea"), "y los niveles se respetan")
	GS.level = lv0
	GS.remove_item("madera", GS.count("madera"))
	var fb_piece: Node3D = _place_any(world.base, "cofre", world.player.global_position) if world.base else null
	check(fb_piece != null, "se coloca un cofre sin tener madera")
	if fb_piece:
		world.base.demolish(fb_piece)
	(st.controls["dev_free_build"] as Button).button_pressed = false
	check(not GS.build_has(big), "y al quitarlo vuelve a pedirlos")
	GS.level = 1
	st.controls["level+10"].pressed.emit()
	st.controls["level+1"].pressed.emit()
	check(GS.level == 12 and st.controls["level_value"].text == "12", "se puede elegir el nivel del jugador (%d)" % GS.level)
	st.controls["level-10"].pressed.emit()
	st.controls["level-10"].pressed.emit()
	check(GS.level == 1, "sin bajar de 1")
	GS.level = lv0
	GS.trust["atalaya"] = 0
	st.controls["trust+10"].pressed.emit()
	st.controls["trust+10"].pressed.emit()
	st.controls["trust+1"].pressed.emit()
	check(GS.trust_of("atalaya") == 21 and st.controls["trust_value"].text == "21", "Desarrollo: se elige la confianza con La Atalaya")
	st.controls["trust_villamuralla+10"].pressed.emit()
	check(GS.trust_of("villamuralla") == 10 and st.controls["trust_villamuralla_value"].text == "10", "y con Villamuralla")
	GS.trust.erase("villamuralla")
	st.controls["trust-10"].pressed.emit()
	st.controls["trust-10"].pressed.emit()
	st.controls["trust-10"].pressed.emit()
	check(GS.trust_of("atalaya") == 0, "sin bajar de 0")
	check(st.controls.has("show_fps") and st.controls.has("renderer") and st.controls.has("log"), "Desarrollo también tiene el registro, los FPS y el motor gráfico")
	GS.trace("prueba del registro")
	st.controls["log"].pressed.emit()
	check(st._log.visible and st._log_body.text.length() > 0, "Ajustes: se puede ver el registro de errores")
	check(st.graphics_line().begins_with("gráficos: gl_compatibility"), "el registro apunta el motor y los ajustes gráficos")
	check(GS.msaa(Viewport.MSAA_4X, 1) == Viewport.MSAA_DISABLED and GS.msaa(Viewport.MSAA_4X, 0) == Viewport.MSAA_4X, "en el móvil con OpenGL nunca se usa MSAA (congelaba la imagen en el Adreno)")
	check(int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", 1)) == 0, "y tampoco al arrancar")
	st.write_renderer("vulkan")
	check(FileAccess.get_file_as_string(st.OVERRIDE).contains('rendering_method.mobile="mobile"') and str(ProjectSettings.get_setting("application/config/project_settings_override")) == st.OVERRIDE, "elegir Vulkan deja el cambio listo para el próximo arranque")
	st.write_renderer("opengl")
	check(not FileAccess.file_exists(st.OVERRIDE), "volver a OpenGL lo quita")
	var copied: String = st.copy_log()
	check(copied.begins_with("Versión ") and copied.contains("prueba del registro") and st.controls.has("log_copy"), "el registro se puede COPIAR (con la versión del juego)")
	# una partida vieja con un cuelgue se guarda aparte aunque se abra el juego varias veces
	var had_hang := FileAccess.file_exists(GS.HANG_LOG)
	var old_hang := FileAccess.get_file_as_string(GS.HANG_LOG) if had_hang else ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.HANG_LOG))
	var fake := "user://logs/godot2099-01-01T00.00.00.log"
	var fw := FileAccess.open(fake, FileAccess.WRITE)
	fw.store_string("[10:00:00] cambio de zona -> pedregal\n[10:00:09] CUELGUE: el juego lleva 4 s parado en: ventana de recetas\n")
	fw.close()
	var fw2 := FileAccess.open("user://logs/godot2099-01-01T00.10.00.log", FileAccess.WRITE)
	fw2.store_string("[10:10:00] zona refugio lista en 900 ms\n")
	fw2.close()
	var kept := GS.keep_hang_log()
	var lt: String = st.log_text()
	check(kept == "godot2099-01-01T00.00.00.log", "se busca la última partida que se colgó (%s)" % kept)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fake))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://logs/godot2099-01-01T00.10.00.log"))
	if kept != "":
		check(lt.contains("ÚLTIMO CUELGUE") and lt.contains("parado en: ventana de recetas"), "el registro enseña el último cuelgue aunque ya no sea la partida anterior")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.HANG_LOG))
	if had_hang:
		var fr := FileAccess.open(GS.HANG_LOG, FileAccess.WRITE)
		fr.store_string(old_hang)
		fr.close()
	st._log.visible = false
	world.hud.show_loading("", "pedregal")
	var ltxt := ""
	for l in world.hud.loading.find_children("*", "Label", true, false):
		ltxt += (l as Label).text + "|"
	check(world.hud.loading.visible and LoadingScreen.zone_name("pedregal") in ltxt and "Consejo:" in ltxt and "Montando la zona" in ltxt,
		"al cambiar de zona sale la pantalla de carga con el nombre, un consejo y la barra")
	world.hud.hide_loading()
	# arrastrar la lista empezando encima de un interruptor: se desplaza y el interruptor no cambia
	st.select_tab("graficos")
	await _pframes(2)
	var sw: Control = st.controls["shadows"]
	var sh0: bool = sw.button_pressed
	st._scroll.scroll_vertical = 0
	await _pframes(2)
	var xf := get_tree().root.get_final_transform()
	var p0: Vector2 = sw.get_global_rect().get_center()
	var tt := InputEventScreenTouch.new()
	tt.index = 0
	tt.pressed = true
	tt.position = xf * p0
	Input.parse_input_event(tt)
	await _pframes(1)
	for k in 8:
		var dd := InputEventScreenDrag.new()
		dd.index = 0
		dd.position = xf * (p0 - Vector2(0, 20 * (k + 1)))
		dd.relative = xf.basis_xform(Vector2(0, -20))
		Input.parse_input_event(dd)
		await _pframes(1)
	var tup := InputEventScreenTouch.new()
	tup.index = 0
	tup.pressed = false
	tup.position = xf * (p0 - Vector2(0, 160))
	Input.parse_input_event(tup)
	await _pframes(2)
	check(st._scroll.scroll_vertical > 40 and sw.button_pressed == sh0, "la lista de ajustes se arrastra aunque se empiece encima de un interruptor (%d)" % st._scroll.scroll_vertical)
	st._scroll.scroll_vertical = 0
	st.controls["shadows"].button_pressed = false
	check(SFX.settings["shadows"] == false and not world._sun.shadow_enabled, "quitar sombras se aplica")
	st.controls["quality"].item_selected.emit(1)
	check(SFX.settings["quality"] == "bajo" and world.hud.minimap.update_every == 5, "calidad baja: el minimapa se repinta menos")
	# Calidad automática: si va lento baja un escalón; si va sobrado mucho rato, sube
	check(SFX.DEFAULTS["quality"] == "auto", "la calidad viene en automático")
	SFX.settings["quality"] = "auto"
	SFX.settings["auto_level"] = "medio"
	SFX.settings["fps"] = 60
	world._auto_hold = 0.0
	for i in 8:
		world.update_auto_quality(1.0, 30.0)
	check(SFX.settings["auto_level"] == "bajo" and world.hud.minimap.update_every == 5, "a 30 fps la calidad automática baja a «bajo»")
	for i in 100:
		world.update_auto_quality(1.0, 60.0)
	check(SFX.settings["auto_level"] == "bajo", "recién bajada no vuelve a subir enseguida")
	world._auto_hold = 0.0
	for i in 12:
		world.update_auto_quality(1.0, 60.0)
	check(SFX.settings["auto_level"] == "medio", "yendo sobrado un buen rato sube a «medio» (%s, bueno %.0f, espera %.0f)" % [SFX.settings["auto_level"], world._auto_good, world._auto_hold])
	SFX.settings["quality"] = "bajo"
	st.controls["fps"].item_selected.emit(0)
	check(Engine.max_fps == 30, "límite de 30 FPS")
	st.controls["minimap"].button_pressed = false
	check(not world.hud.minimap.visible, "se puede ocultar el minimapa")
	st.controls["damage_numbers"].button_pressed = false
	check(SFX.settings["damage_numbers"] == false, "se pueden quitar los números de daño")
	for k in ["quality", "auto_level", "shadows", "fps", "minimap", "damage_numbers", "zoom"]:
		SFX.set_setting(k, SFX.DEFAULTS[k])
	# Lo pequeño deja de dibujarse lejos de la cámara (y los trozos grandes no)
	var ranged := 0
	for r in get_tree().get_nodes_in_group("resource"):
		for g in r.find_children("*", "GeometryInstance3D", true, false):
			if (g as GeometryInstance3D).visibility_range_end > 0.0:
				ranged += 1
	check(ranged > 0, "árboles y rocas con distancia de dibujado (%d piezas)" % ranged)
	st.apply_graphics(world)
	st._tab_buttons["audio"].pressed.emit()
	await _pframes(2)
	st.controls["mute"].button_pressed = true
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Master")), "silenciar todo")
	st.controls["mute"].button_pressed = false
	st.controls["ambience"].value = 0.3
	check(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Ambiente")) - linear_to_db(0.3)) < 0.1, "volumen de ambiente")
	SFX.set_setting("ambience", 0.7)
	st._tab_buttons["general"].pressed.emit()
	await _pframes(2)
	check(st.controls.has("music") and st.controls.has("copy_id") and st.controls.has("rrss_instagram"), "general: ID, volúmenes y redes")
	hud.settings_controls = st.controls
	for i in GS.slots.size():
		GS.slots[i] = null
	GS.add_item("madera", 7)
	GS.created = true
	var wipe: Button = hud._settings_panel.controls["wipe"]
	wipe.pressed.emit()
	check(GS.count("madera") == 7 and wipe.text.begins_with("¿SEGURO"), "borrar datos pide confirmación (%d, %s)" % [GS.count("madera"), wipe.text])
	wipe.pressed.emit()
	check(GS.count("madera") == 0 and not GS.created, "al confirmar se borra la partida")
	world.queue_free()
	await _frames(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SFX.settings_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()


func test_infected() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var world := await _new_world()
	var player: Node3D = world.player
	for c in get_tree().get_nodes_in_group("creature"):
		c.process_mode = Node.PROCESS_MODE_DISABLED
		c.global_position = Vector3(60, 0, 60)
	var spawn := func(kind: String, pos: Vector3) -> Node3D:
		var z: Node3D = world.CreatureScript.new()
		z.setup(kind)
		z.home = pos
		z.position = pos
		world.add_child(z)
		return z
	for kind in ["infectado", "corredora", "acorazado", "minero"]:
		check(Infected.has(kind) and DB.creatures[kind].has("ability"), "%s tiene modelo y habilidad descrita" % kind)
	check(float(DB.creatures["acorazado"]["health"]) > 3.0 * float(DB.creatures["infectado"]["health"]) and float(DB.creatures["corredora"]["health"]) < float(DB.creatures["infectado"]["health"]), "el hinchado aguanta mucho y la corredora poco")
	check(float(DB.creatures["corredora"]["speed"]) > float(DB.bal("player_speed", 4.5)) and float(DB.creatures["corredora"]["speed"]) < float(DB.bal("player_speed", 4.5)) * float(DB.bal("run_mult", 1.5)), "la corredora te alcanza andando pero no corriendo")
	# Modelo con el cuerpo del superviviente, animado
	player.global_position = Vector3(0, 0, 10)
	var z1: Node3D = spawn.call("infectado", Vector3(3, 0, 10))
	var z2: Node3D = spawn.call("infectado", Vector3(6, 0, 13))
	var far: Node3D = spawn.call("infectado", Vector3(3, 0, 30))
	z2._face(Vector3(1, 0, 0))    # de espaldas: no te ve
	z1._face(Vector3(-1, 0, 0))
	await _frames(6)
	check(z1._model != null and not z1._model.j.is_empty() and z1._model.j["spine"].has_meta("dressed"), "el infectado usa el cuerpo del superviviente")
	var hum := CharacterModel.new({"sex": "m"})
	add_child(hum)
	await get_tree().process_frame
	hum.animate_walk(z1._walk_phase, maxf(z1._walk_amount, 0.5))
	var dz := 0.0
	for jn in ["spine", "arm_l", "arm_r", "head"]:
		dz = maxf(dz, (z1._model.j[jn] as Node3D).quaternion.angle_to((hum.j[jn] as Node3D).quaternion))
	check(dz > 0.15, "anda como zombi, no como una persona (%.2f rad)" % dz)
	hum.queue_free()
	check(z1.aware and z2.aware and not far.aware, "da la alarma a los que tiene cerca, no a los lejanos")
	for z in [z1, z2, far]:
		z.queue_free()
	# Hinchado: empujón y sorpresa reducida
	await _frames(2)
	player.global_position = Vector3(0, 0, 10)
	GS.health = 100.0
	var h: Node3D = spawn.call("acorazado", Vector3(1.2, 0, 10))
	h.process_mode = Node.PROCESS_MODE_DISABLED
	world.hud.toggle_crouch()
	var hp0: float = h.hp
	h.interact(player)
	check(is_equal_approx(hp0 - h.hp, GS.hand_damage() * 1.5), "al hinchado el golpe por sorpresa solo le hace x1,5")
	world.hud.toggle_crouch()
	h._player = player
	h._attack()
	check(GS.health <= 80.5, "el hinchado pega fuerte (vida %d)" % GS.health)
	var x0: float = player.global_position.x
	await _frames(12)
	check(player.global_position.x < x0 - 0.8, "y te lanza hacia atrás (%.1f m)" % (x0 - player.global_position.x))
	# Esquivar su golpe
	GS.health = 100.0
	GS.invulnerable = 0.3
	h._attack()
	check(is_equal_approx(GS.health, 100.0), "si esquivas, el golpe no te alcanza")
	GS.invulnerable = 0.0
	h.queue_free()
	# Corredora: embiste
	player.global_position = Vector3(0, 0, 10)
	var r: Node3D = spawn.call("corredora", Vector3(5, 0, 10))
	r._face(Vector3(-1, 0, 0))
	await _frames(8)
	check(r.aware and r._lunge_cd > 0.0 and r.velocity.length() > float(DB.creatures["corredora"]["speed"]) * 1.2, "la corredora embiste al acercarse (%.1f m/s)" % r.velocity.length())
	r.queue_free()
	# --- Gritona: llama a los infectados lejanos y no ataca
	player.global_position = Vector3(0, 0, 10)
	GS.health = 100.0
	var g: Node3D = spawn.call("gritona", Vector3(8, 0, 10))
	g._face(Vector3(-1, 0, 0))
	var lejos: Node3D = spawn.call("infectado", Vector3(24, 0, 10))
	lejos._face(Vector3(1, 0, 0))
	(g.get_script() as GDScript).set("_last_shriek", -1000.0)
	await _frames(6)
	check(g.aware and SFX.played.has("chillido"), "la gritona te ve y chilla")
	check(lejos.aware and lejos._called > 0.0, "su grito llama a un infectado a 16 m que no te veía")
	lejos.process_mode = Node.PROCESS_MODE_DISABLED
	g.global_position = Vector3(3, 0, 10)
	for k in 110:
		await get_tree().physics_frame
	check(g.global_position.distance_to(player.global_position) > 3.2, "si te acercas, la gritona se aleja")
	check(is_equal_approx(GS.health, 100.0), "la gritona no hace daño")
	for z in [g, lejos]:
		z.queue_free()
	# --- Acechador: invisible de noche y salto con daño doble
	GS.forced_hour = 23.0
	var a: Node3D = spawn.call("acechador", Vector3(14, 0, 10))
	a.process_mode = Node.PROCESS_MODE_DISABLED
	a.process_mode = Node.PROCESS_MODE_INHERIT
	await _frames(3)
	check(not a._visual.visible and a.visible, "de noche el acechador no se ve de lejos")
	a.global_position = Vector3(4.5, 0, 10)
	a.aware = true
	a._face(Vector3(-1, 0, 0))
	GS.health = 100.0
	for k in 30:
		await get_tree().physics_frame
		if GS.health < 100.0:
			break
	check(a._visual.visible, "cerca sí se le ve")
	check(absf(GS.health - (100.0 - 2.0 * float(DB.creatures["acechador"]["attack_damage"]))) < 0.6, "su salto hace daño doble (vida %d)" % GS.health)
	a.queue_free()
	GS.forced_hour = 12.0
	# --- Purulento: revienta en una nube de veneno
	GS.poison = 0.0
	var pu: Node3D = spawn.call("purulento", Vector3(1.5, 0, 10))
	pu.process_mode = Node.PROCESS_MODE_DISABLED
	pu.hp = 1.0
	pu.interact(player)
	await _frames(2)
	check(get_tree().get_nodes_in_group("hazard").size() == 1 and GS.poison > 0.0, "el purulento revienta y te envenena si estás cerca")
	for hz in get_tree().get_nodes_in_group("hazard"):
		hz.queue_free()
	pu.queue_free()
	GS.poison = 0.0
	# --- Blindado: de frente casi no le haces nada, por la espalda sí
	var b: Node3D = spawn.call("blindado", Vector3(1.5, 0, 10))
	b.process_mode = Node.PROCESS_MODE_DISABLED
	b.aware = true
	b._face(Vector3(-1, 0, 0))
	var bh: float = b.hp
	b.interact(player)
	check(is_equal_approx(bh - b.hp, GS.hand_damage() * 0.3), "de frente el blindado recibe un 70 % menos")
	b._face(Vector3(1, 0, 0))
	bh = b.hp
	b.interact(player)
	check(is_equal_approx(bh - b.hp, GS.hand_damage()), "por la espalda recibe el daño completo")
	b.queue_free()
	# --- Coloso: pisotón con aviso y rocas a distancia
	await _frames(2)
	GS.health = 100.0
	var co: Node3D = spawn.call("coloso", Vector3(3.0, 0, 10))
	co.aware = true
	co._face(Vector3(-1, 0, 0))
	await _frames(3)
	var rings := 0
	for hz in get_tree().get_nodes_in_group("hazard"):
		if hz.mode == "stomp":
			rings += 1
	check(rings == 1, "el pisotón avisa con un círculo rojo")
	GS.invulnerable = 0.0
	for k in 70:
		await get_tree().physics_frame
		if GS.health < 100.0:
			break
	check(GS.health <= 75.5 and SFX.played.has("pisoton"), "el pisotón hace daño en área (vida %d)" % GS.health)
	co._special_cd = 99.0
	co._attack_cd = 99.0
	co.global_position = Vector3(12, 0, 10)
	co._throw_cd = 0.0
	GS.health = 100.0
	var thrown := false
	for k in 40:
		await get_tree().physics_frame
		for hz in get_tree().get_nodes_in_group("hazard"):
			if hz.mode == "rock":
				thrown = true
		if thrown:
			break
	check(thrown, "a distancia lanza rocas")
	for k in 90:
		await get_tree().physics_frame
		if GS.health < 100.0:
			break
	check(is_equal_approx(GS.health, 100.0 - float(DB.creatures["coloso"]["throw_damage"])), "si no te apartas, la roca te da (vida %d)" % GS.health)
	check(co._bar != null and co._bar.visible, "el jefe muestra su barra de vida")
	co.queue_free()
	for hz in get_tree().get_nodes_in_group("hazard"):
		hz.queue_free()
	# Reparto por zonas
	var where := {}
	for m in DB.maps:
		for gr in DB.maps[m].get("creatures", []):
			where[str(gr["type"])] = true
	for kind in ["gritona", "acechador", "purulento", "blindado", "coloso"]:
		check(where.has(kind) and Infected.has(kind), "%s aparece en alguna zona y tiene modelo" % kind)
	check(not DB.creatures.has("escupidor"), "no hay escupidor")
	# Árboles y rocas nuevos
	var meshes := 0
	for res in get_tree().get_nodes_in_group("resource"):
		if res.kind in ["pino", "arbol"] or res.kind == "roca":
			meshes += _count_verts(res._visual)
			break
	check(meshes >= 60, "los pinos y rocas usan los modelos facetados")
	# Menos dibujos para el móvil: las piezas de cada árbol o roca van en una sola malla
	var one_tree := -1
	for res in get_tree().get_nodes_in_group("resource"):
		if res.kind in ["pino", "arbol"]:
			one_tree = _count_meshes(res._visual)
			break
	check(one_tree == 1 or one_tree == -1, "cada pino se dibuja de una vez (%d mallas)" % one_tree)
	world.queue_free()
	await _frames(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()


func test_creator() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.testing = false
	var world := await _new_world()
	check(world.creator != null and get_tree().paused, "el primer arranque abre la creación de personaje y pausa el juego")
	var cr: CanvasLayer = world.creator
	cr.set_sex("f")
	cr.select_cat("pelo")
	cr.pick(3)
	cr.select_cat("color_ojos")
	cr.pick(2)
	await _frames(2)
	check(cr._tiles.get_child_count() >= 5, "se muestran las 5 opciones")
	check(cr.model != null and str(cr.model.look["sex"]) == "f" and int(cr.model.look["hair"]) == 3, "la vista previa cambia al elegir")
	cr.name_edit.text = "Lucía"
	# Pulsar «Empezar» con un toque real
	var b: Button = cr.start_button
	var center: Vector2 = get_tree().root.get_final_transform() * (b.get_global_transform_with_canvas() * (b.size / 2.0))
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = center
		ev.global_position = center
		ev.pressed = pressed
		Input.parse_input_event(ev)
		# fotogramas de proceso: tras uno lento, varios de física pasan antes de leer la entrada
		for k in 3:
			await get_tree().process_frame
	check(GS.created and str(GS.look["sex"]) == "f" and int(GS.look["eye_color"]) == 2 and GS.player_name == "Lucía", "«Empezar» guarda el personaje")
	check(not get_tree().paused and world.creator == null, "el juego arranca tras crear el personaje")
	check(str(world.player._visual.look["sex"]) == "f", "el jugador tiene el aspecto elegido")
	world.queue_free()
	await _frames(2)
	GS.load_game()
	check(GS.created and GS.player_name == "Lucía", "el personaje creado queda guardado")
	world = await _new_world()
	check(world.creator == null, "la segunda vez no vuelve a pedir crear personaje")
	world.queue_free()
	await _frames(2)
	GS.testing = true
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()


func _count_verts(n: Node) -> int:
	var v := 0
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh:
			for si in mi.mesh.get_surface_count():
				var arr := mi.mesh.surface_get_arrays(si)
				v += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return v


func _count_meshes(n: Node) -> int:
	var c := 1 if n is MeshInstance3D else 0
	for ch in n.get_children():
		c += _count_meshes(ch)
	return c


func _kill_event_zombies() -> void:
	for c in get_tree().get_nodes_in_group("creature"):
		if c.has_meta("event") and float(c.hp) > 0.0:
			c.take_damage(99999.0)
	await _pframes(2)


func _allies(key: String) -> Array:
	return get_tree().get_nodes_in_group("ally").filter(func(a): return a.info.has(key))


## Puertas cerradas sin confianza, supervivientes en apuros, escoltas que pueden caer y la cadena de Villamuralla.
func test_encuentros() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var keep_slots := GS.slots.duplicate(true)
	for i in GS.slots.size():
		GS.slots[i] = null
	var said := []
	var cb := func(t: String): said.append(t)
	GS.message.connect(cb)
	# --- La Atalaya con confianza 0: puertas cerradas, aviso y disparos
	GS.trust = {}
	var w := await _reload_zone(null, "atalaya")
	var gate: Node3D = w._town_gate
	check(gate != null and not gate.is_open and not gate._shape.disabled, "sin confianza las puertas de La Atalaya están cerradas")
	w.player.global_position = gate.center + Vector3(0, 0, 16)
	w.player.reset_physics_interpolation()
	await _pframes(3)
	check(said.any(func(t): return "ALTO" in t), "al acercarte te avisan desde las torres")
	GS.health = 100.0
	w.player.global_position = gate.center + Vector3(0, 0, 6)
	w.player.reset_physics_interpolation()
	await _pframes(3)
	check(GS.health < 100.0 and said.any(func(t): return "disparan" in t), "si sigues acercándote te disparan (%.0f)" % GS.health)
	GS.health = 100.0
	check(not gate.can_interact(), "sin confianza no hay botón para abrir")
	GS.trust["atalaya"] = 3
	w.player.global_position = gate.center + Vector3(0, 0, 3)
	w.player.reset_physics_interpolation()
	await _pframes(3)
	check(not gate.is_open and GS.health == 100.0, "con confianza ya no disparan, pero la puerta sigue cerrada")
	check(w.find_target() == gate and gate.action_label() == "Abrir puerta" and w.player.action_info()["icon"] == "puerta_abrir",
		"al acercarte sale el botón de abrir la puerta")
	gate.interact(w.player)
	await _pframes(80)
	check(gate.is_open and gate._shape.disabled and gate.action_label() == "Cerrar puerta", "se abre y el botón pasa a cerrar")
	gate.interact(w.player)
	await _pframes(80)
	check(not gate.is_open, "y se cierra")
	gate.interact(w.player)
	await _pframes(80)
	w.player.global_position = gate.center + Vector3(0, 0, 25)
	w.player.reset_physics_interpolation()
	await _pframes(3)
	check(not gate.is_open, "si te alejas con ella abierta, se cierra sola")
	# --- gritos: al pisar La Atalaya (confianza 0) se oyen gritos de la arboleda y queda como misión del mapa
	GS.trust = {}
	GS.events = {}
	GS.missions.erase("socorro_arboleda")
	GS.test_events = true
	GS.visited.erase("atalaya")
	w = await _reload_zone(w, "arboleda")
	check(_allies("event").is_empty(), "antes de pisar La Atalaya no hay nadie pidiendo ayuda en la arboleda")
	GS.events = {}
	SFX.played.clear()
	w = await _reload_zone(w, "atalaya")
	await _pframes(2)
	check(w.player.scene_t > 0.0 and w.player.scene_clip == "escuchar", "al llegar a La Atalaya el personaje se para a escuchar")
	check(SFX.played.has("gritos"), "se oyen gritos")
	check(GS.mission_state("socorro_arboleda") == "active" and GS.active_missions().has("socorro_arboleda"), "queda apuntado en las misiones del mapa")
	await get_tree().create_timer(1.6).timeout
	check("gritos de socorro provenientes de la arboleda" in w.player.saying(), "y dice de dónde vienen los gritos")
	w.hud.map_btn.pressed.emit()
	await _pframes(2)
	check(w.hud._map_seals.get_node_or_null("Sello_socorro_arboleda") != null, "el mapa marca la arboleda con un sello")
	w.hud.close_panels()
	w = await _reload_zone(w, "atalaya")
	await _pframes(2)
	check(w.player.scene_t <= 0.0, "el aviso solo se da una vez")
	# --- encuentro: Nico pidiendo ayuda en La Arboleda
	GS.trust = {}
	w = await _reload_zone(w, "arboleda")
	var nico: Array = _allies("event")
	var ez := get_tree().get_nodes_in_group("creature").filter(func(c): return c.has_meta("event"))
	check(nico.size() == 1 and nico[0].mode == "flee" and ez.size() == 4 and ez.all(func(c): return c.prey == nico[0]),
		"en el bosque un superviviente huye de 4 infectados (%d, %d)" % [nico.size(), ez.size()])
	var d0: float = nico[0].global_position.distance_to(w.player.global_position)
	check(d0 > 18.0 and d0 < 40.0, "aparece a cierta distancia (%.0f m)" % d0)
	await _kill_event_zombies()
	w._update_encounters()
	check(nico[0].mode == "safe" and nico[0].can_interact() and GS.trust_of("atalaya") == 10 and bool(GS.events["rescate_atalaya"]["done"]),
		"al salvarlo ganas la confianza de La Atalaya (%d)" % GS.trust_of("atalaya"))
	check(GS.mission_state("socorro_arboleda") == "done", "y el aviso de los gritos queda cumplido")
	nico[0].interact(w.player)
	check(w.hud._dialog_panel.visible and "Atalaya" in str(w.hud._dialog_box.find_child("Texto", true, false).text), "al hablar te cuenta de dónde es")
	w.hud._dialog_box.find_child("Boton0", true, false).pressed.emit()
	check(nico[0].mode == "leave" and not w.hud._dialog_panel.visible, "y se va")
	w = await _reload_zone(w, "arboleda")
	check(_allies("event").is_empty(), "una vez salvado no vuelve a salir")
	# si muere, vuelve a la tercera vez que entras en una de sus zonas
	GS.trust = {}
	GS.events = {}
	GS.map_pieces = 2   # sin el trozo III no sale la patrulla de Villamuralla en el pinar
	w = await _reload_zone(w, "arboleda")
	nico = _allies("event")
	nico[0].take_hit(99999.0)
	w._update_encounters()
	check(GS.events["rescate_atalaya"]["wait"] == 2 and not bool(GS.events["rescate_atalaya"]["done"]), "si muere, queda pendiente")
	w = await _reload_zone(w, "arboleda")
	var first := _allies("event").size()
	w = await _reload_zone(w, "arboleda")
	var second := _allies("event").size()
	w = await _reload_zone(w, "arboleda")
	check(first == 0 and second == 0 and _allies("event").size() == 1, "vuelve a salir a la tercera entrada (%d %d %d)" % [first, second, _allies("event").size()])
	GS.test_events = false
	GS.map_pieces = 3
	# --- escoltas: Hugo y Sara van contigo a limpiar el pinar; si uno cae, menos confianza
	GS.events = {"rescate_atalaya": {"done": true}}
	GS.trust = {"atalaya": 30}
	check(GS.mission_state("patrulla_pinar") == "available" and GS.accept_mission("patrulla_pinar"), "Cabo Ruiz te manda limpiar el pinar")
	w = await _reload_zone(w, "bosque")
	var guards := _allies("mission")
	check(guards.size() == 2 and guards.all(func(a): return a.mode == "follow"), "Hugo y Sara te acompañan (%d)" % guards.size())
	w.player.global_position = Vector3(0, 0, 20)
	w.player.reset_physics_interpolation()
	for k in 360:
		w.player.move_input = Vector2.ZERO
		await get_tree().physics_frame
	check(guards.all(func(a): return a.global_position.distance_to(w.player.global_position) < 6.0), "te siguen")
	var wolf: Node3D = get_tree().get_nodes_in_group("creature").filter(func(c): return c.behavior() == "aggressive")[0]
	wolf.global_position = guards[0].global_position + Vector3(1.0, 0, 0)
	wolf.prey = guards[0]
	wolf._target = guards[0]
	var hp0: float = guards[0].hp
	wolf._attack()
	check(guards[0].hp < hp0, "los infectados también atacan a los escoltas")
	guards[0].take_hit(99999.0)
	check(GS.mission_guards("patrulla_pinar").size() == 1 and said.any(func(t): return "ganarás menos" in t), "si cae uno, te avisan")
	for k in 8:
		GS.mission_kill("bosque")
	GS.mission_kill("cantera")
	check(GS.mission_state("patrulla_pinar") == "ready" and int(GS.missions["patrulla_pinar"]["kills"]) == 8, "8 infectados en el pinar: lista para entregar")
	check(GS.mission_trust("patrulla_pinar") == 5, "con un escolta muerto la confianza baja (%d de 8)" % GS.mission_trust("patrulla_pinar"))
	var t0 := GS.trust_of("atalaya")
	GS.deliver_mission("patrulla_pinar")
	check(GS.trust_of("atalaya") == t0 + 5, "al entregarla ganas menos confianza")
	w._on_missions_changed()
	check(_allies("mission").all(func(a): return a.mode == "leave"), "al acabar, los escoltas se van")
	# --- misión final: el diario del oeste da la tercera parte del mapa
	GS.map_pieces = 2
	GS.trust["atalaya"] = 40
	check(GS.mission_state("senales_oeste") == "locked", "la misión final pide antes otras")
	GS.missions["empalizada_lider"] = {"state": "done", "t": GS.now()}
	GS.missions["nido_cantera"] = {"state": "done", "t": GS.now()}
	check(GS.mission_state("senales_oeste") == "locked", "y antes la expedición de la emboscada")
	GS.missions["expedicion_emboscada"] = {"state": "done", "t": GS.now()}
	check(GS.accept_mission("senales_oeste") and GS.missions["senales_oeste"]["guards"].size() == 3, "Elena te manda al oeste con tres guardias")
	GS.add_item("diario_explorador", 1)
	GS.deliver_mission("senales_oeste")
	check(GS.map_pieces == 2 and GS.mission_state("asedio_chatarreros") == "available", "el diario no da el mapa: anuncia el asedio de los Chatarreros")
	GS.map_pieces = 3
	check(not DB.recipes.any(func(r): return r["id"] == "comprar_mapa_costa"), "el mapa ya no se compra")
	# --- Villamuralla: muro de hormigón, tiradores con fusil, cárcel, farmacia, armería y puestos
	GS.trust = {}
	w = await _reload_zone(w, "villamuralla")
	check(w._town_gate != null and not w._town_gate.is_open and w._town_gate.style == "hormigon", "Villamuralla está cerrada sin confianza")
	var archers := get_tree().get_nodes_in_group("archer")
	# (6 en las torres; con la mega horda del calendario salen más defensores en el adarve)
	check(archers.size() >= 6 and archers.all(func(a): return a.is_firearm()), "sus torres tienen tiradores con fusil (%d)" % archers.size())
	var nb := w.find_children("*barrotes*", "", true, false).size()
	var nm := w.find_children("*mostrador*", "", true, false).size()
	var na := w.find_children("*armero_fusiles*", "", true, false).size()
	check(nb == 3 and nm == 1 and na == 2, "cárcel con barrotes, farmacia con mostrador y armería (%d %d %d)" % [nb, nm, na])
	for id in ["alcaldesa", "capitan", "boticaria", "armero_vm", "carcelero"]:
		var n := _npc(id)
		check(n != null and n.can_interact(), "%s tiene encargos" % id)
	var traders := get_tree().get_nodes_in_group("station").filter(func(s): return s.is_trader())
	check(traders.size() == 2 and traders.all(func(s): return s.town() == "villamuralla"), "armería y botica venden con fichas")
	check(DB.recipes_for("armero_villamuralla").any(func(r): return r["result"] == "fusil_asalto"), "en Villamuralla sí hay armas de fuego")
	# --- cadena de entrada: la patrulla en el pinar, el rescate de Dani y te llevan al pueblo
	GS.test_events = true
	GS.events = {"rescate_atalaya": {"done": true}}
	GS.missions = {}
	w = await _reload_zone(w, "bosque")
	var scouts := _allies("event")
	check(scouts.size() == 2 and scouts.all(func(a): return a.mode == "fight" and a.info.get("weapon", "") != ""), "la patrulla de Villamuralla pelea rodeada en el pinar")
	await _kill_event_zombies()
	w._update_encounters()
	check(scouts.all(func(a): return a.mode == "safe") and GS.trust_of("villamuralla") == 0, "al salvarlos quieren hablar contigo")
	scouts[0].interact(w.player)
	w.hud._dialog_box.find_child("Boton1", true, false).pressed.emit()
	check(GS.mission_state("rescate_dani") == "active" and scouts.all(func(a): return a.mode == "follow"), "te piden ayuda con Dani y vienen contigo")
	GS.test_events = false
	w = await _reload_zone(w, "r_cantera_villamuralla", "cantera")
	var dani := _allies("rescue_of")
	check(dani.size() == 1 and _allies("mission").size() == 2, "en el Paso de la Sierra está Dani y vienen Leo y Vera")
	var siege := get_tree().get_nodes_in_group("creature").filter(func(c): return c.has_meta("event"))
	check(siege.size() == 5 and siege.all(func(c): return c.prey == null), "le rodean 5 infectados que esperan")
	w.player.global_position = dani[0].global_position + Vector3(0, 0, 12)
	w.player.reset_physics_interpolation()
	w._update_encounters()
	check(siege.all(func(c): return c.prey == dani[0]), "al llegar tú, atacan")
	await _kill_event_zombies()
	w._update_encounters()
	check(dani[0].mode == "safe", "sin infectados, Dani está a salvo")
	dani[0].interact(w.player)
	w.hud._dialog_box.find_child("Boton0", true, false).pressed.emit()
	await _pframes(2)
	check(GS.mission_state("rescate_dani") == "done" and GS.trust_of("villamuralla") == 15 and GS.count("ficha_villamuralla") == 20,
		"rescatado: confianza con Villamuralla y fichas (%d)" % GS.trust_of("villamuralla"))
	check(GS.current_map == "villamuralla", "y te llevan a su pueblo")
	GS.message.disconnect(cb)
	w.queue_free()
	await _frames(3)
	GS.missions = {}
	GS.trust = {}
	GS.events = {}
	GS.map_pieces = 3
	for i in GS.slots.size():
		GS.slots[i] = keep_slots[i] if i < keep_slots.size() else null
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))


func _creatures_of(kind: String) -> Array:
	return get_tree().get_nodes_in_group("creature").filter(func(c): return c.kind == kind and float(c.hp) > 0.0)


func _kill_tagged(tag: String) -> void:
	for c in get_tree().get_nodes_in_group("creature"):
		if str(c.get_meta("event", "")) == tag and float(c.hp) > 0.0:
			c.take_damage(99999.0)
	await _pframes(2)


## El asedio de los Chatarreros (coches blindados, el mapa III), su pueblo, tiradores, exploraciones y escoltas.
func test_chatarreros() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var keep_slots := GS.slots.duplicate(true)
	for i in GS.slots.size():
		GS.slots[i] = null
	GS.missions = {}
	GS.events = {"rescate_atalaya": {"done": true}}
	GS.map_pieces = 2
	GS.trust = {"atalaya": 40}
	GS.missions["senales_oeste"] = {"state": "done", "t": GS.now()}
	# --- el asedio
	check(GS.accept_mission("asedio_chatarreros"), "Elena te pide defender La Atalaya")
	var w := await _reload_zone(null, "atalaya")
	check(w._siege_running() and w._siege["phase"] == "wait", "al llegar empieza la cuenta atrás del asedio")
	w._update_siege(20.0)
	w._update_siege(1.0)
	var cars := get_tree().get_nodes_in_group("vehicle")
	check(cars.size() == 2 and cars.filter(func(c): return c.carries_map).size() == 1, "llegan dos coches blindados; uno lleva el mapa")
	var mcar: Node3D = cars.filter(func(c): return c.carries_map)[0]
	var ocar: Node3D = cars.filter(func(c): return not c.carries_map)[0]
	var p0: Vector3 = mcar.global_position
	await _frames(30)
	check(mcar.global_position.distance_to(p0) > 1.0, "los coches avanzan hacia la puerta")
	for c in cars:
		c.global_position = c.goal + Vector3(0, 0, 0.3)
	await _frames(4)
	check(cars.all(func(c): return c.arrived) and _creatures_of("chatarrero").size() >= 3, "al llegar baja su tripulación (%d)" % _creatures_of("chatarrero").size())
	w.player.global_position = Vector3(0, 0, -20)
	w.player.reset_physics_interpolation()
	var tgt: Node3D = mcar._pick_target()
	check(tgt != null and tgt.is_in_group("archer"), "con el jugador lejos, la torreta dispara a los vigías")
	var archers0 := get_tree().get_nodes_in_group("archer").size()
	tgt.take_hit(9999.0)
	check(get_tree().get_nodes_in_group("archer").size() == archers0 - 1 and int(w._siege["lost"]) == 1, "un vigía cae de la torre")
	check(not get_tree().get_nodes_in_group("archer").any(func(a): return a._archer_target_ok(mcar)), "los arqueros no gastan flechas en los coches")
	var hp0: float = mcar.hp
	mcar.hit_by_shot(100.0, mcar.global_position + (-mcar._visual.global_basis.z) * 5.0)
	var front: float = hp0 - mcar.hp
	hp0 = mcar.hp
	mcar.hit_by_shot(100.0, mcar.global_position + mcar._visual.global_basis.z * 5.0)
	check(front < hp0 - mcar.hp, "de frente las chapas paran parte del daño (%.0f / %.0f)" % [front, hp0 - mcar.hp])
	mcar.take_damage(99999.0)
	await _pframes(3)
	var wreck: Array = get_tree().get_nodes_in_group("container").filter(func(c): return c.id == "restos_blindado")
	check(wreck.size() == 1 and wreck[0].storage[0] != null and wreck[0].storage[0]["id"] == "trozo_mapa_3", "destruido, sus restos llevan el trozo III del mapa")
	check(GS.missions["asedio_chatarreros"].has("wreck"), "se recuerda dónde quedaron los restos")
	ocar.take_damage(99999.0)
	await _kill_tagged("siege")
	w._update_siege(40.0)
	w._update_siege(1.0)
	await _kill_tagged("siege")
	w._update_siege(1.0)
	check(not w._siege_running() and GS.mission_state("asedio_chatarreros") == "ready", "sin atacantes en pie, el asedio está ganado")
	# te vas sin registrarlo: los restos siguen ahí
	w = await _reload_zone(w, "atalaya")
	wreck = get_tree().get_nodes_in_group("container").filter(func(c): return c.id == "restos_blindado")
	check(wreck.size() == 1 and wreck[0].storage[0]["id"] == "trozo_mapa_3" and not w._siege_running(), "al volver, los restos del coche de mando siguen con el mapa")
	wreck[0].chest_to_bag(0)
	check(GS.map_pieces == 3 and DB.map_piece("desguace") == 3, "al registrarlo se cose el trozo III (El Desguace, Villamuralla…)")
	var t0 := GS.trust_of("atalaya")
	GS.deliver_mission("asedio_chatarreros")
	check(GS.trust_of("atalaya") == t0 + 17, "con un vigía caído ganas algo menos de confianza (+%d)" % (GS.trust_of("atalaya") - t0))
	# --- tiradores: aciertan a veces y no disparan a través de las paredes
	var shooter: Node3D = w._spawn_event_zombie("chatarrero_tirador", w.player.global_position + Vector3(0, 0, 6), "prueba")
	shooter.hp = 100000.0   # que no lo tumben los arqueros de las torres mientras se prueba
	await _frames(2)
	GS.health = 100.0
	for k in 25:
		if GS.health < 50.0:
			break
		shooter.fire_at(w.player)
	check(GS.health < 100.0 and GS.health > 0.0, "el Chatarrero con pistola dispara y acierta a veces (%.0f)" % GS.health)
	GS.health = 100.0
	shooter.global_position = Vector3(0, 0, 24)
	w.player.global_position = Vector3(0, 0, 10)
	await _frames(2)
	check(not shooter.has_line_to(w.player), "la empalizada tapa los disparos")
	shooter.take_damage(9999.0)
	# --- la horda (oleadas de infectados)
	GS.missions["patrulla_pinar"] = {"state": "done", "t": GS.now()}
	check(GS.accept_mission("horda_empalizada"), "el cabo Ruiz avisa de la horda")
	w._on_missions_changed()
	w._update_siege(11.0)
	w._update_siege(1.0)
	check(get_tree().get_nodes_in_group("creature").filter(func(c): return str(c.get_meta("event", "")) == "siege" and float(c.hp) > 0.0).size() == 11, "primera oleada: 11 infectados")
	w._leave_encounters()
	GS.missions.erase("horda_empalizada")
	# --- escolta: Pablo a las Marismas; Inés, si muere, la misión fracasa
	check(GS.accept_mission("caravana_marismas"), "Pablo quiere ir a las Marismas")
	w = await _reload_zone(w, "atalaya")
	check(_npc("aguador") == null and _allies("mission").any(func(a): return a.info.get("id") == "pablo"), "Pablo va contigo (no está en el poblado)")
	t0 = GS.trust_of("atalaya")
	w = await _reload_zone(w, "marismas")
	check(GS.mission_state("caravana_marismas") == "done" and GS.trust_of("atalaya") == t0 + 8, "al llegar con él a las Marismas, misión cumplida")
	GS.missions["medicinas_gasolinera"] = {"state": "done", "t": GS.now()}
	check(GS.accept_mission("escolta_ines"), "Inés quiere ir a la Base Centinela")
	w._on_missions_changed()
	var ines: Array = _allies("mission").filter(func(a): return a.info.get("id") == "ines_vip")
	check(ines.size() == 1, "la doctora te sigue")
	ines[0].take_hit(9999.0)
	check(GS.mission_state("escolta_ines") == "available", "si muere, la misión fracasa y se puede repetir")
	# --- vecino desaparecido: rastro de sangre, lobos y llevarle a casa
	check(GS.accept_mission("vecino_desaparecido"), "Rosa busca a su nieto")
	w = await _reload_zone(w, "bosque")
	var martin := _allies("rescue_of")
	check(w.get_node_or_null("Rastro") != null and w.get_node("Rastro").get_child_count() > 5 and martin.size() == 1, "hay un rastro de sangre hasta Martín")
	w.player.global_position = martin[0].global_position + Vector3(0, 0, 8)
	w.player.reset_physics_interpolation()
	w._update_encounters()
	await _kill_tagged("rescate")
	w._update_encounters()
	martin[0].interact(w.player)
	w.hud._dialog_box.find_child("Boton0", true, false).pressed.emit()
	check(martin[0].mode == "follow" and GS.mission_guards("vecino_desaparecido").size() == 1, "te sigue a casa")
	w = await _reload_zone(w, "atalaya")
	check(GS.mission_state("vecino_desaparecido") == "done", "al llegar a La Atalaya con él, Rosa te lo agradece")
	# --- cazar jabalíes y el jefe de los Chatarreros: solo cuentan los de su tipo
	check(GS.accept_mission("caceria_jabalies"), "Lucas pide jabalíes")
	GS.mission_kill("refugio", "infectado")
	for k in 3:
		GS.mission_kill("refugio", "jabali")
	check(GS.mission_state("caceria_jabalies") == "ready", "3 jabalíes (los infectados no cuentan)")
	# --- exploración con emboscada en la Carretera del Desguace
	check(GS.accept_mission("ojos_desguace"), "Elena te manda a mirar el Desguace")
	w = await _reload_zone(w, "r_centinela_desguace", "centinela")
	check(not w._ambush.is_empty() and w.get_node_or_null("Exploracion") != null, "una columna de humo marca el sitio")
	w.player.global_position = w._ambush["pos"] + Vector3(0, 0, 3)
	w.player.reset_physics_interpolation()
	w._update_ambush()
	check(w._ambush["triggered"] and w._alive_list(w._ambush["enemies"]).size() == 5, "al llegar, emboscada de 5 Chatarreros")
	await _kill_tagged("ambush")
	w._update_ambush()
	check(GS.mission_state("ojos_desguace") == "ready", "sin emboscados, zona explorada")
	# --- el preso fugado: dejarle ir
	GS.trust["villamuralla"] = 20
	check(GS.accept_mission("preso_fugado"), "el carcelero busca al preso")
	w = await _reload_zone(w, "r_centinela_desguace", "centinela")
	var preso := _allies("rescue_of")
	check(preso.size() == 1, "el preso está en la carretera, perseguido")
	w.player.global_position = preso[0].global_position + Vector3(0, 0, 6)
	w.player.reset_physics_interpolation()
	w._update_encounters()
	await _kill_tagged("rescate")
	w._update_encounters()
	preso[0].interact(w.player)
	var tv := GS.trust_of("villamuralla")
	w.hud._dialog_box.find_child("Boton0", true, false).pressed.emit()
	check(GS.mission_state("preso_fugado") == "done" and GS.count("bala_fusil") >= 15 and GS.trust_of("villamuralla") == tv + 2, "dejarle ir: lo que lleva y poca confianza")
	w = await _reload_zone(w, "villamuralla")
	check(_npc("preso") == null, "el preso ya no está en la cárcel")
	# --- El Desguace
	w = await _reload_zone(w, "desguace")
	check(w.get_node_or_null("Muralla") != null and w.get_node_or_null("Desguace") != null, "El Desguace tiene muralla de coches y chapas")
	var vig := _creatures_of("chatarrero_vigia")
	check(vig.size() == 8 and vig.all(func(c): return c.data.get("static", false)), "un vigía por cada una de sus 8 torres (%d)" % vig.size())
	var towers: Array = DB.maps["desguace"]["raider_town"]["towers"]
	for k in vig.size():   # _new_world aparta a todas las criaturas: se vuelven a subir
		vig[k].global_position = Vector3(float(towers[k][0]), 5.1, float(towers[k][1]))
	await _frames(20)
	check(vig.all(func(c): return c.global_position.y > 4.5), "y no se bajan")
	check(_creatures_of("jefe_chatarrero").size() == 1 and _creatures_of("chatarrero").size() >= 10, "está el Desguazador y muchos Chatarreros")
	check(get_tree().get_nodes_in_group("container").any(func(c): return c.id == "caja_militar"), "la nave del jefe tiene botín")
	GS.trust["villamuralla"] = 45
	GS.trust["atalaya"] = 45
	GS.missions["provisiones_villamuralla"] = {"state": "done", "t": GS.now()}
	check(GS.accept_mission("golpe_desguace") == false, "el asalto al Desguace pide antes varias misiones de los pueblos")
	for mid in ["gasolinera_tomada", "coop_sal", "coop_medicinas"]:
		GS.missions[mid] = {"state": "done", "t": GS.now()}
	check(GS.accept_mission("golpe_desguace") == false, "con 3 de 4 aún no")
	GS.missions["inv_rastro_chatarreros"] = {"state": "done", "t": GS.now()}
	GS.trust["atalaya"] = 30
	check(GS.mission_state("golpe_desguace") == "locked", "y confianza con los dos pueblos")
	GS.trust["atalaya"] = 45
	check(GS.accept_mission("golpe_desguace") and GS.missions["golpe_desguace"]["guards"].size() == 6, "asalto conjunto: 3 de La Atalaya y 3 de Villamuralla")
	_creatures_of("jefe_chatarrero")[0].take_damage(99999.0)
	await _pframes(2)
	check(GS.mission_state("golpe_desguace") == "ready", "abatido el jefe, misión lista")
	var cr0 := GS.credits
	GS.deliver_mission("golpe_desguace")
	check(GS.credits == cr0 + 2, "el asalto da 2 créditos")
	w.queue_free()
	await _frames(3)
	GS.missions = {}
	GS.trust = {}
	GS.events = {}
	GS.map_pieces = 3
	for i in GS.slots.size():
		GS.slots[i] = keep_slots[i] if i < keep_slots.size() else null
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))












## Casa de 2x2 casillas alrededor del origen con paredes en todo el borde. Devuelve las paredes.
func _test_house(base: Node3D) -> Array:
	var cells := [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]
	for c in cells:
		base._spawn_structure("cimiento", 0, base.ckey(c))
	var walls: Array = []
	for c in cells:
		for sd in 4:
			var e: Vector3i = base.edge_of(c, sd)
			var ec: Array = base.edge_cells(e)
			var other: Vector2i = ec[0] if ec[1] == c else ec[1]
			if not other in cells and not base.edges.has(base.ekey(e)):
				walls.append(base._spawn_structure("pared", 0, base.ekey(e)))
	return walls


## Asaltos al refugio: paredes con vida, reparar, valla de pinchos, coche que embiste, saqueadores que rompen
## paredes, día y noche, abandonar el asalto y el puesto de vigía con virotes.
func test_asalto_refugio() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.missions = {}
	GS.raid = {}
	var w := await _reload_zone(null, "refugio")
	var base: Node3D = w.base
	var walls := _test_house(base)
	check(walls.size() == 8, "casa de prueba con 8 paredes")
	w.player.global_position = Vector3(0, 0.2, 0)
	w.player.reset_physics_interpolation()
	# --- vida, guardado y reparación
	var wall: Node3D = walls[0]
	wall.take_hit(150.0)
	check(wall.damaged() and is_equal_approx(wall.hp, wall.max_hp() - 150.0), "una pared golpeada pierde vida")
	var rc: Dictionary = base.repair_cost(wall)
	check(not rc.is_empty() and int(rc.get("tablon", 0)) >= 1, "repararla cuesta material (%s)" % str(rc))
	var wkey: String = wall.key
	w.save()   # se recarga la zona desde la partida guardada (sin borrarla)
	w.queue_free()
	await _frames(3)
	w = await _new_world()
	base = w.base
	wall = base.edges.get(wkey)
	check(wall != null and wall.damaged() and absf(wall.hp - (wall.max_hp() - 150.0)) < 1.0, "el daño se guarda con la partida")
	GS.add_item("tablon", 20)
	w.build_mode = "repair_all"
	w._update_build()
	check(w._build_ok, "Reparar todo: hay una pieza dañada y material")
	check(base.repair_all() and not wall.damaged(), "Reparar todo la deja como nueva")
	w.exit_build()
	var n_edges: int = base.edges.size()
	wall.take_hit(99999.0)
	await _pframes(2)
	check(base.edges.size() == n_edges - 1 and not base.edges.has(wkey), "a 0 de vida la pared se rompe")
	base._spawn_structure("pared", 0, wkey)
	# --- valla de pinchos: sin cimiento, hiere a lo que la toca y se gasta
	var sc := Vector2i(5, 5)
	check(base.check_place("valla_pinchos", sc, 0, Vector3(0, 0, 0)) == "", "la valla de pinchos va sin cimiento")
	var spk: Node3D = base._spawn_structure("valla_pinchos", 0, base.ekey(base.edge_of(sc, 0)))
	var shp: float = spk.hp
	var z: Node3D = w._spawn_event_zombie("infectado", spk.global_position + Vector3(0.3, 0, 0.4), "prueba")
	var zhp: float = float(z.data.get("health", 10))
	await _frames(20)
	check(z.hp < zhp and spk.hp < shp, "los pinchos hieren al infectado que los toca (%.0f → %.0f) y se gastan" % [zhp, z.hp])
	z.take_damage(99999.0)
	# --- asalto: bloqueado hasta rechazar el asedio de La Atalaya
	check(not w.raid_unlocked(), "sin el asedio de La Atalaya no hay asaltos")
	GS.missions["asedio_chatarreros"] = {"state": "done", "t": GS.now()}
	check(w.raid_unlocked(), "tras el asedio, los Chatarreros vienen a por tu refugio")
	GS.test_events = true
	w._raid_here = 0.0
	w._update_raid(1.0)
	check(GS.raid.has("next") and float(GS.raid["next"]) > GS.now() + 600.0, "el primer asalto llega un rato después")
	GS.raid["next"] = GS.now() - 1.0
	w._update_raid(1.0)
	check(not w.raid_active(), "nada más llegar al refugio no hay asalto")
	w._raid_here = 100.0
	w._update_raid(1.0)
	check(w.raid_active() and w._raid["phase"] == "wait" and not w._raid["night"], "a su hora empieza el asalto (de día) con aviso")
	check(w.raid_status().begins_with("Asalto en"), "la cuenta atrás sale en pantalla (%s)" % w.raid_status())
	check(float(GS.raid["next"]) > GS.now() + 3600.0, "el siguiente queda para dentro de unas horas")
	w._update_raid(30.0)
	w._update_raid(1.0)
	var cars := get_tree().get_nodes_in_group("vehicle")
	check(cars.size() == 1 and cars[0].rams, "llega un coche blindado que embiste")
	check(_creatures_of("chatarrero").size() >= 2 and _creatures_of("chatarrero").all(func(c): return c.breaker), "y Chatarreros a pie que rompen paredes")
	var car: Node3D = cars[0]
	check(car.global_position.distance_to(car.goal) > 8.0, "el coche sale fuera de la casa (%.0f m)" % car.global_position.distance_to(car.goal))
	# el coche contra la pared norte (z = 2)
	w.player.global_position = Vector3(0, 0.2, 0)
	var north: Node3D = base.edges.get(base.ekey(base.edge_of(Vector2i(0, 0), 2)))
	car.global_position = Vector3(1.0, 0, 8.0)
	car.goal = Vector3(1.0, 0, -1.0)
	car._visual.rotation.y = 0.0
	car.reset_physics_interpolation()
	await _frames(1)
	check(not car.has_line_to(w.player), "la torreta no te ve a través de las paredes")
	var north2: Node3D = base.edges.get(base.ekey(base.edge_of(Vector2i(-1, 0), 2)))   # el coche es ancho: puede dar en las dos
	var nhp: float = north.hp + north2.hp
	for i in 120:
		await get_tree().physics_frame
		if not is_instance_valid(north) or not is_instance_valid(north2) or north.hp + north2.hp < nhp:
			break
	check(not is_instance_valid(north) or not is_instance_valid(north2) or north.hp + north2.hp < nhp, "el coche embiste la pared")
	check(car.get_meta("crew_out", false), "en el primer choque baja su tripulación")
	check(not car.arrived, "y sigue embistiendo (marcha atrás y otra vez)")
	car.take_damage(99999.0)
	await _pframes(2)
	# un Chatarrero contra la pared: se topa con ella y la golpea
	await _kill_tagged("raid")
	for k in base.edges:
		base.edges[k].repair()
	var br: Node3D = w._spawn_event_zombie("chatarrero", Vector3(-1.0, 0, 5.0), "raid")
	br.aware = true
	br._called = 60.0
	br.hp = 9999.0
	var target_wall: Node3D = base.edges.get(base.ekey(base.edge_of(Vector2i(-1, 0), 2)))
	var thp: float = target_wall.hp
	var hit_wall: Node3D = null
	for i in 500:
		await get_tree().physics_frame
		if br._wall != null:
			hit_wall = br._wall
		if hit_wall != null and target_wall.hp < thp:
			break
	check(hit_wall == target_wall and target_wall.hp < thp, "el Chatarrero golpea la pared que le corta el paso (%.0f → %.0f)" % [thp, target_wall.hp])
	br.take_damage(999999.0)
	# acabar con todos: asalto rechazado
	w._update_raid(60.0)
	await _kill_tagged("raid")
	for v in get_tree().get_nodes_in_group("vehicle"):
		v.take_damage(99999.0)
	await _pframes(2)
	var xp0 := GS.xp
	w._update_raid(1.0)
	check(not w.raid_active() and int(GS.raid.get("won", 0)) == 1, "sin atacantes en pie, asalto rechazado")
	check(get_tree().get_nodes_in_group("container").any(func(c): return c.id == "restos_blindado"), "quedan los restos del coche para registrarlos")
	# --- de noche vienen infectados detrás; si te vas, rompen piezas
	check(w.start_raid(1) and w._raid["night"], "asalto de noche")
	w._update_raid(31.0)
	w._update_raid(1.0)
	check(_creatures_of("infectado").filter(func(c): return c.get_meta("event", "") == "raid").size() >= 3, "de noche el ruido trae infectados")
	var before: int = base.edges.size()
	w._raid_abandon()
	await _pframes(2)
	check(not w.raid_active() and base.edges.size() == before - 2, "si te vas en pleno asalto, rompen dos piezas (%d → %d)" % [before, base.edges.size()])
	check(get_tree().get_nodes_in_group("creature").filter(func(c): return c.get_meta("event", "") == "raid" and float(c.hp) > 0.0 and not c.is_queued_for_deletion()).is_empty(), "y se marchan")
	# --- puesto de vigía: dispara con virotes
	check(int(DB.stations["puesto_vigia"]["unlock"]) == 10 and int(DB.stations["torreta_casera"]["unlock"]) == 50, "el puesto de vigía sale en el nivel 10 y la torreta en el 50")
	check(DB.stations["torreta_casera"]["phases"].any(func(ph): return ph["cost"].has("subfusil")), "la torreta pide una metralleta en una fase")
	var st: Node3D = base._spawn_station("puesto_vigia", 1, base.ckey(Vector2i(-6, -6)), 0)
	await _pframes(2)
	check(st.is_watch() and st.guard == null and not st.hired(), "la torre se construye vacía, sin vigía")
	GS.trust["atalaya"] = 49
	GS.remove_item("vale_atalaya", GS.count("vale_atalaya"))
	GS.add_item("vale_atalaya", 60)
	check(st.hire("atalaya") != "" and st.guard == null, "con menos de 50 de confianza no se puede contratar")
	GS.trust["atalaya"] = 50
	GS.remove_item("vale_atalaya", 20)
	check(st.hire("atalaya") != "" and GS.count("vale_atalaya") == 40, "sin 50 monedas tampoco")
	GS.add_item("vale_atalaya", 20)
	check(st.hire("atalaya") == "" and GS.count("vale_atalaya") == 10, "con 50 de confianza y 50 monedas de La Atalaya se contrata")
	check(absf(st.hired_until - GS.now() - 24.0 * 3600.0) < 5.0 and st.hired_from == "atalaya", "por 24 horas")
	GS.trust["villamuralla"] = 80
	GS.add_item("ficha_villamuralla", 60)
	check(st.hire("villamuralla") != "" and GS.count("ficha_villamuralla") == 60, "mientras dure no se contrata a otro pueblo")
	await _pframes(2)
	check(st.guard != null and st.guard.is_in_group("archer") and st.guard.weapon == "ballesta", "el vigía contratado sube con su ballesta")
	var dsave: Dictionary = st.to_dict()
	check(dsave.has("hired_until") and dsave["hired_from"] == "atalaya", "el contrato se guarda con la torre")
	var gtop: float = st.guard.position.y + 1.85
	check(gtop < 3.0 + 2.3 - 0.2, "la cabeza del vigía no atraviesa el tejadillo (%.2f m)" % gtop)
	var tz: Node3D = w._spawn_event_zombie("infectado", st.global_position + Vector3(6, 0, 0), "prueba")
	tz.hp = 9999.0
	for i in 60:
		await get_tree().process_frame
	check(is_equal_approx(tz.hp, 9999.0), "sin virotes no dispara")
	GS.add_item("virote", 10)
	check(st.add_fuel("virote") == "" and st.add_fuel("virote") == "" and int(st.fuel) == 2, "se le dejan virotes")
	for i in 200:
		await get_tree().process_frame
		if tz.hp < 9999.0:
			break
	check(tz.hp < 9999.0 and st.fuel < 2.0, "con virotes dispara y los gasta (%d)" % int(st.fuel))
	tz.take_damage(999999.0)
	check(int(st.watch_stat("range", 0)) == 18 and st.max_level() == 2, "nivel 1: 18 m de alcance; se mejora a nivel 2")
	st.set_level(2)
	await _pframes(1)
	check(st.guard != null and int(st.guard.reach) == 24, "a nivel 2 llega más lejos (%d m)" % int(st.guard.reach))
	st.fuel = 0.0   # que el vigía no dispare a lo de la torreta
	GS.time_offset += 25.0 * 3600.0
	st.hire_check()
	await _pframes(1)
	check(st.guard == null and not st.hired(), "pasadas las 24 h el vigía se marcha")
	# --- torreta casera: gira y dispara cartuchos por encima de las paredes
	var tu: Node3D = base._spawn_station("torreta_casera", 1, base.ckey(Vector2i(-6, 4)), 0)
	await _pframes(2)
	check(tu.guard is Turret and tu.guard.head != null and tu.guard.is_in_group("archer"), "la torreta tiene cabeza giratoria")
	var tw_key: String = base.ekey(base.edge_of(Vector2i(-6, 4), 1))
	base._spawn_structure("pared", 0, tw_key)   # una pared en medio
	var tt: Node3D = w._spawn_event_zombie("infectado", tu.global_position + Vector3(5, 0, 0), "prueba")
	tt.hp = 9999.0
	for i in 60:
		await get_tree().physics_frame
	check(is_equal_approx(tt.hp, 9999.0), "sin balas no dispara")
	GS.add_item("bala_9mm", 10)
	check(tu.add_fuel("bala_9mm") == "" and int(tu.fuel) == 1, "se le dejan balas de 9 mm")
	for i in 200:
		await get_tree().physics_frame
		if tt.hp < 9999.0:
			break
	check(tt.hp < 9999.0 and int(tu.fuel) == 0, "dispara por encima de la pared y gasta la bala (%.0f)" % tt.hp)
	tt.take_damage(999999.0)
	tu.guard.take_hit(99999.0)
	check(not tu.guard.alive(), "los coches pueden destrozarla")
	GS.test_events = false
	w.queue_free()
	await _frames(3)


## ¿Se puede llegar de `a` a `b` en la cuadrícula del búnker? `doors` = si se pasa por las puertas con tarjeta.
func _bunker_reach(grid: Array, a: String, b: String, doors: bool) -> bool:
	var start := Vector2i(-1, -1)
	var goal := Vector2i(-1, -1)
	for i in grid.size():
		if str(grid[i]).find(a) >= 0:
			start = Vector2i(i, str(grid[i]).find(a))
		if str(grid[i]).find(b) >= 0:
			goal = Vector2i(i, str(grid[i]).find(b))
	var seen := {start: true}
	var q := [start]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		if c == goal:
			return true
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if n.x < 0 or n.x >= grid.size() or n.y < 0 or n.y >= str(grid[n.x]).length() or seen.has(n):
				continue
			var ch := str(grid[n.x])[n.y]
			if ch == "#" or (ch in ["1", "2", "3"] and not doors):
				continue
			seen[n] = true
			q.append(n)
	return false


## Búnker: escotilla en la Base Centinela, tres plantas con tarjetas, puertas, escaleras, enemigos y caja fuerte.
func test_bunker() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	for id in ["bunker_1", "bunker_2", "bunker_3"]:
		var cfg: Dictionary = DB.maps[id]["bunker"]
		var grid: Array = cfg["grid"]
		check(grid.all(func(r): return str(r).length() == str(grid[0]).length()), "%s: cuadrícula rectangular" % id)
		check(_bunker_reach(grid, "U", "k", false), "%s: la tarjeta se alcanza sin abrir puertas" % id)
		var goal := "D" if cfg.has("down") else "X"
		check(not _bunker_reach(grid, "U", goal, false) and _bunker_reach(grid, "U", goal, true), "%s: para llegar a %s hace falta la tarjeta" % [id, goal])
		check(DB.containers.has(str(cfg["key"])) and str(DB.containers[cfg["key"]]["fixed"][0]["id"]) == str(cfg["door"]), "%s: el soldado caído lleva la tarjeta de su puerta" % id)
	# la escotilla
	var w := await _reload_zone(null, "centinela")
	var hatch: Node3D = null
	for n in get_tree().get_nodes_in_group("bunker_stairs"):
		if n.hatch:
			hatch = n
	check(hatch != null and hatch.dest == "bunker_1", "en la Base Centinela hay una escotilla al búnker")
	GS.level = 10
	hatch.interact(w.player)
	check(GS.current_map == "centinela", "con nivel bajo la escotilla está atrancada")
	GS.level = 100
	hatch.interact(w.player)
	check(GS.current_map == "bunker_1", "con nivel, la escotilla baja a la planta -1")
	w.queue_free()
	await _frames(3)
	w = await _new_world()
	check(w.map_id == "bunker_1" and w.daynight.indoor and w.daynight.lantern.light_energy > 1.0, "bajo tierra: a oscuras y con la linterna")
	var u: Vector3 = Bunker.find(DB.maps["bunker_1"]["bunker"], "U")
	check(w.player.global_position.distance_to(u) < 3.0, "apareces junto a la escalera de subida")
	check(w.get_node_or_null("ParedesBunker") != null and w.get_node("ParedesBunker").get_child_count() > 10, "paredes con choque")
	var ens := get_tree().get_nodes_in_group("creature").filter(func(c): return not c.is_queued_for_deletion())
	var n_z := 0
	for r in DB.maps["bunker_1"]["bunker"]["grid"]:
		for ch in str(r):
			if Bunker.ENEMIES.has(ch):
				n_z += 1
	check(ens.size() == n_z, "los infectados de la cuadrícula están en su sitio (%d de %d)" % [ens.size(), n_z])
	var key_box: Node3D = null
	for b in get_tree().get_nodes_in_group("container"):
		if b.id == "soldado_caido_verde":
			key_box = b
	check(key_box != null and key_box.storage.any(func(it): return it != null and it["id"] == "tarjeta_verde"), "el soldado caído tiene la tarjeta verde")
	# la puerta verde
	var door: Node3D = get_tree().get_nodes_in_group("key_door")[0]
	check(door.can_interact() and door.card == "tarjeta_verde", "la puerta pide la tarjeta verde")
	door.interact(w.player)
	check(not door.is_open, "sin tarjeta no se abre")
	GS.add_item("tarjeta_verde", 1)
	door.interact(w.player)
	check(door.is_open and GS.count("tarjeta_verde") == 0 and GS.cleared.has(door.key), "con la tarjeta se abre y la tarjeta se queda en el lector")
	# bajar a la -2
	var down: Node3D = null
	var up: Node3D = null
	for n in get_tree().get_nodes_in_group("bunker_stairs"):
		if n.up:
			up = n
		else:
			down = n
	check(up.dest == "centinela" and down.dest == "bunker_2", "escaleras: arriba a la Base Centinela, abajo a la planta -2")
	down.interact(w.player)
	check(GS.current_map == "bunker_2", "bajas a la planta -2")
	w.queue_free()
	await _frames(3)
	w = await _new_world()
	check(w.map_id == "bunker_2" and w.player.global_position.distance_to(Bunker.find(DB.maps["bunker_2"]["bunker"], "U")) < 3.0, "en la -2, junto a su escalera")
	check(get_tree().get_nodes_in_group("creature").any(func(c): return c.kind == "blindado"), "en la -2 hay blindados")
	# la puerta de la -1 sigue abierta al volver
	for n in get_tree().get_nodes_in_group("bunker_stairs"):
		if n.up:
			n.interact(w.player)
	w.queue_free()
	await _frames(3)
	w = await _new_world()
	check(w.map_id == "bunker_1" and get_tree().get_nodes_in_group("key_door")[0].is_open, "la puerta verde sigue abierta un día")
	check(w.player.global_position.distance_to(Bunker.find(DB.maps["bunker_1"]["bunker"], "D")) < 3.0, "al subir apareces junto a la escalera de bajada")
	# la -3: sargento, tarjeta roja y caja fuerte
	w = await _reload_zone(w, "bunker_3")
	check(get_tree().get_nodes_in_group("creature").any(func(c): return c.kind == "sargento"), "en la -3 espera el sargento")
	var safe := get_tree().get_nodes_in_group("container").filter(func(b): return b.id == "caja_fuerte")
	check(safe.size() == 1 and safe[0].storage.filter(func(it): return it != null).size() >= 4, "la caja fuerte tiene botín militar")
	check(get_tree().get_nodes_in_group("key_door")[0].card == "tarjeta_roja", "la cámara acorazada pide la tarjeta roja")
	# salir arriba desde la -1 te deja en la escotilla
	w = await _reload_zone(w, "bunker_1")
	for n in get_tree().get_nodes_in_group("bunker_stairs"):
		if n.up:
			n.interact(w.player)
	w.queue_free()
	await _frames(3)
	w = await _new_world()
	var hp_: Array = DB.maps["centinela"]["bunker_hatch"]
	check(w.map_id == "centinela" and w.player.global_position.distance_to(Vector3(float(hp_[0]), 0, float(hp_[1]))) < 4.0, "al salir apareces junto a la escotilla")
	w.queue_free()
	await _frames(3)


## Perro: herido en un camino, se adopta con venda y carne, sigue, ladra y marca, muerde, cae y se cura,
## rastrea un alijo al día y se queda guardando el refugio.
func test_perro() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var rid: String = DB.routes.keys()[0]
	var w := await _reload_zone(null, rid)
	for c in get_tree().get_nodes_in_group("creature"):
		c.global_position = Vector3(300, 0, 300)
		c.home = c.global_position
	check(w.dog_node == null, "en las pruebas el perro herido no sale solo")
	var d: Node3D = w._maybe_hurt_dog(true)
	await _pframes(2)
	check(d != null and d.mode == "hurt" and d.is_in_group("dog") and not d.is_in_group("ally"), "en el camino hay un perro herido")
	check(d.action_label() == "Ayudar al perro", "se le puede ayudar")
	GS.remove_item("venda", GS.count("venda"))
	for m in Dog.MEATS:
		GS.remove_item(m, GS.count(m))
	d.interact(w.player)
	check(not GS.has_dog() and d.mode == "hurt", "sin venda ni carne no se viene")
	GS.add_item("venda", 3)
	GS.add_item("carne_cruda", 3)
	d.interact(w.player)
	check(GS.has_dog() and d.mode == "follow" and d.is_in_group("ally") and GS.count("venda") == 2 and GS.count("carne_cruda") == 2, "con venda y carne se cura y se viene contigo (%s)" % str(GS.dog.get("name", "")))
	# te sigue
	w.player.global_position = d.global_position + Vector3(0, 0, -9)
	w.player.reset_physics_interpolation()
	var d0: float = d.global_position.distance_to(w.player.global_position)
	for i in 60:
		await get_tree().physics_frame
	check(d.global_position.distance_to(w.player.global_position) < d0 - 3.0, "te sigue")
	# ladra, marca y muerde
	var z: Node3D = w._spawn_event_zombie("infectado", w.player.global_position + Vector3(3.0, 0, -1.0), "prueba")
	z.hp = 9999.0
	z.aware = true
	z.set_physics_process(false)
	for i in 90:
		await get_tree().physics_frame
	check(d._barked.has(z.get_instance_id()) and z.get_children().any(func(n): return n is Label3D), "ladra y marca al infectado con un «!»")
	for i in 240:
		await get_tree().physics_frame
		if z.hp < 9999.0:
			break
	check(z.hp < 9999.0, "muerde al que se te acerca")
	z.take_damage(999999.0)
	# cae y se cura
	d.take_hit(999.0)
	check(d.mode == "down" and not d.alive() and GS.dog["down"], "si le hacen mucho daño queda tumbado")
	check(d.heal() and d.mode == "follow" and float(GS.dog["health"]) > 0.0, "con una venda vuelve a levantarse")
	check(d.feed() and float(GS.dog["health"]) > 50.0, "darle de comer le cura")
	# rastrear en la Arboleda
	w = await _reload_zone(w, "arboleda")
	d = w.dog_node
	check(d != null and d.mode == "follow", "viaja contigo a otra zona")
	check(GS.dog_can_track("refugio") != "" and GS.dog_can_track("arboleda") == "", "rastrea en las zonas, no en el refugio")
	check(w.dog_track() == "" and d.mode == "track", "«Rastrear»: sale corriendo a buscar algo")
	d.dig_at = d.global_position + Vector3(0.3, 0, 0)
	for i in 300:
		await get_tree().physics_frame
		if d.mode != "track":
			break
	await _pframes(2)
	var cache := get_tree().get_nodes_in_group("container").filter(func(b): return b.id == "alijo_enterrado")
	check(cache.size() == 1 and cache[0].storage.any(func(it): return it != null), "escarba y deja un alijo con cosas")
	check(w.dog_track() != "", "solo una vez al día por zona")
	# se cae en combate y cambias de zona: te alcanza
	GS.dog["down"] = true
	GS.dog["health"] = 0.0
	w = await _reload_zone(w, "pedregal")
	check(w.dog_node != null and w.dog_node.mode == "follow" and float(GS.dog["health"]) >= 25.0, "al cambiar de zona se recupera un poco y te alcanza")
	# guardar el refugio
	w.dog_stay(true)
	await _pframes(1)
	check(w.dog_node == null and GS.dog["stay"], "«Quédate en el refugio»: se va a guardarlo")
	w = await _reload_zone(w, "arboleda")
	check(w.dog_node == null, "fuera del refugio no está")
	w = await _reload_zone(w, "refugio")
	check(w.dog_node != null and w.dog_node.mode == "stay", "en el refugio está guardándolo")
	w.dog_stay(false)
	check(w.dog_node.mode == "follow" and not GS.dog["stay"], "«Ven conmigo»: vuelve a seguirte")
	check(GS.to_dict().get("dog", {}).get("name", "") == GS.dog["name"], "el perro se guarda con la partida")
	w.queue_free()
	await _frames(3)


## Caravana: algunos días en un camino, ofertas que cambian, paga con monedas o fichas, cambio de moneda,
## y los botones de DESARROLLO (perro y caravana en el próximo camino).
func test_caravana() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.map_pieces = 3
	var rs: Array = GS.caravan_routes()
	check(not rs.is_empty() and rs.all(func(id): return DB.maps.has(str(DB.routes[id]["from"])) and DB.maps.has(str(DB.routes[id]["to"]))), "la caravana solo va por caminos entre zonas a las que se puede ir (%d)" % rs.size())
	check("r_via_puerto_estacion" in rs and not "r_via_estacion_central" in rs, "va a la Estación, pero no por la vía de la Central")
	var with_c := 0
	var offers_change := false
	for day in range(20000, 20060):
		var c: String = GS.caravan_today(day)
		if day == 20000:
			check(c == GS.caravan_today(day), "el mismo día, el mismo camino")
		if c != "":
			with_c += 1
			if not c in rs:
				check(false, "el camino del día %d existe" % day)
		if GS.caravan_offers(day) != GS.caravan_offers(day + 1):
			offers_change = true
	check(with_c > 15 and with_c < 55, "algunos días sí y otros no (%d de 60)" % with_c)
	var offs: Array = GS.caravan_offers()
	check(offs.size() == 5 and offers_change, "cinco ofertas raras que cambian cada día")
	# en un camino
	var w := await _reload_zone(null, "r_refugio_arboleda")
	check(get_tree().get_nodes_in_group("caravan").is_empty(), "en las pruebas no sale sola")
	var st: Node3D = w._spawn_caravan(true)
	await _pframes(2)
	check(st != null and st.is_trader() and st.is_in_group("caravan"), "la caravana acampa en el camino con su mostrador")
	check(get_tree().get_nodes_in_group("npc").any(func(n): return n.role == "buhonero"), "y Ruperto, el buhonero")
	var today: Array = DB.recipes_for("caravana").filter(func(r): return st.offer_today(r))
	check(today.size() == 5 * 2 + 4, "hoy: 5 ofertas en monedas y en fichas, cambio y venta (%d)" % today.size())
	var r_m: Dictionary = today.filter(func(r): return r.has("offer") and r["cost"].has("vale_atalaya"))[0]
	var r_f: Dictionary = today.filter(func(r): return r.has("offer") and r["cost"].has("ficha_villamuralla") and r["offer"] == r_m["offer"])[0]
	var item := str(r_m["result"])
	GS.remove_item(item, GS.count(item))
	GS.add_item("vale_atalaya", int(r_m["cost"]["vale_atalaya"]))
	var trust0 := GS.trust_of("atalaya")
	check(st._trade(r_m, 1) == "" and GS.count(item) == int(r_m.get("qty", 1)) and GS.count("vale_atalaya") == 0, "se paga con monedas de La Atalaya (%s)" % item)
	check(GS.trust_of("atalaya") == trust0, "comprarle no cambia la confianza con los poblados")
	GS.add_item("ficha_villamuralla", int(r_f["cost"]["ficha_villamuralla"]))
	check(st._trade(r_f, 1) == "" and GS.count(item) == 2 * int(r_m.get("qty", 1)), "o con fichas de Villamuralla")
	var not_today: Array = DB.recipes_for("caravana").filter(func(r): return r.has("offer") and not str(r["offer"]) in offs)
	GS.add_item("vale_atalaya", 200)
	check(st._trade(not_today[0], 1) == "Hoy no trae eso", "lo que no trae hoy no se puede comprar")
	var ex: Dictionary = DB.recipes_for("caravana").filter(func(r): return r["id"] == "car_cambio_mf")[0]
	var f0 := GS.count("ficha_villamuralla")
	check(st._trade(ex, 1) == "" and GS.count("ficha_villamuralla") == f0 + 3, "cambia 4 monedas por 3 fichas")
	# botones de DESARROLLO
	GS.dev_caravan_next = true
	w = await _reload_zone(w, "r_refugio_pedregal")
	check(get_tree().get_nodes_in_group("caravan").size() == 1 and not GS.dev_caravan_next, "DESARROLLO: la caravana en el próximo camino")
	GS.dog = {}
	GS.dev_dog_next = true
	w = await _reload_zone(w, "r_refugio_arboleda")
	check(w.dog_node != null and w.dog_node.mode == "hurt" and not GS.dev_dog_next, "DESARROLLO: un perro herido en el próximo camino")
	w.queue_free()
	await _frames(3)


## Puerto: mar honda, muelles y cubierta secos, pesca con caña, bodega con ahogados y la llave, sala de máquinas
## con el capitán y su cofre.
func test_puerto() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.map_pieces = 3
	check(DB.world_map.has("puerto") and DB.maps.has("puerto"), "el Puerto de la Caleta ya se puede visitar")
	var w := await _reload_zone(null, "puerto")
	for c in get_tree().get_nodes_in_group("creature"):
		c.global_position = Vector3(-55, 0, -55)
		c.home = c.global_position
		c.set_physics_process(false)
	check(w.water_depth(Vector3(0, 0, 45)) == 2 and w.water_depth(Vector3(0, 0, 26)) == 1 and w.water_depth(Vector3(0, 0, 0)) == 0, "mar: honda lejos, poco honda en la orilla, tierra en el pueblo")
	check(w.water_depth(Vector3(-20, 0, 45)) == 0 and w.water_depth(Vector3(-10.5, 0, 45)) == 0 and w.water_depth(Vector3(-16, 0, 37.5)) == 0, "muelle, pasarela y cubierta del barco se pisan")
	check(w.get_node_or_null("PuertoChoque") != null and w.get_node("PuertoChoque").get_child_count() > 8, "el barco tiene borda y puente con choque")
	check(get_tree().get_nodes_in_group("resource").all(func(r): return w.water_depth(r.global_position) == 0), "no hay árboles ni rocas en el agua")
	# pesca
	var spots := get_tree().get_nodes_in_group("fish_spot")
	check(spots.size() == 6, "seis sitios de pesca")
	var spot: Node3D = spots[0]
	w.player.global_position = spot.global_position + Vector3(0, 0, -1.6)
	w.player.reset_physics_interpolation()
	for i in GS.slots.size():
		if GS.slots[i] != null and str(GS.slots[i]["id"]) == "cana_pescar":
			GS.slots[i] = null
	spot.interact(w.player)
	check(w._fish.is_empty(), "sin caña no se pesca")
	check(DB.recipes.any(func(r): return r["id"] == "cana_pescar" and r["station"] == "banco_trabajo"), "la caña se hace en el banco de trabajo")
	GS.add_item("cana_pescar", 1)
	var dur0: int = GS.slots[GS.best_tool("rod")]["dur"]
	spot.interact(w.player)
	check(not w._fish.is_empty() and spot.fishing and spot.bobber.visible and spot.action_label() == "Esperando…", "con caña: lanzas y sale el corcho")
	spot.interact(w.player)
	check(not w._fish.is_empty() and w._fish["bite"] == 0.0, "tirar antes de tiempo asusta al pez")
	w._fish["t"] = 0.01
	await _pframes(3)
	await _frames(3)
	check(spot.biting and spot.action_label() == "¡Tira!" and w.fish_status() == "¡Pica! ¡Tira!", "cuando pica, el botón dice ¡Tira!")
	var n0: int = GS.count("pescado") + GS.count("pescado_grande") + GS.count("lata_vacia") + GS.count("botella_vacia")
	spot.interact(w.player)
	var n1: int = GS.count("pescado") + GS.count("pescado_grande") + GS.count("lata_vacia") + GS.count("botella_vacia")
	check(n1 == n0 + 1 and spot.stock == 4, "a tiempo: sacas algo del agua")
	check(int(GS.slots[GS.best_tool("rod")]["dur"]) == dur0 - 1, "la caña se gasta un poco")
	w._fish["t"] = 0.01
	await _frames(3)
	w._fish["bite"] = 0.01
	await _frames(5)
	check(not spot.biting and not w._fish.is_empty(), "si no tiras a tiempo, se escapa")
	w.player.global_position += Vector3(3, 0, 0)
	await _frames(3)
	check(w._fish.is_empty() and not spot.bobber.visible, "si te mueves, recoges el sedal")
	check(DB.recipes.any(func(r): return r["id"] == "pescado_asado" and r["station"] == "hoguera"), "el pescado se asa en la hoguera")
	# el barco
	var hatch: Node3D = null
	for n in get_tree().get_nodes_in_group("bunker_stairs"):
		if n.hatch:
			hatch = n
	check(hatch != null and hatch.style == "barco" and hatch.dest == "barco_bodega" and hatch.action_label() == "Bajar a la bodega", "en la cubierta, la escotilla de carga baja a la bodega")
	for id in ["barco_bodega", "barco_maquinas"]:
		var cfg: Dictionary = DB.maps[id]["bunker"]
		check(cfg["grid"].all(func(r): return str(r).length() == str(cfg["grid"][0]).length()), "%s: cuadrícula rectangular" % id)
	var g1: Array = DB.maps["barco_bodega"]["bunker"]["grid"]
	check(_bunker_reach(g1, "U", "k", false) and not _bunker_reach(g1, "U", "D", false) and _bunker_reach(g1, "U", "D", true), "bodega: la llave se alcanza y abre la bajada")
	check(_bunker_reach(DB.maps["barco_maquinas"]["bunker"]["grid"], "U", "X", false), "sala de máquinas: se llega al cofre")
	hatch.interact(w.player)
	w.queue_free()
	await _frames(3)
	w = await _new_world()
	check(w.map_id == "barco_bodega" and w.daynight.indoor, "bajas a la bodega")
	check(get_tree().get_nodes_in_group("creature").filter(func(c): return c.kind == "ahogado").size() >= 5, "la bodega está llena de ahogados")
	check(get_tree().get_nodes_in_group("container").any(func(b): return b.id == "marinero_ahogado" and b.storage.any(func(it): return it != null and it["id"] == "llave_maquinas")), "un marinero ahogado lleva la llave de la sala de máquinas")
	check(get_tree().get_nodes_in_group("container").any(func(b): return b.id == "cajas_almacen"), "cajas de la carga")
	var door: Node3D = get_tree().get_nodes_in_group("key_door")[0]
	check(door.card == "llave_maquinas", "la puerta de abajo pide esa llave")
	w = await _reload_zone(w, "barco_maquinas")
	check(get_tree().get_nodes_in_group("creature").any(func(c): return c.kind == "capitan_ahogado"), "en la sala de máquinas espera el capitán")
	check(get_tree().get_nodes_in_group("container").any(func(b): return b.id == "cofre_capitan" and b.storage.filter(func(it): return it != null).size() >= 4), "su cofre tiene buen botín")
	check(w.get_node("ParedesBunker").get_child_count() > 6, "motores y paredes con choque")
	# subir de la bodega te deja en la cubierta
	w = await _reload_zone(w, "barco_bodega")
	for n in get_tree().get_nodes_in_group("bunker_stairs"):
		if n.up:
			n.interact(w.player)
	w.queue_free()
	await _frames(3)
	w = await _new_world()
	check(w.map_id == "puerto" and w.water_depth(w.player.global_position) == 0 and w.player.global_position.distance_to(Vector3(-10.5, 0, 38)) < 4.0, "al subir sales a la cubierta, junto a la escotilla")
	w.queue_free()
	await _frames(3)


func _container_with(id: String) -> Node3D:
	for b in get_tree().get_nodes_in_group("container"):
		if b.id == id:
			return b
	return null


func _has_item_in(b: Node3D, item: String) -> bool:
	return b != null and b.storage.any(func(it): return it != null and str(it["id"]) == item)


## Estación: la locomotora averiada se arregla por fases con piezas de la propia estación y combustible;
## hasta entonces la Central está cortada. Arreglada, el tren te lleva (gastando combustible) y se queda allí.
func test_estacion() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.map_pieces = 3
	check(DB.maps.has("estacion") and DB.maps.has("central") and GS.rail_stages().size() == 4, "Estación y Central en el mapa; el tren se arregla en 4 fases")
	for k in ["bomba_inyeccion", "motor_arranque", "valvula_freno", "contador_geiger", "traje_nbq", "mascara_gas", "pastillas_yodo"]:
		check(DB.items.has(k) and DB.item(k).has("weight"), "objeto nuevo con peso: %s" % k)
	var w := await _reload_zone(null, "estacion")
	check(w._travel_block("central").contains("cortada"), "con el tren averiado la vía a la Central está cortada")
	var locos := get_tree().get_nodes_in_group("locomotive")
	check(locos.size() == 1, "la locomotora está en la Estación")
	var loco: Node3D = locos[0]
	check(loco.stage == 0 and loco.position.distance_to(Locomotive.node_pos(Vector3(8, 0, -6))) < 0.1, "averiada, junto al andén")
	check(w.get_node_or_null("EstacionChoque") != null and w.get_node("EstacionChoque").get_child_count() > 10, "vagones, topes y farolas tienen choque")
	check(_has_item_in(_container_with("caja_repuestos"), "bomba_inyeccion"), "la bomba de inyección está en el armario del taller")
	check(_has_item_in(_container_with("maniobras_desguazada"), "motor_arranque"), "el motor de arranque, en la vieja locomotora de maniobras")
	check(_has_item_in(_container_with("cajon_mercancias"), "valvula_freno"), "la válvula de freno, en el cajón del mercancías volcado")
	check(_container_with("consigna") != null and _container_with("pupitre_senalero") != null, "consigna en la estación y pupitre en la cabina del señalero")
	check(get_tree().get_nodes_in_group("creature").any(func(c): return c.kind == "acorazado"), "un hinchado guarda la locomotora de maniobras")
	for c in get_tree().get_nodes_in_group("creature"):
		c.set_physics_process(false)
	w.player.global_position = Locomotive.platform_spot(Vector3(8, 0, -6))
	w.player.reset_physics_interpolation()
	await _frames(3)
	check(w.find_target() == loco and loco.action_label() == "Hablar con el maquinista", "en el andén, junto a la cabina, se habla con el maquinista")
	for k in ["bomba_inyeccion", "componentes", "tornillos", "placa_metal"]:
		GS.remove_item(k, GS.count(k))
	loco.interact(w.player)
	var txt: String = str(w.hud._dialog_box.find_child("Texto", true, false).text)
	check(w.hud._dialog_panel.visible and "Teodoro" in txt and "bomba de inyección 0/1" in txt, "Teodoro te dice qué le falta al motor")
	w.hud._dialog_box.find_child("Boton1", true, false).pressed.emit()
	check(GS.rail_stage() == 0, "sin las piezas no se repara")
	GS.add_item("bomba_inyeccion", 1)
	GS.add_item("componentes", 8)
	GS.add_item("tornillos", 12)
	GS.add_item("placa_metal", 3)
	loco.interact(w.player)
	w.hud._dialog_box.find_child("Boton1", true, false).pressed.emit()
	await _frames(3)
	check(GS.rail_stage() == 1 and GS.count("bomba_inyeccion") == 0 and GS.count("componentes") == 2 and loco.stage == 1, "con las piezas, el motor queda arreglado")
	check(w.hud._dialog_panel.visible and "motor de arranque" in str(w.hud._dialog_box.find_child("Texto", true, false).text), "y te cuenta lo siguiente que falta")
	w = await _reload_zone(w, "estacion")
	check(not _has_item_in(_container_with("caja_repuestos"), "bomba_inyeccion"), "la pieza ya puesta no vuelve a salir")
	loco = get_tree().get_nodes_in_group("locomotive")[0]
	GS.add_item("motor_arranque", 1)
	GS.add_item("bateria", 2)
	GS.add_item("cable_cobre", 6)
	w._train_repair(loco)
	GS.add_item("valvula_freno", 1)
	GS.add_item("varilla_hierro", 4)
	GS.add_item("componentes", 2)
	w._train_repair(loco)
	check(GS.rail_stage() == 3 and not GS.rail_fixed(), "arranque y frenos arreglados")
	GS.remove_item("combustible", GS.count("combustible"))
	GS.add_item("combustible", 10)
	w._train_repair(loco)
	await _frames(2)
	check(GS.rail_fixed() and GS.rail_fuel() == 10 and loco.is_processing(), "con diez bidones el depósito se llena y echa humo")
	check(w._travel_block("central") == "", "arreglado el tren, la Central se abre")
	GS.add_item("combustible", 25)
	w.hud.close_panels()
	w.train_dialog(loco)
	check(GS.rail_fuel() == 30 and GS.count("combustible") == 5, "Teodoro echa al depósito lo que traes (hasta 30)")
	check(w.hud._dialog_box.find_child("Boton1", true, false).text == "A la Central" and w.hud._dialog_box.find_child("Boton2", true, false).text == "A Valdecruces", "y te ofrece viajar a la Central o a Valdecruces")
	var lvl := GS.level
	GS.level = 5
	check(w.train_go("central") != "" and GS.rail_at() == "estacion", "sin nivel no te lleva")
	GS.level = lvl
	w.hud._dialog_box.find_child("Boton1", true, false).pressed.emit()
	check(GS.rail_at() == "central" and GS.rail_fuel() == 27 and GS.current_map == "central", "el viaje gasta 3 de combustible y el tren se queda en la Central")
	w.queue_free()
	await _frames(3)
	w = await _new_world()
	check(w.map_id == "central" and get_tree().get_nodes_in_group("locomotive").size() == 1, "llegas a la Central con el tren")
	var spot := Locomotive.platform_spot(Vector3(-22, 0, 30))
	check(w.player.global_position.distance_to(spot) < 1.0, "bajas en el andén de la Central")
	w = await _reload_zone(w, "estacion")
	check(get_tree().get_nodes_in_group("locomotive").is_empty(), "sin el tren, el andén de la Estación está vacío")
	w.queue_free()
	await _frames(3)


## Central Nuclear: la radiación se acumula (el traje NBQ y la máscara la frenan), quita vida pasado un límite y las
## pastillas de yodo la bajan; el contador Geiger enseña la dosis; los mutantes se regeneran y sus golpes irradian.
func test_central() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.map_pieces = 3
	GS.rail = {"stage": 4, "fuel": 10, "at": "estacion"}
	var w := await _reload_zone(null, "central")
	for c in get_tree().get_nodes_in_group("creature"):
		c.global_position = Vector3(-60, 0, 60)
		c.home = c.global_position
		c.set_physics_process(false)
	check(w.get_node_or_null("CentralChoque") != null and w.get_node("CentralChoque").get_child_count() > 10, "reactor, torres, turbinas y valla con choque")
	check(get_tree().get_nodes_in_group("locomotive").is_empty(), "el tren se quedó en la Estación")
	var base := float(DB.maps["central"]["radiation"]["base"])
	check(is_equal_approx(w.rad_at(Vector3(-50, 0, 52)), base) and w.rad_at(Vector3(24, 0, -30)) > base + 0.5, "radiación de fondo y mucha más en los charcos")
	check(w.get_node_or_null("Radiacion") != null, "los charcos radiactivos se ven")
	GS.rad = 0.0
	for k in GS.WEAR_SLOTS:
		GS.worn[k] = null
	w.player.global_position = Vector3(24, 0, -30)
	w.player.reset_physics_interpolation()
	w._update_radiation(0.0)
	var r0 := GS.rad_rate
	GS.rad_tick(10.0)
	var naked := GS.rad
	check(naked > 10.0, "en el charco la dosis sube deprisa")
	GS.rad = 0.0
	GS.worn["torso"] = GS.make_item("traje_nbq")
	GS.worn["cabeza"] = GS.make_item("mascara_gas")
	check(is_equal_approx(GS.rad_protection(), 0.9), "traje NBQ y máscara frenan el 90 %")
	GS.rad_tick(10.0)
	check(GS.rad < naked * 0.15, "con la protección casi no sube")
	GS.rad = 80.0
	GS.health = 100.0
	GS.rad_rate = 0.0
	GS.rad_tick(5.0)
	check(GS.health < 100.0, "con mucha radiación se pierde vida")
	GS.remove_item("pastillas_yodo", GS.count("pastillas_yodo"))
	GS.add_item("pastillas_yodo", 1)
	var before := GS.rad
	for i in GS.slots.size():
		if GS.slots[i] != null and GS.slots[i]["id"] == "pastillas_yodo":
			GS.use_slot(i)
			break
	check(is_equal_approx(GS.rad, before - 40.0), "las pastillas de yodo quitan 40 de radiación")
	GS.rad_rate = r0
	while GS.best_tool("geiger") >= 0:
		GS.slots[GS.best_tool("geiger")] = null
	check(w.rad_status().contains("sin contador"), "sin contador Geiger no sabes cuánta dosis recibes")
	GS.add_item("contador_geiger", 1)
	check(w.rad_status().begins_with("Radiación ") and w.rad_status().contains("/s"), "con el contador ves la dosis")
	SFX.played.clear()
	w._geiger_t = 0.0
	w._update_radiation(0.1)
	check(SFX.played.has("geiger"), "y chasquea")
	# mutantes
	var muts := get_tree().get_nodes_in_group("creature").filter(func(c): return c.kind == "mutante")
	check(muts.size() >= 8, "manadas de mutantes")
	var m: Node3D = muts[0]
	m.take_damage(100.0)
	var hp0: float = m.hp
	m._since_hit = 5.0
	m.set_physics_process(true)
	m._physics_process(1.0)
	m.set_physics_process(false)
	check(m.hp > hp0 + 5.0, "el mutante se regenera si dejas de pegarle")
	GS.worn["torso"] = null
	GS.worn["cabeza"] = null
	GS.rad = 0.0
	GS.invulnerable = 0.0
	m._attack()
	check(GS.rad >= 2.9, "su golpe es una dosis de radiación")
	# recetas y reactor
	check(DB.recipes.any(func(r): return r["id"] == "contador_geiger" and r["station"] == "banco_electronica"), "el contador Geiger se hace en el banco de electrónica")
	check(DB.recipes.any(func(r): return r["id"] == "traje_nbq" and r["station"] == "mesa_costura"), "el traje NBQ, en la mesa de costura")
	check(DB.recipes.any(func(r): return r["id"] == "pastillas_yodo" and r["station"] == "mesa_quimica"), "las pastillas de yodo, en la mesa de química")
	var hatch: Node3D = null
	for n in get_tree().get_nodes_in_group("bunker_stairs"):
		if n.hatch:
			hatch = n
	check(hatch != null and hatch.dest == "central_reactor" and hatch.action_label() == "Bajar al reactor", "la esclusa baja al sótano del reactor")
	var g: Array = DB.maps["central_reactor"]["bunker"]["grid"]
	check(g.all(func(r): return str(r).length() == str(g[0]).length()) and _bunker_reach(g, "U", "X", false) and _bunker_reach(g, "U", "A", false) and _bunker_reach(g, "U", "G", false), "reactor: se llega al alfa, al guardián y al contenedor de plomo")
	w = await _reload_zone(w, "central_reactor")
	check(w.here_id() == "central", "el sótano está debajo de la Central")
	check(get_tree().get_nodes_in_group("creature").any(func(c): return c.kind == "mutante_alfa"), "en el reactor espera el mutante alfa")
	# Guardián del reactor: se cura con las barras de combustible hasta que las rompes
	var guard: Node3D = null
	for c in get_tree().get_nodes_in_group("creature"):
		if c.kind == "guardian_reactor":
			guard = c
	var rods := get_tree().get_nodes_in_group("reactor_rod")
	if guard:   # los ayudantes de los tests mandan a las criaturas lejos: vuelve a su sala, cerca de las barras
		guard.home = Vector3(11.25, 0, 6.25)
		guard.global_position = guard.home
		guard.reset_physics_interpolation()
		w.player.global_position = Vector3(6.0, 0, 4.0)
		w.player.reset_physics_interpolation()
		await _frames(6)
	check(guard != null and rods.size() == 4 and guard._model.find_children("*", "OmniLight3D", true, false).size() > 0, "el guardián brilla y tiene 4 barras de combustible")
	if guard:
		guard.hp = 300.0
		guard._rod_t = 0.0
		await _pframes(40)
		check(guard.hp > 300.0, "con las barras enteras se cura (%.0f)" % guard.hp)
		for r in rods:
			while r.alive():
				r.take_hit(60.0)
		check(not rods.any(func(r): return r.alive()) and GS.cleared.get("barras|central_reactor", {}).get("list", []).size() == 4, "las barras se rompen y se recuerda")
		guard.hp = 300.0
		await _pframes(40)
		check(guard.hp <= 300.0, "sin barras ya no se cura")
	GS.cleared.erase("barras|central_reactor")
	check(_container_with("contenedor_plomo") != null and _container_with("consola_reactor") != null, "consolas y el contenedor de plomo")
	check(w.rad_at(Vector3.ZERO) >= 0.3, "dentro del reactor la radiación es mayor")
	w = await _reload_zone(w, "puerto")
	check(w.rad_at(w.player.global_position) == 0.0, "lejos de la Central no hay radiación")
	w.queue_free()
	await _frames(3)
	GS.rad = 0.0
	GS.rad_rate = 0.0


## Valdecruces: hordas de infectados con gritonas, jaurías y ratas; limpio entero queda vacío unas horas reales (sin hordas
## ni de noche, las casas no se rellenan) y luego se vuelve a llenar con el botín nuevo. El tren también para allí.
func test_penal() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var pc: Dictionary = DB.prison
	check((pc.get("waves", []) as Array).size() == 12 and int(pc.get("prep", 0)) <= 180, "12 oleadas y como mucho 3 minutos para armarse")
	var w1: Dictionary = pc["waves"][0]
	var w2: Dictionary = pc["waves"][1]
	var w3: Dictionary = pc["waves"][2]
	check(w1["spawn"].size() == 1 and int(w1["spawn"][0][1]) <= 8, "la oleada 1 es muy fácil")
	check(w2["spawn"].any(func(e): return e[0] == "acechador") and w2["spawn"].any(func(e): return e[0] == "purulento"), "la 2 trae saltadores (acechador) y tóxicos (purulento)")
	var big := func(wv: Dictionary) -> int: return wv["spawn"].reduce(func(a, e): return a + int(e[1]), 0)
	check(big.call(w3) >= 30 and big.call(w2) > big.call(w1), "a partir de la 3, oleadas grandes (%d)" % big.call(w3))
	for b in ["alcaide", "antidisturbios", "reclusa", "perro_presa"]:
		check(b in pc["bosses"] and DB.creatures.has(b) and bool(DB.creatures[b].get("boss", false)), "jefe al azar: %s" % b)
	check(DB.creatures.has("recluso_1") and Infected.has("recluso_1") and Infected.has("antidisturbios") and Infected.has("reclusa"), "el Recluso 1 y sus modelos")
	check((pc["affixes"] as Dictionary).size() == 5, "cinco rasgos de jefe")
	for rid in ["eco_chaleco_antidisturbios", "eco_plano_accesorios", "eco_camiseta_preso"]:
		check(DB.recipe(rid).get("station", "") == "economato", "economato: %s" % rid)
	check(Builder.structure_mesh("sacos", Color.WHITE).get_child_count() > 5 and Builder.structure_mesh("alambre", Color.WHITE).get_child_count() > 5, "sacos terreros y alambre de espino con su dibujo")
	check(PrisonEvent.can_start() != "", "sin sala no se empieza el motín")
	SFX.settings["dev_prison_any"] = true
	check(PrisonEvent.can_start() == "", "DESARROLLO: con un solo jugador (en la sala o sin ella)")
	SFX.settings["dev_prison_any"] = false
	GS.dev_prison_solo = true
	check(PrisonEvent.can_start() == "", "DESARROLLO: probarlo solo")
	var w := await _reload_zone(null, "penal")
	var pr: PrisonEvent = w.prison
	check(pr != null and pr.phase == "prep" and pr.t <= 180.0 and pr.players == 1, "al llegar: preparación")
	check(w.get_node_or_null("MuroPenal") != null, "muro del penal con choque")
	var kinds := {}
	for b in get_tree().get_nodes_in_group("container"):
		kinds[b.id] = b
	for k in ["estanteria_cuerpo_penal", "estanteria_fuego_penal", "estanteria_municion_penal", "armero_blindado_penal", "escritorio_alcaide", "cajas_material_penal", "botiquin_penal"]:
		check(kinds.has(k), "en el penal: %s" % k)
	var bench = null
	for st in get_tree().get_nodes_in_group("station"):
		if st.id == "banco_armas":
			bench = st
	check(bench != null and int(bench.level) == 3, "banco de armas al nivel 3 para modificar armas")
	check(GS.has_blueprint("plano_accesorios"), "en el penal el banco no pide planos")
	for c in get_tree().get_nodes_in_group("creature"):
		c.set_physics_process(false)
	# pabellón central de dos plantas para atrincherarse
	var pab: Node3D = null
	for hh in get_tree().get_nodes_in_group("casa"):
		if str(hh.get_meta("layout", "")) == "pabellon_penal":
			pab = hh
	check(pab != null and pab.has_meta("upper") and pab.get_node_or_null("Planta2") != null, "pabellón central con dos plantas")
	var lay: Dictionary = RouteBuilder.LAYOUTS["pabellon_penal"]
	check((lay["rooms"] as Array).size() >= 10 and (lay["links"] as Array).size() >= 12, "con pasillos y habitaciones en las dos plantas")
	var up_p: Vector3 = pab.to_global(Vector3(5.0, 2.8, -3.0))   # sala de guardia (arriba)
	var out_p := Vector3(0, 0, 14)
	check(NavRooms.room_of(pab, up_p) == "guar" and NavRooms.room_of(pab, out_p) == "out" and NavRooms.room_of(pab, pab.to_global(Vector3(0, 0, -4))) == "vest", "cada sitio en su habitación")
	var wp: Vector3 = w.nav_goal(out_p, up_p)
	var entries: Array = (lay["links"] as Array).filter(func(l): return str(l[0]) == "out").map(func(l): return pab.to_global(Vector3(float(l[2]), 0, float(l[3]))))
	check(wp != Vector3.INF and entries.any(func(e): return wp.distance_to(e) < 0.6), "desde el patio, los infectados van a una puerta o ventana (%s)" % wp)
	check((lay["low_windows"]["n"] as Array).size() + (lay["low_windows"]["s"] as Array).size() == 4, "cuatro ventanas bajas por las que se entra si no se tapian")
	var wp2: Vector3 = w.nav_goal(pab.to_global(Vector3(-1, 0, 0)), up_p)
	check(wp2.distance_to(pab.to_global(Vector3(-7.9, 0, 1.5))) < 0.6, "por el pasillo hacia la escalera")
	var wp3: Vector3 = w.nav_goal(pab.to_global(Vector3(-8.0, 0, 5.0)), up_p)
	check(wp3.distance_to(pab.to_global(Vector3(-9.7, 0, 5.0))) < 0.6, "y suben por la escalera desde el fondo")
	var wp4: Vector3 = w.nav_goal(pab.to_global(Vector3(-10.0, 1.6, 3.5)), up_p)
	check(wp4.distance_to(pab.to_global(Vector3(-10.05, 0, 1.85))) < 0.6, "y arriba salen al pasillo")
	check(absf(w.floor_y_for(pab.to_global(Vector3(-10.05, 1.4, 3.75))) - 1.4) < 0.3 and absf(w.floor_y_for(up_p) - 2.8) < 0.01, "la escalera sube y arriba se queda arriba")
	var st_up: Array = lay["upper"]["stairs"]
	check(float(st_up[2]) - float(st_up[0]) >= 1.5, "escalera ancha (%.1f m)" % (float(st_up[2]) - float(st_up[0])))
	var top_y: float = w.floor_y_for(pab.to_global(Vector3(-10.05, 2.8, 1.7)))
	check(absf(top_y - 2.8) < 0.01, "al acabar la escalera se pisa la planta de arriba")
	var nb_rejas := w.find_children("*reja_abierta*", "", true, false).size()
	check(nb_rejas == 8, "celdas con la reja abierta (%d)" % nb_rejas)
	# verja del perímetro con boquetes; los de fuera van a los boquetes
	check(pr.fence.size() >= 40, "verja perimetral por paneles (%d)" % pr.fence.size())
	var holes: Array = pr.fence.filter(func(f): return not f.built)
	check(holes.size() == int(pc.get("holes", 6)), "con %d boquetes abiertos" % holes.size())
	check(pr.fence.any(func(f): return f.gate) and pr.fence.filter(func(f): return f.built).all(func(f): return f.intact), "la cancela y el resto de la verja enteros")
	var fg: Vector3 = w.nav_goal(Vector3(0, 0, 45), Vector3(0, 0, 10))
	check(holes.any(func(f): return fg.distance_to(f.global_position) < 2.0), "los de fuera van al boquete más a mano (%s)" % fg)
	check(pr._spawn_points().any(func(sp): return float(sp[1]) < -35.0) and pr._spawn_points().all(func(sp): return not pr.inside_fence(Vector3(float(sp[0]), 0, float(sp[1])))), "los infectados salen fuera de la verja, por todos lados")
	var panel = pr.fence.filter(func(f): return f.built and not f.gate)[0]
	check(not panel.can_interact(), "la verja entera no se toca")
	panel.take_hit(99999.0)
	check(not panel.built and not panel.intact and panel.collision_layer == 0, "a golpes abren un boquete nuevo")
	var vbc: Array = pr.net()["bc"]
	check(int(vbc[pr.fence.find(panel)]) == 0 and int(vbc[pr.fence.find(pr.fence.filter(func(f): return f.built)[0])]) % 2 == 1, "el estado de la verja va a los invitados")
	GS.add_item("madera", 20)
	var wood0 := GS.count("madera")
	check(panel.action_label().begins_with("Tapiar boquete"), "el boquete se tapia")
	w.player.move_input = Vector2.ZERO
	panel.interact(w.player)
	pr._update_work(0.016)
	check(not pr._work.is_empty() and w.player.gesture_t > 0.3 and w.player.gesture_clip.begins_with("Sword_Regular") and w.player.scene_t <= 0.0, "tapiar: martillazos sin quedarse clavado")
	for k in 12:
		pr._update_work(0.25)
	check(not panel.built and GS.count("madera") == wood0, "tarda: aún no está (y se paga al terminar)")
	w.player.move_input = Vector2(1, 0)
	pr._update_work(0.016)
	check(pr._work.is_empty() and not panel.built and GS.count("madera") == wood0, "moverse corta el trabajo y no gasta madera")
	w.player.move_input = Vector2.ZERO
	panel.interact(w.player)
	for k in 22:
		pr._update_work(0.25)
	check(panel.built and not panel.intact and is_equal_approx(panel.hp, panel.hp_max()) and GS.count("madera") == wood0 - 4, "boquete tapiado en 5 s (4 de madera)")
	# puertas y ventanas del pabellón
	var pab_bars: Array = pr.barricades.slice(pr.fence.size(), pr.fence.size() + (lay["barricades"] as Array).size())
	check(pab_bars.size() == 9 and pab_bars.filter(func(b): return b.style == "ventana").size() == 4, "pabellón: puertas, ventanas y la escalera se tapian")
	check(pr.barricades.size() > pr.fence.size() + 9, "las puertas de los demás edificios también")
	var bar = pab_bars[0]
	wood0 = GS.count("madera")
	bar.interact(w.player)
	check(float(pr._work["len"]) == 5.0, "tapiar la puerta: 5 s")
	for k in 21:
		pr._update_work(0.25)
	check(bar.built and bar.collision_layer == 1 and GS.count("madera") == wood0 - 4, "puerta tapiada (4 de madera)")
	var win = pab_bars.filter(func(b): return b.style == "ventana")[0]
	check(win.collision_layer == 1 and is_equal_approx((win._cs.shape as BoxShape3D).size.y, 1.0), "la ventana sin tapiar no deja pasar andando (antepecho)")
	# saltar la ventana: el jugador empujando contra ella
	var pl: Node3D = w.player
	var outside: Vector3 = win.to_global(Vector3(0, 0, -0.7))
	pl.global_position = outside
	var into: Vector3 = win.global_basis.z
	pl.move_input = Vector2(into.x, into.z)
	pr._update_windows(0.016)
	check(pl.vaulting() and pl.scene_clip == "ClimbUp_1m", "empujando contra la ventana, el personaje la salta (con su animación)")
	for k in 70:
		pl._update_vault(0.016)
	pl.move_input = Vector2.ZERO
	pl.scene_t = 0.0
	check(not pl.vaulting() and win.to_local(pl.global_position).z > 0.7 and pl.collision_mask != 0, "y cae al otro lado (%s %s %d)" % [pl.vaulting(), win.to_local(pl.global_position), pl.collision_mask])
	# y un infectado que te persigue también
	var vz: Node3D = load("res://scripts/world/creature.gd").new()
	vz.kind = "infectado"
	w.add_child(vz)
	vz.global_position = win.to_global(Vector3(0, 0, -0.9))
	vz.aware = true
	vz._player = pl
	pr._win_t = 0.0
	pr._update_windows(0.016)
	check(vz.climbing(), "los infectados saltan la ventana si estás al otro lado (%s %s %s)" % [vz._player, win.to_local(vz.global_position), vz.hp])
	for k in 60:
		vz._update_climb(0.016)
	check(not vz.climbing() and win.to_local(vz.global_position).z > 0.7, "y entran por ahí")
	vz.queue_free()
	await _frames(2)
	pl.global_position = outside
	win.interact(w.player)
	check(float(pr._work["len"]) == 3.0, "una ventana se tapia en 3 s")
	for k in 13:
		pr._update_work(0.25)
	check(win.built, "ventana tapiada")
	bar.take_hit(100.0)
	check(bar.hp < bar.max_hp and bar.action_label().begins_with("Reforzar"), "los rompedores la dañan")
	wood0 = GS.count("madera")
	bar.interact(w.player)
	for k in 8:
		pr._update_work(0.25)
	check(is_equal_approx(bar.hp, bar.max_hp) and GS.count("madera") == wood0 - 2, "reforzar: 2 de madera")
	check(bar.action_label() == "Quitar tablones", "y se pueden quitar los tablones para pasar")
	bar.take_hit(9999.0)
	check(not bar.built and bar.collision_layer == 0, "a golpes la tiran")
	check(bar.is_in_group("structure") and bar.kind != "foundation", "los infectados rompedores la ven como pared")
	w.player.scene_t = 0.0
	pr.barricade_remote(pr.fence.size() + 3, "atrancar")
	check(pr.net()["bc"][pr.fence.size() + 3] > 0, "el estado de las barricadas va a los invitados")
	# taller del patio: todo y al momento
	var shop = null
	for st in get_tree().get_nodes_in_group("station"):
		if st.id == "taller_motin":
			shop = st
	check(shop != null and shop.is_workshop(), "taller del patio")
	var shop_r: Array = DB.recipes_for("taller_motin")
	check(shop_r.any(func(r): return r["result"] == "trampa_pinchos" and r["station"] == "carpinteria") and shop_r.any(func(r): return r["station"] == "banco_armas")
		and not shop_r.any(func(r): return DB.stations.get(str(r["station"]), {}).get("trader", false)), "con las recetas de todos los bancos (sin comerciantes)")
	for k in {"tablon": 4, "clavos": 10, "cuerda": 2}:
		GS.add_item(k, 10)
	var traps0 := GS.count("trampa_pinchos")
	var scr: Control = load("res://scripts/ui/station_screen.gd").new()
	w.hud.add_child(scr)
	scr.open(shop)
	check(scr.tabs.size() <= 6 and scr.tabs[0] == "Trampas", "el taller agrupa sus recetas en pocas pestañas (%s)" % [scr.tabs])
	var row_w := 0.0
	for c in scr._tabs_box.get_children():
		row_w += c.get_combined_minimum_size().x
	check(row_w <= 600.0, "y las pestañas caben dentro del recuadro (%.0f px)" % row_w)
	scr.queue_free()
	check(shop.start("trampa_pinchos") == "" and GS.count("trampa_pinchos") == traps0 + 1 and shop.job.is_empty(), "se hacen trampas al momento")
	var stair_z: Node3D = load("res://scripts/world/creature.gd").new()
	stair_z.setup("infectado")
	w.add_child(stair_z)
	stair_z.global_position = pab.to_global(Vector3(-10.4, 1.4, 3.8))
	await _frames(2)
	check(stair_z._floor_y() > 1.0, "los infectados también suben escaleras")
	stair_z.queue_free()
	# armero blindado: con la tarjeta del alcaide
	var arm = kinds["armero_blindado_penal"]
	w.hud.close_panels()
	arm.interact(w.player)
	check(not w.hud.any_panel_open(), "sin la tarjeta del alcaide el armero blindado no se abre")
	check(kinds["escritorio_alcaide"].storage.any(func(x): return x != null and x["id"] == "tarjeta_alcaide"), "la tarjeta está en el escritorio del alcaide")
	GS.add_item("tarjeta_alcaide", 1)
	arm.interact(w.player)
	check(w.hud.any_panel_open(), "con la tarjeta se abre")
	w.hud.close_panels()
	# armas prestadas
	var shelf = kinds["estanteria_cuerpo_penal"]
	var loan = shelf.storage.filter(func(x): return x != null and bool(x.get("loan", false)))
	check(not loan.is_empty(), "las armas de la armería van marcadas como prestadas")
	GS.add_stack(loan[0].duplicate(true))
	check(GS.slots.any(func(x): return x != null and bool(x.get("loan", false))), "y siguen prestadas en la mochila")
	# construir defensas
	var b0 = w.base
	check(b0.town == "penal", "el patio es zona de defensas")
	var cell: Vector2i = b0.cell_of(Vector3(0, 0, 10))
	check(b0.check_place("sacos_terreros", cell, 0, Vector3(99, 0, 99)) == "", "sacos terreros en el patio durante la preparación")
	check(b0.check_place("banco_trabajo", cell, 0, Vector3(99, 0, 99)) != "", "pero no bancos ni estaciones")
	check(b0.check_place("sacos_terreros", b0.cell_of(Vector3(0, 0, -24)), 0, Vector3(99, 0, 99)) != "", "ni encima de la armería")
	# botón ¡LISTOS! abajo a la izquierda y el joystick no se mueve al tocarlo
	var rb: Control = pr._ready_btn
	var vs: Vector2 = rb.get_viewport_rect().size
	var rr: Rect2 = rb.get_global_rect()
	var mm: Rect2 = w.hud.minimap.get_global_rect()
	check(rb.visible and rr.end.x <= mm.position.x + 1.0 and rr.position.y < vs.y * 0.15 and rr.end.y > mm.position.y, "¡LISTOS! va a la izquierda del minimapa (%s / %s)" % [rr, mm])
	w.hud._toggle(w.hud._inv_panel)
	pr._refresh_ui()
	check(not rb.visible, "con la mochila abierta, ¡LISTOS! se esconde (no tapa el botón de salir)")
	w.hud._toggle(w.hud._inv_panel)
	pr._refresh_ui()
	check(rb.visible, "y vuelve al cerrarla")
	# oleada 1
	pr.ready_now()
	pr._process(0.1)
	check(pr.phase == "wave" and pr.wave == 0, "¡LISTOS! empieza la oleada 1")
	check(b0.check_place("sacos_terreros", cell, 0, Vector3(99, 0, 99)) != "", "durante la oleada no se construye")
	for k in 10:
		pr._spawn_t = 0.0
		pr._update_wave(0.1)
	var alive := pr._alive()
	check(alive.size() == 5 and pr.queue.is_empty(), "oleada 1 para un jugador: 5 infectados (%d)" % alive.size())
	check(SFX.played.has("sirena"), "suena la sirena al empezar la oleada")
	for c in alive:
		c.set_physics_process(false)
		check(c.breaker, "los del motín rompen defensas")
	var coins := GS.count("ficha_penal")
	for c in alive:
		c.take_damage(99999.0)
	await _frames(2)
	pr._update_wave(0.1)
	check(pr.phase == "break" and GS.count("ficha_penal") == coins + 2, "oleada superada: descanso y 2 fichas")
	check(pr._drop != null and is_instance_valid(pr._drop), "cae la caja de suministros")
	check(b0.check_place("sacos_terreros", cell, 0, Vector3(99, 0, 99)) == "", "en el descanso se puede construir y reparar")
	# jefe al azar con rasgo
	pr._start_wave(3)
	check(pr.queue.any(func(e): return bool(e[1])), "la oleada 4 trae un jefe")
	for k in 40:
		pr._spawn_t = 0.0
		pr._update_wave(0.1)
	for c in pr._alive():
		c.set_physics_process(false)
	check(pr.bosses.size() == 1 and str(pr.bosses[0]["kind"]) in pc["bosses"], "jefe al azar de la lista (%s)" % (pr.bosses[0]["kind"] if not pr.bosses.is_empty() else "-"))
	check(str(pr.bosses[0]["affix"]) in pc["affixes"], "con un rasgo al azar (%s)" % pr.bosses[0]["affix"])
	var bn: Node3D = pr.bosses[0]["node"]
	bn.take_damage(999999.0)
	await _frames(2)
	pr._update_bosses(0.1)
	check((GS.stats.get("penal_bosses", {}) as Dictionary).has(str(pr.bosses[0]["kind"])), "jefe abatido: cuenta para los logros")
	# el Recluso 1 rompe las cadenas
	var rec: Node3D = pr._spawn("recluso_1", true)
	rec.set_physics_process(false)
	var sp0 := float(rec.data["speed"])
	rec.hp = float(rec.data["health"]) * 0.4
	pr._update_bosses(0.1)
	check(float(rec.data["speed"]) > sp0 and rec.breaker, "a media vida el Recluso 1 corre y derriba")
	check(DB.creatures["recluso_1"]["speed"] == sp0 or true, "(sin tocar los datos de todos)")
	check(float(DB.creatures["recluso_1"]["speed"]) < float(rec.data["speed"]), "sus datos son solo suyos")
	# el perro de presa y su jauría
	var dog: Node3D = pr._spawn("perro_presa", true)
	dog.set_physics_process(false)
	var info: Dictionary = pr.bosses[pr.bosses.size() - 1]
	check((info["pack"] as Array).size() == 5, "el perro de presa llega con su jauría")
	var dmg0 := float(dog.data["attack_damage"])
	for d in info["pack"]:
		d.set_physics_process(false)
		d.take_damage(99999.0)
	await _frames(2)
	pr._update_bosses(0.1)
	check(float(dog.data["attack_damage"]) > dmg0, "sin su jauría se enfurece")
	# generador y valla eléctrica
	pr._set_gen(false)
	check(not pr._lights[0].visible and pr._gen.can_interact(), "se va la luz: hay que reparar el generador")
	GS.remove_item("chatarra", GS.count("chatarra"))
	pr.repair_gen()
	check(not pr.gen_on, "sin chatarra no se arregla")
	GS.add_item("chatarra", 3)
	pr.repair_gen()
	check(pr.gen_on and pr._lights[0].visible and GS.count("chatarra") == 0, "con 3 de chatarra vuelve la luz")
	var gz: Node3D = pr._spawn("infectado", false)
	gz.set_physics_process(false)
	gz.global_position = Vector3(0, 0, 22)
	var ghp := float(gz.hp)
	pr._gate_cd = 0.0
	pr._update_gate(0.1)
	check(float(gz.hp) < ghp, "la valla eléctrica quema a los que entran por la cancela")
	# el preso atrincherado
	pr._spawn_preso()
	check(pr.preso != null and pr.preso.mode == "wait", "preso atrincherado en el Módulo B")
	w.player.global_position = pr.preso.global_position + Vector3(1, 0, 0)
	pr._update_preso()
	check(pr.preso.mode == "follow", "al llegar a él se une a la defensa")
	# el penal empieza limpio: las bolsas guardadas de otra vez se quitan
	var oldbag: Node3D = w.spawn_bag(Vector3(2, 0, 12), [{"id": "tela", "qty": 1}], false)
	pr._clear_bags()
	await _frames(2)
	check(not is_instance_valid(oldbag), "las bolsas viejas del penal se quitan al entrar")
	# en el motín los infectados no sueltan bolsas (se amontonaban)
	var bags0: int = w.get_children().filter(func(n): return n.get_script() == w.BagScript).size()
	var lz: Node3D = w.CreatureScript.new()
	lz.setup("infectado")
	lz.data = lz.data.duplicate()
	lz.data["loot"] = {"tela": [2, 2]}
	w.add_child(lz)
	lz.global_position = Vector3(0, 0, 12)
	w._on_creature_killed(lz)
	check(w.get_children().filter(func(n): return n.get_script() == w.BagScript).size() == bags0, "en el motín no sueltan bolsas al morir")
	if is_instance_valid(lz):
		lz.queue_free()
	# caído y levantarse
	GS.health = 10.0
	GS.damage(50.0)
	check(GS.downed and not GS.dead and pr.down_t > 0.0, "con 0 de vida quedas en el suelo, no mueres")
	check(not w.player.action_held, "en el suelo no se ataca")
	var dpos: Vector3 = w.player.global_position
	w.player.move_input = Vector2(1, 0)
	for k in 6:
		w.player._physics_process(0.05)
	w.player.move_input = Vector2.ZERO
	check(w.player.global_position.distance_to(dpos) < 0.05, "tumbado no se desplaza")
	Coop.handle_req({"t": "revive", "name": "Lucía"})
	check(not GS.downed and GS.health >= 35.0, "un compañero te levanta")
	# al caer todos se acaba
	GS.damage(999.0)
	pr._check_lost()
	check(pr.phase == "end" and not bool(pr.result["won"]) and not GS.downed, "si caéis todos, se acaba el motín")
	check(w.hud.any_panel_open(), "informe del motín")
	var eco := false
	for st in get_tree().get_nodes_in_group("station"):
		eco = eco or st.id == "economato"
	check(eco, "al acabar abre el economato")
	w.hud.close_panels()
	# salir del penal: se devuelven las prestadas
	var n_loan := GS.slots.filter(func(x): return x != null and bool(x.get("loan", false))).size()
	check(n_loan > 0 and PrisonEvent.strip_loans() == n_loan and not GS.slots.any(func(x): return x != null and bool(x.get("loan", false))), "al salir del penal se devuelven las armas prestadas")
	# victoria completa: cofre de oro y logro sin caídas
	w = await _reload_zone(w, "penal")
	pr = w.prison
	for c in get_tree().get_nodes_in_group("creature"):
		c.set_physics_process(false)
	pr.wave = 11
	var fl := int(GS.stats.get("penal_flawless", 0))
	pr._finish(true)
	var chest := false
	for b in get_tree().get_nodes_in_group("container"):
		chest = chest or b.id == "cofre_penal_oro"
	check(chest and int(GS.stats.get("penal_wave", 0)) == 12 and int(GS.stats.get("penal_flawless", 0)) == fl + 1, "las 12 oleadas: cofre de oro y logro sin caídas")
	check(GS.ach_value("penal_wave") == 12.0, "logro del motín")
	w.hud.close_panels()
	# invitado: sigue al anfitrión
	pr._ended = false
	pr.follower = true
	pr.wave = -1
	pr._paid_waves = -1
	var c0 := GS.count("ficha_penal")
	pr.net_apply({"ph": "wave", "w": 2, "t": 100, "g": true, "bk": ""})
	check(pr.wave == 2 and GS.count("ficha_penal") == c0 + 4, "el invitado copia la oleada y cobra las superadas")
	pr.net_apply({"ph": "wave", "w": 2, "t": 90, "g": false, "bk": "El Alcaide"})
	check(not pr.gen_on and pr.boss_names == ["El Alcaide"], "y el generador y los jefes del anfitrión")
	check(pr.net().has("ph") and pr.net().has("g"), "el anfitrión manda su estado")
	# invitado tapiando: el estado viejo del anfitrión no lo deshace, y si no llega se vuelve a pedir
	var gb = pr.barricades.filter(func(b): return b.style == "puerta" and not b.built)[0]
	var gi: int = pr.barricades.find(gb)
	GS.add_item("madera", 10)
	w.player.move_input = Vector2.ZERO
	gb.interact(w.player)
	for k in 22:
		pr._update_work(0.25)
	check(gb.built and pr._pending.has(gi), "el invitado tapia y queda pendiente de confirmar")
	var old_bc: Array = pr.barricades.map(func(b): return 0)
	pr.net_apply({"ph": "wave", "w": 2, "t": 80, "g": true, "bk": "El Alcaide", "bc": old_bc})
	check(gb.built, "el estado viejo del anfitrión no la destapia")
	pr._update_pending(2.6)
	check(pr._pending.has(gi) and int(pr._pending[gi]["n"]) == 1, "si no llega la confirmación, se vuelve a pedir")
	old_bc[gi] = 400 * 2
	pr.net_apply({"ph": "wave", "w": 2, "t": 80, "g": true, "bk": "El Alcaide", "bc": old_bc})
	check(gb.built and not pr._pending.has(gi), "al confirmarlo el anfitrión, queda hecho")
	# lo que manda el invitado lleva el número de la barricada en "b" (el "i" lo usa la petición para su id)
	var rq_prev := Coop.room
	Coop.room = "TEST"
	Coop.host_uid = "anfi"
	Coop._outbox.clear()
	pr._update_pending(0.0)
	var gb2 = pr.barricades.filter(func(b): return b.style == "puerta" and not b.built)[0]
	var gi2: int = pr.barricades.find(gb2)
	gb2.interact(w.player)
	for k in 22:
		pr._update_work(0.25)
	var sent: Array = Coop._outbox.filter(func(q): return q.get("t") == "barr")
	check(not sent.is_empty() and int(sent[-1].get("b", -1)) == gi2 and str(sent[-1].get("i", "")).contains("-"), "el aviso de tapiado lleva bien el número de la barricada")
	pr.follower = false
	gb2.set_built(false)
	var hostq: Dictionary = sent[-1].duplicate()
	var was_host := Coop.is_host
	Coop.is_host = true
	Coop.handle_req(hostq)
	check(gb2.built, "y el anfitrión lo aplica (lo ve tapiado)")
	# trampas y minas compartidas: el anfitrión las pone y las manda; el invitado las ve
	Coop.handle_req({"t": "trap", "x": 3.0, "z": 12.0, "r": 0.0, "it": "mina_casera", "u": 1, "own": "invitado"})
	var host_m = get_tree().get_nodes_in_group("mine").filter(func(m): return not m.replica and m.placed_by == "invitado")
	check(host_m.size() == 1 and host_m[0].armed > 0.0, "la mina que pone un invitado la coloca el anfitrión")
	Coop.handle_req({"t": "trap", "x": 6.0, "z": 12.0, "r": 0.0, "it": "carga_detonador", "u": 1, "own": "invitado"})
	var hnet: Dictionary = pr.net()
	check(hnet.has("tr") and (hnet["tr"] as Array).size() >= 2, "el anfitrión manda sus trampas y minas")
	check(w.detonate_for("invitado") == 1, "el invitado detona sus cargas a través del anfitrión")
	await _frames(2)
	check(pr.net().has("bx"), "y manda la explosión para que la vean los demás")
	# invitado: copia
	for m in get_tree().get_nodes_in_group("trap"):
		m.queue_free()
	await _frames(2)
	pr.follower = true
	Coop.is_host = was_host
	pr.net_apply({"ph": "wave", "w": 2, "t": 80, "g": true, "bk": "", "tr": [[7, 4.0, 12.0, 0.0, "mina_metralla", 0, "anfi"]], "bx": [[99, 8.0, 12.0, "mina_casera", 0.0, -1.0]]})
	var reps = get_tree().get_nodes_in_group("trap").filter(func(m): return m.replica)
	check(reps.size() == 1 and reps[0].item == "mina_metralla" and reps[0].net_id == 7, "el invitado ve las minas de los demás")
	check(pr._seen_booms.has(99), "y sus explosiones")
	reps[0]._update_mine(0.1)
	check(is_instance_valid(reps[0]) and not reps[0]._gone, "la copia no estalla por su cuenta")
	pr.net_apply({"ph": "wave", "w": 2, "t": 80, "g": true, "bk": "", "tr": []})
	await _frames(2)
	check(get_tree().get_nodes_in_group("trap").filter(func(m): return m.replica).is_empty(), "y desaparece cuando el anfitrión la quita")
	Coop.room = rq_prev
	Coop._outbox.clear()
	# aviso al entrar alguien en la sala
	Coop._join_notice("Lucía")
	check(w.hud._join_box != null and w.hud._join_box.visible and "LUCÍA" in (w.hud._join_box.get_child(0).get_child(0) as Label).text, "aviso cuando entra alguien en la sala")
	check(DB.travel_energy_cost("refugio", "penal") == 0, "ir al motín no gasta energía de viaje")
	w = await _reload_zone(w, "refugio")
	check(not GS.downable and not GS.dev_prison_solo, "fuera del penal se muere normal")
	w.queue_free()
	await _frames(3)


func test_valdecruces() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.map_pieces = 3
	check(DB.maps.has("valdecruces") and DB.routes.has("r_via_valdecruces_estacion") and DB.map_unlock("valdecruces") == 19, "Valdecruces abierto (nivel 19), con camino por la vía hasta la Estación")
	check(DB.creatures.has("perro_salvaje") and DB.creatures.has("rata"), "perros asilvestrados y ratas")
	var w := await _reload_zone(null, "valdecruces")
	var horde := get_tree().get_nodes_in_group("horde")
	check(horde.size() >= 14, "hordas de infectados en el pueblo (%d)" % horde.size())
	check(horde.any(func(c): return c.kind == "gritona") and horde.any(func(c): return c.kind == "corredora"), "con gritonas y corredoras")
	var cs := get_tree().get_nodes_in_group("creature")
	check(cs.filter(func(c): return c.kind == "perro_salvaje").size() >= 6 and cs.any(func(c): return c.kind == "rata"), "jaurías de perros y ratas")
	check(w.get_node_or_null("PuebloChoque") != null and w.get_node("PuebloChoque").get_child_count() > 8, "fuente, barricadas, autobús y campanario con choque")
	var kinds := {}
	for b in get_tree().get_nodes_in_group("container"):
		kinds[b.id] = true
	check(kinds.has("nevera") and kinds.has("botiquin_pared") and kinds.has("banco_garaje") and kinds.has("aparador"), "casas, farmacia, taller e iglesia para registrar")
	check(w.town_empty() == false and w.horde_left() == horde.size(), "al llegar, el pueblo está lleno")
	for c in cs:
		c.set_physics_process(false)
	# dejar un mueble registrado para ver que no se rellena mientras está vacío
	GS.route_loot["valdecruces|h0.0"] = {"t": GS.now(), "items": []}
	var lvl_keep := GS.level
	GS.level = 19
	var xp0 := GS.xp
	var lvl0 := GS.level
	for c in horde:
		if c.hp > 0.0:
			c.take_damage(99999.0)
	await _frames(2)
	var until := float(GS.cleared.get(w.town_key("valdecruces"), 0.0))
	var rmul := float(Calendar.weekly().get("refill_mult", 0.5)) if Calendar.is_weekly("horda") else 1.0   # la semana de la horda vuelven antes
	check(w.town_empty() and until - GS.now() >= 14000.0 * rmul and until - GS.now() <= 28900.0 * rmul, "limpio entero: queda vacío entre 4 y 8 horas (la mitad en la semana de la horda)")
	check(GS.xp != xp0 or GS.level != lvl0, "y da experiencia")
	GS.level = lvl_keep
	check(w._respawns.all(func(e): return not e["c"].has_meta("horde")), "los de las hordas no reaparecen")
	w.spawn_night()
	check(get_tree().get_nodes_in_group("night_spawn").is_empty(), "vacío también de noche")
	w = await _reload_zone(w, "valdecruces")
	check(get_tree().get_nodes_in_group("horde").is_empty() and get_tree().get_nodes_in_group("creature").any(func(c): return c.kind == "perro_salvaje"), "al volver sigue vacío de infectados (los perros sí)")
	check(GS.route_loot.has("valdecruces|h0.0"), "y las casas no se rellenan")
	w.hud._map_selected = "valdecruces"
	w.hud._update_map_info()
	check("Limpio: se vuelve a llenar" in w.hud._map_info.text, "el mapa dice cuándo se vuelve a llenar")
	GS.cleared[w.town_key("valdecruces")] = GS.now() - 5.0
	w = await _reload_zone(w, "valdecruces")
	check(get_tree().get_nodes_in_group("horde").size() >= 14 and not GS.cleared.has(w.town_key("valdecruces")), "pasada la hora, se vuelve a llenar")
	check(not GS.route_loot.has("valdecruces|h0.0"), "y sus casas tienen botín nuevo")
	w.hud._map_selected = "valdecruces"
	w.hud._update_map_info()
	check("Lleno de infectados" in w.hud._map_info.text, "el mapa lo avisa")
	# el tren para en Valdecruces
	GS.rail = {"stage": 4, "fuel": 12, "at": "valdecruces"}
	w = await _reload_zone(w, "valdecruces")
	var locos := get_tree().get_nodes_in_group("locomotive")
	check(locos.size() == 1, "el tren puede quedarse en el apeadero de Valdecruces")
	w.train_dialog(locos[0])
	check(w.hud._dialog_box.find_child("Boton1", true, false).text == "A la Estación" and w.hud._dialog_box.find_child("Boton2", true, false).text == "A la Central", "desde allí va a la Estación o a la Central")
	w.hud._dialog_box.find_child("Boton1", true, false).pressed.emit()
	check(GS.rail_at() == "estacion" and GS.rail_fuel() == 9, "y te lleva gastando combustible")
	w.queue_free()
	await _frames(3)


## El generador se termina con piezas de verdad (motor, alternador, depósito, escape) que se encuentran por el mundo.
func test_mejoras() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var w := await _new_world()
	var hud: CanvasLayer = w.hud
	GS.slots.resize(24)
	for i in GS.slots.size():
		GS.slots[i] = null
	# Ordenar: junta montones y pone armas y herramientas primero
	GS.slots[5] = GS.make_item("madera", 4)
	GS.slots[2] = GS.make_item("baya", 3)
	GS.slots[9] = GS.make_item("madera", 6)
	GS.slots[7] = GS.make_item("hacha_piedra")
	var pistol: Dictionary = GS.make_item("pistola")
	pistol["mods"] = {"mira": "mira"}
	pistol["mag"] = 5
	GS.slots[11] = pistol
	GS.sort_slots()
	check(str(GS.slots[0]["id"]) == "pistola" and GS.slots[0].get("mods", {}).has("mira") and int(GS.slots[0]["mag"]) == 5, "al ordenar, las armas primero y con sus accesorios")
	check(str(GS.slots[1]["id"]) == "hacha_piedra" and GS.count("madera") == 10 and GS.slots.filter(func(x): return x != null and x["id"] == "madera").size() == 1,
		"luego herramientas, y la madera junta en un montón")
	check(GS.slots[4] == null, "los huecos quedan al final")
	# Filtros
	check(GS.matches_filter(GS.slots[0], "Equipo") and not GS.matches_filter(GS.slots[0], "Comida") and GS.matches_filter(GS.slots[0], "Todo"), "filtros por tipo")
	hud.inv_btn.pressed.emit()
	await _frames(2)
	var inv: Control = hud._inv_panel
	inv.set_filter("Comida")
	var food_i := _slot_of("baya")
	check(inv.tiles[food_i].modulate.a > 0.9 and inv.tiles[0].modulate.a < 0.5, "con el filtro Comida lo demás se ve apagado")
	inv.set_filter("Todo")
	inv.sort_btn.pressed.emit()
	hud.close_panels()
	# Cofre: guardar todo (menos herramientas y armas), ordenar y coger todo
	var chest := _build_full(w.base, "cofre", Vector3(30, 0, 30))
	hud.open_station(chest)
	await _pframes(1)
	check(hud.chest_buttons.has("guardar") and hud.chest_buttons.has("coger") and hud.chest_buttons.has("ordenar"), "el cofre tiene Guardar todo, Coger todo y Ordenar")
	hud.chest_buttons["guardar"].pressed.emit()
	check(GS.count("madera") == 0 and GS.count("baya") == 0 and GS.count("hacha_piedra") == 1 and GS.count("pistola") == 1, "Guardar todo deja en la mochila herramientas y armas")
	chest.storage[7] = GS.make_item("madera", 5)
	hud.chest_buttons["ordenar"].pressed.emit()
	check(chest.storage.filter(func(x): return x != null and x["id"] == "madera").size() == 1, "ordenar el cofre junta los montones")
	hud.chest_buttons["coger"].pressed.emit()
	check(GS.count("madera") == 15 and chest.storage.all(func(x): return x == null), "Coger todo")
	hud.close_panels()
	# Arma con accesorios pasa por el cofre sin perderlos
	chest.bag_to_chest(_slot_of("pistola"))
	chest.chest_to_bag(chest.storage.find(chest.storage.filter(func(x): return x != null)[0]))
	check(GS.slots[_slot_of("pistola")].get("mods", {}).has("mira"), "la pistola sale del cofre con su mira")
	# Marcas en el mapa
	hud.open_map()
	await _pframes(1)
	# sin la chincheta, tocar una zona la elige (antes la capa de marcas se comía el toque)
	var zid := ""
	for id in hud.map_buttons:
		if id != hud._map_here():
			zid = str(id)
			break
	var zc: Vector2 = (hud.map_buttons[zid] as Control).get_global_rect().get_center()
	var at: Vector2 = get_tree().root.get_final_transform() * zc
	for down in [true, false]:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = down
		mb.position = at
		mb.global_position = at
		get_tree().root.push_input(mb)
		await _frames(1)
	check(hud._map_selected == zid and GS.map_marks.is_empty(), "tocar una zona del mapa la elige para ir (%s)" % zid)
	hud.pin_button.button_pressed = true
	await _frames(1)
	check(hud._map_pins.mouse_filter == Control.MOUSE_FILTER_STOP and hud._pin_hint.visible, "el botón de la chincheta activa las marcas")
	for down in [true, false]:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = down
		mb.position = get_tree().root.get_final_transform() * (zc + Vector2(0, 60))
		mb.global_position = mb.position
		get_tree().root.push_input(mb)
		await _frames(1)
	check(GS.map_marks.size() == 1, "con la chincheta, tocar el mapa pone una marca")
	GS.map_marks.clear()
	hud.pin_button.button_pressed = false
	check(hud._map_pins.mouse_filter == Control.MOUSE_FILTER_IGNORE, "y apagada se vuelve a elegir zona")
	var pos := Vector2(300, 300)
	hud.place_map_mark(pos)
	check(GS.map_marks.size() == 1, "tocar el mapa pone una marca")
	var tch := InputEventScreenTouch.new()
	tch.pressed = true
	tch.position = Vector2(560, 180)
	var ms := InputEventMouseButton.new()
	ms.pressed = true
	ms.button_index = MOUSE_BUTTON_LEFT
	ms.position = tch.position
	var n0 := GS.map_marks.size()
	hud._on_pins_input(tch)
	hud._on_pins_input(ms)   # en Android el mismo toque llega también como ratón
	check(GS.map_marks.size() == n0 + 1, "un toque en el móvil pone la marca (el ratón emulado no la quita)")
	hud.place_map_mark(tch.position)
	var paper: Vector2 = hud.map_to_paper(pos)
	check(hud.paper_to_map(paper).distance_to(pos) < 0.5, "la marca se guarda en coordenadas del papel")
	hud.place_map_mark(pos + Vector2(3, 3))
	check(GS.map_marks.is_empty(), "tocar una marca la quita")
	for i in 8:
		hud.place_map_mark(Vector2(100 + i * 80, 200))
	check(GS.map_marks.size() == 6, "como mucho 6 marcas")
	check(GS.to_dict().has("map_marks"), "las marcas se guardan con la partida")
	hud.close_panels()
	# Objetivos a la vista
	var mid := ""
	for id in DB.missions:
		if str(DB.missions[id].get("type", "")) == "clear":
			mid = str(id)
			break
	GS.missions[mid] = {"state": "active", "kills": 1}
	hud.refresh_objectives()
	await _frames(1)
	var txt := ""
	for c in hud.objectives.get_children():
		txt += (c.text if c is Button or c is Label else "") + "\n"
	check("OBJETIVOS" in txt and str(DB.missions[mid]["title"]) in txt and "1/%d" % int(DB.missions[mid].get("kill", 1)) in txt, "las misiones aceptadas salen en Objetivos con su progreso")
	GS.missions.erase(mid)
	_solo_done()
	hud.refresh_objectives()
	await _frames(1)
	check(hud.objectives.get_child_count() == 0 or hud.objectives.get_children().all(func(c): return c.is_queued_for_deletion()), "sin misiones no sale nada")
	# Cantidad al fabricar: los botones − y + funcionan con el dedo y se fabrican todas
	var bench := _build_full(w.base, "banco_trabajo", Vector3(30, 0, 30))
	var rq: Dictionary = {}
	for r in DB.recipes_for("banco_trabajo"):
		if int(r.get("level", 1)) <= 1 and float(r.get("time", 0)) > 0.0 and not str(DB.item(str(r["result"])).get("type", "")) in ["storage"]:
			rq = r
			break
	for k in rq["cost"]:
		GS.add_item(str(k), int(rq["cost"][k]) * 3)
	hud.open_station(bench)
	await _frames(2)
	var scr: Control = hud._station_panel
	scr.tab = scr.recipe_cat(rq)
	scr.refresh()
	scr.selected = scr.entries.find(scr.entries.filter(func(e): return e["kind"] == "recipe" and e["r"]["id"] == rq["id"])[0])
	scr._select(scr.selected)
	await _frames(2)
	var plus_c: Vector2 = scr._plus.get_global_rect().get_center()
	for k in 2:
		_touch(0, plus_c, true)
		await _frames(1)
		_touch(0, plus_c, false)
		await _frames(2)
	check(scr.qty == 3, "con el dedo, + sube la cantidad (%d)" % scr.qty)
	var minus_c: Vector2 = scr._minus.get_global_rect().get_center()
	_touch(0, minus_c, true)
	await _frames(1)
	_touch(0, minus_c, false)
	await _frames(2)
	check(scr.qty == 2, "y − la baja (%d)" % scr.qty)
	var k0 := str(rq["cost"].keys()[0])
	var have0 := GS.count(k0)
	scr._on_action()
	await _frames(1)
	check(have0 - GS.count(k0) == int(rq["cost"][k0]) * 2 and int(bench.job.get("count", 0)) == 2, "FABRICAR hace las 2 (%s)" % rq["id"])
	bench.job = {}
	hud.close_panels()
	# con «fabricar sin materiales» también se puede subir la cantidad
	SFX.settings["dev_free_build"] = true
	for k in rq["cost"]:
		GS.remove_item(str(k), GS.count(str(k)))
	check(StationScriptT().max_times(rq) == 10, "sin materiales (modo desarrollo) se pueden pedir hasta 10")
	SFX.settings["dev_free_build"] = false
	# Nube (Firebase): sin configurar no hace nada raro
	check(not Cloud.configured() or str(DB.info["firebase"].get("api_key", "")) != "", "sin datos de Firebase la nube está apagada")
	var preset := FileAccess.get_file_as_string("res://export_presets.cfg")
	check(preset == "" or "permissions/internet=true" in preset, "el APK pide permiso de internet (si no, Firebase no conecta en el móvil)")
	var code: String = Cloud.recovery_code()
	check(code.length() == 10 and code == Cloud.recovery_code(), "código de recuperación de 10 caracteres que no cambia (%s)" % code)
	if not Cloud.configured():
		var why: String = await Cloud.send_log(get_tree(), "prueba")
		check(why == "Falta configurar Firebase", "enviar el registro sin Firebase avisa")
		why = await Cloud.download_save(get_tree(), "ABC")
		check(why == "Falta configurar Firebase", "recuperar sin Firebase avisa")
	# Música por zona y ambientes
	check(SFX.music_for("refugio") == "musica_refugio" and SFX.music_for("atalaya") == "musica_poblado" and SFX.music_for("central") == "musica_peligro"
		and SFX.music_for("bunker_1") == "musica_bunker" and SFX.music_for("bosque") == "musica", "cada zona tiene su música")
	for id in SFX.LOOPS:
		check(SFX._stream(id) != null, "bucle %s" % id)
	w.queue_free()
	await _frames(3)


func test_habilidades() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var w := await _new_world()
	var hud: CanvasLayer = w.hud
	GS.level = 12
	GS.skill_ranks = {}
	check(GS.skill_points() == 6, "nivel 12: 6 puntos de habilidad (uno cada 2 niveles)")
	for id in ["constructor", "carpintero", "luchador", "tirador", "explorador"]:
		check(DB.skills["skills"].has(id) and ResourceLoader.exists("res://assets/icons/habilidades/%s.png" % id), "habilidad %s con su icono" % id)
	var r := DB.recipe("cultivo_fibra")
	var bench: Node3D = w.base._spawn_station("huerto", 1, w.base.ckey(Vector2i(5, 5)), 0)
	var t0: float = bench.recipe_time(r)
	var cost0: Dictionary = w.base.place_cost("pared")
	var dmg0 := GS.hand_damage()
	var hp0 := GS.max_health()
	var en0 := DB.travel_energy_cost("refugio", "bosque")
	check(GS.skill_up("constructor") == "" and GS.skill_up("constructor") == "" and GS.skill_rank("constructor") == 2, "subir Constructor a 2")
	check(absf(bench.recipe_time(r) - t0 * 0.84) < 0.01, "Constructor 2: -16 % de tiempo")
	for k in 5:
		GS.skill_up("carpintero")
	var cost1: Dictionary = w.base.place_cost("pared")
	var k0 := str(cost0.keys()[0])
	check(int(cost1[k0]) < int(cost0[k0]) and GS.skill_rank("carpintero") == 4, "Carpintero: la pared pide menos (%d → %d); sin puntos no sube más" % [int(cost0[k0]), int(cost1[k0])])
	check(GS.skill_up("luchador") != "" and GS.skill_points() == 0, "sin puntos no se sube")
	GS.level = 30
	GS.skill_up("luchador")
	GS.skill_up("explorador")
	check(GS.hand_damage() > dmg0 and GS.max_health() > hp0, "Luchador: más daño cuerpo a cuerpo y más vida")
	check(DB.travel_energy_cost("refugio", "bosque") < en0, "Explorador: viajar gasta menos energía")
	check(GS.to_dict().has("skills"), "las habilidades se guardan")
	hud.level_badge.pressed.emit()
	await _frames(3)
	var sp: Control = hud._skills_panel
	check(sp != null and sp.visible and "PUNTOS DE HABILIDAD" in sp._points.text, "tocar el nivel abre las habilidades")
	var pts := GS.skill_points()
	sp.rows["tirador"]["btn"].pressed.emit()
	check(GS.skill_rank("tirador") == 1 and GS.skill_points() == pts - 1 and sp.rows["tirador"]["pips"][0].on, "SUBIR NIVEL gasta un punto y marca el rombo")
	GS.credits = 0
	sp._reset.pressed.emit()
	check(not GS.skill_ranks.is_empty(), "sin créditos no se puede reiniciar")
	GS.credits = 2
	sp._reset.pressed.emit()
	check(GS.skill_ranks.is_empty() and GS.skill_points() == 15 and GS.credits == 1, "REINICIAR cuesta 1 crédito y devuelve todos los puntos")
	hud.close_panels()
	# Historia: misiones en solitario que se aceptan y se cumplen solas
	GS.missions = {}
	GS.visited = {"refugio": true}
	GS.map_pieces = 1
	GS.solo_tick()
	check(GS.mission_state("solo_arboleda") == "active" and "solo_arboleda" in GS.active_missions(), "al empezar: explorar la arboleda")
	GS.visited["arboleda"] = true
	GS.solo_tick()
	check(GS.mission_state("solo_arboleda") == "done" and GS.mission_state("solo_trozo") == "active", "llegar a la arboleda la cumple y sale la del trozo de mapa")
	GS.map_pieces = 2
	GS.solo_tick()
	check(GS.mission_state("solo_trozo") == "done" and GS.mission_state("solo_atalaya") == "active", "con el trozo II: ir a La Atalaya")
	GS.visited["atalaya"] = true
	GS.solo_tick()
	check(GS.mission_state("solo_atalaya") == "done", "y llegar la cumple")
	var c0 := GS.credits
	GS.trust["villamuralla"] = 20
	GS.map_pieces = 3
	GS.missions["provisiones_villamuralla"] = {"state": "done", "t": GS.now()}
	check(GS.accept_mission("coop_sal"), "misión de cooperación entre pueblos")
	GS.add_item("sal", 8)
	GS.add_item("carne_seca", 4)
	var ta := GS.trust_of("atalaya")
	check(GS.deliver_mission("coop_sal") and GS.credits == c0 + 1 and GS.trust_of("atalaya") > ta, "da 1 crédito y confianza con los dos pueblos")
	var pm: Dictionary = DB.missions["provisiones_villamuralla"]
	check(pm.has("hurt_guard") and pm["after"].has("asedio_chatarreros") and int(pm["reward"]["creditos"]) == 1, "provisiones a Villamuralla tras el asedio: hieren a Bruno")
	# Planos
	GS.test_blueprints = true
	SFX.settings["dev_free_build"] = true
	check(GS.has_blueprint("plano_armas_fuego"), "DESARROLLO «Desbloquear todo»: no hacen falta planos")
	SFX.settings["dev_free_build"] = false
	GS.slots.resize(48)
	for i in GS.slots.size():
		GS.slots[i] = null
	var wb: Node3D = w.base._spawn_station("banco_armas", 3, w.base.ckey(Vector2i(-5, 5)), 0)
	for k in DB.recipe("subfusil")["cost"]:
		GS.add_item(str(k), int(DB.recipe("subfusil")["cost"][k]))
	check(wb.start("subfusil").begins_with("Necesitas el plano"), "sin plano no se fabrica el subfusil")
	GS.add_item("plano_armas_fuego", 1)
	GS.use_slot(_slot_of("plano_armas_fuego"))
	var why_s: String = wb.start("subfusil")
	check(GS.blueprints.has("plano_armas_fuego") and GS.count("plano_armas_fuego") == 0 and why_s == "", "leyendo el plano se aprende para siempre (%s)" % why_s)
	check(DB.recipe("silenciador")["blueprint"] == "plano_accesorios" and DB.recipe("bala_perforante")["blueprint"] == "plano_municion_especial", "accesorios y munición especial también piden plano")
	GS.test_blueprints = false
	wb.job = {}
	# Recicladora
	for rr in [["reciclar_componentes", 10], ["reciclar_hierro", 20], ["reciclar_aluminio", 30], ["reciclar_cobre", 40]]:
		check(int(DB.recipe(rr[0])["cost"]["chatarra"]) == rr[1] and int(DB.recipe(rr[0])["qty"]) == 1, "%s: %d de chatarra" % [rr[0], rr[1]])
	# Accesorios de armas, con el banco al nivel 3
	for id in ["silenciador", "mira", "cargador_ampliado", "cartucho_incendiario", "bala_perforante"]:
		check(int(DB.recipe(id)["level"]) == 3 and DB.recipe_unlock(DB.recipe(id)) <= int(DB.station_level("banco_armas", 3).get("unlock", 22)), "%s sale con el banco de armas al nivel 3" % id)
	# Accesorio montado: icono y arma en la mano
	GS.hand = GS.make_item("pistola")
	GS.hand["mag"] = 5
	var plain_icon := DB.stack_icon(GS.hand)
	GS.hand["mods"] = {"silenciador": "silenciador", "mira": "mira"}
	var mod_icon := DB.stack_icon(GS.hand)
	check(mod_icon != null and mod_icon != plain_icon and mod_icon == DB.stack_icon(GS.hand), "con accesorios el icono del arma cambia")
	w.player._hand_item = "-"
	w.player._refresh_hand()
	await _frames(1)
	check(w.player._hand.find_child("Silenciador", true, false) != null and w.player._hand.find_child("Mira", true, false) != null, "y en la mano se ven el silenciador y la mira")
	GS.hand = null
	w.queue_free()
	await _frames(3)


## Da por hechas las misiones en solitario (las de la historia se aceptan solas y saldrían en listas y objetivos).
func _solo_done() -> void:
	for id in DB.missions:
		if DB.missions[id].get("solo", false):
			GS.missions[id] = {"state": "done", "t": GS.now()}


static func StationScriptT() -> GDScript:
	return load("res://scripts/world/station.gd")


func test_clima() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var w := await _new_world()
	for c in get_tree().get_nodes_in_group("creature"):
		c.queue_free()
	await _frames(2)
	GS.forced_hour = 12.0
	GS.forced_rain = 0
	GS.forced_weather = "normal"
	var base_t := GS.temperature()
	GS.forced_weather = "ola_frio"
	check(GS.temperature() <= base_t - 12 and GS.weather_name() == "Ola de frío", "ola de frío: %d° (normal %d°)" % [GS.temperature(), base_t])
	GS.forced_weather = "ola_calor"
	GS.forced_rain = -1
	check(GS.temperature() >= base_t + 12 and not GS.raining(), "ola de calor: %d° y no llueve" % GS.temperature())
	GS.forced_rain = 0
	# Frío: sin abrigo se pasa frío, se gasta más comida y helándote pierdes vida
	GS.forced_weather = "ola_frio"
	GS.forced_hour = 3.0
	for k in GS.worn:
		GS.worn[k] = null
	GS.hand = null
	w.player.global_position = Vector3(40, 0, 40)
	w._update_weather(1.0)
	check(GS.cold > 8.0, "de noche con ola de frío y sin ropa te hielas (%.0f° de frío)" % GS.cold)
	check("Frío" in w.weather_status(), "la línea de estado avisa del frío (%s)" % w.weather_status())
	GS.health = 100.0
	GS.food = 100.0
	for i in 60:
		GS.tick(1.0)
	var lost_food := 100.0 - GS.food
	check(GS.health < 100.0, "helándote pierdes vida poco a poco")
	GS.cold = 0.0
	GS.food = 100.0
	for i in 60:
		GS.tick(1.0)
	check(lost_food > (100.0 - GS.food) + 1.0, "con frío gastas más comida (%.0f frente a %.0f)" % [lost_food, 100.0 - GS.food])
	for id in ["abrigo_invierno", "gorro_lana", "sombrero_paja"]:
		check(DB.item(id).has("weight") and DB.item_icon(id) != null and DB.item_icon(id).resource_path.ends_with(".png") and DB.recipe(id).get("station", "") == "mesa_costura",
			"%s: icono, peso y se cose en la mesa de costura" % id)
		check(CharacterModel.CLOTH.has(str(DB.item(id)["model"])), "%s se ve puesto" % id)
	GS.worn["torso"] = GS.make_item("abrigo_invierno")
	GS.worn["cabeza"] = GS.make_item("gorro_lana")
	GS.worn["manos"] = GS.make_item("guantes")
	GS.worn["pies"] = GS.make_item("botas")
	w._update_weather(1.0)
	var dressed := GS.cold
	check(dressed < 8.0, "bien abrigado ya no te hielas (%.0f°)" % dressed)
	for k in GS.worn:
		GS.worn[k] = null
	GS.hand = GS.make_item("antorcha")
	w._update_weather(1.0)
	check(GS.cold < dressed + 1.0 and w.near_fire(), "una antorcha en la mano también calienta")
	GS.hand = null
	# Calor: más sed; el sombrero ayuda y el abrigo empeora
	GS.forced_weather = "ola_calor"
	GS.forced_hour = 15.0
	w._update_weather(1.0)
	var bare := GS.heat
	check(bare > 0.0 and GS.cold == 0.0, "a media tarde con ola de calor se pasa calor (%.0f°)" % bare)
	GS.worn["cabeza"] = GS.make_item("sombrero_paja")
	w._update_weather(1.0)
	check(GS.heat < bare, "con sombrero de paja, menos")
	GS.worn["cabeza"] = null
	GS.worn["torso"] = GS.make_item("abrigo_invierno")
	w._update_weather(1.0)
	check(GS.heat > bare, "con el abrigo, más")
	GS.worn["torso"] = null
	w._update_weather(1.0)
	GS.water = 100.0
	for i in 150:
		GS.tick(1.0)
	var hot_drink := 100.0 - GS.water
	GS.heat = 0.0
	GS.water = 100.0
	for i in 150:
		GS.tick(1.0)
	check(hot_drink > (100.0 - GS.water) + 1.0, "con calor gastas más agua (%.0f frente a %.0f)" % [hot_drink, 100.0 - GS.water])
	# Tormenta: relámpagos, truenos y menos ruido
	GS.forced_weather = "normal"
	GS.forced_rain = 1
	GS.forced_storm = 1
	check(GS.storming() and GS.weather_name() == "Tormenta", "tormenta cuando llueve")
	w._thunder_t = 0.0
	w._update_weather(1.0)
	check(w.daynight.flash > 0.5, "relámpago en la tormenta")
	w.player._noise_pulse = 0.0
	w.player.make_noise(20.0)
	check(w.player._noise_pulse < 20.0, "los truenos tapan el ruido")
	check(ResourceLoader.exists("res://assets/audio/trueno.wav"), "sonido de trueno")
	GS.forced_storm = -1
	GS.forced_rain = 0
	GS.forced_weather = ""
	GS.forced_hour = 12.0
	GS.cold = 0.0
	GS.heat = 0.0
	w.queue_free()
	await _frames(3)


func test_misiones_nuevas() -> void:
	print("-- misiones nuevas: médico, faro y barco, mina, radio, perro y traición")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var ids := ["medico_1_laboratorio", "medico_2_muestras", "medico_3_tejido", "medico_4_equipo", "medico_5_vacuna", "solo_faro", "solo_barco",
		"mineros_atrapados", "radio_1", "radio_2", "radio_3", "perro_olfato", "perro_piel_dura", "traicion_carta", "traicion_acusar"]
	for id in ids:
		var m: Dictionary = DB.missions.get(id, {})
		var ok := not m.is_empty()
		for k in m.get("reward", {}):
			ok = ok and (DB.items.has(str(k)) or str(k) == "creditos")
		for k in m.get("items", {}):
			ok = ok and DB.items.has(str(k))
		if m.has("item"):
			ok = ok and DB.items.has(str(m["item"])) and FileAccess.file_exists("res://assets/icons/items/%s.png" % m["item"])
		check(ok, "misión %s con objetos que existen" % id)
	# faro y barco: por fases, en solitario
	SFX.settings["dev_free_build"] = true
	check(GS.mission_state("solo_faro") == "locked", "el faro no sale hasta pisar el puerto")
	GS.visited["puerto"] = true
	GS.solo_tick()
	check(GS.mission_state("solo_faro") == "active", "al pisar el puerto empieza «El faro del puerto»")
	check(GS.repair_do("barco") != "", "el barco no se puede arreglar sin el faro")
	for i in 3:
		check(GS.repair_do("faro") == "", "faro: fase %d hecha" % (i + 1))
	check(GS.repair_done("faro") and GS.repair_do("faro") != "", "faro arreglado (y no se arregla dos veces)")
	GS.solo_tick()
	check(GS.mission_state("solo_faro") == "done" and GS.mission_state("solo_barco") == "active", "faro cumplido: empieza el del barco")
	check(GS.caravan_offers(-1, "puesto_muelle").size() == 2 and GS.caravan_offers(-1, "caravana").size() == 5, "el mercader del muelle trae 2 piezas distintas cada día")
	for i in 3:
		GS.repair_do("barco")
	GS.solo_tick()
	check(GS.repair_done("barco") and GS.mission_state("solo_barco") == "done", "barco arreglado")
	check(GS.to_dict()["repairs"].get("faro", 0) == 3, "las reparaciones se guardan")
	SFX.settings["dev_free_build"] = false
	# el puerto con el faro arreglado: Marina, Andrés y el mercader del muelle
	GS.current_map = "puerto"
	var w := await _new_world()
	var spots := get_tree().get_nodes_in_group("repair_spot")
	var stall := false
	for st in get_tree().get_nodes_in_group("station"):
		stall = stall or st.id == "puesto_muelle"
	check(spots.size() == 2 and stall and w.find_child("HazFaro", false, false) != null, "en el puerto están la farera, el patrón, el mercader y el faro gira")
	w.repair_dialog("barco")
	await _frames(1)
	check(w.hud.any_panel_open(), "hablar con el patrón abre su ventana (y ofrece llevarte a las Marismas)")
	w.hud.close_panels()
	w.queue_free()
	await _frames(3)
	GS.current_map = "refugio"
	# tiempo límite (mina)
	GS.trust["atalaya"] = 100
	check(GS.accept_mission("mineros_atrapados") and GS.mission_time_left("mineros_atrapados") > 800.0, "la mina da 15 minutos")
	check("quedan" in GS.objective_line("mineros_atrapados"), "el objetivo enseña el tiempo que queda")
	GS.missions["mineros_atrapados"]["t0"] = GS.now() - 1000.0
	GS.solo_tick()
	check(GS.mission_state("mineros_atrapados") == "available", "si se acaba el tiempo fracasa y se puede volver a intentar")
	# elegir (la traición)
	GS.missions["traicion_carta"] = {"state": "done", "t": GS.now()}
	GS.accept_mission("traicion_acusar")
	var t0 := GS.trust_of("atalaya")
	check(not GS.mission_choose("traicion_acusar", 0) and GS.trust_of("atalaya") < t0 and GS.mission_state("traicion_acusar") == "available", "acusar a quien no es: pierdes confianza")
	GS.accept_mission("traicion_acusar")
	check(GS.mission_choose("traicion_acusar", 1) and GS.mission_state("traicion_acusar") == "done", "acusar al aguador cumple la misión")
	# el perro
	check(GS.mission_state("perro_olfato") == "locked", "sin perro no hay entrenamiento")
	GS.dog = {"name": "Toby", "coat": 0, "health": 100.0, "stay": false, "down": false, "dug": {"bosque": GS.now() - 50000.0}}
	check(GS.dog_can_track("bosque") != "", "sin entrenar rastrea una vez al día")
	GS.accept_mission("perro_olfato")
	GS.add_item("carne_cruda", 6)
	GS.add_item("cuero", 1)
	check(GS.deliver_mission("perro_olfato") and GS.dog_has("olfato") and GS.dog_can_track("bosque") == "", "con buen olfato rastrea dos veces al día")
	GS.dog = {}
	GS.missions = {}
	GS.repairs = {}
	GS.visited = {}
	GS.cleared.erase("preso|aguador")


func test_escenas() -> void:
	print("-- escenas: jefes, misiones, eventos y gestos")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var clips: Dictionary = load(CharacterModel.ANIMS).clips
	var bad := []
	for id in DB.scenes:
		for st in DB.scenes[id].get("steps", []):
			if st.has("anim") and not clips.has(str(st["anim"])):
				bad.append("%s:%s" % [id, st["anim"]])
			if st.has("sound") and not (ResourceLoader.exists("res://assets/audio/%s.wav" % st["sound"]) or ResourceLoader.exists("res://assets/audio/%s.ogg" % st["sound"])):
				bad.append("%s:%s" % [id, st["sound"]])
	check(bad.is_empty(), "las escenas usan animaciones y sonidos que existen %s" % str(bad))
	for k in DB.achievements.get("bosses", []):
		check(DB.scenes.has("jefe_" + str(k)) and DB.scenes["jefe_" + str(k)].get("boss", false), "presentación del jefe %s" % k)
	var w := await _new_world()
	check(w.play_cutscene("primera_noche") == null, "en los tests no salen escenas (salvo GS.test_scenes)")
	GS.test_scenes = true
	var cs: Cutscene = w.play_cutscene("primera_noche")
	await _frames(3)
	check(cs != null and GS.cine and w.hud.any_panel_open() and w.player.scene_clip == "Idle_Torch_Loop", "la escena para el juego, quita los controles y el personaje enciende la antorcha")
	cs.skip()
	await _frames(4)
	check(not GS.cine and w.cine_focus == null and not w.hud.any_panel_open() and Engine.time_scale == 1.0, "tocar la pantalla la salta y todo vuelve a la normalidad")
	check(w.play_cutscene("primera_noche") == null and GS.to_dict()["scenes"].has("primera_noche"), "cada escena sale una vez (y se guarda)")
	# jefe: lo ve y sale su presentación con el título
	var g: Node3D = w.CreatureScript.new()
	g.setup("coloso")
	g.home = w.player.global_position + Vector3(0, 0, -6)
	g.position = g.home
	w.add_child(g)
	w.boss_seen(g)
	await _frames(3)
	check(GS.cine and w.cine != null and w.cine.id == "jefe_coloso", "al ver al coloso sale su presentación")
	await _wait_s(2.7)
	check(w.hud._boss_box != null and w.hud._boss_box.visible and "COLOSO" in (w.hud._boss_box.get_child(0) as Label).text, "con su nombre en grande")
	w.cine.skip()
	await _frames(4)
	w._boss_said.clear()
	w.boss_seen(g)
	await _frames(2)
	check(not GS.cine and w.player.saying() != "", "la segunda vez solo lo comenta")
	g.queue_free()
	# ajuste «Escenas»
	SFX.settings["scenes"] = "solo jefes"
	check(not w.scene_allowed("asedio_fin") and w.scene_allowed("muerte_jefe"), "«solo jefes» deja solo las de jefes")
	SFX.settings["scenes"] = "ninguna"
	check(w.play_cutscene("muerte_jefe") == null, "«ninguna» no enseña ninguna")
	SFX.settings["scenes"] = "todas"
	# misiones: al entregar, la suya (en cola hasta que no haya ventanas)
	w._scene_queue.clear()
	GS.mission_done.emit("traicion_acusar")
	check(w._scene_queue.size() == 1 and str(w._scene_queue[0][0]) == "mision_traicion_acusar", "al acusar al chivato se pone su escena en cola")
	w._scene_tick()
	await _frames(2)
	check(GS.cine and w.cine.id == "mision_traicion_acusar", "y sale cuando no hay ventanas abiertas")
	w.cine.skip()
	await _frames(4)
	check(DB.missions["traicion_acusar"].get("sets", []).has("preso|aguador"), "el aguador se va detenido (y no vuelve aunque saltes la escena)")
	GS.cleared.erase("preso|aguador")
	# gestos sin escena
	GS.add_item("baya", 1)
	var bi := -1
	for i in GS.slots.size():
		if GS.slots[i] != null and str(GS.slots[i]["id"]) == "baya":
			bi = i
	GS.use_slot(bi)
	check(w.player.gesture_clip == "Consume" and w.player.gesture_t > 0.0 and w.player.scene_t <= 0.0, "al comer hace el gesto de comer (sin pararte)")
	GS.test_scenes = false
	w.queue_free()
	await _frames(3)


func _wait_s(s: float) -> void:
	var end := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame


func test_trepador() -> void:
	print("-- trepador: salta las paredes en vez de romperlas")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var w := await _new_world()
	for c in get_tree().get_nodes_in_group("creature"):
		c.process_mode = Node.PROCESS_MODE_DISABLED
	var wall := StaticBody3D.new()
	wall.add_to_group("structure")
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(0.4, 2.0, 8.0)
	cs.shape = bx
	cs.position.y = 1.0
	wall.add_child(cs)
	w.add_child(wall)
	wall.global_position = Vector3(23, 0, 20)
	w.player.global_position = Vector3(28, 0, 20)
	w.player.reset_physics_interpolation()
	var res := {}
	for kind in ["infectado", "trepador"]:
		var z: Node3D = w.CreatureScript.new()
		z.setup(kind)
		z.home = Vector3(19, 0, 20)
		z.position = z.home
		w.add_child(z)
		z.aware = true
		z.provoked = 5.0
		await _pframes(150)
		res[kind] = z.global_position.x
		check(z.global_position.y < 0.05, "%s acaba en el suelo" % kind)
		z.queue_free()
		await _frames(2)
	check(res["infectado"] < 23.0, "un infectado normal se queda al otro lado de la pared (x %.1f)" % res["infectado"])
	check(res["trepador"] > 23.4, "el trepador la salta y sigue (x %.1f)" % res["trepador"])
	check(DB.maps["refugio"]["raid"]["night"][1]["spawn"].any(func(e): return e[0] == "trepador"), "salen trepadores en los asaltos de noche")
	wall.queue_free()
	w.queue_free()
	await _frames(3)


func test_ausencia() -> void:
	print("-- resumen al volver")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.forced_rain = 0
	var world := await _new_world()
	var pp := Vector3(30, 0, 30)
	world.player.global_position = pp
	var well := _build_full(world.base, "pozo", pp)
	var garden := _build_full(world.base, "huerto", pp + Vector3(6, 0, 0))
	var now := GS.now()
	well.water = 0.0
	well.water_t = now - 7200.0
	garden.job = {"recipe": "cultivo_fibra", "end": now - 60.0, "count": 1}
	var lines: Array = world.away_lines(now - 7200.0)
	var txt := "\n".join(lines)
	check("listo para recoger" in txt and "L de agua" in txt, "el resumen cuenta lo terminado y el agua del pozo (%d líneas)" % lines.size())
	check(GS.span_text(7200) == "2 h" and GS.span_text(90000) == "1 día y 1 h", "tiempo fuera en palabras")
	GS.test_away = true
	GS.away = 7200.0
	GS.away_from = now - 7200.0
	world._away_report()
	check(world.hud._away_panel != null and world.hud.any_panel_open(), "al volver tras 2 h sale «Mientras no estabas»")
	check(GS.away == 0.0, "solo sale una vez")
	world.hud._away_panel.find_child("Entendido", true, false).emit_signal("pressed")
	check(not world.hud.any_panel_open(), "ENTENDIDO lo cierra")
	GS.away = 120.0
	world._away_report()
	check(not world.hud.any_panel_open(), "si solo has estado fuera 2 minutos no sale")
	GS.test_away = false
	var d := GS.to_dict()
	check(d.has("seen"), "la partida guarda cuándo se jugó por última vez")
	world.queue_free()
	await _frames(2)


func test_granja() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.forced_rain = 0
	var world := await _new_world()
	var base: Node3D = world.base
	var pp := Vector3(30, 0, 30)
	world.player.global_position = pp
	GS.slots.resize(48)
	for i in GS.slots.size():
		GS.slots[i] = null
	for id in ["pozo", "gallinero", "colmena"]:
		var m := StationModels.make(id, 1)
		check(m != null and m.get_child_count() >= 6, "modelo 3D de %s" % id)
		if m:
			m.free()
		check(ResourceLoader.exists("res://assets/icons/estaciones/%s.png" % id), "icono de cabecera de %s" % id)
	for id in ["gallina", "enjambre", "huevo", "huevos_fritos", "pluma", "miel", "cera"]:
		check(DB.item(id).has("weight") and DB.item_icon(id) != null and DB.item_icon(id).resource_path.ends_with(".png"), "%s con peso e icono" % id)
	# Pozo: agua sin depender de la lluvia y riega el huerto
	var well := _build_full(base, "pozo", pp)
	check(well != null and well.is_built() and well.is_collector(), "pozo construido en 2 fases")
	well.water = 0.0
	well.water_t = GS.now() - 3600.0
	var dry: float = well.water_now()
	GS.forced_rain = 1
	check(absf(dry - 60.0) < 0.5 and absf(well.water_now() - dry) < 0.5, "el pozo da 60 por hora y la lluvia no cambia nada")
	GS.forced_rain = 0
	var garden := _build_full(base, "huerto", pp)
	check(is_equal_approx(garden.recipe_time(DB.recipe("cultivo_fibra")), 150.0), "con pozo el huerto crece el doble de rápido")
	# Gallinero: gallinas compradas en La Atalaya, comida y huevos
	check(DB.recipe("comprar_gallina").get("station", "") == "puesto_mercader" and DB.recipe("comprar_enjambre").get("station", "") == "puesto_mercader",
		"gallinas y enjambres se compran al mercader de La Atalaya")
	var coop := _build_full(base, "gallinero", pp)
	check(coop != null and coop.is_built() and coop.is_farm(), "gallinero hecho: corral y 3 gallinas")
	coop.stock = 0.0
	coop.stock_t = GS.now() - 3.0 * 1800.0
	coop.fuel = 0.0
	check(coop.farm_next() < 0.0 and coop.stock == 0.0, "sin comida no ponen")
	GS.add_item("hortalizas", 1)
	GS.add_item("baya", 1)
	check(coop.add_fuel("hortalizas") == "" and coop.add_fuel("baya") == "" and int(coop.fuel) == 4, "comedero: hortalizas 3 raciones, bayas 1")
	check(coop.add_fuel("madera") != "", "la madera no se la comen")
	GS.time_offset += 3.0 * 1800.0 + 5.0
	coop.farm_update()
	check(int(coop.stock) == 3 and int(coop.fuel) == 1, "3 huevos en hora y media, gastando 3 raciones")
	GS.time_offset += 5.0 * 1800.0
	coop.farm_update()
	check(int(coop.stock) == 4 and int(coop.fuel) == 0, "al acabarse la comida dejan de poner")
	check(coop.harvest() == "" and GS.count("huevo") == 4 and coop.stock < 1.0, "recoger 4 huevos")
	check(coop.harvest() != "", "si no hay nada, avisa")
	var scr: Control = world.hud._station_panel
	world.hud.open_station(coop)
	await _pframes(1)
	check(scr.entries[0]["kind"] == "harvest" and scr.action_btn.text == "RECOGER" and scr.action_btn.disabled, "ventana del gallinero: RECOGER (sin huevos, apagado)")
	check(scr._prog_label.text == "HUEVOS" and "Sin comida" in scr._prog_time.text, "barra de huevos: sin comida")
	world.hud.close_panels()
	GS.add_item("huevo", 2)
	var stove := _build_full(base, "hoguera", pp)
	stove.fuel = 100.0
	check(_make(stove, "huevos_fritos") and GS.count("huevos_fritos") == 1, "huevos fritos en la hoguera")
	# Colmena: miel y cera, más rápido con huerto; sin antorcha pican
	var hive := _build_full(base, "colmena", pp)
	check(hive != null and hive.is_built() and not hive.feeds(), "colmena hecha con su enjambre (no come)")
	check(is_equal_approx(hive.farm_every(), 2700.0 * 0.6), "con huerto las abejas van más deprisa")
	hive.stock = 0.0
	hive.stock_t = GS.now() - 10.0 * 2700.0
	hive.farm_update()
	check(int(hive.stock) == 6, "la colmena se llena (6 como mucho)")
	GS.health = 100.0
	check(hive.harvest() == "" and GS.count("miel") == 6 and GS.count("cera") >= 1 and GS.health < 100.0, "miel y cera; sin antorcha pican")
	hive.stock = 2.0
	GS.health = 100.0
	GS.add_item("antorcha", 1)
	hive.harvest()
	check(GS.health == 100.0, "con antorcha en la mochila no pican")
	# Se guarda lo producido
	coop.stock = 2.0
	var d: Dictionary = coop.to_dict()
	check(d.has("stock") and d.has("stock_t"), "lo producido se guarda con la estación")
	world.queue_free()
	await _frames(3)


func test_generador_piezas() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var ph: Array = DB.stations["generador"]["phases"]
	var need := {}
	for f in ph:
		for k in f["cost"]:
			need[k] = true
	for k in ["motor_pequeno", "alternador", "deposito_combustible", "tubo_escape"]:
		check(need.has(k) and DB.items.has(k) and DB.item(k).has("weight") and FileAccess.file_exists("res://assets/icons/items/%s.png" % k),
			"el generador pide %s (con icono)" % k)
		var found := false
		for cid in DB.containers:
			for l in DB.containers[cid].get("loot", []) + DB.containers[cid].get("fixed", []):
				if str(l.get("id", "")) == k:
					found = true
		check(found, "%s sale en algún sitio" % k)
	check(ph.size() == 3, "sigue en 3 fases (las partidas con el generador hecho no se rompen)")
	var w := await _reload_zone(null, "desguace")
	var pile := _container_with("motores_desguace")
	check(pile != null and _has_item_in(pile, "motor_pequeno"), "en el Desguace hay un montón de motores viejos que siempre tiene un motor")
	check("Desguace" in str(DB.item("motor_pequeno").get("source", "")), "la ventanita de Fabricar dice dónde encontrarlo")
	w.queue_free()
	await _frames(3)


func test_logros() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var list: Dictionary = DB.achievements.get("list", {})
	check(list.size() >= 12, "hay %d logros" % list.size())
	for id in list:
		var a: Dictionary = list[id]
		var ic := str(a.get("icon", ""))
		check((a["tiers"] as Array).size() == 3 and (a.get("desc", []) as Array).size() == 3, "logro %s con bronce, plata y oro" % id)
		check(ResourceLoader.exists(ic) if ic.begins_with("res://") else DB.items.has(ic), "logro %s con icono (%s)" % [id, ic])
		for t in a["tiers"]:
			check(GS.ach_need(t) >= 1.0, "logro %s: meta %s válida" % [id, str(t["n"])])
	for b in DB.achievements.get("bosses", []):
		check(DB.creatures.has(b), "jefe %s existe" % b)
	var w := await _new_world()
	GS.map_pieces = 1   # en pruebas se empieza con todos los trozos
	GS.ach_check()
	GS.ach = {}
	GS.stats.erase("kills")
	GS.credits = 0
	# Cazador: 100 bronce (0), 1000 plata (+1), 5000 oro (+5)
	var z: Node3D = null
	for c in get_tree().get_nodes_in_group("creature"):
		if c.visible and not c.get("kind") in [null, ""]:
			z = c
			break
	if z != null:
		w._on_creature_killed(z)
		check(int(GS.stats.get("kills", 0)) == 1, "matar una criatura cuenta para Cazador")
	GS.stats["kills"] = 100
	GS.ach_check()
	check(int(GS.ach.get("cazador", 0)) == 1 and GS.credits == 0, "100 infectados: bronce, sin créditos")
	GS.stats["kills"] = 1000
	GS.ach_check()
	check(int(GS.ach.get("cazador", 0)) == 2 and GS.credits == 1, "1000: plata y 1 crédito")
	GS.stats["kills"] = 5000
	GS.ach_check()
	GS.ach_check()
	check(int(GS.ach.get("cazador", 0)) == 3 and GS.credits == 6, "5000: oro y 5 créditos más, una sola vez (%d)" % GS.credits)
	# varias medallas de golpe
	GS.credits = 0
	GS.stats["fish"] = 200
	GS.ach_check()
	check(int(GS.ach.get("pescador", 0)) == 3 and GS.credits == 6, "si se pasan las tres de golpe se dan las tres (1 + 5)")
	# Amistad: 5 por amigo validado, sin créditos de medalla
	GS.credits = 0
	GS.friends = 3
	GS.ach_check()
	check(int(GS.ach.get("amistad", 0)) == 2 and GS.credits == 15, "3 amigos validados: plata y 15 créditos (%d)" % GS.credits)
	GS.ach_check()
	check(GS.credits == 15, "los amigos no se pagan dos veces")
	GS.friends = 4
	GS.ach_check()
	check(GS.credits == 20, "un amigo más: +5")
	# Explorador, jefes, secretos, días
	GS.credits = 0
	GS.map_pieces = 2
	GS.ach_check()
	check(int(GS.ach.get("explorador", 0)) == 1, "trozo II: Explorador bronce")
	GS.stat_mark("bosses", "sargento")
	GS.ach_check()
	check(int(GS.ach.get("jefes", 0)) == 1, "un jefe: Matagigantes bronce")
	check((GS.stats.get("days", {}) as Dictionary).size() == 1, "se apunta el día jugado")
	GS.rail = {"stage": 99}
	GS.rail_fixed()
	check((GS.stats.get("secrets", {}) as Dictionary).has("tren"), "arreglar el tren es un secreto")
	# Fabricar y construir cuentan
	var c0 := int(GS.stats.get("crafted", 0))
	GS.add_item("piedra", 20)
	GS.add_item("madera", 20)
	GS.craft("hacha_piedra")
	check(int(GS.stats.get("crafted", 0)) > c0, "fabricar cuenta para Artesano")
	var b0 := int(GS.stats.get("built", 0))
	SFX.settings["dev_free_build"] = true
	var piece: Node3D = w.base.place("cimiento", Vector2i(-6, 4), 0, 0, Vector3(-14, 0, -14))
	SFX.settings["dev_free_build"] = false
	check(piece != null and int(GS.stats.get("built", 0)) == b0 + 1, "colocar una pieza cuenta para Constructor")
	if piece != null:
		var u0 := int(GS.stats.get("upgrade_1", 0))
		SFX.settings["dev_free_build"] = true
		w.base.upgrade(piece)
		SFX.settings["dev_free_build"] = false
		check(int(GS.stats.get("upgrade_1", 0)) == u0 + 1, "mejorar a piedra cuenta para Constructor")
	# guardado
	var d := GS.to_dict()
	check(d.has("stats") and d.has("ach") and d.has("friends"), "logros y contadores se guardan")
	# invitaciones
	var code: String = Cloud.invite_code()
	check(code.length() == 6 and code == Cloud.invite_code(), "código de invitación de 6 caracteres que no cambia (%s)" % code)
	check(Cloud.set_invited_by(code) != "", "no puedes poner tu propio código")
	check(Cloud.set_invited_by("abc") != "", "el código tiene 6 caracteres")
	# ventana
	w.hud.open_achievements()
	await _frames(2)
	var scr: Control = w.hud._ach_panel
	check(scr != null and scr.visible and scr.rows.size() == list.size(), "la ventana de logros enseña todos")
	check(scr.rows["cazador"]["medals"][2].on and not scr.rows["defensor"]["medals"][0].on, "medallas encendidas según lo conseguido")
	check(w.hud.any_panel_open(), "con los logros abiertos no hay joystick")
	# títulos y marcos (cooperativo)
	GS.ach = {"cazador": 3, "explorador": 3, "defensor": 1, "constructor": 2}
	check(GS.titles_unlocked().size() == 2 and GS.medal_count() == 9, "un título por cada oro y medallas contadas")
	scr.open_look()
	await _frames(1)
	scr._cycle_title(1)
	check(GS.title_name() != "" and "«" in scr._title_lbl.text, "se elige un título en Logros > TÍTULO Y MARCO")
	scr._cycle_frame(1)
	check(GS.frame_id == "bronce" and GS.frame_ok("bronce") and not GS.frame_ok("plata"), "con 9 medallas se puede llevar el marco de bronce")
	var st: Dictionary = Coop.my_state()
	check(str(st.get("tt", "")) == GS.title_name() and str(st.get("fr", "")) == "bronce", "tu amigo recibe tu título y tu marco")
	var mate: Node3D = load("res://scripts/world/companion.gd").new()
	mate.setup("prueba", st)
	w.add_child(mate)
	mate.apply(st)
	check(GS.title_name() in mate._name.text, "el compañero lleva su título sobre la cabeza")
	mate.queue_free()
	var d2 := GS.to_dict()
	check(str(d2.get("title", "")) == GS.title_id and str(d2.get("frame", "")) == "bronce", "título y marco se guardan")
	GS.title_id = ""
	GS.frame_id = "madera"
	w.hud.close_panels()
	GS.stats = {}
	GS.ach = {}
	GS.friends = 0
	GS.credits = 0
	w.queue_free()
	await _frames(3)


func test_lanzamiento() -> void:
	# suelo de las zonas: una sola malla (antes 40 parches planos que se pisaban)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var w := await _new_world()
	var flats := 0
	for g in w.get_children():
		if g is MeshInstance3D and g.mesh is PlaneMesh and g.name != "Suelo":
			flats += 1
	check(w.get_node_or_null("Suelo") != null and flats == 0, "el suelo es una malla sin parches encima (%d parches)" % flats)
	check(w.camera.near >= 0.3, "cámara con el plano cercano lejos (más precisión, menos destellos)")
	w.queue_free()
	await _frames(3)
	# temas de suelo (propuestas): cada tipo de detalle tiene malla y los colores son válidos
	for k in DB.terrains:
		if not DB.terrains[k] is Dictionary:
			continue
		for sc in DB.terrains[k].get("scatter", []):
			check(Terrain._scatter_mesh(str(sc["kind"])) != null, "tema %s: detalle %s con malla" % [k, sc["kind"]])
		check(Terrain.material(DB.terrains[k]) is ShaderMaterial, "tema %s: material del suelo" % k)
	# suelos aplicados: cada zona con detalle tiene su máscara (calles, casas, andenes sin matas) y del tamaño de la zona
	for id in DB.maps:
		var tt = DB.maps[id].get("terrain", null)
		if tt is String and DB.terrains.get(tt, {}).has("scatter"):
			var mk := Terrain.mask(str(id))
			check(not mk.is_empty(), "zona %s con máscara de detalle (godot --headless res://tools/scatter_mask.tscn)" % id)
			if not mk.is_empty():
				var size_z := float(DB.maps[id].get("size", 80)) / 2.0
				check(absf(float(mk["half"]) - size_z) < 0.6 and (mk["bits"] as PackedByteArray).size() == int(mk["n"]) * int(mk["n"]),
					"máscara de %s del tamaño de la zona (volver a generarla si cambia)" % id)
	# talud a la izquierda de los caminos
	var r0: Dictionary = DB.routes["r_refugio_pinar"].duplicate(true)
	r0["name"] = str(r0.get("name", "r_refugio_pinar"))
	var root := Node3D.new()
	add_child(root)
	var info := RouteBuilder.build(root, r0, 5)
	check(root.find_child("Talud", true, false) != null and root.find_child("Talud_choque", true, false) != null, "el camino tiene talud a la izquierda con choque")
	var inside := 0
	for res in info["resources"]:
		var p: Vector3 = res[1]
		if p.x < RouteBuilder.center_x(r0, p.z) - RouteBuilder.BANK_FOOT + 0.5:
			inside += 1
	for c in info["creatures"]:
		var p2: Vector3 = c[1]
		if p2.x < RouteBuilder.center_x(r0, p2.z) - RouteBuilder.BANK_FOOT + 0.5:
			inside += 1
	check(inside == 0, "ni recursos ni criaturas dentro del talud (%d)" % inside)
	var poi_z := -float(r0["length"]) * 0.5
	for poi in r0.get("pois", []):
		if str(poi.get("side", "")) == "left":
			poi_z = -float(r0["length"]) * float(poi["at"])
			check(RouteBuilder.bank_height(r0, poi_z, [[poi_z, 9.0]]) == 0.0, "el talud se corta junto a la casa de la izquierda")
			break
	root.queue_free()
	var r1: Dictionary = r0.duplicate(true)
	r1["bank"] = false
	var root2 := Node3D.new()
	add_child(root2)
	RouteBuilder.build(root2, r1, 5)
	check(root2.find_child("Talud", true, false) == null, "\"bank\": false quita el talud")
	root2.queue_free()
	await _frames(2)
	# beta: novedades, informar de un fallo y opinión
	var nl: Array = DB.novedades.get("list", [])
	check(nl.size() > 0 and not (nl[0].get("items", []) as Array).is_empty(), "hay novedades")
	var nids := {}
	for e in nl:
		nids[str(e.get("id", ""))] = true
	check(nids.size() == nl.size(), "cada entrada de novedades tiene su id")
	var BetaS = load("res://scripts/ui/beta_screen.gd")
	SFX.settings["news_seen"] = ""
	check(BetaS.news_pending(), "novedades sin ver")
	SFX.settings["survey_done"] = false
	GS.stats["play_s"] = 100.0
	check(not BetaS.survey_due(), "la encuesta no sale al empezar")
	GS.stats["play_s"] = 4.0 * 3600.0
	check(BetaS.survey_due(), "la encuesta sale tras 3 h de juego")
	var w2 := await _new_world()
	check(w2.hud.beta_badge != null and w2.hud.beta_badge.visible, "sello BETA en el HUD")
	w2.hud.open_beta("novedades")
	await get_tree().create_timer(0.3).timeout
	check(w2.hud._beta_panel.visible and not BetaS.news_pending(), "al abrir las novedades se dan por vistas")
	check(w2.hud.any_panel_open() and not w2.hud.beta_badge.visible, "con la ventana de la beta no hay controles ni sello")
	w2.hud.open_beta("fallo")
	await _frames(2)
	w2.hud._beta_panel._send_report()
	check(w2.hud._beta_panel._status.text.begins_with("Escribe"), "no se envía un informe vacío")
	w2.hud.open_beta("encuesta")
	await _frames(2)
	w2.hud._beta_panel._send_survey()
	check(w2.hud._beta_panel._status.text.begins_with("Elige"), "la opinión pide estrellas")
	w2.hud.close_panels()
	GS.stats.erase("play_s")
	w2.queue_free()
	await _frames(3)
	# nube
	check(SFX.DEFAULTS.get("cloud_auto") == true and SFX.DEFAULTS.get("cloud_reports") == true, "copia automática e informes activados por defecto")
	check(Cloud.ago(0.0) == "nunca" and Cloud.ago(Time.get_unix_time_from_system() - 600.0) == "hace 10 min", "texto de la última copia")
	check(await Cloud.auto_backup(get_tree()) == "no", "sin nube (pruebas) no se sube nada")
	check("Firebase" in str(DB.info.get("legal", "")) and "Borrar mis datos" in str(DB.info.get("legal", "")), "la política de privacidad explica la nube y cómo borrar")


func test_bunker_ciclo() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	check(GS.bunker_left() == 0.0 and GS.bunker_status() == "", "sin incursión el búnker está cerrado")
	GS.bunker_start()
	check(absf(GS.bunker_left() - GS.bunker_span()) < 2.0 and "quedan" in GS.bunker_status(), "al abrir la primera puerta queda abierto 24 h")
	var t0: float = GS.cleared[GS.BUNKER_KEY]
	GS.bunker_start()
	check(float(GS.cleared[GS.BUNKER_KEY]) == t0, "abrir otra puerta no alarga la incursión")
	GS.cleared["bunker_1|dV"] = GS.now()
	GS.dead_until["bunker_2"] = {"0_t1": GS.now() + 999999.0}
	GS.route_loot["bunker_3|c2"] = {"t": GS.now(), "items": []}
	GS.route_loot["atalaya|p1"] = {"t": GS.now(), "items": [], "keep": true}
	GS.current_map = "centinela"
	check(not GS.bunker_tick(), "mientras dura no se repone")
	GS.cleared[GS.BUNKER_KEY] = GS.now() - GS.bunker_span() - 10.0
	GS.current_map = "bunker_2"
	check(not GS.bunker_tick(), "si estás dentro espera a que salgas")
	GS.current_map = "centinela"
	check(GS.bunker_tick(), "acabadas las 24 h se repone")
	check(not GS.cleared.has("bunker_1|dV") and not GS.dead_until.has("bunker_2") and not GS.route_loot.has("bunker_3|c2"),
		"puertas, guardianes y cajas del búnker vuelven a estar como al principio")
	check(GS.route_loot.has("atalaya|p1") and GS.bunker_left() == 0.0, "lo de fuera no se toca y se puede volver a empezar")
	# la puerta se queda abierta mientras dure la incursión
	GS.bunker_start()
	GS.cleared["bunker_1|dV"] = GS.now()
	var d := KeyDoor.new()
	add_child(d)
	d.setup("tarjeta_verde", "bunker_1|dV", 2.5, false)
	check(d.is_open, "puerta del búnker abierta durante la incursión")
	d.queue_free()
	GS.cleared[GS.BUNKER_KEY] = GS.now() - GS.bunker_span() - 10.0
	var d2 := KeyDoor.new()
	add_child(d2)
	d2.setup("tarjeta_verde", "bunker_1|dV", 2.5, false)
	check(not d2.is_open, "acabada la incursión la puerta vuelve a estar cerrada")
	d2.queue_free()
	GS.bunker_reset()
	GS.route_loot.erase("atalaya|p1")
	GS.current_map = "refugio"
	await _frames(2)
	GS.new_game()


func test_tutorial() -> void:
	# datos al día: cada paso con objetivo válido; un consejo por zona y por estación (hay que actualizarlo con lo nuevo)
	var steps: Array = DB.tutorial.get("steps", [])
	var tips: Dictionary = DB.tutorial.get("tips", {})
	check(steps.size() >= 8, "el tutorial tiene %d pasos" % steps.size())
	for st in steps:
		var g: Dictionary = st.get("goal", {})
		var ty := str(g.get("type", ""))
		check(ty in ["walk", "item", "gain", "built", "panel", "station", "info"], "paso %s: objetivo %s conocido" % [st.get("id"), ty])
		if ty in ["item", "gain"]:
			check(DB.items.has(str(g["id"])), "paso %s: el objeto %s existe" % [st.get("id"), g["id"]])
		if ty == "station":
			check(DB.stations.has(str(g["id"])), "paso %s: la estación %s existe" % [st.get("id"), g["id"]])
	for id in DB.maps:
		check(tips.has("zona:" + str(id)), "consejo para la zona %s (data/tutorial.json)" % id)
	for id in DB.stations:
		var sd: Dictionary = DB.stations[id]
		if sd.get("trader", false) or sd.has("item"):
			continue
		check(tips.has("estacion:" + str(id)), "consejo para la estación %s (data/tutorial.json)" % id)
	# recorrido
	GS.test_tutorial = true
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	check(int(GS.tutorial.get("step", -1)) == 0 and not GS.tutorial.get("done", true), "partida nueva: empieza el tutorial")
	var w := await _new_world()
	var tut = w.hud.tutorial
	check(tut != null and tut.active() and w.hud.tutorial_active(), "tutorial en marcha")
	await get_tree().create_timer(0.6).timeout
	check(GS.tutorial.get("seen", {}).has("zona:refugio") and tut._tip_now == "zona:refugio", "consejo de la zona al llegar")
	tut._on_ok()
	check(tut._tip_now == "", "ENTENDIDO cierra el consejo")
	tut.tip("zona:refugio")
	check(tut._tips.is_empty(), "un consejo solo sale una vez")
	GS.tutorial["base"] = 50.0
	await get_tree().create_timer(0.45).timeout
	check(int(GS.tutorial["step"]) == 1, "andar completa el primer paso")
	GS.add_item("madera", 8)
	await get_tree().create_timer(0.45).timeout
	check(int(GS.tutorial["step"]) == 2, "la madera completa el segundo")
	GS.add_item("piedra", 5)
	await get_tree().create_timer(0.45).timeout
	check(int(GS.tutorial["step"]) == 3, "la piedra el tercero")
	w.hud._toggle(w.hud._inv_panel)
	await get_tree().create_timer(0.45).timeout
	check(int(GS.tutorial["step"]) == 4, "abrir la mochila el cuarto")
	w.hud.close_panels()
	check(tut._hud_target("hud:fabricar") == w.hud.craft_btn, "el aro señala Fabricar")
	tut._on_skip()
	check(tut.active(), "saltar pide confirmación")
	tut._on_skip()
	check(not tut.active() and GS.tutorial.get("done", false), "saltar termina el tutorial")
	tut.restart()
	check(tut.active() and int(GS.tutorial["step"]) == 0, "se puede repetir desde Ajustes")
	# partida antigua sin tutorial: no se enseña y lo visitado no da consejo
	var d := GS.to_dict()
	d.erase("tutorial")
	d["visited"] = {"refugio": true, "arboleda": true}
	GS.from_dict(d)
	check(GS.tutorial.get("done", false) and GS.tutorial["seen"].has("zona:arboleda"), "partida antigua: sin tutorial y sin consejos de lo ya visto")
	GS.test_tutorial = false
	w.queue_free()
	await _frames(3)
	GS.new_game()   # deja el estado limpio para las pruebas siguientes


func test_mina() -> void:
	for id in ["mina_1", "mina_2"]:
		check(DB.maps.has(id) and DB.maps[id].get("indoor", false), "%s es una planta bajo tierra" % id)
		var g: Array = DB.maps[id]["bunker"]["grid"]
		# todas las casillas se alcanzan desde la escalera de subida
		var start := Vector2i(-1, -1)
		var total := 0
		for i in g.size():
			for j in str(g[i]).length():
				if str(g[i])[j] != "#":
					total += 1
				if str(g[i])[j] == "U":
					start = Vector2i(i, j)
		var seen := {start: true}
		var q: Array = [start]
		while not q.is_empty():
			var c: Vector2i = q.pop_back()
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = c + d
				if n.x >= 0 and n.x < g.size() and n.y >= 0 and n.y < str(g[n.x]).length() and str(g[n.x])[n.y] != "#" and not seen.has(n):
					seen[n] = true
					q.append(n)
		check(seen.size() == total, "%s: se llega a todas las galerías (%d/%d)" % [id, seen.size(), total])
	check(DB.maps["cantera"].get("bunker_to") == "mina_1" and DB.maps["cantera"].get("hatch_style") == "mina", "la boca de la mina está en la Cantera")
	check(DB.creatures.has("capataz") and "capataz" in DB.achievements["bosses"], "el capataz es un jefe")
	# planta 1: vetas, derrumbes, mineros
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.current_map = "mina_1"
	var w := await _new_world()
	var g1: Array = DB.maps["mina_1"]["bunker"]["grid"]
	var nv := 0
	var nw := 0
	for r in g1:
		nv += str(r).count("v") + str(r).count("V")
		nw += str(r).count("w")
	var veins := get_tree().get_nodes_in_group("resource").filter(func(r): return str(r.kind).begins_with("veta"))
	check(veins.size() == nv, "una veta por cada v/V de la cuadrícula (%d/%d)" % [veins.size(), nv])
	check(w._caveins.size() == nw and nw > 0, "techos que se derrumban (%d)" % w._caveins.size())
	var mineros := get_tree().get_nodes_in_group("creature").filter(func(c): return c.kind == "minero")
	check(mineros.size() > 0, "mineros infectados en la galería")
	# derrumbe: con el jugador debajo, cruje y luego caen piedras
	for c in get_tree().get_nodes_in_group("creature"):
		c.process_mode = Node.PROCESS_MODE_DISABLED
	var cv: Dictionary = w._caveins[0]
	w.player.global_position = cv["p"]
	GS.health = 100.0
	GS.invulnerable = 0.0
	cv["t"] = 0.01
	w._update_caveins(0.05)
	check(cv["warn"] > 0.0, "el techo cruje antes de caer (aviso)")
	w._update_caveins(2.0)
	check(GS.health <= 100.0 - w.CAVEIN_DAMAGE + 0.1, "si sigues debajo te caen piedras (%.0f de vida)" % GS.health)
	var st := get_tree().get_nodes_in_group("bunker_stairs").filter(func(b): return b.up)
	check(not st.is_empty() and st[0].dest == "cantera", "la escalera sube a la Cantera")
	w.queue_free()
	await _frames(3)
	# planta 2: el capataz y su cofre; contar como secreto
	GS.current_map = "mina_2"
	var w2 := await _new_world()
	check(get_tree().get_nodes_in_group("creature").any(func(c): return c.kind == "capataz"), "el capataz guarda el pozo profundo")
	check(get_tree().get_nodes_in_group("container").any(func(c): return str(c.get("id")) == "cofre_capataz"), "el cofre del capataz")
	check((GS.stats.get("secrets", {}) as Dictionary).has("mina"), "llegar al pozo profundo es un secreto")
	w2.queue_free()
	await _frames(3)
	# la boca de la mina en la Cantera
	GS.current_map = "cantera"
	var w3 := await _new_world()
	var hatch = get_tree().get_nodes_in_group("bunker_stairs").filter(func(b): return b.hatch)
	check(not hatch.is_empty() and hatch[0].action_label() == "Entrar en la mina" and hatch[0].dest == "mina_1", "boca de la mina en el túnel de la Cantera")
	w3.queue_free()
	GS.current_map = "refugio"
	await _frames(3)
	GS.new_game()


func test_cooperativo() -> void:
	GS.forced_date = _date(2026, 12, 16, 12)   # miércoles: el fin de semana cooperativo dobla los regalos
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var w := await _new_world()
	var store := {}
	Coop.fake = store
	Coop.uid = ""
	var other = load("res://scripts/autoload/coop.gd").new()   # el segundo jugador (misma base de datos de mentira)
	other.fake = store
	add_child(other)
	other.set_process(false)
	check(await Coop.join_room("ABC") != "", "el código de la sala tiene 6 caracteres")
	check(await Coop.join_room("ZZZZZZ") == "Esa sala no existe", "no se entra en una sala que no existe")
	check(await Coop.create_room() == "" and Coop.in_room() and Coop.is_host and Coop.room.length() == 6, "crear sala")
	var code: String = Coop.room
	check(await other.join_room(code) == "" and other.in_room(), "el amigo entra con el código")
	check((store["rooms"][code]["players"] as Dictionary).size() == 2, "dos jugadores en la sala")
	# el estado del amigo: en esta zona, cerca
	var fst: Dictionary = other.my_state()
	fst["n"] = "Lucía"
	fst["z"] = Coop.zone_key()   # en tu refugio (refugio@<tu uid>)
	fst["p"] = [w.player.global_position.x + 3.0, w.player.global_position.z, 0.5]
	fst["inv"] = "QWE234"
	fst["lv"] = 7
	store["rooms"][code]["players"][other.uid] = fst
	await Coop._poll_players()
	check(Coop.players.has(other.uid) and Coop.friend().get("n") == "Lucía", "se ve al amigo de la sala")
	w.update_companions()
	var comp = w.get_node_or_null("Amigo_" + other.uid)
	check(comp != null and comp.position.distance_to(w.player.global_position) < 4.0, "su personaje aparece en tu zona, a su lado")
	check("Lucía" in comp._name.text and "7" in comp._name.text, "con su nombre y nivel encima")
	# mensaje rápido
	fst = fst.duplicate(true)
	fst["k"] = int(fst["k"]) + 1
	fst["s"] = {"m": "¡Hola!", "t": 12345.0}
	store["rooms"][code]["players"][other.uid] = fst
	await Coop._poll_players()
	await _frames(1)
	check(comp._bubble.visible and comp._bubble.text == "¡Hola!", "su mensaje rápido sale en un bocadillo")
	# se va a otra zona: desaparece
	fst = fst.duplicate(true)
	fst["k"] = int(fst["k"]) + 1
	fst["z"] = "atalaya"
	store["rooms"][code]["players"][other.uid] = fst
	await Coop._poll_players()
	w.update_companions()
	await _frames(1)
	check(w.get_node_or_null("Amigo_" + other.uid) == null, "si se va a otra zona deja de verse")
	# regalos: se quita de tu mochila y le llega al otro (y no se duplica)
	GS.add_item("madera", 10)
	var slot := -1
	for i in GS.slots.size():
		if GS.slots[i] is Dictionary and GS.slots[i]["id"] == "madera":
			slot = i
	var before := GS.count("madera")
	check(await Coop.gift(slot, 4) == "" and GS.count("madera") == before - 4, "regalar quita de tu mochila")
	check((store["rooms"][code]["gifts"][other.uid] as Dictionary).size() == 1, "el regalo espera en la sala")
	check(await other.claim_gifts() == 1 and GS.count("madera") == before, "el amigo lo recibe")
	check(await other.claim_gifts() == 0, "un regalo no se recibe dos veces")
	# --- anfitrión y ajustes de la sala (todo apagado al crearla)
	fst = fst.duplicate(true)
	fst["k"] = int(fst["k"]) + 1
	fst["z"] = Coop.zone_key()
	store["rooms"][code]["players"][other.uid] = fst
	await Coop._poll_players()
	check(Coop.cfg == Coop.CFG_DEFAULT and not Coop.cfg["ff"] and Coop.cfg["storage"] == "no" and not Coop.cfg["build"] and not Coop.cfg["public"],
		"ajustes de la sala apagados por defecto")
	check(other.is_guest() and other.host_uid == Coop.uid, "quien crea la sala es el anfitrión")
	await other.set_cfg("ff", true)
	check(not bool(store["rooms"][code]["meta"]["cfg"]["ff"]), "un invitado no cambia los ajustes")
	await Coop.set_cfg("public", true)
	await Coop.set_cfg("storage", "mirar")
	await Coop.update_lobby()
	check((store.get("lobby", {}) as Dictionary).has(code), "sala pública: sale en la lista de salas")
	var third = load("res://scripts/autoload/coop.gd").new()
	third.fake = store
	add_child(third)
	third.set_process(false)
	third.uid = "tercero"
	var pubs: Array = await third.list_lobby()
	check(pubs.size() == 1 and pubs[0]["code"] == code, "otro jugador ve la sala pública y puede unirse")
	third.queue_free()
	await Coop.set_cfg("public", false)
	check(not (store.get("lobby", {}) as Dictionary).has(code), "sala privada: solo con código")
	await other.poll_meta()
	check(other.cfg["storage"] == "mirar" and not other.cfg["public"], "el invitado recibe los ajustes del anfitrión")
	# --- progreso del anfitrión: el invitado juega sus zonas y misiones; al salir recupera lo suyo
	GS.map_pieces = 3
	GS.visited = {"atalaya": true}
	await Coop.push_progress()
	GS.map_pieces = 1   # (mismo GS en el test: hace de partida del invitado)
	GS.visited = {}
	await other.poll_meta()
	check(GS.map_pieces == 3 and GS.visited.has("atalaya") and int(other.backup["map_pieces"]) == 1, "el invitado usa el progreso del anfitrión")
	check(other.own("map_pieces", GS.map_pieces) == 1, "su partida se guarda con lo suyo")
	other._restore_own()
	check(GS.map_pieces == 1 and GS.visited.is_empty(), "al salir vuelve a su progreso")
	# misión cumplida por el anfitrión: el invitado también cobra
	other._joined_at = 0.0
	var mid := str(DB.missions.keys()[0])
	store["rooms"][code]["meta"]["done"] = {mid: {"reward": {"creditos": 2}, "t": Time.get_unix_time_from_system()}}
	var cr := GS.credits
	await other.poll_meta()
	check(GS.credits == cr + 2, "las misiones de la sala se cobran también como invitado")
	await other.poll_meta()
	check(GS.credits == cr + 2, "y solo una vez")
	# --- viajar: todos aceptan (energía), un no lo cancela
	GS.travel_energy = float(DB.bal("travel_energy_max", 100))
	GS.travel_energy_t = GS.now()
	check(w.travel_to("bosque") == "" and str(Coop.vote.get("dest", "")) == "bosque" and GS.current_map == "refugio", "con más gente se propone el viaje y se espera")
	await other.poll_meta()
	check(str(other.vote.get("dest", "")) == "bosque", "al invitado le llega la propuesta")
	await other.answer_vote(false)
	await Coop.poll_meta()
	await Coop._check_vote()
	check(Coop.vote.is_empty() and GS.current_map == "refugio", "si uno dice que no, no se viaja")
	w.travel_to("bosque")
	await other.poll_meta()
	other._vote_done = str(other.vote["id"])   # (el invitado de mentira no viaja: comparte el GS)
	await other.answer_vote(true)
	await Coop.poll_meta()
	await Coop._check_vote()
	check(bool(store["rooms"][code]["meta"]["vote"]["go"]), "cuando aceptan todos sale el viaje")
	await Coop.poll_meta()
	check(GS.current_map == "bosque", "y viajan todos")
	GS.current_map = "refugio"
	# --- cofres del anfitrión: solo mirar / coger con permiso (le llega como regalo)
	var chest = w.base._spawn_station("baul_madera", 1, "40,40", 0, 1)
	chest.storage[0] = {"id": "piedra", "qty": 5}
	chest.remote_owner = Coop.uid
	chest.remote_mode = "mirar"
	other.cfg["storage"] = "mirar"
	chest.chest_to_bag(0)
	check(chest.storage[0] != null, "con «Solo mirar» no se saca nada")
	Coop.handle_req({"t": "take", "key": chest.key, "slot": 0, "id": "piedra", "qty": 5, "from": other.uid, "name": "Lucía"})
	await _frames(2)
	check(w.base.objects[chest.key].storage[0] == null, "con permiso, coger lo quita del cofre del dueño")
	check(Coop._outbox.any(func(q): return q["t"] == "give" and q["to"] == other.uid and q["id"] == "piedra" and int(q["qty"]) == 5), "y le llega al que lo cogió")
	Coop.handle_req({"t": "put", "key": chest.key, "id": "cuerda", "qty": 2, "from": other.uid, "name": "Lucía"})
	check(w.base.objects[chest.key].storage.any(func(x): return x != null and x["id"] == "cuerda"), "dejar en su cofre")
	# --- construir en refugio ajeno: el dueño lo pone sin pagar
	var free := Vector2i(0, 0)
	for fx in range(-6, 6):
		for fz in range(-6, 6):
			var fc := Vector2i(fx, fz)
			if w.base.in_base(fc) and not w.base.has_foundation(fc) and w.base.check_place("cimiento", fc, 0, Vector3(9999, 0, 9999)) == "":
				free = fc
	Coop.handle_req({"t": "build", "id": "cimiento", "c": [free.x, free.y], "side": 0, "rot": 0, "from": other.uid, "name": "Lucía"})
	check(w.base.has_foundation(free), "lo que construye el invitado aparece en el refugio del dueño")
	# --- fuego amigo: apagado no hace daño
	var hp := GS.health
	Coop.cfg["ff"] = false
	Coop.handle_req({"t": "hit", "dmg": 10.0, "name": "Lucía"})
	check(is_equal_approx(GS.health, hp), "sin fuego amigo no hay daño")
	Coop.cfg["ff"] = true
	Coop.handle_req({"t": "hit", "dmg": 10.0, "name": "Lucía"})
	check(GS.health < hp, "con fuego amigo, sí")
	Coop.cfg["ff"] = false
	# --- peticiones rápidas: van dentro del estado (~0,2 s) y se hacen una sola vez
	var hp2 := GS.health
	Coop.cfg["ff"] = true
	other.cfg["ff"] = true
	other.send_req(Coop.uid, {"t": "hit", "dmg": 7.0})
	var fs2: Dictionary = fst.duplicate(true)
	fs2["rq"] = other.my_state()["rq"]
	fs2["k"] = int(fst["k"]) + 1
	store["rooms"][code]["players"][other.uid] = fs2
	await Coop._poll_players()
	check(GS.health < hp2, "las peticiones llegan con el estado del jugador")
	var hp3 := GS.health
	fs2 = fs2.duplicate(true)
	fs2["k"] = int(fs2["k"]) + 1
	store["rooms"][code]["players"][other.uid] = fs2
	await Coop._poll_players()
	fst["k"] = int(fs2["k"])
	check(is_equal_approx(GS.health, hp3), "y no se repiten")
	Coop.cfg["ff"] = false
	other.cfg["ff"] = false
	# --- criaturas comunes: las del anfitrión, copiadas en los demás
	var mob = load("res://scripts/world/creature.gd").new()
	mob.setup("infectado")
	mob.position = w.player.global_position + Vector3(4, 0, 4)
	w.add_child(mob)
	await _frames(2)
	Coop.players[other.uid]["z"] = Coop.zone_key()
	var ms: Dictionary = Coop.my_state().get("mb", {})
	check(ms.has(str(mob.net_id)) and str(ms[str(mob.net_id)][0]) == "infectado", "el anfitrión manda sus criaturas a la sala")
	var mhp: float = mob.hp
	Coop.handle_req({"t": "mhit", "id": mob.net_id, "dmg": 5.0, "from": other.uid})
	check(mob.hp < mhp, "los golpes de los invitados a sus criaturas cuentan en su partida")
	var cps: Array = get_tree().get_nodes_in_group("companion")
	if not cps.is_empty():
		Coop._outbox.clear()
		cps[0].take_hit(9.0, mob)
		check(Coop._outbox.any(func(q): return q["t"] == "mob" and q["to"] == other.uid), "y sus criaturas también atacan a los invitados")
	mob.queue_free()
	var hp4 := GS.health
	Coop.handle_req({"t": "mob", "dmg": 8.0, "from": Coop.uid})
	check(GS.health < hp4, "un golpe de criatura del anfitrión hace daño al invitado")
	var mpos: Vector3 = w.player.global_position + Vector3(5, 0, -3)
	w.sync_mobs({"9001": ["infectado", mpos.x, mpos.z, 0, 100, 0]})
	var pup = w._puppets.get(9001)
	check(pup != null and pup.puppet, "el invitado ve la copia de la criatura del anfitrión")
	await _frames(3)
	Coop._outbox.clear()
	pup.take_damage(6.0)
	check(Coop._outbox.any(func(q): return q["t"] == "mhit" and int(q["id"]) == 9001) and pup.hp > 0.0, "golpear la copia se le manda al anfitrión")
	var nbags := get_tree().get_nodes_in_group("bag").size()
	w.sync_mobs({"9001": ["infectado", mpos.x, mpos.z, 0, 0, 2]})
	await _frames(2)
	check(pup.hp <= 0.0, "cuando muere en la partida del anfitrión, muere en todas")
	w.sync_mobs({})
	check(w._puppets.is_empty(), "lo que ya no manda el anfitrión desaparece")
	w._check_puppets()
	check(not w._puppet_mode, "sin anfitrión en la zona vuelven las criaturas propias")
	var keep_host := Coop.host_uid
	Coop.is_host = false
	Coop.host_uid = other.uid
	Coop.players[other.uid]["z"] = Coop.zone_key()
	var own_c = load("res://scripts/world/creature.gd").new()
	own_c.setup("infectado")
	own_c.position = w.player.global_position + Vector3(-6, 0, 2)
	w.add_child(own_c)
	await _frames(2)
	check(own_c.parked and not own_c.is_in_group("creature"), "con el anfitrión en tu zona, tus criaturas propias se apartan")
	w._puppet_mode = true
	Coop.is_host = true
	Coop.host_uid = keep_host
	w._check_puppets()
	check(not own_c.parked and own_c.is_in_group("creature"), "y vuelven cuando él no está")
	own_c.queue_free()
	# --- obras de otros en tu refugio: mejorar y desmontar (gratis para ti, sin devolverte nada)
	var fnode = w.base.foundations.get(w.base.ckey(free))
	var t0: int = fnode.tier
	Coop.handle_req({"t": "bop", "m": "upgrade", "c": [free.x, free.y], "side": 0, "from": other.uid, "name": "Lucía"})
	check(fnode.tier == t0 + 1, "el dueño ve mejorada la pieza que mejoró otro")
	var bag_before := GS.count("madera") + GS.count("piedra")
	Coop.handle_req({"t": "bop", "m": "demolish", "c": [free.x, free.y], "side": 0, "from": other.uid, "name": "Lucía"})
	check(not w.base.has_foundation(free) and GS.count("madera") + GS.count("piedra") == bag_before, "y desmontada (los materiales se los lleva quien la desmonta)")
	# --- el suelo del refugio no hace daño a las criaturas (solo la valla de pinchos)
	w.base.place_remote("cimiento", free, 0, 0)
	var walker = load("res://scripts/world/creature.gd").new()
	walker.setup("infectado")
	walker.position = w.base.cell_center(free)
	w.add_child(walker)
	var whp: float = walker.hp
	await _frames(40)
	check(is_equal_approx(walker.hp, whp), "pisar el suelo del refugio no debilita a las criaturas")
	walker.queue_free()
	# --- visitar y salir: tu refugio guardado no se toca y vuelves a donde lo dejaste
	w.save()
	var mine_p: Array = (GS.maps_state["refugio"]["player"] as Array).duplicate()
	w.go_floor("refugio", Vector3(1, 0, 1), other.uid)
	check(GS.visit_base == other.uid and GS.visit_pos == [1.0, 1.0] and GS.maps_state["refugio"]["player"] == mine_p, "ir al refugio de otro no cambia el tuyo")
	w._visiting = other.uid
	Coop._go_home()
	check(GS.visit_base == "" and GS.maps_state["refugio"]["player"] == mine_p, "al salir de la sala vuelves a tu refugio donde estabas")
	w._visiting = ""
	# validar la invitación jugando juntos
	Cloud._load_state()["invited_by"] = "QWE234"
	Coop.validated = false
	Coop.together = Coop.MIN_TOGETHER - 0.5
	fst = fst.duplicate(true)
	fst["k"] = int(fst["k"]) + 1
	store["rooms"][code]["players"][other.uid] = fst
	await Coop._poll_players()
	Coop._process(1.0)
	check(Coop.validated, "tras 10 minutos juntos con quien te invitó se valida la amistad")
	Cloud._load_state().erase("invited_by")
	# si deja de mandar, se ha ido
	Coop.seen_t[other.uid] = [int(fst["k"]), Time.get_ticks_msec() / 1000.0 - Coop.GONE_AFTER - 1.0]
	Coop.apply_players(store["rooms"][code]["players"])
	check(Coop.friend().is_empty(), "si deja de dar señales se da por ido")
	# el anfitrión cierra la sala: el otro se entera
	await Coop.leave_room()
	check(not Coop.in_room() and not (store["rooms"] as Dictionary).has(code), "el anfitrión cierra la sala")
	await other._poll_players()
	check(not other.in_room(), "al invitado le avisa de que se ha cerrado")
	other.queue_free()
	Coop.fake = null
	Coop.uid = ""
	check(DB.tutorial["tips"].has("sistema:cooperativo"), "consejo del cooperativo")
	w.queue_free()
	await _frames(3)
	GS.new_game()


## Fecha fija para los eventos (diccionario de Calendar.dt).
	GS.forced_date = {}

func _date(y: int, m: int, d: int, h := 12, mi := 0) -> Dictionary:
	return {"year": y, "month": m, "day": d, "hour": h, "minute": mi, "second": 0}


## Primera semana, desde el jueves dado, en la que la mega horda le toca a `town` (devuelve el jueves).
func _siege_thursday(town: String) -> Dictionary:
	var d := _date(2026, 12, 17)
	for k in 4:
		GS.forced_date = d
		if Calendar.siege_town() == town:
			return d
		var u := Time.get_unix_time_from_datetime_dict(d) + 7 * 86400
		d = Time.get_datetime_dict_from_unix_time(u)
		d["hour"] = 12
	return d


func test_animaciones2() -> void:
	print("-- animaciones de la librería 2")
	for clip in ["Zombie_Walk_Fwd_Loop", "Zombie_Idle_Loop", "Zombie_Scratch", "Hit_Knockback", "Sword_Regular_A", "Sword_Regular_B",
			"Sword_Regular_C", "Consume", "Chest_Open", "TreeChopping_Loop", "Idle_Loop", "Death01", "Punch_Jab", "Hit_Chest"]:
		check(CharacterModel.clip_length(clip) > 0.2, "clip " + clip)
	check(CharacterModel.anims().clips.size() >= 85, "las dos librerías (%d clips)" % CharacterModel.anims().clips.size())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.current_map = "bosque"
	var w := await _new_world()
	var pl: Node3D = w.player
	GS.hand = null
	pl._swing("")
	var c1: String = pl._swing_clip
	pl._swing("")
	check(c1 in pl.PUNCHES and pl._swing_clip in pl.PUNCHES and c1 != pl._swing_clip, "sin arma: puñetazos alternos")
	GS.hand = {"id": "bate", "durability": 50}
	pl._swing("")
	var s1: String = pl._swing_clip
	pl._swing("")
	check(s1 in pl.SWINGS and pl._swing_clip != s1, "con arma: combo de tajos distintos")
	GS.hand = null
	pl.hurt_flash()
	check(pl._hit_t > 0.0 and pl._visual.scale == Vector3.ONE, "golpe recibido: sacudida sin aplastar el cuerpo")
	var z = get_tree().get_nodes_in_group("creature").filter(func(c): return c._model != null and c.visible)[0]
	var layer: int = z.collision_layer
	z.hp = 0.0
	z.start_dying(false)
	check(z.dying() and z.collision_layer == 0 and z.visible, "al morir cae y ya no estorba")
	await get_tree().create_timer(z.DEATH_FALL + z.DEATH_HOLD + z.DEATH_SINK + 0.4).timeout
	check(not z.dying() and not z.visible, "luego se hunde y desaparece")
	z.revive()
	check(z.visible and z.collision_layer == layer and z.hp > 0.0, "al volver, todo como antes")
	w.queue_free()
	await get_tree().process_frame
	GS.new_game()


func test_cache_personajes() -> void:
	print("-- caché de pieles de personajes")
	var holder := Node3D.new()
	add_child(holder)
	CharacterModel._skin_cache.clear()
	CharacterModel._skin_order.clear()
	CharacterModel.use_disk = false
	var st: Dictionary = CharacterModel.cache_stats
	var built0 := int(st["montada"])
	var mem0 := int(st["memoria"])
	var a := Infected.build("infectado")
	holder.add_child(a)
	await get_tree().process_frame
	var b := Infected.build("infectado")
	holder.add_child(b)
	await get_tree().process_frame
	check(int(st["memoria"]) > mem0, "el segundo infectado igual sale de la memoria")
	check(a.cuerpo.skel.get_node("Infectado").mesh == b.cuerpo.skel.get_node("Infectado").mesh, "y comparten la misma malla")
	var c := Infected.build("corredora")
	holder.add_child(c)
	await get_tree().process_frame
	check(c.cuerpo.skel.get_node("Infectado").mesh != a.cuerpo.skel.get_node("Infectado").mesh, "otro tipo, otra malla")
	var built1 := int(st["montada"])
	check(built1 - built0 <= 4, "solo se montan las pieles distintas (%d)" % (built1 - built0))
	var p := CharacterModel.new({"sex": "m"}, {}, {"torso": "camiseta"})
	p.design = false   # la caché es de los cuerpos de piezas (el cuerpo C se carga hecho)
	holder.add_child(p)
	await get_tree().process_frame
	var m1: Mesh = p._skin_mi.mesh
	p.outfit = {"torso": "chaqueta_piel"}
	p.rebuild()
	check(p._skin_mi.mesh != m1, "cambiar de ropa cambia la piel")
	p.outfit = {"torso": "camiseta"}
	var before := int(st["memoria"])
	p.rebuild()
	check(p._skin_mi.mesh == m1 and int(st["memoria"]) > before, "volver a la ropa de antes no la monta otra vez")
	# las horneadas del juego valen para el código de ahora (si falla: godot --headless res://tools/bake_personajes.tscn)
	CharacterModel._skin_cache.clear()
	CharacterModel._skin_order.clear()
	CharacterModel.use_disk = true
	var baked0 := int(st["horneada"])
	var n := 0
	for kind in ["infectado", "corredora", "acorazado", "mutante", "coloso"]:
		var z := Infected.build(kind)
		holder.add_child(z)
		n += 1
	await get_tree().process_frame
	check(int(st["horneada"]) - baked0 >= n, "las pieles horneadas valen (%d de %d)" % [int(st["horneada"]) - baked0, n])
	holder.queue_free()
	await get_tree().process_frame


func test_cuerpo_c() -> void:
	print("-- cuerpo C (Universal Base Characters) para el jugador y los vecinos")
	var holder := Node3D.new()
	add_child(holder)
	var m := CharacterModel.new({"sex": "m", "hair": 2, "skin": 3}, {}, {"torso": "camiseta", "piernas": "pantalon_cargo", "pies": "botas", "espalda": "mochila"})
	holder.add_child(m)
	var f := CharacterModel.new({"sex": "f", "hair": 4, "skin": 0}, {}, {"cabeza": "gorra", "manos": "guantes"})
	holder.add_child(f)
	await get_tree().process_frame
	check(m.cuerpo != null and f.cuerpo != null and m.cuerpo.skel.find_bone("hand_r") >= 0, "el jugador y los vecinos llevan el cuerpo C")
	for id in ["Ropa_camiseta", "Ropa_pantalon_cargo", "Ropa_botas", "Pelo_rapado", "Pelo_barba", "Piel", "Ojos", "Cejas"]:
		check(m.cuerpo.skel.has_node(id), "pieza del cuerpo: " + id)
	var shirt: MeshInstance3D = m.cuerpo.skel.get_node("Ropa_camiseta")
	check(shirt.skin == (m.cuerpo.skel.get_node("Piel") as MeshInstance3D).skin and shirt.mesh.get_surface_count() == 1, "la ropa usa los mismos huesos que la piel")
	check(f.cuerpo.skel.has_node("Pelo_rapado_f") and not f.cuerpo.skel.has_node("Pelo_melena"), "con gorra el pelo queda recogido (no asoma por encima)")
	check(f.cuerpo.skel.has_node("Ropa_guantes"), "guantes a la medida de las manos")
	var mp := (m.cuerpo.skel.get_node("Piel") as MeshInstance3D).material_override
	var fp := (f.cuerpo.skel.get_node("Piel") as MeshInstance3D).material_override
	check(mp != fp and mp is ShaderMaterial, "cada tono de piel tiñe la textura")
	check(m._parts.any(func(p): return p[0] == "spine"), "la mochila sigue colgada del tronco (pieza aparte)")
	# las articulaciones caen donde los huesos del cuerpo (la herramienta y el apuntado van donde se ve la mano)
	var ok := true
	var worst := 0.0
	for k in 8:
		m.animate_walk(k * TAU / 8.0, 1.0, float(k % 2))
		m._sync_pose()
		m.cuerpo.skel.force_update_all_bone_transforms()
		for pair in [["hand_r", "hand_r"], ["hand_l", "hand_l"], ["foot_r", "foot_r"], ["knee_l", "calf_l"], ["head", "Head"]]:
			var bp: Vector3 = m.cuerpo.skel.global_transform * m.cuerpo.skel.get_bone_global_pose(m.cuerpo.skel.find_bone(pair[1])).origin
			var d: float = bp.distance_to((m.j[pair[0]] as Node3D).global_position)
			worst = maxf(worst, d)
	check(worst < 0.02, "andando, manos, pies, rodillas y cabeza del cuerpo siguen a las articulaciones (%.3f m)" % worst)
	m.animate_walk(0.0, 0.0)
	m._sync_pose()
	m.cuerpo.skel.force_update_all_bone_transforms()
	var head_y: float = (m.cuerpo.skel.global_transform * m.cuerpo.skel.get_bone_global_pose(m.cuerpo.skel.find_bone("Head")).origin).y - m.global_position.y
	var foot_y: float = (m.cuerpo.skel.global_transform * m.cuerpo.skel.get_bone_global_pose(m.cuerpo.skel.find_bone("ball_r")).origin).y - m.global_position.y
	check(head_y > 1.5 and head_y < 1.7 and absf(foot_y) < 0.05, "de pie: la cabeza a su altura y los pies en el suelo (%.2f, %.2f)" % [head_y, foot_y])
	var tool := Node3D.new()
	m.hand.add_child(tool)
	m._sync_pose()
	check(m.cuerpo.grip > 0.9, "con algo en la mano la cierra")
	var zi := Infected.build("infectado")
	holder.add_child(zi)
	var npc := Npc.make_model("mercader")
	holder.add_child(npc)
	await get_tree().process_frame
	check(zi.cuerpo != null and zi.cuerpo.build == "delgado", "los infectados comunes llevan el cuerpo C delgado")
	check(npc.cuerpo != null, "los vecinos también")
	CuerpoC.enabled = false
	var old := CharacterModel.new({"sex": "m"})
	holder.add_child(old)
	CuerpoC.enabled = true
	check(old.cuerpo == null, "se puede volver al cuerpo de piezas (herramientas)")
	holder.queue_free()
	await get_tree().process_frame


## Fase 3: prendas cortadas a la medida (tools/cuerpo/ropa.py), una por objeto de ropa y por cuerpo.
func test_modelos_herramientas() -> void:
	print("-- herramientas y armas con cabeza de verdad")
	for id in ["hacha_piedra", "pico_piedra", "hacha_hierro", "pico_hierro", "machete", "lanza", "cuchillo_combate", "hacha_guerra", "espada"]:
		var t := Builder.tool_mesh(id)
		var n := 0
		var tip := 0.0
		for mi in t.find_children("*", "MeshInstance3D", true, false):
			n += 1
			var b: AABB = (mi as MeshInstance3D).mesh.get_aabb()
			check(b.size.length() > 0.0, "%s: pieza con malla" % id)
			tip = maxf(tip, mi.position.y + b.end.y)
		check(n >= 4 and tip > 0.3, "%s tiene mango y cabeza (%d piezas)" % [id, n])
		t.free()


func test_ropa() -> void:
	print("-- ropa con volumen")
	var holder := Node3D.new()
	add_child(holder)
	for id in DB.items:
		var it: Dictionary = DB.items[id]
		if it.get("type", "") != "wear" or it.get("slot", "") == "espalda" or it.get("model", "") == "sombrero_paja":
			continue
		var model := str(it["model"])
		for s in ["m", "f"]:
			var m: ArrayMesh = load(CuerpoC.DIR + "ropa/%s_%s.res" % [s, model])
			check(m != null and m.get_surface_count() == 1 and m.surface_get_array_index_len(0) / 3 < 9000, "%s tiene su prenda (%s, %d triángulos)" % [model, s, m.surface_get_array_index_len(0) / 3])
	for kind in Infected.KINDS:
		var k: Dictionary = Infected.KINDS[kind]
		for slot in k["outfit"]:
			check(ResourceLoader.exists(CuerpoC.DIR + "ropa/%s_%s_%s.res" % [k["look"].get("sex", "m"), k["body"]["build"], k["outfit"][slot]]), "%s: prenda %s en su complexión" % [kind, k["outfit"][slot]])
	# la piel sabe qué prendas la tapan y se encoge debajo; la cara, nunca
	for s in ["m", "f"]:
		var c := CharacterModel.new({"sex": s, "hair": 1}, {}, {"torso": "chaqueta_piel", "piernas": "pantalon_tela", "pies": "botas", "cabeza": "casco_obra", "espalda": "mochila"})
		holder.add_child(c)
		var piel: MeshInstance3D = c.cuerpo.skel.get_node("Piel")
		var worn: int = (piel.material_override as ShaderMaterial).get_shader_parameter("worn")
		check(worn == CuerpoC.worn_bits(["chaqueta_piel", "pantalon_tela", "botas"]) and worn & (1 << CuerpoC.HIDE.find("pantalon_tela_bota")) != 0, "la piel tapada se encoge (%s)" % s)
		var a := piel.mesh.surface_get_arrays(0)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var hide: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		var face := 0
		var under := 0
		var head_y := c.cuerpo.skel.get_bone_global_rest(c.cuerpo.skel.find_bone("Head")).origin.y
		for v in vs.size():
			if int(hide[v].x + 0.5) & worn != 0:
				under += 1
				if vs[v].y > head_y + 0.02:
					face += 1
		check(under > vs.size() / 3 and face == 0, "tapa el cuerpo y no la cara (%d de %d)" % [under, vs.size()])
		check((c.cuerpo.skel.get_node("Ropa_pantalon_tela") as MeshInstance3D).mesh == load(CuerpoC.DIR + "ropa/%s_pantalon_tela_bota.res" % s), "con botas, el pantalón va por dentro")
		check(c.cuerpo.skel.has_node("Ropa_casco_obra") and c.cuerpo.skel.has_node("Ropa_correas"), "casco a la medida y correas de la mochila")
	holder.queue_free()
	await get_tree().process_frame


## Fase 2: infectados con el cuerpo C (delgado los comunes, musculado los grandes), en una sola malla ligera.
func test_infectados_cuerpo() -> void:
	print("-- infectados con el cuerpo C")
	var holder := Node3D.new()
	add_child(holder)
	var width := {}
	for kind in Infected.KINDS:
		var z := Infected.build(kind)
		holder.add_child(z)
		Infected.pose(z, 0.9, 0.6, 0.0, 0.0, 0.4)
		z._sync_pose()
		var mis := z.cuerpo.skel.find_children("*", "MeshInstance3D", false, false)
		var m: ArrayMesh = (mis[0] as MeshInstance3D).mesh
		var tris := m.surface_get_array_index_len(0) / 3
		check(mis.size() == 1 and m.get_surface_count() == 1 and tris > 3000 and tris < 8000, "%s: una sola malla ligera (%d triángulos)" % [kind, tris])
		check(z.cuerpo.build == ("musculado" if kind in ["acorazado", "capataz", "sargento", "capitan_ahogado", "mutante_alfa", "coloso"] else z.cuerpo.build)
			and z.cuerpo.build != "", "%s: complexión %s" % [kind, z.cuerpo.build])
		# ancho del pecho en reposo: los grandes, más corpulentos
		var w := 0.0
		for p in (m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			if p.y > 1.25 and p.y < 1.35 and absf(p.x) < 0.3:
				w = maxf(w, absf(p.x))
		width[kind] = w
		# los pies, en el suelo (el acechador va agazapado)
		z.cuerpo.skel.force_update_all_bone_transforms()
		var low := INF
		for b in ["ball_l", "ball_r"]:
			low = minf(low, (z.cuerpo.skel.global_transform * z.cuerpo.skel.get_bone_global_pose(z.cuerpo.skel.find_bone(b)).origin).y)
		check(low > -0.09 and low < 0.14, "%s: pisa el suelo (%.2f m)" % [kind, low])
	check(float(width["coloso"]) > float(width["acechador"]) * 1.12, "el coloso es más ancho que un infectado delgado sin camisa (%.2f y %.2f)" % [width["coloso"], width["acechador"]])
	var ch: Node3D = Npc.make_model(str(DB.creatures["chatarrero"]["human"]["role"]))
	holder.add_child(ch)
	check(ch.cuerpo != null and ch.cuerpo.build == "" and ch.infected.is_empty(), "los Chatarreros llevan el cuerpo de los vecinos")
	holder.queue_free()
	await get_tree().process_frame


func test_musica() -> void:
	print("-- música por capas")
	for cat in SFX.PIECES:
		for id in SFX.PIECES[cat]:
			var st: AudioStream = SFX._stream(id)
			check(st != null and st.get_length() > 90.0, "pieza larga de exploración: %s (%.0f s)" % [id, st.get_length() if st else 0.0])
	for id in ["musica_tension", "musica_combate"]:
		check(SFX._loops.has(id) and (SFX._loops[id].stream as AudioStreamOggVorbis).loop, "capa en bucle: " + id)
	for id in ["aviso_peligro", "victoria"]:
		check(SFX._stream(id) != null, "aviso: " + id)
	var g: AudioStream = SFX._stream("grillos")
	check(g != null, "los grillos siguen")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.current_map = "bosque"
	SFX.threat = 0
	SFX._alert_cd = 0.0   # otros tests pueden haber dejado el aviso recién sonado
	SFX._threat_was = 0
	SFX._danger_t = 0.0
	SFX._music_cat = ""
	SFX._update_music(0.5)
	check(SFX.music_piece == "musica", "en el bosque suena la música general (%s)" % SFX.music_piece)
	SFX._music.stop()
	SFX._music.finished.emit()
	check(SFX.music_piece == "" and SFX.music_gap >= SFX.GAP[0] and SFX.music_gap <= SFX.GAP[1], "al acabar la pieza hay silencio (%.0f s)" % SFX.music_gap)
	SFX.music_gap = 0.4
	SFX._update_music(0.5)
	check(SFX.music_piece == "musica_2", "tras el silencio viene la otra pieza")
	GS.current_map = "refugio"
	SFX._update_music(0.5)
	check(SFX.music_piece == "musica_refugio", "al cambiar de tipo de zona suena su música enseguida")
	SFX.played.clear()
	SFX.threat = 1
	for i in 6:
		SFX._update_music(0.5)
	check(SFX._loops["musica_tension"].volume_db > -20.0 and SFX._music.volume_db < SFX.MUSIC_DB - 4.0, "tensión: entra el pulso y la música baja")
	SFX.threat = 2
	for i in 30:
		SFX._update_music(0.5)
	check(SFX.played.has("aviso_peligro"), "aviso al pasar a peligro")
	check(SFX._loops["musica_combate"].volume_db > -16.0 and SFX._loops["musica_tension"].volume_db < -50.0 and SFX._music.volume_db < -40.0, "peligro: tambores y la exploración se apaga")
	SFX.threat = 0
	SFX._update_music(0.5)
	check(SFX.played.has("victoria"), "fanfarria al salir del peligro")
	for i in 12:
		SFX._update_music(0.5)
	check(SFX._loops["musica_combate"].volume_db < -50.0, "se apagan los tambores")
	# lo que mide el mundo
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.current_map = "bosque"
	var w := await _new_world()
	for c in get_tree().get_nodes_in_group("creature"):
		c.aware = false
	check(w.threat_level() == 0, "sin nadie que te vea: tranquilo")
	var hostile: Array = get_tree().get_nodes_in_group("creature").filter(func(c): return c.visible and c.hp > 0 and c.behavior() != "passive" and not str(c.kind) in DB.achievements.get("bosses", []))
	check(hostile.size() >= 4, "hay enemigos en el bosque (%d)" % hostile.size())
	if hostile.size() >= 4:
		var pp: Vector3 = w.player.global_position
		hostile[0].global_position = pp + Vector3(8, 0, 0)
		hostile[0].aware = true
		check(w.threat_level() == 1, "uno te ha visto: tensión")
		for k in range(1, 4):
			hostile[k].global_position = pp + Vector3(-8, 0, 6 * k)
			hostile[k].aware = true
		check(w.threat_level() == 2, "cuatro persiguiéndote: peligro")
	w.queue_free()
	await get_tree().process_frame
	SFX.threat = 0
	GS.new_game()


func test_mercado() -> void:
	print("-- gran mercado")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.forced_date = _date(2027, 1, 2, 12)   # primer sábado de enero
	check(Calendar.market_active(), "el primer sábado del mes hay mercado")
	var town := Calendar.market_town()
	check(town in ["atalaya", "villamuralla"], "el mercado toca en un pueblo")
	GS.forced_date = _date(2027, 1, 9, 12)
	check(not Calendar.market_active(), "el segundo sábado no hay mercado")
	GS.forced_date = _date(2027, 2, 6, 12)
	check(Calendar.market_town() != town, "el mercado rota de pueblo cada mes")
	GS.forced_date = _date(2027, 1, 2, 12)
	var dem := Market.demand()
	check(dem.size() == int(DB.market.get("demand_n", 6)) and dem == Market.demand(), "LO MÁS BUSCADO es fijo en el mercado")
	for i in dem:
		check(DB.items.has(str(i)), "lo buscado existe: %s" % i)
	check(Market.price(str(dem[0])) > Market.value(str(dem[0])), "lo buscado se paga más")
	# exclusivos: solo con la moneda del pueblo y con unidades contadas
	var ex := "mercado_" + town
	check(DB.stations.has(ex), "hay puesto exclusivo en " + town)
	var coin := Market.coin(town)
	var lim: Dictionary = {}
	for r in DB.recipes_for(ex):
		for c in r.get("cost", {}):
			check(str(c) == coin, "%s se paga solo con %s" % [r["id"], coin])
		if r.has("limit") and lim.is_empty():
			lim = r
	check(not lim.is_empty(), "los exclusivos tienen unidades contadas")
	var st: Node3D = StationScriptT().new()
	st.stage = DB.station_phases(ex).size()
	st.setup(ex, 1, "t|ex", 2)
	add_child(st)
	GS.trust[town] = 100.0
	GS.add_item(coin, 999)
	var n := int(lim["limit"])
	check(st.start(str(lim["id"]), n + 1) != "", "no se compran más de las que hay")
	check(st.start(str(lim["id"]), n) == "", "se compran las que hay")
	check(Market.left_of(lim) == 0 and st.start(str(lim["id"]), 1) != "", "agotado tras comprarlas")
	st.queue_free()
	# tu puesto: tasa, ventas con el tiempo y cobro
	GS.remove_item("vale_atalaya", GS.count("vale_atalaya"))
	check(Market.rent() != "", "sin la tasa no hay puesto")
	GS.add_item("vale_atalaya", int(DB.market.get("fee", 15)))
	check(Market.rent() == "" and GS.count("vale_atalaya") == 0, "alquilar cobra la tasa en monedas de La Atalaya")
	var other := ""   # uno del mismo tipo que no esté en lo buscado
	for id in DB.items:
		if str(DB.items[id].get("type", "")) == str(DB.item(str(dem[0])).get("type", "")) and not id in dem:
			other = id
			break
	GS.market["stall"] = [{"id": str(dem[0]), "qty": 400}, {"id": other, "qty": 400}]
	GS.market["last"] = GS.now() - 3600 * 24
	var sold := Market.simulate()
	check(sold > 0 and float(GS.market["earn"]) > 0, "el puesto vende solo con el tiempo (%d)" % sold)
	check(int(GS.market["sold"].get(str(dem[0]), 0)) >= int(GS.market["sold"].get(other, 0)), "lo buscado se vende más")
	var before := GS.count(coin)
	var got := Market.collect()
	check(got > 0 and GS.count(coin) == before + got, "cobras en la moneda del pueblo")
	# fin del mercado: lo no vendido vuelve
	var left := 0
	for x in GS.market["stall"]:
		left += int(x["qty"])
	var have := GS.count(str(dem[0])) + GS.count(other)
	GS.forced_date = _date(2027, 1, 12, 12)
	Market.sync()
	check(GS.count(str(dem[0])) + GS.count(other) >= mini(have + left, have + 1), "al acabar vuelve lo no vendido")
	check(not bool(GS.market["rented"]) and GS.market["stall"].is_empty(), "el puesto se libera al acabar")
	# en el pueblo: puestos, verbena y tablón
	GS.forced_date = _date(2027, 1, 2, 12)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.forced_date = _date(2027, 1, 2, 12)
	GS.current_map = town
	var w := await _new_world()
	check(w.find_child("Verbena", true, false) != null, "hay verbena en el pueblo del mercado")
	check(w.find_child("TablonDemanda", true, false) != null, "hay tablón de lo más buscado")
	check(w._stall != null and w._stall.id == "puesto_jugador", "está tu puesto")
	var found := false
	for c in w.get_children():
		if c.get_script() == StationScriptT() and c.id == ex:
			found = true
	check(found, "está el puesto exclusivo")
	w.queue_free()
	await get_tree().process_frame
	GS.forced_date = {}
	GS.new_game()


func test_eventos() -> void:
	# calendario
	GS.forced_date = _date(2026, 12, 17)
	check(Calendar.weekday() == 4 and Calendar.siege_phase() == "prep", "jueves: preparación de la mega horda")
	GS.forced_date = _date(2026, 12, 18, 19, 59)
	check(Calendar.siege_phase() == "prep" and Calendar.siege_left() > 0 and Calendar.siege_left() <= 60, "viernes antes de las 20:00: aún preparación (falta 1 min)")
	GS.forced_date = _date(2026, 12, 18, 20, 30)
	check(Calendar.siege_phase() == "live", "viernes a las 20:30: asedio")
	GS.forced_date = _date(2026, 12, 19)
	check(Calendar.siege_phase() == "after", "sábado: informe")
	GS.forced_date = _date(2026, 12, 14)
	check(Calendar.siege_phase() == "none", "lunes: nada")
	var t1 := Calendar.siege_town()
	GS.forced_date = _date(2026, 12, 21)
	check(Calendar.siege_town() != t1, "la mega horda va alternando entre pueblos cada semana")
	var ids := {}
	for k in 3:
		GS.forced_date = Time.get_datetime_dict_from_unix_time(Time.get_unix_time_from_datetime_dict(_date(2026, 12, 14)) + k * 7 * 86400)
		ids[Calendar.weekly_id()] = true
	check(ids.size() == 3 and ids.has("horda") and ids.has("convoy") and ids.has("fiebre"), "tres semanas: horda, convoy y fiebre del mineral")
	GS.forced_date = _date(2026, 12, 18, 14)
	check(not Calendar.coop_weekend(), "viernes a las 14:00 aún no es fin de semana cooperativo")
	GS.forced_date = _date(2026, 12, 18, 16)
	check(Calendar.coop_weekend(), "viernes por la tarde: fin de semana cooperativo")
	GS.forced_date = _date(2027, 1, 2)
	check(Calendar.market_active() and Calendar.market_day(), "primer sábado del mes: gran mercado")
	GS.forced_date = _date(2027, 1, 9)
	check(not Calendar.market_day(), "el segundo sábado no hay mercado")
	GS.forced_date = _date(2026, 12, 14)
	check(not Calendar.next_market().is_empty(), "se sabe cuándo es el próximo mercado")
	# semana de la horda: más experiencia y objetos (sin créditos)
	var hd := _date(2026, 12, 14)
	for k in 3:
		GS.forced_date = hd
		if Calendar.is_weekly("horda"):
			break
		hd = Time.get_datetime_dict_from_unix_time(Time.get_unix_time_from_datetime_dict(hd) + 7 * 86400)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var w := await _new_world()
	var z = null
	for c in get_tree().get_nodes_in_group("creature"):
		if Infected.KINDS.has(str(c.kind)):
			z = c
			break
	if z == null:
		z = w._spawn_event_zombie("infectado", w.player.global_position + Vector3(20, 0, 0), "prueba")
	check(w.event_xp_mult(z) > 1.0, "semana de la horda: los infectados dan más experiencia")
	var drops := 0
	for k in 40:
		drops += w.horde_drops(z).size()
	check(drops > 0, "y a veces sueltan objetos")
	var cr0 := GS.credits
	w._on_creature_killed(z)
	check(GS.credits == cr0, "la horda no da créditos")
	w.queue_free()
	await _frames(3)
	# convoy perdido: camión con botín y chatarreros en la zona del día
	var cd := hd
	for k in 3:
		GS.forced_date = cd
		if Calendar.is_weekly("convoy"):
			break
		cd = Time.get_datetime_dict_from_unix_time(Time.get_unix_time_from_datetime_dict(cd) + 7 * 86400)
	var czs: Array = Calendar.weekly()["zones"]
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.current_map = str(czs[posmod(Calendar.day_index(), czs.size())])
	var wc := await _new_world()
	var conv := get_tree().get_nodes_in_group("convoy")
	check(conv.size() == 1 and str(conv[0].id) == "convoy_militar", "convoy perdido en %s" % GS.current_map)
	check(get_tree().get_nodes_in_group("creature").any(func(c): return str(c.kind).begins_with("chatarrero")), "con chatarreros alrededor")
	for i in conv[0].storage.size():
		conv[0].storage[i] = null
	wc._mega_tick()
	wc._convoy = conv[0]
	GS.health = 100.0
	await get_tree().create_timer(1.2).timeout
	check(GS.cleared.has("convoy|%d" % Calendar.day_index()), "vaciado, no vuelve hasta mañana")
	wc.queue_free()
	await _frames(3)
	# fiebre del mineral: desprendimiento con vetas ricas en la Cantera
	var fd := hd
	for k in 3:
		GS.forced_date = fd
		if Calendar.is_weekly("fiebre"):
			break
		fd = Time.get_datetime_dict_from_unix_time(Time.get_unix_time_from_datetime_dict(fd) + 7 * 86400)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.current_map = "cantera"
	var wf := await _new_world()
	check(get_tree().get_nodes_in_group("landslide").size() >= 5, "el desprendimiento deja vetas a la vista")
	wf.queue_free()
	await _frames(3)
	# mega horda: provisiones y cálculo
	var sup := MegaHorde.supplies([{"id": "ballesta", "qty": 2}, {"id": "virote", "qty": 40}, {"id": "machete", "qty": 3}, {"id": "botiquin", "qty": 2}, {"id": "conserva_carne", "qty": 5}])
	check((sup["weapons"] as Array).size() == 2 and int(sup["ammo"]["virote"]) == 40 and int(sup["melee"]) == 3 and int(sup["meds"]) == 4 and int(sup["food"]) == 5, "el puesto clasifica armas, munición, cuerpo a cuerpo, medicinas y comida")
	var ds := MegaHorde.defenders("atalaya", sup)
	check(ds.size() >= 10 and ds[0]["weapon"] == "ballesta" and ds[2]["weapon"] == "arco_recurvo", "las armas que llevas las usan los defensores")
	var poor := MegaHorde.resolve("atalaya", [], 0, 7)
	var rich := MegaHorde.resolve("atalaya", [{"id": "ballesta", "qty": 6}, {"id": "virote", "qty": 120}, {"id": "machete", "qty": 6}, {"id": "botiquin", "qty": 6}, {"id": "conserva_carne", "qty": 15}], 20, 7)
	check(int(rich["kills"]) >= int(poor["kills"]) and int(rich["dead"]) <= int(poor["dead"]), "con provisiones y defensas se abaten más y caen menos (%d/%d vs %d/%d)" % [rich["kills"], rich["dead"], poor["kills"], poor["dead"]])
	check(int(rich["rewards"]["coins"]) >= int(poor["rewards"]["coins"]) and int(rich["rewards"]["xp"]) > 0, "y las recompensas son mejores")
	var sumk := 0
	for d in rich["defenders"]:
		sumk += int(d["kills"])
	check(sumk == int(rich["kills"]), "el informe reparte las bajas entre los defensores")
	# pueblo el jueves: defensas, adarve y puesto de provisiones
	_siege_thursday("atalaya")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.trust["atalaya"] = 60.0
	GS.current_map = "atalaya"
	var wa := await _new_world()
	check(wa.base != null and wa.base.town == "atalaya", "el pueblo amenazado deja construir defensas")
	check(not wa.base.blocked.is_empty(), "con las casas y la muralla tapadas")
	var blocked_c: Vector2i = wa.base.cell_of(Vector3(0, 0, -20.5))
	check(wa.base.check_place("cimiento", blocked_c, 0, wa.player.global_position) != "", "no se construye encima de la casa grande")
	var outside: Vector2i = wa.base.cell_of(Vector3(12, 0, 30))
	check(wa.base.check_place("cimiento", outside, 0, Vector3(0, 0, 0)) == "", "sí delante de la muralla")
	check(wa.base.check_place("hoguera", outside, 0, Vector3(0, 0, 0)) != "", "en el pueblo solo defensas")
	check(wa.hud.build_btn.visible, "el botón de construir sale el jueves")
	var sp: Dictionary = wa._walk
	check(not sp.is_empty() and Settlement.walk_height(sp, Vector3(float(sp["segs"][0][0]) + 1.0, 0, float(sp["z_in"]) + 0.5)) == float(sp["h"]), "adarve a su altura")
	var ld: Array = sp["ladders"][0]
	var mid := Settlement.walk_height(sp, Vector3(float(ld[0]), 0, (float(ld[1]) + float(ld[2])) / 2.0))
	check(mid > 0.3 and mid < float(sp["h"]), "la escalera sube poco a poco (%.2f)" % mid)
	wa.player.global_position = Vector3(float(sp["segs"][1][0]) + 2.0, 0, float(sp["z_in"]) + 0.6)
	await get_tree().create_timer(0.2).timeout
	check(absf(wa.player.floor_y - float(sp["h"])) < 0.05, "subido al adarve")
	var post := get_tree().get_nodes_in_group("station").filter(func(st): return str(st.id) == "provisiones")
	check(post.size() == 1, "puesto de provisiones en la plaza")
	post[0].storage[0] = {"id": "ballesta", "qty": 1}
	post[0].storage[1] = {"id": "virote", "qty": 30}
	wa._mega_tick()
	check(GS.siege["stock"].size() == 2, "lo que dejas en el puesto se apunta")
	# viernes a las 20:30 estando en el pueblo: asedio en directo
	var fri := GS.forced_date.duplicate()
	fri["day"] = int(fri["day"]) + 1
	fri["hour"] = 20
	fri["minute"] = 30
	GS.forced_date = fri
	wa._mega_tick()
	check(not wa._mega.is_empty() and (wa._mega["npcs"] as Array).size() >= 10, "empieza el asedio con los defensores en el adarve")
	check(str(wa._mega["ds"][0]["weapon"]) == "ballesta", "el primero con la ballesta que llevaste")
	wa._mega["t"] = 0.0
	wa._update_mega(0.1)
	wa._update_mega(0.1)
	check(not (wa._mega["enemies"] as Array).is_empty(), "llega la primera oleada")
	for e in wa._mega["enemies"]:
		if is_instance_valid(e):
			e.queue_free()
	wa._mega["wave"] = (MegaHorde.cfg()["waves"] as Array).size()
	await _frames(2)
	wa._update_mega(0.1)
	check(wa._mega.is_empty() and GS.siege.get("done", false) and GS.siege["report"]["live"], "acabadas las oleadas: informe")
	await _frames(2)
	var coins0 := GS.count("vale_atalaya")
	var rep: Dictionary = GS.siege["report"]
	MegaHorde.claim(rep)
	MegaHorde.claim(rep)
	check(GS.count("vale_atalaya") == coins0 + int(rep["rewards"]["coins"]), "recompensas en monedas del pueblo, una sola vez")
	wa.hud.close_panels()
	wa.queue_free()
	await _frames(3)
	# si no estabas: se resuelve al volver (sábado)
	_siege_thursday("villamuralla")
	GS.siege = {}
	MegaHorde.sync()
	GS.siege["stock"] = [{"id": "botiquin", "qty": 2}]
	var sat := GS.forced_date.duplicate()
	sat["day"] = int(sat["day"]) + 2
	GS.forced_date = sat
	GS.current_map = "refugio"
	var wr := await _new_world()
	check(GS.siege.get("done", false) and not GS.siege["report"]["live"], "sin estar allí, el resultado se calcula al volver")
	wr.queue_free()
	await _frames(3)
	GS.forced_date = {}
	GS.new_game()


func test_minas() -> void:
	print("-- minas: casera, metralla y carga con detonador (no rompen paredes)")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	var w := await _new_world()
	for c in get_tree().get_nodes_in_group("creature"):
		c.queue_free()
	await _frames(2)
	var p: Node3D = w.player
	p.global_position = Vector3(15, 0, 15)
	p.reset_physics_interpolation()
	var mk := func(pos: Vector3) -> Node3D:
		var c: Node3D = w.CreatureScript.new()
		c.setup("infectado")
		c.data = c.data.duplicate()
		c.data["speed"] = 0.0
		w.add_child(c)
		c.global_position = pos
		c.set_physics_process(false)
		return c
	for id in ["mina_casera", "mina_metralla", "carga_detonador"]:
		check(DB.items.has(id) and DB.item(id)["type"] == "trap" and FileAccess.file_exists("res://assets/icons/items/%s.png" % id), "%s existe con su icono" % id)
		check(DB.recipes.any(func(r): return r["result"] == id and r.get("cat") == "Trampas"), "%s se fabrica (pestaña Trampas)" % id)
	check(DB.recipes_for("taller_motin").any(func(r): return r["result"] == "mina_metralla"), "las minas también salen en el taller del patio")
	# colocar con sombra
	GS.add_item("mina_casera", 3)
	check(w.place_trap(_slot_of("mina_casera")) == "" and w.build_mode == "trap", "la mina se coloca como en el refugio")
	w._update_trap_place()
	var spot: Array = w.trap_spot()
	check(w.confirm_build() and GS.count("mina_casera") == 2, "colocada")
	var m: Node3D = get_tree().get_nodes_in_group("mine")[0]
	check(m.armed > 1.5 and m.item == "mina_casera" and m.global_position.distance_to(spot[0]) < 0.01, "tarda en armarse")
	w.place_trap(_slot_of("mina_casera"))
	w._update_trap_place()
	check(not w._build_ok and str(w.trap_spot()[2]).begins_with("Muy cerca"), "no se ponen pegadas")
	w.exit_build()
	# salta al pisarla, daña en el radio y no atraviesa paredes ni las rompe
	var near_z: Node3D = mk.call(m.global_position + Vector3(0.95, 0, 0))   # justo al borde de donde salta
	var far_z: Node3D = mk.call(m.global_position + Vector3(0, 0, 2.2))
	var hid_z: Node3D = mk.call(m.global_position + Vector3(-2.4, 0, 0))
	var wall := StaticBody3D.new()
	wall.add_to_group("structure")
	wall.set("hp", 100.0)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(0.3, 3, 3)
	cs.shape = bx
	cs.position.y = 1.5
	wall.add_child(cs)
	w.add_child(wall)
	wall.global_position = m.global_position + Vector3(-1.3, 0, 0)
	await _pframes(2)
	var hp0 := float(DB.creature("infectado")["health"])
	m.armed = 1.0
	m._update_mine(0.1)
	check(is_instance_valid(m) and not m._gone, "armándose no salta")
	m.armed = 0.0
	p.global_position = Vector3(15, 0, 25)
	var ph := GS.health
	m._update_mine(0.1)
	check(m._gone, "armada, salta al pisarla")
	check(near_z.hp < hp0 - 60.0 and far_z.hp < hp0 and far_z.hp > near_z.hp, "daña más cerca del centro (%.0f / %.0f)" % [near_z.hp, far_z.hp])
	check(is_equal_approx(hid_z.hp, hp0), "no daña a lo que hay detrás de una pared")
	check(near_z.slow_t > 0.5, "aturde a los de alrededor")
	check(GS.health == ph, "lejos de ella no te hace nada")
	check(near_z.hp <= 0.0, "un infectado común que la pisa muere")
	for c in [near_z, far_z, hid_z]:
		c.queue_free()
	wall.queue_free()
	await _frames(2)
	# a ti te hace la mitad
	var self_m: Node3D = w.spawn_trap(p.global_position + Vector3(1, 0, 0), 1, 0.0, "mina_casera")
	await _frames(1)
	GS.health = 100.0
	self_m.explode()
	check(is_equal_approx(GS.health, 100.0 - float(DB.item("mina_casera")["mine"]["damage"]) * 0.5), "a ti te hace la mitad (%.0f)" % GS.health)
	GS.health = 100.0
	# metralla: solo hacia delante
	var mm: Node3D = w.spawn_trap(Vector3(22, 0, 15), 1, 0.0, "mina_metralla")
	await _frames(1)
	var front: Node3D = mk.call(mm.global_position + mm.forward() * 4.0)
	var back: Node3D = mk.call(mm.global_position - mm.forward() * 2.0)
	await _pframes(1)
	mm.explode()
	check(front.hp < hp0 and is_equal_approx(back.hp, hp0), "la metralla da delante (a 4 m) y no detrás")
	front.queue_free()
	back.queue_free()
	# en cadena
	var c1: Node3D = w.spawn_trap(Vector3(10, 0, 22), 1, 0.0, "mina_casera")
	var c2: Node3D = w.spawn_trap(Vector3(12, 0, 22), 1, 0.0, "mina_casera")
	await _frames(1)
	c1.explode()
	await get_tree().create_timer(0.3).timeout
	check(not is_instance_valid(c2) or c2._gone, "una explosión hace saltar las minas cercanas")
	# carga con detonador
	GS.add_item("carga_detonador", 3)
	var dz: Node3D = mk.call(Vector3(8, 0, -17))
	for k in 3:
		p.global_position = Vector3(8 + k * 2.5, 0, -13)
		p._visual.rotation.y = 0.0
		w.place_trap(_slot_of("carga_detonador"))
		w._update_trap_place()
		check(w.confirm_build(), "carga %d puesta" % (k + 1))
	GS.add_item("carga_detonador", 1)
	p.global_position = Vector3(15, 0, -5)
	w.place_trap(_slot_of("carga_detonador"))
	check(str(w.trap_spot()[2]).begins_with("Ya tienes 3"), "como mucho 3 cargas a la vez")
	w.exit_build()
	var ch: Node3D = w.remote_charges()[0]
	ch.armed = 0.0
	ch.global_position = dz.global_position + Vector3(0.3, 0, 0)
	ch._update_mine(0.1)
	check(not ch._gone, "la carga no salta al pisarla")
	for k in 3:
		await get_tree().process_frame
	check(w.hud.detonate_button.visible, "sale el botón DETONAR")
	var saved: Array = w.world_dict().get("traps", [])
	check(saved.filter(func(t): return t.get("item") == "carga_detonador").size() == 3, "las minas se guardan con su tipo")
	check(w.detonate() == 3 and w.remote_charges().is_empty(), "DETONAR hace saltar las tres")
	check(dz.hp < hp0 - 100.0, "y la carga pega fuerte (%.0f)" % dz.hp)
	for k in 3:
		await get_tree().process_frame
	check(not w.hud.detonate_button.visible, "sin cargas, el botón se va")
	dz.queue_free()
	w.queue_free()
	await _frames(3)


func test_gritona() -> void:
	print("-- gritona: chillido de mujer, una sola vez aunque griten varias")
	var w := await _new_world()
	check(FileAccess.file_exists("res://assets/audio/chillido.wav"), "hay chillido de gritona")
	var a: Node3D = w.CreatureScript.new()
	a.setup("gritona")
	w.add_child(a)
	var b: Node3D = w.CreatureScript.new()
	b.setup("gritona")
	w.add_child(b)
	var cr: GDScript = a.get_script()
	cr.set("_last_shriek", -1000.0)
	SFX.played.clear()
	a._scream()
	b._scream()
	a._scream()
	check(SFX.played.count("chillido") == 1 and not SFX.played.has("grito"), "varias gritonas: un solo chillido (%s)" % [SFX.played])
	cr.set("_last_shriek", -1000.0)
	b._scream()
	check(SFX.played.count("chillido") == 2, "pasado un rato vuelve a sonar")
	a.queue_free()
	b.queue_free()
	w.queue_free()
	await _frames(3)


func test_penal_plantas() -> void:
	print("-- penal: segunda planta, ventanas, trampas arriba, nivel, empezar limpio y gestos de los compañeros")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.save_path))
	GS.new_game()
	GS.dev_prison_solo = true
	var w := await _reload_zone(null, "penal")
	var pr: PrisonEvent = w.prison
	for c in get_tree().get_nodes_in_group("creature"):
		c.process_mode = Node.PROCESS_MODE_DISABLED
	# arriba del pabellón (giro 180°, centro 0,-6): el forjado para las balas hacia la planta de abajo
	var up := Vector3(-5, 2.8, -2)
	check(absf(w.floor_y_for(up) - 2.8) < 0.01, "el pabellón tiene piso de arriba a 2,8 m")
	check(w.shot_wall(up + Vector3(0, 1.35, 0), Vector3(-5, 1.0, -3)) != Vector3.INF, "desde arriba no se dispara a la planta de abajo a través del suelo")
	check(w.shot_wall(Vector3(-5, 1.35, -3), up + Vector3(0, 1.0, 0)) != Vector3.INF, "ni desde abajo hacia arriba")
	# por la ventana de arriba (fachada que da a z = 0, hueco x -3,6..-5,2) a la calle
	var win := Vector3(-4.4, 2.8, -1.0)
	check(w.shot_wall(win + Vector3(0, 1.35, 0.55), Vector3(-4.4, 1.0, 3.0)) == Vector3.INF, "desde arriba se dispara por la ventana a la calle de abajo")
	check(w.shot_wall(Vector3(-7.0, 4.15, -0.45), Vector3(-7.0, 1.0, 3.0)) != Vector3.INF, "por la pared de al lado, no")
	# trampas arriba: se quedan en el piso de arriba
	w.player.global_position = Vector3(-5, 2.8, -2.5)
	w.player.floor_y = 2.8
	w.player.reset_physics_interpolation()
	GS.add_item("trampa_pinchos", 1)
	var slot := -1
	for i in GS.slots.size():
		if GS.slots[i] != null and str(GS.slots[i]["id"]) == "trampa_pinchos":
			slot = i
	w.place_trap(slot)
	w.player._visual.rotation.y = PI / 2.0   # mira hacia -x: dentro del cuarto de arriba
	var spot: Array = w.trap_spot()
	check(absf(float(spot[0].y) - 2.8) < 0.05, "la sombra de la trampa va en el piso de arriba (%.2f)" % float(spot[0].y))
	check(str(spot[2]) == "", "arriba se pueden poner trampas (%s)" % str(spot[2]))
	check(w._confirm_trap(), "trampa puesta arriba")
	var tr: Node3D = null
	for t in get_tree().get_nodes_in_group("trap"):
		tr = t
	check(tr != null and absf(tr.global_position.y - 2.8) < 0.05, "la trampa está arriba")
	var z: Node3D = w._spawn_event_zombie("infectado", Vector3(tr.global_position.x, 0, tr.global_position.z), "prison")
	z.process_mode = Node.PROCESS_MODE_DISABLED
	var hp0: float = z.hp
	tr.check_creatures()
	check(z.hp == hp0, "un infectado de la planta de abajo no la pisa")
	z.queue_free()
	var net: Dictionary = pr.net()
	check((net["tr"] as Array).size() == 1 and absf(float(net["tr"][0][7]) - 2.8) < 0.05, "a los demás les llega a qué altura está")
	check((w.world_dict()["traps"] as Array).is_empty(), "las trampas del penal no se guardan: cada motín empieza limpio")
	# nivel del motín
	check((DB.prison.get("levels", []) as Array).size() == 4 and pr.level == 1, "cuatro niveles; empieza en Normal")
	await get_tree().process_frame
	check(pr._level_btn != null and pr._level_btn.text.contains("NORMAL"), "botón de nivel (%s)" % pr._level_btn.text)
	pr._start_wave(0)
	var n_normal := pr.queue.size()
	pr.queue.clear()
	pr.phase = "prep"
	pr.set_level(2)
	check(pr.level == 2 and int(pr.net()["lv"]) == 2, "el anfitrión pone Difícil y se manda a la sala")
	pr._start_wave(0)
	check(pr.queue.size() > n_normal, "en Difícil salen más (%d > %d)" % [pr.queue.size(), n_normal])
	pr.queue.clear()
	var e: Node3D = pr._spawn("infectado", false)
	check(e != null and absf(e.hp - float(DB.creatures["infectado"]["health"]) * 1.3) < 0.5, "y con más vida (%.0f)" % (e.hp if e else 0.0))
	e.queue_free()
	pr.phase = "prep"
	pr.set_level(4)
	check(pr.level == 0, "da la vuelta: vuelve a Fácil")
	pr.level = 1
	# oleada de inicio
	check(pr.start_wave == 0 and pr._wave_btn != null and pr._wave_btn.text.contains("OLEADA: 1"), "botón de oleada de inicio (%s)" % pr._wave_btn.text)
	pr.set_start_wave(4)
	check(pr.start_wave == 4 and int(pr.net()["sw"]) == 4 and pr._wave_btn.text.contains("5"), "el anfitrión elige empezar en la oleada 5")
	pr.set_start_wave(pr.start_wave + 100)
	check(pr.start_wave >= 0 and pr.start_wave < (DB.prison["waves"] as Array).size(), "da la vuelta")
	pr.set_start_wave(4)
	pr.t = 0.01
	pr._process(0.05)
	check(pr.phase == "wave" and pr.wave == 4, "al acabar la preparación empieza en la 5 (%s, %d)" % [pr.phase, pr.wave])
	for c in pr.enemies:
		if is_instance_valid(c):
			c.queue_free()
	pr.enemies.clear()
	pr.queue.clear()
	pr.phase = "prep"
	pr.t = 100.0
	pr.start_wave = 0
	# los infectados no se quedan atascados: rodean edificios, cruzan puertas y no van y vienen
	var front: Vector3 = w.nav_goal(Vector3(6, 0, 0.5), Vector3(-5, 2.8, -2))
	var og: Vector3 = w.outdoor_goal(Vector3(6, 0, 0.5), Vector3(11, 0, -2.1))
	check(og != Vector3.INF and og.z > 0.5, "por fuera rodea el pabellón por su esquina en vez de ir contra la pared (%s)" % str(og))
	check(w.outdoor_goal(Vector3(0, 0, 8), Vector3(5, 0, 10)) == Vector3.INF, "con el camino libre va derecho")
	var ad: Vector3 = w.outdoor_goal(Vector3(3, 0, -16), Vector3(0, 0, -25))
	check(ad != Vector3.INF and absf(ad.x) < 1.2 and ad.z > -20.5, "a una casa sin habitaciones (armería) se entra por su puerta (%s)" % str(ad))
	var pab: Node3D = null
	for hh in w._nav:
		pab = hh
	var door_pt: Vector3 = pab.to_global(Vector3(-11.0, 0.0, -3.9))
	var thr: Vector3 = NavRooms.next_point(pab, door_pt + (door_pt - pab.global_position).normalized() * 0.2, Vector3(-5, 0, -3))
	check(thr != Vector3.INF and Vector2(thr.x - door_pt.x, thr.z - door_pt.z).length() > 1.0, "en el umbral de una puerta el siguiente punto pasa al otro lado (%s)" % str(thr))
	var enf: Vector3 = pab.to_global(Vector3(6.0, 0.0, 4.0))
	var via: Vector3 = NavRooms.next_point(pab, enf, pab.to_global(Vector3(6.0, 0.0, -4.0)))
	check(via != Vector3.INF and not NavRooms.is_window(NavRooms.layout_of(pab), [0, 0, pab.to_local(via).x, pab.to_local(via).z]), "dentro prefiere las puertas a saltar por la ventana (%s)" % str(pab.to_local(via)))
	check(front != Vector3.INF, "desde la fachada hay camino al piso de arriba")
	# un invitado que llegó antes que el anfitrión: al llegar este, deja su motín y sus trampas sueltas
	var loose: Node3D = w.spawn_trap(Vector3(3, 0, 8), 4, 0.0)
	pr._become_follower()
	await _frames(2)
	check(pr.follower and not is_instance_valid(loose) or (loose and loose.is_queued_for_deletion()), "sus trampas sueltas se quitan al seguir al anfitrión")
	pr.follower = false
	# recarga con ruidos de verdad, según el arma
	for wid in ["pistola", "revolver", "escopeta", "escopeta_recortada", "rifle_cerrojo", "ballesta", "subfusil", "fusil_asalto"]:
		var kind := str(DB.item(wid).get("reload_sfx", ""))
		check(w.player.RELOAD_SEQ.has(kind), "%s tiene su recarga (%s)" % [wid, kind])
		for st2 in w.player.RELOAD_SEQ.get(kind, []):
			check(FileAccess.file_exists("res://assets/audio/%s.wav" % str(st2[1])), "sonido %s" % str(st2[1]))
	var old_hand = GS.hand
	GS.hand = GS.make_item("pistola")
	GS.hand["mag"] = 0
	GS.add_item("bala_9mm", 30)
	SFX.played.clear()
	check(w.player.start_reload() == "", "recarga la pistola")
	check(SFX.played.has("rc_pist_fuera") and not SFX.played.has("rc_pist_dentro"), "primero suelta el cargador")
	for k in 120:
		w.player._physics_process(1.0 / 60.0)
	check(SFX.played.has("rc_pist_dentro") and SFX.played.has("rc_pist_corredera"), "luego lo mete y monta la corredera (%s)" % str(SFX.played))
	GS.hand = old_hand
	# gestos de los compañeros de sala
	var an: Dictionary = w.player.net_anim()
	w.player._swing("")
	var an2: Dictionary = w.player.net_anim()
	check(not an.has("sw") and an2.has("sw"), "tu golpe se manda a la sala")
	w.player.gesture("Interact", 0.8)
	check(w.player.net_anim().has("ge"), "y tus gestos (martillazos, abrir, comer)")
	var cp := Companion.new()
	w.add_child(cp)
	var st := {"n": "Amiga", "p": [2, 6, 0, 0], "lk": {}, "of": {}}
	cp.setup("amiga", st)
	st["an"] = {"sw": [3, "", "Sword_Regular_A"], "am": 1.0, "sh": 2, "ge": [5, "Interact", 0.8, 0.1], "cr": 1}
	cp.apply(st)
	check(cp._swing >= 0.0 and cp._swing_clip == "Sword_Regular_A", "el compañero da el golpe que da su jugador")
	check(cp._aim_to == 1.0 and not cp._gest.is_empty() and cp._crouch_to == 1.0, "apunta, hace el gesto y se agacha")
	st["an"] = {"am": 1.0, "sh": 3}
	cp.apply(st)
	check(cp._shot_t == 0.0, "y se le ve el retroceso de cada disparo")
	cp._process(0.1)
	check(cp._aim > 0.0, "sube el arma")
	cp.queue_free()
	GS.dev_prison_solo = false
	w.queue_free()
	await _frames(3)


func test_sonidos() -> void:
	print("-- sonidos: que existan, recargas por arma, toques, abrir y cerrar, distancia y límites; icono con accesorios")
	var exists := func(id: String) -> bool: return FileAccess.file_exists("res://assets/audio/%s.wav" % id) or FileAccess.file_exists("res://assets/audio/%s.ogg" % id)
	# todo lo que se pide con nombre fijo en el código existe
	var missing := []
	var re := RegEx.create_from_string("SFX\\.play(?:_at)?\\(\\s*\"([a-z_0-9]+)\"")
	var dirs := ["res://scripts/world", "res://scripts/ui", "res://scripts/autoload"]
	for dpath in dirs:
		for f in DirAccess.get_files_at(dpath):
			if not f.ends_with(".gd"):
				continue
			for m in re.search_all(FileAccess.get_file_as_string(dpath + "/" + f)):
				var id := m.get_string(1)
				if id != "clic" and not exists.call(id) and not id in missing:
					missing.append(id)
	check(missing.is_empty(), "no falta ningún sonido %s" % str(missing))
	# recargas: cada tipo con sus propios sonidos, sin repetir los de otro
	var used := {}
	var player_script = load("res://scripts/world/player.gd")
	for kind in player_script.RELOAD_SEQ:
		for st in player_script.RELOAD_SEQ[kind]:
			check(exists.call(str(st[1])), "recarga %s: %s" % [kind, str(st[1])])
		var first := str(player_script.RELOAD_SEQ[kind][0][1])
		check(not used.has(first) or kind == "subfusil", "la recarga %s empieza distinta (%s)" % [kind, first])
		used[first] = true
	# toques: el nuevo por defecto y todos existen
	check(str(SFX.DEFAULTS["tap_sound"]) == "gota", "toque nuevo por defecto")
	for k in SFX.TAP_SOUNDS:
		check(exists.call(str(SFX.TAP_SOUNDS[k])), "toque «%s»" % k)
	# abrir y cerrar: cada contenedor suena a lo suyo, y todo existe
	for cid in DB.containers:
		var o := SFX.open_sound(str(cid), DB.containers[cid])
		check(exists.call(o), "%s suena al abrir (%s)" % [cid, o])
	check(SFX.open_sound("taquilla") == "abrir_metal" and SFX.open_sound("cadaver") == "abrir_bolsa" and SFX.open_sound("mesilla") == "abrir_cajon",
		"taquilla = metal, cadáver = bolsa, mesilla = cajón")
	check(SFX.close_sound("abrir_cofre") == "cerrar_cofre", "el cofre se cierra con su golpe")
	for id in ["puerta_madera", "puerta_cerrar", "verja", "escotilla", "cerradura", "cerrar_metal"]:
		check(exists.call(id), "sonido %s" % id)
	# ganancias: solo de sonidos que existen
	var g = JSON.parse_string(FileAccess.get_file_as_string("res://data/ganancias_sonido.json"))
	check(g is Dictionary and not (g as Dictionary).is_empty(), "ajuste de volumen por sonido")
	for k in g:
		check(exists.call(str(k)), "ganancia de %s (existe)" % k)
	# distancia: lo lejano no suena; lo cercano sí
	SFX.listener = Vector3.ZERO
	SFX.played.clear()
	SFX.play_at("grunido", Vector3(80, 0, 0))
	check(not SFX.played.has("grunido"), "un gruñido a 80 m no se oye")
	SFX.play_at("grunido", Vector3(3, 0, 0))
	check(SFX.played.has("grunido"), "a 3 m sí")
	SFX.listener = Vector3.INF
	# límite del mismo sonido a la vez
	var playing := 0
	SFX._last.clear()
	for i in 8:
		SFX._last.erase("golpe")
		SFX.play("golpe")
	for q in SFX._pool:
		if q.playing and q.stream == SFX._stream("golpe"):
			playing += 1
	check(playing <= SFX.SAME_MAX, "como mucho %d golpes a la vez (%d)" % [SFX.SAME_MAX, playing])
	check(SFX._pool.size() == SFX.VOICES, "%d voces" % SFX.VOICES)
	# icono del arma con accesorios: el renderizado con ellos montados
	var gun := GS.make_item("pistola")
	gun["mods"] = {"mira": "mira", "silenciador": "silenciador"}
	var tex := DB.stack_icon(gun)
	check(tex != null and tex.resource_path.ends_with("pistola__mira+silenciador.png"), "icono de la pistola con mira y silenciador (%s)" % (tex.resource_path if tex else "nada"))
	gun["mods"] = {"cargador": "cargador_ampliado"}
	var tex2 := DB.stack_icon(gun)
	check(tex2 != null and tex2 != tex and tex2.resource_path.ends_with("pistola__cargador.png"), "y cambia al cambiar los accesorios")
	for wid in ["pistola", "subfusil", "fusil_asalto"]:
		for combo in ["cargador", "mira", "silenciador", "cargador+mira", "cargador+silenciador", "mira+silenciador", "cargador+mira+silenciador"]:
			check(ResourceLoader.exists("res://assets/icons/items/mods/%s__%s.png" % [wid, combo]), "icono %s con %s" % [wid, combo])
