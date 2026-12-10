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
- `docs/DESIGN_REVIEW.md` — mechanics and level critique, ranked problems and fixes.
- `docs/STORY_AND_DIRECTION.md` — proposed story, acts, what to add / remove.
- `docs/CLAUDE_FIX_PLAN.md` — **ordered tasks for agents** built from the two docs above.

---

## 6b. IN PROGRESS (read first if you are picking this up)

Updated 2026-12-09 (evening). Working through `docs/CLAUDE_FIX_PLAN.md`. Phases A, B, C, D2 and the D1 blockouts so far are **committed** (`4055984`, branch ui-gothic-redesign, not pushed).

**D1 rebuilt as real village streets (2026-12-09).** All 10 levels are now street layouts whose streets turn (L-bends, S-lanes, squares, alleys, dead-ends), portrait kept. User decisions: stay portrait; side streets may run as far right as a level needs (the camera follows sideways); maps first, then build; levels 1, 2, 3, 6, 8 redone too (built without a separate approval stop); camera "situational"; hands-on tutorial in Level 1; commit locally, never push.

**Pipeline (single source of truth):**
- `tools/level_maps.py`: every level as data (street rects, specials, props, hides, villagers, bat, start, crypt, intended route, sun, par, hint, story). `frontage()` lines every street edge with houses (merged cottages / facades / Blender garden walls / fences), `blocks()` covers the built area with a few solid boxes. `python tools/level_maps.py` writes `design/level-maps/level_maps.html` (hand-drawn top-down maps = exactly what is built) and prints route lengths (41.5 → 71.5 m, growing level by level).
- `python tools/make_level.py [nums]` writes `levels/LevelNN.tscn` (node per level: 1 Level01, 2 Level02, 3 Level03, 4 Level06, 5 Level07, 6 Level04, 7 Level08, 8 Level05, 9 Level09, 10 Level10). Never hand-edit the scenes: change level_maps.py and regenerate. Then `--import`.
- Streets are widened in code (`_widen`: old town +4 m, village +2 m; squares >= 12 m untouched) and the frame is the streets + 5 m of houses (open at the bottom).
- Phones: block interiors are solid boxes on the obstacle layer (no shade rays) + ONE MultiMesh for all back yards; houses come from `props/merged/` (written by `tools/merge_props.gd`: each prop's 3-34 mesh parts merged into one mesh, ~2-8 surfaces). Re-run merge_props after editing a prop.
- Blender (5.3, MCP): `game/assets/models/village/garden_wall.obj` (dry-stone wall 2.4 x 1 x 0.45 m, 144 faces) → `props/village/garden_wall.tscn` (caster, stone_wall material). The Blender scene keeps a `DR_GardenWall` collection.
- Validate: `LevelValidatorRunner.tscn -- --level=res://…/LevelNN.tscn` (~1–3 min per level; run several in parallel). Rules: solvable, not trivial (one turn at the start must not solve it), adjustments >= min_sun_adjustments, windows >= 8°, bat reachable both ways, every villager chokepoint has a hide spot.
- When a level is trivial, too easy or its bat fails: `tools/start_search.gd` (one solve, then many tries): `-- res://…/LevelNN.tscn [--box=x0,z0,x1,z1] [--range=az0,az1,el0,el1]` lists start spots + start sun angles that need >= 1 turn and are not trivial; `--bats=x,z;x,z` checks lost-bat spots. A bat must be in shade at the level's START sun angle (the validator solves bat→goal from there). Patrols along the route need a gap: a villager who walks the whole lane the route uses always sees part of it (gap 0); give him a beat that turns his back (e.g. into a side alley).

**Camera (path camera, 2026-12-09):** every level has `ShadowLevel.camera_rail` (written by `make_level.py`: the route with rounded corners, a point every 0.5 m). Intro: frames the crypt at the play angle, glides back along the path (smoothed line, smooth start / cruise / stop, speed capped at ~0.7 screens/s), rising above every roof (>= 15 m, tallest roof + 2 m), and lands at rest on the play view; a tap plays the rest 5x faster (no cut). Follow: critically damped spring (`follow_frequency`), view leads along the path (`rail_lead_screen`), tilts up to 18° where houses south of Dracula would hide him and rises over roofs (two 1 m maps built once from `ShadowLevel.building_boxes()`); the spring target keeps him in the safe box. Check: `game/scenes/test/CameraCheck.tscn` (headless, `--fixed-fps 60`): per level intro + scripted walk, prints speed, acceleration, frames inside buildings, hidden view, hand-over jolt.

**Tutorial:** `TutorialCoach.gd` (every level): an arrow at Dracula's feet shows where shadows fall while the sun is turned. Level 1 first play (`hands_on_tutorial`): a ghost finger makes the player turn the sun, waits for a real turn, then makes them drag Dracula 3 m.

**Feel:** hop landing squash + light haptic, victory hop at the crypt, sun-turn counter pops.
- **Godot binary:** `C:/Users/CT_USER/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe` (not on PATH). Run `--import` after adding SVGs/scenes. The user's Godot editor is open on the project: hand-edited scenes must be reloaded there before saving.

## 7. Changelog — what has been done (newest first)

- **2026-12-10** — **Intro is a crane shot that never shows past the map.** User (screen recording of L10): "the camera goes to above which show behind the map also make it appropriate and good". Skills: `gamedev:router` → `gamedev:camera-systems` ("clamp the view, not the centre"). `RunCameraController.gd`: the whole-map fit (which climbed until all four level corners fit, leaving empty ground around a small map) is replaced by a crane: frames the crypt → cranes up to the highest view whose ground footprint stays inside the level (2 m inset; binary search on the play view's four corner rays, `_view_on_ground`) at 62° → holds 0.4 s over the north end → tracks back over the map (0.4 view lengths/s) → cranes down onto Dracula; quintic easing on every move. 6.4-8.2 s per level plus the 0.4 s crypt hold; a tap plays it 5x faster. `CameraCheck.gd` now reports intro frames whose view reaches more than 1 m past the level edge: 0 on all 10 levels (max 0.8 m on L5); hand-over jolt 0.01-0.06 m/s; walk numbers unchanged. Checked by eye on recorded frames of L10 (movie writer). Not checked on a phone.

- **2026-12-10** — **Cloak over the arms, no purple flips; new level intro; camera sees Dracula past houses.** User: "fix the purple showing when cloak edge flips", "his hand joint passes the cloak when he is running", "make the camera like frame on the target building then it goes up to show the map and little backward and set to dracula", "when dracula move below the building the camera is too above so i cant see the dracula".
  - `dracula_cloth.glb`: arm collision baked into the cape bones of Walk, Run and Idle (per frame, every arm vertex outside the cloak pushes the nearby cape bone tails out; repeated, then smoothed over time with seamless loops). Arm vertices outside the cloak: Walk 5370 → 0, Run 662 → 0, Idle 6979 → 0 (summed over frames). Inside of the cloak: a black facing (Cloak material) along the side edges and hem, 5 cm at the waist widening to 25 cm at the hem, so a flipped edge shows black; the purple still shows through the front opening.
  - `RunCameraController.gd`: intro is now crypt → rises up and back to a fitted view of the whole map (binary search for the lowest height where the level's four corners fit the play view, pitch 68°) → holds 0.6 s → comes down onto Dracula (quintic easing: no take-off or landing jolt, hand-over 0.03-0.05 m/s; 6 s plus the 0.4 s hold, a tap plays it 5x faster). The old glide back along the street path, `_trapezoid`, `_rail_smooth` and their exports are gone.
  - Visibility near houses: at level load, for every spot he can stand on, the smallest extra pitch (up to `tilt_max` 30°), then only if needed the smallest rise (up to `lift_max` 6 m), whose view of his chest misses every house; widened 3 m so the camera tilts before he gets there. Spots no camera can see (under an arch, hard behind a tall house) keep the normal view and the house fades instead. Occlusion fade rebuilt: its physics ray hit the level's invisible `Blocks` body and faded an unrelated mesh; it now fades every prop (`ShadowLevel.building_meshes()`, fed through `set_occluders`) whose box crosses the camera → chest line.
  - Check (`CameraCheck.tscn`, all 10 levels, PASS): walk frames with a house in the way 1239 → 559 in total (L1, L2, L6, L7 now 0; L4 328 → 171, L9 250 → 95, L10 387 → 228), and of those only 0-12 per level are not yet faded (the fade-in); the check now also reports "hidden and not faded". Not checked on a phone or in hand play.

- **2026-12-10** — **Dracula anatomical gloved hands with finger bones.** User: "make his hand like human anatomy hands with black gloves", "make the fingers and thumb accurate", "make rigging also good". `dracula_cloth.glb`: the block gloves are replaced by modeled hands (rounded palm with knuckle arc and thumb pads, four three-joint fingers of real relative lengths, an opposable thumb on the palm side; about 880 faces per hand, still the `Gloves` surface). Rig: 30 new finger bones (`Index/Middle/Ring/Pinky/Thumb1-3_L/R`, children of `Hand_L/R`; local +X rotation curls a digit into the palm), so the skeleton is now 68 bones. Weights: palm 100% `Hand_*`, each finger blended between neighbouring joints. Clips: fingers keyed per clip (Idle relaxed, Walk light curl, Run loose fist with the thumb over the fingers, small loop-safe sway). Glove colour black leather (`dracula_gloves.tres` 0.06, roughness 0.42). No game code uses Dracula bone indices. Cloak (user: "make the cloak little more wider from bottom like the ref image"): cloak and lining flare toward the hem (hem 0.86 m → 1.09 m across, +10% depth behind; only vertices on the `Cape_*` bones move, scaled by height from the chest down, so the front satin pieces and shoulders are unchanged); the cape bones and the baked cloth motion are unchanged. Check: headless load (68 bones, 13 surfaces, Idle 3 s / Walk 0.917 s / Run 0.667 s, loop). Not checked in play.

- **2026-12-10** — **Dracula outfit: classic all-black suit, purple-lined cloak.** User: "make the detailing on his front side cloths", then (red front rejected, a reference picture of a classic black vampire outfit) "make like this ref clothing and the collar and cloak". `dracula_cloth.glb`: V waistcoat from throat to waist (replaces the small oval; its 4 buttons moved onto it), satin lapels and front trim, a three-pleat satin sash at the waist (Cloak material); collar inside now black and shaped into two wing points. Game colours (`game/assets/materials/dracula/*.tres`, sRGB): coat 0.16, trousers 0.13, waistcoat 0.10, cloak 0.11 satin (roughness 0.38), lining deep purple (0.42, 0.07, 0.38), buttons dark gunmetal (Silver material, metallic 0.6). All pieces follow the coat surface and take the nearest coat vertex's weights. No new surfaces, so `DraculaVisual.tscn` is unchanged. Lining showing through the cloak while running: `dracula_cloak.tres` and `dracula_lining.tres` no longer set `cull_mode = 2` (back faces culled; outer faces point out, lining faces point in, so lining that crosses the outer sheet in a fold is hidden; a sliver can still show where the side edge folds over near the hem). Not checked: readability in the darkest levels. Export note: when another .blend is open, export with `NLA_TRACKS` (ACTIONS mode also writes every other action in the file), and keep the NLA strips on the action range (imported strips end one frame late, which lengthens the clips). Check: headless load (38 bones, 13 surfaces, Idle 3 s / Walk 0.917 s / Run 0.667 s, loop). Not checked in play.

- **2026-12-09** — **Dracula face, hair and smoother clips.** User: "make the dracula more good and animation smooth and also make dracula teeth"; "remove this" (chest cravat + ruby pin). `dracula_cloth.glb` re-exported: fangs + four incisors with a dark mouth gap (new `Teeth` surface, game material `game/assets/materials/dracula/dracula_teeth.tres` with the rim next_pass); chest cravat and ruby removed (wrist cuffs keep the Cravat material); coat tails behind the legs removed (the coat now ends at the hips); hair cap re-shaped to a clean M hairline with the widow's peak and floated over the scalp (the old ragged temple patches were the cap cutting through the skin). Surface order is now Skin, Coat, Trousers, Waistcoat, Cravat, Cloak, Lining, Hair, Eyes, Silver, Gloves, Boots, Teeth; `DraculaVisual.tscn` overrides remapped to match (`dracula_ruby.tres` kept, unused). Clips re-baked at 48 keys/s (same lengths: Idle 3 s, Walk 0.917 s, Run 0.667 s): planned smooth hip bob (no heel-strike drop), swing feet on matched-speed curves (no toe-off pop, soft landings), arms lag the legs slightly, cloak sim smoothed over time; feet still planted at 1.44 / 4.24 m/s. Check: headless load (38 bones, 13 surfaces all overridden, clips loop). Not checked in play or on a phone.

- **2026-12-09** — **Dracula cloak rig, cloth motion and new body clips.** User: make the cloak cloth-like, collar and cloak one piece, shoulders not showing, better animations; keep the old model. New `player/Dracula/dracula_cloth.glb` (old `dracula.glb` kept, unused); `DraculaVisual.tscn` now instances it (stale `bones/N` pose overrides removed, so Godot rebuilds them). Rig: 5 cloak chains × 4 bones (`Cape_R/MR/C/ML/L1-4`, 38 bones total, bone order changed), smooth weights (max 4 influences); collar joined to the cloak over the shoulders (outer + lining), cloak widened/raised over the shoulder balls and partly weighted to `UpperArm_*`. Clips rebuilt in Blender with IK: Walk 22 f @ 1.44 m/s and Run 16 f @ 4.24 m/s (planted feet, no slide, same speeds as `DraculaVisual.gd`), Idle 72 f (breathing, weight shift); cloak motion is a baked bone cloth sim (gravity, air drag from run speed, body/leg collision, seamless loops). Same 13 surfaces in the same order, so the material overrides still apply. Check: headless load of `DraculaVisual.tscn` (38 bones, 0 missing materials, all 3 clips loop). Not checked on a phone or in play.

- **2026-12-10** — **No purple outline; quicker intro.** User: "this purple tint is not looking good" and the start camera should reach Dracula a little faster. The pale-violet outline pass (`dracula_outline.tres` / `.gdshader`, next_pass of `dracula_rim.tres`) is deleted; the warm rim and the burn glow stay. Intro: hold 0.6 → 0.4 s, 0.7 → 1.0 screens/s, cap 7.5 → 5 s (L1 6.0 → 4.2 s, L10 7.1 → 4.9 s; CameraCheck PASS, 0 frames inside buildings).

- **2026-12-10** — **Removed the sun-turn arrow.** User: "why this arrow, as a user I can't understand why it shows". TutorialCoach laid an arrow at Dracula's feet along the shadow direction while the sun was turned, on every level; the shadows themselves already show it. Arrow code, `shadow_arrow.svg` and its manifest entry removed; the Level 1 finger steps are unchanged.

- **2026-12-09** — **Move stick and map fix.** User: "make joystick instead of tap on target or ground ring; the joystick is not visible, only on drag it shows"; "I can't drag to level 1". Now: `MoveStick` (game/scenes/ui/mfw/MoveStick.tscn, static art in ui/move/) appears where a move drag starts and hides on release; its push (radial deadzone 0.18) aims 1–2.6 m ahead of Dracula and feeds the existing drag pipeline (same shade rules, edge waiting, hops after a hold); push < 0.55 walks, above runs; centred or released, he eases to a stop (`DraculaController.stop_soon`). Ground taps no longer move him and no ring shows; a tap on a hiding spot still hides him. `ShadowRunFeature.use_move_stick` (default on) brings back drag-to-point / tap-to-move. Home map: the road art is pinned at 2700 px and the map grows by the bottom sheet's height, so level 1 scrolls clear of the sheet; mouse drag scrolls the map on desktops without a touchscreen. Check: `game/scenes/test/MoveStickCheck.tscn` (PASS). Not run: the full soak test (its tap and drag checks still assume drag-to-point).

- **2026-12-09** — **Slow-drag wobble and off-centre camera.** User video: a slow drag at a shadow edge turned Dracula back and forth on the spot, and he sat at the screen's left edge. Causes: `CameraRig.tscn` still had `lateral_follow = 0.35` (the camera followed only 35% of his sideways moves, a leftover from straight levels), which put him in the finger-at-screen-edge assist zone; and while the finger was over sun the edge cell he waits on flipped between neighbours (plus the edge assist re-walked the same cell). Fix: camera follows him fully (`lateral_follow` 1, `follow_frequency` 9 → 12 for a quicker catch-up); `_drag_update` ignores one-cell changes of the destination while the finger is over sun or while he stands right beside it, and never re-walks the same cell when snapped. Soak test: new "slow creep over sunlight" check (heading reversals / turns in place).

- **2026-12-09** — **Safe spawn.** User: "in some level Dracula spawns in sunlight". The old check only moved him when the marker's cell itself was lit, so a start on a shadow's edge burned his feet (samples 0.12 m apart). Now he starts in deep shade (`ShadeGrid.is_deep_shade`: the cell and its neighbours shaded or wall; `nearest_deep_shade` rings out 10 cells), and `LevelSolver` plans from that same cell. Starts moved so the puzzles still hold: L3 The Wagon Gate starts in a new cart's shadow on the Wagon Road (6.6, -1.4), sun -12.5/35, par 2 (its old start only passed because it sat on a shadow edge; any safe spot there was solvable with one low-sun turn); L5 Market Square (4.4, -0.6) sun -15/35. L10 (auto sun) passes unchanged; its check uses `solve_schedule` and takes ~14 min (start_search uses `solve()`, so it does not apply to auto-sun levels). L9: the start-area tree moved to (-2, 5) (it hid Dracula under the sun dial). `tools/start_search.gd` only offers deep-shade starts and sorts by distance to the current start.

- **2026-12-09** — **Path camera.** User: the intro "not looking good", "give it path so it won't overlap or disrupt". Found: the intro curve had repeated points (Curve3D "Zero length interval" glitches), flew up to 17 m/s, opened low at roof height; the follow camera switched gains and fought its own safe-box clamp (accel 180–430 m/s²) and went inside tall buildings in L1, L3, L4, L10. Now: `camera_rail` per level, intro along it above the roofs (accel 15–47 m/s², 0 frames inside buildings), spring follow with path lead, tilt and roof rise (0 frames inside buildings, accel 44–221 m/s²). New `CameraCheck` harness; situational street_rects / camera_route removed.

- **2026-12-09** — **D1 rebuilt: ten real village / old-town levels, situational camera, hands-on tutorial, phone merge.** All 10 levels regenerated from `tools/level_maps.py` (streets that turn: bends, squares, alleys, dead-ends; houses line every street edge; maps page `design/level-maps/level_maps.html`). `tools/make_level.py` builds solid house blocks + one MultiMesh of yards; `tools/merge_props.gd` merged 16 props (cottage 34 parts → 6 surfaces); Blender garden wall for gaps in town rows. Camera: intro flies from a low view of the crypt back along the route to Dracula; in play it rises over squares and leads along side streets; shake is a decaying sine. `TutorialCoach`: shadow-direction arrow while turning the sun (all levels); Level 1 first play: ghost finger, waits for a real sun turn, then a 3 m drag. Feel: hop landing squash + light haptic, victory hop at the crypt, sun-turn counter pop. Validator: hands-on tutorial level may be one-turn trivial; new `tools/start_search.gd` finds non-trivial start spots / angles. Stealth test no longer depends on fixed node names or positions (generated levels). Villagers are named by colour. `tools/level_specs.py` removed.

- **2026-12-09** — **Fix plan Phase B: villagers and Level 5.** (B1) `HideSpot.shields_sun`; hide limits L4 5 s, L5 12 s; tapping your own spot steps out 0.6 s and re-hides. (B2) Villager chase sprint 6 m/s for 2 s. (B3) Level 5 barrels restored beside the crypt (3.8, −49.5): **validator now passes all 5 levels** (L5 route hides once in the barrels; 6/6 patrol chokepoints). (B4) **Villagers cast walkable shade**: physics layer 6 `moving_caster`, `ShadowBody` capsule in `Villager.tscn`, `ShadeGrid` re-casts each villager's shadow strip up to 10×/s (no `shade_updated` for these passes), sensor counts it; switch: `ShadeGrid.moving_shade`. (B5) Hold the Sun: tap the chained dial on auto-sun levels to freeze the schedule 4 s, 1 charge. Tests: compile 91/91, self-check, progress, stealth (+ villager shade, hold, sprint), validator 5/5 PASS, soak only its 3 known failures. FrameStats (desktop, max physics ms off → on): L4 idle 0.27 → 0.42, L5 idle 0.45 → 1.07, L5 drag 0.47 → 6.6 (drag cache relabels after villager passes). Not on a phone.

- **2026-12-09** — **Fix plan A2–A5: the sun becomes a scored puzzle.** (A2) Sun turns are counted (drag moving the target > 4°) and shown in the top bar as turns/par. (A3) `ShadowLevel.par_sun_turns` = solver minimum (L1 1, L2 2, L3 2, L4 1; L5 none), validator enforces it; score 1–3 moons (`LevelProgress.stars_for`) saved in `level_stars`, shown on Level Complete and the map sheet; new SVGs `ui/score/icon_sun_turn`, `moon_lit`, `moon_dim`. (A4) Hints are one flavour line with no solution; L4/L5 tutorials 2 lines; shown once per level (`seen_intro_<id>`). (A5) Burn 1.2 → 1.8 s; Retry / Restart skip the intro; Game Over "Back to last sun turn" checkpoint (position, sun, clock, turns + 1, villager patrol times). Tests: compile 91/91, self-check, progress (new score cases), stealth, ArtSheet pass; validator L1–4 PASS (L5 known patrol fail); soak: see fix plan log. Not seen on a phone or in captures yet (Level Complete panel is taller now).

- **2026-12-09** — **Fix plan A1: no goal glow.** The crypt door no longer glows when Dracula's shade connects to it (it gave the solution away). New `ShadowRunFeature.show_goal_connection` (default off) brings it back; the region is still computed for pathing and the F3 overlay. Prototype doc updated.

- **2026-12-09** — **Fix plan for agents** in `docs/CLAUDE_FIX_PLAN.md`: the design review and story doc turned into ordered, one-per-session tasks with files, steps and done-checks (Phase A puzzle: no goal glow, sun-turn count, par + moons, no solution hints, cheaper failure; B villagers / Level 5; C story text and art, needs user answers first; D new levels). No code changed.

- **2026-12-09** — **Story and direction proposal** in `docs/STORY_AND_DIRECTION.md` (no code changed). Premise *The Sun That Will Not Set*: the Order of the Dawn's Heliostat holds the sun in an endless evening; Dracula stole its Gnomon Key (= the HUD sun dial) and turns the sun to creep crypt to crypt toward the abbey and bring the night back. Four acts along the Night Road (old town, village, bell towers = auto-sun, Heliostat finale with a night ending). Improve / add / remove lists (rename levels by place, moons instead of stars, lost-bats collectible → Bat Dash, villager shadows, remove solution hints and auto-sun as finale). Open questions on tone, title, scope.

- **2026-12-09** — **Design review** written to `docs/DESIGN_REVIEW.md` (no code changed). Top findings: the sun is free and unscored and the goal glow acts as a solution oracle, so levels get solved by scrubbing the dial rather than by thinking; all 5 levels are the same 12 m corridor; stars are hard-coded to 3; Level 5 takes away sun control, its barrel hide spot is hidden at y 98 and it fails its patrol check; villagers are too slow and hiding is unlimited and also sun-proof. Next 3: sun-turn par + real stars + no glow; villagers cast shade + hide limits; re-sequence and fix levels (hop / elevation levels, non-corridor layouts).

- **2026-12-09** — **New Dracula Idle / Walk / Run clips.** Rebuilt in Blender 5.3 by `tools/dracula/dracula_anim.py` (the original builder was never committed): feet by two-bone IK on paths that move back at the clip speed (Walk 1.44, Run 4.24 m/s, unchanged), so planted feet don't slide; Run has a flight phase, forefoot landing, heel kick, crouched hips and a 15° lean; Walk heel-strikes and rolls to the toe; shoulders counter-rotate, head stays level, arms swing with bent elbows and lagging hands; the cape trails with a wave down each chain instead of a stiff plank; Idle breathes, shifts weight and glances. Lengths: Idle 3 s, Walk 0.917 s, Run 0.667 s, all looping. `tools/dracula/splice_anims.py` put only the animations into `dracula.glb` (mesh, skin, nodes byte-identical; rest-only channels dropped); unused `Run_Left` / `Run_Right` are gone from the glb. Checked: re-import clean, clips load and loop in `DraculaVisual`, VillagerStealthTest passes, soak has its 3 known failures (drag/dial). Not looked at on a phone or in the game camera; hop / flinch / death are still whole-body tweens in `DraculaController`.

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

- Playable prototype, 10 levels (Acts I–II, real village / old-town street layouts generated from `tools/level_maps.py`), local-only (no network, ads or analytics active).
- UI: Night Road map Home, bottom-sheet dialogs, portrait exposure ring; gothic theme; all art static SVG.
- Audio: only a few SFX; no music yet.
- Power-ups: interface stub only.
- Firebase backend: scaffold only, not used by the game.

## 9. Next / TODO (future work)

**Start here:** `docs/CLAUDE_FIX_PLAN.md` is the ordered task list (from `docs/DESIGN_REVIEW.md` and `docs/STORY_AND_DIRECTION.md`). Do the first open task; tick it there.

From README roadmap + known issues in `docs/SHADOW_RUN_PROTOTYPE.md`:

**Content / features**
- [ ] Castle levels (Acts III–IV). Village levels: add a level in `tools/level_maps.py`, `python tools/make_level.py N`, add to `level_catalog.tres` with a new id, validate with `LevelValidatorRunner`.
- [ ] New patrol types (watchdogs, lantern patrols).
- [ ] Special abilities / power-ups (bat dash, distraction cues, sunlight shield, darkness burst, sun freeze) — implement on `PowerUp.gd`, emit `GameBus.powerup_collected`.
- [ ] Background music + more SFX (currently placeholder audio).
- [ ] Stars/score per level (progress already stores `level_stars[id]`).

- [ ] UI polish (from the team-ui review): reduced-motion setting for UiMotion; map: show a locked tile darker in the sheet, scroll-to-castle intro on first launch, more door spots when levels > 5 (today extra levels reuse the last spot); ornamental sun dial; dark strip behind the HUD top bar; UI tap sounds; richer painted key art if the SVG menu art is not enough.
- [ ] Performance on phones: props are now merged (`props/merged/`, one mesh per prop, 2–8 surfaces) and block interiors are a few boxes + one MultiMesh; the levels are wider (grids up to ~40 × 80 m). Measure draw calls / frame time with FrameStats and on a real phone; if slow, lower ShadeGrid `rays_per_frame` / `max_updates_per_second` or the yard count.
- [x] Drag lag: (1) the "~40 ms frame once per drag" in `FrameStats` was Dracula burning to death mid-test (the sun-sweep phase leaves him in sunlight; exposure 100, camera in DEATH), not dragging. The death / Game Over transition itself costs one ~40–50 ms frame on desktop: still worth trimming. (2) `nearest_with_label` is now cached per (target cell, region, shade pass).
- [ ] Set `commands.build` in `project.yaml` to the Android export preset (`export_presets.cfg` is local only).
- [ ] Android adaptive launcher icon (foreground/background layers) in the export preset; today only `icon.svg` is set.

**Tech / known issues**
- [ ] Measure 60 FPS on a real mid-range Android phone (esp. village levels: ~420 meshes, lamp lights, fog). If slow: drop timber details, lower `rays_per_frame` / `max_updates_per_second`.
- [ ] Faint moiré on sunlit ground at very high sun (~65°).
- [ ] Vision cones are drawn unclipped by walls (detection itself is clipped).
- [ ] `ShadowRunSoakTest` fails 3 drag/dial checks on the last commit too (pre-existing): "drag: he did not end at the release point", "after a sun pause he did not reach the release point", "dial: release did not keep the target".
- [ ] No dedicated sun-guard elevation-blocking test.
- [x] ~~`LevelValidatorRunner` fails Level 5 patrol check~~ — fixed 2026-12-09 (B3, barrels restored).
- [ ] **Before release:** set `Home.unlock_all_levels` back to false (turned on 2026-12-09 at the user's request for playtesting; every door is open).
- [ ] Villager shade (B4) costs a ~6 ms physics spike on desktop while dragging on Level 5 (drag cache relabels the grid after villager shade flips). Measure on a phone; if it hurts, lower `max_updates_per_second` for movers or make `nearest_with_label` relabel lazily. Switch: `ShadeGrid.moving_shade`.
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
