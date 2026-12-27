---
name: run-and-test
description: How to open, run, and execute headless tests for Trinket Roguelike with Godot 4.7.2 on Windows.
---

# Run and Test Skill

## Godot Executable Paths
- **Editor / Playable GUI:** `C:\GAMEDEV\GODOT\Godot_v4.7.2-stable_win64.exe`
- **Console / Headless CLI:** `C:\GAMEDEV\GODOT\Godot_v4.7.2-stable_win64_console.exe`
- **Project Path:** `c:\GAMEDEV\RoguelikeProject`

## Open in Godot Editor
```powershell
& "C:\GAMEDEV\GODOT\Godot_v4.7.2-stable_win64.exe" --path "c:\GAMEDEV\RoguelikeProject" --editor
```

## Run the Game Directly
```powershell
& "C:\GAMEDEV\GODOT\Godot_v4.7.2-stable_win64.exe" --path "c:\GAMEDEV\RoguelikeProject"
```

## Headless Script Validation & Smoke Test
```powershell
& "C:\GAMEDEV\GODOT\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\GAMEDEV\RoguelikeProject" --quit
```

## Run Headless Test Script
```powershell
& "C:\GAMEDEV\GODOT\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\GAMEDEV\RoguelikeProject" --script "res://tests/test_milestone1.gd"
```

## Verification Checklist
- Zero parse or runtime errors in console output.
- `OBJECT_ORPHAN_NODE_COUNT == 0`.
- Pool active count rises when firing and returns to `0` as bullets expire, with no node allocations during combat.
