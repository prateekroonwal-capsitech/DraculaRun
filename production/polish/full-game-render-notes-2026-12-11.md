# Render polish notes (technical-artist), 2026-12-11

Items T1, T2, T3, T5 from `full-game-report-2026-12-11.md`. Measured on this PC (busy with other programs), FrameStats at 540x1170, no vsync, levels Level10 (catalog 15), Level01 (catalog 6), Intro01 (catalog 1).

## T1: shadow casters (done)
**Root cause:** `tools/merge_props.gd` merged every prop into one `MergedMesh` that kept the default `cast_shadow = ON`. That dropped the `cast_shadow = 0` the source parts had. So fences (61 in Level10) and lamp posts cast shadows even though none of their source parts do. Every trim part of a cottage or facade (window frames, beams, sills) cast as well. The building shaders have a `vertex()` and a `discard`, so each of those surfaces also drew the shadow pass with its own pipeline.

**Change:**
- `merge_props.gd` now collects the parts that cast in the source scene into ONE surface with no material (`<prop>_shadow.res`). It adds them as a `ShadowMesh` node with `cast_shadow = SHADOWS_ONLY`, and the visible `MergedMesh` gets `cast_shadow = OFF`.
- Props whose parts all cast (chapel, statue, pillar, tree) are unchanged. Props with no casting parts (fence_section, lamp_post) get no ShadowMesh.
- The shadow geometry is exactly what the source scenes marked as casting. The building shaders' `vertex()` only writes varyings and their `discard` is skipped in ortho (shadow) projection, so the shared default shadow material draws the same silhouette.
- `ShadowLevel.building_meshes()` skips SHADOWS_ONLY meshes, so the camera's see-through fade never fades a ShadowMesh (that would hide a gameplay shadow).

**Hard rule check:**
- fence_section and lamp_post colliders are on layer 3 (value 4, obstacle). They are not on the caster layer 4 (value 8) or 6, so they may stop casting.
- Every prop with a layer-4 collider keeps its source-marked casting parts.
- Levels regenerated (all 15): the `.tscn` output is byte-identical (no git diff), so layouts and colliders did not change.

**Look:** compared before and after on Level10 gameplay view. Every building still casts. Only the small fence shadows near the haystack are gone, which matches gameplay because fences never shaded the grid. Images:
- `C:\Users\CT_USER\AppData\Local\Temp\claude\s\952154655918\scratchpad\before\L15_c_play.png`
- `C:\Users\CT_USER\AppData\Local\Temp\claude\s\952154655918\scratchpad\after\L15_c_play.png`
- Same folders also hold `L01_*` (Intro01) and `L06_*` (Level01).

I did NOT run a dedicated low-sun shot; FrameStats shots use the level's start angle.

| Level | Phase | Draws before | Draws after (run 1 / run 2) | GPU ms before | GPU ms after |
|---|---|---|---|---|---|
| Level10 | idle | 451 | 407 / 407 | 1.05 | 1.00 / 0.98 |
| Level10 | sweep | 464 | 415 / 416 | 1.53 | 1.44 / 1.42 |
| Level10 | drag | 363 | 315 / 320 | 0.98 | 0.95 / 0.93 |
| Level01 | idle/sweep | 251/253 | 250/252 | 0.75/1.29 | 0.76/1.19 |
| Intro01 | idle/sweep | 140/140 | 140/140 | 0.82/1.30 | 0.82/1.20 |

Frame avg is noise-dominated on this busy PC (for example, Level10 sweep: 2.05 before; 1.88 and 2.21 after).

On this PC the idle-vs-sweep draw jump from the Phase 1 report (159 -> 458) did not reproduce: idle and sweep were already close (451/464).

## T2: directional shadow cascades (done, phones only)
- `SunRig.tscn`: `mobile_cascades = 2`. The existing SunRig code then uses PARALLEL_2_SPLITS with split 0.25 and no blend, only when `OS.has_feature("mobile")`.
- Desktop stays at 4 splits, 90 m.
- Kept `directional_shadow_max_distance = 90`: the intro flight and the far view see that far, and the scene's note says shorter pops shadows in on screen.
- Temporary desktop test with 2 splits forced (reverted after): draw calls unchanged (409/419/313 on Level10). GPU fell on every level:

| Level | GPU idle | GPU sweep |
|---|---|---|
| Level10 | 1.00 -> 0.83 | 1.44 -> 1.28 |
| Level01 | 0.76 -> 0.61 | 1.19 -> 1.02 |
| Intro01 | 0.82 -> 0.62 | 1.21 -> 1.07 |

- Look: `...\scratchpad\t2\L15_c_play.png` is the same as the 4-split shot except slightly softer far edges.
- Phone not measured.

## T3: lights (no change, by decision)
Level10 has 12 lights:
- Sun
- CharacterLight (lights layer 2 only, no shadow)
- BurnFX FlareLight
- 4 villager lanterns
- 2 lamp posts
- 3 SunGate crystal lights

Every omni already has shadows off. SunGate lights are `visible = false` until lit, and lamp and lantern ranges are 3.5-5.5 m. That leaves little to cut:
- **Lanterns:** their radius is gameplay feedback (lantern_spot_radius), so they stay.
- **FlareLight:** energy 0 except while burning. I did NOT hide it at 0, because toggling an omni on near Dracula can switch Mobile objects to the omni-enabled shader variant mid-burn and risk a compile hitch the death warm-up was built to avoid.
- **Lamp posts:** the only lights that could be faked, at 1-5 per level. I left them for the evening mood; an art-director call.

## T5: HUD alert vignette (verified, no change)
- `ShadowRunHUD.flash_alert` only changes the `tint` and `strength` uniforms on the same BurnVignette ColorRect and ShaderMaterial.
- That ColorRect is visible from the HUD's first frame at strength 0, so it draws its pipeline every frame from load onwards. Uniform values never pick a new pipeline, so the first alert cannot compile one.
- No warm-up needed.

## Validator
Intro01: PASS (solvable, 535 ms). Levels are unchanged after regeneration, so one level proves the generator path.

## Not done / concerns
- The merge tool re-run gave every node in the 16 merged prop scenes new Godot-generated `unique_id`s. The levels' `.tscn` did not change, and the validator and FrameStats loaded fine.
- No phone measurement.
- No dedicated low-sun screenshot of Intro01.
- The draw-call monitor did not drop with fewer cascades, so the Phase 1 report's estimate of "~300 draws" for Level10 is not reached by T1+T2 alone. T4/E5 (fewer surfaces per mesh) is the remaining lever.
