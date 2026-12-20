extends SceneTree
## Pasa las animaciones de las Universal Animation Library 1 y 2 (Quaternius, CC0; third_party/ual y ual2)
## al esqueleto de CharacterModel y las guarda en assets/characters/animaciones.res.
##   godot --headless -s res://tools/bake_anims.gd

const OUT := "res://assets/characters/animaciones.res"
const FPS := 30.0
const ORDER := ["hips", "spine", "head", "leg_l", "knee_l", "foot_l", "leg_r", "knee_r", "foot_r",
	"arm_l", "elbow_l", "hand_l", "arm_r", "elbow_r", "hand_r"]
## Librerías de origen (las dos de Quaternius, CC0). La 2 usa los nombres de hueso del maniquí de Unreal.
##   aim: hueso que marca hacia dónde apunta cada miembro (origen -> hijo); %s = lado
const SOURCES := [
	{"path": "res://third_party/ual/AnimationLibrary_Godot_Standard.gltf", "side_upper": true, "hips": "DEF-hips",
		"toe": ["DEF-toe.L", "DEF-foot.L"], "ref": ["Idle_Loop"], "skip": [],
		"map": {"hips": "DEF-hips", "spine": "DEF-spine.003", "head": "DEF-head",
			"leg_l": "DEF-thigh.L", "knee_l": "DEF-shin.L", "foot_l": "DEF-foot.L",
			"leg_r": "DEF-thigh.R", "knee_r": "DEF-shin.R", "foot_r": "DEF-foot.R",
			"arm_l": "DEF-upper_arm.L", "elbow_l": "DEF-forearm.L", "hand_l": "DEF-hand.L",
			"arm_r": "DEF-upper_arm.R", "elbow_r": "DEF-forearm.R", "hand_r": "DEF-hand.R"},
		"aim": {"leg": ["knee", "DEF-shin.%s"], "knee": ["foot", "DEF-foot.%s"], "arm": ["elbow", "DEF-forearm.%s"], "elbow": ["hand", "DEF-hand.%s"]}},
	{"path": "res://third_party/ual2/UAL2_Standard.glb", "side_upper": false, "hips": "pelvis",
		"toe": ["ball_l", "foot_l"], "ref": ["Yes", "Idle_No_Loop", "Idle_Rail_Call", "Idle_TalkingPhone_Loop"], "skip": ["A_TPose"],
		"map": {"hips": "pelvis", "spine": "spine_03", "head": "Head",
			"leg_l": "thigh_l", "knee_l": "calf_l", "foot_l": "foot_l",
			"leg_r": "thigh_r", "knee_r": "calf_r", "foot_r": "foot_r",
			"arm_l": "upperarm_l", "elbow_l": "lowerarm_l", "hand_l": "hand_l",
			"arm_r": "upperarm_r", "elbow_r": "lowerarm_r", "hand_r": "hand_r"},
		"aim": {"leg": ["knee", "calf_%s"], "knee": ["foot", "foot_%s"], "arm": ["elbow", "lowerarm_%s"], "elbow": ["hand", "hand_%s"]}},
]


func _init() -> void:
	CuerpoC.enabled = false   # se hornea sobre las articulaciones del cuerpo de piezas (las de siempre)
	var model := CharacterModel.new({"sex": "m"})
	root.add_child(model)
	await process_frame
	var set := AnimSet.new()
	for src: Dictionary in SOURCES:
		if not _bake(src, model, set):
			quit(1)
			return
	var e2 := ResourceSaver.save(set, OUT, ResourceSaver.FLAG_COMPRESS)
	print("clips: ", set.clips.size(), " guardado: ", e2 == OK)
	quit(0)


func _bake(src: Dictionary, model: CharacterModel, set: AnimSet) -> bool:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_file(ProjectSettings.globalize_path(src["path"]), st)
	if err != OK:
		push_error("no se pudo leer " + src["path"])
		return false
	var scene: Node = doc.generate_scene(st)
	root.add_child(scene)
	var map: Dictionary = src["map"]
	var aim: Dictionary = src["aim"]
	var skel: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
	var to_scene := _xf_to(skel, scene)
	# el modelo de la librería mira a +Z; el nuestro a -Z
	var flip := Basis(Vector3.UP, PI)
	if (to_scene * skel.get_bone_global_rest(skel.find_bone(src["toe"][0]))).origin.z < (to_scene * skel.get_bone_global_rest(skel.find_bone(src["toe"][1]))).origin.z:
		flip = Basis.IDENTITY
	# pose de referencia de los brazos: de pie con los brazos caídos (de las candidatas, la de manos más bajas)
	var ref_clip := ""
	var best := INF
	for c: String in src["ref"]:
		if not ap.has_animation(c):
			continue
		ap.play(c)
		ap.seek(0.0, true)
		var hy: float = (to_scene * skel.get_bone_global_pose(skel.find_bone(map["hand_l"]))).origin.y + (to_scene * skel.get_bone_global_pose(skel.find_bone(map["hand_r"]))).origin.y
		if hy < best:
			best = hy
			ref_clip = c
	print(src["path"].get_file(), ": referencia de brazos = ", ref_clip)
	var ref_pose := {}
	ap.play(ref_clip)
	ap.seek(0.0, true)
	for jn: String in ORDER:
		ref_pose[jn] = flip * (to_scene.basis * skel.get_bone_global_pose(skel.find_bone(map[jn])).basis).orthonormalized()
	# reposo de las dos partes y desfase de giro entre ellas
	var t_rest := {}
	var axis := {}
	var off := {}
	for jn: String in ORDER:
		t_rest[jn] = model._rest_global(model.j[jn]).basis.orthonormalized()
	for jn: String in ORDER:
		var kind: String = jn.get_slice("_", 0)
		if aim.has(kind):
			var child: String = aim[kind][0] + "_" + jn.get_slice("_", 1)
			var d: Vector3 = model._rest_global(model.j[child]).origin - model._rest_global(model.j[jn]).origin
			axis[jn] = (t_rest[jn] as Basis).inverse() * d.normalized()
		var sb := flip * (to_scene.basis * skel.get_bone_global_rest(skel.find_bone(map[jn])).basis).orthonormalized()
		if kind in ["arm", "elbow", "hand"]:
			sb = ref_pose[jn]   # brazos: se comparan con el reposo de pie (palmas hacia dentro), no con la T
		off[jn] = sb.inverse() * (t_rest[jn] as Basis)
	var hip_src := (to_scene * skel.get_bone_global_rest(skel.find_bone(src["hips"]))).origin.y
	var hip_ours: float = model.j["hips"].position.y
	for name in ap.get_animation_list():
		if name in src["skip"] or set.clips.has(name):
			continue
		var anim := ap.get_animation(name)
		var n := maxi(2, int(ceil(anim.length * FPS)) + 1)
		var rot := {}
		for jn: String in ORDER:
			rot[jn] = PackedFloat32Array()
		var hy := PackedFloat32Array()
		ap.play(name)
		for f in n:
			ap.seek(minf(float(f) / FPS, anim.length), true)
			var g := {}
			for jn: String in ORDER:
				var sb := flip * (to_scene.basis * skel.get_bone_global_pose(skel.find_bone(map[jn])).basis).orthonormalized()
				var gb: Basis = (sb * (off[jn] as Basis)).orthonormalized()
				var kind: String = jn.get_slice("_", 0)
				if aim.has(kind):
					var side: String = jn.get_slice("_", 1)
					var src_a := flip * (to_scene * skel.get_bone_global_pose(skel.find_bone(map[jn]))).origin
					var src_b := flip * (to_scene * skel.get_bone_global_pose(skel.find_bone(aim[kind][1] % (side.to_upper() if src["side_upper"] else side)))).origin
					var want := (src_b - src_a).normalized()
					var now: Vector3 = (gb * (axis[jn] as Vector3)).normalized()
					if now.dot(want) < 0.9999:
						gb = (Basis(Quaternion(now, want)) * gb).orthonormalized()
				g[jn] = gb
			for jn: String in ORDER:
				var par := String(model.j[jn].get_parent().name)
				var pb: Basis = g[par] if g.has(par) else Basis.IDENTITY
				var q := (pb.inverse() * (g[jn] as Basis)).orthonormalized().get_rotation_quaternion()
				rot[jn].append_array(PackedFloat32Array([q.x, q.y, q.z, q.w]))
			var hp := (to_scene * skel.get_bone_global_pose(skel.find_bone(src["hips"]))).origin.y
			hy.append((hp - hip_src) * hip_ours / hip_src)
		set.clips[name] = {"fps": FPS, "frames": n, "rot": rot, "hy": hy}
	scene.queue_free()
	return true


func _xf_to(n: Node3D, top: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var p: Node = n
	while p != null and p != top:
		if p is Node3D:
			t = (p as Node3D).transform * t
		p = p.get_parent()
	return t
