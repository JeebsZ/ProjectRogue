class_name TrinketTwin
extends TrinketEffect

## Twin trinket: splits everything before it into multiple angled shots/halves.
## Levels up on duplicates (Lv.1: 2, Lv.2: 3, Lv.3 Evolved: 4).

@export_group("Twin Tuning")
@export_range(2, 6, 1) var split_count: int = 2
@export_range(2.0, 45.0, 1.0) var spread_degrees: float = 12.0
@export_range(10.0, 90.0, 1.0) var post_explode_spread_degrees: float = 38.0
@export_range(0.25, 1.5, 0.05) var damage_multiplier: float = 0.72
@export_range(0.0, 0.2, 0.01) var per_level_damage_bonus: float = 0.05
@export_range(0.0, 0.15, 0.01) var per_level_speed_bonus: float = 0.03


func get_effective_split_count(level: int) -> int:
	# Lv.1-4: 2 splits | Lv.5-9: 3 splits | Lv.10 Evolution: 4 splits!
	if is_evolved(level):
		return split_count + 2
	if level >= 5:
		return split_count + 1
	return split_count


func get_effective_description(level: int) -> String:
	return "Splits bullets into %d" % get_effective_split_count(level)


func apply_stage(
	spec: ProjectileSpec,
	_stage_index: int,
	level: int,
	out_specs: Array[ProjectileSpec],
	alloc_spec: Callable,
	remaining_budget: int
) -> bool:
	var lv_bonus: int = maxi(0, level - 1)
	var effective_splits: int = get_effective_split_count(level)
	var angle_deg: float = post_explode_spread_degrees if spec.spawned_from_explode else spread_degrees
	if effective_splits > 2:
		angle_deg *= 1.0 + 0.2 * float(effective_splits - 2)

	var half_rad: float = deg_to_rad(angle_deg * 0.5)
	var base_dir: Vector3 = spec.direction.normalized()
	spec.damage *= (damage_multiplier + per_level_damage_bonus * float(lv_bonus))
	spec.speed *= (1.0 + per_level_speed_bonus * float(lv_bonus))

	spec.direction = base_dir.rotated(Vector3.UP, -half_rad).normalized()
	spec.zigzag_phase = 0.0

	var extra_needed: int = mini(effective_splits - 1, remaining_budget)
	for k: int in range(extra_needed):
		var clone: ProjectileSpec = alloc_spec.call() as ProjectileSpec
		if clone == null:
			break
		clone.copy_from(spec)
		var t: float = float(k + 1) / float(maxi(1, effective_splits - 1))
		var rot_angle: float = lerpf(-half_rad, half_rad, t)
		clone.direction = base_dir.rotated(Vector3.UP, rot_angle).normalized()
		clone.zigzag_phase = PI * float(k + 1)
		out_specs.append(clone)

	return false
