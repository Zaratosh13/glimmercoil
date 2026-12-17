# Glimmercoil — Demo Version 1

An original 2D side-scrolling action-platformer built in **Godot Engine 4.8** (`GDScript 2.0`), engineered for crisp `60 Hz` movement, readable enemy/hazard telegraphs, scalable multi-world campaign progression, and Apple Silicon + cross-platform desktop performance.

---

## Current Milestone Status (`v0.1.0-demo`)

- **Complete UI & Navigation Flow:**
  - Five-button Main Menu (`Continue`, `New Game`, `Load Levels`, `Settings`, `Quit Game`) with atomic transition guards (`GameManager`).
  - Smart `Continue` (resumes next unbeaten level or routes to Victory after Level 10; safely disabled when no save exists).
  - Confirmation-guarded `New Game` (erases campaign progression cleanly while preserving all audio, display, and control preferences).
  - Candy Crush-style scrollable `Load Levels` organized by World → 5-level Chapters with quick chapter jump bar and locked-level launch validation.
  - Persistent `Settings` (Master/Music/SFX volume buses, Windowed/Borderless/Fullscreen, VSync, Screen Shake toggle, Analog Deadzone, Keyboard + Controller remapping with conflict checks, and Reset Defaults).
- **Playable Demo Levels (World 1 — Chapter 1 Forest Biome Foundation):**
  - **Level 1 — *Sunlit Glade*:** Warm morning woodland terrain (`forest_tileset.tres`), multi-layer parallax canopy with light shafts, `Step1` timber ledge, single-jump `BonusLedge` challenge + `MoonCore`, `BeaconShrine` checkpoint, lethal pits, `Spikes1`, `BrambleCrawler`, and `LevelDoor`.
  - **Level 2 — *Mossy Aqueduct*:** Cool shaded stone ruin terrain, cascading waterfalls, recessed animated water channels, `CrumblingPlatform`, `RollingBall`, `SporeHopper`, `CrouchTunnel` + alternating `BurstGunner`, bronze-and-slate `MovingFloor` lift, `ShieldedBeetle` (Lantern Pulse flip counterplay), and `LevelDoor`.
- **Campaign Scalability & Story Hooks:**
  - Data-driven `CampaignConfig` → `WorldData` → `LevelData` `.tres` manifests (`level_01`–`level_10` registered; expandable to 50+ levels and additional worlds without engine rewrites).
  - Dormant `StoryTrigger` nodes and `GameManager` event/cutscene hooks ready for later narrative integration.

---

## Controls

| Action | Keyboard | Gamepad |
|---|---|---|
| Move Left / Right | `A` / `D` or `Left` / `Right` | Left Stick / D-Pad |
| Crouch / Tunnel Walk | `S` or `Down` | Left Stick Down / D-Pad Down |
| Jump (Variable Height) | `Space` or `Z` | Face Bottom (A / Cross) |
| Lantern Pulse | `J` or `X` | Face Left (X / Square) |
| Pause / Back | `Esc` | Start / Menu |
| Quick Reset (Debug/Dev) | `R` | — |

All gameplay actions can be rebound in **Settings → Controls** at runtime.

---

## Getting Started (Team Setup)

### Prerequisites
- **Godot Engine 4.8 Standard** (macOS Apple Silicon `arm64`, Windows `x86_64`, or Linux `x86_64`).

### Run the Game
1. Clone the repository and open the project root in Godot 4.8, or launch from terminal:
   ```bash
   godot --path .
   ```
2. On a fresh clone, import resources headless before running CLI tests:
   ```bash
   godot --headless --path . --import
   ```

---

## Running Automated Tests

All verification suites run headlessly via Godot 4.8 (`60 Hz` deterministic simulation + UI layout checks + save/load roundtrips):

```bash
# 1. Verify all GDScript files compile cleanly
godot --headless --path . --script res://tests/test_milestone2.gd
godot --headless --path . --script res://tests/test_milestone3.gd
godot --headless --path . --script res://tests/test_step1_fixes.gd
godot --headless --path . --script res://tests/test_ui_layout.gd
godot --headless --path . --script res://tests/test_step2a_campaign.gd
godot --headless --path . --script res://tests/test_level_audit_1_2.gd
```

---

## Project Structure

```text
├── assets/          # Generated PNG tilesets & light falloff textures (100% original)
├── audio/           # Audio bus & future SFX/Music directories
├── docs/            # GDD, Architecture spec, and per-feature design documents
├── resources/
│   ├── biomes/      # BiomeVisualTheme presets (Sunlit Glade, Mossy Aqueduct)
│   ├── levels/      # LevelData .tres definitions (level_01..level_10)
│   └── tilesets/    # Shared Forest TileSet resource
├── scenes/
│   ├── enemies/     # BrambleCrawler, SporeHopper, BurstGunner, ShieldedBeetle
│   ├── env/         # Reusable backdrops, foregrounds, terrain layers, props
│   ├── levels/      # Playable levels (level_01.tscn, level_02.tscn, prototype_arena.tscn)
│   ├── player/      # Pip player scene
│   ├── ui/          # MainMenu, LevelSelect, SettingsMenu, GameplayHUD, VictoryScreen
│   └── world/       # Collectibles, BeaconShrine, Spikes, RollingBall, LevelDoor, StoryTrigger
├── scripts/
│   ├── autoload/    # SaveManager, AudioManager, InputManager, GameManager
│   ├── camera/      # Smooth look-ahead FollowCamera
│   ├── data/        # CampaignConfig, WorldData, LevelData, BiomeVisualTheme
│   ├── enemies/     # Enemy AI state machines
│   ├── env/         # Theme-driven backdrop controller
│   ├── levels/      # Shared LevelController
│   ├── player/      # Deterministic 60 Hz Player controller
│   ├── ui/          # Menu, HUD, and theme scripts
│   └── world/       # Interactive hazards, platforms, collectibles, triggers
├── shaders/         # Custom canvas_item shaders (sky gradient, sunbeams, foliage sway, water flow)
├── tests/           # Headless Godot automated test suites
└── tools/           # Deterministic PNG atlas & TileSet generator (generate_forest_assets.gd)
```

---

## Contributor Guidelines

1. **Feature Branches:** Branch off `main` for each new level, enemy, or system (`git checkout -b feat/level-03-windmill-bridges`), test cleanly, then merge via Pull Request.
2. **Preserve Decoupling:** Keep campaign progression (`LevelData`/`WorldData`), biome aesthetics (`BiomeVisualTheme`), and persistent player settings (`user://settings.cfg`) strictly separate.
3. **Never Commit Temp Files:** `.godot/`, `exports/`, `*.tmp`, `*.bak`, and macOS `._*` AppleDouble files are excluded in `.gitignore`.
4. **Asset Originality:** Only original project-created assets or properly licensed assets with documented provenance are permitted.

---

## Documentation & License

- [Game Design Document](docs/GDD.md)
- [Technical Architecture](docs/ARCHITECTURE.md)
- [Player Movement Spec](docs/features/player-movement/design.md)
- [Combat & Enemies Spec](docs/features/combat-and-enemies/design.md)
- [Level Progression Spec](docs/features/level-progression/design.md)
- **License:** Proprietary — All Rights Reserved ([LICENSE](LICENSE))
