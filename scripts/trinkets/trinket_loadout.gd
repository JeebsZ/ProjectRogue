class_name TrinketLoadout
extends Node

## Manages the 4-Skill (M1, M2, Shift, R) x 3-Slot Augment Matrix (12 total slots).
## Each skill column evaluates its 3 augment orbs top-to-bottom.
## Supports dragging any augment orb between any skill column, toggling ON/OFF, and Lv.1-10 evolutions.

signal loadout_changed

const SKILL_COUNT: int = 4
const SLOTS_PER_SKILL: int = 3
const TOTAL_SLOTS: int = 12 # 4 skills x 3 slots

enum SkillIndex { M1 = 0, M2 = 1, SHIFT = 2, R = 3 }

@export var unlocked_slots: int = TOTAL_SLOTS
@export var slots: Array[TrinketEffect] = []

var slot_enabled: Array[bool] = []
var slot_levels: Array[int] = []
var slot_evolution_recipes: Array[EvolutionRecipe] = []
var slot_fused_partners: Array[TrinketEffect] = []


func _ready() -> void:
	_ensure_slot_size()


func _ensure_slot_size() -> void:
	var target: int = maxi(TOTAL_SLOTS, unlocked_slots)
	while slots.size() < target:
		slots.append(null)
	while slot_enabled.size() < target:
		slot_enabled.append(true)
	while slot_levels.size() < target:
		slot_levels.append(1)
	while slot_evolution_recipes.size() < target:
		slot_evolution_recipes.append(null)
	while slot_fused_partners.size() < target:
		slot_fused_partners.append(null)


func flat_index(skill_idx: int, row_idx: int) -> int:
	return clampi(skill_idx, 0, SKILL_COUNT - 1) * SLOTS_PER_SKILL + clampi(row_idx, 0, SLOTS_PER_SKILL - 1)


func is_slot_enabled(index: int) -> bool:
	_ensure_slot_size()
	if index < 0 or index >= slot_enabled.size():
		return false
	return slot_enabled[index]


func set_slot_enabled(index: int, enabled: bool) -> void:
	_ensure_slot_size()
	if index < 0 or index >= slots.size():
		return
	if slot_enabled[index] == enabled:
		return
	slot_enabled[index] = enabled
	loadout_changed.emit()


func toggle_slot_enabled(index: int) -> void:
	set_slot_enabled(index, not is_slot_enabled(index))


func get_slot_level(index: int) -> int:
	_ensure_slot_size()
	if index < 0 or index >= slot_levels.size():
		return 1
	return slot_levels[index]


func get_slot_evolution(index: int) -> EvolutionRecipe:
	_ensure_slot_size()
	if index < 0 or index >= slot_evolution_recipes.size():
		return null
	return slot_evolution_recipes[index]


func get_slot_fused_partner(index: int) -> TrinketEffect:
	_ensure_slot_size()
	if index < 0 or index >= slot_fused_partners.size():
		return null
	return slot_fused_partners[index]


func find_slot_by_id(aug_id: StringName) -> int:
	_ensure_slot_size()
	for i: int in range(TOTAL_SLOTS):
		if slots[i] != null and slots[i].trinket_id == aug_id:
			return i
	return -1


func apply_evolution_recipe(recipe: EvolutionRecipe) -> bool:
	_ensure_slot_size()
	if recipe == null:
		return false
	var primary_idx: int = find_slot_by_id(recipe.primary_augment_id)
	if primary_idx < 0 or slot_levels[primary_idx] < 9 or slot_evolution_recipes[primary_idx] != null:
		return false

	if recipe.is_fusion:
		var sec_idx: int = find_slot_by_id(recipe.secondary_augment_id)
		if sec_idx < 0 or sec_idx == primary_idx or slot_levels[sec_idx] < 9 or slot_evolution_recipes[sec_idx] != null:
			return false
		# Merge secondary Lv.9 augment directly into primary orb, upgrading to Lv.10 & freeing the secondary slot!
		slot_fused_partners[primary_idx] = slots[sec_idx]
		slot_evolution_recipes[primary_idx] = recipe
		slot_levels[primary_idx] = 10
		slots[sec_idx] = null
		slot_levels[sec_idx] = 1
		slot_enabled[sec_idx] = true
		slot_evolution_recipes[sec_idx] = null
		slot_fused_partners[sec_idx] = null
	else:
		slot_evolution_recipes[primary_idx] = recipe
		slot_levels[primary_idx] = 10

	loadout_changed.emit()
	return true


func upgrade_slot(index: int, wrap_for_testing: bool = false, cap_before_evolution: bool = false) -> int:
	_ensure_slot_size()
	if index < 0 or index >= slots.size() or slots[index] == null:
		return 1
	var max_lv: int = maxi(1, slots[index].max_level)
	if cap_before_evolution and max_lv >= 10:
		max_lv = 9
	if slot_levels[index] < max_lv:
		slot_levels[index] += 1
	elif wrap_for_testing:
		slot_levels[index] = 1
	loadout_changed.emit()
	return slot_levels[index]


## Duplicate pickup levels up the existing augment (wherever it is slotted); new augments go into the first empty slot.
func add_or_upgrade_trinket(trinket: TrinketEffect) -> int:
	_ensure_slot_size()
	if trinket == null:
		return 0

	for i: int in range(TOTAL_SLOTS):
		if slots[i] != null and slots[i].trinket_id == trinket.trinket_id:
			return upgrade_slot(i, false, true)

	for i: int in range(TOTAL_SLOTS):
		if slots[i] == null:
			slots[i] = trinket
			slot_enabled[i] = true
			slot_levels[i] = 1
			slot_evolution_recipes[i] = null
			slot_fused_partners[i] = null
			loadout_changed.emit()
			return 1

	return 0


func get_skill_augments(skill_idx: int) -> Array[TrinketEffect]:
	_ensure_slot_size()
	var result: Array[TrinketEffect] = []
	var base: int = clampi(skill_idx, 0, SKILL_COUNT - 1) * SLOTS_PER_SKILL
	for r: int in range(SLOTS_PER_SKILL):
		var idx: int = base + r
		if slot_enabled[idx] and slots[idx] != null:
			result.append(slots[idx])
			if slot_fused_partners[idx] != null:
				result.append(slot_fused_partners[idx])
		else:
			result.append(null)
	return result


func get_skill_levels(skill_idx: int) -> Array[int]:
	_ensure_slot_size()
	var result: Array[int] = []
	var base: int = clampi(skill_idx, 0, SKILL_COUNT - 1) * SLOTS_PER_SKILL
	for r: int in range(SLOTS_PER_SKILL):
		var idx: int = base + r
		if slot_enabled[idx] and slots[idx] != null:
			result.append(slot_levels[idx])
			if slot_fused_partners[idx] != null:
				result.append(10)
		else:
			result.append(slot_levels[idx])
	return result


## Backwards-compatible helper (returns M1 column + any legacy slot 3 if set directly in tests).
func get_active_trinkets() -> Array[TrinketEffect]:
	_ensure_slot_size()
	var result: Array[TrinketEffect] = []
	for i: int in range(SLOTS_PER_SKILL):
		result.append(slots[i] if slot_enabled[i] else null)
	return result


func get_active_levels() -> Array[int]:
	_ensure_slot_size()
	var result: Array[int] = []
	for i: int in range(SLOTS_PER_SKILL):
		result.append(slot_levels[i])
	return result


func swap_slots(index_a: int, index_b: int) -> void:
	_ensure_slot_size()
	if index_a < 0 or index_b < 0 or index_a >= TOTAL_SLOTS or index_b >= TOTAL_SLOTS:
		return
	if index_a == index_b:
		return
	var tmp_t: TrinketEffect = slots[index_a]
	slots[index_a] = slots[index_b]
	slots[index_b] = tmp_t

	var tmp_e: bool = slot_enabled[index_a]
	slot_enabled[index_a] = slot_enabled[index_b]
	slot_enabled[index_b] = tmp_e

	var tmp_l: int = slot_levels[index_a]
	slot_levels[index_a] = slot_levels[index_b]
	slot_levels[index_b] = tmp_l

	var tmp_r: EvolutionRecipe = slot_evolution_recipes[index_a]
	slot_evolution_recipes[index_a] = slot_evolution_recipes[index_b]
	slot_evolution_recipes[index_b] = tmp_r

	var tmp_p: TrinketEffect = slot_fused_partners[index_a]
	slot_fused_partners[index_a] = slot_fused_partners[index_b]
	slot_fused_partners[index_b] = tmp_p
	loadout_changed.emit()


func move_slot(from_index: int, to_index: int) -> void:
	swap_slots(from_index, to_index)


func set_slot(index: int, trinket: TrinketEffect, level: int = 1, enabled: bool = true) -> void:
	_ensure_slot_size()
	if index < 0 or index >= TOTAL_SLOTS:
		return
	slots[index] = trinket
	slot_levels[index] = maxi(1, level)
	slot_enabled[index] = enabled
	slot_evolution_recipes[index] = null
	slot_fused_partners[index] = null
	loadout_changed.emit()


func clear_all() -> void:
	_ensure_slot_size()
	for i: int in range(TOTAL_SLOTS):
		slots[i] = null
		slot_enabled[i] = true
		slot_levels[i] = 1
		slot_evolution_recipes[i] = null
		slot_fused_partners[i] = null
	loadout_changed.emit()


func get_sequence_summary() -> String:
	_ensure_slot_size()
	var skill_labels: PackedStringArray = PackedStringArray(["M1", "M2", "Shift", "R"])
	var parts: PackedStringArray = PackedStringArray()
	for s: int in range(SKILL_COUNT):
		var names: PackedStringArray = PackedStringArray()
		var base: int = s * SLOTS_PER_SKILL
		for r: int in range(SLOTS_PER_SKILL):
			var idx: int = base + r
			if slots[idx] != null and slot_enabled[idx]:
				var evo: EvolutionRecipe = slot_evolution_recipes[idx]
				names.append(evo.result_name if evo != null else slots[idx].get_effective_name(slot_levels[idx]))
		if not names.is_empty():
			parts.append("%s[%s]" % [skill_labels[s], "->".join(names)])
	if parts.is_empty():
		return "Base Kit"
	return " | ".join(parts)
