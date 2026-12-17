# Player Movement & Survival

**Status:** designed · **Updated:** 2026-12-17 · [GDD](../../GDD.md)

Pip's movement is a snappy, deterministic 60 Hz 2D platformer controller built around `CharacterBody2D`. Responsive ground/air control, generous tick-counted coyote/buffer windows, variable jump height, and an Act II Aether Hop (double jump) keep traversal fair across all 10 levels while supporting the **Snappy, Fair Movement First** pillar.

## Rules
1. Movement integrates in `_physics_process` at fixed `60 Hz` using half-step jump gravity (`v += 0.5*g*dt; y += v*dt; v += 0.5*g*dt`) so simulated jump apex matches `3.50` tiles (`112.0 px`) with zero Euler drift.
2. Coyote time (`6` ticks) refreshes only while `is_on_floor()` and `velocity.y >= 0`, preventing accidental double-triggering inside the takeoff tick.
3. Jump buffering (`7` ticks) consumes both buffer and coyote stamps on takeoff; if the jump button was already released before landing, a short-hop cut (`0.5×`) applies immediately.
4. Releasing jump while rising (`velocity.y < 0`) cuts upward velocity by `0.5×` once per jump for crisp variable jump height.
5. **Crouch (`move_down`):** Holding Down while grounded lowers Pip's collider from `30 px` to `16 px` (`0.45×` run speed) so Pip can duck beneath low ceilings and high-aimed projectiles. Pip stays crouched automatically while under a low ceiling (`14 px` upward clearance check) until space is clear.
6. **Aether Hop (Double Jump):** Enabled when `LevelData.allow_double_jump == true` (Level 5 onward). Grants 1 mid-air jump per ground/wall/stomp reset (`0.85×` base jump velocity).
7. **Health, Lives & Respawn:** Pip begins each level attempt with `3` Hearts (max `3`) and `3` Lives. Taking damage grants `1.0 s` invulnerability frames and triggers knockback + hurt animation. Losing all Hearts deducts `1` Life and respawns Pip at the active Beacon Shrine with full Hearts; losing all Lives triggers Game Over.
8. Moving platforms transfer velocity cleanly via Godot `CharacterBody2D` built-in platform tracking (`platform_on_leave = PLATFORM_ON_LEAVE_ADD_VELOCITY`).

## Numbers

| Name | Value | Unit | What to watch in playtests |
|---|---|---|---|
| Base tile size | `32` | px | Screen readability at `1280×720` |
| Physics tick rate | `60` | Hz | Fixed across all platforms |
| Top run speed | `256` (`8.0`) | px/s (`tiles/s`) | Must feel brisk without overshooting `32 px` ledges |
| Ground accel / decel time | `0.08` / `0.06` | s | Instant feel without robotic snapping |
| Air control multiplier | `0.70` | × ground accel | Mid-air micro-adjustments on moving platforms |
| Full jump height | `112` (`3.5`) | px (`tiles`) | Verified by `jump_tuner.py` (`0.35 s` apex time) |
| Jump launch velocity | `-640` | px/s | Exact derived speed for `112 px` apex |
| Rise / Fall gravity | `1828.57` / `3291.43` | px/s² | `1.8×` faster fall eliminates floatiness |
| Terminal fall speed | `704` (`22.0`) | px/s (`tiles/s`) | `11.73 px/tick` (< half tile; prevents floor tunnelling) |
| Tap-hop velocity cut | `0.50` | × launch speed | Produces `1.12`-tile short hop (`32%` of full jump) |
| Coyote / Jump buffer | `6` / `7` | ticks (`0.10 s` / `0.12 s`) | Forgiving ledge & landing timing |
| Aether Hop (Double Jump) | `-544` | px/s | Enabled in Level 5+; `1` charge per landing/stomp |
| Starting Hearts / Lives | `3` / `3` | count | Balanced around 1–2 checkpoints per level |
| Invulnerability frames | `1.0` | s | Prevents multi-hit instant deaths on spikes/enemies |
| Standing / Crouched height | `30` / `16` | px | Crouched Pip ducks safely under chest/head-level shots |
| Crouch move speed | `115` (`0.45×`) | px/s | Deliberate duck-walk under low passages |

## Edge cases
- **Pause mid-jump:** Physics pauses cleanly (`PROCESS_MODE_PAUSABLE`); buffered input stamps freeze rather than expiring while paused.
- **Death in pit / hazard:** Pit triggers instant death (respawn at checkpoint if Lives > 0, or Game Over if Lives == 0) rather than infinite falling.
- **Ceiling corner bonk:** Optional `6 px` horizontal corner correction nudges Pip past 2–6 px lip snags when jumping cleanly upward.
- **Input spam:** Holding jump does not auto-bounce upon landing; requires a fresh press inside the `7`-tick buffer window.

## Open questions
- `[ASSUMPTION]` Corner correction (`6 px`) and Aether Hop air-jump speed (`-544 px/s`) will be verified and tuned in Milestone 2 headless jump tests.

## History
- 2026-12-17: designed (numbers verified with `platformer/scripts/jump_tuner.py`).
