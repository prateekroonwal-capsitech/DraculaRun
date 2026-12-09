# Shadow Run: Story and Direction

Date: 2026-12-09. This is a proposal, not final. It sits next to `docs/DESIGN_REVIEW.md` (mechanics critique) and `design/game-brief.md` (one-page brief). Names, acts and features below are suggestions to keep or cut.

## 1. The problem this doc solves

The game has a strong hook and almost no story. What exists today:

- The brief's pitch: *"sneak Dracula home to his crypt before the morning burns him"*.
- The README: *"Dracula must cross a sunlit village"*.
- Level names that only describe the layout ("Two Alleys", "The Narrow Gate").

Three contradictions follow, and the player will feel all of them:

1. **Why is a vampire out in daylight?** Every level starts with the sun already up. The pitch's "before the morning" doesn't match it.
2. **Why can he move the sun?** The core verb has no reason in the fiction. The dial is a UI widget, not part of the world.
3. **Why does the sun sometimes move on its own?** Level 5's auto-sun is a rule change with no in-world cause.

The level art is already a realistic evening look, but sun height goes up to 65°, which is midday, not evening. The story below answers all three questions with one idea. Each new mechanic then gets a reason to exist.

## 2. Premise: *The Sun That Will Not Set*

> The villagers of the valley have had enough of the Count. Their Abbot, **Ilarion of the Order of the Dawn**, has built a clockwork marvel on the abbey tower: **the Great Heliostat**, a ring of mirrors and gears that catches the sun and *holds it in the sky*. The valley now lives in an endless golden evening. The night is gone, and with it every hour a vampire can walk.
>
> Dracula, caught far from his castle when the machine started, wakes in a crypt with dusk that never ends. Before he fled the abbey he pulled one piece out of the Heliostat: **the Gnomon Key**, the brass pointer that steers the mirrors. It can't stop the sun, but it can **turn it**. Enough to bend the shadows and creep from crypt to crypt toward the castle, the abbey and the machine.
>
> His goal is to reach the Heliostat, put the Key back the wrong way round, and **bring the night home**.

How it answers the three questions:

| Question | Answer |
|---|---|
| Why is he out by day? | The day never ends. Being out in daylight is the setting itself. |
| Why can he turn the sun? | He holds the Gnomon Key. **The sun dial in the HUD is the Key**, drawn as a brass instrument (fits the existing golden dial ring). |
| Why does the sun move by itself? | Near the Order's **clock towers** the Heliostat takes the sun back and drives it on a schedule. That's the auto-sun and its chained dial (`SunLock`): the Key is overpowered there. |
| Why crypt doors? | They're the old family crypts across the valley: the only safe rest stops. The Night Road map is his route home. |
| Why "evening" lighting? | The Heliostat holds the sun low, at golden hour. Higher sun = the machine pulling harder (later, harsher levels). |

## 3. Tone and the hero

- **Tone: gothic storybook, dry wit, no gore.** Think a moonlit picture book, not horror. Casual mobile players, a five-minute sitting (brief).
- **Dracula never attacks anyone.** He's old, vain, tired and a little ridiculous out in the daylight. The pleasure is **outwitting** the day and the villagers, not hunting them. Keep this rule: it's what makes stealth the only answer, and it keeps the game all-ages friendly.
- **He doesn't speak.** He emotes: the existing head shake on an unreachable tap, the flinch, a smug cape flick at the crypt door. Animation is his voice.
- **The villagers aren't villains.** They're scared people with lanterns and pitchforks. The Abbot is the antagonist: earnest, clever, convinced he's saving the valley. A fair rival, not evil.
- **One running joke:** the village's *Wanted* posters of the Count, which get less flattering each act.

## 4. Structure: four acts along the Night Road

The Night Road map already runs from the village at the bottom to the castle at the top. Make the road the plot: **village → town → abbey → castle**, with the Heliostat at the abbey. Each act **introduces one mechanic tied to its place**, then tests it together with what came before (this fixes the flat difficulty curve in DESIGN_REVIEW P9).

| Act | Place | Story beat | New mechanic (teach → test) | Existing levels |
|---|---|---|---|---|
| **I. The Long Evening** | Graveyard and old town streets | He wakes in a crypt with the sun stuck in the sky. He learns to use the Key. | Turning the sun; sun height (long vs short shadows); hops | L1 *The Gargoyle*, L2 *Two Alleys*, L3 *The Narrow Gate* (renamed, see §6) |
| **II. Lanterns in the Lanes** | The village | The village is awake and on watch. Posters, patrols. | Villagers, hide spots; **villagers' shadows are shade** (follow a villager in his own shadow) | L4 *Village Edge*, L5 rebuilt (see §7) |
| **III. The Order's Bells** | Market town and clock towers | Close to the Heliostat, the Order's towers take the sun back on a schedule. | **Auto-sun zones** (clock towers) with a limited **"hold the sun"** charge of the Key; mirrors that throw light onto shade | Today's L5 auto-sun idea moves here |
| **IV. The Heliostat** | Abbey cloisters and the machine on the tower | He climbs the abbey and faces the Abbot's machine. | Mirrors you rotate; the finale: turn the Heliostat itself until its own shadow brings the night | New |

Suggested length: 8–10 levels per act at release; start with the 10-level arc from DESIGN_REVIEW I7 (acts I–II plus one level of III).

### The ending

At the top of the abbey Dracula fits the Key into the Heliostat and turns it one last time. The mirrors swing, the sun drops behind the mountains, and for the first time in the game **the screen goes to night**: moonlight, stars, his eyes glowing. He steps out into the open street and walks home down the middle of it, untouchable. The villagers, lanterns raised, just watch him go.

That closing walk is the reward the whole game sets up: the first time he can stand anywhere.

## 5. How the story is delivered (and what it must not do)

Rules: **no text walls, no runtime-made images** (project rule: all art is static SVG/PNG files).

- **Map vignettes.** Each act's stretch of the Night Road map has a drawn landmark (crypt gates, village well, clock tower, abbey). The Heliostat is visible at the top of the map from the first launch and glows: the goal is always on screen.
- **Act cards.** Between acts, one static illustrated card (SVG) with **one line** of text, e.g. *"The bells of the Order ring. The sun is not yours here."* Tap to continue. Four cards in total.
- **Level openers.** One short line per level, shown once (save a seen flag), flavour not instruction: *"The gargoyle has guarded this street for 300 years. It owes you a shadow."*
- **Environmental storytelling** inside levels (static props): Wanted posters, sundials on walls, Order banners, the Heliostat's beam visible in the sky past the backdrop castle.
- **The crypt door moment.** On reaching each crypt, Dracula's cape-flick plus the result sheet. That's the punctuation of every level.

Don't: cutscenes, dialogue trees, voice acting, lore pop-ups, solution hints dressed as story.

## 6. What to improve (story-facing)

| # | Improve | Why | Effort |
|---|---|---|---|
| 1 | **Rename levels to places, not layouts.** L1 *The Gargoyle's Watch*, L2 *Chapel Crossing*, L3 *The Wagon Gate*, L4 *Village Edge*, L5 *Lantern Lane* | Names should promise a place and a story. Today they describe a puzzle. Only `display_name` / `level_title` change: catalog **ids stay** (saves are keyed by id) | S |
| 2 | **Restyle the HUD dial as the Gnomon Key** (brass pointer on the existing ring, engraved HIGH/LOW) | The core verb becomes part of the fiction. Static SVG, no new code | S |
| 3 | **Turn the SunLock chains into the Order's seal** (bell-and-sunburst emblem over the dial) with the countdown as tolling bells | The auto-sun gets a cause and an enemy | S |
| 4 | **Stars → moons** (crescent / half / full) on the level result and map doors | It's a vampire game: the score is the night he wins back. Same data (`level_stars`) | S |
| 5 | **Rewrite the pitch and README** around *The Sun That Will Not Set* | Fixes the "before the morning" contradiction; store pitch writes itself | S |
| 6 | **Night ending + night variant of the backdrop** | The payoff of the whole game; reuses the existing environment setup (an alternate `Environment` .tres) | M |
| 7 | **Title idea:** keep *Shadow Run* as working title, test *Dracula: The Sun That Will Not Set* / *Count Shadow* | "Shadow Run" is generic and crowded on stores | S |

## 7. What to add (each with its story reason)

Ranked by value for the effort. Mechanic details live in DESIGN_REVIEW; here each one gets a place in the fiction.

1. **Lost bats (collectible, one per level).** His bats scattered when the day froze. Each sits in a shady corner off the main route. *Story:* he's gathering his household back. *System:* the optional challenge from DESIGN_REVIEW I3. *Payoff:* bats you collect unlock the **Bat Dash** power-up (a short dash across one sunlit gap), the first use of the `PowerUp.gd` stub. **S–M.**
2. **Villagers cast shade.** *Story:* the vampire follows in the shadows of the very people hunting him: the signature image of the game. **M.**
3. **Hold the Sun (a Key charge).** In auto-sun zones the Key can push back once or twice: hold the sun still for a few seconds against the bells. Makes the auto-sun level a fight, not a wait (DESIGN_REVIEW P5). **M.**
4. **Wanted posters that change** per act (static art, 3–4 versions). Cheap humour and a sense of the world reacting. **S.**
5. **Mirrors (Act III–IV).** The Order's polished bronze mirrors throw a moving beam of sun into the shade. Some can be rotated by tapping. The finale machine is the biggest mirror of all. **L.**
6. **Clouds (Act I–II optional).** Drifting cloud shadows as moving, temporary shade: "run while the cloud covers the square". **M.**
7. **Music with a story arc.** A harpsichord-and-strings theme that starts thin and stiff under the endless day and becomes a full night waltz at the ending. **M (content).**

## 8. What to remove or stop doing

| Remove | Why |
|---|---|
| **Solution hints** (L1's "rest in the statue's shadow", L3's whole route) | They kill the "aha". Replace with one flavour line (see §5). |
| **Long tutorial banners** (L4: 4 lines, L5: 6 lines) | Teach with the space and one line at a time. |
| **Auto-sun as the final level** | Move it to Act III with the bell-towers, and give the Key a push-back charge. |
| **The broken barrel section in L5** (`barrel_hide_1` hidden at y 98) and the tutorial line that still mentions barrels | Fix it or delete it. Right now the level lies to the player. |
| **Hiding that is also a sunshield with no time limit** | It makes both the sun and the villagers irrelevant (DESIGN_REVIEW P6). Keep hiding as a stealth tool. A torn-cover cart can be the exception, not the rule. |
| **The goal glow** | The story is about **him** finding the path. |
| **Midday sun heights in early levels** (up to 65°) | It contradicts the "endless evening". Keep Act I in low, long-shadow sun. Save high sun for Act IV, when the machine pulls hardest. |
| **"Shadow Run" in the store pitch as the only identity** | Generic. Lead with Dracula and the sun that won't set. |
| **README feature claims that aren't true** ("watchtower", "60 FPS" not measured on a phone) | Player-facing text should match the game. |

## 9. How story and systems connect

| Story element | Sun | Shade movement | Villagers | Hiding | Progression |
|---|---|---|---|---|---|
| Gnomon Key (dial) | **is** the sun control | +++ | + (dazzle, later) | 0 | Hold-the-Sun charge upgrades |
| Heliostat / bell towers | drives auto-sun | ++ | 0 | 0 | Act III–IV gate |
| Villagers' shadows | depends on sun angle | +++ | **are** the villagers | + | Act II mechanic |
| Lost bats | 0 | + (in hard shade) | 0 | 0 | unlock Bat Dash; moons |
| Crypts | — | — | — | — | checkpoints, map doors |

No conflicts. Every addition uses the sun or the shade, so the core verb stays at the centre.

## 10. Decisions (answered 2026-12-09)

1. **Tone:** dry-comic storybook (gothic picture book, dry wit, no gore).
2. **Abbot:** silhouette only: never seen in play; a dark figure on the act cards, his Order's banners and seal in levels.
3. **Title:** **Count Shadow**, subtitle *The Sun That Will Not Set* (player-facing text only; Godot's `config/name` stays "DraculaRun" because it names the save folder).
4. **Scope:** next milestone = Acts I–II, 10 levels, with the ending as a card. Order: Act I old town: 1 The Gargoyle's Watch (sun turn), 2 Chapel Crossing (timing), 3 The Wagon Gate (sun height), 4 Rooftop Gaps (hops), 5 Market Square (combine, plaza). Act II village: 6 Village Edge (first villager), 7 Lantern Lane (follow a villager's shadow), 8 Village Watch (auto sun + Hold the Sun), 9 Two Watchmen (two villagers + hops), 10 The Bell Gate (finale).
5. **Lost bats:** counted per level and on the map; nothing unlocks yet (Bat Dash is a later task).
6. **Art:** hand-drawn SVG code in the existing gothic style, recorded in the asset manifest as unreviewed.

## Next 3 things to build (story side)

1. **Rename the levels, rewrite the pitch/README, add one flavour line per level shown once, and remove the solution hints.** All text; one afternoon.
2. **Gnomon Key dial art, Order seal on SunLock, moons instead of stars.** Static SVG, ties the HUD to the fiction.
3. **Lost bats collectible in L1–L5** (one each, off-route) with the count on the map. That gives the story its first thread and the game its first replay goal.
