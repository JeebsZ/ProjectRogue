class_name VfxPool
extends Node3D

## Zero-allocation pooled low-poly smoke/dust puffs AND dynamic explosions rendered via MultiMeshInstance3D.
## Supports:
## - Dust rings (jump, land, run footsteps)
## - Standard explosions
## - Growing explosions (Explode -> Enlarge: blast gradually swells larger)
## - Dragging / Zigzagging explosions (Explode -> Zigzag: blast crawls forward in a weaving path)

@export_group("Pool Settings")
@export_range(64, 2048, 16) var max_puffs: int = 640
@export_range(16, 128, 8) var max_active_blasts: int = 64

signal blast_pulse(owner_id: int, position: Vector3, radius: float, damage: float, knockback_force: float, knockback_up: float)

@export_group("Visuals (Art Swap)")
@export var puff_mesh: Mesh
@export var puff_material: Material

@onready var _multi_mesh_instance: MultiMeshInstance3D = $MultiMeshInstance3D

var active_count: int = 0
var active_blast_count: int = 0

# Pooled individual puff/sphere instances
var _positions: PackedVector3Array = PackedVector3Array()
var _velocities: PackedVector3Array = PackedVector3Array()
var _ages: PackedFloat32Array = PackedFloat32Array()
var _lifetimes: PackedFloat32Array = PackedFloat32Array()
var _start_scales: PackedFloat32Array = PackedFloat32Array()
var _peak_scales: PackedFloat32Array = PackedFloat32Array()
var _drags: PackedFloat32Array = PackedFloat32Array()
var _colors: PackedColorArray = PackedColorArray()
var _is_swelling: PackedByteArray = PackedByteArray() # 1 = smooth continuous swell (Explode->Enlarge)

# Pooled dynamic dragging/growing explosions (emit puffs along path or swell over time)
var _blast_pos: PackedVector3Array = PackedVector3Array()
var _blast_vel: PackedVector3Array = PackedVector3Array()
var _blast_age: PackedFloat32Array = PackedFloat32Array()
var _blast_duration: PackedFloat32Array = PackedFloat32Array()
var _blast_start_rad: PackedFloat32Array = PackedFloat32Array()
var _blast_end_rad: PackedFloat32Array = PackedFloat32Array()
var _blast_zz_amp: PackedFloat32Array = PackedFloat32Array()
var _blast_zz_freq: PackedFloat32Array = PackedFloat32Array()
var _blast_zz_phase: PackedFloat32Array = PackedFloat32Array()
var _blast_trail_timer: PackedFloat32Array = PackedFloat32Array()
var _blast_pulse_timer: PackedFloat32Array = PackedFloat32Array()
var _blast_owner_id: PackedInt32Array = PackedInt32Array()
var _blast_start_dmg: PackedFloat32Array = PackedFloat32Array()
var _blast_end_dmg: PackedFloat32Array = PackedFloat32Array()
var _blast_kb_force: PackedFloat32Array = PackedFloat32Array()
var _blast_kb_up: PackedFloat32Array = PackedFloat32Array()
var _blast_color: PackedColorArray = PackedColorArray()

var _multimesh: MultiMesh = null


func _ready() -> void:
	_positions.resize(max_puffs)
	_velocities.resize(max_puffs)
	_ages.resize(max_puffs)
	_lifetimes.resize(max_puffs)
	_start_scales.resize(max_puffs)
	_peak_scales.resize(max_puffs)
	_drags.resize(max_puffs)
	_colors.resize(max_puffs)
	_is_swelling.resize(max_puffs)
	active_count = 0

	_blast_pos.resize(max_active_blasts)
	_blast_vel.resize(max_active_blasts)
	_blast_age.resize(max_active_blasts)
	_blast_duration.resize(max_active_blasts)
	_blast_start_rad.resize(max_active_blasts)
	_blast_end_rad.resize(max_active_blasts)
	_blast_zz_amp.resize(max_active_blasts)
	_blast_zz_freq.resize(max_active_blasts)
	_blast_zz_phase.resize(max_active_blasts)
	_blast_trail_timer.resize(max_active_blasts)
	_blast_pulse_timer.resize(max_active_blasts)
	_blast_owner_id.resize(max_active_blasts)
	_blast_start_dmg.resize(max_active_blasts)
	_blast_end_dmg.resize(max_active_blasts)
	_blast_kb_force.resize(max_active_blasts)
	_blast_kb_up.resize(max_active_blasts)
	_blast_color.resize(max_active_blasts)
	active_blast_count = 0

	_multimesh = MultiMesh.new()
	_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_multimesh.use_colors = true
	_multimesh.instance_count = max_puffs
	_multimesh.visible_instance_count = 0

	if puff_mesh != null:
		_multimesh.mesh = puff_mesh
	else:
		var sphere: SphereMesh = SphereMesh.new()
		sphere.radius = 0.5
		sphere.height = 1.0
		sphere.radial_segments = 10
		sphere.rings = 5
		_multimesh.mesh = sphere

	_multi_mesh_instance.multimesh = _multimesh
	if puff_material != null:
		_multi_mesh_instance.material_override = puff_material


func reset_pool() -> void:
	active_count = 0
	active_blast_count = 0
	if _multimesh != null:
		_multimesh.visible_instance_count = 0


func spawn_dust_ring(world_origin: Vector3, config: DustBurstConfig) -> int:
	if config == null or config.puff_count <= 0:
		return 0

	var spawned: int = 0
	var count: int = config.puff_count
	var angle_step: float = TAU / float(count)
	var base_angle: float = randf() * TAU

	for k: int in range(count):
		if active_count >= max_puffs:
			break

		var angle: float = base_angle + angle_step * float(k) + randf_range(-0.18, 0.18)
		var radial_dir: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		var idx: int = active_count

		_positions[idx] = world_origin + radial_dir * config.ring_radius + Vector3(0.0, 0.12, 0.0)
		var speed_jitter: float = randf_range(0.8, 1.2)
		var rise_jitter: float = randf_range(0.75, 1.25)
		_velocities[idx] = radial_dir * (config.outward_speed * speed_jitter) + Vector3(0.0, config.rise_speed * rise_jitter, 0.0)
		_ages[idx] = 0.0
		_lifetimes[idx] = maxf(0.05, config.lifetime * randf_range(0.85, 1.15))
		_start_scales[idx] = config.puff_start_scale * randf_range(0.85, 1.15)
		_peak_scales[idx] = config.puff_peak_scale * randf_range(0.85, 1.15)
		_drags[idx] = config.drag
		_colors[idx] = config.color
		_is_swelling[idx] = 0

		active_count += 1
		spawned += 1

	return spawned


func spawn_muzzle_flash(world_origin: Vector3, forward_dir: Vector3, color: Color, scale: float) -> int:
	var spawned: int = 0
	var fwd: Vector3 = forward_dir.normalized()
	if fwd.length_squared() < 0.001:
		fwd = Vector3.FORWARD

	# Bright muzzle core flash
	if active_count < max_puffs:
		var idx: int = active_count
		_positions[idx] = world_origin + fwd * 0.08
		_velocities[idx] = fwd * 1.5
		_ages[idx] = 0.0
		_lifetimes[idx] = 0.065
		_start_scales[idx] = scale * 0.65
		_peak_scales[idx] = scale * 1.15
		_drags[idx] = 8.0
		_colors[idx] = color.lightened(0.35)
		_is_swelling[idx] = 0
		active_count += 1
		spawned += 1

	# 3 crisp forward-spraying muzzle sparks
	for k: int in range(3):
		if active_count >= max_puffs:
			break
		var jitter: Vector3 = Vector3(randf_range(-0.35, 0.35), randf_range(-0.25, 0.35), randf_range(-0.35, 0.35))
		var spark_dir: Vector3 = (fwd + jitter).normalized()
		var idx: int = active_count
		_positions[idx] = world_origin + fwd * 0.1
		_velocities[idx] = spark_dir * randf_range(8.0, 14.0)
		_ages[idx] = 0.0
		_lifetimes[idx] = randf_range(0.08, 0.14)
		_start_scales[idx] = scale * 0.22
		_peak_scales[idx] = scale * 0.3
		_drags[idx] = 9.0
		_colors[idx] = color
		_is_swelling[idx] = 0
		active_count += 1
		spawned += 1

	return spawned


func spawn_explosion_burst(world_origin: Vector3, radius: float, color: Color, duration: float) -> int:
	return spawn_dynamic_explosion(world_origin, Vector3.ZERO, radius, radius * 1.15, color, duration, 0.0, 0.0)


## Spawns an explosion that can gradually grow larger (end_radius > start_radius, e.g. Explode -> Enlarge)
## and/or drag forward in a zigzagging trail (zigzag_amp > 0, e.g. Explode -> Zigzag).
func spawn_dynamic_explosion(
	world_origin: Vector3,
	travel_velocity: Vector3,
	start_radius: float,
	end_radius: float,
	color: Color,
	duration: float,
	zigzag_amp: float,
	zigzag_freq: float,
	zigzag_phase: float = 0.0,
	owner_id: int = 0,
	start_damage: float = 0.0,
	end_damage: float = 0.0,
	knockback_force: float = 0.0,
	knockback_up: float = 0.5
) -> int:
	var spawned: int = 0
	var clamped_dur: float = maxf(0.08, duration)
	var is_growing: bool = end_radius > start_radius * 1.25
	var is_dragging: bool = zigzag_amp > 0.01 or travel_velocity.length_squared() > 0.1

	# If dragging/splitting/zigzagging, register a pooled ActiveBlast emitter that travels and drops explosion spheres!
	if is_dragging and active_blast_count < max_active_blasts:
		var b: int = active_blast_count
		_blast_pos[b] = world_origin
		_blast_vel[b] = travel_velocity
		_blast_age[b] = 0.0
		_blast_duration[b] = clamped_dur
		_blast_start_rad[b] = start_radius
		_blast_end_rad[b] = end_radius
		_blast_zz_amp[b] = zigzag_amp
		_blast_zz_freq[b] = zigzag_freq
		_blast_zz_phase[b] = zigzag_phase
		_blast_trail_timer[b] = 0.0
		_blast_pulse_timer[b] = 0.12
		_blast_owner_id[b] = owner_id
		_blast_start_dmg[b] = start_damage
		_blast_end_dmg[b] = end_damage
		_blast_kb_force[b] = knockback_force
		_blast_kb_up[b] = knockback_up
		_blast_color[b] = color
		active_blast_count += 1
		spawned += 1

	# Hot white-yellow inner flash for punchy impact readability
	if active_count < max_puffs:
		var flash_idx: int = active_count
		_positions[flash_idx] = world_origin
		_velocities[flash_idx] = Vector3.ZERO
		_ages[flash_idx] = 0.0
		_lifetimes[flash_idx] = minf(0.14, clamped_dur * 0.5)
		_start_scales[flash_idx] = maxf(0.25, start_radius * 0.35)
		_peak_scales[flash_idx] = maxf(0.5, start_radius * 0.9)
		_drags[flash_idx] = 0.0
		_colors[flash_idx] = Color(1.0, 0.96, 0.78, 0.98)
		_is_swelling[flash_idx] = 0
		active_count += 1
		spawned += 1

	# Core blast sphere (if growing via Explode->Enlarge, swells smoothly over its full duration!)
	if active_count < max_puffs:
		var core_idx: int = active_count
		_positions[core_idx] = world_origin
		_velocities[core_idx] = Vector3.ZERO
		_ages[core_idx] = 0.0
		_lifetimes[core_idx] = clamped_dur
		_start_scales[core_idx] = maxf(0.35, start_radius * (0.45 if is_growing else 0.3))
		_peak_scales[core_idx] = maxf(0.6, end_radius)
		_drags[core_idx] = 0.0
		_colors[core_idx] = color
		_is_swelling[core_idx] = 1 if is_growing else 0
		active_count += 1
		spawned += 1

	# Radial burst sparks/puffs around the blast
	var ring_count: int = 8
	var angle_step: float = TAU / float(ring_count)
	var base_angle: float = randf() * TAU
	for k: int in range(ring_count):
		if active_count >= max_puffs:
			break
		var angle: float = base_angle + angle_step * float(k) + randf_range(-0.2, 0.2)
		var dir: Vector3 = Vector3(cos(angle), randf_range(0.15, 0.65), sin(angle)).normalized()
		var idx: int = active_count
		_positions[idx] = world_origin + dir * (start_radius * 0.2)
		_velocities[idx] = dir * (end_radius * 2.2 * randf_range(0.75, 1.25))
		_ages[idx] = 0.0
		_lifetimes[idx] = clamped_dur * randf_range(0.75, 1.15)
		_start_scales[idx] = maxf(0.18, start_radius * 0.16)
		_peak_scales[idx] = maxf(0.3, end_radius * 0.28)
		_drags[idx] = 5.0
		_colors[idx] = color.lightened(0.15)
		_is_swelling[idx] = 0
		active_count += 1
		spawned += 1

	return spawned


func _process(delta: float) -> void:
	_step_active_blasts(delta)

	if active_count == 0:
		if _multimesh != null and _multimesh.visible_instance_count != 0:
			_multimesh.visible_instance_count = 0
		return

	var i: int = 0
	while i < active_count:
		var age: float = _ages[i] + delta
		var life: float = _lifetimes[i]
		if age >= life:
			_swap_remove(i)
			continue

		var vel: Vector3 = _velocities[i]
		var drag_factor: float = maxf(0.0, 1.0 - _drags[i] * delta)
		vel.x *= drag_factor
		vel.z *= drag_factor
		vel.y *= maxf(0.0, 1.0 - (_drags[i] * 0.5) * delta)

		var pos: Vector3 = _positions[i] + vel * delta
		_positions[i] = pos
		_velocities[i] = vel
		_ages[i] = age

		var t: float = age / life
		var s: float
		var c: Color = _colors[i]

		if _is_swelling[i] == 1:
			# Continuous gradual swell (Explode -> Enlarge)
			var ease_out: float = 1.0 - pow(1.0 - t, 2.2)
			s = lerpf(_start_scales[i], _peak_scales[i], ease_out)
			c.a *= clampf(1.0 - pow(t, 1.8), 0.0, 1.0)
		else:
			if t < 0.22:
				s = lerpf(_start_scales[i], _peak_scales[i], t / 0.22)
			else:
				var fade_t: float = (t - 0.22) / 0.78
				s = lerpf(_peak_scales[i], 0.01, fade_t * fade_t)
			c.a *= (1.0 - t)

		_multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(s, s, s)), pos))
		_multimesh.set_instance_color(i, c)
		i += 1

	_multimesh.visible_instance_count = active_count


func _step_active_blasts(delta: float) -> void:
	var b: int = 0
	while b < active_blast_count:
		var age: float = _blast_age[b] + delta
		var dur: float = _blast_duration[b]
		if age >= dur:
			_swap_remove_blast(b)
			continue

		var pos: Vector3 = _blast_pos[b]
		var vel: Vector3 = _blast_vel[b]
		var step_vel: Vector3 = vel
		if _blast_zz_amp[b] > 0.001:
			var flat_fwd: Vector3 = Vector3(vel.x, 0.0, vel.z)
			if flat_fwd.length_squared() < 0.001:
				flat_fwd = Vector3.FORWARD
			var right: Vector3 = flat_fwd.normalized().cross(Vector3.UP).normalized()
			var wave: float = cos(age * _blast_zz_freq[b] + _blast_zz_phase[b]) * _blast_zz_amp[b]
			step_vel += right * wave

		pos += step_vel * delta
		_blast_pos[b] = pos
		_blast_age[b] = age

		# Drop trailing explosion spheres along the zigzagging drag path!
		_blast_trail_timer[b] -= delta
		if _blast_trail_timer[b] <= 0.0:
			_blast_trail_timer[b] = 0.045
			if active_count < max_puffs:
				var progress: float = clampf(age / dur, 0.0, 1.0)
				var cur_rad: float = lerpf(_blast_start_rad[b], _blast_end_rad[b], progress)
				var idx: int = active_count
				_positions[idx] = pos
				_velocities[idx] = Vector3(0.0, 0.8, 0.0)
				_ages[idx] = 0.0
				_lifetimes[idx] = 0.24
				_start_scales[idx] = cur_rad * 0.45
				_peak_scales[idx] = cur_rad * 0.95
				_drags[idx] = 2.0
				_colors[idx] = _blast_color[b]
				_is_swelling[idx] = 0
				active_count += 1

		# Emit periodic balanced damage & knockback pulses along the dragging explosion path (damage decays over travel!).
		_blast_pulse_timer[b] -= delta
		if _blast_pulse_timer[b] <= 0.0:
			_blast_pulse_timer[b] = 0.12
			var progress_p: float = clampf(age / dur, 0.0, 1.0)
			var cur_rad_p: float = lerpf(_blast_start_rad[b], _blast_end_rad[b], progress_p)
			var cur_dmg_p: float = lerpf(_blast_start_dmg[b], _blast_end_dmg[b], progress_p)
			var cur_kb_p: float = lerpf(_blast_kb_force[b] * 0.55, _blast_kb_force[b] * 0.2, progress_p)
			blast_pulse.emit(_blast_owner_id[b], pos, cur_rad_p, cur_dmg_p, cur_kb_p, _blast_kb_up[b])

		b += 1


func _swap_remove_blast(index: int) -> void:
	var last: int = active_blast_count - 1
	if index != last:
		_blast_pos[index] = _blast_pos[last]
		_blast_vel[index] = _blast_vel[last]
		_blast_age[index] = _blast_age[last]
		_blast_duration[index] = _blast_duration[last]
		_blast_start_rad[index] = _blast_start_rad[last]
		_blast_end_rad[index] = _blast_end_rad[last]
		_blast_zz_amp[index] = _blast_zz_amp[last]
		_blast_zz_freq[index] = _blast_zz_freq[last]
		_blast_zz_phase[index] = _blast_zz_phase[last]
		_blast_trail_timer[index] = _blast_trail_timer[last]
		_blast_pulse_timer[index] = _blast_pulse_timer[last]
		_blast_owner_id[index] = _blast_owner_id[last]
		_blast_start_dmg[index] = _blast_start_dmg[last]
		_blast_end_dmg[index] = _blast_end_dmg[last]
		_blast_kb_force[index] = _blast_kb_force[last]
		_blast_kb_up[index] = _blast_kb_up[last]
		_blast_color[index] = _blast_color[last]
	active_blast_count = last


func _swap_remove(index: int) -> void:
	var last: int = active_count - 1
	if index != last:
		_positions[index] = _positions[last]
		_velocities[index] = _velocities[last]
		_ages[index] = _ages[last]
		_lifetimes[index] = _lifetimes[last]
		_start_scales[index] = _start_scales[last]
		_peak_scales[index] = _peak_scales[last]
		_drags[index] = _drags[last]
		_colors[index] = _colors[last]
		_is_swelling[index] = _is_swelling[last]
	active_count = last
