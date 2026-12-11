# Performance Report -- full game, 2026-12-11 (Phase 1 assessment)

Author: performance-analyst. No game code, scene, config or project.yaml was edited. FrameStats consts ONLY_LEVELS / DEATHS were never changed (still empty / false).

## Read this first
- NOTHING here was measured on a phone. Every phone number is quoted "from CONTEXT.md, 2026-12-10, not re-measured".
- All measured numbers are from this Windows PC (strong desktop GPU, 540x1170 window, vsync off, uncapped), build = working tree on branch ui-gothic-redesign including the uncommitted FeedbackFX / HUD alert vignette / haptics work.
- Measurements were CONTENDED: two Godot editors were open, a game from another project (Angry-Pixel-Blast, PID 4944) was running, and someone else's `_errscan.tscn` run in this repo overlapped my FrameStats run from about 40 s in (catalog levels 5 onward). Treat single spikes as indicative, not exact. I did not start or stop any of those processes.
- No performance budget is committed (project.yaml has none). Every budget comparison below is "against a PROPOSED budget, not committed".

## Proposed budgets (PROPOSAL, not committed; owner of the decision: technical-director)
Target device class: mid-range Android phone, portrait, 3D scale 0.6.

| Metric | Option A: 30 fps | Option B: 60 fps |
|---|---|---|
| Frame time | 33.3 ms | 16.7 ms |
| GPU per frame | <= 14 ms | <= 7 ms |
| CPU (main + physics) per frame | <= 14 ms | <= 7 ms |
| Worst physics step (sun turn) | <= 8 ms | <= 4 ms |
| Draw calls in frame | <= 300 | <= 200 |
| Memory ceiling (static + video) | <= 350 MB | <= 350 MB |
| Single-frame hitch | none > 50 ms | none > 25 ms |

Recommendation: Option A (30 fps) as the committed floor, 60 fps as a stretch on flagship phones. Why: CONTEXT.md says the Snapdragon 8s Gen 3 already spends ~12 ms GPU per frame, which is about twice what a mid-range part would give at 60 fps. Memory ceiling is a guess for a 4 GB device; it is not derived from any measurement on a device.

## Measured on this PC (FrameStats, 3 s per phase, catalog order)
Catalog order -> scene: L1-L5 = Intro01-05, L6=Level01, L7=Level02, L8=Level03, L9=Level06, L10=Level07, L11=Level04, L12=Level08, L13=Level05, L14=Level09, L15=Level10. All 15 levels were run, 3 phases each (idle / sun sweep / drag).

| Cat. | Scene | Idle avg ms | Sweep avg / max ms | Drag avg / max ms | Draws idle / sweep / drag | GPU ms idle / sweep | CPU render ms idle / sweep | Phys max step seen |
|---|---|---|---|---|---|---|---|---|
| L1 | Intro01 | 0.87 | 1.45 / 4.4 | 1.14 / 13.4 | 106 / 134 / 142 | 0.70 / 1.32 | 0.24 / 0.35 | 10.96 (drag) |
| L2 | Intro02 | 0.79 | 1.33 / 9.7 | 1.03 / 17.0 | 113 / 143 / 152 | 0.62 / 1.17 | 0.23 / 0.35 | 1.21 |
| L3 | Intro03 | 0.81 | 1.47 / 9.2 | 1.17 / 18.9 | 115 / 140 / 150 | 0.66 / 1.11 | 0.23 / 0.38 | 8.27 (sweep) |
| L4 | Intro04 | 0.80 | 1.37 / 3.7 | 1.15 / 4.0 | 118 / 144 / 159 | 0.65 / 1.22 | 0.23 / 0.33 | 0.76 |
| L5 | Intro05 | 0.87 | 1.46 / 4.0 | 1.19 / 3.4 | 127 / 190 / 192 | 0.63 / 1.28 | 0.29 / 0.43 | 2.13 |
| L6 | Level01 | 0.84 | 1.50 / 4.1 | 1.31 / 3.6 | 136 / 242 / 249 | 0.64 / 1.31 | 0.27 / 0.47 | 1.78 |
| L7 | Level02 | 0.80 | 1.43 / 3.5 | 1.41 / 4.2 | 125 / 205 / 211 | 0.59 / 1.20 | 0.27 / 0.45 | 1.78 |
| L8 | Level03 | 0.84 | 1.50 / 4.0 | 1.31 / 4.0 | 127 / 206 / 207 | 0.62 / 1.26 | 0.26 / 0.47 | 1.85 |
| L9 | Level06 | 0.88 | 1.54 / 3.8 | 1.27 / 4.4 | 130 / 260 / 250 | 0.69 / 1.33 | 0.26 / 0.49 | 0.90 |
| L10 | Level07 | 0.98 | 1.65 / 6.9 | 1.61 / 4.0 | 130 / 271 / 269 | 0.61 / 1.22 | 0.33 / 0.61 | 2.25 |
| L11 | Level04 | 0.93 | 1.82 / 6.0 | 1.76 / 5.0 | 137 / 296 / 317 | 0.74 / 1.43 | 0.31 / 0.69 | 1.62 |
| L12 | Level08 | 0.99 | 1.88 / 5.0 | 1.99 / 5.3 | 138 / 354 / 338 | 0.77 / 1.53 | 0.35 / 0.73 | 1.75 |
| L13 | Level05 | 1.04 | 1.97 / 21.3 | 1.95 / 19.6 | 140 / 260 / 294 | 0.73 / 1.46 | 0.38 / 0.74 | 14.82 (sweep) |
| L14 | Level09 | 1.04 | 1.90 / 4.3 | 1.83 / 5.7 | 143 / 338 / 334 | 0.78 / 1.45 | 0.37 / 0.74 | 2.36 |
| L15 | Level10 | 1.24 | 2.12 / 7.9 | 1.96 / 8.0 | 159 / 458 / 423 | 0.73 / 1.49 | 0.45 / 0.84 | 3.07 |

Frames over 8 ms (all with +0 pipeline compiles, so none are shader compiles): L1 drag 2, L2 sweep 1 + drag 2, L3 sweep 1 + drag 2, L9 idle 1, L10 idle 1, L12 idle 1 (17 ms), L13 sweep 3 (21/12/17 ms) + drag 3 (8/20/17 ms), L15 idle 1 (16 ms). A one-off idle spike of 6-17 ms at L1, L8, L9, L11, L12, L15 is likely PC contention (other apps) and is not counted as a finding.

Reading against the PROPOSED budget (not committed): every desktop number is far below either option, because the desktop GPU is not representative. The useful signals are the RATIOS and the CPU-side items, not the absolute ms:
1. Draw calls: idle 106-159, sweep 134-458. Sun movement multiplies draw calls by 1.3x (intros) to 2.9x (Level10). Level10 sweep 458 is over the PROPOSED 300 (A) and 200 (B). Level04/08/09 sweep (296-354) are at or over A. Phone CONTEXT.md figure (233 idle / 439 turning, Level 10) is consistent in shape with the desktop 159 / 458; from CONTEXT.md, not re-measured.
2. Physics: sun-turn / drag physics steps of 8.3 ms (Intro03 sweep), 11.0 ms (Intro01 drag), 14.8 ms (Level05 sweep) were seen. These are CPU-bound and device-independent in shape, so a phone would be worse. Against the PROPOSED worst step (8 ms at 30 fps, 4 ms at 60 fps) these are OVER. Caveat: the `phys=` column is only the last physics step sampled at the end of the phase, and the contended PC may inflate it; the 14.8 ms Level05 value agrees with CONTEXT.md's 6-17 ms phone spikes and with the 21 ms frame in the same phase.
3. Beginner levels L1-L3 show 13-19 ms frames during drag in the first second of the phase (frame index 1, 130-155, 397-404): this is the drag start / first sun turn, not compile (compiles = 0).

## Per-class biggest cost
- Beginner street (Intro01-05, 38-82 mesh instances, 90-216 surfaces): lowest cost overall. The one real cost is the physics spike when the sun first moves (ShadeGrid re-label, 8-11 ms). Draw calls are low (<= 192).
- Village (Level01-Level09, 117-284 mesh instances, 324-626 surfaces): sweep draw calls 205-354; the draw-call jump when the sun moves is the main rendering cost. Level05 has the worst CPU spike (14.8 ms physics, 21 ms frame): consistent with the villager moving-shade work noted in CONTEXT.md (ShadeGrid.moving_shade, B4).
- Finale (Level10, 353 mesh instances, 715 surfaces, 12 lights): highest everything: 458 draws on sweep, CPU render 0.84 ms vs GPU 1.49 ms. Desktop CPU:GPU is about 1:1.8; on the phone CONTEXT.md reports GPU ~12 ms, so the phone is GPU-bound (not re-measured).

CPU vs GPU split (desktop only): render CPU is 0.24-0.84 ms, GPU 0.6-1.5 ms; the sun sweep roughly doubles GPU time (0.6-0.8 -> 1.1-1.5 ms) and draw calls, which points at the directional-shadow pass being redrawn while the sun moves (hypothesis, see item T1; not confirmed with a GPU capture).

## Mesh counts per level (one-off script, scratchpad, not in repo)
Counts after the level is ready and ~90 frames of idle. mi = MeshInstance3D, surf = mesh surfaces, mm = MultiMeshInstance3D (instances), part = particle nodes (all CPUParticles3D), light = Light3D.

| Scene | mi (visible) | surfaces | MultiMesh inst. | lights | collision objs | nodes | load ms (desktop) |
|---|---|---|---|---|---|---|---|
| Intro01 | 38 (37) | 90 | 3 | 4 | 19 | 237 | 2406 |
| Intro02 | 46 (45) | 130 | 3 | 3 | 27 | 284 | 2131 |
| Intro03 | 46 (45) | 130 | 5 | 4 | 27 | 287 | 2166 |
| Intro04 | 54 (53) | 137 | 5 | 3 | 35 | 324 | 2301 |
| Intro05 | 82 (78) | 216 | 7 | 4 | 44 | 408 | 2378 |
| Level01 | 117 (112) | 324 | 12 | 6 | 73 | 575 | 2647 |
| Level02 | 119 (114) | 318 | 13 | 6 | 76 | 589 | 2818 |
| Level03 | 140 (134) | 350 | 11 | 6 | 79 | 616 | 2681 |
| Level06 | 174 (166) | 375 | 10 | 7 | 82 | 679 | 2665 |
| Level07 | 204 (196) | 487 | 15 | 8 | 112 | 845 | 3119 |
| Level04 | 244 (232) | 577 | 13 | 9 | 121 | 927 | 2835 |
| Level08 | 260 (248) | 598 | 14 | 13 | 127 | 981 | 2977 |
| Level05 | 181 (169) | 477 | 9 | 8 | 91 | 756 | 2750 |
| Level09 | 284 (271) | 626 | 12 | 13 | 134 | 1027 | 3199 |
| Level10 | 353 (335) | 715 | 15 | 12 | 169 | 1250 | 3511 |

Notes: the "~400 meshes per village level" in the brief is an upper bound; the measured maximum is 353 (Level10). Only 2 MultiMesh nodes per level, so props are merged into few meshes but surface count (715 in Level10) is still high vs 335 visible instances, i.e. about 2.1 surfaces per mesh = about 2.1 draw calls per mesh per pass. Lights: up to 13 Light3D nodes in Level08/Level09 (type not broken down; Mobile renderer limits and costs per-light, worth a check by technical-artist). 7 particle nodes in every level (all CPUParticles3D).

## Memory (desktop, Godot monitors, not a phone)
- Baseline before any level: static 74.9 MB.
- Per level (after load): static 103.5 MB (Intro01) to 114.9 MB (Level10); texture mem 46-53 MB; buffer mem 9-11.7 MB; "video mem" monitor 104-114 MB. So peak static + video on desktop is about 115 + 112 = 227 MB for Level10 (the two monitors may overlap; I did not verify). Within the PROPOSED 350 MB ceiling, with margin, against a proposal only; a phone number is not available.
- Leak check, done two ways: (a) sequence Intro01 -> Level01 -> Level10 -> Intro01 -> Level01 -> Level10: second pass of Level10 was identical to the first (static 114.5 MB, 3424 objects, 1250 nodes, 0 orphan nodes); Level01 second pass was static 109.4 MB vs 103.5 MB first (objects 2223 vs 2202), the +6 MB is cached resources kept from the larger levels, it did not grow on the second Level10. (b) All 15 in catalog order: static memory rose 103.5 -> 114.9 MB smoothly with level size and the orphan-node count was 0 at every level. Verdict: no leak found over 6 and 15 loads; I did not run a long soak. One note: Godot printed "ObjectDB instances were leaked at exit" (3 in FrameStats, 1 in the probe) at shutdown. That is exit-time, most likely the test harnesses, and is not a gameplay leak, but nobody has checked what the objects are (`--verbose`).

## New event feedback: shader / first-use hitches
- FeedbackFX (sparkle, dust) uses BurnFX's two existing materials (per its header comment). ShadowRunFeature step 8 instantiates FeedbackFX, turns on all its particles plus Dracula's smoke / embers / ash / bats / lone_bat for 3 frames behind the loading curtain, and draws throwaway Game Over and Level Complete panels. So key sparkle, gate dust and crypt sparkle are warmed, by reading the code.
- HUD alert vignette: reuses the existing burn vignette ColorRect and shader, only the `tint` and `strength` uniforms change. No new pipeline expected; but it only draws once the vignette strength is above 0, so whether the vignette pipeline is warmed depends on the burn death warm-up; I did not verify that the first alert flash draws without a compile.
- Dial tick: a haptic call plus an SFX; no rendering. Haptics are CPU-trivial (a native call), but the Android vibrator call can block on some devices: not measurable here.
- On this PC, FrameStats recorded "+0 compiles" on every slow frame, and the sweep/drag phases include dial turning, so no draw-time compile was seen. This does NOT prove a phone is clean (Vulkan pipeline caches differ per device). I did not exercise a key pickup, gate open, alert, or crypt arrival, because FrameStats does not trigger them; they are unmeasured in-game.

## Not re-measured: death animation
Not run (DEATHS=true phase not executed; time). CONTEXT.md's claim (burn death worst frame 703 -> 21 ms, caught 45 -> 38 ms on the phone, 2026-12-10) stands unverified by me. No regression was observed in any other measurement.

## OPTIMISATION LIST
Gains are estimates against the PROPOSED budget; none was prototyped, so each is a hypothesis to confirm with a before/after FrameStats run.

| # | Change | Expected gain | Risk | Owner |
|---|---|---|---|---|
| E1 | Sun-turn physics: make the ShadeGrid re-label budget-aware across physics ticks: cap by wall-clock for the whole frame (not per tick), carry the unfinished sweep to the next frame, and never run more than 1 sweep slice per rendered frame even when the frame runs 2-3 physics ticks | Worst physics spike 8-15 ms -> about 2.5 ms (this PC: Intro01 drag 11.0, Intro03 sweep 8.3, Level05 sweep 14.8; phone 6-17 ms from CONTEXT.md). Meets PROPOSED 8 ms (A), near 4 ms (B) | Medium: shade state lags the sun by a few frames, can affect fairness of burn checks; needs the gameplay tests/validator to re-pass | engine-programmer |
| E2 | Villager moving shade (ShadeGrid.moving_shade): update only the cells around each villager's shade shadow, and only when the villager has moved more than a cell, rather than a sweep while the sun is dragged. Level05 is the worst case | Level05 sweep spike 14.8 ms -> likely < 5 ms; CONTEXT.md notes up to ~6.6 ms drag cost | Medium: touches gameplay-critical detection logic | gameplay-programmer |
| E3 | First-sun-move cost in beginner levels (Intro01 drag 13 ms, Intro02 17 ms, Intro03 19 ms in the first second): pre-run one ShadeGrid sweep behind the loading curtain (alongside step 8 warm-up) so the first thumb drag is not the first sweep | Removes a 10-19 ms first-touch hitch in the very first levels a new player sees (hypothesis; confirm that the spike really is the first sweep by repeating with a warm-up) | Low | engine-programmer |
| E4 | Level load time: 2.1-3.5 s on this PC (phone is slower). Profile which loading steps dominate (mesh/collision creation vs ShadeGrid build vs warm-up) before changing anything | Unknown until profiled; target PROPOSED <= 5 s on phone | Low (profiling only first) | engine-programmer |
| E5 | Level generator: weld/merge the prop meshes by material in tools/make_level.py output so a village level has fewer than ~2 surfaces per mesh instance (Level10: 715 surfaces for 335 meshes) | -100 to -200 surfaces in the biggest levels, which directly cuts draw calls in both the main pass and the shadow pass | Medium: regenerates levels, needs the validator to pass for all 15 | tools-programmer |
| E6 | Check that the 2 per-level MultiMesh nodes cover repeated props (fences, crates, torches, barrels, stones) and extend the generator to emit more of them | Draw calls: potentially -50 to -100 in Level10 | Medium | tools-programmer |
| E7 | Re-check on a real device (not a code change): that `_haptics.tick()` on dial turn is rate limited (it is stated as one per few degrees in the feature code) and not blocking | Avoids a possible per-tick main-thread stall on some Android vibrators | Low | gameplay-programmer |

### For technical-artist
All rendering-side; each needs a phone (or at least a before/after FrameStats draw-call count on this PC) to confirm.

| # | Change | Expected gain vs PROPOSED budget | Risk |
|---|---|---|---|
| T1 | Shadow pass cost while the sun moves: draw calls jump 159 -> 458 (Level10), 136 -> 242 (Level01) on sweep. Confirm that the directional shadow map is re-rendered every frame while the sun moves, then reduce its caster list: set `cast_shadow = OFF` (or shadows-only-on-big-pieces) on small props, ground decals, roofs far from the play area, and use the 2048 map only on the final levels (1024 for Intros and early village) | Level10 sweep 458 -> about 300 draws (hypothesis); GPU sweep 1.5 ms -> about 1.1 ms on this PC, phone proportionally more. Gets Level10 under PROPOSED 300 (A) | Medium: look of the shade is the core game readout, so shadows must stay accurate for anything that blocks the sun |
| T2 | Directional shadow `max_distance` and the split/cascade count: use a tight `max_distance` fitted to the playable area in each level and a single cascade (the camera is a fixed-style top-down) | Fewer casters rendered and a sharper map at the same resolution. Possibly the largest single draw-call cut | Medium: shadow pop at the view edge in a moving camera; needs eyeballing in the intro flight |
| T3 | Light budget: 12-13 Light3D in Level08/Level09/Level10 (3-4 in Intros). Cap lights that overlap the camera view (Mobile renderer pays per light per pixel-ish), bake or fake torch glow with emissive sprites, or limit omni/spot range | GPU on phone: up to a couple of ms in the biggest levels (hypothesis, unmeasured on device) | Medium: look change |
| T4 | Surface count: merge materials so a mesh has one surface (Level10 715 surfaces / 335 meshes) where the artist can do it in the source meshes or atlas; coordinate with E5 | -100 to -200 draw calls in Level10 | Medium |
| T5 | Verify the first draw of the HUD alert vignette (red tint) does not compile a new pipeline on the phone; if so, draw it once at alpha ~0 during step 8 warm-up (the burn vignette warm-up may already cover it) | Removes a possible one-off 20-80 ms hitch the first time a guard spots the player | Low |
| T6 | Particle cost: 7 CPUParticles3D nodes per level are CPU-simulated. Confirm they are `emitting=false` and not processing when idle, and keep counts small; consider GPU particles only if a phone profile shows CPU cost | Small | Low |
| T7 | Scaling: 3D scale is 0.6 at 1080x1920 (about 648x1152 internal). Keep; do not raise it. If a mid-range phone is above the PROPOSED GPU budget after T1-T4, a per-device scale (0.5) is the next lever | About 30% fewer pixels vs 0.6 | Medium: lower image quality |

## What I could NOT measure (explicit gaps)
1. Phone GPU and CPU: nothing measured on a phone; the phone figures in this report come from CONTEXT.md (2026-12-10), not re-measured.
2. Any mid-range Android device: the PROPOSED budgets can not be checked against one.
3. Thermal throttling over a 15-minute session on a phone.
4. Memory on device (the monitors here are desktop numbers; the "video mem" monitor on the Mobile renderer may not match a phone's GPU memory).
5. Death animation: DEATHS=true run not executed in this pass; CONTEXT.md's 2026-12-10 fix is unverified by me.
6. In-game event feedback (key pickup, gate open, guard alert, crypt arrival) was not triggered; only code-reading was used to judge warm-up.
7. The level validator (patrol and solver timings): I did not run it. A background validator for Level05 finished while I was waiting, but I did not read its output; Level10 was never started in my observation.
8. GPU capture (RenderDoc or Godot's visual profiler) to confirm the shadow-pass hypothesis in T1/T2.
9. Contention: all PC measurements ran with two editors, another game, and an overlapping `_errscan` open. The 6-21 ms single-frame spikes should be repeated on a quiet machine before being treated as gameplay-code findings; the three largest physics spikes (Intro01 drag, Intro03 sweep, Level05 sweep) are the ones worth repeating first.
10. Time-series regression: there is no previous committed baseline, so "regressions since last report" is: none detectable (no prior report).

## Processes left running
Godot PIDs 18312 (editor, this project), 18324 (editor, Angry-Pixel-Blast), 4944 (Angry-Pixel-Blast game): none started by me, none stopped. All my runs (FrameStats, two memory probes) had exited.

## Artifacts (scratchpad, not in repo)
`C:\Users\CT_USER\AppData\Local\Temp\claude\s\952154655918\scratchpad\fs_idle.txt` (raw FrameStats output), `...\mem1.txt`, `...\mem2.txt` (memory probe), `...\memprobe.gd` (probe script).
