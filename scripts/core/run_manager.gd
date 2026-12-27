class_name RunManager
extends Node

## Central survival run loop coordinator (15-minute run target, XP & level-up picks, win/lose, clean restart).
## Keeps game rules authoritative and ready for co-op (never pauses when multiplayer peers are connected).

signal xp_changed(current_xp: int, xp_needed: int, level: int)
signal run_timer_updated(elapsed_seconds: float, target_seconds: float, kills: int)
signal run_ended(is_victory: bool, elapsed_seconds: float, kills: int, level: int, sequence_summary: String)
signal evolutions_ready_changed(ready_count: int)

@export_group("Run Rules")
@export var endless_mode: bool = true
@export_range(60.0, 5400.0, 60.0) var run_target_seconds: float = 2700.0 # 45-minute run target when endless_mode is false
@export_range(10, 200, 5) var base_xp_required: int = 45
@export_range(1.05, 2.0, 0.05) var xp_growth_multiplier: float = 1.28
@export var available_trinkets: Array[TrinketEffect] = []
@export var evolution_recipes: Array[EvolutionRecipe] = []

@export_group("Audio (Optional Overrides)")
@export var xp_pickup_sfx: AudioStream
@export var level_up_sfx: AudioStream
@export var heal_pickup_sfx: AudioStream

@export_group("Scene References")
@export var player_path: NodePath = NodePath("../Player")
@export var combat_authority_path: NodePath = NodePath("../CombatAuthority")
@export var enemy_pool_path: NodePath = NodePath("../EnemyPool")
@export var xp_pool_path: NodePath = NodePath("../XpPool")
@export var health_pack_pool_path: NodePath = NodePath("../HealthPackPool")
@export var vfx_pool_path: NodePath = NodePath("../VfxPool")
@export var sfx_pool_path: NodePath = NodePath("../SfxPool")
@export var damage_number_pool_path: NodePath = NodePath("../DamageNumberPool")
@export var arena_path: NodePath = NodePath("../Arena")
@export var level_up_ui_path: NodePath = NodePath("../LevelUpScreen")
@export var run_end_ui_path: NodePath = NodePath("../RunEndScreen")

var player_level: int = 1
var current_xp: int = 0
var xp_to_next_level: int = 30
var elapsed_seconds: float = 0.0
var is_run_active: bool = true

var _player: PlayerController = null
var _authority: CombatAuthority = null
var _enemy_pool: EnemyPool = null
var _xp_pool: XpPool = null
var _health_pack_pool: HealthPackPool = null
var _vfx_pool: VfxPool = null
var _sfx_pool: SfxPool = null
var _damage_number_pool: DamageNumberPool = null
var _arena: HoloArenaController = null
var _level_up_ui: LevelUpUI = null
var _run_end_ui: RunEndUI = null
var _player_spawn_pos: Vector3 = Vector3(0.0, 0.1, 0.0)
var _pending_level_ups: int = 0
var _fallback_xp_sfx: AudioStream = null
var _fallback_lvl_sfx: AudioStream = null
var _fallback_heal_sfx: AudioStream = null


func _ready() -> void:
	_player = get_node_or_null(player_path) as PlayerController
	_authority = get_node_or_null(combat_authority_path) as CombatAuthority
	_enemy_pool = get_node_or_null(enemy_pool_path) as EnemyPool
	_xp_pool = get_node_or_null(xp_pool_path) as XpPool
	_health_pack_pool = get_node_or_null(health_pack_pool_path) as HealthPackPool
	_vfx_pool = get_node_or_null(vfx_pool_path) as VfxPool
	_sfx_pool = get_node_or_null(sfx_pool_path) as SfxPool
	_damage_number_pool = get_node_or_null(damage_number_pool_path) as DamageNumberPool
	_arena = get_node_or_null(arena_path) as HoloArenaController
	_level_up_ui = get_node_or_null(level_up_ui_path) as LevelUpUI
	_run_end_ui = get_node_or_null(run_end_ui_path) as RunEndUI
	_fallback_xp_sfx = PlaceholderSfx.create_xp_chime()
	_fallback_lvl_sfx = PlaceholderSfx.create_level_up_fanfare()
	_fallback_heal_sfx = PlaceholderSfx.create_heal_sfx()

	if _player != null:
		_player_spawn_pos = _player.global_position
		_player.player_died.connect(_on_player_died)

	if _enemy_pool != null:
		var proj_pool: ProjectilePool = _authority.projectile_pool if _authority != null else null
		_enemy_pool.bind_references(_player, proj_pool)
		_enemy_pool.enemy_killed.connect(_on_enemy_killed)
		_enemy_pool.player_contact_damage.connect(_on_player_contact_damage)

	if _xp_pool != null:
		_xp_pool.bind_player(_player)
		_xp_pool.xp_collected.connect(add_xp)

	if _health_pack_pool != null:
		_health_pack_pool.bind_player(_player)
		_health_pack_pool.health_pack_collected.connect(_on_health_pack_collected)
		_health_pack_pool.powerup_collected.connect(_on_powerup_collected)

	if _arena != null:
		_arena.biome_shift_started.connect(_on_biome_shift_started)

	if _level_up_ui != null:
		_level_up_ui.trinket_picked.connect(_on_trinket_picked)

	if _run_end_ui != null:
		_run_end_ui.restart_requested.connect(restart_run)

	xp_to_next_level = base_xp_required
	xp_changed.emit(current_xp, xp_to_next_level, player_level)
	_emit_evolutions_ready()


func _process(delta: float) -> void:
	if not is_run_active:
		return

	elapsed_seconds += delta
	var kills: int = _enemy_pool.total_kills if _enemy_pool != null else 0
	run_timer_updated.emit(elapsed_seconds, run_target_seconds, kills)

	if not endless_mode and elapsed_seconds >= run_target_seconds:
		_finish_run(true)


func _on_enemy_killed(world_position: Vector3, xp_reward: int) -> void:
	if _xp_pool != null:
		_xp_pool.spawn_gem(world_position, xp_reward)
	if _health_pack_pool != null:
		_health_pack_pool.try_drop_pack(world_position)


func _on_health_pack_collected(heal_amount: float, world_pos: Vector3) -> void:
	if _player == null or not is_run_active:
		return
	var gained: float = _player.heal(heal_amount)
	if gained > 0.0:
		if _damage_number_pool != null:
			_damage_number_pool.spawn_heal_number(world_pos, gained)
		if _sfx_pool != null:
			var stream: AudioStream = heal_pickup_sfx if heal_pickup_sfx != null else _fallback_heal_sfx
			_sfx_pool.play_at(stream, world_pos, -4.0, 1.0, 0.05)


func _on_powerup_collected(pickup_type: int, world_pos: Vector3) -> void:
	if not is_run_active:
		return
	if pickup_type == HealthPackPool.PickupType.VACUUM:
		if _xp_pool != null:
			_xp_pool.trigger_global_vacuum()
		if _vfx_pool != null:
			_vfx_pool.spawn_dynamic_explosion(world_pos, Vector3.ZERO, 2.0, 6.5, Color(0.22, 0.92, 1.0, 0.85), 0.45, 0.0, 0.0)
		if _sfx_pool != null:
			var stream: AudioStream = level_up_sfx if level_up_sfx != null else _fallback_lvl_sfx
			_sfx_pool.play_at(stream, world_pos, -2.0, 1.25, 0.04)
	elif pickup_type == HealthPackPool.PickupType.NUKE:
		if _enemy_pool != null:
			_enemy_pool.kill_all_enemies()
		if _vfx_pool != null:
			_vfx_pool.spawn_dynamic_explosion(world_pos, Vector3.ZERO, 3.0, 22.0, Color(1.0, 0.42, 0.12, 0.92), 0.65, 0.0, 0.0)
		if _sfx_pool != null:
			var stream: AudioStream = level_up_sfx if level_up_sfx != null else _fallback_lvl_sfx
			_sfx_pool.play_at(stream, world_pos, 0.0, 0.72, 0.04)
		if _player != null:
			var cam_rig: CameraRig = _player.get_node_or_null("CameraRig") as CameraRig
			if cam_rig != null:
				cam_rig.add_trauma(0.75)


func _on_player_contact_damage(amount: float, knockback: Vector3, source_name: String = "Enemy") -> void:
	if _player != null and is_run_active:
		_player.take_damage(amount, knockback, source_name)


func add_xp(amount: int) -> void:
	if not is_run_active or amount <= 0:
		return

	var leveled_up: bool = false
	current_xp += amount
	while current_xp >= xp_to_next_level:
		current_xp -= xp_to_next_level
		player_level += 1
		xp_to_next_level = int(roundf(float(xp_to_next_level) * xp_growth_multiplier)) + 18
		_pending_level_ups += 1
		leveled_up = true

	if _sfx_pool != null and _player != null:
		if leveled_up:
			var lvl_stream: AudioStream = level_up_sfx if level_up_sfx != null else _fallback_lvl_sfx
			_sfx_pool.play_at(lvl_stream, _player.global_position, -2.0, 1.0, 0.03)
		else:
			var xp_stream: AudioStream = xp_pickup_sfx if xp_pickup_sfx != null else _fallback_xp_sfx
			_sfx_pool.play_at(xp_stream, _player.global_position, -8.0, 1.0, 0.12)

	xp_changed.emit(current_xp, xp_to_next_level, player_level)

	if _pending_level_ups > 0 and _level_up_ui != null and not _level_up_ui.is_open():
		_present_next_level_up()


func _present_next_level_up() -> void:
	if _pending_level_ups <= 0 or _level_up_ui == null or _player == null:
		return
	var loadout: TrinketLoadout = _player.get_trinket_loadout()
	var choices: Array[TrinketEffect] = _roll_trinket_choices(loadout, 3)
	if choices.is_empty():
		_pending_level_ups = 0
		return
	_pending_level_ups -= 1
	_level_up_ui.open_choices(choices, loadout, player_level, _player)


func _roll_trinket_choices(loadout: TrinketLoadout, count: int) -> Array[TrinketEffect]:
	var candidates: Array[TrinketEffect] = []
	for i: int in range(available_trinkets.size()):
		var tr: TrinketEffect = available_trinkets[i]
		if tr == null:
			continue
		# Weapon/Skill Augments cap at Lv.9 from level-ups (Lv.10 Evolution/Fusion is unlocked via Recipes!).
		var pick_cap: int = tr.max_level if (tr is PlayerAugment) else mini(9, tr.max_level)
		if loadout != null and _get_owned_level(loadout, tr) >= pick_cap:
			continue
		candidates.append(tr)

	candidates.shuffle()
	var result: Array[TrinketEffect] = []
	for i: int in range(mini(count, candidates.size())):
		result.append(candidates[i])
	return result


func _get_owned_level(loadout: TrinketLoadout, tr: TrinketEffect) -> int:
	if tr is PlayerAugment and _player != null:
		return _player.get_augment_level(tr.trinket_id)
	for i: int in range(mini(loadout.unlocked_slots, loadout.slots.size())):
		if loadout.slots[i] != null and loadout.slots[i].trinket_id == tr.trinket_id:
			return loadout.get_slot_level(i)
	return 0


func _on_trinket_picked(trinket: TrinketEffect) -> void:
	if _player != null and trinket != null:
		if trinket is PlayerAugment:
			_player.apply_player_augment(trinket as PlayerAugment)
		else:
			var loadout: TrinketLoadout = _player.get_trinket_loadout()
			if loadout != null:
				loadout.add_or_upgrade_trinket(trinket)
	_emit_evolutions_ready()

	if _pending_level_ups > 0 and is_run_active:
		_present_next_level_up()


func is_recipe_ready(recipe: EvolutionRecipe) -> bool:
	if recipe == null or _player == null:
		return false
	var loadout: TrinketLoadout = _player.get_trinket_loadout()
	if loadout == null:
		return false
	var p_idx: int = loadout.find_slot_by_id(recipe.primary_augment_id)
	if p_idx < 0 or loadout.get_slot_level(p_idx) < 9 or loadout.get_slot_evolution(p_idx) != null:
		return false
	if recipe.is_fusion:
		var s_idx: int = loadout.find_slot_by_id(recipe.secondary_augment_id)
		return s_idx >= 0 and s_idx != p_idx and loadout.get_slot_level(s_idx) >= 9 and loadout.get_slot_evolution(s_idx) == null
	return _player.get_augment_level(recipe.required_trinket_id) >= 1


func get_ready_evolution_recipes() -> Array[EvolutionRecipe]:
	var ready: Array[EvolutionRecipe] = []
	for rec: EvolutionRecipe in evolution_recipes:
		if is_recipe_ready(rec):
			ready.append(rec)
	ready.sort_custom(func(a: EvolutionRecipe, b: EvolutionRecipe) -> bool: return a.priority > b.priority)
	return ready


func apply_evolution_recipe(recipe: EvolutionRecipe) -> bool:
	if not is_recipe_ready(recipe) or _player == null:
		return false
	var loadout: TrinketLoadout = _player.get_trinket_loadout()
	if loadout == null:
		return false
	if loadout.apply_evolution_recipe(recipe):
		if _sfx_pool != null:
			var lvl_stream: AudioStream = level_up_sfx if level_up_sfx != null else _fallback_lvl_sfx
			_sfx_pool.play_at(lvl_stream, _player.global_position, -1.0, 1.15, 0.03)
		_emit_evolutions_ready()
		return true
	return false


func _emit_evolutions_ready() -> void:
	evolutions_ready_changed.emit(get_ready_evolution_recipes().size())


func _on_biome_shift_started(_biome_name: String, _accent_color: Color) -> void:
	if _player != null:
		var cam_rig: CameraRig = _player.get_node_or_null("CameraRig") as CameraRig
		if cam_rig != null:
			cam_rig.add_trauma(0.55)


func _on_player_died(_player_id: int) -> void:
	if is_run_active:
		_finish_run(false)


func _finish_run(is_victory: bool) -> void:
	is_run_active = false
	_pending_level_ups = 0
	if _level_up_ui != null and _level_up_ui.is_open():
		_level_up_ui.close_panel()

	var kills: int = _enemy_pool.total_kills if _enemy_pool != null else 0
	var seq: String = "Base Gun"
	if _player != null and _player.get_trinket_loadout() != null:
		seq = _player.get_trinket_loadout().get_sequence_summary()

	var killer: String = _player.last_damage_source if _player != null else "Unknown"
	run_ended.emit(is_victory, elapsed_seconds, kills, player_level, seq)
	if _run_end_ui != null:
		_run_end_ui.show_end_screen(is_victory, elapsed_seconds, kills, player_level, seq, killer)


func restart_run() -> void:
	get_tree().paused = false
	if _run_end_ui != null:
		_run_end_ui.hide_screen()
	if _level_up_ui != null and _level_up_ui.is_open():
		_level_up_ui.close_panel()

	player_level = 1
	current_xp = 0
	xp_to_next_level = base_xp_required
	elapsed_seconds = 0.0
	_pending_level_ups = 0
	is_run_active = true

	if _enemy_pool != null:
		_enemy_pool.reset_pool()
	if _xp_pool != null:
		_xp_pool.reset_pool()
	if _health_pack_pool != null:
		_health_pack_pool.reset_pool()
	if _arena != null:
		_arena.reset_arena()
	if _vfx_pool != null:
		_vfx_pool.reset_pool()
	if _damage_number_pool != null:
		_damage_number_pool.reset_pool()
	if _authority != null:
		_authority.reset_for_new_run()
	if _player != null:
		_player.reset_for_new_run(_player_spawn_pos)

	xp_changed.emit(current_xp, xp_to_next_level, player_level)
	run_timer_updated.emit(0.0, run_target_seconds, 0)
	_emit_evolutions_ready()

	if not DisplayServer.get_name().contains("headless"):
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
