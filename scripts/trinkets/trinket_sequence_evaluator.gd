class_name TrinketSequenceEvaluator
extends RefCounted

## Zero-allocation left-to-right trinket sequence evaluator.
## Pre-allocates a scratch pool of ProjectileSpec instances once at startup and reuses them every attack.

const SCRATCH_POOL_SIZE: int = 128

var _scratch_pool: Array[ProjectileSpec] = []
var _scratch_cursor: int = 0
var _active_specs: Array[ProjectileSpec] = []
var _stage_additions: Array[ProjectileSpec] = []


func _init() -> void:
	_scratch_pool.resize(SCRATCH_POOL_SIZE)
	for i: int in range(SCRATCH_POOL_SIZE):
		_scratch_pool[i] = ProjectileSpec.new()


func _alloc_spec() -> ProjectileSpec:
	if _scratch_cursor >= SCRATCH_POOL_SIZE:
		return null
	var spec: ProjectileSpec = _scratch_pool[_scratch_cursor]
	_scratch_cursor += 1
	return spec


## Evaluates `trinkets` left-to-right starting at `start_stage_index` on `root_spec`.
## Returns the internal `_active_specs` array (valid until the next call to `evaluate`).
func evaluate(
	root_spec: ProjectileSpec,
	trinkets: Array[TrinketEffect],
	levels: Array[int],
	start_stage_index: int,
	max_projectiles: int
) -> Array[ProjectileSpec]:
	_scratch_cursor = 0
	_active_specs.clear()
	_stage_additions.clear()

	var first: ProjectileSpec = _alloc_spec()
	if first == null:
		return _active_specs
	first.copy_from(root_spec)
	_active_specs.append(first)

	var hard_limit: int = mini(max_projectiles, SCRATCH_POOL_SIZE)
	var alloc_cb: Callable = Callable(self, "_alloc_spec")

	for stage_idx: int in range(start_stage_index, trinkets.size()):
		var trinket: TrinketEffect = trinkets[stage_idx]
		if trinket == null:
			continue

		var lv: int = levels[stage_idx] if stage_idx < levels.size() else 1
		var hit_boundary: bool = false
		_stage_additions.clear()

		for i: int in range(_active_specs.size()):
			var remaining_budget: int = maxi(0, hard_limit - (_active_specs.size() + _stage_additions.size()))
			var is_boundary: bool = trinket.apply_stage(
				_active_specs[i],
				stage_idx,
				lv,
				_stage_additions,
				alloc_cb,
				remaining_budget
			)
			if is_boundary:
				hit_boundary = true

		for j: int in range(_stage_additions.size()):
			_active_specs.append(_stage_additions[j])

		if hit_boundary:
			break

	return _active_specs
