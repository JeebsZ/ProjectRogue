class_name GunController
extends Node3D

## Prefab-style gun controller with muzzle flash VFX + dynamic muzzle light, recoil kick, and shoot SFX.
## Edit weapon_data (.tres) or Shooting Juice properties directly in the Godot Inspector.

signal shot_fired(muzzle_position: Vector3, aim_direction: Vector3)

@export var weapon_data: WeaponData
@export_flags_3d_physics var enemy_collision_mask: int = 4 # Layer 3: Enemy
@export var enemy_aim_height_offset: float = 0.9
@export_range(4.0, 40.0, 1.0) var gun_aim_turn_speed: float = 22.0

@export_group("Shooting Juice (VFX & Recoil)")
@export var muzzle_flash_color: Color = Color(1.0, 0.85, 0.35, 0.95)
@export_range(0.1, 1.5, 0.05) var muzzle_flash_scale: float = 0.38
@export_range(0.0, 0.4, 0.01) var recoil_kick_back: float = 0.14
@export_range(0.0, 25.0, 0.5) var recoil_kick_pitch_deg: float = 9.0
@export_range(4.0, 40.0, 1.0) var recoil_recover_speed: float = 18.0

@export_group("Shoot SFX")
@export var shoot_sfx: AudioStream
@export_range(-24.0, 6.0, 0.5) var shoot_sfx_volume_db: float = -4.0
@export_range(0.5, 2.0, 0.02) var shoot_sfx_base_pitch: float = 1.0
@export_range(0.0, 0.3, 0.01) var shoot_sfx_pitch_variance: float = 0.07

@onready var _visuals: Node3D = $Visuals
@onready var _muzzle_point: Marker3D = $MuzzlePoint
@onready var _muzzle_light: OmniLight3D = $MuzzlePoint/MuzzleLight
@onready var _shoot_sfx_player: AudioStreamPlayer3D = $ShootSfxPlayer

var has_target_in_range: bool = false
var current_target_position: Vector3 = Vector3.ZERO

var _cooldown: float = 0.0
var _recoil_offset: float = 0.0
var _muzzle_light_timer: float = 0.0
var _detect_shape: SphereShape3D = null
var _detect_query: PhysicsShapeQueryParameters3D = null


func _ready() -> void:
	_detect_shape = SphereShape3D.new()
	_detect_shape.radius = weapon_data.attack_range if weapon_data != null else 22.0
	_detect_query = PhysicsShapeQueryParameters3D.new()
	_detect_query.shape = _detect_shape
	_detect_query.collision_mask = enemy_collision_mask
	_detect_query.collide_with_areas = false
	_detect_query.collide_with_bodies = true
	if _shoot_sfx_player != null:
		_shoot_sfx_player.stream = shoot_sfx if shoot_sfx != null else PlaceholderSfx.create_shoot_sfx()


func _process(delta: float) -> void:
	if _recoil_offset > 0.001:
		_recoil_offset = lerpf(_recoil_offset, 0.0, minf(1.0, recoil_recover_speed * delta))
		if _visuals != null:
			_visuals.position.z = _recoil_offset * recoil_kick_back
			_visuals.rotation.x = deg_to_rad(_recoil_offset * recoil_kick_pitch_deg)
	elif _visuals != null and (_visuals.position.z != 0.0 or _visuals.rotation.x != 0.0):
		_visuals.position.z = 0.0
		_visuals.rotation.x = 0.0

	if _muzzle_light_timer > 0.0:
		_muzzle_light_timer -= delta
		if _muzzle_light_timer <= 0.0 and _muzzle_light != null:
			_muzzle_light.visible = false


func tick_weapon(
	delta: float,
	owner_id: int,
	fire_held: bool,
	aim_target_point: Vector3,
	forward_dir: Vector3,
	authority: CombatAuthority,
	vfx_pool: VfxPool = null,
	fire_rate_multiplier: float = 1.0
) -> void:
	if weapon_data == null or authority == null:
		return

	if _cooldown > 0.0:
		_cooldown -= delta

	var found_enemy: bool = false
	if weapon_data.require_enemy_in_range or weapon_data.auto_aim_nearest_enemy:
		found_enemy = _find_nearest_enemy_in_cone(global_position, forward_dir)
	has_target_in_range = found_enemy

	var final_target: Vector3 = aim_target_point
	if found_enemy and weapon_data.auto_aim_nearest_enemy:
		final_target = current_target_position

	_orient_gun_toward(delta, final_target, found_enemy or fire_held)

	var can_auto_fire: bool = weapon_data.auto_fire and (not weapon_data.require_enemy_in_range or found_enemy)
	var wants_fire: bool = can_auto_fire or fire_held
	if not wants_fire or _cooldown > 0.0:
		return

	var muzzle_pos: Vector3 = _muzzle_point.global_position if _muzzle_point != null else global_position
	var aim_dir: Vector3 = (final_target - muzzle_pos).normalized()
	if aim_dir.length_squared() < 0.0001:
		aim_dir = -global_transform.basis.z

	if authority.request_fire_projectile(owner_id, muzzle_pos, aim_dir, weapon_data):
		_cooldown = 1.0 / maxf(weapon_data.fire_rate * maxf(0.1, fire_rate_multiplier), 0.1)
		_trigger_shot_feedback(muzzle_pos, aim_dir, vfx_pool)
		shot_fired.emit(muzzle_pos, aim_dir)


func _trigger_shot_feedback(muzzle_pos: Vector3, aim_dir: Vector3, vfx_pool: VfxPool) -> void:
	_recoil_offset = 1.0
	if _muzzle_light != null:
		_muzzle_light.light_color = muzzle_flash_color
		_muzzle_light.visible = true
		_muzzle_light_timer = 0.045

	if vfx_pool != null:
		vfx_pool.spawn_muzzle_flash(muzzle_pos, aim_dir, muzzle_flash_color, muzzle_flash_scale)

	if _shoot_sfx_player != null:
		if shoot_sfx != null and _shoot_sfx_player.stream != shoot_sfx:
			_shoot_sfx_player.stream = shoot_sfx
		if _shoot_sfx_player.stream != null:
			_shoot_sfx_player.volume_db = shoot_sfx_volume_db
			_shoot_sfx_player.pitch_scale = maxf(0.1, shoot_sfx_base_pitch + randf_range(-shoot_sfx_pitch_variance, shoot_sfx_pitch_variance))
			_shoot_sfx_player.play()


func _orient_gun_toward(delta: float, target_world_pos: Vector3, active_aim: bool) -> void:
	var weight: float = minf(1.0, gun_aim_turn_speed * delta)
	if not active_aim:
		basis = basis.orthonormalized().slerp(Basis.IDENTITY, weight)
		return

	var to_target: Vector3 = target_world_pos - global_position
	if to_target.length_squared() < 0.01:
		return

	var desired_global_basis: Basis = Basis.looking_at(to_target.normalized(), Vector3.UP)
	var parent_node: Node3D = get_parent() as Node3D
	if parent_node != null:
		var desired_local_basis: Basis = (parent_node.global_transform.basis.inverse() * desired_global_basis).orthonormalized()
		basis = basis.orthonormalized().slerp(desired_local_basis, weight)


func _find_nearest_enemy_in_cone(origin: Vector3, forward_dir: Vector3) -> bool:
	if _detect_query == null or _detect_shape == null or weapon_data == null:
		return false

	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space_state == null:
		return false

	_detect_shape.radius = weapon_data.attack_range
	_detect_query.transform = Transform3D(Basis.IDENTITY, origin)
	_detect_query.collision_mask = enemy_collision_mask

	var hits: Array[Dictionary] = space_state.intersect_shape(_detect_query, 32)
	if hits.is_empty():
		return false

	var flat_forward: Vector3 = Vector3(forward_dir.x, 0.0, forward_dir.z)
	if flat_forward.length_squared() < 0.0001:
		flat_forward = Vector3.FORWARD
	else:
		flat_forward = flat_forward.normalized()

	var min_dot: float = cos(deg_to_rad(weapon_data.auto_aim_cone_degrees))
	var best_dist_sq: float = INF
	var best_pos: Vector3 = Vector3.ZERO
	var found: bool = false

	for i: int in range(hits.size()):
		var collider: Object = hits[i]["collider"]
		if collider is Node3D:
			var node3d: Node3D = collider as Node3D
			var target_pos: Vector3 = node3d.global_position + Vector3(0.0, enemy_aim_height_offset, 0.0)
			var to_enemy_flat: Vector3 = Vector3(target_pos.x - origin.x, 0.0, target_pos.z - origin.z)
			if to_enemy_flat.length_squared() > 0.01:
				if flat_forward.dot(to_enemy_flat.normalized()) < min_dot:
					continue

			var dist_sq: float = origin.distance_squared_to(target_pos)
			if dist_sq < best_dist_sq:
				best_dist_sq = dist_sq
				best_pos = target_pos
				found = true

	if found:
		current_target_position = best_pos
	return found


func is_auto_fire_enabled() -> bool:
	return weapon_data != null and weapon_data.auto_fire
