# Improvement review — whole game (2026-12-22)

Five read-only reviews in parallel: design and levels, code, mobile performance, UX/feel/audio, release readiness. Skills used: claude-code-game-studios:design-review, gamedev:level-design, gamedev:puzzle, gamedev:game-ui-ux, gamedev:performance-optimization, claude-code-game-studios:release-checklist. **(v)** = checked by hand in this session; the rest comes from reading code and docs, not from play or a phone.

`docs/CLAUDE_FIX_PLAN.md` is fully done; this file is the next work queue. Effort: S (under an hour), M (a session), L (several).

---

## Tier 1 — bugs and release blockers (fix first)

| # | Finding | Evidence | Fix | Effort |
|---|---|---|---|---|
| 1 | **Autosave on quit / focus-out never runs (v).** DataManager looks up `/root/DataManagerConfig` and `/root/SyncManager`, but GameService creates them as its own children, so the lookup returns null and `_notification` returns early. Same in `Config.gd` setters. | `addons/datamanager/autoload/DataManager.gd:202,336`, `Config.gd:29,37,59,66`, `game/autoloads/GameService.gd:40-43` | Use the parent fallback `_ready` already has (or inject the refs from GameService) | S |
| 2 | **Play can hang forever on the loading screen (v).** `preload_scene` only leaves its loop on LOADED / FAILED; `THREAD_LOAD_INVALID_RESOURCE` spins forever and `go_to` waits on it. | `game/scripts/managers/SceneManager.gd:58-77,124` | Treat INVALID_RESOURCE as failed; check `load_threaded_request`'s return | S |
| 3 | **LevelProgressTest fails (v)**, exit 1: "current_level should point at Rooftop Gaps", "completing level 1 must unlock level 2". The test still uses catalog positions from before the 5 intro levels were put in front (2026-12-10). Decide: should migrated v1 saves start at Intro01 or at their old next level? Then fix the test (or the migration). | `game/scenes/test/LevelProgressTest.gd:54,69` | Index by id via `_index()` in case 3; assert the intended current level | S |
| 4 | **Story card can stay up while the level runs.** The card pauses the tree directly; a focus-out → Pause → Resume unpauses under it, so guards and the sun run behind the card. | `ShadowRunFeature.gd:1582,1682` | Route the card through `_game.pause()/resume()`, or refuse `request_pause` while the card is open | M |
| 5 | **Fallback save writes old `stage_N` keys** into a v2 save, so that clear never shows on Home. | `ShadowRunFeature.gd:1536`, `SaveManager.gd:248` | Always `LevelProgress.complete`; `push_error` if `_entry_id` is empty | S |
| 6 | **All levels unlocked in release (v).** | `game/scenes/Home/Home.gd:21` | `unlock_all_levels = OS.is_debug_build()` or false | S |
| 7 | **Play Store export not ready.** Package `com.example.$genname`, empty version name, APK not AAB, no gradle build, empty min/target SDK, no adaptive icon or splash; test scenes ship in the APK. | `export_presets.cfg:13,32-58,71` (local only) | Real package id (permanent once uploaded), AAB + gradle template, adaptive icon PNGs (static), exclude `game/scenes/test/*` | M |
| 8 | **Store paperwork:** privacy policy, Data Safety, IARC rating, listing art. Check whether `PlatformUtils.gd:36` `OS.get_unique_id()` is ever called before answering "no data collected"; remove the backend stubs (`BackendService.gd`, placeholder URLs in `GameConfig.gd:22-24`). | — | — | M |

## Tier 2 — make it a game, not a tech demo (design)

| # | Finding | Evidence | Fix | Effort |
|---|---|---|---|---|
| 9 | **Sun-turn scoring can be gamed**, so the moons mean little. A turn counts per touch only if the net change > 4°: scrub and come back = 0 turns; hold the thumb down all level = 1 turn. | `ShadowRunFeature.gd:833-838`; CONTEXT 2026-12-11 "Open" | Count a turn each time the sun comes to rest at a new angle (> 4°, still ~0.3 s) | S |
| 10 | **No way to plan without scrubbing.** Seeing the result means turning the sun, so counting turns punishes exploring. | GDD §10.3 (sun preview deferred) | Ghost preview: faint target shade while the thumb is down, apply on release (the grid can already evaluate any angle) | M |
| 11 | **Par is loose; 3 moons never ask for the optimum**, and moons unlock nothing. | `LEVEL_LADDER.md`, `LevelProgress.stars_for:104` | 3 moons = solver minimum; show "best possible" after the first clear | S |
| 12 | **Lost bats only in 3 of 15 levels**, but Home says "Bats N/15", a goal no one can finish. | `tools/level_maps.py` (`bat=None`), `Home.gd:62` | One bat per level off the main route; `start_search --bats` | S-M |
| 13 | **Nothing brings a player back on day 2**: no unlocks, power-ups are a stub. | `powerups/PowerUp.gd`, GDD §6.3 | Moons and bats unlock things on the globe: Bat Dash at N bats, "night challenge" variants (no hide, never seen, par−1) | M |
| 14 | **Difficulty jump** Intro05 (~59 m, par 1, no key) → Gargoyle's Watch (127 m, key, guard, par 3); later levels grow by length, not depth. | `LEVEL_LADDER.md`, `level_maps.py:41-52` | A bridge level (one key, ~80 m, par 2); order levels by solver states explored | M |
| 15 | **Later mechanics are not taught**: no coach step for hops, hide timers or following a guard's shadow; the guard tip still says "tap a haystack" (now the Hide button). | `TutorialCoach.gd:26-36` | Coach steps `hop`, `hide_timer`, `shadow_follow`; reword the guard tip | S |
| 16 | **Sun height is never taught or needed**: half the sun stick is noise. | STORY §10, validator | One level where only a low sun's long shadow bridges a gap; later, a high sun to light a gate crystal | M |
| 17 | **Levels 6–15 all feel alike**: same azimuth range ±60, keys + gates + guards; hops are automatic. | `level_maps.py` | Build levels around light vs shade conflicts (a crystal that needs light near the path), vary sun ranges (a dawn-in-the-east level) | M each |

## Tier 3 — feel, sound, UX, accessibility

| # | Finding | Evidence | Fix | Effort |
|---|---|---|---|---|
| 18 | **Nearly silent, no music.** 3 sfx files; key / gate / alert / crypt / dial slots empty; `play_music` never called; no bus layout; bite and Play share one whoosh. | `ShadowRunFeature.gd:185,191-196`, `AudioManager.gd:139,145` | Fill the 6 slots, an exposure-linked sizzle loop, one loop per act, `default_bus_layout.tres` (Music / SFX / UI), button taps | M |
| 19 | **SFX volume would not stick**: `play_sfx` overwrites the pool's `volume_db`. | `AudioManager.gd:99,116-120` | Set the SFX bus volume instead | S |
| 20 | **Sun guard is off after the tutorial**, but the GDD promises it is always on, so a stray thumb burns him. | `ShadowRunFeature.gd:154`, `TutorialCoach.gd:110`, GDD §2.3 | Decide: on by default (at least Act I), or fix the GDD | S |
| 21 | **No settings screen**: mute only on the map, no haptics toggle (`HapticsManager.set_enabled` has no caller), left-handed only as an export. | `Home.gd:57`, `SunJoystick.gd:32` | One Settings bottom sheet from Pause and the map: music / SFX sliders, haptics, swap sides, reduced motion, sun mode | M |
| 22 | **Burning vs spotted look alike to colour-blind players** (orange vs red edge vignette). | `ShadowRunHUD.gd:255-256` | Add a shape cue (static "!" / eye SVG when spotted) and distinct sounds | S |
| 23 | **Exposure ring is in the top corner**, away from Dracula; burn is 1.8 s. | GDD §8.2 | Small static arc over Dracula while exposure > 0; keep the corner ring | M |
| 24 | **Sun stick is live in Intro01–02** before the sun is taught; a stray touch moves shadows unexplained. The "sun" step completes on any tiny turn. | `Intro03.tscn:60`, `TutorialCoach.gd:123` | Lock the sun stick until Intro03; make the sun step shade a marked cell | S-M |
| 25 | **No reduced-motion option** (panel tweens, shake, red flash). | `UiMotion.gd:13-54` | One `reduced_motion` flag read by UiMotion and the shake / flash calls | S |

## Tier 4 — mobile performance (measure each with FrameStats on the phone)

Today: ~12 ms GPU on a Snapdragon 8s Gen 3, about 2× a mid-range budget; L10 ~410 draw calls.

| # | Change | Evidence | Expected | Effort |
|---|---|---|---|---|
| 26 | **Sun `sky_mode = SKY_MODE_LIGHT_ONLY` (v: not set).** The procedural sky reads the sun, so the sky's lighting is likely rebuilt every frame the sun turns (sweep draws 159 → 458 on L10). | `SunRig.tscn`, `dusk_village.tres` | Sweep GPU close to idle (hypothesis) | S |
| 27 | **Jolt is set on the 2D line (v)**, so 3D physics (all shade rays) still uses the default engine. | `project.godot:108` `2d/physics_engine="Jolt Physics"` | Change to `3d/physics_engine`; re-run the validator on all 15 levels | S |
| 28 | Render scale 0.6 → 0.5 | `project.godot:121` | ~2–3 ms GPU, softer 3D | S |
| 29 | Cap ShadeGrid rays per **rendered frame** (not per physics tick); give the villager re-cast a budget too | `ShadeGrid.gd:281,344-395` | Physics spikes 6–17 ms → ~2 ms | S |
| 30 | Cheaper ground shader (drop one noise octave + grain) | `ground_dirt.gdshader:36-39` | 0.5–1 ms | S |
| 31 | Ground split into ~16 m tiles so each sees only nearby lights | `Level10.tscn:141`, `make_level.py` | 0.5–1.5 ms on L8–L10 | M |
| 32 | Buildings without `discard` by default; swap to the fading material only while fading | `surface_common.gdshaderinc:33-43`, `RunCameraController.gd:1340-1357` | 0.5–1.5 ms (hypothesis) | M |
| 33 | MultiMesh for repeated props (61 fences on L10) | `make_level.py` | −60–120 draw calls | M |

## Tier 5 — code health and repo hygiene

| # | Finding | Fix | Effort |
|---|---|---|---|
| 34 | `ShadowRunFeature.gd` is 1735 lines doing ~8 jobs | Split out `RunFeedback`, `BiteController` first (fewest links), then `HideController`, `RunInput`, `CheckpointStore`, `StoryFlow` | L |
| 35 | `/root/` lookups against the architecture rule | `ShadowRunFeature.gd:376`, `UIController.gd:17`, `ExitConfirmPanel.gd:34,82`, `SceneManager.gd:116,205`: rely on injection | S |
| 36 | Stale touches after pause can cancel the next move as a "pinch" | Clear `_touches` when leaving PLAYING (`ShadowRunFeature.gd:873,909`) | S |
| 37 | ~35 raw `print("[STARTUP…")` in shipping code | Route through Logger (`SceneManager.gd:88-109`, `ShadowRunFeature.gd`, `ShadeGrid.gd:127,137`) | S |
| 38 | Dead code: `PowerUp.gd` (until #13), `BackendService.gd`, `GameFlowFeature.gd`, `ProgressionFeature.gd`, `FeatureFactory`, `RunCameraController._save_mgr`, unused SaveManager currency / alias methods | Delete | S |
| 39 | Committed `Draculaupdate.apk` (+ `.idsig`) rewritten every export; `Draculaupdate.zip`, `scratch/` not ignored | `git rm --cached`, ignore `*.apk *.aab *.idsig *.zip scratch/` | S |
| 40 | No CI; `export_presets.cfg` not in git | GitHub Actions running the 5 headless checks (fail on `SCRIPT ERROR` too); commit the preset without keystore secrets | M |

---

## Recommended order

1. **Tier 1 items 1–6** in one session: real bugs, mostly S.
2. **The sun as a real puzzle**: #9, #10, #11 together, then playtest whether people plan before turning.
3. **Sound pass** #18–19: the single biggest "feels unfinished" gap.
4. **Perf quick wins** #26–29, measured on the phone before / after.
5. **Retention**: #12, #13; then **level variety** #14–17.
6. **Settings + accessibility** #20–25.
7. **Store prep** #7–8, #39–40 before any upload.
