# Level Progression & Difficulty Curve

**Status:** designed · **Updated:** 2026-12-17 · [GDD](../../GDD.md)

*Glimmercoil* ships with a 10-level campaign across three distinct biomes, engineered on a `WorldData`/`LevelData` `.tres` architecture so Levels 11+ and extra worlds can be added without modifying game systems. Every level follows a sawtooth intensity curve (teach safely -> develop -> breather/checkpoint -> climax test) and sizes all critical-path gaps to at most `70%` of Pip's `5.07`-tile measured single-jump reach (`3.5` tiles critical path, up to `4.5` tiles optional/bonus routes).

## Rules
1. `WorldData` holds an ordered `Array[LevelData]`. Every level ends with an interactive **Seal Door (`LevelDoor`)**; walking through it unlocks Level `N+1` and triggers an atomic save.
2. **Scalable +5-Level Update Plan:** Launch ships with Levels `1–10` (World 1: Virelia). Each content update appends a **5-level pack** (`11–15`, `16–20`, `21–25`, etc.) to `CampaignConfig` and renders as new nodes along a Candy Crush-style scrollable Chapter Map. Because `SaveManager` tracks completion by `level_id` (`"level_10"` completed -> unlocks `"level_11"`), existing player saves unlock new update levels automatically.
3. **Move-and-Stay Platforms:** Moving floors alternate predictable `move` windows (`travel_time`) and stationary `stay` pauses (`pause_time`, flashing a warning cue `0.35 s` before moving) so players learn to read and time crossings.
4. Each level contains `1–2` Beacon Shrine checkpoints (Level 1 has `1`; Levels 2–9 have `2`; Level 10 has `1` pre-boss rest shrine). Lighting a Beacon heals `1` Heart (up to max `3`) and updates the active spawn point for the current run.
5. Critical-path traversal never requires blind leaps or frame-perfect inputs; optional Moon-Core bonus relics (1 per level, Levels 1–9) sit on `~85–95%` reach side paths.
6. No level places two consecutive high-intensity (`>= 0.75`) combat/trap gauntlets without a rest/checkpoint breather room, and Level 10 opens with a calm shrine room before Archon Malakor's arena.

## Ten-Level Progression, Difficulty & Unpredictability Matrix

Each level scales both mechanical complexity and **fair unpredictability** (telegraphed dynamic timing, variable enemy choices, and reactive terrain — never invisible or unfair RNG) from Tier 1 (gentle) to Tier 10 (adaptive boss AI):

| # | Slug & Title | Biome | New Mechanic / Enemy / Hazard | Dynamic Unpredictability (Easy → Expert) | Checkpoints | Difficulty Tier |
|---|---|---|---|---|---|---|
| 1 | `level_01` — Sunlit Glade | Whispering Canopy | Tutorial: run, variable jump height, safe gaps, Sunshards, Beacon Shrine, Seal Gate | Gentle ambient wind gusts & swaying canopy platforms | 1 | 1 (Intro) |
| 2 | `level_02` — Mossy Aqueduct | Whispering Canopy | Lethal spike pits, crumbling stone ledges (`0.60 s` shake telegraph), first Moon-Core side route | Stepping on crumbling stones starts a timed collapse & optional falling-pebble cues | 2 | 2 (Basic Obstacles) |
| 3 | `level_03` — Windmill Bridges | Whispering Canopy | Moving horizontal & vertical timber/brass platforms, momentum handoff, elevated shard arcs | Wind-gust surges briefly accelerate lifts (telegraphed by vane glow) | 2 | 3 (Moving Platforms) |
| 4 | `level_04` — Rustgate Approach | Sunken Foundry | First enemies: **Bramble Crawlers** (patrol) & **Spore Hoppers** (telegraphed leap); Lantern Stomp | Variable patrol pauses & Hopper short- vs. high-arc leap choices (color telegraphed) | 2 | 4 (Basic Enemies) |
| 5 | `level_05` — Pendulum Works | Sunken Foundry | Unlocks **Aether Hop (Double Jump)**; vertical climb shafts, one-way grates, stacked lifts | Counterweight lifts shift when stepped on; mid-shaft crumbling grates | 2 | 5 (Complex Platforming) |
| 6 | `level_06` — Ember Vents | Sunken Foundry | **Cinder Turrets**, **Shielded Beetles** (Lantern Pulse flip), timed **Steam Vents** | Out-of-phase vent rhythms & Beetles charging when spotting Pip (`0.45 s` telegraph) | 2 | 6 (Advanced Hazards) |
| 7 | `level_07` — Turbine Chasm | Sunken Foundry | **Gale Wasps** (aerial patrol + swoop), fast gear-driven lifts, chained precision gaps | Wasps vary high vs. low swoop paths; gear lifts reverse on cycle pulses | 2 | 7 (Speed & Precision) |
| 8 | `level_08` — Pendulum Gauntlet | Astral Spire | Swinging pendulum blades, alternating spike-cycle gates, collapsing bridges over lethal pits | Variable pendulum cadence shifts & flickering Astral rune bridges (`1.0 s` warning) | 2 | 8 (Complex Sequences) |
| 9 | `level_09` — The Ascent of Seals | Astral Spire | Expert synthesis: aerial wasps + moving platforms + timed steam/spike traps + double-jump chains | Seeded dynamic hazard wave offsets & multi-threat ambush timing | 2 | 9 (Expert Challenge) |
| 10 | `level_10` — Heart of the Spindle | Astral Spire | Pre-boss rest shrine -> 3-phase final boss **Archon Malakor** -> Spindle restored ending | Adaptive phase-weighted boss attack deck with `0.55–0.80 s` telegraphs | 1 (Pre-Boss) | 10 (Final Climax) |

## Numbers

| Name | Value | Unit | What to watch in playtests |
|---|---|---|---|
| Critical-path max single-jump gap | `3.5` | tiles (`112 px`) | `~70%` of `5.07`-tile measured flat reach |
| Optional Moon-Core gap | `4.5` | tiles (`144 px`) | Achievable without pixel-perfect inputs |
| Crumbling platform telegraph | `0.60` | s | Shake + dust warning before collider drops (`2.5 s` respawn) |
| Moving platform speed range | `48–112` | px/s | Starts at `48 px/s` in Level 3, scales to `112 px/s` in Level 9 |
| Sunshards per level (Levels 1–9) | `20–40` | count | Guides player along golden path & rewards side exploration |

## Edge cases
- **Replaying earlier levels:** Selecting an unlocked level from Level Select loads its `LevelData` cleanly without wiping progress on higher unlocked levels.
- **Falling out of bounds:** Every level defines a `KillZone` below the lowest safe terrain; touching it deals `1` Heart and teleports Pip back to the last safe ground/checkpoint (or full respawn on `0` Hearts).
- **Adding Level 11+:** Appending a `LevelData.tres` to `WorldData.levels` automatically adds a button to the scrollable/paged Level Select grid.

## Open questions
- `[ASSUMPTION]` Moving platform speeds (`48–112 px/s`) and crumbling ledge delay (`0.60 s`) will be tuned during Milestone 4 playtests.

## History
- 2026-12-17: designed (10-level progression and `WorldData`/`LevelData` schema specified).
