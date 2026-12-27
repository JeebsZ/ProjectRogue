class_name DebugSandboxUI
extends CanvasLayer

## Press [F1] anytime to open the Developer Sandbox / Combo Tester!
## Lets you grant Lv.9 Augments, Character Trinkets, God Mode, Biomes, and Test Mobs instantly
## without playing 45 minutes. Uncheck `enabled` in the Inspector before release builds.

@export var enabled: bool = true
@export var player_path: NodePath = NodePath("../Player")
@export var run_manager_path: NodePath = NodePath("../RunManager")
@export var enemy_pool_path: NodePath = NodePath("../EnemyPool")
@export var arena_path: NodePath = NodePath("../Arena")
@export var hud_path: NodePath = NodePath("../HUD")

var _player: PlayerController = null
var _run_manager: RunManager = null
var _enemy_pool: EnemyPool = null
var _arena: HoloArenaController = null
var _hud: MilestoneHUD = null

var _is_open: bool = false
var _instant_lv9: bool = true
var _pause_when_open: bool = false

var _panel: PanelContainer = null
var _god_btn: CheckButton = null
var _lv9_btn: CheckButton = null
var _pause_btn: CheckButton = null
var _status_label: Label = null
var _aug_grid: GridContainer = null
var _trinket_grid: GridContainer = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_player = get_node_or_null(player_path) as PlayerController
	_run_manager = get_node_or_null(run_manager_path) as RunManager
	_enemy_pool = get_node_or_null(enemy_pool_path) as EnemyPool
	_arena = get_node_or_null(arena_path) as HoloArenaController
	_hud = get_node_or_null(hud_path) as MilestoneHUD
	_build_ui()
	_populate_item_buttons()


func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.physical_keycode == KEY_F1:
			set_open(not _is_open)
			get_viewport().set_input_as_handled()


func set_open(open: bool) -> void:
	_is_open = open and enabled
	if _panel != null:
		_panel.visible = _is_open

	var is_multiplayer: bool = multiplayer != null and multiplayer.get_peers().size() > 0
	if _is_open:
		if not DisplayServer.get_name().contains("headless"):
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		if _pause_when_open and not is_multiplayer:
			get_tree().paused = true
	else:
		if _pause_when_open:
			get_tree().paused = false
		var focused: Control = get_viewport().gui_get_focus_owner()
		if focused != null:
			focused.release_focus()
		if not DisplayServer.get_name().contains("headless"):
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.name = "SandboxPanel"
	_panel.visible = false
	_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_panel.offset_left = -450.0
	_panel.offset_top = 14.0
	_panel.offset_right = -14.0
	_panel.offset_bottom = 520.0

	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.07, 0.11, 0.94)
	st.border_width_left = 2
	st.border_width_top = 2
	st.border_width_right = 2
	st.border_width_bottom = 2
	st.border_color = Color(0.28, 0.92, 1.0, 0.92)
	st.corner_radius_top_left = 10
	st.corner_radius_top_right = 10
	st.corner_radius_bottom_left = 10
	st.corner_radius_bottom_right = 10
	_panel.add_theme_stylebox_override("panel", st)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 12)
	_panel.add_child(margin)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	margin.add_child(vb)

	# Header
	var header: Label = Label.new()
	header.text = "DEV SANDBOX & COMBO TESTER ([F1] Close)"
	header.add_theme_font_size_override("font_size", 15)
	header.modulate = Color(0.35, 0.95, 1.0, 1.0)
	vb.add_child(header)

	# Row 1: Toggles (God Mode, Instant Lv.9, Pause)
	var toggle_row: HBoxContainer = HBoxContainer.new()
	toggle_row.add_theme_constant_override("separation", 8)
	vb.add_child(toggle_row)

	_god_btn = CheckButton.new()
	_god_btn.text = "God Mode"
	_god_btn.focus_mode = Control.FOCUS_NONE
	_god_btn.toggled.connect(func(on: bool) -> void:
		if _player != null:
			_player.god_mode = on
		_set_status("God Mode: %s" % ("ON" if on else "OFF"))
	)
	toggle_row.add_child(_god_btn)

	_lv9_btn = CheckButton.new()
	_lv9_btn.text = "Grant Lv.9"
	_lv9_btn.button_pressed = true
	_lv9_btn.focus_mode = Control.FOCUS_NONE
	_lv9_btn.toggled.connect(func(on: bool) -> void: _instant_lv9 = on)
	toggle_row.add_child(_lv9_btn)

	_pause_btn = CheckButton.new()
	_pause_btn.text = "Pause"
	_pause_btn.button_pressed = false
	_pause_btn.focus_mode = Control.FOCUS_NONE
	_pause_btn.toggled.connect(func(on: bool) -> void:
		_pause_when_open = on
		if _is_open:
			get_tree().paused = on
	)
	toggle_row.add_child(_pause_btn)

	# Row 2: Quick Action Buttons
	var quick_row: GridContainer = GridContainer.new()
	quick_row.columns = 2
	quick_row.add_theme_constant_override("h_separation", 6)
	quick_row.add_theme_constant_override("v_separation", 6)
	vb.add_child(quick_row)

	quick_row.add_child(_make_btn("Max All Slotted -> Lv.9", Color(1.0, 0.85, 0.3, 1.0), _on_max_all_slotted))
	quick_row.add_child(_make_btn("Grant All Trinkets (Lv.1)", Color(0.45, 0.95, 0.55, 1.0), _on_grant_all_trinkets))
	quick_row.add_child(_make_btn("Open [TAB] Evolutions", Color(0.95, 0.45, 1.0, 1.0), _on_open_evolutions))
	quick_row.add_child(_make_btn("Clear All Slots", Color(1.0, 0.42, 0.42, 1.0), _on_clear_slots))

	# Section: Augments (Weapon/Skill Orbs)
	var aug_lbl: Label = Label.new()
	aug_lbl.text = "AUGMENTS (Click to add/upgrade; check 'Grant Lv.9' for instant max)"
	aug_lbl.add_theme_font_size_override("font_size", 11)
	aug_lbl.modulate = Color(0.8, 0.86, 0.95, 1.0)
	vb.add_child(aug_lbl)

	_aug_grid = GridContainer.new()
	_aug_grid.columns = 4
	_aug_grid.add_theme_constant_override("h_separation", 5)
	_aug_grid.add_theme_constant_override("v_separation", 5)
	vb.add_child(_aug_grid)

	# Section: Character Trinkets (Passives)
	var tr_lbl: Label = Label.new()
	tr_lbl.text = "CHARACTER TRINKETS (+1 Lv each — needed at Lv.1+ for Path 1 Evolutions)"
	tr_lbl.add_theme_font_size_override("font_size", 11)
	tr_lbl.modulate = Color(0.8, 0.86, 0.95, 1.0)
	vb.add_child(tr_lbl)

	_trinket_grid = GridContainer.new()
	_trinket_grid.columns = 3
	_trinket_grid.add_theme_constant_override("h_separation", 5)
	_trinket_grid.add_theme_constant_override("v_separation", 5)
	vb.add_child(_trinket_grid)

	# Section: Arena & Mobs
	var mob_lbl: Label = Label.new()
	mob_lbl.text = "ARENA & MOB TESTING"
	mob_lbl.add_theme_font_size_override("font_size", 11)
	mob_lbl.modulate = Color(0.8, 0.86, 0.95, 1.0)
	vb.add_child(mob_lbl)

	var mob_row: GridContainer = GridContainer.new()
	mob_row.columns = 2
	mob_row.add_theme_constant_override("h_separation", 6)
	mob_row.add_theme_constant_override("v_separation", 6)
	vb.add_child(mob_row)

	mob_row.add_child(_make_btn("Shift Next Biome [B]", Color(0.35, 0.88, 1.0, 1.0), _on_next_biome))
	mob_row.add_child(_make_btn("+1 Level Up Picker", Color(1.0, 0.9, 0.4, 1.0), _on_trigger_level_up))
	mob_row.add_child(_make_btn("Spawn 20 Test Mobs", Color(1.0, 0.55, 0.25, 1.0), _on_spawn_pack))
	mob_row.add_child(_make_btn("Spawn Sky-Hooker Elite", Color(0.9, 0.35, 1.0, 1.0), _on_spawn_hooker))
	mob_row.add_child(_make_btn("Kill All Mobs", Color(0.75, 0.78, 0.85, 1.0), _on_kill_all_mobs))
	mob_row.add_child(_make_btn("Full Heal (100%)", Color(0.3, 1.0, 0.5, 1.0), _on_full_heal))

	_status_label = Label.new()
	_status_label.text = "Ready — press [F1] anytime to toggle sandbox."
	_status_label.add_theme_font_size_override("font_size", 11)
	_status_label.modulate = Color(0.7, 0.95, 0.78, 1.0)
	vb.add_child(_status_label)

	add_child(_panel)


func _make_btn(text: String, tint: Color, cb: Callable) -> Button:
	var btn: Button = Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 12)
	btn.modulate = tint
	btn.pressed.connect(cb)
	return btn


func _populate_item_buttons() -> void:
	if _run_manager == null:
		return
	for tr: TrinketEffect in _run_manager.available_trinkets:
		if tr == null:
			continue
		if tr is PlayerAugment:
			var aug_tr: PlayerAugment = tr as PlayerAugment
			_trinket_grid.add_child(_make_btn(aug_tr.display_name, aug_tr.accent_color.lightened(0.25), _on_grant_trinket.bind(aug_tr)))
		else:
			_aug_grid.add_child(_make_btn(tr.display_name, tr.accent_color.lightened(0.25), _on_grant_augment.bind(tr)))


func _set_status(msg: String) -> void:
	if _status_label != null:
		_status_label.text = msg


func _on_grant_augment(aug: TrinketEffect) -> void:
	if _player == null or aug == null:
		return
	var loadout: TrinketLoadout = _player.get_trinket_loadout()
	if loadout == null:
		return
	var idx: int = loadout.find_slot_by_id(aug.trinket_id)
	if idx < 0:
		loadout.add_or_upgrade_trinket(aug)
		idx = loadout.find_slot_by_id(aug.trinket_id)
	if idx >= 0:
		if _instant_lv9:
			loadout.set_slot(idx, aug, 9, true)
		else:
			loadout.upgrade_slot(idx, false, true)
		if _run_manager != null:
			_run_manager._emit_evolutions_ready()
		_set_status("Granted %s (Lv.%d)!" % [aug.display_name, loadout.get_slot_level(idx)])
	else:
		_set_status("All 12 orb slots are full! Clear or fuse first.")


func _on_grant_trinket(tr: PlayerAugment) -> void:
	if _player == null or tr == null:
		return
	var lv: int = _player.apply_player_augment(tr)
	if _run_manager != null:
		_run_manager._emit_evolutions_ready()
	_set_status("Granted Trinket: %s (Lv.%d)" % [tr.display_name, lv])


func _on_max_all_slotted() -> void:
	if _player == null:
		return
	var loadout: TrinketLoadout = _player.get_trinket_loadout()
	if loadout == null:
		return
	var count: int = 0
	for i: int in range(TrinketLoadout.TOTAL_SLOTS):
		if loadout.slots[i] != null and loadout.get_slot_evolution(i) == null:
			loadout.set_slot(i, loadout.slots[i], 9, loadout.is_slot_enabled(i))
			count += 1
	if _run_manager != null:
		_run_manager._emit_evolutions_ready()
	_set_status("Maxed %d slotted Augments to Lv.9! Press [TAB] to Evolve/Fuse." % count)


func _on_grant_all_trinkets() -> void:
	if _player == null or _run_manager == null:
		return
	var granted: int = 0
	for tr: TrinketEffect in _run_manager.available_trinkets:
		if tr is PlayerAugment:
			var aug_tr: PlayerAugment = tr as PlayerAugment
			if _player.get_augment_level(aug_tr.trinket_id) == 0:
				_player.apply_player_augment(aug_tr)
				granted += 1
	_run_manager._emit_evolutions_ready()
	_set_status("Granted %d Character Trinkets (Lv.1)! Path 1 Evolutions unlocked." % granted)


func _on_open_evolutions() -> void:
	set_open(false)
	if _hud != null:
		var bar: TrinketBarUI = _hud.get_node_or_null("TrinketBar") as TrinketBarUI
		if bar != null:
			bar.set_reorder_open(true)


func _on_clear_slots() -> void:
	if _player != null and _player.get_trinket_loadout() != null:
		_player.get_trinket_loadout().clear_all()
	if _run_manager != null:
		_run_manager._emit_evolutions_ready()
	_set_status("Cleared all 12 Augment slots.")


func _on_next_biome() -> void:
	if _arena != null:
		_arena.trigger_next_biome_shift()
		_set_status("Shifting to next biome...")


func _on_trigger_level_up() -> void:
	if _run_manager != null:
		set_open(false)
		_run_manager.add_xp(_run_manager.xp_to_next_level)


func _on_spawn_pack() -> void:
	if _enemy_pool == null or _player == null or _enemy_pool.enemy_types.is_empty():
		return
	var swarmer: EnemyData = _enemy_pool.enemy_types[0]
	for i: int in range(20):
		var ang: float = (TAU / 20.0) * float(i)
		var pos: Vector3 = _player.global_position + Vector3(cos(ang) * 14.0, 0.0, sin(ang) * 14.0)
		_enemy_pool.spawn_enemy(swarmer, pos)
	_set_status("Spawned 20 test mobs around you!")


func _on_spawn_hooker() -> void:
	if _enemy_pool == null or _player == null:
		return
	var hooker: EnemyData = load("res://resources/enemies/sky_hooker.tres") as EnemyData
	if hooker != null:
		var pos: Vector3 = _player.global_position + Vector3(0.0, 0.0, -14.0)
		_enemy_pool.spawn_enemy(hooker, pos, 0)
		_set_status("Spawned Sky-Hooker Elite 14m ahead! Jump to test its aerial hook.")


func _on_kill_all_mobs() -> void:
	if _enemy_pool != null:
		_enemy_pool.active_count = 0
		if _enemy_pool._multimesh != null:
			_enemy_pool._multimesh.visible_instance_count = 0
		_set_status("Cleared all active mobs.")


func _on_full_heal() -> void:
	if _player != null:
		_player.heal(_player.max_health)
		_set_status("Healed to full HP!")
