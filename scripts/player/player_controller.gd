class_name PlayerController
extends CharacterBody3D

## Prefab-style third-person player controller.
## Consumes InputState from PlayerInput (decoupled for co-op) and fires via CombatAuthority.
## Swap placeholder meshes inside Visuals/ with your custom 3D character model.

signal health_changed(current_hp: float, max_hp: float)
signal player_hurt(amount: float)
signal player_died(player_id: int)

@export_group("Identity & Character")
@export var player_id: int = 1
@export var character_data: CharacterData
@export var playable_characters: Array[CharacterData] = []

@export_group("Movement")
@export_range(1.0, 25.0, 0.5) var move_speed: float = 8.5
@export_range(5.0, 30.0, 0.5) var sprint_speed: float = 13.0
@export_range(5.0, 100.0, 1.0) var acceleration: float = 48.0
@export_range(5.0, 100.0, 1.0) var deceleration: float = 40.0
@export_range(0.0, 25.0, 0.5) var air_acceleration: float = 12.0
@export_range(0.0, 10.0, 0.1) var air_drag: float = 0.6
@export_range(1.0, 20.0, 0.5) var jump_velocity: float = 6.8
@export_range(5.0, 50.0, 0.5) var gravity: float = 20.0
@export_range(1.0, 30.0, 0.5) var turn_speed: float = 16.0

@export_group("Jett Dash & Sprint")
@export_range(10.0, 50.0, 0.5) var dash_speed: float = 26.0
@export_range(0.06, 0.4, 0.01) var dash_duration: float = 0.16
@export_range(0.2, 6.0, 0.1) var dash_cooldown: float = 1.6
@export var dash_dust_config: DustBurstConfig
@export var dash_sfx: AudioStream
@export_range(-24.0, 6.0, 0.5) var dash_sfx_volume_db: float = -2.0
@export_range(0.0, 0.25, 0.01) var dash_sfx_pitch_variance: float = 0.06
@export var dash_stretch_scale: Vector3 = Vector3(0.84, 0.9, 1.24)

@export_group("References")
@export var combat_authority_path: NodePath
@export var vfx_pool_path: NodePath

@export_group("Jump & Land VFX")
@export var jump_dust_config: DustBurstConfig
@export var land_dust_config: DustBurstConfig
@export var run_dust_config: DustBurstConfig
@export_range(0.04, 0.6, 0.01) var run_dust_interval: float = 0.13
@export_range(0.5, 15.0, 0.5) var run_dust_min_speed: float = 3.2

@export_group("Jump & Land SFX")
@export var jump_sfx: AudioStream
@export var land_sfx: AudioStream
@export_range(-24.0, 6.0, 0.5) var jump_sfx_volume_db: float = -3.0
@export_range(-24.0, 6.0, 0.5) var land_sfx_volume_db: float = -5.0
@export_range(0.5, 2.0, 0.02) var jump_sfx_base_pitch: float = 1.04
@export_range(0.5, 2.0, 0.02) var land_sfx_base_pitch: float = 0.88
@export_range(0.0, 0.35, 0.01) var sfx_pitch_variance: float = 0.08

@export_group("Air & Knockback Wind SFX")
@export var air_wind_sfx: AudioStream
@export_range(4.0, 20.0, 0.5) var air_wind_min_speed: float = 9.5
@export_range(12.0, 40.0, 0.5) var air_wind_max_speed: float = 24.0
@export_range(-30.0, 6.0, 0.5) var air_wind_max_volume_db: float = -4.0

@export_group("Damage & Protection")
@export var hurt_sfx: AudioStream
@export_range(-24.0, 6.0, 0.5) var hurt_sfx_volume_db: float = -2.0

@export_group("Skill SFX (M2 Nade & R Ultimate)")
@export var nade_sfx: AudioStream
@export var ultimate_sfx: AudioStream
@export_range(-24.0, 6.0, 0.5) var skill_sfx_volume_db: float = -2.0

@export_group("Squash & Stretch")
@export var enable_squash_stretch: bool = true
@export var jump_stretch_scale: Vector3 = Vector3(0.84, 1.22, 0.84)
@export var land_squash_scale: Vector3 = Vector3(1.22, 0.78, 1.22)
@export_range(2.0, 30.0, 0.5) var squash_recover_speed: float = 14.0

@onready var _visuals: Node3D = $Visuals
@onready var _player_input: PlayerInput = $PlayerInput
@onready var _gun: GunController = $Visuals/WeaponMount/Gun
@onready var _camera_rig: CameraRig = $CameraRig
@onready var _trinket_loadout: TrinketLoadout = $TrinketLoadout
@onready var _jump_sfx_player: AudioStreamPlayer3D = $JumpSfxPlayer
@onready var _land_sfx_player: AudioStreamPlayer3D = $LandSfxPlayer
@onready var _air_wind_sfx_player: AudioStreamPlayer3D = $AirWindSfxPlayer
@onready var _dash_sfx_player: AudioStreamPlayer3D = $DashSfxPlayer
@onready var _hurt_sfx_player: AudioStreamPlayer3D = $HurtSfxPlayer
@onready var _nade_sfx_player: AudioStreamPlayer3D = $NadeSfxPlayer
@onready var _ult_sfx_player: AudioStreamPlayer3D = $UltSfxPlayer
@onready var _motion_trail: MotionTrail = $MotionTrail

var _combat_authority: CombatAuthority = null
var _vfx_pool: VfxPool = null
var _was_on_floor: bool = true
var _air_time: float = 0.0
var _run_dust_timer: float = 0.0
var _knockback_grace_timer: float = 0.0
var _dash_timer: float = 0.0
var _dash_cooldown_timer: float = 0.0
var _dash_charges: int = 1
var _dash_elapsed: float = 0.0
var _dash_carpet_bomb_timer: float = 0.0
var _dash_has_explode: bool = false
var _dash_has_zigzag: bool = false
var _dash_has_poison: bool = false
var _dash_has_ignite: bool = false
var _dash_has_vortex: bool = false
var _dash_has_echo: bool = false
var _dash_start_pos: Vector3 = Vector3.ZERO
var _dash_trail_tick: float = 0.0
var _dash_explode_radius: float = 3.2
var _dash_explode_damage: float = 20.0
var _dash_active_speed: float = 26.0

# Pre-allocated Mirage-style Shadow Clones (6 clones) + Dash/Ult Hologram Clone (zero runtime allocations!)
var _shadow_clones: Array[MeshInstance3D] = []
var _ult_clone: MeshInstance3D = null
var _ult_clone_timer: float = 0.0
var _ult_clone_tick: float = 0.0
var _dash_clone: MeshInstance3D = null
var _dash_clone_timer: float = 0.0
var _dash_clone_vel: Vector3 = Vector3.ZERO
var _secondary_cooldown_timer: float = 0.0
var _secondary_charges: int = 1
var _max_secondary_charges: int = 1
var _ult_cooldown_multiplier: float = 1.0
var _ult_duration_bonus: float = 0.0
var _m2_cooldown_multiplier: float = 1.0
var _ultimate_cooldown_timer: float = 0.0
var _ultimate_active_timer: float = 0.0
var _ultimate_tick_timer: float = 0.0
var _melee_cooldown_timer: float = 0.0
var _dash_direction: Vector3 = Vector3.FORWARD
var _is_sprinting: bool = false
var _sprint_aug_elapsed: float = 0.0
var _sprint_trail_timer: float = 0.0
var _sprint_mine_timer: float = 0.0
var _sprint_vortex_timer: float = 0.0
var _current_visual_scale: Vector3 = Vector3.ONE
var _body_mesh: MeshInstance3D = null
var _character_index: int = 0
var max_health: float = 100.0
var current_health: float = 100.0
var last_damage_source: String = "Unknown"
var god_mode: bool = false
var _hit_invuln_timer: float = 0.0
var _is_dead: bool = false

# Passive PlayerAugment bonuses (Health, Speed, Armor, Haste)
var _augment_levels: Dictionary = {} # StringName -> int
var _augment_defs: Dictionary = {} # StringName -> PlayerAugment
var _base_max_health: float = 100.0
var _base_move_speed: float = 8.5
var _base_sprint_speed: float = 13.0
var _base_dash_cooldown: float = 1.6
var armor_damage_reduction: float = 0.0
var fire_rate_multiplier: float = 1.0
var hp_regen_per_second: float = 0.0

# Biome environmental physics multipliers (driven by HoloArenaController, reset on biome shift / restart)
var floor_traction_multiplier: float = 1.0
var biome_speed_multiplier: float = 1.0
var biome_gravity_multiplier: float = 1.0


func _ready() -> void:
	_body_mesh = get_node_or_null("Visuals/BodyMesh") as MeshInstance3D
	_apply_character_data()
	if not combat_authority_path.is_empty():
		_combat_authority = get_node_or_null(combat_authority_path) as CombatAuthority
	if _combat_authority != null and _trinket_loadout != null:
		_combat_authority.register_player_loadout(player_id, _trinket_loadout)
	if _combat_authority != null:
		_combat_authority.explosion_resolved.connect(_on_explosion_resolved)
	if _gun != null:
		_gun.shot_fired.connect(_on_gun_shot_fired)
	if not vfx_pool_path.is_empty():
		_vfx_pool = get_node_or_null(vfx_pool_path) as VfxPool

	if _jump_sfx_player != null:
		_jump_sfx_player.stream = jump_sfx
	if _land_sfx_player != null:
		_land_sfx_player.stream = land_sfx
	if _air_wind_sfx_player != null:
		_air_wind_sfx_player.stream = air_wind_sfx if air_wind_sfx != null else PlaceholderSfx.create_air_wind_loop()
	if _dash_sfx_player != null:
		_dash_sfx_player.stream = dash_sfx if dash_sfx != null else PlaceholderSfx.create_dash_sfx()
	if _hurt_sfx_player != null:
		_hurt_sfx_player.stream = hurt_sfx if hurt_sfx != null else PlaceholderSfx.create_hurt_sfx()
	if _nade_sfx_player != null:
		_nade_sfx_player.stream = nade_sfx if nade_sfx != null else PlaceholderSfx.create_nade_throw_sfx()
	if _ult_sfx_player != null:
		_ult_sfx_player.stream = ultimate_sfx if ultimate_sfx != null else PlaceholderSfx.create_ult_spin_sfx()
	_preallocate_hologram_clones()


func _preallocate_hologram_clones() -> void:
	var holo_mat: StandardMaterial3D = StandardMaterial3D.new()
	holo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	holo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	holo_mat.albedo_color = Color(0.35, 0.9, 1.0, 0.55)

	var cap: CapsuleMesh = CapsuleMesh.new()
	cap.radius = 0.4
	cap.height = 1.8

	for i: int in range(6):
		var clone: MeshInstance3D = MeshInstance3D.new()
		clone.mesh = cap
		clone.material_override = holo_mat
		clone.visible = false
		clone.top_level = true
		clone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(clone)
		_shadow_clones.append(clone)

	_ult_clone = MeshInstance3D.new()
	_ult_clone.mesh = cap
	_ult_clone.material_override = holo_mat
	_ult_clone.visible = false
	_ult_clone.top_level = true
	_ult_clone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ult_clone)

	_dash_clone = MeshInstance3D.new()
	_dash_clone.mesh = cap
	_dash_clone.material_override = holo_mat
	_dash_clone.visible = false
	_dash_clone.top_level = true
	_dash_clone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dash_clone)


func set_combat_authority(authority: CombatAuthority) -> void:
	_combat_authority = authority


func _unhandled_input(_event: InputEvent) -> void:
	# Melee class swap hidden for now while focusing on Pistolero.
	pass


func _physics_process(delta: float) -> void:
	if _is_dead or _player_input == null:
		return

	# Void fall-off safety net: snap safely back onto the circular arena if ever blasted over the rim!
	if global_position.y < -8.0:
		global_position = Vector3(0.0, 2.5, 6.0)
		velocity = Vector3.ZERO

	var base_m2_cd: float = (character_data.secondary_cooldown if character_data != null else 4.0) * _m2_cooldown_multiplier
	if _secondary_charges < _max_secondary_charges:
		if _secondary_cooldown_timer > 0.0:
			_secondary_cooldown_timer = maxf(0.0, _secondary_cooldown_timer - delta)
		if _secondary_cooldown_timer <= 0.0:
			_secondary_charges = mini(_max_secondary_charges, _secondary_charges + 1)
			if _secondary_charges < _max_secondary_charges:
				_secondary_cooldown_timer = base_m2_cd
	else:
		_secondary_charges = _max_secondary_charges
		_secondary_cooldown_timer = 0.0
	if _ultimate_cooldown_timer > 0.0:
		_ultimate_cooldown_timer = maxf(0.0, _ultimate_cooldown_timer - delta)
	if _melee_cooldown_timer > 0.0:
		_melee_cooldown_timer = maxf(0.0, _melee_cooldown_timer - delta)
	if _hit_invuln_timer > 0.0:
		_hit_invuln_timer = maxf(0.0, _hit_invuln_timer - delta)
		if _visuals != null:
			# Clear visual i-frame blink so player sees damage protection is active.
			_visuals.visible = int(_hit_invuln_timer * 18.0) % 2 == 0 or _hit_invuln_timer <= 0.0
	elif _visuals != null and not _visuals.visible:
		_visuals.visible = true

	if hp_regen_per_second > 0.0 and current_health < max_health:
		heal(hp_regen_per_second * delta)

	var input_state: InputState = _player_input.poll_input()
	_simulate_movement(delta, input_state)
	_simulate_aim_and_fire(delta, input_state)
	_update_squash_stretch(delta)
	_update_air_wind_sfx(delta)
	_update_hologram_clones(delta, input_state)
	if _camera_rig != null:
		var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
		_camera_rig.update_speed_fov(delta, horiz_speed)


func _simulate_movement(delta: float, input_state: InputState) -> void:
	var on_floor_before: bool = is_on_floor()
	var jumped_this_frame: bool = false

	var max_dash_charges: int = _get_max_dash_charges()
	if _dash_charges < max_dash_charges:
		if _dash_cooldown_timer > 0.0:
			_dash_cooldown_timer = maxf(0.0, _dash_cooldown_timer - delta)
		if _dash_cooldown_timer <= 0.0:
			_dash_charges = mini(max_dash_charges, _dash_charges + 1)
			if _dash_charges < max_dash_charges:
				_dash_cooldown_timer = dash_cooldown
	else:
		_dash_charges = max_dash_charges
		_dash_cooldown_timer = 0.0

	# Convert 2D move axis into world-space direction relative to camera yaw.
	var cam_basis: Basis = Basis(Vector3.UP, input_state.camera_yaw)
	var desired_dir: Vector3 = (cam_basis.x * input_state.move_axis.x) + (cam_basis.z * input_state.move_axis.y)
	desired_dir.y = 0.0
	var has_move_input: bool = desired_dir.length_squared() > 0.0001
	if has_move_input:
		desired_dir = desired_dir.normalized()

	# Trigger Jett / Waylay-style directional dash on Shift press when a charge is ready!
	if input_state.dash_just_pressed and _dash_charges > 0 and _dash_timer <= 0.0:
		var dash_dir: Vector3 = desired_dir if has_move_input else -cam_basis.z
		dash_dir.y = 0.0
		_dash_direction = dash_dir.normalized() if dash_dir.length_squared() > 0.0001 else Vector3.FORWARD
		_dash_charges -= 1
		if _dash_cooldown_timer <= 0.0:
			_dash_cooldown_timer = dash_cooldown
		_begin_augmented_dash()

	if _dash_timer > 0.0:
		_dash_timer -= delta
		_dash_elapsed += delta
		_is_sprinting = input_state.sprint_held

		var dash_vel: Vector3 = _dash_direction * _dash_active_speed
		# Dash + Zigzag: Flash-style rapid insta-dodge lateral weave!
		if _dash_has_zigzag:
			var right_axis: Vector3 = _dash_direction.cross(Vector3.UP).normalized()
			dash_vel += right_axis * (sin(_dash_elapsed * 44.0) * 18.0)

		velocity.x = dash_vel.x
		velocity.z = dash_vel.z
		velocity.y = 0.0
		if _motion_trail != null:
			_motion_trail.force_emit = true
		move_and_slide()

		# Dash + Explode (Carpet Bomb), Poison (Floor Trail), Ignite (Burn Collided), Vortex (Drag Back to Start)!
		_dash_trail_tick -= delta
		if _dash_trail_tick <= 0.0 and _combat_authority != null:
			_dash_trail_tick = 0.06
			if _dash_has_explode:
				_combat_authority.trigger_dash_carpet_bomb(player_id, global_position + Vector3(0.0, 0.5, 0.0), _dash_explode_radius, _dash_explode_damage)
			if _dash_has_poison:
				_combat_authority.spawn_hazard_zone(1, global_position, 2.4, 3.2, 6.0, 0.2, 0, 2.4)
			if _dash_has_ignite and _combat_authority.enemy_pool != null:
				_combat_authority.enemy_pool.apply_aoe_status(global_position, 2.5, 11.0, 3.2, 0, 0.0, 0.0, 0.0, 0)
			if _dash_has_vortex and _combat_authority.enemy_pool != null:
				# Drag enemies hit along the dash back toward the initial dash location!
				_combat_authority.enemy_pool.apply_vortex_pull(_dash_start_pos, 4.5, 22.0, 0.5, 1.0, false, 6.0)

		if _dash_timer <= 0.0:
			if _dash_has_explode and _combat_authority != null:
				_combat_authority.trigger_dash_carpet_bomb(player_id, global_position + Vector3(0.0, 0.5, 0.0), _dash_explode_radius * 1.15, _dash_explode_damage * 1.2)
			if _dash_has_echo and _dash_clone != null:
				# Dash + Echo: hologram clone dashes right after you from the same start location!
				_dash_clone.global_position = _dash_start_pos + Vector3(0.0, 0.9, 0.0)
				_dash_clone.visible = true
				_dash_clone_vel = _dash_direction * _dash_active_speed
				_dash_clone_timer = dash_duration * 1.1
			var exit_speed: float = sprint_speed if input_state.sprint_held else move_speed
			velocity.x = _dash_direction.x * exit_speed
			velocity.z = _dash_direction.z * exit_speed
			if _motion_trail != null:
				_motion_trail.force_emit = false
		_was_on_floor = is_on_floor()
		return

	if _motion_trail != null:
		_motion_trail.force_emit = false

	if not on_floor_before:
		velocity.y -= (gravity * biome_gravity_multiplier) * delta
		_air_time += delta
	elif input_state.jump_just_pressed:
		velocity.y = jump_velocity
		jumped_this_frame = true
		_air_time = 0.0
		_trigger_jump_feedback()

	if _knockback_grace_timer > 0.0:
		_knockback_grace_timer -= delta

	_is_sprinting = input_state.sprint_held and has_move_input
	var current_max_speed: float = (sprint_speed if _is_sprinting else move_speed) * biome_speed_multiplier
	var target_vx: float = desired_dir.x * current_max_speed
	var target_vz: float = desired_dir.z * current_max_speed

	if on_floor_before and _knockback_grace_timer <= 0.0:
		var rate: float = (acceleration if has_move_input else deceleration) * floor_traction_multiplier
		velocity.x = move_toward(velocity.x, target_vx, rate * delta)
		velocity.z = move_toward(velocity.z, target_vz, rate * delta)
	else:
		# Airborne or just launched by knockback: preserve horizontal momentum all the way through the arc!
		if has_move_input:
			var horiz: Vector2 = Vector2(velocity.x, velocity.z)
			var wish: Vector2 = Vector2(desired_dir.x, desired_dir.z)
			var current_proj: float = horiz.dot(wish)
			var add_speed: float = clampf(current_max_speed - current_proj, 0.0, air_acceleration * delta)
			velocity.x += desired_dir.x * add_speed
			velocity.z += desired_dir.z * add_speed
		if air_drag > 0.0:
			var drag_factor: float = maxf(0.0, 1.0 - air_drag * delta)
			velocity.x *= drag_factor
			velocity.z *= drag_factor

	move_and_slide()

	var on_floor_now: bool = is_on_floor()
	if not jumped_this_frame and not _was_on_floor and on_floor_now and _air_time >= 0.08:
		_trigger_land_feedback()
	if on_floor_now:
		_air_time = 0.0
		var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
		if horiz_speed >= run_dust_min_speed and _vfx_pool != null and run_dust_config != null:
			_run_dust_timer -= delta
			if _run_dust_timer <= 0.0:
				_vfx_pool.spawn_dust_ring(global_position, run_dust_config)
				_run_dust_timer = run_dust_interval
		else:
			_run_dust_timer = 0.0

		if _is_sprinting and horiz_speed >= 3.0:
			_step_sprint_augments(delta)
		else:
			_sprint_aug_elapsed = 0.0
			_sprint_trail_timer = 0.0
			_sprint_mine_timer = 0.0
			_sprint_vortex_timer = 0.0
	_was_on_floor = on_floor_now


func _step_sprint_augments(delta: float) -> void:
	if _trinket_loadout == null or _combat_authority == null:
		return
	var shift_augs: Array[TrinketEffect] = _trinket_loadout.get_skill_augments(TrinketLoadout.SkillIndex.SHIFT)
	if shift_augs.is_empty():
		return
	var shift_lvs: Array[int] = _trinket_loadout.get_skill_levels(TrinketLoadout.SkillIndex.SHIFT)

	var line_count: int = 1
	var width_mult: float = 1.0
	var zz_amp: float = 0.0
	var zz_freq: float = 10.0

	var has_ignite: bool = false
	var ignite_lv: int = 1
	var ignite_evolved: bool = false
	var has_poison: bool = false
	var poison_lv: int = 1
	var has_explode: bool = false
	var explode_lv: int = 1
	var has_vortex: bool = false
	var vortex_lv: int = 1

	for i: int in range(shift_augs.size()):
		var aug: TrinketEffect = shift_augs[i]
		if aug == null:
			continue
		var lv: int = shift_lvs[i] if i < shift_lvs.size() else 1
		if aug is TrinketTwin:
			line_count = maxi(line_count, (aug as TrinketTwin).get_effective_split_count(lv))
		elif aug is TrinketEnlarge:
			width_mult *= (aug as TrinketEnlarge).get_effective_multiplier(lv)
		elif aug is TrinketZigzag:
			zz_amp = maxf(zz_amp, 1.35 + 0.25 * float(maxi(0, lv - 1)))
			zz_freq = maxf(zz_freq, 11.0 + 1.0 * float(maxi(0, lv - 1)))
		elif aug is TrinketIgnite:
			has_ignite = true
			ignite_lv = lv
			ignite_evolved = aug.is_evolved(lv)
		elif aug is TrinketPoison:
			has_poison = true
			poison_lv = lv
		elif aug is TrinketExplode:
			has_explode = true
			explode_lv = lv
		elif aug is TrinketVortex:
			has_vortex = true
			vortex_lv = lv

	if not (has_ignite or has_poison or has_explode or has_vortex):
		return

	_sprint_aug_elapsed += delta
	var move_fwd: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	move_fwd = move_fwd.normalized() if move_fwd.length_squared() > 0.01 else Vector3.FORWARD
	var right_axis: Vector3 = move_fwd.cross(Vector3.UP).normalized()
	var back_origin: Vector3 = global_position - move_fwd * 0.9
	var zz_offset: float = sin(_sprint_aug_elapsed * zz_freq) * zz_amp if zz_amp > 0.01 else 0.0

	# 1. Sprint Fire Trail (Ignite) & Poison Trail (Poison): Lv.1 starts small at 1 DPS, scales width, length & DPS!
	if has_ignite or has_poison:
		_sprint_trail_timer -= delta
		if _sprint_trail_timer <= 0.0:
			_sprint_trail_timer = 0.18
			var line_spacing: float = maxf(1.3, 1.35 * width_mult)
			for line_i: int in range(line_count):
				var lateral: float = (float(line_i) - float(line_count - 1) * 0.5) * line_spacing + zz_offset
				var spawn_pos: Vector3 = back_origin + right_axis * lateral
				if has_ignite:
					var fire_dps: float = 22.0 if ignite_evolved else (1.0 + 1.5 * float(maxi(0, ignite_lv - 1)))
					var fire_rad: float = (0.85 + 0.22 * float(maxi(0, ignite_lv - 1))) * width_mult
					var fire_dur: float = 1.6 + 0.35 * float(maxi(0, ignite_lv - 1))
					_combat_authority.spawn_hazard_zone(2, spawn_pos, fire_rad, fire_dur, fire_dps, 0.0, 8 if ignite_evolved else 0, fire_rad)
				if has_poison:
					var psn_dps: float = 1.0 + 1.2 * float(maxi(0, poison_lv - 1))
					var psn_rad: float = (0.85 + 0.22 * float(maxi(0, poison_lv - 1))) * width_mult
					var psn_dur: float = 1.8 + 0.35 * float(maxi(0, poison_lv - 1))
					_combat_authority.spawn_hazard_zone(1, spawn_pos, psn_rad, psn_dur, psn_dps, 0.18, 0, psn_rad)

	# 2. Sprint Mini-Landmines (Explode): drops proximity mines behind you (combos with Twin, Zigzag & Enlarge!)
	if has_explode:
		_sprint_mine_timer -= delta
		if _sprint_mine_timer <= 0.0:
			_sprint_mine_timer = 0.48
			var mine_spacing: float = maxf(1.5, 1.55 * width_mult)
			var mine_rad: float = (1.85 + 0.24 * float(maxi(0, explode_lv - 1))) * width_mult
			var mine_dmg: float = 5.0 + 2.5 * float(maxi(0, explode_lv - 1))
			for line_i: int in range(line_count):
				var lateral: float = (float(line_i) - float(line_count - 1) * 0.5) * mine_spacing + zz_offset
				var spawn_pos: Vector3 = back_origin + right_axis * lateral
				_combat_authority.spawn_landmine(player_id, spawn_pos, mine_rad, mine_dmg, 8.0)

	# 3. Sprint Vacuum (Vortex): risky curse/synergy — keeps dragging nearby enemies toward you while sprinting!
	if has_vortex and _combat_authority.enemy_pool != null:
		_sprint_vortex_timer -= delta
		if _sprint_vortex_timer <= 0.0:
			_sprint_vortex_timer = 0.22
			var pull_rad: float = (8.5 + 1.0 * float(maxi(0, vortex_lv - 1))) * width_mult
			var pull_str: float = 8.5 + 1.2 * float(maxi(0, vortex_lv - 1))
			_combat_authority.enemy_pool.apply_vortex_pull(global_position, pull_rad, pull_str, 0.0, 0.0, false, 0.0)


func _get_max_dash_charges() -> int:
	if _trinket_loadout == null:
		return 1
	var shift_augs: Array[TrinketEffect] = _trinket_loadout.get_skill_augments(TrinketLoadout.SkillIndex.SHIFT)
	var shift_lvs: Array[int] = _trinket_loadout.get_skill_levels(TrinketLoadout.SkillIndex.SHIFT)
	var charges: int = 1
	for i: int in range(shift_augs.size()):
		if shift_augs[i] is TrinketTwin:
			var lv: int = shift_lvs[i] if i < shift_lvs.size() else 1
			charges = maxi(charges, (shift_augs[i] as TrinketTwin).get_effective_split_count(lv))
	return charges


func _begin_augmented_dash() -> void:
	_dash_elapsed = 0.0
	_dash_start_pos = global_position
	_dash_trail_tick = 0.05
	_dash_carpet_bomb_timer = 0.06
	_dash_has_explode = false
	_dash_has_zigzag = false
	_dash_has_poison = false
	_dash_has_ignite = false
	_dash_has_vortex = false
	_dash_has_echo = false
	_dash_explode_radius = 3.0
	_dash_explode_damage = 20.0
	_dash_active_speed = dash_speed
	var eff_duration: float = dash_duration

	if _trinket_loadout != null:
		var shift_augs: Array[TrinketEffect] = _trinket_loadout.get_skill_augments(TrinketLoadout.SkillIndex.SHIFT)
		var shift_lvs: Array[int] = _trinket_loadout.get_skill_levels(TrinketLoadout.SkillIndex.SHIFT)
		for i: int in range(shift_augs.size()):
			var aug: TrinketEffect = shift_augs[i]
			if aug == null:
				continue
			var lv: int = shift_lvs[i] if i < shift_lvs.size() else 1
			if aug is TrinketEnlarge:
				var mult: float = (aug as TrinketEnlarge).get_effective_multiplier(lv)
				eff_duration *= clampf(mult, 1.15, 2.2)
				_dash_active_speed *= 1.15
				_dash_explode_radius *= mult
			elif aug is TrinketZigzag:
				_dash_has_zigzag = true
				_hit_invuln_timer = maxf(_hit_invuln_timer, eff_duration + 0.3)
			elif aug is TrinketExplode:
				var exp_tr: TrinketExplode = aug as TrinketExplode
				_dash_has_explode = true
				_dash_explode_radius = maxf(_dash_explode_radius, (exp_tr.blast_radius * 0.72) + 0.25 * float(maxi(0, lv - 1)))
				_dash_explode_damage = 6.0 + 2.5 * float(maxi(0, lv - 1))
			elif aug is TrinketPoison:
				_dash_has_poison = true
			elif aug is TrinketIgnite:
				_dash_has_ignite = true
			elif aug is TrinketVortex:
				_dash_has_vortex = true
			elif aug is TrinketEcho:
				_dash_has_echo = true

	_dash_timer = eff_duration
	_trigger_dash_feedback()

	if _dash_has_explode and _combat_authority != null:
		_combat_authority.trigger_dash_carpet_bomb(player_id, global_position + Vector3(0.0, 0.5, 0.0), _dash_explode_radius, _dash_explode_damage)


func _trigger_dash_feedback() -> void:
	if _vfx_pool != null and dash_dust_config != null:
		_vfx_pool.spawn_dust_ring(global_position, dash_dust_config)
	if _combat_authority != null:
		_combat_authority.trigger_dash_augments(player_id, global_position, _dash_direction, TrinketLoadout.SkillIndex.SHIFT)

	if _dash_sfx_player != null:
		if dash_sfx != null and _dash_sfx_player.stream != dash_sfx:
			_dash_sfx_player.stream = dash_sfx
		if _dash_sfx_player.stream != null:
			_dash_sfx_player.volume_db = dash_sfx_volume_db
			_dash_sfx_player.pitch_scale = 1.0 + randf_range(-dash_sfx_pitch_variance, dash_sfx_pitch_variance)
			_dash_sfx_player.play()

	if _camera_rig != null:
		_camera_rig.add_trauma(0.14)

	if enable_squash_stretch:
		_current_visual_scale = dash_stretch_scale
		if _visuals != null:
			_visuals.scale = _current_visual_scale


func _trigger_jump_feedback() -> void:
	if _vfx_pool != null and jump_dust_config != null:
		_vfx_pool.spawn_dust_ring(global_position, jump_dust_config)

	if _jump_sfx_player != null and _jump_sfx_player.stream != null:
		_jump_sfx_player.volume_db = jump_sfx_volume_db
		_jump_sfx_player.pitch_scale = jump_sfx_base_pitch + randf_range(-sfx_pitch_variance, sfx_pitch_variance)
		_jump_sfx_player.play()

	if enable_squash_stretch:
		_current_visual_scale = jump_stretch_scale
		if _visuals != null:
			_visuals.scale = _current_visual_scale


func _trigger_land_feedback() -> void:
	if _vfx_pool != null and land_dust_config != null:
		_vfx_pool.spawn_dust_ring(global_position, land_dust_config)

	if _land_sfx_player != null and _land_sfx_player.stream != null:
		_land_sfx_player.volume_db = land_sfx_volume_db
		_land_sfx_player.pitch_scale = land_sfx_base_pitch + randf_range(-sfx_pitch_variance, sfx_pitch_variance)
		_land_sfx_player.play()

	if enable_squash_stretch:
		_current_visual_scale = land_squash_scale
		if _visuals != null:
			_visuals.scale = _current_visual_scale


func _update_squash_stretch(delta: float) -> void:
	if not enable_squash_stretch or _visuals == null:
		return
	var weight: float = minf(1.0, squash_recover_speed * delta)
	_current_visual_scale = _current_visual_scale.lerp(Vector3.ONE, weight)
	_visuals.scale = _current_visual_scale


func _simulate_aim_and_fire(delta: float, input_state: InputState) -> void:
	var cam_forward: Vector3 = -Basis(Vector3.UP, input_state.camera_yaw).z
	var is_melee: bool = character_data != null and character_data.kit_type == CharacterData.KitType.BLADEMASTER

	# --- R: Ultimate (Pistolero = Samira/Reaper 360 Bullet Storm | Echo Cast fires a phantom 360 ring!) ---
	if input_state.ultimate_just_pressed and _ultimate_cooldown_timer <= 0.0 and _ultimate_active_timer <= 0.0:
		var base_ult_dur: float = (character_data.ultimate_duration if character_data != null else 2.2) + _ult_duration_bonus
		var base_ult_cd: float = (character_data.ultimate_cooldown if character_data != null else 12.0) * _ult_cooldown_multiplier
		_ultimate_active_timer = base_ult_dur
		_ultimate_cooldown_timer = maxf(2.0, base_ult_cd)
		_ultimate_tick_timer = 0.0
		if _ult_sfx_player != null:
			if ultimate_sfx != null and _ult_sfx_player.stream != ultimate_sfx:
				_ult_sfx_player.stream = ultimate_sfx
			if _ult_sfx_player.stream != null:
				_ult_sfx_player.volume_db = skill_sfx_volume_db
				_ult_sfx_player.pitch_scale = randf_range(0.96, 1.04)
				_ult_sfx_player.play()
		# Echo on R (Ultimate): Summons a holographic duplicate in front of you that spins & casts Ult with your Augments!
		if _trinket_loadout != null and _ult_clone != null:
			var r_augs: Array[TrinketEffect] = _trinket_loadout.get_skill_augments(TrinketLoadout.SkillIndex.R)
			for aug: TrinketEffect in r_augs:
				if aug is TrinketEcho:
					_ult_clone.global_position = global_position + cam_forward * 3.5 + Vector3(0.0, 0.9, 0.0)
					_ult_clone.visible = true
					_ult_clone_timer = _ultimate_active_timer
					_ult_clone_tick = 0.05
					break
		if _camera_rig != null:
			_camera_rig.add_trauma(0.28)

	if _ultimate_active_timer > 0.0:
		_ultimate_active_timer -= delta
		_ultimate_tick_timer -= delta
		if _visuals != null:
			_visuals.rotation.y += delta * 22.0 # Dramatic Samira/Reaper spin!
		if _ultimate_tick_timer <= 0.0 and _combat_authority != null:
			if is_melee:
				_ultimate_tick_timer = 0.16
				_combat_authority.request_melee_slash(player_id, global_position, cam_forward, 4.6, 360.0, 20.0, TrinketLoadout.SkillIndex.R)
			else:
				_ultimate_tick_timer = 0.09
				var spin_angle: float = _visuals.rotation.y if _visuals != null else randf() * TAU
				var shot_dir: Vector3 = Vector3(-sin(spin_angle), 0.04, -cos(spin_angle)).normalized()
				var opp_dir: Vector3 = -shot_dir
				if _gun != null and _gun.weapon_data != null:
					_combat_authority.request_fire_projectile(player_id, global_position + Vector3(0.0, 1.1, 0.0), shot_dir, _gun.weapon_data, TrinketLoadout.SkillIndex.R)
					_combat_authority.request_fire_projectile(player_id, global_position + Vector3(0.0, 1.1, 0.0), opp_dir, _gun.weapon_data, TrinketLoadout.SkillIndex.R)
					if _gun._shoot_sfx_player != null and _gun._shoot_sfx_player.stream != null:
						_gun._shoot_sfx_player.pitch_scale = randf_range(1.05, 1.25)
						_gun._shoot_sfx_player.play()
		# Echo Cast on Ultimate: when Bullet Storm finishes, unleash a phantom 360 ring echo!
		if _ultimate_active_timer <= 0.0 and _trinket_loadout != null and _combat_authority != null and _gun != null and _gun.weapon_data != null:
			var r_augs: Array[TrinketEffect] = _trinket_loadout.get_skill_augments(TrinketLoadout.SkillIndex.R)
			var r_lvs: Array[int] = _trinket_loadout.get_skill_levels(TrinketLoadout.SkillIndex.R)
			for i: int in range(r_augs.size()):
				if r_augs[i] is TrinketEcho:
					var echoes: int = (r_augs[i] as TrinketEcho).get_echo_count(r_lvs[i] if i < r_lvs.size() else 1)
					var ring_shots: int = 8 * echoes
					for k: int in range(mini(ring_shots, 24)):
						var a: float = (TAU / float(mini(ring_shots, 24))) * float(k)
						var d: Vector3 = Vector3(cos(a), 0.05, sin(a)).normalized()
						_combat_authority.request_fire_projectile(player_id, global_position + Vector3(0.0, 1.1, 0.0), d, _gun.weapon_data, TrinketLoadout.SkillIndex.R, true)
					break
		return

	# --- M2: Secondary Skill (Pistolero = Stacked Nades with Bandolier!) ---
	if input_state.secondary_just_pressed and _secondary_charges > 0 and _combat_authority != null:
		_secondary_charges -= 1
		var m2_cd: float = (character_data.secondary_cooldown if character_data != null else 4.0) * _m2_cooldown_multiplier
		if _secondary_cooldown_timer <= 0.0:
			_secondary_cooldown_timer = maxf(0.6, m2_cd)
		var aim_dir: Vector3 = (input_state.aim_target_point - (global_position + Vector3(0.0, 1.15, 0.0))).normalized()
		if aim_dir.length_squared() < 0.001:
			aim_dir = cam_forward
		if _nade_sfx_player != null:
			if nade_sfx != null and _nade_sfx_player.stream != nade_sfx:
				_nade_sfx_player.stream = nade_sfx
			if _nade_sfx_player.stream != null:
				_nade_sfx_player.volume_db = skill_sfx_volume_db
				_nade_sfx_player.pitch_scale = randf_range(0.92, 1.08)
				_nade_sfx_player.play()
		if is_melee:
			_combat_authority.request_melee_slash(player_id, global_position, cam_forward, 7.2, 110.0, 32.0, TrinketLoadout.SkillIndex.M2)
			if _camera_rig != null:
				_camera_rig.add_trauma(0.22)
		elif _gun != null and _gun.weapon_data != null:
			_combat_authority.request_fire_grenade(player_id, global_position + Vector3(0.0, 1.25, 0.0), aim_dir, _gun.weapon_data, TrinketLoadout.SkillIndex.M2)
			if _camera_rig != null:
				_camera_rig.add_trauma(0.18)

	# --- M1: Primary Attack (Pistolero = Manual Shoot | Blademaster = Auto-Slash when enemies nearby or M1 held) ---
	if is_melee:
		if _melee_cooldown_timer <= 0.0 and _combat_authority != null:
			var enemy_near: bool = _combat_authority.enemy_pool != null and _combat_authority.enemy_pool.find_hit_enemy(global_position, global_position + cam_forward * 4.2, 3.8) >= 0
			if input_state.fire_held or enemy_near:
				_melee_cooldown_timer = 0.36 / maxf(0.2, fire_rate_multiplier)
				_combat_authority.request_melee_slash(player_id, global_position, cam_forward, 4.0, 135.0, 18.0, TrinketLoadout.SkillIndex.M1)
				if _camera_rig != null:
					_camera_rig.add_trauma(0.1)
	elif _gun != null and _combat_authority != null:
		_gun.tick_weapon(delta, player_id, input_state.fire_held, input_state.aim_target_point, cam_forward, _combat_authority, _vfx_pool, fire_rate_multiplier)

	# Rotate character visuals toward locked enemy or camera crosshair.
	if _visuals != null:
		var look_point: Vector3 = input_state.aim_target_point
		if not is_melee and _gun != null and _gun.has_target_in_range and _gun.weapon_data != null and _gun.weapon_data.auto_aim_nearest_enemy:
			look_point = _gun.current_target_position
		var flat_aim: Vector3 = look_point - global_position
		flat_aim.y = 0.0
		if flat_aim.length_squared() > 0.01:
			var target_yaw: float = atan2(-flat_aim.x, -flat_aim.z)
			_visuals.rotation.y = lerp_angle(_visuals.rotation.y, target_yaw, minf(1.0, turn_speed * delta))


func get_gun() -> GunController:
	return _gun


func get_trinket_loadout() -> TrinketLoadout:
	return _trinket_loadout


func is_dashing() -> bool:
	return _dash_timer > 0.0


func is_sprinting() -> bool:
	return _is_sprinting


func get_dash_cooldown_remaining() -> float:
	return _dash_cooldown_timer


func get_skill_display_names() -> PackedStringArray:
	if character_data != null:
		return PackedStringArray([
			character_data.skill_m1_name,
			character_data.skill_m2_name,
			character_data.skill_shift_name,
			character_data.skill_r_name
		])
	return PackedStringArray(["Shoot", "Nade", "Dash", "Storm"])


func get_skill_cooldowns() -> PackedFloat32Array:
	return PackedFloat32Array([
		_melee_cooldown_timer,
		_secondary_cooldown_timer,
		_dash_cooldown_timer,
		_ultimate_cooldown_timer
	])


func _apply_character_data() -> void:
	if character_data != null:
		_base_max_health = character_data.max_health
		_base_move_speed = character_data.move_speed
		_base_sprint_speed = character_data.sprint_speed
		dash_speed = character_data.dash_speed
		_base_dash_cooldown = character_data.dash_cooldown
	else:
		_base_max_health = 100.0
		_base_move_speed = 8.5
		_base_sprint_speed = 13.0
		_base_dash_cooldown = 1.6

	_augment_levels.clear()
	_augment_defs.clear()
	armor_damage_reduction = 0.0
	fire_rate_multiplier = 1.0
	hp_regen_per_second = 0.0
	_ult_cooldown_multiplier = 1.0
	_ult_duration_bonus = 0.0
	_m2_cooldown_multiplier = 1.0
	_max_secondary_charges = 1
	_secondary_charges = 1

	if _body_mesh != null and character_data != null:
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = character_data.body_color
		mat.roughness = 0.65
		_body_mesh.material_override = mat

	if _gun != null:
		_gun.visible = character_data == null or character_data.kit_type == CharacterData.KitType.PISTOLERO

	max_health = _base_max_health
	move_speed = _base_move_speed
	sprint_speed = _base_sprint_speed
	dash_cooldown = _base_dash_cooldown
	current_health = max_health
	_is_dead = false
	_hit_invuln_timer = 0.0
	health_changed.emit(current_health, max_health)


func get_augment_level(augment_id: StringName) -> int:
	return int(_augment_levels.get(augment_id, 0))


func apply_player_augment(aug: PlayerAugment) -> int:
	if aug == null:
		return 0
	var prev_lv: int = get_augment_level(aug.trinket_id)
	var new_lv: int = mini(aug.max_level, prev_lv + 1)
	_augment_levels[aug.trinket_id] = new_lv
	_augment_defs[aug.trinket_id] = aug

	var old_max_hp: float = max_health
	_recalculate_player_stats()
	var hp_gain: float = max_health - old_max_hp
	if hp_gain > 0.0:
		current_health = minf(max_health, current_health + hp_gain)
		health_changed.emit(current_health, max_health)
	return new_lv


func _recalculate_player_stats() -> void:
	var bonus_hp: float = 0.0
	var speed_pct: float = 0.0
	var armor_pct: float = 0.0
	var dash_cd_red: float = 0.0
	var fire_pct: float = 0.0
	var regen: float = 0.0
	var ult_cd_red: float = 0.0
	var ult_dur_add: float = 0.0
	var m2_extra: int = 0
	var m2_cd_red: float = 0.0

	for aug_id: Variant in _augment_levels.keys():
		var lv: int = int(_augment_levels[aug_id])
		var aug: PlayerAugment = _augment_defs.get(aug_id, null) as PlayerAugment
		if aug == null or lv <= 0:
			continue
		var evo_mult: float = 1.35 if aug.is_evolved(lv) else 1.0
		bonus_hp += aug.max_hp_per_level * float(lv) * evo_mult
		speed_pct += aug.move_speed_pct_per_level * float(lv) * evo_mult
		armor_pct += aug.armor_reduction_per_level * float(lv)
		dash_cd_red += aug.dash_cooldown_reduction_per_level * float(lv)
		fire_pct += aug.fire_rate_pct_per_level * float(lv) * evo_mult
		ult_cd_red += aug.ult_cooldown_reduction_per_level * float(lv)
		m2_cd_red += aug.m2_cooldown_reduction_per_level * float(lv)
		if aug.m2_extra_charges_per_2_levels > 0:
			m2_extra += aug.m2_extra_charges_per_2_levels * (1 + int((lv - 1) / 2))
		if aug.is_evolved(lv):
			regen += aug.hp_regen_when_evolved
			ult_dur_add += aug.ult_duration_bonus_evolved

	max_health = _base_max_health + bonus_hp
	move_speed = _base_move_speed * (1.0 + speed_pct)
	sprint_speed = _base_sprint_speed * (1.0 + speed_pct)
	armor_damage_reduction = clampf(armor_pct, 0.0, 0.75)
	dash_cooldown = maxf(0.35, _base_dash_cooldown * (1.0 - clampf(dash_cd_red, 0.0, 0.72)))
	fire_rate_multiplier = 1.0 + fire_pct
	hp_regen_per_second = regen
	_ult_cooldown_multiplier = 1.0 - clampf(ult_cd_red, 0.0, 0.7)
	_ult_duration_bonus = ult_dur_add
	_m2_cooldown_multiplier = 1.0 - clampf(m2_cd_red, 0.0, 0.65)
	_max_secondary_charges = 1 + m2_extra
	_secondary_charges = mini(_max_secondary_charges, maxi(_secondary_charges, 1))


func take_damage(amount: float, knockback_impulse: Vector3 = Vector3.ZERO, source_name: String = "Unknown") -> void:
	if _is_dead or god_mode or _hit_invuln_timer > 0.0 or amount <= 0.0:
		return
	var mitigated: float = maxf(1.0, amount * (1.0 - armor_damage_reduction))
	current_health = maxf(0.0, current_health - mitigated)
	last_damage_source = source_name if not source_name.is_empty() else "Unknown"
	var invuln: float = character_data.hit_invulnerability_seconds if character_data != null else 0.45
	_hit_invuln_timer = invuln
	if knockback_impulse.length_squared() > 0.01:
		apply_knockback(knockback_impulse)
	if _camera_rig != null:
		_camera_rig.add_trauma(0.32)
	if _hurt_sfx_player != null:
		if hurt_sfx != null and _hurt_sfx_player.stream != hurt_sfx:
			_hurt_sfx_player.stream = hurt_sfx
		if _hurt_sfx_player.stream != null:
			_hurt_sfx_player.volume_db = hurt_sfx_volume_db
			_hurt_sfx_player.pitch_scale = randf_range(0.92, 1.08)
			_hurt_sfx_player.play()
	player_hurt.emit(amount)
	health_changed.emit(current_health, max_health)
	if current_health <= 0.0:
		_is_dead = true
		player_died.emit(player_id)


func heal(amount: float) -> float:
	if _is_dead or amount <= 0.0:
		return 0.0
	var before: float = current_health
	current_health = minf(max_health, current_health + amount)
	var gained: float = current_health - before
	if gained > 0.0:
		health_changed.emit(current_health, max_health)
	return gained


func set_biome_physics(traction: float, speed_mult: float, gravity_mult: float) -> void:
	floor_traction_multiplier = clampf(traction, 0.08, 2.0)
	biome_speed_multiplier = clampf(speed_mult, 0.5, 2.0)
	biome_gravity_multiplier = clampf(gravity_mult, 0.4, 2.0)


func reset_for_new_run(spawn_pos: Vector3) -> void:
	global_position = spawn_pos
	velocity = Vector3.ZERO
	_dash_timer = 0.0
	_dash_cooldown_timer = 0.0
	_dash_charges = 1
	_secondary_cooldown_timer = 0.0
	_secondary_charges = 1
	_ultimate_cooldown_timer = 0.0
	_ultimate_active_timer = 0.0
	_melee_cooldown_timer = 0.0
	_knockback_grace_timer = 0.0
	_air_time = 0.0
	_run_dust_timer = 0.0
	_sprint_aug_elapsed = 0.0
	_sprint_trail_timer = 0.0
	_sprint_mine_timer = 0.0
	_sprint_vortex_timer = 0.0
	_ult_clone_timer = 0.0
	_dash_clone_timer = 0.0
	last_damage_source = "Unknown"
	floor_traction_multiplier = 1.0
	biome_speed_multiplier = 1.0
	biome_gravity_multiplier = 1.0
	if _ult_clone != null:
		_ult_clone.visible = false
	if _dash_clone != null:
		_dash_clone.visible = false
	for clone: MeshInstance3D in _shadow_clones:
		if clone != null:
			clone.visible = false
	if _visuals != null:
		_visuals.visible = true
		_visuals.scale = Vector3.ONE
		_current_visual_scale = Vector3.ONE
	if _motion_trail != null:
		_motion_trail.force_emit = false
	_apply_character_data()
	if _trinket_loadout != null:
		_trinket_loadout.clear_all()


func apply_knockback(impulse: Vector3) -> void:
	velocity += impulse
	_knockback_grace_timer = 0.16
	if impulse.y > 0.5:
		_was_on_floor = false


func _update_hologram_clones(delta: float, input_state: InputState) -> void:
	# 1. Dash Echo Clone
	if _dash_clone_timer > 0.0 and _dash_clone != null:
		_dash_clone_timer -= delta
		_dash_clone.global_position += _dash_clone_vel * delta
		if _dash_clone_timer <= 0.0:
			_dash_clone.visible = false

	# 2. Ultimate Echo Duplicate Clone (spins in front of you and shoots your R-augmented Ult!)
	if _ult_clone_timer > 0.0 and _ult_clone != null:
		_ult_clone_timer -= delta
		_ult_clone.rotation.y += delta * 24.0
		_ult_clone_tick -= delta
		if _ult_clone_tick <= 0.0 and _combat_authority != null and _gun != null and _gun.weapon_data != null:
			_ult_clone_tick = 0.14
			var ang: float = _ult_clone.rotation.y
			var dir: Vector3 = Vector3(-sin(ang), 0.04, -cos(ang)).normalized()
			_combat_authority.request_fire_projectile(player_id, _ult_clone.global_position + Vector3(0.0, 0.2, 0.0), dir, _gun.weapon_data, TrinketLoadout.SkillIndex.R, true)
		if _ult_clone_timer <= 0.0:
			_ult_clone.visible = false

	# 3. Evolved Lv.10 Shadow Clone (Mirage from Apex!): 6 holographic clones arranged around you mimicking your movement!
	var has_shadow_clones: bool = false
	if _trinket_loadout != null:
		for i: int in range(TrinketLoadout.TOTAL_SLOTS):
			var aug: TrinketEffect = _trinket_loadout.slots[i]
			if aug is TrinketEcho and _trinket_loadout.is_slot_enabled(i) and aug.is_evolved(_trinket_loadout.get_slot_level(i)):
				has_shadow_clones = true
				break

	var cam_fwd: Vector3 = -Basis(Vector3.UP, input_state.camera_yaw).z
	for i: int in range(_shadow_clones.size()):
		var clone: MeshInstance3D = _shadow_clones[i]
		clone.visible = has_shadow_clones
		if has_shadow_clones:
			var angle: float = (TAU / float(_shadow_clones.size())) * float(i)
			var offset: Vector3 = cam_fwd.rotated(Vector3.UP, angle) * 2.8
			clone.global_position = global_position + offset + Vector3(0.0, 0.9, 0.0)
			if _visuals != null:
				clone.rotation.y = _visuals.rotation.y


func _on_gun_shot_fired(_muzzle_pos: Vector3, _aim_dir: Vector3) -> void:
	if _camera_rig != null:
		_camera_rig.add_trauma(0.11)
	# Mirage Shadow Clones also mimic your forward M1 shots!
	if _combat_authority != null and _gun != null and _gun.weapon_data != null:
		for clone: MeshInstance3D in _shadow_clones:
			if clone.visible:
				_combat_authority.request_fire_projectile(player_id, clone.global_position + Vector3(0.0, 0.2, 0.0), _aim_dir, _gun.weapon_data, TrinketLoadout.SkillIndex.M1, true)


func _on_explosion_resolved(_owner_id: int, blast_pos: Vector3, radius: float, _damage: float) -> void:
	if _camera_rig == null:
		return
	var dist: float = global_position.distance_to(blast_pos)
	var max_shake_dist: float = maxf(18.0, radius * 4.0)
	if dist < max_shake_dist:
		var falloff: float = 1.0 - (dist / max_shake_dist)
		_camera_rig.add_trauma(0.45 * falloff)


func _update_air_wind_sfx(delta: float) -> void:
	if _air_wind_sfx_player == null:
		return
	if air_wind_sfx != null and _air_wind_sfx_player.stream != air_wind_sfx:
		_air_wind_sfx_player.stream = air_wind_sfx
	if _air_wind_sfx_player.stream == null:
		return

	var speed: float = velocity.length()
	var should_play: bool = not is_on_floor() and speed >= air_wind_min_speed
	if should_play:
		var t: float = clampf((speed - air_wind_min_speed) / maxf(1.0, air_wind_max_speed - air_wind_min_speed), 0.0, 1.0)
		var target_db: float = lerpf(-26.0, air_wind_max_volume_db, t)
		_air_wind_sfx_player.volume_db = lerpf(_air_wind_sfx_player.volume_db, target_db, minf(1.0, 10.0 * delta))
		_air_wind_sfx_player.pitch_scale = lerpf(0.85, 1.35, t)
		if not _air_wind_sfx_player.playing:
			_air_wind_sfx_player.play()
	elif _air_wind_sfx_player.playing:
		_air_wind_sfx_player.volume_db = lerpf(_air_wind_sfx_player.volume_db, -40.0, minf(1.0, 12.0 * delta))
		if _air_wind_sfx_player.volume_db <= -35.0:
			_air_wind_sfx_player.stop()
