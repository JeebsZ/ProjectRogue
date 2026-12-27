class_name HealthPackPool
extends Node3D

## Zero-allocation pooled Rare Power-Up pickups rendered with MultiMeshInstance3D:
## - HEAL (Green): Restores HP when injured (1.5% drop chance)
## - VACUUM (Cyan): Sucks ALL XP gems across the entire arena straight to you (0.5% drop chance)
## - NUKE (Crimson-Gold): Obliterates ALL active mobs on the map (0.25% drop chance)

enum PickupType { HEAL = 0, VACUUM = 1, NUKE = 2 }

signal health_pack_collected(heal_amount: float, world_pos: Vector3)
signal powerup_collected(pickup_type: int, world_pos: Vector3)

@export_group("Rare Power-Up Drop Rates")
@export_range(16, 256, 8) var max_packs: int = 64
@export_range(0.0, 0.25, 0.0025) var drop_chance: float = 0.015
@export_range(0.0, 0.1, 0.001) var vacuum_drop_chance: float = 0.005
@export_range(0.0, 0.1, 0.0005) var nuke_drop_chance: float = 0.0025
@export_range(5.0, 100.0, 5.0) var heal_amount: float = 20.0
@export_range(1.5, 16.0, 0.5) var magnet_radius: float = 5.5
@export_range(0.5, 3.0, 0.1) var pickup_radius: float = 1.3
@export_range(6.0, 30.0, 0.5) var magnet_speed: float = 16.0

@export_group("Visuals (Art Swap)")
@export var pack_mesh: Mesh
@export var pack_material: Material

@onready var _multi_mesh_instance: MultiMeshInstance3D = $MultiMeshInstance3D

var active_count: int = 0
var _target_player: PlayerController = null
var _multimesh: MultiMesh = null

var _positions: PackedVector3Array = PackedVector3Array()
var _heal_values: PackedFloat32Array = PackedFloat32Array()
var _types: PackedByteArray = PackedByteArray()
var _phases: PackedFloat32Array = PackedFloat32Array()
var _time: float = 0.0


func _ready() -> void:
	_positions.resize(max_packs)
	_heal_values.resize(max_packs)
	_types.resize(max_packs)
	_phases.resize(max_packs)
	active_count = 0

	_multimesh = MultiMesh.new()
	_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_multimesh.use_colors = true
	_multimesh.instance_count = max_packs
	_multimesh.visible_instance_count = 0

	if pack_mesh != null:
		_multimesh.mesh = pack_mesh
	else:
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(0.58, 0.42, 0.58)
		_multimesh.mesh = box

	_multi_mesh_instance.multimesh = _multimesh
	var mat: StandardMaterial3D
	if pack_material is StandardMaterial3D:
		mat = (pack_material as StandardMaterial3D).duplicate() as StandardMaterial3D
	else:
		mat = StandardMaterial3D.new()
		mat.roughness = 0.3
		mat.emission_enabled = true
		mat.emission = Color(0.35, 0.35, 0.35, 1.0)
		mat.emission_energy_multiplier = 0.7
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color.WHITE
	_multi_mesh_instance.material_override = mat


func bind_player(player: PlayerController) -> void:
	_target_player = player


func reset_pool() -> void:
	active_count = 0
	if _multimesh != null:
		_multimesh.visible_instance_count = 0


func try_drop_pack(world_pos: Vector3) -> bool:
	var roll: float = randf()
	if roll < nuke_drop_chance:
		return spawn_powerup(world_pos, PickupType.NUKE)
	if roll < nuke_drop_chance + vacuum_drop_chance:
		return spawn_powerup(world_pos, PickupType.VACUUM)
	if roll < nuke_drop_chance + vacuum_drop_chance + drop_chance:
		return spawn_pack(world_pos, heal_amount)
	return false


func spawn_pack(world_pos: Vector3, amount: float = -1.0) -> bool:
	if active_count >= max_packs:
		return false
	var idx: int = active_count
	_positions[idx] = Vector3(world_pos.x, maxf(0.5, world_pos.y + 0.5), world_pos.z)
	_heal_values[idx] = amount if amount > 0.0 else heal_amount
	_types[idx] = PickupType.HEAL
	_phases[idx] = randf() * TAU
	active_count += 1
	return true


func spawn_powerup(world_pos: Vector3, pickup_type: int) -> bool:
	if active_count >= max_packs:
		return false
	var idx: int = active_count
	_positions[idx] = Vector3(world_pos.x, maxf(0.55, world_pos.y + 0.55), world_pos.z)
	_heal_values[idx] = heal_amount
	_types[idx] = pickup_type
	_phases[idx] = randf() * TAU
	active_count += 1
	return true


func _process(delta: float) -> void:
	_time += delta
	if active_count == 0:
		if _multimesh != null and _multimesh.visible_instance_count != 0:
			_multimesh.visible_instance_count = 0
		return

	var injured: bool = _target_player != null and _target_player.current_health < _target_player.max_health
	var player_pos: Vector3 = _target_player.global_position + Vector3(0.0, 0.8, 0.0) if _target_player != null else Vector3.ZERO
	var mag_sq: float = magnet_radius * magnet_radius
	var pick_sq: float = pickup_radius * pickup_radius

	var i: int = 0
	while i < active_count:
		var pos: Vector3 = _positions[i]
		var p_type: int = _types[i]
		var can_collect: bool = _target_player != null and (p_type != PickupType.HEAL or injured)
		if can_collect:
			var to_player: Vector3 = player_pos - pos
			var d_sq: float = to_player.length_squared()
			if d_sq <= pick_sq:
				var amt: float = _heal_values[i]
				_swap_remove(i)
				if p_type == PickupType.HEAL:
					health_pack_collected.emit(amt, player_pos)
				else:
					powerup_collected.emit(p_type, player_pos)
				continue
			if d_sq <= mag_sq:
				pos += to_player.normalized() * (magnet_speed * delta)
				_positions[i] = pos

		var bob: float = sin(_time * 3.5 + _phases[i]) * 0.14
		var scl: float = 1.35 if p_type == PickupType.NUKE else (1.18 if p_type == PickupType.VACUUM else 1.0)
		var spin: Basis = Basis(Vector3.UP, _time * (2.6 if p_type != PickupType.HEAL else 1.8) + _phases[i]).scaled(Vector3(scl, scl, scl))
		_multimesh.set_instance_transform(i, Transform3D(spin, pos + Vector3(0.0, bob, 0.0)))

		var col: Color = Color(0.22, 1.0, 0.45, 1.0) # HEAL: Green
		if p_type == PickupType.VACUUM:
			col = Color(0.2, 0.9, 1.0, 1.0) # VACUUM: Cyan
		elif p_type == PickupType.NUKE:
			col = Color(1.0, 0.34, 0.1, 1.0) # NUKE: Fiery Orange-Red
		_multimesh.set_instance_color(i, col)
		i += 1

	_multimesh.visible_instance_count = active_count


func _swap_remove(index: int) -> void:
	var last: int = active_count - 1
	if index != last:
		_positions[index] = _positions[last]
		_heal_values[index] = _heal_values[last]
		_types[index] = _types[last]
		_phases[index] = _phases[last]
	active_count = last
