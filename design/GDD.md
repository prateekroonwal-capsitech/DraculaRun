# Count Shadow — The Sun That Will Not Set

**Game Design Document**

| | |
|---|---|
| Version | 1.0 |
| Date | 2026-12-15 |
| Old working title | Shadow Run (the GitHub repository and its folder are still called DraculaRun) |
| Engine | Godot 4.7.2, GDScript, Mobile renderer |
| Platform | Android phones, portrait (iOS later) |
| Status | Playable build, 15 levels. Not yet released. |

How to read this document: every section says plainly what is **built** (in the game today) and what is **planned** (agreed but not made). Numbers come from the game's own code and were checked on 2026-12-15. Where the project has a deeper document, this one points to it instead of repeating it.

---

## Executive Summary

### The pitch in one paragraph

An abbot has built a clockwork machine that holds the sun in the sky, and the valley now lives in an endless golden evening. Count Dracula, caught out when the machine started, stole the one piece that steers it: the sun key. He can't stop the sun, but he can turn it. The player turns the sun to swing the shadows of houses, walls and statues, then walks Dracula through the shade from crypt to crypt, past villagers with lanterns, until he can put the night back. One step in sunlight and he starts to smoke.

### Pillars

1. **The sun is the controller.** The one big verb is turning the sun. Every turn rewrites which ground is safe. Everything else in the game exists to make that verb interesting.
2. **Read the shade, then move.** Each level is a puzzle you can see: where will the shadows fall if the sun swings left? The answer is always on screen, never hidden.
3. **Outwit, never fight.** Dracula never hurts anyone. He hides, slips past, and at most charms a guard with a bite from behind. Stealth is the only answer.
4. **A five-minute sitting on a phone.** Levels take a few minutes, controls are two thumbs, and failure sends you back a few seconds, not to the start.
5. **A gothic storybook, with a dry smile.** Night purple, gold and blood red; a vain, slightly ridiculous Count; no gore.

### Who it is for

Casual mobile puzzle players who like a clever, slightly spooky game in short sittings: people who play *Monument Valley*-style puzzle games or light stealth games on the bus. No reflex skill needed; the challenge is reading the shadows and timing the guards.

### What makes it different

- Most stealth games ask you to hide in shadows that exist. Here **you make the shadows** by moving the sun.
- The whole world reacts to one dial, so each level is a small, hand-checked puzzle with a guaranteed solution (a solver proves every level is solvable before it ships).

### Success looks like

- New players understand "turn the sun, walk in the shade" within the first two levels without reading text.
- Players finish a level in 2–5 minutes and want the next one.
- Playtesters can always tell where the safe shade is. (If they still can't after two rounds of tuning, the core idea fails: this is the project's stated kill condition.)

---

## Quick Facts

| | |
|---|---|
| Genre | Shadow puzzle with stealth, 2.5D (3D levels, fixed angled camera) |
| Platform | Android phone, portrait 1080×1920 base resolution |
| Session | 2–5 minutes per level |
| Content (built) | 15 levels: 5 beginner levels + a 10-level arc (Acts I–II) |
| Controls | Left thumb: move stick. Right thumb: sun stick. Tap: Hide button, pause |
| Players | Single player, offline |
| Monetisation | None decided. No ads, no analytics, no backend in use |
| Age | All ages (no gore; the hero never attacks) |
| Build size | About 34 MB APK (25.5 MB of it is the Godot engine) |

---

## 1. High Concept

### 1.1 Logline

Turn the sun, bend the shadows, and sneak a sun-allergic vampire home through a village that never gets dark.

### 1.2 Setting

A gothic valley of old-town streets, a chapel, a market square, a village edge with haystacks and carts, and an abbey on the hill. Act I is the old town; Act II is the village. The Night Road (the level map) runs from the village at the bottom to Dracula's castle at the top.

### 1.3 Core premise

- **Why is a vampire out in daylight?** The day never ends; the abbot's machine (the Great Heliostat) holds the sun.
- **Why can he move the sun?** He stole the machine's steering key. The sun control on screen *is* that key.
- **Why does the sun sometimes move by itself?** Near the abbot's clock towers the machine takes the sun back and drives it on a schedule (the "Village Watch" level).
- **Why crypts?** Old family crypts are the only safe resting places; each level ends at one.

### 1.4 Tone

A moonlit picture book with dry wit. Dracula is old, vain and tired; he never speaks and acts through animation (a head shake when you ask the impossible, a flinch when the sun touches him, a cape flick at the crypt). The villagers are frightened people, not villains. The abbot is seen only as a silhouette.

---

## 2. Gameplay

### 2.1 Core loop

```
Look at the level  →  Turn the sun until a shaded path opens  →  Walk Dracula along the shade
        ↑                                                                    ↓
   Next level  ←  Reach the crypt door  ←  Pick up keys, slip past or bite guards, hide
```

A level is a chain of small decisions: *where do I need shade next, which way must the sun swing to put it there, and does that swing burn me where I stand?*

### 2.2 Controls (built)

The screen is split in two. Both thumbs can work at the same time.

| Input | What it does |
|---|---|
| **Left half: move stick** | Touch anywhere on the left half; a floating stick appears under the thumb. Push to walk; push further to run. Speed follows how far you push. Letting go after a run slows him down over about 0.4 s instead of stopping dead. |
| **Right half: sun stick** | **The shadows follow the thumb.** The handle waits in the bottom right corner; a touch anywhere on the right half brings it under the thumb. Slide right/left and the shadows swing the same way (the sun goes the other way, 0.2° per pixel); slide down for longer shadows, up for shorter ones (0.12° per pixel). When the thumb stops, they stop. |
| **Hide button** (bottom right) | Appears when Dracula is within 2.5 m of a free hiding spot. Tap: he walks in through the shade and hides. While hidden it reads **Leave** and counts the seconds he can stay. |
| **Fly button** (above it) | Appears while he has a bat. Lit where a ring on the ground shows a landing place, grey elsewhere. Tap: he flies there. |
| **Tap a hiding spot** | Also hides him (older way, still works on the left half). |
| **Pause** (top left) | Pause sheet: Resume, Restart, Settings, Home. |
| **Settings** | From Pause or the gear on the map: sound on or off, a slider each for music and sounds, vibration, reduced motion (no opening flight, camera shake, alert flash or sliding panels) and sun control (stick or a slider strip along the bottom). Saved at once. |
| Desktop (testing) | Click-drag to move, Q/E sun round, R/F sun height, Esc pause, F3 debug overlay. |

There is no tap-to-move: it was removed on purpose because it fought with the sticks.

### 2.3 The sun and the shade (built)

- The sun has two angles: **azimuth** (round the compass) and **elevation** (height). Each level limits both (most levels allow about ±60–75° round and roughly 20–45° up), so the sun stays a low evening sun with long shadows.
- Shade is worked out on a grid laid over the level (cells of about half a metre). A cell is shade when buildings, walls, statues, carts or villagers block the line from it to the sun.
- Dracula's path-finding only uses shaded cells, so the move stick always steers him along shade.
- **Exposure guard (only in the sun lesson, level 3):** the sun stick refuses a turn that would put Dracula into sunlight where he stands. The stick flashes red and shakes. This stops cheap deaths from a careless thumb.
- **Sun turns** are counted: one each time the sun comes to rest (held still 0.3 s, or let go) more than 4° from where the last counted turn left it, so scrubbing and coming back is free and holding the thumb down does not hide turns. Each level has a **par**; the top bar counts down from it ("4 left"). At or under par lights the first of the level's three moons (6.2); par is always at least one over the solver's fewest possible turns (`min_sun_turns`).

### 2.4 Exposure and burning (built)

- A ray test from Dracula's feet to the sun fills an **exposure meter** (the ring over his head) while he stands in light.
- Full sun burns him from empty to dead in about **1.8 seconds**, so there is always time to swing the sun back or step out. Shade heals the meter at about a third of the burn speed.
- **He can walk into the sun at any time; nothing takes the stick out of the player's hand.** But the light slows him to a walk (1.3 m/s), he smokes and throws an arm before his face, and after about 2.5 m he is ash. A strip of 2.4 m costs most of the ring. So a narrow strip is a risk one can take, and no level can be won by running to the door: each still needs the sun to be turned.
- Letting go of the stick in the shade, he stops in the shade.
- A full meter is a loss: he reels, glows from the feet up, turns to ash, and one bat escapes.

### 2.5 Movement details (built)

| Value | Number |
|---|---|
| Run speed (full push) | 7.2 m/s |
| Walk speed range (light push) | 0.8–2.7 m/s |
| Turning | Smooth spring, 90% of a 120° turn in about 0.37 s |
| In full sun | 1.3 m/s, however hard the stick is pushed; half in the sun, half as much slower |

### 2.6 Villagers (guards) (built)

| Behaviour | Value |
|---|---|
| Patrol | Walks a fixed route at 1.5 m/s, pausing 2 s at each point to look around |
| Sight | A cone 6 m long and 70° wide (shown faintly on the ground); widens ×1.8 once alerted |
| Spotting | 1.2 s of continuous sight fills his suspicion meter; twice as fast if Dracula stands in sun, half as fast in shade |
| Lantern | Within 1.8 m of the lantern, in line of sight, Dracula is seen at once |
| Chase | Runs at 3.8 m/s; catches within 1.2 m. A catch is a loss (Dracula wraps himself in his cape and bursts into bats) |
| Their shadow | A villager casts shade like a wall does: Dracula can walk in a guard's own shadow |

### 2.7 The bite (built)

- Standing behind a villager, in shade, within 1.7 m, fills a small fangs icon over his head in **0.6 s**. When it is full, Dracula bites by himself. Running into the guard's back (1.2 m) bites at once.
- The bite takes 0.8 s: he rears up, lunges, drinks, lets go. The villager faints, lies on the ground seeing nothing, and gets up after 15 s. While he lies down, his shadow lies down too.
- A guard who notices Dracula, or stepping away, cancels the bite.
- **Bat flight (built).** From level 7 on a bite also brings him a bat; it flies into the **Fly** button. At a gap of sun of up to 6 m a ring on the ground shows where he would land and the button lights up. Tap: he bursts into bats, flies over and is himself again in the shade behind it. On the way nobody can see, catch or burn him. Never more than one flight; it is kept until he uses it or dies. No level needs it: it saves a sun turn or is a short way to a drop.

### 2.8 Hiding spots (built)

- Barrels, haystacks, a covered cart and crate stacks.
- Hidden, Dracula can't be seen and can't burn.
- Most hiding spots have a time limit (5–12 s in the current levels); a timer ring shows what is left, and when it runs out he is pushed back out. This keeps hiding a stealth tool, not a permanent sun shelter.
- He can step out at any time, into the sun too. The Hide button also works from a strip of sun, if the place is close.

### 2.9 Keys and the crypt (built)

- Most levels hide 1–4 crypt keys in shade off the main route. The crypt door stays locked until all are found.
- Reaching the open crypt door wins the level: a sparkle, a short pause, then the result sheet (the three goals, blood drops, Next / Retry / Home).

### 2.10 Sun gates (built)

- A barred gate with a crystal on top. The gate stands open **only while sunlight falls on its crystal**.
- This turns the sun into a double-edged tool: you need light on the crystal and shade on your path at the same time.

### 2.11 The moving sun (built)

- In **Village Watch** the abbot's clock tower drives the sun on a schedule: it holds each angle 8 s, then moves for 3 s. The sun control is chained (shown as the Order's seal).

### 2.12 Lost bats (built)

One optional bat per level, hidden in shade off the route. Counted on the map; finding it lights the second moon of the level (6.2).

**Blood drops (built).** Three in every level: one on the way, one a few steps aside, one that needs another turn of the sun. They fly into the top bar; the best number stays on the win panel and the map. No level needs them.

### 2.13 Winning, losing and retrying (built)

| Outcome | What happens |
|---|---|
| Reach the crypt with every key | Level complete: a moon for each goal reached (6.2), next level unlocks, progress saved |
| Burned (exposure full) | Game Over sheet: Try again, Restart level, or Home |
| Caught by a villager | Same sheet |
| Try again | Restores Dracula, the sun and the guards to the moment of the last sun turn, so a mistake costs seconds, not the level |
| Lost 3 times in a row | The sheet also offers "Show me the way": the level starts again with an arrow to every place and a glove that shows every turn of the sun |
| Lost again with that help | "Skip this level": the next one opens, this one stays open without a moon |

### 2.14 Teaching (built)

- Each new idea is taught alone in a safe spot first, then tested under pressure, usually in the same level.
- A coach shows arrows and a ghost finger for each new mechanic (walk, stay in shade, turn the sun, key, crypt, guard, bite, gate, moving sun) until that level is first finished. Then it never shows again.
- No walls of text: at most one short line at a time.

---

## 3. Story and Narrative

### 3.1 Story overview

*(Built: act cards and the ending card. Planned: the opening comic.)*

**Act I — The Long Evening (old town).** He wakes in a crypt under a sun that will not set and learns to use the stolen key.

**Act II — Lanterns in the Lanes (the village).** The village is awake and on watch: patrols, lanterns, hiding spots, the moving sun near the clock tower.

**Planned Acts III–IV.** The Order's bell towers and mirrors (Act III), then the abbey and the machine itself (Act IV), where the finale turns the Heliostat until its own shadow brings the night.

**The ending.** He puts the key back the wrong way round. The sun drops behind the hills and, for the first time, the screen goes to night. He walks home down the middle of the street, untouchable, while the villagers watch. (Until the abbey levels exist, the ending is shown as a card.)

### 3.2 Characters

| Character | Role | How we see them |
|---|---|---|
| **Count Dracula** | The hero. Old, vain, tired, a little ridiculous by day. Never speaks, never harms anyone. | Fully animated 3D model: walk, run, hop, hide, bite, two death animations, a smug cape flick |
| **The villagers** | Frightened people with lanterns and pitchforks. Not villains. | Animated 3D farmer: patrol, look around, alert, run, attack, faint after a bite, lie down, get up |
| **Abbot Ilarion of the Order of the Dawn** | The antagonist. Earnest, clever, sure he is saving the valley. | Silhouette only, on act cards; his Order's banners and sunburst seal in the levels |
| **The child at the window** | The one villager who ever waved at the Count. The emotional thread of the opening and ending (planned). | Opening comic and ending only |

### 3.3 How story is told

- One illustrated act card per act, with one line of text. Tap to continue.
- One short flavour line per level, shown once.
- The world tells the rest: the castle and moon on the map, the Order's seal on the moving-sun level. Planned: Wanted posters that get less flattering each act, sundials, Order banners.
- **Never:** cutscenes, dialogue trees, voice acting, lore pop-ups, hints dressed up as story.

### 3.4 Planned: the opening comic

Eight panels before level 1 ("The Invitation"): the Count's nightly walk, a letter inviting him to the abbey, the machine catching the sun, the key wrenched loose, a tired child awake for nine bedtimes. Draft of 2026-12-11, waiting for the owner's approval; no art yet. It plays once, in place of the Act I card: two pages of four, tap to go on, Skip always visible.

Captions are the narrator's. Dracula never speaks.

**Page 1: the last night**

| # | Picture | Caption | Dracula |
|---|---|---|---|
| 1 | Wide, moonlit street. Shutters slam one after another as he strolls down the middle. | Every night for three hundred years, the Count took a walk. The shutters slammed. He took it as applause. | Chin up, a small bow to the closed shutters |
| 2 | One window still open. A small child in a nightcap waves. | All but one. He never waved back. | Looks away, straightens his collar, pleased |
| 3 | A letter in his gloved hands, sealed with a sunburst: *"Dear Count, we have built something in your honour. Come at sunset. The Abbot."* | Then came a letter. No one had ever invited him anywhere. | Holds the letter to his chest |
| 4 | The abbey at sunset. He waits in its shadow in his best cape, with flowers and a black parasol. | He arrived early. He brought flowers. | Hopeful; checks his hair in a mirror that shows nothing |

**Page 2: the day that stayed**

| # | Picture | Caption | Dracula |
|---|---|---|---|
| 5 | Splash panel. Great mirrors open on the tower and catch the setting sun. The Abbot is a black shape against the glare. The flowers are ash, the parasol is on fire. | It was not in his honour. It was a machine to stop the sun from setting. | Mouth open, flowers crumbling |
| 6 | He wrenches a brass key out of the machine. The sun lurches sideways, and the tower's shadow swings over him like a blanket. | So he left early, and took its key. Where the key turned, the sun turned. | Smoking slightly; a slow, wicked smile |
| 7 | Far end of the valley, golden light. The clock says midnight. Same window: the child slumps on the sill, wide awake, tired eyes. | That was nine bedtimes ago. Nobody in the valley has slept since. | In the shade below, looking up, not smiling |
| 8 | From behind: he stands at the mouth of a shaded lane, the key in his hand, the machine glinting on the far hill. | The Count would like his night back. | Cape flick. Button: **Begin** |

**The ending it sets up (replaces "the machine creaks to a stop")**

1. He puts the key back the wrong way round. The sun drops behind the hills.
2. All over the valley, people fall asleep where they stand. Nobody slams a shutter.
3. The same window, open. The child is asleep on the sill. He looks around to be sure nobody is watching, and waves.

Caption: *Good night.*

(The abbey isn't a level yet. Until it is, this needs a panel that gets him from The Bell Gate to the machine.)

---

## 4. Art and Visuals

### 4.1 Visual style (built)

- **Palette:** night purple, gold trim, blood-red accents; warm low evening sunlight in the levels. Five evenings follow each other on the way to the castle: gold (levels 1–3), orange (4–6), violet (7–10), mist (11–13), dark red (14–15). Lit and shaded ground must stay equally easy to tell apart in all of them.
- **Levels:** real 3D village streets seen from a fixed, angled camera that follows Dracula in portrait. Houses that would hide him fade to a see-through dither.
- **UI:** every image is a drawn file (SVG or PNG): castle, crypt doors, emblems, buttons. Titles use the Skranji font.
- **Rule:** nothing is generated at runtime (no screenshots or code-made gradients used as art). Every image is listed in `docs/asset-manifest.json` with its source and licence.

### 4.2 Characters

- Dracula: built-in-house 3D model with a cloth cloak, gloved hands, glowing eyes.
- Villager: 3D farmer with a pitchfork and lantern, re-animated in Blender with proper foot and hand placement.

### 4.3 Environments

Old-town streets (Act I) and village streets (Act II), built from merged house, wall, fence and prop meshes. Streets bend (L-bends, S-lanes, squares, alleys, dead-ends) so the camera and the shadows keep changing.

Every street has a landmark and a joke, so nobody mixes them up. Built for levels 1–6: a crooked tree with an owl and a bad Wanted poster; Dracula's cape among the washing; the watchman's hut with garlic soup; a fountain and a garlic bread shop; the locksmith's huge key, "Back in 300 years"; a gargoyle with a bird's nest on its head. Some of it moves and sounds when he passes, and in levels 4 to 15, most streets have a cat: it strolls, sits, swings its tail and blinks, and runs from him when he comes near. Guards do not notice any of this.

### 4.4 Effects and feedback (built)

| Event | Feedback |
|---|---|
| Key found | A jingle, gold sparkle, medium buzz, small camera shake; the key flies into the top bar and stays there, and at the crypt the lock falls off the door |
| Sun gate opens / shuts | Creak / clang, dust along the bars, crystal pop, shake and buzz |
| Dracula left standing 6 s | He looks at his nails, swings his cloak or yawns; any push on the stick stops it |
| A guard wonders / spots him | A big "?" jumps out of his head, "hm?" / a "!" jumps twice as high, a comic chord, red flash on the screen edges, shake, buzz (at most once per 1.2 s) |
| Hiding | The place rustles or knocks, his eyes blink out of it, music and street sound dull from inside |
| Burning | A ring over his head fills, he smokes and glows, the edges of the screen turn orange. It is the only burn sign: none in the top bar |
| Turning the sun | A light haptic tick every 6°, the stick's handle glows; when the thumb lets go, gold sparks run along a newly opened way |
| Starts to run / steps into the sun | A puff of dust / "tss", he throws an arm before his face and leans back, a little smoke, a tick |
| The street | Crows fly up before him, the lights of a house go out as he passes |
| Bite | A 0.09 s freeze-frame, shake, buzz, bite and gulp; small bats swirl round the guard, stars circle over him, then he snores |
| Bat flight | He leaps, bursts into eight gold-edged bats, a swish and wings, a medium buzz; behind the sun he lands with his cloak open |
| Crypt reached | Sparkle, the door falls shut, bats burst out, heavy buzz, then the result sheet: its moons light up one by one |

---

## 5. Audio

- **Music:** a ghostly waltz on the map, first on the piano, then on the harpsichord; tiptoeing music in the old town; plucked strings with celesta and piccolo in the villages; quieter in the levels. While a guard is after him or he burns, a plucked loop takes over. All tunes share the notes of G major with the game's own sounds.
- **Built sounds:** steps, cloak, a stone that slides as fast as the sun turns, a note for each notch of the sun, a chime when a new way opens, "tss" as he steps into the sun, a hiss that grows while he burns, a sigh when he is safe, the crypt door (creak, thud, rattle), wings and a tune at the win, a note per moon, crows, shutters, button tap, night wind; the guards' boots (heard before they are seen), "hm?", the alert chord, the snore; rustle and knock when he hides, bite and gulp, the key's jingle, the falling lock; sun gates, owl, cat, washing in the wind; on the map candles, chains and wind.
- **Planned sounds:** real voices for "hm?", the snore and a laugh, the bell of the moving sun.
- **Rule:** everything heard can also be seen, because many people play without sound. A chime never comes while the thumb still turns the sun: it would give the solution away.

---

## 6. Systems

### 6.1 Progression and save (built)

- Levels unlock in order. One level stands beside the road, the Sunrise Run: it opens with 15 moons, and no level leads on to it. Progress is saved by level **id**, not position, so reordering or adding levels never breaks a player's save.
- Saved per level: which of its three goals were ever reached (one moon each), lost bat found or not, the most blood drops found in one run. Also saved: the capes he owns and the drops paid for them, the one he wears, the days whose Daily Challenge is solved, the sun control choice, the sound toggle and the two volumes.
- A test switch (`Home.unlock_all_levels`, debug builds only) opens every level. It is off; `MapPlayTest` fails when it is on.

### 6.2 Scoring (built)

Every level has three goals; each one lights a moon. The same three pictures are on the map's sheet, in the pause and on the result sheet.

| Moon | Goal | Levels |
|---|---|---|
| 1 | Turn the sun par times at most | All but 13 |
| 1 | Burn less than half: the ring over his head has a mark there | 13 and 16 (the sun moves by itself there) |
| 2 | Find the lost bat | All |
| 3 | Nobody sees you: no guard gets to "!" | 3 and 6 to 15 |
| 3 | Burn less than half: the ring stays under 50 % | 1, 2, 4 and 5 (no guards) |
| 3 | Find all 3 drops in one run | 16 |

- A goal once reached stays, so they can be collected over several tries. Winning alone opens the next level, also with no moon.
- "Try again" goes on with the same try: having been seen or burned still counts. "Restart level" is a new one.
- Old saves keep every moon they had.

### 6.3 Economy (built)

No shop, no money, no ads. **One thing is collected for something: drops of blood.** They buy capes, only for the look:

| Cape | Drops |
|---|---|
| Night violet | nothing, he starts in it |
| Wine red | 10 |
| Opera black | 15 |
| Old gold | 20 |
| Moon silver | 25 |

- The 15 levels hold 45 drops: exactly the first three. The silver one needs the Daily Challenge, 3 drops a day (on hold, 6.3b).
- A level pays for the most drops found in one run. The map shows what he owns; moons are medals and buy nothing.
- A cape won under the old rules (moons, candles) stays his.

### 6.3b Daily Challenge (built, on hold)

Switched off since 2026-12-29 (`DailyChallenge.on`): while it is off, its notice and the silver cape do not show.

**In one line: swipe the bat to all 3 drops, he can't stop himself.** A sliding puzzle like the ice floors in Pokémon: an attic of 7 by 9 cells seen from above.

- A swipe sends him flying until a crate or the wall stops him. Sunlight through a shutter singes him: he is back where the swipe began. No time, no guards, no losing, "Start again" is always there.
- Two things make it more than crates, each on its own days: a **cobweb** catches him in the open, a **cord** turns all shutters, open ones close and closed ones open. Neither is explained in words: he sees it at the first touch.

| Day | Swipes needed | In the attic |
|---|---|---|
| Mon | 4 | crates, sunlight |
| Tue, Thu | 5, 7 | + cobwebs |
| Wed, Fri | 6, 8 | + cord |
| Sat, Sun | 9, 10 | both |

- The date picks the attic: the same for everybody, no internet, a new one for every day of a year (364). They are made and checked on the PC (`tools/make_attics.gd`): solvable from every place he can get to, no shorter way than the day asks for, impossible without the day's own trick.
- Solved: 3 drops, once a day, and the sheet says how many swipes the shortest way has. From three finished levels on; a missed day costs nothing.

### 6.4 Power-ups

None of their own. The bat flight is part of the bite (2.7). A stub exists in code (`PowerUp.gd`); nothing uses it.

---

## 7. Level Design

### 7.1 Rules every level follows

- **Proven solvable.** A solver checks every level before it ships: the crypt is reachable with every key, the level needs at least the planned number of sun turns, no single turn at the start solves it, and no step needs an exact sun angle (there is always at least ±5° of slack, and every needed sun window is at least 8° wide).
- **Guards are fair.** Every place a guard's route crosses Dracula's route has a gap in time to slip through and a hiding spot within 8 m.
- **One new thing at a time.** Each level adds at most one new idea, taught first in a safe spot.
- **Difficulty never drops** in any measure from one level to the next, except for one planned breather (Village Watch).
- Difficulty comes from gates, keys and guards, never from making the sun angle fussy.

### 7.2 The level list (built)

| # | Level | Teaches or tests | Keys | Sun turns (par) | Guards | Route (m) | Fewest sun turns | Sun gates |
|---|---|---|---|---|---|---|---|---|
| 1 | First Steps | Walk, then slide a shadow over one bright patch | 0 | 3 | 0 | 37 | 1 | 0 |
| 2 | Sunlit Street | Go round bright patches, slide a shadow over the last one | 0 | 3 | 0 | 50 | 1 | 0 |
| 3 | The Watchman | One slow guard (short sight): hide in the hay, bite him from behind | 0 | 3 | 1 | 62 | 1 | 0 |
| 4 | Around the Corner | Two corners, a sun turn at each | 0 | 4 | 0 | 66 | 2 | 0 |
| 5 | The Lost Key | First key and locked crypt | 1 | 4 | 0 | 85 | 2 | 0 |
| 6 | The Gargoyle's Watch | Key and guard together | 1 | 3 | 1 | 127 | 2 | 0 |
| 7 | Chapel Crossing | The chapel's long shadow is his bridge; the first bite brings the Fly button | 2 | 4 | 1 | 133 | 3 | 0 |
| 8 | The Wagon Gate | First sun gate: he waits behind the wagon while the light swings round | 2 | 4 | 1 | 151 | 3 | 2 |
| 9 | Rooftop Gaps | Narrow strips of sun he can cross | 3 | 6 | 1 | 200 | 5 | 2 |
| 10 | Market Square | Keys in any order, two guards | 3 | 6 | 2 | 238 | 5 | 2 |
| 11 | Village Edge | Hiding spots with short timers | 3 | 7 | 2 | 211 | 5 | 2 |
| 12 | Lantern Lane | Walk in a guard's own shadow | 3 | 8 | 2 | 211 | 6 | 3 |
| 13 | Village Watch | The sun moves by itself (breather) | – | auto | 3 | 104 | – | 0 |
| 14 | Two Watchmen | Guards on every crossing | 4 | 9 | 3 | 230 | 7 | 4 |
| 15 | The Bell Gate | Everything together (Act II finale) | 4 | 10 | 4 | 270 | 8 | 3 |
| 16 | Sunrise Run | Runs from the rising sun, no turns at all; beside the road, opens with 15 moons | 0 | – | 0 | 250 | – | 0 |

**The Sunrise Run (16).** The hills ahead keep the road in shade. The sun climbs behind them, so the light comes up the road **behind him** and chases him to the crypt. Only here the sun does not slow him down. The light always stays in sight: the farther he is ahead, the faster it comes; close behind him it slows down, so he can always get away from it. Fences open left and right in turn, and one strip of sun runs ahead along the middle of the road: he has to cross it quickly. Who stands still burns after about 8 seconds, who never stops is home after 35, with short stops after 45. The solver cannot prove a moving light, `SunriseCheck` plays the level four ways instead.

Routes grow from about 40 m in the first levels to about 270 m in The Bell Gate. Top-down maps of every level: `design/level-maps/level_maps.html`.

### 7.3 Difficulty curve

A steady ramp with one dip: levels 1–5 teach one idea each (slide a shadow, go round the light, guard and bite, corners, key); levels 6–12 add one mechanic each (sun height, gate, narrow strips of sun, two guards, timed hiding, guard shadows); level 13 is a deliberate breather with a new rule; levels 14–15 combine everything.

### 7.4 How a level is made

Levels are data, not hand-built scenes: each level is described in `tools/level_maps.py` (streets, houses, props, keys, guards and their routes, start, crypt, sun limits, par, story line). A generator writes the Godot scene, and the validator proves it. Never hand-edit a level scene.

---

## 8. Interface and UX

### 8.1 Home: the globe map (built)

- The home screen and level select are one screen: a little village planet seen from a low angle. The Night Road comes over the horizon towards you, with one candle gate per level beside it.
- Drag up/down to roll the planet. Houses, trees, graves and lamp posts stand on it like paper cut-outs; flat things (pumpkins, rocks, a cart wheel) lie on the ground. The castle rises over the horizon at the road's end.
- The moon crosses the sky as you scroll and lights the planet; bats and crows fly past.
- Gates show the level number and a tick when cleared. Candles burn at cleared gates and catch fire at the gate you choose. Locked gates are dark, chained up, and shake when tapped ("Clear the previous level to open"); the chain of a newly opened gate falls off before your eyes.
- A round sign above the bottom sheet: the wardrobe. In the top bar the drops he owns. (With the Daily Challenge: a second sign, its notice, with a dot while today's is not solved.)
- Owls sleep on dead trees by the road; now and then, or when tapped, one wakes, looks round and hoots.
- A bottom sheet shows the selected level (picture, name, the three goals, blood drops) and a big **Play** button.

### 8.2 In-level HUD (built)

| Place | Element |
|---|---|
| Top left | Pause |
| Top centre | Level number and name |
| Top right | Keys and the sun turns left ("4 left") |
| Left half | Move stick (appears under the thumb) |
| Right half | Sun stick (appears under the thumb) |
| Bottom right | Hide / Leave button (only near a hiding spot or while hidden), above it the Fly button (only with a bat) |
| Screen edges | Orange burn glow while in sun; red flash when spotted |

Menus (pause, level complete, game over, exit) are bottom sheets that slide up, reachable with one thumb. The layout respects notches and gesture bars on every phone shape.

### 8.3 Camera (built)

- A camera above and behind Dracula, angled at about 36°, following him with a smooth spring and leading slightly in the direction he walks.
- It rises gently over roofs and fades buildings that would hide him, a nearby guard or the way ahead.
- Each level opens on the crypt door, seen from the front with the level's title above it. Then a short flight back to Dracula shows the route; a tap speeds it up.

---

## 9. Technical

### 9.1 Engine and structure

- Godot 4.7.2, GDScript, Mobile renderer. Portrait, 1080×1920 base, scaled for every screen.
- One autoload (`ServiceRegistry`); game services (game, audio, save, scenes, UI, haptics) are injected, and events go through one event bus.
- Main gameplay code: `game/scenes/gameplay/shadow_run/ShadowRunFeature.gd`. Shade grid and path-finding: `ShadeGrid`. Level solver and validator: `level/LevelSolver.gd`, `LevelValidatorRunner`.

### 9.2 Performance (measured on a phone, 2026-12-10)

- Device: Snapdragon 8s Gen 3 phone. 3D is rendered at 60% resolution (UI at full resolution), with phone-specific shadow settings.
- Results: GPU 10–15 ms per frame across levels 1, 7 and 10; worst physics frame while moving 7 ms.
- **Open:** a mid-range phone is about 3× slower, so the GPU cost still needs to roughly halve to hold 30+ fps there.

### 9.3 Build

- Android APK, about 34 MB (engine 25.5 MB). Tool-only art and scratch files are excluded from the export.
- Builds are made locally; the export settings are not in git.

### 9.4 Tests

Automated checks run headless or in a window: level validator (all 15 levels), move stick, bite and gates, Hide button, menu play-test, camera, death animations, frame timing, art sheet.

---

## 10. Roadmap

The only to-do list is `CONTEXT.md`, section 9.

### 10.4 Out of scope

Multiplayer, ads, analytics, online services (a Firebase scaffold exists but is unused), camera panning (it conflicts with the move stick).

### 10.5 Open questions

| Question | Owner |
|---|---|
| Is 15 levels the right count for the first release? | Game owner |
| Opening comic: approve the script, then commission or draw art? | Game owner |
| Price model: paid, free, or free with a paid unlock? | Game owner |
| Moons: do 3 moons on every level unlock anything? | Design |

---

## Appendix A — Glossary

| Term | Meaning |
|---|---|
| Azimuth | The sun's direction round the compass |
| Elevation | The sun's height above the horizon; higher = shorter shadows |
| Exposure | How burned Dracula is; full = he turns to ash |
| Exposure guard | The rule that refuses a sun turn that would burn him where he stands |
| Par | The most sun turns that still light the first moon |
| Moons | One for each goal reached, three per level |
| Shade grid | The half-metre grid that knows which ground is in shadow |
| Sun gate | A gate that is open only while sun hits its crystal |
| Lost bat | The optional collectible in each level |
| Charm | The state of a bitten villager: lying down, seeing nothing, for 15 s |
| Attic | One puzzle of the Daily Challenge |
| Night Road | The level map's road, from village to castle |
| Heliostat | The abbot's sun-holding machine |
| Gnomon key / sun key | The stolen piece of the machine that lets Dracula turn the sun |

## Appendix B — Key numbers

| System | Value | Where in code |
|---|---|---|
| Burn from empty to dead | 1.8 s in full sun | `ShadowSensor.burn_rate` |
| Healing in shade | 32 per second (of 100) | `ShadowSensor.heal_rate` |
| Pace in full sun | 1.3 m/s, so 2.5 m to ash | `DraculaController.sun_speed` |
| Dracula run / walk | 7.2 m/s / 0.8–2.7 m/s | `DraculaController` |
| Sun stick | 0.2° per px round, 0.12° per px height | `SunJoystick` |
| Guard walk / run | 1.5 / 3.8 m/s | `VillagerController` |
| Guard sight | 6 m, 70° (×1.8 when alerted) | `VillagerController` |
| Time to be spotted | 1.2 s (×2 in sun, ×0.5 in shade) | `VillagerController.time_to_spot` |
| Lantern instant spot | 1.8 m | `VillagerController.lantern_spot_radius` |
| Catch distance | 1.2 m | `VillagerController.attack_range` |
| Bite range / fill / animation | 1.7 m (at once under 1.2 m) / 0.6 s / 0.8 s | `VillagerController`, `ShadowRunFeature`, `DraculaVisual` |
| Bitten guard down | 15 s | `VillagerController.charm_time` |
| Bat flight from level / over / speed | 7 / 6 m of sun / 8 m/s | `ShadowRunFeature.flight_from_level`, `flight_reach`, `DraculaController.flight_speed` |
| Hiding time limit | 5–12 s per spot | `HideSpot.max_hide_time` |
| Hide button range | 2.5 m | `ShadowRunFeature.hide_button_range` |
| Moving sun | Hold 8 s, move 3 s | `ShadowLevel` |
| Solver sun slack | ±5°, windows ≥ 8° | `LevelSolver` |

## Appendix C — Related documents

| Document | What it holds |
|---|---|
| `CONTEXT.md` | Hand-over notes and the full change log |
| `design/level-maps/level_maps.html` | Top-down maps of every level |

## Change Log

| Version | Date | Changes |
|---|---|---|
| 1.0 | 2026-12-15 | First full GDD, written from the playable build: 15 levels, globe map, sun stick that follows the thumb, faster movement, quicker bite, Hide button. |
| 1.1 | 2026-12-24 | The sun stick moves the shadows with the thumb and waits visibly in the corner; Dracula casts no shadow. |
| 1.2 | 2026-12-28 | Levels 1 to 5 rebuilt in a new order: slide a shadow, bright patches, guard and bite, corners, first key. Running into a guard's back bites at once. |
| 1.3 | 2026-12-28 | Sounds and reactions, comic marks over the guards, five evenings, landmarks and jokes in levels 1 to 6, gestures while he waits, a map that answers. |
| 1.4 | 2026-12-29 | Blood drops, three goals per level, landmarks and jokes in levels 7 to 15, the bat flight after a bite, help after 3 lost tries, capes and Tonight's Hunt, one burn sign. |
| 1.5 | 2026-12-29 | Simpler: a Fly button, drops buy the capes, turns count down, no more Hold the Sun, clearer win and lose sheets. The Daily Challenge (a sliding puzzle with the bat) replaces Tonight's Hunt. New music. Level 7 rebuilt round the chapel's shadow. |
| 1.6 | 2026-12-29 | He can walk into the sun: it slows and burns him, nothing stops him. The Sunrise Run (level 16). Cats stroll. The choice which thumb walks is gone. |
