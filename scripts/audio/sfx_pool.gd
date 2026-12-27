class_name SfxPool
extends Node3D

## Zero-allocation pooled 3D SFX player for overlapping combat sounds (explosions, impacts, etc.).
## Pre-allocates AudioStreamPlayer3D nodes once in _ready() and reuses them round-robin.

@export_range(4, 32, 2) var pool_size: int = 12
@export_range(2.0, 40.0, 1.0) var default_unit_size: float = 12.0

var _players: Array[AudioStreamPlayer3D] = []
var _cursor: int = 0


func _ready() -> void:
	_players.resize(pool_size)
	for i: int in range(pool_size):
		var p: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		p.unit_size = default_unit_size
		add_child(p)
		_players[i] = p


func play_at(
	stream: AudioStream,
	world_pos: Vector3,
	volume_db: float = 0.0,
	base_pitch: float = 1.0,
	pitch_variance: float = 0.08
) -> void:
	if stream == null or _players.is_empty():
		return

	var p: AudioStreamPlayer3D = _players[_cursor]
	_cursor = (_cursor + 1) % _players.size()

	p.global_position = world_pos
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = maxf(0.1, base_pitch + randf_range(-pitch_variance, pitch_variance))
	p.play()
