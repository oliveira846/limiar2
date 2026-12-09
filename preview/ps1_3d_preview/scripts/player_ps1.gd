extends CharacterBody3D
class_name PlayerPS1

signal shot_fired(hit_pos: Vector3, kick: float, was_crit: bool)
signal bite_received(bites_taken: int, hp_left: int, is_fatal: bool)
signal player_died()
signal hp_changed(hp_now: int, max_hp: int)
signal weapon_changed(weapon_id: String, weapon_name: String)
signal grab_state_changed(is_grabbed_now: bool, progress: float)
signal grab_escaped()
signal noise_emitted(world_pos: Vector3, noise_radius_m: float, intensity: float, source_tag: String)

@export var walk_speed: float = 2.25
@export var run_speed: float = 4.35
@export var crouch_speed: float = 1.38
@export var aim_speed: float = 1.32
@export var accel: float = 15.0
@export var decel: float = 24.0
@export var turn_speed: float = 16.5
@export var turn_traction: float = 34.0
@export var aim_turn_speed: float = 7.2

const OVERRIDES_PATH: String = "res://assets/data/character_overrides.json"
const EDITABLE_BONES: Array = [
	{"key": "Spine2", "label": "Tronco (Peito)"},
	{"key": "Head", "label": "Cabeça"},
	{"key": "LeftShoulder", "label": "Ombro Esq."},
	{"key": "LeftArm", "label": "Braço Esq."},
	{"key": "LeftForeArm", "label": "Antebraço Esq."},
	{"key": "LeftHand", "label": "Mão Esq."},
	{"key": "RightShoulder", "label": "Ombro Dir."},
	{"key": "RightArm", "label": "Braço Dir."},
	{"key": "RightForeArm", "label": "Antebraço Dir."},
	{"key": "RightHand", "label": "Mão Dir."},
]

const MAG_SIZE: int = 12
const MAX_HP: int = 3
const FIRE_COOLDOWN: float = 0.28
const RELOAD_DURATION: float = 0.80
const BITE_STAGGER_DURATION: float = 0.78
const BITE_INVULN_DURATION: float = 1.65

# Mecanica de Barulho / Furtividade (dados centralizados — Regra #3)
const NOISE_CROUCH_M: float = 1.35
const NOISE_WALK_M: float = 4.20
const NOISE_RUN_M: float = 8.60
const NOISE_RELOAD_M: float = 2.40
const NOISE_CLICK_M: float = 1.40
const NOISE_KNIFE_M: float = 1.60
const KNIFE_RANGE_M: float = 1.52
const KNIFE_SLASH_DURATION: float = 0.40

# Cone de mira lento e tenso (Miriam e investigadora civil, nao atiradora de elite!)
const SPREAD_MAX_DEG: float = 26.0
const SPREAD_MIN_DEG: float = 2.6
const FOCUS_RATE_STAND: float = 0.28
const FOCUS_RATE_CROUCH: float = 0.42
const FOCUS_MAX_MOVING: float = 0.26
const FOCUS_CRIT_THRESHOLD: float = 0.90

# Catalogo centralizado das 3 armas 3D reais geradas no Meshy (Regra #3: dados separados da logica!)
const WEAPONS: Dictionary = {
	"glock": {
		"id": "glock",
		"name": "Glock 19",
		"caliber": "9mm",
		"ammo_prefix": "ammo_9mm",
		"glb": "res://assets/models/weapons/glock.glb",
		"mag_size": 12,
		"damage": 1,
		"crit_damage": 2,
		"pellets": 1,
		"fire_cooldown": 0.30,
		"reload_time": 0.85,
		"spread_max_deg": 26.0,
		"spread_min_deg": 2.6,
		"focus_stand": 0.28,
		"focus_crouch": 0.42,
		"shot_bloom": 0.68,
		"ragdoll_impulse": 1.05,
		"cam_shake": 0.08,
		"muzzle_local": Vector3(0.0, 0.066, 0.160),
		"model_offset": Vector3(0.0, 0.0, 0.0),
		"flash_scale": 1.0,
		"pitch_min": 0.94,
		"pitch_max": 1.06,
		"vol_off": 0.0,
		"noise_m": 14.0,
	},
	"rifle": {
		"id": "rifle",
		"name": "Rifle M4",
		"caliber": "5.56",
		"ammo_prefix": "ammo_rifle",
		"glb": "res://assets/models/weapons/rifle.glb",
		"mag_size": 20,
		"damage": 2,
		"crit_damage": 3,
		"pellets": 1,
		"fire_cooldown": 0.17,
		"reload_time": 1.15,
		"spread_max_deg": 24.0,
		"spread_min_deg": 2.0,
		"focus_stand": 0.25,
		"focus_crouch": 0.40,
		"shot_bloom": 0.48,
		"ragdoll_impulse": 1.48,
		"cam_shake": 0.10,
		"muzzle_local": Vector3(-0.005, 0.095, 0.550),
		"model_offset": Vector3(-0.005, -0.014, 0.010),
		"flash_scale": 1.25,
		"pitch_min": 0.78,
		"pitch_max": 0.88,
		"vol_off": 1.8,
		"noise_m": 17.5,
	},
	"shotgun": {
		"id": "shotgun",
		"name": "Escopeta 12ga",
		"caliber": "12ga",
		"ammo_prefix": "ammo_shotgun",
		"glb": "res://assets/models/weapons/shotgun.glb",
		"mag_size": 2,
		"damage": 1,
		"crit_damage": 2,
		"pellets": 5,
		"fire_cooldown": 0.48,
		"reload_time": 1.25,
		"spread_max_deg": 30.0,
		"spread_min_deg": 8.5,
		"focus_stand": 0.30,
		"focus_crouch": 0.44,
		"shot_bloom": 0.90,
		"ragdoll_impulse": 2.65,
		"cam_shake": 0.18,
		"muzzle_local": Vector3(0.0, 0.095, 0.650),
		"model_offset": Vector3(0.0, -0.006, 0.044),
		"flash_scale": 1.55,
		"pitch_min": 0.55,
		"pitch_max": 0.65,
		"vol_off": 3.5,
		"noise_m": 21.0,
	},
	"combat_knife": {
		"id": "combat_knife",
		"name": "Faca de Combate",
		"caliber": "Lâmina",
		"ammo_prefix": "",
		"glb": "res://assets/models/weapons/knife.glb",
		"mag_size": 0,
		"is_melee": true,
		"damage": 1,
		"crit_damage": 2,
		"pellets": 1,
		"fire_cooldown": 0.44,
		"reload_time": 0.0,
		"spread_max_deg": 18.0,
		"spread_min_deg": 10.0,
		"focus_stand": 0.60,
		"focus_crouch": 0.80,
		"shot_bloom": 0.0,
		"ragdoll_impulse": 1.35,
		"cam_shake": 0.07,
		"muzzle_local": Vector3(0.0, 0.0, 0.237),
		"model_offset": Vector3(0.0, -0.008, 0.005),
		"flash_scale": 0.0,
		"pitch_min": 0.94,
		"pitch_max": 1.12,
		"vol_off": -2.0,
		"noise_m": 1.60,
	},
}

var current_weapon_id: String = "glock"
var weapon_mag_ammo: Dictionary = {"glock": 12, "rifle": 20, "shotgun": 2, "combat_knife": 0}
var _weapon_meshes: Dictionary = {}

# Loadout corporal realista RPG (Costas = Arma Grande, Cinto = Arma Curta + Lanterna + Bainha Faca) com coldres 3D reais!
var back_weapon_id: String = "shotgun"
var belt_pistol_id: String = "glock"
var belt_knife_id: String = "combat_knife"
var belt_flashlight_equipped: bool = true
var back_holster_node: Node3D
var _back_weapon_meshes: Dictionary = {}
var belt_pistol_node: Node3D
var belt_flashlight_node: Node3D
var belt_knife_node: Node3D
var _knife_slash_timer: float = 0.0
var _knife_slash_combo: int = 0
var _knife_slash_just_started: bool = false
var _quick_knife_active: bool = false
var last_shot_blocked_by_cover: bool = false
var last_knife_hit_enemy: bool = false

var flashlight_on: bool = true
var is_aiming: bool = false
var is_crouching: bool = false
var is_dead: bool = false
var is_grabbed: bool = false
var grab_progress: float = 0.0
var _grab_attacker: Node3D = null
var _shove_timer: float = 0.0
var _cone_smooth_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
var current_noise_level: float = 0.0
var last_noise_radius_m: float = 0.0
var ammo: int = MAG_SIZE
var hp: int = MAX_HP
var bites_taken: int = 0
var aim_focus: float = 0.0
var last_shot_offset_deg: float = 0.0
var last_shot_was_crit: bool = false
var current_anim_label: String = "Parada (Feminina)"
var aim_world_point: Vector3 = Vector3(1.2, 1.0, 1.0)
var spawn_pos: Vector3 = Vector3(-0.9, 0.0, -0.3)

# Callback opcional da Maleta RE4: recebe (ammo_prefix: String, needed: int) -> retorna balas consumidas!
var reserve_ammo_provider: Callable = Callable()

# Estilo Project Zomboid: mantem ultima direcao escolhida fora de mira + passos de giro mirando!
var _facing_yaw: float = 0.0
var _prev_aim_yaw: float = 0.0
var _turn_yaw_vel: float = 0.0
var _turn_in_place_dir: int = 0
var _turn_in_place_hold: float = 0.0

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
var aim_cone_rig: Node3D
var aim_cone_fill_mesh: MeshInstance3D
var aim_cone_edge_mesh: MeshInstance3D
var _cone_fill_imm: ImmediateMesh
var _cone_edge_imm: ImmediateMesh
var _cone_fill_mat: StandardMaterial3D
var _cone_edge_mat: StandardMaterial3D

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
var _sfx_bite: AudioStreamPlayer
var _sfx_hurt: AudioStreamPlayer
var _sfx_knife_slash: AudioStreamPlayer
var _sfx_knife_hit: AudioStreamPlayer

# BlendShapes estilizados PS1 reconstruidos no Blender 5.3 (Basis -> GripRight / GripLeft lanterna / GripForend arma longa)
var _bs_grip_right: int = -1
var _bs_grip_left: int = -1
var _bs_grip_forend: int = -1
var _grip_r_val: float = 0.0
var _grip_l_val: float = 1.0
var _grip_f_val: float = 0.0

# 33 animacoes nativas gravadas no Blender 5.3 (27 mocap Mixamo autocontidas + 3 combate alinhados + 3 agarrao/mordida)
var _idle_anim_name: String = ""
var _walk_anim_name: String = ""
var _run_anim_name: String = ""
var _crouch_idle_anim_name: String = ""
var _crouch_walk_anim_name: String = ""
var _crouch_pistol_aim_anim_name: String = ""
var _crouch_pistol_walk_anim_name: String = ""
var _crouch_turn_left_anim_name: String = ""
var _crouch_turn_right_anim_name: String = ""
var _crouch_longgun_idle_anim_name: String = ""
var _crouch_longgun_walk_anim_name: String = ""
var _crouch_longgun_aim_anim_name: String = ""
var _crouch_longgun_aim_walk_anim_name: String = ""
var _crouch_longgun_turn_left_anim_name: String = ""
var _crouch_longgun_turn_right_anim_name: String = ""
var _crouch_knife_idle_anim_name: String = ""
var _crouch_knife_slash_anim_name: String = ""
var _aim_idle_anim_name: String = ""
var _knife_idle_anim_name: String = ""
var _knife_slash1_anim_name: String = ""
var _knife_slash2_anim_name: String = ""
var _pistol_walk_anim_name: String = ""
var _aim_turn_left_anim_name: String = ""
var _aim_turn_right_anim_name: String = ""
var _shoot_recoil_anim_name: String = ""
var _reload_anim_name: String = ""
var _hit_bite_anim_name: String = ""
var _death_fall_anim_name: String = ""
var _longgun_idle_anim_name: String = ""
var _longgun_walk_anim_name: String = ""
var _longgun_run_anim_name: String = ""
var _longgun_aim_anim_name: String = ""
var _longgun_aim_walk_anim_name: String = ""
var _longgun_turn_left_anim_name: String = ""
var _longgun_turn_right_anim_name: String = ""
var _longgun_recoil_anim_name: String = ""
var _grab_struggle_anim_name: String = ""
var _shove_push_anim_name: String = ""
var _active_anim: String = ""
var _recoil_anim_timer: float = 0.0
var _recoil_just_fired: bool = false
var _death_anim_time: float = 0.0
var _pending_reload_bullets: int = 0

# Indices dos ossos Mixamo resolvidos (compativel com ':' e '_')
var _hips_idx: int = -1
var _head_idx: int = -1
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
var _editable_bone_indices: Dictionary = {}
var _equip_base_transforms: Dictionary = {}
var _character_overrides: Dictionary = {}

# Suavizacao continua por osso (zero cortes bruscos / gatilhos roboticos!)
var _prev_bone_quats: Array[Quaternion] = []
var _prev_hips_pos: Vector3 = Vector3.ZERO
var _pose_smoother_ready: bool = false
var _aim_blend: float = 0.0

var _step_half_prev: int = 0
var _fire_timer: float = 0.0
var _recoil_kick: float = 0.0
var _muzzle_flash_timer: float = 0.0
var _reload_timer: float = 0.0
var _bite_stagger_timer: float = 0.0
var _bite_invuln_timer: float = 0.0

var _fx_items: Array[Dictionary] = []


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	spawn_pos = position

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
	_facing_yaw = model_root.rotation.y
	_prev_aim_yaw = _facing_yaw

	var glb_res: PackedScene = load("res://assets/models/protagonist.glb")
	if glb_res:
		model_instance = glb_res.instantiate()
		model_instance.name = "ProtagonistGLB"
		model_root.add_child(model_instance)
		_configure_ps1_materials(model_instance)
		_setup_animations_and_skeleton(model_instance)
		_attach_hand_equipment()
		_cache_equipment_base_transforms()
		load_character_overrides(true)

	_setup_lights_and_aim_cone()
	_setup_audio()


func _exit_tree() -> void:
	for p in [_sfx_shot, _sfx_step, _sfx_click, _sfx_reload, _sfx_bite, _sfx_hurt, _sfx_knife_slash, _sfx_knife_hit]:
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
		_bs_grip_forend = char_mesh.find_blend_shape_by_name("GripForend")
		if _bs_grip_right >= 0:
			char_mesh.set_blend_shape_value(_bs_grip_right, 0.0)
		if _bs_grip_left >= 0:
			char_mesh.set_blend_shape_value(_bs_grip_left, 1.0)
		if _bs_grip_forend >= 0:
			char_mesh.set_blend_shape_value(_bs_grip_forend, 0.0)

	if skeleton:
		_hips_idx = _find_mixamo_bone("Hips")
		_head_idx = _find_mixamo_bone("Head")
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
		_editable_bone_indices.clear()
		for eb in EDITABLE_BONES:
			var k: String = String(eb["key"])
			_editable_bone_indices[k] = _find_mixamo_bone(k)

	if anim_player:
		anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var anims := anim_player.get_animation_list()
		for aname in anims:
			var sname := String(aname)
			var low := sname.to_lower()
			var anim := anim_player.get_animation(aname)
			if anim:
				if "recoil" in low or "shoot" in low or "reload" in low or "bite" in low or "death" in low or "shove" in low or "slash" in low:
					anim.loop_mode = Animation.LOOP_NONE
				else:
					anim.loop_mode = Animation.LOOP_LINEAR
			if "crouch_knife_slash" in low:
				_crouch_knife_slash_anim_name = sname
			elif "crouch_knife_idle" in low:
				_crouch_knife_idle_anim_name = sname
			elif "knife_slash_1" in low:
				_knife_slash1_anim_name = sname
			elif "knife_slash_2" in low:
				_knife_slash2_anim_name = sname
			elif "knife_idle" in low:
				_knife_idle_anim_name = sname
			elif "crouch_longgun_aim_walk" in low:
				_crouch_longgun_aim_walk_anim_name = sname
			elif "crouch_longgun_aim" in low:
				_crouch_longgun_aim_anim_name = sname
			elif "crouch_longgun_turn_left" in low:
				_crouch_longgun_turn_left_anim_name = sname
			elif "crouch_longgun_turn_right" in low:
				_crouch_longgun_turn_right_anim_name = sname
			elif "crouch_longgun_idle" in low:
				_crouch_longgun_idle_anim_name = sname
			elif "crouch_longgun_walk" in low:
				_crouch_longgun_walk_anim_name = sname
			elif "crouch_pistol_aim" in low:
				_crouch_pistol_aim_anim_name = sname
			elif "crouch_pistol_walk" in low:
				_crouch_pistol_walk_anim_name = sname
			elif "crouch_turn_left" in low:
				_crouch_turn_left_anim_name = sname
			elif "crouch_turn_right" in low:
				_crouch_turn_right_anim_name = sname
			elif "longgun_aim_walk" in low:
				_longgun_aim_walk_anim_name = sname
			elif "longgun_turn_left" in low:
				_longgun_turn_left_anim_name = sname
			elif "longgun_turn_right" in low:
				_longgun_turn_right_anim_name = sname
			elif "longgun_idle" in low:
				_longgun_idle_anim_name = sname
			elif "longgun_aim" in low:
				_longgun_aim_anim_name = sname
			elif "longgun_walk" in low:
				_longgun_walk_anim_name = sname
			elif "longgun_run" in low:
				_longgun_run_anim_name = sname
			elif "longgun_recoil" in low:
				_longgun_recoil_anim_name = sname
			elif "pistol_walk" in low:
				_pistol_walk_anim_name = sname
			elif "grab_struggle" in low or "struggle" in low:
				_grab_struggle_anim_name = sname
			elif "shove_push" in low or "shove" in low:
				_shove_push_anim_name = sname
			elif "crouch_walk" in low:
				_crouch_walk_anim_name = sname
			elif "crouch_idle" in low or ("crouch" in low and _crouch_idle_anim_name == ""):
				_crouch_idle_anim_name = sname
			elif "aim_turn_left" in low or "turn_left" in low:
				_aim_turn_left_anim_name = sname
			elif "aim_turn_right" in low or "turn_right" in low:
				_aim_turn_right_anim_name = sname
			elif "aim" in low:
				_aim_idle_anim_name = sname
			elif "recoil" in low or "shoot" in low:
				_shoot_recoil_anim_name = sname
			elif "reload" in low:
				_reload_anim_name = sname
			elif "bite" in low or "hit" in low:
				_hit_bite_anim_name = sname
			elif "death" in low or "fall" in low:
				_death_fall_anim_name = sname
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

		_play_native_anim(_idle_anim_name, 0.0, true)
		_snapshot_pose_smoother()


func _snapshot_pose_smoother() -> void:
	if not skeleton:
		return
	var bc := skeleton.get_bone_count()
	_prev_bone_quats.resize(bc)
	for i in range(bc):
		_prev_bone_quats[i] = skeleton.get_bone_pose_rotation(i)
	if _hips_idx >= 0:
		_prev_hips_pos = skeleton.get_bone_pose_position(_hips_idx)
	_pose_smoother_ready = true


func _smooth_skeleton_pose(delta: float, smooth_speed: float = 12.0) -> void:
	if not skeleton:
		return
	if not _pose_smoother_ready or _prev_bone_quats.size() != skeleton.get_bone_count():
		_snapshot_pose_smoother()
		return
	var alpha := 1.0 - exp(-smooth_speed * maxf(delta, 0.001))
	for i in range(skeleton.get_bone_count()):
		var target_q := skeleton.get_bone_pose_rotation(i)
		var prev_q := _prev_bone_quats[i]
		if prev_q.dot(target_q) < 0.0:
			prev_q = -prev_q
		var blended := prev_q.slerp(target_q, alpha).normalized()
		skeleton.set_bone_pose_rotation(i, blended)
		_prev_bone_quats[i] = blended
	if _hips_idx >= 0:
		var target_p := skeleton.get_bone_pose_position(_hips_idx)
		var blended_p := _prev_hips_pos.lerp(target_p, alpha)
		skeleton.set_bone_pose_position(_hips_idx, blended_p)
		_prev_hips_pos = blended_p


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
		fl_body_mat.roughness = 0.52
		fl_body_mat.metallic = 0.40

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

		# Instancia os 4 modelos 3D REAIS do Meshy (Glock 19, Rifle M4, Escopeta Cano Duplo, Faca de Combate) com filtro PS1 NEAREST!
		_weapon_meshes.clear()
		for wid in ["glock", "rifle", "shotgun", "combat_knife"]:
			var winfo: Dictionary = WEAPONS[wid]
			var glb_path: String = String(winfo["glb"])
			if ResourceLoader.exists(glb_path):
				var wscene: PackedScene = load(glb_path)
				if wscene:
					var winst := wscene.instantiate() as Node3D
					if winst:
						winst.name = "Meshy_" + String(wid).capitalize()
						winst.position = winfo["model_offset"] as Vector3
						winst.visible = (wid == current_weapon_id)
						_configure_weapon_ps1_materials(winst)
						pistol_node.add_child(winst)
						_weapon_meshes[wid] = winst

		# Fallback de seguranca caso algum GLB falte
		if _weapon_meshes.is_empty():
			var fallback_gun := MeshInstance3D.new()
			var fb_box := BoxMesh.new()
			fb_box.size = Vector3(0.028, 0.045, 0.19)
			fallback_gun.mesh = fb_box
			fallback_gun.material_override = body_mat
			fallback_gun.position = Vector3(0.0, 0.04, 0.06)
			pistol_node.add_child(fallback_gun)

		pistol_muzzle = Marker3D.new()
		pistol_muzzle.name = "PistolMuzzle"
		pistol_muzzle.position = Vector3(0.0, 0.066, 0.160)
		pistol_node.add_child(pistol_muzzle)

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
		muzzle_flash_mesh.position = Vector3(0.0, 0.066, 0.240)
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
		muzzle_flash_light.position = Vector3(0.0, 0.066, 0.250)
		muzzle_flash_light.light_color = Color(1.0, 0.76, 0.34)
		muzzle_flash_light.light_energy = 5.4
		muzzle_flash_light.omni_range = 7.8
		muzzle_flash_light.omni_attenuation = 1.4
		muzzle_flash_light.visible = false
		pistol_node.add_child(muzzle_flash_light)
		_attach_body_holsters(inv_s)
		_apply_active_weapon_rig()


func _attach_body_holsters(inv_s: float) -> void:
	if not skeleton:
		return
	var leather_mat := StandardMaterial3D.new()
	leather_mat.albedo_color = Color(0.11, 0.09, 0.08)
	leather_mat.roughness = 0.85
	leather_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT

	# 1. COSTAS (mixamorig_Spine2): Rifle M4 ou Escopeta Cano Duplo presos na diagonal nas costas (estilo The Last of Us!)
	if _spine2_idx >= 0:
		var back_att := BoneAttachment3D.new()
		back_att.name = "BackHolsterAttachment"
		back_att.bone_name = skeleton.get_bone_name(_spine2_idx)
		skeleton.add_child(back_att)

		back_holster_node = Node3D.new()
		back_holster_node.name = "BackHolsterMount"
		# +Z frente, -Z costas, +Y cima, -X direita -> arma encostada fora da camisa nas costas em diagonal limpa!
		var b_fwd := Vector3(-0.56, 0.83, 0.0).normalized()
		var b_side := Vector3(0.0, 0.0, -1.0)
		var b_up := b_fwd.cross(b_side).normalized()
		var b_basis := Basis(b_side, b_up, b_fwd).orthonormalized()
		back_holster_node.position = Vector3(-0.01, -0.02, -0.155) * inv_s
		back_holster_node.basis = b_basis.scaled(Vector3.ONE * inv_s)
		back_att.add_child(back_holster_node)

		# Bandoleira / alca discreta prendendo a arma nas costas
		var strap := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(0.036, 0.020, 0.44)
		strap.mesh = sbox
		strap.material_override = leather_mat
		strap.position = Vector3(0.0, 0.03, 0.08)
		back_holster_node.add_child(strap)

		_back_weapon_meshes.clear()
		for wid in ["rifle", "shotgun"]:
			var winfo: Dictionary = WEAPONS[wid]
			var glb_path: String = String(winfo["glb"])
			if ResourceLoader.exists(glb_path):
				var wscene: PackedScene = load(glb_path)
				if wscene:
					var winst := wscene.instantiate() as Node3D
					if winst:
						winst.name = "Back_" + String(wid).capitalize()
						winst.position = Vector3(0.0, -0.035, -0.265)
						_configure_weapon_ps1_materials(winst)
						back_holster_node.add_child(winst)
						_back_weapon_meshes[wid] = winst

	# 2. CINTO DIREITO (mixamorig_Hips): Coldre de couro + Pistola Glock 19 quando coldreada!
	if _hips_idx >= 0:
		var hips_att := BoneAttachment3D.new()
		hips_att.name = "BeltHolsterAttachment"
		hips_att.bone_name = skeleton.get_bone_name(_hips_idx)
		skeleton.add_child(hips_att)

		belt_pistol_node = Node3D.new()
		belt_pistol_node.name = "BeltPistolMount"
		var p_fwd := Vector3(0.05, -0.97, 0.24).normalized()
		var p_side := Vector3(-1.0, 0.0, 0.0)
		var p_up := p_fwd.cross(p_side).normalized()
		var bp_basis := Basis(p_side, p_up, p_fwd).orthonormalized()
		belt_pistol_node.position = Vector3(-0.145, -0.048, 0.012) * inv_s
		belt_pistol_node.basis = bp_basis.scaled(Vector3.ONE * inv_s)
		hips_att.add_child(belt_pistol_node)

		var holster_box := MeshInstance3D.new()
		var hbm := BoxMesh.new()
		hbm.size = Vector3(0.044, 0.068, 0.130)
		holster_box.mesh = hbm
		holster_box.material_override = leather_mat
		holster_box.position = Vector3(0.0, 0.048, 0.062)
		belt_pistol_node.add_child(holster_box)

		var glock_path: String = String(WEAPONS["glock"]["glb"])
		if ResourceLoader.exists(glock_path):
			var gscene: PackedScene = load(glock_path)
			if gscene:
				var ginst := gscene.instantiate() as Node3D
				if ginst:
					ginst.name = "Belt_Glock"
					_configure_weapon_ps1_materials(ginst)
					belt_pistol_node.add_child(ginst)

		# 3. CINTO ESQUERDO (mixamorig_Hips): Clipe de cinto + Lanterna Tatica quando usa arma longa!
		belt_flashlight_node = Node3D.new()
		belt_flashlight_node.name = "BeltFlashlightMount"
		belt_flashlight_node.position = Vector3(0.142, -0.035, 0.026) * inv_s
		belt_flashlight_node.basis = Basis(Quaternion(Vector3.RIGHT, deg_to_rad(86.0))).scaled(Vector3.ONE * inv_s)
		hips_att.add_child(belt_flashlight_node)

		var fl_mat := StandardMaterial3D.new()
		fl_mat.albedo_color = Color(0.16, 0.19, 0.24)
		fl_mat.metallic = 0.45
		fl_mat.roughness = 0.55
		var clip := MeshInstance3D.new()
		var cbm := BoxMesh.new()
		cbm.size = Vector3(0.036, 0.046, 0.042)
		clip.mesh = cbm
		clip.material_override = leather_mat
		belt_flashlight_node.add_child(clip)

		var b_tube := MeshInstance3D.new()
		var bcm := CylinderMesh.new()
		bcm.top_radius = 0.017
		bcm.bottom_radius = 0.015
		bcm.height = 0.16
		bcm.radial_segments = 10
		b_tube.mesh = bcm
		b_tube.material_override = fl_mat
		b_tube.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		b_tube.position = Vector3(0.0, 0.0, 0.02)
		belt_flashlight_node.add_child(b_tube)

		# 4. BAINHA DA FACA (mixamorig_Hips — rente ao cinto lombar, acompanhando a curva da cintura sem folga nem sobra!)
		belt_knife_node = Node3D.new()
		belt_knife_node.name = "BeltKnifeMount"
		var k_fwd := Vector3(0.985, -0.10, 0.11).normalized()
		var k_side := Vector3(0.0, 0.0, -1.0)
		var k_up := k_fwd.cross(k_side).normalized()
		var bk_basis := Basis(k_side, k_up, k_fwd).orthonormalized()
		belt_knife_node.position = Vector3(-0.084, 0.044, -0.104) * inv_s
		belt_knife_node.basis = bk_basis.scaled(Vector3.ONE * (inv_s * 0.88))
		hips_att.add_child(belt_knife_node)

		var sheath := MeshInstance3D.new()
		var sh_box := BoxMesh.new()
		sh_box.size = Vector3(0.024, 0.042, 0.165)
		sheath.mesh = sh_box
		sheath.material_override = leather_mat
		sheath.position = Vector3(0.0, -0.004, 0.145)
		belt_knife_node.add_child(sheath)

		var knife_path: String = String(WEAPONS["combat_knife"]["glb"])
		if ResourceLoader.exists(knife_path):
			var kscene: PackedScene = load(knife_path)
			if kscene:
				var kinst := kscene.instantiate() as Node3D
				if kinst:
					kinst.name = "Belt_CombatKnife"
					_configure_weapon_ps1_materials(kinst)
					belt_knife_node.add_child(kinst)


func _configure_weapon_ps1_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(s)
				if mat is StandardMaterial3D:
					var dup := mat.duplicate() as StandardMaterial3D
					dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					dup.roughness = clampf(dup.roughness, 0.45, 0.92)
					dup.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
					mi.set_surface_override_material(s, dup)
	for child in node.get_children():
		_configure_weapon_ps1_materials(child)


func get_current_weapon_data() -> Dictionary:
	if current_weapon_id == "":
		return {}
	return WEAPONS.get(current_weapon_id, {}) as Dictionary


func get_current_mag_size() -> int:
	if current_weapon_id == "":
		return 0
	return int(get_current_weapon_data().get("mag_size", MAG_SIZE))


func is_using_long_gun() -> bool:
	return (not _quick_knife_active) and (current_weapon_id == "rifle" or current_weapon_id == "shotgun")


func is_using_knife() -> bool:
	return current_weapon_id == "combat_knife"


func has_weapon_on_body(weapon_id: String) -> bool:
	if weapon_id == "":
		return false
	return weapon_id == back_weapon_id or weapon_id == belt_pistol_id or weapon_id == belt_knife_id


func set_body_loadout(back_wid: String, belt_pistol: String, has_fl: bool, belt_knife: String = "combat_knife") -> void:
	back_weapon_id = back_wid
	belt_pistol_id = belt_pistol
	belt_knife_id = belt_knife
	belt_flashlight_equipped = has_fl
	if flashlight_spot:
		flashlight_spot.visible = flashlight_on and belt_flashlight_equipped
	# Se a arma ativa foi removida do corpo para o Bau, troca automaticamente para outra disponivel no corpo (ou desarmada)!
	if current_weapon_id != "" and not has_weapon_on_body(current_weapon_id):
		if belt_pistol_id != "":
			equip_weapon(belt_pistol_id, false)
		elif back_weapon_id != "":
			equip_weapon(back_weapon_id, false)
		elif belt_knife_id != "":
			equip_weapon(belt_knife_id, false)
		else:
			current_weapon_id = ""
			ammo = 0
			set_aiming(false)
			_apply_active_weapon_rig()
			weapon_changed.emit("", "Desarmada")
			return
	elif current_weapon_id == "":
		if belt_pistol_id != "":
			equip_weapon(belt_pistol_id, false)
			return
		elif back_weapon_id != "":
			equip_weapon(back_weapon_id, false)
			return
		elif belt_knife_id != "":
			equip_weapon(belt_knife_id, false)
			return
	_apply_active_weapon_rig()


func _update_body_holster_visibility() -> void:
	var alive_free := (not is_dead) and (not is_grabbed)
	var hand_wid := "combat_knife" if _quick_knife_active else current_weapon_id
	if back_holster_node:
		var show_back := (back_weapon_id != "") and (hand_wid != "rifle" and hand_wid != "shotgun")
		back_holster_node.visible = show_back
		for wid in _back_weapon_meshes.keys():
			var wn: Node3D = _back_weapon_meshes[wid]
			if is_instance_valid(wn):
				wn.visible = show_back and (String(wid) == back_weapon_id)
	if belt_pistol_node:
		# Pistola no coldre do cinto sempre que estiver equipada no cinto e NAO estiver na mao direita!
		belt_pistol_node.visible = (belt_pistol_id == "glock") and (hand_wid != "glock" or not alive_free)
	if belt_flashlight_node:
		# Lanterna no clipe do cinto quando equipada no cinto e Miriam estiver usando arma longa com as 2 maos!
		belt_flashlight_node.visible = belt_flashlight_equipped and ((hand_wid == "rifle" or hand_wid == "shotgun") or not alive_free)
	if belt_knife_node:
		# Faca na bainha traseira sempre que equipada na bainha e NAO estiver empunhada/cortando!
		belt_knife_node.visible = (belt_knife_id == "combat_knife") and (hand_wid != "combat_knife" or not alive_free)


func cancel_transient_actions() -> void:
	_quick_knife_active = false
	_knife_slash_timer = 0.0
	_knife_slash_just_started = false
	_reload_timer = 0.0
	_pending_reload_bullets = 0
	_recoil_anim_timer = 0.0
	_recoil_just_fired = false
	_apply_active_weapon_rig()


func _apply_active_weapon_rig() -> void:
	var hand_wid := "combat_knife" if _quick_knife_active else current_weapon_id
	var wdata: Dictionary = WEAPONS.get(hand_wid, {}) as Dictionary
	for wid in _weapon_meshes.keys():
		var wn: Node3D = _weapon_meshes[wid]
		if is_instance_valid(wn):
			wn.visible = (String(wid) == hand_wid)
	var mpos: Vector3 = wdata.get("muzzle_local", Vector3(0.0, 0.066, 0.160))
	if pistol_muzzle:
		pistol_muzzle.position = mpos
	if muzzle_flash_mesh:
		muzzle_flash_mesh.position = mpos + Vector3(0.0, 0.0, 0.08)
	if muzzle_flash_light:
		muzzle_flash_light.position = mpos + Vector3(0.0, 0.0, 0.10)
	if hand_flashlight_node:
		# Com Rifle/Escopeta, morta, agarrada, empurrando ou sem lanterna no cinto, a mao esquerda fica limpa!
		hand_flashlight_node.visible = belt_flashlight_equipped and (not is_using_long_gun()) and (not is_dead) and (not is_grabbed) and (_shove_timer <= 0.0)
	if pistol_node:
		# Pistola, Rifle, Escopeta e Faca ficam SEMPRE visiveis na mao direita enquanto empunhadas!
		pistol_node.visible = (hand_wid != "") and (not is_dead) and (not is_grabbed) and (_shove_timer <= 0.0)
	if flashlight_spot:
		flashlight_spot.visible = flashlight_on and belt_flashlight_equipped and (not is_dead)
	_update_body_holster_visibility()


func equip_weapon(weapon_id: String, play_sound: bool = true, allow_unequipped_override: bool = false) -> bool:
	if not WEAPONS.has(weapon_id):
		return false
	if (not allow_unequipped_override) and (not has_weapon_on_body(weapon_id)):
		return false
	_quick_knife_active = false
	_knife_slash_timer = 0.0
	_knife_slash_just_started = false
	if current_weapon_id == weapon_id and _weapon_meshes.has(weapon_id):
		_apply_active_weapon_rig()
		return true
	if current_weapon_id != "":
		weapon_mag_ammo[current_weapon_id] = ammo
	current_weapon_id = weapon_id
	ammo = int(weapon_mag_ammo.get(weapon_id, get_current_mag_size()))
	_reload_timer = 0.0
	_pending_reload_bullets = 0
	_fire_timer = 0.0
	aim_focus = minf(aim_focus, 0.20)
	_apply_active_weapon_rig()
	if play_sound:
		_play_sfx(_sfx_reload, 1.08, 1.18, -2.5)
	weapon_changed.emit(current_weapon_id, String(get_current_weapon_data().get("name", current_weapon_id)))
	return true


func _setup_lights_and_aim_cone() -> void:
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

	# CONE DE MIRA 3D FIXO, DISCRETO E ESTILIZADO (Preview 2: gradiente suave + arco pontilhado + linha central carmesim!)
	aim_cone_rig = Node3D.new()
	aim_cone_rig.name = "AimConeRig"
	aim_cone_rig.visible = false
	add_child(aim_cone_rig)

	_cone_fill_imm = ImmediateMesh.new()
	_cone_fill_mat = StandardMaterial3D.new()
	_cone_fill_mat.vertex_color_use_as_albedo = true
	_cone_fill_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	_cone_fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cone_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cone_fill_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cone_fill_mat.no_depth_test = false
	aim_cone_fill_mesh = MeshInstance3D.new()
	aim_cone_fill_mesh.name = "AimConeFill"
	aim_cone_fill_mesh.mesh = _cone_fill_imm
	aim_cone_fill_mesh.material_override = _cone_fill_mat
	aim_cone_fill_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aim_cone_rig.add_child(aim_cone_fill_mesh)

	_cone_edge_imm = ImmediateMesh.new()
	_cone_edge_mat = StandardMaterial3D.new()
	_cone_edge_mat.vertex_color_use_as_albedo = true
	_cone_edge_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	_cone_edge_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cone_edge_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cone_edge_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	aim_cone_edge_mesh = MeshInstance3D.new()
	aim_cone_edge_mesh.name = "AimConeEdges"
	aim_cone_edge_mesh.mesh = _cone_edge_imm
	aim_cone_edge_mesh.material_override = _cone_edge_mat
	aim_cone_edge_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aim_cone_rig.add_child(aim_cone_edge_mesh)

	personal_spill = OmniLight3D.new()
	personal_spill.name = "PersonalSpill"
	personal_spill.position = Vector3(-0.20, 1.56, 0.56)
	personal_spill.light_color = Color(1.0, 0.86, 0.66)
	personal_spill.light_energy = 0.72
	personal_spill.omni_range = 3.2
	personal_spill.omni_attenuation = 1.5
	model_root.add_child(personal_spill)


func _rebuild_aim_cone_geometry(half_angle_deg: float, cone_len: float) -> void:
	if not _cone_fill_imm or not _cone_edge_imm:
		return
	var half_rad := deg_to_rad(clampf(half_angle_deg, 1.5, 34.0))
	var segs := 16

	# Paleta discreta e estilizada (Preview 2): fumaca-areia calma -> ambar sutil -> carmesim preciso!
	var c_open := Color(0.84, 0.82, 0.75)
	var c_mid := Color(0.92, 0.72, 0.52)
	var c_crit := Color(0.92, 0.22, 0.28)
	var col: Color
	if aim_focus < 0.65:
		col = c_open.lerp(c_mid, clampf(aim_focus / 0.65, 0.0, 1.0))
	else:
		col = c_mid.lerp(c_crit, clampf((aim_focus - 0.65) / 0.28, 0.0, 1.0))

	var fill_near_a := lerpf(0.14, 0.22, aim_focus)
	var fill_far_a := lerpf(0.03, 0.065, aim_focus)
	var edge_near_a := lerpf(0.56, 0.84, aim_focus)
	var edge_far_a := lerpf(0.34, 0.58, aim_focus)

	var col_fill_near := Color(col.r, col.g, col.b, fill_near_a)
	var col_fill_far := Color(col.r, col.g, col.b, fill_far_a)
	var col_edge_near := Color(col.r, col.g, col.b, edge_near_a)
	var col_edge_far := Color(col.r, col.g, col.b, edge_far_a)

	# 0. Recorta o cone de mira em tempo real contra caixas, barris, pilares e paredes na altura do disparo!
	var near_r := 0.52
	var ray_lens: Array[float] = []
	var ray_nears: Array[float] = []
	ray_lens.resize(segs + 1)
	ray_nears.resize(segs + 1)
	var space_state := get_world_3d().direct_space_state if get_world_3d() else null
	var chest_orig := global_position + Vector3(0.0, 0.78 if is_crouching else 1.02, 0.0)
	var cone_basis := aim_cone_rig.global_basis if (aim_cone_rig and aim_cone_rig.is_inside_tree()) else Basis.IDENTITY
	for i in range(segs + 1):
		var ang := lerpf(-half_rad, half_rad, float(i) / float(segs))
		var local_d := Vector3(sin(ang), 0.0, -cos(ang))
		var max_d := cone_len
		if space_state:
			var wd := (cone_basis * local_d)
			wd.y = 0.0
			if wd.length() > 0.05:
				wd = wd.normalized()
				var cq := PhysicsRayQueryParameters3D.create(chest_orig, chest_orig + wd * cone_len, 1)
				cq.exclude = [get_rid()]
				cq.hit_from_inside = true
				var cres := space_state.intersect_ray(cq)
				if cres and cres.has("position"):
					var hp: Vector3 = cres["position"]
					var hd := Vector2(hp.x - chest_orig.x, hp.z - chest_orig.z).length()
					max_d = clampf(hd, 0.24, cone_len)
		var nr_i := minf(near_r, maxf(0.18, max_d - 0.05))
		ray_nears[i] = nr_i
		ray_lens[i] = maxf(nr_i + 0.04, max_d)

	# 1. Leque truncado translucido (recortado contra obstaculos solidos — nunca atravessa caixotes!)
	_cone_fill_imm.clear_surfaces()
	_cone_fill_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var a0 := lerpf(-half_rad, half_rad, float(i) / float(segs))
		var a1 := lerpf(-half_rad, half_rad, float(i + 1) / float(segs))
		var d0 := Vector3(sin(a0), 0.0, -cos(a0))
		var d1 := Vector3(sin(a1), 0.0, -cos(a1))
		var n0 := d0 * ray_nears[i]
		var n1 := d1 * ray_nears[i + 1]
		var f0 := d0 * ray_lens[i]
		var f1 := d1 * ray_lens[i + 1]
		_cone_fill_imm.surface_set_color(col_fill_near)
		_cone_fill_imm.surface_add_vertex(n0)
		_cone_fill_imm.surface_set_color(col_fill_far)
		_cone_fill_imm.surface_add_vertex(f0)
		_cone_fill_imm.surface_set_color(col_fill_far)
		_cone_fill_imm.surface_add_vertex(f1)
		_cone_fill_imm.surface_set_color(col_fill_near)
		_cone_fill_imm.surface_add_vertex(n0)
		_cone_fill_imm.surface_set_color(col_fill_far)
		_cone_fill_imm.surface_add_vertex(f1)
		_cone_fill_imm.surface_set_color(col_fill_near)
		_cone_fill_imm.surface_add_vertex(n1)
	_cone_fill_imm.surface_end()

	# 2. Bordas laterais nitidas + arco base + curva frontal recortada + arco pontilhado + linha central!
	_cone_edge_imm.clear_surfaces()
	_cone_edge_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.017 if aim_focus >= FOCUS_CRIT_THRESHOLD else 0.0145
	for side_pair in [[-half_rad, 0], [half_rad, segs]]:
		var side_ang: float = float(side_pair[0])
		var sidx: int = int(side_pair[1])
		var dir_v := Vector3(sin(side_ang), 0.0, -cos(side_ang))
		var perp := Vector3(cos(side_ang), 0.0, sin(side_ang)) * w
		var s0 := dir_v * ray_nears[sidx] - perp * 0.75
		var s1 := dir_v * ray_nears[sidx] + perp * 0.75
		var e0 := dir_v * ray_lens[sidx] - perp
		var e1 := dir_v * ray_lens[sidx] + perp
		_cone_edge_imm.surface_set_color(col_edge_near)
		_cone_edge_imm.surface_add_vertex(s0)
		_cone_edge_imm.surface_set_color(col_edge_far)
		_cone_edge_imm.surface_add_vertex(e0)
		_cone_edge_imm.surface_set_color(col_edge_far)
		_cone_edge_imm.surface_add_vertex(e1)
		_cone_edge_imm.surface_set_color(col_edge_near)
		_cone_edge_imm.surface_add_vertex(s0)
		_cone_edge_imm.surface_set_color(col_edge_far)
		_cone_edge_imm.surface_add_vertex(e1)
		_cone_edge_imm.surface_set_color(col_edge_near)
		_cone_edge_imm.surface_add_vertex(s1)

	# Arco proximo sutil fechando a base na frente da Miriam
	var near_thick := 0.014
	for i in range(segs):
		var a0 := lerpf(-half_rad, half_rad, float(i) / float(segs))
		var a1 := lerpf(-half_rad, half_rad, float(i + 1) / float(segs))
		var d0 := Vector3(sin(a0), 0.0, -cos(a0))
		var d1 := Vector3(sin(a1), 0.0, -cos(a1))
		_cone_edge_imm.surface_set_color(col_edge_near)
		_cone_edge_imm.surface_add_vertex(d0 * ray_nears[i])
		_cone_edge_imm.surface_set_color(col_edge_near)
		_cone_edge_imm.surface_add_vertex(d0 * (ray_nears[i] + near_thick))
		_cone_edge_imm.surface_set_color(col_edge_near)
		_cone_edge_imm.surface_add_vertex(d1 * (ray_nears[i + 1] + near_thick))
		_cone_edge_imm.surface_set_color(col_edge_near)
		_cone_edge_imm.surface_add_vertex(d0 * ray_nears[i])
		_cone_edge_imm.surface_set_color(col_edge_near)
		_cone_edge_imm.surface_add_vertex(d1 * (ray_nears[i + 1] + near_thick))
		_cone_edge_imm.surface_set_color(col_edge_near)
		_cone_edge_imm.surface_add_vertex(d1 * ray_nears[i + 1])

	# Arco frontal fino na extremidade (contorna perfeitamente caixas e paredes!)
	var arc_thick := 0.020
	for i in range(segs):
		var a0 := lerpf(-half_rad, half_rad, float(i) / float(segs))
		var a1 := lerpf(-half_rad, half_rad, float(i + 1) / float(segs))
		var d0 := Vector3(sin(a0), 0.0, -cos(a0))
		var d1 := Vector3(sin(a1), 0.0, -cos(a1))
		var in0 := d0 * maxf(ray_nears[i], ray_lens[i] - arc_thick)
		var out0 := d0 * ray_lens[i]
		var in1 := d1 * maxf(ray_nears[i + 1], ray_lens[i + 1] - arc_thick)
		var out1 := d1 * ray_lens[i + 1]
		_cone_edge_imm.surface_set_color(col_edge_far)
		_cone_edge_imm.surface_add_vertex(in0)
		_cone_edge_imm.surface_set_color(col_edge_far)
		_cone_edge_imm.surface_add_vertex(out0)
		_cone_edge_imm.surface_set_color(col_edge_far)
		_cone_edge_imm.surface_add_vertex(out1)
		_cone_edge_imm.surface_set_color(col_edge_far)
		_cone_edge_imm.surface_add_vertex(in0)
		_cone_edge_imm.surface_set_color(col_edge_far)
		_cone_edge_imm.surface_add_vertex(out1)
		_cone_edge_imm.surface_set_color(col_edge_far)
		_cone_edge_imm.surface_add_vertex(in1)

	# Arco interno pontilhado a 58% da distancia (somente onde o feixe nao foi bloqueado!)
	var mid_r := cone_len * 0.58
	var mid_thick := 0.018
	var col_dash := Color(col.r, col.g, col.b, clampf(edge_far_a * 1.15, 0.0, 0.85))
	for i in range(segs):
		if i % 2 == 1:
			continue
		if ray_lens[i] < mid_r + 0.05 or ray_lens[i + 1] < mid_r + 0.05:
			continue
		var a0 := lerpf(-half_rad, half_rad, float(i) / float(segs))
		var a1 := lerpf(-half_rad, half_rad, float(i + 1) / float(segs))
		var d0 := Vector3(sin(a0), 0.0, -cos(a0))
		var d1 := Vector3(sin(a1), 0.0, -cos(a1))
		_cone_edge_imm.surface_set_color(col_dash)
		_cone_edge_imm.surface_add_vertex(d0 * (mid_r - mid_thick))
		_cone_edge_imm.surface_set_color(col_dash)
		_cone_edge_imm.surface_add_vertex(d0 * mid_r)
		_cone_edge_imm.surface_set_color(col_dash)
		_cone_edge_imm.surface_add_vertex(d1 * mid_r)
		_cone_edge_imm.surface_set_color(col_dash)
		_cone_edge_imm.surface_add_vertex(d0 * (mid_r - mid_thick))
		_cone_edge_imm.surface_set_color(col_dash)
		_cone_edge_imm.surface_add_vertex(d1 * mid_r)
		_cone_edge_imm.surface_set_color(col_dash)
		_cone_edge_imm.surface_add_vertex(d1 * (mid_r - mid_thick))

	# Linha central de precisao sutil quando o foco passa de 65% (tambem para na caixa!)
	if aim_focus >= 0.65:
		var mid_idx := segs / 2
		var cw := 0.011
		var ca := clampf((aim_focus - 0.65) / 0.25, 0.0, 1.0) * 0.72
		var c_center := Color(c_crit.r, c_crit.g, c_crit.b, ca)
		var c_center_far := Color(c_crit.r, c_crit.g, c_crit.b, ca * 0.48)
		var cp := Vector3(cw, 0.0, 0.0)
		var cs := Vector3(0.0, 0.0, -ray_nears[mid_idx])
		var ce := Vector3(0.0, 0.0, -ray_lens[mid_idx])
		_cone_edge_imm.surface_set_color(c_center)
		_cone_edge_imm.surface_add_vertex(cs - cp)
		_cone_edge_imm.surface_set_color(c_center_far)
		_cone_edge_imm.surface_add_vertex(ce - cp)
		_cone_edge_imm.surface_set_color(c_center_far)
		_cone_edge_imm.surface_add_vertex(ce + cp)
		_cone_edge_imm.surface_set_color(c_center)
		_cone_edge_imm.surface_add_vertex(cs - cp)
		_cone_edge_imm.surface_set_color(c_center_far)
		_cone_edge_imm.surface_add_vertex(ce + cp)
		_cone_edge_imm.surface_set_color(c_center)
		_cone_edge_imm.surface_add_vertex(cs + cp)

	_cone_edge_imm.surface_end()


func get_aim_half_angle_deg() -> float:
	var wdata := get_current_weapon_data()
	var smax := float(wdata.get("spread_max_deg", SPREAD_MAX_DEG))
	var smin := float(wdata.get("spread_min_deg", SPREAD_MIN_DEG))
	var t := clampf(aim_focus, 0.0, 1.0)
	var smooth_t := t * t * (3.0 - 2.0 * t)
	return lerpf(smax, smin, smooth_t)


func _setup_audio() -> void:
	_sfx_shot = _make_audio_player("res://assets/sfx/pistol_shot.wav", -4.0)
	_sfx_step = _make_audio_player("res://assets/sfx/footstep_concrete.wav", -10.0)
	_sfx_click = _make_audio_player("res://assets/sfx/flashlight_click.wav", -8.0)
	_sfx_reload = _make_audio_player("res://assets/sfx/reload_click.wav", -6.0)
	_sfx_bite = _make_audio_player("res://assets/sfx/zombie_bite.wav", -3.0)
	_sfx_hurt = _make_audio_player("res://assets/sfx/miriam_hurt.wav", -4.0)
	_sfx_knife_slash = _make_audio_player("res://assets/sfx/knife_slash.wav", -5.0)
	_sfx_knife_hit = _make_audio_player("res://assets/sfx/knife_hit.wav", -3.5)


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


func set_facing_yaw(yaw: float) -> void:
	_facing_yaw = yaw
	_prev_aim_yaw = yaw
	if model_root:
		model_root.rotation.y = yaw


func get_health_state_label() -> String:
	if is_dead or hp <= 0:
		return "Morta (0/3)"
	if hp == 1:
		return "Crítica (1/3)"
	if hp == 2:
		return "Ferida (2/3)"
	return "Normal (3/3)"


func heal_hp(amount: int) -> bool:
	if is_dead or hp >= MAX_HP or amount <= 0:
		return false
	hp = mini(MAX_HP, hp + amount)
	bites_taken = maxi(0, MAX_HP - hp)
	_play_sfx(_sfx_click, 1.12, 1.24, -1.0)
	hp_changed.emit(hp, MAX_HP)
	return true


func toggle_flashlight() -> void:
	if is_dead or not belt_flashlight_equipped:
		return
	flashlight_on = not flashlight_on
	if flashlight_spot:
		flashlight_spot.visible = flashlight_on and belt_flashlight_equipped
	if personal_spill:
		personal_spill.light_energy = 0.72 if (flashlight_on and belt_flashlight_equipped) else 0.24
	_play_sfx(_sfx_click, 0.96, 1.04)
	emit_noise(NOISE_CLICK_M, 0.16, "click")


func toggle_crouch() -> void:
	if is_dead:
		return
	set_crouching(not is_crouching)


func set_crouching(active: bool) -> void:
	is_crouching = active
	if capsule_shape and col_node:
		capsule_shape.height = 1.12 if active else 1.64
		col_node.position.y = 0.56 if active else 0.82
	if personal_spill:
		personal_spill.position.y = 1.12 if active else 1.56


func set_aiming(active: bool) -> void:
	if (is_dead or current_weapon_id == "") and active:
		return
	var was_aiming := is_aiming
	is_aiming = active
	if active and not was_aiming:
		# Ao levantar a arma, o cone comeca aberto (~15% de foco) e fecha progressivamente!
		aim_focus = 0.15
	elif not active:
		aim_focus = 0.0
	if aim_cone_rig:
		aim_cone_rig.visible = active and _reload_timer <= 0.0 and not is_dead
	if pistol_node and active:
		pistol_node.visible = true
	if flashlight_spot:
		flashlight_spot.spot_angle = 22.0 if active else 32.0
		flashlight_spot.light_energy = 6.4 if active else 5.4
	if not active and model_root:
		_facing_yaw = model_root.rotation.y


func start_reload() -> bool:
	if current_weapon_id == "" or is_using_knife():
		return false
	var msize := get_current_mag_size()
	if is_dead or _reload_timer > 0.0 or ammo >= msize:
		return false
	var wdata := get_current_weapon_data()
	var needed := msize - ammo
	var got := needed
	if reserve_ammo_provider.is_valid():
		got = int(reserve_ammo_provider.call(String(wdata.get("ammo_prefix", "ammo_9mm")), needed))
	if got <= 0:
		_play_sfx(_sfx_click, 0.72, 0.78)
		return false
	_pending_reload_bullets = got
	_reload_timer = float(wdata.get("reload_time", RELOAD_DURATION))
	aim_focus = 0.0
	if aim_cone_rig:
		aim_cone_rig.visible = false
	if pistol_node:
		pistol_node.visible = true
	_play_sfx(_sfx_reload, 0.94, 1.04)
	emit_noise(NOISE_RELOAD_M, 0.28, "reload")
	if _reload_anim_name != "":
		_play_native_anim(_reload_anim_name, 0.14, true)
	return true


func try_shoot() -> bool:
	if is_using_knife():
		return try_knife_slash(false)
	if is_dead or is_grabbed or current_weapon_id == "" or _shove_timer > 0.0 or _knife_slash_timer > 0.0 or (not is_aiming) or _fire_timer > 0.0 or _reload_timer > 0.0 or _bite_stagger_timer > 0.15:
		return false
	if ammo <= 0:
		start_reload()
		return false

	var wdata := get_current_weapon_data()
	ammo -= 1
	weapon_mag_ammo[current_weapon_id] = ammo
	_fire_timer = float(wdata.get("fire_cooldown", FIRE_COOLDOWN))
	_recoil_kick = 1.0
	_recoil_anim_timer = 0.36
	_recoil_just_fired = true
	_muzzle_flash_timer = 0.075
	last_shot_blocked_by_cover = false

	var half_deg := get_aim_half_angle_deg()
	var is_crit := aim_focus >= FOCUS_CRIT_THRESHOLD
	last_shot_was_crit = is_crit
	var pellets := int(wdata.get("pellets", 1))
	var dmg_each := int(wdata.get("crit_damage", 2)) if is_crit else int(wdata.get("damage", 1))
	var ragdoll_imp := float(wdata.get("ragdoll_impulse", 1.0))

	# Recuo do disparo abre o cone novamente (exigindo cadencia e foco!)
	aim_focus = maxf(0.0, aim_focus - float(wdata.get("shot_bloom", 0.62)))

	if pistol_node:
		pistol_node.visible = true
	if muzzle_flash_mesh:
		muzzle_flash_mesh.visible = true
		muzzle_flash_mesh.rotation.z = randf() * TAU
		var fsc := float(wdata.get("flash_scale", 1.0)) * (1.22 if is_crit else 1.0)
		muzzle_flash_mesh.scale = Vector3(randf_range(0.85, 1.20) * fsc, randf_range(0.9, 1.25) * fsc, randf_range(0.85, 1.20) * fsc)
	if muzzle_flash_light:
		muzzle_flash_light.visible = true

	var pmin := float(wdata.get("pitch_min", 0.94)) * (0.94 if is_crit else 1.0)
	var pmax := float(wdata.get("pitch_max", 1.06)) * (0.94 if is_crit else 1.0)
	var voff := float(wdata.get("vol_off", 0.0)) + (1.2 if is_crit else 0.0)
	_play_sfx(_sfx_shot, pmin, pmax, voff)

	var chest_origin := global_position + Vector3(0.0, 0.78 if is_crouching else 1.02, 0.0)
	var muzzle_pos := pistol_muzzle.global_position if (pistol_muzzle and pistol_muzzle.is_inside_tree()) else (global_position + Vector3(0.0, 1.18, 0.0))
	var base_dir := _cone_smooth_dir if _cone_smooth_dir.length() > 0.2 else (model_root.global_basis * Vector3(0.0, 0.0, 1.0)).normalized()
	base_dir.y = 0.0
	if base_dir.length() < 0.05:
		base_dir = Vector3(0.0, 0.0, 1.0)
	base_dir = base_dir.normalized()

	# ESTAGIO 1 ANTI-ATRAVESSAR-CAIXA: checa do peito da Miriam ate a boca do cano (com hit_from_inside=true)!
	# Se o cano estiver enfiado numa caixa ou parede, o disparo bate na face frontal da caixa e NUNCA atravessa!
	var barrel_blocked := false
	var block_res: Dictionary = {}
	if get_world_3d() and get_world_3d().direct_space_state:
		var muzzle_level := Vector3(muzzle_pos.x, chest_origin.y, muzzle_pos.z)
		var q_pre := PhysicsRayQueryParameters3D.create(chest_origin, muzzle_level, 1 | 4)
		q_pre.exclude = [get_rid()]
		q_pre.hit_from_inside = true
		block_res = get_world_3d().direct_space_state.intersect_ray(q_pre)
		if block_res and block_res.has("position"):
			barrel_blocked = true
			last_shot_blocked_by_cover = true

	var first_hit_pos := muzzle_pos + base_dir * 12.0
	var enemy_hits: Dictionary = {} # collider -> {"dmg": int, "dir": Vector3}

	for p_i in range(pellets):
		# TIRO ALEATORIO DENTRO DA AREA ATUAL DO CONE DE MIRA (5 balins simultaneos na Escopeta!)
		var rand_yaw_deg := randf_range(-half_deg, half_deg)
		var rand_pitch_deg := randf_range(-half_deg * 0.18, half_deg * 0.18)
		if p_i == 0:
			last_shot_offset_deg = rand_yaw_deg

		var shoot_dir := base_dir.rotated(Vector3.UP, deg_to_rad(rand_yaw_deg))
		var right_axis := shoot_dir.cross(Vector3.UP).normalized()
		if right_axis.length() > 0.1:
			shoot_dir = shoot_dir.rotated(right_axis, deg_to_rad(rand_pitch_deg)).normalized()

		var ray_from := chest_origin if barrel_blocked else muzzle_pos
		var hit_pos := ray_from + shoot_dir * 12.0
		if barrel_blocked:
			hit_pos = block_res["position"]
			var bcol: Object = block_res.get("collider")
			var b_enemy := bcol != null and bcol.has_method("take_hit")
			if b_enemy:
				if not enemy_hits.has(bcol):
					enemy_hits[bcol] = {"dmg": 0, "dir": Vector3.ZERO}
				enemy_hits[bcol]["dmg"] = int(enemy_hits[bcol]["dmg"]) + dmg_each
				enemy_hits[bcol]["dir"] = (enemy_hits[bcol]["dir"] as Vector3) + shoot_dir
			_spawn_impact_sparks(hit_pos, block_res.get("normal", -shoot_dir), b_enemy)
		elif get_world_3d() and get_world_3d().direct_space_state:
			# Raio sempre parte do peito (dentro da capsula da Miriam) para impedir qualquer tiro de pular quina de caixa!
			var q := PhysicsRayQueryParameters3D.create(chest_origin, chest_origin + shoot_dir * 18.0, 1 | 4)
			q.exclude = [get_rid()]
			q.hit_from_inside = true
			var res := get_world_3d().direct_space_state.intersect_ray(q)
			if res and res.has("position"):
				hit_pos = res["position"]
				var hit_col: Object = res.get("collider")
				var is_enemy := hit_col != null and hit_col.has_method("take_hit")
				if (not is_enemy) and chest_origin.distance_to(hit_pos) <= 1.35:
					last_shot_blocked_by_cover = true
				if is_enemy:
					if not enemy_hits.has(hit_col):
						enemy_hits[hit_col] = {"dmg": 0, "dir": Vector3.ZERO}
					enemy_hits[hit_col]["dmg"] = int(enemy_hits[hit_col]["dmg"]) + dmg_each
					enemy_hits[hit_col]["dir"] = (enemy_hits[hit_col]["dir"] as Vector3) + shoot_dir
				_spawn_impact_sparks(hit_pos, res.get("normal", -shoot_dir), is_enemy)

		if p_i == 0:
			first_hit_pos = hit_pos
		var tracer_start := chest_origin if (barrel_blocked or chest_origin.distance_to(hit_pos) < chest_origin.distance_to(muzzle_pos)) else muzzle_pos
		_spawn_bullet_tracer(tracer_start, hit_pos, is_crit or pellets > 1)

	for col_obj in enemy_hits.keys():
		var eh: Dictionary = enemy_hits[col_obj]
		var avg_dir := (eh["dir"] as Vector3).normalized()
		if avg_dir.length() < 0.05:
			avg_dir = base_dir
		(col_obj as Object).call("take_hit", avg_dir, int(eh["dmg"]), is_crit, ragdoll_imp)

	_spawn_shell_casing(muzzle_pos)
	emit_noise(float(wdata.get("noise_m", 14.0)), 1.0, "shot_" + current_weapon_id)
	var shake := float(wdata.get("cam_shake", 0.08)) * (1.35 if is_crit else 1.0)
	shot_fired.emit(first_hit_pos, shake, is_crit)
	return true


func try_knife_slash(is_quick_slash: bool = false) -> bool:
	# Contra-golpe de faca durante o agarrao do zumbi (livra mais rapido e fere o zumbi!)
	if is_grabbed:
		if belt_knife_id == "combat_knife" or current_weapon_id == "combat_knife":
			return press_knife_grapple_counter()
		return false
	if is_dead or _shove_timer > 0.0 or _knife_slash_timer > 0.0 or _reload_timer > 0.0 or _bite_stagger_timer > 0.15:
		return false
	if belt_knife_id != "combat_knife" and current_weapon_id != "combat_knife":
		return false

	_quick_knife_active = is_quick_slash and (current_weapon_id != "combat_knife")
	_knife_slash_timer = KNIFE_SLASH_DURATION
	_knife_slash_combo = 1 - _knife_slash_combo
	_knife_slash_just_started = true
	_fire_timer = 0.42
	last_knife_hit_enemy = false
	_apply_active_weapon_rig()
	_play_sfx(_sfx_knife_slash, 0.94, 1.12, -2.0)

	# Direcao do golpe: para o mouse se estiver mirando, ou para onde Miriam esta virada
	var slash_dir := (model_root.global_basis * Vector3(0.0, 0.0, 1.0)).normalized()
	if is_aiming:
		var lv := aim_world_point - global_position
		lv.y = 0.0
		if lv.length() > 0.1:
			slash_dir = lv.normalized()
			_facing_yaw = atan2(slash_dir.x, slash_dir.z)
			model_root.rotation.y = _facing_yaw
	slash_dir.y = 0.0
	slash_dir = slash_dir.normalized()

	var chest_origin := global_position + Vector3(0.0, 0.78 if is_crouching else 1.08, 0.0)
	_spawn_knife_slash_arc(chest_origin + slash_dir * 0.56, slash_dir, _knife_slash_combo == 1)

	# Varredura em arco de 5 raios (-40 a +40 deg) com colisao contra caixas/paredes (faca tambem nao corta atraves de caixote!)
	var hit_enemies: Dictionary = {}
	var hit_world_pt := Vector3.ZERO
	var hit_world_n := Vector3.UP
	var hit_world_any := false
	if get_world_3d() and get_world_3d().direct_space_state:
		var space := get_world_3d().direct_space_state
		for deg_off in [-38.0, -19.0, 0.0, 19.0, 38.0]:
			var rdir := slash_dir.rotated(Vector3.UP, deg_to_rad(deg_off))
			var q := PhysicsRayQueryParameters3D.create(chest_origin, chest_origin + rdir * KNIFE_RANGE_M, 1 | 4)
			q.exclude = [get_rid()]
			q.hit_from_inside = true
			var res := space.intersect_ray(q)
			if res and res.has("position"):
				var col_obj: Object = res.get("collider")
				if col_obj != null and col_obj.has_method("take_hit"):
					if not hit_enemies.has(col_obj):
						hit_enemies[col_obj] = {"pos": res["position"], "n": res.get("normal", -rdir), "dir": rdir}
				elif not hit_world_any and absf(deg_off) <= 20.0:
					hit_world_any = true
					hit_world_pt = res["position"]
					hit_world_n = res.get("normal", -rdir)

	var dmg := 2 if (_knife_slash_combo == 0 or is_crouching) else 1
	if not hit_enemies.is_empty():
		last_knife_hit_enemy = true
		_play_sfx(_sfx_knife_hit, 0.92, 1.08, 0.5)
		for col_obj in hit_enemies.keys():
			var hinfo: Dictionary = hit_enemies[col_obj]
			_spawn_impact_sparks(hinfo["pos"], hinfo["n"], true)
			(col_obj as Object).call("take_hit", hinfo["dir"], dmg, dmg >= 2, 1.35)
		shot_fired.emit(chest_origin + slash_dir * 0.9, 0.08, dmg >= 2)
	elif hit_world_any:
		# Faisca metalica sutil ao raspar a faca em caixote/parede
		_spawn_impact_sparks(hit_world_pt, hit_world_n, false)

	# Silenciosa! Raio minimo (1.6m) para combate furtivo sem acordar zumbis distantes!
	emit_noise(NOISE_KNIFE_M, 0.18, "knife_slash")
	return true


func press_knife_grapple_counter() -> bool:
	if is_dead or not is_grabbed:
		return false
	var att := _grab_attacker
	grab_progress = minf(1.0, grab_progress + 0.58)
	_play_sfx(_sfx_knife_hit, 0.96, 1.12, 0.5)
	_spawn_impact_sparks(global_position + model_root.global_basis.z * 0.45 + Vector3(0.0, 1.05, 0.0), -model_root.global_basis.z, true)
	grab_state_changed.emit(true, grab_progress)
	if grab_progress >= 1.0:
		_complete_shove_escape()
		if att and is_instance_valid(att) and att.has_method("take_hit"):
			var push_d := (att.global_position - global_position).normalized()
			att.call("take_hit", push_d, 1, false, 1.1)
	return true


func start_zombie_grab(attacker: Node3D) -> bool:
	if is_dead or is_grabbed or _shove_timer > 0.0:
		return false
	is_grabbed = true
	grab_progress = 0.0
	_grab_attacker = attacker
	set_aiming(false)
	set_crouching(false)
	_reload_timer = 0.0
	_pending_reload_bullets = 0
	velocity = Vector3.ZERO
	if attacker and is_instance_valid(attacker):
		var to_z := attacker.global_position - global_position
		to_z.y = 0.0
		if to_z.length() > 0.05:
			_facing_yaw = atan2(to_z.x, to_z.z)
			if model_root:
				model_root.rotation.y = _facing_yaw
	if pistol_node:
		pistol_node.visible = false
	if hand_flashlight_node:
		hand_flashlight_node.visible = false
	if aim_cone_rig:
		aim_cone_rig.visible = false
	if _grab_struggle_anim_name != "":
		_play_native_anim(_grab_struggle_anim_name, 0.10, true)
	current_anim_label = "Agarrada! Aperte [E] para afastar!"
	grab_state_changed.emit(true, grab_progress)
	return true


func apply_grab_bite_damage() -> bool:
	if is_dead:
		return false
	var att_pos := _grab_attacker.global_position if (_grab_attacker and is_instance_valid(_grab_attacker)) else (global_position + model_root.global_basis.z * 0.65)
	return receive_zombie_bite(att_pos, true)


func press_struggle_action() -> bool:
	if is_dead or not is_grabbed:
		return false
	grab_progress = minf(1.0, grab_progress + 0.36)
	_play_sfx(_sfx_step, 1.15, 1.30, -3.0)
	grab_state_changed.emit(true, grab_progress)
	if grab_progress >= 1.0:
		_complete_shove_escape()
	return true


func _complete_shove_escape() -> void:
	var att := _grab_attacker
	is_grabbed = false
	grab_progress = 0.0
	_grab_attacker = null
	_shove_timer = 0.52
	_bite_stagger_timer = 0.0
	_bite_invuln_timer = 1.4
	if _shove_push_anim_name != "":
		_play_native_anim(_shove_push_anim_name, 0.06, true)
	_play_sfx(_sfx_reload, 0.68, 0.78, 2.0)
	var push_dir := (model_root.global_basis * Vector3(0.0, 0.0, 1.0)).normalized()
	if att and is_instance_valid(att):
		var to_a := att.global_position - global_position
		to_a.y = 0.0
		if to_a.length() > 0.05:
			push_dir = to_a.normalized()
		if att.has_method("on_shoved_away"):
			att.call("on_shoved_away", push_dir)
	current_anim_label = "Empurrou o Zumbi!"
	grab_state_changed.emit(false, 0.0)
	grab_escaped.emit()


func release_grab_silently() -> void:
	is_grabbed = false
	grab_progress = 0.0
	_grab_attacker = null
	_apply_active_weapon_rig()
	grab_state_changed.emit(false, 0.0)


func receive_zombie_bite(attacker_pos: Vector3, force_ignore_invuln: bool = false) -> bool:
	if is_dead:
		return false
	if (not force_ignore_invuln) and _bite_invuln_timer > 0.0:
		return false

	bites_taken += 1
	hp = maxi(0, MAX_HP - bites_taken)
	_bite_invuln_timer = BITE_INVULN_DURATION

	var to_z := attacker_pos - global_position
	to_z.y = 0.0
	if to_z.length() > 0.05:
		_facing_yaw = atan2(to_z.x, to_z.z)
		if model_root:
			model_root.rotation.y = _facing_yaw
		if not is_grabbed:
			var push_away := -to_z.normalized()
			velocity = push_away * (1.8 if hp > 0 else 0.5)

	set_aiming(false)
	set_crouching(false)
	_reload_timer = 0.0
	_pending_reload_bullets = 0

	_play_sfx(_sfx_bite, 0.94, 1.06)
	_play_sfx(_sfx_hurt, 0.96, 1.05)
	_spawn_impact_sparks(global_position + Vector3(0.0, 1.28, 0.0), (to_z.normalized() if to_z.length() > 0.05 else Vector3.FORWARD), true)
	hp_changed.emit(hp, MAX_HP)

	if hp <= 0:
		if is_grabbed:
			var att := _grab_attacker
			is_grabbed = false
			grab_progress = 0.0
			_grab_attacker = null
			if att and is_instance_valid(att) and att.has_method("release_grab"):
				att.call("release_grab")
			grab_state_changed.emit(false, 0.0)
		is_dead = true
		_death_anim_time = 0.0
		_bite_stagger_timer = 0.0
		_quick_knife_active = false
		_knife_slash_timer = 0.0
		_shove_timer = 0.0
		if pistol_node:
			pistol_node.visible = false
		if hand_flashlight_node:
			hand_flashlight_node.visible = false
		if flashlight_spot:
			flashlight_spot.visible = false
		if aim_cone_rig:
			aim_cone_rig.visible = false
		if personal_spill:
			personal_spill.light_energy = 0.28
		if col_node:
			col_node.disabled = true
		_update_body_holster_visibility()
		current_anim_label = "Morta (3/3 Mordidas)"
		if anim_player and _death_fall_anim_name != "":
			_active_anim = _death_fall_anim_name
			anim_player.play(_death_fall_anim_name, 0.0)
			anim_player.seek(0.0, true)
		bite_received.emit(bites_taken, hp, true)
		player_died.emit()
	else:
		if not is_grabbed:
			_bite_stagger_timer = BITE_STAGGER_DURATION
			current_anim_label = "Mordida! (%d/3)" % bites_taken
			if _hit_bite_anim_name != "":
				_play_native_anim(_hit_bite_anim_name, 0.10, true)
		else:
			current_anim_label = "Mordida no Agarrão! Aperte [E]!"
		bite_received.emit(bites_taken, hp, false)

	return true


func play_death_pose_for_capture(t_sec: float = 1.40) -> void:
	is_dead = true
	hp = 0
	bites_taken = MAX_HP
	_quick_knife_active = false
	_knife_slash_timer = 0.0
	_shove_timer = 0.0
	set_aiming(false)
	set_crouching(false)
	if pistol_node:
		pistol_node.visible = false
	if hand_flashlight_node:
		hand_flashlight_node.visible = false
	if flashlight_spot:
		flashlight_spot.visible = false
	if aim_cone_rig:
		aim_cone_rig.visible = false
	if personal_spill:
		personal_spill.light_energy = 0.28
	if col_node:
		col_node.disabled = true
	_update_body_holster_visibility()
	current_anim_label = "Morta (3/3 Mordidas)"
	if anim_player and _death_fall_anim_name != "":
		var dlen := maxf(anim_player.get_animation(_death_fall_anim_name).length, 0.1)
		_death_anim_time = clampf(t_sec, 0.0, dlen)
		_active_anim = _death_fall_anim_name
		anim_player.play(_death_fall_anim_name, 0.0)
		anim_player.seek(_death_anim_time, true)
		_snapshot_pose_smoother()


func clear_all_fx() -> void:
	for it in _fx_items:
		var n: Variant = it.get("node", null)
		if is_instance_valid(n):
			(n as Node).queue_free()
	_fx_items.clear()
	_muzzle_flash_timer = 0.0
	if muzzle_flash_mesh:
		muzzle_flash_mesh.visible = false
	if muzzle_flash_light:
		muzzle_flash_light.visible = false


func reset_player() -> void:
	clear_all_fx()
	is_dead = false
	is_grabbed = false
	grab_progress = 0.0
	_grab_attacker = null
	_shove_timer = 0.0
	hp = MAX_HP
	bites_taken = 0
	weapon_mag_ammo = {"glock": 12, "rifle": 20, "shotgun": 2, "combat_knife": 0}
	back_weapon_id = "shotgun"
	belt_pistol_id = "glock"
	belt_knife_id = "combat_knife"
	belt_flashlight_equipped = true
	current_weapon_id = "glock"
	ammo = get_current_mag_size()
	_apply_active_weapon_rig()
	aim_focus = 0.0
	grab_state_changed.emit(false, 0.0)
	_fire_timer = 0.0
	_recoil_kick = 0.0
	_recoil_anim_timer = 0.0
	_recoil_just_fired = false
	_knife_slash_timer = 0.0
	_knife_slash_just_started = false
	_quick_knife_active = false
	last_shot_blocked_by_cover = false
	last_knife_hit_enemy = false
	_death_anim_time = 0.0
	_reload_timer = 0.0
	_pending_reload_bullets = 0
	_bite_stagger_timer = 0.0
	_bite_invuln_timer = 0.0
	_aim_blend = 0.0
	current_noise_level = 0.0
	last_noise_radius_m = 0.0
	_turn_yaw_vel = 0.0
	_turn_in_place_dir = 0
	_turn_in_place_hold = 0.0
	position = spawn_pos
	velocity = Vector3.ZERO
	if col_node:
		col_node.disabled = false
	set_crouching(false)
	set_aiming(false)
	if pistol_node:
		pistol_node.visible = true
	if _idle_anim_name != "":
		_play_native_anim(_idle_anim_name, 0.0, true)
		_snapshot_pose_smoother()
	current_anim_label = "Parada (Feminina)"
	hp_changed.emit(hp, MAX_HP)


func _spawn_bullet_tracer(from_pt: Vector3, to_pt: Vector3, is_crit: bool) -> void:
	var parent_world := get_parent()
	if not parent_world:
		return
	var seg := to_pt - from_pt
	var dist := seg.length()
	if dist < 0.08:
		return
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.016 if is_crit else 0.011, 0.016 if is_crit else 0.011, dist)
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(1.0, 0.42, 0.24, 0.92) if is_crit else Color(1.0, 0.92, 0.56, 0.85)
	tmat.emission_enabled = true
	tmat.emission = Color(1.0, 0.34, 0.16) if is_crit else Color(1.0, 0.86, 0.42)
	tmat.emission_energy_multiplier = 5.5 if is_crit else 4.0
	tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.mesh = bm
	m.material_override = tmat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent_world.add_child(m)
	var mid := (from_pt + to_pt) * 0.5
	var dir_n := seg.normalized()
	m.global_position = mid
	if absf(dir_n.dot(Vector3.UP)) < 0.99:
		m.global_basis = Transform3D().looking_at(dir_n, Vector3.UP).basis
	_fx_items.append({"node": m, "vel": Vector3.ZERO, "life": 0.09, "gravity": 0.0})


func _spawn_knife_slash_arc(center_pt: Vector3, fwd_dir: Vector3, reverse: bool = false) -> void:
	var parent_world := get_parent()
	if not parent_world:
		return
	var imm := ImmediateMesh.new()
	var m := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.86, 0.92, 1.0)
	mat.emission_energy_multiplier = 2.4
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.mesh = imm
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var segs := 10
	var r_in := 0.24
	var r_out := 0.56
	var tilt := -0.22 if reverse else 0.22
	imm.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var a0 := lerpf(-0.95, 0.95, t0)
		var a1 := lerpf(-0.95, 0.95, t1)
		var al0 := sin(t0 * PI) * 0.72
		var al1 := sin(t1 * PI) * 0.72
		var c0 := Color(0.92, 0.96, 1.0, al0)
		var c1 := Color(0.92, 0.96, 1.0, al1)
		var p0_in := Vector3(sin(a0) * r_in, a0 * tilt, -cos(a0) * r_in)
		var p0_out := Vector3(sin(a0) * r_out, a0 * tilt, -cos(a0) * r_out)
		var p1_in := Vector3(sin(a1) * r_in, a1 * tilt, -cos(a1) * r_in)
		var p1_out := Vector3(sin(a1) * r_out, a1 * tilt, -cos(a1) * r_out)
		imm.surface_set_color(Color(c0.r, c0.g, c0.b, al0 * 0.25))
		imm.surface_add_vertex(p0_in)
		imm.surface_set_color(c0)
		imm.surface_add_vertex(p0_out)
		imm.surface_set_color(c1)
		imm.surface_add_vertex(p1_out)
		imm.surface_set_color(Color(c0.r, c0.g, c0.b, al0 * 0.25))
		imm.surface_add_vertex(p0_in)
		imm.surface_set_color(c1)
		imm.surface_add_vertex(p1_out)
		imm.surface_set_color(Color(c1.r, c1.g, c1.b, al1 * 0.25))
		imm.surface_add_vertex(p1_in)
	imm.surface_end()
	parent_world.add_child(m)
	m.global_position = center_pt - fwd_dir * 0.16
	if absf(fwd_dir.dot(Vector3.UP)) < 0.99:
		m.global_basis = Transform3D().looking_at(fwd_dir, Vector3.UP).basis
	_fx_items.append({"node": m, "vel": Vector3.ZERO, "life": 0.14, "gravity": 0.0})


func _spawn_impact_sparks(pos: Vector3, normal: Vector3, is_blood: bool = false) -> void:
	var parent_world := get_parent()
	if not parent_world:
		return
	var spark_mat := StandardMaterial3D.new()
	if is_blood:
		spark_mat.albedo_color = Color(0.72, 0.05, 0.07)
		spark_mat.emission_enabled = true
		spark_mat.emission = Color(0.55, 0.04, 0.06)
		spark_mat.emission_energy_multiplier = 2.6
	else:
		spark_mat.albedo_color = Color(1.0, 0.85, 0.42)
		spark_mat.emission_enabled = true
		spark_mat.emission = Color(1.0, 0.62, 0.18)
		spark_mat.emission_energy_multiplier = 5.5
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var count := 8 if is_blood else 5
	for i in range(count):
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.026, 0.026, 0.026) if is_blood else Vector3(0.022, 0.022, 0.022)
		m.mesh = bm
		m.material_override = spark_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent_world.add_child(m)
		m.global_position = pos + normal * 0.03
		var vel := (normal * randf_range(1.2, 2.8) + Vector3(randf_range(-1.5, 1.5), randf_range(0.4, 2.2), randf_range(-1.5, 1.5)))
		_fx_items.append({"node": m, "vel": vel, "life": randf_range(0.18, 0.36), "gravity": 9.0})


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


func emit_noise(radius_m: float, intensity: float, source_tag: String) -> void:
	last_noise_radius_m = radius_m
	current_noise_level = maxf(current_noise_level, clampf(intensity, 0.0, 1.0))
	_spawn_noise_ring(Vector3(global_position.x, 0.045, global_position.z), radius_m, intensity, source_tag)
	noise_emitted.emit(global_position, radius_m, clampf(intensity, 0.0, 1.0), source_tag)


func _spawn_noise_ring(origin: Vector3, radius_m: float, intensity: float, source_tag: String) -> void:
	var parent_world := get_parent()
	if not parent_world or radius_m < 0.8:
		return
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.94
	tm.outer_radius = 1.00
	tm.rings = 24
	tm.ring_segments = 4
	var col := Color(0.56, 0.68, 0.82, 0.22)
	if source_tag.begins_with("shot"):
		col = Color(0.96, 0.36, 0.24, 0.62)
	elif intensity >= 0.65:
		col = Color(0.95, 0.68, 0.30, 0.46)
	elif intensity >= 0.32:
		col = Color(0.84, 0.80, 0.68, 0.30)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = Color(col.r, col.g, col.b)
	mat.emission_energy_multiplier = 2.0 if intensity >= 0.65 else 1.2
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring.mesh = tm
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent_world.add_child(ring)
	ring.global_position = origin
	ring.scale = Vector3(0.25, 0.04, 0.25)
	var max_vis_r := clampf(radius_m * 0.42, 0.75, 5.2)
	var life_sec := 0.52 if intensity >= 0.65 else 0.42
	_fx_items.append({
		"node": ring,
		"vel": Vector3.ZERO,
		"life": life_sec,
		"max_life": life_sec,
		"gravity": 0.0,
		"is_ring": true,
		"ring_max_r": max_vis_r,
		"ring_mat": mat,
		"ring_base_a": col.a,
	})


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
		if bool(it.get("is_ring", false)):
			var ml := maxf(float(it.get("max_life", 0.45)), 0.05)
			var prog := clampf(1.0 - float(it["life"]) / ml, 0.0, 1.0)
			var ease_p := 1.0 - pow(1.0 - prog, 2.0)
			var r_now := lerpf(0.22, float(it.get("ring_max_r", 2.0)), ease_p)
			n.scale = Vector3(r_now, 0.04, r_now)
			var rmat: StandardMaterial3D = it.get("ring_mat", null)
			if rmat:
				var c := rmat.albedo_color
				c.a = float(it.get("ring_base_a", 0.35)) * (1.0 - prog)
				rmat.albedo_color = c
			continue
		var grav := float(it["gravity"])
		if grav > 0.0:
			var v: Vector3 = it["vel"]
			v.y -= grav * delta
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
	var hand_wid := "combat_knife" if _quick_knife_active else current_weapon_id
	var using_lg := is_using_long_gun() and (not is_dead) and (not is_grabbed) and (_shove_timer <= 0.0)
	var t_r := 1.0 if ((hand_wid != "") and (not is_dead) and (not is_grabbed) and (_shove_timer <= 0.0)) else 0.0
	var t_l := 1.0 if (belt_flashlight_equipped and (not is_using_long_gun()) and (not is_dead) and (not is_grabbed) and (_shove_timer <= 0.0)) else 0.0
	var t_f := 1.0 if using_lg else 0.0
	if _bs_grip_forend < 0 and using_lg:
		t_l = 0.55
	var rate := clampf(11.0 * delta, 0.0, 1.0)
	_grip_r_val = lerpf(_grip_r_val, t_r, rate)
	_grip_l_val = lerpf(_grip_l_val, t_l, rate)
	_grip_f_val = lerpf(_grip_f_val, t_f, rate)
	if _bs_grip_right >= 0:
		char_mesh.set_blend_shape_value(_bs_grip_right, _grip_r_val)
	if _bs_grip_left >= 0:
		char_mesh.set_blend_shape_value(_bs_grip_left, _grip_l_val)
	if _bs_grip_forend >= 0:
		char_mesh.set_blend_shape_value(_bs_grip_forend, _grip_f_val)


func _play_native_anim(anim_name: String, _blend_sec: float = 0.0, reset_pos: bool = false) -> void:
	if not anim_player or anim_name == "":
		return
	if reset_pos or _active_anim != anim_name or not anim_player.is_playing():
		_active_anim = anim_name
		# Sempre 0.0 de crossfade no AnimationPlayer (ERR-031): _smooth_skeleton_pose() e o UNICO suavizador
		# shortest-path de quaternions — elimina conflito de double-blending e giros loucos de bracos!
		anim_player.play(anim_name, 0.0)
		if reset_pos:
			anim_player.seek(0.0, true)


func _apply_additive_recoil_kick(kick: float) -> void:
	# Coice aditivo limpo no espaco do esqueleto (sem sobrescrever ossos com quaternions de outro Spine2!)
	if not skeleton or kick <= 0.02:
		return
	var k := clampf(kick, 0.0, 1.0)
	var pitch_deg := -8.5 * k if is_using_long_gun() else -11.5 * k
	var comp_b := Basis(Quaternion(Vector3.RIGHT, deg_to_rad(pitch_deg)))
	var bones := [_r_arm_idx, _l_arm_idx] if is_using_long_gun() else [_r_arm_idx]
	for arm_bidx in bones:
		if arm_bidx < 0:
			continue
		var p_idx := skeleton.get_bone_parent(arm_bidx)
		var parent_g := skeleton.get_bone_global_pose(p_idx).basis if p_idx >= 0 else Basis.IDENTITY
		var cur_local := Basis(skeleton.get_bone_pose_rotation(arm_bidx))
		var fixed_local := parent_g.inverse() * comp_b * parent_g * cur_local
		skeleton.set_bone_pose_rotation(arm_bidx, fixed_local.orthonormalized().get_rotation_quaternion())


func _apply_upper_body_aim_overlay(aim_weight: float, recoil_weight: float = 0.0) -> void:
	# Mantido apenas para recuo aditivo leve (todos os estados de mira/patrulha agora tem clipes nativos dedicados!).
	if recoil_weight > 0.02 and aim_weight > 0.05:
		_apply_additive_recoil_kick(recoil_weight)


func play_pose_for_capture(anim_name: String, seek_sec: float, overlay_aim: bool = false, recoil_weight: float = 0.0) -> void:
	if not anim_player or anim_name == "":
		return
	_active_anim = anim_name
	_aim_blend = 1.0 if (is_aiming or overlay_aim) else 0.0
	var hand_wid := "combat_knife" if _quick_knife_active else current_weapon_id
	if pistol_node:
		pistol_node.visible = (hand_wid != "") and (not is_dead) and (not is_grabbed) and (_shove_timer <= 0.0)
	if hand_flashlight_node:
		hand_flashlight_node.visible = belt_flashlight_equipped and (not is_using_long_gun()) and (not is_dead) and (not is_grabbed) and (_shove_timer <= 0.0)
	if flashlight_spot:
		flashlight_spot.visible = flashlight_on and belt_flashlight_equipped and (not is_dead)
	_update_body_holster_visibility()
	anim_player.play(anim_name, 0.0)
	anim_player.seek(seek_sec, true)
	if recoil_weight > 0.02:
		_apply_additive_recoil_kick(recoil_weight)
	_apply_custom_bone_offsets(anim_name)
	_snapshot_pose_smoother()
	_update_blend_shapes(1.0)


func _cache_equipment_base_transforms() -> void:
	_equip_base_transforms.clear()
	for wid in _weapon_meshes.keys():
		var wn: Node3D = _weapon_meshes[wid]
		if wn:
			_equip_base_transforms[String(wid)] = {"node": wn, "base": wn.transform, "use_inv_s": false}
	if hand_flashlight_node:
		_equip_base_transforms["flashlight"] = {"node": hand_flashlight_node, "base": hand_flashlight_node.transform, "use_inv_s": true}
	if back_holster_node:
		_equip_base_transforms["back_holster"] = {"node": back_holster_node, "base": back_holster_node.transform, "use_inv_s": true}
	if belt_pistol_node:
		_equip_base_transforms["belt_pistol"] = {"node": belt_pistol_node, "base": belt_pistol_node.transform, "use_inv_s": true}
	if belt_knife_node:
		_equip_base_transforms["belt_knife"] = {"node": belt_knife_node, "base": belt_knife_node.transform, "use_inv_s": true}


func get_default_overrides() -> Dictionary:
	return {
		"version": 1,
		"movement": {
			"walk_speed": 2.25,
			"run_speed": 4.35,
			"crouch_speed": 1.38,
			"accel": 15.0,
			"decel": 24.0,
			"turn_speed": 16.5,
			"turn_traction": 34.0,
		},
		"bone_offsets": {
			"Idle_Female": {
				"RightArm": [0.0, 0.0, 16.0],
				"RightForeArm": [0.0, 0.0, -8.0],
			},
			"Walk_Female": {
				"RightArm": [0.0, 0.0, 14.0],
				"RightForeArm": [0.0, 0.0, -6.0],
			},
			"Run_Female": {
				"RightArm": [0.0, 0.0, 18.0],
				"RightForeArm": [0.0, 0.0, -8.0],
				"LeftArm": [0.0, 0.0, -14.0],
				"LeftForeArm": [0.0, 0.0, 6.0],
			},
		},
		"equipment": {},
	}


func load_character_overrides(from_disk: bool = true) -> Dictionary:
	var data := get_default_overrides()
	if from_disk:
		var abs_path := ProjectSettings.globalize_path(OVERRIDES_PATH)
		var fpath := abs_path if FileAccess.file_exists(abs_path) else (OVERRIDES_PATH if FileAccess.file_exists(OVERRIDES_PATH) else "")
		if fpath != "":
			var raw := FileAccess.get_file_as_string(fpath)
			if raw.strip_edges() != "":
				var parsed: Variant = JSON.parse_string(raw)
				if parsed is Dictionary:
					var pd: Dictionary = parsed
					if pd.has("movement") and pd["movement"] is Dictionary:
						for mk in (pd["movement"] as Dictionary).keys():
							data["movement"][mk] = float(pd["movement"][mk])
					if pd.has("bone_offsets") and pd["bone_offsets"] is Dictionary:
						data["bone_offsets"] = (pd["bone_offsets"] as Dictionary).duplicate(true)
					if pd.has("equipment") and pd["equipment"] is Dictionary:
						data["equipment"] = (pd["equipment"] as Dictionary).duplicate(true)
	apply_overrides_dict(data)
	return data


func apply_overrides_dict(data: Dictionary) -> void:
	_character_overrides = data.duplicate(true)
	if not _character_overrides.has("movement") or not (_character_overrides["movement"] is Dictionary):
		_character_overrides["movement"] = get_default_overrides()["movement"]
	if not _character_overrides.has("bone_offsets") or not (_character_overrides["bone_offsets"] is Dictionary):
		_character_overrides["bone_offsets"] = {}
	if not _character_overrides.has("equipment") or not (_character_overrides["equipment"] is Dictionary):
		_character_overrides["equipment"] = {}
	_apply_custom_movement_params()
	_apply_custom_equipment_offsets()


func save_character_overrides(data: Dictionary) -> bool:
	apply_overrides_dict(data)
	var abs_path := ProjectSettings.globalize_path(OVERRIDES_PATH)
	var dir_path := abs_path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(dir_path)
	var fa := FileAccess.open(abs_path, FileAccess.WRITE)
	if not fa:
		return false
	fa.store_string(JSON.stringify(_character_overrides, "  ") + "\n")
	fa.close()
	return true


func get_character_overrides() -> Dictionary:
	return _character_overrides.duplicate(true)


func _apply_custom_movement_params() -> void:
	var mv: Dictionary = _character_overrides.get("movement", {})
	walk_speed = clampf(float(mv.get("walk_speed", 2.25)), 0.8, 5.0)
	run_speed = clampf(float(mv.get("run_speed", 4.35)), 1.5, 8.0)
	crouch_speed = clampf(float(mv.get("crouch_speed", 1.38)), 0.5, 3.5)
	accel = clampf(float(mv.get("accel", 15.0)), 4.0, 50.0)
	decel = clampf(float(mv.get("decel", 24.0)), 6.0, 60.0)
	turn_speed = clampf(float(mv.get("turn_speed", 16.5)), 4.0, 36.0)
	turn_traction = clampf(float(mv.get("turn_traction", 34.0)), 8.0, 80.0)


func _apply_custom_equipment_offsets() -> void:
	if _equip_base_transforms.is_empty():
		return
	var eq: Dictionary = _character_overrides.get("equipment", {})
	var inv_s := _compute_skeleton_inv_scale()
	for key in _equip_base_transforms.keys():
		var rec: Dictionary = _equip_base_transforms[key]
		var node: Node3D = rec["node"]
		if not is_instance_valid(node):
			continue
		var base_xf: Transform3D = rec["base"]
		var scale_m: float = inv_s if bool(rec["use_inv_s"]) else 1.0
		var entry: Variant = eq.get(key, null)
		if entry is Dictionary:
			var d: Dictionary = entry
			var pv: Array = d.get("pos", [0.0, 0.0, 0.0])
			var rv: Array = d.get("rot", [0.0, 0.0, 0.0])
			var dp := Vector3(
				float(pv[0]) if pv.size() > 0 else 0.0,
				float(pv[1]) if pv.size() > 1 else 0.0,
				float(pv[2]) if pv.size() > 2 else 0.0
			)
			var dr := Vector3(
				deg_to_rad(float(rv[0]) if rv.size() > 0 else 0.0),
				deg_to_rad(float(rv[1]) if rv.size() > 1 else 0.0),
				deg_to_rad(float(rv[2]) if rv.size() > 2 else 0.0)
			)
			var b_scale := base_xf.basis.get_scale()
			var b_rot := base_xf.basis.orthonormalized() * Basis.from_euler(dr)
			node.transform = Transform3D(b_rot.scaled(b_scale), base_xf.origin + dp * scale_m)
		else:
			node.transform = base_xf


func _apply_custom_bone_offsets(anim_name: String) -> void:
	if not skeleton or anim_name == "":
		return
	var all_offs: Variant = _character_overrides.get("bone_offsets", null)
	if not (all_offs is Dictionary):
		return
	var anim_offs: Variant = (all_offs as Dictionary).get(anim_name, null)
	if not (anim_offs is Dictionary) or (anim_offs as Dictionary).is_empty():
		return
	var d: Dictionary = anim_offs
	for eb in EDITABLE_BONES:
		var k: String = String(eb["key"])
		if not d.has(k):
			continue
		var arr: Variant = d[k]
		if not (arr is Array) or (arr as Array).size() < 3:
			continue
		var rx := float(arr[0])
		var ry := float(arr[1])
		var rz := float(arr[2])
		if absf(rx) < 0.02 and absf(ry) < 0.02 and absf(rz) < 0.02:
			continue
		var bidx: int = int(_editable_bone_indices.get(k, -1))
		if bidx < 0:
			continue
		var delta_b := Basis.from_euler(Vector3(deg_to_rad(rx), deg_to_rad(ry), deg_to_rad(rz)))
		var p_idx := skeleton.get_bone_parent(bidx)
		var parent_g := skeleton.get_bone_global_pose(p_idx).basis.orthonormalized() if p_idx >= 0 else Basis.IDENTITY
		var cur_local := Basis(skeleton.get_bone_pose_rotation(bidx))
		var fixed_local := parent_g.inverse() * delta_b * parent_g * cur_local
		skeleton.set_bone_pose_rotation(bidx, fixed_local.orthonormalized().get_rotation_quaternion())


func get_editable_bone_world_pos(bone_key: String) -> Vector3:
	if not skeleton:
		return global_position + Vector3(0.0, 1.2, 0.0)
	var bidx: int = int(_editable_bone_indices.get(bone_key, -1))
	if bidx < 0:
		return global_position + Vector3(0.0, 1.2, 0.0)
	return skeleton.to_global(skeleton.get_bone_global_pose(bidx).origin)


func apply_editor_preview_pose(anim_name: String, seek_sec: float) -> void:
	if not anim_player or anim_name == "":
		return
	_active_anim = anim_name
	var hand_wid := "combat_knife" if _quick_knife_active else current_weapon_id
	if pistol_node:
		pistol_node.visible = (hand_wid != "") and (not is_dead)
	if hand_flashlight_node:
		hand_flashlight_node.visible = belt_flashlight_equipped and (not is_using_long_gun()) and (not is_dead)
	if flashlight_spot:
		flashlight_spot.visible = flashlight_on and belt_flashlight_equipped and (not is_dead)
	_update_body_holster_visibility()
	if anim_player.current_animation != anim_name:
		anim_player.play(anim_name, 0.0)
	var anim_res := anim_player.get_animation(anim_name)
	var alen := maxf(anim_res.length, 0.01) if anim_res else 1.0
	anim_player.seek(clampf(seek_sec, 0.0, alen), true)
	_apply_custom_bone_offsets(anim_name)
	_snapshot_pose_smoother()
	_update_blend_shapes(1.0)
	sync_equipment_rigs(1.0, true)


func sync_equipment_rigs(delta: float = 1.0, instant: bool = false) -> void:
	var blend := 1.0 if instant else clampf(14.0 * delta, 0.0, 1.0)
	var body_fwd_xz := Vector3(model_root.global_basis.z.x, 0.0, model_root.global_basis.z.z)
	if body_fwd_xz.length() < 0.05:
		body_fwd_xz = Vector3(0.0, 0.0, 1.0)
	body_fwd_xz = body_fwd_xz.normalized()

	if flashlight_rig:
		var fl_origin := global_position + (model_root.basis * Vector3(0.16, 0.78 if is_crouching else 1.18, 0.34))
		var body_fwd := (model_root.global_basis * Vector3(0.0, -0.22, 1.0)).normalized()
		var fl_dir := body_fwd
		if (not is_using_long_gun()) and (not is_grabbed) and flashlight_tip and flashlight_tip.is_inside_tree():
			fl_origin = flashlight_tip.global_position
		elif is_using_long_gun() and pistol_muzzle and pistol_muzzle.is_inside_tree():
			fl_origin = pistol_muzzle.global_position
		if (not is_using_long_gun()) and (not is_grabbed) and hand_flashlight_node and hand_flashlight_node.is_inside_tree():
			var hand_fl_dir := hand_flashlight_node.global_basis.z.normalized()
			if is_aiming and not is_dead:
				var target_y := 0.88 if is_crouching else 1.24
				var to_aim := Vector3(aim_world_point.x, target_y, aim_world_point.z) - fl_origin
				if to_aim.length() > 0.25:
					fl_dir = hand_fl_dir.slerp(to_aim.normalized(), 0.65).normalized()
				else:
					fl_dir = hand_fl_dir
			else:
				fl_dir = hand_fl_dir.slerp(body_fwd, 0.45).normalized()
		elif is_aiming and not is_dead:
			fl_dir = Vector3(body_fwd_xz.x, -0.10, body_fwd_xz.z).normalized()
		flashlight_rig.global_position = fl_origin
		if fl_dir.length() > 0.15 and absf(fl_dir.dot(Vector3.UP)) < 0.99:
			var desired_fl := Transform3D().looking_at(fl_dir, Vector3.UP).basis
			flashlight_rig.global_basis = desired_fl if instant else flashlight_rig.global_basis.slerp(desired_fl, blend)

	if aim_cone_rig:
		var show_cone := is_aiming and (not is_using_knife()) and (not _quick_knife_active) and _reload_timer <= 0.0 and (not is_dead) and (not is_grabbed)
		aim_cone_rig.visible = show_cone
		if show_cone:
			# CONE FIXO NA FRENTE DO CORPO DA MIRIAM (nunca chacoalha com a mao, respiracao ou recuo!)
			if instant:
				_cone_smooth_dir = body_fwd_xz
			else:
				_cone_smooth_dir = _cone_smooth_dir.slerp(body_fwd_xz, clampf(10.0 * delta, 0.0, 1.0)).normalized()
			if _cone_smooth_dir.length() < 0.05:
				_cone_smooth_dir = body_fwd_xz
			var cone_len := 4.8
			aim_cone_rig.global_position = Vector3(global_position.x, 0.055, global_position.z)
			var desired_cone := Transform3D().looking_at(_cone_smooth_dir, Vector3.UP).basis
			aim_cone_rig.global_basis = desired_cone
			_rebuild_aim_cone_geometry(get_aim_half_angle_deg(), cone_len)


func step_movement(delta: float, cam_basis: Basis) -> void:
	if _fire_timer > 0.0:
		_fire_timer = maxf(0.0, _fire_timer - delta)
	if _recoil_kick > 0.0:
		_recoil_kick = move_toward(_recoil_kick, 0.0, 4.8 * delta)
	if _recoil_anim_timer > 0.0:
		_recoil_anim_timer = maxf(0.0, _recoil_anim_timer - delta)
	if _bite_stagger_timer > 0.0:
		_bite_stagger_timer = maxf(0.0, _bite_stagger_timer - delta)
	if _bite_invuln_timer > 0.0:
		_bite_invuln_timer = maxf(0.0, _bite_invuln_timer - delta)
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
			var msize := get_current_mag_size()
			var add_b := _pending_reload_bullets if _pending_reload_bullets > 0 else (msize - ammo)
			ammo = mini(msize, ammo + add_b)
			weapon_mag_ammo[current_weapon_id] = ammo
			_pending_reload_bullets = 0
			if aim_cone_rig:
				aim_cone_rig.visible = is_aiming and not is_dead

	if _shove_timer > 0.0:
		_shove_timer = maxf(0.0, _shove_timer - delta)
		if _shove_timer <= 0.0:
			_apply_active_weapon_rig()

	if _knife_slash_timer > 0.0:
		_knife_slash_timer = maxf(0.0, _knife_slash_timer - delta)
		if _knife_slash_timer <= 0.0:
			_quick_knife_active = false
			_apply_active_weapon_rig()

	if current_noise_level > 0.0:
		current_noise_level = move_toward(current_noise_level, 0.0, 1.35 * delta)

	_step_fx(delta)

	# ANIMACAO REAL DE MORTE DA MIRIAM (controle explicito de _death_anim_time — NUNCA reseta em pe!):
	if is_dead:
		velocity = velocity.move_toward(Vector3.ZERO, 8.0 * delta)
		move_and_slide()
		if anim_player and _death_fall_anim_name != "":
			var dlen := maxf(anim_player.get_animation(_death_fall_anim_name).length, 0.1)
			_death_anim_time = minf(_death_anim_time + delta, dlen)
			if anim_player.current_animation != _death_fall_anim_name:
				anim_player.play(_death_fall_anim_name, 0.0)
			anim_player.seek(_death_anim_time, true)
			_smooth_skeleton_pose(delta, 14.0)
		_update_blend_shapes(delta)
		sync_equipment_rigs(delta, false)
		return

	# AGARRAO DO ZUMBI (trava movimento ate o jogador apertar [E]/[Espaco] para afastar!):
	if is_grabbed:
		velocity = Vector3.ZERO
		move_and_slide()
		grab_progress = maxf(0.0, grab_progress - 0.10 * delta)
		if _grab_attacker and is_instance_valid(_grab_attacker):
			var to_a := _grab_attacker.global_position - global_position
			to_a.y = 0.0
			if to_a.length() > 0.05:
				_facing_yaw = atan2(to_a.x, to_a.z)
				model_root.rotation.y = lerp_angle(model_root.rotation.y, _facing_yaw, clampf(14.0 * delta, 0.0, 1.0))
		if anim_player and _grab_struggle_anim_name != "":
			_play_native_anim(_grab_struggle_anim_name, 0.10)
			anim_player.advance(delta * (1.0 + grab_progress * 0.9))
			_smooth_skeleton_pose(delta, 16.0)
		_update_blend_shapes(delta)
		sync_equipment_rigs(delta, false)
		return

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

	if _bite_stagger_timer > 0.25:
		move_dir = Vector3.ZERO

	var sprinting := Input.is_action_pressed("sprint") and (not is_aiming) and (not is_crouching) and move_dir.length() > 0.1 and hp > 1
	var wounded_mult := 0.82 if hp == 1 else 1.0
	var target_speed := (aim_speed if is_aiming else (crouch_speed if is_crouching else (run_speed if sprinting else walk_speed))) * wounded_mult

	# 1. Rotacao do corpo ANTES da velocidade (locomocao acoplada a direcao real dos pes — ZERO efeito gelo!)
	var prev_body_yaw := model_root.rotation.y
	if is_aiming and _bite_stagger_timer <= 0.1:
		var look_vec := aim_world_point - global_position
		look_vec.y = 0.0
		if look_vec.length() > 0.08:
			_facing_yaw = atan2(look_vec.x, look_vec.z)
		model_root.rotation.y = lerp_angle(model_root.rotation.y, _facing_yaw, clampf(aim_turn_speed * delta, 0.0, 1.0))
	else:
		if move_dir.length() > 0.12:
			_facing_yaw = atan2(move_dir.x, move_dir.z)
		var yaw_err := absf(angle_difference(model_root.rotation.y, _facing_yaw))
		var eff_turn := turn_speed * (1.35 if yaw_err > 1.15 else 1.0)
		model_root.rotation.y = lerp_angle(model_root.rotation.y, _facing_yaw, clampf(eff_turn * delta, 0.0, 1.0))

	# 2. Tracao direcional anti-gelo: mata inercia contraria/lateral na troca de direcao e acopla avanco ao giro!
	var cur_v2 := Vector2(velocity.x, velocity.z)
	if move_dir.length() > 0.05:
		var req_v2 := Vector2(move_dir.x, move_dir.z).normalized()
		if is_aiming:
			var tgt_aim := req_v2 * target_speed
			var aim_align := cur_v2.normalized().dot(req_v2) if cur_v2.length() > 0.15 else 1.0
			var aim_rate := turn_traction if aim_align < 0.45 else accel
			var next_aim := cur_v2.move_toward(tgt_aim, aim_rate * delta)
			velocity.x = next_aim.x
			velocity.z = next_aim.y
		else:
			var body_v2 := Vector2(sin(model_root.rotation.y), cos(model_root.rotation.y)).normalized()
			var face_align := body_v2.dot(req_v2)
			var vel_align := cur_v2.normalized().dot(req_v2) if cur_v2.length() > 0.15 else 1.0
			# Cancela deriva lateral/oposta imediatamente para os pes nao patinarem de lado ou de costas!
			if vel_align < 0.65:
				var fwd_comp := cur_v2.dot(req_v2)
				var lat_vec := cur_v2 - req_v2 * fwd_comp
				lat_vec = lat_vec.move_toward(Vector2.ZERO, turn_traction * 1.45 * delta)
				if fwd_comp < 0.0:
					fwd_comp = move_toward(fwd_comp, 0.0, turn_traction * 1.55 * delta)
				cur_v2 = req_v2 * fwd_comp + lat_vec
			# Enquanto o corpo pivota >45 graus, segura a arrancada ate os pes apontarem na nova direcao!
			var pivot_mult := clampf((face_align + 0.25) / 1.15, 0.15, 1.0)
			var drive_dir := body_v2.lerp(req_v2, clampf(face_align, 0.0, 1.0)).normalized()
			var tgt_v2 := drive_dir * (target_speed * pivot_mult)
			var move_rate := turn_traction if (vel_align < 0.55 or face_align < 0.55) else accel
			var next_v2 := cur_v2.move_toward(tgt_v2, move_rate * delta)
			velocity.x = next_v2.x
			velocity.z = next_v2.y
	else:
		var stopped_v2 := cur_v2.move_toward(Vector2.ZERO, decel * delta)
		if stopped_v2.length() < 0.06:
			stopped_v2 = Vector2.ZERO
		velocity.x = stopped_v2.x
		velocity.z = stopped_v2.y
	velocity.y = 0.0
	move_and_slide()

	# Detecta giro no lugar enquanto mira para dar passos reais de ajuste (zero deslize no chao!)
	var yaw_step := angle_difference(prev_body_yaw, model_root.rotation.y)
	_turn_yaw_vel = yaw_step / maxf(delta, 0.001)
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var yaw_remain := angle_difference(model_root.rotation.y, _facing_yaw)
	if is_aiming and horiz_speed <= 0.22 and _reload_timer <= 0.0 and _bite_stagger_timer <= 0.0 and (absf(_turn_yaw_vel) > 0.35 or absf(yaw_remain) > 0.14):
		var sgn := yaw_step if absf(yaw_step) > 0.001 else yaw_remain
		_turn_in_place_dir = 1 if sgn >= 0.0 else -1
		_turn_in_place_hold = 0.16
	else:
		_turn_in_place_hold = maxf(0.0, _turn_in_place_hold - delta)
		if _turn_in_place_hold <= 0.0:
			_turn_in_place_dir = 0

	# Atualiza foco progressivo do cone de mira (fecha parada/agachada; abre ao andar, girar rapido ou atirar!)
	if is_aiming and _reload_timer <= 0.0 and _bite_stagger_timer <= 0.0:
		var yaw_delta := absf(angle_difference(_prev_aim_yaw, model_root.rotation.y))
		_prev_aim_yaw = model_root.rotation.y
		var turn_bloom := maxf(0.0, yaw_delta - 0.015) * 1.35
		if horiz_speed > 0.25:
			aim_focus = move_toward(aim_focus, FOCUS_MAX_MOVING, 1.15 * delta)
		else:
			var wdata := get_current_weapon_data()
			var f_rate := float(wdata.get("focus_crouch", FOCUS_RATE_CROUCH)) if is_crouching else float(wdata.get("focus_stand", FOCUS_RATE_STAND))
			aim_focus = minf(1.0, aim_focus + f_rate * delta)
		aim_focus = maxf(0.0, aim_focus - turn_bloom)
	else:
		aim_focus = move_toward(aim_focus, 0.0, 3.0 * delta)
		_prev_aim_yaw = model_root.rotation.y

	var aim_target := 1.0 if (is_aiming and _reload_timer <= 0.0 and _bite_stagger_timer <= 0.0 and _shove_timer <= 0.0) else 0.0
	_aim_blend = move_toward(_aim_blend, aim_target, 4.2 * delta)
	if pistol_node:
		var hand_wid_s := "combat_knife" if _quick_knife_active else current_weapon_id
		pistol_node.visible = (hand_wid_s != "") and (not is_dead) and (not is_grabbed) and (_shove_timer <= 0.0)
	if hand_flashlight_node:
		hand_flashlight_node.visible = belt_flashlight_equipped and (not is_using_long_gun()) and (not is_dead) and (not is_grabbed) and (_shove_timer <= 0.0)
	_update_body_holster_visibility()

	_update_animation(delta, horiz_speed, sprinting)
	_update_blend_shapes(delta)
	sync_equipment_rigs(delta, false)


func _update_animation(delta: float, horiz_speed: float, sprinting: bool) -> void:
	if not anim_player:
		return

	if _shove_timer > 0.0 and _shove_push_anim_name != "":
		_play_native_anim(_shove_push_anim_name, 0.06)
		anim_player.advance(delta)
		_apply_custom_bone_offsets(_active_anim)
		_smooth_skeleton_pose(delta, 22.0)
		current_anim_label = "Empurrando Zumbi!"
		return

	if _knife_slash_timer > 0.0 and (_knife_slash1_anim_name != "" or _knife_slash2_anim_name != "" or _crouch_knife_slash_anim_name != ""):
		var sl_anim := ""
		if is_crouching and _crouch_knife_slash_anim_name != "":
			sl_anim = _crouch_knife_slash_anim_name
		else:
			sl_anim = _knife_slash2_anim_name if (_knife_slash_combo == 0 and _knife_slash2_anim_name != "") else _knife_slash1_anim_name
		var restart_sl := _knife_slash_just_started
		_knife_slash_just_started = false
		_play_native_anim(sl_anim, 0.0, restart_sl)
		anim_player.advance(delta * 1.15)
		_apply_custom_bone_offsets(_active_anim)
		_smooth_skeleton_pose(delta, 26.0)
		current_anim_label = ("Corte Agachada (Faca)!" if is_crouching else ("Corte Rápido (Faca)!" if _quick_knife_active else "Golpe de Faca!"))
		return

	if _bite_stagger_timer > 0.0 and _hit_bite_anim_name != "":
		_play_native_anim(_hit_bite_anim_name, 0.10)
		anim_player.advance(delta)
		_apply_custom_bone_offsets(_active_anim)
		_smooth_skeleton_pose(delta, 18.0)
		current_anim_label = "Mordida! (%d/3)" % bites_taken
		return

	if _reload_timer > 0.0 and _reload_anim_name != "":
		_play_native_anim(_reload_anim_name, 0.16)
		anim_player.advance(delta)
		_apply_custom_bone_offsets(_active_anim)
		_smooth_skeleton_pose(delta, 13.0)
		current_anim_label = "Recarregando..."
		return

	var smooth_rate := 11.5
	var long_gun := is_using_long_gun()

	if is_crouching:
		if horiz_speed > 0.18:
			var cw_anim := _crouch_walk_anim_name
			if long_gun:
				cw_anim = (_crouch_longgun_aim_walk_anim_name if is_aiming else _crouch_longgun_walk_anim_name)
			elif is_aiming and _crouch_pistol_walk_anim_name != "":
				cw_anim = _crouch_pistol_walk_anim_name
			if cw_anim == "":
				cw_anim = _crouch_walk_anim_name
			_play_native_anim(cw_anim)
			var spd := clampf(horiz_speed / maxf(crouch_speed, 0.1), 0.65, 1.25)
			anim_player.advance(delta * spd)
			_check_step_sfx(0.82, 0.94, -4.5, NOISE_CROUCH_M, 0.14, "step_crouch")
			if is_aiming and _recoil_kick > 0.05:
				_apply_additive_recoil_kick(_recoil_kick)
			current_anim_label = "Mirando Agachada" if is_aiming else "Andando Agachada"
		elif is_aiming and _turn_in_place_hold > 0.0:
			var cturn_anim := ""
			if long_gun:
				cturn_anim = _crouch_longgun_turn_left_anim_name if _turn_in_place_dir >= 0 else _crouch_longgun_turn_right_anim_name
			else:
				cturn_anim = _crouch_turn_left_anim_name if _turn_in_place_dir >= 0 else _crouch_turn_right_anim_name
			if cturn_anim == "":
				cturn_anim = _crouch_longgun_aim_anim_name if long_gun else _crouch_pistol_aim_anim_name
			_play_native_anim(cturn_anim)
			var cturn_spd := clampf(absf(_turn_yaw_vel) / 2.0, 0.75, 1.65)
			anim_player.advance(delta * cturn_spd)
			_check_step_sfx(0.80, 0.92, -6.5, NOISE_CROUCH_M * 0.85, 0.10, "step_crouch_turn")
			if _recoil_kick > 0.05:
				_apply_additive_recoil_kick(_recoil_kick)
			current_anim_label = "Girando Agachada (Passos)"
		elif is_aiming:
			var caim_anim := _crouch_longgun_aim_anim_name if long_gun else (_crouch_knife_idle_anim_name if (is_using_knife() and _crouch_knife_idle_anim_name != "") else _crouch_pistol_aim_anim_name)
			if caim_anim == "":
				caim_anim = _crouch_idle_anim_name
			_play_native_anim(caim_anim)
			anim_player.advance(delta)
			if _recoil_kick > 0.05:
				_apply_additive_recoil_kick(_recoil_kick)
			current_anim_label = "Faca Agachada (Pronta)" if is_using_knife() else ("Disparando Agachada!" if _recoil_kick > 0.2 else "Mira Agachada")
		else:
			var cidle_anim := _crouch_longgun_idle_anim_name if (long_gun and _crouch_longgun_idle_anim_name != "") else (_crouch_knife_idle_anim_name if (is_using_knife() and _crouch_knife_idle_anim_name != "") else _crouch_idle_anim_name)
			_play_native_anim(cidle_anim)
			anim_player.advance(delta)
			current_anim_label = "Agachada (Faca)" if is_using_knife() else "Agachada (Furtiva)"
		_apply_custom_bone_offsets(_active_anim)
		_smooth_skeleton_pose(delta, 20.0 if _recoil_kick > 0.15 else 11.5)
		return

	if horiz_speed > 0.26:
		var target_anim := _walk_anim_name
		if sprinting:
			target_anim = _longgun_run_anim_name if (long_gun and _longgun_run_anim_name != "") else _run_anim_name
		elif long_gun:
			if is_aiming and _longgun_aim_walk_anim_name != "":
				target_anim = _longgun_aim_walk_anim_name
			elif _longgun_walk_anim_name != "":
				target_anim = _longgun_walk_anim_name
		elif is_aiming and _pistol_walk_anim_name != "":
			target_anim = _pistol_walk_anim_name
		_play_native_anim(target_anim)
		var speed_scale := clampf(horiz_speed / (run_speed if sprinting else walk_speed), 0.42, 1.25)
		anim_player.advance(delta * speed_scale)
		var step_nr := NOISE_RUN_M if sprinting else NOISE_WALK_M
		var step_ni := 0.72 if sprinting else 0.38
		_check_step_sfx(1.02 if sprinting else 0.94, 1.14 if sprinting else 1.06, 2.0 if sprinting else 0.0, step_nr, step_ni, "step_run" if sprinting else "step_walk")
		if is_aiming and _recoil_kick > 0.05:
			_apply_additive_recoil_kick(_recoil_kick)
		smooth_rate = 22.0 if _recoil_kick > 0.15 else 12.5
		if _recoil_kick > 0.2:
			current_anim_label = "Disparando!"
		else:
			current_anim_label = "Correndo (Feminino)" if sprinting else ("Mira Zomboid + Andando" if is_aiming else "Andando (Feminino)")
	else:
		if is_aiming:
			var rec_name := _longgun_recoil_anim_name if (long_gun and _longgun_recoil_anim_name != "") else _shoot_recoil_anim_name
			var aim_name := _longgun_aim_anim_name if (long_gun and _longgun_aim_anim_name != "") else (_knife_idle_anim_name if (is_using_knife() and _knife_idle_anim_name != "") else _aim_idle_anim_name)
			var turn_anim := ""
			if long_gun:
				turn_anim = _longgun_turn_left_anim_name if _turn_in_place_dir >= 0 else _longgun_turn_right_anim_name
			else:
				turn_anim = _aim_turn_left_anim_name if _turn_in_place_dir >= 0 else _aim_turn_right_anim_name
			if _recoil_anim_timer > 0.0 and rec_name != "":
				var restart_recoil := _recoil_just_fired
				_recoil_just_fired = false
				_play_native_anim(rec_name, 0.0, restart_recoil)
				anim_player.advance(delta)
				smooth_rate = 26.0
			elif _turn_in_place_hold > 0.0 and turn_anim != "":
				_play_native_anim(turn_anim)
				var turn_spd := clampf(absf(_turn_yaw_vel) / 2.2, 0.85, 1.85)
				anim_player.advance(delta * turn_spd)
				_check_step_sfx(0.88, 1.02, -6.0, NOISE_WALK_M * 0.65, 0.22, "step_turn")
				if _recoil_kick > 0.05:
					_apply_additive_recoil_kick(_recoil_kick)
				smooth_rate = 14.0
			else:
				_play_native_anim(aim_name)
				anim_player.advance(delta)
				smooth_rate = 11.5
			if _recoil_kick > 0.2:
				current_anim_label = "Disparando!"
			elif _turn_in_place_hold > 0.0 and turn_anim != "":
				current_anim_label = "Girando Mira (Passos)"
			else:
				current_anim_label = "FOCO CRÍTICO!" if aim_focus >= FOCUS_CRIT_THRESHOLD else "Focando Mira..."
		else:
			var idle_name := _longgun_idle_anim_name if (long_gun and _longgun_idle_anim_name != "") else (_knife_idle_anim_name if (is_using_knife() and _knife_idle_anim_name != "") else _idle_anim_name)
			_play_native_anim(idle_name)
			anim_player.advance(delta)
			smooth_rate = 10.5
			current_anim_label = "Pronta (%s)" % String(get_current_weapon_data().get("name", "")) if (long_gun or is_using_knife()) else ("Parada (%s)" % get_health_state_label())

	_apply_custom_bone_offsets(_active_anim)
	_smooth_skeleton_pose(delta, smooth_rate)


func _check_step_sfx(p_min: float, p_max: float, vol_off: float, noise_m: float = NOISE_WALK_M, noise_int: float = 0.35, tag: String = "step") -> void:
	var alen := maxf(anim_player.current_animation_length, 0.1)
	var phase := (anim_player.current_animation_position / alen) * TAU
	var half := 0 if phase < PI else 1
	if half != _step_half_prev:
		_step_half_prev = half
		_play_sfx(_sfx_step, p_min, p_max, vol_off)
		emit_noise(noise_m, noise_int, tag)


func get_head_world_y() -> float:
	if skeleton and _head_idx >= 0:
		return skeleton.to_global(skeleton.get_bone_global_pose(_head_idx).origin).y
	return 1.5


func is_corpse_on_floor() -> bool:
	return is_dead and _death_anim_time >= 0.92


func get_corpse_torso_world_pos() -> Vector3:
	if skeleton:
		if _spine2_idx >= 0 and _hips_idx >= 0:
			var p_chest := skeleton.to_global(skeleton.get_bone_global_pose(_spine2_idx).origin)
			var p_hips := skeleton.to_global(skeleton.get_bone_global_pose(_hips_idx).origin)
			var mid := (p_chest + p_hips) * 0.5
			return Vector3(mid.x, 0.0, mid.z)
		var idx := _spine2_idx if _spine2_idx >= 0 else _hips_idx
		if idx >= 0:
			var p := skeleton.to_global(skeleton.get_bone_global_pose(idx).origin)
			return Vector3(p.x, 0.0, p.z)
	return Vector3(global_position.x, 0.0, global_position.z)


func spawn_corpse_eat_fx(world_pos: Vector3) -> void:
	_spawn_impact_sparks(world_pos, Vector3.UP, true)
	_play_sfx(_sfx_bite, 0.82, 0.96, -2.0)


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
		"has_aim_cone": aim_cone_rig != null,
		"has_pistol": pistol_node != null,
		"weapons_loaded": _weapon_meshes.size(),
		"weapon_ids": _weapon_meshes.keys(),
		"current_weapon": current_weapon_id,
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
		"reload_anim": _reload_anim_name,
		"hit_bite_anim": _hit_bite_anim_name,
		"death_fall_anim": _death_fall_anim_name,
		"longgun_idle_anim": _longgun_idle_anim_name,
		"longgun_aim_anim": _longgun_aim_anim_name,
		"aim_turn_left_anim": _aim_turn_left_anim_name,
		"aim_turn_right_anim": _aim_turn_right_anim_name,
		"grab_struggle_anim": _grab_struggle_anim_name,
		"shove_push_anim": _shove_push_anim_name,
		"knife_idle_anim": _knife_idle_anim_name,
		"knife_slash1_anim": _knife_slash1_anim_name,
		"knife_slash2_anim": _knife_slash2_anim_name,
		"crouch_knife_idle_anim": _crouch_knife_idle_anim_name,
		"crouch_knife_slash_anim": _crouch_knife_slash_anim_name,
		"has_belt_knife": belt_knife_node != null,
	}
