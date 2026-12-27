class_name TrinketEffect
extends Resource

## Base Resource class for all trinkets.
## Supports Vampire Survivors-style duplicate upgrades and evolution at max_level.

@export var trinket_id: StringName = &"base_trinket"
@export var display_name: String = "Trinket"
@export var short_description: String = ""
@export var flavor_text: String = ""
@export var accent_color: Color = Color(0.5, 0.75, 1.0, 1.0)
@export var icon: Texture2D

@export_group("Upgrade & Evolution")
@export_range(1, 10, 1) var max_level: int = 10
@export var evolved_name: String = ""
@export var evolved_description: String = ""
@export var evolved_color: Color = Color(1.0, 0.84, 0.24, 1.0)
@export var upgrade_stat_hint: String = "+Damage / Size"


func is_evolved(level: int) -> bool:
	return level >= max_level and max_level > 1


func get_effective_name(level: int) -> String:
	if is_evolved(level) and not evolved_name.is_empty():
		return evolved_name
	return display_name


func get_effective_description(level: int) -> String:
	if is_evolved(level) and not evolved_description.is_empty():
		return evolved_description
	return short_description


func get_effective_color(level: int) -> Color:
	if is_evolved(level):
		return evolved_color
	return accent_color


## Applies this trinket's effect to `spec` at `level` (1..max_level).
## Returns true if this trinket is a trigger boundary (like Explode) that defers later slots until trigger.
func apply_stage(
	spec: ProjectileSpec,
	stage_index: int,
	level: int,
	out_specs: Array[ProjectileSpec],
	alloc_spec: Callable,
	remaining_budget: int
) -> bool:
	var _u0: ProjectileSpec = spec
	var _u1: int = stage_index
	var _u2: int = level
	var _u3: Array[ProjectileSpec] = out_specs
	var _u4: Callable = alloc_spec
	var _u5: int = remaining_budget
	return false
