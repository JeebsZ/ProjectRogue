class_name ProjectilePool
extends Node3D

## Zero-allocation pooled projectile simulator & MultiMeshInstance3D batch renderer.
## Supports ballistic gravity drop, sphere swept collision, zigzag weaving, bounce hooks,
## and Explode trigger callbacks for left-to-right trinket chains.

signal projectile_hit(owner_id: int, collider: Object, hit_position: Vector3, damage: float, skill_index: int)
signal pooled_enemy_hit(owner_id: int, enemy_index: int, hit_position: Vector3, damage: float, travel_dir: Vector3, skill_index: int)
signal projectile_exploded(
	owner_id: int,
	attack_id: int,
	explode_position: Vector3,
	travel_dir: Vector3,
	hit_normal: Vector3,
	base_speed: float,
	base_damage: float,
	base_radius: float,
	base_scale: Vector3,
	gravity_scale: float,
	drag: float,
	bounces: int,
	restitution: float,
	explode_radius: float,
	explode_damage: float,
	explode_color: Color,
	explode_duration: float,
	explode_knockback: float,
	explode_knockback_up: float,
	explode_drag_dmg_mult: float,
	explode_drag_min_dmg_ratio: float,
	child_speed_mult: float,
	child_lifetime: float,
	next_stage_index: int,
	chain_depth: int,
	skill_index: int
)

@export_group("Pool Settings")
@export_range(64, 2000, 16) var max_capacity: int = 600
@export_flags_3d_physics var collision_mask: int = 5 # Environment (1) + Enemy (4)
@export_range(0.0, 50.0, 0.5) var world_gravity: float = 9.8

@export_group("Visuals (Art Swap)")
@export var bullet_mesh: Mesh
@export var bullet_material: Material

@onready var _multi_mesh_instance: MultiMeshInstance3D = $MultiMeshInstance3D

var active_count: int = 0

var _positions: PackedVector3Array = PackedVector3Array()
var _velocities: PackedVector3Array = PackedVector3Array()
var _ages: PackedFloat32Array = PackedFloat32Array()
var _lifetimes: PackedFloat32Array = PackedFloat32Array()
var _scales: PackedVector3Array = PackedVector3Array()
var _radii: PackedFloat32Array = PackedFloat32Array()
var _gravity_scales: PackedFloat32Array = PackedFloat32Array()
var _drags: PackedFloat32Array = PackedFloat32Array()
var _bounces_left: PackedInt32Array = PackedInt32Array()
var _bounciness: PackedFloat32Array = PackedFloat32Array()
var _damages: PackedFloat32Array = PackedFloat32Array()
var _owner_ids: PackedInt32Array = PackedInt32Array()
var _attack_ids: PackedInt32Array = PackedInt32Array()

# Trinket behavior buffers
var _zigzag_amp: PackedFloat32Array = PackedFloat32Array()
var _zigzag_freq: PackedFloat32Array = PackedFloat32Array()
var _zigzag_phase: PackedFloat32Array = PackedFloat32Array()

var _explode_flags: PackedByteArray = PackedByteArray()
var _explode_radius: PackedFloat32Array = PackedFloat32Array()
var _explode_damage: PackedFloat32Array = PackedFloat32Array()
var _explode_color: PackedColorArray = PackedColorArray()
var _explode_duration: PackedFloat32Array = PackedFloat32Array()
var _explode_kb: PackedFloat32Array = PackedFloat32Array()
var _explode_kb_up: PackedFloat32Array = PackedFloat32Array()
var _explode_drag_dmg_mult: PackedFloat32Array = PackedFloat32Array()
var _explode_drag_min_ratio: PackedFloat32Array = PackedFloat32Array()
var _explode_child_speed_mult: PackedFloat32Array = PackedFloat32Array()
var _explode_child_lifetime: PackedFloat32Array = PackedFloat32Array()
var _next_stage_index: PackedInt32Array = PackedInt32Array()
var _chain_depth: PackedInt32Array = PackedInt32Array()
var _skill_indices: PackedInt32Array = PackedInt32Array()
var _spawn_tick: PackedInt32Array = PackedInt32Array()

var _current_tick: int = 0
var _multimesh: MultiMesh = null
var _shape_query: PhysicsShapeQueryParameters3D = null
var _sphere_shape: SphereShape3D = null
var enemy_pool: EnemyPool = null


func set_enemy_pool(pool: EnemyPool) -> void:
	enemy_pool = pool


func spawn_enemy_projectile(
	origin: Vector3,
	direction: Vector3,
	speed: float,
	damage: float,
	lifetime: float,
	projectile_scale: Vector3,
	radius: float = 0.2
) -> bool:
	return spawn_projectile(-1, origin, direction, speed, damage, lifetime, projectile_scale, radius, 0.0, 0.0, 0, 0.0)


func _ready() -> void:
	_allocate_buffers()
	_setup_multimesh()
	_sphere_shape = SphereShape3D.new()
	_sphere_shape.radius = 0.16
	_shape_query = PhysicsShapeQueryParameters3D.new()
	_shape_query.shape = _sphere_shape
	_shape_query.collision_mask = collision_mask
	_shape_query.collide_with_areas = false
	_shape_query.collide_with_bodies = true


func _allocate_buffers() -> void:
	_positions.resize(max_capacity)
	_velocities.resize(max_capacity)
	_ages.resize(max_capacity)
	_lifetimes.resize(max_capacity)
	_scales.resize(max_capacity)
	_radii.resize(max_capacity)
	_gravity_scales.resize(max_capacity)
	_drags.resize(max_capacity)
	_bounces_left.resize(max_capacity)
	_bounciness.resize(max_capacity)
	_damages.resize(max_capacity)
	_owner_ids.resize(max_capacity)
	_attack_ids.resize(max_capacity)
	_zigzag_amp.resize(max_capacity)
	_zigzag_freq.resize(max_capacity)
	_zigzag_phase.resize(max_capacity)
	_explode_flags.resize(max_capacity)
	_explode_radius.resize(max_capacity)
	_explode_damage.resize(max_capacity)
	_explode_color.resize(max_capacity)
	_explode_duration.resize(max_capacity)
	_explode_kb.resize(max_capacity)
	_explode_kb_up.resize(max_capacity)
	_explode_drag_dmg_mult.resize(max_capacity)
	_explode_drag_min_ratio.resize(max_capacity)
	_explode_child_speed_mult.resize(max_capacity)
	_explode_child_lifetime.resize(max_capacity)
	_next_stage_index.resize(max_capacity)
	_chain_depth.resize(max_capacity)
	_skill_indices.resize(max_capacity)
	_spawn_tick.resize(max_capacity)
	active_count = 0


func _setup_multimesh() -> void:
	_multimesh = MultiMesh.new()
	_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_multimesh.instance_count = max_capacity
	_multimesh.visible_instance_count = 0

	if bullet_mesh != null:
		_multimesh.mesh = bullet_mesh
	else:
		var default_mesh: SphereMesh = SphereMesh.new()
		default_mesh.radius = 0.5
		default_mesh.height = 1.0
		default_mesh.radial_segments = 12
		default_mesh.rings = 6
		_multimesh.mesh = default_mesh

	_multi_mesh_instance.multimesh = _multimesh
	if bullet_material != null:
		_multi_mesh_instance.material_override = bullet_material


func spawn_from_spec(owner_id: int, attack_id: int, spec: ProjectileSpec, skill_index: int = 0) -> bool:
	if spec == null or active_count >= max_capacity:
		return false

	var dir: Vector3 = spec.direction.normalized()
	if dir.length_squared() < 0.0001:
		dir = Vector3.FORWARD

	var idx: int = active_count
	_positions[idx] = spec.origin
	_velocities[idx] = dir * spec.speed
	_ages[idx] = 0.0
	_lifetimes[idx] = spec.lifetime
	_scales[idx] = spec.scale
	_radii[idx] = maxf(spec.radius, 0.02)
	_gravity_scales[idx] = spec.gravity_scale
	_drags[idx] = spec.drag
	_bounces_left[idx] = spec.bounces
	_bounciness[idx] = spec.bounciness
	_damages[idx] = spec.damage
	_owner_ids[idx] = owner_id
	_attack_ids[idx] = attack_id

	_zigzag_amp[idx] = spec.zigzag_amplitude
	_zigzag_freq[idx] = spec.zigzag_frequency
	_zigzag_phase[idx] = spec.zigzag_phase

	_explode_flags[idx] = 1 if spec.explode_on_end else 0
	_explode_radius[idx] = spec.explode_radius
	_explode_damage[idx] = spec.explode_damage
	_explode_color[idx] = spec.explode_color
	_explode_duration[idx] = spec.explode_duration
	_explode_kb[idx] = spec.explode_knockback
	_explode_kb_up[idx] = spec.explode_knockback_up
	_explode_drag_dmg_mult[idx] = spec.explode_drag_dmg_mult
	_explode_drag_min_ratio[idx] = spec.explode_drag_min_dmg_ratio
	_explode_child_speed_mult[idx] = spec.explode_child_speed_mult
	_explode_child_lifetime[idx] = spec.explode_child_lifetime
	_next_stage_index[idx] = spec.next_stage_index
	_chain_depth[idx] = spec.chain_depth
	_skill_indices[idx] = skill_index
	_spawn_tick[idx] = _current_tick

	active_count += 1
	return true


func spawn_projectile(
	owner_id: int,
	origin: Vector3,
	direction: Vector3,
	speed: float,
	damage: float,
	lifetime: float,
	projectile_scale: Vector3,
	radius: float = 0.16,
	gravity_scale: float = 0.65,
	drag: float = 0.0,
	max_bounces: int = 0,
	restitution: float = 0.85
) -> bool:
	if active_count >= max_capacity:
		return false

	var dir: Vector3 = direction.normalized()
	if dir.length_squared() < 0.0001:
		dir = Vector3.FORWARD

	var idx: int = active_count
	_positions[idx] = origin
	_velocities[idx] = dir * speed
	_ages[idx] = 0.0
	_lifetimes[idx] = lifetime
	_scales[idx] = projectile_scale
	_radii[idx] = maxf(radius, 0.02)
	_gravity_scales[idx] = gravity_scale
	_drags[idx] = drag
	_bounces_left[idx] = max_bounces
	_bounciness[idx] = restitution
	_damages[idx] = damage
	_owner_ids[idx] = owner_id
	_attack_ids[idx] = 0
	_zigzag_amp[idx] = 0.0
	_zigzag_freq[idx] = 0.0
	_zigzag_phase[idx] = 0.0
	_explode_flags[idx] = 0
	_explode_radius[idx] = 0.0
	_explode_damage[idx] = 0.0
	_explode_color[idx] = Color.ORANGE
	_explode_duration[idx] = 0.3
	_explode_kb[idx] = 13.0
	_explode_kb_up[idx] = 0.55
	_explode_drag_dmg_mult[idx] = 0.55
	_explode_drag_min_ratio[idx] = 0.25
	_explode_child_speed_mult[idx] = 0.75
	_explode_child_lifetime[idx] = 1.0
	_next_stage_index[idx] = -1
	_chain_depth[idx] = 0
	_skill_indices[idx] = 0
	_spawn_tick[idx] = _current_tick

	active_count += 1
	return true


func _physics_process(delta: float) -> void:
	_current_tick += 1
	if active_count == 0:
		if _multimesh != null and _multimesh.visible_instance_count != 0:
			_multimesh.visible_instance_count = 0
		return

	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var i: int = 0
	while i < active_count:
		# Projectiles spawned mid-tick (e.g. from an Explode chain) wait until the next physics tick to step.
		if _spawn_tick[i] == _current_tick:
			var init_vel: Vector3 = _velocities[i]
			var init_basis: Basis = Basis.IDENTITY
			if init_vel.length_squared() > 0.0001:
				var init_fwd: Vector3 = init_vel.normalized()
				var init_up: Vector3 = Vector3.UP if absf(init_fwd.y) < 0.99 else Vector3.RIGHT
				init_basis = Basis.looking_at(init_fwd, init_up)
			init_basis = init_basis.scaled(_scales[i])
			_multimesh.set_instance_transform(i, Transform3D(init_basis, _positions[i]))
			i += 1
			continue

		var remaining: float = _lifetimes[i] - delta
		var age: float = _ages[i] + delta
		if remaining <= 0.0:
			if _explode_flags[i] == 1:
				_trigger_explode_and_remove(i, _positions[i], Vector3.UP)
			else:
				_swap_remove(i)
			continue

		var pos: Vector3 = _positions[i]
		var vel: Vector3 = _velocities[i]

		# Simulated ballistic physics: gravity drop + optional air drag.
		var g_scale: float = _gravity_scales[i]
		if g_scale != 0.0:
			vel.y -= world_gravity * g_scale * delta
		var drag_val: float = _drags[i]
		if drag_val > 0.0:
			vel *= maxf(0.0, 1.0 - drag_val * delta)

		# Optional Zigzag lateral weaving velocity.
		var step_vel: Vector3 = vel
		var zz_amp: float = _zigzag_amp[i]
		if zz_amp > 0.001:
			var flat_fwd: Vector3 = Vector3(vel.x, 0.0, vel.z)
			if flat_fwd.length_squared() > 0.001:
				var right: Vector3 = flat_fwd.normalized().cross(Vector3.UP).normalized()
				var wave: float = cos(age * _zigzag_freq[i] + _zigzag_phase[i]) * zz_amp
				step_vel += right * wave

		var step: Vector3 = step_vel * delta
		var next_pos: Vector3 = pos + step

		var destroyed: bool = false
		var hit_pos: Vector3 = next_pos
		var hit_normal: Vector3 = Vector3.UP

		# Fast direct check against pooled enemies for player-owned projectiles (zero physics body overhead!).
		if _owner_ids[i] > 0 and enemy_pool != null:
			var hit_enemy_idx: int = enemy_pool.find_hit_enemy(pos, next_pos, _radii[i])
			if hit_enemy_idx >= 0:
				destroyed = true
				hit_pos = next_pos
				var hit_dir: Vector3 = vel.normalized() if vel.length_squared() > 0.001 else Vector3.FORWARD
				pooled_enemy_hit.emit(_owner_ids[i], hit_enemy_idx, hit_pos, _damages[i], hit_dir, _skill_indices[i])

		if not destroyed and space_state != null and _shape_query != null and step.length_squared() > 0.000001:
			_sphere_shape.radius = _radii[i]
			_shape_query.transform = Transform3D(Basis.IDENTITY, pos)
			_shape_query.motion = step
			# Enemy projectiles (owner_id == -1) collide with Environment (1) + Player (2); player shots collide with Environment (1) + Enemy bodies (4).
			_shape_query.collision_mask = 3 if _owner_ids[i] < 0 else collision_mask

			var fractions: PackedFloat32Array = space_state.cast_motion(_shape_query)
			if fractions.size() == 2 and fractions[1] < 1.0:
				hit_pos = pos + step * fractions[1]
				_shape_query.transform = Transform3D(Basis.IDENTITY, hit_pos)
				_shape_query.motion = Vector3.ZERO
				var rest_info: Dictionary = space_state.get_rest_info(_shape_query)
				hit_normal = rest_info.get("normal", Vector3.UP) as Vector3
				var collider_id: int = rest_info.get("collider_id", 0) as int
				var collider_obj: Object = instance_from_id(collider_id) if collider_id != 0 else null

				projectile_hit.emit(_owner_ids[i], collider_obj, hit_pos, _damages[i], _skill_indices[i])

				if _bounces_left[i] > 0:
					_bounces_left[i] -= 1
					vel = vel.bounce(hit_normal) * _bounciness[i]
					next_pos = hit_pos + hit_normal * (_radii[i] * 0.25)
				else:
					destroyed = true

		if destroyed:
			if _explode_flags[i] == 1:
				_trigger_explode_and_remove(i, hit_pos, hit_normal)
			else:
				_swap_remove(i)
			continue

		_positions[i] = next_pos
		_velocities[i] = vel
		_ages[i] = age
		_lifetimes[i] = remaining

		# Orient bullet along actual step velocity and apply scale in-place.
		var basis: Basis = Basis.IDENTITY
		if step_vel.length_squared() > 0.0001:
			var forward: Vector3 = step_vel.normalized()
			var up_ref: Vector3 = Vector3.UP if absf(forward.y) < 0.99 else Vector3.RIGHT
			basis = Basis.looking_at(forward, up_ref)
		basis = basis.scaled(_scales[i])
		_multimesh.set_instance_transform(i, Transform3D(basis, next_pos))

		i += 1

	_multimesh.visible_instance_count = active_count


func _trigger_explode_and_remove(index: int, explode_pos: Vector3, hit_normal: Vector3) -> void:
	# Copy fields to locals before swap-removing so listeners can safely spawn new projectiles into this pool.
	var owner_id: int = _owner_ids[index]
	var attack_id: int = _attack_ids[index]
	var vel: Vector3 = _velocities[index]
	var speed: float = maxf(vel.length(), 1.0)
	var travel_dir: Vector3 = vel / speed
	var dmg: float = _damages[index]
	var rad: float = _radii[index]
	var scl: Vector3 = _scales[index]
	var grav: float = _gravity_scales[index]
	var drg: float = _drags[index]
	var bnc: int = _bounces_left[index]
	var rst: float = _bounciness[index]
	var exp_rad: float = _explode_radius[index]
	var exp_dmg: float = _explode_damage[index]
	var exp_col: Color = _explode_color[index]
	var exp_dur: float = _explode_duration[index]
	var exp_kb: float = _explode_kb[index]
	var exp_kb_up: float = _explode_kb_up[index]
	var exp_drag_m: float = _explode_drag_dmg_mult[index]
	var exp_drag_min: float = _explode_drag_min_ratio[index]
	var child_spd_m: float = _explode_child_speed_mult[index]
	var child_life: float = _explode_child_lifetime[index]
	var next_stage: int = _next_stage_index[index]
	var depth: int = _chain_depth[index]
	var sk_idx: int = _skill_indices[index]

	_swap_remove(index)

	projectile_exploded.emit(
		owner_id,
		attack_id,
		explode_pos,
		travel_dir,
		hit_normal,
		speed,
		dmg,
		rad,
		scl,
		grav,
		drg,
		bnc,
		rst,
		exp_rad,
		exp_dmg,
		exp_col,
		exp_dur,
		exp_kb,
		exp_kb_up,
		exp_drag_m,
		exp_drag_min,
		child_spd_m,
		child_life,
		next_stage,
		depth,
		sk_idx
	)


func _swap_remove(index: int) -> void:
	var last: int = active_count - 1
	if index != last:
		_positions[index] = _positions[last]
		_velocities[index] = _velocities[last]
		_ages[index] = _ages[last]
		_lifetimes[index] = _lifetimes[last]
		_scales[index] = _scales[last]
		_radii[index] = _radii[last]
		_gravity_scales[index] = _gravity_scales[last]
		_drags[index] = _drags[last]
		_bounces_left[index] = _bounces_left[last]
		_bounciness[index] = _bounciness[last]
		_damages[index] = _damages[last]
		_owner_ids[index] = _owner_ids[last]
		_attack_ids[index] = _attack_ids[last]
		_zigzag_amp[index] = _zigzag_amp[last]
		_zigzag_freq[index] = _zigzag_freq[last]
		_zigzag_phase[index] = _zigzag_phase[last]
		_explode_flags[index] = _explode_flags[last]
		_explode_radius[index] = _explode_radius[last]
		_explode_damage[index] = _explode_damage[last]
		_explode_color[index] = _explode_color[last]
		_explode_duration[index] = _explode_duration[last]
		_explode_kb[index] = _explode_kb[last]
		_explode_kb_up[index] = _explode_kb_up[last]
		_explode_drag_dmg_mult[index] = _explode_drag_dmg_mult[last]
		_explode_drag_min_ratio[index] = _explode_drag_min_ratio[last]
		_explode_child_speed_mult[index] = _explode_child_speed_mult[last]
		_explode_child_lifetime[index] = _explode_child_lifetime[last]
		_next_stage_index[index] = _next_stage_index[last]
		_chain_depth[index] = _chain_depth[last]
		_skill_indices[index] = _skill_indices[last]
		_spawn_tick[index] = _spawn_tick[last]
	active_count = last
