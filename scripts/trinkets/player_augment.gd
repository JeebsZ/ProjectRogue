class_name PlayerAugment
extends TrinketEffect

## Passive player-stat augment (Health, Speed, Armor, Haste/Cooldowns).
## Appears in the Level-Up 1-of-3 pool and upgrades Lv.1 -> Lv.9 -> Lv.10 Evolution
## without consuming any of the 4-6 weapon sequence slots!

@export_group("Per-Level Player Bonuses")
@export_range(0.0, 100.0, 5.0) var max_hp_per_level: float = 0.0
@export_range(0.0, 10.0, 0.5) var hp_regen_when_evolved: float = 0.0
@export_range(0.0, 0.5, 0.01) var move_speed_pct_per_level: float = 0.0
@export_range(0.0, 0.25, 0.01) var armor_reduction_per_level: float = 0.0
@export_range(0.0, 0.2, 0.01) var dash_cooldown_reduction_per_level: float = 0.0
@export_range(0.0, 0.3, 0.01) var fire_rate_pct_per_level: float = 0.0
@export_range(0.0, 0.2, 0.01) var ult_cooldown_reduction_per_level: float = 0.0
@export_range(0.0, 2.0, 0.1) var ult_duration_bonus_evolved: float = 0.0
@export_range(0, 5, 1) var m2_extra_charges_per_2_levels: int = 0
@export_range(0.0, 0.15, 0.01) var m2_cooldown_reduction_per_level: float = 0.0


func is_passive_augment() -> bool:
	return true
