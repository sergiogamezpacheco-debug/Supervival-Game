class_name FishSpot
extends Node3D
## Sitio de pesca (Puerto de la Caleta): ondas en el agua donde hay peces. Con la caña de pescar en la mochila:
## «Pescar» lanza el anzuelo (sale el corcho); cuando pica, el corcho se hunde y el botón pasa a «¡Tira!»: si lo
## tocas a tiempo sacas el pez (world.fish_action). Cada sitio da unos pocos peces por visita (`stock`).

var stock := 5
var fishing := false
var biting := false
var bobber: Node3D
var _rings: Array = []
var _t := 0.0


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("fish_spot")
	_t = randf() * 3.0
	for k in 2:
		var r := Builder.part(Builder.cyl(0.9, 0.9, 0.01), Color(0.85, 0.95, 1.0, 0.45), Vector3(0, 0.09, 0), 0.4)
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.material_override = r.material_override.duplicate()   # los materiales de Builder se comparten
		add_child(r)
		_rings.append(r)
	bobber = Node3D.new()
	bobber.visible = false
	bobber.position = Vector3(0, 0.1, 0)
	bobber.add_child(Builder.part(Builder.sphere(0.09), Color("e8e2d0"), Vector3(0, 0.0, 0)))
	bobber.add_child(Builder.part(Builder.sphere(0.07), Color("c8322b"), Vector3(0, 0.08, 0)))
	bobber.add_child(Builder.part(Builder.cyl(0.012, 0.012, 0.16), Color("2b2b2b"), Vector3(0, 0.18, 0)))
	add_child(bobber)


func can_interact() -> bool:
	return stock > 0 or fishing


func interact_reach() -> float:
	return 3.0


func action_label() -> String:
	if not fishing:
		return "Pescar"
	return "¡Tira!" if biting else "Esperando…"


func interact(_by: Node3D) -> void:
	var w := get_tree().get_first_node_in_group("world")
	if w and w.has_method("fish_action"):
		w.fish_action(self)


func set_fishing(on: bool) -> void:
	fishing = on
	biting = false
	bobber.visible = on


func _process(delta: float) -> void:
	_t += delta
	for k in _rings.size():
		var ph := fmod(_t * 0.5 + k * 0.5, 1.0)
		var r: MeshInstance3D = _rings[k]
		r.scale = Vector3.ONE * lerpf(0.3, 1.4, ph) if stock > 0 else Vector3.ONE * 0.01
		(r.material_override as StandardMaterial3D).albedo_color.a = 0.45 * (1.0 - ph)
	if bobber.visible:
		bobber.position.y = (-0.12 + sin(_t * 30.0) * 0.04) if biting else (0.1 + sin(_t * 2.5) * 0.025)
