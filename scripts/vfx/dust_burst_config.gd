class_name DustBurstConfig
extends Resource

## Editable dust/smoke burst preset (similar to Unity ScriptableObject / Unreal DataAsset).
## Tweak color, puff count, ring size, speed, and lifetime directly in the Godot Inspector.

@export var color: Color = Color(0.76, 0.67, 0.56, 0.92)
@export_range(3, 32, 1) var puff_count: int = 10
@export_range(0.0, 2.0, 0.05) var ring_radius: float = 0.35
@export_range(0.05, 1.5, 0.02) var puff_start_scale: float = 0.28
@export_range(0.0, 1.5, 0.02) var puff_peak_scale: float = 0.44
@export_range(0.5, 12.0, 0.1) var outward_speed: float = 3.2
@export_range(0.0, 6.0, 0.1) var rise_speed: float = 1.15
@export_range(0.0, 12.0, 0.2) var drag: float = 4.5
@export_range(0.1, 2.5, 0.05) var lifetime: float = 0.48
