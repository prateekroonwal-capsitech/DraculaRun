# Game Brief: Count Shadow (working repo name: Shadow Run / DraculaRun)

## In your words
Shadow Run (existing Godot prototype, see CONTEXT.md and docs/SHADOW_RUN_PROTOTYPE.md): write the one-page design/game-brief.md for the game as it already exists
Also from you: "it is phone game so make that way"; "i want to redesign the full ui and ux"; Night Road map picked as the UI concept; all art static files, nothing made at runtime.

**Pitch:** The village's sun machine holds the sun in an endless evening. Dracula stole its steering key: turn the sun, bend the shadows, and creep crypt to crypt until the night comes back. *(Story: docs/STORY_AND_DIRECTION.md; tone dry-comic storybook; next milestone Acts I–II, 10 levels.)*

**Genre:** Portrait 2.5D gothic shadow-puzzle / stealth, mobile.

**Controls:** Push the floating move stick to walk Dracula through shade; tap a hiding spot to hide; turn the sun with the on-screen dial (or slider); pause button top left.

**Question:** Is bending shadows with the sun to chain a path through a level fun for ten minutes on a phone, once villagers are added?

**Hooks:** The sun is the control: moving it rewrites which ground is safe. Standing in sunlight fills an exposure meter and he burns.

**Intent:** none

## Look and references
- Look: Gothic night purple, gold trim and blood-red accents; 3D levels seen from a fixed angle; every UI image a drawn SVG (castle, crypt doors, emblems), Cinzel titles. *(inferred)*
- References: none given.
- View: 2.5D · Camera: fixed angled follow camera, portrait 1080×1920. *(inferred)*

## First minute
Level 1 (The Gargoyle): a one-line hint says to turn the sun and rest in the statue's shadow while doing it. The player drags the dial, a shaded path appears, they walk him along it to the crypt door. *(inferred)*

## Challenge
Level 2 makes the player choose when to switch the sun. Level 4 adds a villager with a lantern. A loss is a burn or a catch and Retry restarts the level. Level 5 locks the sun to a loop. *(inferred)*

## Core loop
- Turn the sun so a connected shadow path opens.
- Push the stick along the shade; Dracula walks it (hide from villagers if needed).
- Repeat until he reaches the crypt door; next level unlocks.

## Goal & fail state
- Reach the crypt door of each of the 5 levels.
- Fail: exposure meter fills (burned) or a villager catches him; Retry or Home.

## Features
- [x] Sun dial / slider that reshapes the shadows, with exposure meter ring
- [x] Move-stick movement through shade, with the exposure guard
- [x] Villagers with vision cones and hide spots (barrel, haystack, cart, crate stack)
- [x] 5 levels, validated solvable by a solver
- [x] Night Road map level select, saved progress, bottom-sheet menus
- [ ] Power-ups (bat dash, shadow shield, sun freeze)
- [ ] Music, more sound effects, stars per level

## Keep
-

## Avoid
- Anything generated at runtime (screenshots, procedural art): static files only.

## Out of scope
- Multiplayer, ads, analytics, backend (Firebase scaffold is unused). *(inferred)*
- Android build and store listing: not yet, no export preset in git. *(inferred)*

## Build order
1. Core shadow puzzle and 5 levels (done, passing the headless tests).
2. Phone UI and map (done).
3. Power-ups, then sound and music, then more levels.

---
**Kill condition:** If playtesters still cannot tell where the safe shade is after two tuning rounds. *(guessed)*

**Who it's for / what they feel:** Casual mobile puzzle players who want a clever, slightly spooky five-minute sitting. *(guessed)*

**Games you love / don't:** none given.
