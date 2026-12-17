# Glimmercoil — Game Design Document

**Version:** 0.1 · **Updated:** 2026-12-17 · [Features](#feature-index) · [Architecture](ARCHITECTURE.md) · [Decisions](#decisions) · [Change log](#change-log)

## Summary
*Glimmercoil* is an original 2D side-scrolling action-platformer set across the floating sky-archipelago of **Virelia**. You play as **Pip**, a nimble moss-cloak courier carrying an ancient **Resonance Lantern**, racing to recover ten shattered Resonance Seals from **Archon Malakor** before the islands sink into the Mistsea. Tight 60 Hz movement, responsive lantern combat, escalating environmental hazards across three distinct biomes, and a three-phase final boss anchor a standalone PC release built for expandability beyond its initial 10-level campaign.

| | |
|---|---|
| Genre and camera | 2D side-scrolling precision/action platformer; smooth look-ahead `Camera2D` |
| Audience | Core & approachable indie platformer players (Steam PC, ages 10+) |
| Platforms and input | Desktop PC: macOS Apple Silicon (`arm64`) primary, Windows & Linux; keyboard + full gamepad with rebinding |
| Session | 3–8 minutes per level (45–90 minutes first playthrough; replayable for collectibles) |
| Engine | Godot Engine 4.x Standard (GDScript 2.0) `[ASSUMPTION: target 4.x latest stable upon install]` |
| Scope | Standalone commercial-quality 10-level initial release (expandable to World 2 / Level 11+) |
| References | *Celeste* (snappy tick-based jump feel), *Shovel Knight* (clear enemy telegraphs & level pacing), *Ori* (bioluminescent parallax atmosphere) |

## Story, Setting & Main Character
- **Setting — The Archipelago of Virelia:** Three altitude tiers suspended above the Mistsea by the **Aether Spindle**: the sunlit **Whispering Canopy** (Biomes 1–3), the subterranean **Sunken Foundry** (Levels 4–7), and the storm-lit **Astral Spire** (Levels 8–10).
- **Main Character — Pip:** A small clockwork-and-moss courier with a wind-up brass shoulder key, leaf-woven cloak, and glowing amber scarf (providing strong high-contrast silhouette readability against every biome). Pip carries the **Resonance Lantern**, which ignites **Beacon Shrines** (checkpoints), unlocks **Seal Gates**, delivers a downward **Lantern Stomp** bounce, and emits a short-range **Lantern Pulse** to flip armored foes or trigger crystal switches.
- **Antagonist — Archon Malakor:** The Spindle's former chief architect who severed the ten Resonance Seals to hoard the Spire's core energy. Defeating Malakor in Level 10 restores the Aether Spindle and lifts Virelia back into clear skies.

## Pillars
1. **Snappy, Fair Movement First.** Every jump, coyote window, input buffer, and moving platform inherits deterministic 60 Hz physics; no blind leaps or unfair hitboxes.
2. **Every Level Introduces a Clear Idea.** Each of the 10 levels teaches one new mechanic, enemy, or hazard in a safe space before combining it under pressure.
3. **Readability Over Clutter.** Silhouettes, foreground tiles, parallax backdrops, hazards, and enemy wind-ups use strict value and color separation.
4. **Data-Driven Expansion.** Levels, worlds, enemies, and saves are decoupled into `.tres` resources and versioned JSON so Level 11+ or new worlds require zero engine rewrites.

## Core loop
```
Traverse & platform → Collect Sunshards & ignite Beacons → Outplay enemies & traps → Reach Seal Gate → Unlock next level & beat harder mechanics
```
- **Seconds:** Running, variable-height jumping, Lantern Stomp / Pulse, dodging hazards ([player-movement](features/player-movement/design.md), [combat-and-enemies](features/combat-and-enemies/design.md)).
- **Minutes:** Reaching Beacon Shrines, grabbing optional Moon-Core bonus relics, clearing themed obstacle sequences ([level-progression](features/level-progression/design.md)).
- **Session and between sessions:** Completing levels, unlocking stages in Level Select, saving progress & settings atomically, and preparing for the Level 10 boss climax.

## Feature index

| Feature | Status | Scope | Summary | Docs |
|---|---|---|---|---|
| Player movement | designed | MVP | 60 Hz run, variable jump, coyote/buffer ticks, Level 5 Aether Hop double jump, health, lives, respawn | [design](features/player-movement/design.md) |
| Level progression | designed | MVP | Expandable `WorldData`/`LevelData` progression, checkpoints, difficulty curve across 10 levels | [design](features/level-progression/design.md) |
| Combat and enemies | designed | MVP | Lantern Stomp & Pulse, 4 enemy archetypes, hazards, and 3-phase Level 10 boss Archon Malakor | [design](features/combat-and-enemies/design.md) |
| Collectibles and world | idea | MVP | Sunshards, Moon-Core bonus relics, crumbling platforms, moving lifts, switches, spike gates | — |
| Save system | idea | MVP | Atomic versioned JSON saves in `user://` with `.bak` fallback, level unlocks, and shard records | — |
| UI and menus | idea | MVP | Main Menu, New/Continue, Level Select, Settings, Pause, HUD, Level Complete, Game Over, Victory | — |
| Controls and settings | idea | MVP | Keyboard + gamepad `InputMap` remapping, stick deadzones, display & audio settings persistence | — |
| Audio system | idea | MVP | Master/Music/SFX buses, biome music, boss track, and event-driven SFX variation | — |

## Ten-Level Progression Summary

Detailed room beats, metrics, and enemy/hazard schedules live in [level-progression](features/level-progression/design.md).

| Level | Title | Biome | Primary Mechanic / Introduction |
|---|---|---|---|
| 1 | Sunlit Glade | Whispering Canopy | Tutorial: running, variable jump height, safe gaps, Sunshards, first Beacon Shrine |
| 2 | Mossy Aqueduct | Whispering Canopy | Basic obstacles & collectibles: spike pits, crumbling ledges, tucked-away bonus relics |
| 3 | Windmill Bridges | Whispering Canopy | Moving platforms: horizontal & vertical wind-driven lifts and momentum handoff |
| 4 | Rustgate Approach | Sunken Foundry | Basic enemies: Bramble Crawlers (patrol) & Spore Hoppers (telegraphed leap) |
| 5 | Pendulum Works | Sunken Foundry | Complex platforming: unlocks **Aether Hop (Double Jump)**, vertical shafts, one-way grates |
| 6 | Ember Vents | Sunken Foundry | Advanced enemies & hazards: Cinder Turrets, Shielded Beetles (Lantern Pulse flip), timed Steam Vents |
| 7 | Turbine Chasm | Sunken Foundry | Faster enemies & precision jumps: Gale Wasps (aerial swoop) and chained moving gears |
| 8 | Pendulum Gauntlet | Astral Spire | Complex traps & sequences: swinging pendulum blades, alternating spike gates, collapsing bridges |
| 9 | The Ascent of Seals | Astral Spire | Expert gauntlet: multi-checkpoint ascent combining all hazards, aerial foes, and tight grace jumps |
| 10 | Heart of the Spindle | Astral Spire | Rest shrine -> 3-phase final boss (**Archon Malakor**) -> Aether Spindle restoration ending |

## Milestones
1. **M1, Game Design Document (Current):** `GDD.md`, core `design.md` specs, and `ARCHITECTURE.md` · done when: approved by user and `check_docs.py` exits `0`.
2. **M2, Playable Prototype:** Pip controller, 60 Hz jump/collision, look-ahead `Camera2D`, and one greybox test level · done when: `jump_tuner.py --log` passes within 5% and prototype plays smoothly at 60 fps.
3. **M3, Core Game Systems:** Enemies, collectibles, health/lives/checkpoints, `SaveManager`, `LevelManager`, and core UI menus/settings · done when: headless tests + playtest verify save/load, respawn, and level unlocking.
4. **M4, Level Development:** All 10 levels built as `LevelData` `.tres` + `.tscn` scenes plus the 3-phase Level 10 boss · done when: all 10 levels are completable start-to-finish in order.
5. **M5, Visual and Audio Polish:** Final original character/enemy animations, 3 biome tilesets + parallax layers, particles, UI theme, SFX, and music · done when: zero placeholder art/audio remains and asset QA passes.
6. **M6, Quality Assurance:** Full 10-level playthrough, controller/rebind verification, collision/soft-lock checks, and headless test suite · done when: zero crashes or progression blockers remain.
7. **M7, Release Preparation:** Apple Silicon macOS export, Windows & Linux builds, standalone export smoke tests, and Steam store/SteamPipe docs · done when: standalone builds launch cleanly and `check_steam_build.py` passes.

## Screens and flow
`Boot → Main Menu (New Game / Continue / Level Select / Settings / Quit) → Gameplay ⇄ Pause Menu → Level Complete / Game Over → Final Victory (after Level 10)`

## Direction
- **Art:** Clean, readable 2D illustrated/crisp-pixel style at `1280×720` base viewport (`canvas_items` stretch, `expand` aspect, `32×32` px tiles). Three distinct biome palettes: teal/gold Canopy, copper/amber Foundry, indigo/cyan Spire. Interactables and hazards always sit on higher-contrast layers than parallax backgrounds.
- **Audio:** Three-bus layout (`Master`, `Music`, `SFX`), 3 biome music loops + boss theme, and distinct pitched/varied SFX for jump, double jump, land, Sunshard pickup, Lantern Pulse, enemy hit/defeat, player hurt, Beacon ignite, level clear, and UI navigation.
- **Game feel:** `6` coyote ticks (`0.10 s`), `7` jump-buffer ticks (`0.12 s`), `40–60 ms` hit-stop on enemy stomp/boss hits, micro camera trauma shake, squash-and-stretch sprite tweens, and landing dust puffs.
- **Controls & Accessibility:** Full keyboard (WASD/Arrows + Space/J/K) and controller (D-pad/Left Stick + Face buttons) support from day one, with runtime action remapping, stick deadzone slider, and toggleable screen shake.
- **Performance (MacBook Air M4 target):** Godot Forward+ / Compatibility-safe 2D rendering, GPU-friendly `GPUParticles2D` with tight caps, object pooling for projectiles, and steady 60+ fps with low memory overhead across macOS, Windows, and Linux.

## Decisions

| ID | Date | Decision | Alternatives considered | Why | Affects |
|---|---|---|---|---|---|
| D-001 | 2026-12-17 | Use `1280×720` base viewport (`canvas_items`, `expand`) with `32×32` tiles and 60 Hz fixed physics | `480×270` low-res; `1920×1080` native | Clean HD UI text, crisp 40×22.5 tile framing, and deterministic physics step | [player-movement](features/player-movement/design.md) |
| D-002 | 2026-12-17 | Unlock Aether Hop (Double Jump) in Level 5 via per-level `LevelData` capability flag | Available from Level 1; no double jump | Keeps Levels 1–4 focused on core jump mastery while making Level 5 a meaningful expansion | [player-movement](features/player-movement/design.md), [level-progression](features/level-progression/design.md) |
| D-003 | 2026-12-17 | Pair Lantern Stomp with a short-cooldown directional Lantern Pulse | Stomp-only combat; full melee sword combo | Allows tactical shielded-enemy counters and boss mechanics without diluting platforming focus | [combat-and-enemies](features/combat-and-enemies/design.md) |
| D-004 | 2026-12-17 | Store campaign order in `WorldData`/`LevelData` `.tres` resources rather than hardcoded arrays | Hardcoded scene dictionary in `GameManager` | Lets Level 11+ and World 2+ drop in cleanly without modifying core manager scripts | [level-progression](features/level-progression/design.md) |
| D-005 | 2026-12-17 | Persist progress as versioned JSON with temp-file + `.bak` atomic rename in `user://` | Direct `ResourceSaver` `.tres`; unversioned `ConfigFile` | Crash-safe writes and forward-compatible schema migration across Steam patches | [Architecture](ARCHITECTURE.md) |

## Open questions
- **Assumptions to confirm:**
  - `[ASSUMPTION]` Target Godot 4.x Standard (GDScript) latest stable macOS Apple Silicon release once installed prior to Milestone 2.
  - `[ASSUMPTION]` Visual style uses crisp `32×32` px tile grid in `1280×720` (`canvas_items` stretch) — confirm whether you prefer crisp pixel art (`Nearest` texture filter) or clean vector/hand-painted 2D art (`Linear` filter).
  - `[ASSUMPTION]` Replaying Levels 1–4 via Level Select keeps Aether Hop disabled by default on those levels (with an optional "All Abilities Replay" toggle later) so early level balance stays intact.
- **Risks:**
  - *Godot not yet installed:* Verified in Phase 1 & Milestone 1 pre-check (`godot` missing). Must install Godot 4 Standard (Apple Silicon) before Milestone 2 begins.
  - *10-level scope creep:* Mitigated by `TileMapLayer` reuse across 3 biomes, shared enemy base state machine, and greybox reachability validation before final art dressing.

## Change log
**0.1 (2026-12-17):** Milestone 1 initial GDD, core feature specs, and technical architecture drafted for approval.
