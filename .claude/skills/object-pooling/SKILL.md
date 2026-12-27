---
name: object-pooling
description: Zero-allocation object pooling and MultiMeshInstance3D batch rendering rules for bullets, enemies, effects, and pickups.
---

# Object Pooling & MultiMesh Skill

Follow this pattern for all high-count combat entities (bullets, enemies, VFX, pickups).

## Core Rules
1. **Pre-allocate in `_ready()`**: Allocate fixed-size typed arrays (`PackedVector3Array`, `PackedFloat32Array`, `PackedInt32Array`, `PackedByteArray`) up to `max_capacity` (e.g., `500`–`1000` for projectiles, `300`–`500` for enemies).
2. **Swap-Remove Active Tracking**: Maintain an `active_count: int` and swap the last active slot into any expired slot so iteration is `O(active_count)` with zero allocations and zero gaps.
3. **Batch Rendering via `MultiMeshInstance3D`**:
   - Set `multimesh.transform_format = MultiMesh.TRANSFORM_3D` and `multimesh.instance_count = max_capacity`.
   - Set `multimesh.visible_instance_count = active_count` each frame.
   - Update transforms in-place using `multimesh.set_instance_transform(i, xform)`.
4. **Prefab-Friendly Art Swapping**:
   - Expose `@export var visual_mesh: Mesh` and `@export var visual_material: Material` on the pool scene so Jarvin can swap placeholder shapes for low-poly 3D models directly in the Godot Inspector.
5. **Memory Hygiene**:
   - Never call `instantiate()`, `queue_free()`, or allocate temporary `Array`/`Dictionary` objects inside `_physics_process()` or `_process()`.
   - Verify `Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == 0` and flat `MEMORY_STATIC` during soak tests.
