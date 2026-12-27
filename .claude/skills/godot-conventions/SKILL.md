---
name: godot-conventions
description: Godot 4.7 GDScript coding standards, prefab-style scene layout, and @export / Resource conventions for Trinket Roguelike.
---

# Godot Conventions Skill

Use these conventions whenever creating or editing Godot scenes, scripts, or resources in `c:\GAMEDEV\RoguelikeProject\`.

## Folder Structure
- `scenes/` — Editable prefab-style `.tscn` scenes (`player/`, `camera/`, `weapons/`, `combat/`, `arena/`, `enemies/`, `ui/`).
- `scripts/` — Typed GDScript `.gd` files mirrored by domain (`player/`, `camera/`, `weapons/`, `combat/`, `trinkets/`, `enemies/`, `core/`).
- `resources/` — Editable `.tres` data assets (`weapons/`, `trinkets/`, `enemies/`).
- `assets/` — Jarvin's art assets (models, textures, materials, icons). Never overwrite Jarvin's art without approval.
- `tests/` — Headless GDScript verification scripts.

## Prefab / Blueprint-Style Scene Rules
1. Every reusable gameplay entity is its own `.tscn` scene with a clear root script (`class_name`).
2. Put all placeholder or final 3D meshes under a child `Visuals` (`Node3D`) node so Jarvin can swap art without breaking script node paths.
3. Expose tunable values with `@export` and `@export_group(...)` so they are clean in the Inspector.
4. Store weapon, trinket, and enemy stats in custom `Resource` subclasses (`.tres`) so Jarvin can duplicate and tweak variants without editing code.

## GDScript Rules (Godot 4.7)
- Always use static typing for variables, parameters, and return types (`var speed: float = 8.0`, `func fire() -> void:`).
- Use `class_name` on reusable scripts and `Resource` classes.
- Never allocate objects (`new()`, `instantiate()`, `queue_free()`) inside `_physics_process` or `_process` during combat.
- Prefer signals or explicit authority calls over hardcoded `get_node("/root/...")` paths.
