extends CharacterBody3D
class_name PlayerPS1

signal state_changed(info: Dictionary)

@export var walk_speed: float = 2.35
@export var run_speed: float = 4.35
@export var aim_speed: float = 1.35
@export var accel: float = 12.0
@export var decel: float = 14.0
@export var turn_speed: float = 11.0

var flashlight_on: bool = true
var is_aiming: bool = false
var current_anim_label: String = "Parada (Idle)"
var aim_world_point: Vector3 = Vector3(1.2, 1.0, 1.0)

var model_root: Node3D
var model_instance: Node3D
var anim_player: AnimationPlayer
var skeleton: Skeleton3D
var flashlight_rig: Node3D
var flashlight_spot: SpotLight3D
var personal_spill: OmniLight3D
var laser_rig: Node3D
var laser_mesh: MeshInstance3D
var pistol_node: Node3D
var pistol_muzzle: Marker3D
var hand_flashlight_node: Node3D
var flashlight_tip: Marker3D

var _walk_anim_name: String = ""
var _run_anim_name: String = ""
var _spine_bone_idx: int = -1
var _head_bone_idx: int = -1
var _l_shoulder_idx: int = -1
var _r_shoulder_idx: int = -1
var _l_arm_idx: int = -1
var _r_arm_idx: int = -1
var _l_forearm_idx: int = -1
var _r_forearm_idx: int = -1
var _l_hand_idx: int = -1
var _r_hand_idx: int = -1
var _idle_time: float = 0.0
var _is_idle_pose: bool = true


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1

	# Capsula fisica da protagonista (altura 1.65m)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.64
	col.shape = cap
	col.position = Vector3(0.0, 0.82, 0.0)
	add_child(col)

	model_root = Node3D.new()
	model_root.name = "ModelRoot"
	add_child(model_root)

	# Carrega o modelo 3D otimizado PS1 (.glb com esqueleto Mixamo 24 ossos)
	var glb_res: PackedScene = load("res://assets/models/protagonist.glb")
	if glb_res:
		model_instance = glb_res.instantiate()
		model_instance.name = "ProtagonistGLB"
		model_root.add_child(model_instance)
		_configure_ps1_materials(model_instance)
		_setup_animations_and_skeleton(model_instance)
		_attach_hand_equipment()

	_setup_lights()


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
					dup.roughness = 0.88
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


func _find_mixamo_bone(suffix: String) -> int:
	if not skeleton:
		return -1
	# Godot 4 glTF importer sanitiza ':' para '_' (mixamorig:LeftArm -> mixamorig_LeftArm)
	for candidate in ["mixamorig_" + suffix, "mixamorig:" + suffix, suffix]:
		var idx := skeleton.find_bone(candidate)
		if idx >= 0:
			return idx
	var low_suffix := suffix.to_lower()
	for i in range(skeleton.get_bone_count()):
		if skeleton.get_bone_name(i).to_lower().ends_with(low_suffix):
			return i
	return -1


func _setup_animations_and_skeleton(root: Node) -> void:
	anim_player = _find_node_by_class(root, "AnimationPlayer") as AnimationPlayer
	skeleton = _find_node_by_class(root, "Skeleton3D") as Skeleton3D

	if skeleton:
		_spine_bone_idx = _find_mixamo_bone("Spine1")
		_head_bone_idx = _find_mixamo_bone("Head")
		_l_shoulder_idx = _find_mixamo_bone("LeftShoulder")
		_r_shoulder_idx = _find_mixamo_bone("RightShoulder")
		_l_arm_idx = _find_mixamo_bone("LeftArm")
		_r_arm_idx = _find_mixamo_bone("RightArm")
		_l_forearm_idx = _find_mixamo_bone("LeftForeArm")
		_r_forearm_idx = _find_mixamo_bone("RightForeArm")
		_l_hand_idx = _find_mixamo_bone("LeftHand")
		_r_hand_idx = _find_mixamo_bone("RightHand")

	if anim_player:
		# Controle manual evita conflito entre AnimationPlayer e sobreposicao dos bracos ao mirar
		anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var anims := anim_player.get_animation_list()
		for aname in anims:
			var anim := anim_player.get_animation(aname)
			if anim:
				anim.loop_mode = Animation.LOOP_LINEAR
			var low := String(aname).to_lower()
			if "walk" in low:
				_walk_anim_name = String(aname)
			elif "run" in low:
				_run_anim_name = String(aname)
		if _walk_anim_name == "" and anims.size() > 0:
			_walk_anim_name = String(anims[0])
		if _run_anim_name == "":
			_run_anim_name = _walk_anim_name
		anim_player.stop()
		_apply_procedural_idle_pose()


func _compute_skeleton_inv_scale() -> float:
	if not skeleton:
		return 1.0
	var s := 1.0
	var cur: Node = skeleton
	while cur != null and cur != model_root:
		if cur is Node3D:
			s *= (cur as Node3D).scale.x
		cur = cur.get_parent()
	if s > 0.0001:
		return 1.0 / s
	return 1.0


func _attach_hand_equipment() -> void:
	if not skeleton:
		return
	var inv_s := _compute_skeleton_inv_scale()

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.14, 0.17, 0.22)
	body_mat.roughness = 0.65
	body_mat.metallic = 0.35

	# Mao Esquerda: Lanterna tatica low-poly (fica sempre na mao esquerda — estilo Alan Wake / Signalis!)
	if _l_hand_idx >= 0:
		var l_attach := BoneAttachment3D.new()
		l_attach.name = "LeftHandAttachment"
		l_attach.bone_name = skeleton.get_bone_name(_l_hand_idx)
		skeleton.add_child(l_attach)

		hand_flashlight_node = Node3D.new()
		hand_flashlight_node.name = "HandFlashlight"
		hand_flashlight_node.scale = Vector3.ONE * inv_s
		hand_flashlight_node.position = Vector3(-0.015 * inv_s, 0.062 * inv_s, 0.030 * inv_s)
		l_attach.add_child(hand_flashlight_node)

		var fl_body_mat := StandardMaterial3D.new()
		fl_body_mat.albedo_color = Color(0.24, 0.28, 0.35)
		fl_body_mat.roughness = 0.48
		fl_body_mat.metallic = 0.50

		var tube := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.022
		cm.bottom_radius = 0.018
		cm.height = 0.175
		cm.radial_segments = 8
		tube.mesh = cm
		tube.material_override = fl_body_mat
		hand_flashlight_node.add_child(tube)

		var bezel := MeshInstance3D.new()
		var bzm := CylinderMesh.new()
		bzm.top_radius = 0.029
		bzm.bottom_radius = 0.024
		bzm.height = 0.034
		bzm.radial_segments = 8
		bezel.mesh = bzm
		bezel.material_override = fl_body_mat
		bezel.position = Vector3(0.0, 0.088, 0.0)
		hand_flashlight_node.add_child(bezel)

		var lens := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = 0.026
		lm.bottom_radius = 0.024
		lm.height = 0.016
		lm.radial_segments = 8
		var lens_mat := StandardMaterial3D.new()
		lens_mat.albedo_color = Color(1.0, 0.94, 0.72)
		lens_mat.emission_enabled = true
		lens_mat.emission = Color(1.0, 0.86, 0.52)
		lens_mat.emission_energy_multiplier = 4.2
		lens.mesh = lm
		lens.material_override = lens_mat
		lens.position = Vector3(0.0, 0.106, 0.0)
		hand_flashlight_node.add_child(lens)

		flashlight_tip = Marker3D.new()
		flashlight_tip.name = "FlashlightTip"
		flashlight_tip.position = Vector3(0.0, 0.125, 0.0)
		hand_flashlight_node.add_child(flashlight_tip)

	# Mao Direita: Pistola tatica compacta low-poly (sacada ao segurar Botao Dir. ou Q!)
	if _r_hand_idx >= 0:
		var r_attach := BoneAttachment3D.new()
		r_attach.name = "RightHandAttachment"
		r_attach.bone_name = skeleton.get_bone_name(_r_hand_idx)
		skeleton.add_child(r_attach)

		pistol_node = Node3D.new()
		pistol_node.name = "HandPistol"
		pistol_node.scale = Vector3.ONE * inv_s
		# Rotacao local em Y (+34 deg) nivela o ferrolho na vertical SEM torcer o osso do pulso (zero candy-wrapper!)
		# Offset x=+0.012, z=+0.018 apoia o ferrolho logo acima da mao e o cabo firme dentro da palma!
		pistol_node.position = Vector3(0.012 * inv_s, 0.036 * inv_s, 0.018 * inv_s)
		pistol_node.rotation_degrees = Vector3(0.0, 34.0, 0.0)
		pistol_node.visible = false
		r_attach.add_child(pistol_node)

		var gun_mat := StandardMaterial3D.new()
		gun_mat.albedo_color = Color(0.34, 0.39, 0.47)
		gun_mat.roughness = 0.42
		gun_mat.metallic = 0.55

		# Em pistol_node local (apos +34 deg em Y): +Y = cano para frente, +X = topo vertical, +Z = espessura lateral
		var slide := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.032, 0.175, 0.026)
		slide.mesh = sb
		slide.material_override = gun_mat
		slide.position = Vector3(0.022, 0.078, 0.0)
		pistol_node.add_child(slide)

		var frame_lower := MeshInstance3D.new()
		var flb := BoxMesh.new()
		flb.size = Vector3(0.020, 0.145, 0.022)
		frame_lower.mesh = flb
		frame_lower.material_override = body_mat
		frame_lower.position = Vector3(0.002, 0.068, 0.0)
		pistol_node.add_child(frame_lower)

		var barrel := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.008
		bm.bottom_radius = 0.008
		bm.height = 0.028
		bm.radial_segments = 8
		barrel.mesh = bm
		barrel.material_override = body_mat
		barrel.position = Vector3(0.024, 0.170, 0.0)
		pistol_node.add_child(barrel)

		var grip := MeshInstance3D.new()
		var gb := BoxMesh.new()
		gb.size = Vector3(0.095, 0.040, 0.024)
		grip.mesh = gb
		grip.material_override = body_mat
		grip.position = Vector3(-0.036, 0.012, 0.0)
		grip.rotation_degrees = Vector3(0.0, 0.0, -14.0)
		pistol_node.add_child(grip)

		# Modulo de mira laser sob o cano com diodo vermelho aceso
		var diode := MeshInstance3D.new()
		var dm := BoxMesh.new()
		dm.size = Vector3(0.015, 0.048, 0.018)
		var dmat := StandardMaterial3D.new()
		dmat.albedo_color = Color(0.95, 0.14, 0.18)
		dmat.emission_enabled = true
		dmat.emission = Color(1.0, 0.12, 0.16)
		dmat.emission_energy_multiplier = 3.5
		diode.mesh = dm
		diode.material_override = dmat
		diode.position = Vector3(-0.002, 0.132, 0.0)
		pistol_node.add_child(diode)

		pistol_muzzle = Marker3D.new()
		pistol_muzzle.name = "PistolMuzzle"
		pistol_muzzle.position = Vector3(-0.002, 0.164, 0.0)
		pistol_node.add_child(pistol_muzzle)


func _setup_lights() -> void:
	# Cone real da lanterna tatica (ancorado na ponta da lanterna da mao esquerda)
	flashlight_rig = Node3D.new()
	flashlight_rig.name = "FlashlightRig"
	flashlight_rig.position = Vector3(0.22, 1.08, 0.26)
	add_child(flashlight_rig)

	flashlight_spot = SpotLight3D.new()
	flashlight_spot.name = "FlashlightCone"
	flashlight_spot.position = Vector3(0.0, 0.0, -0.02)
	flashlight_spot.light_color = Color(1.0, 0.79, 0.48)
	flashlight_spot.light_energy = 5.6
	flashlight_spot.spot_range = 12.5
	flashlight_spot.spot_angle = 32.0
	flashlight_spot.spot_attenuation = 1.25
	flashlight_spot.shadow_enabled = true
	flashlight_spot.shadow_bias = 0.04
	flashlight_rig.add_child(flashlight_spot)

	# Feixe laser vermelho independente ancorado exatamente no bico da pistola!
	laser_rig = Node3D.new()
	laser_rig.name = "LaserRig"
	laser_rig.position = Vector3(-0.18, 1.32, 0.55)
	add_child(laser_rig)

	laser_mesh = MeshInstance3D.new()
	var lbm := BoxMesh.new()
	lbm.size = Vector3(0.008, 0.008, 7.2)
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(1.0, 0.14, 0.18, 0.85)
	lmat.emission_enabled = true
	lmat.emission = Color(1.0, 0.12, 0.16)
	lmat.emission_energy_multiplier = 3.8
	lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	laser_mesh.mesh = lbm
	laser_mesh.material_override = lmat
	laser_mesh.position = Vector3(0.0, 0.0, -3.6)
	laser_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	laser_mesh.visible = false
	laser_rig.add_child(laser_mesh)

	# Luz pessoal suave acoplada a model_root para iluminar rosto, gravata e AMBOS os bracos em 360 graus!
	personal_spill = OmniLight3D.new()
	personal_spill.name = "PersonalSpill"
	personal_spill.position = Vector3(-0.20, 1.56, 0.56)
	personal_spill.light_color = Color(1.0, 0.86, 0.66)
	personal_spill.light_energy = 0.72
	personal_spill.omni_range = 3.2
	personal_spill.omni_attenuation = 1.5
	model_root.add_child(personal_spill)


func set_aim_target(world_pt: Vector3) -> void:
	aim_world_point = world_pt


func toggle_flashlight() -> void:
	flashlight_on = not flashlight_on
	if flashlight_spot:
		flashlight_spot.visible = flashlight_on
	if personal_spill:
		personal_spill.light_energy = 0.68 if flashlight_on else 0.24


func set_aiming(active: bool) -> void:
	is_aiming = active
	if laser_mesh:
		laser_mesh.visible = active
	if pistol_node:
		pistol_node.visible = active
	if flashlight_spot:
		flashlight_spot.spot_angle = 23.0 if active else 32.0
		flashlight_spot.light_energy = 6.2 if active else 5.4
	if _is_idle_pose:
		current_anim_label = "Mira Tática" if active else "Parada (Idle)"


func _rotate_bone_skeleton_space(bone_idx: int, delta_q: Quaternion, use_current_pose: bool = false) -> void:
	if not skeleton or bone_idx < 0:
		return
	var parent_idx := skeleton.get_bone_parent(bone_idx)
	var parent_g := skeleton.get_bone_global_pose(parent_idx).basis if parent_idx >= 0 else Basis.IDENTITY
	var base_local := Basis(skeleton.get_bone_pose_rotation(bone_idx)) if use_current_pose else skeleton.get_bone_rest(bone_idx).basis
	var new_local := parent_g.inverse() * Basis(delta_q) * parent_g * base_local
	skeleton.set_bone_pose_rotation(bone_idx, new_local.orthonormalized().get_rotation_quaternion())


func _apply_arm_poses() -> void:
	if not skeleton:
		return

	if is_aiming:
		# Braco esquerdo: cotovelo dobrado ~90 deg apontando a lanterna tatica para frente, 100% visivel!
		_rotate_bone_skeleton_space(_l_shoulder_idx, Quaternion(Vector3.BACK, -0.06))
		_rotate_bone_skeleton_space(_l_arm_idx, Quaternion(Vector3.UP, 0.14) * Quaternion(Vector3.BACK, -1.28))
		_rotate_bone_skeleton_space(_l_forearm_idx, Quaternion(Vector3.UP, 0.20) * Quaternion(Vector3.RIGHT, -1.52))

		# Braco direito: estendido firme e nivelado para frente (+Z) SEM torcer o pulso (zero candy-wrapper!)
		_rotate_bone_skeleton_space(_r_shoulder_idx, Quaternion(Vector3.UP, 0.22))
		_rotate_bone_skeleton_space(_r_arm_idx, Quaternion(Vector3.RIGHT, -0.06) * Quaternion(Vector3.UP, 1.24))
		_rotate_bone_skeleton_space(_r_forearm_idx, Quaternion(Vector3.UP, 0.04))
		# Leve nivelamento de pitch do pulso (sem twist longitudinal -> pele e volume 100% preservados)
		_rotate_bone_skeleton_space(_r_hand_idx, Quaternion(Vector3.RIGHT, -0.06))
	else:
		# Postura natural em pe (Survival Horror):
		# Braco esquerdo abaixado com cotovelo levemente dobrado segurando a lanterna para frente
		_rotate_bone_skeleton_space(_l_shoulder_idx, Quaternion(Vector3.BACK, -0.06))
		_rotate_bone_skeleton_space(_l_arm_idx, Quaternion(Vector3.UP, -0.26) * Quaternion(Vector3.BACK, -1.20))
		_rotate_bone_skeleton_space(_l_forearm_idx, Quaternion(Vector3.RIGHT, -0.68) * Quaternion(Vector3.UP, -0.14))

		# Braco direito relaxado ao lado do corpo
		_rotate_bone_skeleton_space(_r_shoulder_idx, Quaternion(Vector3.BACK, 0.06))
		_rotate_bone_skeleton_space(_r_arm_idx, Quaternion(Vector3.UP, 0.08) * Quaternion(Vector3.BACK, 1.26))
		_rotate_bone_skeleton_space(_r_forearm_idx, Quaternion(Vector3.RIGHT, -0.18))


func _apply_procedural_idle_pose() -> void:
	if not skeleton:
		return
	skeleton.reset_bone_poses()
	var breath := sin(_idle_time * 2.4) * 0.016
	var head_sway := sin(_idle_time * 1.1) * 0.030
	if _spine_bone_idx >= 0:
		_rotate_bone_skeleton_space(_spine_bone_idx, Quaternion(Vector3.RIGHT, breath))
	if _head_bone_idx >= 0:
		_rotate_bone_skeleton_space(_head_bone_idx, Quaternion(Vector3.UP, head_sway))
	_apply_arm_poses()


func sync_equipment_rigs(delta: float = 1.0, instant: bool = false) -> void:
	var blend := 1.0 if instant else clampf(16.0 * delta, 0.0, 1.0)
	if flashlight_rig:
		var fl_origin := global_position + (model_root.basis * Vector3(0.24, 1.10, 0.30))
		if flashlight_tip and flashlight_tip.is_inside_tree():
			fl_origin = flashlight_tip.global_position
		flashlight_rig.global_position = fl_origin
		var fl_target := Vector3(aim_world_point.x, 1.24 if is_aiming else 0.58, aim_world_point.z)
		var to_fl := fl_target - fl_origin
		if to_fl.length() > 0.15:
			var desired_fl := Transform3D().looking_at(to_fl.normalized(), Vector3.UP).basis
			flashlight_rig.global_basis = desired_fl if instant else flashlight_rig.global_basis.slerp(desired_fl, blend)

	if laser_rig:
		var muzzle_pos := global_position + (model_root.basis * Vector3(-0.18, 1.30, 0.62))
		var barrel_dir := (model_root.global_basis * Vector3(0.0, 0.0, 1.0)).normalized()
		if pistol_muzzle and pistol_muzzle.is_inside_tree() and is_aiming:
			muzzle_pos = pistol_muzzle.global_position
			# Usa o eixo real do cano da pistola (+Y de pistol_node no mundo) para o laser sair 100% colinear!
			barrel_dir = pistol_node.global_basis.y.normalized()
			barrel_dir.y = clampf(barrel_dir.y, -0.05, 0.05)
			barrel_dir = barrel_dir.normalized()
		laser_rig.global_position = muzzle_pos
		if barrel_dir.length() > 0.15:
			var desired_lz := Transform3D().looking_at(barrel_dir, Vector3.UP).basis
			laser_rig.global_basis = desired_lz if instant else laser_rig.global_basis.slerp(desired_lz, blend)


func step_movement(delta: float, cam_basis: Basis) -> void:
	var input_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var cam_fwd := -cam_basis.z
	cam_fwd.y = 0.0
	cam_fwd = cam_fwd.normalized()
	var cam_right := cam_basis.x
	cam_right.y = 0.0
	cam_right = cam_right.normalized()

	var move_dir := (cam_right * input_vec.x + cam_fwd * (-input_vec.y))
	if move_dir.length() > 1.0:
		move_dir = move_dir.normalized()

	var sprinting := Input.is_action_pressed("sprint") and (not is_aiming)
	var target_speed := aim_speed if is_aiming else (run_speed if sprinting else walk_speed)
	var target_vel := move_dir * target_speed

	var rate := accel if move_dir.length() > 0.05 else decel
	velocity.x = move_toward(velocity.x, target_vel.x, rate * delta)
	velocity.z = move_toward(velocity.z, target_vel.z, rate * delta)
	velocity.y = 0.0
	move_and_slide()

	# Vetor para o cursor do mouse no plano horizontal
	var look_vec := aim_world_point - global_position
	look_vec.y = 0.0
	if look_vec.length() < 0.05:
		look_vec = Vector3(0.0, 0.0, 1.0)
	var look_dir := look_vec.normalized()

	# Rotacao do corpo: ao mirar ou parada olha para o cursor; andando sem mirar acompanha o deslocamento
	var body_dir := look_dir
	if (not is_aiming) and Vector2(velocity.x, velocity.z).length() > 0.35:
		body_dir = Vector3(velocity.x, 0.0, velocity.z).normalized()
	var target_yaw := atan2(body_dir.x, body_dir.z)
	model_root.rotation.y = lerp_angle(model_root.rotation.y, target_yaw, clampf(turn_speed * delta, 0.0, 1.0))

	# Animacao (Walking / Running / Idle em pe natural + sobreposicao de bracos ao mirar andando!)
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	_update_animation(delta, horiz_speed, sprinting)

	# Sincroniza lanterna na ponta da mao esquerda e laser na boca da pistola
	sync_equipment_rigs(delta, false)


func _update_animation(delta: float, horiz_speed: float, sprinting: bool) -> void:
	_idle_time += delta
	if not anim_player:
		return

	if horiz_speed > 0.25:
		_is_idle_pose = false
		var target_anim := _run_anim_name if sprinting else _walk_anim_name
		if anim_player.current_animation != target_anim or not anim_player.is_playing():
			anim_player.play(target_anim, 0.16)
		var speed_scale := clampf(horiz_speed / (run_speed if sprinting else walk_speed), 0.65, 1.25)
		anim_player.advance(delta * speed_scale)
		if is_aiming:
			# Pernas caminham com Mixamo enquanto parte superior mantem a mira da pistola!
			_apply_arm_poses()
		current_anim_label = "Correndo (Running)" if sprinting else ("Mirando + Andando" if is_aiming else "Andando (Walking)")
	else:
		if not _is_idle_pose:
			anim_player.stop()
			_is_idle_pose = true
		_apply_procedural_idle_pose()
		current_anim_label = "Mira Tática" if is_aiming else "Parada (Idle)"


func get_diagnostics() -> Dictionary:
	return {
		"has_model": model_instance != null,
		"has_skeleton": skeleton != null,
		"bone_count": skeleton.get_bone_count() if skeleton else 0,
		"has_anim_player": anim_player != null,
		"animations": Array(anim_player.get_animation_list()) if anim_player else [],
		"has_flashlight": flashlight_spot != null,
		"has_pistol": pistol_node != null,
		"has_hand_flashlight": hand_flashlight_node != null,
		"bones_resolved": _l_arm_idx >= 0 and _r_arm_idx >= 0 and _r_hand_idx >= 0 and _l_hand_idx >= 0,
		"walk_anim": _walk_anim_name,
		"run_anim": _run_anim_name,
	}
