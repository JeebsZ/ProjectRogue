class_name ProjectileSpec
extends RefCounted

## Reusable projectile spawn specification (pre-allocated in TrinketSequenceEvaluator for zero runtime allocations).

var origin: Vector3 = Vector3.ZERO
var direction: Vector3 = Vector3.FORWARD
var speed: float = 38.0
var damage: float = 10.0
var lifetime: float = 2.2
var scale: Vector3 = Vector3(0.32, 0.32, 0.32)
var radius: float = 0.16
var gravity_scale: float = 0.65
var drag: float = 0.0
var bounces: int = 0
var bounciness: float = 0.85

# Sequence & trinket behavior fields
var zigzag_amplitude: float = 0.0
var zigzag_frequency: float = 0.0
var zigzag_phase: float = 0.0

var explode_on_end: bool = false
var explode_radius: float = 0.0
var explode_damage: float = 0.0
var explode_color: Color = Color(1.0, 0.48, 0.12, 0.9)
var explode_duration: float = 0.32
var explode_knockback: float = 13.0
var explode_knockback_up: float = 0.55
var explode_drag_dmg_mult: float = 0.55
var explode_drag_min_dmg_ratio: float = 0.25
var explode_child_speed_mult: float = 0.72
var explode_child_lifetime: float = 1.1

var next_stage_index: int = -1
var chain_depth: int = 0
var spawned_from_explode: bool = false

# Status & utility augment fields (Ignite, Venom, Vortex)
var burn_dps: float = 0.0
var burn_duration: float = 0.0
var poison_dps: float = 0.0
var poison_duration: float = 0.0
var vortex_radius: float = 0.0
var vortex_strength: float = 0.0


func copy_from(other: ProjectileSpec) -> void:
	origin = other.origin
	direction = other.direction
	speed = other.speed
	damage = other.damage
	lifetime = other.lifetime
	scale = other.scale
	radius = other.radius
	gravity_scale = other.gravity_scale
	drag = other.drag
	bounces = other.bounces
	bounciness = other.bounciness
	zigzag_amplitude = other.zigzag_amplitude
	zigzag_frequency = other.zigzag_frequency
	zigzag_phase = other.zigzag_phase
	explode_on_end = other.explode_on_end
	explode_radius = other.explode_radius
	explode_damage = other.explode_damage
	explode_color = other.explode_color
	explode_duration = other.explode_duration
	explode_knockback = other.explode_knockback
	explode_knockback_up = other.explode_knockback_up
	explode_drag_dmg_mult = other.explode_drag_dmg_mult
	explode_drag_min_dmg_ratio = other.explode_drag_min_dmg_ratio
	explode_child_speed_mult = other.explode_child_speed_mult
	explode_child_lifetime = other.explode_child_lifetime
	next_stage_index = other.next_stage_index
	chain_depth = other.chain_depth
	spawned_from_explode = other.spawned_from_explode
	burn_dps = other.burn_dps
	burn_duration = other.burn_duration
	poison_dps = other.poison_dps
	poison_duration = other.poison_duration
	vortex_radius = other.vortex_radius
	vortex_strength = other.vortex_strength


func reset_from_weapon(
	p_origin: Vector3,
	p_direction: Vector3,
	weapon_data: WeaponData
) -> void:
	origin = p_origin
	direction = p_direction.normalized()
	speed = weapon_data.projectile_speed
	damage = weapon_data.projectile_damage
	lifetime = weapon_data.projectile_lifetime
	scale = weapon_data.projectile_scale
	radius = weapon_data.projectile_radius
	gravity_scale = weapon_data.gravity_scale
	drag = weapon_data.drag
	bounces = weapon_data.base_bounces
	bounciness = weapon_data.bounciness
	zigzag_amplitude = 0.0
	zigzag_frequency = 0.0
	zigzag_phase = 0.0
	explode_on_end = false
	explode_radius = 0.0
	explode_damage = 0.0
	explode_color = Color(1.0, 0.48, 0.12, 0.9)
	explode_duration = 0.32
	explode_knockback = 13.0
	explode_knockback_up = 0.55
	explode_drag_dmg_mult = 0.55
	explode_drag_min_dmg_ratio = 0.25
	explode_child_speed_mult = 0.72
	explode_child_lifetime = 1.1
	next_stage_index = -1
	chain_depth = 0
	spawned_from_explode = false
	burn_dps = 0.0
	burn_duration = 0.0
	poison_dps = 0.0
	poison_duration = 0.0
	vortex_radius = 0.0
	vortex_strength = 0.0
