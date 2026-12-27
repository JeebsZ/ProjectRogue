class_name LevelUpUI
extends CanvasLayer

## Level-up Pick 1-of-3 trinket modal using editable LevelUpCard (.tscn) prefabs.
## Prevents accidental mid-fight autopicks with an input lock delay + requiring mouse release first.

signal trinket_picked(trinket: TrinketEffect)

@export var card_scene: PackedScene
@export_range(0.1, 1.5, 0.05) var input_lock_seconds: float = 0.45

@onready var _root_panel: Control = $Overlay
@onready var _title_label: Label = $Overlay/Center/Box/Margin/VBox/TitleLabel
@onready var _cards_row: HBoxContainer = $Overlay/Center/Box/Margin/VBox/CardsRow

var _open: bool = false
var _current_choices: Array[TrinketEffect] = []
var _cards: Array[LevelUpCard] = []
var _player_ref: PlayerController = null
var _lock_timer: float = 0.0
var _waiting_mouse_release: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _root_panel != null:
		_root_panel.visible = false


func is_open() -> bool:
	return _open


func open_choices(choices: Array[TrinketEffect], loadout: TrinketLoadout, new_player_level: int, player: PlayerController = null) -> void:
	_current_choices = choices
	_player_ref = player
	_open = true
	_lock_timer = input_lock_seconds
	_waiting_mouse_release = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

	if _title_label != null:
		_title_label.text = "LEVEL %d — PICK A TRINKET" % new_player_level

	_rebuild_choice_cards(choices, loadout)
	_set_cards_interactable(false)

	if _root_panel != null:
		_root_panel.visible = true

	var is_multiplayer: bool = multiplayer != null and multiplayer.get_peers().size() > 0
	if not is_multiplayer:
		get_tree().paused = true
	if not DisplayServer.get_name().contains("headless"):
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _process(delta: float) -> void:
	if not _open:
		return

	if _waiting_mouse_release:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_waiting_mouse_release = false
		return

	if _lock_timer > 0.0:
		_lock_timer -= delta
		if _lock_timer <= 0.0:
			_set_cards_interactable(true)


func close_panel() -> void:
	_open = false
	_lock_timer = 0.0
	_waiting_mouse_release = false
	if _root_panel != null:
		_root_panel.visible = false
	get_tree().paused = false
	if not DisplayServer.get_name().contains("headless"):
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _rebuild_choice_cards(choices: Array[TrinketEffect], loadout: TrinketLoadout) -> void:
	if _cards_row == null:
		return
	for child: Node in _cards_row.get_children():
		_cards_row.remove_child(child)
		child.free()
	_cards.clear()

	var scene_to_use: PackedScene = card_scene if card_scene != null else (load("res://scenes/ui/level_up_card.tscn") as PackedScene)
	if scene_to_use == null:
		return

	for i: int in range(choices.size()):
		var tr: TrinketEffect = choices[i]
		var owned_lv: int = _get_owned_level(loadout, tr)
		var card: LevelUpCard = scene_to_use.instantiate() as LevelUpCard
		_cards_row.add_child(card)
		card.setup_card(i, tr, owned_lv)
		card.card_selected.connect(_on_choice_clicked)
		_cards.append(card)


func _set_cards_interactable(enabled: bool) -> void:
	for i: int in range(_cards.size()):
		_cards[i].set_interactable(enabled)


func _get_owned_level(loadout: TrinketLoadout, tr: TrinketEffect) -> int:
	if tr is PlayerAugment and _player_ref != null:
		return _player_ref.get_augment_level(tr.trinket_id)
	if loadout == null or tr == null:
		return 0
	for i: int in range(mini(loadout.unlocked_slots, loadout.slots.size())):
		if loadout.slots[i] != null and loadout.slots[i].trinket_id == tr.trinket_id:
			return loadout.get_slot_level(i)
	return 0


func _on_choice_clicked(index: int) -> void:
	if _lock_timer > 0.0 or _waiting_mouse_release:
		return
	if index < 0 or index >= _current_choices.size():
		return
	var chosen: TrinketEffect = _current_choices[index]
	close_panel()
	trinket_picked.emit(chosen)
