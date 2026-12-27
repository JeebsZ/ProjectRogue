class_name DamageNumberPool
extends CanvasLayer

## Zero-allocation pooled floating damage numbers (projects 3D hit positions onto screen).
## Connected to CombatAuthority.hit_resolved — works on Target Dummies now and all Milestone 3+ enemies automatically.

@export_group("Damage Numbers")
@export var enabled: bool = true
@export var combat_authority_path: NodePath = NodePath("../CombatAuthority")
@export var number_scene: PackedScene
@export_range(16, 128, 8) var pool_size: int = 48
@export var normal_color: Color = Color(1.0, 0.96, 0.45, 1.0)
@export var big_hit_color: Color = Color(1.0, 0.45, 0.12, 1.0)
@export var crit_color: Color = Color(1.0, 0.25, 0.82, 1.0)
@export var heal_color: Color = Color(0.25, 1.0, 0.48, 1.0)
@export_range(5.0, 100.0, 1.0) var big_hit_threshold: float = 16.0
@export_range(15.0, 200.0, 1.0) var crit_threshold: float = 30.0
@export_range(0.2, 2.0, 0.05) var lifetime: float = 0.72
@export_range(0.5, 6.0, 0.2) var rise_speed: float = 2.4

var _labels: Array[Label] = []
var _world_positions: PackedVector3Array = PackedVector3Array()
var _velocities: PackedVector3Array = PackedVector3Array()
var _ages: PackedFloat32Array = PackedFloat32Array()
var _active: PackedByteArray = PackedByteArray()
var _cursor: int = 0


func _ready() -> void:
	_labels.resize(pool_size)
	_world_positions.resize(pool_size)
	_velocities.resize(pool_size)
	_ages.resize(pool_size)
	_active.resize(pool_size)

	var packed: PackedScene = number_scene if number_scene != null else (load("res://scenes/ui/damage_number.tscn") as PackedScene)
	for i: int in range(pool_size):
		var lbl: Label = packed.instantiate() as Label if packed != null else Label.new()
		lbl.visible = false
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(lbl)
		_labels[i] = lbl
		_active[i] = 0

	if not combat_authority_path.is_empty():
		var authority: CombatAuthority = get_node_or_null(combat_authority_path) as CombatAuthority
		if authority != null:
			authority.hit_resolved.connect(_on_hit_resolved)


func reset_pool() -> void:
	_cursor = 0
	for i: int in range(_labels.size()):
		_active[i] = 0
		_ages[i] = 0.0
		if _labels[i] != null:
			_labels[i].visible = false


func _on_hit_resolved(_owner_id: int, target: Object, hit_position: Vector3, damage: float) -> void:
	if not enabled or damage <= 0.05:
		return
	# Pop damage numbers on pooled enemies (EnemyPool) OR Enemy-layer physics bodies (Layer 3 / bit 4).
	if target is EnemyPool:
		spawn_number(hit_position, damage)
		return
	if target is CollisionObject3D:
		var col: CollisionObject3D = target as CollisionObject3D
		if (col.collision_layer & 4) == 0:
			return
	else:
		return

	spawn_number(hit_position, damage)


func spawn_number(world_pos: Vector3, damage: float) -> void:
	if _labels.is_empty():
		return

	var idx: int = _cursor
	_cursor = (_cursor + 1) % pool_size

	var lbl: Label = _labels[idx]
	lbl.text = "%d" % maxi(1, roundi(damage))
	if damage >= crit_threshold:
		lbl.modulate = crit_color
		lbl.scale = Vector2(1.75, 1.75)
	elif damage >= big_hit_threshold:
		lbl.modulate = big_hit_color
		lbl.scale = Vector2(1.45, 1.45)
	else:
		lbl.modulate = normal_color
		lbl.scale = Vector2(1.2, 1.2)
	lbl.visible = true

	_world_positions[idx] = world_pos + Vector3(randf_range(-0.25, 0.25), 0.35, randf_range(-0.25, 0.25))
	_velocities[idx] = Vector3(randf_range(-0.7, 0.7), rise_speed, randf_range(-0.7, 0.7))
	_ages[idx] = 0.0
	_active[idx] = 1


func spawn_heal_number(world_pos: Vector3, amount: float) -> void:
	if not enabled or _labels.is_empty() or amount <= 0.05:
		return
	var idx: int = _cursor
	_cursor = (_cursor + 1) % pool_size
	var lbl: Label = _labels[idx]
	lbl.text = "+%d" % maxi(1, roundi(amount))
	lbl.modulate = heal_color
	lbl.scale = Vector2(1.35, 1.35)
	lbl.visible = true
	_world_positions[idx] = world_pos + Vector3(0.0, 0.6, 0.0)
	_velocities[idx] = Vector3(0.0, rise_speed * 0.9, 0.0)
	_ages[idx] = 0.0
	_active[idx] = 1


func _process(delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	for i: int in range(pool_size):
		if _active[i] == 0:
			continue

		var age: float = _ages[i] + delta
		if age >= lifetime:
			_active[i] = 0
			_labels[i].visible = false
			continue

		_ages[i] = age
		var pos: Vector3 = _world_positions[i] + _velocities[i] * delta
		_world_positions[i] = pos
		_velocities[i].y = maxf(0.2, _velocities[i].y - 2.2 * delta)

		var lbl: Label = _labels[i]
		if cam != null and not cam.is_position_behind(pos):
			var screen_pos: Vector2 = cam.unproject_position(pos)
			lbl.position = screen_pos - Vector2(14.0, 12.0)
			lbl.visible = true
			var t: float = age / lifetime
			lbl.scale = lbl.scale.lerp(Vector2.ONE, minf(1.0, 12.0 * delta))
			lbl.modulate.a = clampf(1.0 - pow(t, 2.0), 0.0, 1.0)
		else:
			lbl.visible = false
