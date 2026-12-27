class_name TrinketSlotCard
extends PanelContainer

## Individual draggable trinket slot card inside the Trinket Bar UI.
## Supports drag-to-reorder, ON/OFF toggle, and level/evolution preview button (all FOCUS_NONE so Space/Jump never triggers UI).

signal slot_reordered(from_index: int, to_index: int)
signal slot_toggled(index: int)
signal slot_upgraded(index: int)

var slot_index: int = 0
var trinket: TrinketEffect = null
var reorder_enabled: bool = false

var _accent_bar: ColorRect = null
var _slot_label: Label = null
var _icon_rect: TextureRect = null
var _name_label: Label = null
var _desc_label: Label = null
var _controls_row: HBoxContainer = null
var _toggle_btn: Button = null
var _upgrade_btn: Button = null
var _panel_style: StyleBoxFlat = null


func _init() -> void:
	custom_minimum_size = Vector2(158, 102)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE

	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = Color(0.11, 0.13, 0.17, 0.88)
	_panel_style.border_width_left = 2
	_panel_style.border_width_top = 2
	_panel_style.border_width_right = 2
	_panel_style.border_width_bottom = 2
	_panel_style.border_color = Color(0.32, 0.36, 0.44, 0.9)
	_panel_style.corner_radius_top_left = 8
	_panel_style.corner_radius_top_right = 8
	_panel_style.corner_radius_bottom_left = 8
	_panel_style.corner_radius_bottom_right = 8
	add_theme_stylebox_override("panel", _panel_style)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	add_child(vbox)

	_accent_bar = ColorRect.new()
	_accent_bar.custom_minimum_size = Vector2(0, 5)
	_accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_accent_bar)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 2)
	margin.add_theme_constant_override("margin_bottom", 6)
	vbox.add_child(margin)

	var content: VBoxContainer = VBoxContainer.new()
	content.add_theme_constant_override("separation", 3)
	margin.add_child(content)

	var header: HBoxContainer = HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(header)

	_icon_rect = TextureRect.new()
	_icon_rect.custom_minimum_size = Vector2(20, 20)
	_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon_rect.visible = false
	_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(_icon_rect)

	_name_label = Label.new()
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.add_theme_font_size_override("font_size", 14)
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(_name_label)

	_slot_label = Label.new()
	_slot_label.add_theme_font_size_override("font_size", 11)
	_slot_label.modulate = Color(0.85, 0.88, 0.95, 0.9)
	_slot_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(_slot_label)

	_desc_label = Label.new()
	_desc_label.add_theme_font_size_override("font_size", 11)
	_desc_label.modulate = Color(0.82, 0.85, 0.9, 0.9)
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_desc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_desc_label)

	_controls_row = HBoxContainer.new()
	_controls_row.add_theme_constant_override("separation", 6)
	content.add_child(_controls_row)

	_toggle_btn = Button.new()
	_toggle_btn.text = "ON"
	_toggle_btn.focus_mode = Control.FOCUS_NONE
	_toggle_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_toggle_btn.add_theme_font_size_override("font_size", 11)
	_toggle_btn.pressed.connect(_on_toggle_pressed)
	_controls_row.add_child(_toggle_btn)

	_upgrade_btn = Button.new()
	_upgrade_btn.text = "Lv+"
	_upgrade_btn.focus_mode = Control.FOCUS_NONE
	_upgrade_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_upgrade_btn.add_theme_font_size_override("font_size", 11)
	_upgrade_btn.pressed.connect(_on_upgrade_pressed)
	_controls_row.add_child(_upgrade_btn)


func bind_slot(index: int, effect: TrinketEffect, level: int, is_enabled: bool, is_reorder_open: bool) -> void:
	slot_index = index
	trinket = effect
	reorder_enabled = is_reorder_open
	_controls_row.visible = is_reorder_open and effect != null

	if effect != null:
		var evolved: bool = effect.is_evolved(level)
		var eff_color: Color = effect.get_effective_color(level)
		_name_label.text = effect.get_effective_name(level)
		_desc_label.text = effect.get_effective_description(level)
		_slot_label.text = "MAX ★" if evolved else "Lv.%d" % level
		_accent_bar.color = eff_color if is_enabled else Color(0.3, 0.32, 0.36, 0.6)
		_panel_style.border_color = eff_color if (is_enabled and (is_reorder_open or evolved)) else Color(0.3, 0.33, 0.4, 0.7)
		modulate = Color(1.0, 1.0, 1.0, 1.0) if is_enabled else Color(0.55, 0.58, 0.65, 0.72)

		_toggle_btn.text = "ON" if is_enabled else "OFF"
		_upgrade_btn.text = "Evolve ★" if (level == effect.max_level - 1) else ("Reset Lv.1" if evolved else "Lv+")

		if effect.icon != null:
			_icon_rect.texture = effect.icon
			_icon_rect.visible = true
		else:
			_icon_rect.visible = false
	else:
		_name_label.text = "Empty"
		_desc_label.text = "Drop trinket here"
		_slot_label.text = "#%d" % (index + 1)
		_accent_bar.color = Color(0.3, 0.32, 0.38, 0.6)
		_panel_style.border_color = Color(0.3, 0.32, 0.38, 0.6)
		modulate = Color(1.0, 1.0, 1.0, 0.85)
		_icon_rect.visible = false


func _on_toggle_pressed() -> void:
	slot_toggled.emit(slot_index)


func _on_upgrade_pressed() -> void:
	slot_upgraded.emit(slot_index)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not reorder_enabled or trinket == null:
		return null

	var preview: PanelContainer = PanelContainer.new()
	preview.custom_minimum_size = Vector2(130, 54)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.14, 0.16, 0.22, 0.95)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = trinket.accent_color
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6
	style.corner_radius_bottom_right = 6
	preview.add_theme_stylebox_override("panel", style)

	var lbl: Label = Label.new()
	lbl.text = "  %s" % _name_label.text
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 14)
	preview.add_child(lbl)

	set_drag_preview(preview)
	return {"type": "trinket_slot", "from_index": slot_index}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if not reorder_enabled:
		return false
	if data is Dictionary:
		var d: Dictionary = data as Dictionary
		return d.get("type", "") == "trinket_slot" and int(d.get("from_index", -1)) != slot_index
	return false


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if data is Dictionary:
		var d: Dictionary = data as Dictionary
		var from_idx: int = int(d.get("from_index", -1))
		if from_idx >= 0 and from_idx != slot_index:
			slot_reordered.emit(from_idx, slot_index)
