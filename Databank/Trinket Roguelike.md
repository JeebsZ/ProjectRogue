# Trinket Roguelike — Project Note

**Engine:** Godot 4.7.2-stable (win64) (`C:\GAMEDEV\GODOT\Godot_v4.7.2-stable_win64.exe`)  
**Steam Add-on (Planned for Milestone 5/6):** GodotSteam GDExtension v4.24 (Steamworks SDK 1.65, `codeberg.org/godotsteam`)  
**Project Folder:** `c:\GAMEDEV\RoguelikeProject`  
**GitHub Repo:** https://github.com/JeebsZ/ProjectRogue.git (`main`)

## Design Decisions Locked In
- **Camera:** Third-person over-the-shoulder (Risk of Rain 2 style) with mouse-look and center crosshair aiming.
- **Shooting:** Auto-fire enabled by default (editable in `resources/weapons/starter_gun.tres`).
- **Art Workflow:** Unity Prefab / Unreal Blueprint style — every entity is an editable `.tscn` scene with a dedicated `Visuals` node and `@export` / `.tres` Inspector properties.

## Milestone Progress
- [x] **Setup:** Godot 4.7.2 & GodotSteam v4.24 verified; `GDD.md`, `CLAUDE.md`, 4 subagents (`.claude/agents/`), and 4 skills (`.claude/skills/`) created.
- [x] **Milestone 1:** Movement, third-person over-the-shoulder camera, starter gun with auto-fire, and zero-allocation pooled bullets (`MultiMeshInstance3D`, 600-bullet capacity).
- [x] **Milestone 2:** Four starter trinkets (`Twin`, `Enlarge`, `Zigzag`, `Explode`) with left-to-right sequence engine, pooled explosion chains, and Tab drag-to-reorder UI (solo pause toggle; never pauses in co-op).
- [x] **Milestone 3:** Pooled enemies (`EnemyPool`, 320-cap `MultiMeshInstance3D` with Swarmer/Rusher/Spitter), `CharacterData` (100 base HP), empty starting loadout, Lv.1–9 + Lv.10 Evolution trinkets, pooled XP gems (`XpPool`), Level-Up 1-of-3 UI, Win/Lose & Restart screens (`RunManager`). *(Awaiting Jarvin's playtest feedback)*
- [ ] **Milestone 4:** Sword and Magic weapons.
- [ ] **Milestone 5:** Boss + friends playtest.
- [ ] **Milestone 6:** Steam Leaderboards (GodotSteam) & polish.

## Changelog
### 2026-12-25 — Setup & Milestone 1
- Created `GDD.md`, `CLAUDE.md`, `.claude/agents/` (`gameplay`, `performance`, `netcode`, `qa`), and `.claude/skills/` (`godot-conventions`, `add-trinket`, `object-pooling`, `run-and-test`).
- Initialized Godot 4.7 project (`project.godot`) with `Environment`, `Player`, and `Enemy` physics layers and WASD/Space/Mouse controls.
- Built Milestone 1 prefab-style scenes:
  - `scenes/main.tscn` — Playable arena with lighting, `CombatAuthority`, `Player`, and `HUD`.
  - `scenes/player/player.tscn` — Third-person `CharacterBody3D` with decoupled `PlayerInput` -> `InputState` and swappable `Visuals/`.
  - `scenes/camera/camera_rig.tscn` — Over-the-shoulder `SpringArm3D` + `Camera3D` with Inspector-editable shoulder offset, arm length, and FOV.
  - `scenes/weapons/gun.tscn` + `resources/weapons/starter_gun.tres` — Auto-fire gun prefab and editable weapon data asset.
  - `scenes/combat/projectile_pool.tscn` — 600-bullet zero-allocation `MultiMeshInstance3D` pool with Inspector-swappable `bullet_mesh` and `bullet_material`.
  - `scenes/arena/arena.tscn` — 60x60 placeholder arena with walls and cover pillars.
  - `scenes/ui/hud.tscn` — Crosshair and live FPS / bullet pool HUD.
- Added headless smoke & 500-projectile pool test (`tests/test_milestone1.gd`).

### 2026-12-25 — Spherical Bullets & Pooled Ballistic Physics (Option A)
- Switched placeholder bullet mesh in `scenes/combat/projectile_pool.tscn` from `BoxMesh` to low-poly `SphereMesh` (`0.32` uniform scale in `starter_gun.tres`).
- Added pooled ballistic physics in `scripts/combat/projectile_pool.gd` & `scripts/weapons/weapon_data.gd`: simulated gravity drop (`gravity_scale = 0.65`), optional air `drag`, and swept `SphereShape3D` collision with surface-normal reflection hooks (`base_bounces = 0` on starter gun; ready for future Bounce/Ricochet trinkets).
- Verified with headless 500-projectile + gravity-drop test (`nodes_delta=0, orphans=0`).

### 2026-12-26 — Jump & Land Dust VFX, Earthy SFX, and Squash & Stretch
- Added zero-allocation `MultiMeshInstance3D` VFX pool (`scenes/vfx/vfx_pool.tscn`, `scripts/vfx/vfx_pool.gd`) with editable `.tres` dust presets (`resources/vfx/jump_dust.tres`, `resources/vfx/land_dust.tres`) for color, puff count, ring radius, speed, scale, and lifetime.
- Added earthy jump & land SFX support on `Player` (`JumpSfxPlayer`, `LandSfxPlayer`) with Inspector-editable `AudioStream`, volume, and pitch variance (synth fallback removed; ready for real CC0 foley `.ogg`/`.wav` clips in `assets/audio/sfx/`).
- Added foot-pivoted 2D-animation-style squash & stretch (`jump_stretch_scale`, `land_squash_scale`, `squash_recover_speed`) on `PlayerController` (`scripts/player/player_controller.gd`).

### 2026-12-26 — JumpSFX.wav Integration & Auto-Aim Nearest Enemy Gate
- Wired `SFX/JumpSFX.wav` to both `Jump Sfx` and `Land Sfx` in `scenes/player/player.tscn` with Inspector-editable `jump_sfx_base_pitch` (`1.04`), `land_sfx_base_pitch` (`0.88`), and `sfx_pitch_variance` (`0.08`).
- Updated `GunController` & `WeaponData` (`starter_gun.tres`) so auto-fire only fires when an enemy (Layer 3) is within `attack_range` (`22.0m`) and auto-aims at the nearest enemy (holding Left-Click still allows manual fire anytime).
- Added 3 placeholder red `TargetDummies` on Layer 3 (`Enemy`) in `scenes/arena/arena.tscn` and live `LOCKED` / `NONE` target indicator in `HUD`.
- Updated `CLAUDE.md` to record standing approval for project file edits.

### 2026-12-26 — Forward Aim Cone, Physical Gun Aiming, Dynamic Speed FOV & Motion Trail
- Fixed auto-aim shooting behind the gun: added `auto_aim_cone_degrees` (`70°` forward cone in `WeaponData` / `starter_gun.tres`) so auto-aim only locks enemies in front of the player, and rotated both `GunController` and `Player` visuals toward the locked target so bullets always fire straight out of the barrel.
- Added dynamic speed-based FOV on `CameraRig` (`enable_speed_fov`, `max_speed_fov_boost = 10°`, `fov_reference_speed`, `fov_smooth_speed`).
- Added zero-allocation stylized speed ribbon trail (`scripts/vfx/motion_trail.gd` attached as `MotionTrail` in `scenes/player/player.tscn`) anchored at feet level (`y = 0.06`, grounded-only) plus pooled footstep run dust puffs (`resources/vfx/run_dust.tres`) with Inspector-editable color, size, width, interval, and lifetime.

### 2026-12-26 — Milestone 2: Four Starter Trinkets & Drag-to-Reorder Sequence Engine
- Created modular trinket architecture (`scripts/trinkets/`): `TrinketEffect` base resource, zero-allocation `ProjectileSpec` scratch pool & `TrinketSequenceEvaluator`, `TrinketLoadout` (4 starter slots, up to 6), and 4 starter trinket scripts + editable `.tres` resources (`resources/trinkets/twin.tres`, `enlarge.tres`, `zigzag.tres`, `explode.tres`).
- Upgraded `ProjectilePool` and `VfxPool` (`MultiMeshInstance3D`) for zigzag weaving paths, pooled expanding low-poly explosion blasts, and `Explode` trigger boundaries with hard caps (`max_projectiles_per_attack`, `max_chain_depth`) enforced in `CombatAuthority`.
- Built always-visible bottom-center Drag-to-Reorder `TrinketBar` UI (`scenes/ui/trinket_bar.tscn`, `scripts/ui/trinket_bar_ui.gd`, `scripts/ui/trinket_slot_card.gd`): press `Tab` to drag slots left-to-right, with a `Pause While Reordering` toggle for solo play that automatically disables in multiplayer co-op.
- Added automated Milestone 2 QA suite (`tests/test_milestone2.gd`) verifying `Twin -> Explode`, `Explode -> Twin`, `Enlarge -> Explode -> Twin -> Zigzag`, slot reordering, hard caps, and zero runtime node allocations.

### 2026-12-26 — Milestone 2 Polish: Dynamic Explosions, ON/OFF Toggles, Evolutions & Focus Fix
- Disabled default `auto_aim_nearest_enemy` on `WeaponData` (saving Auto-Aim for a future trinket/augment).
- Upgraded `VfxPool` & `CombatAuthority` so trinkets after `Explode` directly modify the explosion: `Explode -> Enlarge` creates a gradually swelling blast, and `Explode -> Zigzag` creates a dragging/crawling zigzag explosion trail (zero-allocation pooled `ActiveBlast`).
- Added Vampire Survivors-style duplicate upgrades & evolutions (`max_level = 3`, e.g., `Prism Split`, `Colossal`, `Storm Weave`, `Supernova`) plus per-slot `ON`/`OFF` toggles and `Lv+` test buttons on `TrinketSlotCard`.
- Fixed Space-bar jump accidentally toggling UI buttons (`FOCUS_NONE` on all trinket UI controls + focus release on close).
- Made ALL trinkets after `Explode` (`Twin`, `Zigzag`, `Enlarge`) transform the **explosion(s) themselves** into pooled `ActiveBlast`s (no extra bullets spawned after `Explode`) and switched the Gun to manual Left-Click fire (`auto_fire = false`; reserved for melee).
- Added explosion knockback affecting both players (rocket-jumpable, no self-damage) and enemies via pre-allocated sphere queries in `CombatAuthority`, plus balanced damage reduction & decay over travel for dragging explosions (all tunable in `resources/trinkets/explode.tres`).
- Preserved airborne knockback momentum in `PlayerController` (`air_acceleration = 12.0`, `air_drag = 0.6`, plus `0.16s` launch grace) so blast-jumps carry cleanly across the full air arc instead of braking mid-air.

### 2026-12-26 — Shooting Polish: Muzzle Flash, Recoil, Blast Flash/Shake, SFX Pools & Floating Damage Numbers
- Added muzzle flash VFX + forward sparks (`VfxPool.spawn_muzzle_flash`), brief `MuzzleLight` (`OmniLight3D`), gun recoil kick, and Inspector-editable `Shoot Sfx` (`AudioStream`) on `GunController` (`scenes/weapons/gun.tscn`).
- Added pooled 3D `SfxPool` (`scenes/audio/sfx_pool.tscn`) for overlapping `Explode` SFX (`explode_sfx` on `resources/trinkets/explode.tres`), hot inner core blast flash in `VfxPool`, and trauma-based `CameraRig` shake on shots & nearby explosions.
- Added airborne / knockback wind SFX controller (`AirWindSfxPlayer` + `air_wind_sfx` on `Player`) that dynamically fades volume & pitch with mid-air speed.
- Added zero-allocation pooled floating damage numbers (`scenes/ui/damage_number_pool.tscn`, `scripts/ui/damage_number_pool.gd`) connected to `CombatAuthority.hit_resolved` — already pops up on red Target Dummies and ready for Milestone 3 enemies.

### 2026-12-26 — Jett-Style Directional Dash & Hold-to-Sprint (`Shift`)
- Added `sprint_dash` (`Shift`) input action in `project.godot`, `InputState`, and `PlayerInput`.
- Implemented Jett-style directional dash on `Shift` press (`dash_speed = 26.0`, `dash_duration = 0.16s`, `dash_cooldown = 1.6s`, zero-gravity burst in WASD direction or forward) transitioning directly into sprint (`sprint_speed = 13.0`) while `Shift` is held.
- Added airy pooled dash wind burst (`resources/vfx/dash_dust.tres`), airborne dash `MotionTrail` emission, camera shake + speed FOV kick, squash-stretch, Inspector-editable `Dash Sfx` (`DashSfxPlayer`), and live `Dash [SHIFT]: READY / cooldown` HUD readout.

### 2026-12-26 — Milestone 3: Pooled Enemies, Character HP, Lv.1–10 Evolutions, Level-Up Picks & Win/Lose Screens
- Added `CharacterData` (`scripts/player/character_data.gd`, `resources/characters/starter_character.tres`) with 100 base HP (editable per future character/class) and Player health/damage/death/reset.
- Updated all 4 trinkets to **Lv.1–9 scaling (size/damage/duration/speed/splits) + Lv.10 Final Evolution** (`max_level = 10`) and cleared starting trinket slots so runs begin empty and earn trinkets via level-up.
- Built zero-allocation `MultiMeshInstance3D` `EnemyPool` (320 cap; `swarmer.tres`, `rusher.tres`, `spitter.tres`) and `XpPool` (320 glowing magnetized XP gems).
- Built `RunManager` (`scripts/core/run_manager.gd`), `LevelUpScreen` (1-of-3 trinket pick modal), `RunEndScreen` (Victory / Defeat + in-place Restart), and HUD HP/XP/Timer/Kills bars.
- Added `tests/test_milestone3.gd` verifying 300 pooled enemies, 100 HP, XP/level-up, death/win, and clean restart with zero node allocations.
- Created editable `scenes/ui/level_up_card.tscn` prefab with concise effect text + flavor text (`flavor_text` on each trinket `.tres`), padded `level_up_screen.tscn`, and a `0.45s` input lock + mouse-release guard to prevent accidental mid-fight autopicks.
- Updated trinket card copy to intentionally reference "bullets" (`Makes bullets larger`, `Makes bullets zigzag`, `Splits bullets into X`, `Explodes on impact`) so players get the "aha!" discovery when reordering trinkets after `Explode`, and tuned `Enlarge` to start at `1.2x` (`+0.3x` per level: `1.2x → 1.5x → 1.8x ...`).
- Increased damage protection i-frames to `1.0s` (with visual blink + red HUD hurt flash, and slightly gentler Rusher speed `5.6`).
- Added temporary startup-synthesized placeholder SFX (`scripts/audio/placeholder_sfx.gd`) for Shoot, Explode, Dash, Air Wind loop, XP pickup, Level-Up fanfare, and Hurt — automatically overridden whenever Jarvin assigns real `.wav`/`.ogg` clips in the Inspector.
- Created central editable `resources/ui/arcade_theme.tres` (thick outlines, drop shadows, arcade palette) and editable `scenes/ui/damage_number.tscn` prefab so Jarvin can swap fonts, backgrounds, and colors across all UIs visually.
- Added zero-allocation pooled Health Pack drops (`scenes/combat/health_pack_pool.tscn`, `scripts/combat/health_pack_pool.gd`) with `2.5%` enemy drop chance, `+20 HP` heal, injured-only magnetization, green `+20` floating heal popups, and heal chime SFX.

### 2026-12-27 — Gigantic Circular Mechanical Hologram Arena
- Replaced the placeholder square box with a 68m-diameter circular mechanical hologram arena (`scenes/arena/arena.tscn`, `scripts/arena/holo_arena_controller.gd`) featuring a rotating centerpiece projector, 16-segment outer mechanical gear ring, expanding hologram `ScanWave`, and pre-allocated pooled ramps/pillars/cover walls (zero runtime allocations).
- Created `BiomeData` (`scripts/arena/biome_data.gd`) and 4 editable biome presets (`resources/biomes/sunken_ruins.tres`, `frost_spire.tres`, `volcanic_core.tres`, `cyber_grid.tres`).
- Every `shift_interval_seconds` (default `150s` = 2.5 min, or press `B` anytime to test), the outer & center rings rotate and **SNAP-LOCK** with heavy mechanical SFX + camera rumble + HUD banner, then sweep a hologram wave that materializes a randomized new biome into solid reality.
- Updated `EnemyPool` to circular arena bounds (`arena_radius = 32.0`).

### 2026-12-27 — Player Stat Augments, Downward Aim Fix & World War Z Climbing
- Widened `PlayerInput` downward camera pitch to `-82°` (`max_pitch_deg = 75°`) so players can aim cleanly downward from ramps and high vantage points.
- Added World War Z-style wall climbing & zombie-pyramid stacking in `EnemyPool` (pre-allocated ray probes + bounded neighbor shoulder-stacking, zero allocations) so melee swarms climb walls and stack on top of each other to reach elevated players.
- Created `PlayerAugment` (`scripts/trinkets/player_augment.gd`) and 4 editable passive player stat augments (`resources/augments/vitality.tres`, `swiftness.tres`, `armor.tres`, `haste.tres`) that appear in Level-Up picks (`Lv.1–9 + Lv.10 Evolution`) and upgrade Max HP, Speed, Armor, Fire Rate, and Dash Cooldown without consuming weapon sequence slots.

### 2026-12-27 — 4-Skill Augment Matrix, Pistolero & Blademaster Kits, Elite Enemies & Void Fix
- Locked in new terminology in `CLAUDE.md`: **Trinkets** = character upgrades/passives; **Augments** = skill/weapon sequence modifiers slotted under each skill.
- Built the compact bottom-right **4-Skill (`M1`, `M2`, `Shift`, `R`) × 3-Orb Augment Matrix** (`scripts/ui/augment_orb_slot.gd`, `scripts/ui/trinket_bar_ui.gd`, `scenes/ui/trinket_bar.tscn`) — press `Tab` to drag augment orbs between ANY skill column and right-click orbs to toggle ON/OFF.
- Implemented full 4-skill kits for **Pistolero** (`M1 Shoot`, `M2 Nade`, `Shift Dash`, `R Bullet Storm`) and **Blademaster** (`resources/characters/blademaster.tres`, `130 HP`, `M1 Auto-Slash`, `M2 Shockwave Cleave`, `Shift Dash`, `R Whirlwind Blade`), swappable live with `[C]`.
- Added Risk of Rain 2-style **Rare / Elite Enemies** (`Blazing` crimson-orange, `Overloading` electric cyan, `Titan` gold with knockback resistance) in `EnemyPool`.
- Raised outer arena barrier walls to `20m` + added void fall-off safety respawn in `PlayerController`.
- Hid melee class (`Blademaster`) for now to focus on **Pistolero**; added skill SFX (`NadeSfxPlayer`, `UltSfxPlayer`, plus `R` volley shots and Dash carpet-bomb blasts).
- Implemented full **Shift (Dash) Augments**: `Explode` = start-to-end carpet bomb, `Enlarge` = extended dash distance, `Zigzag` = Flash-style insta-dodge with i-frames, `Twin` = Waylay-style multi-charge dash.
- Fixed per-skill `skill_index` tracking in `ProjectilePool` & `CombatAuthority` so `M2` (Nade) and `R` (Bullet Storm) follow the exact same left-to-right Augment sequence logic as `M1`.
- Added 4 new Augments (`Ignite` burn DoT, `Venom` stacking poison + slow, `Vortex` vacuum epicenter pull, `Echo` ARAM-style delayed repeat cast on M1/M2/R) and 2 new Character Trinkets (`Chrono Core` Ult CDR + evolved duration, `Bandolier` M2 stacked grenade charges + M2 CDR).
- Implemented full left-to-right combo matrix & evolutions:
  - **Poison (10-stack, % chance, resists) → Lv.10 Toxin (% max-HP DPS + weakens):** M2 Poison Cloud, Dash floor trail, `Explode -> Poison` cloud, `Poison -> Twin` (2x), `Poison -> Zigzag` (crit), `Poison <-> Ignite` (2x DPS), `Poison -> Explode (-> Enlarge)` spread on death.
  - **Ignite (% chance, resists) → Lv.10 Magma:** M2 Molotov, Dash burn-on-contact, `Explode -> Ignite` fire zone, `Ignite -> Twin/Zigzag/Explode` combos.
  - **Vortex (triggers on wall/floor/enemy) → Lv.10 Blackhole (melts then flings randomly):** M2 Gravity Bomb stun, Dash drag-back-to-start, `Explode -> Vortex`, `Vortex -> Twin/Zigzag(jiggle-stun)/Enlarge/Poison/Ignite`.
  - **Echo → Lv.10 Shadow Clone (6 Mirage-style holographic clones mimicking movement & shots):** M1/M2 repeats, Dash clone, R Ultimate duplicate clone in front of you.
- Enabled **Endless Survival Mode** by default (`RunManager.endless_mode = true`) with continuous enemy HP (`+12%/min`) and Elite spawn chance scaling past 15 minutes (toggleable back to timed runs in the Inspector).

### 2026-12-28 — Clean Run Reset Fix, Expanded 96m Greyboxed Arena & Biome Environmental Hazards
- **Fixed Restart Leak Bug:** Added `CombatAuthority.reset_for_new_run()`, `VfxPool.reset_pool()`, and `DamageNumberPool.reset_pool()`, and expanded `PlayerController.reset_for_new_run()` so pressing **Restart** cleanly wipes all ground fire/poison/blackhole hazard zones, scheduled Echo casts, active projectiles/VFX/damage popups, hologram clones, biome physics modifiers, and player stat scaling back to exact starting state.
- **Expanded Circular Arena & Greyboxed Playable Zones:** Increased arena diameter from `68m` to **`96m`** (`arena_radius = 48.0`, `EnemyPool.arena_radius = 45.5`) with 24 outer mechanical ring segments and pre-allocated multi-tier greybox zones in `HoloArenaController`: **Elevated Overhang Decks** (walkable roof + shaded under-pass), **Wide Ramps** connecting floor directly to overhangs, **Sky Bridges** spanning between overhangs, **Monumental Arches**, plus pillars and cover walls — all zero-allocation pooled and materializing cleanly out of the hologram scan wave.
- **Biome-Specific Environmental Hazards & Floor Physics** (editable per biome in `resources/biomes/*.tres`):
  - **Sunken Ruins:** 4 glowing **Ancient Wind Geyser Updraft Pads** that launch you (and nearby enemies) skyward onto overhangs.
  - **Frost Spire:** **Slippery Ice Floors** (`floor_traction = 0.16`) + telegraphed **Falling Icicles** that shatter on impact.
  - **Volcanic Core:** Occasional telegraphed **Raining Meteors / Magma Plumes** that blast on impact and leave a brief magma burn pool.
  - **Holo-Nexus:** **Cyber Speed & Low-Gravity** (`+14%` speed, `0.82x` gravity) + expanding **Holographic Pulse Rings** to jump or Jett-dash over.
- Updated `tests/test_milestone3.gd` with a regression check for ground hazard/scaling cleanup on Restart and Frost Spire slippery ice physics — all 3 QA suites pass (`nodes_delta=0, orphans=0`).

### 2026-12-28 — Killer Cause on Defeat, Projected 2D UV AoE Decals, Mob-Affecting Hazards & Sky-Hooker Elite
- **Death Screen Killer Tracking:** Added `last_damage_source` tracking on `PlayerController.take_damage()` and displayed **`Killed by: <Source>`** on `RunEndScreen` (`scripts/ui/run_end_ui.gd`) — reports exact enemy/affix names (e.g. `Blazing Rusher`, `Spitter Bolt`, `Sky-Hooker Elite`) and environmental hazards (`Falling Icicle`, `Volcanic Meteor`, `Holo-Pulse Ring`).
- **Projected 2D UV AoE Decals:** Upgraded all Frost Spire icicle telegraphs, Volcanic Core meteor telegraphs, and Sunken Ruins updraft pads in `HoloArenaController` to Godot 3D `Decal` projections (`12m` vertical projection depth) with top-surface raycasting so AoE circles render cleanly on top of **sky bridges, overhangs, ramps, and floors** (and icicles/meteors land on top of bridges/overhangs!).
- **All Biome Hazards Affect Mobs:** Sunken Ruins updrafts continuously launch wandering enemies skyward; Frost Spire icicles & Volcanic Core meteors damage/knock back/ignite mobs; Holo-Nexus expanding pulse rings zap & knock back grounded mobs via `EnemyPool.apply_ring_damage()`.
- **New Anti-Air Elite — Sky-Hooker (`resources/enemies/sky_hooker.tres`):** Tall violet-magenta elite (capped to 1 early, 2 after 2 mins) that detects airborne/rocket-jumping players, predicts their flight path, locks a pulsing crimson targeting laser + reticle (`0.65s` telegraph), and **yoinks** them out of the sky unless they **Shift-Dash** or dodge out of the intercept zone! Built cleanly on `EnemyData` so future Bosses can reuse the exact same hook mechanic.

### 2026-12-28 — Weaponized Shift Sprint (Fire/Poison Trails, Mini-Landmines, Combos & Vacuum Drag)
- **Sprint Ignite Trail (`PlayerController._step_sprint_augments`):** Sprinting with `Ignite` slotted under `Shift` leaves a burning trail behind you — starts small at `1 DPS` (`Lv.1`) and scales width, length (duration), and DPS as it levels up (and Poison follows the same trail geometry).
- **Shift Sprint Combos:** `Twin` spawns multiple parallel trail/mine lines side-by-side; `Zigzag` weaves the trail/mines in a sine zigzag pattern; `Enlarge` dramatically widens the trail and mine blast radius.
- **Shift + Explode Rebalance & Mini-Landmines:** Reduced Lv.1 Dash carpet-bomb damage (`6.0 + 2.5/lv`), and added zero-allocation pooled proximity **Mini-Landmines** (`MultiMeshInstance3D`, 40-cap in `CombatAuthority`) dropped behind you while sprinting that arm and detonate when enemies step on them (also wiped cleanly on Restart).
- **Shift + Vortex (Vacuum Drag):** Continuously pulls nearby enemies toward you while sprinting — dangerous on its own, deadly when paired with fire trails or landmines!
- Expanded `CombatAuthority.MAX_HAZARD_ZONES` to `128` and verified all 3 QA suites (`m1=0, m2=0, m3=0`, `nodes_delta=0, orphans=0`).

### 2026-12-28 — Merged Evolution & Fusion System (Path 1 + Path 2), Mystery `???` Recipes & 45-Min Run Target
- Created editable `EvolutionRecipe` resource (`scripts/trinkets/evolution_recipe.gd`) and 14 editable `.tres` recipes in `resources/evolutions/` wired into `RunManager.evolution_recipes` (`scenes/main.tscn`):
  - **6 Path 2 Augment + Augment Fusions (`priority = 10`):** Two Lv.9 Augments merge into **1 Lv.10 Super-Orb**, firing BOTH Lv.10 effects from a single orb and freeing up the second orb slot!
  - **8 Path 1 Augment + Trinket Evolutions (`priority = 5`):** One Lv.9 Augment + its matching Character Trinket owned at `Lv.1+` (no need to max Trinkets!).
- Regular Level-Up pickups now cap Augments at `Lv.9` so `Lv.10` Evolutions & Fusions are earned strictly through recipes.
- Built the **Evolutions & Fusions** choice panel inside the `[TAB]` menu (`scripts/ui/trinket_bar_ui.gd`) with:
  - Pulsing `★ EVOLUTION READY! ([TAB])` indicator during combat when upgrades are ready.
  - Manual choice when multiple recipes are ready at once (e.g., `Explode + Vortex` Fusion vs. `Explode + Bandolier` Evolution), with Fusions sorted first.
  - **Mystery `???` Recipes** list for undiscovered/unmet combos.
- Updated `RunManager.run_target_seconds` to **`2700.0`** (45 minutes, with `endless_mode` toggleable in the Inspector).
- Verified all 3 QA suites (`m1=0, m2=0, m3=0`, `nodes_delta=0, orphans=0`).
- Fixed `Attempted to free a locked object` error when clicking Evolution/Fusion buttons in `TrinketBarUI` (switched to `queue_free()` + deferred UI refresh) and compacted the **EVOLVE / FUSE** panel to 1-line buttons with full descriptions on hover tooltips.

### 2026-12-28 — Vampire Survivors Horde Director, Time HP/Damage Scaling & 550-Mob Optimization
- Upgraded `EnemyPool` (`scripts/enemies/enemy_pool.gd`) to a **550-enemy cap** (`MultiMeshInstance3D` single draw call) with time-sliced physics raycasts (`(i + _sim_tick) & 3 == 0` + cached `_support_y`) cutting per-frame raycast cost by ~80% so massive hordes run smoothly without lag.
- Added a **Vampire Survivors Horde Director** (all Inspector-editable on `EnemyPool`):
  - Cluster pack spawning (`base_batch_size = 3` → `max_batch_size = 12`) with a rising minimum active horde floor (`starting_horde_floor = 14` → `max_horde_floor = 260`).
  - Periodic **Wave Events** (every `~38s`, speeding up over time): **Enclosing Ring Surrounds**, **Dual Opposite-Side Rush Phalanxes**, and **Elite Vanguard Packs**.
- Added **Time Scaling** (`hp_scale_per_minute = +14%/min`, gentle `damage_scale_per_minute = +4%/min` capped at `2.5x` so Armor & Vitality stay meaningful).
- **Early-Game Balance Pass:** Tuned basic mobs for crisp early 1-shots (`Swarmer` `10 HP / 2 XP`, `Rusher` `9 HP / 3 XP`, `Spitter` `12 HP / 4 XP`, `Sky-Hooker` `25 XP`), raised `RunManager` XP curve (`base_xp_required = 45`, `1.28x + 18/lv`), gated all Elites & Elite Waves behind `elite_unlock_seconds = 90s` (`elite_xp_multiplier = 2`), and bumped `hp_scale_per_minute` to `+22%/min` so mobs grow tankier smoothly while reserving big multi-level XP bursts for future Bosses/Mini-Bosses.
- **XP Gem Rarities & Rare Power-Up Drops:**
  - Upgraded `XpPool` (`scripts/combat/xp_pool.gd`) to 600-cap with 4 visual rarity tiers by XP value (**Blue** `1–3 XP` smallest → **Green** `4–7 XP` → **Red** `8–19 XP` → **Purple** `20+ XP` largest) plus overflow merging and `trigger_global_vacuum()`.
  - Upgraded `HealthPackPool` (`scripts/combat/health_pack_pool.gd`) with low-rate rare power-up drops: **Heal** (`1.5%`, green), **XP Vacuum** (`0.5%`, cyan — sucks every XP gem on the map straight to you), and **Nuke / Kill All Mobs** (`0.25%`, fiery orange-red — obliterates every active enemy on the arena via `EnemyPool.kill_all_enemies()` with shockwave VFX & shake).
  - Verified all 3 QA suites (`m1=0, m2=0, m3=0`, `nodes_delta=0, orphans=0`).

### 2026-12-28 — One-Click Windows Playtest Export & Git/GitHub Setup
- Added `export_presets.cfg` (Windows x64 self-contained `embed_pck = true` single `.exe`, excluding `tests/`, `Databank/`, `.claude/`, and `exports/`) and one-click `export_playtest.ps1` generating `exports/TrinketRoguelike_Playtest.zip`.
- Added `.gitignore` (Godot 4 + `exports/`), initialized local `git` repository on `main`, and created the initial commit (ready for `gh auth login` -> `gh repo create` + GitHub Release upload).
- Verified all 3 QA suites (`m1=0, m2=0, m3=0`, `nodes_delta=0, orphans=0`).

### 2026-12-28 — Developer Sandbox & Combo Tester (`[F1]`)
- Created toggleable **`[F1]` Developer Sandbox** (`scenes/ui/debug_sandbox.tscn`, `scripts/ui/debug_sandbox_ui.gd`) wired into `scenes/main.tscn` (`@export var enabled: bool = true` so it can be turned off with 1 checkbox for release).
- Includes **God Mode**, **Grant Lv.9** instant toggle, one-click buttons for all 8 Augments & 6 Character Trinkets, **Max All Slotted -> Lv.9**, **Grant All Trinkets (Lv.1)**, **Open `[TAB]` Evolutions**, **Clear All Slots**, **Shift Next Biome**, **Spawn 20 Test Mobs**, **Spawn Sky-Hooker Elite**, **Kill All Mobs**, and **Full Heal**.
- Verified all 3 QA suites (`m1=0, m2=0, m3=0`, `nodes_delta=0, orphans=0`).
- Fixed `Attempted to free a locked object` error when clicking Evolution/Fusion buttons in `TrinketBarUI` (switched to `queue_free()` + deferred UI refresh) and compacted the **EVOLVE / FUSE** panel to 1-line buttons with full descriptions on hover tooltips.

### 2026-12-28 — Vampire Survivors Horde Director, Time HP/Damage Scaling & 550-Mob Optimization
- Upgraded `EnemyPool` (`scripts/enemies/enemy_pool.gd`) to a **550-enemy cap** (`MultiMeshInstance3D` single draw call) with time-sliced physics raycasts (`(i + _sim_tick) & 3 == 0` + cached `_support_y`) cutting per-frame raycast cost by ~80% so massive hordes run smoothly without lag.
- Added a **Vampire Survivors Horde Director** (all Inspector-editable on `EnemyPool`):
  - Cluster pack spawning (`base_batch_size = 3` → `max_batch_size = 12`) with a rising minimum active horde floor (`starting_horde_floor = 14` → `max_horde_floor = 260`).
  - Periodic **Wave Events** (every `~38s`, speeding up over time): **Enclosing Ring Surrounds**, **Dual Opposite-Side Rush Phalanxes**, and **Elite Vanguard Packs**.
- Added **Time Scaling** (`hp_scale_per_minute = +14%/min`, gentle `damage_scale_per_minute = +4%/min` capped at `2.5x` so Armor & Vitality stay meaningful).
- **Early-Game Balance Pass:** Tuned basic mobs for crisp early 1-shots (`Swarmer` `10 HP / 2 XP`, `Rusher` `9 HP / 3 XP`, `Spitter` `12 HP / 4 XP`, `Sky-Hooker` `25 XP`), raised `RunManager` XP curve (`base_xp_required = 45`, `1.28x + 18/lv`), gated all Elites & Elite Waves behind `elite_unlock_seconds = 90s` (`elite_xp_multiplier = 2`), and bumped `hp_scale_per_minute` to `+22%/min` so mobs grow tankier smoothly while reserving big multi-level XP bursts for future Bosses/Mini-Bosses.
- **XP Gem Rarities & Rare Power-Up Drops:**
  - Upgraded `XpPool` (`scripts/combat/xp_pool.gd`) to 600-cap with 4 visual rarity tiers by XP value (**Blue** `1–3 XP` smallest → **Green** `4–7 XP` → **Red** `8–19 XP` → **Purple** `20+ XP` largest) plus overflow merging and `trigger_global_vacuum()`.
  - Upgraded `HealthPackPool` (`scripts/combat/health_pack_pool.gd`) with low-rate rare power-up drops: **Heal** (`1.5%`, green), **XP Vacuum** (`0.5%`, cyan — sucks every XP gem on the map straight to you), and **Nuke / Kill All Mobs** (`0.25%`, fiery orange-red — obliterates every active enemy on the arena via `EnemyPool.kill_all_enemies()` with shockwave VFX & shake).
  - Verified all 3 QA suites (`m1=0, m2=0, m3=0`, `nodes_delta=0, orphans=0`).

### 2026-12-28 — One-Click Windows Playtest Export & Git/GitHub Setup
- Added `export_presets.cfg` (Windows x64 self-contained `embed_pck = true` single `.exe`, excluding `tests/`, `Databank/`, `.claude/`, and `exports/`) and one-click `export_playtest.ps1` generating `exports/TrinketRoguelike_Playtest.zip`.
- Added `.gitignore` (Godot 4 + `exports/`), initialized local `git` repository on `main`, and created the initial commit (ready for `gh auth login` -> `gh repo create` + GitHub Release upload).
- Verified all 3 QA suites (`m1=0, m2=0, m3=0`, `nodes_delta=0, orphans=0`).
