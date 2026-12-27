class_name PlayerInput
extends Node

## Local input reader. Only writes into InputState and drives the local CameraRig look angles.
## Never mutates physics bodies, weapons, or combat state directly.

@export_group("Mouse Look")
@export_range(0.0005, 0.01, 0.0001) var mouse_sensitivity: float = 0.0025
@export_range(-88.0, 0.0, 1.0) var min_pitch_deg: float = -82.0
@export_range(0.0, 88.0, 1.0) var max_pitch_deg: float = 75.0
@export var capture_mouse_on_start: bool = true

@export_group("References")
@export var camera_rig_path: NodePath = NodePath("../CameraRig")

var state: InputState = InputState.new()
var _camera_rig: CameraRig = null
var _yaw: float = 0.0
var _pitch: float = -0.18
var _jump_buffered: bool = false
var _dash_buffered: bool = false
var _secondary_buffered: bool = false
var _ultimate_buffered: bool = false


func _ready() -> void:
	_camera_rig = get_node_or_null(camera_rig_path) as CameraRig
	if capture_mouse_on_start and not DisplayServer.get_name().contains("headless"):
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_mouse"):
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			return

	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		_yaw -= motion.relative.x * mouse_sensitivity
		_pitch = clampf(
			_pitch - motion.relative.y * mouse_sensitivity,
			deg_to_rad(min_pitch_deg),
			deg_to_rad(max_pitch_deg)
		)
		if _camera_rig != null:
			_camera_rig.set_look_angles(_yaw, _pitch)

	if event.is_action_pressed(&"jump"):
		_jump_buffered = true
	if event.is_action_pressed(&"sprint_dash"):
		_dash_buffered = true
	if event.is_action_pressed(&"secondary_skill"):
		_secondary_buffered = true
	if event.is_action_pressed(&"ultimate_skill"):
		_ultimate_buffered = true


func poll_input() -> InputState:
	state.move_axis = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_backward")
	state.camera_yaw = _yaw
	state.jump_just_pressed = _jump_buffered
	_jump_buffered = false
	state.dash_just_pressed = _dash_buffered
	_dash_buffered = false
	state.secondary_just_pressed = _secondary_buffered
	_secondary_buffered = false
	state.ultimate_just_pressed = _ultimate_buffered
	_ultimate_buffered = false
	state.sprint_held = Input.is_action_pressed(&"sprint_dash")
	state.fire_held = Input.is_action_pressed(&"fire")

	if _camera_rig != null:
		state.aim_target_point = _camera_rig.get_crosshair_world_point()

	return state
