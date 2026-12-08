# CONTEXT.md — handoff file for any agent working on this repo

> **Read this first.** Then read the detailed docs it points to only when you need them.
> **Keep it updated:** when you finish a task, edit the *Changelog*, *Current state* and *Next / TODO* sections below.

Last updated: 2026-12-08

---

## 1. What the game is

**Shadow Run (repo name: DraculaRun)** — a portrait (1080×1920) 2.5D gothic **shadow-puzzle / stealth** game for mobile, built in **Godot 4.7 (Mobile renderer), GDScript**.

- Dracula can only walk where it is **shaded**. Sunlight fills an exposure meter → burns to ash.
- Player **rotates the sun** (azimuth + elevation) to reshape shadows, then **taps / drags** to move Dracula through shade.
- Later levels add **villagers** with lanterns + vision cones (detect → chase → catch) and **hide spots** (barrel, haystack, covered cart, crate stack).
- Goal: reach the **crypt door** at the end of each level.
- Lose conditions: `sunlight` (burned) or `caught` (villager).

## 2. How to run

- Open in Godot 4.7+, press F5. Main scene: `game/scenes/boot/Boot.tscn` → Home → Level select → `LevelNN.tscn`.
- Single level: open `game/scenes/gameplay/shadow_run/levels/LevelNN.tscn`, press F6.
- Desktop controls: click/drag = move, Q/E = sun azimuth, R/F = sun elevation, Esc/P = pause, F3 = debug overlay.
- Headless checks (all exit 0 on pass):
  ```
  godot --headless --path . res://game/scenes/gameplay/shadow_run/level/LevelValidatorRunner.tscn
  godot --headless --path . res://game/scenes/gameplay/shadow_run/shadow/ShadowSensorSelfCheck.tscn
  godot --headless --path . res://game/scenes/test/ShadowRunSoakTest.tscn
  godot --headless --path . res://game/scenes/test/VillagerStealthTest.tscn
  godot --headless --path . res://game/scenes/test/LevelProgressTest.tscn
  ```
- Android: an APK is committed at `Draculaupdate.apk`. `export_presets.cfg` is **not** in git (local only).

## 3. Architecture (rules you must follow)

- **No runtime-generated visuals** (user rule): art and UI images are static asset files (SVG/PNG in `game/assets/`), never screenshots captured or textures/gradients built at runtime.

- **Only one autoload:** `ServiceRegistry` (`game/autoloads/ServiceRegistry.gd`). Do NOT add more autoloads.
- `GameService` is a node inside `Boot.tscn` (composition root); it creates the managers in `game/scripts/managers/` (GameManager, AudioManager, SaveManager, SceneManager, UIManager, HapticsManager, NetworkManager).
- Services are injected into scene controllers by `SceneManager`; don't use `/root/...` paths.
- Events go through `GameBus` (`game/autoloads/GameBus.gd`).
- Saves go through `SaveManager` (backed by `addons/datamanager/`), never raw `FileAccess`.
- When overriding base controller methods, always call `super.<method>()`.
- Full rules: `docs/DEVELOPER_CHEATSHEET.md`.

## 4. Where things live

| Path | What |
|---|---|
| `game/scenes/gameplay/shadow_run/ShadowRunFeature.gd` | **Main gameplay brain** (~1400 lines): input (tap/drag), sun control, guard, completion/game-over, auto sun, tutorial |
| `.../shadow_run/ShadowRun.tscn` | Shared gameplay shell instanced by every level (sun, Dracula, sensor, camera, HUD…) |
| `.../shadow_run/levels/Level01–05.tscn` | The 5 levels |
| `.../shadow_run/level/` | `ShadowLevel` (level root script), `ShadeGrid` (walkable shade A*), `LevelSolver` + `LevelValidatorRunner` + `PatrolCheck` (prove levels solvable), `LevelCatalog` (`level_catalog.tres`), `LevelProgress` (save/unlock by id) |
| `.../shadow_run/player/` | `DraculaController` (movement, hop, hide, burn/death), `DraculaVisual` (anim tree), FX scenes |
| `.../shadow_run/villager/` | `VillagerController` (patrol, vision, detection, chase, attack) |
| `.../shadow_run/sun/SunRig.gd` | Sun light rig + smoothing |
| `.../shadow_run/shadow/ShadowSensor.gd` | Exposure meter (rays from feet to sun) |
| `.../shadow_run/props/` | Casters (buildings, walls, statues…), obstacles, village props, `hide/` spots (`HideSpot.gd`), `goal/CryptDoor.tscn` |
| `.../shadow_run/powerups/PowerUp.gd` | **Stub only** — interface for future power-ups, nothing uses it |
| `game/scenes/ui/mfw/` | HUD, SunJoystick (dial), SunControl (slider), SunLock, Pause, LevelComplete, GameOver, ExitConfirm (all bottom sheets), ExposureMeter (portrait ring) |
| `game/scenes/ui/common/SafeAreaMargin` | Notch / safe-area handling |
| `game/assets/ui/gothic_theme.tres` | **Shared UI theme** (set on each screen's root). Variations: `TitleLabel`, `PrimaryButton`, `BottomSheet` (full-width panel, gold top edge, cut top corners, room for the gesture bar). Change colours/fonts/buttons HERE, not per scene |
| `game/scenes/Home/Home.tscn/.gd` | **Night Road map** = Home and level select in one screen: scrolling road (village bottom → castle top), one crypt door per level at `NODE_POSITIONS` (keep in sync with `map_road.svg`), pulsing ring on the selected door, bottom sheet with tile, name, state and Play, sound toggle (saved as `sound_muted`). Locked door: shake + "Clear <prev> to open" |
| `game/assets/sprites/single/ui/map/` | Map art: `map_road.svg` (1080×2700), doors `node_open/done/locked.svg`, `node_ring.svg`, `icon_sound_on/off.svg`, HUD ring `ring_under/fill/portrait.svg` |
| `docs/asset-manifest.json` | **Asset manifest**: every drawn image + the font with size, on-screen size, alpha, source, licence, review state. All drawn art is SVG written as code (no image model); answer Steam's AI-content survey from `source.kind`. New art → add an entry |
| `game/scenes/test/ArtSheet.gd` | Checks every manifest SVG (size, real alpha) and saves a contact sheet at on-screen scale: `godot --headless --path . -s res://game/scenes/test/ArtSheet.gd -- --out=<dir>` |
| `game/assets/sprites/backgrounds/levels/tile_<id>.svg` | Drawn level-card tiles (one landmark per level), wired via `LevelCatalogEntry.thumbnail` in `level_catalog.tres`. New level → add a tile SVG |
| `game/assets/fonts/Cinzel-Variable.ttf` (+ `Cinzel-OFL.txt`) | Title font (SIL OFL, from github.com/google/fonts), used at weight 700 by the theme's `TitleLabel` / `PrimaryButton` |
| `game/assets/sprites/single/ui/emblems/` | Panel emblems (pause moon, crypt door, burned sun+ash, caught lantern+pitchfork, exit coffin) and `icon_pause.svg` for the HUD |
| `game/scripts/utils/UiMotion.gd` | Shared UI tweens: `slide_up(dim, holder)` for bottom sheets (pass the full-rect `Center`, not the Panel: containers reset child position), `pop_in(dim, holder)`, `add_press_feedback(root)`, `stagger_in(items)`. Pause-safe |
| `icon.svg` | App icon: Dracula silhouette on the moon (512×512) |
| `game/scenes/test/UiCapture.gd` | Screenshots every UI screen for a visual check at phone sizes |
| `game/scenes/test/FrameStats.tscn` | Frame-time capture per level (idle + sun sweep): avg / p95 / max ms, CPU and GPU render ms, draw calls. Needs a display: `godot --path . --resolution 540x1170 --disable-vsync --max-fps 0 res://game/scenes/test/FrameStats.tscn` |
| `game/scenes/test/MapPlayTest.tscn` | Play-test of the map UI through the real game (map doors vs save, locked door, Play, exposure ring, Pause Resume/Restart/Home, sound toggle, Exit, Game Over), PNG per step. Needs a display: `godot --path . --resolution 540x1170 res://game/scenes/test/MapPlayTest.tscn -- --out=<dir>` |
| `game/scenes/test/` | Headless test scenes |
| `game/assets/` | Models (.glb: villager only; Dracula and props are built in scenes), materials (.tres), shaders, audio (`audio/sfx/`) |
| `addons/datamanager/` | Persistence framework (local + Firestore storage, sync) |
| `addons/firebaseServer/` | TypeScript Cloud Functions scaffold (NOT production ready, not wired into gameplay) |
| `.claude/{docs,scripts,engines,genres,rules}`, `project.yaml` | Support files for the **Claude-Code-Game-Studios** plugin (fork: prateekroonwal-capsitech/Claude-Code-Game-Studios, v1.3.0), copied in so its skills work here. Hooks and its settings.json were NOT imported. Engine set: Godot 4.7, GDScript, Mobile renderer (`project.yaml`, `.claude/docs/technical-preferences.md`, `docs/engine-reference/godot/`) |
| `scratch/` | Python sim/math scripts used while tuning camera/drag — throwaway |

## 5. Levels (current)

| # | Name | Idea |
|---|---|---|
| 1 | The Gargoyle | Teaching: one sun sweep while sheltered by a statue |
| 2 | Two Alleys | Branching: chapel splits the street, switch sun early or late |
| 3 | The Narrow Gate | Timing: wagon shadow fills the gate, two adjustments |
| 4 | Village Edge | Intro to villagers: one villager, haystack hide, tutorial lines |
| 5 | Village Watch | Auto sun (player can't steer, sun loops), two villagers, hide spots |

Progress is saved by **catalog id** (never reorder `LevelCatalog.legacy_v1_order`; to add a level, add a new catalog entry with a new id). Details: `docs/SHADOW_RUN_PROTOTYPE.md` → *Level structure*.

## 6. Detailed docs (read on demand)

- `docs/SHADOW_RUN_PROTOTYPE.md` — full design + tech reference: controls, shade grid, levels, auto sun, villagers/hiding, how to build a level, visual style, **all tunables**, verification, known issues.
- `docs/DEVELOPER_CHEATSHEET.md` — template architecture rules (services, saves, scenes, UI, GameBus).
- `README.md` — player-facing overview.

---

## 7. Changelog — what has been done (newest first)

- **2026-12-08** — **Smoother camera and phone movement.** (1) Level intro pan (finish → Dracula) now lasts in proportion to the distance (`intro_pan_speed` 12 m/s, between `intro_pan_time` 1.6 s and `intro_pan_max_time` 3.2 s) with a sine ease instead of a fixed 1.5 s quad: peak camera speed L1 55 → 21 m/s, worst frame-to-frame speed jump 12.2 → 2.2 m/s (L4 42 → 19, 7.0 → 2.2); skip blend also sine. (2) `RunCamera` (`CameraRig.tscn`) has physics interpolation OFF: the script moves it every frame from Dracula's interpolated position, and Godot warned "Interpolated Camera3D triggered from outside physics process" (it fought the per-frame moves: jitter, worst on 90/120 Hz phones). (3) Drag: `nearest_with_label` (3–6 ms, up to ~20 ms on desktop, every frame with the finger over sun) is cached per target cell + region + `shade_version`; the finger point is smoothed (`finger_smoothing` 30/s) to filter touch noise; test hooks jump straight to the point. Drag frames on desktop avg 1.5–1.9 ms. Soak: same 3 known failures; MapPlayTest, ShadowSensorSelfCheck pass. Not tried on a real phone.
- **2026-12-08** — **Realistic houses and walls.** New world-space shaders (no textures) sharing `shaders/surface_common.gdshaderinc` (hash, value noise, face mapping, ground grime): `masonry` (staggered blocks, mortar, per-block tone, worn edges, grime near the ground, fades to flat when blocks get tiny) for `stone_wall`, `stone_dark`, `stone_trim`, `stone_base`, `well_stone`; `plaster` (patchy render, soft rain runs, base grime) for `plaster`, `whitewash`; `wood` (grain along each beam's longest local axis) for `timber`, `timber_dark`, `door_wood`; `roof` (overlapping slate/tile rows with a dark lip, or straw `thatch`) for `roof_slate`, `roof_tile`, `thatch`. The materials keep their files and uids, so no scene changed; stone colours lost their purple tint. Checked with close-ups of 8 building props and all 5 levels; MapPlayTest and ShadowSensorSelfCheck pass. Not measured on a phone.
- **2026-12-08** — **Realistic evening look** (replaces the yellow/orange theme). Sun: neutral warm-white `Color(1, 0.86, 0.74)` at 1.9 (L4 a little later: 0.8/0.66 at 1.7), specular on. Sky: deep blue to dusky horizon; ambient light comes from the sky (cool shade, not black); AgX tonemap, exposure 0.95; light evening fog. 37 environment and villager materials and the villager cloth shader moved from toon shading to physically based shading (Dracula keeps his toon outline/rim for readability). Ground: new `ground_dirt.gdshader` (world-space noise dirt with damp and grass patches) in `ground_ochre.tres` and `ground_edge.tres` (names kept). Road: Levels 1–3 now use the cobblestone material too; `cobblestone.gdshader` has rounded stones (normal map), per-stone tint, and fades to an even tone in the distance to stop shimmer. Backdrop hills/castle are hazy blue-grey. Visual only: shade for gameplay still comes from physics rays. MapPlayTest and ShadowSensorSelfCheck pass. Not measured: the extra shader cost on a phone (two noise layers on the dirt, normal map on the road).
- **2026-12-08** — **Smooth shadow edges.** Shadow edges on the ground were stair-stepped and dithered. Compared variants on L1, L4 and L5 (desktop GPU): a 4096 atlas stayed dithered; 25 m range cut off far shadows. Chosen: sun `directional_shadow_max_distance` 45 → 30 (sharper texels, nothing on screen cut off in L1/L4/L5), `shadow_blur` 1.0 → 1.5, project `soft_shadow_filter_quality` 2 → 3 (desktop) and `.mobile` 1 → 2. Shadow pass cost on desktop: L1 0.19 → 0.25 ms, L4 0.25 → 0.72 ms, L5 0.28 → 0.37 ms. Not measured on a phone: if phones lag, drop `.mobile` back to 1 first. Visual only.
- **2026-12-08** — **Smooth ground.** The sunlit floor showed fine diagonal stripes (shadow acne: the flat ground mesh shadowing itself in the sun's shadow map, worst at low sun). Shadows off = smooth; raising `shadow_bias` only reduced it. Fix: the ground meshes (`Ground/Floor`, `OuterL`, `OuterR` in every level) no longer cast shadows (`cast_shadow = 0`); sun bias unchanged. Checked all 5 levels at their lowest sun. Visual only: gameplay shade uses physics rays.
- **2026-12-08** — **Walk behind the start.** Every level's `ShadeGrid` began 4.5 m behind the start, but the floor (extended earlier for tall phones) and the camera (`get_level_bounds` let it look 5 m past the grid) showed shaded ground beyond it that taps refused. Grids now start 5 m further back (origin z 1.5 → 6.5, size.y +5: L1–3 55, L4 43, L5 63) and the camera's back limit is the grid's back edge (same place as before). Dracula can walk 9.5 m behind the start. Validator: L1–4 PASS with the same sun-move counts; L5 still only its known patrol failure. Grid cell rows shifted by 12.5, so cell coordinates in logs differ from older runs. Still visible: when he stands at the very back, the bottom ~20% of the screen shows floor past the edge (the camera must keep him on screen); a visible edge marker would fix that.
- **2026-12-08** — **Tap lag fix.** Measured taps through `ShadowRunFeature.handle_tap` with `FrameStats` (now also drag + tap phases): many taps cost 12–20 ms on desktop (up to 67 ms) because `ShadeGrid.find_path` (hop-aware A*) called a `Callable` and built arrays per neighbour, and an unreachable target made it search the whole region. Fixes: `find_path` inlines the neighbour moves on the packed arrays (same order, costs and heuristic: identical paths on 3,444 pairs, 13.9 → 3.6 ms per call); `ShadeGrid.shade_version` counts completed shade passes, and `move_to` refuses a target outside the cached region when that region was built from Dracula's cell on the current pass (`_known_unreachable`, never wrong on the same 3,444 pairs; not used on auto-sun levels). `move_to` per tap now 0.0–2.5 ms avg, worst 5.5 ms.
- **2026-12-08** — **Lag fix.** Measured with the new `FrameStats` (RTX 3050 desktop, 540×1170, vsync off). Cause: after every shade pass (~10/s while the sun turns, plus once when it stops) `ShadowRunFeature._refresh_region` flood-filled the grid through `ShadeGrid.region_from`, which called a `Callable` and built arrays per neighbour: **10–65 ms on desktop**, a multi-frame freeze on a phone. Fixes: `region_from` now shares the packed-array flood fill `_flood()` with `label_regions` (identical result on 3009 start cells across all levels, 44.6 → 6.2 ms per call); the region (goal glow + F3 overlay only) is now computed when the shade is final, not on every pass while the sun moves (auto-sun levels still every pass). Worst frame while turning the sun: L5 20.4 → 3.2–5.0 ms, L4 5.2 → 2.5–2.9 ms. Also: the earlier `models/Villager` → `villager` rename made Godot re-import the model with a new UID and no animation settings; restored the committed `.import` and rebuilt the local `.godot` uid/filesystem caches. `ShadowRunSoakTest` "turning: not back to Idle" now waits 60 physics frames (it only passed at 20 because the old region refresh stalled the game); soak is back to its 3 known failures. "drag: exposure while dragging over sunlight" showed up in 2 of 4 soak runs (flaky, timing).
- **2026-12-08** — Renamed `literal fire sound (mp3cut.net).mp3` → `audio/sfx/dracula_burn_fire.mp3` and `models/Villager/` → `models/villager/` (references in `Dracula.tscn`, `Villager.tscn`, `VillagerController.gd`, docs updated; UIDs kept). MapPlayTest and VillagerStealthTest pass.
- **2026-12-08** — `/asset-audit` (verdict WARNINGS) and cleanup: deleted 8 unused assets (~6.8 MB): barrel model + 3 textures, the "dracula_hotel_transylvania" model + texture (also a third-party-IP risk), `burn_sizzle.wav`, the untrimmed `literal fire sound.mp3`, `ground_dirt.tres`. MapPlayTest and VillagerStealthTest still pass. Still open from the audit: SFX to OGG; no art bible yet, so no size budgets.
- **2026-12-08** — Wrote `design/game-brief.md` (one-page brief via `/brainstorm`, minimal workflow tier: the brief replaces GDDs). Fields marked *(inferred)* / *(guessed)* are Claude's reading of this file and the prototype doc: correct them. `/design-review` has nothing else to review until GDDs exist.
- **2026-12-08** — Asset audit: new `docs/asset-manifest.json` (provenance + review state for all 22 drawn SVGs and Cinzel) and `ArtSheet.gd` check (sizes, alpha, contact sheet) — passes. Redrawn: HUD portrait (cape no longer spills out of the ring), burned emblem (visible ash pile with Dracula's cape, smoke), caught emblem (pitchfork now lit iron + wood, was invisible on the dark sheet). Deleted unused `menu_bg.svg`. Not yet seen in game: Level 3/4 tiles, Level Complete and caught emblems, app icon on a launcher.
- **2026-12-08** — Play-tested the map UI with the new `MapPlayTest` (22 checks pass). Fixed: Home set its save/haptics services after `_on_ready` ran, so a returning player saw every door chained and the mute setting was not loaded; a tapped door now scrolls clear of the bottom sheet. Pause → Restart now exercised at runtime.
- **2026-12-08** — **Full UI redesign: "Night Road map".** Home + Level Select replaced by one scrolling map: crypt doors on a road from the village to the castle (open / cleared / chained), tap a door to select it, bottom sheet shows tile + Play, sound toggle on the map. Pause, Game Over, Level Complete and Exit are now full-width bottom sheets that slide up (thumb reach). HUD exposure is a ring around Dracula's portrait (static SVGs on a `TextureProgressBar`, tinted gold → red) instead of the drawn sun + bar. `LevelSelectPanel` and `LevelCard` deleted; Android back on a panel now always closes it. All art static SVG. Rendered with `UiCapture` at 540×1170.
- **2026-12-08** — Motion: panels pop in (dim fades, panel scales 0.9→1 with overshoot, 0.22 s) on Pause / Game Over / Level Complete / Exit; every button dips to 0.94 on press; Home items and level cards fade in one after another. Tweens only animate existing nodes and run while paused; checked with a timed headless test. Level loads already fade via the loading screen.
- **2026-12-08** — Look pass: Cinzel (OFL) title font in the theme; drawn SVG emblem at the top of Pause, Level Complete, Game Over (burned or caught, picked by cause) and Exit; drawn pause icon replaces the "II" text.
- **2026-12-08** — Ran `/setup-engine godot 4.7`: `project.yaml` engine/specialists/naming/commands (smoke + test = LevelValidatorRunner, run at 540×960; build preset still unset), technical preferences filled, Godot 4.7 reference docs copied to `docs/engine-reference/godot/` (installed 4.7.2 matches), new `CLAUDE.md` pointing to this file.
- **2026-12-08** — Imported Claude-Code-Game-Studios support files (`.claude/docs|scripts|engines|genres|rules`, `project.yaml`) so the plugin's skills (ux-design, team-ui, art-bible…) find their templates. Rules are path-scoped (load only when matching files are touched).
- **2026-12-08** — UX copy pass (game-ui-ux rules, **no subheadings/taglines/decorative captions** in player UI): removed Home tagline (label only shows "Levels cleared: N"), Level Complete caption; Exit dialog is one question "Exit the game?" with Stay / Exit; Next → "Next level"; actionable sun-death tip. **Pause now has Restart** (reloads the level via `_leave`, same as Game Over Retry; not exercised at runtime yet).
- **2026-12-08** — Level floor meshes extended 30 m behind the start in all 5 levels (visual only; collision and ShadeGrid unchanged) so tall phones no longer show an empty band below Dracula.
- **2026-12-08** — UI review pass: thicker, larger exposure meter (the danger signal), 140 px pause button, locked level names readable (contrast).
- **2026-12-08** — **New gothic UI.** One shared theme (`gothic_theme.tres`: night-purple panels, gold cut-corner borders, blood-red primary button, serif `SystemFont` = Georgia / Noto Serif on Android) applied to Home, Level Select, Level Card, Pause, Game Over, Level Complete, Exit Confirm, HUD, Loading; per-scene style overrides removed. Phone UX: dialog buttons stacked full-width (Level Complete no longer overflows 1080 px), all buttons ≥120 px tall, bigger Back button and card text, no focus ring on touch. Menu art: drawn SVG backdrop (`menu_bg.svg`), a drawn tile per level on the level cards, new app icon (`icon.svg`). All static files; darkening is baked into the art.
- **2026-12-08** — Added this `CONTEXT.md`. Uncommitted local change in `project.godot` (rendering settings reordered; `directional_shadow/size.mobile=2048` and desktop `soft_shadow_filter_quality=2` removed) — verify intent before committing.
- `dd4b703` Smoothed the sun joystick (SunRig smoothing, SunJoystick/SunControl, ShadeGrid tweaks).
- `3d5a15b` README updated.
- `ad38557` Audio added (sfx: burn sizzle, death sting, whoosh, fire) + level-menu bug fixes.
- `80497e3` New level (Level 5 Village Watch / Level 4 Village Edge) + bug fixes.
- `35bc590` Level 4 with enemies (villagers) and new mechanics (hiding, auto sun).
- `a43c51a` Camera intro fix (camera shows goal, then eases to Dracula).
- `6fd6507`, `3fbd743` Movement jitter fixes.
- `f388fac` Safe area for dragging, camera movement handling.
- `979b6da` Exit confirm popup.
- `1aa131f` Android level-loading bug fix.
- `5beeabb` Level select menu + loading screen.
- `a7eed00` .tres data updates.
- `9b7c71e` Glow on Dracula. `98b2232` Dracula figure update + safe area.
- `5e2dfd8` Switchable sun controller (dial joystick / slider, saved in Pause).
- `10879f3` Level boot bug fix.
- `462c7eb` Switched from endless-runner to the shadow-puzzle gameplay.
- `b35e355` Wall changes, faster sun.
- `7b53c00`, `37776bc` Initial push (template + first game).

## 8. Current state

- Playable prototype, 5 levels, local-only (no network, ads or analytics active).
- UI: Night Road map Home, bottom-sheet dialogs, portrait exposure ring; gothic theme; all art static SVG.
- Audio: only a few SFX; no music yet.
- Power-ups: interface stub only.
- Firebase backend: scaffold only, not used by the game.

## 9. Next / TODO (future work)

From README roadmap + known issues in `docs/SHADOW_RUN_PROTOTYPE.md`:

**Content / features**
- [ ] More village and castle levels (add to `level_catalog.tres` with new ids; validate with `LevelValidatorRunner`).
- [ ] New patrol types (watchdogs, lantern patrols).
- [ ] Special abilities / power-ups (bat dash, distraction cues, sunlight shield, darkness burst, sun freeze) — implement on `PowerUp.gd`, emit `GameBus.powerup_collected`.
- [ ] Background music + more SFX (currently placeholder audio).
- [ ] Stars/score per level (progress already stores `level_stars[id]`).

- [ ] UI polish (from the team-ui review): reduced-motion setting for UiMotion; map: show a locked tile darker in the sheet, scroll-to-castle intro on first launch, more door spots when levels > 5 (today extra levels reuse the last spot); ornamental sun dial; dark strip behind the HUD top bar; UI tap sounds; richer painted key art if the SVG menu art is not enough.
- [ ] Performance on phones: draw calls are 650 in Level 5 (266 in Level 4) because props are built from many small MeshInstance3D primitives (e.g. 23 in `building_facade`). Merge each prop into one mesh (or MultiMesh repeated props) and measure on a real phone. `ShadowRunFeature` auto-sun levels still flood-fill every shade pass (~6 ms desktop).
- [x] Drag lag: (1) the "~40 ms frame once per drag" in `FrameStats` was Dracula burning to death mid-test (the sun-sweep phase leaves him in sunlight; exposure 100, camera in DEATH), not dragging. The death / Game Over transition itself costs one ~40–50 ms frame on desktop: still worth trimming. (2) `nearest_with_label` is now cached per (target cell, region, shade pass).
- [ ] Set `commands.build` in `project.yaml` to the Android export preset (`export_presets.cfg` is local only).
- [ ] Android adaptive launcher icon (foreground/background layers) in the export preset; today only `icon.svg` is set.

**Tech / known issues**
- [ ] Measure 60 FPS on a real mid-range Android phone (esp. village levels: ~420 meshes, lamp lights, fog). If slow: drop timber details, lower `rays_per_frame` / `max_updates_per_second`.
- [ ] Faint moiré on sunlit ground at very high sun (~65°).
- [ ] Vision cones are drawn unclipped by walls (detection itself is clipped).
- [ ] `ShadowRunSoakTest` fails 3 drag/dial checks on the last commit too (pre-existing): "drag: he did not end at the release point", "after a sun pause he did not reach the release point", "dial: release did not keep the target".
- [ ] No dedicated sun-guard elevation-blocking test.
- [ ] `LevelValidatorRunner` fails Level 5 'Village Watch' patrol check (chokepoints 2, 4, 5) — pre-existing on the last commit too; level is still solvable.
- [ ] Large casters can hide parts of the level from the camera (e.g. Level 3 gate).
- [ ] Burn flinch is a whole-body tilt (model has no flinch clip).
- [ ] `docs/OPTIMIZATION_GUIDE.md` referenced by `# PDF §x` comments is missing.
- [ ] Decide on the uncommitted `project.godot` shadow-quality change.
- [ ] Clean up repo: committed APK, `test_unified.log`, `scratch/__pycache__`, duplicate fire mp3 in `audio/sfx/`.
- [ ] Optional: camera pan (left out on purpose — conflicts with drag-to-move).

---

## 10. How to update this file (for the next agent)

1. After a task, add a dated line at the top of **Changelog**.
2. Tick or add items in **Next / TODO**.
3. If you add a level, script, or folder, update **Where things live** / **Levels**.
4. Keep it short — put deep detail in `docs/SHADOW_RUN_PROTOTYPE.md`, link from here.
