class_name KeyDoor
extends StaticBody3D
## Puerta blindada del búnker: se abre con la tarjeta de su planta (se gasta). En el búnker de la Base Centinela
## (zonas bunker_*) la primera puerta abre la incursión: todo queda abierto 24 h y luego se repone entero
## (GS.bunker_start/bunker_tick/bunker_reset). En otros sitios (barco, reactor) cada puerta dura un día.
## Se recuerda en GS.cleared[clave] = hora a la que se abrió.

var card := "tarjeta_verde"
var key := ""
var is_open := false
var _leaf: Node3D
var _shape: CollisionShape3D
var _lamp: MeshInstance3D


func setup(p_card: String, p_key: String, width: float, along_x: bool) -> void:
	card = p_card
	key = p_key
	add_to_group("interactable")
	add_to_group("key_door")
	if along_x:
		rotation.y = PI / 2.0
	var col := Color(str(DB.item(card).get("color", "5fbf5a")))
	var frame := Color("3b3e40")
	add_child(Builder.part(Builder.box(Vector3(0.25, Bunker.WALL_H, 0.5)), frame, Vector3(-width / 2.0 + 0.12, Bunker.WALL_H / 2.0, 0)))
	add_child(Builder.part(Builder.box(Vector3(0.25, Bunker.WALL_H, 0.5)), frame, Vector3(width / 2.0 - 0.12, Bunker.WALL_H / 2.0, 0)))
	add_child(Builder.part(Builder.box(Vector3(width, 0.25, 0.5)), frame, Vector3(0, Bunker.WALL_H - 0.12, 0)))
	_leaf = Node3D.new()
	add_child(_leaf)
	var w := width - 0.5
	_leaf.add_child(Builder.part(Builder.box(Vector3(w, Bunker.WALL_H - 0.3, 0.3)), Color("8c949a"), Vector3(0, (Bunker.WALL_H - 0.3) / 2.0, 0)))
	_leaf.add_child(Builder.part(Builder.box(Vector3(w, 0.05, 0.32)), col, Vector3(0, Bunker.WALL_H - 0.28, 0), 0.8))   # se ve desde arriba
	for side in [-1.0, 1.0]:   # franjas amarillas y negras en el suelo, a los dos lados
		for k in 5:
			var stripe := Builder.part(Builder.box(Vector3(w / 5.0 - 0.04, 0.02, 0.35)), Color("d9b21f") if k % 2 == 0 else Color("1d1d1b"),
				Vector3(-w / 2.0 + w / 10.0 + k * w / 5.0, 0.06, side * 0.55))
			add_child(stripe)
	for y in [0.35, 0.8]:
		_leaf.add_child(Builder.part(Builder.box(Vector3(w - 0.1, 0.08, 0.2)), Color("50565a"), Vector3(0, y, 0)))
	# franja del color de la tarjeta y lector con luz
	_leaf.add_child(Builder.part(Builder.box(Vector3(w, 0.12, 0.18)), col, Vector3(0, Bunker.WALL_H - 0.45, 0), 0.6))
	for z in [-0.14, 0.14]:
		add_child(Builder.part(Builder.box(Vector3(0.18, 0.3, 0.06)), Color("26292b"), Vector3(width / 2.0 - 0.12, 1.0, z * 2.0)))
	_lamp = Builder.part(Builder.box(Vector3(0.1, 0.06, 0.32)), Color(0.9, 0.2, 0.15), Vector3(width / 2.0 - 0.12, 1.25, 0), 2.0)
	_lamp.material_override = _lamp.material_override.duplicate()   # (los de Builder se comparten: si no, se encenderían todas)
	add_child(_lamp)
	_shape = CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(width, Bunker.WALL_H, 0.4)
	_shape.shape = b
	_shape.position.y = Bunker.WALL_H / 2.0
	add_child(_shape)
	if key.begins_with(GS.BUNKER_PREFIX):   # búnker: abierta mientras dure la incursión (GS.bunker_*)
		if GS.cleared.has(key) and GS.bunker_left() > 0.0:
			_set_open(false)
	elif GS.now() - float(GS.cleared.get(key, -1e12)) < float(DB.bal("house_refill_seconds", 86400)):
		_set_open(false)


func can_interact() -> bool:
	return not is_open


func interact_reach() -> float:
	return 1.6


func action_label() -> String:
	return "Abrir (%s)" % DB.item_name(card).to_lower()


func action_icon() -> String:
	return "puerta_abrir"


func interact(_by: Node3D) -> void:
	if is_open:
		return
	if GS.count(card) <= 0:
		GS.message.emit("Necesitas la %s" % DB.item_name(card).to_lower())
		SFX.play("error")
		return
	GS.remove_item(card, 1)
	if key.begins_with(GS.BUNKER_PREFIX):
		var first := GS.bunker_left() <= 0.0
		GS.bunker_start()
		if first:
			GS.message.emit("El búnker queda abierto 24 horas; después se cerrará y se repondrá")
	GS.cleared[key] = GS.now()
	SFX.play("cerradura")
	get_tree().create_timer(0.3).timeout.connect(func(): SFX.play("abrir_metal", -2.0))
	GS.message.emit("La %s abre la puerta" % DB.item_name(card).to_lower())
	_set_open(true)


func _set_open(animate: bool) -> void:
	is_open = true
	_shape.set_deferred("disabled", true)
	remove_from_group("interactable")
	(_lamp.material_override as StandardMaterial3D).albedo_color = Color(0.3, 0.95, 0.4)
	(_lamp.material_override as StandardMaterial3D).emission = Color(0.3, 0.95, 0.4)
	if animate:
		var tw := create_tween()
		tw.tween_property(_leaf, "position:y", Bunker.WALL_H - 0.35, 0.8).set_trans(Tween.TRANS_SINE)
	else:
		_leaf.position.y = Bunker.WALL_H - 0.35
