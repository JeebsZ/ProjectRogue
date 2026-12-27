extends SceneTree

## Headless QA test for Milestone 2:
## Verifies left-to-right trinket sequence orders, Explode chain boundaries, hard caps,
## drag-to-reorder loadout changes, and zero runtime node allocations.

var _main_instance: Node = null
var _tested: bool = false


func _initialize() -> void:
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		push_error("FAIL: Could not load res://scenes/main.tscn")
		quit(1)
		return
	_main_instance = main_packed.instantiate()
	root.add_child(_main_instance)


func _process(_delta: float) -> bool:
	if _tested or _main_instance == null:
		return false
	_tested = true

	var authority: CombatAuthority = _main_instance.get_node_or_null("CombatAuthority") as CombatAuthority
	var player: PlayerController = _main_instance.get_node_or_null("Player") as PlayerController
	var vfx_pool: VfxPool = _main_instance.get_node_or_null("VfxPool") as VfxPool
	if authority == null or player == null or vfx_pool == null:
		push_error("FAIL: Missing core nodes in main.tscn")
		quit(1)
		return true

	var pool: ProjectilePool = authority.projectile_pool
	var loadout: TrinketLoadout = player.get_trinket_loadout()
	var weapon_data: WeaponData = load("res://resources/weapons/starter_gun.tres") as WeaponData
	var t_twin: TrinketEffect = load("res://resources/trinkets/twin.tres") as TrinketEffect
	var t_enlarge: TrinketEffect = load("res://resources/trinkets/enlarge.tres") as TrinketEffect
	var t_zigzag: TrinketEffect = load("res://resources/trinkets/zigzag.tres") as TrinketEffect
	var t_explode: TrinketEffect = load("res://resources/trinkets/explode.tres") as TrinketEffect

	var node_count_start: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)

	# --- TEST 1: Twin -> Explode (2 shots that each explode, 0 child shots after explode) ---
	_clear_pools(pool, vfx_pool)
	loadout.slots = [t_twin, t_explode, null, null]
	var exp_before: int = authority.total_explosions
	authority.request_fire_projectile(1, Vector3(0.0, 2.0, 0.0), Vector3(0.0, 0.0, -1.0), weapon_data)
	if pool.active_count != 2:
		push_error("FAIL [Twin->Explode]: Expected 2 initial shots, got %d" % pool.active_count)
		quit(1)
		return true
	pool._physics_process(weapon_data.projectile_lifetime + 1.0)
	if authority.total_explosions != exp_before + 2 or pool.active_count != 0:
		push_error("FAIL [Twin->Explode]: Expected 2 explosions and 0 remaining shots, got exp=%d active=%d" % [
			authority.total_explosions - exp_before, pool.active_count
		])
		quit(1)
		return true

	# --- TEST 2: Explode -> Twin (1 shot whose BLAST splits into 2 explosions, 0 extra bullets) ---
	_clear_pools(pool, vfx_pool)
	loadout.set_slot(0, t_explode, 1, true)
	loadout.set_slot(1, t_twin, 1, true)
	loadout.set_slot(2, null, 1, true)
	loadout.set_slot(3, null, 1, true)
	exp_before = authority.total_explosions
	authority.request_fire_projectile(1, Vector3(0.0, 2.0, 0.0), Vector3(0.0, 0.0, -1.0), weapon_data)
	if pool.active_count != 1:
		push_error("FAIL [Explode->Twin]: Expected 1 initial shot, got %d" % pool.active_count)
		quit(1)
		return true
	pool._physics_process(weapon_data.projectile_lifetime + 1.0)
	if authority.total_explosions != exp_before + 1 or pool.active_count != 0 or vfx_pool.active_blast_count != 2:
		push_error("FAIL [Explode->Twin]: Expected 1 explosion splitting into 2 ActiveBlasts and 0 extra bullets, got exp=%d bullets=%d blasts=%d" % [
			authority.total_explosions - exp_before, pool.active_count, vfx_pool.active_blast_count
		])
		quit(1)
		return true

	# --- TEST 3: Explode -> Twin -> Zigzag in M1's 3-orb column ---
	_clear_pools(pool, vfx_pool)
	loadout.clear_all()
	loadout.set_slot(0, t_explode, 1, true)
	loadout.set_slot(1, t_twin, 1, true)
	loadout.set_slot(2, t_zigzag, 1, true)
	authority.request_fire_projectile(1, Vector3(0.0, 2.0, 0.0), Vector3(0.0, 0.0, -1.0), weapon_data, 0)
	if pool.active_count != 1:
		push_error("FAIL [Explode->Twin->Zigzag]: Expected 1 initial shot, got %d" % pool.active_count)
		quit(1)
		return true
	pool._physics_process(weapon_data.projectile_lifetime + 1.0)
	if pool.active_count != 0 or vfx_pool.active_blast_count != 2:
		push_error("FAIL [Explode->Twin->Zigzag]: Expected 2 zigzagging ActiveBlasts and 0 bullets, got bullets=%d blasts=%d" % [pool.active_count, vfx_pool.active_blast_count])
		quit(1)
		return true
	if vfx_pool._blast_zz_amp[0] <= 0.0 or vfx_pool._blast_zz_amp[1] <= 0.0:
		push_error("FAIL [Explode->Twin->Zigzag]: Split explosion halves missing zigzag amplitude")
		quit(1)
		return true

	# --- TEST 4: Cross-skill swap_slots (M1 slot 0 -> M2 slot 3) ---
	loadout.swap_slots(0, 3)
	if loadout.slots[3] != t_explode or loadout.slots[0] != null:
		push_error("FAIL [Reorder]: swap_slots(0, 3) did not move Explode from M1 to M2")
		quit(1)
		return true

	# --- TEST 5: Explode -> Enlarge (explosion gradually grows larger) ---
	_clear_pools(pool, vfx_pool)
	loadout.set_slot(0, t_explode, 1, true)
	loadout.set_slot(1, t_enlarge, 1, true)
	loadout.set_slot(2, null, 1, true)
	loadout.set_slot(3, null, 1, true)
	authority.request_fire_projectile(1, Vector3(0.0, 2.0, 0.0), Vector3(0.0, 0.0, -1.0), weapon_data)
	pool._physics_process(weapon_data.projectile_lifetime + 1.0)
	var found_swelling: bool = false
	for idx: int in range(vfx_pool.active_count):
		if vfx_pool._is_swelling[idx] == 1:
			found_swelling = true
			break
	if vfx_pool.active_count <= 0 or not found_swelling:
		push_error("FAIL [Explode->Enlarge]: Expected swelling explosion in VfxPool")
		quit(1)
		return true

	# --- TEST 6: Explode -> Zigzag (dragging zigzagging explosion with reduced & decaying damage) ---
	_clear_pools(pool, vfx_pool)
	loadout.set_slot(0, t_explode, 1, true)
	loadout.set_slot(1, t_zigzag, 1, true)
	loadout.set_slot(2, null, 1, true)
	loadout.set_slot(3, null, 1, true)
	authority.request_fire_projectile(1, Vector3(0.0, 2.0, 0.0), Vector3(0.0, 0.0, -1.0), weapon_data)
	pool._physics_process(weapon_data.projectile_lifetime + 1.0)
	if vfx_pool.active_blast_count != 1 or vfx_pool._blast_zz_amp[0] <= 0.0:
		push_error("FAIL [Explode->Zigzag]: Expected dragging zigzag ActiveBlast in VfxPool")
		quit(1)
		return true
	var drag_start_dmg: float = authority.last_resolved_blast_damage
	vfx_pool._process(0.15)
	var drag_mid_dmg: float = authority.last_resolved_blast_damage
	vfx_pool._process(0.35)
	var drag_late_dmg: float = authority.last_resolved_blast_damage
	if drag_late_dmg >= drag_start_dmg or drag_mid_dmg > drag_start_dmg:
		push_error("FAIL [DragDamageDecay]: Expected dragging explosion damage to decrease over travel (%s -> %s -> %s)" % [drag_start_dmg, drag_mid_dmg, drag_late_dmg])
		quit(1)
		return true

	# --- TEST 6B: Explosion knockback pushes the Player ---
	player.velocity = Vector3.ZERO
	authority._apply_blast_impulse_and_damage(1, player.global_position + Vector3(0.0, 0.2, 0.8), 4.0, 12.0, 13.0, 0.55)
	if player.velocity.length() <= 1.0:
		push_error("FAIL [Knockback]: Expected explosion to apply knockback to Player, got vel=%s" % player.velocity)
		quit(1)
		return true

	# --- TEST 7: Slot ON/OFF toggle & Vampire Survivors duplicate evolution ---
	_clear_pools(pool, vfx_pool)
	loadout.set_slot(0, t_twin, 1, false) # Disabled!
	loadout.set_slot(1, null, 1, true)
	authority.request_fire_projectile(1, Vector3(0.0, 2.0, 0.0), Vector3(0.0, 0.0, -1.0), weapon_data)
	if pool.active_count != 1:
		push_error("FAIL [ToggleOff]: Expected 1 shot when Twin is OFF, got %d" % pool.active_count)
		quit(1)
		return true

	loadout.set_slot_enabled(0, true)
	var cur_lv: int = 1
	for step_i: int in range(9):
		cur_lv = loadout.add_or_upgrade_trinket(t_twin)
	if cur_lv != 9:
		push_error("FAIL [EvolutionCap]: Expected duplicate Twin pickups to cap at Lv.9 before Recipe Evolution, got %d" % cur_lv)
		quit(1)
		return true
	# Evolve to Lv.10 directly and verify evolved 4-way split!
	cur_lv = loadout.upgrade_slot(0, false, false)
	if cur_lv != 10 or not t_twin.is_evolved(cur_lv):
		push_error("FAIL [Evolution]: Expected Twin to evolve at Lv.10, got %d" % cur_lv)
		quit(1)
		return true
	_clear_pools(pool, vfx_pool)
	authority.request_fire_projectile(1, Vector3(0.0, 2.0, 0.0), Vector3(0.0, 0.0, -1.0), weapon_data)
	if pool.active_count != 4:
		push_error("FAIL [EvolvedTwin]: Expected 4 shots from evolved Twin (Lv.10), got %d" % pool.active_count)
		quit(1)
		return true

	# --- TEST 8: Hard cap enforcement (4x Twin = 16+, capped if max_projectiles_per_attack = 6) ---
	_clear_pools(pool, vfx_pool)
	var capped_weapon: WeaponData = weapon_data.duplicate() as WeaponData
	capped_weapon.max_projectiles_per_attack = 6
	loadout.set_slot(0, t_twin, 1, true)
	loadout.set_slot(1, t_twin, 1, true)
	loadout.set_slot(2, t_twin, 1, true)
	loadout.set_slot(3, t_twin, 1, true)
	authority.request_fire_projectile(1, Vector3(0.0, 2.0, 0.0), Vector3(0.0, 0.0, -1.0), capped_weapon)
	if pool.active_count > 6:
		push_error("FAIL [HardCap]: Expected <= 6 projectiles, got %d" % pool.active_count)
		quit(1)
		return true

	var node_count_end: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var orphans: float = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	if node_count_end != node_count_start:
		push_error("FAIL [Memory]: Node count changed during trinket sequence tests (%s -> %s)" % [node_count_start, node_count_end])
		quit(1)
		return true

	print("PASS: Milestone 2 trinket order, dynamic explode, toggle, evolution, hard-cap & zero-allocation tests succeeded (nodes_delta=0, orphans=%d)." % int(orphans))
	_main_instance.free()
	quit(0)
	return true


func _clear_pools(pool: ProjectilePool, vfx_pool: VfxPool) -> void:
	pool.active_count = 0
	vfx_pool.active_count = 0
	vfx_pool.active_blast_count = 0
