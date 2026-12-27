class_name HoloArenaController
extends Node3D

## Gigantic Circular Mechanical Hologram Arena (96m diameter!).
## Every `shift_interval_seconds` (or press [B]), the outer & center mechanical rings rotate and SNAP-LOCK,
## then a holographic scan wave sweeps across the arena and materializes a new greyboxed biome with
## elevated overhangs, wide ramps, sky bridges, arches, and biome-specific environmental hazards!
## All biome structures & hazards are pre-allocated in _ready() for zero runtime node creation/freeing.

signal biome_shift_started(biome_name: String, accent_color: Color)
signal biome_shift_completed(biome_name: String)

@export_group("Arena Geometry")
@export_range(24.0, 72.0, 1.0) var arena_radius: float = 48.0
@export_range(5.0, 16.0, 0.5) var center_clear_radius: float = 9.0
@export_range(10.0, 600.0, 10.0) var shift_interval_seconds: float = 150.0 # 2.5 min per biome shift

@export_group("Biomes")
@export var biomes: Array[BiomeData] = []

@export_group("Mechanism & Hologram SFX")
@export var mechanism_lock_sfx: AudioStream
@export var hologram_morph_sfx: AudioStream
@export_range(-24.0, 6.0, 0.5) var mechanism_sfx_volume_db: float = -1.0

@export_group("Scene References")
@export var world_environment_path: NodePath = NodePath("../WorldEnvironment")
@export var directional_light_path: NodePath = NodePath("../DirectionalLight3D")
@export var player_path: NodePath = NodePath("../Player")
@export var combat_authority_path: NodePath = NodePath("../CombatAuthority")
@export var enemy_pool_path: NodePath = NodePath("../EnemyPool")
@export var vfx_pool_path: NodePath = NodePath("../VfxPool")
@export var sfx_pool_path: NodePath = NodePath("../SfxPool")

enum ShiftPhase { IDLE, SNAP_LOCK, HOLOGRAM_MORPH }

const MAX_OVERHANGS: int = 6
const MAX_BRIDGES: int = 4
const MAX_ARCHES: int = 4
const MAX_PILLARS: int = 12
const MAX_RAMPS: int = 8
const MAX_WALLS: int = 10

const MAX_SKY_HAZARDS: int = 8
const MAX_UPDRAFTS: int = 4
const MAX_PULSE_RINGS: int = 2

@onready var _floor_mesh: MeshInstance3D = $Floor/MeshInstance3D
@onready var _center_ring: Node3D = $Centerpiece/CenterRing
@onready var _center_core_mesh: MeshInstance3D = $Centerpiece/CoreMesh
@onready var _outer_ring: Node3D = $OuterMechanismRing
@onready var _scan_wave: MeshInstance3D = $ScanWave
@onready var _props_root: Node3D = $BiomeProps
@onready var _sfx_player: AudioStreamPlayer = $MechanismSfxPlayer

var current_biome_index: int = -1
var _phase: ShiftPhase = ShiftPhase.IDLE
var _phase_timer: float = 0.0
var _shift_cooldown_timer: float = 0.0

var _outer_start_yaw: float = 0.0
var _outer_target_yaw: float = 0.0
var _center_start_yaw: float = 0.0
var _center_target_yaw: float = 0.0

var _prev_biome: BiomeData = null
var _next_biome: BiomeData = null

var _world_env: WorldEnvironment = null
var _sun_light: DirectionalLight3D = null
var _player: PlayerController = null
var _authority: CombatAuthority = null
var _enemy_pool: EnemyPool = null
var _vfx_pool: VfxPool = null
var _sfx_pool: SfxPool = null

var _floor_mat: StandardMaterial3D = null
var _core_mat: StandardMaterial3D = null
var _prop_solid_mat: StandardMaterial3D = null
var _prop_holo_mat: StandardMaterial3D = null
var _scan_wave_mat: StandardMaterial3D = null

# Pre-allocated greyboxed playable zone pools
var _overhangs: Array[StaticBody3D] = []
var _bridges: Array[StaticBody3D] = []
var _arches: Array[StaticBody3D] = []
var _pillars: Array[StaticBody3D] = []
var _ramps: Array[StaticBody3D] = []
var _walls: Array[StaticBody3D] = []
var _active_props: Array[StaticBody3D] = []
var _prop_target_y: PackedFloat32Array = PackedFloat32Array()

# Pre-allocated biome environmental hazard pools (zero runtime allocations!)
var _hazards_root: Node3D = null
var _hazard_spawn_timer: float = 2.5

# Sky hazards (Frost Spire falling icicles & Volcanic Core raining meteors)
var _icicle_mesh: CylinderMesh = null
var _meteor_mesh: SphereMesh = null
var _icicle_mat: StandardMaterial3D = null
var _meteor_mat: StandardMaterial3D = null
var _aoe_decal_tex: ImageTexture = null
var _surface_ray: PhysicsRayQueryParameters3D = null
var _sh_decals: Array[Decal] = []
var _sh_bodies: Array[MeshInstance3D] = []
var _sh_state: PackedByteArray = PackedByteArray() # 0=idle, 1=telegraph, 2=falling
var _sh_pos: PackedVector3Array = PackedVector3Array()
var _sh_start_pos: PackedVector3Array = PackedVector3Array()
var _sh_timer: PackedFloat32Array = PackedFloat32Array()
var _sh_telegraph_dur: PackedFloat32Array = PackedFloat32Array()
var _sh_radius: PackedFloat32Array = PackedFloat32Array()
var _sh_damage: PackedFloat32Array = PackedFloat32Array()
var _sh_is_meteor: PackedByteArray = PackedByteArray()

# Sunken Ruins Ancient Wind Geyser Updrafts
var _updraft_decals: Array[Decal] = []
var _updraft_pos: PackedVector3Array = PackedVector3Array()
var _updraft_cd: PackedFloat32Array = PackedFloat32Array()
var _updraft_mob_cd: PackedFloat32Array = PackedFloat32Array()
var _updrafts_active: bool = false

# Holo-Nexus Expanding Energy Pulse Rings
var _pulse_meshes: Array[MeshInstance3D] = []
var _pulse_mats: Array[StandardMaterial3D] = []
var _pulse_active: PackedByteArray = PackedByteArray()
var _pulse_radius: PackedFloat32Array = PackedFloat32Array()
var _pulse_prev_radius: PackedFloat32Array = PackedFloat32Array()
var _pulse_hit_player: PackedByteArray = PackedByteArray()

var _fallback_lock_sfx: AudioStream = null
var _fallback_morph_sfx: AudioStream = null
var _fallback_impact_sfx: AudioStream = null
var _fallback_updraft_sfx: AudioStream = null
var _morph_sfx_played: bool = false


func _ready() -> void:
	_world_env = get_node_or_null(world_environment_path) as WorldEnvironment
	_sun_light = get_node_or_null(directional_light_path) as DirectionalLight3D
	_player = get_node_or_null(player_path) as PlayerController
	_authority = get_node_or_null(combat_authority_path) as CombatAuthority
	_enemy_pool = get_node_or_null(enemy_pool_path) as EnemyPool
	_vfx_pool = get_node_or_null(vfx_pool_path) as VfxPool
	_sfx_pool = get_node_or_null(sfx_pool_path) as SfxPool

	_fallback_lock_sfx = PlaceholderSfx.create_mechanism_lock_sfx()
	_fallback_morph_sfx = PlaceholderSfx.create_hologram_morph_sfx()
	_fallback_impact_sfx = PlaceholderSfx.create_explode_sfx()
	_fallback_updraft_sfx = PlaceholderSfx.create_dash_sfx()

	_setup_materials()
	_build_outer_ring_segments()
	_preallocate_biome_props()
	_preallocate_biome_hazards()

	if _scan_wave != null:
		_scan_wave.visible = false

	_shift_cooldown_timer = shift_interval_seconds
	if not biomes.is_empty():
		_apply_biome_immediate(0)


func _setup_materials() -> void:
	_floor_mat = StandardMaterial3D.new()
	_floor_mat.roughness = 0.88
	if _floor_mesh != null:
		_floor_mesh.material_override = _floor_mat

	_core_mat = StandardMaterial3D.new()
	_core_mat.emission_enabled = true
	_core_mat.emission_energy_multiplier = 2.4
	if _center_core_mesh != null:
		_center_core_mesh.material_override = _core_mat

	_prop_solid_mat = StandardMaterial3D.new()
	_prop_solid_mat.roughness = 0.78

	_prop_holo_mat = StandardMaterial3D.new()
	_prop_holo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_prop_holo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_prop_holo_mat.emission_enabled = true
	_prop_holo_mat.emission_energy_multiplier = 2.2

	_scan_wave_mat = StandardMaterial3D.new()
	_scan_wave_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_scan_wave_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_scan_wave_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if _scan_wave != null:
		_scan_wave.material_override = _scan_wave_mat


func _build_outer_ring_segments() -> void:
	if _outer_ring == null:
		return
	var seg_count: int = 24
	var seg_mat: StandardMaterial3D = StandardMaterial3D.new()
	seg_mat.albedo_color = Color(0.2, 0.23, 0.28, 1.0)
	seg_mat.metallic = 0.5
	seg_mat.roughness = 0.55

	var tooth_mat: StandardMaterial3D = StandardMaterial3D.new()
	tooth_mat.albedo_color = Color(0.32, 0.36, 0.44, 1.0)
	tooth_mat.metallic = 0.6
	tooth_mat.roughness = 0.45

	var wall_len: float = (TAU * arena_radius / float(seg_count)) + 1.4
	var wall_mesh: BoxMesh = BoxMesh.new()
	wall_mesh.size = Vector3(wall_len, 5.2, 2.4)
	var wall_shape: BoxShape3D = BoxShape3D.new()
	wall_shape.size = Vector3(wall_len, 24.0, 2.8)

	var tooth_mesh: BoxMesh = BoxMesh.new()
	tooth_mesh.size = Vector3(3.4, 8.8, 3.6)

	for i: int in range(seg_count):
		var angle: float = (TAU / float(seg_count)) * float(i)
		var pos: Vector3 = Vector3(sin(angle) * (arena_radius + 0.8), 2.6, cos(angle) * (arena_radius + 0.8))

		var seg: StaticBody3D = StaticBody3D.new()
		seg.collision_layer = 1
		seg.collision_mask = 0
		seg.position = pos
		seg.rotation.y = angle

		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = wall_mesh
		mi.material_override = seg_mat
		seg.add_child(mi)

		var col: CollisionShape3D = CollisionShape3D.new()
		col.shape = wall_shape
		col.position.y = 9.0
		seg.add_child(col)

		if i % 2 == 0:
			var pylon: MeshInstance3D = MeshInstance3D.new()
			pylon.mesh = tooth_mesh
			pylon.material_override = tooth_mat
			pylon.position = Vector3(0.0, 1.8, 0.4)
			seg.add_child(pylon)

		_outer_ring.add_child(seg)


func _preallocate_biome_props() -> void:
	if _props_root == null:
		return

	# 1. Elevated Overhang Decks (walkable roof at y=3.8m + spacious under-pass beneath!)
	var deck_mesh: BoxMesh = BoxMesh.new()
	deck_mesh.size = Vector3(12.0, 0.8, 9.0)
	var deck_shape: BoxShape3D = BoxShape3D.new()
	deck_shape.size = deck_mesh.size

	var col_mesh: BoxMesh = BoxMesh.new()
	col_mesh.size = Vector3(1.1, 3.8, 1.1)
	var col_shape: BoxShape3D = BoxShape3D.new()
	col_shape.size = col_mesh.size

	var curb_mesh: BoxMesh = BoxMesh.new()
	curb_mesh.size = Vector3(12.0, 0.55, 0.5)
	var curb_shape: BoxShape3D = BoxShape3D.new()
	curb_shape.size = curb_mesh.size

	var corner_offsets: Array[Vector3] = [
		Vector3(-5.2, 1.9, -3.7),
		Vector3(5.2, 1.9, -3.7),
		Vector3(-5.2, 1.9, 3.7),
		Vector3(5.2, 1.9, 3.7),
	]

	for i: int in range(MAX_OVERHANGS):
		var body: StaticBody3D = StaticBody3D.new()
		body.name = "OverhangDeck_%d" % i
		body.collision_layer = 1
		body.collision_mask = 0
		body.visible = false
		_add_box_part(body, "Deck", deck_mesh, deck_shape, Vector3(0.0, 3.8, 0.0))
		_add_box_part(body, "BackCurb", curb_mesh, curb_shape, Vector3(0.0, 4.45, -4.25))
		for c_idx: int in range(corner_offsets.size()):
			_add_box_part(body, "Support_%d" % c_idx, col_mesh, col_shape, corner_offsets[c_idx])
		_props_root.add_child(body)
		_overhangs.append(body)

	# 2. Sky Bridges / Catwalks (connects elevated overhangs across the arena!)
	var bridge_mesh: BoxMesh = BoxMesh.new()
	bridge_mesh.size = Vector3(1.0, 0.6, 4.2) # Scaled dynamically in X to bridge the exact gap!
	var bridge_shape: BoxShape3D = BoxShape3D.new()
	bridge_shape.size = bridge_mesh.size

	for i: int in range(MAX_BRIDGES):
		var body: StaticBody3D = _make_prop_body("SkyBridge_%d" % i, bridge_mesh, bridge_shape)
		_bridges.append(body)

	# 3. Monumental Walk-Through Arches (2 tall columns + heavy overhead lintel)
	var arch_col_mesh: BoxMesh = BoxMesh.new()
	arch_col_mesh.size = Vector3(2.0, 7.6, 2.0)
	var arch_col_shape: BoxShape3D = BoxShape3D.new()
	arch_col_shape.size = arch_col_mesh.size

	var arch_top_mesh: BoxMesh = BoxMesh.new()
	arch_top_mesh.size = Vector3(11.8, 1.6, 2.5)
	var arch_top_shape: BoxShape3D = BoxShape3D.new()
	arch_top_shape.size = arch_top_mesh.size

	for i: int in range(MAX_ARCHES):
		var body: StaticBody3D = StaticBody3D.new()
		body.name = "Arch_%d" % i
		body.collision_layer = 1
		body.collision_mask = 0
		body.visible = false
		_add_box_part(body, "LeftCol", arch_col_mesh, arch_col_shape, Vector3(-4.6, 3.8, 0.0))
		_add_box_part(body, "RightCol", arch_col_mesh, arch_col_shape, Vector3(4.6, 3.8, 0.0))
		_add_box_part(body, "Lintel", arch_top_mesh, arch_top_shape, Vector3(0.0, 8.1, 0.0))
		_props_root.add_child(body)
		_arches.append(body)

	# 4. Wide Ramps (lead smoothly from floor y=0 up to Overhang Decks y=3.8!)
	var ramp_mesh: BoxMesh = BoxMesh.new()
	ramp_mesh.size = Vector3(5.2, 0.55, 11.8)
	var ramp_shape: BoxShape3D = BoxShape3D.new()
	ramp_shape.size = ramp_mesh.size

	for i: int in range(MAX_RAMPS):
		var body: StaticBody3D = _make_prop_body("WideRamp_%d" % i, ramp_mesh, ramp_shape)
		_ramps.append(body)

	# 5. Monolith Pillars & Tactical Cover Walls
	var pillar_mesh: BoxMesh = BoxMesh.new()
	pillar_mesh.size = Vector3(2.8, 6.0, 2.8)
	var pillar_shape: BoxShape3D = BoxShape3D.new()
	pillar_shape.size = pillar_mesh.size

	for i: int in range(MAX_PILLARS):
		var body: StaticBody3D = _make_prop_body("Pillar_%d" % i, pillar_mesh, pillar_shape)
		_pillars.append(body)

	var cover_mesh: BoxMesh = BoxMesh.new()
	cover_mesh.size = Vector3(5.8, 2.2, 1.4)
	var cover_shape: BoxShape3D = BoxShape3D.new()
	cover_shape.size = cover_mesh.size

	for i: int in range(MAX_WALLS):
		var body: StaticBody3D = _make_prop_body("Cover_%d" % i, cover_mesh, cover_shape)
		_walls.append(body)


func _add_box_part(parent: StaticBody3D, part_name: String, mesh_res: Mesh, shape_res: Shape3D, local_pos: Vector3) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Mesh_%s" % part_name
	mi.mesh = mesh_res
	mi.position = local_pos
	mi.material_override = _prop_solid_mat
	parent.add_child(mi)

	var col: CollisionShape3D = CollisionShape3D.new()
	col.name = "Col_%s" % part_name
	col.shape = shape_res
	col.position = local_pos
	col.disabled = true
	parent.add_child(col)


func _make_prop_body(node_name: String, mesh_res: Mesh, shape_res: Shape3D) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.collision_mask = 0
	body.visible = false
	_add_box_part(body, "Main", mesh_res, shape_res, Vector3.ZERO)
	_props_root.add_child(body)
	return body


func _create_aoe_decal_texture() -> ImageTexture:
	var sz: int = 128
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz) * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var nx: float = (float(x) + 0.5 - half) / half
			var ny: float = (float(y) + 0.5 - half) / half
			var r: float = sqrt(nx * nx + ny * ny)
			var a: float = 0.0
			if r >= 0.80 and r <= 0.96:
				a = 1.0 # Crisp outer warning ring
			elif r >= 0.44 and r <= 0.50:
				a = 0.65 # Inner target ring
			elif r < 0.80:
				a = 0.22 # Subtle danger fill
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


func _preallocate_biome_hazards() -> void:
	_hazards_root = Node3D.new()
	_hazards_root.name = "BiomeHazards"
	add_child(_hazards_root)

	_aoe_decal_tex = _create_aoe_decal_texture()
	_surface_ray = PhysicsRayQueryParameters3D.new()
	_surface_ray.collision_mask = 1 # Environment (floors, bridges, overhangs, ramps)
	_surface_ray.collide_with_areas = false
	_surface_ray.collide_with_bodies = true

	# Shared meshes & materials for Icicles and Meteors
	_icicle_mesh = CylinderMesh.new()
	_icicle_mesh.top_radius = 0.68
	_icicle_mesh.bottom_radius = 0.04
	_icicle_mesh.height = 3.6
	_icicle_mesh.radial_segments = 8

	_icicle_mat = StandardMaterial3D.new()
	_icicle_mat.albedo_color = Color(0.65, 0.94, 1.0, 0.92)
	_icicle_mat.emission_enabled = true
	_icicle_mat.emission = Color(0.35, 0.85, 1.0, 1.0)
	_icicle_mat.emission_energy_multiplier = 1.4
	_icicle_mat.roughness = 0.15

	_meteor_mesh = SphereMesh.new()
	_meteor_mesh.radius = 1.15
	_meteor_mesh.height = 2.3
	_meteor_mesh.radial_segments = 10
	_meteor_mesh.rings = 6

	_meteor_mat = StandardMaterial3D.new()
	_meteor_mat.albedo_color = Color(1.0, 0.38, 0.08, 1.0)
	_meteor_mat.emission_enabled = true
	_meteor_mat.emission = Color(1.0, 0.42, 0.08, 1.0)
	_meteor_mat.emission_energy_multiplier = 2.8

	_sh_state.resize(MAX_SKY_HAZARDS)
	_sh_pos.resize(MAX_SKY_HAZARDS)
	_sh_start_pos.resize(MAX_SKY_HAZARDS)
	_sh_timer.resize(MAX_SKY_HAZARDS)
	_sh_telegraph_dur.resize(MAX_SKY_HAZARDS)
	_sh_radius.resize(MAX_SKY_HAZARDS)
	_sh_damage.resize(MAX_SKY_HAZARDS)
	_sh_is_meteor.resize(MAX_SKY_HAZARDS)

	for i: int in range(MAX_SKY_HAZARDS):
		# Projected 2D UV Decal — renders cleanly on top of bridges, overhangs, ramps, AND floors!
		var decal: Decal = Decal.new()
		decal.name = "HazardDecal_%d" % i
		decal.texture_albedo = _aoe_decal_tex
		decal.texture_emission = _aoe_decal_tex
		decal.emission_energy = 2.8
		decal.upper_fade = 0.05
		decal.lower_fade = 0.05
		decal.size = Vector3(6.0, 12.0, 6.0)
		decal.visible = false
		_hazards_root.add_child(decal)
		_sh_decals.append(decal)

		var b_mi: MeshInstance3D = MeshInstance3D.new()
		b_mi.name = "HazardBody_%d" % i
		b_mi.mesh = _icicle_mesh
		b_mi.material_override = _icicle_mat
		b_mi.visible = false
		_hazards_root.add_child(b_mi)
		_sh_bodies.append(b_mi)

	# Sunken Ruins Updraft Pads (Projected Decals!)
	_updraft_pos.resize(MAX_UPDRAFTS)
	_updraft_cd.resize(MAX_UPDRAFTS)
	_updraft_mob_cd.resize(MAX_UPDRAFTS)
	for i: int in range(MAX_UPDRAFTS):
		var u_dec: Decal = Decal.new()
		u_dec.name = "UpdraftDecal_%d" % i
		u_dec.texture_albedo = _aoe_decal_tex
		u_dec.texture_emission = _aoe_decal_tex
		u_dec.emission_energy = 2.2
		u_dec.modulate = Color(0.32, 0.95, 0.8, 0.85)
		u_dec.size = Vector3(6.0, 4.0, 6.0)
		u_dec.visible = false
		_hazards_root.add_child(u_dec)
		_updraft_decals.append(u_dec)

	# Holo-Nexus Expanding Energy Pulse Rings
	_pulse_active.resize(MAX_PULSE_RINGS)
	_pulse_radius.resize(MAX_PULSE_RINGS)
	_pulse_prev_radius.resize(MAX_PULSE_RINGS)
	_pulse_hit_player.resize(MAX_PULSE_RINGS)
	var pulse_torus: TorusMesh = TorusMesh.new()
	pulse_torus.inner_radius = 0.96
	pulse_torus.outer_radius = 1.0
	pulse_torus.rings = 48
	pulse_torus.ring_segments = 8

	for i: int in range(MAX_PULSE_RINGS):
		var p_mat: StandardMaterial3D = StandardMaterial3D.new()
		p_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		p_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		p_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		p_mat.albedo_color = Color(0.85, 0.32, 1.0, 0.85)

		var p_mi: MeshInstance3D = MeshInstance3D.new()
		p_mi.name = "PulseRing_%d" % i
		p_mi.mesh = pulse_torus
		p_mi.material_override = p_mat
		p_mi.position = Vector3(0.0, 0.65, 0.0)
		p_mi.visible = false
		p_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hazards_root.add_child(p_mi)
		_pulse_meshes.append(p_mi)
		_pulse_mats.append(p_mat)


func _unhandled_input(event: InputEvent) -> void:
	# Quick test key [B] to preview the gigantic mechanism snap-lock & hologram biome shift anytime!
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.physical_keycode == KEY_B:
			trigger_next_biome_shift()


func reset_arena() -> void:
	_phase = ShiftPhase.IDLE
	_phase_timer = 0.0
	_shift_cooldown_timer = shift_interval_seconds
	_clear_all_hazards()
	if _scan_wave != null:
		_scan_wave.visible = false
	if not biomes.is_empty():
		_apply_biome_immediate(0)


func get_active_biome() -> BiomeData:
	if current_biome_index >= 0 and current_biome_index < biomes.size():
		return biomes[current_biome_index]
	return null


func get_active_sky_hazard_count() -> int:
	var count: int = 0
	for i: int in range(MAX_SKY_HAZARDS):
		if _sh_state[i] != 0:
			count += 1
	return count


func _clear_all_hazards() -> void:
	for i: int in range(MAX_SKY_HAZARDS):
		_sh_state[i] = 0
		_sh_timer[i] = 0.0
		if i < _sh_decals.size():
			_sh_decals[i].visible = false
		if i < _sh_bodies.size():
			_sh_bodies[i].visible = false

	_updrafts_active = false
	for i: int in range(MAX_UPDRAFTS):
		_updraft_cd[i] = 0.0
		_updraft_mob_cd[i] = 0.0
		if i < _updraft_decals.size():
			_updraft_decals[i].visible = false

	for i: int in range(MAX_PULSE_RINGS):
		_pulse_active[i] = 0
		_pulse_radius[i] = 0.0
		_pulse_prev_radius[i] = 0.0
		_pulse_hit_player[i] = 0
		if i < _pulse_meshes.size():
			_pulse_meshes[i].visible = false


func trigger_next_biome_shift() -> void:
	if biomes.size() <= 1 or _phase != ShiftPhase.IDLE:
		return

	var next_idx: int = (current_biome_index + 1) % biomes.size()
	_prev_biome = biomes[current_biome_index] if current_biome_index >= 0 else biomes[0]
	_next_biome = biomes[next_idx]
	current_biome_index = next_idx

	_phase = ShiftPhase.SNAP_LOCK
	_phase_timer = 0.0
	_morph_sfx_played = false
	_shift_cooldown_timer = shift_interval_seconds
	_clear_all_hazards()

	if _outer_ring != null:
		_outer_start_yaw = _outer_ring.rotation.y
		_outer_target_yaw = _outer_start_yaw + deg_to_rad(15.0)
	if _center_ring != null:
		_center_start_yaw = _center_ring.rotation.y
		_center_target_yaw = _center_start_yaw - deg_to_rad(90.0)

	if _sfx_player != null:
		_sfx_player.stream = mechanism_lock_sfx if mechanism_lock_sfx != null else _fallback_lock_sfx
		_sfx_player.volume_db = mechanism_sfx_volume_db
		_sfx_player.pitch_scale = randf_range(0.96, 1.04)
		_sfx_player.play()

	biome_shift_started.emit(_next_biome.display_name, _next_biome.ring_accent_color)


func _process(delta: float) -> void:
	if _phase == ShiftPhase.IDLE:
		if _center_ring != null:
			_center_ring.rotation.y += delta * 0.35
		_shift_cooldown_timer -= delta
		if _shift_cooldown_timer <= 0.0 and biomes.size() > 1:
			trigger_next_biome_shift()
		else:
			_step_biome_hazards(delta)
		return

	_phase_timer += delta

	if _phase == ShiftPhase.SNAP_LOCK:
		var dur: float = 0.85
		var t: float = clampf(_phase_timer / dur, 0.0, 1.0)
		var ease_snap: float = 1.0 + 1.45 * pow(t - 1.0, 3.0) + 0.45 * pow(t - 1.0, 2.0)
		if _outer_ring != null:
			_outer_ring.rotation.y = lerpf(_outer_start_yaw, _outer_target_yaw, ease_snap)
		if _center_ring != null:
			_center_ring.rotation.y = lerpf(_center_start_yaw, _center_target_yaw, ease_snap)

		if t >= 1.0:
			_begin_hologram_morph()

	elif _phase == ShiftPhase.HOLOGRAM_MORPH:
		var dur: float = 1.45
		var t: float = clampf(_phase_timer / dur, 0.0, 1.0)
		var smooth_t: float = t * t * (3.0 - 2.0 * t)

		if _scan_wave != null:
			_scan_wave.visible = true
			var wave_rad: float = lerpf(2.5, arena_radius + 3.5, smooth_t)
			_scan_wave.scale = Vector3(wave_rad, 1.0, wave_rad)
			if _scan_wave_mat != null:
				var c: Color = _next_biome.hologram_color
				c.a = (1.0 - t) * 0.85
				_scan_wave_mat.albedo_color = c

		_blend_palette(_prev_biome, _next_biome, smooth_t)
		for i: int in range(_active_props.size()):
			var prop: StaticBody3D = _active_props[i]
			var target_y: float = _prop_target_y[i]
			prop.position.y = lerpf(target_y - 6.0, target_y, smooth_t)

		if t >= 1.0:
			_finalize_hologram_to_reality()


func _begin_hologram_morph() -> void:
	_phase = ShiftPhase.HOLOGRAM_MORPH
	_phase_timer = 0.0

	if _sfx_player != null and not _morph_sfx_played:
		_morph_sfx_played = true
		_sfx_player.stream = hologram_morph_sfx if hologram_morph_sfx != null else _fallback_morph_sfx
		_sfx_player.volume_db = mechanism_sfx_volume_db - 2.0
		_sfx_player.pitch_scale = 1.0
		_sfx_player.play()

	_prop_holo_mat.albedo_color = _next_biome.hologram_color
	_prop_holo_mat.emission = _next_biome.hologram_color
	_layout_props_for_biome(_next_biome, true)


func _finalize_hologram_to_reality() -> void:
	_phase = ShiftPhase.IDLE
	if _scan_wave != null:
		_scan_wave.visible = false

	_blend_palette(_next_biome, _next_biome, 1.0)
	for i: int in range(_active_props.size()):
		var prop: StaticBody3D = _active_props[i]
		prop.position.y = _prop_target_y[i]
		_set_prop_solid(prop, true)

	_apply_biome_physics_and_hazards(_next_biome)
	biome_shift_completed.emit(_next_biome.display_name)


func _apply_biome_immediate(index: int) -> void:
	current_biome_index = index
	var b: BiomeData = biomes[index]
	_prev_biome = b
	_next_biome = b
	_blend_palette(b, b, 1.0)
	_layout_props_for_biome(b, false)
	_apply_biome_physics_and_hazards(b)


func _apply_biome_physics_and_hazards(b: BiomeData) -> void:
	_clear_all_hazards()
	if b == null:
		return
	if _player != null:
		_player.set_biome_physics(b.floor_traction, b.speed_multiplier, b.gravity_multiplier)

	_hazard_spawn_timer = minf(2.2, b.hazard_interval_seconds)

	# Sunken Ruins: activate 4 glowing Ancient Wind Geyser Updraft Pads around the inner ring!
	if b.hazard_type == BiomeData.HazardType.RUINS_UPDRAFTS:
		_updrafts_active = true
		for i: int in range(MAX_UPDRAFTS):
			var ang: float = (TAU / float(MAX_UPDRAFTS)) * float(i) + PI * 0.25
			var pos: Vector3 = Vector3(cos(ang) * 15.5, 0.0, sin(ang) * 15.5)
			_updraft_pos[i] = pos
			_updraft_cd[i] = 0.0
			_updraft_mob_cd[i] = 0.0
			_updraft_decals[i].position = pos
			_updraft_decals[i].modulate = b.hazard_color
			_updraft_decals[i].visible = true


func _step_biome_hazards(delta: float) -> void:
	var b: BiomeData = get_active_biome()
	if b == null or b.hazard_type == BiomeData.HazardType.NONE:
		return

	# 1. Sunken Ruins: Ancient Wind Geyser Updrafts
	if b.hazard_type == BiomeData.HazardType.RUINS_UPDRAFTS and _updrafts_active:
		_step_ruins_updrafts(delta, b)

	# 2. Frost Spire (Falling Icicles) & Volcanic Core (Raining Meteors)
	elif b.hazard_type == BiomeData.HazardType.ICE_SLIP_AND_ICICLES or b.hazard_type == BiomeData.HazardType.VOLCANO_METEORS:
		_hazard_spawn_timer -= delta
		if _hazard_spawn_timer <= 0.0:
			_hazard_spawn_timer = b.hazard_interval_seconds * randf_range(0.85, 1.15)
			var is_meteor: bool = b.hazard_type == BiomeData.HazardType.VOLCANO_METEORS
			_spawn_sky_hazard(b, is_meteor, true)
			# Frost Spire occasionally drops a second distant icicle for atmosphere
			if not is_meteor and randf() < 0.45:
				_spawn_sky_hazard(b, false, false)
		_step_sky_hazards(delta, b)

	# 3. Holo-Nexus: Expanding Holographic Energy Pulse Rings (jump or dash over!)
	elif b.hazard_type == BiomeData.HazardType.NEXUS_PULSE_RINGS:
		_hazard_spawn_timer -= delta
		if _hazard_spawn_timer <= 0.0:
			_hazard_spawn_timer = b.hazard_interval_seconds
			_spawn_nexus_pulse_ring(b)
		_step_nexus_pulse_rings(delta, b)


func _step_ruins_updrafts(delta: float, b: BiomeData) -> void:
	var t_spin: float = Time.get_ticks_msec() * 0.0025
	for i: int in range(MAX_UPDRAFTS):
		if _updraft_cd[i] > 0.0:
			_updraft_cd[i] = maxf(0.0, _updraft_cd[i] - delta)
		if _updraft_mob_cd[i] > 0.0:
			_updraft_mob_cd[i] = maxf(0.0, _updraft_mob_cd[i] - delta)

		var pulse_d: float = b.hazard_radius * 2.0 * (0.9 + 0.12 * sin(t_spin + float(i)))
		_updraft_decals[i].size = Vector3(pulse_d, 6.0, pulse_d)
		_updraft_decals[i].rotation.y += delta * 1.4

		var pad_pos: Vector3 = _updraft_pos[i]

		# Launch enemies walking over the updraft pad skyward too!
		if _updraft_mob_cd[i] <= 0.0 and _enemy_pool != null:
			var launched: int = _enemy_pool.apply_aoe_damage(pad_pos, b.hazard_radius, 0.0, 15.0, 1.35)
			if launched > 0:
				_updraft_mob_cd[i] = 0.65
				if _vfx_pool != null:
					_vfx_pool.spawn_dynamic_explosion(pad_pos + Vector3(0.0, 0.5, 0.0), Vector3(0.0, 5.5, 0.0), 1.2, 2.5, b.hazard_color, 0.3, 0.0, 0.0)

		if _updraft_cd[i] <= 0.0 and _player != null:
			var dx: float = _player.global_position.x - pad_pos.x
			var dz: float = _player.global_position.z - pad_pos.z
			if (dx * dx + dz * dz) <= (b.hazard_radius * b.hazard_radius) and _player.global_position.y < 1.9:
				_updraft_cd[i] = 0.85
				_player.velocity.y = 16.5
				_player.apply_knockback(Vector3(0.0, 2.0, 0.0))
				if _vfx_pool != null:
					_vfx_pool.spawn_dynamic_explosion(pad_pos + Vector3(0.0, 0.5, 0.0), Vector3(0.0, 6.0, 0.0), 1.4, 2.8, b.hazard_color, 0.35, 0.0, 0.0)
				if _sfx_pool != null and _fallback_updraft_sfx != null:
					_sfx_pool.play_at(_fallback_updraft_sfx, pad_pos, -4.0, 1.25, 0.08)


func _sample_top_surface_y(x: float, z: float) -> float:
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space_state == null or _surface_ray == null:
		return 0.0
	_surface_ray.from = Vector3(x, 22.0, z)
	_surface_ray.to = Vector3(x, -1.0, z)
	var hit: Dictionary = space_state.intersect_ray(_surface_ray)
	if not hit.is_empty():
		return (hit["position"] as Vector3).y
	return 0.0


func _spawn_sky_hazard(b: BiomeData, is_meteor: bool, bias_near_player: bool) -> void:
	var slot: int = -1
	for i: int in range(MAX_SKY_HAZARDS):
		if _sh_state[i] == 0:
			slot = i
			break
	if slot < 0:
		return

	var target_pos: Vector3
	if bias_near_player and _player != null:
		var rand_ang: float = randf() * TAU
		var rand_dist: float = randf_range(2.5, 11.5)
		target_pos = Vector3(
			_player.global_position.x + cos(rand_ang) * rand_dist,
			0.0,
			_player.global_position.z + sin(rand_ang) * rand_dist
		)
		var flat_len: float = Vector2(target_pos.x, target_pos.z).length()
		if flat_len > arena_radius - 3.5:
			var clamp_scale: float = (arena_radius - 3.5) / maxf(flat_len, 0.01)
			target_pos.x *= clamp_scale
			target_pos.z *= clamp_scale
	else:
		var ang: float = randf() * TAU
		var dist: float = randf_range(center_clear_radius + 2.0, arena_radius - 4.0)
		target_pos = Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)

	# Snap target_pos.y to the highest solid surface (bridge, overhang, ramp, or floor!)
	target_pos.y = _sample_top_surface_y(target_pos.x, target_pos.z)

	_sh_state[slot] = 1
	_sh_pos[slot] = target_pos
	var sky_offset: Vector3 = Vector3(randf_range(-5.0, 5.0), 32.0, randf_range(-5.0, 5.0)) if is_meteor else Vector3(0.0, 26.0, 0.0)
	_sh_start_pos[slot] = target_pos + sky_offset
	_sh_telegraph_dur[slot] = b.hazard_telegraph_seconds
	_sh_timer[slot] = b.hazard_telegraph_seconds
	_sh_radius[slot] = b.hazard_radius
	_sh_damage[slot] = b.hazard_damage
	_sh_is_meteor[slot] = 1 if is_meteor else 0

	var decal: Decal = _sh_decals[slot]
	decal.position = target_pos
	decal.size = Vector3(b.hazard_radius * 2.0, 12.0, b.hazard_radius * 2.0)
	decal.modulate = b.hazard_color
	decal.visible = true

	var body: MeshInstance3D = _sh_bodies[slot]
	body.mesh = _meteor_mesh if is_meteor else _icicle_mesh
	body.material_override = _meteor_mat if is_meteor else _icicle_mat
	body.position = _sh_start_pos[slot]
	body.visible = false


func _step_sky_hazards(delta: float, b: BiomeData) -> void:
	for i: int in range(MAX_SKY_HAZARDS):
		var st: int = _sh_state[i]
		if st == 0:
			continue

		if st == 1: # Projected 2D Decal telegraph pulsing on bridges/overhangs/ramps/floor!
			_sh_timer[i] -= delta
			var t: float = 1.0 - clampf(_sh_timer[i] / maxf(0.1, _sh_telegraph_dur[i]), 0.0, 1.0)
			var pulse_d: float = _sh_radius[i] * 2.0 * (0.86 + 0.14 * sin(t * 22.0))
			_sh_decals[i].size = Vector3(pulse_d, 12.0, pulse_d)
			var col: Color = b.hazard_color
			col.a = lerpf(0.45, 1.0, t)
			_sh_decals[i].modulate = col

			if _sh_timer[i] <= 0.0:
				_sh_state[i] = 2
				_sh_timer[i] = 0.28 if _sh_is_meteor[i] == 1 else 0.22
				_sh_bodies[i].visible = true
				_sh_bodies[i].position = _sh_start_pos[i]

		elif st == 2: # Falling rapidly to impact!
			var fall_dur: float = 0.28 if _sh_is_meteor[i] == 1 else 0.22
			_sh_timer[i] -= delta
			var t_fall: float = 1.0 - clampf(_sh_timer[i] / fall_dur, 0.0, 1.0)
			_sh_bodies[i].position = _sh_start_pos[i].lerp(_sh_pos[i] + Vector3(0.0, 1.2, 0.0), t_fall * t_fall)

			if _sh_timer[i] <= 0.0:
				_resolve_sky_hazard_impact(i, b)


func _resolve_sky_hazard_impact(slot: int, b: BiomeData) -> void:
	var pos: Vector3 = _sh_pos[slot]
	var rad: float = _sh_radius[slot]
	var dmg: float = _sh_damage[slot]
	var is_meteor: bool = _sh_is_meteor[slot] == 1

	_sh_state[slot] = 0
	_sh_decals[slot].visible = false
	_sh_bodies[slot].visible = false

	if _vfx_pool != null:
		_vfx_pool.spawn_dynamic_explosion(pos + Vector3(0.0, 0.4, 0.0), Vector3.ZERO, rad * 0.55, rad * 1.15, b.hazard_color, 0.36, 0.0, 0.0)
	if _sfx_pool != null and _fallback_impact_sfx != null:
		_sfx_pool.play_at(_fallback_impact_sfx, pos, -4.0 if is_meteor else -6.0, 0.78 if is_meteor else 1.45, 0.1)

	# Damage & knock back enemies inside the impact radius
	if _enemy_pool != null:
		_enemy_pool.apply_aoe_damage(pos, rad, dmg * 1.5, 13.0 if is_meteor else 9.0, 0.6)

	# Damage & knock back player if caught inside the telegraphed circle
	if _player != null:
		var delta_vec: Vector3 = _player.global_position - pos
		var flat_dist: float = Vector2(delta_vec.x, delta_vec.z).length()
		if flat_dist <= rad and absf(delta_vec.y) < 3.4:
			var push: Vector3 = Vector3(delta_vec.x, 0.0, delta_vec.z).normalized() if flat_dist > 0.05 else Vector3.FORWARD
			var src_name: String = "Volcanic Meteor" if is_meteor else "Falling Icicle"
			_player.take_damage(dmg, (push + Vector3(0.0, 0.65, 0.0)).normalized() * (13.0 if is_meteor else 9.0), src_name)

	# Volcanic Core meteors leave a brief magma burn pool on the ground!
	if is_meteor and _authority != null:
		_authority.spawn_hazard_zone(2, pos, rad * 0.8, 3.0, 9.0, 0.0, 0, rad * 0.8)


func _spawn_nexus_pulse_ring(b: BiomeData) -> void:
	for i: int in range(MAX_PULSE_RINGS):
		if _pulse_active[i] == 0:
			_pulse_active[i] = 1
			_pulse_radius[i] = 3.5
			_pulse_prev_radius[i] = 3.5
			_pulse_hit_player[i] = 0
			_pulse_meshes[i].scale = Vector3(3.5, 1.0, 3.5)
			_pulse_meshes[i].visible = true
			_pulse_mats[i].albedo_color = b.hazard_color
			if _sfx_pool != null and _fallback_morph_sfx != null:
				_sfx_pool.play_at(_fallback_morph_sfx, Vector3.ZERO, -6.0, 1.35, 0.05)
			return


func _step_nexus_pulse_rings(delta: float, b: BiomeData) -> void:
	var expand_speed: float = 12.5
	for i: int in range(MAX_PULSE_RINGS):
		if _pulse_active[i] == 0:
			continue
		var prev_r: float = _pulse_radius[i]
		_pulse_prev_radius[i] = prev_r
		_pulse_radius[i] += expand_speed * delta
		var r: float = _pulse_radius[i]
		if r >= arena_radius:
			_pulse_active[i] = 0
			_pulse_meshes[i].visible = false
			continue

		_pulse_meshes[i].scale = Vector3(r, 1.0, r)
		var col: Color = b.hazard_color
		col.a = clampf(1.0 - (r / arena_radius) * 0.75, 0.15, 0.9)
		_pulse_mats[i].albedo_color = col

		# Zap & knock back grounded enemies crossed by the expanding pulse ring!
		if _enemy_pool != null:
			_enemy_pool.apply_ring_damage(prev_r, r, b.hazard_damage * 1.4, 11.0, 1.6)

		# Check if expanding energy ring crosses grounded player (jump or dash over it!)
		if _pulse_hit_player[i] == 0 and _player != null and not _player.is_dashing():
			var p_pos: Vector3 = _player.global_position
			var p_dist: float = Vector2(p_pos.x, p_pos.z).length()
			if absf(p_dist - r) <= 1.25 and p_pos.y < 1.35:
				_pulse_hit_player[i] = 1
				var out_dir: Vector3 = Vector3(p_pos.x, 0.0, p_pos.z).normalized() if p_dist > 0.1 else Vector3.FORWARD
				_player.take_damage(b.hazard_damage, (out_dir + Vector3(0.0, 0.5, 0.0)).normalized() * 10.0, "Holo-Pulse Ring")


func _layout_props_for_biome(b: BiomeData, as_hologram: bool) -> void:
	for oh: StaticBody3D in _overhangs:
		_disable_prop(oh)
	for br: StaticBody3D in _bridges:
		_disable_prop(br)
	for ar: StaticBody3D in _arches:
		_disable_prop(ar)
	for p: StaticBody3D in _pillars:
		_disable_prop(p)
	for r: StaticBody3D in _ramps:
		_disable_prop(r)
	for w: StaticBody3D in _walls:
		_disable_prop(w)
	_active_props.clear()
	_prop_target_y.clear()

	# 1. Place Elevated Overhang Decks in a grand symmetrical ring around the Centerpiece!
	var oh_count: int = mini(b.overhang_count, _overhangs.size())
	var oh_radius: float = 25.5
	var oh_positions: Array[Vector3] = []
	var oh_angles: PackedFloat32Array = PackedFloat32Array()
	var base_rot: float = randf() * TAU

	for i: int in range(oh_count):
		var angle: float = base_rot + (TAU / float(maxi(1, oh_count))) * float(i)
		var pos: Vector3 = Vector3(cos(angle) * oh_radius, 0.0, sin(angle) * oh_radius)
		oh_positions.append(pos)
		oh_angles.append(angle)

		var oh: StaticBody3D = _overhangs[i]
		oh.scale = Vector3.ONE
		oh.rotation = Vector3(0.0, atan2(-pos.x, -pos.z), 0.0)
		oh.position = Vector3(pos.x, -6.0 if as_hologram else 0.0, pos.z)
		_activate_prop(oh, 0.0, as_hologram)

	# 2. Place Wide Ramps leading cleanly from the arena floor right onto each Overhang Deck!
	var r_count: int = mini(b.ramp_count, _ramps.size())
	var ramps_used: int = 0
	for i: int in range(mini(oh_count, r_count)):
		var oh_pos: Vector3 = oh_positions[i]
		var inward: Vector3 = Vector3(-oh_pos.x, 0.0, -oh_pos.z).normalized()
		# Attach wide ramp flush to the inward front edge of the Overhang Deck (4.5m half-depth + 5.3m half-ramp)
		var ramp_pos: Vector3 = oh_pos + inward * 9.8
		var ramp: StaticBody3D = _ramps[ramps_used]
		ramp.scale = Vector3.ONE
		var ramp_yaw: float = atan2(inward.x, inward.z)
		ramp.rotation = Vector3(deg_to_rad(19.0), ramp_yaw, 0.0)
		var target_y: float = 1.9
		ramp.position = Vector3(ramp_pos.x, target_y - (6.0 if as_hologram else 0.0), ramp_pos.z)
		_activate_prop(ramp, target_y, as_hologram)
		ramps_used += 1

	# Remaining ramps become outer-ring jump/vantage ramps
	for i: int in range(ramps_used, r_count):
		var angle: float = base_rot + (TAU / float(maxi(1, r_count - ramps_used))) * float(i - ramps_used) + 0.55
		var dist: float = 36.5
		var ramp: StaticBody3D = _ramps[i]
		var target_y: float = 1.7
		ramp.scale = Vector3(0.95, 1.0, 0.9)
		ramp.rotation = Vector3(deg_to_rad(-18.0), angle + PI * 0.5, 0.0)
		ramp.position = Vector3(cos(angle) * dist, target_y - (6.0 if as_hologram else 0.0), sin(angle) * dist)
		_activate_prop(ramp, target_y, as_hologram)

	# 3. Connect Adjacent Overhang Decks with Elevated Sky Bridges!
	var br_count: int = mini(b.bridge_count, mini(_bridges.size(), oh_count))
	if oh_count >= 2:
		for i: int in range(br_count):
			var pos_a: Vector3 = oh_positions[i]
			var pos_b: Vector3 = oh_positions[(i + 1) % oh_count]
			var mid: Vector3 = (pos_a + pos_b) * 0.5
			var diff: Vector3 = pos_b - pos_a
			var span_len: float = maxf(4.0, diff.length() - 9.0)
			var yaw: float = atan2(-diff.z, diff.x)
			var br: StaticBody3D = _bridges[i]
			br.scale = Vector3(span_len, 1.0, 1.0)
			br.rotation = Vector3(0.0, yaw, 0.0)
			var target_y: float = 3.8
			br.position = Vector3(mid.x, target_y - (6.0 if as_hologram else 0.0), mid.z)
			_activate_prop(br, target_y, as_hologram)

	# 4. Place Monumental Arches around the outer promenade!
	var ar_count: int = mini(b.arch_count, _arches.size())
	for i: int in range(ar_count):
		var angle: float = base_rot + (TAU / float(maxi(1, ar_count))) * float(i) + (PI / float(maxi(1, oh_count)))
		var dist: float = 38.5
		var ar: StaticBody3D = _arches[i]
		ar.scale = Vector3.ONE
		ar.rotation = Vector3(0.0, atan2(-cos(angle), -sin(angle)), 0.0)
		ar.position = Vector3(cos(angle) * dist, -6.0 if as_hologram else 0.0, sin(angle) * dist)
		_activate_prop(ar, 0.0, as_hologram)

	# 5. Monolith Pillars & Tactical Cover Walls in outer/mid sectors
	var p_count: int = mini(b.pillar_count, _pillars.size())
	for i: int in range(p_count):
		var angle: float = base_rot + (TAU / float(maxi(1, p_count))) * float(i) + randf_range(-0.18, 0.18)
		var dist: float = randf_range(33.5, arena_radius - 5.5)
		var prop: StaticBody3D = _pillars[i]
		var h_scale: float = b.prop_height_scale * randf_range(0.85, 1.3)
		var target_y: float = 3.0 * h_scale
		prop.scale = Vector3(1.0, h_scale, 1.0)
		prop.rotation = Vector3(0.0, randf() * TAU, 0.0)
		prop.position = Vector3(cos(angle) * dist, target_y - (6.0 if as_hologram else 0.0), sin(angle) * dist)
		_activate_prop(prop, target_y, as_hologram)

	var w_count: int = mini(b.cover_wall_count, _walls.size())
	for i: int in range(w_count):
		var angle: float = base_rot + (TAU / float(maxi(1, w_count))) * float(i) + 0.35
		var dist: float = randf_range(13.0, 17.5) if i % 2 == 0 else randf_range(34.0, 41.0)
		var prop: StaticBody3D = _walls[i]
		var target_y: float = 1.1
		prop.scale = Vector3.ONE
		prop.rotation = Vector3(0.0, angle + PI * 0.5, 0.0)
		prop.position = Vector3(cos(angle) * dist, target_y - (6.0 if as_hologram else 0.0), sin(angle) * dist)
		_activate_prop(prop, target_y, as_hologram)


func _disable_prop(prop: StaticBody3D) -> void:
	prop.visible = false
	for child: Node in prop.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = true


func _set_prop_solid(prop: StaticBody3D, enable_collision: bool) -> void:
	for child: Node in prop.get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).material_override = _prop_solid_mat if enable_collision else _prop_holo_mat
		elif child is CollisionShape3D:
			(child as CollisionShape3D).disabled = not enable_collision


func _activate_prop(prop: StaticBody3D, target_y: float, as_hologram: bool) -> void:
	prop.visible = true
	_set_prop_solid(prop, not as_hologram)
	_active_props.append(prop)
	_prop_target_y.append(target_y)


func _blend_palette(a: BiomeData, b: BiomeData, t: float) -> void:
	if a == null or b == null:
		return
	if _floor_mat != null:
		_floor_mat.albedo_color = a.floor_color.lerp(b.floor_color, t)
	if _prop_solid_mat != null:
		_prop_solid_mat.albedo_color = a.prop_color.lerp(b.prop_color, t)
	if _core_mat != null:
		var accent: Color = a.ring_accent_color.lerp(b.ring_accent_color, t)
		_core_mat.albedo_color = accent
		_core_mat.emission = accent
	if _sun_light != null:
		_sun_light.light_color = a.sun_color.lerp(b.sun_color, t)
	if _world_env != null and _world_env.environment != null and _world_env.environment.sky != null:
		var sky_mat: ProceduralSkyMaterial = _world_env.environment.sky.sky_material as ProceduralSkyMaterial
		if sky_mat != null:
			sky_mat.sky_top_color = a.sky_top_color.lerp(b.sky_top_color, t)
			sky_mat.sky_horizon_color = a.sky_horizon_color.lerp(b.sky_horizon_color, t)
			sky_mat.ground_horizon_color = a.floor_color.lerp(b.floor_color, t)
