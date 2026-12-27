class_name CombatAuthority
extends Node

## Single authoritative coordinator for weapon fire, trinket sequence evaluation, dynamic explosions,
## and hit resolution. Ready for 1-4 player co-op (tracks per-owner loadouts and hard caps).
##
## Sequence Rule:
## - Trinkets BEFORE Explode modify the projectile(s) (Twin -> 2 bullets, Enlarge -> huge bullet, Zigzag -> weaving bullet).
## - Trinkets AFTER Explode modify the EXPLOSION(S) themselves (Twin -> blast splits into 2+ outward blasts,
##   Zigzag -> blasts drag/crawl in a weaving zigzag, Enlarge -> blasts gradually swell larger).

signal hit_resolved(owner_id: int, target: Object, hit_position: Vector3, damage: float)
signal explosion_resolved(owner_id: int, position: Vector3, radius: float, damage: float)

const ATTACK_BUDGET_RING_SIZE: int = 256
const MAX_BLASTS_PER_EXPLODE: int = 16
const MAX_SCHEDULED_ECHOES: int = 32
const MAX_HAZARD_ZONES: int = 128
const MAX_LANDMINES: int = 40

@export var projectile_pool_path: NodePath = NodePath("ProjectilePool")
@export var vfx_pool_path: NodePath = NodePath("../VfxPool")
@export var sfx_pool_path: NodePath = NodePath("../SfxPool")
@export var enemy_pool_path: NodePath = NodePath("../EnemyPool")

var projectile_pool: ProjectilePool = null
var vfx_pool: VfxPool = null
var sfx_pool: SfxPool = null
var enemy_pool: EnemyPool = null
var total_shots_fired: int = 0
var total_hits: int = 0
var total_explosions: int = 0

var _evaluator: TrinketSequenceEvaluator = TrinketSequenceEvaluator.new()
var _root_spec: ProjectileSpec = ProjectileSpec.new()
var _owner_loadouts: Dictionary = {} # int -> TrinketLoadout

var _next_attack_id: int = 1
var _attack_budget_ids: PackedInt32Array = PackedInt32Array()
var _attack_budget_remaining: PackedInt32Array = PackedInt32Array()

# Pre-allocated scratch buffers for evaluating post-Explode blast modifiers (zero runtime allocations).
var _b_dir: PackedVector3Array = PackedVector3Array()
var _b_speed: PackedFloat32Array = PackedFloat32Array()
var _b_start_rad: PackedFloat32Array = PackedFloat32Array()
var _b_end_rad: PackedFloat32Array = PackedFloat32Array()
var _b_dur: PackedFloat32Array = PackedFloat32Array()
var _b_zz_amp: PackedFloat32Array = PackedFloat32Array()
var _b_zz_freq: PackedFloat32Array = PackedFloat32Array()
var _b_zz_phase: PackedFloat32Array = PackedFloat32Array()

# Pre-allocated sphere query for explosion knockback & AoE hit detection (Player Layer 2 + Enemy Layer 3).
var _blast_sphere: SphereShape3D = null
var _blast_query: PhysicsShapeQueryParameters3D = null
var _fallback_explode_sfx: AudioStream = null
var last_resolved_blast_damage: float = 0.0

# Pre-allocated Echo Cast (ARAM-style) ring buffer (zero runtime allocations!)
var _echo_active: PackedByteArray = PackedByteArray()
var _echo_timer: PackedFloat32Array = PackedFloat32Array()
var _echo_owner: PackedInt32Array = PackedInt32Array()
var _echo_skill: PackedInt32Array = PackedInt32Array()
var _echo_is_nade: PackedByteArray = PackedByteArray()
var _echo_origin: PackedVector3Array = PackedVector3Array()
var _echo_dir: PackedVector3Array = PackedVector3Array()
var _echo_weapon: Array[WeaponData] = []

# Pre-allocated Ground Hazard Zones (1=Poison Cloud, 2=Molotov Fire, 3=Blackhole Singularity — zero allocations!)
var _hz_type: PackedByteArray = PackedByteArray() # 0=inactive, 1=Poison, 2=Fire, 3=Blackhole
var _hz_pos: PackedVector3Array = PackedVector3Array()
var _hz_rad: PackedFloat32Array = PackedFloat32Array()
var _hz_timer: PackedFloat32Array = PackedFloat32Array()
var _hz_tick: PackedFloat32Array = PackedFloat32Array()
var _hz_dps: PackedFloat32Array = PackedFloat32Array()
var _hz_slow: PackedFloat32Array = PackedFloat32Array()
var _hz_flags: PackedByteArray = PackedByteArray()
var _hz_spread: PackedFloat32Array = PackedFloat32Array()

# Pre-allocated Sprint Mini-Landmines (Shift + Explode — zero runtime allocations!)
var _lm_active: PackedByteArray = PackedByteArray()
var _lm_pos: PackedVector3Array = PackedVector3Array()
var _lm_rad: PackedFloat32Array = PackedFloat32Array()
var _lm_dmg: PackedFloat32Array = PackedFloat32Array()
var _lm_timer: PackedFloat32Array = PackedFloat32Array()
var _lm_arm_timer: PackedFloat32Array = PackedFloat32Array()
var _lm_owner: PackedInt32Array = PackedInt32Array()
var _lm_multimesh_inst: MultiMeshInstance3D = null
var _lm_multimesh: MultiMesh = null


func _ready() -> void:
	_attack_budget_ids.resize(ATTACK_BUDGET_RING_SIZE)
	_attack_budget_remaining.resize(ATTACK_BUDGET_RING_SIZE)

	_b_dir.resize(MAX_BLASTS_PER_EXPLODE)
	_b_speed.resize(MAX_BLASTS_PER_EXPLODE)
	_b_start_rad.resize(MAX_BLASTS_PER_EXPLODE)
	_b_end_rad.resize(MAX_BLASTS_PER_EXPLODE)
	_b_dur.resize(MAX_BLASTS_PER_EXPLODE)
	_b_zz_amp.resize(MAX_BLASTS_PER_EXPLODE)
	_b_zz_freq.resize(MAX_BLASTS_PER_EXPLODE)
	_b_zz_phase.resize(MAX_BLASTS_PER_EXPLODE)

	_echo_active.resize(MAX_SCHEDULED_ECHOES)
	_echo_timer.resize(MAX_SCHEDULED_ECHOES)
	_echo_owner.resize(MAX_SCHEDULED_ECHOES)
	_echo_skill.resize(MAX_SCHEDULED_ECHOES)
	_echo_is_nade.resize(MAX_SCHEDULED_ECHOES)
	_echo_origin.resize(MAX_SCHEDULED_ECHOES)
	_echo_dir.resize(MAX_SCHEDULED_ECHOES)
	_echo_weapon.resize(MAX_SCHEDULED_ECHOES)

	_hz_type.resize(MAX_HAZARD_ZONES)
	_hz_pos.resize(MAX_HAZARD_ZONES)
	_hz_rad.resize(MAX_HAZARD_ZONES)
	_hz_timer.resize(MAX_HAZARD_ZONES)
	_hz_tick.resize(MAX_HAZARD_ZONES)
	_hz_dps.resize(MAX_HAZARD_ZONES)
	_hz_slow.resize(MAX_HAZARD_ZONES)
	_hz_flags.resize(MAX_HAZARD_ZONES)
	_hz_spread.resize(MAX_HAZARD_ZONES)

	_lm_active.resize(MAX_LANDMINES)
	_lm_pos.resize(MAX_LANDMINES)
	_lm_rad.resize(MAX_LANDMINES)
	_lm_dmg.resize(MAX_LANDMINES)
	_lm_timer.resize(MAX_LANDMINES)
	_lm_arm_timer.resize(MAX_LANDMINES)
	_lm_owner.resize(MAX_LANDMINES)
	_setup_landmine_multimesh()

	projectile_pool = get_node_or_null(projectile_pool_path) as ProjectilePool
	if projectile_pool != null:
		projectile_pool.projectile_hit.connect(_on_projectile_hit)
		projectile_pool.pooled_enemy_hit.connect(_on_pooled_enemy_hit)
		projectile_pool.projectile_exploded.connect(_on_projectile_exploded)

	if not vfx_pool_path.is_empty():
		vfx_pool = get_node_or_null(vfx_pool_path) as VfxPool
		if vfx_pool != null:
			vfx_pool.blast_pulse.connect(_on_blast_pulse)
	if not sfx_pool_path.is_empty():
		sfx_pool = get_node_or_null(sfx_pool_path) as SfxPool
	if not enemy_pool_path.is_empty():
		enemy_pool = get_node_or_null(enemy_pool_path) as EnemyPool
		if projectile_pool != null and enemy_pool != null:
			projectile_pool.set_enemy_pool(enemy_pool)
		if enemy_pool != null:
			enemy_pool.enemy_dot_tick.connect(_on_enemy_dot_tick)
			enemy_pool.enemy_status_death_explode.connect(_on_enemy_status_death_explode)

	_blast_sphere = SphereShape3D.new()
	_blast_sphere.radius = 3.0
	_blast_query = PhysicsShapeQueryParameters3D.new()
	_blast_query.shape = _blast_sphere
	_blast_query.collision_mask = 6 # Player (2) + Enemy (4)
	_blast_query.collide_with_areas = false
	_blast_query.collide_with_bodies = true
	_fallback_explode_sfx = PlaceholderSfx.create_explode_sfx()


func _process(delta: float) -> void:
	for i: int in range(MAX_SCHEDULED_ECHOES):
		if _echo_active[i] == 0:
			continue
		_echo_timer[i] -= delta
		if _echo_timer[i] <= 0.0:
			_echo_active[i] = 0
			var w: WeaponData = _echo_weapon[i]
			if w == null:
				continue
			if _echo_is_nade[i] == 1:
				request_fire_grenade(_echo_owner[i], _echo_origin[i], _echo_dir[i], w, _echo_skill[i], true)
			else:
				request_fire_projectile(_echo_owner[i], _echo_origin[i], _echo_dir[i], w, _echo_skill[i], true)

	_step_hazard_zones(delta)
	_step_landmines(delta)


func _setup_landmine_multimesh() -> void:
	_lm_multimesh = MultiMesh.new()
	_lm_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_lm_multimesh.use_colors = true
	_lm_multimesh.instance_count = MAX_LANDMINES
	_lm_multimesh.visible_instance_count = 0

	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.34
	cyl.bottom_radius = 0.42
	cyl.height = 0.16
	cyl.radial_segments = 10
	_lm_multimesh.mesh = cyl

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.32, 0.08, 1.0)
	mat.emission_energy_multiplier = 1.6
	mat.roughness = 0.4

	_lm_multimesh_inst = MultiMeshInstance3D.new()
	_lm_multimesh_inst.name = "LandmineMultiMesh"
	_lm_multimesh_inst.multimesh = _lm_multimesh
	_lm_multimesh_inst.material_override = mat
	add_child(_lm_multimesh_inst)


func spawn_landmine(owner_id: int, world_pos: Vector3, blast_radius: float, damage: float, lifetime: float = 8.0) -> bool:
	for i: int in range(MAX_LANDMINES):
		if _lm_active[i] == 0:
			_lm_active[i] = 1
			_lm_pos[i] = Vector3(world_pos.x, world_pos.y + 0.08, world_pos.z)
			_lm_rad[i] = blast_radius
			_lm_dmg[i] = damage
			_lm_timer[i] = lifetime
			_lm_arm_timer[i] = 0.25
			_lm_owner[i] = owner_id
			return true
	return false


func get_active_landmine_count() -> int:
	var c: int = 0
	for i: int in range(MAX_LANDMINES):
		if _lm_active[i] == 1:
			c += 1
	return c


func _step_landmines(delta: float) -> void:
	if _lm_multimesh == null:
		return
	var vis: int = 0
	var t_now: float = Time.get_ticks_msec() * 0.012

	for i: int in range(MAX_LANDMINES):
		if _lm_active[i] == 0:
			continue
		_lm_timer[i] -= delta
		if _lm_arm_timer[i] > 0.0:
			_lm_arm_timer[i] -= delta

		var pos: Vector3 = _lm_pos[i]
		var trigger_detonate: bool = _lm_timer[i] <= 0.0

		# Proximity trigger against pooled enemies once armed!
		if not trigger_detonate and _lm_arm_timer[i] <= 0.0 and enemy_pool != null and enemy_pool.active_count > 0:
			var trig_r: float = maxf(1.2, _lm_rad[i] * 0.55)
			if enemy_pool.find_hit_enemy(pos, pos + Vector3(0.0, 0.4, 0.0), trig_r) >= 0:
				trigger_detonate = true

		if trigger_detonate:
			_lm_active[i] = 0
			var rad: float = _lm_rad[i]
			var dmg: float = _lm_dmg[i]
			var owner_id: int = _lm_owner[i]
			if vfx_pool != null:
				vfx_pool.spawn_dynamic_explosion(pos, Vector3.ZERO, rad * 0.55, rad * 1.1, Color(1.0, 0.45, 0.12, 0.92), 0.28, 0.0, 0.0)
			if sfx_pool != null and _fallback_explode_sfx != null:
				sfx_pool.play_at(_fallback_explode_sfx, pos, -6.0, 1.22, 0.12)
			_apply_blast_impulse_and_damage(owner_id, pos, rad, dmg, 9.5, 0.5, false)
			continue

		var pulse: float = 0.85 + 0.2 * sin(t_now + float(i) * 1.3)
		var scl: float = clampf(_lm_rad[i] / 2.2, 0.75, 2.2) * pulse
		_lm_multimesh.set_instance_transform(vis, Transform3D(Basis.IDENTITY.scaled(Vector3(scl, 1.0, scl)), pos))
		var armed: bool = _lm_arm_timer[i] <= 0.0
		_lm_multimesh.set_instance_color(vis, Color(1.0, 0.25, 0.08, 1.0) if armed else Color(0.95, 0.78, 0.25, 1.0))
		vis += 1

	_lm_multimesh.visible_instance_count = vis


func spawn_hazard_zone(
	hz_type: int,
	world_pos: Vector3,
	radius: float,
	duration: float,
	dps: float,
	slow_pct: float = 0.16,
	flags: int = 0,
	spread_rad: float = 3.2
) -> void:
	for i: int in range(MAX_HAZARD_ZONES):
		if _hz_type[i] == 0:
			_hz_type[i] = hz_type
			_hz_pos[i] = world_pos
			_hz_rad[i] = radius
			_hz_timer[i] = duration
			_hz_tick[i] = 0.05
			_hz_dps[i] = dps
			_hz_slow[i] = slow_pct
			_hz_flags[i] = flags
			_hz_spread[i] = spread_rad
			return


func _step_hazard_zones(delta: float) -> void:
	for i: int in range(MAX_HAZARD_ZONES):
		var t_type: int = _hz_type[i]
		if t_type == 0:
			continue
		_hz_timer[i] -= delta
		if _hz_timer[i] <= 0.0:
			if t_type == 3 and enemy_pool != null:
				# Evolved Blackhole collapses and FLINGS everyone randomly!
				enemy_pool.apply_blackhole_fling(_hz_pos[i], _hz_rad[i] * 1.15, 22.0)
				if vfx_pool != null:
					vfx_pool.spawn_dynamic_explosion(_hz_pos[i], Vector3.ZERO, _hz_rad[i] * 0.5, _hz_rad[i] * 1.4, Color(0.85, 0.35, 1.0, 0.9), 0.32, 0.0, 0.0)
			_hz_type[i] = 0
			continue

		_hz_tick[i] -= delta
		if _hz_tick[i] <= 0.0:
			_hz_tick[i] = 0.32
			var pos: Vector3 = _hz_pos[i]
			var rad: float = _hz_rad[i]
			if t_type == 1: # Poison Cloud
				if vfx_pool != null:
					vfx_pool.spawn_dynamic_explosion(pos + Vector3(0.0, 0.25, 0.0), Vector3.ZERO, rad * 0.45, rad * 0.9, Color(0.24, 0.92, 0.22, 0.52), 0.38, 0.0, 0.0)
				if enemy_pool != null:
					enemy_pool.apply_aoe_status(pos, rad, 0.0, 0.0, 0, _hz_dps[i], 3.5, _hz_slow[i], _hz_flags[i], _hz_spread[i])
			elif t_type == 2: # Molotov Fire Zone
				if vfx_pool != null:
					vfx_pool.spawn_dynamic_explosion(pos + Vector3(0.0, 0.25, 0.0), Vector3.ZERO, rad * 0.45, rad * 0.85, Color(1.0, 0.42, 0.1, 0.65), 0.36, 0.0, 0.0)
				if enemy_pool != null:
					enemy_pool.apply_aoe_status(pos, rad, _hz_dps[i], 3.0, _hz_flags[i], 0.0, 0.0, 0.0, 0, _hz_spread[i])
			elif t_type == 3: # Blackhole Singularity!
				if vfx_pool != null:
					vfx_pool.spawn_dynamic_explosion(pos + Vector3(0.0, 0.6, 0.0), Vector3.ZERO, rad * 0.7, 0.3, Color(0.38, 0.1, 0.72, 0.82), 0.34, 0.0, 0.0)
				if enemy_pool != null:
					enemy_pool.apply_vortex_pull(pos, rad, 16.0, 0.35, 1.0, true, _hz_dps[i] * 0.32)


func _on_enemy_status_death_explode(death_pos: Vector3, spread_poison: bool, spread_ignite: bool, radius: float) -> void:
	if spread_poison:
		spawn_hazard_zone(1, death_pos, radius, 2.8, 6.0, 0.2, 0, radius)
	if spread_ignite:
		spawn_hazard_zone(2, death_pos, radius, 2.8, 10.0, 0.0, 0, radius)
		_apply_blast_impulse_and_damage(1, death_pos, radius, 16.0, 9.0, 0.45, false)


func _schedule_echoes_if_present(
	owner_id: int,
	origin: Vector3,
	dir: Vector3,
	weapon_data: WeaponData,
	skill_index: int,
	is_nade: bool
) -> void:
	var loadout: TrinketLoadout = _owner_loadouts.get(owner_id, null) as TrinketLoadout
	if loadout == null:
		return
	var augs: Array[TrinketEffect] = loadout.get_skill_augments(skill_index)
	var lvs: Array[int] = loadout.get_skill_levels(skill_index)
	for i: int in range(augs.size()):
		if augs[i] is TrinketEcho:
			var echo_tr: TrinketEcho = augs[i] as TrinketEcho
			var lv: int = lvs[i] if i < lvs.size() else 1
			var count: int = echo_tr.get_echo_count(lv)
			for c: int in range(count):
				_enqueue_echo(owner_id, origin, dir, weapon_data, skill_index, is_nade, echo_tr.echo_delay_seconds * float(c + 1))


func _enqueue_echo(owner_id: int, origin: Vector3, dir: Vector3, weapon_data: WeaponData, skill_index: int, is_nade: bool, delay: float) -> void:
	for i: int in range(MAX_SCHEDULED_ECHOES):
		if _echo_active[i] == 0:
			_echo_active[i] = 1
			_echo_timer[i] = delay
			_echo_owner[i] = owner_id
			_echo_skill[i] = skill_index
			_echo_is_nade[i] = 1 if is_nade else 0
			_echo_origin[i] = origin
			_echo_dir[i] = dir
			_echo_weapon[i] = weapon_data
			return


func _on_enemy_dot_tick(world_pos: Vector3, damage: float) -> void:
	if enemy_pool != null:
		hit_resolved.emit(1, enemy_pool, world_pos, damage)


func reset_for_new_run() -> void:
	for i: int in range(MAX_HAZARD_ZONES):
		_hz_type[i] = 0
		_hz_timer[i] = 0.0
		_hz_tick[i] = 0.0
	for i: int in range(MAX_SCHEDULED_ECHOES):
		_echo_active[i] = 0
		_echo_timer[i] = 0.0
		_echo_weapon[i] = null
	for i: int in range(MAX_LANDMINES):
		_lm_active[i] = 0
		_lm_timer[i] = 0.0
	if _lm_multimesh != null:
		_lm_multimesh.visible_instance_count = 0
	if projectile_pool != null:
		projectile_pool.active_count = 0
		if projectile_pool._multimesh != null:
			projectile_pool._multimesh.visible_instance_count = 0
	total_shots_fired = 0
	total_hits = 0
	total_explosions = 0
	last_resolved_blast_damage = 0.0


func get_active_hazard_zone_count() -> int:
	var count: int = 0
	for i: int in range(MAX_HAZARD_ZONES):
		if _hz_type[i] != 0:
			count += 1
	return count


func get_active_echo_count() -> int:
	var count: int = 0
	for i: int in range(MAX_SCHEDULED_ECHOES):
		if _echo_active[i] != 0:
			count += 1
	return count


func register_player_loadout(owner_id: int, loadout: TrinketLoadout) -> void:
	_owner_loadouts[owner_id] = loadout


func request_fire_projectile(
	owner_id: int,
	muzzle_position: Vector3,
	aim_direction: Vector3,
	weapon_data: WeaponData,
	skill_index: int = 0,
	is_echo: bool = false
) -> bool:
	if projectile_pool == null or weapon_data == null:
		return false

	var dir: Vector3 = aim_direction.normalized()
	if weapon_data.spread_degrees > 0.0:
		var spread_rad: float = deg_to_rad(weapon_data.spread_degrees)
		var yaw_jitter: float = randf_range(-spread_rad, spread_rad)
		var pitch_jitter: float = randf_range(-spread_rad, spread_rad)
		dir = dir.rotated(Vector3.UP, yaw_jitter)
		var right_axis: Vector3 = dir.cross(Vector3.UP)
		if right_axis.length_squared() > 0.0001:
			dir = dir.rotated(right_axis.normalized(), pitch_jitter)
		dir = dir.normalized()

	var attack_id: int = _next_attack_id
	_next_attack_id += 1
	var ring_slot: int = attack_id % ATTACK_BUDGET_RING_SIZE
	_attack_budget_ids[ring_slot] = attack_id
	_attack_budget_remaining[ring_slot] = weapon_data.max_projectiles_per_attack

	_root_spec.reset_from_weapon(muzzle_position, dir, weapon_data)

	var loadout: TrinketLoadout = _owner_loadouts.get(owner_id, null) as TrinketLoadout
	var trinkets: Array[TrinketEffect] = loadout.get_skill_augments(skill_index) if loadout != null else []
	var levels: Array[int] = loadout.get_skill_levels(skill_index) if loadout != null else []

	var specs: Array[ProjectileSpec] = _evaluator.evaluate(
		_root_spec,
		trinkets,
		levels,
		0,
		weapon_data.max_projectiles_per_attack
	)

	var any_spawned: bool = false
	for i: int in range(specs.size()):
		if _attack_budget_remaining[ring_slot] <= 0:
			break
		if projectile_pool.spawn_from_spec(owner_id, attack_id, specs[i], skill_index):
			_attack_budget_remaining[ring_slot] -= 1
			total_shots_fired += 1
			any_spawned = true

	if any_spawned and not is_echo and skill_index != TrinketLoadout.SkillIndex.R:
		_schedule_echoes_if_present(owner_id, muzzle_position, dir, weapon_data, skill_index, false)
	return any_spawned


## Pistolero M2: Lobbed high-arc grenade that always explodes and uses M2's Augment column!
func request_fire_grenade(
	owner_id: int,
	origin: Vector3,
	aim_direction: Vector3,
	weapon_data: WeaponData,
	skill_index: int = 1,
	is_echo: bool = false
) -> bool:
	if projectile_pool == null or weapon_data == null:
		return false

	var lob_dir: Vector3 = aim_direction.normalized()
	lob_dir.y = clampf(lob_dir.y + 0.32, 0.08, 0.85)
	lob_dir = lob_dir.normalized()

	var attack_id: int = _next_attack_id
	_next_attack_id += 1
	var ring_slot: int = attack_id % ATTACK_BUDGET_RING_SIZE
	_attack_budget_ids[ring_slot] = attack_id
	_attack_budget_remaining[ring_slot] = weapon_data.max_projectiles_per_attack

	_root_spec.reset_from_weapon(origin, lob_dir, weapon_data)
	_root_spec.speed = 20.0
	_root_spec.gravity_scale = 2.0
	_root_spec.scale = Vector3(0.46, 0.46, 0.46)
	_root_spec.radius = 0.24
	_root_spec.damage = 28.0
	_root_spec.lifetime = 1.65
	_root_spec.explode_on_end = true
	_root_spec.explode_radius = 4.2
	_root_spec.explode_damage = 32.0
	_root_spec.explode_knockback = 16.0
	_root_spec.explode_knockback_up = 0.65
	_root_spec.explode_color = Color(1.0, 0.42, 0.12, 0.95)
	_root_spec.explode_duration = 0.38

	var loadout: TrinketLoadout = _owner_loadouts.get(owner_id, null) as TrinketLoadout
	var trinkets: Array[TrinketEffect] = loadout.get_skill_augments(skill_index) if loadout != null else []
	var levels: Array[int] = loadout.get_skill_levels(skill_index) if loadout != null else []

	var specs: Array[ProjectileSpec] = _evaluator.evaluate(
		_root_spec,
		trinkets,
		levels,
		0,
		weapon_data.max_projectiles_per_attack
	)

	var any_spawned: bool = false
	for i: int in range(specs.size()):
		if _attack_budget_remaining[ring_slot] <= 0:
			break
		if projectile_pool.spawn_from_spec(owner_id, attack_id, specs[i], skill_index):
			_attack_budget_remaining[ring_slot] -= 1
			total_shots_fired += 1
			any_spawned = true
	if any_spawned and not is_echo:
		_schedule_echoes_if_present(owner_id, origin, aim_direction, weapon_data, skill_index, true)
	return any_spawned


## Blademaster M1 / R: Zero-allocation melee arc cleave using the skill's Augment column!
func request_melee_slash(
	owner_id: int,
	origin: Vector3,
	forward_dir: Vector3,
	base_range: float,
	arc_degrees: float,
	base_damage: float,
	skill_index: int = 0
) -> int:
	var loadout: TrinketLoadout = _owner_loadouts.get(owner_id, null) as TrinketLoadout
	var trinkets: Array[TrinketEffect] = loadout.get_skill_augments(skill_index) if loadout != null else []
	var levels: Array[int] = loadout.get_skill_levels(skill_index) if loadout != null else []

	var slash_count: int = 1
	var reach: float = base_range
	var dmg: float = base_damage
	var explode_on_hit: bool = false
	var explode_rad: float = 3.0
	var has_zigzag: bool = false

	for i: int in range(trinkets.size()):
		var tr: TrinketEffect = trinkets[i]
		if tr == null:
			continue
		var lv: int = levels[i] if i < levels.size() else 1
		if tr is TrinketTwin:
			slash_count = maxi(slash_count, (tr as TrinketTwin).get_effective_split_count(lv))
		elif tr is TrinketEnlarge:
			var m: float = (tr as TrinketEnlarge).get_effective_multiplier(lv)
			reach *= m
			dmg *= 1.15
		elif tr is TrinketExplode:
			explode_on_hit = true
			explode_rad = (tr as TrinketExplode).blast_radius + 0.35 * float(maxi(0, lv - 1))
		elif tr is TrinketZigzag:
			has_zigzag = true

	var fwd: Vector3 = Vector3(forward_dir.x, 0.0, forward_dir.z)
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD

	# Render crisp pooled slash arc VFX
	if vfx_pool != null:
		var arc_puffs: int = 7 if arc_degrees < 300.0 else 12
		var half_rad: float = deg_to_rad(arc_degrees * 0.5)
		for s: int in range(mini(slash_count, 3)):
			for p: int in range(arc_puffs):
				var t: float = float(p) / float(maxi(1, arc_puffs - 1))
				var ang: float = lerpf(-half_rad, half_rad, t)
				var p_dir: Vector3 = fwd.rotated(Vector3.UP, ang)
				var vfx_pos: Vector3 = origin + p_dir * (reach * (0.72 + 0.14 * float(s))) + Vector3(0.0, 0.9, 0.0)
				vfx_pool.spawn_muzzle_flash(vfx_pos, p_dir, Color(1.0, 0.38, 0.52, 0.92), 0.34 * (reach / maxf(base_range, 0.1)))

	var hits_total: int = 0
	var min_dot: float = -1.0 if arc_degrees >= 350.0 else cos(deg_to_rad(arc_degrees * 0.5))

	if enemy_pool != null:
		for s: int in range(slash_count):
			var idx: int = enemy_pool.active_count - 1
			while idx >= 0:
				var e_pos: Vector3 = enemy_pool._positions[idx]
				var delta_flat: Vector3 = Vector3(e_pos.x - origin.x, 0.0, e_pos.z - origin.z)
				var d: float = delta_flat.length()
				if d <= reach + enemy_pool._radii[idx] and absf(e_pos.y - origin.y) < 2.6:
					var dot_ok: bool = min_dot <= -0.99 or d < 0.8 or fwd.dot(delta_flat / maxf(d, 0.01)) >= min_dot
					if dot_ok:
						var push: Vector3 = (delta_flat.normalized() if d > 0.05 else fwd) * 6.5 + Vector3(0.0, 2.5, 0.0)
						var hit_world: Vector3 = enemy_pool.damage_enemy(idx, dmg, push)
						hit_resolved.emit(owner_id, enemy_pool, hit_world, dmg)
						hits_total += 1
						if explode_on_hit and s == 0:
							if vfx_pool != null:
								vfx_pool.spawn_dynamic_explosion(hit_world, fwd * (10.0 if has_zigzag else 0.0), explode_rad, explode_rad * 1.25, Color(1.0, 0.45, 0.16, 0.9), 0.35, 12.0 if has_zigzag else 0.0, 14.0 if has_zigzag else 0.0)
							_apply_blast_impulse_and_damage(owner_id, hit_world, explode_rad, dmg * 0.9, 11.0, 0.5)
				idx -= 1

	return hits_total


## Triggers a carpet-bomb explosion along the player's Dash path when Explode is slotted under Shift!
func trigger_dash_carpet_bomb(owner_id: int, blast_pos: Vector3, radius: float, damage: float) -> void:
	if vfx_pool != null:
		vfx_pool.spawn_dynamic_explosion(
			blast_pos,
			Vector3.ZERO,
			radius,
			radius * 1.15,
			Color(1.0, 0.48, 0.14, 0.92),
			0.3,
			0.0,
			0.0
		)
	if sfx_pool != null and _fallback_explode_sfx != null:
		sfx_pool.play_at(_fallback_explode_sfx, blast_pos, -5.0, 1.08, 0.12)
	_apply_blast_impulse_and_damage(owner_id, blast_pos, radius, damage, 10.0, 0.45, false)


## Shift Skill: Legacy hook kept clean (Dash augments are now driven directly by PlayerController during the dash!).
func trigger_dash_augments(_owner_id: int, _origin: Vector3, _dash_dir: Vector3, _skill_index: int = 2) -> void:
	pass


func _on_projectile_hit(owner_id: int, collider: Object, hit_position: Vector3, damage: float, skill_index: int) -> void:
	total_hits += 1
	if owner_id < 0 and collider is PlayerController:
		(collider as PlayerController).take_damage(damage, Vector3.ZERO, "Spitter Bolt")
		return
	# Vortex triggers even when hitting a wall or floor!
	if owner_id > 0:
		_trigger_vortex_for_skill(owner_id, skill_index, hit_position)
	hit_resolved.emit(owner_id, collider, hit_position, damage)


func _on_pooled_enemy_hit(owner_id: int, enemy_index: int, hit_position: Vector3, damage: float, travel_dir: Vector3, skill_index: int) -> void:
	total_hits += 1
	if enemy_pool != null:
		_trigger_vortex_for_skill(owner_id, skill_index, hit_position)
		_apply_skill_status_on_hit(owner_id, skill_index, enemy_index, hit_position, false)
		var actual_pos: Vector3 = enemy_pool.damage_enemy(enemy_index, damage, travel_dir * 3.5)
		hit_resolved.emit(owner_id, enemy_pool, actual_pos if actual_pos != Vector3.ZERO else hit_position, damage)


func _compute_status_flags(augs: Array[TrinketEffect], lvs: Array[int], target_is_poison: bool) -> Dictionary:
	var found_idx: int = -1
	var found_lv: int = 1
	for i: int in range(augs.size()):
		if target_is_poison and augs[i] is TrinketPoison:
			found_idx = i
			found_lv = lvs[i] if i < lvs.size() else 1
			break
		elif not target_is_poison and augs[i] is TrinketIgnite:
			found_idx = i
			found_lv = lvs[i] if i < lvs.size() else 1
			break
	if found_idx < 0:
		return {"present": false}

	var flags: int = 0
	var spread_rad: float = 3.2
	var seen_explode_after: bool = false
	var tr_base: TrinketEffect = augs[found_idx]
	if tr_base.is_evolved(found_lv):
		flags |= 8 # Toxin / Magma!

	for j: int in range(found_idx + 1, augs.size()):
		var nxt: TrinketEffect = augs[j]
		if nxt == null:
			continue
		var n_lv: int = lvs[j] if j < lvs.size() else 1
		if nxt is TrinketTwin:
			flags |= 1 # Deals DoT damage twice!
		elif nxt is TrinketZigzag:
			flags |= 2 # DoT can CRIT!
		elif nxt is TrinketExplode:
			flags |= 4 # Explode on death spreading status!
			seen_explode_after = true
		elif nxt is TrinketEnlarge and seen_explode_after:
			# Poison/Ignite -> Explode -> Enlarge enlarges the spread smoke/flame radius!
			spread_rad *= (nxt as TrinketEnlarge).get_effective_multiplier(n_lv)

	return {"present": true, "index": found_idx, "level": found_lv, "flags": flags, "spread_rad": spread_rad, "trinket": tr_base}


func _trigger_vortex_for_skill(owner_id: int, skill_index: int, epicenter: Vector3) -> bool:
	if enemy_pool == null:
		return false
	var loadout: TrinketLoadout = _owner_loadouts.get(owner_id, null) as TrinketLoadout
	if loadout == null:
		return false
	var augs: Array[TrinketEffect] = loadout.get_skill_augments(skill_index)
	var lvs: Array[int] = loadout.get_skill_levels(skill_index)

	var v_idx: int = -1
	var v_lv: int = 1
	var vtx: TrinketVortex = null
	for i: int in range(augs.size()):
		if augs[i] is TrinketVortex:
			v_idx = i
			v_lv = lvs[i] if i < lvs.size() else 1
			vtx = augs[i] as TrinketVortex
			break
	if vtx == null:
		return false

	var rad: float = vtx.get_effective_radius(v_lv)
	var strength: float = vtx.get_effective_strength(v_lv)
	var dmg: float = vtx.get_effective_damage(v_lv)
	var stun_dur: float = vtx.get_effective_stun_duration(v_lv)
	var stun_ch: float = vtx.get_effective_stun_chance(v_lv)
	var pull_count: int = 1
	var jiggle: bool = false
	var easier_poison: bool = false
	var easier_ignite: bool = false

	# Gravity Bomb on M2 always stuns!
	if skill_index == TrinketLoadout.SkillIndex.M2:
		stun_ch = 1.0
		stun_dur = maxf(stun_dur, 0.85)

	for j: int in range(v_idx + 1, augs.size()):
		var nxt: TrinketEffect = augs[j]
		if nxt == null:
			continue
		var n_lv: int = lvs[j] if j < lvs.size() else 1
		if nxt is TrinketTwin:
			pull_count = 2
		elif nxt is TrinketZigzag:
			jiggle = true
			stun_ch = 1.0
			stun_dur = maxf(stun_dur, 0.75)
		elif nxt is TrinketEnlarge:
			rad *= (nxt as TrinketEnlarge).get_effective_multiplier(n_lv)
		elif nxt is TrinketPoison:
			easier_poison = true
		elif nxt is TrinketIgnite:
			easier_ignite = true

	if vtx.is_evolved(v_lv):
		# Evolved Blackhole: lingering gravity well that melts & flings!
		spawn_hazard_zone(3, epicenter, rad, vtx.blackhole_duration, dmg * 2.5, 0.0, 0, rad)
	else:
		for _p: int in range(pull_count):
			enemy_pool.apply_vortex_pull(epicenter, rad, strength, stun_dur, stun_ch, jiggle, dmg)
			if vfx_pool != null:
				vfx_pool.spawn_dynamic_explosion(epicenter, Vector3.ZERO, rad * 0.65, 0.22, Color(0.62, 0.25, 1.0, 0.72), 0.26, 0.0, 0.0)

	# Vortex -> Poison / Vortex -> Ignite makes sucked enemies much easier to afflict!
	if easier_poison or easier_ignite:
		var p_info: Dictionary = _compute_status_flags(augs, lvs, true)
		var b_info: Dictionary = _compute_status_flags(augs, lvs, false)
		var p_dps: float = (p_info["trinket"] as TrinketPoison).get_effective_dps(int(p_info["level"])) if (easier_poison and p_info["present"]) else 0.0
		var b_dps: float = (b_info["trinket"] as TrinketIgnite).get_effective_dps(int(b_info["level"])) if (easier_ignite and b_info["present"]) else 0.0
		enemy_pool.apply_aoe_status(epicenter, rad, b_dps, 3.5, int(b_info.get("flags", 0)), p_dps, 4.5, 0.22, int(p_info.get("flags", 0)), rad)

	return true


func _apply_skill_status_on_hit(owner_id: int, skill_index: int, enemy_index: int, _hit_pos: Vector3, guaranteed: bool) -> void:
	if enemy_pool == null:
		return
	var loadout: TrinketLoadout = _owner_loadouts.get(owner_id, null) as TrinketLoadout
	if loadout == null:
		return
	var augs: Array[TrinketEffect] = loadout.get_skill_augments(skill_index)
	var lvs: Array[int] = loadout.get_skill_levels(skill_index)

	var p_info: Dictionary = _compute_status_flags(augs, lvs, true)
	if p_info["present"]:
		var psn: TrinketPoison = p_info["trinket"] as TrinketPoison
		var lv: int = int(p_info["level"])
		if guaranteed or randf() <= psn.get_effective_chance(lv):
			enemy_pool.apply_poison(enemy_index, psn.get_effective_dps(lv), psn.get_effective_duration(lv), psn.get_effective_slow(lv), psn.max_stacks, int(p_info["flags"]), float(p_info["spread_rad"]))

	var b_info: Dictionary = _compute_status_flags(augs, lvs, false)
	if b_info["present"]:
		var ign: TrinketIgnite = b_info["trinket"] as TrinketIgnite
		var lv: int = int(b_info["level"])
		if guaranteed or randf() <= ign.get_effective_chance(lv):
			enemy_pool.apply_burn(enemy_index, ign.get_effective_dps(lv), ign.get_effective_duration(lv), int(b_info["flags"]), float(b_info["spread_rad"]))


func _on_projectile_exploded(
	owner_id: int,
	_attack_id: int,
	explode_position: Vector3,
	travel_dir: Vector3,
	_hit_normal: Vector3,
	_base_speed: float,
	_base_damage: float,
	_base_radius: float,
	_base_scale: Vector3,
	_gravity_scale: float,
	_drag: float,
	_bounces: int,
	_restitution: float,
	explode_radius: float,
	explode_damage: float,
	explode_color: Color,
	explode_duration: float,
	explode_knockback: float,
	explode_knockback_up: float,
	explode_drag_dmg_mult: float,
	explode_drag_min_dmg_ratio: float,
	_child_speed_mult: float,
	_child_lifetime: float,
	next_stage_index: int,
	_chain_depth: int,
	skill_index: int
) -> void:
	total_explosions += 1

	var loadout: TrinketLoadout = _owner_loadouts.get(owner_id, null) as TrinketLoadout
	var trinkets: Array[TrinketEffect] = loadout.get_skill_augments(skill_index) if loadout != null else []
	var levels: Array[int] = loadout.get_skill_levels(skill_index) if loadout != null else []

	var flat_dir: Vector3 = Vector3(travel_dir.x, 0.0, travel_dir.z)
	if flat_dir.length_squared() < 0.001:
		flat_dir = Vector3.FORWARD
	else:
		flat_dir = flat_dir.normalized()

	# Seed 1 root blast in the pre-allocated scratch buffers.
	var blast_count: int = 1
	_b_dir[0] = flat_dir
	_b_speed[0] = 0.0
	_b_start_rad[0] = explode_radius
	_b_end_rad[0] = explode_radius * 1.15
	_b_dur[0] = explode_duration
	_b_zz_amp[0] = 0.0
	_b_zz_freq[0] = 0.0
	_b_zz_phase[0] = 0.0

	# Apply all trinkets AFTER Explode directly to the explosion(s) themselves!
	if next_stage_index >= 0 and next_stage_index < trinkets.size():
		for s: int in range(next_stage_index, trinkets.size()):
			var tr: TrinketEffect = trinkets[s]
			if tr == null:
				continue
			var lv: int = levels[s] if s < levels.size() else 1

			if tr is TrinketTwin:
				var twin: TrinketTwin = tr as TrinketTwin
				var splits: int = twin.get_effective_split_count(lv)
				var angle_deg: float = twin.post_explode_spread_degrees * (1.0 + 0.2 * float(maxi(0, splits - 2)))
				var half_rad: float = deg_to_rad(angle_deg * 0.5)
				var current_count: int = blast_count
				for i: int in range(current_count):
					var base_d: Vector3 = _b_dir[i]
					_b_dir[i] = base_d.rotated(Vector3.UP, -half_rad).normalized()
					_b_speed[i] = maxf(_b_speed[i], 10.5)
					_b_dur[i] = maxf(_b_dur[i], 0.62)
					_b_zz_phase[i] = 0.0
					for k: int in range(1, splits):
						if blast_count >= MAX_BLASTS_PER_EXPLODE:
							break
						var t: float = float(k) / float(maxi(1, splits - 1))
						var rot: float = lerpf(-half_rad, half_rad, t)
						var idx: int = blast_count
						_b_dir[idx] = base_d.rotated(Vector3.UP, rot).normalized()
						_b_speed[idx] = _b_speed[i]
						_b_start_rad[idx] = _b_start_rad[i]
						_b_end_rad[idx] = _b_end_rad[i]
						_b_dur[idx] = _b_dur[i]
						_b_zz_amp[idx] = _b_zz_amp[i]
						_b_zz_freq[idx] = _b_zz_freq[i]
						_b_zz_phase[idx] = PI * float(k)
						blast_count += 1

			elif tr is TrinketEnlarge:
				var enl: TrinketEnlarge = tr as TrinketEnlarge
				var mult: float = enl.get_effective_multiplier(lv)
				for i: int in range(blast_count):
					_b_end_rad[i] *= mult
					_b_dur[i] = maxf(_b_dur[i], explode_duration * 2.2)

			elif tr is TrinketZigzag:
				var zz: TrinketZigzag = tr as TrinketZigzag
				var amp: float = zz.get_effective_amplitude(lv)
				var freq: float = zz.get_effective_frequency(lv)
				for i: int in range(blast_count):
					_b_zz_amp[i] += amp
					_b_zz_freq[i] = maxf(_b_zz_freq[i], freq)
					_b_speed[i] = maxf(_b_speed[i], 10.5)
					_b_dur[i] = maxf(_b_dur[i], 0.68)

			elif tr is TrinketExplode:
				for i: int in range(blast_count):
					_b_end_rad[i] *= 1.35
					_b_dur[i] += 0.2

	# Play explosion SFX via pooled 3D SfxPool (uses Explode trinket's custom AudioStream, or synth placeholder if empty).
	if sfx_pool != null:
		var exp_stream: AudioStream = _fallback_explode_sfx
		var exp_vol: float = -3.0
		var exp_var: float = 0.1
		if next_stage_index > 0 and (next_stage_index - 1) < trinkets.size():
			var src_trinket: TrinketEffect = trinkets[next_stage_index - 1]
			if src_trinket is TrinketExplode:
				var exp_tr: TrinketExplode = src_trinket as TrinketExplode
				if exp_tr.explode_sfx != null:
					exp_stream = exp_tr.explode_sfx
				exp_vol = exp_tr.explode_sfx_volume_db
				exp_var = exp_tr.explode_sfx_pitch_variance
		if exp_stream != null:
			sfx_pool.play_at(exp_stream, explode_position, exp_vol, 1.0, exp_var)

	# Spawn every resulting explosion into VfxPool (zero bullets spawned after Explode!)
	# and apply immediate knockback + balanced AoE damage (dragging blasts deal reduced, decaying damage).
	var split_damage_factor: float = 1.0 / maxf(1.0, sqrt(float(blast_count)))
	for i: int in range(blast_count):
		var vel: Vector3 = _b_dir[i] * _b_speed[i]
		var is_dragging: bool = _b_zz_amp[i] > 0.01 or vel.length_squared() > 0.1
		var start_dmg: float = explode_damage * split_damage_factor * (explode_drag_dmg_mult if is_dragging else 1.0)
		var end_dmg: float = explode_damage * split_damage_factor * explode_drag_min_dmg_ratio

		if vfx_pool != null:
			vfx_pool.spawn_dynamic_explosion(
				explode_position,
				vel,
				_b_start_rad[i],
				_b_end_rad[i],
				explode_color,
				_b_dur[i],
				_b_zz_amp[i],
				_b_zz_freq[i],
				_b_zz_phase[i],
				owner_id,
				start_dmg,
				end_dmg,
				explode_knockback,
				explode_knockback_up
			)

		# Apply initial blast knockback (affects players & enemies!) and AoE damage once per explosion.
		if i == 0:
			_apply_skill_status_aoe(owner_id, skill_index, explode_position, _b_end_rad[i])
			_apply_blast_impulse_and_damage(owner_id, explode_position, _b_start_rad[i], start_dmg, explode_knockback, explode_knockback_up)


func _apply_skill_status_aoe(owner_id: int, skill_index: int, blast_pos: Vector3, radius: float) -> void:
	if enemy_pool == null:
		return
	var loadout: TrinketLoadout = _owner_loadouts.get(owner_id, null) as TrinketLoadout
	if loadout == null:
		return
	var augs: Array[TrinketEffect] = loadout.get_skill_augments(skill_index)
	var lvs: Array[int] = loadout.get_skill_levels(skill_index)

	# M2 Nade + Poison = Poison Cloud | M2 Nade + Ignite = Molotov Fire | Explode -> Poison/Ignite = Ground Cloud/Fire!
	var p_info: Dictionary = _compute_status_flags(augs, lvs, true)
	if p_info["present"]:
		var psn: TrinketPoison = p_info["trinket"] as TrinketPoison
		var lv: int = int(p_info["level"])
		var cloud_rad: float = maxf(radius, float(p_info["spread_rad"]))
		spawn_hazard_zone(1, blast_pos, cloud_rad, 3.6, psn.get_effective_dps(lv), psn.get_effective_slow(lv), int(p_info["flags"]), cloud_rad)

	var b_info: Dictionary = _compute_status_flags(augs, lvs, false)
	if b_info["present"]:
		var ign: TrinketIgnite = b_info["trinket"] as TrinketIgnite
		var lv: int = int(b_info["level"])
		var fire_rad: float = maxf(radius, float(b_info["spread_rad"]))
		spawn_hazard_zone(2, blast_pos, fire_rad, 3.4, ign.get_effective_dps(lv), 0.0, int(b_info["flags"]), fire_rad)

	# Explode -> Vortex sucks knocked-up enemies right back in (and M2 + Vortex = Gravity Bomb)!
	_trigger_vortex_for_skill(owner_id, skill_index, blast_pos)


func _on_blast_pulse(
	owner_id: int,
	position: Vector3,
	radius: float,
	damage: float,
	knockback_force: float,
	knockback_up: float
) -> void:
	_apply_blast_impulse_and_damage(owner_id, position, radius, damage, knockback_force, knockback_up)


func _apply_blast_impulse_and_damage(
	owner_id: int,
	blast_pos: Vector3,
	radius: float,
	damage: float,
	knockback_force: float,
	knockback_up: float,
	affect_players: bool = true
) -> void:
	last_resolved_blast_damage = damage
	explosion_resolved.emit(owner_id, blast_pos, radius, damage)

	# Damage & knock back pooled enemies in EnemyPool!
	if enemy_pool != null:
		enemy_pool.apply_aoe_damage(
			blast_pos,
			radius,
			damage,
			knockback_force,
			knockback_up,
			func(e_pos: Vector3, e_dmg: float) -> void:
				hit_resolved.emit(owner_id, enemy_pool, e_pos, e_dmg)
		)

	if projectile_pool == null or _blast_query == null or _blast_sphere == null or radius <= 0.01:
		return

	var space_state: PhysicsDirectSpaceState3D = projectile_pool.get_world_3d().direct_space_state
	if space_state == null:
		return

	_blast_sphere.radius = radius
	_blast_query.transform = Transform3D(Basis.IDENTITY, blast_pos)
	var hits: Array[Dictionary] = space_state.intersect_shape(_blast_query, 32)
	for i: int in range(hits.size()):
		var collider: Object = hits[i]["collider"]
		if collider is Node3D:
			var body_node: Node3D = collider as Node3D
			var body_center: Vector3 = body_node.global_position + Vector3(0.0, 0.9, 0.0)
			var delta_vec: Vector3 = body_center - blast_pos
			var dist: float = delta_vec.length()
			var falloff: float = clampf(1.0 - (dist / maxf(radius, 0.01)), 0.25, 1.0)

			var push_dir: Vector3 = delta_vec.normalized() if dist > 0.05 else Vector3.UP
			push_dir.y = maxf(push_dir.y, knockback_up)
			push_dir = push_dir.normalized()

			if knockback_force > 0.01 and body_node.has_method("apply_knockback"):
				if affect_players or not (body_node is PlayerController):
					body_node.call("apply_knockback", push_dir * (knockback_force * falloff))

			# Apply AoE damage to non-player targets (Player takes knockback, not self-damage).
			if not (body_node is PlayerController):
				hit_resolved.emit(owner_id, collider, blast_pos, damage * falloff)
