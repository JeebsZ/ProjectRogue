class_name XpPool
extends Node3D

## Zero-allocation pooled XP gem pickups rendered with MultiMeshInstance3D.
## Supports 4 visual rarity tiers (Blue -> Green -> Red -> Purple) and Global XP Vacuum!

signal xp_collected(amount: int)

@export_group("Pool Settings")
@export_range(64, 800, 16) var max_gems: int = 600
@export_range(1.5, 16.0, 0.5) var magnet_radius: float = 6.0
@export_range(0.5, 3.0, 0.1) var pickup_radius: float = 1.25
@export_range(6.0, 30.0, 0.5) var magnet_speed: float = 16.0
@export_range(16.0, 60.0, 1.0) var vacuum_speed: float = 36.0

@export_group("Rarity Colors (Blue -> Green -> Red -> Purple)")
@export var blue_color: Color = Color(0.22, 0.72, 1.0, 1.0)
@export var green_color: Color = Color(0.22, 1.0, 0.42, 1.0)
@export var red_color: Color = Color(1.0, 0.24, 0.22, 1.0)
@export var purple_color: Color = Color(0.84, 0.28, 1.0, 1.0)

@export_group("Visuals (Art Swap)")
@export var gem_mesh: Mesh
@export var gem_material: Material

@onready var _multi_mesh_instance: MultiMeshInstance3D = $MultiMeshInstance3D

var active_count: int = 0
var _target_player: PlayerController = null
var _multimesh: MultiMesh = null

var _positions: PackedVector3Array = PackedVector3Array()
var _values: PackedInt32Array = PackedInt32Array()
var _phases: PackedFloat32Array = PackedFloat32Array()
var _vacuumed: PackedByteArray = PackedByteArray()
var _time: float = 0.0


func _ready() -> void:
	_positions.resize(max_gems)
	_values.resize(max_gems)
	_phases.resize(max_gems)
	_vacuumed.resize(max_gems)
	active_count = 0

	_multimesh = MultiMesh.new()
	_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_multimesh.use_colors = true
	_multimesh.instance_count = max_gems
	_multimesh.visible_instance_count = 0

	if gem_mesh != null:
		_multimesh.mesh = gem_mesh
	else:
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(0.32, 0.32, 0.32)
		_multimesh.mesh = box

	_multi_mesh_instance.multimesh = _multimesh
	var mat: StandardMaterial3D
	if gem_material is StandardMaterial3D:
		mat = (gem_material as StandardMaterial3D).duplicate() as StandardMaterial3D
	else:
		mat = StandardMaterial3D.new()
		mat.roughness = 0.25
		mat.emission_enabled = true
		mat.emission = Color(0.4, 0.4, 0.4, 1.0)
		mat.emission_energy_multiplier = 0.6
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color.WHITE
	_multi_mesh_instance.material_override = mat


func bind_player(player: PlayerController) -> void:
	_target_player = player


func reset_pool() -> void:
	active_count = 0
	if _multimesh != null:
		_multimesh.visible_instance_count = 0


## Pulls EVERY active XP gem on the entire arena straight toward the player!
func trigger_global_vacuum() -> int:
	for i: int in range(active_count):
		_vacuumed[i] = 1
	return active_count


func _get_rarity_color(xp_val: int) -> Color:
	if xp_val >= 20:
		return purple_color
	if xp_val >= 8:
		return red_color
	if xp_val >= 4:
		return green_color
	return blue_color


func _get_rarity_scale(xp_val: int) -> float:
	if xp_val >= 20:
		return 1.62
	if xp_val >= 8:
		return 1.32
	if xp_val >= 4:
		return 1.08
	return 0.85


func spawn_gem(world_pos: Vector3, xp_value: int) -> bool:
	if active_count >= max_gems:
		# Merge overflow XP into an existing gem so zero XP is ever wasted and rarities upgrade naturally!
		if active_count > 0:
			var merge_idx: int = randi() % active_count
			_values[merge_idx] += xp_value
			return true
		return false
	var idx: int = active_count
	_positions[idx] = Vector3(world_pos.x, maxf(0.45, world_pos.y + 0.45), world_pos.z)
	_values[idx] = xp_value
	_phases[idx] = randf() * TAU
	_vacuumed[idx] = 0
	active_count += 1
	return true


func _process(delta: float) -> void:
	_time += delta
	if active_count == 0:
		if _multimesh != null and _multimesh.visible_instance_count != 0:
			_multimesh.visible_instance_count = 0
		return

	var player_pos: Vector3 = _target_player.global_position + Vector3(0.0, 0.8, 0.0) if _target_player != null else Vector3.ZERO
	var mag_sq: float = magnet_radius * magnet_radius
	var pick_sq: float = pickup_radius * pickup_radius

	var i: int = 0
	while i < active_count:
		var pos: Vector3 = _positions[i]
		if _target_player != null:
			var to_player: Vector3 = player_pos - pos
			var d_sq: float = to_player.length_squared()
			if d_sq <= pick_sq:
				var val: int = _values[i]
				_swap_remove(i)
				xp_collected.emit(val)
				continue
			if _vacuumed[i] == 1:
				pos += to_player.normalized() * (vacuum_speed * delta)
				_positions[i] = pos
			elif d_sq <= mag_sq:
				pos += to_player.normalized() * (magnet_speed * delta)
				_positions[i] = pos

		var val_now: int = _values[i]
		var s: float = _get_rarity_scale(val_now)
		var bob: float = sin(_time * 4.0 + _phases[i]) * 0.12
		var spin: Basis = (Basis(Vector3.UP, _time * 2.5 + _phases[i]) * Basis(Vector3.RIGHT, 0.78)).scaled(Vector3(s, s, s))
		_multimesh.set_instance_transform(i, Transform3D(spin, pos + Vector3(0.0, bob, 0.0)))
		_multimesh.set_instance_color(i, _get_rarity_color(val_now))
		i += 1

	_multimesh.visible_instance_count = active_count


func _swap_remove(index: int) -> void:
	var last: int = active_count - 1
	if index != last:
		_positions[index] = _positions[last]
		_values[index] = _values[last]
		_phases[index] = _phases[last]
		_vacuumed[index] = _vacuumed[last]
	active_count = last
