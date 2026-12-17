# Glimmercoil — Technical Architecture

**Updated:** 2026-12-17 · [GDD](GDD.md)

## 1. Engine, Target Platform & Project Settings
- **Engine:** Godot 4.x Standard (GDScript 2.0, static typing enforced across project scripts).
- **Primary Dev Hardware:** MacBook Air M4 (`arm64`, Apple Silicon), macOS.
- **Desktop Targets:** macOS (`arm64` / Universal), Windows (`x86_64`), Linux (`x86_64`).
- **Display & Scaling:** `1280×720` base viewport, `stretch/mode = "canvas_items"`, `stretch/aspect = "expand"`, `display/window/dpi/allow_hidpi = true`, VSync enabled by default (`60+ fps` target).
- **Physics:** Fixed `60 Hz` tick (`physics/common/physics_ticks_per_second = 60`), `2D` physics engine, half-step jump integration in player controller so simulated jump apex matches `jump_tuner.py` (`0%` discretization drift).

## 2. Expandable Level & Campaign Architecture
The game **never hardcodes a 10-level limit**. Campaign structure lives in data resources (`Resource` subclasses saved as `.tres`), decoupled from gameplay managers:

```text
CampaignConfig (.tres)
 └── worlds: Array[WorldData]
      └── WorldData (.tres)  [e.g., world_01_virelia.tres, future world_02.tres]
           ├── world_id: StringName
           ├── display_name: String
           └── levels: Array[LevelData]
                └── LevelData (.tres)  [level_01.tres .. level_10.tres, level_11.tres ...]
                     ├── level_id: StringName
                     ├── level_number: int
                     ├── display_name: String
                     ├── biome_id: StringName
                     ├── scene_path: String          # res://scenes/levels/level_XX.tscn
                     ├── music_track: AudioStream
                     ├── allow_double_jump: bool     # true from Level 5 onward
                     ├── target_shards: int
                     ├── difficulty_tier: int
                     └── next_level_id: StringName   # optional override; defaults to next index
```

Adding **Level 11, Level 12, or World 2** only requires creating a new `.tscn` level scene + `LevelData.tres` asset and appending it to `WorldData.levels` — zero changes to `GameManager`, `LevelManager`, UI Level Select, or `SaveManager`.

## 3. Autoload Singletons & Scene Flow
Registered singletons in `project.godot` (planned for Milestone 2/3):
1. **`GameManager`**: Tracks active campaign state (`CampaignConfig`), current `LevelData`, player lives/hearts, active checkpoint ID, pause state, and high-level game flow signals (`level_started`, `level_completed`, `game_over`, `campaign_completed`).
2. **`LevelManager`**: Handles async/threaded scene transitions (`ResourceLoader.load_threaded_request`), checkpoint spawn resolution, level restart, and next-level advancement.
3. **`SaveManager`**: Owns atomic versioned JSON persistence in `user://save_slot_0.json` (plus `.tmp` and `.bak` rotation) and settings persistence in `user://settings.cfg`.
4. **`AudioManager`**: Manages `Master`, `Music`, and `SFX` buses, crossfaded biome/boss music playback, and pooled `AudioStreamPlayer` SFX nodes.
5. **`InputManager`**: Wraps Godot `InputMap` for keyboard + gamepad, persists custom key/button bindings, applies analog stick deadzones, and emits `controls_changed`.

## 4. Collision Layer Matrix (2D)

| Layer | Name | Collides With | Purpose |
|---|---|---|---|
| 1 | `world` | Player, Enemies, Projectiles | Solid terrain, `TileMapLayer`, moving platforms, one-way platforms |
| 2 | `player` | `world`, `hazards`, `pickups`, `checkpoints`, `triggers` | Pip `CharacterBody2D` body collider |
| 3 | `enemies` | `world` | Enemy bodies & movement queries |
| 4 | `player_hurtbox` | `enemy_hitbox`, `hazards` | `Area2D` receiving damage |
| 5 | `player_attack` | `enemy_hurtbox`, `switches` | Lantern Stomp & Lantern Pulse `Area2D` |
| 6 | `enemy_hitbox` | `player_hurtbox` | Enemy contact/attack damage & boss hitboxes |
| 7 | `enemy_hurtbox` | `player_attack` | Vulnerable top/core zones on enemies & boss |
| 8 | `pickups_checkpoints` | `player` | Sunshards, Moon-Cores, Beacon Shrines, Seal Gates |

## 5. Save Data & Settings Format
- **Progress Save (`user://save_slot_0.json`):**
  - Integer `version` field (`SAVE_VERSION = 1`) from day one for step-by-step forward migrations.
  - Plain JSON data only (no serialized node paths or object references): `unlocked_level_ids`, `completed_levels` (`best_shards`, `moon_core_collected`, `best_time_sec`), `last_played_level_id`, `total_deaths`.
  - Atomic write protocol: write `.tmp` → close → rotate existing save to `.bak` → rename `.tmp` to active save; fall back to `.bak` if primary fails validation.
- **Settings (`user://settings.cfg`):**
  - `ConfigFile` storing `audio` (Master/Music/SFX dB), `display` (fullscreen/windowed, VSync, screen shake toggle), and `input` (keyboard + controller `InputEvent` bindings and stick deadzone).

## 6. Apple Silicon & Cross-Platform Optimization
- **Renderer:** Keep 2D draw calls batched cleanly with `TileMapLayer` and texture atlases; avoid heavy full-screen multi-pass post-processing shaders.
- **Object Pooling:** Pool enemy projectiles, particle bursts, and floating pickup popups to prevent GC/allocation hitches during boss fights.
- **Case-Sensitive Path Safety:** Strictly lowercase `res://` paths checked via `check_godot_project.py` so macOS (case-insensitive APFS) exports run cleanly on Linux and `.pck` archives.
- **Version Control:** Initialize Git inside `/Volumes/SSD/LLM/Projects/MyFirstGame/` at Milestone 2 start with standard Godot `.gitignore` (`.godot/`, `exports/`, `*.tmp`, `*.bak`).
