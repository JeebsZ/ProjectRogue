# CLAUDE.md — Trinket Roguelike Project Rules

## Role & Ownership
- **Jarvin** creates all art (low-poly 3D meshes, materials, 2D icons, arena dressing).
- **AI agents** handle code, Godot scenes, resources, architecture, and testing.
- **Engine:** Godot **4.7.2-stable (win64)** located at `C:\GAMEDEV\GODOT\Godot_v4.7.2-stable_win64.exe` (console: `Godot_v4.7.2-stable_win64_console.exe`).
- **Steam Add-on (Deferred to Milestone 5/6):** GodotSteam GDExtension v4.24 (Steamworks SDK 1.65, `codeberg.org/godotsteam`). Do not install without Jarvin's explicit approval.

## Collaboration Rules
1. **Ask before guessing:** Always ask Jarvin before making assumptions on unclear requirements or design judgement calls.
2. **Direct execution approved:** Jarvin granted standing approval for editing, overwriting, and updating files inside this project without pausing for per-file approval (still ask before guessing on unclear design judgement calls).
3. **Workspace boundary:** Only read/write inside `c:\GAMEDEV\RoguelikeProject\` (including the Obsidian vault at `c:\GAMEDEV\RoguelikeProject\Databank\`) unless Jarvin explicitly grants access elsewhere.
4. **Third-party disclosure:** Before installing any third-party skill, plugin, or add-on, explain what it is, where it comes from, and why it is needed, then wait for approval.
5. **End-of-task reporting:** At the end of every task, give a concise summary of what changed and where it was saved, and update the Obsidian project note in `c:\GAMEDEV\RoguelikeProject\Databank\`.

## Editor / Prefab Workflow Rules
Jarvin edits game objects visually like **Unity Prefabs / Unreal Blueprints**:
- Every gameplay entity (Player, CameraRig, Gun, ProjectilePool, Arena, Enemies, Boss) must be its own standalone `.tscn` scene.
- Keep visual nodes (meshes, materials, muzzle points) cleanly separated under a `Visuals` node so Jarvin can swap placeholder shapes for custom 3D art without touching scripts.
- Expose all tunable parameters via `@export` variables in the Inspector and custom `Resource` (`.tres`) data assets (e.g., `WeaponData`, `TrinketData`, `EnemyData`).

## Technical Rules (from GDD.md)
1. **Strict Object Pooling:** Pool and reuse all bullets, enemies, effects, and pickups. **Zero `new()` / `instantiate()` / `queue_free()` during active combat.**
2. **Batched Rendering:** Draw large groups (projectiles, swarm enemies, pickups) using `MultiMeshInstance3D`.
3. **Modular Trinkets:** Each trinket is its own small `Resource` (`.tres`) and script. Slots evaluate left-to-right, and every attack enforces hard caps on projectile count and chain depth.
4. **Co-op Ready Architecture:**
   - Keep player input (`PlayerInput`) strictly separated from simulation/movement/combat logic (`PlayerController`, `CombatAuthority`).
   - Route hit detection and damage resolution through a single authority (`CombatAuthority`) so 1–4 player co-op can be layered in cleanly later.
5. **Performance Target:** Maintain **60 FPS** with **300 enemies and 500 projectiles** active simultaneously, with **flat memory** (no per-frame heap growth or leaks) over a full 15-minute run.

## Terminology Rules (Updated)
- **Trinkets** = Character-based upgrades (Health, Speed, Armor, Haste, passive skills).
- **Augments** = Skill & Weapon sequence modifiers (`Twin`, `Enlarge`, `Zigzag`, `Explode`) slotted into each character's 4 skills (`M1`, `M2`, `Shift`, `R`).
- **Characters** = Risk of Rain 2-style playable kits (e.g., Pistolero, Blademaster) with unique `M1`, `M2`, `Shift`, `R` skills and base stats (`CharacterData`).
- **Rare / Elite Enemies** = Risk of Rain 2-style affixed enemies (`Blazing`, `Overloading`, `Titan`) with boosted size, HP, XP, and special traits.

## Agreed Milestone 1 Design Decisions
- **Camera:** Third-person over-the-shoulder (Risk of Rain 2 style) with mouse-look and center crosshair aiming.
- **Shooting:** Auto-fire enabled by default (toggable via `@export` on weapon/player).
- **Obsidian Vault:** `c:\GAMEDEV\RoguelikeProject\Databank\`
