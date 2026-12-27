class_name EnemyData
extends Resource

## Editable enemy archetype (Swarmer, Rusher, Spitter, or future Boss).
## Duplicate this .tres file to add new enemy types or balance HP, speed, damage, color, and XP drop.

@export var enemy_id: StringName = &"swarmer"
@export var display_name: String = "Swarmer"
@export var color: Color = Color(0.86, 0.22, 0.24, 1.0)
@export var visual_scale: Vector3 = Vector3(0.95, 1.0, 0.95)
@export_range(0.3, 3.0, 0.05) var hit_radius: float = 0.6

@export_group("Stats")
@export_range(5.0, 5000.0, 5.0) var max_health: float = 24.0
@export_range(1.0, 20.0, 0.2) var move_speed: float = 3.8
@export_range(1.0, 100.0, 1.0) var contact_damage: float = 10.0
@export_range(1, 500, 1) var xp_reward: int = 12
@export_range(0.1, 5.0, 0.1) var spawn_weight: float = 1.0
@export_range(0.0, 0.9, 0.05) var poison_resistance: float = 0.0
@export_range(0.0, 0.9, 0.05) var ignite_resistance: float = 0.0

@export_group("Ranged Attack (Spitter)")
@export var is_ranged: bool = false
@export_range(4.0, 30.0, 0.5) var preferred_range: float = 12.0
@export_range(0.5, 6.0, 0.1) var fire_cooldown: float = 2.4
@export_range(4.0, 35.0, 0.5) var projectile_speed: float = 14.0
@export_range(1.0, 50.0, 1.0) var projectile_damage: float = 10.0

@export_group("Anti-Air Hook (Sky-Hooker Elite / Boss)")
@export var has_aerial_hook: bool = false
@export_range(8.0, 50.0, 1.0) var hook_range: float = 34.0
@export_range(0.3, 1.5, 0.05) var hook_telegraph_seconds: float = 0.65
@export_range(2.0, 14.0, 0.5) var hook_cooldown: float = 5.2
@export_range(8.0, 40.0, 1.0) var hook_pull_speed: float = 23.0
@export_range(2.0, 40.0, 1.0) var hook_damage: float = 10.0
@export_range(0, 6, 1) var max_concurrent_active: int = 0
