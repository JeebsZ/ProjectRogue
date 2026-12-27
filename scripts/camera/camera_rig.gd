class_name CameraRig
extends Node3D

## Third-person over-the-shoulder camera rig (Risk of Rain 2 style).
## Edit shoulder_offset, arm_length, and fov directly in the Godot Inspector.

@export_group("Framing")
@export var shoulder_offset: Vector3 = Vector3(0.85, 1.85, 0.0)
@export_range(1.5, 10.0, 0.1) var arm_length: float = 4.5
@export_range(50.0, 110.0, 1.0) var fov: float = 75.0
@export_range(20.0, 300.0, 5.0) var max_aim_distance: float = 120.0
@export_flags_3d_physics var aim_collision_mask: int = 5 # Environment (1) + Enemy (4)

@export_group("Dynamic Speed FOV")
@export var enable_speed_fov: bool = true
@export_range(0.0, 25.0, 0.5) var max_speed_fov_boost: float = 10.0
@export_range(1.0, 30.0, 0.5) var fov_reference_speed: float = 8.5
@export_range(1.0, 25.0, 0.5) var fov_smooth_speed: float = 8.0

@export_group("Camera Shake")
@export var enable_camera_shake: bool = true
@export_range(0.0, 1.0, 0.02) var max_shake_offset: float = 0.24
@export_range(1.0, 15.0, 0.5) var shake_decay: float = 5.5

@onready var _yaw_pivot: Node3D = $YawPivot
@onready var _pitch_pivot: Node3D = $YawPivot/PitchPivot
@onready var _spring_arm: SpringArm3D = $YawPivot/PitchPivot/SpringArm3D
@onready var _camera: Camera3D = $YawPivot/PitchPivot/SpringArm3D/Camera3D

var _ray_query: PhysicsRayQueryParameters3D = null
var _trauma: float = 0.0


func _ready() -> void:
	_apply_settings()
	_ray_query = PhysicsRayQueryParameters3D.new()
	_ray_query.collision_mask = aim_collision_mask
	_ray_query.collide_with_areas = false
	_ray_query.collide_with_bodies = true


func _apply_settings() -> void:
	if _yaw_pivot != null:
		_yaw_pivot.position = Vector3(0.0, shoulder_offset.y, 0.0)
	if _pitch_pivot != null:
		_pitch_pivot.position = Vector3(shoulder_offset.x, 0.0, shoulder_offset.z)
	if _spring_arm != null:
		_spring_arm.spring_length = arm_length
	if _camera != null:
		_camera.fov = fov


func set_look_angles(yaw_rad: float, pitch_rad: float) -> void:
	if _yaw_pivot != null:
		_yaw_pivot.rotation.y = yaw_rad
	if _pitch_pivot != null:
		_pitch_pivot.rotation.x = pitch_rad


func update_speed_fov(delta: float, horizontal_speed: float) -> void:
	if _camera == null:
		return
	var target_fov: float = fov
	if enable_speed_fov and fov_reference_speed > 0.01:
		var ratio: float = clampf(horizontal_speed / fov_reference_speed, 0.0, 1.5)
		target_fov = fov + max_speed_fov_boost * ratio
	_camera.fov = lerpf(_camera.fov, target_fov, minf(1.0, fov_smooth_speed * delta))


func add_trauma(amount: float) -> void:
	if not enable_camera_shake:
		return
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func _process(delta: float) -> void:
	if _camera == null:
		return
	if _trauma > 0.001:
		var shake: float = _trauma * _trauma * max_shake_offset
		_camera.h_offset = randf_range(-shake, shake)
		_camera.v_offset = randf_range(-shake, shake)
		_trauma = maxf(0.0, _trauma - shake_decay * delta)
	elif _camera.h_offset != 0.0 or _camera.v_offset != 0.0:
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0


func get_crosshair_world_point() -> Vector3:
	if _camera == null:
		return global_position + Vector3.FORWARD * max_aim_distance

	var cam_transform: Transform3D = _camera.global_transform
	var origin: Vector3 = cam_transform.origin
	var forward: Vector3 = -cam_transform.basis.z
	var far_point: Vector3 = origin + forward * max_aim_distance

	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space_state == null or _ray_query == null:
		return far_point

	_ray_query.from = origin
	_ray_query.to = far_point
	_ray_query.collision_mask = aim_collision_mask

	var hit: Dictionary = space_state.intersect_ray(_ray_query)
	if hit.is_empty():
		return far_point
	return hit["position"] as Vector3
