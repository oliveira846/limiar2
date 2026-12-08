extends CharacterBody3D
class_name PlayerPS1

signal shot_fired(hit_pos: Vector3, kick: float)

@export var walk_speed: float = 2.25
@export var run_speed: float = 4.35
@export var crouch_speed: float = 1.38
@export var aim_speed: float = 1.25
@export var accel: float = 12.0
@export var decel: float = 14.0
@export var turn_speed: float = 11.5

const MAG_SIZE: int = 12
const FIRE_COOLDOWN: float = 0.28
const RELOAD_DURATION: float = 0.72

var flashlight_on: bool = true
var is_aiming: bool = false
var is_crouching: bool = false
var ammo: int = MAG_SIZE
var current_anim_label: String = "Parada (Feminina)"
var aim_world_point: Vector3 = Vector3(1.2, 1.0, 1.0)

var model_root: Node3D
var model_instance: Node3D
var char_mesh: MeshInstance3D
var anim_player: AnimationPlayer
var skeleton: Skeleton3D
var capsule_shape: CapsuleShape3D
var col_node: CollisionShape3D

var flashlight_rig: Node3D
var flashlight_spot: SpotLight3D
var personal_spill: OmniLight3D
var laser_rig: Node3D
var laser_mesh: MeshInstance3D
var pistol_node: Node3D
var pistol_muzzle: Marker3D
var muzzle_flash_mesh: MeshInstance3D
var muzzle_flash_light: OmniLight3D
var hand_flashlight_node: Node3D
var flashlight_tip: Marker3D

# Audio pre-gerado em .wav (foley curto em disco — seguro para Web single-threaded!)
var _sfx_shot: AudioStreamPlayer
var _sfx_step: AudioStreamPlayer
var _sfx_click: AudioStreamPlayer
var _sfx_reload: AudioStreamPlayer

# BlendShapes reconstruidos no Blender 5.3 (Basis -> GripRight pistola / GripLeft lanterna)
var _bs_grip_right: int = -1
var _bs_grip_left: int = -1
var _grip_r_val: float = 0.0
var _grip_l_val: float = 1.0

# 7 animacoes nativas gravadas no Blender 5.3 dentro de protagonist.glb
var _idle_anim_name: String = ""
var _walk_anim_name: String = ""
var _run_anim_name: String = ""
var _crouch_idle_anim_name: String = ""
var _crouch_walk_anim_name: String = ""
var _aim_idle_anim_name: String = ""
var _shoot_recoil_anim_name: String = ""
var _active_anim: String = ""
var _recoil_anim_timer: float = 0.0
var _recoil_just_fired: bool = false

# Indices dos ossos Mixamo resolvidos (compativel com ':' e '_')
var _hips_idx: int = -1
var _spine2_idx: int = -1
var _l_shoulder_idx: int = -1
var _r_shoulder_idx: int = -1
var _l_arm_idx: int = -1
var _r_arm_idx: int = -1
var _l_forearm_idx: int = -1
var _r_forearm_idx: int = -1
var _l_hand_idx: int = -1
var _r_hand_idx: int = -1
var _l_upleg_idx: int = -1
var _r_leg_idx: int = -1
var _upper_aim_bones: Array[int] = []

# Poses de bracos amostradas diretamente de Aim_Idle e Shoot_Recoil do Blender (para mirar andando/agachada!)
var _aim_upper_quats: Dictionary = {}
var _recoil_upper_quats: Dictionary = {}

var _step_half_prev: int = 0
var _fire_timer: float = 0.0
var _recoil_kick: float = 0.0
var _muzzle_flash_timer: float = 0.0
var _reload_timer: float = 0.0

# Pool leve de efeitos temporarios (faiscas de impacto e estojos dourados)
var _fx_items: Array[Dictionary] = []


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1

	col_node = CollisionShape3D.new()
	capsule_shape = CapsuleShape3D.new()
	capsule_shape.radius = 0.27
	capsule_shape.height = 1.64
	col_node.shape = capsule_shape
	col_node.position = Vector3(0.0, 0.82, 0.0)
	add_child(col_node)

	model_root = Node3D.new()
	model_root.name = "ModelRoot"
	add_child(model_root)

	# Carrega o modelo 3D otimizado PS1 (.glb com maos quad Blender 5.3 + 7 animacoes nativas + 2 BlendShapes)
	var glb_res: PackedScene = load("res://assets/models/protagonist.glb")
	if glb_res:
		model_instance = glb_res.instantiate()
		model_instance.name = "ProtagonistGLB"
		model_root.add_child(model_instance)
		_configure_ps1_materials(model_instance)
		_setup_animations_and_skeleton(model_instance)
		_attach_hand_equipment()

	_setup_lights()
	_setup_audio()


func _exit_tree() -> void:
	for p in [_sfx_shot, _sfx_step, _sfx_click, _sfx_reload]:
		if p:
			if p.playing:
				p.stop()
			p.stream = null
	for it in _fx_items:
		var n: Node = it.get("node")
		if is_instance_valid(n):
			n.queue_free()
	_fx_items.clear()


func _configure_ps1_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if char_mesh == null:
			char_mesh = mi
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

	if char_mesh:
		_bs_grip_right = char_mesh.find_blend_shape_by_name("GripRight")
		_bs_grip_left = char_mesh.find_blend_shape_by_name("GripLeft")
		if _bs_grip_right >= 0:
			char_mesh.set_blend_shape_value(_bs_grip_right, 0.0)
		if _bs_grip_left >= 0:
			char_mesh.set_blend_shape_value(_bs_grip_left, 1.0)

	if skeleton:
		_hips_idx = _find_mixamo_bone("Hips")
		_spine2_idx = _find_mixamo_bone("Spine2")
		_l_shoulder_idx = _find_mixamo_bone("LeftShoulder")
		_r_shoulder_idx = _find_mixamo_bone("RightShoulder")
		_l_arm_idx = _find_mixamo_bone("LeftArm")
		_r_arm_idx = _find_mixamo_bone("RightArm")
		_l_forearm_idx = _find_mixamo_bone("LeftForeArm")
		_r_forearm_idx = _find_mixamo_bone("RightForeArm")
		_l_hand_idx = _find_mixamo_bone("LeftHand")
		_r_hand_idx = _find_mixamo_bone("RightHand")
		_l_upleg_idx = _find_mixamo_bone("LeftUpLeg")
		_r_leg_idx = _find_mixamo_bone("RightLeg")
		_upper_aim_bones = [
			_l_shoulder_idx, _l_arm_idx, _l_forearm_idx, _l_hand_idx,
			_r_shoulder_idx, _r_arm_idx, _r_forearm_idx, _r_hand_idx,
		]

	if anim_player:
		# Avanco manual permite sobrepor mira superior do Blender de forma 100% deterministica!
		anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var anims := anim_player.get_animation_list()
		for aname in anims:
			var sname := String(aname)
			var low := sname.to_lower()
			var anim := anim_player.get_animation(aname)
			if anim:
				if "recoil" in low or "shoot" in low:
					anim.loop_mode = Animation.LOOP_NONE
				else:
					anim.loop_mode = Animation.LOOP_LINEAR
			if "crouch_walk" in low:
				_crouch_walk_anim_name = sname
			elif "crouch_idle" in low or ("crouch" in low and _crouch_idle_anim_name == ""):
				_crouch_idle_anim_name = sname
			elif "aim" in low:
				_aim_idle_anim_name = sname
			elif "recoil" in low or "shoot" in low:
				_shoot_recoil_anim_name = sname
			elif "idle" in low:
				_idle_anim_name = sname
			elif "walk" in low:
				_walk_anim_name = sname
			elif "run" in low:
				_run_anim_name = sname

		if _idle_anim_name == "" and anims.size() > 0:
			_idle_anim_name = String(anims[0])
		if _walk_anim_name == "":
			_walk_anim_name = _idle_anim_name
		if _run_anim_name == "":
			_run_anim_name = _walk_anim_name
		if _crouch_idle_anim_name == "":
			_crouch_idle_anim_name = _idle_anim_name
		if _crouch_walk_anim_name == "":
			_crouch_walk_anim_name = _crouch_idle_anim_name
		if _aim_idle_anim_name == "":
			_aim_idle_anim_name = _idle_anim_name

		# Amostra as rotacoes exatas de bracos de Aim_Idle e do pico de Shoot_Recoil (frame 2) no Blender!
		_cache_upper_body_aim_poses()
		_play_native_anim(_idle_anim_name, 0.0, true)


func _cache_upper_body_aim_poses() -> void:
	if not anim_player or not skeleton:
		return
	if _aim_idle_anim_name != "":
		anim_player.play(_aim_idle_anim_name, 0.0)
		anim_player.seek(0.0, true)
		for bidx in _upper_aim_bones:
			if bidx >= 0:
				_aim_upper_quats[bidx] = skeleton.get_bone_pose_rotation(bidx)
	if _shoot_recoil_anim_name != "":
		anim_player.play(_shoot_recoil_anim_name, 0.0)
		# Frame 2 @ 30fps = 0.0667s (pico do recuo de 9mm!)
		anim_player.seek(0.067, true)
		for bidx in _upper_aim_bones:
			if bidx >= 0:
				_recoil_upper_quats[bidx] = skeleton.get_bone_pose_rotation(bidx)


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

	# Mao Esquerda: Lanterna tatica no eixo anatomico real da palma (polegar -> mindinho = +Z local!)
	# Posicao e Basis medidos com precisao milimetrica no Blender 5.3!
	if _l_hand_idx >= 0:
		var l_attach := BoneAttachment3D.new()
		l_attach.name = "LeftHandAttachment"
		l_attach.bone_name = skeleton.get_bone_name(_l_hand_idx)
		skeleton.add_child(l_attach)

		hand_flashlight_node = Node3D.new()
		hand_flashlight_node.name = "HandFlashlight"
		var fl_basis := Basis(
			Vector3(-0.03007,  0.99460,  0.09937),
			Vector3(-0.78030,  0.03877, -0.62421),
			Vector3(-0.62469, -0.09631,  0.77491)
		).orthonormalized()
		hand_flashlight_node.position = Vector3(0.01914, 0.07395, 0.00990) * inv_s
		hand_flashlight_node.basis = fl_basis.scaled(Vector3.ONE * inv_s)
		l_attach.add_child(hand_flashlight_node)

		var fl_body_mat := StandardMaterial3D.new()
		fl_body_mat.albedo_color = Color(0.24, 0.28, 0.35)
		fl_body_mat.roughness = 0.48
		fl_body_mat.metallic = 0.50

		var tube := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0165
		cm.bottom_radius = 0.0155
		cm.height = 0.172
		cm.radial_segments = 10
		tube.mesh = cm
		tube.material_override = fl_body_mat
		tube.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		hand_flashlight_node.add_child(tube)

		var bezel := MeshInstance3D.new()
		var bzm := CylinderMesh.new()
		bzm.top_radius = 0.024
		bzm.bottom_radius = 0.019
		bzm.height = 0.032
		bzm.radial_segments = 10
		bezel.mesh = bzm
		bezel.material_override = fl_body_mat
		bezel.position = Vector3(0.0, 0.0, 0.084)
		bezel.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		hand_flashlight_node.add_child(bezel)

		var lens := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = 0.021
		lm.bottom_radius = 0.020
		lm.height = 0.014
		lm.radial_segments = 10
		var lens_mat := StandardMaterial3D.new()
		lens_mat.albedo_color = Color(1.0, 0.94, 0.72)
		lens_mat.emission_enabled = true
		lens_mat.emission = Color(1.0, 0.86, 0.52)
		lens_mat.emission_energy_multiplier = 4.2
		lens.mesh = lm
		lens.material_override = lens_mat
		lens.position = Vector3(0.0, 0.0, 0.100)
		lens.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		hand_flashlight_node.add_child(lens)

		flashlight_tip = Marker3D.new()
		flashlight_tip.name = "FlashlightTip"
		flashlight_tip.position = Vector3(0.0, 0.0, 0.118)
		hand_flashlight_node.add_child(flashlight_tip)

	# Mao Direita: Pistola tatica 9mm no eixo anatomico real da palma (+Z = cano a frente, +Y = ferrolho/polegar!)
	# Posicao e Basis medidos com precisao milimetrica no Blender 5.3!
	if _r_hand_idx >= 0:
		var r_attach := BoneAttachment3D.new()
		r_attach.name = "RightHandAttachment"
		r_attach.bone_name = skeleton.get_bone_name(_r_hand_idx)
		skeleton.add_child(r_attach)

		pistol_node = Node3D.new()
		pistol_node.name = "HandPistol"
		var p_basis := Basis(
			Vector3(-0.78426, -0.03128,  0.61964),
			Vector3( 0.62014, -0.07003,  0.78136),
			Vector3( 0.01895,  0.99705,  0.07432)
		).orthonormalized()
		pistol_node.position = Vector3(-0.02369, 0.08425, 0.01494) * inv_s
		pistol_node.basis = p_basis.scaled(Vector3.ONE * inv_s)
		pistol_node.visible = false
		r_attach.add_child(pistol_node)

		var gun_mat := StandardMaterial3D.new()
		gun_mat.albedo_color = Color(0.16, 0.19, 0.24)
		gun_mat.roughness = 0.72
		gun_mat.metallic = 0.25

		# Cabo da pistola exatamente centrado em (0, 0, 0) dentro dos 3 dedos fechados!
		var grip := MeshInstance3D.new()
		var gb := BoxMesh.new()
		gb.size = Vector3(0.024, 0.090, 0.032)
		grip.mesh = gb
		grip.material_override = body_mat
		grip.position = Vector3(0.0, -0.002, 0.0)
		grip.rotation_degrees = Vector3(10.0, 0.0, 0.0)
		pistol_node.add_child(grip)

		# Ferrolho (slide) acima do polegar apontando reto para +Z!
		var slide := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.024, 0.030, 0.175)
		slide.mesh = sb
		slide.material_override = gun_mat
		slide.position = Vector3(0.0, 0.046, 0.058)
		pistol_node.add_child(slide)

		# Armacao inferior + guarda-mato
		var frame_lower := MeshInstance3D.new()
		var flb := BoxMesh.new()
		flb.size = Vector3(0.020, 0.018, 0.142)
		frame_lower.mesh = flb
		frame_lower.material_override = body_mat
		frame_lower.position = Vector3(0.0, 0.026, 0.048)
		pistol_node.add_child(frame_lower)

		# Boca do cano
		var barrel := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.0075
		bm.bottom_radius = 0.0075
		bm.height = 0.026
		bm.radial_segments = 8
		barrel.mesh = bm
		barrel.material_override = body_mat
		barrel.position = Vector3(0.0, 0.048, 0.152)
		barrel.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		pistol_node.add_child(barrel)

		# Modulo de mira laser sob o cano
		var diode := MeshInstance3D.new()
		var dm := BoxMesh.new()
		dm.size = Vector3(0.016, 0.014, 0.046)
		var dmat := StandardMaterial3D.new()
		dmat.albedo_color = Color(0.95, 0.14, 0.18)
		dmat.emission_enabled = true
		dmat.emission = Color(1.0, 0.12, 0.16)
		dmat.emission_energy_multiplier = 3.5
		diode.mesh = dm
		diode.material_override = dmat
		diode.position = Vector3(0.0, 0.018, 0.104)
		pistol_node.add_child(diode)

		pistol_muzzle = Marker3D.new()
		pistol_muzzle.name = "PistolMuzzle"
		pistol_muzzle.position = Vector3(0.0, 0.018, 0.132)
		pistol_node.add_child(pistol_muzzle)

		# Clarao 3D estrelado estilo PS1 / Resident Evil projetando-se reto a frente (+Z)!
		muzzle_flash_mesh = MeshInstance3D.new()
		muzzle_flash_mesh.name = "MuzzleFlashMesh"
		var core_m := CylinderMesh.new()
		core_m.top_radius = 0.004
		core_m.bottom_radius = 0.036
		core_m.height = 0.16
		core_m.radial_segments = 6
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = Color(1.0, 0.94, 0.62, 0.95)
		fmat.emission_enabled = true
		fmat.emission = Color(1.0, 0.78, 0.28)
		fmat.emission_energy_multiplier = 7.5
		fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		muzzle_flash_mesh.mesh = core_m
		muzzle_flash_mesh.material_override = fmat
		muzzle_flash_mesh.position = Vector3(0.0, 0.048, 0.225)
		muzzle_flash_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		muzzle_flash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		muzzle_flash_mesh.visible = false
		pistol_node.add_child(muzzle_flash_mesh)

		var spike_mat := StandardMaterial3D.new()
		spike_mat.albedo_color = Color(1.0, 0.68, 0.22, 0.88)
		spike_mat.emission_enabled = true
		spike_mat.emission = Color(1.0, 0.56, 0.14)
		spike_mat.emission_energy_multiplier = 6.0
		spike_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		spike_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for ang_deg in [0.0, 60.0, 120.0]:
			var sp := MeshInstance3D.new()
			var sb_sp := BoxMesh.new()
			sb_sp.size = Vector3(0.14, 0.016, 0.016)
			sp.mesh = sb_sp
			sp.material_override = spike_mat
			sp.position = Vector3(0.0, -0.045, 0.0)
			sp.rotation_degrees = Vector3(0.0, ang_deg, 0.0)
			sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			muzzle_flash_mesh.add_child(sp)

		muzzle_flash_light = OmniLight3D.new()
		muzzle_flash_light.name = "MuzzleFlashLight"
		muzzle_flash_light.position = Vector3(0.0, 0.048, 0.235)
		muzzle_flash_light.light_color = Color(1.0, 0.76, 0.34)
		muzzle_flash_light.light_energy = 5.4
		muzzle_flash_light.omni_range = 7.8
		muzzle_flash_light.omni_attenuation = 1.4
		muzzle_flash_light.visible = false
		pistol_node.add_child(muzzle_flash_light)


func _setup_lights() -> void:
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

	# Luz pessoal acoplada a model_root para iluminar rosto, gravata e AMBOS os bracos em 360 graus!
	personal_spill = OmniLight3D.new()
	personal_spill.name = "PersonalSpill"
	personal_spill.position = Vector3(-0.20, 1.56, 0.56)
	personal_spill.light_color = Color(1.0, 0.86, 0.66)
	personal_spill.light_energy = 0.72
	personal_spill.omni_range = 3.2
	personal_spill.omni_attenuation = 1.5
	model_root.add_child(personal_spill)


func _setup_audio() -> void:
	_sfx_shot = _make_audio_player("res://assets/sfx/pistol_shot.wav", -4.0)
	_sfx_step = _make_audio_player("res://assets/sfx/footstep_concrete.wav", -10.0)
	_sfx_click = _make_audio_player("res://assets/sfx/flashlight_click.wav", -8.0)
	_sfx_reload = _make_audio_player("res://assets/sfx/reload_click.wav", -6.0)


func _make_audio_player(path: String, vol_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	if ResourceLoader.exists(path):
		p.stream = load(path)
	p.volume_db = vol_db
	p.set_meta("base_db", vol_db)
	add_child(p)
	return p


func _play_sfx(player_node: AudioStreamPlayer, pitch_min: float = 0.95, pitch_max: float = 1.05, vol_offset: float = 0.0) -> void:
	if DisplayServer.get_name() == "headless" or not player_node or not player_node.stream:
		return
	var base_db := float(player_node.get_meta("base_db", -8.0))
	player_node.volume_db = base_db + vol_offset
	player_node.pitch_scale = randf_range(pitch_min, pitch_max)
	player_node.play()


func set_aim_target(world_pt: Vector3) -> void:
	aim_world_point = world_pt


func toggle_flashlight() -> void:
	flashlight_on = not flashlight_on
	if flashlight_spot:
		flashlight_spot.visible = flashlight_on
	if personal_spill:
		personal_spill.light_energy = 0.72 if flashlight_on else 0.24
	_play_sfx(_sfx_click, 0.96, 1.04)


func toggle_crouch() -> void:
	set_crouching(not is_crouching)


func set_crouching(active: bool) -> void:
	is_crouching = active
	if capsule_shape and col_node:
		capsule_shape.height = 1.18 if active else 1.64
		col_node.position.y = 0.59 if active else 0.82
	if personal_spill:
		personal_spill.position.y = 1.18 if active else 1.56


func set_aiming(active: bool) -> void:
	is_aiming = active
	if laser_mesh:
		laser_mesh.visible = active and _reload_timer <= 0.0
	if pistol_node:
		pistol_node.visible = active
	if flashlight_spot:
		flashlight_spot.spot_angle = 23.0 if active else 32.0
		flashlight_spot.light_energy = 6.2 if active else 5.4
	_update_blend_shapes(1.0)


func start_reload() -> void:
	if _reload_timer > 0.0 or ammo >= MAG_SIZE:
		return
	_reload_timer = RELOAD_DURATION
	if laser_mesh:
		laser_mesh.visible = false
	_play_sfx(_sfx_reload, 0.98, 1.03)


func try_shoot() -> bool:
	if not is_aiming or _fire_timer > 0.0 or _reload_timer > 0.0:
		return false
	if ammo <= 0:
		start_reload()
		return false

	ammo -= 1
	_fire_timer = FIRE_COOLDOWN
	_recoil_kick = 1.0
	_recoil_anim_timer = 0.36
	_recoil_just_fired = true
	_muzzle_flash_timer = 0.065

	if muzzle_flash_mesh:
		muzzle_flash_mesh.visible = true
		muzzle_flash_mesh.rotation.z = randf() * TAU
		muzzle_flash_mesh.scale = Vector3(randf_range(0.85, 1.25), randf_range(0.9, 1.3), randf_range(0.85, 1.25))
	if muzzle_flash_light:
		muzzle_flash_light.visible = true

	_play_sfx(_sfx_shot, 0.94, 1.06)

	# Raycast 3D real da boca da pistola (+Z local de pistol_node) em zumbi (camada 4) ou cenario (camada 1)!
	var muzzle_pos := pistol_muzzle.global_position if (pistol_muzzle and pistol_muzzle.is_inside_tree()) else (global_position + Vector3(0.0, 1.25, 0.0))
	var shoot_dir := pistol_node.global_basis.z.normalized() if (pistol_node and pistol_node.is_inside_tree()) else (model_root.global_basis * Vector3(0.0, 0.0, 1.0)).normalized()
	shoot_dir.y = clampf(shoot_dir.y, -0.08, 0.08)
	shoot_dir = shoot_dir.normalized()

	var hit_pos := muzzle_pos + shoot_dir * 12.0
	if get_world_3d() and get_world_3d().direct_space_state:
		var q := PhysicsRayQueryParameters3D.create(muzzle_pos, muzzle_pos + shoot_dir * 18.0, 1 | 4)
		q.exclude = [get_rid()]
		var res := get_world_3d().direct_space_state.intersect_ray(q)
		if res and res.has("position"):
			hit_pos = res["position"]
			var hit_col: Object = res.get("collider")
			var is_enemy := hit_col != null and hit_col.has_method("take_hit")
			if is_enemy:
				hit_col.call("take_hit", shoot_dir)
			_spawn_impact_sparks(hit_pos, res.get("normal", -shoot_dir), is_enemy)

	_spawn_shell_casing(muzzle_pos)
	shot_fired.emit(hit_pos, 0.075)
	return true


func _spawn_impact_sparks(pos: Vector3, normal: Vector3, is_blood: bool = false) -> void:
	var parent_world := get_parent()
	if not parent_world:
		return
	var spark_mat := StandardMaterial3D.new()
	if is_blood:
		spark_mat.albedo_color = Color(0.68, 0.06, 0.08)
		spark_mat.emission_enabled = true
		spark_mat.emission = Color(0.48, 0.04, 0.06)
		spark_mat.emission_energy_multiplier = 2.2
	else:
		spark_mat.albedo_color = Color(1.0, 0.85, 0.42)
		spark_mat.emission_enabled = true
		spark_mat.emission = Color(1.0, 0.62, 0.18)
		spark_mat.emission_energy_multiplier = 5.5
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	for i in range(5):
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.022, 0.022, 0.022)
		m.mesh = bm
		m.material_override = spark_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent_world.add_child(m)
		m.global_position = pos + normal * 0.02
		var vel := (normal * randf_range(1.4, 3.2) + Vector3(randf_range(-1.6, 1.6), randf_range(0.5, 2.4), randf_range(-1.6, 1.6)))
		_fx_items.append({"node": m, "vel": vel, "life": randf_range(0.14, 0.28), "gravity": 9.0})


func _spawn_shell_casing(origin: Vector3) -> void:
	var parent_world := get_parent()
	if not parent_world:
		return
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.006
	cm.bottom_radius = 0.006
	cm.height = 0.022
	cm.radial_segments = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.78, 0.32)
	mat.metallic = 0.7
	mat.roughness = 0.35
	m.mesh = cm
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent_world.add_child(m)
	m.global_position = origin
	var eject_dir := (model_root.global_basis * Vector3(-1.0, 0.75, -0.2)).normalized()
	_fx_items.append({"node": m, "vel": eject_dir * randf_range(1.6, 2.4), "life": 0.65, "gravity": 9.8})


func _step_fx(delta: float) -> void:
	for i in range(_fx_items.size() - 1, -1, -1):
		var it := _fx_items[i]
		var n: Node3D = it["node"]
		it["life"] = float(it["life"]) - delta
		if it["life"] <= 0.0 or not is_instance_valid(n):
			if is_instance_valid(n):
				n.queue_free()
			_fx_items.remove_at(i)
			continue
		var v: Vector3 = it["vel"]
		v.y -= float(it["gravity"]) * delta
		it["vel"] = v
		n.global_position += v * delta
		if n.global_position.y < 0.015:
			n.global_position.y = 0.015
			v.y = absf(v.y) * 0.35
			v.x *= 0.6
			v.z *= 0.6
			it["vel"] = v


func _update_blend_shapes(delta: float) -> void:
	if not char_mesh:
		return
	var t_r := 1.0 if is_aiming else 0.0
	var t_l := 1.0 if flashlight_on else 0.20
	var rate := clampf(14.0 * delta, 0.0, 1.0)
	_grip_r_val = lerpf(_grip_r_val, t_r, rate)
	_grip_l_val = lerpf(_grip_l_val, t_l, rate)
	if _bs_grip_right >= 0:
		char_mesh.set_blend_shape_value(_bs_grip_right, _grip_r_val)
	if _bs_grip_left >= 0:
		char_mesh.set_blend_shape_value(_bs_grip_left, _grip_l_val)


func _play_native_anim(anim_name: String, blend_sec: float = 0.14, reset_pos: bool = false) -> void:
	if not anim_player or anim_name == "":
		return
	if reset_pos or _active_anim != anim_name or not anim_player.is_playing():
		_active_anim = anim_name
		anim_player.play(anim_name, 0.0 if reset_pos else blend_sec)
		if reset_pos:
			anim_player.seek(0.0, true)


func _apply_upper_body_aim_overlay(recoil_weight: float = 0.0, reload_dip_frac: float = 0.0) -> void:
	if not skeleton or _aim_upper_quats.is_empty():
		return
	for bidx in _upper_aim_bones:
		if not _aim_upper_quats.has(bidx):
			continue
		var q: Quaternion = _aim_upper_quats[bidx]
		if recoil_weight > 0.01 and _recoil_upper_quats.has(bidx):
			q = q.slerp(_recoil_upper_quats[bidx], clampf(recoil_weight, 0.0, 1.0))
		if reload_dip_frac > 0.01 and (bidx == _r_arm_idx or bidx == _r_forearm_idx):
			q = q * Quaternion(Vector3.RIGHT, reload_dip_frac * 0.45)
		skeleton.set_bone_pose_rotation(bidx, q.normalized())

	# Quando agachada, o tronco (Hips+Spine+Spine1+Spine2) inclina ~28 deg a frente:
	# compensa esse pitch no espaco do esqueleto nos ombros/bracos para que pistola E lanterna
	# apontem retas na horizontal (altura do peito do zumbi) em vez de mirar para o chao!
	if is_crouching:
		var comp_q := Quaternion(Vector3.RIGHT, deg_to_rad(-28.0))
		for arm_bidx in [_r_arm_idx, _l_arm_idx]:
			if arm_bidx < 0:
				continue
			var p_idx := skeleton.get_bone_parent(arm_bidx)
			var parent_g := skeleton.get_bone_global_pose(p_idx).basis if p_idx >= 0 else Basis.IDENTITY
			var cur_local := Basis(skeleton.get_bone_pose_rotation(arm_bidx))
			var fixed_local := parent_g.inverse() * Basis(comp_q) * parent_g * cur_local
			skeleton.set_bone_pose_rotation(arm_bidx, fixed_local.orthonormalized().get_rotation_quaternion())


func play_pose_for_capture(anim_name: String, seek_sec: float, overlay_aim: bool = false, recoil_weight: float = 0.0) -> void:
	if not anim_player or anim_name == "":
		return
	_active_anim = anim_name
	anim_player.play(anim_name, 0.0)
	anim_player.seek(seek_sec, true)
	if overlay_aim:
		_apply_upper_body_aim_overlay(recoil_weight, 0.0)
	_update_blend_shapes(1.0)


func sync_equipment_rigs(delta: float = 1.0, instant: bool = false) -> void:
	var blend := 1.0 if instant else clampf(16.0 * delta, 0.0, 1.0)
	if flashlight_rig:
		var fl_origin := global_position + (model_root.basis * Vector3(0.24, 0.78 if is_crouching else 1.10, 0.30))
		var fl_dir := (model_root.global_basis * Vector3(0.0, -0.20, 1.0)).normalized()
		if flashlight_tip and flashlight_tip.is_inside_tree():
			fl_origin = flashlight_tip.global_position
		if hand_flashlight_node and hand_flashlight_node.is_inside_tree():
			# Usa a direcao real do cano da lanterna (+Z local) combinada suavemente com o alvo!
			var hand_fl_dir := hand_flashlight_node.global_basis.z.normalized()
			var target_y := (0.92 if is_crouching else 1.24) if is_aiming else (0.38 if is_crouching else 0.56)
			var to_aim := Vector3(aim_world_point.x, target_y, aim_world_point.z) - fl_origin
			if to_aim.length() > 0.25:
				fl_dir = hand_fl_dir.slerp(to_aim.normalized(), 0.55 if is_aiming else 0.35).normalized()
			else:
				fl_dir = hand_fl_dir
		flashlight_rig.global_position = fl_origin
		if fl_dir.length() > 0.15 and absf(fl_dir.dot(Vector3.UP)) < 0.99:
			var desired_fl := Transform3D().looking_at(fl_dir, Vector3.UP).basis
			flashlight_rig.global_basis = desired_fl if instant else flashlight_rig.global_basis.slerp(desired_fl, blend)

	if laser_rig:
		var muzzle_pos := global_position + (model_root.basis * Vector3(-0.18, 0.96 if is_crouching else 1.30, 0.62))
		var barrel_dir := (model_root.global_basis * Vector3(0.0, 0.0, 1.0)).normalized()
		if pistol_muzzle and pistol_muzzle.is_inside_tree() and is_aiming:
			muzzle_pos = pistol_muzzle.global_position
			barrel_dir = pistol_node.global_basis.z.normalized()
			barrel_dir.y = clampf(barrel_dir.y, -0.40, 0.40)
			barrel_dir = barrel_dir.normalized()
		laser_rig.global_position = muzzle_pos
		if barrel_dir.length() > 0.15 and absf(barrel_dir.dot(Vector3.UP)) < 0.99:
			var desired_lz := Transform3D().looking_at(barrel_dir, Vector3.UP).basis
			laser_rig.global_basis = desired_lz if instant else laser_rig.global_basis.slerp(desired_lz, blend)


func step_movement(delta: float, cam_basis: Basis) -> void:
	if _fire_timer > 0.0:
		_fire_timer = maxf(0.0, _fire_timer - delta)
	if _recoil_kick > 0.0:
		_recoil_kick = move_toward(_recoil_kick, 0.0, 4.8 * delta)
	if _recoil_anim_timer > 0.0:
		_recoil_anim_timer = maxf(0.0, _recoil_anim_timer - delta)
	if _muzzle_flash_timer > 0.0:
		_muzzle_flash_timer -= delta
		if _muzzle_flash_timer <= 0.0:
			if muzzle_flash_mesh:
				muzzle_flash_mesh.visible = false
			if muzzle_flash_light:
				muzzle_flash_light.visible = false
	if _reload_timer > 0.0:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			ammo = MAG_SIZE
			if laser_mesh:
				laser_mesh.visible = is_aiming

	_step_fx(delta)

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

	var sprinting := Input.is_action_pressed("sprint") and (not is_aiming) and move_dir.length() > 0.1
	if sprinting and is_crouching:
		set_crouching(false)

	var target_speed := aim_speed if is_aiming else (crouch_speed if is_crouching else (run_speed if sprinting else walk_speed))
	var target_vel := move_dir * target_speed

	var rate := accel if move_dir.length() > 0.05 else decel
	velocity.x = move_toward(velocity.x, target_vel.x, rate * delta)
	velocity.z = move_toward(velocity.z, target_vel.z, rate * delta)
	velocity.y = 0.0
	move_and_slide()

	var look_vec := aim_world_point - global_position
	look_vec.y = 0.0
	if look_vec.length() < 0.05:
		look_vec = Vector3(0.0, 0.0, 1.0)
	var look_dir := look_vec.normalized()

	var body_dir := look_dir
	if (not is_aiming) and Vector2(velocity.x, velocity.z).length() > 0.35:
		body_dir = Vector3(velocity.x, 0.0, velocity.z).normalized()
	var target_yaw := atan2(body_dir.x, body_dir.z)
	model_root.rotation.y = lerp_angle(model_root.rotation.y, target_yaw, clampf(turn_speed * delta, 0.0, 1.0))

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	_update_animation(delta, horiz_speed, sprinting)
	_update_blend_shapes(delta)
	sync_equipment_rigs(delta, false)


func _update_animation(delta: float, horiz_speed: float, sprinting: bool) -> void:
	if not anim_player:
		return

	var reload_dip := sin(clampf(_reload_timer / RELOAD_DURATION, 0.0, 1.0) * PI) if _reload_timer > 0.0 else 0.0

	if is_crouching:
		if horiz_speed > 0.18:
			_play_native_anim(_crouch_walk_anim_name, 0.14)
			var spd := clampf(horiz_speed / maxf(crouch_speed, 0.1), 0.65, 1.25)
			anim_player.advance(delta * spd)
			_check_step_sfx(0.82, 0.94, -4.5)
			if is_aiming:
				_apply_upper_body_aim_overlay(_recoil_kick, reload_dip)
			current_anim_label = "Recarregando..." if _reload_timer > 0.0 else ("Mirando Agachada" if is_aiming else "Andando Agachada")
		else:
			_play_native_anim(_crouch_idle_anim_name, 0.14)
			anim_player.advance(delta)
			if is_aiming:
				_apply_upper_body_aim_overlay(_recoil_kick, reload_dip)
			current_anim_label = "Recarregando..." if _reload_timer > 0.0 else ("Disparando Agachada!" if _recoil_kick > 0.2 else ("Mira Agachada" if is_aiming else "Agachada (Furtiva)"))
		return

	if horiz_speed > 0.22:
		var target_anim := _run_anim_name if sprinting else _walk_anim_name
		_play_native_anim(target_anim, 0.15)
		var speed_scale := clampf(horiz_speed / (run_speed if sprinting else walk_speed), 0.65, 1.25)
		anim_player.advance(delta * speed_scale)
		_check_step_sfx(1.02 if sprinting else 0.94, 1.14 if sprinting else 1.06, 2.0 if sprinting else 0.0)
		if is_aiming:
			_apply_upper_body_aim_overlay(_recoil_kick, reload_dip)
		if _reload_timer > 0.0:
			current_anim_label = "Recarregando..."
		elif _recoil_kick > 0.2:
			current_anim_label = "Disparando!"
		else:
			current_anim_label = "Correndo (Feminino)" if sprinting else ("Mirando + Andando" if is_aiming else "Andando (Feminino)")
	else:
		if is_aiming:
			if _recoil_anim_timer > 0.0 and _shoot_recoil_anim_name != "":
				var restart_recoil := _recoil_just_fired
				_recoil_just_fired = false
				_play_native_anim(_shoot_recoil_anim_name, 0.02, restart_recoil)
				anim_player.advance(delta)
			else:
				_play_native_anim(_aim_idle_anim_name, 0.12)
				anim_player.advance(delta)
			if reload_dip > 0.01:
				_apply_upper_body_aim_overlay(0.0, reload_dip)
			current_anim_label = "Recarregando..." if _reload_timer > 0.0 else ("Disparando!" if _recoil_kick > 0.2 else "Mira Tática")
		else:
			_play_native_anim(_idle_anim_name, 0.16)
			anim_player.advance(delta)
			current_anim_label = "Parada (Feminina)"


func _check_step_sfx(p_min: float, p_max: float, vol_off: float) -> void:
	var alen := maxf(anim_player.current_animation_length, 0.1)
	var phase := (anim_player.current_animation_position / alen) * TAU
	var half := 0 if phase < PI else 1
	if half != _step_half_prev:
		_step_half_prev = half
		_play_sfx(_sfx_step, p_min, p_max, vol_off)


func get_diagnostics() -> Dictionary:
	return {
		"has_model": model_instance != null,
		"has_skeleton": skeleton != null,
		"bone_count": skeleton.get_bone_count() if skeleton else 0,
		"blend_shape_count": char_mesh.get_blend_shape_count() if char_mesh else 0,
		"has_grip_right_bs": _bs_grip_right >= 0,
		"has_grip_left_bs": _bs_grip_left >= 0,
		"has_anim_player": anim_player != null,
		"animations": Array(anim_player.get_animation_list()) if anim_player else [],
		"has_flashlight": flashlight_spot != null,
		"has_pistol": pistol_node != null,
		"has_muzzle_flash": muzzle_flash_light != null,
		"has_hand_flashlight": hand_flashlight_node != null,
		"bones_resolved": _hips_idx >= 0 and _l_arm_idx >= 0 and _r_arm_idx >= 0 and _r_hand_idx >= 0 and _l_hand_idx >= 0 and _l_upleg_idx >= 0 and _r_leg_idx >= 0,
		"idle_anim": _idle_anim_name,
		"walk_anim": _walk_anim_name,
		"run_anim": _run_anim_name,
		"crouch_idle_anim": _crouch_idle_anim_name,
		"crouch_walk_anim": _crouch_walk_anim_name,
		"aim_idle_anim": _aim_idle_anim_name,
		"shoot_recoil_anim": _shoot_recoil_anim_name,
	}
