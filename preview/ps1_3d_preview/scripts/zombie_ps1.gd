extends CharacterBody3D
class_name ZombiePS1

signal hit_taken(hp_left: int)

@export var base_shamble_speed: float = 0.88
@export var turn_speed: float = 3.2
@export var max_hp: int = 4

var hp: int = 4
var is_dead: bool = false
var target_node: Node3D
var spawn_pos: Vector3 = Vector3(2.1, 0.0, -1.5)

var model_root: Node3D
var model_instance: Node3D
var anim_player: AnimationPlayer
var skeleton: Skeleton3D
var col_node: CollisionShape3D

var _walk_anim_name: String = ""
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
var _r_upleg_idx: int = -1
var _r_leg_idx: int = -1
var _r_foot_idx: int = -1
var _hips_rest_pos: Vector3 = Vector3(0.0, 93.0, -1.0)

var _time: float = 0.0
var _hit_stagger: float = 0.0
var _death_blend: float = 0.0
var _respawn_timer: float = 0.0
var _attack_sway: float = 0.0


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
		_r_upleg_idx = _find_bone("RightUpLeg")
		_r_leg_idx = _find_bone("RightLeg")
		_r_foot_idx = _find_bone("RightFoot")
		if _hips_idx >= 0:
			_hips_rest_pos = skeleton.get_bone_rest(_hips_idx).origin

	if anim_player:
		anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var anims := anim_player.get_animation_list()
		for aname in anims:
			var a := anim_player.get_animation(aname)
			if a:
				a.loop_mode = Animation.LOOP_LINEAR
			if "walk" in String(aname).to_lower():
				_walk_anim_name = String(aname)
		if _walk_anim_name == "" and anims.size() > 0:
			_walk_anim_name = String(anims[0])
		if _walk_anim_name != "":
			anim_player.play(_walk_anim_name)
			anim_player.seek(0.25, true)
			apply_zombie_shamble_pose(0.25 * TAU)


func _rotate_bone_skeleton_space(bone_idx: int, delta_q: Quaternion, use_current_pose: bool = false) -> void:
	if not skeleton or bone_idx < 0:
		return
	var parent_idx := skeleton.get_bone_parent(bone_idx)
	var parent_g := skeleton.get_bone_global_pose(parent_idx).basis if parent_idx >= 0 else Basis.IDENTITY
	var base_local := Basis(skeleton.get_bone_pose_rotation(bone_idx)) if use_current_pose else skeleton.get_bone_rest(bone_idx).basis
	var new_local := parent_g.inverse() * Basis(delta_q) * parent_g * base_local
	skeleton.set_bone_pose_rotation(bone_idx, new_local.orthonormalized().get_rotation_quaternion())


func apply_zombie_shamble_pose(phase: float) -> void:
	# Sobrepoe postura classica de zumbi mancando + bracos estendidos para frente sobre o ciclo Walking!
	if not skeleton:
		return

	# Impulso assimetrico de mancar: pico quando apoia o peso na perna direita machucada!
	var limp := sin(phase + 0.35 * TAU)
	var limp_dip := maxf(0.0, limp)
	var stagger_back := _hit_stagger * 0.42
	var reach_bob := sin(phase) * 0.14 + _attack_sway * 0.25

	# Quadril cai e tomba para o lado direito ao apoiar a perna manca (offset absoluto em X/Y para zero deriva!)
	if _hips_idx >= 0:
		var hpos := skeleton.get_bone_pose_position(_hips_idx)
		skeleton.set_bone_pose_position(_hips_idx, Vector3(_hips_rest_pos.x - 2.4 * limp_dip, _hips_rest_pos.y - 5.2 * limp_dip, hpos.z))
		_rotate_bone_skeleton_space(
			_hips_idx,
			Quaternion(Vector3.BACK, 0.14 * limp_dip + 0.04) * Quaternion(Vector3.UP, -0.10 * limp),
			true
		)

	# Perna direita machucada: joelho mais rigido/arrastado e pe virado levemente para fora
	_rotate_bone_skeleton_space(_r_upleg_idx, Quaternion(Vector3.BACK, -0.06) * Quaternion(Vector3.UP, -0.14), true)
	_rotate_bone_skeleton_space(_r_leg_idx, Quaternion(Vector3.RIGHT, -0.24 * limp_dip), true)
	_rotate_bone_skeleton_space(_r_foot_idx, Quaternion(Vector3.UP, -0.16), true)

	# Tronco curvado para frente, caido para o ombro direito (mancando) + recuo ao levar tiro!
	_rotate_bone_skeleton_space(
		_spine_idx,
		Quaternion(Vector3.RIGHT, 0.16 - stagger_back * 0.5) * Quaternion(Vector3.BACK, 0.12 * limp_dip + 0.05),
		true
	)
	_rotate_bone_skeleton_space(
		_spine1_idx,
		Quaternion(Vector3.RIGHT, 0.14 - stagger_back * 0.5) * Quaternion(Vector3.BACK, 0.10 * limp_dip) * Quaternion(Vector3.UP, -0.08),
		true
	)
	_rotate_bone_skeleton_space(_spine2_idx, Quaternion(Vector3.RIGHT, 0.06), true)

	# Cabeca tombada de lado encarando a presa com leve tremor lento
	var head_twitch := sin(_time * 2.1) * 0.07
	_rotate_bone_skeleton_space(
		_head_idx,
		Quaternion(Vector3.RIGHT, -0.16 - stagger_back * 0.4) * Quaternion(Vector3.BACK, -0.26 + head_twitch),
		true
	)

	# BRACOS DE ZUMBI ESTENDIDOS PARA FRENTE (+Z) — compensando a A-pose de repouso (gy = +/-0.62, -0.78, 0)!
	# Braco esquerdo: erguido um pouco mais alto buscando agarrar
	_rotate_bone_skeleton_space(_l_shoulder_idx, Quaternion(Vector3.UP, -0.18))
	_rotate_bone_skeleton_space(
		_l_arm_idx,
		Quaternion(Vector3.RIGHT, -0.08 + reach_bob - stagger_back * 0.35)
		* Quaternion(Vector3.UP, -1.42)
		* Quaternion(Vector3.BACK, 0.88)
	)
	_rotate_bone_skeleton_space(_l_forearm_idx, Quaternion(Vector3.RIGHT, -0.26) * Quaternion(Vector3.UP, -0.12))
	_rotate_bone_skeleton_space(_l_hand_idx, Quaternion(Vector3.RIGHT, 0.50))

	# Braco direito: estendido para frente, ligeiramente mais baixo e torto (assimetria classica de zumbi!)
	_rotate_bone_skeleton_space(_r_shoulder_idx, Quaternion(Vector3.UP, 0.18))
	_rotate_bone_skeleton_space(
		_r_arm_idx,
		Quaternion(Vector3.RIGHT, 0.08 - reach_bob - stagger_back * 0.35)
		* Quaternion(Vector3.UP, 1.44)
		* Quaternion(Vector3.BACK, -0.88)
	)
	_rotate_bone_skeleton_space(_r_forearm_idx, Quaternion(Vector3.RIGHT, -0.36) * Quaternion(Vector3.UP, 0.12))
	_rotate_bone_skeleton_space(_r_hand_idx, Quaternion(Vector3.RIGHT, 0.56))


func take_hit(hit_dir: Vector3) -> void:
	if is_dead:
		return
	hp -= 1
	_hit_stagger = 1.0
	velocity += Vector3(hit_dir.x, 0.0, hit_dir.z).normalized() * 2.2
	hit_taken.emit(hp)
	if hp <= 0:
		is_dead = true
		_respawn_timer = 5.0
		if col_node:
			col_node.disabled = true


func reset_zombie() -> void:
	is_dead = false
	hp = max_hp
	_death_blend = 0.0
	_hit_stagger = 0.0
	_respawn_timer = 0.0
	position = spawn_pos
	velocity = Vector3.ZERO
	model_root.rotation.x = 0.0
	model_root.position.y = 0.0
	if col_node:
		col_node.disabled = false


func step_zombie(delta: float) -> void:
	_time += delta
	if _hit_stagger > 0.0:
		_hit_stagger = move_toward(_hit_stagger, 0.0, 3.2 * delta)

	if is_dead:
		_death_blend = move_toward(_death_blend, 1.0, 2.8 * delta)
		model_root.rotation.x = lerpf(0.0, -1.48, _death_blend)
		model_root.position.y = lerpf(0.0, 0.14, _death_blend)
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			reset_zombie()
		return

	var move_dir := Vector3.ZERO
	var dist := 99.0
	if target_node and is_instance_valid(target_node):
		var to_p := target_node.global_position - global_position
		to_p.y = 0.0
		dist = to_p.length()
		if dist > 0.05:
			var desired_yaw := atan2(to_p.x, to_p.z)
			model_root.rotation.y = lerp_angle(model_root.rotation.y, desired_yaw, clampf(turn_speed * delta, 0.0, 1.0))
		if dist > 1.30 and dist < 11.0:
			move_dir = to_p.normalized()
			_attack_sway = move_toward(_attack_sway, 0.0, 4.0 * delta)
		elif dist <= 1.30:
			_attack_sway = sin(_time * 4.2)

	var phase := 0.0
	if anim_player and _walk_anim_name != "":
		if not anim_player.is_playing():
			anim_player.play(_walk_anim_name)
		var alen := maxf(anim_player.current_animation_length, 0.1)
		var anim_rate := 0.66 if move_dir.length() > 0.1 else 0.14
		if _hit_stagger > 0.25:
			anim_rate = 0.10
		anim_player.advance(delta * anim_rate)
		phase = (anim_player.current_animation_position / alen) * TAU

	# Velocidade pulsante de mancar: avanca no passo da perna esquerda boa e arrasta na direita manca!
	var limp_speed_mult := 1.25 if sin(phase + 0.35 * TAU) < 0.0 else 0.42
	var desired_vel := move_dir * (base_shamble_speed * limp_speed_mult)
	if _hit_stagger > 0.2:
		desired_vel = Vector3.ZERO
	velocity.x = move_toward(velocity.x, desired_vel.x, 4.5 * delta)
	velocity.z = move_toward(velocity.z, desired_vel.z, 4.5 * delta)
	velocity.y = 0.0
	move_and_slide()

	apply_zombie_shamble_pose(phase)


func get_diagnostics() -> Dictionary:
	var lhand_z := 0.0
	var rhand_z := 0.0
	if skeleton and _l_hand_idx >= 0 and _r_hand_idx >= 0:
		lhand_z = skeleton.get_bone_global_pose(_l_hand_idx).origin.z * 0.01
		rhand_z = skeleton.get_bone_global_pose(_r_hand_idx).origin.z * 0.01
	return {
		"has_model": model_instance != null,
		"has_skeleton": skeleton != null,
		"bone_count": skeleton.get_bone_count() if skeleton else 0,
		"has_anim_player": anim_player != null,
		"walk_anim": _walk_anim_name,
		"lhand_fwd_z": snappedf(lhand_z, 0.01),
		"rhand_fwd_z": snappedf(rhand_z, 0.01),
		"arms_forward": lhand_z >= 0.30 and rhand_z >= 0.30,
	}
