---
name: add-trinket
description: Step-by-step workflow to implement a new trinket Resource, modifier script, and sequence-order test.
---

# Add Trinket Skill

Follow this checklist whenever adding a new trinket to Trinket Roguelike.

## Architecture
- Slots are evaluated **left to right**. Each trinket transforms the attack/projectile pipeline produced by everything before it.
- Every attack enforces hard caps:
  - `MAX_PROJECTILES_PER_ATTACK`
  - `MAX_CHAIN_DEPTH`

## Steps
1. **Create the Trinket Script** in `scripts/trinkets/trinket_<name>.gd`:
   - Extend `TrinketEffect` (base `Resource` class with `id`, `display_name`, `description`, `icon: Texture2D`, and `@export` tuning values).
   - Override the sequence modifier hook(s) (e.g., `modify_attack_plan(...)` / `on_projectile_spawn(...)` / `on_projectile_step(...)` / `on_projectile_trigger(...)`).
   - Ensure zero runtime node allocations — operate on pooled projectile data structs/arrays only.
2. **Create the Editable `.tres` Resource** in `resources/trinkets/<name>.tres`:
   - Assign display name, description, and default `@export` values so Jarvin can tweak numbers and drop in a 2D icon in the Inspector.
3. **Weapon-Specific Behavior**:
   - Verify how the trinket behaves on Gun, Sword, and Magic per `GDD.md`.
4. **Add Order Tests**:
   - Add tests in `tests/` verifying both `<NewTrinket> -> <Existing>` and `<Existing> -> <NewTrinket>`, plus hard-cap enforcement.
5. **Update Obsidian Note**:
   - Document the new trinket and its tunable fields in `Databank/`.
