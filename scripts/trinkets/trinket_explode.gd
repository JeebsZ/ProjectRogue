class_name TrinketExplode
extends TrinketEffect

## Explode trinket: causes projectiles to burst on hit or after a fuse time limit.
## Acts as a sequence boundary: trinkets placed AFTER Explode modify the explosion itself
## (Enlarge -> growing blast, Zigzag -> dragging zigzag explosion, Twin -> split halves).

@export_group("Explode Tuning")
@export_range(1.0, 12.0, 0.2) var blast_radius: float = 3.0
@export_range(0.5, 4.0, 0.1) var blast_damage_multiplier: float = 1.25
@export_range(0.2, 1.5, 0.05) var fuse_time_multiplier: float = 0.65
@export_range(0.3, 1.5, 0.05) var child_speed_multiplier: float = 0.75
@export_range(0.2, 3.0, 0.1) var child_lifetime: float = 1.0
@export_range(0.1, 2.0, 0.05) var per_level_radius_bonus: float = 0.35
@export_range(0.05, 0.5, 0.02) var per_level_damage_bonus: float = 0.14
@export_range(0.0, 0.15, 0.01) var per_level_duration_bonus: float = 0.03

@export_group("Explode Knockback & Drag Balance")
@export_range(0.0, 40.0, 0.5) var knockback_force: float = 13.0
@export_range(0.0, 2.0, 0.05) var knockback_upward_bias: float = 0.55
@export_range(0.1, 1.0, 0.05) var dragging_damage_multiplier: float = 0.55
@export_range(0.05, 1.0, 0.05) var dragging_min_damage_ratio: float = 0.25

@export_group("Explode VFX & SFX")
@export var blast_color: Color = Color(1.0, 0.48, 0.14, 0.9)
@export_range(0.1, 1.2, 0.02) var blast_duration: float = 0.35
@export var explode_sfx: AudioStream
@export_range(-24.0, 6.0, 0.5) var explode_sfx_volume_db: float = -2.0
@export_range(0.0, 0.3, 0.01) var explode_sfx_pitch_variance: float = 0.1


func apply_stage(
	spec: ProjectileSpec,
	stage_index: int,
	level: int,
	_out_specs: Array[ProjectileSpec],
	_alloc_spec: Callable,
	_remaining_budget: int
) -> bool:
	var lv_bonus: int = maxi(0, level - 1)
	var scale_boost: float = clampf(spec.radius / 0.16, 1.0, 3.0)
	var level_radius: float = (blast_radius + per_level_radius_bonus * float(lv_bonus)) * (1.25 if is_evolved(level) else 1.0)
	spec.explode_on_end = true
	spec.explode_radius = level_radius * scale_boost
	spec.explode_damage = spec.damage * (blast_damage_multiplier + per_level_damage_bonus * float(lv_bonus))
	spec.explode_color = get_effective_color(level) if is_evolved(level) else blast_color
	spec.explode_duration = blast_duration + per_level_duration_bonus * float(lv_bonus) + (0.18 if is_evolved(level) else 0.0)
	spec.explode_knockback = knockback_force * (1.0 + 0.05 * float(lv_bonus))
	spec.explode_knockback_up = knockback_upward_bias
	spec.explode_drag_dmg_mult = dragging_damage_multiplier
	spec.explode_drag_min_dmg_ratio = dragging_min_damage_ratio
	spec.explode_child_speed_mult = child_speed_multiplier
	spec.explode_child_lifetime = child_lifetime
	spec.lifetime = maxf(0.18, spec.lifetime * fuse_time_multiplier)
	spec.next_stage_index = stage_index + 1
	return true
