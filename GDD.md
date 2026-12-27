# Trinket Roguelike — Game Design Document

**Author:** Jarvin Vruize A. Eslao  
**Date:** December 25, 2026

## Pitch
A low-poly 3D survival roguelike where **the order of your trinkets builds your attack**. The same sequence behaves differently on a gun, a sword, or magic.

- **Platform:** PC (Steam), made in Godot 4
- **Players:** Solo first, built so 1–4 player co-op can be added
- **Art:** Low-poly 3D world, 2D item icons, all made by Jarvin
- **Code:** AI agents

## Core Loop
Survive the swarm, level up, pick 1 of 3 trinkets, reorder your slots, break the game, die, post a score, run again. A run targets 15 minutes with a boss at the end.

## The Sequence System
Slots are read left to right. Each trinket changes the result of everything before it.

- `Twin -> Explode`: two shots that each explode
- `Explode -> Twin`: one shot whose blast splits into two
- `Enlarge -> Explode -> Twin -> Zigzag`: one huge shot, a blast that splits in two, both halves zigzagging outward

Start with 4 slots, up to 6. Every attack has a hard cap on projectiles and chain depth, so broken builds stay playable.

## Starter Trinkets

| Trinket | Effect |
| --- | --- |
| **Twin** | Splits into two |
| **Enlarge** | Bigger size and hit area |
| **Zigzag** | Weaving path |
| **Explode** | Bursts on hit or after a time limit |
| Pierce | Passes through enemies |
| Boomerang | Returns to you |
| Homing | Seeks the nearest enemy |
| Freeze | Slows what it hits |
| Echo | Repeats once after a delay |
| Orbit | Circles you before leaving |

*The prototype uses only the first four (Twin, Enlarge, Zigzag, Explode).*

## Weapons

| Weapon | Base attack | Twin | Explode |
| --- | --- | --- | --- |
| Gun | Fast bullet | Two bullets | Blast on impact |
| Sword | Short arc | Double slash | Blast on each hit |
| Magic | Slow orb | Two orbs | Large orb burst |

## Enemies
Three types for the first version: a slow swarmer, a fast rusher, and a ranged spitter, plus one boss.

## World Leaderboard
Use Steam Leaderboards through the GodotSteam add-on, so no server is needed. Score is based on survival time and kills, with one board per weapon. Scores sent by the player's game can be faked, so expect to remove cheaters. Real leaderboards need your own Steam app, which has a fee per game.

## Technical Rules
- Pool and reuse bullets, enemies, effects, and pickups. No creating or freeing them during combat.
- Draw large groups with `MultiMeshInstance3D`.
- Each trinket is its own small data resource and script.
- Keep player input separate from game logic, and let one authority decide hits and damage, ready for co-op.
- Target 60 FPS with 300 enemies and 500 projectiles. Check memory stays flat over a full run.

## Art List (Prototype)
Placeholder shapes are fine at first. Then: 1 player character, 3 enemies, 1 arena, 3 weapons, and 4 trinket icons.

## Milestones
1. Movement, camera, one gun, pooled bullets.
2. Four trinkets with drag-to-reorder. **Stop here if reordering isn't fun, and fix that first.**
3. Pooled enemies, level-up picks, death, and restart.
4. Sword and magic.
5. Boss, then friends playtest.
6. Steam leaderboard and polish.

## Shorts Plan
Post from milestone 2 onward. Show the result in the first second, then the order that made it.
- "I put Twin before Explode. Then I swapped them."
- "Adding your trinket suggestions until the game breaks"
- "Same build, three weapons"
