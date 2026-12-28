# Game Brief: Count Shadow (working repo name: Shadow Run / DraculaRun)

## In your words
Shadow Run (existing Godot prototype, see CONTEXT.md and docs/SHADOW_RUN_PROTOTYPE.md): write the one-page design/game-brief.md for the game as it already exists
Also from you: "it is phone game so make that way"; "i want to redesign the full ui and ux"; Night Road map picked as the UI concept; all art static files, nothing made at runtime.

**Pitch:** The village's sun machine holds the sun in an endless evening. Dracula stole its steering key: turn the sun, bend the shadows, and creep crypt to crypt until the night comes back. *(Story: docs/STORY_AND_DIRECTION.md; tone dry-comic storybook; milestone Acts I–II: 5 beginner levels + the 10-level arc = 15 levels; the 15-level count still needs sign-off in STORY §10.)*

**Genre:** Portrait 2.5D gothic shadow-puzzle / stealth, mobile.

**Controls:** Push the floating move stick to walk Dracula through shade (push further to run; there is no tap-to-move); tap a hiding spot to hide; turn the sun with the on-screen dial (or slider); pause button top left.

**Question:** Is bending shadows with the sun to chain a path through a level fun for ten minutes on a phone, once villagers are added?

**Hooks:** The sun is the control: moving it rewrites which ground is safe. Standing in sunlight fills an exposure meter and he burns.

**Intent:** none

## Look and references
- Look: Gothic night purple, gold trim and blood-red accents; 3D levels seen from a fixed angle; every UI image a drawn SVG (castle, crypt doors, emblems), Cinzel titles. *(inferred)*
- References: none given.
- View: 2.5D · Camera: fixed angled follow camera, portrait 1080×1920. *(inferred)*

## First minute
Level 1 (First Steps): the Act I card, then a guided tutorial: walk a few steps in the shade, slide a shadow over the one bright patch that blocks the lane, and go on to the crypt door. No keys or guards yet.

## Challenge
One new thing per level, taught in a safe spot first: walking and turning the sun (1), sunlight burns (2), the sun again (3), which way shadows fall (4), a guard and a hiding spot (5). Then the 10-level arc (docs/LEVEL_LADDER.md): keys, the bite, sun gates, hops, more guards, the auto sun (Village Watch). A loss is a burn or a catch; Retry restarts or goes back to the last sun turn.

## Core loop
- Turn the sun so a connected shadow path opens.
- Push the stick along the shade; Dracula walks it (hide from villagers if needed).
- Repeat until he reaches the crypt door; next level unlocks.

## Goal & fail state
- Reach the crypt door of each of the 15 levels (with all keys where the door is locked).
- Fail: exposure meter fills (burned) or a villager catches him; Retry or Home.

## Features
- [x] Sun dial / slider that reshapes the shadows, with exposure meter ring
- [x] Move-stick movement through shade, with the exposure guard
- [x] Villagers with vision cones and hide spots (barrel, haystack, cart, crate stack)
- [x] 15 levels (5 beginner + 10-level arc), each validated solvable by the solver
- [x] Night Road map level select, saved progress, bottom-sheet menus
- [x] Par sun turns and moon stars per level; lost bats collectible; act cards and ending card
- [x] Guided tutorial for every new mechanic
- [x] Burn and caught death animations, bite animation, event feedback (key, gate, alert, dial, crypt)
- [ ] Sound effects for the event slots, and music (needs sound files)
- [ ] Power-ups (bat dash, shadow shield, sun freeze): deferred

## Keep
-

## Avoid
- Anything generated at runtime (screenshots, procedural art): static files only.

## Out of scope
- Multiplayer, ads, analytics, backend (Firebase scaffold is unused). *(inferred)*
- Store listing: not yet. Android builds are made locally; the export preset is not in git.
- Until a later milestone: castle levels (Acts III–IV), mirrors, clouds, burning lantern light, low-sun dazzle, ghost-sun preview, new patrol types, camera pan (left out on purpose: it conflicts with the move stick).

## Build order
Re-scoped 2026-12-11 after a scope check (+71% over the fix plan: 12 additions, 0 cuts).

1. Core shadow puzzle, phone UI and map, fix plan A–D (done).
2. Beginner levels, camera, animations, phone performance (done; added outside the plan).
3. **Now: finish what exists, add no new features.**
   - Play all 15 levels to the end on a phone; test the event feedback and buzzes there.
   - Commit the event feedback once it passes on the phone.
   - Fix what the feel test flagged: key and padlock art, house fronts, tutorial and win text in Dracula's voice, dial icons, sky.
   - Bring the phone GPU time down to a mid-range budget.
   - Release blocker: set `Home.unlock_all_levels` back to false.
4. Sound effects for the event slots and music (needs sound files).
5. Next milestone only: power-ups, castle levels, and the list under Out of scope.

**Cut (do not start):** more Dracula suit, fang or glove passes; the UI polish list in CONTEXT.md (ornamental dial, dark HUD strip, UI tap sounds).

---
**Kill condition:** If playtesters still cannot tell where the safe shade is after two tuning rounds. *(guessed)*

**Who it's for / what they feel:** Casual mobile puzzle players who want a clever, slightly spooky five-minute sitting. *(guessed)*

**Games you love / don't:** none given.
