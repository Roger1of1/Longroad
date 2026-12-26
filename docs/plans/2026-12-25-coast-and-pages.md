# The coast that moves, and pages that answer: one buildable specification

Date: 25 December 2026 (Seattle), about 19:00. Lead branch: `claude/coast-and-pages`, cut from `claude/clear-first-minute` at `5d9c5b53`.
Lanes: `claude/coast-scene` (section 3), `claude/coast-pages` (section 4), later `claude/coast-widget` (section 5).
**Roger said yes on 25 December, about 19:12 Seattle: "海边和新页面放进 app"** (the coast and the new pages go into the app), after the video and the sample page, to a question that named the
AI-made distance (D-UI-27, D-UI-28). The lanes join `claude/clear-first-minute` when they are complete and checked. Freeze: 8 January.

## 1. Where this comes from

Roger, 25 December 2026, about 18:09 Seattle, on the sample page of the clear first minute:

> 我要改的不是主页 AI， 而是用户点进 UI 之后的理解程度，然后包括我之前我记得我优化了一下那个背景，就是显得更加精致，而且仍然能用，而不是像现在这种毛坯房，而且那个背景
> 也能往后移动，不会显得人在原地踏步。你去 GitHub 找一下，就是不要把我以前其他 agent 更新的全都忽略了。

In English: what he wants changed is how well people understand **after they tap into the UI**; the background he had refined before, which **moves backward so the person
does not seem to walk on the spot**, belongs in the app in place of the bare one; it is on GitHub, and work his other agents did must not be ignored.

- **The background** is on `codex/recommended-coastal-walk` (`422abec0` and `a07aa0f2`, 14 December): `examples/coastal-walk/`, a bay with a lighthouse, dunes, a sand
  path and grass in front, each moving at its own speed with the steps. Only that branch's three characters had been taken. On 16 December the lead session answered "in
  place, no scrolling road" for him ([v4-integration.md](../handoffs/v4-integration.md), the first of the "Choices made without Roger"). That answer is withdrawn.
- **The pages** were measured with readers who saw only screenshots (12 AI readers in four rounds, three personas: 52 without jargon, a 20-year-old student, a busy
  34-year-old; own clarity 1 to 5). Of the pages as they are on `claude/clear-first-minute`, nobody could say from Recovery what to do today. Of the last round everybody
  could. Recovery 2.7 to 3.7, You today 3.3 to 4.3, Energy 4 to 4.5. These are not people: the phone test of 5 and 6 January decides.

What he has been shown: a one-minute video and a sample page he can tap (private). The sample's painter and pages are kept in
[ui-mocks/coast/](../specs/ui-mocks/coast/README.md) with pictures; **where this plan and the sample differ, this plan wins; where the plan is silent, the sample is the
design.**

## 2. Rules every lane keeps

1. The pictures are what he saw. Do not redesign, add layers, notes, badges or second lines (D-UI-22, D-UI-23). No words over the person, on any page.
2. **Release, the classic Home, the onboarding example, the Lock Screen and the Home Screen widgets draw exactly as before** (section 5 changes the widgets later). The coast
   and the 30-a-second walks are Internal, Beta and Debug resources, as `App/DrawnHome` is; a page's header falls back to today's painted hill and the illustrator's figure
   where the coast or the drawn frames are not in the bundle.
3. No engine output changes, no stored data changes, no replay. SceneRendering's version goes up; AgeEngine 3.8.0, SceneEngine 3.15.0 and the rest stay.
4. At most 30 pictures a second. Reduce Motion, critical heat, a sheet over the picture and the background pause everything, as today's clock already does.
5. English first, every key also in Simplified Chinese. American English. On You today never "age", "younger" or "older"; "hill" or "road", never "slope"; "Tap";
   "figure" never for the person.
6. No third-party package. No new drawing, no paid generation.
7. Update `docs/progress.md` only through the lead (the lead writes it when lanes join); each lane keeps its own hand-over note with a "State" section, updated in every
   commit: `docs/handoffs/coast-scene.md`, `docs/handoffs/coast-pages.md`.
8. Commit small, push the own lane branch after every commit. Never push another branch, never `main`, never `codex/...`, never `claude/sleepy-meitner-fcf9up`, never
   `claude/clear-first-minute`.

## 3. The coast (lane `claude/coast-scene`)

### 3.1 What stands where

Back to front, all in one picture, on the scene Home and in the pages' headers:

1. **The bay**: the plate with its own sky, the far hills, the lighthouse and the water. Level whatever the road does. Mirrored where it ends, so it never runs out.
2. **The sky's piece** (sun, cloud, rain, moon) with its own life, where it stands today.
3. **The dunes**, leaning 0.4 of the road's slope.
4. **The path**, the sand road he walks on, leaning with the road.
5. His pool of shadow, then **the person**, as today.
6. **The bank**, the grass in front of his feet, leaning with the road.

The pencil line and the washed hill are gone where the coast is drawn. The path's walking line is today's ground line, so `PlaceholderLayout`, `SceneGeometry`, the touch map,
the text column and every clearance stay as they are (D-UI-26 holds: one straight road from edge to edge).

Measures, in the picture's own units (1 unit = 0.874 pt on the 402 x 874 pt Home, where the child stands 196 pt; everywhere else in proportion to the child's drawn height):

| layer | art (source file) | length x depth | top edge from the walking line | speed (road = 1) | lean (road = 1) |
| --- | --- | --- | --- | --- | --- |
| bay | `bay.jpg` 2172 x 724 | 2571 x 857 | its top is the picture's top on Home; elsewhere 737 units over the walking line | 0.061 | 0 |
| dunes | `dunes.png` 1934 x 296 | 967 x 148 | -168 | 0.29 | 0.4 |
| path | `path.png` 2760 x 264 | 1380 x 132 | -61 | 1 | 1 |
| bank | `bank.png` 3094 x 600 | 1547 x 300 | -18 | 1.18 | 1 |

Lean is a shear about the point he stands on (vertical edges stay vertical), as the drawings of him are bent for the road. Under the dunes and the bank the strip's own lowest
colour runs on down, so that no gap opens where the road falls away. At rest and at the start the lighthouse stands at 0.84 of Home's width.

### 3.2 It moves with his steps

- **The road moves by exactly what his planted shoe covers.** Each clip in `App/DrawnHome/drawn-home.json` gets `road`: for each of its drawings, the ground covered until the
  next one, in the clip's pixels; 0 where he stands; none for seats and stands. The road's distance follows the drawing on screen, not a speed: shoe and road can never part.
- **The walks play at 30 drawings a second** (the packs in `tools/widget-bake` hold 30; the app has every second one). At 15 a second the road would move in steps or slide
  under him. Measured ground: child 17.4 pack pixels a drawing, about 184 pt a second on Home; grown-up 15.6, 165; older man 7.9, 80.
- **Continuous through every change**: walk to stop to seat, rise to start to walk, one walk to another (a dissolve moves by the mix of both). Nothing jumps when a clip
  changes, a loop wraps, a minute's schedule tick arrives or the day's snapshot changes. After time away the road simply goes on from where it is.
- **He stops, the road stops with him** (the focus button). A seat, a stand, a yawn: the coast is still.
- **The child on the coast walks** (`child.walk` first, before `child.walkStopStretch`): the other agent's advice in that branch's MOTION.md, "Use the walk for travel and reserve
  the stop for a cue". A run covers the ground of its own planted feet, evenly through the air.
- The kept memory for decoded frames goes up so that each walk stays decoded whole after its first pass (the grown-up's 30 are 28.6 MB; the older man's 45 more). State the
  number and why.
- Reduce Motion and every still: the coast at rest, nothing moves.

### 3.3 Light

- By day three lights, as the sample has them (`LIGHT` in its painter): clear, the art as painted; cloudy, cooler and grayer; rain, grayer still. Baked, not filtered at run time.
- Night and dusk by the rule that exists (D-UI-17, `SceneDaylight`): a night set of the same four layers, the night falling from the top over the bay, the strips by the night's
  share, the twilight's glow over everything. The night must look like the night the app has today (`watercolor-sky-*-dark.png`, `watercolor-hill-dark.png`), not a gray filter.
- The words on the sky keep at least 4.5 : 1 in every light at every hour, measured on the baked art (small words were 4.21 in rain with the first ink; `#3f4758` holds).
- **What is not known yet stays unpainted.** A full sketch (first run, nothing painted): pencil on the page, as today, no coast. No recovery reading yet (dashed ground): the
  coast is there, but its path, dunes and grass stand pale and level, with the dashed pencil line on the walking line. No energy reading (empty sky): the bay stands pale, without
  a piece. So a new person's first weeks are not bare either, and the picture still says what is missing.

### 3.4 Small pictures of it

- The foot card's road mark (`SceneKeyRow`): grass with a sand band at the day's lean, in place of the brown wedge.
- Four road tiles for the Recovery page (section 4.3), 72 x 54 pt: the path and the grass at each lean against light air. Baked stills.
- When the road answers a touch, the path brightens (the sample's `mark`), in place of the thicker pencil line.

### 3.5 Where the parts live

- `tools/coast/`: `source/` (the four files of `examples/coastal-walk/Journey/` from `a07aa0f2`, unchanged, with a `PROVENANCE.md`: where they come from, that the bay is
  AI-made, that the image tool and its terms are not recorded in that branch, and that Roger's yes is needed); `bake.py bake | check` writes `App/Coast/` (WebP, `coast.json`
  with the measures); deterministic for one libwebp, `check` compares pictures. Total at most 5 MB.
- `App/Coast/`: resources of Debug, Internal and Beta; excluded from Release by name; `tools/check-release-harness.sh` refuses it there and requires it in the other two, as it
  does for `drawn-home*`.
- `Sources/SceneRendering`: a pure layout (which strip where, how far shifted, leaned, mirrored; Foundation and CoreGraphics only, tested on Linux) apart from the view that draws
  it; a public `SceneCoast` loaded like `SceneFigureFrames`, handed in through the environment (`sceneCoast`), nil everywhere but on the scene Home and the pages' headers.
- `tools/drawn-home/pack.py`: 30 a second for the walks and runs, `road` for every clip, and the tool that measures it (the lead's scripts for the sample are a start:
  follow the planted shoe from drawing to drawing, then a smooth fit). `check` holds the numbers against the pictures.

### 3.6 Proof on Linux

There is no simulator here. So: a probe that takes the real Swift layout's numbers for a list of cases (three ages, four leans, three weathers, day, dusk and night, the two
small phones and the large one, unknown road, unknown sky, header sizes) and composes the real baked art and frames with them into pictures, which the lane looks at; tests that the
planted shoe keeps its place on the road to 1 pt over each stance (the older man's cane excepted: say what it does), that no seam, gap or bare corner shows at any distance, that
distance never jumps through changes; the whole fast suite; the type-check of the app and the widget in all configurations.

## 4. Pages that answer (lane `claude/coast-pages`)

### 4.1 One order for every page

1. **The part that was touched, close up and alive**: a header picture about 196 pt tall, the page's name top left and the close button top right on it, running out into the
   paper at its foot. Recovery and Steps: the road with him on it. You today: him, from the knees up. Energy: the rest of the day's sky, one stretch beside the next.
2. **The answer, as a sentence**, in the headline.
3. **The number beside the usual**, one line.
4. **What to do with it**, a blue box. Never missing where there is a reading.
5. **The picture's own scale or the last nights**, a card.
6. **"How it's calculated"**, folded: the method and every number that is there today and is not named above. Nothing is lost, it moves down.

### 4.2 Words

English is the source. `{…}` is data. Home's answer to the first touch and the page's headline say the same thing.

**Recovery** (touch the road)

| level | headline | blue box |
| --- | --- | --- |
| Good | Your body is well rested | A good day for something demanding. |
| Normal | Your body is rested as usual | A normal day. Do what you planned. |
| Low | Your body needs more rest | Take it easy today. Leave hard exercise for another day. |
| Very low | Your body needs a real rest | Rest today, and keep tomorrow light. |

- Line: "Recovery {12}% below your usual, last 7 nights" (above; "about your usual, last 7 nights").
- Card 1: four road tiles, "Good / Downhill", "Normal / Flat", "Low / Uphill", "Very low / Steep", today's ringed.
- Card 2: "Recovery, night by night": 7 points against the band "Your usual", the last one "Last night" (each point is the 7-night average, as today's chart; no value printed at the
  points). Under it: "Recovery is how rested your heart is while you sleep. Short nights, stress and hard exercise pull it down. It isn't a health check." The choice of 28 and
  90 nights goes into the fold with the full chart.
- Fold: "While you sleep, your watch measures the small changes in time between heartbeats (heart rate variability). A relaxed heart changes more. We compare your last 7 nights with
  your own past 4 weeks. The road only changes after a clear, lasting shift, so it won't flip day to day." Then today's rows: the 7-night average in ms, the usual range, sleeping
  heart rate, the conclusion line where there is one, the chart with 7 / 28 / 90, the sources.

**Energy** (touch the sky)

- Header: up to three stretches of the rest of the day, each in its own light: "Now", "From {11:30 AM}", "From {8:30 PM}" over High / Medium / Low.
- Headline "Medium energy now"; line "Until about {11:30 AM}".
- Blue box, by what comes next: high now "Do the hardest thing before {5:00 PM}."; rising "Save the hardest thing for after {11:30 AM}."; falling "Do what matters before {time}, then keep
  it light."; low "Keep to easy tasks until about {time}, or rest." Without a time (none later today): "Do the hardest thing now." / "Keep to easy tasks, or rest."
- Card "What it comes from": "Slept {7 h 30}, usually {7 h 36}" with a bar and a mark at the usual; "Awake since {6:40 AM}".
- Fold: today's method text and the forecast's track record.

**You today** (touch the person)

- Headline: the reason, then the look: "You slept less. You may feel old today", "You slept longer. You may feel like a kid today", "You slept as usual. You're your usual self". The other
  reasons keep their own first sentence (`detail.figureAge.day.*`) with the same second one: old "You may feel old today", middle "You're your usual self", child "You may feel like a
  kid today". Unwell and travelling keep their own.
- Line: "{5 h 50} asleep, usually {7 h 36}" when sleep is the reason; the heart's or the steps' own numbers when they are.
- Blue box: old "Go to bed earlier tonight, and tomorrow you could be yourself again."; middle "Sleep a little longer tonight, and tomorrow you could be the kid."; child "A good day for the
  harder things."
- Card "How long you slept" with the key "- - Your usual": seven bars (hours of the last seven nights, `MetricID.sleepDuration`) with the hours inside, a dashed line at the usual,
  and on each bar that day's person, whole (the kid mid-stride, the grown-up standing, the older man with his cane), today's bar dark. Under it "A long night makes you a kid. A short
  one makes you old."; touching a bar puts that day's reason there ("Thursday: you slept less"). A night without a record: no bar, the person only if the day has a look.
- Fold: "Your heart while you slept counts most, then how long you slept, then yesterday's steps. Each is compared with your own usual, never with your birthday or other people. It's set each
  morning and kept all day. Body age is something else: it moves over months." with the three rows (heart rate asleep, slept, steps yesterday, each "usually …"). The weights are 0.45, 0.35, 0.20.

**Steps**

- Header: the road with him. Headline "{1,720} steps so far"; line "On pace for about {4,900}, goal {8,000}"; blue box, on a day whose advice is a walk: "Take a 25-min walk. That brings today to about
  {8,300} steps."; the day's curve; fold.

**Everywhere**: "How it's calculated" in place of "How it's figured". **Home**: the hint before the first touch is the key to the picture, one line: "Road: recovery. Sky: energy. You: last night. Tap
one". The hill's answers begin with the way it leans, one clause: "Uphill: your body needs more rest" (never "Uphill:" alone on a line: break after a full stop or a comma, not after a colon).
**Details**: the cards say the same names and use the picture's pieces.

Body age keeps its page (one number, by our formula) and gets the order of 4.1 without a header picture.

### 4.3 What it is built with

- The header is `SceneView` itself in a close-up composition (new cases of `SceneComposition`, `SceneLayoutMetrics`), so the same clock, frames, light and coast draw it. This lane adds the
  compositions; it works on today's painted hill at once and shows the coast when lane 3 lands. The tiles come from lane 3; until then the four line marks stand in their place.
- The Energy header is made of the sky art there is (washes and pieces); with the coast, the bay under it.
- One set of blocks in `DetailBlocks.swift` for header, sentence, line, blue box, card and fold; the pages then hold only their words and data. Old blocks no page uses any more go.
- Dynamic Type to the largest size, VoiceOver order (name, headline, line, box, cards), 44 pt targets, dark appearance.

### 4.4 Proof on Linux

The words' tests; the pure parts (which advice, which next stretch, which reason line, bar heights, missing nights) in AppPresentation with tests; the UI tests' texts and identifiers updated;
type-check of the app in all configurations; a table in the hand-over of every state of each page (reading, waiting, learning, no record, sample day) with the words it shows.

## 5. The widget (lane `claude/coast-widget`, after section 3)

1. First the coast as a still picture behind him in both sizes, small art, within the extension's memory limit.
2. Then the moving ground, the way the other agent planned it: path, dunes and grass as timer glyphs of their own, each strip's length equal to its travel in one loop so that it closes, bent for the
   road like the person. Budget: about 3.6 MB on top of 20,129,856 of 25,000,000 bytes. The lighthouse stays fixed.
3. Whether the system plays it evenly can only be seen on the phone. If it does not, the still coast stays.

## 6. Order

| when (Seattle) | what |
| --- | --- |
| 25 to 26 December | sections 3 and 4 side by side; the lead joins them on `claude/coast-and-pages` and reviews the pictures |
| 26 December (Roger's yes is given) | join to `claude/clear-first-minute`, new hash to the main line for its Mac round |
| 27 to 30 December | section 5; what the Mac's pictures show |
| 5 and 6 January | the phone test with strangers |
| 8 January | freeze |

## 7. For Roger

1. Yes or no to the video (the coast and the pages). **Yes, 25 December, about 19:12.**
2. **The bay is an AI-made picture.** The project's rule allowed AI imagery for the figure's animation only (D-UI-21). His yes includes this (D-UI-27). **Still open:** the image tool's name
   and terms are not recorded in that branch; until they are, the picture's papers say so.
3. Known and left as it is: readers find turning into an old person after one short night a little odd. The words soften it ("You may feel old today"); the idea stays, and the phone test watches it.
