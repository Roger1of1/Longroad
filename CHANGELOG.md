# 变更记录

按阶段记 `main` 上的合入。逐任务的结论、裁定与回放数字见各阶段计划（[docs/plans/](docs/plans/)）与 [docs/replay-results.md](docs/replay-results.md)；
完整历史：`git log --first-parent main`。引擎版本号见各包的 `version` 常量。

**Changed outputs (since 1 November 2026; TS-5 in the
[backend and prediction research](docs/research/2026-11-01-backend-and-prediction-research.md)).** Each entry ends with a "Changed
outputs" list, modelled on scikit-learn's "Changed models" section
([scikit-learn 1.3 notes](https://scikit-learn.org/stable/_sources/whats_new/v1.3.rst.txt)), so the version-bump rule can be
audited here. One line per versioned output that moved in the change set: an engine (`ModelEngine.version` and the others), a shadow
candidate, an analysis or a record version. Each line gives the old and new version and the commit, what output changed and why,
which fingerprint or golden tests moved, and whether replay numbers move. A new versioned output gets a line too, and so does a
change of stored bytes without a bump. Write "None" when nothing moved. The line goes in with the bump, in the same commit
(CONTRIBUTING.md, "引擎与契约"). Entries before 31 October 2026 have no list.

## Not yet in `main` · the work branch `claude/sleepy-meitner-fcf9up` after #6 (`515231d2`)

Waits for a green Mac round and Roger's approval. Details: [docs/progress.md](docs/progress.md).

- A clear first minute (from 24 December 2026; Roger: after using the app people have no idea what it is about; D-UI-25 to
  D-UI-33; the plans of [24](docs/plans/2026-12-24-clear-first-minute.md), [25](docs/plans/2026-12-25-coast-and-pages.md) and [26 December](docs/plans/2026-12-26-picture-alone-and-living-widget.md)). Being built on `claude/clear-first-minute`, which is not
  merged into the work branch yet. In it so far:
  - **the App Store build is the Beta plus the purchase, and nothing else differs** (28 December 2026; Roger: "测试版总是要放到正式版上的，这是不用商量的"; D-UI-34; `claude/release-is-beta`). Release has
    the scene Home, the drawn person, the coast, the sample day as its first screen and the living widget; where an entry below says "Internal and Beta" or "the public build is unchanged", that ended on this
    day. `LONGROAD_FREE` says only that a build has no purchase, a test holds the two builds alike, and the classic Home is compiled in DEBUG alone. When the trial has ended and nothing is bought, the person on
    the Home Screen sits and waits as on a day without data, and VoiceOver says where to unlock. The app grows by about 94 MB (the drawings and their fonts). No engine
    output moves;
  - body age opens at once, as one number and one sentence, on its page, the Notebook's card, the classic Home's entry and the
    sample: "By our formula, your body age is 33", "3 years younger than your real age, 36". Gone: the veil and the tap that
    lifted it, the likely range, "on par with your peers", the four calibration checks. Without a number it says what it takes
    (a birthday and a sex in Health, a week of nights with the watch, or a recent cardio fitness reading). The chart is one line beside
    the real age. The number stands under its week ("Week of Dec 21"), and in a new formula's first week the line under it says why it
    may have jumped;
  - a body-age formula that is less cautious (AgeEngine 3.8.0; Roger's yes on 25 December 2026; the two tables are in
    [lane B's note](docs/reviews/2026-12-25-clear-age-engine.md), which also has the way back). One factor per signal for how well a
    watch reading stands for the true value instead of two judgements and an age factor; cardio fitness compared with typical people
    in the United States (FRIEND) instead of fit Norwegians (HUNT); a fitness reading counts for 90 days instead of 28. The first
    number comes after 7 nights and one fitness reading, on that day, marked "Early"; without a fitness reading there is no number,
    where the app used to give nearly everyone their own age back. No body age under 18;
  - one switch in Settings, "Show body age", over the two stored preferences;
  - he is never painted pale (his fade followed the width of the body-age range);
  - the first launch of the test builds is the picture itself, on a sample day: "One picture of how your body is doing", and a touch
    on the road, the sky or the person opens that page of the sample. "Use my data" asks for Apple Health; "Look around first" asks for
    nothing, that day or at a later launch. The page stays on Home until the person's own first picture, with one honest line about when
    that comes ("No nights found yet" with "What do I need?" where there is nothing to draw from). "How it works" in Settings opens it
    again with three days to choose from: Rested, Usual and Worn out each turn the hill, the sky and the person at once. The six-page tour
    and the page of blank squared paper are the public build's alone now;
  - "How do you feel?" is answered by five plain faces instead of five small hikers, which testers took for other people, with a word under every
    face and every box ("Bad" to "Great", "Very low" to "Very high"); "Feeling unwell" and "Off" are gone, because the row says both;
  - one name per reading on every surface, held by tests (`OneNameTests`, `WidgetOneNameTests`, `ClearWordsCatalogTests`): Recovery is the hill, Energy the
    sky, "You today" the person, then Steps and Body age. The Notebook is Details, its cards stand by the time they cover. Retired in the app's
    English: Notebook, Go, Steady, Care and Recover, "today's age", "on par", "calibrating", the figure as the person's name, the slope as the
    hill's, "your usual" as a thing of its own ("what's normal for you");
  - the pages behind a tap answer first (D-UI-28; Roger, 25 December: "点进去不要出来一些莫名其妙的数据"): the part that was touched, close up and
    alive, one sentence ("Your body needs more rest"), one short line ("Less rested than usual over the last 7 nights"), and in a blue box what to do
    today ("Take it easy today. Leave hard exercise for another day."). Under that at most one card that is a picture: Recovery has one road that gets
    steeper, with today's person on it; You today has the last seven nights, each with that day's person on it; Energy has the rest of the day as skies
    side by side; Steps has a bar towards the goal. Milliseconds, beats, per cents, ranges, charts and the method are all still there, behind one closed
    row at the foot of the page, "See the numbers". Each cause of a missing reading says its own sentence and what helps ("Your watch caught too little
    of last night", "Wear your watch to sleep tonight."). The words were read by first-time readers in three rounds
    ([the plan](docs/plans/2026-12-25-coast-and-pages.md), 4.5 and 4.6);
  - on the scene Home and at the top of those pages he walks along a coast (D-UI-27; Roger, 25 December: "海边和新页面放进 app"; Internal and Beta): a bay
    with a lighthouse far off, dunes, a sandy path, grass before his feet, by day, in the evening and at night, in sun, cloud and rain. The path moves
    back under him by what his planted shoe covers, drawing by drawing, and what lies farther off moves slower, so that he no longer walks on the spot.
    The walks and runs are drawn at 30 a second for it (15 before). The bay is an AI-made picture, as D-UI-27 allows. Release and the classic Home
    keep the painted hill;
  - Details' week says why: a tap on a day's head shows that day's reason. At its foot, while no Longroad widget is on a screen, a card shows the
    three steps that put one there;
  - a focus session on the scene Home: the headline says until about when and what comes then ("Focus until about 10:20 AM",
    "Then walk 10 min"), and one card at the foot has the session's row over "End focus". "Remind me then" asks for notifications beside the first
    walk, where they help;
  - focus begins from the last row of Details, "Focus timer", on the scene Home (D-UI-30; Roger, 26 December, about the button there: "没人会实际去使用"),
    and from Shortcuts. On the classic Home the button says what a press starts and for how long: "Focus 40 min", with a timer for its mark in place of the open book
    (Roger's yes on 25 December; three first-time readers took "Start focus" with a book for reading, meditation or Do Not Disturb). The
    minutes are the day's own, 25 to 50, or the person's own from Settings, and the first stretch always has them; the personal comparison
    varies the walks and the stretches after it ([the paper](docs/plans/2026-12-25-focus-first-stretch.md)). While a workout is recognised
    it says "Start focus", and so does the widget's button, with the same timer. A press hands over the minutes it showed
    (`FocusPort.startFocus(minutes:)`), so they hold when the morning's settlement turns the hill in between. The first session's line on the
    changing lengths stands only where they change (`FocusPanelState.lengthsChange`), and Settings' walk-rhythm table shows what a settled
    comparison found, as the button does (`RhythmTableModel.standard(for:)`). In every build, the public one included;
  - the privacy policy has a section "Test Versions", for whoever comes through the public TestFlight link: nothing to buy, and TestFlight
    passes on the tester's iPhone model and iOS version, the day of the installation, how often the app is opened, crash reports and their feedback (dated December 25, 2026, in the app, in
    `docs/privacy-policy.md` and in the hosted page's source);
  - the day's sentences say what to do in plain words ("Take a 25-min walk", "In bed by 10:45 PM"); on the scene Home they are Details' title;
  - two totals for the same steps on one page are one number (`StepsCurve.cumulative` counts the hour that holds the waking moment, as the total does);
  - the hill is one straight line from the picture's left edge to its right edge, at the slope's own angle, on every screen, widget
    and Lock Screen picture (Roger, 24 December: "整个坡贯穿这个平面"; D-UI-26). Gone: the level pieces before and after the
    road, the two corners, and the landing under the moving widget's figure. He stands where he stood; the sun and the clouds keep
    clear of the line by a rule; the flat Lock Screen widget draws the four slopes at 0.55 of their angle;
  - the scene Home is only the picture (D-UI-30; Roger, 26 December: "有点多余，因为就显得有点不简洁"): the date, one mark that opens Details, the
    coast with a larger person, the grabber, and a small mark for a note. Gone from it: the day's sentence, the focus button, "How do you feel?", the card at
    the foot, Settings' mark (it stands in Details) and the caption "Swipe up for the Notebook" with its stored count. Words stand there only where something is
    asked for or while a focus session runs. The small mark opens a slip with the five faces, and one touch keeps the note. One touch on the road, the sky or the person
    opens the page that explains it (D-UI-29); until the first one, one day at most, a line over the grabber says "Tap the road, the sky or the person", and
    VoiceOver has the three as the picture's actions. The dotted mark ahead of his foot is gone (the Steps page says where the day is heading). The classic Home, and
    with it the public build, keeps its words and buttons;
  - the sun, the clouds, the rain and the moon are painted again, in every build (D-UI-32; Roger: "这个画的风格有点突兀"): soft washes in the bay's own colours, no ink
    line and no rays, by our own code (`tools/watercolor-art/build_sky_pieces.py`); a rain cloud is a piece of its own;
  - the page that explains the method opens in the same words (the hill is your recovery, the sky your energy, the person you), and
    says when a strained morning draws you old;
  - somebody lives in the moving widget (Internal and Beta; D-UI-31; Roger, 26 December: "完全就是个画面。我想要用户觉得就是养了一个桌面宠物"): a picture
    without a word, the coast behind a larger person (0.6 of the height), and a day of his own. He walks, stops and looks, stretches, sits down from 20:00, sleeps from
    bedtime to the morning, and does something else about every quarter of an hour. A touch on him gets three pencil strokes at once and, at the next join of
    his walk, an answer; touches in a row get other ones; a touch beside him opens the app. VoiceOver keeps the words. Nothing waits for the app, a new timeline goes on
    with the very picture on the screen, and where the system is late the evening, the night and the morning come all the same
    ([handoffs/living-widget.md](docs/handoffs/living-widget.md); [an independent review](docs/reviews/2026-12-26-living-widget.md) found seven faults, all mended). The fonts are 29.97 MB in 245 files (20.13 in 415). The Internal
    build has a second one to touch, "Longroad — touch test (MVP)", in the place of the motion test and the words test. `LONGROAD_STILL_WIDGET`, set nowhere, builds a widget that does not
    move. The public build's painted widget is unchanged but for its sky. On a hill the person's face stays straight (28 December, D-UI-33; Roger: "整个脸是歪着的"): the slope is in the
    drawing at the soles and gone under the eyes, where the whole of it was slanted with the road;
  - forty-three new actions for him ([handoffs/living-actions.md](docs/handoffs/living-actions.md)): he waves, laughs, jumps for joy or bows, has had enough, starts when touched in the middle of something, looks far, scratches his head, yawns, dozes off; the
    child sits down and gets up in drawn steps and sleeps at night;
  - a touch on him is answered in the very picture the finger touches (`claude/instant-answer`): he turns his head and smiles at you, his legs going on by the clock, and the new timeline goes on from there: he waves, laughs, does
    his trick, has had enough, and does not greet you the same way twice running. Forty-two packs put together from the drawings there were, nothing bought; 245 fonts, 29.97 MB ([handoffs/living-widget.md](docs/handoffs/living-widget.md), "The touch");
  - the texts for the launch: a shot list for the videos, posts, a public-test plan, and the store, support and tester pages in
    the new words ([docs/release/launch-kit.md](docs/release/launch-kit.md));
  - what four independent reviews found on 25 December, mended (the plan's 3.14). A night is "last night" for twenty hours after it ended; after
    that Home, Details and the widget give no age, reason, hours or advice from it, where a night without the watch used to bring back
    the one before as last night's. On a day without advice Home speaks all the same: the person's sentence, else the sky's, else the
    hill's. The walk on the Steps page says what it adds ("That adds about 2,500 steps."), 100 steps a minute, or that it reaches the goal. A missing
    recovery reading is "Waiting", "Learning" or "No reading", by its cause. The widget: before the first settled night it asks for the watch and
    names WHOOP only to somebody who wears one; during a focus session its line is the session's ("Focus until 10:22 AM"); hours stand
    beside a young or an old day only where they differ from the usual by more than half an hour; VoiceOver hears the line and its answer
    together. A time that energy lasts is said to the quarter hour it falls on or the next one, the same on Home, in Details and on the
    widget. Whoever refuses Health and allows it later gets the ninety days of history (until now the empty answer was final), and reads "No nights
    found yet" until then. Nothing is read from Health, and nothing drawn from it, before the first screen is answered, "Delete all data"
    included; Apple's sheet swiped away leaves "Use my data" where it stood. On the first day the sample stays while the only night on record is
    long over. "Remind me then" leads to the system's settings where notifications are refused.
  - the person is never a child from one moment to the next because the day's age is not known (1 January 2027; Roger, of Beta 2932.2: "突然从老人变成小孩了"; D-UI-35). In the small hours,
    in the morning before the watch has synced, on a day without it and in the no-data sketch, Home, its pages, the Lock Screen and the widget draw who he was last;
  - **the widget plays one long film for each age, without a seam** (D-UI-35 and D-UI-36; Roger, 1 January 2027, of Beta 2932.2: it stalls twice while walking, the road stands still, too little happens, the older man's turned smile is uncanny, the person is suddenly
    somebody else; Roger's yes to the film: 2 January 2027, 00:48). The road goes back with the steps and stops with them. What the person does comes in small scenes with their cause in them: the child runs a few steps and gets the breath back, hands on the knees; the grown-up jogs; the older man
    takes a deep breath or sits down by the road; on a low day they yawn, sit longer, lean on the cane. Nobody looks or smiles at us unasked. A change of the person is played: somebody older follows, somebody younger passes. A new font reads hours, minutes and seconds of a timer, so a film is twenty
    minutes long, and entries change only where nothing moves: 33 fonts of 32.8 MB in place of 244 of 29.8 MB. No engine output moves;
  - Changed outputs:
    - AgeEngine 3.7.0 → 3.7.1 (`6823e435`): when there is a number (`BaselineAgeEstimate.missing`, optional, not encoded when nil); the
      first weeks' sleeping heart rate is the nights' mean. No arithmetic moves.
    - AgeEngine 3.7.1 → 3.8.0 (`1b2d6856`; preregistered in `cc16881d`,
      [the preregistration](docs/plans/2026-12-25-age-engine-3-8-preregistration.md)): the centre, the stored range and the whole number
      shown move for everybody. `AgeEnginePackageTests.goldenValues` has new bit patterns, read on Linux (a Mac's win); the old centre
      is held bit for bit by `BaselineAgeCalculator.Legacy`; `BodyAgeExpectedValuesTests` holds the preregistration's ten people. The
      first settlement after the update shows the new number at once, one time. Stored weeks are not rewritten; the weekly chart and the
      export's monthly body age start with this formula. No replay number moves: the lab's sleep-regularity years keep the factor of
      the versions they are about. Microlives, the figure's daily age and the actions are bit for bit what they were.
    - SceneEngine 3.14.0 → 3.15.0 (`1548dbe8`): `figureOpacity` is always 1 (until now 0.7 to 1 by the width of the body-age
      interval), and `figureAgeCause` is new beside the figure's age level (optional, not encoded when nil). Lane E's additions under the
      same version, for the widget's words: when the age was recorded (`SceneSnapshot.figureAgeSetAt`), what the day's sentence asks for
      (`advice`, `eveningAdvice`), the day's numbers beside the usual ones (`readout`) and until when its night is "last night"
      (`lastNightUntil`, `AppCore.LastNight`), all optional and not encoded when nil. A picture refreshed after that moment has no figure age, cause,
      advice or night's hours; the hill and the sky stay. The scene grids'
      fingerprints moved (`MorningTierGoldenTests`' two grids, `RecoveringSceneTests`'), and each test still gives the old value
      with the fade put back. No replay number moves (the replay lab reads no scene).
    - SceneEngine 3.15.0 → 3.16.0 (this commit): `SettlementFacts.lastFigureAge` and `SceneParameters.lastFigureAge`, who he was last where the picture has no age of today
      (optional, not encoded when nil), and `SceneParameters.drawnFigureAge`, which everything that draws him reads; `figureAge`, which everything that speaks of him reads, is as it
      was. With an age of today, and where none was ever recorded, a picture is bit for bit 3.15.0's apart from `sceneVersion`; no fingerprint and no replay number moves.
    - Experiment 1.2.0 → 1.3.0 (`924007ee`; the checks were written down before they ran): the randomization protocol is `rhythm-2x2-v2`. The
      reading length of a session's first stretch is not drawn but the day's own, and its unit has no probability for that factor
      (`pInterval` nil); the walks and the later stretches are drawn as before, from the same positions of the generator. The analysis and
      its tag (`analysis-v2`) are unchanged, and units of both protocols go into one analysis. `ArmsAndConstantsTests`,
      `ExperimentPlannerTests`, `ExperimentLifecycleTests` and `ExperimentAnalyzerTests` have the new expectations. A length the button named
      (`ExperimentContext.firstReadingMinutes`) goes before the day's own, without a level; nil gives the same plan bit for bit. No engine replay number
      moves; the stopping simulations were run again (`docs/replay-previews-linux.md`; the official run is the Mac's).
    - `AppPreferences.healthChoice` (no version of its own): what was said about Health on the first screen, "requested" or "deferred";
      optional, not encoded when nil, never written by a build without the sample day, not taken from a backup.
    - SceneRendering 3.39.0 (`ee1c6873`, inside 3.41.0 below): what the picture showed while a part answered a touch (`sceneHighlight`)
      and the three marks of the key row. Both went again on 25 December (`e6ce49bb`, `eb4123a5`; D-UI-29). No test's stored picture,
      fingerprint, stored byte or replay number moves.
    - SceneRendering 3.40.0 (`6e41d92d`, inside 3.41.0 below): a band along the top of the Home Screen widgets' pictures for one line of words;
      the sky's piece under it, smaller and whole, and the medium one's top margin 0.19 (0.06 before), so its two steep roads are shorter
      at the same angles. No stored byte and no replay number moves.
    - "How do you feel?" is version 2 of both its questions (`InsightsConstants.CheckIn`), because the words of the answers changed. The stored numbers stay 1 to 5,
      an answer counts in the picture as before (`SceneConstants.Scene.CurrentEnergy.questionVersions`), and the closed evaluation of the energy answers
      keeps to version 1. No stored byte of an old answer moves.
    - The backfill's record of a resource carries how many nights counted (`BackfillResourceProgress.scored`, no version of its own; optional, not
      encoded when nil), so that an empty first reading is asked again and a full one is not.
    - `widget.tap` in the App Group (no version of its own): the last touch on the moving widget, by its kind and size, with its time and its count in a row; and
      `drawn-figure-life.<kind>.<size>.json` in the App Group's Caches: which clip the widget gave the system when, and how old he looks; and, since 29 December 2026,
      `drawn-figure-life.<kind>.<size>.receipt.json` beside it: how many entries its last timeline had, and which of them the system has had drawn. In every build,
      not in a backup, removed by "Delete all data".
    - SceneRendering 3.38.0 → 3.41.0 (`5f760d31`; 3.39.0 and 3.40.0 are the lines above): the ground's line, wash and shadow in every picture with a ground; the sky's piece nearer the middle on Recover's
      hill on the medium widget and the tour's example. No pose, place or size of the figure moves, but for the flat Lock Screen
      widget, where his ground is up to 3.1 pt lower. No stored byte and no replay number moves.
    - SceneRendering 3.41.0 → 3.42.0 (`9d5ae311` the coast, `6cb2522b` the close-ups, `cc54891d` Home; joined in `31a95b78`): on the scene Home and
      on the pages behind it the coast stands where the sky's wash, the hill and the pencil line stood, on the same ground line; the pictures
      at the top of the pages are new, 196 pt high; the drawn walks and runs show 30 drawings a second. Release's poses are the same bit for
      bit. No stored byte and no replay number moves.
    - SceneRendering 3.42.0 → 3.47.0: 3.43.0 the widget's words on the coast (gone again with 3.46.0); 3.44.0 (`claude/quiet-home`) the scene Home's composition, a larger person on
      a lower road, and the ink of its two marks; 3.45.0 (`claude/soft-sky`) the pieces of the sky and the light round them, in every picture with a sky; 3.46.0
      (`claude/living-widget`) the moving widget's own picture, its road and the three strokes; 3.47.0 his face straight on a hill in that widget
      (`SceneFigureBend`). The paragraphs are in `SceneRendering.swift`. No stored byte and no replay number moves.
    - SceneRendering 3.47.0 → 3.50.0 (`claude/widget-film-swift`), the moving widget's own picture alone: 3.48.0 (`34a5aee4`) a ground that goes back under the person from its own strip; 3.49.0 (`5b44d757`) one pool of shadow under everything a person does; 3.50.0 (`12141c0e`) more than one person on the road
      for a while, each with a pool of their own. Every other picture is as in 3.47.0 (`release-poses` unchanged). No stored byte and no replay number moves.
- One Hillside Walker on the test builds' Home Screen, the one that moves (18 December 2026; Roger, asked which of the two
  widgets left is the finished one: "只留会动的"). Internal and Beta only; Release is as it was (the painted scene's Hillside
  Walker in all five sizes, no drawn widget):
  - the drawn-figure widget shows the Hillside Walker's name and description in the gallery ("Hillside Walker" / "山坡小人";
    until now "Longroad — drawn figure (prototype)" and a sentence of its own, both removed with `DrawnFigureCopy`);
  - the painted scene's widget offers only its three Lock Screen sizes in those builds (`SceneWidget.families` under
    `LONGROAD_FREE`), so the Home Screen gallery, and StandBy, have one Hillside Walker;
  - both widget kinds stay as they are: a drawn widget already on a Home Screen stays through the update; a still Hillside
    Walker in a small or medium size loses its size (blank, or gone) and is removed by hand (the tester guide says so);
  - `tools/check-release-harness.sh` no longer looks for `DrawnFigureCopy` and `(prototype)` in Release (no source holds
    either); the drawn widget is still looked for by its kind, its drawings, its fonts and its diagnostic;
  - `BuildVariantGuardTests.hillsideWalkerSizesByBuild` holds the two size lists (lose Release's and the App Store build has
    no Home Screen widget) and that no name a person is shown says "prototype"; the simulator check finds the drawn widget
    by its new name (`tools/widget-sim-check/tests/test_names.py` ties the name to the sources and checks it is the only
    widget of that name in the Home Screen gallery).
  - Changed outputs: None (no engine, rendering version, stored name or replay number moves; the two kinds and every stored
    key are as they were).
- The Beta's widget gallery without the test widget (17 December 2026; Roger: "能不能把多余的widget删掉就只剩下成品"). The
  test builds offered three widgets: the Hillside Walker, "Longroad — drawn figure (prototype)" and "Longroad — motion test
  (MVP)". The third is a test of the technique, so it is now compiled and registered in the Internal build alone
  (`LONGROAD_MOTION_TEST`, project.yml), where the widget's simulator check films it beside the prototype. Beta, the build
  testers get, keeps the first two; Release is as it was (the Hillside Walker alone):
  - `tools/check-release-harness.sh` fails a Beta or a Release build that holds the test widget (its type name and its
    name's "(MVP)"); `tools/testflight-upload.sh` runs it on the archive, so such a build is not uploaded;
  - a motion test already on a Home Screen is left without its widget by the update (an empty tile, or gone) and is removed
    by hand (the tester guide says so);
  - which of the two that remain is the finished one, and under what name, was Roger's to say: he said so the next day
    (the entry above).
  - Changed outputs: None (no engine, rendering version, stored name or replay number moves; the Internal build compiles
    what it did).
- The scene Home's words keep off the drawn figure at its drawn height (17 December 2026; found reading Three Ages v4 against
  the words' rule before its Mac round; the rule is Roger's of 26 November 2026, when words over the figure spoiled the
  reading on his phone). Internal and Beta only; Release has no scene Home:
  - the space the words keep off (`FigureReach`) was measured on the rig's frames, and the scene Home plays drawn frames.
    Since v4 the older man is 0.96 of the grown-up's height: his head stood 23 pt over his row on a 402 x 874 pt screen, the
    grown-up's run 15 pt and rise 11 pt, the child's stretch 9 pt. At a large text size the text's scroll view ended 8 pt
    over the row, on the older man's head;
  - a row's top is now raised to the drawn frames' (`FigureReach.drawnUp`), and `FigureReachTests` holds that table to the
    frames the app bundles (`App/DrawnHome/drawn-home.json`): a taller drawing fails the check until the table follows.
  - Changed outputs: SceneRendering 3.37.0 → 3.38.0 (the zones round the scene Home's figure: the tops of the child's rows,
    of the grown-up's upright rows and of the older man's rows; `SceneRenderingPackageTests` pins it; nothing is drawn
    differently, `release-poses` unchanged; no engine, stored-data or replay number moves).
- Three Ages v4, the older man's seat redone (17 December 2026; Roger, 16 December about 19:15 Seattle: "现在坐着是改好了做的
  可以", then a quicker rhythm, "节奏可以快一点"; about 19:20: "做好了打包成新推送，结合所有新内容给我一个最新版本"): his seat
  and blink (his body on the line, his own cane flat on it in front of his feet, made from the painting) and his sit and
  rise (Veo 3.1 Fast first-and-last-frame takes, retimed to 5.4 s and 5.3 s), from `claude/v4-motion` at `085b8c5`. The drawn
  Home 28 clips, 27.87 MB; the widget 415 fonts, 20,129,856 bytes.
  - Changed outputs: None (data only; `blink_mend.py` reads the seat's recorded move).
- Three Ages v4, the grown-up's seat (17 December 2026; Roger, 16 December about 17:10 Seattle: "大人放进去老人重做", put the
  grown-up in, redo the older man): his seat, its blink, his sit and his rise with the flat belly he chose (平, after "肚子太夸张")
  and his shoes on the ground with his coat's hem ("现在坐着都出现了悬空问题"), from `claude/v4-motion` at `31d082b`. The
  older man's seat, sit and rise are unchanged here; they come back redone. The drawn Home 28 clips, 29.35 MB; the widget 415
  fonts, 20,131,712 bytes.
  - Changed outputs: None (data only).
- Three Ages v4, Phase 2: on the scene Home a change of posture plays its drawn transition once (16 December 2026; Roger:
  "完全没有衔接动作，也没有灵性，这就非常不好"; branch `claude/v4-integration`,
  [docs/handoffs/v4-integration.md](docs/handoffs/v4-integration.md)). Internal and Beta only:
  - the grown-up's and the older man's stop, start, sit and rise (two in a row between a walk and a seat), in place as the
    walk is; a stop from the walk's frame 0, a start into it; a change seen at a glance's start after a seeded pause, once;
    none while a focus walk travels, and a focus walk that starts travelling ends a change holding or playing (dissolved out
    of a transition left part-way); cut at the joins on level ground, dissolved on a slope;
  - the drawn Home 28 clips, 29.35 MB (the eight transitions at 15 fps; a frame that is a rest lossless).
  - Changed outputs: SceneRendering 3.36.0 → 3.37.0 (the scene Home's drawn figure only: the transitions, the playhead's cuts;
    `SceneRenderingPackageTests` pins it; Release draws as in 3.36.0, `release-poses` unchanged; no engine, stored-data or
    replay number moves).
- Three Ages v4: the grown-up's and the older man's new drawings in the scene Home and the drawn widget (16 December 2026;
  Roger approved the round-2 videos on 15 December 2026, "可以，放进去吧"; branch `claude/v4-integration`, a hand-over:
  [docs/handoffs/v4-integration.md](docs/handoffs/v4-integration.md)). Internal and Beta only:
  - the grown-up's walk and run and the older man's walk are the v4 loops (`tools/widget-bake/drawn-ages/`);
  - their stand and seat are still pictures that blink every 3 to 6 s (Roger: no breathing loop), the older man seated as A,
    the cane on the ground. In the app the blinks are moves of the moves table, each led in by the rest held 0.4 s; the rests
    and blinks are packed lossless (20 clips, 13.13 MB). In the widget they are cycles named `stand` and `seat`, the rest on
    hold lanes (415 fonts, 20,131,664 bytes; 487 and 24,580,376 before);
  - the grown-up's blinks mended so that only the eye changes (`blink_mend.py`; the outline's semi-transparent pixels had
    carried another colour).
  - Changed outputs: None (data and tests only; no engine, SceneRendering or stored-data version moved; replay numbers do not
    move).
- The moving drawn widget's figure: no pale box round it, and a shadow under it (7 December 2026; Roger:
  "小人坐着的时候，他没有影子，反而是有一个透明的方框，就是淡颜色的"). Internal and Beta only; Release has no drawn widget:
  - the figure is drawn at full strength with nothing over it: the veil that faded it (the backdrop drawn again over the
    figure's box at 1 − α, for a wide body-age range or a sketch, since 20 November 2026) showed as a pale box on his phone;
    the fade stays with the app and the still;
  - the backdrop lays the painted scene's pool of shadow under the figure (`SceneDrawnLightView.shadow`: the rig's still at the
    clip's age, `WidgetStoreAccess.figureBody(level:)`, lit by the picture's light), on the hill and under the line, its
    pigment multiplied by the hill wash's mean colour beforehand (`WatercolorArt.Shadow.hillTint`) and laid plainly, no blend;
  - checked on Linux (the stub type-check; the stub SDK gains `GraphicsContext.addFilter`, `Filter.colorMultiply`,
    `CGImage.colorSpace` and `CGColorSpace.model`); the render tests (`SceneDrawnFigureTests`) run on the Mac; not yet on the
    phone;
  - Changed outputs: SceneRendering 3.35.0 → 3.36.0 (the drawn widget's light picture; the app, the painted widgets and Release
    draw as before, `release-poses` unchanged). No engine output, stored byte or replay number moves.
- The drawn figure leans into the slope on the scene Home (6 December 2026; Roger chose A, "a看着可以"; branch
  `claude/slope-lean`, merged with the option off, then adopted; [the proposal](docs/reviews/2026-12-05-slope-lean-proposal.md)).
  Internal and Beta only; Release draws no drawn frame:
  - the walks and runs lean from the ground point, 0.3° a degree of slope, forward uphill and the same share back downhill
    (3.3° on Care's 11°, 5.4° on Recover's 18°, 1.8° back on Go's −6°): `SceneFrameGround.Lean`, a horizontal shear by height
    over the drawn ground's row before the low body is sheared onto the line; the feet, the stick's tip and a run's flight keep
    their heights, nothing bends; stands, seats, crouches and yawns stand plumb;
  - a lean's weights, one a frame (`Lean.weights`, the table's `lean.weights`, pack.py's `PLUMB`): the child's
    walk-stop-stretch stands plumb from his last step to his first (frames 43 to 76, the stretch his standing idle plays among
    them), eased over 37 to 43 and 76 to 81; `pack.py grounds` rewrites only the table's grounds, and the packer refuses a move
    that would play a leaning frame;
  - the widget's figure stays upright (its whole-figure vertical shear of 4 December 2026);
  - checked on Linux (`SceneFrameGroundTests`, the packer's tests, `pack.py check`); not yet on a Mac or the phone;
  - Changed outputs: SceneRendering 3.34.0 → 3.35.0 (the scene Home's drawn walks and runs on a slope; level ground, every
    other clip, the widget and Release draw as before, `release-poses` unchanged). No engine output, stored byte or replay
    number moves.
- The figure seated on a slope in the screenshot tour (5 December 2026; branch `claude/tour-slopes`, the same round's question:
  does the seat meet the ground naturally there):
  - the sample day carries a posture: `ExampleDay.Script.posture`, walking by default, which the sample's snapshot now passes
    on where it wrote walking; "See an example" and every other script leave it at walking, so their snapshots are as before;
  - three UI-test days, each in the seat `PostureMapper` gives that morning, every frame of the seat inside the slope on the
    402 x 874 simulator and in the 375 x 667 layout: the grown-up reading on Care's 11° uphill at u 0.6, where he walks in
    `homeCareUphill` (`homeCareUphillSeat`, `middle.seat`); the child reading on Go's −6° downhill at u 0.68
    (`homeGoDownhillSeat`, `child.seat`); the child resting on Recover's 18° slope at u 0.64, tired in the rain
    (`homeSteepRainSeat`, his tired seat: `child.seat`, and now and then its yawn); the smoke test takes them;
  - their stops, on the scene Home, light, English only, at the seat's first frame: `home-scene-careUphillSeat`,
    `home-scene-goDownhillSeat`, `home-scene-steepRainSeat`;
  - Changed outputs: None (the sample day's new input draws as before by default; no engine, rendering or stored-data version
    moves).
- Care's uphill and the grown-up in the screenshot tour (5 December 2026; branch `claude/tour-slopes`, for the next Mac round:
  does the figure meet the ground naturally there). The UI tests only:
  - a Care morning that is a grown-up's day (`homeCareUphill`): the grown-up walking at u 0.6, on the middle of Care's 11°
    uphill, every frame of his walk inside the slope on the 402 x 874 simulator and in the 375 x 667 layout; the tour's first
    Care day and its first grown-up on Home;
  - its stops, light only: `home-careUphill` (the classic Home: "A grown-up's day · Uphill · Cloudy · 60% of today's road")
    and `home-scene-careUphill` (the scene Home, the drawn walk held at its widest stride, `-DVFigureAt 0.3`);
    `HomeTests.testSceneWordsNeverCoverTheFigure` and the smoke test take the day too;
  - the figure seated on a slope needed the sample day to carry a posture (`ExampleDay.Assembly.snapshot()` wrote walking for
    every script): the entry above;
  - Changed outputs: None (test scenarios and tour stops only).
- The moving drawn widget shows the weather and the slope (the night of 4 to 5 December 2026; Roger: "完全没有显示天气的效果，以及
  包括我坡度完全没有看到"; handoff [docs/handoffs/widget-animation.md](docs/handoffs/widget-animation.md), "The landing" and "The
  light picture's sky and ground"). Internal and Beta only; Release carries none of it:
  - the light picture (`SceneDrawnLightView`) draws the painted scene's sky wash for the weather, the hill's wash under the line
    with a rainy day's shade, the line in pencil, the projection's dashes and the sun, moon, cloud or rain, each one plain
    picture, where it drew a plain gradient and the line; no blend or group (the night's fall, the twilight's glow and the
    dissolve between sides stay the painted scene's);
  - the figure is bent to the slope (a vertical shear about its ground point at the road's gradient,
    `PlaceholderLayout.figureShear`, a `transformEffect`) and the line keeps its slope: the level landing of 2 December 2026
    covered nearly all of the small widget's slope. The landing now only straightens the line under the figure where the road
    turns (`groundPolyline(landingAt:from:to:join:slope:step:)`);
  - checked on Linux (`SceneDrawnLandingTests`, 6 tests; the app type-check); not yet on a Mac or the phone.
  - Changed outputs: SceneRendering 3.33.0 → 3.34.0 (the drawn widget's moving picture in the Internal and Beta builds; Release
    draws none of it, `release-poses` unchanged). No engine output, stored byte or replay number moves.
- The drawn widget's idle cycles, composed from the same table of moves (the night of 2 to 3 December 2026; the second half of
  Roger's request below; handoff [docs/handoffs/widget-animation.md](docs/handoffs/widget-animation.md), "Hold lanes: a period
  that rests and acts"). Internal and Beta only; Release carries none of it:
  - one reader of the moves table, `tools/drawn-moves/moves.py` (its format, the child's clip names, `check`, the app's seeded
    draws), for the app's packer (its output byte for byte as before) and the widget's bake; 5 tests in
    `tools/drawn-moves/tests/`, run by `tools/linux-check/python-tests.sh`;
  - a cycle's period may be 20, 30 or 60 s (`lanes.CYCLE_PERIODS`, `DrawnFigureCycle.periods`), with the pulse and the window
    shutter of its period (`LRDrawnPulse30`, `LRDrawnWindow15Of30` for half a minute); `DrawnFigureCycle.isUsable` checks every
    relay lane in every period of the minute and a window shutter of at most half the period (it allowed up to 59 s before;
    every bake had 30);
  - relay lanes with the same two pictures share one place in a chain font, so a move played twice is stored once;
  - an entry `{"moves": "<age>.<state>"}` in `tools/widget-bake/drawn-cycles/cycles.json` composes the cycle from the moves
    table: drawn as the app's `SceneIdleTimeline` draws it from a glance at second 0 (the same seed and numbers, pinned in
    `SceneMovesTests.sameNumbersAsTheBake` and the bake's tests), the longest run of moves the period holds round its end, in
    the period that plays them most often a minute; the table records the composition (`moves`) and its `plays`;
  - the tired seated child's cycle is composed from `child.seatedTired`: 30 s, his seated yawn from 3.3 s and 19.2 s of each
    half minute, four yawns a minute where the placeholder minute had one. 42 relay and 4 hold lanes, 134 timers; one chain
    font of 209,276 bytes; 487 drawn fonts, 24,580,376 bytes in all, 419,624 under the cap. Only the cycle's font and its two
    shutters changed; every other font is byte for byte the same;
  - the beta row reads "Child · Tired idle seat (a cycle)" ("小孩 · 累了坐着歇（一轮动作）"), the diagnostic words
    "▶ cycle: child tired idle seat · 46 lanes (4 held)" ("▶ 一轮动作：…");
  - checked on Linux (the bake's checks on the baked fonts and its tests, `DrawnFigureCycleTests`, `SceneMovesTests`); not yet
    on a Mac or the phone;
  - Changed outputs: None (no engine, SceneRendering or stored-data version moved; the widget's table, version 2, gained two
    optional keys in a cycle's entry).
- The drawn figure's idle moves, composed from one table of packs (2 December 2026; Roger: the standing figure sometimes stops
  moving, it should change every few seconds, composed from packs of moves that can be reused, "把那些动作的组件包去把它组合起来，
  因为我要可持续发展、可利用复用"; handoff [docs/handoffs/drawn-home.md](docs/handoffs/drawn-home.md), "The idle moves"). The
  Debug, Internal and Beta app only:
  - one table, `tools/drawn-moves/moves.json` (its README says how to add a pack): the packs (a run of one drawn clip's frames
    from its age's rest back to it, a hold and a cooldown each), each idle state's composition at each age (a rest clip, the
    moves by weight, the waits of the rig's packs), and the names planned but not drawn; `tools/drawn-home/pack.py` embeds it in
    the frames' table (`pack.py moves`: the moves alone, no frame encoded again) and checks it against the clips;
  - `SceneMoves` reads it, `SceneFrameTable.idleCell(_:age:)` resolves a composition against the drawn clips, `SceneIdleGlances`
    and `SceneIdleTimeline` play it from each glance on (the first move within 1–3 s standing, 2–5 s seated; never the same
    twice in a row while another is ready; a cooldown and a hold drawn per play; seeded from the glance's start), and the
    playhead plays a move once from its first frame (`SceneFramePlayhead.Reel`);
  - today the child stretches standing, yawns standing tired and yawns on his seat tired; the other idle states play their
    loops until their packs are drawn. Replaces the idle minute of 2 December 2026 (`SceneIdleSchedule`, removed);
  - checked on Linux (`SceneMovesTests`, 13 tests; the packer's 19); not yet on a Mac or the phone.
  - Changed outputs: SceneRendering 3.32.0 → 3.33.0 (the drawn figure's idle states on the scene Home in the Debug, Internal and
    Beta builds; Release draws none, `release-poses` unchanged). No engine output, stored byte or replay number moves.
- The drawn figure meets the ground on every slope (2 December 2026; Roger: sitting and walking should meet the ground
  naturally, "坐着和走路的自然的地面接触"; on the first try he saw feet in the ground and a hand and a seat over nothing):
  - the scene Home stands each drawn frame on the line as it decodes it (`SceneFrameGround`): the low body sheared for the slope
    (the whole slope at the ground, none from the hip up), a seat turned with it (its body by 0.4 of it); a held pose dropped
    until its lowest ink lies on the line, a run only raised out of it, a walk left as drawn (its body rises and falls as drawn:
    dropping each frame onto its lowest foot bobbed the child's head 21 px, a limp); the parts drawn within 6 px of the line
    brought onto it as one piece, faint edge and all (the seated child's hand, the older man's stick, the grown-up's walking
    foot; a walk only its lowest wide part, the foot bearing the weight), easing out from 6 to 10 px, the
    move fading up from the part's floor, so a chin or a coat far over the ground never
    moves (an outside review caught a first snap that dragged them); the far foot drawn higher for depth and the seats drawn
    over the ground stay as drawn until they are redrawn (Roger, 2 December 2026);
  - each clip's numbers come with it in the drawn Home's table (`ground`, written and checked by `tools/drawn-home/pack.py`;
    the frames are byte for byte as before);
  - the drawn widget, whose timer fonts cannot bend, stands on a level landing in its ground line, easing into the line on each
    side (`SceneDrawnLanding`, `PlaceholderLayout.groundPolyline(landingAt:from:to:join:step:)`);
  - checked on Linux (`SceneFrameGroundTests`, `SceneDrawnLandingTests`, the packer's 15 tests) and by an outside review of every
    frame of the 16 clips on the four slopes in the Python prototype; not yet on a Mac or the phone.
  - Changed outputs: SceneRendering 3.31.0 → 3.32.0 (the drawn figure on the scene Home and the drawn widget's ground in the
    Internal and Beta builds; Release draws neither, `release-poses` unchanged). No engine output, stored byte or replay number
    moves.
- Four kinds of slope: downhill, flat, uphill, very steep (2 December 2026; Roger: "那个路的坡度要有下坡、平地、上坡和很陡坡，然后选 A
  就去测试吧"; D-UI-24; branch `claude/slope-four`, from the work branch at `487c8450`, not merged):
  - Go draws a downhill (−6°, descending to the right, the way the figure walks), Steady flat ground (0°; a missing tier too,
    dashed), Care an uphill (11°), Recover a very steep slope (18°); until now Go was flat (0°) and Steady a gentle slope (5°);
  - `SlopeTier`'s cases carry the morning tier's name (`go`, `steady`, `care`, `recover`); the raw values the stored snapshots,
    the replay lab's tallies, the widget bake's banks and the probe's `--slope` options read ("flat", "gentle", "uphill",
    "steep") are unchanged, so no stored byte moves; an old case name left on another branch fails to compile;
  - the ground line takes a downhill: its low end (an uphill's left end, a downhill's right end) stands on the composition's
    ground line on every tier, so the room under the ground is the same (`PlaceholderLayout`, `groundLowY`; the Python copy in
    `tools/watercolor-art/scene_picture.py`, compared value for value);
  - the figure on a downhill (FigureRig, below level only; level ground and uphill as before, bit for bit): a stop takes as long
    as on level ground (`FigureActionPlayer.downhillStop`: the walk's heel lands nearer the hip there, and the trailing foot
    swung up faster than any stride, 74 PSD px in a frame against the stride's 56, now 64.5); the older man's stick stands nearer
    him (`RigSkeleton.standDownhillBack`: its tip came 11 PSD px off the ground as his chest lifted); the grown-up's hands
    resting on his legs are carried straight down the front of the shin (`ClipKinematics.resting(onLeg:)`: round the knee they
    jumped 86 and 119 px in a frame as he breathed);
  - the words: "Downhill", "Flat", "Uphill", "Very steep" (下坡、平地、上坡、很陡的坡) in VoiceOver, the Lock Screen's line, Home's
    summary, the Slope page, the tour, the rhythm settings, the methods page and Inspect; VoiceOver's position words "just
    setting out", "halfway", "nearly there" (刚出发、走到半路、快到了); the Notebook's slope marks (`tier-downhill` new,
    `tier-flat` redrawn level, `tier-gentle` removed);
  - a Go morning for the UI tests (`homeGoDownhill`): the tour's `home-goDownhill`, `home-scene-goDownhill` and
    `home-scene-goDownhill-small`, and `HomeTests.testSceneWordsNeverCoverTheFigure` with it;
  - Changed outputs: SceneEngine 3.13.0 → 3.14.0 (`SlopeTier.degrees`, so `SceneParameters.slopeDegrees`, for Go, Steady and a
    missing tier; compositions and expansions bitwise 3.13.0 apart from `sceneVersion`, `MorningTierGoldenTests` unchanged; no
    replay number moves); SceneRendering 3.30.0 → 3.31.0 (built as 3.29.0 → 3.30.0 on `claude/slope-four`, renumbered at its
    merge with the idle minute's 3.30.0; the ground line, the figure and the words on the new slopes;
    `FigureReach`'s Go and Steady rows re-measured; `release-poses`: 47 of 48 cases moved, every one drawn on Go's or Steady's
    slope, and `walk care body 2`, on Care's, is as before).
- Hold lanes: the drawn widget plays a minute that rests and acts (2 December 2026; Roger: "主要是现在把微静的很僵硬的动态问题改掉",
  the idle states played a loop of a second or two for hours; branch `claude/idle-cycles`; handoff
  [docs/handoffs/widget-animation.md](docs/handoffs/widget-animation.md), "Hold lanes"). Internal and Beta only; Release carries
  none of it:
  - a cycle is a minute at 10 fps. Every run of one picture of 1.1 s or more plays on hold lanes: one picture as a plain text
    between two window shutters (`LRDrawnWindow30`, a square for 30 consecutive seconds values), in two staggered layers of
    windows of at most 29 s. Every other frame plays on relay lanes of period 60 (`LRDrawnPulse60`), whose pictures share chain
    fonts (`LRDrawnCycle<Age><Action><n>`, each picture once a font). Two lanes draw the picture due at every moment, and with
    every timer up to a frame late there is never a blank or a pose but the one due or the one before (tools/widget-bake/lanes.py
    on the baked fonts at 1 ms; `DrawnFigureCycleTests` at every 10 ms; injected faults caught);
  - the bake: `bake.sh --cycles tools/widget-bake/drawn-cycles` (the recipes in `cycles.json`), with every check a sequence has
    and the window shutter's; the table's optional `cycles` key (its version stays 2);
  - the test cycle `child.idleTiredSeat`, a placeholder of existing drawings: the tired seated child's seat held, his seated
    yawn twice from second 50 of every minute, then the seat again. 21 relay and 5 hold lanes, 73 timers; 3 fonts, 211,100 bytes
    (487 drawn fonts, 24,643,360 bytes in all, 356,640 under the cap; 24,580,396 once merged with the held scarves). Installed
    alone: every other font rebuilt byte for byte;
  - which states play a cycle: the idle states (seated, standing, and their tired forms) list their cycles first
    (`DrawnFigurePlays`); a fine state never lists a tired one. Only the tired seated child plays the test cycle (he played a
    standing yawn before); the fine seated child keeps his seated loop, as a yawn says tired. The beta "Widget clip" row offers
    it on any day ("Child · Tired idle seat (a minute)", "小孩 · 累了坐着歇（一分钟循环）"), and the diagnostic words (the moving
    picture's accessibility label) say "▶ minute: child tired idle seat · 26 lanes (5 held)";
  - a cycle's cold start is its frame due, drawn by the lane that owns it ("0:" and that lane's value in its chain font);
  - Changed outputs: None (no engine, SceneRendering or stored-data version moved; the widget's table gained an optional key).
- The scene Home's idle minute (2 December 2026, the same request and branch; handoff
  [docs/handoffs/drawn-home.md](docs/handoffs/drawn-home.md), "The idle minute"). The Debug, Internal and Beta app only:
  - `SceneIdleSchedule`: an idle state at an age may rest on one clip most of each minute and play its action clips in order from
    second 50, each from its first frame (`SceneFramePlayhead.advance(to:at:reading:frames:)`), dissolving in and out over
    0.3 s; deterministic from the clock, so the same minute plays the same thing on every redraw. A minute plays only when the
    frames' table holds all its clips;
  - the tired seated child, who played his seated yawn without end, rests on his seated loop and yawns twice from second 50, a
    placeholder for the drawn idle actions. The fine seated child keeps his seated loop all minute: a yawn says tired. The
    grown-up and the older man play their loops as before; their lists are the hook for their idle actions;
  - the widget's cycle acts at the same second for as long (`SceneFrameReelsTests.sameSecondAsTheWidget`);
  - Changed outputs: SceneRendering 3.29.0 → 3.30.0 (branch `claude/idle-cycles`): the tired seated child's minute above, and
    his still is his seat's first frame; everything else, the fine seated child included, is drawn as in 3.29.0 (`release-poses`
    unchanged: Release draws no drawn frames); no engine, fingerprint or replay number moves.
- The drawn figure's still poses keep their scarf still (2 December 2026; Roger: "你累了坐着或者是静态的时候，你的围巾是不会动
  的呀"; branch `claude/drawn-frames-handover`): the child's stand, standYawn, seated, seatedYawn and knees and the grown-up's
  seat and stand (`middle-seat-b`, `middle-stand2b`) hold the scarf's tail still (composited from each loop's frame 0, nothing
  generated, every other pixel unchanged), in the widget's fonts (484 fonts, 24,368,612 bytes) and the app's drawn Home (seven
  clips repacked). The bake's seam check lets a loop that barely moves close on its own largest step. Internal and Beta only.
  - Changed outputs: None (no engine, SceneRendering or stored-data version moved; replay numbers do not move).
- The drawn widgets draw no line over the moving figure (2 December 2026; Roger: "下面还有那一行字遮住"; branch
  `claude/drawn-frames-handover`): the diagnostic line only over a still; over the moving picture its words are the picture's
  accessibility label (`DrawnFigureLightScene.words`), which VoiceOver and the simulator check read. Internal and Beta only.
  - Changed outputs: None (no engine, SceneRendering or stored-data version moved; replay numbers do not move).
- The scene Home's figure from the drawn frames, not the rig (1 December 2026; Roger: "我非常不喜欢那个骨架，……跑步的动作啊什么的
  都十分僵硬"; D-UI-23; branch `claude/drawn-home`, merged into the work branch the same day; handoff
  [docs/handoffs/drawn-home.md](docs/handoffs/drawn-home.md)). The Debug, Internal and Beta app only; Release carries none of it:
  - `tools/drawn-home/pack.py` packs the widget bake's sources into `App/DrawnHome/`: 16 clips (the grown-up's and the older
    man's walk, stand and seat, the grown-up's and the child's run, the child's six loops and two sequences), every second frame
    of the 30 fps loops, cropped to their ink, lossy WebP with lossless alpha, 14.2 MB; `check` compares them with the sources;
  - `SceneFrameReels` chooses the clip for the day's state and age (the widget's table), `SceneFramePlayhead` plays it at the
    clock's time with a 0.3 s dissolve between clips, `SceneFigureFrames` decodes the frames (ImageIO, up to 24 MB kept), and
    `WatercolorFigureLayer` draws them, moving and still, where the scene Home sets them; no bone of the rig is drawn there;
  - Release leaves every `drawn-home*` file out (project.yml); the release harness refuses them there and requires them in
    Internal and Beta (check 4); `BuildVariantGuardTests.drawnHomeFramesAreNotInRelease`;
  - Changed outputs: SceneRendering 3.28.0 → 3.29.0 (`280a4145`): the scene Home's figure is drawn from the drawn frames;
    everything else draws as in 3.28.0 (`release-poses` unchanged); no engine, fingerprint or replay number moves.
- The scene Home without its notes (1 December 2026; Roger, on the Beta: "人上面有那个 energy you today recovery 那些东西，完全就是就是
  一个累赘，完全就是遮住的，一点用都没有。那一块要整个去掉，就整个 app 给它做的干净一点"; D-UI-23; branch `claude/scene-home-no-notes`, merged
  into the work branch on 1 December 2026). The scene Home is in the Internal and Beta builds only; the onboarding tour is in
  every build:
  - no Energy, You today, Recovery or Day so far note on the picture in any state, and no leaders or list of them; the readings
    are the Notebook's Today cards, each opening the same page. The sky's piece and the figure still open the Energy page and
    today's age by touch, hidden from VoiceOver as before;
  - the text column (the date, a landing card, the verdict) stands on the picture while it ends above the figure, and otherwise
    scrolls in a view that ends above it (`SceneTextColumn`, what `SceneAnnotationLayout` kept for the text; the scroll view is
    `scene.textScroll`, was `scene.notesList`);
  - the Notebook's handle stands between the ground line's low end (or the figure's lowest reach) and the strip; the
    composition and its 112 pt of ground room are unchanged;
  - the opening: the strip and the handle follow the verdict at 0.39 s, all at rest in about 0.95 s (1.09 s with the notes);
  - UI tests wait for the day's verdict (`scene.dayVerdict`); DEBUG's `-DVSceneMarks YES` (was `-DVFigureReach YES`) also marks
    the handle's target, since the handle is hidden from VoiceOver; `testSceneNotesNeverOverlapTheText` and
    `testSceneNamesTheFigure` are gone, `testSceneAnnotationsOpenTheirPages` became `testSceneHomeHasTheVerdictAndTheNotebook`;
  - the onboarding tour's example has no notes either (it showed "Energy · Clear until 2:40 PM" beside the sun and
    "Recovery · Strained" under the slope), so the tour shows what Home shows;
  - removed with them: `SceneHomeWords`, `SceneHomeText`, the `sceneNoteName` and `sceneNoteValue` text styles and font roles,
    `TourPage.exampleClearUntil`;
  - strings: the four `scene.annotation.*` keys removed (`.a11y`, `.road.spoken`, `.pending`, `.separator`);
  - the words' ink has two zones, the sky's top and the ground (`SceneInkTable`; the sky's middle went with the notes), and
    `tools/watercolor-art/check_scene_ink.py` holds the date, the verdict and the handle's caption where it stands now: all
    hold 4.5:1, the least 4.63:1 (the date's quieter ink, rain at 17:57), the caption 5.01:1 (4.80:1 at its old place);
  - Changed outputs: None (no engine, SceneRendering drawing or stored-data version moved; replay numbers do not move).
- The UI text pass (28 November 2026; Roger, after the before and after mockups of the
  [UI text audit](docs/reviews/2026-11-25-ui-text-audit.md), section 4: "那目前这样的话就就先改吧"; branch `claude/ui-text-pass`, not
  yet merged into the work branch). D-UI-22 applied to seven items:
  - the scene Home has no why line under its verdict (L1); the notes say it, and the measured text block gives them its height;
  - no picture glosses (L6): the Notebook's cards and week rows show the plain name alone, the Recovery card has no "Gentle"
    under its state, and the metric pages drop "In the picture: …" (each keeps its first sentence);
  - the tour's example carries Home's own notes, "Recovery · Strained" and "Energy · Clear until 2:40 PM"; the sky
    card loses its title (L12);
  - the focus card's progress word is the timer shape's VoiceOver value only, and the next step reads "Then walk 5 min"
    (L13);
  - the session-end sheet has no cost sentence and no caption; the facts open the card, and "Focus ended" is its heading for
    VoiceOver (L14). The cost sentence still ends the Live Activity;
  - unchanged on Roger's word: "Start focus" and its first-use lines (L3), the handle's caption for the first three openings
    (L4). D-UI-20 item 2 reworded: when the notes do not fit they become a list, and nothing ever covers the figure;
  - strings: 26 keys removed (`scene.why.*`, `home.notebook.word.*`, the tour's four note keys and the sky card's title,
    `focus.endSheet.caption`), three VoiceOver labels added (`focus.progress.*.a11y`), six values changed (four metric pages'
    lines, the two next steps);
  - Changed outputs: None (no engine, SceneRendering drawing or stored-data version moved; replay numbers do not move).
- The drawn-figure widget plays the day's age as drawn packs (28 November 2026; Roger, 27 November: "我主要是想把整一套动画都推到
  主线上，然后合一下看看效果怎么样", and 28 November: actions and ages are packs to combine freely, no set final; branch
  `claude/drawn-frames-handover`; hand-over: [docs/handoffs/drawn-ages.md](docs/handoffs/drawn-ages.md)). Internal and Beta
  only:
  - eight packs baked into the drawn figure's table (`ages`): the child's run; the grown-up's walk, stand, seat and run; the
    older man's walk, stand and seat (`tools/widget-bake/drawn-ages/ages.json`, `drawn_bake.py bake --ages`). The older
    man's walk (Roger's pick of the evening of 28 November 2026) plays 3 s on 30 lanes with the first 3 s shutter; his stand
    and seat had a small hole beside the ear filled;
  - one table chooses the pack for each state (WidgetCore's `DrawnFigurePlays`); with no pack, the child's drawings play as
    before. A day with body age off is the grown-up's;
  - a pack starts as the clips do since the start rule below: a cold timeline's first second is the pack's own first frame
    (`DrawnFigureLoops.startClip(for:)` for a pack); the packs' pure files and `DrawnFigureAgesTests` build and run on Linux;
  - a beta Settings row, "Widget clip (beta)", plays any pack the table holds (`DrawnFigureClipPreview*`, App Group key
    `LongroadDrawnFigureClip`; both are release-harness needles for Release);
  - the stopwatch below names the pack an entry showed where it was picked in "Widget clip (beta)" (`Event.clip`, an optional
    field; its page: "Picked in Settings: Grown-up · Walk"), never the day's own choice, which would name the day's age and
    state (branch `claude/integrate-next`, 28 November 2026). `DrawnFigurePrototypeTests` builds and runs on Linux; its two
    scene tests moved to the Mac-only `DrawnFigurePrototypeSceneTests`;
  - 484 drawn fonts, 24,432,260 bytes (313 and 14,447,312 before); the bake's total cap raised on purpose from 16,000,000 to
    25,000,000 bytes. Owed before any release: the illustrator's written consent for the generated frames;
  - Changed outputs: None (no engine, SceneRendering or stored-data version moved; the stopwatch's record, a beta-only
    cache file, gains one optional field with its version unchanged; replay numbers do not move).

- The drawn widgets start moving within a second, and the start is seamless (27 November 2026; Roger, TestFlight 2171.2: the
  picture came at once, then both widgets stood still a long, unpredictable while, and jumped when they began to move; branch
  `claude/widget-smooth-start`; the handoff's
  [pitfall](docs/handoffs/widget-animation.md#pitfall-a-warm-up-must-look-like-the-first-frame-27-november-2026)). Internal
  and Beta only:
  - A cold timeline's still lasts 1 s, not 8 (`DrawnFigureTimeline.warmUp`): the placeholder has been the finished picture
    since 26 November, so the 8 s were only waiting.
  - That still is the clip's own first frame (WidgetCore's `DrawnFigureStartFrame`): the frame due at the moving entry's date,
    the plain text "0:00" in the font of the lane whose own frame it is, laid twice as the two lanes open at that date lay it,
    at the clip's place, size and scale, one font and no timer; both lanes draw the same PNG, alpha binary, so the switch
    shows only the next frame. The
    placeholder and the gallery's snapshot draw it too. The drawing's still where that font or table entry is missing; the
    kill switch, Reduce Motion and Always-On as before; the line says `■ first frame: moves in a moment`.
  - A stopwatch the phone shows: the extension records its launch, each placeholder, snapshot and timeline request with its
    time, and each entry drawn (still or moving, how late against its date) in a JSON file of 60 events in the App Group
    container (SceneRendering's `DrawnFigureStopwatch`, the widget's `DrawnFigureStopwatchLog`); Settings' "Widget start times
    (beta)" lists each drawn widget's latest start in milliseconds, with the build; Delete All Data removes the file. Only
    event kinds, widget kinds and sizes, the build and times; no required-reason API. Release carries none of it (three new
    Release-only needles).
  - Linux: WidgetCore's drawn-figure files build and their tests run (`pureWidgetCore`; `DrawnFigureDrawing(parameters:)` and
    `decide(parameters:)` moved to `DrawnFigurePrototype+Scene.swift`); `DrawnFigureStartFrameTests`,
    `DrawnFigureStopwatchTests`, and the bake's `InstalledFirstFrames` on every baked clip and frame.
  - Changed outputs: None (no engine or SceneRendering version moved: the stopwatch's file draws nothing).
- The grown-up's walk no longer shakes (26 November 2026; Roger on TestFlight, most likely 2062.2: "走路的时候会非常地就是会
  抖动卡顿"; lane `claude/fix-middle-walk`; every build). His long coat traded thighs within one 240 Hz step as his knees passed,
  so each edge of the coat reversed in a frame twice a stride (its back hem corner 100 PSD px forward, then 32 back). The coat
  now trades thighs over 0.8 of the thigh's length of the knees' separation (FigureRig's `FigureSkin.skirtCross`, the lab's
  `SKIRT_CROSS`; 0.08 lab units before); a full stride still opens it to the thighs; standing, with his knees close, it is the
  two thighs' blend and hangs nearer her drawing (its hem up to 35 PSD px, about 6 pt, from before); seated it is unchanged. New
  checks: `BodyMotionTests` (no slot of any body kinks more than its legs, walk and run, four slopes),
  `CoatTests.strideOpensFully`. Changed outputs: SceneRendering 3.27.0 → 3.28.0: the grown-up's coat in every posture
  (`release-poses`: the 13 `middle` cases and `walk stops middle drained 60 s`; the child and the older man unchanged);
  `lab-character-middle.json` regenerated from the lab (only the coat's meshes move; the other lab goldens only record the new
  `rig.js` digest). No engine output or stored data changes; replay numbers do not move.
- The scene Home's Notebook handle and notes (26 November 2026; Roger, TestFlight 2153.2: the handle could not be dragged, only
  tapped, and the notes covered the figure; branch `claude/fix-scene-home-handle-notes`; the UI plan handoff's pitfalls):
  - A drag up from the handle, the picture, its words or the strip pulls the Notebook's paper up under the finger and opens it
    past 96 pt or a throw (`NotebookMotion.Pull`, `NotebookPull`); the list of notes keeps its own scrolling, and the drag is
    no longer switched off when the notes are a list. The handle is one gesture: tap, press wash and pull.
  - Every note, "You, today" included, keeps 8 pt off the figure's measured reach per body, posture group and slope tier
    (`FigureReach`, held by the app probe's `check-reach`); the notes' list ends above the figure. About 1.4% of swept states
    now show the list instead of notes on the picture.
  - Changed outputs: none drawn (`release-poses` unchanged by it); the host's layout of the words over the picture.
- A widget's first picture (26 November 2026; Roger, TestFlight 2153.2: right after an install the drawn widget showed black,
  then a box, then the picture; branch `claude/fix-widget-first-frame`; the handoff's
  [pitfall](docs/handoffs/widget-animation.md#pitfall-black-then-a-box-before-the-first-picture-26-november-2026)):
  - Every build: the Hillside Walker's placeholder and gallery snapshot are the gallery's sample (`SceneEntry.isSample`), drawn
    unredacted (`unredactedSample(_:)`), so WidgetKit's placeholder redaction no longer masks the painted scene into grey
    blocks. Real entries keep the system's redaction.
  - Internal and Beta only: the same for the drawn prototype; the motion test drawn unredacted (no one's data in any entry);
    its first seconds' still asks no font (WidgetCore's `DrawnFigureMotion.motionTestStartsStill`,
    `DrawnFigureLoops.motionTestTile`), and Reduce Motion or the kill switch draw the walking still instead of an empty
    square; each request logged (`DrawnFigureRequestLog`).
  - `WidgetPlaceholderGuardTests`; the simulator check films the first 10 s after each Add Widget and judges them
    (`first_frames.py`, step 4b) and keeps the widget's log; its script test stands in for `tools/mac-disk-room.sh`, which it
    lacked since `5969c948` (9 of its 16 tests failed there).
  - Changed outputs: None (no engine or SceneRendering version moved).
- The drawn widgets after TestFlight 2062.2 (23 November 2026; Roger: a slight flicker and stutter, black after a few days until
  the app was opened, black for several seconds after an install; notes:
  [docs/reviews/2026-11-24-widget-black-and-flutter.md](docs/reviews/2026-11-24-widget-black-and-flutter.md)):
  - Internal and Beta only:
    - drawn timelines that never wait for the app: the next within 3 h, a placeholder within 1 h, an entry at each UTC day's
      start (WidgetCore's `DrawnFigureTimeline`);
    - the still for a cold timeline's first 8 s;
    - every picture's alpha binary and blue-noise dithered, so one, two or three lanes look alike;
    - sequences A and B retimed from 12 to 10 fps by optical flow (`drawn-sequences/*-played/`);
    - a 15 fps seated probe in the medium motion test;
    - fonts 283 → 313, 14.87 → 14.45 MB.
  - Every build: the Hillside Walker's store gate reads a schema marker it cannot open (before the first unlock after a
    restart) as `unreadable`, retried in 30 minutes, no longer as a version mismatch that waited for the app.
  - The simulator check reads the widget extension's memory (`memory.py`, 24 MB budget).
  - Changed outputs: None (no engine or SceneRendering version moved).
  - Changed bundle data, Internal and Beta only: `drawn-loops.json` entries gain `alpha` and `resampling`, lose `copies`, and the
    table gains `probes`.
- The first day, and the scene Home as the test builds' only Home (21 to 23 November 2026, the UI plan's change 2, U-10 and
  change 1's first two steps; lane `claude/ui-plan-first-day`, [its note](docs/reviews/2026-11-21-ui-plan-first-day.md)):
  - Every build:
    - the Apple Watch night history is read during onboarding, without the engine, and replayed once at "Get started"; before
      onboarding is completed a HealthKit observer's delivery drives nothing (`OnboardingPipelineHold`);
    - the last onboarding page, Home's first-run line and its page say when the first picture comes, from a read-only count of
      the watch's nights by the engine's own gate and band rules (`AppleNightHistory`, held to `EngineRunner` by a parity test;
      `FirstPictureOutlook`): "Your first picture arrives today" only when last night is scored, "tomorrow" otherwise, and the
      page as it was without a history;
    - the tour's picture page has two rows and fits one screen; focus is taught in the session entry until the first walk.
  - Internal and Beta only:
    - the scene Home draws its own first run, its morning without a sleep record and the entitlement's pending seconds: the
      notebook's paper with the pencil's road and figure, the first-run words, and two links, "See an example" and "What
      comes when" (`SceneHomeSketch`);
    - the first painted picture, arriving while Home is on screen, blooms in over the paper (`Opening.paintBlooms`);
    - over a painted, unsettled picture the first run's links and the backfill's rule take the picture's ink, as its words do
      (`SceneHomeSketch.Plan.penTakesWordsInk`); on paper they keep the pen's colours;
    - the "Home: Picture / Classic" row in Settings is gone. Release still draws only the classic Home.
  - Changed outputs: None (no engine or SceneRendering version moved).
  - Changed stored data: `AppPreferences` gains `focusIntroduced` (additive: written only when true, absent reads false; kept
    local on a restore; `docs/schemas/app-group-values.schema.json`). Internal and Beta only: the user default
    `LongroadHomeStyle` is no longer read or written.
- The scene Home's composition and the Notebook's handle (21 November 2026, the UI plan's change 4, U-4 and U-5; lane
  `claude/ui-plan-scene-home`, [its note](docs/reviews/2026-11-21-ui-plan-scene-home.md); Internal and Beta builds only). The
  figure keeps its size; the ground's low end goes from 0.707 to 0.75 of the height, the figure with it, and keeps 112 pt over the
  foot's top (it binds on 375 x 667 and 390 x 844 pt); the sky's piece stays. A handle on the sand between the ground notes and
  the strip shows the swipe up: a 36 x 5 pt grabber and, until the Notebook has been opened three times, "Swipe up for the
  Notebook" / "上滑打开笔记本"; a tap opens the Notebook. Changed outputs: SceneRendering 3.26.0 → 3.27.0: the full-screen
  composition only (`SceneLayoutMetrics.FullScreen.groundY`, `groundRoom`; `SceneRenderContext.screenBottomInset`, new, default
  0); the framed picture, every widget family and the figure's poses are unchanged (`release-poses` unchanged). No stored
  fingerprint covers the full-screen composition, so none moves; the scene Home's screenshots change. Changed stored data, Internal
  and Beta only: the app's user defaults gain `LongroadNotebookOpens` (additive; never in the App Group or a backup).
- The UI plan's small fixes (21 November 2026; U-8, U-9, U-11; lane `claude/ui-plan-small-fixes`,
  [its note](docs/reviews/2026-11-21-ui-plan-small-fixes.md); every build):
  - the Notebook hub's road card and the Day so far chart measure the projected steps' label and keep it inside the card:
    beside the dashed line's end, or over it at the largest text sizes (`ProjectionLabelFit`);
  - the three-stroke tally and the words "High / Medium / Low confidence" are gone from the UI (Roger: "直接删掉把握大小这个说法，
    用户要确定性"). "Early estimate" stays on the body age; the Recovery page says "There isn't enough data yet, so the slope
    holds at gentle." The engine's confidence is untouched;
  - the hub's week tab is "Last 7 days" / "最近 7 天", and the figure's heads stand in the column of the morning they belong to.
  - Changed outputs: None.

- Relay lanes for the drawn sequences (`7b4ff08d`, 19 November 2026; Internal and Beta builds only; Roger, on TestFlight 1975.2:
  the motion test "闪的很严重", the prototype's yawn too; in TestFlight 1980.2). Each sequence frame has its own lane, open two
  frames of every L seconds through two pulse shutters (`LRDrawnPulse<L>-Regular`, the square for seconds values 0 mod L), its
  font holding that frame and the one before, its picture timer turning from one to the other inside the window: two lanes draw
  the frame due at every moment, every frame change is one timer's change of glyph, and any timer may be up to one frame
  (100 ms) late, each on its own, without a blank moment or a pose but the one due or the one before it (WidgetCore's
  `DrawnFigureSequenceLanes`, `tools/widget-bake/lanes.py`'s relay simulation on the baked fonts). The pictures are baked with
  alpha 1 - sqrt(1 - a), so two copies give the drawn frame. The sequences play at 10 fps (drawn at 12): A 10 s on 100 lanes
  (300 timer texts), B 6 s on 60 (180). Fonts 229 → 343 (13.37 MB in the widget and again in the Internal and Beta app);
  sequence fonts 4.78 → 8.05 MB. Changed outputs: None (no engine or SceneRendering version moved; SceneRendering stays 3.24.0).
  Changed bundle data, Internal and Beta only: `drawn-loops.json`'s sequence entries gain `pulseFont`, `pulseFile`, `sourceFps`
  and `copies`, their `lanes` and `frames` become F L; a sequence without a pulse or with the old 2F lanes is refused
  (`Sequence.isUsable`) and its drawings play their loops. The six loops, their 180 fonts and the blink are byte-identical.
  Tests moved: `DrawnFigureLoopsTests` (the lane dates, the bundled sequences), `BuildVariantGuardTests` (F L fonts a sequence and
  one pulse per period), the bake's tests (47); the release harness reads every font the table names.
- The drawn widgets play multi-second sequences, and their timers hold still (`a2e2ec9f`, 19 November 2026; Internal and Beta
  builds only; Roger, on TestFlight 1970.2: the motion test walks, sharp, "但是没有动作变化"; in TestFlight 1975.2). Sequence A
  (`walkStopStretch`, 10 s: walk, slow stop, arms overhead, walk) for the fine walk and stand and the motion test; sequence B
  (`tiredYawn`, 6 s, a standing yawn) for the two tired yawns; the seat and the knees keep their loops; a sequence the bundle
  cannot play leaves the loop, and the diagnostic line names what plays. Baked by `drawn_bake.py bake --sequences` from
  `tools/widget-bake/drawn-sequences/` (or `assemble`, cut from the drawn loops and flagged `assembledFromLoops`), at 12 fps on
  2F lanes (replaced by the relay lanes above the same day). Every timer refuses content transitions, the lanes animate nothing,
  and the lanes' reference date is the hour's start less a minute, so entries and reloads within the hour draw the same timers.
  The simulator check takes 48 screenshots 0.25 s apart and counts changes of action. Changed outputs: None (SceneRendering stays
  3.24.0). Changed bundle data, Internal and Beta only: `drawn-loops.json` gains `sequences` (additive; unknown fields are
  ignored); 181 → 229 fonts. Tests moved: `DrawnFigureLoopsTests`, `DrawnFigureDiagnosticTests`, `BuildVariantGuardTests` (the
  sequences' fonts exactly the table's), the bake's tests (44), the simulator check's `test_analyze.py`; the release harness requires sequence A in Internal and Beta.
- A light picture while the prototype's loop plays, and a breadcrumb (`d0d79ebb`, 18 November 2026; Internal and Beta builds
  only; Roger, on TestFlight 1962.2: the prototype was a black box while the motion test moved; in TestFlight 1970.2). While a
  loop plays, the drawn prototype draws SceneRendering's new `SceneDrawnLightView` (the sky as a plain gradient in the picture's
  colours, the ground line, the loop at the still's place and scale) instead of the painted scene with its caption and buttons;
  the painted scene stays wherever the still is drawn. Each drawn-figure widget writes what it last drew (the line, the picture,
  the family, the dates) to the App Group's defaults, `widget.drawnFigure.prototype` and `.motionTest`; nothing reads it yet,
  Delete All Data clears it, the backup leaves it out. Changed outputs: None (SceneRendering stays 3.24.0: the view is new and only
  the prototype draws it, so every other picture draws as before). Tests moved: `SceneDrawnFigureTests` (the light picture, Mac
  only), `BuildVariantGuardTests` (the breadcrumb's names inside `LONGROAD_FREE`).
- The loops at 3x, drawn pixel for pixel (`29e8a487`, 18 November 2026; Internal and Beta builds only; Roger, on TestFlight
  1962.2: the motion test "能动但是清晰度感觉差（模糊）"; in TestFlight 1970.2). The six loops are baked at 3 pixels a point of the
  170 pt reference (`drawn_bake.py`'s `SCALE`; 2 before), and a tile is never drawn larger than its natural side (`edgePx /
  scale` points), so one tile pixel lands on one device pixel of a 3x screen; the motion test draws the walk at that size with its
  corner on the pixel grid (WidgetCore's `DrawnFigureTile`, `Loop.scale`). The drawn loops get their own font cap, 1.5 MB a loop.
  Changed outputs: None (no engine or SceneRendering version moved). Changed bundle data, Internal and Beta only: the 181 loop
  fonts rebaked under the same names, 2.81 → 5.33 MB (decoded 1.65-4.81 MiB a loop); `drawn-loops.json` keeps format version 1,
  its `scale` now 3 and read by WidgetCore; both Info-Prototype.plists unchanged. Tests moved: `DrawnFigureLoopsTests` (the tile
  arithmetic), the bake's tests.
- The drawn-figure widget prototype says why it is still, moves in every Home Screen style, has a loop for every drawing, and has
  an ungated motion test (the night of 18 November 2026; Internal and Beta builds only; Roger, after TestFlight 1953.2: "widget还是
  没动"): a diagnostic line at the widget's bottom edge (WidgetCore's `DrawnFigureDiagnostic`: "▶ walk loop · full colour",
  "■ still: Reduce Motion is on", the fonts or the table missing, a placeholder instead of the app's scene); the loop plays in full
  colour and in the tinted and clear styles (a one-ink figure, SceneRendering's `SceneDrawnMotionView`), in StandBy and over a
  sketch, the still only for Reduce Motion, Always-On and a loop the bundle cannot play; four more loops (`standYawn`, `seated`,
  `seatedYawn`, `knees`, Veo 3.1, frame 0 the still itself), so all six drawings move (181 fonts, 2.81 MB, at most 2.21 MiB decoded:
  one loop plays at a time); "Longroad — motion test (MVP)" (`MotionTestWidget`: the walk on a plain sky, no scene or decision, and
  in medium a shutter and a timer probe); the loop fonts also bundled and registered in the Internal and Beta app
  (`App/Info-Prototype.plist`), as the October MVP did; `tools/widget-sim-check.sh` (a SpringBoard-driving UI test on the
  Internal configuration, `Longroad Widget Check` scheme, and a count of the distinct pictures each widget shows). Changed outputs:
  None (SceneRendering stays 3.24.0: only the prototype sets a moving picture).
- The drawn-figure widget prototype moves (18 November 2026, D-UI-21; Internal and Beta builds only; Roger, after TestFlight
  1826.2: "手机桌面上的widget完全不在动"): the walking drawing plays a one-second loop of 30 frames with the timer-font technique
  (plan A of the widget animation plan, its gate 0 skipped for the prototype at his request), a transparent tile at the still's
  place, continuously on a full-colour small or medium Home Screen widget, the still everywhere else (WidgetCore's
  `DrawnFigureMotion`, `DrawnFigureLanes`, `DrawnFigureLoops`; `Widget/DrawnFigure/DrawnFigureLoopView.swift`; SceneRendering's
  `SceneDrawnFigure.Motion`). The loop is baked from a folder of drawn frames by `tools/widget-bake/bake.sh --drawn`
  (`drawn_bake.py`, with its checks and tests): the walk from `tools/widget-bake/drawn-frames/`, 30 frames Veo 3.1 made from the
  illustrator's walking drawing (`Widget/DrawnFigure/PROVENANCE.md`); a stand-in loop, which the bake can make to try the
  pipeline, is refused by the release harness in Internal and Beta. The fonts are registered by `UIAppFonts` in an Info.plist
  only Internal and Beta read (`Widget/DrawnFigure/Info-Prototype.plist`); Release carries none of it (project.yml,
  `tools/check-release-harness.sh`, `BuildVariantGuardTests`). Changed outputs: None (SceneRendering stays 3.24.0: nothing outside
  the prototype sets a motion, so every picture draws as before).
- `claude/product-v3` merged into the work branch (17 November 2026; Roger: one line carrying all the recent work, so a
  TestFlight build has everything): the scene Home and the Notebook behind the Beta-only switch, the metric pages, the calm
  figure and the figure's actions as animation join the action pruning on one line. How each overlap was settled (Roger, 16–17
  November 2026): what plays when is the pruning's (the packs by age, energy and recovery, their cues, walking stops and six
  clips, `hands_on_knees_once`, the re-keyed yawn and wipe with the face map and `bowRoom`; product v3's four-gesture tables are
  gone, and the clips the pruning retired, `look_around` and `nod` among the ones product v3 keyed afresh, stay bundled in no
  table); how the body moves into and out of the ground seat, the coat, the stick, the reader, the look-at and the elbow are
  product v3's (its lowering and rise, `SeatedCane.swift` in place of lane E1's cane hand-over `propShares`/`carryPlan`/
  `releaseProp`/`LabJoints.caneAt`, its `ClipKinematics.resting(onLeg:)` and `opened` in place of lane C's `restOnLeg` and
  `clearReach`). Kept from both: lane E1's `coverTargets` on product v3's seat; the calm figure's bridged changes and settled
  entry, which the walking stops now go through too. Four combinations where the pruning's picks met product v3's body, in
  FigureRig and the lab alike: the older man's seated yawn takes his near hand from the stick to his mouth while the stick stays
  on his shoulder (`RigSkeleton.SeatCane.release` counts a near-hand target in the head's space as it counts the book's in the
  chest's); the hand's come-off from the shaft to the knee is gradual (`RigSkeleton.seatHandOff`, 0.4: it jumped 178 PSD px in a
  frame as he rose on the steep tier, 31 in the seated doze); product v3's hand-on-leg rule applies as the hips come down only
  (the recovering stand's `hands_on_knees_once` kept its palms on its knees); the body track's look gives way to an override
  gesture that turns the head (the reading hold's look held the head down through the seated yawn, the grown-up's arm folding
  shut). Found and not cured: product v3's resting seat pops the grown-up's near hand 65 px down the shin and back on the flat
  tier from its second turn (`StateClipsTests` holds it at that). Merged again the same day with the work branch's later head
  (`a8348c23`: the drawn-figure widget prototype, the next entry, and its Mac results): the prototype is unchanged on this line;
  `BuildVariantGuardTests` and `tools/check-release-harness.sh` carry both lines' Beta-only items (product v3's choice of Home
  and the prototype widget). Changed outputs:
  - SceneRendering: product v3's 3.21.0 (the full-screen composition) and 3.22.0 (the calm figure and the figure as animation),
    built in parallel with the work branch's own 3.21.0 (the eye) and 3.22.0 (the pruning), take the next free numbers as
    docs/architecture.md says for parallel bumps: 3.23.0 and 3.24.0; the line is at 3.24.0, whose note says what the merge draws.
    `release-poses`: `moving reading`, `moving resting`, `home standing 20 s`, `home resting 20 s` and
    `home reading 45 s` moved against both lines; `moving standing` and `still reading` are product v3's (new against the work
    branch); every other case as on both. `FigureBodyFit.measured["old"]` stays product v3's 0.966 (the probe's measure). Tests moved: `SceneRenderingPackageTests` (the version);
    `RigPoseSourceCalmTests` and `RigPoseSourcePostureTests` (Mac only: the packs' source, the
    motion lane's beats), FigureRigTests' `CalmFigureTests` (the packs' tables), `GroundSitTests` (`grownUpRestingSeat` held at
    product v3's choreography's kicks, `olderManSitsAndRises` about product v3's stick, the seats' tables the packs'),
    `StateClipsTests` (a pick over a seat that pops by itself adds nothing to it), `HomeLivelyTests`, `ActionStageTests`; the
    probe's `checkCalm`, `checkGroundSit` and seam windows. Goldens regenerated (`export_clip_poses.js`, the reference and the four bodies); the lab's `test_player.js`
    `player` fingerprint `fe4c77cf…` (966b7d67… here before, 1d21136d… on product v3). No engine version, replay number or stored byte moved (SceneEngine 3.13.0, the pruning's,
    is the only engine change on either side).
- The drawn-figure widget prototype (17 November 2026, D-UI-21; Internal and Beta builds only): a second Home Screen widget,
  "Longroad — drawn figure (prototype)" (small and medium), shows the Hillside Walker's picture with the figure as one of six
  drawings of the child: five AI-made in the illustrator's manner (standing; standing yawning, the tired stand and walk; bent
  over, hands on the knees, only after a workout; seated, leaning back; seated yawning) and her own hand-painted walking child,
  not generated (her original parts as she painted them, the colour brought to the others'; walking and running in the fine
  column), chosen by posture, energy band and `recovering` (WidgetCore's `DrawnFigureDrawing`); SceneRendering draws a
  supplied still in place of the figure's still (`SceneDrawnFigure`, the environment's `sceneDrawnFigure`) where the rig figure's
  origin lands. The Release build neither registers the widget nor compiles its code nor bundles its drawings (only the packages'
  unused seam and two gallery strings are compiled in; project.yml, `tools/check-release-harness.sh`, `BuildVariantGuardTests`);
  the harness also fails an Internal or Beta build whose widget lacks the table or a drawing it names, and the widget logs a fault
  when one cannot be read. The drawings' provenance is in `Widget/DrawnFigure/PROVENANCE.md`, bundled nowhere. Changed outputs:
  None (SceneRendering stays 3.22.0 on the work branch, 3.24.0 on the merged line above: nothing sets a drawn still outside the
  prototype, so every picture draws as before).
- The action pruning, lane B (14 November 2026; [docs/research/2026-11-14-action-pruning.md](docs/research/2026-11-14-action-pruning.md),
  section 10; Roger: only actions that show the body's state, a pack for each age, nothing that reads as sad or unwell): the
  figure's trigger tables become packs by the age drawn, the energy column and whether the body is recovering from a workout
  (`FigurePacks`, at least three body-state picks in every standing cell; the looks, the nod, the shrug, the head scratch, the eyes
  shaded, the pebble kick and the stone chain retired from every table, still bundled); the walk stops now and then by age and
  energy (the tired child for a deep breath, the grown-up with a hand on his back, the older man on his cane and sitting on the
  ground), seeded, joining at a random phase, never during a focus session's walk; a check-in plays its tell once (a yawn when
  tired); the dead long-seat cue is removed. Changed outputs:
  - SceneEngine 3.12.0 → 3.13.0: `SceneParameters.recovering` (E(t) above the resting threshold 0.1, whatever the posture) and
    `SceneSnapshot.recoveringUntil` (when it ends; the expansion turns it off then and adds it as an entry time). Both are written
    only when set, so every composition at rest encodes and expands bitwise as 3.12.0 apart from `sceneVersion`
    (`MorningTierGoldenTests`' hashes unmoved). New golden: `RecoveringSceneTests.recoveringHash` (`0x916b_fa86_bf85_87f1`, the
    morning-tier grid recovering, off libm). `BasePostureSchedule.recoveryEnd` is the scan 3.9.0 already made, shared. Tests moved:
    `SceneEnginePackageTests` (the version); `SceneServiceTests.exerciseEndedRecomputesRecovery` checks the recovering end
    (Mac only). No replay number moves (the scene is not replayed).
  - SceneRendering 3.21.0 → 3.22.0: the packs, the walking stops, the check-in's tell, VoiceOver's "stopping for a rest now and
    then" on a walk that stops; with lane A's merge, the tired column's heavy blinks (set on the stage drawn when the band crosses)
    and the reference's `childDay` walk on a child day (stills of a child day's walk draw its contact pose); `seat_yawn` kept off
    the resting seat (it tears the near arm's fold by up to 153 px on 18°, `FigurePacks.waiting`). `release-poses`: "home standing 20 s" and "home reading 45 s" moved (the new tables' picks; every
    still, walk, run and stretch case as before); the probe's seated-picks seam windows follow the new picks (on 18° the near
    forearm's fold over the seat opens up to 2 hole px and 5 speck px in the seat's deep breath and its own loop, frames the old
    table's nod and yawn used to cover: the seat's art, allowed for that step as `export-sit` allows 1). Tests
    moved: `SceneRenderingPackageTests` (the version), the table pins in
    `FigureActionsRenderingTests`, `FigureBodyRenderingTests`, `RigPoseSourcePostureTests`, `SceneAnimationHoldTests`,
    `SceneVocabularyTests` (the catalog count).
  - FigureRig (no version constant): `FigureActionTriggers.recommended`, `.resting`, `.reading`, `.older`,
    `FigurePostureTriggers.recommended`, `.older`, `forAge(_:)`, the `longSeated` cue and its detector removed; FigureRig's goldens
    (the player, the walks, the bodies) unmoved: no clip, walk or player option changed. Tests moved: `ActionStageTests`,
    `GroundSitTests`, `HomeLivelyTests` (the tables they pinned).
- The grown-up's hands on a raised knee (14 November 2026, lane C of the action pruning): on the ground seat's 5°, 11° and 18° tiers,
  and as he stood up on every tier, the grown-up's knee came nearer his shoulder than his arm (the forearm 53 PSD px longer than the
  upper arm, a hand of 65) can fold to, and the knee targets' four-pass hand landing (`ClipKinematics.reach`, the lab's `armReach`)
  ended on another fold every frame: his elbows turned over and his hands jumped 22 to 600 PSD px in a frame. A hand target in a
  thigh's or a shin's space nearer the shoulder than the arm reaches with its wrist a hand's length clear of its fold floor now rests
  further down that leg's shin (`ClipKinematics.restOnLeg`, `clearReach`; the lab's `restOnLeg`, `clearReach`; clips/FORMAT.md).
  The reference never comes that near; the older man's far hand does as he stands up on 11° and 18° (it jumped 227 px on 18°).
  (Replaced at the merge of `claude/product-v3`, 17 November 2026, by product v3's limits for a hand resting on a leg or below
  its shoulder, `ClipKinematics.resting(onLeg:)` and `opened`, which hold the same seats; `restOnLeg` and `clearReach` are gone.)
  Changed outputs:
  - FigureRig (no version constant): the grown-up's resting and reading seats and stand-ups, the older man's stand-up on the steeper
    tiers and his far hand in `seat_doze` on 18° (at most 0.2 px). Goldens: `lab-character-middle.json` (the seat's and the
    stand-up's stills, at most 39 px), `lab-character-old.json` (the stand-up's still on 5°, 0.05 px); `lab-clip-poses.json`,
    `lab-director.json` and the TEST-ONLY bodies' goldens change only in their `sources` hash of `rig.js`. Tests moved:
    `StateClipsTests` (the grown-up's resting seat held to every limit on every tier), `GroundSitTests.grownUpRestingSeat` (new).
    No engine version, replay number or stored byte moved.
  - SceneRendering 3.22.0 (the same unreleased version as lane B's packs): Release draws the grown-up's ground seat and its sit-down and
    stand-up, and the older man's stand-up on the steeper tiers, as above. `release-poses`: none moved (the reference). Tests
    moved: `SceneRenderingPackageTests` (the version).
- The older man sits down on the ground and gets up cleanly (15 November 2026, lane E1 of the action pruning; Roger's "老头走着要坐下来"):
  his near hand jumped 111 to 157 PSD px in a frame as he put his cane down and took it up (kicks of 79 to 140), because his planted
  arm faded into the hold's drawn arm over a band the sinking shoulder crossed in three or four frames (and back as he rose); on
  18° an elbow turned back 45° (the joints' places mixed between that arm and the clips'), and the cane, blended between the moving
  hand and its laid place, swept up to 270 px under the ground and slid along it. Now the hand lifts the cane straight off its spot
  as the hips start to sink (2.05 units above the ground) and lets go of it by 1.5, before the shoulder comes down past the grip,
  the arm turned segment by segment to the clips'; the cane travels on and is set straight down behind where the hips come to rest
  (its tip still while he settles); rising, the same the other way (`RigSkeleton.propShares`, `carryPlan`, `releaseProp`,
  `LabJoints.caneAt`; the lab's `propShares`, `carryPlan`, `releaseProp`; the planted arm's fold-out to version 1's is gone; all
  of this replaced at the merge of `claude/product-v3`, 17 November 2026, by product v3's stick, which he keeps on the ground,
  `SeatedCane.swift`). And
  the grown-up's far hand no longer drops 68 px as he stands up on 18°: a covered clip's IK target gives way with the new clip's
  own target on that effector while that one lets go, by (1 − w) / (1 − w · b / p), so the limb is the crossfade of the two clips'
  results (`FigureActionPlayer.coverTargets`, the lab's `coverTargets`, clips/FORMAT.md "Sitting on the ground"; 1 while the new
  target holds or takes hold, so the reference's reading entry and every chain hand-over at full weight are as before). Changed
  outputs:
  - FigureRig (no version constant): the older man's ground sit-down and stand-up (0° to 18°: the near hand at most 30 to 35 px a
    frame as it lets go of the cane and 24 to 32 as it takes it, kicks 13 to 20 px, the elbows folded forward, the cane's tip
    never under the ground or sliding on it), his crouches and the stone seat's chain (lab only, on no table: the hand lets go
    there too and the cane stops part of the way, lifted), `hands_on_knees` on him (at most 1.6 px); the grown-up's stand-up on
    11° and 18° (on 18° the far hand's largest step 30 px, its kick about 7; was 67 and 65). Goldens: `lab-character-old.json`
    (the crouches', the stone seat's and the ground sit's stills and sequences, at most 320 px); `lab-clip-poses.json`,
    `lab-director.json`, `lab-character-middle.json` and the TEST-ONLY bodies' change only in their `sources` hash of `rig.js`.
    Tests moved: `GroundSitTests.olderManSitsAndRises` (new), `GroundSitTests.grownUpRestingSeat` (the 80 px carve-out for the
    drop removed; the steep stand-up held below 40 px for a separate fault, the far hand's rest on the slope,
    `ClipRetarget.restHands`, letting go with a 34 px kick of the far elbow). No engine version, replay number or stored byte
    moved.
  - SceneRendering 3.22.0 (the same unreleased version): Release draws the older man's sit-down and stand-up on the ground (his
    walking stops and the resting and reading postures) and the grown-up's steep stand-up as above; `FigureBodyFit.measured["old"]`
    reach 1.041 → 1.023 (the probe's measure: the cane no longer swings out ahead as he sits; no placement moves, the grown-up's
    1.240 sets the composition and every bundled body is drawn at the layout's scale). `release-poses`: none moved.
- The hands on the knees back in the recovering stands (15 November 2026, lane E3 of the action pruning): a new one-shot clip,
  `hands_on_knees_once` (bend over, the palms sliding down the thighs to just above the knees, two heavy breaths, push off and
  stand), is a pick of the child's, the young figure's and the grown-up's recovering stands, with `wipe_sweat` and
  `deep_breath`, drawn by weight like them (Roger, 15 November 2026: "随机"; no first pick). The stand-in `shift_weight` is out;
  `FigurePacks.waiting` no longer holds `hands_on_knees`. The library's looped
  `hands_on_knees` is unchanged and stays bundled for the goldens: as a pick it could not end, and its near-hand knee target came in
  over four frames from about 100 PSD px away (a 31 PSD px change of step in one frame, 48 on the grown-up; the calm-hands limit is
  about 21). The older man keeps his recovering stand (his near hand holds the cane). Changed outputs:
  - FigureRig (no version constant): the clip added to the bundle; `FigurePacks.product`'s recovering standing tables (the picks and
    no first pick). Goldens: the new clip's stills in `lab-clip-poses.json` and the four bodies' `lab-character-*.json`, and its
    entry in each fixture's `sources` (also `lab-director.json`); every existing frame as before. Tests moved: `PacksTests`,
    `ActionStageTests.olderTables`, `StateClipsTests` (`handsOnKneesPick`, `handsOnKnees`, new), the Mac-only
    `RigPoseSourcePacksTests.recoveringTable`. No engine version, replay number or stored byte moved.
  - SceneRendering 3.22.0 (unreleased, as lanes B and C): a recovering standing figure draws the hands on the knees among its picks.
    `release-poses`: none moved (no case is recovering). `app-probe/run.sh check` gains the recovering stand's seams (the reference
    on 5° and 18°: no hole, at most 2 speck px a part in a pose).
- The hands to the face (15 November 2026, lane E2 of the action pruning; lane D's review media): the yawn's far hand comes up elbow
  first and covers the mouth below the eyes, and the brow wipe lays the back of the wrist on the brow with the elbow in front (they
  swung out at arm's length at shoulder height and over the head, a wave on the grown-up's long far arm); a hand target in the head's
  space lands on each body's own face (landmarks `mouth`, `brow`: `RigSkeleton.faceMap`, the lab's `FACE_MAP`; the older man's face is
  painted turned down about 18°); and a clip's bow fades as the arm folds past 95°, gone from 115° (`ClipKinematics.bowRoom`, the lab's
  `bowRoom`: the bowed limb crossed itself in the fold and tore the older man's sleeve, 364 px, and the reference's near arm in the
  seated yawn on 18°, 153 px), so `seat_yawn` is back in the resting seat's tired picks. Changed outputs:
  - FigureRig (no version constant): `yawn` and `wipe_sweat` on every body; every head-space target on the grown-up and the older
    man; the bow of a clip's arm folded past 95° (drawing only: every joint as before). Goldens: `lab-clip-poses.json`,
    `lab-director.json` and the four bodies' `lab-character-*.json` regenerated (the two clips' stills; the head-space clips on the
    grown-up and the older man); the lab's player fingerprint (`test_player.js`, the bow only); walk, meshes, metrics, run as before.
    Tests moved: `PacksTests` (the resting table, the tells, the walk's seat), `test_characters.js` (the older man's head clips aim at
    his drawn crown and brow); new `FaceGestureTests`. No engine version, replay number or stored byte moved.
  - SceneRendering 3.22.0 (the same unreleased version): Release plays the new yawn and wipe, the face map on the grown-up's and the
    older man's days, the unbowed folded arms, and the seated yawn over the resting seat when tired. `release-poses`: "home resting
    20 s" and "home reading 45 s" (the near arm unbowed as it folds onto the knee at the sit-down's end and in the seated picks); every
    other case as before. The probe's check adds three seam windows (the older man's yawn and wipe, the grown-up's yawn).

- The eye drawn as her PSD layers it (14 November 2026): the rig v2 eye stand-ins (`examples/character-parts-lab/tools/make_standins.py`
  `face_parts`, and `art_fill.py`'s `eye_up`) laid the eye white (`eye_hi`, layer 31) over the features (layer 32: the pupil, the
  lid, the brow), so the open eye showed a white eye with a sliver of pupil; now the features lie over the white. The half-closed
  eye keeps her eye from right under the lowered lid (row 55, was 58) in the lab, the stand-ins and the app's half blink, so no band
  of white crosses the pupil. The grown-up's far-arm stand-ins, stale since the reference's joint lines were softened, are
  regenerated; the TEST-ONLY bodies are re-imported (`make_test_bodies.py`, which had stopped running). Changed outputs:
  - SceneRendering 3.20.0 → 3.21.0: `figure-part-features@eyesHalf.png` (the reference's half blink); the grown-up's far upper arm,
    forearm and hands (`figure-part-middle-uarm_far`, `-farm_far`, `-hand_far@relaxed`, `@open`, `@fist`: colour, at most 1/255).
    The reference's open eye on Home already drew `eye_hi` under `features` (since 29 October 2026) and is unchanged.
    `release-poses`: none moved. Tests moved: `SceneRenderingPackageTests` (the version).
  - FigureRig: `FigureRigArt.swift`'s paint mask of the `eye.half` stand-in gains one 4-px cell (the pupil under the lid); the
    TEST-ONLY `figure-body-test_elder.json` the same. Goldens: `lab-character-test_elder.json` and `lab-character-test_child.json`
    change only in their `sources` hash of `character.json` (the re-import date); every frame as before. TEST-ONLY images in
    `App/Debug/FigureBodies` (Debug builds only) change. No engine version, replay number or stored byte moved.

## Not yet in `main` · the work branch `claude/sleepy-meitner-fcf9up` after `7f087506`

Waits for a green Mac round and Roger's approval. Details: [docs/progress.md](docs/progress.md).

- The child's coat without the arm's painted shadow (14 November 2026; branch `claude/v3-figure-art`, lane of `claude/product-v3`;
  Roger: "主要是你要修补（隐去）一些根据特定动作儿发生的细节"): the illustrator's coat carried the near arm's shadow, which stayed behind as
  a stain wherever the arm left it (the walk's back swing, the run, every seat). `fill_coat_shadow.py` lifts it out with her own
  coat wash at build time (interim art, recorded in `figure-parts.json`; the art brief asks her for the coat painted evenly).
  Changed outputs: None (`figure-part-torso.png` changed its colours, not its alpha; no engine, pose digest or seam moved;
  SceneRendering's version stays 3.22.0, unreleased; 3.24.0 on the work branch since the merge, 17 November 2026).
- Product v3, the scene Home's notes, second version (13 November 2026; branch `claude/v3-scene`; Roger: the marks on the main
  screen lack a focal point; D-UI-20): one line a note, tied to what it names by a thin leader (the sky's piece, the figure's
  head, the slope's line, the feet); the second lines moved to the notebook; `SceneAnnotationLayout` places them by rule.
  Changed outputs: None (no drawing of the picture changed; SceneRendering's version is the figure's 3.22.0 below, 3.24.0 since
  the merge).
- A calm figure (13 November 2026; branch `claude/v3-figure-calm`, lane of `claude/product-v3`; Roger: "这个人物得去掉有一些莫名其妙的动作，
  比如说走着走着突然蹲下来，就是非常不自然"; D-UI-19): a change of level is bridged (walking or running to a seat or a stand, the stride
  finishes, slows and stops on a planted foot, the figure stands a beat of 0.8 s and only then lowers itself; a seat to the walk, it rises,
  stands a beat, takes one step and the walk's rig takes over at that step's phase), a posture change nobody watched is not acted out (a cold
  launch, the app back from the background or a sheet closing over the picture find the figure already in its posture, somewhere in its
  loop), and the idle gestures are four (a look around, a slow shift of the weight, a deep breath, a look up at the sky; the first 2-4 s
  after the figure comes into sight, then every 6-14 s, an older body's 8-16 s) where there were ten; the resting seat lost its nod. The
  breath and the breeze between picks are as they were. The engine's posture, `PostureMapper` and every frame-rate constant are
  untouched. Changed outputs:
  - SceneRendering 3.21.0 → 3.22.0 (3.23.0 → 3.24.0 on the work branch: built on `claude/product-v3` while the work branch took
    3.21.0 and 3.22.0, renumbered when it was merged after them, 17 November 2026): what the figure draws over time in the postures of clips (the stand, resting and reading) and in
    the changes between them and the walk or the run. `release-poses`: the digests `moving standing`, `moving reading`, `moving resting`,
    `home standing 20 s`, `home resting 20 s` and `home reading 45 s` moved (a cold start is settled, the picks are the new tables'); the
    stills, the walk, the run, the stretch at a focus session's end and the walk changing body did not. Tests moved: `SceneRenderingPackageTests`
    (the version), `RigPoseSourcePostureTests` and `RigPoseSourceRunTests` (the walk is asked for after the beat and the step, not within
    1.5 s), FigureRigTests' `ActionStageTests`, `HomeLivelyTests` and `GroundSitTests` (the tables); new `CalmFigureTests`,
    `RigPoseSourceCalmTests`, the probe's `checkCalm`. `sit_ground_down`'s near hand ends at x 0.12, y 1.11 (was 0.31, 1.08: a gap to the thigh-space target of the next clip on steep ground that the fade crossed through a fold of the arm); the lab goldens `lab-clip-poses.json`, `lab-director.json` and the four `lab-character-*.json` follow; `release-poses` did not move. `FigureBodyFit.measured`: the older man's reach 1.041 → 1.082 (his cane planted
    ahead as he steps off a seat); only the grown-up's 1.240 sets `maxReach`, so no layout moves. No engine version, replay number or
    stored byte moved.
  - The motion lane (14 November 2026; branch `claude/v3-figure-motion`; Roger: "这个姿势还是穿透模型了 … 现在这些动作还远远不够，过于僵硬",
    "目前这个还是像木偶一样"). SceneRendering stays 3.22.0 (it has not left the branch). What moved: `sit_ground_down` (3.3 s to 3.8 s)
    and `sit_ground_up` (3.3 s to 2.55 s) are new choreography, compiled from sheets (`examples/character-parts-lab/clips/choreo/`,
    `tools/choreo.js`), the old ones frozen under `docs/specs/ui-mocks/actions/tuning-examples/sources/*.before-2026-11-14.json`:
    the lowering holds the beat in itself (the weight arrives, the head and eyes go down, the back foot steps up), leans 33 degrees at
    most with a curved spine (the old one 46, a plank), reaches the near hand back 0.3 s before the hips land, lands with a give and a
    nod, settles with a sigh; the rise looks ahead, brings the feet in, presses the near hand down early, lifts hips, chest and head in
    turn and finds its balance. `FigureActionStage.standBeat` 0.8 s to 0 (the beat is the clip's) and a new `stepOffBeat` of 0.25 s
    (was 0.8 s of the same constant). The scarf's tail (`lab/rig.js` `SCARF.fall*`, `ScarfModel.fallingHalfLife`, asked for by the action
    player only, so the walk and the run are bit for bit as they were) falls with a half-life up to 0.5 shorter once it hangs more than
    12 degrees further out than where it is going: with the chest leaning 30 degrees the back's line held all three segments straight
    along it and they stayed out half a second after the chest straightened, a board. `FigureBodyFit.measured["old"].reach` 1.082 to
    0.983 (the older man's rise plants his cane less far ahead; `maxReach` is the grown-up's 1.240, so no layout moves). Release
    digests `moving resting`, `moving reading`, `home resting 20 s` and `home reading 45 s` moved (the lowering, the seat's first
    seconds, the rise); `moving standing`, `home standing 20 s`, every still, the walk, the run and the stretch did not. Tests moved:
    the lab's `test_player.js` `player` fingerprint (the walk, meshes, metrics and run did not), `CalmFigureTests` and the probe's
    `checkCalm` (the beats), the lab goldens `lab-clip-poses.json`, `lab-director.json` and the four `lab-character-*.json`, the probe's
    seam windows (`run.sh`, tied to the new timeline). No engine version, replay number or stored byte moved.
  - The coat, the stick, the readers and the idle gestures (14 November 2026; branches `claude/v3-figure-coat`,
    `claude/v3-figure-cane` and `claude/v3-figure-picks`, merged by `claude/v3-figure-integration`; Roger: "主要是你要修补（隐去）一些
    根据特定动作儿发生的细节，这要你完全理解人物与动作。目前这个还是像木偶一样"). SceneRendering stays 3.22.0 (it has not left the branch).
    What moved: the grown-up's long coat is cloth once the hips are low (`FigureSkin`'s skirt hangs from the hips to the ground
    line, opens by the coat's flare at most, pools at the hem and is drawn right over the hip part when seated; new `CoatTests`,
    768 poses); a hand below its shoulder keeps its elbow below the shoulder (`ClipKinematics.opened`, blended in by how low the
    hips are, so the walk and the run are bit for bit as they were); the older man keeps his stick to sit and to rise
    (`SeatedCane.swift`: the tip pinned by his toes, the shaft on his near shoulder, the hand sliding on the shaft; the path that
    laid the cane down is gone; `figure-body-old.json` gains an optional `seat.feetAhead`, an additive key); the reader's book is
    the near cover with its page edge, drawn in front of a cane (`WatercolorFigure.drawBook`), and `read_ground_idle` looks at
    the book and holds it 0.12 lower; `look_around`, `shift_weight`, `read_glance_up`, `nod` and `seat_deep_breath` are keyed
    afresh from beats (`examples/character-parts-lab/tools/picks_phase3.js`); a clip's look-at leaves with the clip over a
    crossfade (`lookShare`), so the reader's head no longer jumps as he rises; the pool of shadow under a seated figure reaches
    out to the feet (`FigureGroundShadow`). Release digests `still reading`, `moving reading`, `moving resting`,
    `home resting 20 s` and `home reading 45 s` moved; `moving standing`, `home standing 20 s`, the other stills, the walk, the
    run, the stretch and the walk changing body did not. Tests moved: `GroundSitTests` (the older man keeps his cane; its tip
    within a foot length behind the foremost ankle where it asked 1 px), `SeatPoseTests`, `FigureBodyRenderingTests.grownUp`
    (Mac only: seated, the skirt is drawn right over the pelvis), the lab goldens `lab-clip-poses.json`, `lab-director.json`
    and the four `lab-character-*.json`, and the probe's checks (the book over the knees more than -25 px where it asked
    12 px, the book hanging lower; the seam windows of the reading seat and the resting look up held at their measured
    2 hole px and 5 speck px in the page turn, 1 hole px in the reading picks and 5 speck px in the look up, the near
    sleeve's fold, not cured). No engine version, replay number or stored byte moved.
- Product v3, the Notebook and the metric pages (13 November 2026; branches `claude/v3-hub` and `claude/v3-pages`, lanes of
  `claude/product-v3`, which is not on the work branch yet; D-UI-19): the Notebook sheet over Home (Today's cards by time
  scale, This week's ledger; `NotebookWeek`, `HomeReadoutsModel.loadWeek()`), one anatomy for every metric page (the state in
  words, the number, the drawing against your usual, what it means today, the record, facts as rows, the method folded),
  charts read with a finger (`ChartScrub`), a range choice of 7, 28 or 90 nights on Recovery's chart (`ChartRange`), and plain
  names as the entries' labels (Recovery, Energy, Day so far, You today). Changed outputs: None (no engine version, replay
  number or stored byte moved; the sample day's HRV series is 90 nights long, its last 28 unchanged).
- Product v3, the scene (13 November 2026; branch `claude/v3-scene`, lane of `claude/product-v3`;
  docs/plans/2026-11-13-product-v3.md): a full-screen composition of the picture and its public geometry
  (`SceneComposition.fullScreen`, `SceneGeometry`), the scene Home (`HomeScenePage`) behind a Beta-only switch (`HomeStyleSetting`,
  DEBUG `-DVHome`). Changed outputs:
  - SceneRendering 3.20.0 → 3.21.0 (3.22.0 → 3.23.0 on the work branch, renumbered at the merge as above): the new composition only;
    the framed picture, every widget and the onboarding example draw
    exactly as in 3.20.0. `release-poses`: none moved. Tests moved: `SceneRenderingPackageTests` (the version); new
    `FullScreenLayoutTests`, `SceneGeometryTests`. No engine version, replay number or stored byte moved.
- Art direction v2 (10–11 November 2026; branch `claude/aesthetic`, on the work branch since 11 November; Roger:
  "现在用你的判断来升级审美与动画（包括人物和app
  UI）", "主要显得顶尖设计而且没有ai味道"; D-UI-18): the figure is the subject of Home's picture with a pool of ground pigment under
  its feet, the sky's piece dissolves across instead of jumping, the sky moves gently; the notebook's motion language (ink writes,
  paper settles, stamps press, hero numbers settle, one opening; off under Reduce Motion and in the UI tests' still mode,
  docs/specs/notebook-motion.md); eighteen craft fixes from a design QA pass (docs/research/2026-11-10-design-qa.md). Pending the
  Mac round. Changed outputs:
  - SceneRendering 3.19.0 → 3.20.0: the picture's composition (`SceneLayoutMetrics`, one common body scale `FigureBodyFit`), the
    ground shadow, the weather place's dissolve, the living sky. `release-poses`: none moved. Tests moved: `SceneRenderingPackageTests`
    (the version), `PlaceholderLayoutTests`; new `WatercolorSkyTests`, `FigureGroundShadowTests`, `WeatherPlaceDissolveTests`,
    `SkyLifeTests`, AppPresentation's `NotebookMotionTests` and `MotionMemoryTests`. No engine version, replay number or stored byte
    moved; the UI-test screenshots of Home, the widgets and the onboarding example move (the composition), the others must not.
- The two figure lines in one (10–11 November 2026; branch `claude/aesthetic-figure`, on the work branch through `claude/aesthetic`;
  Roger: "全面开干", "继续优化", and
  on the one-take tour "围巾动的很不自然，头发没必要动", "手脚关节连接的线使其更加真实", "跑步姿势的手臂摆动很不自然"): the running figure runs,
  resting and reading sit on the ground with gestures that suit a seat, the scarf hangs and sways in the breeze, the hair stays still,
  the joint lines are softened, and the older man's cane and the grown-up's coat go with the run and the seat, on every body Release draws. Details: docs/progress.md, "Figure
  branches reconciled". Changed outputs:
  - SceneRendering 3.18.0 → 3.19.0: `FigurePostures.Plan.run`, the ground seat's clips and the four seated picks, per-posture
    trigger tables (`FigurePostureTriggers`), `ScarfModel` (the hanging scarf) and the breeze through it, softened joint lines in the
    part images (the reference's and the older man's), `FigurePostureTriggers.older` (the older man's standing table, the seats'
    tables as they are). `release-poses`: the moving posture cases, the stills and the home cases changed; the older man's merge
    moved none. FigureRig goldens moved: `lab-clip-poses`, `lab-director`, `lab-character-{test_child,test_elder,old}` (the run
    cases added), the mesh golden. Tests moved: `SceneRenderingPackageTests` (the version), `HomeLivelyTests`, `GroundSitTests`,
    `CharacterGoldenTests`, `SceneAnimationHoldTests`. No engine version, replay number or stored byte moved.
- The older man walks with his cane (11 November 2026; Roger: "老人背后的那个手不用动，前面那个手应该提起拐杖去走"): the cane moves with
  his far leg, lifted a little, swung forward and planted with that foot's step, its tip on one spot of the ground while he passes
  over it; standing, it stays planted in front of him; his near arm reaches the cane's top and works it, and his back hand stays
  still behind his back. Details: docs/handoffs/characters.md, "Props held: the cane (version 2)". Renders:
  `docs/specs/ui-mocks/characters/old/`. Pending the Mac round. Changed outputs:
  - SceneRendering 3.17.0 → 3.18.0 (built from 3.16.0 on its own lane while the grown-up's lane took 3.17.0; merged after it):
    the older man's poses (FigureRig's `RigSkeleton.plantArm`,
    `plantPlan`, `stillArm`; `figure-body-old.json` gains `arms` and `holds.plant`). `release-poses`: all cases as before. FigureRig
    goldens: `lab-character-old.json` regenerated; the reference's and the test bodies' unchanged (their source hashes only). Tests
    moved: `SceneRenderingPackageTests` (the version). No engine version, replay number or stored byte moved.

- The figure is drawn at the day's age (11 November 2026, the daily age's phase 2; Roger asked for "a complete version" once
  figures of other ages were painted): each morning's recorded age picks the body on Home and every widget, so an old-timer's day
  draws the older man with his cane, the other days the reference until more ages are painted (with the grown-up below merged,
  a grown-up's day draws him); Home's summary line leads with the
  age ("An old-timer's day"), Notes has "Today's age" with its reason, a page with the three parts in words and the last seven
  days, and Methods a section; body age off keeps a grown-up's day and shows no age. The Beta and Internal builds add a
  drawing-only "Figure preview (beta)"; the public Release build has none of it. Pending the Mac round. Changed outputs:
  - SceneEngine 3.11.0 → 3.12.0: `SettlementFacts.figureAge` (the current cycle's recorded level) → `SceneParameters.figureAge`
    (`.middle` when body age is off, nil while sketched), carried by the expansion. Both optional and not encoded when nil.
    Goldens: `MorningTierGoldenTests.goldenHash` and `currentEnergyHash` unchanged (nil is bitwise 3.11.0 apart from
    `sceneVersion`); new `FigureAgeSceneTests`; `SceneEnginePackageTests` (the version). Forecast fingerprints and replay numbers
    unchanged.
  - SceneRendering 3.15.0 → 3.16.0: the day's age resolves the drawn body (`SceneFigureBody.resolved(family:level:)`), the older
    man on old-timer's days; a picture without an age draws as 3.15.0 (`release-poses` unchanged). New `SceneFigureHead`,
    `FigureAgeOverride`; VoiceOver names the day's age. `SceneRenderingPackageTests` (the version), `SceneVocabularyTests` (the
    catalog count).
  - `figureAgeShadow` records: additive `backfilled` (written only by the week strip's one-time backfill of the last seven settled
    cycles; absent otherwise, so existing records encode as before); record version 1 and `DailyFigureAge` 1.0.0 unchanged.
  - `AppPreferences`: additive `figureFamily` (encoded only when not `first`; stored JSON unchanged; the App Group schema lists it).
  - lr-inspect section 17: backfilled records show as `b` and are left out of the agreement count.

- The illustrator's grown-up (11 November 2026; Roger: 中年): standing upright in a long coat, he plays every walk, pose and action
  of the first figure, and his coat moves with his legs: it opens over each stride, lies on the lap and hangs from the knees when he
  sits, and hangs from the hips when he crouches. His far arm, which she did not paint, is a darker copy of the near one until she
  does. He ships in the app's bundles (about 232 KB), the first family's middle age, but only the DEBUG launch argument
  `-DVFigureBody middle` draws him until the choice of body is wired; Release draws the first figure as before (on the work
  branch, with the daily age's phase 2 above, Release draws him on a grown-up's day). Details:
  docs/handoffs/characters.md, "The grown-up and his coat". Renders: `docs/specs/ui-mocks/characters/middle/`.
  Changed outputs:
  - SceneRendering 3.16.0 → 3.17.0 (built from 3.15.0 on its own lane while the daily age's phase 2 took 3.16.0; merged after it):
    a new body that ships
    (`figure-body-middle.json`, `figure-part-middle-*.png`) and a new optional slot `skirt` (FigureRig's `FigureSlot.skirt`,
    `SlotSkin.skirtBinding`, four blended bones in `FigureSkin`, a fourth bone in a binding). `release-poses`: all cases as before.
    FigureRig goldens: new `lab-character-middle.json` (with the skirt's meshes in eight stills); the reference's, the test bodies'
    and the older man's unchanged (their source hashes only). The lab no longer retargets a playing clip twice when it sizes its
    exit fade (no committed golden moved). Tests moved: `SceneRenderingPackageTests` (the version), `CharacterGoldenTests` and
    `FigureBodyCatalogTests` (the bundled catalog's middle age is him), `FigureBodyRenderingTests` (the bundled catalog's painted
    ages; a latent failure since the older man shipped). No engine version, replay number or stored byte moved.
- The figure's spirit follows the person's energy now (10 November 2026, LP4 Step C; Roger's go in the
  [picture-combinations plan](docs/plans/2026-11-10-picture-combinations-plan.md) §3): the head, the step and the cadence follow
  the latest answer to "How do you feel?" for up to 3 hours (cut by a recorded sleep and the 04:00 scene day), else the body's
  estimate from the sky's forecast, else unknown (the steady figure, "not known yet" in words), no longer the morning's slope
  tier; on an acute yellow or red day never above steady (plan row R3). It changes on time in the app and the widgets with the
  app asleep; an energy answer reloads the widget (at most 3 a day). Home's Notes gain an Energy entry and page ("Estimated" for
  the body's estimate). The slope is unchanged. Pending the Mac round and the 6f check on Roger's store. Changed outputs:
  - SceneEngine 3.10.0 → 3.11.0: production composes with `SpiritPolicy.currentEnergy`, so `SceneParameters.spirit` follows the
    current-energy reading under the strain-day ceiling (`SceneConstants.Scene.CurrentEnergy.strainCeiling`, `.steady`), and the
    expansion changes it at an answer's end, each predicted change and the scene day's end. New optional encoded fields:
    `SceneParameters.spiritReading`, `SpiritReading.uncappedBand`, `CurrentEnergyInputs.ceiling`, `SettlementFacts.isAcuteStrain`
    (only when true); older payloads decode and expand as before. Goldens: `MorningTierGoldenTests.goldenHash` unchanged (the
    `.morningTier` rollback reproduces 3.10.0 bit for bit apart from `sceneVersion`); new `currentEnergyHash` beside it;
    `SceneEnginePackageTests` (the version). Forecast fingerprints and replay numbers unchanged. `CurrentEnergyPolicy.rulesVersion`
    stays 1 (the ceiling is a display rule after the policy; the shadow reading the check-ins record is unchanged).
  - AppCore: `ReloadBudget.Reason.checkIn` (new stored reason name in the reload counts and `sceneReload` events),
    `dailyCheckInCap` 3, `dailyTotalTarget` 30 → 33. No storage schema change.

- The illustrator's older man (10 November 2026): her second figure, stooped and walking with a cane, plays every walk, pose and
  action of the first, holds his cane in his near hand throughout (its tip never under the ground) and has calmer standing picks.
  He ships in the app's bundles (about 235 KB) but only the DEBUG launch argument `-DVFigureBody old` draws him until the choice of
  body is wired; Release draws the first figure as before (since the daily age's phase 2 above, on an old-timer's day Release
  draws him). Details: docs/handoffs/characters.md, "An unnamed Procreate export" and
  "Props held". Renders: `docs/specs/ui-mocks/characters/old/`.
  Changed outputs:
  - SceneRendering 3.14.0 → 3.15.0: a new body that ships (`figure-body-old.json`, `figure-part-old-*.png`), the prop slot `cane`,
    a held prop's arm (`RigSkeleton.holdArm`), an older body's standing table (`FigureActionTriggers.older`). `release-poses`: all
    cases as before. FigureRig goldens: new `lab-character-old.json`; the reference's and the test bodies' unchanged (their source
    hashes only). Tests moved: `SceneRenderingPackageTests` (the version), `CharacterGoldenTests` (the bodies, now with `old`). No
    engine version, replay number or stored byte moved.
- Calmer hands in five of the figure's small actions on Home (10 November 2026; Roger: "可以", to slowing the fast hands; the
  figure-animation handoff, "Calm hands"): shading the eyes, wiping the brow, yawning, stretching and scratching the head keep
  their poses and beats, but the hand no longer flicks up or drops in a frame or two; each takes 0.1 to 0.5 seconds longer. The
  stretch a walking figure does when a focus session ends is unchanged. Renders: `docs/specs/ui-mocks/figure-calm-hands/`.
  Changed outputs:
  - SceneRendering 3.13.0 → 3.14.0: FigureRig's bundled `shade_eyes`, `wipe_sweat`, `yawn`, `stretch` and `scratch_head` are
    slower where a joint's step changed by more than 20 PSD px between two 30 fps frames (largest 74.5 → 19.4 px). `release-poses`:
    the two "home" cases changed, every other case as before. FigureRig goldens moved: the lab goldens' sequences that play these
    clips (`scratch_standing`, `scratch_seated`, `stretch`, `opt_c2_weights`; the director's `stretch_go`, `idle_picks`,
    `walk_scratch_stop`; the test bodies' `scratch_standing` and `stretch`) and the five clips' stills, and the mesh golden's
    stretch pose (frame 57 → 58); every other golden, still and the walk's fingerprints unchanged. Tests moved:
    `SceneRenderingPackageTests` (the version), `HomeLivelyTests.picksOverTheHold` (each pick at most 21 PSD px on its own). No
    engine version, replay number or stored byte moved.
- The figure's daily age, phase 1, no UI (10 November 2026; Roger said "可以" to every recommendation of the
  [design note](docs/plans/2026-11-10-figure-daily-age-design.md)): the rule that will set the figure's age each morning (a child's,
  a grown-up's or an old-timer's day, from last night's heart and sleep and yesterday's steps, each against the person's own
  normal and ranked among their own recent days) now ships in Insights, and each morning's settlement records the level once, in
  shadow. Nothing in the app shows it, says it or notifies it yet. `lr-inspect` section 17 replays a copied store through the rule
  and prints the last 90 days as a strip with each day's parts, for the real-data check on Roger's own store (field validation item
  82). The spec carries the adopted decisions, including the exception to §7.4 / §10.6 for the figure's age on strain nights.
  Changed outputs:
  - New: `DailyFigureAge.version` 1.0.0 (Insights; the replay lab's `daily-age preview 1` moved unchanged; constants in
    `InsightsConstants.FigureAge`, pinned by `DailyFigureAgeTests`). `Insights.version` stays 1.4.0: no `DailyReport` or other
    data product reads it, so no stored report is rebuilt.
  - New stored record: `figureAgeShadow` events (`FigureAgeShadow` record version 1, `CanonicalJSON`, bytes pinned by
    `FigureAgeShadowTests`), one per cycle from its first settlement with a level, never rewritten; additive, in the encrypted
    backup with the event log (the backup schema's event-kind description lists it), never in the wellness export.
  - The replay lab's section 43 now calls the shipped function: its numbers are unchanged (the Linux preview re-run gives the same
    section line for line but for the run information line, which now names the shipped rule). No engine output, golden or
    fingerprint moved.

- Home's figure lively and never stuck (10 November 2026; Roger on TestFlight 1594.2: "不够在手机里活动度，感觉有时候卡住了也不确定";
  the figure-animation handoff, "Home's figure lively and never stuck"): between its small actions the figure now breathes visibly
  and a light breeze, coming and going, leans and waves its scarf and stirs its hair, so it is never still on Home. It does its
  first action within 1–3 seconds and then one after every 3–8 seconds of breathing (resting: 2–5, then 5–12), from ten calm actions
  (resting: seven), never the same twice in a row and in another order each time Home opens; the shift of weight is back without
  its jolt. A clock moved back no longer freezes it. Widgets and Reduce Motion are unchanged. Renders: `docs/specs/ui-mocks/figure-lively/`.
- The app can draw the figure at other ages and builds (10 November 2026; Roger: one painted figure a week, the middle-aged man
  first): a body imported into the parts lab reaches the app by regenerating two tables and its images, walks its own walk on its
  own legs, plays every action fitted to its proportions, and is drawn in its own painted parts. Which figure a person sees is not
  wired yet (their chosen family and the day's age level, Roger's decisions of 9 and 10 November): every build still draws the
  first figure; a DEBUG launch argument shows another for screenshots. Changed outputs:
  - SceneRendering 3.12.0 → 3.13.0: a body in the environment (`sceneFigureBody`, DEBUG only until wired) draws it; without one
    every build draws as 3.12.0 (`release-poses` all as before). `SceneRenderingPackageTests` pins 3.13.0. No replay numbers
    move.

- The figure on Home and in the widgets is drawn in color whenever the picture has any of today's data (9 November 2026; Roger,
  after TestFlight 1567.2, found the gray sketch lifeless while his body age calibrates: "只要有当天的数据，小人就用彩色画" was
  proposed and he said "可以"). The gray sketch is left for a day with no data at all: no sleep this morning, no steps today and no
  scored morning, and the pictures with no snapshot yet, locked or waiting on the entitlement. While body age calibrates the build
  stays at the middle level and the body-age card still says "Early estimate"; a day after the watch was worn too little no longer
  holds the figure at the start of the road. The onboarding, first-run and body-age pages and Methods now say the slope, not the
  figure, stays a sketch in the first weeks. Changed outputs:
  - SceneEngine 3.9.0 → 3.10.0 (this lane's commit): `SceneComposer` sets `figureSketch` only when the picture has none of today's
    data (`hasTodayData`: no sleep record, no step sample, no score); calibration sets `lockedBody` alone; low watch wear sets no
    flag and no longer pins u at 0 (the position follows today's steps). Compositions with steps where neither calibration nor low
    wear applies, and those with no data, are bitwise 3.9.0 but for `sceneVersion` (`FigureColorTests`). The expansion code is
    unchanged, but a calibrating figure now moves on a walking segment's Δu and VoiceOver reads its position (LP5 G6 closed).
    Golden moved: `MorningTierGoldenTests.goldenHash` re-pinned (Linux; off libm, so the same on macOS, to be confirmed by the Mac
    round), and the test checks that putting the calibration flag back gives the 3.8.0 hash recorded before LP4. No fingerprint
    moved; replay numbers do not move (the replay lab does not compose scenes). SceneRendering: no version change (the same
    parameters draw the same picture; only its preview samples and a doc comment changed). Insights: none (doc comments only).

- Home's Notes keep their text inside their cards at every text size and under Display Zoom (9 November 2026; Roger's iPhone
  squeezed "Slept 6 h 43 min" into a column of letters and drew "Your usual" and "Then cloudy" past their cards): the sleep line
  moves under the steps when it does not fit beside them, a pencil note moves under its mark, and the detail pages' large numbers
  put their unit underneath instead of running off the card. The Home Screen widget's Start focus button is drawn in the
  notebook's own marks and lettering. Changed outputs: None.

- Insights follows the engine's labels (the engines review's E1, approved by Roger on 9 November 2026): a night the engine first
  reads as a one-night outside factor (rule R1, such as alcohol) and then lets go, because the next night had no data or its
  resting heart rate was still high, counts again from the next day on in the readiness explanation's usual HRV range and its
  respiratory-rate, sleeping-heart-rate and skin-temperature ranges, the HRV chart's band, the week's night count behind
  confidence and the charts, as it does in the engine. Insights used to leave such a night out for good, so for up to 28 nights
  its ranges could disagree with the tier the engine decided. A confirmed night and every other night are unchanged; the stored
  daily reports are rebuilt once (Insights 1.4.0).
- Home's figure visibly alive in every posture (9 November 2026; Roger on TestFlight 1567.2: "现在首页还是没在动，你尝试让它动起来
  我看看"; the figure-animation handoff, "The figure visibly alive"): reading, what Home shows most of a seated day, no longer draws
  the still stride with a book but breathes and looks around as the standing figure does; running walks instead of the still
  stride; resting does a deep breath, a look up, a look around or a yawn now and then. The figure does its first small action 2–6
  seconds after Home appears or comes back into view (it used to wait 20–40 seconds, and a quarter of its picks showed nothing),
  then one every 6–18 seconds. The shift of weight, which jolted the upper body as it started, is no longer picked. Widgets and
  Reduce Motion stay stills (reading's still is now the stand without a book, running's the walk's).

- Backups use less memory (9 November 2026; the data review's D3): the export no longer holds its plaintext while it builds the
  file, and builds the file once; the import reads the phone's own events one kind at a time and compares them by a digest of
  their contents. The same files, the same counts.
- Indexes on the event log and on the raw observations (9 November 2026; Roger: "清理旧记录加索引", the data review's D5), so the
  reads of one kind by time, by cycle or by the source's identifier no longer scan the whole table. They are made on the store's
  file at launch, before the store opens, and are not part of the data model: the store stays at schema 5.0.0, nothing
  migrates, and older builds open it as before. A new store gets them at its second launch.
- Old copies cleared (9 November 2026; Roger: "清理旧记录加索引", D3): once a week, after a settlement, the store removes the
  engine runs and daily reports that a newer copy of the same day replaced (replays and upgrades left one copy per day each
  time); every screen reads what it read before, and backups carry the store as it is.
- The picture follows the real time of day (9 November 2026, D-UI-17; Roger: "按真实时间"): in Light and in Dark appearance alike,
  Home's picture and the widgets show the day's painting in the daytime, a warm dusk with an orange, sinking sun, a night with a
  crescent moon and stars, and a pale dawn, on fixed civil hours of the phone's clock and with gentle transitions; the appearance
  now only darkens the page and the cards around it. On the dark pad the picture's edge fades softly. Widgets redraw through the
  twilights within the same timeline, with no extra reloads. Renders: `docs/specs/ui-mocks/sky/`.

### Changed outputs

- Insights 1.3.0 → 1.4.0 (the engines review's E1, 9 November 2026). The rows Insights rebuilds the engine's windows from carry
  each night's labels as the engine's later days read them, no longer the outputs' own-day `labels`: the new
  `DailyEngineOutput.persistentLabels(relabel:)` (computed, not encoded: `labels` without the provisional EXOGENOUS of an R1
  night, plus the engine's current relabel) through one pure rule, `Ingestion.InsightsNightRows`, for the charts and the readiness
  explanation (`SeriesInputsAssembler`), a report's night counts at settlement and at a rebuild (`DailyReportAssembler`) and the
  behaviour days (`BehaviorFactsBuilder`, which reads only LATE, so nothing moves there). What moves, only around an R1 night the
  next night did not confirm (no data that night, common on Apple Watch, or a sleeping RHR still at least 2 bpm over the median):
  the SWC band of the 28 report days after it (the stored report's `readiness.band` and `bandPosition`, the HRV chart's band);
  the respiratory-rate, sleeping-RHR and skin-temperature typical ranges of days 7–21 after it and the 60-night skin trend of the
  60 days from it (the explanation's ranges, so its contributors and `driver`, and the charts' bands and skin values); the
  week's valid-night count of the 6 days after it, one night more, so `confidence` can rise from medium to high; the charts'
  marks (the night is an ordinary point, not one left out for its label), 7-night lines and summaries, and through them the
  weekly digest's first sentence. On the R1 night's own day its provisional label still counts where the engine's same-day steps
  count it: that day's band step, its week count and the 7-night line ending on it (`MetricSeriesBuilder`, the engine's 7-night
  mean). Tiers do not move (confidence is never low for this reason). In `InsightsNightRowsTests`' person (130 nights, three R1
  nights, two let go), the 1.3.0 rows differed from the engine on the SWC band of 49 report days (every report day in the 28
  nights after each let-go night), on the week count and the HRV chart's 7-night line of 11, on the respiratory-rate and
  sleeping-RHR baselines of 30 (nights 7–21 after each) and on the skin-temperature baseline or trend of 67 (from the let-go
  night on, the 60-night trend); the 1.4.0 rows match the engine's band, 7-night mean (bit for bit), baseline median and MAD
  and skin trend on every report day. On the replay lab's synthetic people (8 per source, one year each, a rebuild's view),
  where about 60 % of R1 nights are let go, the band moved on 48 % of WHOOP report days (the explanation's band position on 4 %,
  the centre by up to 3.2 ms) and on 33 % of Apple Watch ones (position 2 %, up to 4.0 ms), and the week count on 15 % and 9 %.
  ModelEngine gains public API only (`persistentLabels`) and stays 2.19.0: no engine output, `PlatformFingerprint` value, golden
  or decision test moved; `ContractCodableTests` pins 1.4.0. The replay lab's `--preset smoke`, `--comparators`, `--acute-gap`,
  `--level-shift`, `--apple-acute-gap`, `--off-signal` and `--associations` smoke reports are byte-identical before and after on
  Linux (the lab never reads Insights' rows; the headings of `--final`'s section Ω, `--realism` and `apple-t37b` print Insights'
  version, now 1.4.0). Stored data: no format change; as with every Insights bump, the next settlement rebuilds every stored
  daily report once with an `engineUpgraded` revision (`InsightsService.recomputeOutdatedHistory`; a tier already shown stays as
  shown).

- SceneRendering 3.9.0 → 3.10.0 (9 November 2026, the figure visibly alive). What Release draws: reading plays the postures
  manifest's breathing hold with the standing figure's trigger table (the same stage) instead of the drawn stride and its book;
  running plays the walk; resting plays its own table. The tables (`FigurePostureTriggers.recommended`, FigureRig) pick within
  2–5 s (resting 3–6 s) of a stage starting or the figure coming back into sight, then every 6–15 s (resting 8–18 s), from
  `look_around`, `look_up_sky`, `deep_breath`, `nod` (resting: `yawn` instead of `nod`); neither the breath itself nor
  `shift_weight` (a 57 PSD px pop over the breath) is a pick. Stills: reading's is the stand without a book, running's the walk's
  contact pose. `release-poses`: the reading and running cases (moving and still) now equal standing's and walking's; two new
  cases pin Home opened on a standing or resting figure for 20 s; every other case unchanged. The clock's hold replays keep their
  frames with reading drawn (`drawnReading`); Release's own replay leaves no frame out. FigureRig: no clip, golden or walk
  fingerprint changed; `FigureActionTriggers` gains `firstWait`, `FigureIdleSchedule` its fresh state, `FigurePostures` lets
  running play the walk. No engine version, replay number or stored byte moved.
- The backup quick fixes (9 November 2026, D3): None. The encrypted file's layout and bytes are the same (only how it is
  assembled in memory changed), and the import writes the same rows in the same order with the same counts.
- The store's indexes (D5, Roger, 9 November 2026): None. The storage schema stays 5.0.0 (`VitalsSchema.V5`; its classes, version
  hashes and marker unchanged) and the backup envelope's `schemaVersion` 5. Four SQLite indexes, `LR_EVENT_KIND_RECORDEDAT`
  (ZKIND, ZRECORDEDAT) and `LR_EVENT_KIND_CYCLEID` (ZKIND, ZCYCLEID) on the event log, `LR_OBSERVATION_KIND_EXTERNALID` (ZKIND,
  ZEXTERNALID) and `LR_OBSERVATION_KIND_OBSERVEDAT` (ZKIND, ZOBSERVEDAT) on the raw observations, are made on the file at launch
  before the container opens (`VitalsStoreIndexes`); no row, column or stored value changes, and the readers return the same rows in
  the same order but for exact ties in three order-independent reads (docs/architecture.md, section 5). It replaces schema 6.0.0
  (`afde7807`, never shipped), whose two changed entities hashed exactly like 5.0.0's on the Mac (9 November 2026). No build ever
  shipped writing backups with `schemaVersion` 6, so no reader for them is kept. No engine output, fingerprint or replay number
  moves.
- The prune of superseded rows (D3, Roger's approval of 9 November 2026, "清理旧记录加索引"; the one exception to the event log's
  append-only rule, docs/architecture.md sections 5–6): stored rows change, outputs do not. Weekly, `engineRun` rows older than
  their cycle's newest decodable one and `dailyReport` rows other than the latest and the shown mark's anchor (and their ties) are
  removed, nothing recorded in the last week. Every reader's result is unchanged (`SupersededEventsTests`' property tests,
  `SupersededEventPrunerTests`), so no engine output, report, fingerprint, golden or replay number moves. Backups carry the store as
  it is; export → import → export of a pruned store stays byte-identical.
- SceneRendering 3.10.0 → 3.11.0, the light through the day (9 November 2026, D-UI-17; after the figure's 3.10.0 of the same
  day). A painted picture is lit by the local time (`SceneDaylight`,
  `SceneRenderContext.daylight`), not by the appearance: by day (07:30–16:30) it draws what 3.9.0 drew in the light appearance
  (the figure under a white multiply), now also in the dark one; by night (19:45–04:45) the `-dark` art 3.9.0 drew in the dark appearance, with the new
  moon (`watercolor-moon.png`) in the sun's place, the pencil, projection and focus track in the night's ink and the figure under a
  cool multiply (200, 206, 222); in the twilights a crossfade from the top of the sky, a multiplied glow and a sinking, warmer
  sun. Unchanged: full sketches and monochrome pictures (the appearance's paper and ink), the poses (`release-poses` digests,
  `app-probe`), the layout. Widget timelines gain up to 13 entries a day on the twilights' half hours (same reload policy).
  App assets: the four dark `*-recess-shadow` masks (an all-round soft inner edge); the light masks are byte-identical. No engine,
  snapshot, stored-format or fingerprint change; tests moved: `SceneRenderingPackageTests` (the version), the widget planner's
  expected dates (`SceneWidgetPlannerTests`), new `SceneDaylightTests` (also on Linux) and `SceneDaylightRenderingTests`.
- SceneRendering 3.11.0 → 3.12.0 (10 November 2026, Home's figure lively and never stuck). What Release draws: the moving standing,
  reading and resting figure plays its hold with the player's breath at 2 and a breeze at 1 (`FigureActionStage.standingBreath`,
  `standingBreeze`), the new tables (`FigureActionTriggers.recommended`: first wait 1–3 s, then 3–8 s, ten picks; `resting`: 2–5 s,
  then 5–12 s, seven picks; no clip twice in a row), and a posture's stage seeded by the second it starts (a frozen stage keeps seed
  1). `release-poses`: the moving standing, reading and resting cases and the two "home" cases changed (the breath, the breeze, the
  seed, the picks); every still, walking, running, the stretch after a session and the walk's change of body unchanged. FigureRig (no
  version of its own; not an engine): the player's opt-in options `breath` and `breeze` (defaults: the lab's), an additive instance
  no longer drops the instances under it (the lab golden `v2_look_sway_nod` moved by up to 0.46 px from step 1176, `t_nod` over a
  fading `t_sway`; a new golden sequence `opt_home_breath_breeze`; every other golden, still and the walk's fingerprints unchanged),
  `FigureIdleSchedule.lastPick`. Tests moved: `ActionStageTests` (the tables, the idle draws; `picksOverTheBreath` replaced by
  `HomeLivelyTests.picksOverTheHold`), `ClipGoldenTests` (19 sequences), `SceneRenderingPackageTests` (the version), the comments of
  `RigPoseSourcePostureTests.standingAlive`; new `HomeLivelyTests` and `RigPoseSourcePostureTests.stageClockAndSeed`. No engine
  version, replay number or stored byte moved.
- The run's arms (9 November 2026; `claude/run-arms`; Roger: "跑步姿势的手臂摆动很不自然"; `claude/run-cycle`'s own
  SceneRendering 3.11.0 → 3.12.0, which reached the work branch as part of 3.19.0 above, not as the main line's 3.12.0): the
  running figure's arms. FigureRig's `WalkGait.run` gains `armLead` (the arm's and the elbow's targets lead by their springs' lag,
  so the arms swing against the legs) and new arm values (the swing mostly behind the body, the elbow 79–93°, the hand from the hip
  to the chest); a change of gait to or from the run has the arms read it 0.2 s ahead (`WalkSolver.armGait`). The walk sets lack
  the key and play as before: the lab's walk, meshes, metrics and player fingerprints are unchanged, `run` and `runMeshes` moved
  (arms only: every other joint and mesh bit for bit), `lab-run-poses.json` regenerated (`RunGoldenTests`), and `release-poses`
  changed for the two running cases only. No engine output, stored byte or replay number moves. Details:
  `docs/research/2026-11-09-run-arms.md`.
- The joint lines (9 November 2026; `claude/joint-lines`; `claude/run-cycle`'s own SceneRendering 3.10.0 → 3.11.0, which reached
  the work branch as part of 3.19.0 above, not as the main line's 3.11.0): the figure's part images change in colour only. The
  parts' own outlines across the limb at the knees, the near elbow and the near shoulder are faded into her paint
  where the moving figure lays them over the part they join, and the outlines of the ends the joined part covers all the way
  (examples/character-parts-lab/tools/joint_lines.py, from her parts kept in `art/original/`); the resampling no longer brightens
  the ring just inside every edge. Every alpha, paint mask, strip and pose is unchanged: the `release-poses` digests, FigureRig's
  goldens and the seam check's numbers stay; the stand-ins and the app's part images and attachments are regenerated. No engine
  output, fingerprint or replay number moves. Details: `docs/research/2026-11-09-joint-lines.md`.
- Unchanged: ModelEngine 2.19.0, AgeEngine 3.7.0, ActionEngine 1.2.0, Experiment 1.2.0, FocusSession 3.2.0; storage schema
  5.0.0 and the backup envelope.

## 2026-11-09 · The integration pass, CY-1 and RD-2 in shadow, TS-5 schemas, TS-6 realism, the figure ready for animation (`7f087506`)

Merged into `main` as pull request #5 after the merge-gate Mac round on `61eb5240` (4,881 tests, 98 UI tests, 0 warnings).
Details: [docs/progress.md](docs/progress.md), "Takeover audit and fixes".

- The engines review's fixes that change no output (8 November 2026): a source guard keeps the shadows and the lab tunings out of
  the app's production code; the calibration memo's invalidation covers the Apple acute-gap fallback window; `FeatureRow`'s copies
  can no longer drop a field added later; the shadows' constants that point at production ones are pinned to their method
  versions; Insights' bands use the engine's own helpers; corrected doc comments; the behaviour layer no longer rescans its
  history every week, and steps 4–5 of the engine's day are one function. Nothing a person sees changes.
- The figure's player, integrated and tightened (8 November 2026; Roger: the player at top industry level and ready for new
  animation; the figure-animation handoff, "The integration pass"): the `Canvas` and Metal paths share one frame dispatch and one
  rule for when to stop drawing; each picture keeps its own posture state, so two moving pictures never blend into each other;
  the figure's values stay small on 512 KB worker stacks (no whole-player copies on a frame); the Metal path's decisions are a
  pure type tested on Linux, it never waits for a drawable it cannot use and falls back to `Canvas` if Metal cannot start; the
  energy state is read again when the app becomes active; a hand-over evicted from the cache is found in the background again.
  What Release draws is unchanged.

- The figure's player saves power (3 November 2026; the figure-animation handoff, "Efficiency, measurement and CI"): Home no longer
  redraws a figure that does not move (a reading or standing figure is drawn once, not 30 times a second); Low Power Mode and a
  seriously hot phone slow the figure to 15 frames a second, and a critically hot one shows the still, back to 30 when it clears.

- The figure's player ready for new animation (3 November 2026; the figure-animation handoff, "Dropping in new animation"): the
  Swift player reads clip format version 5 (`deform`, the lab's corrective deformations, matched within 0.001 px); what each
  posture plays is data (the postures manifest, `FigurePostures`), so a posture's clips go in as files and one entry; a posture
  change blends over half a second instead of cutting; the stretch's hand-over is found off the main thread; and one command,
  `tools/figure-rig/intake.py`, takes a delivery in (with `--check` for CI).

- Body age without blood pressure (Roger, 2 November 2026: decision 12's F6 and the separate call on the hypertension read, as
  the wellness wording audit and the EU launch research recommend): cuff readings no longer count, Apple Watch's hypertension
  notifications no longer widen the range, and the app no longer asks Health for either type. Methods, the body age page, the
  HealthKit purpose string, the privacy policy (all three copies, dated November 2, 2026), the spec, the release doc and device
  check 52 say so.
- Sleep regularity for a sleep that runs past noon (open decision 11, Roger, 1 November 2026): after a missed night the weekly SRI
  compares only minutes observed on both days, so a regular night-shift sleeper with a missed night scores 100, not 96.7.
  `AgeEngineMetamorphicTests` has no known issue any more.
- Body age's typical range, in Methods and spec 6.4 (Roger, 2 November 2026): about ±1–2 years with a VO2 max calibration and
  about ±4 years without one, what AgeEngine 3.7.0 gives, instead of "±2–3 years". Wording only.
- DQ-1 in shadow (the backend research's recommendation 29, lane b): what each Apple Watch night would feed the engine under a
  heart-rate coverage gate, an SDNN sample-count rule and RMSSD over asleep stages, counted in lr-inspect's new section 14 with a
  counterfactual replay of the tiers. Nothing the app shows changes. Design note:
  [docs/plans/2026-11-02-dq1-apple-night-quality-shadow.md](docs/plans/2026-11-02-dq1-apple-night-quality-shadow.md); device
  check 79.
- AC-1 in the replay lab (2 November 2026, lane b of the backend research): two external comparator arms, a NightSignal-style
  rule (Alavi et al. 2022) and a Snyder-style CuSum (Mishra et al. 2020), reimplemented from the papers' Methods and run beside
  Longroad's acute rule on the lab's null and acute populations, detection against alert rate at matched budgets
  (`EngineReplayCLI --comparators`, section 38; preregistered in `docs/plans/2026-11-02-ac1-external-comparators-preregistration.md`).
- TS-6 realism variants in the replay lab (Roger approved the preregistration on 2 November 2026): new null data variants that make
  the synthetic users' wear, nightly noise, tails, skin temperature, sleep and weekend drinking look like the LifeSnaps data,
  each built from the production person on new random streams and checked against a realism gate before any replay
  (`EngineReplayCLI --realism`, section 40; `tools/replay-realism` `--variant` and `--gate`). Every existing scenario stays bit for
  bit; nothing in the engines or the app changes. The gate (TS-6 report section 9) passed the Apple Watch wear variant (V1a), the
  ln RMSSD, skin-temperature and sleep variants and their WHOOP combination (V3–V7); the WHOOP wear, tail and Apple combination
  variants failed. A Linux preview of the replay is in `docs/replay-previews-linux.md`; the Mac run goes with the next close-out.
- RD-1, shadow only (research report, 2 November 2026): the slope tier gets a probability vector that is never shown. The engine
  service records the settled day's band uncertainty, the issued-readiness record carries P(tier = k), and lr-inspect section 12
  scores it against tomorrow's issued tier (draft EV-4 targets). No engine output, version or fingerprint changed.
- The Apple acute-gap diagnosis in the replay lab (2 November 2026; Roger's Apple-first priority): where Longroad's acute rule
  loses, on Apple Watch data, the infection clusters that AC-1's matched NightSignal-style cell detects (the secondary gate,
  the confirmation, the lagged baseline, R1, R0, R4's skin veto, the Apple Watch class) and what the false reds look like
  (`EngineReplayCLI --acute-gap`, section 39). It selects nothing; the candidate changes are a preregistration draft awaiting
  Roger, `docs/plans/2026-11-02-apple-acute-gap-preregistration.md`.
- TS-5, the export and backup schemas (2 November 2026, the backend research's recommendation 21): `docs/schemas/` documents
  every file a person's data leaves the phone in, with JSON Schemas (draft 2020-12) for the backup envelope and the wellness
  export, column contracts for the two CSVs, the encrypted container's layout and one committed sample per format version.
  Tests validate the production encoders against them, with the repository's own strict validator (no third-party package),
  and fail when a member is renamed, dropped or added without a schema change, or when an old sample stops decoding.
- CY-1 in shadow (2 November 2026, the backend research's recommendation 31, lane b): a retrospective wrist-temperature shift
  detector for each completed menstrual cycle beside the calendar's LUTEAL labels, with an RHR fever guard, and the person's cycle
  RHR amplitude with its near-zero fall-back, reported in lr-inspect's new section 15 with a counterfactual replay. Nothing the app
  shows changes. Design note: `docs/plans/2026-11-02-cy1-temperature-ovulation-shadow.md`; device check 80.
- RD-2 in shadow (2 November 2026, lane b of the backend research): an online changepoint detector (Adams & MacKay 2007) on
  sleeping RHR and the slope's nightly HRV that reports unlabelled level shifts beside production and changes nothing a user sees;
  its replay evaluation injects unlabelled steps into synthetic people's readings, Apple Watch first (`EngineReplayCLI
  --level-shift`, section 41). Design note: `docs/plans/2026-11-02-rd2-changepoint-shadow.md`. Since 3 November 2026 (Roger's
  approval) lr-inspect's new section 16 runs it over a copied store's nights, with the engine's labels and restarts, and lists each
  alarm with what production did in the 56 nights after it.
- TS-5's two export fixes (3 November 2026, Roger's answers of that day): the backup import refuses every wellness export, of
  this format version and of any later one (a marker starting with `wellness-export-`, or the export's event), with the same
  "not a backup" message; and the wellness export drops non-finite values from its monthly summaries, trends and coverage as its
  CSV does, so one such value no longer stops the whole export. No format change.
- TS-5 follow-up (3 November 2026): JSON Schemas for two of the payloads nested in a backup, the observation records per kind
  (`docs/schemas/observation-payloads.schema.json`, dates since 2001) and the App Group values (`app-group-values.schema.json`),
  with samples and tests against the production writers. Documents and tests only.
- The Apple acute-gap preregistration's Stage A in the replay lab (Roger approved
  `docs/plans/2026-11-02-apple-acute-gap-preregistration.md` on 3 November 2026): its candidate parts as lab tunings of the engine's
  acute layer (`AcuteTuning.apple`: a plain sleeping-RHR rule in place of or beside the confirmation's red, a sleeping-RHR
  co-gate, the gate's hot-night skin temperature and two-night respiratory-rate z, a baseline fallback window, one R0 multiplier
  and an Apple-only threshold scale), read only on Apple Watch profiles and off in production; the grid with the decision rule,
  the combination step and the robustness rows (`EngineReplayCLI --apple-acute-gap`, section 42, holdout and fresh-seed
  confirmation presets). First a lab defect fixed on its own: `CUSUMVariant` and `DayTrace` now use the engine's CLOCK_SHIFT
  multiplier. The Linux preview's answer on the tuning seeds is no change (no feasible cell gains 2.0 points; the plain rule C1 at
  δ 5 bpm detects 10.6 points more at today's red-event rate but fails the binding drinking look-alike constraint), so the holdout
  and fresh seeds were not read. Nothing is adopted: the official numbers and the decision follow the Mac run.
- The figure's GPU path, phase P2 of the GPU mesh plan (3 November 2026; Roger: the player ready at top industry level before new
  animation arrives): behind the DEBUG launch argument `-DVFigureRenderer metal`, Home's moving figure is drawn as fixed meshes by
  Metal into a `CAMetalLayer` on a `CADisplayLink` at the 30 fps cap, posed at each frame's target time on a monotonic clock, paused
  by the same rules as today plus a held pose; the frame log records when frames reached the screen. Version 5 deformations and
  posture blends draw on it as on the strips. Every decision is pure and tested on Linux (FigureRig's mesh draw list and playback
  rules; the pose source's mesh frames from the same caches); the app type-check now covers Metal, QuartzCore and
  SceneRenderingTests. Release draws exactly as before. Details:
  `docs/research/2026-11-03-mesh-p2.md`; the comparison on the Mac and a phone: `docs/plans/2026-11-03-gpu-mesh-p3-checklist.md`.
- The data side, integrated and faster (8 November 2026; Roger's integration and optimization pass): HealthKit deliveries are
  answered on a background launch, locked or not (the observers run from launch, through an app delegate); the store's work no
  longer runs on the main thread (the store is created off the main actor); the widget is reloaded before the forecast record
  and its calibration shadow, which now reads the stored forecasts once a month of history instead of once per answer; the
  body-age page, the weekly digest and the wellness export no longer read and decode every engine run ever stored; the report
  rebuild after an engine update reads each day's latest engine run only and writes every revision in one step; Delete All
  Data deletes in the store without loading every row first; every settlement, replay or backfill asks iOS for background time
  until it is done, so the app is not suspended in the middle of a store write; a settlement that fails is recorded (once a day
  per error type) and counted in the diagnostics report, where it used to look like a night without data. Smaller: the
  report-shown mark is written only when no deletion is under way, a schema marker that cannot be written no longer stops the
  launch, the typical wake time is no longer in public logs, and a band shadow that cannot be encoded no longer stops the
  morning's engine run.
- Validation and release tooling (8 November 2026; tools, tests and docs only, no app behaviour change): the Mac round compiles the
  package with its tests and the app for the iOS Simulator first and stops on a failure (`--compile-only` for a ten-minute check),
  triages a crashed `swift test` (the test in flight, the crash report, every test target re-run in its own process) and keeps its
  logs in `~/longroad-close-out-logs/`; the Linux type-check covers every Mac-only test target and package body and refuses stubs
  that declare an API the iOS SDK lacks; the figure's CI runs its tests on 512 KB stacks; build numbers no longer depend on the
  clone (`docs/release/builds.md` holds the floor); `tools/testflight-upload.sh` archives and uploads with an App Store Connect API
  key; the release harness check looks for the figure's six DEBUG launch arguments and the UI tests' `-DVClock` too.

### Changed outputs

- The engines review's no-output fixes (8 November 2026; E3, E4, E5, E7, E9, E10, E13, E14): None. No engine, Insights or lab
  output, version, `PlatformFingerprint` value, golden or stored byte moved; the replay lab's `--preset smoke`, `--comparators`,
  `--acute-gap`, `--level-shift` and `--apple-acute-gap` smoke reports are byte-identical before and after on Linux. ModelEngine
  gains public API only (`FeatureRow.effectiveLabels(relabel:)` and `replacingNightReadings`, `HardwareChangeFloor.index`,
  `RobustBaseline.rollingMedian` and `isBaselineEligible`, `EngineRunner.swcOverrides`); `FeatureRow`'s properties are settable
  inside ModelEngine only.
- The player's integration pass (8 November 2026): None. SceneRendering stays 3.9.0: the `release-poses` digests, the hold
  replays and every FigureRig golden are unchanged (`app-probe check`, the figure tests). Not drawing changes: the energy state is
  read again when the app becomes active; a hand-over is found in the background where it was found on the main thread (the same
  value); a picture no longer blends from another picture's pose. DEBUG only: a preview past its `-DVFigureAt` holds on `Canvas`.
- The data-side pass (8 November 2026): None. No engine output, fingerprint, golden vector, stored format or schema hash changed.
  New stored rows, additive: a `degraded` event with the new key `settlement.failed` (reason = the error's type name, no cycle)
  when a settlement fails unexpectedly, at most one per reason and local day (D10).

- Validation and release tooling (8 November 2026): None (scripts, stubs, a source-guard test and comments; no engine, record or
  rendering output, and no stored byte, changed).
- SceneRendering 3.6.0 → 3.7.0 (3 November 2026, the player's efficiency; after the GPU path's 3.6.0). What Release draws
  against 3.5.0: under Low Power Mode or a `.serious` thermal state the app screen's figure is drawn at 15 frames a second, and at
  `.critical` it is the still (`SceneEnergy`). Under normal conditions every frame is drawn as in 3.5.0, and the clock leaves out
  only frames identical to the one on screen (`SceneAnimationHoldTests`, `app-probe check`'s replay). The DEBUG Metal path follows
  the same rate and the same hold rule, and blends a posture change after a hold as the `Canvas` path does. The `release-poses`
  digests and every FigureRig golden are unchanged. No engine output, fingerprint or replay number moves.
- TS-5's nested payload schemas (3 November 2026): None (documents and tests only; no encoder or stored byte changed).
- TS-5's export fixes (3 November 2026): None. The wellness export of finite inputs is byte for byte unchanged (186 exports
  and their CSVs, the same SHA-256 before and after, docs/progress.md), so Insights stays 1.3.0; an export with a non-finite
  value failed before and is now written without it. No stored byte, format version, member or golden test changed.
- SceneRendering 3.4.0 → 3.5.0 (`23855795`): a posture change on the app screen blends over 0.5 s (the old and the new skeleton
  mixed joint by joint) instead of cutting (the hip moved 16–48 PSD px in one frame). Every frame without a posture change, every
  still and the widgets are unchanged (`tools/figure-rig/fixtures/release-poses.txt`, compared by `app-probe/run.sh check`). The
  FigureRig goldens: two version 5 test clips and a `v5_deform` sequence added to `lab-clip-poses.json`; the 17 other sequences,
  the 147 other stills and the director's runs unchanged. No engine output, fingerprint or replay number moves.
- RD-1 (`0651028d`): a new versioned shadow output, `rd1-band-uncertainty 1.0.0` (`ModelEngine.SWCBandUncertainty`),
  stored as a new event kind, `bandUncertainty`, one per engine run for the settled day when it has a band position. It is not
  in `DailyEngineOutput` or `EngineSnapshot`, so ModelEngine stays 2.19.0, every `engineRun` byte and every
  `PlatformFingerprint` value is unchanged on both platforms, and no replay number moves. `SWCBand`'s window and floor helpers
  were factored out for the rebuild without changing what `step` computes (the fingerprint tests pass unchanged). The
  `issuedReadiness` record gains an optional `tierProbabilities` (record version stays 1; a record without it has the same
  bytes as before, `IssuedReadinessTests.versionOnePayload` unchanged). `forecast-scoring` 1.0.0 → 1.1.0: a new evaluator,
  `IssuedTierEvaluation`; the existing scores are unchanged and so are their golden tests. New golden tests:
  `SWCBandUncertaintyTests` against `tools/rd1_band_uncertainty_reference.py`.
- AgeEngine 3.6.0 → 3.7.0 (`1bb200a8`): systolic blood pressure is no longer a metric (it was HR 1.4 per +20 mmHg after
  Lewington 2002, w 0.5, × 0.75 from 60, counted with at least 3 cuff readings in 30 days), and a hypertension notification in the
  last 90 days no longer adds 2 years to the range's upper end (`AgeInputs.hasRecentHypertensionEvent`,
  `AgeInterval.hypertensionUpperExtension` and `AgeParameters.Hypertension` are gone). The centre, the range and the display move
  only for a person with such readings or such a notification; on every other input they are bit for bit 3.6.0's (the 3.3.0 bit
  patterns of `AgeEnginePackageTests` still hold). Every estimate has four contributions instead of five, so new `ageWeekly`
  events and `_ageWeekly` rows lose the fifth, always greyed for those people. Stored estimates and lag states from 3.6.0 and
  earlier still decode, without the blood pressure entries (`AgeMetric.retiredRawValues`). The bump expires `_ageWeekly` (the
  current week is recomputed at the next settlement; `IntegerLag` keeps the displayed number until the next week) and rebuilds
  the stored daily reports once, their body age as shown. Golden tests moved, all in AgeEngineTests and recomputed independently:
  the typical fixture lost its SBP 112 (centre −3.10943 → −2.36171, half-width 2.06651 → 1.62887, below the spec's "typical
  ±2–3"), and the clamp, 1-SD, same-sign box and lag cases were rebuilt without blood pressure. No `PlatformFingerprint` value
  moved (none covers AgeEngine), on macOS or Linux, and no replay number moves (the replay lab never fed blood pressure).
  Same version (open decision 11, folded in before 3.7.0 left the branch): the weekly SRI leaves out of a pair that follows an
  unrecorded night the minutes into which the next night's sleep runs past noon, on both days (`SleepRegularityIndex.weekly`).
  A regular 06:00–14:00 sleeper: 96.67 → 100 with one missed night, 95.83 → 100 with two (the first and the seventh); a week with
  no sleep past noon after a missed night is bit for bit 3.6.0's. The weekly SRI feeds body age (its SRI term) and the weekly SRI
  chart (`SeriesInputsAssembler`); lr-inspect section 8 compares the new value with 3.3.0's. Golden tests: the known issue
  `nightShiftMissingNightKnownIssue` is now the passing `nightShiftMissingNightsKeepHundred` (all 256 patterns at +8 h, the
  sampled patterns at five offsets), plus `nightShiftUnderTheOldRule`, `shiftWorkerMissedNightStaysHundred`,
  `carriedOverMinutesAreLeftOutOnlyAfterAMissedNight` (98.29 new, 93.33 old) and `unchangedWithoutSleepPastNoon`. The replay
  lab does not follow it: its preregistered coverage-aware variant (phase 7 Task 6) now calls the frozen 3.4.0–3.6.0 rule
  (`SleepRegularityIndex.legacySleepDayWeekly`), so no replay output moves and nothing was rerun.
- New shadow candidate `dq1-apple-night-shadow` 1.0.0 (`ca681f43`, DQ-1): `Ingestion.AppleNightQualityShadow`, read only by lr-inspect
  section 14; no production path calls it, so no engine output, fingerprint, golden or replay number moves.
- Stored bytes without a bump (`ca681f43`, DQ-1): the `appleNight` payload's `quality` object gains an optional `asleepRMSSD` (median and
  sample count of the RMSSD samples whose midpoints lie in asleep stages), written by the night read from the RMSSD query it
  already ran, which now also returns the samples' end dates (`HealthQuerying.rmssdSampleIntervals`). nil is not encoded, so a
  night without RMSSD keeps HK-4's bytes; `quality` is outside `hasSameMeasurements`, so the key is written in place without a
  new stamp, and nothing settles again or replays.
- Replay lab: a new section 38 (`--comparators`, AC-1). No engine output, existing replay section, preset or random stream changed
  (the existing `--preset smoke` report is byte-identical).
- Replay lab: a new section 39 (`--acute-gap`, the Apple acute-gap diagnosis). No engine output, existing replay section, preset
  or random stream changed (the existing `--preset smoke` and `--comparators --preset smoke` reports are byte-identical).
- Replay lab, TS-6 realism variants (Stage A of `docs/plans/2026-11-02-replay-realism-generator-preregistration.md`): eleven
  appended data variants, random streams 20–24, `--realism` and a new section 40, and the tools' `--variant`, `--levels` and
  `--gate`. No engine output, existing replay section, preset, random stream or draw count changed: the `--preset smoke` report
  and `--final --preset apple` are byte-identical before and after on Linux; `NightPlan` keeps the night's raw draws and
  `DayTrace` the step-0 reset kind, which change no value.
- TS-5 (the export and backup schemas): none. Documents and tests only; no encoder, member name, key order, date strategy,
  format version or engine output changed. New format identifiers, not versions of any output: the schemas'
  `urn:longroad:schema:backup-envelope:5` and `urn:longroad:schema:wellness-export:1`.
- New shadow candidate `cy1-temperature-ovulation-shadow` 1.0.0 (CY-1): `ModelEngine.TemperatureOvulationShadow`, read only by
  lr-inspect section 15 and the lab check's tests; no production path calls it, nothing is stored, so no engine output, version,
  fingerprint, golden or replay number moves, and no lab source, scenario, random stream or report section changed.
- New shadow candidate `rd2-level-shift` 1.0.0 (RD-2): `ModelEngine.LevelShiftShadow` on `ModelEngine.OnlineChangepoint`, read only
  by the replay lab (new section 41, `--level-shift`) and tests. No production path calls it and it is outside `DailyEngineOutput`
  and `EngineSnapshot`: no engine output, ModelEngine version (2.19.0), `PlatformFingerprint` value, golden or existing replay
  section, preset or random stream changed (the existing `--preset smoke` report is byte-identical). `UserReplay.run` gains an
  optional `readingShift` whose nil default leaves every existing run bitwise unchanged. lr-inspect section 16 (3 November 2026)
  reads it too, with the same settings, over section 3's replay: none (no engine output, version or fingerprint moves; the other
  report sections are unchanged).
- Replay lab, a lab defect (the Apple acute-gap preregistration's question 5, approved on 3 November 2026): `CUSUMVariant` and
  `DayTrace.isOverThreshold` use the engine's R0 multiplier (1.25 on a night whose only R0 label is CLOCK_SHIFT, not 1.5). No
  engine output changed. Future runs of table H, the bundles, T33d's AL rows and the over-threshold counts can move on runs with
  such a night; recorded sections stay as recorded. The `--preset smoke` and `--comparators --preset smoke` reports are
  byte-identical; `--acute-gap --preset smoke` changes only in its AG10 note.
- ModelEngine, the Apple acute-gap candidates' parts (Stage A): none. `AcuteTuning` gains `apple: AppleAcuteParts` (default
  `.production`, every part off), `BaselineScale` an optional `fallbackWindowStart` (nil) and `EngineSnapshot` an optional
  `appleGateMemory` (nil, so no key is written), all read only for an Apple Watch profile with a part on. ModelEngine stays 2.19.0;
  no `PlatformFingerprint` value, golden test or existing replay section moves (S3), and the `--preset smoke`,
  `--comparators --preset smoke` and `--acute-gap --preset smoke` reports are byte-identical before and after Stage A (S1). Replay
  lab: a new section 42 (`--apple-acute-gap`; presets `full`, `holdout`, `apple-gap-fresh` on the new seeds 20261102–04, and
  `smoke`). No new data variant or random stream: the real-wear row R-a′ runs V1a's data variant on V1a's person with
  `forcedWear` false.
- SceneRendering 3.5.0 → 3.6.0 (the figure's GPU path, P2): a second renderer for the app screen's moving figure, Metal, selected
  only by the DEBUG launch argument `-DVFigureRenderer metal`. Without it every build draws as 3.5.0 does: the same `TimelineView`
  and `Canvas`, every still and the widgets (`app-probe/run.sh check`'s `release-poses` digests unchanged; `RigPoseSource`'s strips
  come from the same code, now generic over what a frame is drawn as). FigureRig gains public API only (`FigureMeshArt`,
  `FigureClipTransform`, `FigureMesh.frame(rigid:)`, `FigureMesh.Lattice`, `FigureRigFrame.meshFrame()`, `FigurePlayback*`,
  `FigureRedraw`); `FigureMesh` places version 5 deformations, and a frame without one exactly as before: no pose, mesh golden,
  engine output or fingerprint moved.
- Unchanged: ModelEngine 2.19.0, SceneEngine 3.9.0, Insights 1.3.0, ActionEngine 1.2.0, Experiment 1.2.0, FocusSession 3.2.0;
  storage schema 5.0.0 and the backup envelope.

## 2026-11-02 · Backend research lanes, schema 5.0.0, wellness wording and Xcode Cloud automation (`d61a3106`)

Merged into `main` with Roger's approval on 2 November 2026 ([Roger1of1/Longroad#3](https://github.com/Roger1of1/Longroad/pull/3)),
after the Mac round on `f80b07ee`. Details: [docs/progress.md](docs/progress.md), "Takeover audit and fixes".

- LP2 typed energy records on check-ins and smaller shadow records; the LP6 trial analysis (`lp6-analysis` 1.2.0, not run on
  real data); LP4 Step C evidence: each check-in records the spirit the body would have shown (lr-inspect section 6f). No visible
  change, SceneEngine stays 3.9.0; the C1 shadow candidate is 1.1.0 (its weekly cutoff in the device's time zone).
- Launch preparation: "See an example" (App Review 2.1), the App Store screenshot pipeline, the release harness for Release,
  Internal and Beta, the privacy manifests (boot time declared by the app and, since 1 November, the widget), the support page and
  the review notes.
- The night review of 31 October: 17 findings fixed, among them restored Apple nights no longer deleted after a backup import on
  a new phone, the daytime of cycles a catch-up brings back now read, Apple nights read as Apple in trial exports, and a held
  session-end sheet that no longer asks for a rating already given.
- A 21-morning Apple Watch end-to-end test; a two-year performance pass (warm replay about twice as fast, the report history
  linear instead of quadratic, every output byte-identical); an Xcode Cloud weekend check (`docs/xcode-cloud.md`).
- `SceneViewportTests.figureReach`, failing since `169542b` and missed in the round on `66e0869`, is fixed (`e26dd09`).
- The store at schema 5.0.0 (owner decision 10, option B, research ST-1): the three Swift array columns, whose storage SwiftData
  chooses and iOS 26.1 once changed, are explicit `Data` in a format Longroad fixes; every 4.0.0 store migrates with every value
  intact, through a crash-safe bridge (`VitalsSchema.MigrationPlan`).

### Changed outputs

- Storage schema 4.0.0 → 5.0.0 (`VitalsSchema.V5`; decision 10): `DailySettlement.contextLabels`, `EngineStateRecord.mean` and
  `.covariance` are stored as `contextLabelsPayload`, `meanPayload` and `covariancePayload` (`ArrayColumnCoding`: a JSON array of
  the labels in their order; little-endian binary64; empty = zero bytes), migrated from 4.0.0 value for value; the schema marker is
  5.0.0 and the backup envelope's `schemaVersion` 5, with the same JSON shape (backups 1–5 import). No engine output, fingerprint or
  replay number moves; the version hashes of `DailySettlement` and `EngineStateRecord` change by design (`SchemaV5Tests`).

- `lp6-analysis`, new 1.0.0, then 1.1.0 and 1.2.0 (`Sources/CalibrationTrial`, not linked into the app; `da6a071`, `56ccc62`,
  `8333b3c`): the LP6 trial reports. 1.1.0: exports read Apple Watch nights as Apple (Apple-only participants had landed in the
  WHOOP stratum); a cohort participant without a matched response holds the development run open until D_dev + 28 days; the
  development missingness counts the development period only. 1.2.0: the baselines and the stability weeks apply the stored-cutoff
  acceptance rule; a development period ends under the smallest offset shown in it; the final report's decoding failures count the
  final period only. No trial data existed, so no participant's report changed. No engine fingerprint or replay number is involved.
- C1 shadow candidate 1.0.0 → 1.1.0 (`SceneConstants.PersonalOffset.candidateVersion`, `56ccc62`): the weekly cutoff is Monday
  00:00 in the device's zone at issue, no longer under the issue-time offset, so a week with a daylight-saving change has one
  cutoff. Shadow only, never shown; SceneEngine stays 3.9.0, no fingerprint moved, and the replay lab does not run it. Storage is
  unchanged (the cutoff was already stored, and 1.0.0 entries are read back with their stored cutoff).
- New, with no earlier version: `lp4-spirit-shadow` 1.0.0 (`SpiritShadowEvaluation` in Insights, `ff760d7`; lr-inspect section 6f;
  Insights stays 1.3.0); `forecast-scoring` 1.0.0 (EV-3, `02af6ce`; not linked into the app or the widget); the `issuedReadiness`
  event, record version 1 (EV-1, `9cae55b`; a new event kind, no engine output).
- Fingerprints: no macOS value moved, and no replay number moved. TS-4 (`169b86e`) put a glibc value beside each macOS literal
  (`PlatformFingerprint.expected(macOS:linux:)`): Linux checks its own value, and the macOS one stays the authority.
- Unchanged: ModelEngine 2.19.0, AgeEngine 3.6.0, SceneEngine 3.9.0, Insights 1.3.0, ActionEngine 1.2.0, Experiment 1.2.0,
  FocusSession 3.2.0.

## 2026-10-31 · Takeover fixes, the figure animation, personal-calibration shadow and fast updates (`8373f6f`)

- Fixes from the takeover audit: Apple Watch cycles close in the store, a backup restores all 28 settlement fields, a background
  settlement past its limit keeps its follow-up steps, nights deleted in Apple Health leave the store, HealthKit reads follow
  time-zone changes, the store compacts after "Delete All Data", and the tooling scripts (`mac-close-out.sh` among them) stop on
  real failures.
- The walking figure from the illustrator's parts (D-UI-16), its action clips, the drawn pose on the walk's origin, the walk
  paused while out of sight, and a stretch at a focus session's end.
- The picture follows the body within minutes (SceneEngine 3.9.0, foreground widget reloads), LP4 Steps A and B (a current-energy
  axis, not drawn), and the LP6 shadow groundwork (the C1 personal offset recorded, not shown).
- Insights 1.3.0 (a sick night whose band is unavailable shows Recover), a backup passphrase of at least 8 characters, and the
  Live Activity's cost sentence redacted on a locked phone.
- Validated on Roger's Mac (rounds on `cf43ec0`, `e36257e` and `66e0869`, and a re-run of `UpdateLatencyTests`); merged with
  Roger's approval (31 October 2026). The `66e0869` round also failed `SceneViewportTests.figureReach`, which was missed then;
  see the entry above.

### Changed outputs

- Insights 1.2.0 → 1.3.0 (`8cc6b42`, Roger's decision of 29 October 2026). On a scored, non-TRAVEL night whose band position alone
  is unavailable, an acute yellow, a confirmed red or a likely off-signal now shows Recover instead of dashed Steady; the new
  optional `ReadinessSummary.bandUnavailable` keeps the reason. The same bump makes `BandCalculator.wrap` return 0 instead of 1440
  for bedtimes on both sides of midnight. Knock-on: the settlement's `statusTier` column and an experiment unit's tier follow the
  display tier. Every stored report is rebuilt once, with an `engineUpgraded` revision. No engine fingerprint moved (the engines and
  every push are unchanged); the replay lab does not read the report builder, so no replay number moved. `ContractCodableTests`
  pins the version and the additive key.
- SceneEngine 3.8.0 → 3.9.0 (`163b690`, update latency). New snapshots carry `basePostureTimeline`, the pose's own time changes
  (reading 10 minutes into sitting, resting from habitual bedtime − 30 minutes, reading again when E(t) falls to 0.1), so Home and
  the widget change the pose on the minute. Snapshots without the field expand bitwise as 3.8.0. The composer, the forecast and the
  recognizer are unchanged, so no forecast fingerprint moved, and the replay lab does not use SceneEngine. `SceneEnginePackageTests`
  pins the version; the LP4 golden (`MorningTierGoldenTests`) had hashed the version string and now pins the one it was recorded
  under (`66e0869`).
- New, with no earlier version: the C1 shadow candidate 1.0.0 (`6df8ce9`; LP6 groundwork, stored in issued forecasts, never shown)
  and the figure clip format, version 1 (`FigureClip`, `6e191f4`).
- SceneRendering 3.2.0 → 3.3.0 (`dfd1627`, 28 October 2026): the figure is drawn from the illustrator's 20 parts (D-UI-16).
  Rendering only, no engine output.
- Stored bytes, no version (`577b970`): engine outputs, feature rows and action days encode their label sets sorted, so the bytes no
  longer follow the per-launch hash seed. No value changed, and no fingerprint moved (`EngineFingerprint` hashes its own numeric
  projection, not these encodings).

## 2026-10-28 · Cards on every screen, a purchase-free Beta build, the new icon and the storage cleanup (`6874be4`)

- Every screen on the yellow pad's white cards and the pen-outlined primary button (D-UI-15); the purchase-free Beta
  configuration and scheme for TestFlight (Internal also free); the illustrator's painting as the app icon (D-UI-11).
- The unused schemas V1–V3 and the test-only store APIs removed (Roger's one exception to the additive storage rule; V4 is the
  floor). Mac: 3,874 unit tests, four configurations with 0 warnings, 63 of 63 UI tests.

## 2026-10-27 · The yellow pad (`5400e75`)

- Home and the slope page on an aged pad with round white cards, the picture recessed along its wash edge, Notes cards, Start
  focus as a pen-outlined button (D-UI-15); the Health update purpose string and `ITSAppUsesNonExemptEncryption = NO`. Mac:
  3,871 unit tests, 0 warnings, 57 of 57 UI tests.

## 2026-10-26 · The Field Notebook app, the watercolor picture and a clear public Home (`e3d392e`)

- The Field Notebook UI replacing the gray box, with LP1–LP5, the public Apple-Watch-only build and the UI refresh; the watercolor
  picture after the illustrator's painting (D-UI-13); the clear public Home and hand-drawn detail pages (D-UI-14). Mac: 3,870 unit
  tests, 0 warnings, 57 of 57 UI tests.

## 2026-10-09 · English README and the UI design discussion (`6e8b368`)

- Documents and tooling only: the English README (Roger, 9 October 2026) and the UI design notes D-UI-1 to D-UI-9.

## 2026-10-09 · 清理与重整

- 文档：目录分层（`docs/specs`、`docs/plans`、`docs/research`、`docs/release`、`docs/history`）；新 README、CONTRIBUTING、架构文档、文档索引、
  tools 说明；进度文档压缩为现状。
- 代码：四个大包（AppCore、Ingestion、ModelEngine、Insights）按功能分子目录；三条清理车道删去无人引用的类型、成员与常量，合并重复的
  助手（流水线收尾、视图小件、事件快照映射、统计与日期键、回放 CLI 的输出外壳），改准过时注释；Linux 自查的两个替身换成纯文件。
  引擎输出不变（不升版）。
- 修正：导出文件写进注入的导出目录（UI 测试里删除全部数据清得到）；`.gitignore` 挡住 `whoop_probe.py` 的令牌与日志。
- 验证：owner 的 Mac 第十二轮，全量 3,576 条、app 与 widget 零警告、UI 测试 24 条全过。

## 2026-10-09 · 阶段 6 灰盒 UI 收口与后端补完（`14299a3`）

- 灰盒 UI T4–T14：付费墙与锁定叠层、引导八步（含 Apple Watch 路径）、设置（连接、档案、通知、画面与专注、数据与删除、诊断、关于）、
  场景屏、专注 UI 与 Live Activity、组件、方法页与实验四态、预报记分卡；双语字串目录收口（守门无豁免）。
- 无障碍：次要字与链接字的对比度色板、44 pt 点击区、Dynamic Type 源码守门；无障碍审计 10 条与截图巡览 29 站。
- 后端补完：感觉打卡与身体不适接进组合根（场景屏「我的感觉」）、一致率报告（`FeelAgreementJob`）、血压与 Apple Watch 血压提示进年龄、
  TRAVEL 相位线性过渡（SceneEngine 3.6.0）、急性原因 CLOCK_SHIFT、R3 落点改写、「已修正」门槛、后台刷新链修复、详情层读口（`InsightsPort`）。
- MetricKit 耗电与重活计时、iOS 27 有限历史与锻炼心率区间（Xcode 27 才编进来）、不接第三方 SDK 的守门。
- 验证：owner 的 Mac 第十轮，全量 3,586 条、app 与 widget 零警告、UI 测试 24 条全过。

## 2026-10-07 · 阶段 7 收口（`dff2112`、`dc39d56`、`1565e9a`）

- 终版全量回放第 37 节：两组种子硬预算全过，Apple 按性别全过（owner 的 Mac 正式确认，与 Linux 预览逐行相同）。
- 十二周端到端测试 `Phase7EndToEndTests`；规格附录 A 与实机清单第 25–42 项同步。
- lr-inspect 第 13 节「Apple 夜间来源」；换夜间来源的后端（按时间线只留生效来源、换的那一夜标硬件更换）。

## 2026-10-02 · 阶段 7 车道 C / D / E / H / I（`f81b28b`、`11e455b`、`a1b52b8`、`11b3feb`）

- ModelEngine 2.16.0 → 2.19.0：只有 SDNN 的表读 ln SDNN 坡度（T38）；CLOCK_SHIFT 与身体不适标签（T15₀）；步行心率与心率恢复进长期层（T18）；
  Apple 白天负荷进回归块（T33b，采纳 L1）。
- Insights 1.1.0 → 1.2.0：「有点不对劲」三级第二次口径（T21）；Apple 夜 HRV 质量按样本数（R-P7-I25）。
- ActionEngine 1.2.0：采纳对照 28 天基线、C 改为提前上床、W 新来源（T27）。
- 未采纳（按预注册）：月经锚定（T12 两次）、白天零步心率门（T13）、长期层 HAC / GLS（T17）、ALTITUDE 标签。

## 2026-09-26 · 阶段 7 车道 C / E / F / I（`2bf5bc0`、`881a32f`、`6eff311` 起）

- 急性层采纳 A3 的 4-01（ModelEngine 2.15.0，T11）。
- 准备度解释（T20）、周报 v2 与导出（T24）、行为关联（T25）、精神预报与命中率记分卡（T26，SceneEngine 3.5.0）。
- 车道 I（只戴 Apple Watch）：Apple 夜的组装与读取（T29–T32）、按夜间设备的引擎结构（T33a，ModelEngine 2.14.0）、没有结算也画场景（T36）、
  生殖健康三类读取（T34）、隐私清单。

## 2026-09-25 · 阶段 7 地基与车道 A / B / D / E / G（`564812c` 起）

- 计划（28 个任务、8 条车道、40 条裁定）；Insights 包与 `DailyReport` 单一真相（T1–T3、T19、T22、T23）。
- SRI 与身体年龄（T6–T7）、实验的有效性门与四态（T8–T9，Experiment 1.2.0）、跨源 RHR 个人偏移（T5）、HealthKit 新读项（T4）、
  协变量边缘化（T14）、坡度档滞回（T16）。
- 产品改名 Longroad（R-P6-33，原代号 DualVitals）；长期层 ln rMSSD 调参维持 2.11.0（R-F3）。

## 2026-09-24 · 阶段 4b、阶段 5、阶段 6 地基

- 动作引擎（规格第 8 节，ActionEngine 1.0.0）：粘性日动作与安全降级、采纳与一次性校准、字幕行与晚间条目、周报的「一件事」W。
- 阶段 5：英文为开发语言、后端句子双语（A 线）；买断与试用的权益状态机、断开 WHOOP 与删除全部数据（B 线）；联邦假日按规则、
  诊断包、finding 去重、WHOOP 限流与退避（C 线）。
- 阶段 6 地基：AppPresentation 包与端口、字串目录机制与守门、UI 测试工装（T1–T3）。
- 第一次真机数据核对的修复（AgeEngine 3.3.0）；长期层 ln rMSSD（R-F2，ModelEngine 2.11.0）。

## 2026-09-23 及以前 · 阶段 1–4

- 阶段 1 数据地基（WHOOP v2、HealthKit、SwiftData 存储）、阶段 2 模型引擎、阶段 3 场景与专注（含 widget）。
- 阶段 4：个人随机化实验、精神预报校准、公共假日、换设备、δ 重选、跨源一致性、通知决策；误报率回放实验室与推荐组合（ModelEngine 2.2.0 起）；
  首次 90 天回填；Mac 端真实数据核对工具（今 `lr-inspect`）。
