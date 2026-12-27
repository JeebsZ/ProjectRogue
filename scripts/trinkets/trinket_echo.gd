class_name TrinketEcho
extends TrinketEffect

## Echo -> Lv.10 Evolution: Shadow Clone (Mirage-style 6 holographic clones mimicking you!).
## M1: fires again | M2: double nade | Shift: clone dashes after you | R: summons a clone that casts Ultimate!

@export_group("Echo Tuning")
@export_range(0.15, 1.2, 0.05) var echo_delay_seconds: float = 0.3
@export_range(0.3, 1.2, 0.05) var echo_damage_ratio: float = 0.65
@export_range(2, 8, 1) var shadow_clone_count: int = 6


func get_echo_count(level: int) -> int:
	if is_evolved(level):
		return shadow_clone_count
	if level >= 7:
		return 3
	if level >= 4:
		return 2
	return 1


func get_effective_description(level: int) -> String:
	if is_evolved(level):
		return "Summons %d Shadow Clones!" % shadow_clone_count
	var c: int = get_echo_count(level)
	return "Echoes cast %d time%s" % [c, "s" if c > 1 else ""]


func apply_stage(
	spec: ProjectileSpec,
	_stage_index: int,
	level: int,
	_out_specs: Array[ProjectileSpec],
	_alloc_spec: Callable,
	_remaining_budget: int
) -> bool:
	var _unused_spec: ProjectileSpec = spec
	var _unused_lv: int = level
	return false
