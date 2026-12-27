class_name InputState
extends RefCounted

## Reusable per-player input snapshot (mutated in-place every physics frame for zero allocations).
## Keeps local input collection decoupled from simulation for future 1-4 player co-op.

var move_axis: Vector2 = Vector2.ZERO
var camera_yaw: float = 0.0
var aim_target_point: Vector3 = Vector3.ZERO
var jump_just_pressed: bool = false
var dash_just_pressed: bool = false
var sprint_held: bool = false
var fire_held: bool = false
var secondary_just_pressed: bool = false
var ultimate_just_pressed: bool = false


func clear() -> void:
	move_axis = Vector2.ZERO
	jump_just_pressed = false
	dash_just_pressed = false
	sprint_held = false
	fire_held = false
	secondary_just_pressed = false
	ultimate_just_pressed = false
