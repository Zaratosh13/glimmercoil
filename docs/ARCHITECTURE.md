# Glimmercoil — Technical Architecture

**Updated:** 2026-12-17 · [README](../README.md) · [GDD](GDD.md)

## 1. Engine, Target Platform & Rendering Configuration
- **Engine:** Godot Engine `4.8` Standard (`GDScript 2.0`, static typing across gameplay and UI scripts).
- **Primary Dev Hardware:** MacBook Air M4 (`arm64`, Apple Silicon, Metal `Forward+`).
- **Desktop Targets:** macOS (`arm64` / Universal), Windows (`x86_64`), Linux (`x86_64`).
- **Display & Scaling (`project.godot`):**
  - Base viewport: `1280×720`
  - Stretch mode: `canvas_items`, aspect: `expand`, `window/dpi/allow_hidpi = true`
  - Rendering: Lightweight `CanvasModulate` + minimal `PointLight2D` (`lantern_glow.png`), `CPUParticles2D`, `Nearest`-filtered `32×32` `TileMapLayer` overlays, and single-pass `canvas_item` shaders (`sky_gradient.gdshader`, `sunbeam.gdshader`, `foliage_sway.gdshader`, `water_flow.gdshader`).
- **Physics:** Fixed `60 Hz` tick (`physics/common/physics_ticks_per_second = 60`, `common/physics_interpolation = true`) with half-step gravity integration in `Player` for deterministic jump apexes (`112.01 px` single jump).

---

## 2. Decoupled Data Architecture

### A. Expandable Campaign Progression (`scripts/data/`, `resources/`)
Progression never hardcodes a 10-level limit:

```text
CampaignConfig (res://resources/campaign_config.tres)
 └── worlds: Array[WorldData]
      └── WorldData (.tres)  [world_id, world_number, display_name, theme_color]
           └── levels: Array[LevelData]
                └── LevelData (.tres)  [level_01.tres .. level_10.tres, level_11+ ...]
                     ├── level_id: StringName
                     ├── level_number: int
                     ├── chapter_number: int      # 5 levels per Chapter in Level Select
                     ├── display_name: String
                     ├── biome_id: StringName
                     ├── scene_path: String
                     ├── allow_double_jump: bool  # true from Level 5 onward
                     ├── target_shards: int
                     ├── difficulty_tier: int
                     ├── subtitle: String
                     └── intro_event_id / boss_intro_id / completion_event_id
```

### B. Biome Visual Themes (`biome_visual_theme.gd`, `resources/biomes/`)
Visual styling is decoupled from `LevelData` so sub-locations within the same biome share architecture while looking distinct:

- **`BiomeVisualTheme` (`scripts/data/biome_visual_theme.gd`):** Exports sky gradient stops, sun glow, `CanvasModulate` ambient tint, parallax silhouette tints, water colors, and particle tints (`forest_sunlit_glade.tres`, `forest_mossy_aqueduct.tres`).
- **`ForestBackdrop` (`scripts/env/forest_backdrop.gd`):** Drives reusable 4-layer parallax backdrops (`layer = -10`: `SkyLayer`, `Far*`, `Mid*`, `Near*`) from an assigned `BiomeVisualTheme`.
- **Shared TileSet (`resources/tilesets/forest_tileset.tres`):** Backed by deterministically generated [forest_terrain_atlas.png](file:///Volumes/SSD/LLM/Projects/MyFirstGame/assets/tilesets/forest_terrain_atlas.png) (`tools/generate_forest_assets.gd`) and rendered via non-colliding `TileMapLayer` visual overlays aligned strictly to verified `StaticBody2D` colliders.

---

## 3. Autoload Singletons & Scene Flow (`project.godot`)
Registered autoloads in boot order:

1. **`SaveManager` (`scripts/autoload/save_manager.gd`):**
   - Owns atomic versioned JSON campaign persistence (`user://save_slot_0.json`, `SAVE_VERSION = 2` with v1 migration, `.tmp` → `.bak` rotation, and corrupted-save fallback recovery) plus separate `ConfigFile` user settings (`user://settings.cfg`).
   - Tracks `slot_id`, `unlocked_level_ids`, `completed_levels` (`best_shards`, `moon_core`, `best_time_sec` — preserving best records on replay), `campaign_score`, `boss_defeated`, and `total_deaths`.
   - `reset_progress()` clears campaign progression only while keeping `user://settings.cfg` intact; `reset_settings_to_defaults()` resets preferences only without touching campaign progress.
2. **`AudioManager` (`scripts/autoload/audio_manager.gd`):**
   - Applies linear-to-dB volume scaling to `Master`, `Music`, and `SFX` buses (`AudioServer`).
3. **`InputManager` (`scripts/autoload/input_manager.gd`):**
   - Wraps `InputMap` for `move_left`, `move_right`, `move_up`, `move_down`, `jump`, `attack`, `pause` across keyboard and gamepad, enforcing rebinding conflict checks and deadzone configuration.
4. **`GameManager` (`scripts/autoload/game_manager.gd`):**
   - Coordinates active campaign runs (`hearts`, `lives`, `shards_collected`, `moon_core_collected`, `active_checkpoint_id`, `active_checkpoint_pos`, `level_elapsed_sec`), scene transition protection (`_is_transitioning`), locked-level launch rejection (`start_level()` validates `SaveManager.is_level_unlocked()`), `continue_game()` (including campaign-completed routing to `VictoryScreen`), and dormant story/cutscene hooks (`story_event_requested`, `cutscene_state_changed`).

### UI & Gameplay Flow
```text
MainMenu
 ├── Continue ────────► Next Unbeaten Unlocked Level (or VictoryScreen if Level 10 cleared)
 ├── New Game ────────► (Confirm Overlay if save exists) ─► Reset Campaign ─► Level 1
 ├── Load Levels ─────► Scrollable World/Chapter Grid (unlocked levels only) ─► Gameplay
 ├── Settings ────────► Audio / Display / Controls (Back returns to MainMenu or Pause)
 └── Quit Game ───────► Clean Exit (saves preserved)
```

---

## 4. Shared Level & Gameplay Systems
- **`LevelController` (`scripts/levels/level_controller.gd`):** Wires `SpawnPoint`, `FollowCamera` bounds (`level_bounds`), `BeaconShrine` checkpoint respawning, `KillZone` lethal pit handling, `GameplayHUD` pause/overlay states, and `LevelDoor` completion transitions.
- **`Player` (`scripts/player/player.gd`):** `60 Hz` run, crouch (`30 px` → `16 px` height with low-ceiling clearance lock), variable jump, `6`-tick coyote time, `7`-tick jump buffer, optional `allow_double_jump`, Lantern Stomp bounce, Lantern Pulse (`48 px`, `0.15 s` active / `0.45 s` cooldown), and `1.0 s` i-frames.
- **World & Enemy Components:**
  - World: `MovingPlatform` (`AnimatableBody2D` move-and-stay with `0.35 s` warning flash), `CrumblingPlatform` (`0.60 s` shake telegraph, overlapping-body check), `RollingBall`, `HazardSpikes` (center-based knockback + sustained overlap check), `HazardProjectile`, `Sunshard`, `MoonCore`, `BeaconShrine`, `LevelDoor`, `StoryTrigger`.
  - Enemies: `BrambleCrawler` (wall/ledge raycast + optional `patrol_min_x`/`patrol_max_x`), `SporeHopper` (idle/telegraph/airborne state machine + optional ledge/patrol clamping), `BurstGunner` (`HIGH_CROUCH` `-22 px` / `LOW_JUMP` `-8 px` / `ALTERNATING` with color-coded `Sightline`), `ShieldedBeetle` (armored top spikes, flipped via Lantern Pulse).

---

## 5. 2D Collision Layer Matrix (`project.godot`)

| Layer | Bit | Name | Purpose |
|---|---|---|---|
| 1 | `1` | `world` | Solid terrain, walls, moving platforms, one-way platforms |
| 2 | `2` | `player` | Pip `CharacterBody2D` body collider |
| 3 | `4` | `enemies` | Enemy physics bodies |
| 4 | `8` | `player_hurtbox` | Reserved player hurtbox layer |
| 5 | `16` | `player_attack` | Pip `PulseArea` Lantern Pulse hitbox |
| 6 | `32` | `enemy_hitbox` | Enemy contact attack hitboxes |
| 7 | `64` | `enemy_hurtbox` | Vulnerable enemy top stomp & Lantern Pulse zones |
| 8 | `128` | `pickups_checkpoints` | `Sunshard`, `MoonCore`, `BeaconShrine` |

---

## 6. Quality Assurance & Repository Hygiene
- **Automated Verification Suites (`tests/`):**
  - `test_milestone2.gd`: `26` physics, jump apex, crouch tunnel, rolling ball, crumbling platform, spike, door & camera assertions.
  - `test_milestone3.gd`: `25` save/load, `.bak` fallback, `+5` future unlock, rebind conflict, enemy counterplay & Level 1 completion assertions.
  - `test_step1_fixes.gd`: `47` main menu, Continue/New Game, transition guard, locked-level rejection, Esc/Back focus, v1→v2 migration & Settings reset assertions.
  - `test_ui_layout.gd`: `123` control clipping/overlap/viewport checks across `MainMenu`, `LevelSelect`, `SettingsMenu`, and `VictoryScreen`.
  - `test_step2a_campaign.gd`: `15` 5-world/50-level expansion, chapter bar, replay record preservation & story/cutscene hook assertions.
  - `test_level_audit_1_2.gd`: `41` geometric reachability, hazard, bounded patrol, cliff-safe `SporeHopper`, `MovingFloor` carry & Level 1–2 completion assertions.
- **Asset & Path Safety:** Strict lowercase `res://` paths validated with `check_godot_project.py --strict`; `.gitignore` excludes `.godot/`, `exports/`, `*.tmp`, `*.bak`, and macOS `._*` metadata files.
