extends StaticBody3D
## Pieza de construcción: cimiento, pared, puerta o valla de pinchos (data/structures.json).
## Tiene niveles (madera → piedra → metal) y vida: en los asaltos al refugio los Chatarreros y su coche blindado
## la golpean (`take_hit`); a 0 se rompe (`base.destroy`). Se repara en Construir → Reparar.
## La valla de pinchos ("spikes") hiere a lo que la toca y se gasta con cada pinchazo.

signal broken(piece: Node3D)

var id := ""
var kind := ""          # foundation | wall | door
var tier := 0
var key := ""           # casilla "i,j" o borde "i,j,d"
var hp := 0.0
var is_open := false
var flip := 0          # puertas: bit 1 = bisagra a la derecha, bit 2 = abre hacia el otro lado (botón Girar)
var _visual: Node3D
var _shape: CollisionShape3D
var _bar: Node3D            # barra de vida: sale al recibir un golpe
var _bar_fill: MeshInstance3D
var _bar_t := 0.0
var _cd := {}               # pinchos: criatura -> segundos hasta poder volver a pincharla
var _spike_t := 0.0


func setup(p_id: String, p_tier: int, p_key: String) -> void:
	id = p_id
	kind = str(DB.structures[id]["kind"])
	tier = p_tier
	key = p_key
	add_to_group("structure")
	if kind == "door":
		add_to_group("interactable")
	if kind != "foundation":
		_shape = CollisionShape3D.new()
		var b := BoxShape3D.new()
		# más grueso que el dibujo (0,25 m): con 0,3 el personaje se metía un poco en la pared
		b.size = Vector3(2.0, 1.4, 0.55) if kind == "spikes" else Vector3(2.0, 2.6, 0.5)
		_shape.shape = b
		_shape.position.y = b.size.y / 2.0
		add_child(_shape)
	set_physics_process(kind == "spikes")
	set_process(false)   # solo mientras se ve la barra de vida
	_rebuild()


func tier_data() -> Dictionary:
	return DB.structure_tier(id, tier)


func display_name() -> String:
	return str(tier_data().get("name", id))


func max_tier() -> int:
	return (DB.structures[id]["tiers"] as Array).size() - 1


func set_tier(t: int) -> void:
	tier = t
	_rebuild()


func max_hp() -> float:
	return float(tier_data().get("hp", 100))


func damaged() -> bool:
	return hp < max_hp() - 0.5


func _rebuild() -> void:
	if _visual:
		_visual.queue_free()
	var mk := str(tier_data().get("style", kind)) if kind == "spikes" else kind   # sacos terreros y alambre: su propio dibujo
	_visual = Builder.merge(Builder.structure_mesh(mk, Color(str(tier_data().get("color", "888888"))), flip & 1 == 1))
	if str(tier_data().get("style", "")) == "ladrillo":   # hormigón armado: gris cemento con ladrillos
		for mi in _visual.find_children("*", "MeshInstance3D", true, false):
			if not (mi as Node).get_parent().has_meta("no_merge"):
				(mi as MeshInstance3D).material_override = Builder.brick_mat()
	_visual.rotation_degrees.y = 180.0 if flip & 2 else 0.0
	add_child(_visual)
	hp = max_hp()
	_apply_door()
	_refresh_bar()


# ------------------------------------------------------------------ daño

## Golpe de un Chatarrero, de un infectado del asalto o embestida del coche. A 0 se rompe.
func take_hit(dmg: float, _from: Node3D = null) -> void:
	if hp <= 0.0 or kind == "foundation":
		return
	hp -= dmg
	_bar_t = 4.0
	set_process(true)
	_refresh_bar()
	if _visual and is_inside_tree():
		var tw := create_tween()
		_visual.position = Vector3(randf_range(-0.04, 0.04), 0, randf_range(-0.04, 0.04))
		tw.tween_property(_visual, "position", Vector3.ZERO, 0.12)
	if hp <= 0.0:
		hp = 0.0
		SFX.play_at("reventar", global_position, -2.0)
		broken.emit(self)
		var b := get_parent()
		if b and b.has_method("destroy"):
			b.destroy(self)
		else:
			queue_free()
	else:
		SFX.play_at("golpe", global_position, -8.0, 0.15)


## Reparada del todo (Construir → Reparar).
func repair() -> void:
	hp = max_hp()
	_refresh_bar()


func _refresh_bar() -> void:
	var show := damaged() and _bar_t > 0.0
	if not show:
		if _bar:
			_bar.visible = false
		return
	if _bar == null:
		_bar = Node3D.new()
		_bar.position.y = (1.7 if kind == "spikes" else 2.95)
		var bg := MeshInstance3D.new()
		var qb := QuadMesh.new()
		qb.size = Vector2(1.3, 0.13)
		bg.mesh = qb
		bg.material_override = _bar_mat(Color(0.1, 0.1, 0.1, 0.8))
		_bar.add_child(bg)
		_bar_fill = MeshInstance3D.new()
		var qf := QuadMesh.new()
		qf.size = Vector2(1.24, 0.08)
		_bar_fill.mesh = qf
		_bar_fill.position.z = 0.002
		_bar_fill.material_override = _bar_mat(Color("e0a53a"))
		_bar.add_child(_bar_fill)
		add_child(_bar)
	_bar.visible = true
	var r := clampf(hp / max_hp(), 0.0, 1.0)
	_bar_fill.scale.x = maxf(r, 0.01)
	_bar_fill.position.x = -0.62 * (1.0 - r)
	(_bar_fill.material_override as StandardMaterial3D).albedo_color = Color("d9483a") if r < 0.35 else Color("e0a53a")


func _bar_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _process(delta: float) -> void:
	if _bar_t > 0.0:
		_bar_t -= delta
		if _bar_t <= 0.0:
			_refresh_bar()
			set_process(false)


## Valla de pinchos: hiere a las criaturas pegadas a ella (no a ti); cada pinchazo la gasta un poco.
func _physics_process(delta: float) -> void:
	if kind != "spikes":   # (Godot vuelve a encender el proceso al entrar en el árbol: solo pincha la valla)
		set_physics_process(false)
		return
	for k in _cd.keys():
		_cd[k] = float(_cd[k]) - delta
		if float(_cd[k]) <= 0.0:
			_cd.erase(k)
	_spike_t -= delta
	if _spike_t > 0.0 or hp <= 0.0:
		return
	_spike_t = 0.25
	prick()


## Pincha a las criaturas que estén tocando la valla. Devuelve cuántas.
func prick() -> int:
	var n := 0
	var reach := float(DB.bal("spike_reach", 0.75))
	var along := global_basis.x.normalized()
	for c in get_tree().get_nodes_in_group("creature"):
		var node := c as Node3D
		if node == null or not node.visible or float(node.get("hp")) <= 0.0 or node.is_in_group("vehicle") or _cd.has(node.get_instance_id()) or node.get("puppet") == true:
			continue
		var d := node.global_position - global_position
		d.y = 0.0
		var a := d.dot(along)
		if absf(a) > 1.1:
			continue
		if (d - along * a).length() > reach:
			continue
		_cd[node.get_instance_id()] = float(DB.bal("spike_cooldown", 1.2))
		if tier_data().has("slow"):   # alambre de espino: los frena un rato
			node.slow_t = 1.6
			node.slow_mult = float(tier_data()["slow"])
		if float(tier_data().get("damage", 12)) <= 0.0:   # sacos terreros: solo cortan el paso
			continue
		node.take_damage(float(tier_data().get("damage", 12)), false, false, "picar")
		n += 1
		take_hit(float(tier_data().get("wear", 6)), null)
		if hp <= 0.0:
			break
	return n


# ------------------------------------------------------------------ puerta

func can_interact() -> bool:
	return kind == "door"


func action_label() -> String:
	return "Cerrar" if is_open else "Abrir"


func interact(_by: Node3D) -> void:
	if kind != "door":
		return
	is_open = not is_open
	_apply_door(true)
	SFX.play_at("puerta_madera" if is_open else "puerta_cerrar", global_position)


var _door_tw: Tween


## Abre o cierra la hoja; al tocarla gira poco a poco (al cargar la partida va directa).
func _apply_door(animate := false) -> void:
	if kind != "door":
		return
	var hinge := _visual.get_node_or_null("Hinge") as Node3D
	var to := (95.0 if is_open else 0.0) * (-1.0 if flip & 1 else 1.0)
	if hinge:
		if _door_tw and _door_tw.is_valid():
			_door_tw.kill()
		if animate and is_inside_tree():
			_door_tw = create_tween()
			_door_tw.tween_property(hinge, "rotation_degrees:y", to, float(DB.bal("door_seconds", 0.5))) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if is_open else Tween.EASE_IN_OUT)
		else:
			hinge.rotation_degrees.y = to
	if _shape:
		_shape.set_deferred("disabled", is_open)


func to_dict() -> Dictionary:
	var d := {"id": id, "key": key, "tier": tier, "open": is_open}
	if flip != 0:
		d["flip"] = flip
	if damaged():
		d["hp"] = snappedf(hp, 0.1)
	return d
