class_name AugmentOrbSlot
extends PanelContainer

## Compact circular Augment Orb slot beneath each skill box (M1, M2, Shift, R).
## Drag to swap between ANY skill column in Tab mode; right-click to toggle ON/OFF.

signal orb_swapped(from_flat_index: int, to_flat_index: int)
signal orb_toggled(flat_index: int)

var flat_index: int = 0
var augment: TrinketEffect = null
var level: int = 1
var is_enabled: bool = true
var reorder_open: bool = false

var _style: StyleBoxFlat = null
var _label: Label = null


func _init() -> void:
	custom_minimum_size = Vector2(44, 44)
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	_style = StyleBoxFlat.new()
	_style.bg_color = Color(0.14, 0.16, 0.22, 0.92)
	_style.border_width_left = 2
	_style.border_width_top = 2
	_style.border_width_right = 2
	_style.border_width_bottom = 2
	_style.border_color = Color(0.35, 0.38, 0.46, 0.85)
	_style.corner_radius_top_left = 22
	_style.corner_radius_top_right = 22
	_style.corner_radius_bottom_left = 22
	_style.corner_radius_bottom_right = 22
	add_theme_stylebox_override("panel", _style)

	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 11)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)


func bind_orb(p_flat_index: int, p_aug: TrinketEffect, p_level: int, p_enabled: bool, p_reorder: bool, p_evo_recipe: EvolutionRecipe = null) -> void:
	flat_index = p_flat_index
	augment = p_aug
	level = p_level
	is_enabled = p_enabled
	reorder_open = p_reorder

	if augment != null:
		var col: Color = p_evo_recipe.result_color if p_evo_recipe != null else augment.get_effective_color(level)
		_style.bg_color = col.darkened(0.45) if is_enabled else Color(0.12, 0.13, 0.16, 0.65)
		_style.border_color = col if is_enabled else Color(0.35, 0.35, 0.4, 0.6)
		var display_title: String = p_evo_recipe.result_name if p_evo_recipe != null else augment.get_effective_name(level)
		var display_desc: String = p_evo_recipe.result_description if p_evo_recipe != null else augment.get_effective_description(level)
		var short_code: String = display_title.left(2).to_upper()
		var badge: String = "✦" if (p_evo_recipe != null and p_evo_recipe.is_fusion) else ("★" if (p_evo_recipe != null or augment.is_evolved(level)) else str(level))
		_label.text = "%s\n%s" % [short_code, badge]
		tooltip_text = "%s (Lv.%d)%s\n%s\n%s\n[Drag to move | Right-Click to toggle]" % [
			display_title,
			level,
			"" if is_enabled else " [OFF]",
			display_desc,
			augment.flavor_text
		]
	else:
		_style.bg_color = Color(0.11, 0.13, 0.18, 0.72)
		_style.border_color = Color(0.42, 0.48, 0.58, 0.85) if reorder_open else Color(0.28, 0.31, 0.38, 0.65)
		_label.text = ""
		tooltip_text = "Empty Augment Slot\n[Drag an augment orb here]"


func _gui_input(event: InputEvent) -> void:
	if not reorder_open or augment == null:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			orb_toggled.emit(flat_index)
			accept_event()


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not reorder_open or augment == null:
		return null
	var preview: PanelContainer = PanelContainer.new()
	preview.custom_minimum_size = Vector2(46, 46)
	var st: StyleBoxFlat = _style.duplicate() as StyleBoxFlat
	preview.add_theme_stylebox_override("panel", st)
	var lbl: Label = Label.new()
	lbl.text = _label.text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11)
	preview.add_child(lbl)
	set_drag_preview(preview)
	return {"type": "augment_orb", "from_index": flat_index}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if not reorder_open:
		return false
	if data is Dictionary:
		var d: Dictionary = data as Dictionary
		return d.get("type", "") == "augment_orb" and int(d.get("from_index", -1)) != flat_index
	return false


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if data is Dictionary:
		var d: Dictionary = data as Dictionary
		var from_idx: int = int(d.get("from_index", -1))
		if from_idx >= 0 and from_idx != flat_index:
			orb_swapped.emit(from_idx, flat_index)
