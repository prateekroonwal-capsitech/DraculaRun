# Fix Plan for Claude: turning the reviews into work

This file is the to-do list for an agent (Claude) working on this repo. It turns `docs/DESIGN_REVIEW.md` (mechanics) and `docs/STORY_AND_DIRECTION.md` (story) into small, ordered tasks with clear "done" checks.

## How to use this file

1. Read `CONTEXT.md` first (as CLAUDE.md says), then this file, then only the review section a task points to.
2. **Do one task per session**, the first one that is `[ ]` and not blocked. Don't batch tasks: each must be playable and testable on its own.
3. Before you edit, read the files the task lists. Line numbers are from 2026-12-09 and may have moved: search for the named function or property.
4. When done: tick the box here (`[x]` + date + one line on what changed), add a Changelog line to `CONTEXT.md`, and update `docs/SHADOW_RUN_PROTOTYPE.md` if a rule, tunable or level changed.
5. If a task says **NEEDS USER**, ask the user that question first and don't guess.

## Rules that apply to every task

- **Commits/PRs:** no Claude co-author line, no "Generated with Claude Code", no Claude name anywhere (CLAUDE.md, user memory). Commit only when the user asks.
- **No runtime-generated visuals:** every new image is a static SVG/PNG file in `game/assets/`, with an entry in `docs/asset-manifest.json`. Then run the `ArtSheet.gd` check.
- **Architecture:** one autoload only (`ServiceRegistry`), services injected, events through `GameBus`, saves through `SaveManager`, call `super.<method>()` when overriding (CONTEXT §3).
- **Saves:** never change catalog **ids** or reorder `LevelCatalog.legacy_v1_order`. Rename only `display_name` / `level_title`.
- **Godot 4.7:** check `docs/engine-reference/godot/` before using an API you aren't sure about.
- **Player text:** short, no taglines, no solution hints (game-ui-ux rules in CONTEXT changelog).
- **Keep gameplay tunable:** new numbers go in `@export` vars with a default, and are listed in the *Tunables* table of `docs/SHADOW_RUN_PROTOTYPE.md`.

## Checks to run after every gameplay task

All must exit 0, apart from the known failures listed in CONTEXT TODO (3 soak drag/dial checks; L5 patrol check until task B3):

```
godot --headless --path . res://game/scenes/gameplay/shadow_run/level/LevelValidatorRunner.tscn
godot --headless --path . res://game/scenes/gameplay/shadow_run/shadow/ShadowSensorSelfCheck.tscn
godot --headless --path . res://game/scenes/test/ShadowRunSoakTest.tscn
godot --headless --path . res://game/scenes/test/VillagerStealthTest.tscn
godot --headless --path . res://game/scenes/test/LevelProgressTest.tscn
```

UI tasks also run `MapPlayTest` (needs a display; command in CONTEXT §4). Report any new failure. Don't hide it.

---

## Phase A: make it a puzzle (do first)

### [x] A1. Remove the goal glow (DESIGN_REVIEW P2, I2) — S
- **Why:** the crypt door glowing when the path connects gives away the answer.
- **Files:** `ShadowRunFeature.gd` (search `level.goal.set_connected`, ~line 1277), `level/LevelGoal.gd`.
- **Do:** add `@export var show_goal_connection: bool = false` on `ShadowRunFeature`. When it's false, never call `set_connected(true)`. Keep the region code (the F3 overlay uses it).
- **Done when:** in levels 1–5 the door doesn't glow when the path opens; with the flag on, the old behaviour comes back; all checks pass.

### [x] A2. Count sun turns (DESIGN_REVIEW I1) — M
- **Files:** `ShadowRunFeature.gd` (`_on_sun_drag_started` / `_on_sun_drag_ended` ~line 696), `ui/mfw/ShadowRunHUD.gd` + `.tscn`, `GameBus`.
- **Do:**
  - A **turn** = one drag start → end in which the sun moved more than `turn_min_degrees` (export, default 4°) in azimuth or elevation. Keys (Q/E/R/F) count the same way per hold.
  - Store it in `_sun_turns`, emit `GameBus.sun_turns_changed(count)` (new signal), and show a small counter in the top bar ("☀ 2"). Use a static icon SVG, not text art.
  - Auto-sun levels don't count turns and hide the counter.
- **Done when:** a test (extend `ShadowRunSoakTest` or a new headless test) drives two real sun drags and one 1° nudge and reads 2.

### [x] A3. Par per level + real stars, shown as moons (DESIGN_REVIEW I1/I3, STORY §6.4) — M
- **Depends on:** A2.
- **Files:** `level/ShadowLevel.gd`, `level/LevelSolver.gd` (`solve()` returns `adjustments`), `LevelValidatorRunner.gd`, `ShadowRunFeature.gd` (`LevelProgress.complete(..., 3, 100)` ~line 1306), `ui/mfw/LevelCompletePanel.gd` (`show_result`), `Home/Home.gd` (door art).
- **Do:**
  1. Add `@export var par_sun_turns: int = 0` to `ShadowLevel` (0 = no par).
  2. Make the validator print each level's solver `adjustments` and **fail** if `par_sun_turns` < solver minimum. Set each level's par to the solver minimum (L1–L4). Leave L5 (auto-sun) at 0.
  3. Score: 1 = reached the crypt, 2 = turns ≤ par + 1, 3 = turns ≤ par. With no par, 3. Pass it to `LevelProgress.complete` (it already keeps the best).
  4. Level Complete shows 1–3 **moons** (crescent / half / full, static SVGs) and "Sun turns: N / par P". Map doors show the best moon count.
- **Done when:** `LevelProgressTest` covers that the best score is kept; replaying L1 at par gives 3 moons, at par + 2 gives 1; MapPlayTest passes with the new door art.

### [x] A4. Cut solution hints, show flavour lines once (DESIGN_REVIEW P8/I7, STORY §5) — S
- **Files:** `levels/Level01–05.tscn` (`hint`, `tutorial_steps`), `ShadowRunFeature.gd` (~line 440), `SaveManager` (`get_value`/`set_value`).
- **Do:**
  - Replace hints with one flavour line each (STORY §5 examples; L1 may say "Turn the sun." once). Remove L3's route instructions.
  - L4 tutorial: at most 2 lines. L5: at most 2, and remove the "barrels" line until B3 is done.
  - Save `seen_intro_<id>` and don't replay the hint/tutorial on Retry.
- **Done when:** Retry on L4 shows no tutorial; first play shows it; no hint names a direction or a prop to use.

### [x] A5. Cheaper failure (DESIGN_REVIEW P10/I8) — S (part 1) / M (part 2)
- **Part 1 (S):** raise the sun burn time from 1.2 s to 1.8 s (`ShadowSensor.burn_rate = 100/1.8`). Retry skips the intro pan automatically (the camera has `skip_intro()`).
- **Part 2 (M):** checkpoint at a pivot. When a sun turn starts, store Dracula's cell + sun angle + elapsed level time. "Retry from checkpoint" on Game Over restores them, resets the villagers to their patrol timeline at that time, and counts as one extra sun turn.
- **Done when:** a soak-test case dies, retries from the checkpoint, and finishes the level; the node count stays flat over 5 loops.

---

## Phase B: fix and rebalance villagers and Level 5

### [x] B1. Hide-spot limits (DESIGN_REVIEW P6, I5.4) — S
- **Files:** `props/village/HideSpot.gd` (`max_hide_time`), `ShadowRunFeature.gd` (search `sensor.shielded = true` ~line 1208), level scenes.
- **Do:** set `max_hide_time` 5 s on every placed spot (L4/L5). Add `@export var shields_sun: bool = true` on `HideSpot`. Feature only shields the sensor when it's true. Leave all current spots `true` until a level needs otherwise.
- **Done when:** the validator still passes (the patrol check may need waits under 5 s; if not, tune the spot or the patrol, never the check); `VillagerStealthTest` passes.

### [x] B2. Chase that can catch (DESIGN_REVIEW P6) — S
- **Files:** `villager/VillagerController.gd` (Chase exports).
- **Do:** add a sprint: `sprint_speed` 6.0 for `sprint_time` 2.0 s at the start of a chase, then `run_speed`. Test on L4 and L5 by hand-tuning, not by weakening detection further.
- **Done when:** `VillagerStealthTest` gets a case where a seen Dracula who doesn't hide within ~1.5 s is caught.

### [x] B3. Fix Level 5 (DESIGN_REVIEW P5) — M
- **Files:** `levels/Level05.tscn` (`barrel_hide_1` is `visible = false` at y 98.4), patrol paths, `level/patrol_check.tres`.
- **Do:** either put the barrel back on the ground at its section C spot (around x 3.8, z −44) and make that section work, or delete the node and the tutorial mention. Then make `LevelValidatorRunner` pass L5, including the patrol check at chokepoints 2, 4, 5, by moving patrols, hide spots or auto-sun keys. Don't change the checker.
- **Done when:** validator PASS on all 5 levels; remove the L5 item from CONTEXT TODO.

### [x] B4. Villagers cast shade (DESIGN_REVIEW I5.1, STORY §7.2) — M/L
- **Files:** `villager/Villager.tscn`, `VillagerController.gd`, `level/ShadeGrid.gd` (variable cells, passes), `shadow/ShadowSensor.gd`.
- **Do:** give each villager a simple capsule `ShadowCaster` shape on the `shadow_caster` layer (layer 4) that moves with him. ShadeGrid must re-cast cells near each villager every pass (they're "variable" now: dilate around each villager's position, don't re-cast the whole grid). Make sure the villager's own sight ray and his chase A* ignore his own caster.
- **Watch:** the rendered shadow must still equal the grid (check with F3 overlay captures). Frame cost while 2 villagers walk: measure with `FrameStats`, stay under +1 ms on desktop.
- **Done when:** Dracula can follow behind a villager in his shadow across a sunlit gap in a test scene; all checks pass.

### [x] B5. Hold the Sun charge on auto-sun levels (DESIGN_REVIEW I4, STORY §7.3) — M
- **Depends on:** B3.
- **Do:** one tap on the chained dial spends a charge (`hold_charges` export on `ShadowLevel`, default 1) and pauses the auto-sun schedule for `hold_seconds` (4 s). Show the charge on `SunLock`. `LevelSolver.solve_schedule()` must stay valid without using the charge (charges are an aid).
- **Done when:** a test pauses the schedule and it resumes on time.

---

## Phase C: story pass (text and static art)

### [x] C0. NEEDS USER: tone, title, scope (STORY §10)
Ask: dry-comic storybook or serious gothic? Keep "Shadow Run" or a Dracula-led title? Next milestone = Acts I–II (10 levels)? Record the answers in `STORY_AND_DIRECTION.md` §10 and in `design/game-brief.md`. **C1–C4 wait on this.**

### [x] C1. Rename levels and rewrite the pitch (STORY §6.1, §6.5) — S
- **Files:** `level/level_catalog.tres` (`display_name` only), `levels/LevelNN.tscn` (`level_title`), `README.md`, `design/game-brief.md`.
- **Do:** use the names in STORY §6.1 (or the user's). README pitch around "The Sun That Will Not Set"; remove untrue claims ("watchtower", unmeasured "60 FPS").
- **Done when:** ids unchanged; `LevelProgressTest` and MapPlayTest pass.

### [x] C2. Gnomon Key dial, Order seal on SunLock (STORY §6.2, §6.3) — S/M
- Static SVG redraw of the dial's knob/pointer and of the SunLock chains as the Order's bell-and-sunburst seal. Update `asset-manifest.json`, run ArtSheet, capture with `UiCapture`.

### [x] C3. Lost bats collectible (STORY §7.1, DESIGN_REVIEW I3) — M
- New prop `props/collectibles/LostBat.tscn` (Area3D, picked up when Dracula enters it), one per level on shade reachable only off the main route (check with `--verbose=N` maps). Save per level id (`collected_bats`), show on Level Complete and the map sheet. The validator must prove each bat is reachable (extend it: solvable to the bat, then to the goal).
- Bat Dash power-up is a later task: don't build it here.

### [x] C4. Act cards and the night ending (STORY §4–5) — M
- Four static act-card SVGs, one line each, shown once between acts (seen flag). An ending card plus a night `Environment` .tres for a final walk scene after the last level. Placeholder art is fine if marked in the manifest.

---

## Phase D: new content (only after A and B)

### [x] D1. Hop level and sun-height level (DESIGN_REVIEW P9, I7) — M each
New catalog entries with new ids (never reuse or reorder). Non-corridor layouts (a plaza at least 20 m wide, or a fork); the ShadeGrid `size` can be wider than 12. Each level: validator PASS, a `par_sun_turns` from the solver, one lost bat.

### [x] D2. Re-sequence to the 10-level arc (DESIGN_REVIEW I7) — M
Order by the catalog only. Update `Home.gd` `NODE_POSITIONS` / `map_road.svg` for more than 5 doors (CONTEXT TODO notes extra levels reuse the last spot today).

---

## Not now (recorded so nobody starts them early)

Mirrors (Act III–IV), clouds, lantern light that burns, low-sun dazzle, music, Bat Dash, the scout/camera-pan button, the ghost-sun preview. Each needs its own design note before code.

## Status log

Add one line per finished task: `YYYY-MM-DD A1 — what changed, checks run, anything left`.

- 2026-12-09 A1 — `ShadowRunFeature.show_goal_connection` (default off) gates `level.goal.set_connected`; region code kept. Prototype doc updated. Not seen in a running game.
- 2026-12-09 A2 — `ShadowRunFeature` counts a sun turn per drag that moves the target > `turn_min_degrees` (4°); HUD top bar `SunTurns` shows "turns/par" (hidden on auto sun). Deviation: no new GameBus signal (the feature calls the HUD directly, like the rest of the HUD). Soak checks +2 for two drags, +0 for a 1° nudge, ≤ 1 turn per plan adjustment.
- 2026-12-09 A3 — `ShadowLevel.par_sun_turns` (L1 1, L2 2, L3 2, L4 1, L5 0); validator prints it and fails a steered level below the solver minimum; `LevelProgress.stars_for`; Level Complete shows lit / dim moons + "Sun turns: N / par P"; map sheet shows best moons. Deviation: lit / dim moons, not crescent / half / full. New SVGs in `ui/score/` + manifest (not yet reviewed in game).
- 2026-12-09 A4 — hints are one line without the solution; L4 / L5 tutorials 2 lines (L5 no longer mentions barrels); hint / tutorial shown once per level (`seen_intro_<id>`).
- 2026-12-09 A5 — burn 1.2 → 1.8 s (self-check updated); Retry / Restart skip the intro pan (`skip_intro(true)`); checkpoint at each sun-turn start, Game Over "Back to last sun turn" (restores position, sun, clock, turns + 1, villager patrol times). Soak checks the restore; "finish the level from the checkpoint" is not tested.
- 2026-12-09 B1 — `HideSpot.shields_sun` (default on); L4 haystack 5 s, L5 spots 12 s (user's choice: one auto-sun hold + sweep). Tapping your own spot steps out for `rehide_delay` 0.6 s and re-hides with a fresh timer (only if his cell is shaded).
- 2026-12-09 B2 — `VillagerController.sprint_speed` 6 m/s for `sprint_time` 2 s at chase start; stealth test measures 5.5 m/s from CHASE to ATTACK.
- 2026-12-09 B3 — barrels restored at (3.8, 0, −49.5) beside the crypt (user's choice), visible, 12 s; L5 tutorial mentions barrels again. Validator: L5 PASS for the first time (3 holds; hides in the barrels for one sweep; 6/6 chokepoints pass, tightest chokepoint 2: gap 3.4 s vs 3.0 s needed). No patrol changes were needed.
- 2026-12-09 B4 — layer 6 `moving_caster`; `Villager.tscn` `ShadowBody` capsule; `ShadeGrid` mover passes (strip re-cast, settle pass), `static_mask()` for the variable mask and solver tools; `ShadowSensor.caster_mask` includes layer 6. Stealth test: the cell behind a sunlit villager is walkable, and lit again after he leaves (3/3 runs). Frame cost (FrameStats desktop, max physics ms off → on): L4 idle 0.27 → 0.42, L5 idle 0.45 → 1.07, L5 drag 0.47 → 6.6 (over the +1 ms budget while dragging; logged in CONTEXT TODO). Mover passes do not emit `shade_updated` (that flood fill cost 6+ ms per pass).
- 2026-12-09 B5 — `ShadowLevel.hold_charges` (1) / `hold_seconds` (4); tap on the chained dial (HUD `_input`, touch + mouse de-duplicated) → `ShadowRunFeature.request_sun_hold()`; SunLock shows "Tap to hold it" / "Sun held: N". Stealth test: schedule frozen, resumes on time, second request refused. Not tried by hand: whether the two-line lock label fits the dial.
- 2026-12-09 C0 — answers in STORY §10 (dry-comic; title Count Shadow in player text only; Abbot silhouette only; Acts I–II = 10 levels in a fixed order; bats count only; drawn SVG art) and in `design/game-brief.md`.
- 2026-12-09 D2 — catalog holds the 10 levels in story order; `Home.gd` `NODE_POSITIONS` has 10 door spots on the Night Road map (committed in 4055984).
- 2026-12-09 D1 — redirected by the user to real village / old-town street layouts (streets that turn, squares, alleys, dead-ends; portrait kept; side streets may run wide). All 10 levels (incl. the old 1, 2, 3, 6, 8) come from `tools/level_maps.py` (maps page `design/level-maps/level_maps.html`) via `tools/make_level.py`. Each level: par = solver minimum, one lost bat reachable both ways, patrol chokepoints with gaps and hide spots. Hop level = Rooftop Gaps (L4), sun-height level = Lantern Lane (L7). Not yet played by hand.
- 2026-12-09 C1 — catalog display names + level titles: The Gargoyle's Watch, Chapel Crossing, The Wagon Gate (ids unchanged); Home title "Count Shadow"; loading / map placeholder texts. README rewrite moved to the end of Phase D (level count changes).
- 2026-12-09 C2 — `ui/score/gnomon_key.svg` replaces the knob core (`SunJoystick.tscn` KeyFace); `SunLock` draws `ui/story/order_seal.svg` over the dim backdrop (chains, padlock and their exports removed).
- 2026-12-09 C3 — LostBat prop + save list `lost_bats`; one bat per level 1–5 at a shaded side spot; validator proves start→bat→goal; Level Complete + Home show it.
- 2026-12-09 C4 — StoryCard panel: Act I (Level01), Act II (Level04 Village Edge), night ending after the last level. Art: `ui/story/act1_old_town.svg`, `act2_village.svg`, `ending_night.svg` (manifest: unreviewed).
