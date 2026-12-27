class_name TrinketIgnite
extends TrinketEffect

## Ignite -> Lv.10 Evolution: Magma!
## Leveling up increases burn DPS, % apply chance, and direct fire damage.
## Magma (Lv.10) melts enemies with massive damage.

@export_group("Ignite Tuning")
@export_range(2.0, 40.0, 1.0) var base_burn_dps: float = 8.0
@export_range(0.5, 10.0, 0.5) var per_level_dps_bonus: float = 3.5
@export_range(0.1, 1.0, 0.05) var base_apply_chance: float = 0.45
@export_range(0.02, 0.15, 0.01) var per_level_chance_bonus: float = 0.06
@export_range(0.02, 0.25, 0.01) var per_level_direct_dmg_bonus: float = 0.08
@export_range(1.0, 8.0, 0.25) var burn_duration: float = 3.2


func get_effective_dps(level: int) -> float:
	var dps: float = base_burn_dps + per_level_dps_bonus * float(maxi(0, level - 1))
	return dps * (1.85 if is_evolved(level) else 1.0)


func get_effective_chance(level: int) -> float:
	return clampf(base_apply_chance + per_level_chance_bonus * float(maxi(0, level - 1)), 0.1, 1.0)


func get_effective_duration(level: int) -> float:
	return burn_duration + (1.8 if is_evolved(level) else 0.0)


func apply_stage(
	spec: ProjectileSpec,
	_stage_index: int,
	level: int,
	_out_specs: Array[ProjectileSpec],
	_alloc_spec: Callable,
	_remaining_budget: int
) -> bool:
	spec.damage *= (1.0 + per_level_direct_dmg_bonus * float(maxi(0, level - 1)))
	spec.burn_dps = maxf(spec.burn_dps, get_effective_dps(level))
	spec.burn_duration = maxf(spec.burn_duration, get_effective_duration(level))
	return false
