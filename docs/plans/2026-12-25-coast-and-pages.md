# The coast that moves, and pages that answer: one buildable specification

Date: 25 December 2026 (Seattle), about 19:00. Lead branch: `claude/coast-and-pages`, cut from `claude/clear-first-minute` at `5d9c5b53`.
Lanes: `claude/coast-scene` (section 3), `claude/coast-pages` (sections 4 and 4.5), `claude/coast-home` (section 8), later `claude/coast-widget` (section 5).
**Changed at 19:16 the same evening, on Roger's word: sections 4.5 and 8 win over 3.4, 4.1 and 4.2 where they differ.**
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

**One road that steepens**, for the Recovery page's card (section 4.5), 298 x 104 pt, baked by day and by night. Four first-time readers out of six saw four pictures that look alike in the tiles planned first; nobody misses a road that gets
steeper with the person standing on it.

- Light air (#E6EDF3 at the top to #F6F2E6 at the bottom), the path strip and the bank strip at the scale where the child is 22 pt tall (Home: 196), laid flat, then bent column by column to this ground line, in pt from the top: (0, 62) (74, 76)
  (149, 76) (223, 58) (298, 18), straight between, smoothed with a 21 pt moving mean. Where the bank's strip ends above the lower edge, its own lowest colour goes on.
- Today's person stands on it, a still, at x = 37.25 (Good), 111.75 (Normal), 186.25 (Low) or 260.75 (Very low): grown-up 33 pt tall, child 27, older man 31. Without a drawn figure (public build) a 9 pt dot in the page's ink blue.
- The same picture through a 46 x 46 pt window at 0.84 of its size, the standing point at (23, 34), is the Recovery card's mark in Details, in place of the wedge.
- A page's header shows the weather piece only on Energy: on the other pages readers took it for a second message.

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
- Card 1 (superseded by the one road of 3.4): four road tiles, "Good / Downhill", "Normal / Flat", "Low / Uphill", "Very low / Steep", today's ringed.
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
  compositions; it works on today's painted hill at once and shows the coast when lane 3 lands. The Recovery card's road (3.4) comes from lane 3; until then a plain stand-in of its size holds the place.
- The Energy header is made of the sky art there is (washes and pieces); with the coast, the bay under it.
- One set of blocks in `DetailBlocks.swift` for header, sentence, line, blue box, card and fold; the pages then hold only their words and data. Old blocks no page uses any more go.
- Dynamic Type to the largest size, VoiceOver order (name, headline, line, box, cards), 44 pt targets, dark appearance.

### 4.4 Proof on Linux

The words' tests; the pure parts (which advice, which next stretch, which reason line, bar heights, missing nights) in AppPresentation with tests; the UI tests' texts and identifiers updated;
type-check of the app in all configurations; a table in the hand-over of every state of each page (reading, waiting, learning, no record, sample day) with the words it shows.

### 4.5 Plain words first, science last (Roger, 25 December, 19:16)

> 点进去不要出来一些莫名其妙的数据，比如像说之前点进去的话，像什么 steady energy 就根本就看不懂是什么，然后 cloudy 和 rain 的比例啊什么的也看不懂，然后如果比如说我点 recovery 它出现个 steady 58 ms，用户根本就读不懂这些，
> 所以就是你要用简明易懂的语言，然后如果用户想进一步看的话，再列出科学数据，不要说去直接来一套莫名其妙的看似严谨的东西去吓唬用户，因为用户根本就不会想看。这个 app 设计的初衷就是用简单的图示意象来表达一些复杂的信息，然后复杂的信息除非
> 用户想看，不然的话大多数时候是放在最后优先级的。

In English: nothing inexplicable may appear after a tap ("Steady energy", the shares of cloudy and rain, "Steady, 58 ms"); plain, short language first; the scientific numbers only for whoever wants to look further, not a show of rigour that
frightens people. The app was made to say complicated things with simple pictures; the complicated part comes last.

**The rule.** Before the fold stand only: the header picture, one sentence, one short line, the blue box, at most one picture-like card, and one sentence that says what the reading is. The only units there are hours and minutes of
sleep, clock times, steps and years. **Not there:** ms, bpm, per cent, ranges, "7-night average", "heart rate variability", "baseline", line charts, axis values, a status word without a subject ("Steady", "Normal" as a headline), weather words as
data ("Clear", "Cloudy", "Rain").

**The fold** is closed when the page opens and is named "See the numbers" / 看具体数字 (in place of "How it's calculated"). In it, in this order: the method in plain words, then every number, chart, range, choice of 7, 28 and 90 nights, source and track
record that is on the page today. Nothing is lost.

| page | line under the headline | card | the sentence that says what it is |
| --- | --- | --- | --- |
| Recovery | "Better rested than usual over the last 7 nights" / "Rested about as usual …" / "Less rested than usual …" / "Much less rested than usual …" | "How rested your body is": the one road of 3.4, the four words under it in equal columns, today's in ink blue | "The steeper the road, the more rest your body needs. Short nights, stress and hard exercise make it steeper." |
| Energy | none (the header says until when: "Medium energy" now, "From 11:30 AM" "High energy") | none (the header is the picture of the rest of the day) | "This is our best guess for your energy. You slept {7h 30m} and have been awake since {6:40 AM}." With one of the two known, only that part |
| You today | "{5h 50m} asleep, usually {7h 36m}"; the steps "{4,210} steps yesterday, usually {7,900}"; the heart in words, no bpm | seven days, that day's person on each bar (grown-up 55 pt, child 42, older man 52), 12.5 pt an hour counted from 4 hours up, the bars' lower ends fading; no hours printed in them; a touch on a bar says that day in the line under it | "The person is you: a kid after a good night, old after a bad one." |
| Steps | "About {4,900} by bedtime. Your goal is {8,000}" | one plain bar towards the goal, with a mark where the day is heading | none |
| Body age | "{3} years younger than your real age, {36}" | none | one plain sentence on what moves it |

**The blue box**, where the words changed: Energy that rises later "Do the hardest thing after {11:30 AM}."; You today after a short night "Go to bed earlier tonight."

**Details:** each card is the name, the state in words, one plain line at most, and its piece of the picture. No ms, no per cent, no strip of the day's weather, no chart on a card. Energy's line says what comes next ("Low from about 5:00 PM"),
Recovery's is "Less rested than usual" and its neighbours, the steps' "About 4,900 by bedtime. Your goal is 8,000".

**Lengths of time** in English are "5h 50m", "7h" and "45 min", as American phones write them; the plan's older sections still show "5 h 50".

**The fold's first sentence** on Recovery: "Recovery is how well your body rests while you sleep."

**Read before it was built.** Two rounds with three AI-played first-time readers each, on pictures of the sample (25 December, evening). What the first round stumbled over is changed above: "below your usual" without a subject, "how rested your
heart is", "a long night", the tiles, tiny people, "5 h 50". Second round, clarity from 1 to 5: Recovery 4, 4, 4; Energy 4, 4, 4; You today 4, 3, 3; Details 3, 3, 3. Every reader could say what to do on each page, and none would open "See the
numbers", which is what the fold is for. The one road, the weather piece's absence and Details' three lines came after that round and were read in the third (4.6). **Open, for Roger:** all six felt a little insulted by "You may feel old today";
the headline stays in one catalogue key until he decides (recommended: "You may feel tired today", the drawing unchanged). Real people read it on 5 and 6 January.

A page opened from a sample day shows its stamp ("Sample day") in the header beside the name, wherever it is opened from.

### 4.6 The words after the third reading (25 December, about 21:00)

Two new readers, one at home in everyday English and one for whom it is a second language, read every page and card in every state as the app would show it. Their marks were good where the page had data
and low where it had none. What they stumbled over became six rules, and the words below follow them; they win over 4.2 and 4.5.

1. **"Your usual" is no thing anybody knows.** It is "what's normal for you", or "usually 7h 36m" beside the number. The noun stays behind "See the numbers", where the range it names is drawn.
2. **Nothing frightens.** A heart line says what commonly does it ("Stress or late meals can do that."), and "beating faster" stands only where the sleeping heart rate itself was up.
3. **An easy day beside good news gives its reason**, beginning with "But": "But you rested poorly last night, so take it easy today."
4. **What is missing says what to do**, not that something "isn't in yet": "Waiting for last night's sleep" / "If you wore your watch to bed, just wait. If not, wear it tonight."
5. **A cause has its own headline.** "No reading" was one sentence for five causes; now each says its own.
6. **The app never tells people how they feel.** "You said you're not feeling well"; "This is our best guess for your energy".

| page | state | headline | line | blue box |
| --- | --- | --- | --- | --- |
| Recovery | Good | "Your body is well rested" | "Better rested than usual over the last 7 nights" | "A good day for a hard workout or a big task." |
| | the week's average does not bear the level out | as the level | "Based on your last {7} nights" | as the level |
| | very low because of the sleeping heart rate | "Your body needs a real rest" | "Your heart has been beating faster than usual at night. Stress or late meals can do that." | "Rest today, and take it easy tomorrow." |
| | an easy day all the same | as the level | as the level | "But a few nights were hard on you, so take it easy today." and its neighbours |
| | last night not here | "Waiting for last night's sleep" | "Until then the road is dashed." | "If you wore your watch to bed, just wait. If not, wear it tonight." |
| | the first weeks | "Still learning what's normal for you" | "It takes a few weeks of nights. Until then the road is dashed." | "Wear your watch to sleep. Every night helps." |
| | time zones | "You changed time zones" | "The road is dashed until your body clock catches up." | "Nothing to do. It takes a week at most." |
| | too few nights in the week | "Not enough nights this week" | "The road is dashed until a few more nights come in." | "Wear your watch to sleep tonight." |
| | a night the watch hardly caught | "Your watch caught too little of last night" | "The road is dashed until a new night comes in." | the same |
| | nothing for a day and a half | "No sleep data for over a day" | the same | the same |
| Energy | falls later | "{Medium} energy now" | none | "Do what matters before {5:00 PM}, then take it easy." |
| | an easy day | as the hour | none | "Your body still needs rest today. If something matters, do it now." |
| | nothing to go by | "We can't tell your energy yet" | "We need last night's sleep, or your own answer." | "Tap “How do you feel?”, and it shows here." (the button is on the page, under the box) |
| You today | a night the heart did not rest | "You rested poorly. You may feel old today" | "Your heart rested less than usual last night. Stress or a late meal can do that." | "Take it easy today. Eat early and wind down tonight." |
| | yesterday's steps | "You moved less yesterday. You may feel old today" | "{4,210} steps yesterday, usually {7,900}" | "Take an easy walk today." |
| | unwell | "You said you're not feeling well. Rest today" | none | "When you feel better, say so in “How do you feel?”." |
| | time zones | "You changed time zones. You look as usual for now" | none | "Nothing to do. It takes a week at most." |
| Steps | a walk | "{1,720} steps so far" | "About {4,900} by bedtime. Your goal is {8,000}" | "Take a {25}-min walk. That adds about {2,500} steps." or "… and you'll reach your goal." |
| | late, over the time for a walk | the same | the same | "It's late, so leave it for today. Tomorrow starts fresh." |

- **One number for one thing.** Hours and steps stand in You today's line only where they agree with the headline (more after "You moved more", less after "You moved less"); the usual heart rate on Recovery and on You today is one
  (`HomeReadoutsModel.heartNights`, the 35 nights before last night).
- **The walk says what it adds**, 100 steps a minute, not a new total for the day: "That brings today to about 8,300 steps" was believed by neither reader.
- Checked against the code before it was written: the pause for travel is one day for each time zone, seven at most; "over a day" is 36 hours; the person is drawn as usual while the night is on its way, so no line calls him an outline.

**Later the same night** another reader walked every combination of the pages (31,850) and found boxes that contradicted Home, each other or the person. What changed, decided by the lead; the order in which the day's calls
outweigh each other is a table in [the lane's note](../handoffs/coast-pages.md#what-the-day-asks-for-daycall):

| page | state | headline | line | blue box |
| --- | --- | --- | --- | --- |
| every page | the person's mark "not feeling well" is on | the page's own; You today "You said you're not feeling well. Rest today" | the page's own | "You said you're not feeling well. Rest today."; You today "When you feel better, say so in “How do you feel?”." |
| | from 8 PM, Home's bedtime is past | the page's own | the page's own | "It's past {10:45 PM}. Go to bed now." |
| Recovery | an old look after a short or a late night | as the level | as the level | "But today may not be your best day, so take it easy." |
| | from 8 PM, and Home says nothing about the night | as the level | as the level | "Go to bed on time tonight to keep it that way." |
| Energy | the person's answer says another word than the forecast | by the answer | "From your answer at {9:10 AM}. The sky shows our guess: high." | by the answer, without a time |
| | the person's answer is high, and a very low recovery holds the person in the picture back | by the answer (until then "Medium energy now") | as above | "Your body still needs rest today. If something matters, do it now." |
| | from 8 PM, and Home says nothing about the night | as the hour | none | "Do what matters first, then take it easy."; low "Keep to easy tasks, or rest." |
| You today | the mark just taken back | "You feel better. You may still feel old today" | none | "Take it easy today, and go to bed earlier tonight." |
| | an old look, from 8 PM | as the look | as the look | "Go to bed earlier tonight."; after few steps "Take an easy walk tomorrow." |
| Steps | the day is heading for the end of our projection (10,000; 8,000 from sixty) | the same | "Your goal is {8,000}" | "You're on track for your goal. Just carry on." |

### 4.8 The end of a focus session (lane `claude/coast-focus-end`, 25 December)

The rule of 4.5 had not reached the end of a focus session: the sheet opened on "Heart rate +6 bpm, Over your usual" and "After walks ≤ 5 min, Back to usual", and the Lock Screen said "Sat 95 min, HR a bit high, fast drop after walks". Focus is not
the main feature, so what changed is one sentence and one row the pages already have: no new screen, no new layout.

**What it says.** One sentence, made in one place (`FocusCostCalculator.sentence`, FocusSession 3.3.0) and the same on the end sheet, on the Lock Screen and the Dynamic Island, and in the Shortcuts reply. Lengths are those of 4.5, with a no-break space
inside, so that none breaks over two lines.

| session | English | Chinese |
| --- | --- | --- |
| reading: the reading minutes, the walks not in them | "You focused for {1h 35m}" | "专注了 {1 小时 35 分}" |
| exercise: from start to end | "You worked out for {45 min}" | "运动了 {45 分钟}" |
| under one minute | none; the Shortcuts reply is "Focus ended" | none; "专注结束" |

**The sheet.** The card opens with the sentence as its headline, then the question, the five faces and Skip (or OK), as before. Under the card stands the closed row "See the numbers". In it, first: "We compare your heart rate in this session with what's
normal for you when you sit still." Then rows, a name and its value:

| row | value | under the value |
| --- | --- | --- |
| "Focused" | "{1h 35m}" | "In {4} stretches", "In one stretch" |
| "Heart rate" | "{+8} bpm" | "Higher than what's normal for you", "About what's normal for you" |
| "Back to normal after a walk" | "{5} min or less", "{7 min}", "{12} min or more"; "No walk yet", "Walk not finished", "Too soon to tell" | none |
| "Worked out" | "{48 min}" | "Ended on its own", "Ended by you", "Stopped at the time limit" |

Without a heart rate the length is the only fact, and the sentence has said it: no row.

- **Rows, not the three columns of before:** a column is 90 pt wide on the smallest phone, too narrow for "5 min or less" and "Higher than what's normal for you"; that is where the signs and the clipped words came from.
- **In sight when the sheet opens**, by arithmetic with the app's own fonts: header 64 pt, card 240, gap 12 and row 50 make 366 pt, of 480 on a 375 × 667 pt phone and 629 on a 402 × 874 one.
- **What went:** the clauses about the heart and the walks with the limits only they used, the sentence's length budget, `SessionFactsRow`, and the redaction on the Lock Screen and in the Dynamic Island. That held back what the sentence said about the
  heart, and it says nothing about it now. The sheet stays private: the numbers are in it.
- **What stayed:** the four measures of spec 10.5 are computed, stored and exported as they were (the row shows three; the heart rate's rise over the session was never on the sheet), and the activity's field is still named `costSentence`.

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

## 8. Home as it was (lane `claude/coast-home`; Roger, 25 December, 19:16)

> 然后主页那个 rested usual workout 这几个按键不需要，就是主页要保持清晰，像原来的一样，只是说你点进那些解释要易读一点，你懂我的意思吗？

In English: the buttons Rested, Usual and Worn out are not needed; Home has to stay as clear as it was; only the explanations behind a tap have to become easier to read.

### 8.1 What stands on it

The scene Home of `e3243a37` (`docs/ui-screenshots/home-scene-goDownhill_en_light_default.png` and its neighbours there): the date, Details and Settings; the day's sentence; the picture; the grabber; the foot card with two buttons. Nothing else.

| | as it was (`e3243a37`) | the clarity pass | now |
| --- | --- | --- | --- |
| foot card | two buttons | a row of three cells (Energy now, 7-night recovery, Last night) over the two buttons | **two buttons** |
| under the headline | nothing | a hint until the first touch, or the fact behind an answer | **nothing** |
| caption under the grabber | "Swipe up for the Notebook", three openings | none | **"Tap the road, the sky or the person" / 点一点路、天空或小人**, until the picture has been touched once, on the own Home for one day at most (`SceneTouchHint`'s rule) |
| a touch on the sky's piece, the person | opens the page | answers in the headline, the second opens | **opens the page** |
| a touch on the road | nothing | answers, the second opens | **opens Recovery** |
| a touch on the headline | nothing | the fact, then a page | **nothing** (setup and trial prompts as ever) |
| first screen of a fresh install | a tour of six pages | the sample day with three choices | **the sample day, one day, without choices** |

On a morning without an energy reading nothing is painted in the sky, and a touch on the place its piece would have opens Energy all the same. With body age off the person has no page, and the road he stands on answers.

What stays from the clarity pass and after it, because Roger asked for it or said yes to it: one straight road (D-UI-26), the coast (D-UI-27), "Focus 40 min" with its timer, the word "Details" where the page icon was, the sample day in place of blank paper, a
focus session's words and row, a headline on every day.

### 8.2 The sample day

One day is drawn, Rested (the child, an easy downhill road, sun). Its stamp stands where the date does.

- **First screen:** headline "One picture of how your body is doing", line "Drawn from your Apple Watch every morning.", the caption of 8.1 at its place over the foot card (there is no grabber here), the buttons "Use my data" and "Look around first". A touch on the road,
  the sky or the person opens that reading's page with the sample's values, stamped, and closing it leads back here.
- **Home before Health was asked for:** the day's own sentence; "Use my data" alone in the foot card, across its width; Details, Settings and the pages as on Home.
- **Home while the own day is on its way:** the status sentence with its rule or link; Home's two buttons.
- **"How it works" in Settings keeps the three choices** (Rested, Usual, Worn out) with "Close": it is not Home, whoever opens it wants to know, and the videos film the three days there.

### 8.3 What goes, and where the rest leads

- Whatever only the row of cells and the answers in the headline used goes, with its words and tests: the key row and its fit, the answer's clock, the touch marks in the picture (`SceneHighlight`). What the pages' headlines are made of stays (`SceneAnswer` and its
  neighbours, lane `claude/coast-pages`), and so does the headline of a day without advice.
- **The widget** is not changed. Its second touch, which opened the app on the answered part, now opens that part's page.
- **VoiceOver:** the picture's element has three actions, named after the pages, in place of the row's buttons.
- The papers that quote the screens follow: `docs/release/launch-shot-list.md`, `public-test.md`, `pilot-tester-guide.md`, `docs/field-validation.md` item 84, and the methods page where it tells of cells or of a second touch.

### 8.4 Proof on Linux

Tests of the pure parts (what stands on Home in every state, where the caption stands and when it goes, that a touch on each part names its page, that the caption never lies over the person or the foot card on any phone and at any text size); the UI tests rewritten to the
new behaviour; type-check of the app and the UI tests in all configurations.
