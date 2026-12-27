class_name LevelUpCard
extends PanelContainer

## Editable Prefab UI card for Level-Up 1-of-3 trinket picks.
## Open scenes/ui/level_up_card.tscn in Godot's 2D editor to customize fonts, colors, icon size, and layout visually.

signal card_selected(choice_index: int)

@onready var _accent_bar: ColorRect = $VBox/AccentBar
@onready var _icon_rect: TextureRect = $VBox/Margin/Content/IconRow/IconRect
@onready var _name_label: Label = $VBox/Margin/Content/IconRow/NameLabel
@onready var _badge_label: Label = $VBox/Margin/Content/BadgeLabel
@onready var _effect_label: Label = $VBox/Margin/Content/EffectLabel
@onready var _flavor_label: Label = $VBox/Margin/Content/FlavorLabel
@onready var _pick_button: Button = $PickButton

var _choice_index: int = -1


func _ready() -> void:
	if _pick_button != null:
		_pick_button.focus_mode = Control.FOCUS_NONE
		_pick_button.pressed.connect(_on_pick_pressed)


func setup_card(index: int, trinket: TrinketEffect, owned_level: int) -> void:
	_choice_index = index
	if trinket == null:
		return

	var next_lv: int = owned_level + 1
	var will_evolve: bool = trinket.is_evolved(next_lv)
	var accent: Color = trinket.get_effective_color(next_lv)

	if _accent_bar != null:
		_accent_bar.color = accent

	if _name_label != null:
		_name_label.text = trinket.get_effective_name(next_lv)

	if _badge_label != null:
		if owned_level == 0:
			_badge_label.text = "NEW"
		elif will_evolve:
			_badge_label.text = "EVOLVE ★"
		else:
			_badge_label.text = "Lv.%d -> Lv.%d" % [owned_level, next_lv]
		_badge_label.modulate = accent

	if _effect_label != null:
		_effect_label.text = trinket.get_effective_description(next_lv)

	if _flavor_label != null:
		_flavor_label.text = trinket.flavor_text
		_flavor_label.visible = not trinket.flavor_text.is_empty()

	if _icon_rect != null:
		if trinket.icon != null:
			_icon_rect.texture = trinket.icon
			_icon_rect.visible = true
		else:
			_icon_rect.visible = false

	var style: StyleBoxFlat = get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	if style != null:
		style.border_color = accent
		add_theme_stylebox_override("panel", style)


func set_interactable(enabled: bool) -> void:
	if _pick_button != null:
		_pick_button.disabled = not enabled
	modulate = Color(1.0, 1.0, 1.0, 1.0) if enabled else Color(0.82, 0.85, 0.9, 0.78)


func _on_pick_pressed() -> void:
	if _choice_index >= 0:
		card_selected.emit(_choice_index)
