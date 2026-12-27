class_name MilestoneHUD
extends CanvasLayer

## HUD displaying center crosshair, HP & XP bars, survival timer, kills, dash status, and Trinket Bar.

@export var combat_authority_path: NodePath
@export var player_path: NodePath
@export var run_manager_path: NodePath = NodePath("../RunManager")
@export var arena_path: NodePath = NodePath("../Arena")

@onready var _stats_label: Label = $MarginContainer/VBox/StatsLabel
@onready var _hp_bar: ProgressBar = $MarginContainer/VBox/HpRow/HpBar
@onready var _hp_label: Label = $MarginContainer/VBox/HpRow/HpLabel
@onready var _xp_bar: ProgressBar = $MarginContainer/VBox/XpRow/XpBar
@onready var _xp_label: Label = $MarginContainer/VBox/XpRow/XpLabel
@onready var _timer_label: Label = $TopCenter/TopVBox/TimerLabel
@onready var _biome_banner: Label = $TopCenter/TopVBox/BiomeBanner
@onready var _hurt_flash: ColorRect = $HurtFlash
@onready var _trinket_bar: TrinketBarUI = $TrinketBar

var _combat_authority: CombatAuthority = null
var _player: PlayerController = null
var _run_manager: RunManager = null
var _arena: HoloArenaController = null
var _update_timer: float = 0.0
var _hurt_flash_alpha: float = 0.0
var _banner_timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not combat_authority_path.is_empty():
		_combat_authority = get_node_or_null(combat_authority_path) as CombatAuthority
	if not player_path.is_empty():
		_player = get_node_or_null(player_path) as PlayerController
	if not run_manager_path.is_empty():
		_run_manager = get_node_or_null(run_manager_path) as RunManager
	if not arena_path.is_empty():
		_arena = get_node_or_null(arena_path) as HoloArenaController
		if _arena != null:
			_arena.biome_shift_started.connect(_on_biome_shift_started)

	if _player != null:
		if _trinket_bar != null:
			_trinket_bar.bind_player(_player)
		_player.health_changed.connect(_on_health_changed)
		_player.player_hurt.connect(_on_player_hurt)
		_on_health_changed(_player.current_health, _player.max_health)

	if _run_manager != null:
		if _trinket_bar != null:
			_trinket_bar.bind_run_manager(_run_manager)
		_run_manager.xp_changed.connect(_on_xp_changed)
		_run_manager.run_timer_updated.connect(_on_timer_updated)
		_on_xp_changed(_run_manager.current_xp, _run_manager.xp_to_next_level, _run_manager.player_level)


func _on_health_changed(current_hp: float, max_hp: float) -> void:
	if _hp_bar != null:
		_hp_bar.max_value = maxf(1.0, max_hp)
		_hp_bar.value = current_hp
	if _hp_label != null:
		_hp_label.text = "HP: %d / %d" % [ceili(current_hp), roundi(max_hp)]


func _on_xp_changed(current_xp: int, xp_needed: int, level: int) -> void:
	if _xp_bar != null:
		_xp_bar.max_value = maxf(1.0, float(xp_needed))
		_xp_bar.value = float(current_xp)
	if _xp_label != null:
		_xp_label.text = "Lv.%d  (%d / %d XP)" % [level, current_xp, xp_needed]


func _on_timer_updated(elapsed: float, target: float, kills: int) -> void:
	if _timer_label == null:
		return
	var e_m: int = int(elapsed) / 60
	var e_s: int = int(elapsed) % 60
	var is_endless: bool = _run_manager != null and _run_manager.endless_mode
	if is_endless:
		_timer_label.text = "%02d:%02d   |   Kills: %d" % [e_m, e_s, kills]
	else:
		var t_m: int = int(target) / 60
		var t_s: int = int(target) % 60
		_timer_label.text = "%02d:%02d / %02d:%02d   |   Kills: %d" % [e_m, e_s, t_m, t_s, kills]


func _on_player_hurt(_amount: float) -> void:
	_hurt_flash_alpha = 0.36


func _on_biome_shift_started(biome_name: String, accent_color: Color) -> void:
	if _biome_banner == null:
		return
	_biome_banner.text = "MECHANISM LOCK — MATERIALIZING: %s" % biome_name
	_biome_banner.add_theme_color_override("font_color", accent_color)
	_biome_banner.modulate.a = 1.0
	_biome_banner.visible = true
	_banner_timer = 3.2


func _process(delta: float) -> void:
	if _hurt_flash_alpha > 0.001 and _hurt_flash != null:
		_hurt_flash_alpha = maxf(0.0, _hurt_flash_alpha - delta * 1.4)
		_hurt_flash.color.a = _hurt_flash_alpha

	if _banner_timer > 0.0 and _biome_banner != null:
		_banner_timer -= delta
		if _banner_timer <= 0.6:
			_biome_banner.modulate.a = clampf(_banner_timer / 0.6, 0.0, 1.0)
		if _banner_timer <= 0.0:
			_biome_banner.visible = false

	_update_timer += delta
	if _update_timer < 0.1:
		return
	_update_timer = 0.0

	if _stats_label == null:
		return

	var fps: int = Engine.get_frames_per_second()
	var active_bullets: int = 0
	var max_bullets: int = 0
	if _combat_authority != null and _combat_authority.projectile_pool != null:
		active_bullets = _combat_authority.projectile_pool.active_count
		max_bullets = _combat_authority.projectile_pool.max_capacity

	var dash_text: String = "READY"
	var sprint_tag: String = ""
	var stat_tag: String = ""
	if _player != null:
		var cd: float = _player.get_dash_cooldown_remaining()
		if cd > 0.05:
			dash_text = "%.1fs" % cd
		if _player.is_sprinting():
			sprint_tag = " [SPRINT]"
		if _player.armor_damage_reduction > 0.01:
			stat_tag += " | Armor: %d%%" % roundi(_player.armor_damage_reduction * 100.0)

	var char_name: String = _player.character_data.display_name if (_player != null and _player.character_data != null) else "Pistolero"
	var mouse_hint: String = "Captured ([ESC])" if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED else "Free (Click)"
	_stats_label.text = "FPS: %d | %s%s | [B] Biome | [F1] Dev Sandbox | Mouse: %s" % [
		fps, char_name, stat_tag, mouse_hint
	]
