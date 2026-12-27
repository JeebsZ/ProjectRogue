class_name RunEndUI
extends CanvasLayer

## Victory / Defeat summary screen with Restart Run button.

signal restart_requested

@onready var _overlay: Control = $Overlay
@onready var _title_label: Label = $Overlay/Center/Box/Margin/VBox/TitleLabel
@onready var _stats_label: Label = $Overlay/Center/Box/Margin/VBox/StatsLabel
@onready var _restart_btn: Button = $Overlay/Center/Box/Margin/VBox/RestartButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _overlay != null:
		_overlay.visible = false
	if _restart_btn != null:
		_restart_btn.focus_mode = Control.FOCUS_NONE
		_restart_btn.pressed.connect(_on_restart_pressed)


func show_end_screen(
	is_victory: bool,
	elapsed_seconds: float,
	kills: int,
	level: int,
	sequence_summary: String,
	killed_by: String = ""
) -> void:
	if _title_label != null:
		_title_label.text = "VICTORY!" if is_victory else "YOU DIED"
		_title_label.modulate = Color(1.0, 0.85, 0.25, 1.0) if is_victory else Color(1.0, 0.35, 0.35, 1.0)

	var mins: int = int(elapsed_seconds) / 60
	var secs: int = int(elapsed_seconds) % 60
	if _stats_label != null:
		var cause_line: String = ""
		if not is_victory:
			var killer_text: String = killed_by if not killed_by.is_empty() else "Unknown"
			cause_line = "Killed by: %s\n\n" % killer_text
		_stats_label.text = "%sTime Survived: %02d:%02d\nEnemies Defeated: %d\nLevel Reached: %d\nFinal Sequence: %s" % [
			cause_line, mins, secs, kills, level, sequence_summary
		]

	if _restart_btn != null:
		_restart_btn.text = "Play Again" if is_victory else "Restart Run"

	if _overlay != null:
		_overlay.visible = true

	var is_multiplayer: bool = multiplayer != null and multiplayer.get_peers().size() > 0
	if not is_multiplayer:
		get_tree().paused = true
	if not DisplayServer.get_name().contains("headless"):
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func hide_screen() -> void:
	if _overlay != null:
		_overlay.visible = false


func _on_restart_pressed() -> void:
	restart_requested.emit()
