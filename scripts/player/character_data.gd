class_name CharacterData
extends Resource

## Editable playable character/class stats and Risk of Rain 2-style 4-skill kit (M1, M2, Shift, R).
## Duplicate this .tres file to create new characters with different base HP, movement, and skill kits.

enum KitType { PISTOLERO, BLADEMASTER }

@export var character_id: StringName = &"pistolero"
@export var display_name: String = "Pistolero"
@export var kit_type: KitType = KitType.PISTOLERO
@export var body_color: Color = Color(0.2, 0.58, 0.82, 1.0)

@export_group("Vitals")
@export_range(20.0, 500.0, 5.0) var max_health: float = 100.0
@export_range(0.0, 3.0, 0.05) var hit_invulnerability_seconds: float = 1.0

@export_group("Movement")
@export_range(3.0, 20.0, 0.5) var move_speed: float = 8.5
@export_range(6.0, 28.0, 0.5) var sprint_speed: float = 13.0
@export_range(10.0, 45.0, 0.5) var dash_speed: float = 26.0
@export_range(0.3, 6.0, 0.1) var dash_cooldown: float = 1.6

@export_group("4-Skill Kit (M1, M2, Shift, R)")
@export var skill_m1_name: String = "Shoot"
@export var skill_m2_name: String = "Nade"
@export var skill_shift_name: String = "Dash"
@export var skill_r_name: String = "Storm"
@export_range(1.0, 15.0, 0.2) var secondary_cooldown: float = 4.0
@export_range(4.0, 30.0, 0.5) var ultimate_cooldown: float = 12.0
@export_range(0.8, 6.0, 0.1) var ultimate_duration: float = 2.2
