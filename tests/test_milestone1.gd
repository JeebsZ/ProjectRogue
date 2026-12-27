extends SceneTree

## Headless smoke & pool verification test for Milestone 1.
## Run with:
##   Godot_v4.7.2-stable_win64_console.exe --headless --path "c:\GAMEDEV\RoguelikeProject" --script "res://tests/test_milestone1.gd"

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
	if authority == null or authority.projectile_pool == null:
		push_error("FAIL: CombatAuthority or ProjectilePool missing in main.tscn")
		quit(1)
		return true

	var pool: ProjectilePool = authority.projectile_pool
	var player: PlayerController = _main_instance.get_node_or_null("Player") as PlayerController
	if player != null and player.get_trinket_loadout() != null:
		player.get_trinket_loadout().slots = [null, null, null, null]
	pool.active_count = 0
	var weapon_data: WeaponData = load("res://resources/weapons/starter_gun.tres") as WeaponData
	if weapon_data == null:
		push_error("FAIL: Could not load res://resources/weapons/starter_gun.tres")
		quit(1)
		return true

	# Stress-spawn 500 projectiles to verify GDD capacity target with zero node creation.
	var active_before: int = pool.active_count
	var node_count_before: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var spawned_count: int = 0
	for i: int in range(500):
		if authority.request_fire_projectile(1, Vector3(0.0, 2.0, 0.0), Vector3(0.0, 0.0, -1.0), weapon_data):
			spawned_count += 1

	var node_count_after: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var orphans: float = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)

	if spawned_count != 500 or pool.active_count != active_before + 500:
		push_error("FAIL: Expected %d pooled projectiles, got spawned=%d active=%d" % [active_before + 500, spawned_count, pool.active_count])
		quit(1)
		return true

	if node_count_after != node_count_before:
		push_error("FAIL: Node count changed during projectile spawn (before=%s after=%s)" % [node_count_before, node_count_after])
		quit(1)
		return true

	# Step physics briefly to verify simulated gravity drop lowers bullet vertical velocity.
	var initial_vy: float = pool._velocities[active_before].y
	pool._physics_process(0.1)
	if pool._velocities[active_before].y >= initial_vy:
		push_error("FAIL: Expected simulated gravity drop to lower bullet Y velocity (before=%s after=%s)" % [initial_vy, pool._velocities[active_before].y])
		quit(1)
		return true

	# Simulate expiration beyond projectile_lifetime to verify pool reclaims all slots cleanly.
	pool._physics_process(weapon_data.projectile_lifetime + 0.5)
	if pool.active_count != 0:
		push_error("FAIL: Expected pool active_count == 0 after expiration, got %d" % pool.active_count)
		quit(1)
		return true

	# Verify pooled jump/land dust VFX spawns and expires with zero node allocations.
	var vfx_pool: VfxPool = _main_instance.get_node_or_null("VfxPool") as VfxPool
	var jump_dust: DustBurstConfig = load("res://resources/vfx/jump_dust.tres") as DustBurstConfig
	if vfx_pool == null or jump_dust == null:
		push_error("FAIL: VfxPool or jump_dust.tres missing")
		quit(1)
		return true

	vfx_pool.active_count = 0
	var vfx_nodes_before: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var puffs_spawned: int = vfx_pool.spawn_dust_ring(Vector3.ZERO, jump_dust)
	var vfx_nodes_after: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	if puffs_spawned != jump_dust.puff_count or vfx_pool.active_count != jump_dust.puff_count or vfx_nodes_after != vfx_nodes_before:
		push_error("FAIL: VfxPool dust ring check failed (spawned=%d active=%d)" % [puffs_spawned, vfx_pool.active_count])
		quit(1)
		return true

	vfx_pool._process(jump_dust.lifetime + 0.5)
	if vfx_pool.active_count != 0:
		push_error("FAIL: Expected VfxPool active_count == 0 after expiration, got %d" % vfx_pool.active_count)
		quit(1)
		return true

	print("PASS: Milestone 1 smoke, 500-projectile pool, and jump/land VFX pool test succeeded (nodes_delta=0, orphans=%d)." % int(orphans))
	_main_instance.free()
	quit(0)
	return true
