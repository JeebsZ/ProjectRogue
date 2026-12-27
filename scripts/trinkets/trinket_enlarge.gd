class_name TrinketEnlarge
extends TrinketEffect

## Enlarge trinket: increases projectile size, hit radius, and damage.
## When placed AFTER Explode, causes the explosion itself to gradually swell larger!

@export_group("Enlarge Tuning")
@export_range(1.1, 4.0, 0.05) var size_multiplier: float = 1.2
@export_range(1.1, 4.0, 0.05) var radius_multiplier: float = 1.2
@export_range(1.0, 3.0, 0.05) var damage_multiplier: float = 1.2
@export_range(0.5, 1.2, 0.05) var speed_multiplier: float = 0.94
@export_range(0.05, 0.5, 0.05) var per_level_size_bonus: float = 0.3
@export_range(0.02, 0.5, 0.01) var per_level_damage_bonus: float = 0.12


func get_effective_multiplier(level: int) -> float:
	var mult: float = size_multiplier + per_level_size_bonus * float(maxi(0, level - 1))
	if is_evolved(level):
		mult *= 1.25
	return mult


func apply_stage(
	spec: ProjectileSpec,
	_stage_index: int,
	level: int,
	_out_specs: Array[ProjectileSpec],
	_alloc_spec: Callable,
	_remaining_budget: int
) -> bool:
	var mult: float = get_effective_multiplier(level)
	var rad_mult: float = radius_multiplier + per_level_size_bonus * float(maxi(0, level - 1))
	if is_evolved(level):
		rad_mult *= 1.25
	spec.scale *= mult
	spec.radius *= rad_mult
	spec.damage *= (damage_multiplier + per_level_damage_bonus * float(maxi(0, level - 1)))
	spec.speed *= speed_multiplier
	if spec.explode_on_end:
		spec.explode_radius *= mult
	return false
