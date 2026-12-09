# Shadow Run — Design Review

Date: 2026-12-09 · Reviewer stance: senior systems / game designer · Scope: rules, mechanics and all 5 levels as they exist in code and scenes (not only as the docs describe them). No code was changed.

## Verdict

**The hook is real; the game around it is not yet there.** "Move the sun to bend the shadows and sneak a vampire home" is a strong, ownable fantasy with a genuinely novel verb. But today the sun costs nothing to move, the level tells you when you have found the answer, every level is the same 12 m straight street, there is no score, and the one level that escalates the challenge (5) takes the sun away. The result plays as *"scrub the dial until the door glows, then tap forward"* — a toy, not a puzzle. The tech underneath (shade grid = rendered shadow, solver, validator, patrol check) is unusually solid and is exactly what you need to fix this: the fixes below are mostly **design rules and level content**, not new engines.

---

## Ranked problems

### P1 — Turning the sun is free, unlimited and unscored → no puzzle, just search (critical)
- **What.** The sun turns at 180°/s, any number of times, with no cost. `sun_guard_enabled` is **off** by default (`ShadowRunFeature.gd:154`), so the only risk is burning yourself, which the player avoids by not turning while exposed. Nothing counts sun moves; `min_sun_adjustments` exists only for the validator.
- **Why it hurts.** A puzzle needs a constrained resource or an irreversible step so the player must *think before acting*. With a free, continuous, reversible control the optimal strategy is "sweep both axes and look" — perception, not deduction. The "aha" never lands because the answer is found by scanning.
- **Evidence.** `ShadowLevel.gd` has no move budget; `LevelProgress.complete(_save, catalog, _entry_id, 3, 100)` at `ShadowRunFeature.gd:1306` ignores how the level was solved.

### P2 — The goal glow is a solution oracle (critical, cheap to fix)
- **What.** When Dracula's shade region touches the goal, the crypt door glows (`ShadowRunFeature.gd:1273-1277`, `LevelGoal.set_connected`).
- **Why it hurts.** Combined with P1 this *is* the dominant strategy: hold still in a safe spot, sweep the dial until the door lights, tap the door. The validator proves every level needs ≥ 1 pivot, but the glow tells the player which pivot angle works the moment it is crossed. It removes the only reasoning left.
- **Evidence.** Prototype doc → *Goal connection*. Each of levels 1–3 needs only 1–2 pivots (`min_sun_adjustments` 1 / 1 / 2), so "find the glow twice" solves all of them.

### P3 — Every level is the same corridor (high)
- **What.** All five levels are a 12 m-wide street, Start at the bottom, crypt at the top, ShadeGrid `size.x = 12`, length 43–63 m. Props sit along the two edges; the only centre-line blockers are one statue (L1), one chapel (L2), one wagon (L3), one well (L4/L5).
- **Why it hurts.** The spatial question is always "how do I get *forward*". There are no loops, side rooms, dead ends worth exploring, multiple exits or vertical layers, so the shadow geometry can only ever do one thing: bridge a gap ahead. Level identity comes from the hint text, not the space. On a portrait phone a corridor is a natural fit, but it needs width variation, plazas and branching to stay interesting.
- **Evidence.** `levels/Level0[1-5].tscn` — `ShadeGrid` transform `(-6, 0, 6.5)` and `size = Vector2(12, …)` in all five.

### P4 — No goals beyond "reach the door": zero replay value (high)
- **What.** Stars are always 3 (`ShadowRunFeature.gd:1306`), no par, no timer, no collectibles, no optional challenge. `LevelProgress` already stores `level_stars[id]` and XP, but nothing earns them.
- **Why it hurts.** A 5-level puzzle game with binary completion is ~10 minutes of content, once. Mobile puzzle players expect a mastery layer (3-star par, a hidden pickup, a "no hop" or "never seen" challenge) — it is the cheapest content multiplier there is.
- **Evidence.** `LevelProgress.complete(..., stars: int = 3, ...)`; `LevelCompletePanel` shows no score.

### P5 — Level 5 removes the core verb in the hardest level (high)
- **What.** Village Watch puts the sun on autopilot (`auto_sun = true`, 4 keys, hold 8 s / sweep 3 s, +16 s first hold) and locks both controls behind chains (`SunLock`).
- **Why it hurts.** The one thing that makes this game unique — *you are the sun* — is taken away exactly when the player should be using it most cleverly. The level becomes a timing / waiting game ("stand on shade that survives the next sweep, or hide"), with long idle holds. An auto-sun is a good *twist* for a mid-game level, but as the finale it reads as "the designer took the toy away". The level also currently **fails its own patrol check** (chokepoints 2, 4, 5; CONTEXT TODO) and its documented section **C ("hide in the barrels") no longer exists**: `barrel_hide_1` is `visible = false` and moved to `y = 98.4` (`Level05.tscn:169-171`). The tutorial line "Tap a haystack, cart, crates or barrels" still advertises it.
- **Evidence.** `Level05.tscn` root properties and `barrel_hide_1`; `LevelValidatorRunner` known failure.

### P6 — Villagers are not a threat to a vampire who outruns them 2:1 and hides anywhere (high)
- **What.** Dracula runs 8 m/s; villagers patrol at 1.2–1.5 m/s and chase at 3.8 m/s. Dracula is, by the core rule, *always in shade*, so detection always uses `shade_multiplier` 0.5 → 2.4 s to be spotted (the 2× sun multiplier only applies while he is already burning). He crosses a 4.5 m (L4) / 6 m cone in under a second. Hiding is instant, unlimited (`max_hide_time = 0` on every spot) and also makes him **sun-proof**, so a hide spot is simultaneously a stealth reset, a sun-free pivot and a safe room.
- **Why it hurts.** The stealth layer adds UI (cones, meters, tutorial lines) without adding decisions. The only real danger is the 1.0–1.8 m lantern instant-spot. Hiding is a dominant panic button that also trivialises the sun in L5.
- **Evidence.** `VillagerController.gd:62-103` exports; `HideSpot.gd:22`; `Level04.tscn` villager `vision_range 4.5`, `lantern_spot_radius 1.0`, `walk_speed 1.2`.

### P7 — The two systems don't talk to each other (medium-high)
- **What.** Sun and villagers are separate layers: villagers don't react to light or shadow, the sun doesn't change what villagers do, and the shade Dracula stands in barely affects being seen (see P6).
- **Why it hurts.** Depth comes from interactions. Right now the sun puzzle and the stealth puzzle sit on top of each other instead of multiplying. Natural interactions are missing: *a villager's shadow is shade*; *moving the sun blinds / dazzles a villager*; *a long shadow cast by a villager or cart moves with them*; *lanterns light patches Dracula can't stand in*.
- **Evidence.** `VillagerController` uses `ShadeGrid.find_ground_path` (ignores sun); villagers are not on the `shadow_caster` layer (only props are).

### P8 — Teaching by text walls, solutions in hints (medium)
- **What.** L1 hint: "Rest in the statue's shadow while you turn it." L3 hint: "Lower the sun to reach the wall, then swing it left to open the gate" — that is the solution. L4 plays 4 lines × 4.5 s, L5 plays 6 lines (~24 s) in a banner while the game runs; nothing records that a tutorial was seen, so it presumably replays on every retry.
- **Why it hurts.** Text that states the answer removes the "aha"; long banners on a portrait phone are skipped and then the player is confused. Mechanics should be taught by a constrained space (only one thing works), not by instructions.
- **Evidence.** `hint` and `tutorial_steps` in `Level01/03/04/05.tscn`; `ShadowRunFeature.gd:440-443`.

### P9 — Difficulty curve is flat, then jumps sideways (medium)
- **What.** L1 (1 pivot) → L2 (1 pivot, two equivalent routes) → L3 (2 pivots) → L4 (1 pivot + one slow villager, *easier* than L3 by design) → L5 (no sun control, two villagers, timing).
- **Why it hurts.** There is no "test" level after each "teach" level and no level that combines mechanics at full strength. Hops (`max_hop_distance` 1.0) are never the focus of any level; elevation (shadow *length*) only matters in L3's hint. Two of the game's knobs are never taught.
- **Evidence.** `min_sun_adjustments` per level; L3 is the only one with `elevation_min` raised (35°).

### P10 — Failure is a full restart of a 40–60 m level (medium)
- **What.** Burn or catch → Game Over → Retry reloads the scene (`_leave(level.scene_file_path)`) with the intro pan (skippable) and tutorial again. No checkpoints, no undo.
- **Why it hurts.** Deaths in this game are often *experiments* ("what if I swing it here?"). Punishing an experiment with a full replay of solved sections teaches players to stop experimenting — the opposite of what a puzzle wants. 1.2 s from full sun to ash is also short for a dial the thumb is still on.
- **Evidence.** `ShadowRunFeature.gd:1325,1362,1376`; `ShadowSensor.burn_rate = 100/1.2`.

### P11 — Readability gaps on a phone (medium)
- **What.** (a) No preview of *where shade will be* before committing the sun — you see it only as the sun moves (fine for scrubbing, bad for planning). (b) Vision cones are drawn unclipped by walls, so the drawn threat lies. (c) Large casters hide part of the level from the fixed camera (L3 gate). (d) The camera can't be panned, so the player can't scout the route ahead on a 50 m level without walking.
- **Why it hurts.** A planning game needs the information to plan. Hidden or wrong information turns failures into "unfair" rather than "my mistake".
- **Evidence.** Prototype doc → *Known issues*; *camera pan not implemented*.

---

## Ranked improvements

Each: the change → the experience it creates → effort (S < 1 day, M a few days, L a week+).

### I1 — Make the sun a counted resource: "sun turns" with a par (addresses P1, P4) — **M**
Count a "turn" each time the player releases the sun dial after moving it more than a few degrees. Each level gets a **par** (the validator already computes the minimum adjustments — use `LevelSolver` to write it). Stars: ★ reach the crypt, ★★ within par + 1, ★★★ at par. Show "Sun ☀ 2 / par 2" in the top bar.
*Experience:* players look at the level and think *before* they touch the dial; a 3-star clear feels earned and is shareable. Free scrubbing is still allowed for the first star, so casual players aren't blocked.

### I2 — Remove or delay the goal-connected glow (P2) — **S**
Options, cheapest first: drop it entirely; show it only after N failed attempts (assist); or make it an explicit hint button that costs a star.
*Experience:* the "the path is open!" moment becomes the player's own discovery.

### I3 — Scoring, collectibles and optional challenges (P4) — **S–M**
Wire real stars (I1). Add one **blood vial** per level placed off the obvious route, in shade only at an angle the main route doesn't need. Optional per-level badges: *Never seen*, *No hops*, *Under 30 s*. All three use data the game already has (sun turns, detection events on `GameBus.villager_alerted`, hops in `DraculaController._hops`).
*Experience:* replaying a solved level becomes a fresh puzzle ("now do it at par *and* get the vial").

### I4 — Rebuild level 5 around a *shared* sun; move auto-sun to a mid-game twist (P5) — **M**
Keep the auto-sun loop, but let the player **nudge** it (e.g. a limited "hold the sun" / "push it back 15°" charge — a natural first power-up for the existing `PowerUp.gd` stub). Fix the missing barrel section or remove the line from the tutorial; make the level pass its patrol check. Put the pure auto-sun level at position 3–4 of a world, not last.
*Experience:* the finale asks "use your sun skills under pressure" instead of "wait for the sun".

### I5 — Make villagers and light interact (P6, P7) — **M**
Pick two, not all:
1. **Villagers cast shade** (put them on the `shadow_caster` layer, shade grid re-casts their cells): Dracula can *follow in a villager's shadow* — the signature stealth-vampire moment.
2. **Lanterns un-shade**: a lantern's light radius counts as sun for exposure (smaller burn rate). Patrols now carve moving holes in your shade path.
3. **Low sun dazzles**: a villager facing within ~20° of a low sun has a shortened vision cone. Turning the sun becomes a stealth tool.
4. **Hide spots have limits**: `max_hide_time` 4–6 s, and hiding no longer shields from the sun on some spots (a cart with a torn cover).
Also: chase speed ≥ Dracula's walk speed (5 m/s) for 2–3 s bursts, so being seen costs something.
*Experience:* sun and stealth multiply — "if I lower the sun the guard can't see me, but then the wagon's shadow won't reach the gate…".

### I6 — Break the corridor (P3) — **M per level**
Same tech, new shapes: plazas (20 m wide sections; the grid supports any `size`), a fork that rejoins, a side alley holding the collectible, a crypt reachable from two directions, a dead end that *looks* promising at the start angle. Use the portrait camera's strength: tall vertical routes that wind left–right.
*Experience:* the player scans, plans and is occasionally wrong — the core of a satisfying puzzle.

### I7 — Teach with space, cut the text (P8, P9) — **S**
Replace solution hints with one-verb nudges ("Turn the sun."), shown once per level (save a `seen` flag). Shorten L4/L5 tutorials to ≤ 2 lines; teach hiding by placing the first villager so the haystack is the only option. Add a dedicated **hop** level and an **elevation** level (shadow length matters), each followed by a level that combines it with what came before.
*Suggested 10-level arc:* 1 sun turn · 2 pivot timing · 3 elevation (long shadows) · 4 hops · 5 combine (test) · 6 first villager · 7 villager shadows / lantern · 8 auto-sun twist with nudges · 9 two villagers + hops · 10 finale using everything.

### I8 — Cheap retries: checkpoint at each pivot, longer burn window (P10) — **S–M**
Respawn at the last pivot spot Dracula stood on when he started a sun turn (state = position + sun angle, villagers reset to their timeline). Raise the burn time from 1.2 s to ~1.8 s, or give the first exposure of a level a "flinch-and-retreat" grace.
*Experience:* experiments are cheap, so players experiment — which is how they find solutions.

### I9 — Planning aids that don't give the answer (P11) — **S–M**
A **ghost sun**: while the finger is on the dial *but before release*, show the target shadows faintly and keep the real ones (the grid can already evaluate any angle). Clip drawn cones by walls (a few rays, coarse fan mesh). Add a **scout** button that pans the camera to the crypt and back (reuses the intro pan).
*Experience:* players plan with the information they need; failure feels fair.

### I10 — Juice the "aha" (all) — **S**
When a shade path newly bridges a gap Dracula couldn't cross before, play a soft chime and a ripple along the new shade. Dracula's footsteps sizzle at the shade edge. A short bat-swarm burst when entering the crypt, with the star count.
*Experience:* the core moment of the game finally sounds and looks like a reward.

---

## Interaction matrix (today → with I5)

| | Sun | Shade movement | Hops | Hiding | Villagers | Exposure |
|---|---|---|---|---|---|---|
| **Sun** | — | +++ | + | 0 → + (I5.4) | 0 → ++ (dazzle) | +++ |
| **Villagers** | 0 → ++ | 0 → +++ (their shadow) | 0 | ++ (dominant today) | — | 0 → + (lanterns) |
| **Hiding** | **− (makes sun irrelevant)** | + | 0 | — | ++ | **− (full shield)** |

Conflicts flagged: hiding fully shields from the sun and from villagers with no limit — it short-circuits both systems.

---

## Suggested next 3 things to build

1. **Sun-turn counter + par + real stars, and remove the goal glow** (I1 + I2 + the star part of I3). Small, uses the solver you already have, and instantly turns the toy into a puzzle with a mastery layer. Measure: do players pause before turning the sun?
2. **Villagers cast shade + hide-time limits + a faster chase burst** (I5.1, I5.4, chase tweak). Makes the stealth layer matter and fuses it with the core verb; follow-a-villager's-shadow is the trailer moment.
3. **Re-sequence and fix the level set**: fix Level 5 (missing barrel section, patrol check, sun nudge), add a hop level and an elevation level with non-corridor layouts (plaza / fork), and cut hints to one line shown once (I4, I6, I7). Then playtest the 7-level run with 3 people and watch where they stop thinking and start scrubbing.
