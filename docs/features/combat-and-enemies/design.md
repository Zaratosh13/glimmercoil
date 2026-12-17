# Combat, Enemies & Final Boss

**Status:** designed · **Updated:** 2026-12-17 · [GDD](../../GDD.md)

Pip relies on agile positioning, **Lantern Stomp**, and **Lantern Pulse** rather than a bloated weapon inventory. Every enemy and boss attack follows a clear **Anticipation (telegraph) -> Active -> Recovery** state machine so players always understand why they got hit or how to counter.

## Rules
1. **Lantern Stomp:** Landing on an enemy's top hurtbox while falling (`velocity.y > 0`) deals `1` damage, triggers `45 ms` hit-stop + subtle camera shake, and bounces Pip upward (`-520 px/s`; holding jump extends to `-640 px/s`) while refreshing Aether Hop (in Level 5+).
2. **Lantern Pulse:** Pressing the attack key emits a `48 px` directional energy wave lasting `0.15 s` (`0.45 s` cooldown). It deals `1` damage to standard foes, flips **Shielded Beetles** onto their backs (`2.0 s` stun), and triggers crystal switches.
3. **Contact Invulnerability & Knockback:** Enemies never deal instant back-to-back multi-frame damage; hitting Pip applies directional knockback (`220 px/s` away, `-280 px/s` up) and `1.0 s` invulnerability frames.
4. **Enemy Detection:** Patrol enemies stay on ledges (`RayCast2D` floor/wall sensors); aggro enemies use clear `Area2D` detection cones/radii with visible telegraph flashes (`0.35–0.50 s`) before lunging or firing.

## Enemy & Hazard Roster

| Archetype | First Level | HP | Behavior & Telegraph | Counterplay |
|---|---|---|---|---|
| **Bramble Crawler** | Level 4 | 1 | Walks back and forth along platforms; turns cleanly at ledges/walls | Lantern Stomp or Pulse |
| **Spore Hopper** | Level 4 | 1 | Idles `1.2 s`, squashes `0.35 s` (amber glow telegraph), then leaps toward player if within `224 px` | Wait for hop or Stomp/Pulse during recovery |
| **Clockwork Gunner** | Level 4 | 2 | Watches within `440 px`; telegraphs `0.55 s`, then fires a `3`- or `5`-round burst (`250 px/s` bolts) at low (jump over) or head height (crouch under), followed by `1.6 s` reload | Read aim height to **Jump** or **Crouch**, close distance during reload to Stomp or Pulse |
| **Cinder Turret** | Level 6 | 2 | Stationary wall/floor mount; charges `0.5 s` before firing 1 ember bolt every `2.2 s` (`200 px/s`) | Dodge bolts or hit with Lantern Pulse / Stomp |
| **Shielded Beetle** | Level 6 | 2 | Armored top spikes hurt Pip on Stomp; patrols steadily | Hit with **Lantern Pulse** to flip (`2.0 s`), then Stomp or Pulse again |
| **Gale Wasp** | Level 7 | 2 | Flies sine-wave patrol; locks on within `260 px`, flashes `0.4 s`, swoops horizontally | Jump over swoop and Lantern Stomp, or mid-air Pulse |
| **Rolling Iron Spheres & Hazards** | Levels 2–9 | — | Rolling balls (`150 px/s` down lanes/slopes), static spikes, crumbling stone (`0.6 s` warning), periodic Steam Vents (`1.5 s` on / `1.5 s` off), pendulum blades | Jump over rolling spheres, read vent cycles; spikes & spheres deal `1` Heart |

## Level 10 Final Boss: Archon Malakor, the Clockwork Weaver
- **Arena:** Wide `1280 px` single-screen Astral Spire chamber with 2 elevated side platforms (which become moving lifts in Phase 2) and clear ground markers.
- **Total HP:** `12` hits (`4` HP per phase), displayed on a dedicated bottom boss health bar with phase notches.
- **Phase 1 (HP 12 → 9) — Architect's Opening:**
  - Hover-glides across arena; fires 3-bolt fanned Resonance Volley (`0.6 s` wind-up) and slams down to send a jumpable low ground shockwave across the floor.
  - Exposes core vulnerability window (`1.5 s` stun) after shockwave slam for Lantern Stomp or Pulse.
- **Phase 2 (HP 8 → 5) — Shifting Gears:**
  - Side platforms begin oscillating vertically; Malakor summons `1–2` Bramble Crawlers and performs horizontal across-arena dash sweeps (`0.55 s` laser sightline telegraph) followed by a brief overheat recovery.
- **Phase 3 (HP 4 → 1) — Core Overload:**
  - Arena pillars spark periodic floor hazard zones (telegraphed `1.0 s` before activating); Malakor alternates rapid dive-slams and 5-bolt spiral bursts with shorter `1.1 s` vulnerability windows.
- **Defeat:** Malakor's brass shell shatters in slow-motion hit-stop, the Aether Spindle relights, and the Final Victory sequence triggers.

## Numbers

| Name | Value | Unit | What to watch in playtests |
|---|---|---|---|
| Lantern Pulse radius / active | `48` / `0.15` | px / s | Must feel crisp without overshadowing jumping |
| Lantern Pulse cooldown | `0.45` | s | Prevents mindless button-mashing |
| Stomp bounce (normal / held) | `-520` / `-640` | px/s | Must clear enemies comfortably after stomp |
| Hit-stop duration (stomp / boss) | `45` / `75` | ms | Tactile punch without feeling sluggish |
| Boss HP (Phase 1 / 2 / 3) | `4` / `4` / `4` (`12`) | hits | Target boss fight duration: `90–150 s` |

## Edge cases
- **Simultaneous stomp & enemy contact:** If `velocity.y > 0` and Pip's feet overlap the top half of a stompable enemy, Stomp wins over enemy contact damage so aerial attacks feel fair.
- **Death during boss fight:** Respawns Pip at the pre-boss rest shrine with full `3` Hearts and resets Archon Malakor cleanly to Phase 1 (`12` HP).

## History
- 2026-12-17: designed.
