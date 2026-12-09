extends CharacterBody3D
class_name ZombiePS1

signal hit_taken(hp_left: int, was_crit: bool)
signal bit_target(target_node: Node3D)

@export var base_shamble_speed: float = 0.96
@export var turn_speed: float = 3.6
@export var max_hp: int = 4
@export var bite_reach_m: float = 0.98
@export var bite_cooldown_sec: float = 2.15

var hp: int = 4
var is_dead: bool = false
var target_node: Node3D
var spawn_pos: Vector3 = Vector3(2.25, 0.0, -1.55)

var model_root: Node3D
var model_instance: Node3D
var anim_player: AnimationPlayer
var skeleton: Skeleton3D
var col_node: CollisionShape3D

var _walk_anim_name: String = ""
var _death_anim_name: String = ""
var _eat_anim_name: String = ""
var _death_anim_time: float = 0.0
var _hips_idx: int = -1
var _spine_idx: int = -1
var _spine1_idx: int = -1
var _spine2_idx: int = -1
var _neck_idx: int = -1
var _head_idx: int = -1
var _l_shoulder_idx: int = -1
var _r_shoulder_idx: int = -1
var _l_arm_idx: int = -1
var _r_arm_idx: int = -1
var _l_forearm_idx: int = -1
var _r_forearm_idx: int = -1
var _l_hand_idx: int = -1
var _r_hand_idx: int = -1
var _l_upleg_idx: int = -1
var _l_leg_idx: int = -1
var _l_foot_idx: int = -1
var _r_upleg_idx: int = -1
var _r_leg_idx: int = -1
var _r_foot_idx: int = -1
var _hips_rest_pos: Vector3 = Vector3(0.0, 93.0, -1.0)

# Ragdoll fisico real (11 RigidBody3D em escala 1:1m + 10 ConeTwistJoint3D -> zero explosao Mixamo 0.01!)
var ragdoll_active: bool = false
var ragdoll_root: Node3D
var _ragdoll_parts: Array[Dictionary] = []
var _ragdoll_time: float = 0.0
var _last_hit_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var _last_impulse: float = 1.0

# Suavizador de ossos para transicao natural de Walking -> Zombie_Death sem estalo!
var _prev_bone_quats: Array[Quaternion] = []
var _prev_hips_pos: Vector3 = Vector3.ZERO
var _smoother_ready: bool = false

var _time: float = 0.0
var _hit_stagger: float = 0.0
var _respawn_timer: float = 0.0
var _attack_sway: float = 0.0

# Estado de agarrao / mordida continua em Miriam (jogador aperta [E] para empurrar!)
const GRAB_HOLD_DIST_M: float = 0.64
const EAT_CORPSE_DIST_M: float = 0.68
var is_grabbing: bool = false
var is_eating_corpse: bool = false
var _eat_fx_timer: float = 0.0
var _grab_bite_timer: float = 0.0
var _shove_stun_timer: float = 0.0
var _bite_lunge_timer: float = 0.0
var _bite_cooldown: float = 0.0
var _bite_applied_this_lunge: bool = false

# IA de Barulho & Furtividade (Patrulha -> Investigar Ruido -> Cacando!)
enum AiState { PATROL, INVESTIGATE, CHASE }
var ai_state: int = AiState.PATROL
var _investigate_target: Vector3 = Vector3.ZERO
var _investigate_timer: float = 0.0
var _patrol_points: Array[Vector3] = [
	Vector3(2.25, 0.0, -1.55),
	Vector3(1.55, 0.0, 1.30),
	Vector3(3.15, 0.0, 0.10),
]
var _patrol_idx: int = 0
var _patrol_wait: float = 0.0


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 2
	hp = max_hp
	spawn_pos = position

	col_node = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.66
	col_node.shape = cap
	col_node.position = Vector3(0.0, 0.83, 0.0)
	add_child(col_node)

	model_root = Node3D.new()
	model_root.name = "ZombieModelRoot"
	add_child(model_root)

	var glb_res: PackedScene = load("res://assets/models/zombie.glb")
	if glb_res:
		model_instance = glb_res.instantiate()
		model_instance.name = "ZombieGLB"
		model_root.add_child(model_instance)
		_configure_ps1_materials(model_instance)
		_setup_skeleton_and_anim(model_instance)


func _configure_ps1_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(s)
				if mat is StandardMaterial3D:
					var dup := mat.duplicate() as StandardMaterial3D
					dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					dup.roughness = 0.92
					dup.metallic = 0.0
					dup.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
					mi.set_surface_override_material(s, dup)
	for child in node.get_children():
		_configure_ps1_materials(child)


func _find_node_by_class(node: Node, target_class: String) -> Node:
	if node.get_class() == target_class:
		return node
	for child in node.get_children():
		var found := _find_node_by_class(child, target_class)
		if found:
			return found
	return null


func _find_bone(suffix: String) -> int:
	if not skeleton:
		return -1
	for cand in ["mixamorig_" + suffix, "mixamorig:" + suffix, suffix]:
		var idx := skeleton.find_bone(cand)
		if idx >= 0:
			return idx
	var low := suffix.to_lower()
	for i in range(skeleton.get_bone_count()):
		if skeleton.get_bone_name(i).to_lower().ends_with(low):
			return i
	return -1


func _setup_skeleton_and_anim(root: Node) -> void:
	anim_player = _find_node_by_class(root, "AnimationPlayer") as AnimationPlayer
	skeleton = _find_node_by_class(root, "Skeleton3D") as Skeleton3D

	if skeleton:
		_hips_idx = _find_bone("Hips")
		_spine_idx = _find_bone("Spine")
		_spine1_idx = _find_bone("Spine1")
		_spine2_idx = _find_bone("Spine2")
		_neck_idx = _find_bone("Neck")
		_head_idx = _find_bone("Head")
		_l_shoulder_idx = _find_bone("LeftShoulder")
		_r_shoulder_idx = _find_bone("RightShoulder")
		_l_arm_idx = _find_bone("LeftArm")
		_r_arm_idx = _find_bone("RightArm")
		_l_forearm_idx = _find_bone("LeftForeArm")
		_r_forearm_idx = _find_bone("RightForeArm")
		_l_hand_idx = _find_bone("LeftHand")
		_r_hand_idx = _find_bone("RightHand")
		_l_upleg_idx = _find_bone("LeftUpLeg")
		_l_leg_idx = _find_bone("LeftLeg")
		_l_foot_idx = _find_bone("LeftFoot")
		_r_upleg_idx = _find_bone("RightUpLeg")
		_r_leg_idx = _find_bone("RightLeg")
		_r_foot_idx = _find_bone("RightFoot")
		if _hips_idx >= 0:
			_hips_rest_pos = skeleton.get_bone_rest(_hips_idx).origin

	if anim_player:
		anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var anims := anim_player.get_animation_list()
		for aname in anims:
			var sname := String(aname)
			var low := sname.to_lower()
			var a := anim_player.get_animation(aname)
			if "death" in low:
				_death_anim_name = sname
				if a:
					a.loop_mode = Animation.LOOP_NONE
			elif "eat" in low:
				_eat_anim_name = sname
				if a:
					a.loop_mode = Animation.LOOP_LINEAR
			elif "walk" in low:
				_walk_anim_name = sname
				if a:
					a.loop_mode = Animation.LOOP_LINEAR
		if _walk_anim_name == "" and anims.size() > 0:
			_walk_anim_name = String(anims[0])
		if _walk_anim_name != "":
			anim_player.play(_walk_anim_name)
			anim_player.seek(0.25, true)
			apply_zombie_shamble_pose(0.25 * TAU)
			_snapshot_smoother()


func _snapshot_smoother() -> void:
	if not skeleton:
		return
	var bc := skeleton.get_bone_count()
	_prev_bone_quats.resize(bc)
	for i in range(bc):
		_prev_bone_quats[i] = skeleton.get_bone_pose_rotation(i)
	if _hips_idx >= 0:
		_prev_hips_pos = skeleton.get_bone_pose_position(_hips_idx)
	_smoother_ready = true


func _smooth_pose(delta: float, speed: float = 13.0) -> void:
	if not skeleton:
		return
	if not _smoother_ready or _prev_bone_quats.size() != skeleton.get_bone_count():
		_snapshot_smoother()
		return
	var alpha := 1.0 - exp(-speed * maxf(delta, 0.001))
	for i in range(skeleton.get_bone_count()):
		var tq := skeleton.get_bone_pose_rotation(i)
		var pq := _prev_bone_quats[i]
		if pq.dot(tq) < 0.0:
			pq = -pq
		var bq := pq.slerp(tq, alpha).normalized()
		skeleton.set_bone_pose_rotation(i, bq)
		_prev_bone_quats[i] = bq
	if _hips_idx >= 0:
		var tp := skeleton.get_bone_pose_position(_hips_idx)
		var bp := _prev_hips_pos.lerp(tp, alpha)
		skeleton.set_bone_pose_position(_hips_idx, bp)
		_prev_hips_pos = bp


func _rotate_bone_skeleton_space(bone_idx: int, delta_q: Quaternion, use_current_pose: bool = false) -> void:
	if not skeleton or bone_idx < 0:
		return
	var parent_idx := skeleton.get_bone_parent(bone_idx)
	var parent_g := skeleton.get_bone_global_pose(parent_idx).basis if parent_idx >= 0 else Basis.IDENTITY
	var base_local := Basis(skeleton.get_bone_pose_rotation(bone_idx)) if use_current_pose else skeleton.get_bone_rest(bone_idx).basis
	var new_local := parent_g.inverse() * Basis(delta_q) * parent_g * base_local
	skeleton.set_bone_pose_rotation(bone_idx, new_local.orthonormalized().get_rotation_quaternion())


func apply_zombie_shamble_pose(phase: float, bite_lunge_factor: float = 0.0) -> void:
	if not skeleton:
		return

	var limp := sin(phase + 0.35 * TAU)
	var limp_dip := maxf(0.0, limp)
	var stagger_back := _hit_stagger * 0.42
	var lunge := clampf(bite_lunge_factor, 0.0, 1.0)
	var reach_bob := sin(phase) * 0.14 + _attack_sway * 0.25

	if _hips_idx >= 0:
		var hpos := skeleton.get_bone_pose_position(_hips_idx)
		skeleton.set_bone_pose_position(
			_hips_idx,
			Vector3(_hips_rest_pos.x - 2.4 * limp_dip, _hips_rest_pos.y - 5.2 * limp_dip - 4.0 * lunge, hpos.z + 8.0 * lunge)
		)
		_rotate_bone_skeleton_space(
			_hips_idx,
			Quaternion(Vector3.BACK, 0.14 * limp_dip + 0.04) * Quaternion(Vector3.UP, -0.10 * limp) * Quaternion(Vector3.RIGHT, 0.12 * lunge),
			true
		)

	_rotate_bone_skeleton_space(_r_upleg_idx, Quaternion(Vector3.BACK, -0.06) * Quaternion(Vector3.UP, -0.14), true)
	_rotate_bone_skeleton_space(_r_leg_idx, Quaternion(Vector3.RIGHT, -0.24 * limp_dip), true)
	_rotate_bone_skeleton_space(_r_foot_idx, Quaternion(Vector3.UP, -0.16), true)

	_rotate_bone_skeleton_space(
		_spine_idx,
		Quaternion(Vector3.RIGHT, 0.16 + 0.26 * lunge - stagger_back * 0.5) * Quaternion(Vector3.BACK, 0.12 * limp_dip + 0.05),
		true
	)
	_rotate_bone_skeleton_space(
		_spine1_idx,
		Quaternion(Vector3.RIGHT, 0.14 + 0.24 * lunge - stagger_back * 0.5) * Quaternion(Vector3.BACK, 0.10 * limp_dip) * Quaternion(Vector3.UP, -0.08),
		true
	)
	_rotate_bone_skeleton_space(_spine2_idx, Quaternion(Vector3.RIGHT, 0.06 + 0.18 * lunge), true)

	var head_twitch := sin(_time * 2.1) * 0.07
	_rotate_bone_skeleton_space(
		_head_idx,
		Quaternion(Vector3.RIGHT, -0.16 + 0.42 * lunge - stagger_back * 0.4) * Quaternion(Vector3.BACK, -0.26 + head_twitch + 0.15 * lunge),
		true
	)

	var grab_in := lunge * 0.42
	_rotate_bone_skeleton_space(_l_shoulder_idx, Quaternion(Vector3.UP, -0.18 - grab_in * 0.45))
	_rotate_bone_skeleton_space(
		_l_arm_idx,
		Quaternion(Vector3.RIGHT, -0.06 + reach_bob - stagger_back * 0.35 + 0.14 * lunge)
		* Quaternion(Vector3.UP, -1.42 - grab_in * 0.45)
		* Quaternion(Vector3.BACK, 0.88 - 0.18 * lunge)
	)
	_rotate_bone_skeleton_space(_l_forearm_idx, Quaternion(Vector3.RIGHT, -0.26 - 0.14 * lunge) * Quaternion(Vector3.UP, -0.18 - grab_in * 0.85))
	_rotate_bone_skeleton_space(_l_hand_idx, Quaternion(Vector3.RIGHT, 0.50 + 0.20 * lunge))

	_rotate_bone_skeleton_space(_r_shoulder_idx, Quaternion(Vector3.UP, 0.18 + grab_in * 0.45))
	_rotate_bone_skeleton_space(
		_r_arm_idx,
		Quaternion(Vector3.RIGHT, 0.06 - reach_bob - stagger_back * 0.35 + 0.14 * lunge)
		* Quaternion(Vector3.UP, 1.44 + grab_in * 0.45)
		* Quaternion(Vector3.BACK, -0.88 + 0.18 * lunge)
	)
	_rotate_bone_skeleton_space(_r_forearm_idx, Quaternion(Vector3.RIGHT, -0.34 - 0.14 * lunge) * Quaternion(Vector3.UP, 0.18 + grab_in * 0.85))
	_rotate_bone_skeleton_space(_r_hand_idx, Quaternion(Vector3.RIGHT, 0.56 + 0.20 * lunge))


func _exit_tree() -> void:
	_clear_ragdoll()


func _clear_ragdoll() -> void:
	ragdoll_active = false
	_ragdoll_time = 0.0
	_ragdoll_parts.clear()
	if ragdoll_root and is_instance_valid(ragdoll_root):
		if ragdoll_root.get_parent():
			ragdoll_root.get_parent().remove_child(ragdoll_root)
		ragdoll_root.free()
	ragdoll_root = null


func _bone_world_origin(bidx: int) -> Vector3:
	if not skeleton or bidx < 0:
		return global_position + Vector3(0.0, 1.0, 0.0)
	return skeleton.to_global(skeleton.get_bone_global_pose(bidx).origin)


func _bone_world_basis(bidx: int) -> Basis:
	if not skeleton or bidx < 0:
		return Basis.IDENTITY
	var g := skeleton.global_transform * skeleton.get_bone_global_pose(bidx)
	return g.basis.orthonormalized()


func _basis_align_y(axis_y: Vector3, ref_z: Vector3) -> Basis:
	var y := axis_y.normalized()
	if y.length() < 0.01:
		y = Vector3.UP
	var x := y.cross(ref_z)
	if x.length() < 0.01:
		x = y.cross(Vector3.RIGHT if absf(y.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD)
	x = x.normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z).orthonormalized()


func _activate_ragdoll(hit_dir: Vector3, impulse_power: float = 1.0) -> void:
	_clear_ragdoll()
	if not skeleton or not get_parent():
		return

	ragdoll_root = Node3D.new()
	ragdoll_root.name = "ZombieRagdollRig"
	get_parent().add_child(ragdoll_root)

	var pmat := PhysicsMaterial.new()
	pmat.friction = 0.88
	pmat.bounce = 0.03

	var h_pos := _bone_world_origin(_hips_idx)
	var sp2_pos := _bone_world_origin(_spine2_idx)
	var neck_pos := _bone_world_origin(_neck_idx)
	var head_pos := _bone_world_origin(_head_idx)
	var la_pos := _bone_world_origin(_l_arm_idx)
	var lf_pos := _bone_world_origin(_l_forearm_idx)
	var lh_pos := _bone_world_origin(_l_hand_idx)
	var ra_pos := _bone_world_origin(_r_arm_idx)
	var rf_pos := _bone_world_origin(_r_forearm_idx)
	var rh_pos := _bone_world_origin(_r_hand_idx)
	var lu_pos := _bone_world_origin(_l_upleg_idx)
	var ll_pos := _bone_world_origin(_l_leg_idx)
	var lft_pos := _bone_world_origin(_l_foot_idx)
	var ru_pos := _bone_world_origin(_r_upleg_idx)
	var rl_pos := _bone_world_origin(_r_leg_idx)
	var rft_pos := _bone_world_origin(_r_foot_idx)

	var specs := [
		{"key": "hips", "parent": "", "bidx": _hips_idx, "p0": h_pos, "p1": sp2_pos, "rad": 0.13, "mass": 14.0, "swing": 0.0, "twist": 0.0},
		{"key": "chest", "parent": "hips", "bidx": _spine2_idx, "p0": sp2_pos, "p1": neck_pos, "rad": 0.145, "mass": 16.0, "swing": 32.0, "twist": 22.0},
		{"key": "head", "parent": "chest", "bidx": _head_idx, "p0": head_pos, "p1": head_pos + Vector3(0.0, 0.20, 0.0), "rad": 0.105, "mass": 5.0, "swing": 44.0, "twist": 34.0},
		{"key": "l_arm", "parent": "chest", "bidx": _l_arm_idx, "p0": la_pos, "p1": lf_pos, "rad": 0.055, "mass": 3.2, "swing": 76.0, "twist": 45.0},
		{"key": "l_forearm", "parent": "l_arm", "bidx": _l_forearm_idx, "p0": lf_pos, "p1": lh_pos, "rad": 0.048, "mass": 2.4, "swing": 66.0, "twist": 18.0},
		{"key": "r_arm", "parent": "chest", "bidx": _r_arm_idx, "p0": ra_pos, "p1": rf_pos, "rad": 0.055, "mass": 3.2, "swing": 76.0, "twist": 45.0},
		{"key": "r_forearm", "parent": "r_arm", "bidx": _r_forearm_idx, "p0": rf_pos, "p1": rh_pos, "rad": 0.048, "mass": 2.4, "swing": 66.0, "twist": 18.0},
		{"key": "l_thigh", "parent": "hips", "bidx": _l_upleg_idx, "p0": lu_pos, "p1": ll_pos, "rad": 0.075, "mass": 8.0, "swing": 58.0, "twist": 24.0},
		{"key": "l_shin", "parent": "l_thigh", "bidx": _l_leg_idx, "p0": ll_pos, "p1": lft_pos, "rad": 0.062, "mass": 5.0, "swing": 68.0, "twist": 12.0},
		{"key": "r_thigh", "parent": "hips", "bidx": _r_upleg_idx, "p0": ru_pos, "p1": rl_pos, "rad": 0.075, "mass": 8.0, "swing": 58.0, "twist": 24.0},
		{"key": "r_shin", "parent": "r_thigh", "bidx": _r_leg_idx, "p0": rl_pos, "p1": rft_pos, "rad": 0.062, "mass": 5.0, "swing": 68.0, "twist": 12.0},
	]

	var body_map: Dictionary = {}
	for sp in specs:
		var bidx: int = int(sp["bidx"])
		if bidx < 0:
			continue
		var p0: Vector3 = sp["p0"]
		var p1: Vector3 = sp["p1"]
		var seg := p1 - p0
		var seg_len := maxf(seg.length(), 0.16)
		var rad: float = float(sp["rad"])
		var mid := (p0 + p1) * 0.5
		mid.y = maxf(mid.y, rad + 0.03)

		var rb := RigidBody3D.new()
		rb.name = "RB_" + String(sp["key"])
		rb.mass = float(sp["mass"])
		rb.gravity_scale = 1.25
		rb.linear_damp = 0.85
		rb.angular_damp = 2.6
		rb.continuous_cd = true
		rb.physics_material_override = pmat
		rb.collision_layer = 8
		rb.collision_mask = 1 # Colide apenas com o cenario estatico (chao, paredes, caixas, barris)

		var cshape := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = rad
		cap.height = maxf(seg_len, rad * 2.0 + 0.02)
		cshape.shape = cap
		rb.add_child(cshape)
		ragdoll_root.add_child(rb)

		var b_basis := _basis_align_y(seg, model_root.global_basis.z)
		rb.global_transform = Transform3D(b_basis, mid)

		var bone_w_basis := _bone_world_basis(bidx)
		var bone_rot_in_body := b_basis.inverse() * bone_w_basis
		var bone_pos_in_body := rb.global_transform.affine_inverse() * p0

		body_map[String(sp["key"])] = rb
		_ragdoll_parts.append({
			"key": String(sp["key"]),
			"bidx": bidx,
			"body": rb,
			"bone_rot_in_body": bone_rot_in_body.orthonormalized(),
			"bone_pos_in_body": bone_pos_in_body,
		})

	# Cria as 10 juntas ConeTwistJoint3D exatamente nas articulacoes anatomicas!
	for sp in specs:
		var pkey: String = String(sp["parent"])
		var ckey: String = String(sp["key"])
		if pkey == "" or (not body_map.has(pkey)) or (not body_map.has(ckey)):
			continue
		var pa: RigidBody3D = body_map[pkey]
		var pb: RigidBody3D = body_map[ckey]
		var j := ConeTwistJoint3D.new()
		j.name = "J_" + pkey + "_" + ckey
		ragdoll_root.add_child(j)
		var jpos: Vector3 = sp["p0"]
		var jbasis := pb.global_transform.basis.orthonormalized()
		j.global_transform = Transform3D(jbasis, jpos)
		j.node_a = pa.get_path()
		j.node_b = pb.get_path()
		j.exclude_nodes_from_collision = true
		j.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, deg_to_rad(float(sp["swing"])))
		j.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, deg_to_rad(float(sp["twist"])))
		j.set_param(ConeTwistJoint3D.PARAM_BIAS, 0.35)
		j.set_param(ConeTwistJoint3D.PARAM_SOFTNESS, 0.82)
		j.set_param(ConeTwistJoint3D.PARAM_RELAXATION, 1.0)

	# Velocidade inicial coerente por massa (evita tensao explosiva nas juntas ConeTwist entre cabeca 5kg e tronco 16kg!)
	var dir_xz := Vector3(hit_dir.x, 0.0, hit_dir.z)
	if dir_xz.length() < 0.05:
		dir_xz = -model_root.global_basis.z
	dir_xz = dir_xz.normalized()
	var imp := clampf(impulse_power, 0.7, 2.5)
	var side_axis := Vector3.UP.cross(dir_xz).normalized()
	var base_vel := dir_xz * (1.45 * imp)

	for k in body_map.keys():
		var rb: RigidBody3D = body_map[k]
		if k == "chest":
			rb.linear_velocity = base_vel * 1.35 + Vector3(0.0, 0.35 * imp, 0.0)
			rb.angular_velocity = side_axis * (-2.8 * imp) + Vector3(0.0, randf_range(-1.2, 1.2), 0.0)
		elif k == "head":
			rb.linear_velocity = base_vel * 1.45 + Vector3(0.0, 0.40 * imp, 0.0)
		elif k == "hips":
			rb.linear_velocity = base_vel * 0.85 + Vector3(0.0, -0.35, 0.0)
		elif k == "l_arm" or k == "r_arm":
			var sgn := -1.0 if k == "l_arm" else 1.0
			rb.linear_velocity = base_vel * 1.05 + side_axis * (sgn * 0.65 * imp)
		elif k == "l_forearm" or k == "r_forearm":
			var sgn2 := -1.0 if k == "l_forearm" else 1.0
			rb.linear_velocity = base_vel * 0.95 + side_axis * (sgn2 * 0.85 * imp)
		else:
			# Pernas ficam um pouco para tras enquanto o tronco tomba (queda natural de costas/lado!)
			rb.linear_velocity = base_vel * 0.35

	ragdoll_active = true
	_ragdoll_time = 0.0


func _sync_skeleton_from_ragdoll() -> void:
	if not ragdoll_active or not skeleton or _ragdoll_parts.is_empty():
		return
	var sk_w_rot := skeleton.global_transform.basis.orthonormalized()
	var sk_w_rot_inv := sk_w_rot.inverse()

	# 1. Raiz Hips: atualiza posicao mundial + rotacao local exata (mantem o corpo inteiro preso ao ragdoll)
	var hips_part: Dictionary = _ragdoll_parts[0]
	var hips_body: RigidBody3D = hips_part["body"]
	if not is_instance_valid(hips_body):
		return
	var hips_w_pos: Vector3 = hips_body.global_transform * (hips_part["bone_pos_in_body"] as Vector3)
	var hips_w_rot: Basis = (hips_body.global_transform.basis.orthonormalized() * (hips_part["bone_rot_in_body"] as Basis)).orthonormalized()
	var hips_local_pos := skeleton.to_local(hips_w_pos)
	skeleton.set_bone_pose_position(_hips_idx, hips_local_pos)
	var hips_parent := skeleton.get_bone_parent(_hips_idx)
	var hips_p_rot := skeleton.get_bone_global_pose(hips_parent).basis.orthonormalized() if hips_parent >= 0 else Basis.IDENTITY
	var hips_sk_rot := (sk_w_rot_inv * hips_w_rot).orthonormalized()
	skeleton.set_bone_pose_rotation(_hips_idx, (hips_p_rot.inverse() * hips_sk_rot).orthonormalized().get_rotation_quaternion())

	# Suaviza Spine e Spine1 entre Hips e Chest (coluna natural sem dobra seca)
	if _spine_idx >= 0:
		skeleton.set_bone_pose_rotation(_spine_idx, skeleton.get_bone_rest(_spine_idx).basis.get_rotation_quaternion())
	if _spine1_idx >= 0:
		skeleton.set_bone_pose_rotation(_spine1_idx, skeleton.get_bone_rest(_spine1_idx).basis.get_rotation_quaternion())

	# 2. Demais ossos filhos: atualiza APENAS rotacao local relativa ao pai -> ZERO esticamento de malha!
	for i in range(1, _ragdoll_parts.size()):
		var pt: Dictionary = _ragdoll_parts[i]
		var rb: RigidBody3D = pt["body"]
		if not is_instance_valid(rb):
			continue
		var bidx: int = int(pt["bidx"])
		var desired_w_rot := (rb.global_transform.basis.orthonormalized() * (pt["bone_rot_in_body"] as Basis)).orthonormalized()
		var desired_sk_rot := (sk_w_rot_inv * desired_w_rot).orthonormalized()
		var p_idx := skeleton.get_bone_parent(bidx)
		var p_sk_rot := skeleton.get_bone_global_pose(p_idx).basis.orthonormalized() if p_idx >= 0 else Basis.IDENTITY
		var local_q := (p_sk_rot.inverse() * desired_sk_rot).orthonormalized().get_rotation_quaternion()
		skeleton.set_bone_pose_rotation(bidx, local_q)

	# Relaxa maos e ombros para nao ficarem rigidos
	for relax_idx in [_l_shoulder_idx, _r_shoulder_idx, _l_hand_idx, _r_hand_idx, _neck_idx]:
		if relax_idx >= 0:
			skeleton.set_bone_pose_rotation(relax_idx, skeleton.get_bone_rest(relax_idx).basis.get_rotation_quaternion())


func play_death_pose_for_capture(t_sec: float = 1.25) -> void:
	_clear_ragdoll()
	is_dead = true
	hp = 0
	if col_node:
		col_node.disabled = true
	if anim_player and _death_anim_name != "":
		var dlen := maxf(anim_player.get_animation(_death_anim_name).length, 0.1)
		_death_anim_time = clampf(t_sec, 0.0, dlen)
		anim_player.play(_death_anim_name, 0.0)
		anim_player.seek(_death_anim_time, true)
		_snapshot_smoother()


func trigger_ragdoll_for_capture(hit_dir: Vector3 = Vector3(1.0, 0.0, -0.35), impulse_power: float = 1.9) -> void:
	is_dead = true
	hp = 0
	_respawn_timer = 99.0
	if col_node:
		col_node.disabled = true
	_activate_ragdoll(hit_dir, impulse_power)


func release_grab(notify_target: bool = false) -> void:
	var was_grabbing := is_grabbing
	is_grabbing = false
	_grab_bite_timer = 0.0
	_bite_lunge_timer = 0.0
	if notify_target and was_grabbing and target_node and is_instance_valid(target_node):
		if target_node.has_method("release_grab_silently"):
			target_node.call("release_grab_silently")


func on_shoved_away(push_dir: Vector3) -> void:
	is_grabbing = false
	_grab_bite_timer = 0.0
	_bite_lunge_timer = 0.0
	_shove_stun_timer = 1.65
	_bite_cooldown = 2.65
	_hit_stagger = 1.0
	var dir_xz := Vector3(push_dir.x, 0.0, push_dir.z)
	if dir_xz.length() < 0.05:
		dir_xz = -model_root.global_basis.z
	dir_xz = dir_xz.normalized()
	velocity = dir_xz * 4.4


func start_grapple_now() -> bool:
	if is_dead or is_grabbing or _shove_stun_timer > 0.0 or not target_node or not is_instance_valid(target_node):
		return false
	if bool(target_node.get("is_dead")):
		return false
	var started := false
	if target_node.has_method("start_zombie_grab"):
		started = bool(target_node.call("start_zombie_grab", self))
	if not started:
		return false
	is_grabbing = true
	_grab_bite_timer = 0.42
	_bite_lunge_timer = 0.55
	_bite_cooldown = bite_cooldown_sec
	var to_p := target_node.global_position - global_position
	to_p.y = 0.0
	if to_p.length() > 0.05:
		model_root.rotation.y = atan2(to_p.x, to_p.z)
		var away := -to_p.normalized()
		global_position = Vector3(
			target_node.global_position.x + away.x * GRAB_HOLD_DIST_M,
			global_position.y,
			target_node.global_position.z + away.z * GRAB_HOLD_DIST_M
		)
	velocity = Vector3.ZERO
	return true


func trigger_bite_now() -> bool:
	return start_grapple_now()


func trigger_grapple_for_capture() -> void:
	if not target_node or not is_instance_valid(target_node):
		return
	is_dead = false
	is_grabbing = true
	_grab_bite_timer = 1.4
	_bite_lunge_timer = 0.52
	_shove_stun_timer = 0.0
	_hit_stagger = 0.0
	var to_p := target_node.global_position - global_position
	to_p.y = 0.0
	if to_p.length() < 0.05:
		to_p = Vector3(-1.0, 0.0, 0.4)
	var away := -to_p.normalized()
	global_position = Vector3(
		target_node.global_position.x + away.x * GRAB_HOLD_DIST_M,
		0.0,
		target_node.global_position.z + away.z * GRAB_HOLD_DIST_M
	)
	model_root.rotation.y = atan2(to_p.x, to_p.z)
	if anim_player and _walk_anim_name != "":
		anim_player.play(_walk_anim_name, 0.0)
		anim_player.seek(0.22, true)
		apply_zombie_shamble_pose(0.22 * TAU, 0.92)
		_snapshot_smoother()


func get_ai_state_label() -> String:
	if is_dead:
		return "ABATIDO"
	if is_eating_corpse:
		return "DEVORANDO"
	if is_grabbing:
		return "AGARRANDO"
	if ai_state == AiState.CHASE:
		return "CAÇANDO"
	if ai_state == AiState.INVESTIGATE:
		return "OUVIU!"
	return "PATRULHA"


func hear_noise(world_pos: Vector3, noise_radius_m: float, intensity: float = 0.5) -> bool:
	if is_dead or is_grabbing or is_eating_corpse:
		return false
	var dist := Vector2(global_position.x - world_pos.x, global_position.z - world_pos.z).length()
	if dist > noise_radius_m:
		return false
	_investigate_target = Vector3(world_pos.x, 0.0, world_pos.z)
	_investigate_timer = 5.5
	if intensity >= 0.80 or dist <= 2.6:
		ai_state = AiState.CHASE
	elif ai_state == AiState.PATROL:
		ai_state = AiState.INVESTIGATE
	elif ai_state == AiState.INVESTIGATE and dist <= 4.2:
		ai_state = AiState.CHASE
	return true


func trigger_eat_corpse_for_capture() -> void:
	if not target_node or not is_instance_valid(target_node):
		return
	_clear_ragdoll()
	is_dead = false
	is_grabbing = false
	is_eating_corpse = true
	var corpse_pt := target_node.global_position
	if target_node.has_method("get_corpse_torso_world_pos"):
		corpse_pt = target_node.call("get_corpse_torso_world_pos") as Vector3
	var body_dir := Vector3(0.75, 0.0, 0.65).normalized()
	global_position = Vector3(
		corpse_pt.x + body_dir.x * 0.54,
		0.0,
		corpse_pt.z + body_dir.z * 0.54
	)
	var to_t := corpse_pt - global_position
	to_t.y = 0.0
	if to_t.length() > 0.04:
		model_root.rotation.y = atan2(to_t.x, to_t.z)
	if anim_player and _eat_anim_name != "":
		anim_player.play(_eat_anim_name, 0.0)
		anim_player.seek(0.32, true)
		_snapshot_smoother()


func take_hit(hit_dir: Vector3, damage: int = 1, was_crit: bool = false, impulse_power: float = 1.0) -> void:
	if is_dead:
		return
	if is_grabbing:
		release_grab(true)
	is_eating_corpse = false
	ai_state = AiState.CHASE
	hp = maxi(0, hp - maxi(1, damage))
	_hit_stagger = 1.0
	_bite_lunge_timer = 0.0
	_last_hit_dir = Vector3(hit_dir.x, 0.0, hit_dir.z).normalized() if Vector3(hit_dir.x, 0.0, hit_dir.z).length() > 0.05 else Vector3(0.0, 0.0, -1.0)
	_last_impulse = impulse_power * (1.35 if was_crit else 1.0)
	velocity += _last_hit_dir * (3.0 if was_crit else 2.2)
	hit_taken.emit(hp, was_crit)
	if hp <= 0:
		is_dead = true
		_death_anim_time = 0.0
		_respawn_timer = 7.0
		if col_node:
			col_node.disabled = true
		# Ativa RAGDOLL FISICO REAL no impacto letal (com colisao no piso, caixas e barris!)
		_activate_ragdoll(_last_hit_dir, _last_impulse)


func reset_zombie() -> void:
	if is_grabbing:
		release_grab(true)
	_clear_ragdoll()
	is_dead = false
	is_grabbing = false
	is_eating_corpse = false
	_eat_fx_timer = 0.0
	ai_state = AiState.PATROL
	_investigate_timer = 0.0
	_patrol_idx = 0
	_patrol_wait = 0.0
	_grab_bite_timer = 0.0
	_shove_stun_timer = 0.0
	hp = max_hp
	_death_anim_time = 0.0
	_hit_stagger = 0.0
	_respawn_timer = 0.0
	_bite_lunge_timer = 0.0
	_bite_cooldown = 0.8
	_bite_applied_this_lunge = false
	position = spawn_pos
	velocity = Vector3.ZERO
	model_root.rotation.x = 0.0
	model_root.position.y = 0.0
	if col_node:
		col_node.disabled = false
	if anim_player and _walk_anim_name != "":
		anim_player.play(_walk_anim_name, 0.0)
		anim_player.seek(0.25, true)
		apply_zombie_shamble_pose(0.25 * TAU, 0.0)
		_snapshot_smoother()


func step_zombie(delta: float) -> void:
	_time += delta
	if _hit_stagger > 0.0:
		_hit_stagger = move_toward(_hit_stagger, 0.0, 2.8 * delta)
	if _bite_cooldown > 0.0:
		_bite_cooldown = maxf(0.0, _bite_cooldown - delta)
	if _shove_stun_timer > 0.0:
		_shove_stun_timer = maxf(0.0, _shove_stun_timer - delta)

	# RAGDOLL FISICO REAL NA MORTE DO ZUMBI (11 corpos rigidos + 10 juntas ConeTwistJoint3D!)
	if is_dead:
		if ragdoll_active:
			_ragdoll_time += delta
			_sync_skeleton_from_ragdoll()
			# Aumenta amortecimento apos 1.1s para o cadaver assentar 100% quieto no concreto
			if _ragdoll_time > 1.1:
				for pt in _ragdoll_parts:
					var rb: RigidBody3D = pt["body"]
					if is_instance_valid(rb):
						rb.linear_damp = 4.5
						rb.angular_damp = 6.5
		else:
			velocity = velocity.move_toward(Vector3.ZERO, 6.5 * delta)
			move_and_slide()
			if anim_player and _death_anim_name != "":
				var dlen := maxf(anim_player.get_animation(_death_anim_name).length, 0.1)
				_death_anim_time = minf(_death_anim_time + delta, dlen)
				if anim_player.current_animation != _death_anim_name:
					anim_player.play(_death_anim_name, 0.0)
				anim_player.seek(_death_anim_time, true)
				_smooth_pose(delta, 14.0)
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			reset_zombie()
		return

	# ESTADO DE AGARRAO ATIVO: segura Miriam e drena vida periodicamente ate o jogador empurrar [E]!
	if is_grabbing:
		if not target_node or not is_instance_valid(target_node) or bool(target_node.get("is_dead")) or not bool(target_node.get("is_grabbed")):
			release_grab(false)
		else:
			var to_p_g := target_node.global_position - global_position
			to_p_g.y = 0.0
			if to_p_g.length() > 0.04:
				var want_yaw := atan2(to_p_g.x, to_p_g.z)
				model_root.rotation.y = lerp_angle(model_root.rotation.y, want_yaw, clampf(14.0 * delta, 0.0, 1.0))
				var desired_pos := target_node.global_position - to_p_g.normalized() * GRAB_HOLD_DIST_M
				desired_pos.y = global_position.y
				global_position = global_position.lerp(desired_pos, clampf(12.0 * delta, 0.0, 1.0))
			velocity = Vector3.ZERO
			if _bite_lunge_timer > 0.0:
				_bite_lunge_timer = maxf(0.0, _bite_lunge_timer - delta)
			_grab_bite_timer -= delta
			if _grab_bite_timer <= 0.0:
				_grab_bite_timer = 1.85
				_bite_lunge_timer = 0.68
				if target_node.has_method("apply_grab_bite_damage"):
					var bit_ok: bool = bool(target_node.call("apply_grab_bite_damage"))
					if bit_ok:
						bit_target.emit(target_node)
				if bool(target_node.get("is_dead")):
					release_grab(false)
			var g_phase := _time * 3.8
			if anim_player and _walk_anim_name != "":
				if anim_player.current_animation != _walk_anim_name:
					anim_player.play(_walk_anim_name, 0.0)
				anim_player.seek(0.22, true)
			var lunge_amp := 0.72 + 0.28 * sin(clampf(_bite_lunge_timer / 0.68, 0.0, 1.0) * PI)
			apply_zombie_shamble_pose(g_phase, lunge_amp)
			_smooth_pose(delta, 16.0)
			return

	var move_dir := Vector3.ZERO
	var dist := 99.0
	var target_dead := false
	if target_node and is_instance_valid(target_node):
		target_dead = bool(target_node.get("is_dead"))
		var to_p := target_node.global_position - global_position
		to_p.y = 0.0
		dist = to_p.length()

		# QUANDO MIRIAM CAI MORTA: zumbi caminha ate o torso caido dela, ajoelha e DEVORA ela (Zombie_Eat)!
		if target_dead:
			var corpse_pt := target_node.global_position
			if target_node.has_method("get_corpse_torso_world_pos"):
				corpse_pt = target_node.call("get_corpse_torso_world_pos") as Vector3
			var corpse_ready := true
			if target_node.has_method("is_corpse_on_floor"):
				corpse_ready = bool(target_node.call("is_corpse_on_floor"))
			var to_c := corpse_pt - global_position
			to_c.y = 0.0
			var c_dist := to_c.length()
			if c_dist > 0.04:
				model_root.rotation.y = lerp_angle(model_root.rotation.y, atan2(to_c.x, to_c.z), clampf(6.0 * delta, 0.0, 1.0))
			if corpse_ready and c_dist <= EAT_CORPSE_DIST_M and _eat_anim_name != "":
				is_eating_corpse = true
				velocity = Vector3.ZERO
				if c_dist < 0.36 and c_dist > 0.02:
					var ideal_pos := corpse_pt - to_c.normalized() * 0.54
					ideal_pos.y = global_position.y
					global_position = global_position.lerp(ideal_pos, clampf(5.0 * delta, 0.0, 1.0))
				if anim_player:
					if anim_player.current_animation != _eat_anim_name or not anim_player.is_playing():
						anim_player.play(_eat_anim_name, 0.0)
					anim_player.advance(delta)
				_smooth_pose(delta, 9.5)
				_eat_fx_timer -= delta
				if _eat_fx_timer <= 0.0:
					_eat_fx_timer = 0.72
					if target_node.has_method("spawn_corpse_eat_fx"):
						target_node.call("spawn_corpse_eat_fx", corpse_pt + Vector3(0.0, 0.16, 0.0))
				return
			else:
				is_eating_corpse = false
				if c_dist > 0.54:
					move_dir = to_c.normalized() * (0.95 if corpse_ready else 0.45)
				else:
					move_dir = Vector3.ZERO
				_attack_sway = 0.0
		else:
			is_eating_corpse = false
			# Deteccao visual (cone frontal menor se Miriam agachada ou lanterna apagada) + proximidade fisica!
			var z_fwd := (model_root.global_basis * Vector3(0.0, 0.0, 1.0)).normalized()
			var to_p_dir := to_p.normalized() if dist > 0.04 else z_fwd
			var in_sight_cone := z_fwd.dot(to_p_dir) >= 0.42
			var p_crouch := bool(target_node.get("is_crouching"))
			var p_fl := bool(target_node.get("flashlight_on"))
			var sight_range := (3.1 if p_crouch else 5.2) if p_fl else (2.1 if p_crouch else 3.4)
			if dist <= 1.45 or (in_sight_cone and dist <= sight_range):
				ai_state = AiState.CHASE
				_investigate_timer = 5.0

			if _shove_stun_timer > 0.0:
				_attack_sway = 0.0
			elif ai_state == AiState.CHASE:
				if dist > 0.05:
					model_root.rotation.y = lerp_angle(model_root.rotation.y, atan2(to_p.x, to_p.z), clampf(turn_speed * delta, 0.0, 1.0))
				if dist <= bite_reach_m and _bite_cooldown <= 0.0 and _hit_stagger <= 0.15:
					start_grapple_now()
				elif dist >= 14.0:
					ai_state = AiState.PATROL
				elif dist > bite_reach_m * 0.85:
					move_dir = to_p.normalized()
					_attack_sway = move_toward(_attack_sway, 0.0, 4.0 * delta)
				else:
					move_dir = Vector3.ZERO
					_attack_sway = sin(_time * 3.0) * 0.20
			elif ai_state == AiState.INVESTIGATE:
				_investigate_timer -= delta
				var to_inv := _investigate_target - global_position
				to_inv.y = 0.0
				if to_inv.length() > 0.55:
					model_root.rotation.y = lerp_angle(model_root.rotation.y, atan2(to_inv.x, to_inv.z), clampf(turn_speed * 0.85 * delta, 0.0, 1.0))
					move_dir = to_inv.normalized() * 0.78
				else:
					_attack_sway = sin(_time * 2.4) * 0.45
				if _investigate_timer <= 0.0:
					ai_state = AiState.PATROL
			else:
				# PATRULHA silenciosa entre pontos do deposito (Miriam agachada fora da visao consegue passar escondida!)
				if _patrol_wait > 0.0:
					_patrol_wait -= delta
					_attack_sway = sin(_time * 1.8) * 0.25
				elif not _patrol_points.is_empty():
					var pt := _patrol_points[_patrol_idx]
					var to_pt := pt - global_position
					to_pt.y = 0.0
					if to_pt.length() <= 0.45:
						_patrol_idx = (_patrol_idx + 1) % _patrol_points.size()
						_patrol_wait = 1.6
					else:
						model_root.rotation.y = lerp_angle(model_root.rotation.y, atan2(to_pt.x, to_pt.z), clampf(turn_speed * 0.65 * delta, 0.0, 1.0))
						move_dir = to_pt.normalized() * 0.55
						_attack_sway = 0.0

	var phase := 0.0
	if anim_player and _walk_anim_name != "":
		if anim_player.current_animation != _walk_anim_name or not anim_player.is_playing():
			anim_player.play(_walk_anim_name)
		var alen := maxf(anim_player.current_animation_length, 0.1)
		var anim_rate := 0.68 if move_dir.length() > 0.1 else 0.14
		if _hit_stagger > 0.25 or _shove_stun_timer > 0.0:
			anim_rate = 0.10
		anim_player.advance(delta * anim_rate)
		phase = (anim_player.current_animation_position / alen) * TAU

	var limp_speed_mult := 1.25 if sin(phase + 0.35 * TAU) < 0.0 else 0.44
	var desired_vel := move_dir * (base_shamble_speed * limp_speed_mult)
	if _hit_stagger > 0.2 or _shove_stun_timer > 0.0:
		desired_vel = Vector3.ZERO
	velocity.x = move_toward(velocity.x, desired_vel.x, 4.5 * delta)
	velocity.z = move_toward(velocity.z, desired_vel.z, 4.5 * delta)
	velocity.y = 0.0
	move_and_slide()

	var lunge_curve := 0.35 if target_dead else 0.0
	apply_zombie_shamble_pose(phase, lunge_curve)
	_smooth_pose(delta, 18.0)


func get_diagnostics() -> Dictionary:
	var lhand_z := 0.0
	var rhand_z := 0.0
	var head_y := 1.5
	if skeleton and _l_hand_idx >= 0 and _r_hand_idx >= 0:
		lhand_z = skeleton.get_bone_global_pose(_l_hand_idx).origin.z * 0.01
		rhand_z = skeleton.get_bone_global_pose(_r_hand_idx).origin.z * 0.01
	if skeleton and _head_idx >= 0:
		head_y = skeleton.to_global(skeleton.get_bone_global_pose(_head_idx).origin).y
	return {
		"has_model": model_instance != null,
		"has_skeleton": skeleton != null,
		"bone_count": skeleton.get_bone_count() if skeleton else 0,
		"has_anim_player": anim_player != null,
		"walk_anim": _walk_anim_name,
		"death_anim": _death_anim_name,
		"eat_anim": _eat_anim_name,
		"has_death_anim": _death_anim_name != "",
		"has_eat_anim": _eat_anim_name != "",
		"is_eating_corpse": is_eating_corpse,
		"ai_state": get_ai_state_label(),
		"ragdoll_active": ragdoll_active,
		"ragdoll_body_count": _ragdoll_parts.size(),
		"head_y": snappedf(head_y, 0.02),
		"lhand_fwd_z": snappedf(lhand_z, 0.01),
		"rhand_fwd_z": snappedf(rhand_z, 0.01),
		"arms_forward": lhand_z >= 0.30 and rhand_z >= 0.30,
	}
