# Level difficulty ladder (puzzle + stealth)

User direction (2026-12-10): rebuild the levels one by one as puzzle + stealth levels, starting with Level 1; difficulty must increase with every level. Levels 1 and 2 are easy tutorials.

**Rule:** every level is at least as hard as the one before in every column, and harder in at least one. The validator's "N keys, then the crypt: M sun moves" line is the measured value for *Sun turns*. Rows not yet built are targets, not measurements.

The ten levels below are places 6 to 15 in the game: five beginner levels come before them. They were rebuilt on 2026-12-28 (`CONTEXT.md`, "Level pace"):

| Place | Level | Route m | Sun turns (min) | Number shown (par) | New |
|---|---|---|---|---|---|
| 1 | First Steps | 37 | 1 | 3 | Walking, then sliding a shadow over one bright patch |
| 2 | Sunlit Street | 50 | 1 | 3 | Going round bright patches, sliding a shadow over the last one |
| 3 | The Watchman | 62 | 1 | 3 | One guard: hide in the hay, bite him from behind |
| 4 | Around the Corner | 66 | 2 | 4 | Two corners, a sun turn at each |
| 5 | The Lost Key | 85 | 2 | 4 | The first key, then the locked crypt |

| # | Level | Route m | Keys | Sun turns (min) | Number shown (par) | Guards | Sun gates | New |
|---|---|---|---|---|---|---|---|---|
| 1 | The Gargoyle's Watch (tutorial) | 127 | 1 | 2 | 3 | 1 | 0 | Guided: sun, walking, key, guard |
| 2 | Chapel Crossing (easy) | 196 | 2 | 3 | 4 | 1 | 0 | Bite; keys on both sides of the chapel |
| 3 | The Wagon Gate | 153 | 2 | 4 | 5 | 1 | 1 | First sun gate |
| 4 | Rooftop Gaps | 200 | 3 | 5 | 6 | 1 | 2 | Hop over strips of sun |
| 5 | Market Square | 238 | 3 | 5 | 6 | 2 | 2 | Keys in any order |
| 6 | Village Edge | 211 | 3 | 5 | 7 | 2 | 2 | Hiding places last 5 s |
| 7 | Lantern Lane | 211 | 3 | 6 | 8 | 2 | 3 | Walk in a guard's shadow |
| 8 | Village Watch | 104 | - | auto | - | 3 | 0 | The sun moves by itself |
| 9 | Two Watchmen | 230 | 4 | 7 | 9 | 3 | 4 | Guards on every crossing |
| 10 | The Bell Gate | 270 | 4 | 8 | 10 | 4 | 3 | Everything together |

Min = LevelSolver with 5 degrees of sun slack each way (`slack_steps`), so no turn has to be exact. Level 8 keeps the moving sun and has no keys.

**Guides:** the level that introduces something new guides the player through it (`guide=[...]` in `level_maps.py`, steps in `TutorialCoach.gd`) until that level is first completed. Never introduce a mechanic without one.

Teach each new thing in a safe spot first, then use it under a guard's eye in the same level.
