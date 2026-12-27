class_name TrinketZigzag
extends TrinketEffect

## Zigzag trinket: makes projectiles weave side-to-side along their flight path.
## When placed AFTER Explode, makes the explosion itself drag forward in a zigzagging trail!

@export_group("Zigzag Tuning")
@export_range(2.0, 40.0, 0.5) var wave_amplitude: float = 12.0
@export_range(2.0, 35.0, 0.5) var wave_frequency: float = 14.0
@export_range(0.0, 10.0, 0.25) var per_level_amp_bonus: float = 1.5
@export_range(0.0, 10.0, 0.25) var per_level_freq_bonus: float = 1.0
@export_range(0.0, 0.2, 0.01) var per_level_speed_bonus: float = 0.04


func get_effective_amplitude(level: int) -> float:
	var amp: float = wave_amplitude + per_level_amp_bonus * float(maxi(0, level - 1))
	return amp * (1.25 if is_evolved(level) else 1.0)


func get_effective_frequency(level: int) -> float:
	var freq: float = wave_frequency + per_level_freq_bonus * float(maxi(0, level - 1))
	return freq * (1.2 if is_evolved(level) else 1.0)


func apply_stage(
	spec: ProjectileSpec,
	_stage_index: int,
	level: int,
	_out_specs: Array[ProjectileSpec],
	_alloc_spec: Callable,
	_remaining_budget: int
) -> bool:
	spec.zigzag_amplitude += get_effective_amplitude(level)
	spec.zigzag_frequency = maxf(spec.zigzag_frequency, get_effective_frequency(level))
	spec.speed *= (1.0 + per_level_speed_bonus * float(maxi(0, level - 1)))
	return false
