class_name EnemyPool
extends Node3D

## Zero-allocation pooled enemy swarm simulator & MultiMeshInstance3D batch renderer.
## Supports 300+ active enemies at 60 FPS with knockback, hit flashes, ranged spitters, and XP drops.

signal enemy_killed(world_position: Vector3, xp_reward: int)
signal enemy_dot_tick(world_position: Vector3, damage: float)
signal enemy_status_death_explode(world_position: Vector3, spread_poison: bool, spread_ignite: bool, radius: float)
signal player_contact_damage(amount: float, knockback: Vector3, source_name: String)

@export_group("Pool Settings")
@export_range(50, 800, 10) var max_enemies: int = 550
@export var arena_radius: float = 45.5
@export var spawning_enabled: bool = true

@export_group("World War Z Climbing & Stacking")
@export var enable_wall_and_stack_climbing: bool = true
@export_range(1.0, 12.0, 0.5) var climb_speed: float = 4.6
@export_range(1.0, 10.0, 0.5) var stack_climb_radius: float = 1.35
@export_range(0.5, 2.0, 0.05) var stack_step_height: float = 1.15
@export_range(2.0, 18.0, 0.5) var max_climb_height: float = 12.0

@export_group("Vampire Survivors Horde Director")
@export_range(0.1, 5.0, 0.05) var base_spawn_interval: float = 1.05
@export_range(0.08, 2.0, 0.02) var min_spawn_interval: float = 0.35
@export_range(1, 20, 1) var base_batch_size: int = 3
@export_range(2, 30, 1) var max_batch_size: int = 12
@export_range(5, 100, 5) var starting_horde_floor: int = 14
@export_range(50, 450, 10) var max_horde_floor: int = 260
@export_range(15.0, 120.0, 5.0) var wave_event_interval_seconds: float = 38.0
@export_range(6.0, 32.0, 0.5) var spawn_radius_min: float = 16.0
@export_range(12.0, 44.0, 0.5) var spawn_radius_max: float = 28.0
@export var enemy_types: Array[EnemyData] = []

@export_group("Time Scaling (HP & Damage)")
@export_range(0.0, 0.5, 0.01) var hp_scale_per_minute: float = 0.22
@export_range(0.0, 0.2, 0.005) var damage_scale_per_minute: float = 0.04
@export_range(1.0, 5.0, 0.1) var max_damage_multiplier: float = 2.5

@export_group("Rare / Elite Affixes (RoR2-Style)")
@export_range(0.0, 300.0, 5.0) var elite_unlock_seconds: float = 90.0
@export_range(0.0, 0.5, 0.01) var elite_spawn_chance: float = 0.08
@export_range(1.5, 6.0, 0.25) var elite_hp_multiplier: float = 3.0
@export_range(1.1, 2.2, 0.05) var elite_scale_multiplier: float = 1.45
@export_range(1, 10, 1) var elite_xp_multiplier: int = 2

@export_group("Visuals (Art Swap)")
@export var enemy_mesh: Mesh
@export var enemy_material: Material

@onready var _multi_mesh_instance: MultiMeshInstance3D = $MultiMeshInstance3D

var active_count: int = 0
var total_kills: int = 0

var _target_player: PlayerController = null
var _projectile_pool: ProjectilePool = null
var _multimesh: MultiMesh = null
var _spawn_timer: float = 0.6
var _wave_event_timer: float = 28.0
var _wave_event_count: int = 0
var _elapsed_time: float = 0.0
var _sim_tick: int = 0
var _env_ray: PhysicsRayQueryParameters3D = null
var _ground_ray: PhysicsRayQueryParameters3D = null

# Pre-allocated SoA buffers (zero allocations during combat)
var _positions: PackedVector3Array = PackedVector3Array()
var _velocities: PackedVector3Array = PackedVector3Array()
var _health: PackedFloat32Array = PackedFloat32Array()
var _max_health: PackedFloat32Array = PackedFloat32Array()
var _speeds: PackedFloat32Array = PackedFloat32Array()
var _radii: PackedFloat32Array = PackedFloat32Array()
var _contact_dmg: PackedFloat32Array = PackedFloat32Array()
var _xp_rewards: PackedInt32Array = PackedInt32Array()
var _scales: PackedVector3Array = PackedVector3Array()
var _base_colors: PackedColorArray = PackedColorArray()
var _hit_flash: PackedFloat32Array = PackedFloat32Array()
var _is_ranged: PackedByteArray = PackedByteArray()
var _pref_range: PackedFloat32Array = PackedFloat32Array()
var _fire_cd: PackedFloat32Array = PackedFloat32Array()
var _fire_timer: PackedFloat32Array = PackedFloat32Array()
var _proj_speed: PackedFloat32Array = PackedFloat32Array()
var _proj_dmg: PackedFloat32Array = PackedFloat32Array()
var _elite_affix: PackedByteArray = PackedByteArray() # 0=Normal, 1=Blazing, 2=Overloading, 3=Titan
# Pooled status effects (Poison/Toxin 10-stack, Ignite/Magma, Stun/Jiggle, Resistances & On-Death Spread — zero allocations!)
var _poison_res: PackedFloat32Array = PackedFloat32Array()
var _ignite_res: PackedFloat32Array = PackedFloat32Array()
var _burn_timer: PackedFloat32Array = PackedFloat32Array()
var _burn_dps: PackedFloat32Array = PackedFloat32Array()
var _burn_flags: PackedByteArray = PackedByteArray() # bit 1=double(Twin), 2=crit(Zigzag), 4=explodeOnDeath, 8=Magma
var _burn_spread_rad: PackedFloat32Array = PackedFloat32Array()
var _poison_timer: PackedFloat32Array = PackedFloat32Array()
var _poison_dps: PackedFloat32Array = PackedFloat32Array()
var _poison_stacks: PackedInt32Array = PackedInt32Array()
var _poison_slow: PackedFloat32Array = PackedFloat32Array()
var _poison_flags: PackedByteArray = PackedByteArray() # bit 1=double(Twin), 2=crit(Zigzag), 4=explodeOnDeath, 8=Toxin
var _poison_spread_rad: PackedFloat32Array = PackedFloat32Array()
var _stun_timer: PackedFloat32Array = PackedFloat32Array()
var _jiggle_flag: PackedByteArray = PackedByteArray()
var _dot_tick_timer: PackedFloat32Array = PackedFloat32Array()
var _support_y: PackedFloat32Array = PackedFloat32Array()
var _display_names: PackedStringArray = PackedStringArray()

# Pooled Anti-Air Hook (Sky-Hooker Elite / future Boss) state & pre-allocated telegraph beams!
const MAX_HOOK_BEAMS: int = 4
var _has_hook: PackedByteArray = PackedByteArray()
var _hook_range: PackedFloat32Array = PackedFloat32Array()
var _hook_telegraph_dur: PackedFloat32Array = PackedFloat32Array()
var _hook_cd: PackedFloat32Array = PackedFloat32Array()
var _hook_timer: PackedFloat32Array = PackedFloat32Array()
var _hook_state: PackedByteArray = PackedByteArray() # 0=ready/cd, 1=telegraphing, 2=snap flash
var _hook_target_pos: PackedVector3Array = PackedVector3Array()
var _hook_pull_speed: PackedFloat32Array = PackedFloat32Array()
var _hook_dmg: PackedFloat32Array = PackedFloat32Array()
var _hook_beams: Array[MeshInstance3D] = []
var _hook_beam_mats: Array[StandardMaterial3D] = []
var _hook_reticles: Array[MeshInstance3D] = []


func _ready() -> void:
	_allocate_buffers()
	_setup_multimesh()
	_preallocate_hook_visuals()
	_env_ray = PhysicsRayQueryParameters3D.new()
	_env_ray.collision_mask = 1 # Environment walls/pillars/ramps
	_env_ray.collide_with_areas = false
	_env_ray.collide_with_bodies = true
	_ground_ray = PhysicsRayQueryParameters3D.new()
	_ground_ray.collision_mask = 1
	_ground_ray.collide_with_areas = false
	_ground_ray.collide_with_bodies = true


func _allocate_buffers() -> void:
	_positions.resize(max_enemies)
	_velocities.resize(max_enemies)
	_health.resize(max_enemies)
	_max_health.resize(max_enemies)
	_speeds.resize(max_enemies)
	_radii.resize(max_enemies)
	_contact_dmg.resize(max_enemies)
	_xp_rewards.resize(max_enemies)
	_scales.resize(max_enemies)
	_base_colors.resize(max_enemies)
	_hit_flash.resize(max_enemies)
	_is_ranged.resize(max_enemies)
	_pref_range.resize(max_enemies)
	_fire_cd.resize(max_enemies)
	_fire_timer.resize(max_enemies)
	_proj_speed.resize(max_enemies)
	_proj_dmg.resize(max_enemies)
	_elite_affix.resize(max_enemies)
	_poison_res.resize(max_enemies)
	_ignite_res.resize(max_enemies)
	_burn_timer.resize(max_enemies)
	_burn_dps.resize(max_enemies)
	_burn_flags.resize(max_enemies)
	_burn_spread_rad.resize(max_enemies)
	_poison_timer.resize(max_enemies)
	_poison_dps.resize(max_enemies)
	_poison_stacks.resize(max_enemies)
	_poison_slow.resize(max_enemies)
	_poison_flags.resize(max_enemies)
	_poison_spread_rad.resize(max_enemies)
	_stun_timer.resize(max_enemies)
	_jiggle_flag.resize(max_enemies)
	_dot_tick_timer.resize(max_enemies)
	_support_y.resize(max_enemies)
	_display_names.resize(max_enemies)
	_has_hook.resize(max_enemies)
	_hook_range.resize(max_enemies)
	_hook_telegraph_dur.resize(max_enemies)
	_hook_cd.resize(max_enemies)
	_hook_timer.resize(max_enemies)
	_hook_state.resize(max_enemies)
	_hook_target_pos.resize(max_enemies)
	_hook_pull_speed.resize(max_enemies)
	_hook_dmg.resize(max_enemies)
	active_count = 0


func _preallocate_hook_visuals() -> void:
	var beam_mesh: BoxMesh = BoxMesh.new()
	beam_mesh.size = Vector3(0.14, 0.14, 1.0)
	var ret_mesh: SphereMesh = SphereMesh.new()
	ret_mesh.radius = 0.55
	ret_mesh.height = 1.1
	ret_mesh.radial_segments = 10
	ret_mesh.rings = 6

	for i: int in range(MAX_HOOK_BEAMS):
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.15, 0.65, 0.85)

		var bm: MeshInstance3D = MeshInstance3D.new()
		bm.name = "HookBeam_%d" % i
		bm.mesh = beam_mesh
		bm.material_override = mat
		bm.visible = false
		bm.top_level = true
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bm)
		_hook_beams.append(bm)
		_hook_beam_mats.append(mat)

		var ret: MeshInstance3D = MeshInstance3D.new()
		ret.name = "HookReticle_%d" % i
		ret.mesh = ret_mesh
		ret.material_override = mat
		ret.visible = false
		ret.top_level = true
		ret.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ret)
		_hook_reticles.append(ret)


func _setup_multimesh() -> void:
	_multimesh = MultiMesh.new()
	_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_multimesh.use_colors = true
	_multimesh.instance_count = max_enemies
	_multimesh.visible_instance_count = 0

	if enemy_mesh != null:
		_multimesh.mesh = enemy_mesh
	else:
		var cap: CapsuleMesh = CapsuleMesh.new()
		cap.radius = 0.42
		cap.height = 1.75
		_multimesh.mesh = cap

	_multi_mesh_instance.multimesh = _multimesh
	if enemy_material != null:
		_multi_mesh_instance.material_override = enemy_material


func bind_references(player: PlayerController, proj_pool: ProjectilePool) -> void:
	_target_player = player
	_projectile_pool = proj_pool


func reset_pool() -> void:
	active_count = 0
	total_kills = 0
	_spawn_timer = 0.6
	_wave_event_timer = 28.0
	_wave_event_count = 0
	_elapsed_time = 0.0
	_sim_tick = 0
	if _multimesh != null:
		_multimesh.visible_instance_count = 0
	for i: int in range(_hook_beams.size()):
		_hook_beams[i].visible = false
		_hook_reticles[i].visible = false


func spawn_enemy(data: EnemyData, world_pos: Vector3, force_elite_affix: int = -1) -> bool:
	if data == null or active_count >= max_enemies:
		return false

	var idx: int = active_count
	var flat_spawn: Vector2 = Vector2(world_pos.x, world_pos.z)
	if flat_spawn.length() > arena_radius:
		flat_spawn = flat_spawn.normalized() * arena_radius

	var elapsed_minutes: float = _elapsed_time / 60.0
	var endless_hp_scale: float = 1.0 + elapsed_minutes * hp_scale_per_minute
	var time_dmg_scale: float = minf(max_damage_multiplier, 1.0 + elapsed_minutes * damage_scale_per_minute)
	# No random Elites during the early-game grace window (`elite_unlock_seconds`), then ramp smoothly!
	var dynamic_elite_chance: float = 0.0
	if _elapsed_time >= elite_unlock_seconds:
		var elite_mins: float = (_elapsed_time - elite_unlock_seconds) / 60.0
		var ramp_in: float = clampf(elite_mins / 2.0, 0.15, 1.0)
		dynamic_elite_chance = clampf(elite_spawn_chance * ramp_in + elite_mins * 0.012, 0.0, 0.35)

	var affix: int = 0
	if force_elite_affix >= 0:
		affix = force_elite_affix
	elif randf() < dynamic_elite_chance:
		affix = randi_range(1, 3) # 1=Blazing, 2=Overloading, 3=Titan

	var hp_mult: float = elite_hp_multiplier if affix > 0 else 1.0
	var scl_mult: float = elite_scale_multiplier if affix > 0 else 1.0
	var spd_mult: float = 1.28 if affix == 2 else (0.85 if affix == 3 else 1.0)
	var dmg_mult: float = (1.5 if affix == 1 else (1.25 if affix > 0 else 1.0)) * time_dmg_scale
	var xp_mult: int = elite_xp_multiplier if affix > 0 else 1

	var col: Color = data.color
	if affix == 1:
		col = Color(1.0, 0.28, 0.08, 1.0) # Blazing crimson-orange
	elif affix == 2:
		col = Color(0.22, 0.95, 1.0, 1.0) # Overloading electric cyan
	elif affix == 3:
		col = Color(1.0, 0.85, 0.25, 1.0) # Titan gold

	_positions[idx] = Vector3(flat_spawn.x, 0.0, flat_spawn.y)
	_velocities[idx] = Vector3.ZERO
	_health[idx] = data.max_health * hp_mult * endless_hp_scale * (1.4 if affix == 3 else 1.0)
	_max_health[idx] = _health[idx]
	_speeds[idx] = data.move_speed * spd_mult
	_radii[idx] = data.hit_radius * scl_mult
	_contact_dmg[idx] = data.contact_damage * dmg_mult
	_xp_rewards[idx] = data.xp_reward * xp_mult
	_scales[idx] = data.visual_scale * scl_mult
	_base_colors[idx] = col
	_hit_flash[idx] = 0.0
	_is_ranged[idx] = 1 if data.is_ranged else 0
	_pref_range[idx] = data.preferred_range
	_fire_cd[idx] = data.fire_cooldown * (0.72 if affix == 2 else 1.0)
	_fire_timer[idx] = randf_range(0.6, _fire_cd[idx])
	_proj_speed[idx] = data.projectile_speed * (1.25 if affix == 2 else 1.0)
	_proj_dmg[idx] = data.projectile_damage * dmg_mult
	_elite_affix[idx] = affix
	_poison_res[idx] = clampf(data.poison_resistance + (0.35 if affix == 3 else 0.0), 0.0, 0.9)
	_ignite_res[idx] = clampf(data.ignite_resistance + (0.65 if affix == 1 else 0.0), 0.0, 0.9)
	_burn_timer[idx] = 0.0
	_burn_dps[idx] = 0.0
	_burn_flags[idx] = 0
	_burn_spread_rad[idx] = 3.2
	_poison_timer[idx] = 0.0
	_poison_dps[idx] = 0.0
	_poison_stacks[idx] = 0
	_poison_slow[idx] = 0.0
	_poison_flags[idx] = 0
	_poison_spread_rad[idx] = 3.2
	_stun_timer[idx] = 0.0
	_jiggle_flag[idx] = 0
	_dot_tick_timer[idx] = 0.35
	_support_y[idx] = 0.0
	var prefix: String = ""
	if affix == 1:
		prefix = "Blazing "
	elif affix == 2:
		prefix = "Overloading "
	elif affix == 3:
		prefix = "Titan "
	_display_names[idx] = prefix + data.display_name
	_has_hook[idx] = 1 if data.has_aerial_hook else 0
	_hook_range[idx] = data.hook_range
	_hook_telegraph_dur[idx] = data.hook_telegraph_seconds
	_hook_cd[idx] = data.hook_cooldown
	_hook_timer[idx] = 1.2
	_hook_state[idx] = 0
	_hook_target_pos[idx] = Vector3.ZERO
	_hook_pull_speed[idx] = data.hook_pull_speed
	_hook_dmg[idx] = data.hook_damage

	active_count += 1
	return true


func _count_active_hookers() -> int:
	var c: int = 0
	for i: int in range(active_count):
		if _has_hook[i] == 1:
			c += 1
	return c


func _pick_weighted_enemy() -> EnemyData:
	if enemy_types.is_empty():
		return null
	var active_hookers: int = _count_active_hookers()
	var max_hookers_now: int = 1 if _elapsed_time < 120.0 else 2
	var total_w: float = 0.0
	for i: int in range(enemy_types.size()):
		var ed_check: EnemyData = enemy_types[i]
		if ed_check == null:
			continue
		if ed_check.has_aerial_hook and (_elapsed_time < elite_unlock_seconds or active_hookers >= mini(max_hookers_now, ed_check.max_concurrent_active)):
			continue
		total_w += ed_check.spawn_weight
	if total_w <= 0.0:
		return enemy_types[0]
	var r: float = randf() * total_w
	var acc: float = 0.0
	for i: int in range(enemy_types.size()):
		var ed: EnemyData = enemy_types[i]
		if ed == null:
			continue
		if ed.has_aerial_hook and (_elapsed_time < elite_unlock_seconds or active_hookers >= mini(max_hookers_now, ed.max_concurrent_active)):
			continue
		acc += ed.spawn_weight
		if r <= acc:
			return ed
	return enemy_types[0]


func _step_horde_director(delta: float) -> void:
	if not spawning_enabled or _target_player == null or enemy_types.is_empty():
		return

	var minutes: float = _elapsed_time / 60.0
	var ramp: float = clampf(minutes / 18.0, 0.0, 1.0) # Smooth horde build-up across the run!
	var horde_floor: int = int(lerpf(float(starting_horde_floor), float(max_horde_floor), ramp))

	# 1. Continuous Vampire Survivors pack spawning (maintains rising horde density!)
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		var under_floor: bool = active_count < horde_floor
		_spawn_timer = lerpf(base_spawn_interval, min_spawn_interval, ramp) * (0.65 if under_floor else 1.0)
		var batch: int = int(lerpf(float(base_batch_size), float(max_batch_size), ramp))
		if under_floor:
			batch = mini(batch + 3, max_batch_size + 4)

		# Spawn a tight cluster around a perimeter angle so mobs arrive like real hordes!
		var cluster_ang: float = randf() * TAU
		var cluster_dist: float = randf_range(spawn_radius_min, spawn_radius_max)
		for k: int in range(batch):
			if active_count >= max_enemies:
				break
			var data: EnemyData = _pick_weighted_enemy()
			if data == null:
				continue
			var ang_jitter: float = cluster_ang + randf_range(-0.45, 0.45)
			var dist_jitter: float = cluster_dist + randf_range(-2.5, 3.0)
			var spawn_pos: Vector3 = _target_player.global_position + Vector3(cos(ang_jitter) * dist_jitter, 0.0, sin(ang_jitter) * dist_jitter)
			spawn_enemy(data, spawn_pos)

	# 2. Periodic Vampire Survivors Wave Events (Ring Surround / Dual Phalanx / Elite Surge!)
	_wave_event_timer -= delta
	if _wave_event_timer <= 0.0:
		_wave_event_timer = maxf(20.0, wave_event_interval_seconds - minutes * 0.6)
		var event_kind: int = _wave_event_count % 3
		_wave_event_count += 1
		var p_pos: Vector3 = _target_player.global_position
		var swarmer: EnemyData = enemy_types[0]

		if event_kind == 0:
			# Classic VS Enclosing Ring Surround!
			var ring_count: int = mini(44, 18 + int(minutes * 2.5))
			var ring_r: float = 21.0
			for k: int in range(ring_count):
				if active_count >= max_enemies:
					break
				var a: float = (TAU / float(ring_count)) * float(k)
				spawn_enemy(swarmer, p_pos + Vector3(cos(a) * ring_r, 0.0, sin(a) * ring_r), 0)
		elif event_kind == 1:
			# Dual Opposite-Side Rush Phalanxes!
			var side_ang: float = randf() * TAU
			var per_side: int = mini(24, 10 + int(minutes * 1.5))
			var rush_data: EnemyData = enemy_types[1] if enemy_types.size() > 1 else swarmer
			for side: int in range(2):
				var base_a: float = side_ang + float(side) * PI
				for k: int in range(per_side):
					if active_count >= max_enemies:
						break
					var a: float = base_a + randf_range(-0.35, 0.35)
					var d: float = randf_range(17.0, 24.0)
					spawn_enemy(rush_data if k % 3 == 0 else swarmer, p_pos + Vector3(cos(a) * d, 0.0, sin(a) * d))
		elif event_kind == 2 and _elapsed_time >= elite_unlock_seconds:
			# Elite Vanguard Pack (only after early-game grace window!)
			var elite_n: int = mini(5, 2 + int(minutes / 4.0))
			var base_a: float = randf() * TAU
			for k: int in range(elite_n):
				if active_count >= max_enemies:
					break
				var ed: EnemyData = _pick_weighted_enemy()
				var a: float = base_a + float(k) * 0.22
				spawn_enemy(ed, p_pos + Vector3(cos(a) * 20.0, 0.0, sin(a) * 20.0), randi_range(1, 3))
		else:
			# Early-game fallback wave: normal Swarmer surround pack!
			for k: int in range(16):
				if active_count >= max_enemies:
					break
				var a: float = (TAU / 16.0) * float(k)
				spawn_enemy(swarmer, p_pos + Vector3(cos(a) * 20.0, 0.0, sin(a) * 20.0), 0)


func _physics_process(delta: float) -> void:
	_elapsed_time += delta
	_sim_tick += 1
	_step_horde_director(delta)

	if active_count == 0:
		if _multimesh != null and _multimesh.visible_instance_count != 0:
			_multimesh.visible_instance_count = 0
		return

	var player_pos: Vector3 = _target_player.global_position if _target_player != null else Vector3.ZERO
	var player_radius: float = 0.55
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var stack_rad_sq: float = stack_climb_radius * stack_climb_radius
	var hook_beam_cursor: int = 0
	for b_idx: int in range(_hook_beams.size()):
		_hook_beams[b_idx].visible = false
		_hook_reticles[b_idx].visible = false

	var i: int = 0
	while i < active_count:
		var pos: Vector3 = _positions[i]
		var vel: Vector3 = _velocities[i]

		# Decay knockback velocity smoothly
		var kb_damp: float = maxf(0.0, 1.0 - 6.5 * delta)
		vel.x *= kb_damp
		vel.z *= kb_damp

		var to_player: Vector3 = Vector3(player_pos.x - pos.x, 0.0, player_pos.z - pos.z)
		var dist_sq: float = to_player.length_squared()
		var dist: float = sqrt(dist_sq) if dist_sq > 0.0001 else 0.0
		var dir: Vector3 = (to_player / dist) if dist > 0.001 else Vector3.FORWARD

		# Tick pooled Burn (Ignite/Magma), Poison/Toxin (10-stack), and Stun/Jiggle!
		var is_stunned: bool = false
		if _stun_timer[i] > 0.0:
			_stun_timer[i] = maxf(0.0, _stun_timer[i] - delta)
			is_stunned = true
			if _stun_timer[i] <= 0.0:
				_jiggle_flag[i] = 0

		var status_slow: float = 1.0
		if _poison_timer[i] > 0.0:
			_poison_timer[i] = maxf(0.0, _poison_timer[i] - delta)
			status_slow = maxf(0.35, 1.0 - _poison_slow[i])
			if _poison_timer[i] <= 0.0:
				_poison_stacks[i] = 0
				_poison_dps[i] = 0.0
				_poison_flags[i] = 0
		if _burn_timer[i] > 0.0:
			_burn_timer[i] = maxf(0.0, _burn_timer[i] - delta)
			if _burn_timer[i] <= 0.0:
				_burn_dps[i] = 0.0
				_burn_flags[i] = 0

		if _burn_timer[i] > 0.0 or _poison_timer[i] > 0.0:
			_dot_tick_timer[i] -= delta
			if _dot_tick_timer[i] <= 0.0:
				_dot_tick_timer[i] = 0.45
				var synergy_mult: float = 2.0 if (_burn_timer[i] > 0.0 and _poison_timer[i] > 0.0) else 1.0
				var tick_dmg: float = 0.0
				if _burn_timer[i] > 0.0:
					var b_dmg: float = _burn_dps[i] * 0.45 * (1.0 - _ignite_res[i]) * synergy_mult
					if (_burn_flags[i] & 1) != 0: # Ignite -> Twin (hits twice!)
						b_dmg *= 2.0
					if (_burn_flags[i] & 2) != 0 and randf() < 0.45: # Ignite -> Zigzag (crit!)
						b_dmg *= 1.8
					tick_dmg += b_dmg
				if _poison_timer[i] > 0.0:
					var p_base: float = _poison_dps[i] * float(maxi(1, _poison_stacks[i]))
					if (_poison_flags[i] & 8) != 0: # Evolved Toxin deals % max HP as DPS!
						p_base += _max_health[i] * 0.08
					var p_dmg: float = p_base * 0.45 * (1.0 - _poison_res[i]) * synergy_mult
					if (_poison_flags[i] & 1) != 0: # Poison -> Twin (hits twice!)
						p_dmg *= 2.0
					if (_poison_flags[i] & 2) != 0 and randf() < 0.45: # Poison -> Zigzag (crit!)
						p_dmg *= 1.8
					tick_dmg += p_dmg
				if tick_dmg > 0.1:
					var killed_before: int = total_kills
					var dot_pos: Vector3 = damage_enemy(i, tick_dmg, Vector3.ZERO)
					enemy_dot_tick.emit(dot_pos, tick_dmg)
					if total_kills > killed_before:
						continue # Enemy died and swap-removed; re-evaluate index i!

		var move_vel: Vector3 = Vector3.ZERO
		if is_stunned:
			move_vel = Vector3.ZERO
		elif _is_ranged[i] == 1:
			if dist > _pref_range[i]:
				move_vel = dir * (_speeds[i] * status_slow)
			elif dist < _pref_range[i] * 0.65:
				move_vel = -dir * (_speeds[i] * 0.6 * status_slow)
			_fire_timer[i] -= delta
			if _fire_timer[i] <= 0.0 and dist <= _pref_range[i] * 1.45 and _projectile_pool != null:
				_fire_timer[i] = _fire_cd[i]
				var aim_origin: Vector3 = pos + Vector3(0.0, 1.05, 0.0)
				var aim_target: Vector3 = player_pos + Vector3(0.0, 0.9, 0.0)
				_projectile_pool.spawn_enemy_projectile(
					aim_origin,
					(aim_target - aim_origin).normalized(),
					_proj_speed[i],
					_proj_dmg[i],
					2.6,
					Vector3(0.36, 0.36, 0.36),
					0.2
				)
		else:
			move_vel = dir * (_speeds[i] * status_slow)

		# World War Z wall climbing & zombie-stacking pyramid (time-sliced raycasts for 550+ horde 60 FPS!)
		var climbing: bool = false
		var support_y: float = _support_y[i]
		var needs_elevation: bool = player_pos.y > pos.y + 0.55

		if enable_wall_and_stack_climbing and _is_ranged[i] == 0 and space_state != null and _env_ray != null:
			var do_ray_this_tick: bool = ((i + _sim_tick) & 3) == 0
			# 1. Wall probe only when chasing an elevated player, already elevated, or staggered every 4th tick
			if do_ray_this_tick and (needs_elevation or pos.y > 0.1 or dist < 14.0):
				var probe_from: Vector3 = pos + Vector3(0.0, 0.65, 0.0)
				var probe_to: Vector3 = probe_from + dir * (_radii[i] + 0.65)
				_env_ray.from = probe_from
				_env_ray.to = probe_to
				var wall_hit: Dictionary = space_state.intersect_ray(_env_ray)
				if not wall_hit.is_empty():
					var nrm: Vector3 = wall_hit.get("normal", Vector3.UP) as Vector3
					if nrm.y < 0.65:
						climbing = true
						pos.y = minf(max_climb_height, pos.y + climb_speed * delta * 3.0)
						vel.y = 0.0
						move_vel *= 0.45

			# 2. Sample ground/ledge beneath enemy (staggered every 4th tick when elevated or near structures!)
			if do_ray_this_tick and _ground_ray != null and (pos.y > 0.05 or needs_elevation):
				_ground_ray.from = pos + Vector3(0.0, 1.1, 0.0)
				_ground_ray.to = pos + Vector3(0.0, -0.6, 0.0)
				var g_hit: Dictionary = space_state.intersect_ray(_ground_ray)
				support_y = maxf(0.0, (g_hit["position"] as Vector3).y) if not g_hit.is_empty() else 0.0
				_support_y[i] = support_y
			elif pos.y <= 0.05 and not needs_elevation:
				support_y = 0.0
				_support_y[i] = 0.0

			# 3. World War Z Zombie Pyramid: if player is above and other enemies are clustered here, climb on top of them!
			if not climbing and needs_elevation and dist < 6.5:
				var max_neighbor_top: float = support_y
				var neighbor_count: int = 0
				var scan_limit: int = mini(active_count, i + 28)
				var scan_start: int = maxi(0, i - 28)
				for j: int in range(scan_start, scan_limit):
					if j == i:
						continue
					var np: Vector3 = _positions[j]
					var dx: float = np.x - pos.x
					var dz: float = np.z - pos.z
					if (dx * dx + dz * dz) <= stack_rad_sq and np.y <= pos.y + 0.4:
						neighbor_count += 1
						var top_y: float = np.y + stack_step_height
						if top_y > max_neighbor_top:
							max_neighbor_top = top_y
				if neighbor_count >= 1 and max_neighbor_top > pos.y:
					climbing = true
					var target_h: float = minf(max_climb_height, minf(player_pos.y + 0.15, max_neighbor_top))
					pos.y = move_toward(pos.y, target_h, climb_speed * delta)
					vel.y = 0.0

		if not climbing:
			if pos.y > support_y or vel.y > 0.0:
				vel.y -= 20.0 * delta
			else:
				vel.y = 0.0

		pos += (move_vel + vel) * delta
		if pos.y < support_y:
			pos.y = support_y
			if vel.y < 0.0:
				vel.y = 0.0
		var flat_p: Vector2 = Vector2(pos.x, pos.z)
		if flat_p.length() > arena_radius:
			flat_p = flat_p.normalized() * arena_radius
			pos.x = flat_p.x
			pos.z = flat_p.y

		# Anti-Air Sky-Hooker Elite: predicts aerial movement, telegraphs a laser lock, then yoinks if not dashed!
		if _has_hook[i] == 1 and not is_stunned and _target_player != null:
			var h_origin: Vector3 = pos + Vector3(0.0, 1.5, 0.0)
			if _hook_state[i] == 0:
				_hook_timer[i] = maxf(0.0, _hook_timer[i] - delta)
				var player_airborne: bool = not _target_player.is_on_floor() and player_pos.y > 1.35
				if _hook_timer[i] <= 0.0 and player_airborne and dist <= _hook_range[i]:
					_hook_state[i] = 1
					_hook_timer[i] = _hook_telegraph_dur[i]
					# Predict where the player is flying so they must Jett-Dash or air-strafe to dodge!
					var pred: Vector3 = player_pos + Vector3(0.0, 0.9, 0.0) + _target_player.velocity * (_hook_telegraph_dur[i] * 0.65)
					pred.y = maxf(0.9, pred.y)
					_hook_target_pos[i] = pred
			elif _hook_state[i] == 1:
				_hook_timer[i] -= delta
				move_vel *= 0.2
				if hook_beam_cursor < MAX_HOOK_BEAMS:
					_draw_hook_beam(hook_beam_cursor, h_origin, _hook_target_pos[i], Color(1.0, 0.14, 0.62, 0.88), true)
					hook_beam_cursor += 1
				if _hook_timer[i] <= 0.0:
					_hook_state[i] = 2
					_hook_timer[i] = 0.22
					# Check if player dodged via Shift Dash or moved out of the telegraphed intercept zone!
					var p_center: Vector3 = _target_player.global_position + Vector3(0.0, 0.9, 0.0)
					var miss_dist: float = p_center.distance_to(_hook_target_pos[i])
					if not _target_player.is_dashing() and miss_dist <= 2.8:
						var pull_vec: Vector3 = (h_origin - p_center)
						var pull_dir: Vector3 = pull_vec.normalized() if pull_vec.length_squared() > 0.01 else Vector3.DOWN
						_target_player.velocity = pull_dir * _hook_pull_speed[i] + Vector3(0.0, -3.0, 0.0)
						_target_player.take_damage(_hook_dmg[i], Vector3.ZERO, _display_names[i])
			elif _hook_state[i] == 2:
				_hook_timer[i] -= delta
				if hook_beam_cursor < MAX_HOOK_BEAMS:
					_draw_hook_beam(hook_beam_cursor, h_origin, _hook_target_pos[i], Color(1.0, 0.92, 1.0, 0.96), false)
					hook_beam_cursor += 1
				if _hook_timer[i] <= 0.0:
					_hook_state[i] = 0
					_hook_timer[i] = _hook_cd[i]

		# Player contact check (works at ANY elevation now that mobs can climb!)
		var touch_dist: float = _radii[i] + player_radius
		if _target_player != null and dist < touch_dist and absf(player_pos.y - pos.y) < 1.45:
			var push_dir: Vector3 = Vector3(dir.x, 0.35, dir.z).normalized()
			player_contact_damage.emit(_contact_dmg[i], push_dir * 6.5, _display_names[i])

		_positions[i] = pos
		_velocities[i] = vel

		var flash: float = maxf(0.0, _hit_flash[i] - delta * 6.5)
		_hit_flash[i] = flash

		var basis: Basis = Basis.looking_at(dir, Vector3.UP).scaled(_scales[i])
		var jiggle_offset: Vector3 = Vector3.ZERO
		if is_stunned and _jiggle_flag[i] == 1:
			jiggle_offset = Vector3(randf_range(-0.18, 0.18), randf_range(-0.06, 0.12), randf_range(-0.18, 0.18))
		var draw_pos: Vector3 = pos + Vector3(0.0, 0.9 * _scales[i].y, 0.0) + jiggle_offset
		_multimesh.set_instance_transform(i, Transform3D(basis, draw_pos))
		var tint_col: Color = _base_colors[i]
		if _burn_timer[i] > 0.0:
			tint_col = tint_col.lerp(Color(1.0, 0.42, 0.08, 1.0), 0.55)
		elif _poison_timer[i] > 0.0:
			tint_col = tint_col.lerp(Color(0.28, 0.95, 0.25, 1.0), 0.55)
		_multimesh.set_instance_color(i, tint_col.lerp(Color.WHITE, flash))
		i += 1

	_multimesh.visible_instance_count = active_count


func _draw_hook_beam(slot: int, from_pos: Vector3, to_pos: Vector3, col: Color, show_reticle: bool) -> void:
	var bm: MeshInstance3D = _hook_beams[slot]
	var mat: StandardMaterial3D = _hook_beam_mats[slot]
	var ret: MeshInstance3D = _hook_reticles[slot]
	var diff: Vector3 = to_pos - from_pos
	var length: float = maxf(0.1, diff.length())
	mat.albedo_color = col
	bm.global_position = (from_pos + to_pos) * 0.5
	if length > 0.05 and absf(diff.normalized().dot(Vector3.UP)) < 0.99:
		bm.look_at(to_pos, Vector3.UP)
	bm.scale = Vector3(1.0, 1.0, length)
	bm.visible = true
	ret.global_position = to_pos
	ret.visible = show_reticle


## Obliterates every active mob on the arena (triggered by rare Kill-All Nuke power-up!).
func kill_all_enemies() -> int:
	var killed: int = 0
	var i: int = active_count - 1
	while i >= 0:
		var death_pos: Vector3 = _positions[i]
		var xp: int = _xp_rewards[i]
		_swap_remove(i)
		total_kills += 1
		killed += 1
		enemy_killed.emit(death_pos, xp)
		i -= 1
	if _multimesh != null:
		_multimesh.visible_instance_count = 0
	return killed


## Applies expanding energy ring damage & outward knockback to grounded enemies (Holo-Nexus Pulse Ring!).
func apply_ring_damage(prev_radius: float, cur_radius: float, damage: float, knockback_force: float, max_y: float = 1.6) -> int:
	if active_count == 0:
		return 0
	var hit_count: int = 0
	var i: int = active_count - 1
	while i >= 0:
		var p: Vector3 = _positions[i]
		if p.y <= max_y:
			var d: float = Vector2(p.x, p.z).length()
			if d >= prev_radius - 0.5 and d <= cur_radius + 0.5:
				var out_dir: Vector3 = Vector3(p.x, 0.0, p.z).normalized() if d > 0.05 else Vector3.FORWARD
				damage_enemy(i, damage, (out_dir + Vector3(0.0, 0.55, 0.0)).normalized() * knockback_force)
				hit_count += 1
		i -= 1
	return hit_count


## Fast zero-allocation swept segment-vs-sphere hit check for pooled projectiles.
## Returns hit enemy index, or -1 if no enemy was hit.
func find_hit_enemy(from_pos: Vector3, to_pos: Vector3, proj_radius: float) -> int:
	if active_count == 0:
		return -1
	var seg: Vector3 = to_pos - from_pos
	var seg_len_sq: float = seg.length_squared()

	for i: int in range(active_count):
		var center: Vector3 = _positions[i] + Vector3(0.0, 0.9 * _scales[i].y, 0.0)
		var closest: Vector3 = from_pos
		if seg_len_sq > 0.00001:
			var t: float = clampf((center - from_pos).dot(seg) / seg_len_sq, 0.0, 1.0)
			closest = from_pos + seg * t
		var r: float = _radii[i] + proj_radius
		if closest.distance_squared_to(center) <= r * r:
			return i
	return -1


func damage_enemy(index: int, amount: float, knockback_impulse: Vector3 = Vector3.ZERO) -> Vector3:
	if index < 0 or index >= active_count:
		return Vector3.ZERO

	var hit_pos: Vector3 = _positions[index] + Vector3(0.0, 1.0 * _scales[index].y, 0.0)
	# Evolved Toxin weakens enemies (+35% damage taken from all sources!)
	var weakened_mult: float = 1.35 if (_poison_timer[index] > 0.0 and (_poison_flags[index] & 8) != 0) else 1.0
	_health[index] -= amount * weakened_mult
	_hit_flash[index] = 1.0
	# Titan elites resist knockback!
	var kb_scale: float = 0.35 if _elite_affix[index] == 3 else 1.0
	_velocities[index] += knockback_impulse * kb_scale

	if _health[index] <= 0.0:
		var death_pos: Vector3 = _positions[index]
		var xp: int = _xp_rewards[index]
		var spread_p: bool = _poison_timer[index] > 0.0 and (_poison_flags[index] & 4) != 0
		var spread_b: bool = _burn_timer[index] > 0.0 and (_burn_flags[index] & 4) != 0
		var spread_r: float = maxf(_poison_spread_rad[index], _burn_spread_rad[index])
		_swap_remove(index)
		total_kills += 1
		enemy_killed.emit(death_pos, xp)
		if spread_p or spread_b:
			enemy_status_death_explode.emit(death_pos, spread_p, spread_b, spread_r)

	return hit_pos


## Applies AoE damage and knockback to all pooled enemies within `radius`.
## Calls `on_hit_cb(hit_pos: Vector3, effective_damage: float)` for each enemy hit (for floating damage numbers!).
func apply_aoe_damage(
	blast_pos: Vector3,
	radius: float,
	damage: float,
	knockback_force: float,
	knockback_up: float,
	on_hit_cb: Callable = Callable()
) -> int:
	if active_count == 0 or radius <= 0.01:
		return 0

	var hit_count: int = 0
	var i: int = active_count - 1
	while i >= 0:
		var center: Vector3 = _positions[i] + Vector3(0.0, 0.9 * _scales[i].y, 0.0)
		var delta_vec: Vector3 = center - blast_pos
		var dist: float = delta_vec.length()
		var max_r: float = radius + _radii[i]
		if dist <= max_r:
			var falloff: float = clampf(1.0 - (dist / maxf(max_r, 0.01)), 0.25, 1.0)
			var push_dir: Vector3 = delta_vec.normalized() if dist > 0.05 else Vector3.UP
			push_dir.y = maxf(push_dir.y, knockback_up)
			push_dir = push_dir.normalized()

			var eff_dmg: float = damage * falloff
			var hit_pos: Vector3 = damage_enemy(i, eff_dmg, push_dir * (knockback_force * falloff))
			if on_hit_cb.is_valid():
				on_hit_cb.call(hit_pos, eff_dmg)
			hit_count += 1
		i -= 1

	return hit_count


func apply_burn(index: int, dps: float, duration: float, flags: int = 0, spread_rad: float = 3.2) -> void:
	if index < 0 or index >= active_count:
		return
	_burn_dps[index] = maxf(_burn_dps[index], dps)
	_burn_timer[index] = maxf(_burn_timer[index], duration)
	_burn_flags[index] |= flags
	_burn_spread_rad[index] = maxf(_burn_spread_rad[index], spread_rad)


func apply_poison(index: int, dps_per_stack: float, duration: float, slow_pct: float = 0.16, max_stacks: int = 10, flags: int = 0, spread_rad: float = 3.2) -> void:
	if index < 0 or index >= active_count:
		return
	_poison_stacks[index] = mini(max_stacks, _poison_stacks[index] + 1)
	_poison_dps[index] = maxf(_poison_dps[index], dps_per_stack)
	_poison_timer[index] = maxf(_poison_timer[index], duration)
	_poison_slow[index] = maxf(_poison_slow[index], slow_pct)
	_poison_flags[index] |= flags
	_poison_spread_rad[index] = maxf(_poison_spread_rad[index], spread_rad)


func apply_stun(index: int, duration: float, jiggle: bool = false) -> void:
	if index < 0 or index >= active_count or duration <= 0.0:
		return
	_stun_timer[index] = maxf(_stun_timer[index], duration)
	if jiggle:
		_jiggle_flag[index] = 1


## Pulls all pooled enemies within `radius` inward toward `epicenter` (Vortex / Vacuum / Blackhole!).
func apply_vortex_pull(
	epicenter: Vector3,
	radius: float,
	pull_strength: float,
	stun_dur: float = 0.0,
	stun_chance: float = 0.0,
	jiggle: bool = false,
	vortex_dmg: float = 0.0
) -> int:
	if active_count == 0 or radius <= 0.05:
		return 0
	var pulled: int = 0
	var rad_sq: float = radius * radius
	var i: int = active_count - 1
	while i >= 0:
		var to_center: Vector3 = epicenter - _positions[i]
		to_center.y = 0.0
		var d_sq: float = to_center.length_squared()
		if d_sq <= rad_sq:
			if d_sq > 0.09:
				var dist: float = sqrt(d_sq)
				var resist: float = 0.45 if _elite_affix[i] == 3 else 1.0
				_velocities[i] += (to_center / dist) * (pull_strength * resist)
			if stun_dur > 0.0 and randf() <= stun_chance:
				apply_stun(i, stun_dur, jiggle)
			if vortex_dmg > 0.1:
				var hit_p: Vector3 = damage_enemy(i, vortex_dmg, Vector3.ZERO)
				enemy_dot_tick.emit(hit_p, vortex_dmg)
			pulled += 1
		i -= 1
	return pulled


## Blackhole collapse: flings all enemies within `radius` outward in random chaotic directions!
func apply_blackhole_fling(epicenter: Vector3, radius: float, fling_force: float = 22.0) -> void:
	if active_count == 0 or radius <= 0.05:
		return
	var rad_sq: float = radius * radius
	for i: int in range(active_count):
		if _positions[i].distance_squared_to(epicenter) <= rad_sq:
			var rand_dir: Vector3 = Vector3(randf_range(-1.0, 1.0), randf_range(0.45, 0.95), randf_range(-1.0, 1.0)).normalized()
			_velocities[i] += rand_dir * fling_force


func apply_aoe_status(
	epicenter: Vector3,
	radius: float,
	burn_dps: float,
	burn_dur: float,
	burn_flags: int,
	poison_dps: float,
	poison_dur: float,
	poison_slow: float,
	poison_flags: int,
	spread_rad: float = 3.2
) -> void:
	if active_count == 0 or radius <= 0.05:
		return
	var rad_sq: float = radius * radius
	for i: int in range(active_count):
		if _positions[i].distance_squared_to(epicenter) <= rad_sq:
			if burn_dps > 0.0:
				apply_burn(i, burn_dps, burn_dur, burn_flags, spread_rad)
			if poison_dps > 0.0:
				apply_poison(i, poison_dps, poison_dur, poison_slow, 10, poison_flags, spread_rad)


func _swap_remove(index: int) -> void:
	var last: int = active_count - 1
	if index != last:
		_positions[index] = _positions[last]
		_velocities[index] = _velocities[last]
		_health[index] = _health[last]
		_max_health[index] = _max_health[last]
		_speeds[index] = _speeds[last]
		_radii[index] = _radii[last]
		_contact_dmg[index] = _contact_dmg[last]
		_xp_rewards[index] = _xp_rewards[last]
		_scales[index] = _scales[last]
		_base_colors[index] = _base_colors[last]
		_hit_flash[index] = _hit_flash[last]
		_is_ranged[index] = _is_ranged[last]
		_pref_range[index] = _pref_range[last]
		_fire_cd[index] = _fire_cd[last]
		_fire_timer[index] = _fire_timer[last]
		_proj_speed[index] = _proj_speed[last]
		_proj_dmg[index] = _proj_dmg[last]
		_elite_affix[index] = _elite_affix[last]
		_poison_res[index] = _poison_res[last]
		_ignite_res[index] = _ignite_res[last]
		_burn_timer[index] = _burn_timer[last]
		_burn_dps[index] = _burn_dps[last]
		_burn_flags[index] = _burn_flags[last]
		_burn_spread_rad[index] = _burn_spread_rad[last]
		_poison_timer[index] = _poison_timer[last]
		_poison_dps[index] = _poison_dps[last]
		_poison_stacks[index] = _poison_stacks[last]
		_poison_slow[index] = _poison_slow[last]
		_poison_flags[index] = _poison_flags[last]
		_poison_spread_rad[index] = _poison_spread_rad[last]
		_stun_timer[index] = _stun_timer[last]
		_jiggle_flag[index] = _jiggle_flag[last]
		_dot_tick_timer[index] = _dot_tick_timer[last]
		_support_y[index] = _support_y[last]
		_display_names[index] = _display_names[last]
		_has_hook[index] = _has_hook[last]
		_hook_range[index] = _hook_range[last]
		_hook_telegraph_dur[index] = _hook_telegraph_dur[last]
		_hook_cd[index] = _hook_cd[last]
		_hook_timer[index] = _hook_timer[last]
		_hook_state[index] = _hook_state[last]
		_hook_target_pos[index] = _hook_target_pos[last]
		_hook_pull_speed[index] = _hook_pull_speed[last]
		_hook_dmg[index] = _hook_dmg[last]
	active_count = last
