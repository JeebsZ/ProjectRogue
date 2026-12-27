class_name BiomeData
extends Resource

## Editable Biome preset for the Holographic Circular Arena.
## Duplicate this .tres file to create new biomes (colors, lighting, sky, greybox zones, and biome hazards).

enum HazardType {
	NONE,
	RUINS_UPDRAFTS,
	ICE_SLIP_AND_ICICLES,
	VOLCANO_METEORS,
	NEXUS_PULSE_RINGS,
}

@export var biome_id: StringName = &"desert_ruins"
@export var display_name: String = "SUNKEN RUINS"

@export_group("Arena Palette & Lighting")
@export var floor_color: Color = Color(0.56, 0.45, 0.34, 1.0)
@export var ring_accent_color: Color = Color(0.95, 0.72, 0.28, 1.0)
@export var prop_color: Color = Color(0.48, 0.36, 0.26, 1.0)
@export var sky_top_color: Color = Color(0.24, 0.44, 0.72, 1.0)
@export var sky_horizon_color: Color = Color(0.84, 0.72, 0.56, 1.0)
@export var sun_color: Color = Color(1.0, 0.94, 0.82, 1.0)
@export var hologram_color: Color = Color(0.25, 0.92, 1.0, 0.62)

@export_group("Greyboxed Playable Zones")
@export_range(0, 6, 1) var overhang_count: int = 4
@export_range(0, 4, 1) var bridge_count: int = 2
@export_range(0, 4, 1) var arch_count: int = 4
@export_range(2, 14, 1) var pillar_count: int = 8
@export_range(0, 8, 1) var ramp_count: int = 6
@export_range(0, 10, 1) var cover_wall_count: int = 6
@export_range(0.6, 2.2, 0.1) var prop_height_scale: float = 1.0

@export_group("Biome Hazards & Floor Physics")
@export var hazard_type: HazardType = HazardType.NONE
@export_range(0.08, 1.5, 0.02) var floor_traction: float = 1.0
@export_range(0.8, 1.5, 0.02) var speed_multiplier: float = 1.0
@export_range(0.5, 1.3, 0.02) var gravity_multiplier: float = 1.0
@export_range(1.0, 15.0, 0.25) var hazard_interval_seconds: float = 4.0
@export_range(0.5, 3.0, 0.1) var hazard_telegraph_seconds: float = 1.15
@export_range(4.0, 60.0, 1.0) var hazard_damage: float = 16.0
@export_range(1.5, 8.0, 0.25) var hazard_radius: float = 3.2
@export var hazard_color: Color = Color(0.35, 0.9, 1.0, 0.85)
