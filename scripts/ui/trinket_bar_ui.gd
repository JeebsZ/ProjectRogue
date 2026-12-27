class_name TrinketBarUI
extends Control

## Compact Risk of Rain 2-inspired 4-Skill (M1, M2, Shift, R) + 3-Orb Augment Matrix UI.
## Matches the 4-column x 3-orb mockup: shows live skill cooldowns during combat,
## and press [TAB] to drag-and-drop augment orbs between ANY skill (pauses in solo, never in co-op).

@export var pause_on_reorder_in_solo: bool = true

var _loadout: TrinketLoadout = null
var _player: PlayerController = null
var _run_manager: RunManager = null
var _reorder_open: bool = false

var _skill_name_labels: Array[Label] = []
var _skill_cd_labels: Array[Label] = []
var _orbs: Array[AugmentOrbSlot] = []
var _evo_panel: PanelContainer = null
var _evo_list: VBoxContainer = null

@onready var _header_label: Label = $BottomRight/Panel/Margin/VBox/HeaderRow/HeaderLabel
@onready var _pause_toggle: CheckButton = $BottomRight/Panel/Margin/VBox/HeaderRow/PauseToggle
@onready var _columns_row: HBoxContainer = $BottomRight/Panel/Margin/VBox/ColumnsRow


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	focus_mode = Control.FOCUS_NONE
	if _pause_toggle != null:
		_pause_toggle.focus_mode = Control.FOCUS_NONE
		_pause_toggle.button_pressed = pause_on_reorder_in_solo
		_pause_toggle.toggled.connect(_on_pause_toggled)
	_build_matrix()
	_build_evolution_panel()
	_refresh_ui()


func bind_run_manager(run_mgr: RunManager) -> void:
	if _run_manager != null and _run_manager.evolutions_ready_changed.is_connected(_on_evolutions_ready_changed):
		_run_manager.evolutions_ready_changed.disconnect(_on_evolutions_ready_changed)
	_run_manager = run_mgr
	if _run_manager != null:
		_run_manager.evolutions_ready_changed.connect(_on_evolutions_ready_changed)
	_refresh_ui()


func _on_evolutions_ready_changed(_ready_count: int) -> void:
	_refresh_ui()


func bind_player(player: PlayerController) -> void:
	_player = player
	if _player != null:
		bind_loadout(_player.get_trinket_loadout())


func bind_loadout(loadout: TrinketLoadout) -> void:
	if _loadout != null and _loadout.loadout_changed.is_connected(_refresh_ui):
		_loadout.loadout_changed.disconnect(_refresh_ui)
	_loadout = loadout
	if _loadout != null:
		_loadout.loadout_changed.connect(_refresh_ui)
	_refresh_ui()


func is_reorder_open() -> bool:
	return _reorder_open


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_trinkets"):
		set_reorder_open(not _reorder_open)
		get_viewport().set_input_as_handled()


func set_reorder_open(open: bool) -> void:
	_reorder_open = open
	var is_multiplayer: bool = multiplayer != null and multiplayer.get_peers().size() > 0

	if _reorder_open:
		if not DisplayServer.get_name().contains("headless"):
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		if pause_on_reorder_in_solo and not is_multiplayer:
			get_tree().paused = true
	else:
		get_tree().paused = false
		var focused: Control = get_viewport().gui_get_focus_owner()
		if focused != null:
			focused.release_focus()
		if not DisplayServer.get_name().contains("headless"):
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	_refresh_ui()


func _on_pause_toggled(pressed: bool) -> void:
	pause_on_reorder_in_solo = pressed
	var is_multiplayer: bool = multiplayer != null and multiplayer.get_peers().size() > 0
	if _reorder_open:
		get_tree().paused = pause_on_reorder_in_solo and not is_multiplayer


func _build_matrix() -> void:
	if _columns_row == null:
		return
	for child: Node in _columns_row.get_children():
		_columns_row.remove_child(child)
		child.free()
	_skill_name_labels.clear()
	_skill_cd_labels.clear()
	_orbs.clear()

	var key_names: PackedStringArray = PackedStringArray(["M1", "M2", "Shift", "R"])

	for s: int in range(TrinketLoadout.SKILL_COUNT):
		var col: VBoxContainer = VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		_columns_row.add_child(col)

		var key_lbl: Label = Label.new()
		key_lbl.text = key_names[s]
		key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key_lbl.add_theme_font_size_override("font_size", 13)
		key_lbl.modulate = Color(1.0, 0.9, 0.4, 1.0)
		col.add_child(key_lbl)

		# Square skill icon box (matches mockup)
		var skill_box: PanelContainer = PanelContainer.new()
		skill_box.custom_minimum_size = Vector2(58, 58)
		var box_vb: VBoxContainer = VBoxContainer.new()
		box_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		box_vb.add_theme_constant_override("separation", 2)
		skill_box.add_child(box_vb)

		var s_name: Label = Label.new()
		s_name.text = key_names[s]
		s_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s_name.add_theme_font_size_override("font_size", 11)
		box_vb.add_child(s_name)
		_skill_name_labels.append(s_name)

		var s_cd: Label = Label.new()
		s_cd.text = ""
		s_cd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s_cd.add_theme_font_size_override("font_size", 12)
		s_cd.modulate = Color(0.45, 0.95, 1.0, 1.0)
		box_vb.add_child(s_cd)
		_skill_cd_labels.append(s_cd)

		col.add_child(skill_box)

		# 3 circular augment orb slots directly beneath each skill
		for r: int in range(TrinketLoadout.SLOTS_PER_SKILL):
			var center: CenterContainer = CenterContainer.new()
			var orb: AugmentOrbSlot = AugmentOrbSlot.new()
			orb.orb_swapped.connect(_on_orb_swapped)
			orb.orb_toggled.connect(_on_orb_toggled)
			center.add_child(orb)
			col.add_child(center)
			_orbs.append(orb)


func _process(_delta: float) -> void:
	if _player == null or _skill_cd_labels.size() < 4:
		return

	var names: PackedStringArray = _player.get_skill_display_names()
	for s: int in range(mini(4, names.size())):
		_skill_name_labels[s].text = names[s]

	var cds: PackedFloat32Array = _player.get_skill_cooldowns()
	for s: int in range(mini(4, cds.size())):
		if cds[s] > 0.05:
			_skill_cd_labels[s].text = "%.1f" % cds[s]
			_skill_cd_labels[s].modulate = Color(1.0, 0.55, 0.35, 1.0)
		else:
			_skill_cd_labels[s].text = ""


func _on_orb_swapped(from_idx: int, to_idx: int) -> void:
	if _loadout != null:
		_loadout.swap_slots(from_idx, to_idx)


func _on_orb_toggled(flat_idx: int) -> void:
	if _loadout != null:
		_loadout.toggle_slot_enabled(flat_idx)


func _build_evolution_panel() -> void:
	_evo_panel = PanelContainer.new()
	_evo_panel.name = "EvolutionPanel"
	_evo_panel.visible = false
	_evo_panel.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_evo_panel.offset_left = 18.0
	_evo_panel.offset_top = -170.0
	_evo_panel.offset_right = 270.0
	_evo_panel.offset_bottom = 170.0

	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.08, 0.13, 0.92)
	st.border_width_left = 2
	st.border_width_top = 2
	st.border_width_right = 2
	st.border_width_bottom = 2
	st.border_color = Color(1.0, 0.82, 0.25, 0.9)
	st.corner_radius_top_left = 10
	st.corner_radius_top_right = 10
	st.corner_radius_bottom_left = 10
	st.corner_radius_bottom_right = 10
	_evo_panel.add_theme_stylebox_override("panel", st)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_bottom", 8)
	_evo_panel.add_child(margin)

	var outer_vb: VBoxContainer = VBoxContainer.new()
	outer_vb.add_theme_constant_override("separation", 6)
	margin.add_child(outer_vb)

	var title: Label = Label.new()
	title.text = "EVOLVE / FUSE"
	title.add_theme_font_size_override("font_size", 14)
	title.modulate = Color(1.0, 0.88, 0.3, 1.0)
	outer_vb.add_child(title)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_vb.add_child(scroll)

	_evo_list = VBoxContainer.new()
	_evo_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_evo_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_evo_list)

	add_child(_evo_panel)


func _refresh_evolution_panel() -> void:
	if _evo_panel == null or _evo_list == null:
		return
	_evo_panel.visible = _reorder_open and _run_manager != null
	if not _evo_panel.visible:
		return

	for child: Node in _evo_list.get_children():
		_evo_list.remove_child(child)
		child.queue_free()

	var ready_recipes: Array[EvolutionRecipe] = _run_manager.get_ready_evolution_recipes()
	if ready_recipes.is_empty():
		var none_lbl: Label = Label.new()
		none_lbl.text = "None ready (Max Lv.9)"
		none_lbl.add_theme_font_size_override("font_size", 11)
		none_lbl.modulate = Color(0.65, 0.7, 0.78, 1.0)
		_evo_list.add_child(none_lbl)
	else:
		for rec: EvolutionRecipe in ready_recipes:
			var btn: Button = Button.new()
			btn.focus_mode = Control.FOCUS_NONE
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.add_theme_font_size_override("font_size", 12)
			var icon: String = "✦" if rec.is_fusion else "★"
			btn.text = "%s %s" % [icon, rec.result_name]
			var kind_tag: String = "FUSION (Merges 2 Lv.9 Orbs -> 1)" if rec.is_fusion else "EVOLUTION (Lv.9 + Trinket)"
			btn.tooltip_text = "%s — %s\n%s" % [rec.result_name, kind_tag, rec.result_description]
			btn.modulate = rec.result_color.lightened(0.25)
			btn.pressed.connect(_on_evolution_recipe_clicked.bind(rec))
			_evo_list.add_child(btn)

	# Compact mystery recipes section (unmet combos show as ???)
	var sep: HSeparator = HSeparator.new()
	_evo_list.add_child(sep)

	for rec: EvolutionRecipe in _run_manager.evolution_recipes:
		if rec == null or ready_recipes.has(rec):
			continue
		var lbl: Label = Label.new()
		lbl.text = "✦ ??? + ???" if rec.is_fusion else "★ ??? + Trinket"
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.modulate = Color(0.55, 0.6, 0.72, 0.85)
		_evo_list.add_child(lbl)


func _on_evolution_recipe_clicked(recipe: EvolutionRecipe) -> void:
	if _run_manager != null and _run_manager.apply_evolution_recipe(recipe):
		_refresh_ui.call_deferred()


func _refresh_ui() -> void:
	var ready_cnt: int = _run_manager.get_ready_evolution_recipes().size() if _run_manager != null else 0
	if _header_label != null:
		if _reorder_open:
			_header_label.text = "AUGMENT SLOTS — DRAG ORBS ([TAB] Done)"
			_header_label.modulate = Color.WHITE
		elif ready_cnt > 0:
			_header_label.text = "★ %d EVOLUTION READY! ([TAB])" % ready_cnt
			_header_label.modulate = Color(1.0, 0.88, 0.28, 1.0)
		else:
			_header_label.text = "AUGMENT SLOTS ([TAB])"
			_header_label.modulate = Color.WHITE

	if _pause_toggle != null:
		var is_multiplayer: bool = multiplayer != null and multiplayer.get_peers().size() > 0
		_pause_toggle.visible = _reorder_open
		_pause_toggle.disabled = is_multiplayer
		_pause_toggle.text = "No Pause (Co-op)" if is_multiplayer else "Pause"

	if _loadout != null:
		for i: int in range(mini(_orbs.size(), TrinketLoadout.TOTAL_SLOTS)):
			var aug: TrinketEffect = _loadout.slots[i] if i < _loadout.slots.size() else null
			var lv: int = _loadout.get_slot_level(i)
			var en: bool = _loadout.is_slot_enabled(i)
			var evo: EvolutionRecipe = _loadout.get_slot_evolution(i)
			_orbs[i].bind_orb(i, aug, lv, en, _reorder_open, evo)

	_refresh_evolution_panel()
