class_name TrinketVortex
extends TrinketEffect

## Vortex -> Lv.10 Evolution: Blackhole!
## Inverted explosion ("knock-in"): triggers on enemy, wall, OR floor impact and sucks enemies inward + stuns.
## Blackhole (Lv.10) creates a lingering gravity well dealing DPS that flings enemies randomly when it ends!

@export_group("Vortex Tuning")
@export_range(2.0, 14.0, 0.5) var base_pull_radius: float = 5.5
@export_range(0.2, 2.0, 0.1) var per_level_radius_bonus: float = 0.5
@export_range(4.0, 30.0, 1.0) var base_pull_strength: float = 14.0
@export_range(2.0, 40.0, 1.0) var base_vortex_damage: float = 8.0
@export_range(0.1, 2.5, 0.1) var base_stun_duration: float = 0.45
@export_range(0.1, 1.0, 0.05) var base_stun_chance: float = 0.45
@export_range(1.0, 4.0, 0.1) var blackhole_duration: float = 2.2


func get_effective_radius(level: int) -> float:
	var r: float = base_pull_radius + per_level_radius_bonus * float(maxi(0, level - 1))
	return r * (1.4 if is_evolved(level) else 1.0)


func get_effective_strength(level: int) -> float:
	return base_pull_strength + 1.8 * float(maxi(0, level - 1))


func get_effective_damage(level: int) -> float:
	return (base_vortex_damage + 3.0 * float(maxi(0, level - 1))) * (1.5 if is_evolved(level) else 1.0)


func get_effective_stun_duration(level: int) -> float:
	return base_stun_duration + 0.12 * float(maxi(0, level - 1))


func get_effective_stun_chance(level: int) -> float:
	return clampf(base_stun_chance + 0.06 * float(maxi(0, level - 1)), 0.1, 1.0)


func apply_stage(
	spec: ProjectileSpec,
	_stage_index: int,
	level: int,
	_out_specs: Array[ProjectileSpec],
	_alloc_spec: Callable,
	_remaining_budget: int
) -> bool:
	spec.vortex_radius = maxf(spec.vortex_radius, get_effective_radius(level))
	spec.vortex_strength = maxf(spec.vortex_strength, get_effective_strength(level))
	return false
