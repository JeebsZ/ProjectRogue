class_name WeaponData
extends Resource

## Editable weapon configuration asset (similar to Unity ScriptableObject / Unreal DataAsset).
## Duplicate this .tres file to create new weapons or balance variants without touching code.

@export var weapon_id: StringName = &"starter_gun"
@export var display_name: String = "Starter Gun"

@export_group("Firing")
@export var auto_fire: bool = false
@export var require_enemy_in_range: bool = false
@export var auto_aim_nearest_enemy: bool = false
@export_range(3.0, 80.0, 1.0) var attack_range: float = 22.0
@export_range(15.0, 180.0, 5.0) var auto_aim_cone_degrees: float = 70.0
@export_range(0.5, 30.0, 0.1) var fire_rate: float = 6.0
@export_range(0.0, 20.0, 0.1) var spread_degrees: float = 1.2

@export_group("Projectile")
@export_range(5.0, 150.0, 0.5) var projectile_speed: float = 38.0
@export_range(1.0, 500.0, 1.0) var projectile_damage: float = 10.0
@export_range(0.1, 10.0, 0.1) var projectile_lifetime: float = 2.2
@export_range(0.04, 2.0, 0.02) var projectile_radius: float = 0.16
@export var projectile_scale: Vector3 = Vector3(0.32, 0.32, 0.32)

@export_group("Physics")
@export_range(0.0, 5.0, 0.05) var gravity_scale: float = 0.65
@export_range(0.0, 5.0, 0.05) var drag: float = 0.0
@export_range(0, 10, 1) var base_bounces: int = 0
@export_range(0.0, 1.0, 0.05) var bounciness: float = 0.85

@export_group("Trinket Hard Caps")
@export_range(1, 256, 1) var max_projectiles_per_attack: int = 64
@export_range(1, 8, 1) var max_chain_depth: int = 4
