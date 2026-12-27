class_name MotionTrail
extends MeshInstance3D

## Lightweight, zero-allocation stylized speed ribbon trail rendered via ImmediateMesh.
## Attach as a child of the player (or any moving entity) and tweak color, width, and lifetime in the Inspector.

@export_group("Trail Settings")
@export var enabled: bool = true
@export var only_when_grounded: bool = true
@export var trail_color: Color = Color(0.78, 0.72, 0.62, 0.45)
@export_range(0.04, 1.2, 0.02) var trail_width: float = 0.22
@export_range(0.05, 1.5, 0.05) var point_lifetime: float = 0.22
@export_range(0.5, 15.0, 0.5) var min_speed: float = 2.0
@export_range(0.05, 1.0, 0.02) var min_point_distance: float = 0.14
@export_range(6, 48, 2) var max_points: int = 20
@export var local_offset: Vector3 = Vector3(0.0, 0.06, 0.0)

var _parent_node: Node3D = null
var _imm_mesh: ImmediateMesh = null
var _points: PackedVector3Array = PackedVector3Array()
var _ages: PackedFloat32Array = PackedFloat32Array()
var _point_count: int = 0
var _last_parent_pos: Vector3 = Vector3.ZERO
var force_emit: bool = false


func _ready() -> void:
	_parent_node = get_parent() as Node3D
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_points.resize(max_points)
	_ages.resize(max_points)
	_point_count = 0

	_imm_mesh = ImmediateMesh.new()
	mesh = _imm_mesh

	if material_override == null:
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.vertex_color_use_as_albedo = true
		material_override = mat

	if _parent_node != null:
		_last_parent_pos = _parent_node.global_position


func _process(delta: float) -> void:
	if _imm_mesh == null or _parent_node == null:
		return

	if not enabled:
		_point_count = 0
		_imm_mesh.clear_surfaces()
		return

	var current_parent_pos: Vector3 = _parent_node.global_position
	var speed: float = current_parent_pos.distance_to(_last_parent_pos) / maxf(delta, 0.0001)
	_last_parent_pos = current_parent_pos

	# Age existing points and compact in-place (zero allocations).
	var write_idx: int = 0
	for i: int in range(_point_count):
		var new_age: float = _ages[i] + delta
		if new_age < point_lifetime:
			_points[write_idx] = _points[i]
			_ages[write_idx] = new_age
			write_idx += 1
	_point_count = write_idx

	# Append new trail point at feet when moving above min_speed (or during a Jett air-dash).
	var is_grounded: bool = true
	if only_when_grounded and not force_emit and _parent_node is CharacterBody3D:
		is_grounded = (_parent_node as CharacterBody3D).is_on_floor()

	var anchor_pos: Vector3 = current_parent_pos + local_offset
	if (is_grounded and speed >= min_speed) or force_emit:
		var should_add: bool = _point_count == 0 or _points[_point_count - 1].distance_to(anchor_pos) >= min_point_distance
		if should_add:
			if _point_count >= max_points:
				for i: int in range(1, max_points):
					_points[i - 1] = _points[i]
					_ages[i - 1] = _ages[i]
				_point_count = max_points - 1
			_points[_point_count] = anchor_pos
			_ages[_point_count] = 0.0
			_point_count += 1

	_rebuild_ribbon()


func _rebuild_ribbon() -> void:
	_imm_mesh.clear_surfaces()
	if _point_count < 2:
		return

	var cam: Camera3D = get_viewport().get_camera_3d()
	var cam_pos: Vector3 = cam.global_position if cam != null else Vector3.UP

	_imm_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in range(_point_count):
		var p: Vector3 = _points[i]
		var tangent: Vector3
		if i == 0:
			tangent = (_points[1] - p).normalized()
		elif i == _point_count - 1:
			tangent = (p - _points[i - 1]).normalized()
		else:
			tangent = (_points[i + 1] - _points[i - 1]).normalized()

		var to_cam: Vector3 = (cam_pos - p).normalized()
		var side: Vector3 = tangent.cross(to_cam)
		if side.length_squared() < 0.0001:
			side = Vector3.UP
		else:
			side = side.normalized()

		var life_t: float = clampf(1.0 - (_ages[i] / point_lifetime), 0.0, 1.0)
		var half_w: float = (trail_width * 0.5) * life_t
		var c: Color = trail_color
		c.a *= life_t

		_imm_mesh.surface_set_color(c)
		_imm_mesh.surface_add_vertex(p + side * half_w)
		_imm_mesh.surface_set_color(c)
		_imm_mesh.surface_add_vertex(p - side * half_w)

	_imm_mesh.surface_end()
