extends SceneTree

## Headless QA test for Milestone 3:
## Verifies CharacterData (100 base HP), empty starting loadout, 300-enemy zero-allocation pooling,
## XP drop/collection -> Level-Up pick, Death -> Restart, and Victory win condition.

var _main_instance: Node = null
var _tested: bool = false
var _last_end_victory: bool = false
var _end_count: int = 0


func _initialize() -> void:
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		push_error("FAIL: Could not load res://scenes/main.tscn")
		quit(1)
		return
	_main_instance = main_packed.instantiate()
	root.add_child(_main_instance)


func _on_run_ended(is_victory: bool, _elapsed: float, _kills: int, _lvl: int, _seq: String) -> void:
	_last_end_victory = is_victory
	_end_count += 1


func _process(_delta: float) -> bool:
	if _tested or _main_instance == null:
		return false
	_tested = true

	var player: PlayerController = _main_instance.get_node_or_null("Player") as PlayerController
	var enemy_pool: EnemyPool = _main_instance.get_node_or_null("EnemyPool") as EnemyPool
	var xp_pool: XpPool = _main_instance.get_node_or_null("XpPool") as XpPool
	var run_mgr: RunManager = _main_instance.get_node_or_null("RunManager") as RunManager
	if player == null or enemy_pool == null or xp_pool == null or run_mgr == null:
		push_error("FAIL: Missing Milestone 3 nodes in main.tscn")
		quit(1)
		return true

	run_mgr.run_ended.connect(_on_run_ended)

	# 1. Verify 100 base HP from CharacterData and empty starting trinket slots.
	if not is_equal_approx(player.max_health, 100.0) or not is_equal_approx(player.current_health, 100.0):
		push_error("FAIL [HP]: Expected 100/100 base HP, got %s/%s" % [player.current_health, player.max_health])
		quit(1)
		return true

	var loadout: TrinketLoadout = player.get_trinket_loadout()
	for i: int in range(loadout.unlocked_slots):
		if loadout.slots[i] != null:
			push_error("FAIL [StartLoadout]: Expected empty starting trinket slot %d" % i)
			quit(1)
			return true

	# 2. Stress-spawn 300 pooled enemies (GDD target!) with zero node creation.
	var swarmer: EnemyData = load("res://resources/enemies/swarmer.tres") as EnemyData
	enemy_pool.reset_pool()
	var nodes_before: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	for i: int in range(300):
		enemy_pool.spawn_enemy(swarmer, Vector3(float(i % 20) - 10.0, 0.0, -15.0))
	var nodes_after: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	if enemy_pool.active_count != 300 or nodes_after != nodes_before:
		push_error("FAIL [300Enemies]: Expected 300 pooled enemies with 0 node delta, got count=%d delta=%s" % [
			enemy_pool.active_count, nodes_after - nodes_before
		])
		quit(1)
		return true

	# 3. Kill enemy -> drops XP gem -> collect XP -> level up!
	enemy_pool.damage_enemy(0, 999.0)
	if enemy_pool.active_count != 299 or enemy_pool.total_kills != 1 or xp_pool.active_count < 1:
		push_error("FAIL [KillXP]: Expected kill=1 and xp gem spawned, got kills=%d gems=%d" % [
			enemy_pool.total_kills, xp_pool.active_count
		])
		quit(1)
		return true

	run_mgr.add_xp(100)
	if run_mgr.player_level < 2:
		push_error("FAIL [LevelUp]: Expected player_level >= 2 after 100 XP, got %d" % run_mgr.player_level)
		quit(1)
		return true

	# 3B. Verify HealthPackPool drops and heals injured player cleanly.
	var hp_pool: HealthPackPool = _main_instance.get_node_or_null("HealthPackPool") as HealthPackPool
	if hp_pool == null:
		push_error("FAIL [HealthPack]: HealthPackPool missing in main.tscn")
		quit(1)
		return true
	player.take_damage(30.0)
	hp_pool.spawn_pack(player.global_position, 20.0)
	hp_pool._process(0.05)
	if not is_equal_approx(player.current_health, 90.0) or hp_pool.active_count != 0:
		push_error("FAIL [HealthPack]: Expected heal 70->90 and pack consumed, got hp=%s packs=%d" % [player.current_health, hp_pool.active_count])
		quit(1)
		return true
	player._hit_invuln_timer = 0.0

	# 3B2. Verify Rare Power-Ups: Nuke (Kill All) & Vacuum (Global XP Pull) with zero allocations!
	enemy_pool.reset_pool()
	xp_pool.reset_pool()
	enemy_pool.spawn_enemy(swarmer, Vector3(15.0, 0.0, 0.0), 0)
	enemy_pool.spawn_enemy(swarmer, Vector3(-15.0, 0.0, 0.0), 0)
	hp_pool.spawn_powerup(player.global_position, HealthPackPool.PickupType.NUKE)
	hp_pool._process(0.05)
	if enemy_pool.active_count != 0 or xp_pool.active_count < 2:
		push_error("FAIL [NukePowerup]: Expected 0 enemies & >=2 XP gems after Nuke, got enemies=%d gems=%d" % [enemy_pool.active_count, xp_pool.active_count])
		quit(1)
		return true
	hp_pool.spawn_powerup(player.global_position, HealthPackPool.PickupType.VACUUM)
	hp_pool._process(0.05)
	if xp_pool._vacuumed[0] != 1:
		push_error("FAIL [VacuumPowerup]: Expected XP gems to be marked vacuumed after Vacuum pickup")
		quit(1)
		return true

	# 3C. Verify PlayerAugment (Vitality & Armor) upgrades player stats without consuming sequence slots.
	var vit: PlayerAugment = load("res://resources/augments/vitality.tres") as PlayerAugment
	var arm: PlayerAugment = load("res://resources/augments/armor.tres") as PlayerAugment
	player.apply_player_augment(vit)
	player.apply_player_augment(arm)
	if player.max_health <= 100.0 or player.armor_damage_reduction <= 0.0:
		push_error("FAIL [PlayerAugment]: Expected max_health > 100 and armor > 0")
		quit(1)
		return true

	# 4. Death -> Defeat screen -> Restart cleanly restores 100 HP, clears pools, ground fire/poison zones & scaling!
	var authority: CombatAuthority = _main_instance.get_node_or_null("CombatAuthority") as CombatAuthority
	var arena: HoloArenaController = _main_instance.get_node_or_null("Arena") as HoloArenaController
	if authority == null or arena == null:
		push_error("FAIL: Missing CombatAuthority or Arena in main.tscn")
		quit(1)
		return true

	# Spawn active Molotov Fire + Poison Cloud ground zones and switch to slippery Frost Spire before dying.
	authority.spawn_hazard_zone(2, Vector3(2.0, 0.0, 2.0), 4.0, 5.0, 12.0)
	authority.spawn_hazard_zone(1, Vector3(-2.0, 0.0, 2.0), 4.0, 5.0, 8.0)
	arena._apply_biome_immediate(1) # Frost Spire: slippery ice!
	if player.floor_traction_multiplier >= 0.5 or authority.get_active_hazard_zone_count() != 2:
		push_error("FAIL [Biome/Hazards]: Expected Frost Spire slip (<0.5) and 2 hazard zones, got traction=%s hz=%d" % [
			player.floor_traction_multiplier, authority.get_active_hazard_zone_count()
		])
		quit(1)
		return true

	player.take_damage(200.0, Vector3.ZERO, "Falling Icicle")
	if _end_count != 1 or _last_end_victory != false or player.last_damage_source != "Falling Icicle":
		push_error("FAIL [Death]: Expected defeat run_ended signal and killer='Falling Icicle', got '%s'" % player.last_damage_source)
		quit(1)
		return true

	run_mgr.restart_run()
	if (
		not is_equal_approx(player.current_health, 100.0)
		or not is_equal_approx(player.max_health, 100.0)
		or player.last_damage_source != "Unknown"
		or player.armor_damage_reduction > 0.0
		or not is_equal_approx(player.floor_traction_multiplier, 1.0)
		or authority.get_active_hazard_zone_count() != 0
		or authority.get_active_echo_count() != 0
		or enemy_pool.active_count != 0
		or xp_pool.active_count != 0
		or run_mgr.player_level != 1
	):
		push_error("FAIL [Restart]: Clean restart did not reset state, ground hazards, or scaling properly")
		quit(1)
		return true

	# 4B. Verify Sky-Hooker Elite spawns cleanly with zero allocations and ring hazard damages grounded mobs.
	var hooker_data: EnemyData = load("res://resources/enemies/sky_hooker.tres") as EnemyData
	if hooker_data == null or not hooker_data.has_aerial_hook:
		push_error("FAIL [SkyHooker]: Missing or misconfigured sky_hooker.tres")
		quit(1)
		return true
	var nodes_before_h: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	enemy_pool.spawn_enemy(hooker_data, Vector3(10.0, 0.0, 0.0), 0)
	var ring_hits: int = enemy_pool.apply_ring_damage(8.0, 12.0, 15.0, 10.0)
	var nodes_after_h: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	if ring_hits != 1 or nodes_after_h != nodes_before_h:
		push_error("FAIL [SkyHooker/Ring]: Expected 1 ring hit & 0 node delta, got hits=%d delta=%s" % [ring_hits, nodes_after_h - nodes_before_h])
		quit(1)
		return true
	enemy_pool.reset_pool()

	# 4C. Verify weaponized Shift Sprint: Ignite + Twin spawns 2 parallel fire lines & Explode drops mini-landmines, cleared on restart!
	var ign_tr: TrinketEffect = load("res://resources/trinkets/ignite.tres") as TrinketEffect
	var twin_tr: TrinketEffect = load("res://resources/trinkets/twin.tres") as TrinketEffect
	var exp_tr: TrinketEffect = load("res://resources/trinkets/explode.tres") as TrinketEffect
	loadout.set_slot(TrinketLoadout.SkillIndex.SHIFT * 3 + 0, ign_tr)
	loadout.set_slot(TrinketLoadout.SkillIndex.SHIFT * 3 + 1, twin_tr)
	loadout.set_slot(TrinketLoadout.SkillIndex.SHIFT * 3 + 2, exp_tr)
	player.velocity = Vector3(0.0, 0.0, -12.0)
	player._is_sprinting = true
	player._step_sprint_augments(0.2)
	if authority.get_active_hazard_zone_count() < 2 or authority.get_active_landmine_count() < 2:
		push_error("FAIL [ShiftSprint]: Expected >=2 fire trails and >=2 landmines from Ignite+Twin+Explode, got hz=%d mines=%d" % [
			authority.get_active_hazard_zone_count(), authority.get_active_landmine_count()
		])
		quit(1)
		return true
	run_mgr.restart_run()
	if authority.get_active_hazard_zone_count() != 0 or authority.get_active_landmine_count() != 0:
		push_error("FAIL [ShiftSprintReset]: Restart did not clear sprint fire trails / landmines")
		quit(1)
		return true

	# 4D. Verify Path 1 (Augment Lv.9 + Trinket Lv.1+) & Path 2 (Augment Lv.9 + Augment Lv.9 Fusion) priority & 2->1 merge!
	var vtx_tr: TrinketEffect = load("res://resources/trinkets/vortex.tres") as TrinketEffect
	var band_tr: PlayerAugment = load("res://resources/augments/m2_stack.tres") as PlayerAugment
	loadout.set_slot(0, exp_tr, 9, true)
	loadout.set_slot(1, vtx_tr, 9, true)
	player.apply_player_augment(band_tr) # Lv.1 owned Bandolier (does NOT need to be maxed!)
	var ready_evos: Array[EvolutionRecipe] = run_mgr.get_ready_evolution_recipes()
	if ready_evos.size() < 2 or not ready_evos[0].is_fusion:
		push_error("FAIL [EvoFusion]: Expected >=2 ready recipes with Fusion prioritized first, got count=%d" % ready_evos.size())
		quit(1)
		return true
	if not run_mgr.apply_evolution_recipe(ready_evos[0]):
		push_error("FAIL [EvoFusion]: Failed to apply Fusion recipe")
		quit(1)
		return true
	# Slot 1 must be freed (null) while M1 active augments still contain BOTH Explode & Vortex at Lv.10!
	var m1_augs: Array[TrinketEffect] = loadout.get_skill_augments(TrinketLoadout.SkillIndex.M1)
	var non_null_m1: int = 0
	for a: TrinketEffect in m1_augs:
		if a != null:
			non_null_m1 += 1
	if loadout.slots[1] != null or loadout.get_slot_level(0) != 10 or non_null_m1 < 2:
		push_error("FAIL [EvoFusionMerge]: Expected freed slot[1], Lv.10 slot[0], and 2 active effects in M1")
		quit(1)
		return true
	run_mgr.restart_run()

	# 5. Endless mode continues past 45 mins; disabling endless_mode triggers Victory at target.
	run_mgr.elapsed_seconds = run_mgr.run_target_seconds + 60.0
	run_mgr._process(0.1)
	if _end_count != 1:
		push_error("FAIL [Endless]: Endless mode should not stop at run_target_seconds")
		quit(1)
		return true

	run_mgr.endless_mode = false
	run_mgr._process(0.1)
	if _end_count != 2 or _last_end_victory != true:
		push_error("FAIL [Victory]: Expected victory run_ended signal when endless_mode=false")
		quit(1)
		return true

	var orphans: float = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	print("PASS: Milestone 3 300-enemy pool, 100-HP CharacterData, XP/LevelUp, Death/Win & Restart tests succeeded (nodes_delta=0, orphans=%d)." % int(orphans))
	_main_instance.free()
	quit(0)
	return true
