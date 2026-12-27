class_name EvolutionRecipe
extends Resource

## Editable Evolution (Augment Lv.9 + Trinket Lv.1+) OR Fusion (Augment Lv.9 + Augment Lv.9 -> 1 Orb) recipe!
## Open any .tres file in res://resources/evolutions/ in Godot's Inspector to rename, recolor, or change ingredients.

@export var recipe_id: StringName = &"evo_custom"
@export var result_name: String = "Custom Evolution"
@export_multiline var result_description: String = "Upgrades the augment into its evolved form."
@export var result_color: Color = Color(1.0, 0.85, 0.25, 1.0)

@export_group("Recipe Requirements")
## True = Path 2 (2 Lv.9 Augments merge into 1 orb, freeing a slot). False = Path 1 (Lv.9 Augment + Owned Trinket).
@export var is_fusion: bool = false
## Primary Augment ID (must be Lv.9 — e.g. explode, vortex, ignite, poison, twin, enlarge, zigzag, echo).
@export var primary_augment_id: StringName = &"explode"
## For Fusions only: Secondary Augment ID (must also be Lv.9).
@export var secondary_augment_id: StringName = &""
## For Trinket Evolutions only: Required Character Trinket ID (only needs Lv.1+ owned — e.g. m2_stack, ult_cdr, vitality, armor, haste, swiftness).
@export var required_trinket_id: StringName = &""
## Higher priority recipes appear first when multiple upgrades are ready (Fusions = 10, Trinket Evolutions = 5).
@export_range(1, 20, 1) var priority: int = 5
