# Art change list: what looks AI-made, and what to do about it

2026-12-22. Every sprite was looked at on contact sheets, and levels 3, 6 and 9 in play screenshots. The guard model and Dracula's front were not reviewed. Order = how much each one gives the game away. The tables below are the original findings.

Rules that still hold: static files only, an `asset-manifest.json` entry for each new file, run `ArtSheet.gd` after.

## Why it reads as AI

1. **Three art styles in one game.** The globe menu is painted cartoon with thick black outlines. The icons, emblems and story cards are flat geometric vector shapes. The levels are semi-realistic 3D with no outlines. No single artist would make all three.
2. **Everything is generic.** Purple castle, purple cat, jack-o'-lanterns, moon with sparkles: stock Halloween. Almost nothing belongs to *this* story (a stolen sun key, an Abbot, a sun that will not set).
3. **Perfect regularity.** Mirrored shapes, equal spacing, the same radial glow behind every icon, identical windows at identical distances.
4. **Copies.** 5 level pictures for 15 levels, and one castle, cottage and gate drawing everywhere.

**Decided by the owner, 2026-12-22 (A0):** everything matches the **painted, thick-outline globe menu**.

## Progress

- **Done 2026-12-22** (`python tools/paint_ui/paint_ui.py` writes them; seen in the game): A1 story cards, A2 a picture for each of the 15 levels, A3 portrait (one mood so far), A4 panel emblems, A5 key / lock / fangs / seal, B1 loose scraps, B2 blank plaque, B5 manifest, D3 sticks and Hide / Leave, D4 finger and arrow; also the lost bat, score moons, sun-turn and pause icons.
- **Done 2026-12-22, 3D levels:** C1 town houses (three alternating versions with doors, shutters, beams, signs; cottages timbered on all sides; roofs and plaster differ house to house), C2 cobbles (uneven inked stones), C4 shade (purple instead of near black; sun / shade contrast 3.2 → 4.1 in town, 2.2 → 3.3 in the village), C5 Dracula's cape (folds, crimson hem).
- **Done 2026-12-22, the rest:** A3 all three moods (calm, singed from 12% exposure, burning from 55%), A6 logo, B4 level names shrink to fit, C3 clutter against the walls (Wanted posters, flower boxes, benches, woodpiles), D1 / D2 bats and crows (eight painted frames each), D5 loading screen (the level's picture in a frame), the guards (painted shading, wide watchman's hat).
- **Decided against:** washing lines or anything else across a street. It would cast no shade while looking as if it should, in a game about reading shadows.
- **Open:** B3 soft small props on the menu (needs a larger sheet), D6 story props for the menu (pumpkins kept: the owner asked for them), and the origin of the globe sheet (bottom of this file).

## A. Change first (seen by every player)

| # | Asset | What gives it away | Change |
|---|---|---|---|
| A1 | Story cards `ui/story/act1_old_town`, `act2_village`, `ending_night` | Clip-art boxes on a gradient, Dracula is a triangle with a dot, plain circle sun. The weakest art, at the moments meant to carry the story | Replace with real illustrations: render posed scenes from the game's own 3D models, then paint over them. Dracula with his real cape and collar, the bell tower, the Abbot's shadow |
| A2 | Level pictures `backgrounds/levels/tile_*` (5) | Flat black boxes on a glow. Used 3 times each: Sunlit Street, The Watchman, Chapel Crossing and Market Square share one | One picture per level (15), taken from that level's landmark in the game and painted over |
| A3 | HUD portrait `ui/map/ring_portrait` | Faceless hood with red dots. It is not the character on screen, who has a face, a widow's peak and a high collar | Bust of the real Dracula model, painted; 3 moods (calm, singed, burning) so it also tells the player something |
| A4 | Panel emblems `ui/emblems/*` (5) | Same gold rule, two diamonds and a radial glow under each; sparkle stars on the moon | Drop the shared rule and glow. One small drawn scene per panel (a smoking cape on a hook for burned, a dropped lantern for caught) |
| A5 | Key, lock, fangs, order seal `ui/story/*` | Emoji-like: even outline, straight gradient, perfect symmetry. The lips read as a sticker | Redraw in the painted style: a worn iron key with a sun-shaped bow (it is the story's key), a crypt lock with a bat plate, fangs only, no lips |
| A6 | Title `globe_art/title` | Parchment scroll with a castle: the default fantasy logo | A logo of its own: the letters cast a long shadow with Dracula's outline in it. It says what the game is |

## B. Defects to repair (these look careless, and are quick)

| # | Asset | Defect | Change |
|---|---|---|---|
| B1 | `globe_art/lamp_post`, `rocks`, `tree_purple` | Scraps of the neighbouring sprite left at the edge from cutting the sheet | Remove loose pieces in `tools/globe_sheet/cut_globe_sheet.gd` (keep the pumpkins: they really are two pieces), re-cut |
| B2 | `globe_art/gate` | A "1" is painted into the plaque of every gate and hidden by the number drawn on top | Paint a blank plaque |
| B3 | Small globe props (barrel, wheel, fence, bush, 90-175 px) | Soft, jagged edges next to the sharp castle and gate | Re-export from a larger source |
| B4 | HUD level name | Cut off: "The Gargoyle's Wa…" | Smaller type, or drop the number |
| B5 | `asset-manifest.json` | The 27 globe pieces are missing; 9 entries point at deleted files (map, doors, sound icons, gnomon key) | Correct it. Its note says no image model was used, which has not been shown for the globe sheet (see the question below) |

## C. The 3D levels

| # | Asset | What gives it away | Change |
|---|---|---|---|
| C1 | Town houses (facades) | Blank walls with the same dark slot windows in even rows; no doors or shop signs at street level | 3-4 facade versions: a door, shutters (some open), a hanging sign, a crooked beam, a patched wall. Uneven window spacing |
| C2 | Cobbles `cobblestone.gdshader` | Same-size stones in ruler-straight rows across every street | Vary stone size and row offset, add a worn cart track down the middle and dirt at the walls |
| C3 | Streets | Empty apart from what the puzzle needs | Things that suggest people: washing lines, a dropped basket, Wanted posters of Dracula, a shrine to the Abbot. No collision, no shade |
| C4 | Shade | Close to black, so art inside it cannot be seen, and that is where the player always is | Lift the shade towards cool blue; keep sun against shade clearly different |
| C5 | Dracula from behind | A smooth dark cone; the camera sees this view all game | Cape folds, a torn hem, a visible lining edge, a collar with a stronger shape |

## D. Smaller pieces

| # | Asset | What gives it away | Change |
|---|---|---|---|
| D1 | Bats `ui/globe/bat_*` | Egg body, two red dots, mirrored wings | Fewer, better frames: asymmetric wings, head turned. Same for the lost bat, which should have a character |
| D2 | Crows `ui/globe/crow_*` | A leaf shape with sticks; on the down stroke the wings look like legs | Redraw 4 frames from photo reference |
| D3 | Sun and move sticks, Hide / Leave `ui/move/*` | Grey glass discs and hairline ticks, like a web dashboard | Brass and stone, matching the sun key |
| D4 | Tutorial finger and arrow | Stock hand, stock arrow | Dracula's gloved hand; a bat as the pointer |
| D5 | Loading screen | Near-empty dark screen with a small star | Level picture (A2) and one dry line from Dracula |
| D6 | Pumpkins, cat | Pumpkins say Halloween, not this valley | Swap for story props: a sundial, the Order's bell, a stopped clock |

## Not a problem

The Cinzel typeface, the night purple, gold and blood red palette, the frames, the cottage, castle and gate paintings (once B1-B3 are done), and the light and long shadows in the levels, which are the game's real identity.

## Who makes it

More AI images would keep the problem. Realistic routes:

- **Claude can do:** all of B, C1-C5, D3, D5, and the base renders for A1-A3 from the game's own models. A paint-over by a person is what makes them stop looking generated.
- **An artist should do:** A0's style sheet, A1-A6, D1, D2. As a brief: 3 story pictures, 15 level pictures, 3 portraits, about 14 icons, 1 logo.

**Question for you:** how was `tools/globe_sheet/globe_sheet.png` made? Its look (soft detail, uneven outlines) suggests an image generator, but that is a judgement by eye. If so, it must be declared in Steam's AI content survey and corrected in the manifest.
