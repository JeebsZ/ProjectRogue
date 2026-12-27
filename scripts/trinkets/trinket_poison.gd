class_name TrinketPoison
extends TrinketEffect

## Poison -> Lv.10 Evolution: Toxin!
## Leveling up increases DPS, % apply chance, and slow%. Stacks up to 10x.
## Toxin (Lv.10) deals % max-health DPS and weakens enemies (+35% damage taken).

@export_group("Poison Tuning")
@export_range(1.0, 25.0, 0.5) var base_poison_dps: float = 4.5
@export_range(0.5, 8.0, 0.5) var per_level_dps_bonus: float = 2.0
@export_range(0.1, 1.0, 0.05) var base_apply_chance: float = 0.45
@export_range(0.02, 0.15, 0.01) var per_level_chance_bonus: float = 0.06
@export_range(0.05, 0.5, 0.02) var base_slow_pct: float = 0.14
@export_range(0.01, 0.06, 0.005) var per_level_slow_bonus: float = 0.03
@export_range(1.5, 10.0, 0.25) var poison_duration: float = 4.5
@export_range(1, 20, 1) var max_stacks: int = 10
@export_range(0.02, 0.25, 0.01) var toxin_max_hp_dps_pct: float = 0.08


func get_effective_dps(level: int) -> float:
	var dps: float = base_poison_dps + per_level_dps_bonus * float(maxi(0, level - 1))
	return dps * (1.6 if is_evolved(level) else 1.0)


func get_effective_chance(level: int) -> float:
	return clampf(base_apply_chance + per_level_chance_bonus * float(maxi(0, level - 1)), 0.1, 1.0)


func get_effective_slow(level: int) -> float:
	return clampf(base_slow_pct + per_level_slow_bonus * float(maxi(0, level - 1)), 0.05, 0.55)


func get_effective_duration(level: int) -> float:
	return poison_duration + (2.0 if is_evolved(level) else 0.0)


func apply_stage(
	spec: ProjectileSpec,
	_stage_index: int,
	level: int,
	_out_specs: Array[ProjectileSpec],
	_alloc_spec: Callable,
	_remaining_budget: int
) -> bool:
	spec.poison_dps += get_effective_dps(level)
	spec.poison_duration = maxf(spec.poison_duration, get_effective_duration(level))
	return false
