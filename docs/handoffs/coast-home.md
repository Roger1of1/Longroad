# Hand-over: Home as clear as it was, and one touch opens the page

Lane `claude/coast-home`, cut from `claude/coast-and-pages` at `b00c31c3` on 25 December 2026 (Seattle). Specification:
[the plan](../plans/2026-12-25-coast-and-pages.md), section 8. What it takes back in part is the plan of 24 December
([clear-first-minute](../plans/2026-12-24-clear-first-minute.md), 3.1 to 3.4 and 3.10 to 3.14). The work around it is
[coast-and-pages.md](coast-and-pages.md).

## What this lane builds

The owner, 25 December 2026, 19:16 in Seattle: "主页那个 rested usual workout 这几个按键不需要，就是主页要保持清晰，像原来的一样，只是说你点进那些解释要易读一点". The
scene Home (the Internal, Beta and Debug builds) is again the date, the day's sentence, the picture, the grabber and two buttons, as it
was at `e3243a37`; one touch on the road, the sky or the person opens the page that explains it. The public build's classic Home, the example, the widgets and the Lock Screen
are as they were. (That build has had this Home too since 28 December 2026, D-UI-34.)

What stands on Home, in every state:

| state | at the top | under the grabber | foot card | a touch on the picture |
| --- | --- | --- | --- | --- |
| first screen of a fresh install | stamp; "One picture of how your body is doing" and its line | no grabber; the line "Tap the road, the sky or the person" alone, 16.5 pt | "Use my data", "Look around first" | opens that page of the sample, stamped; closed, back here |
| Home before Health was asked for | stamp, Details, Settings; the sample day's own sentence | the line, 14 pt, until the first touch | "Use my data" alone, the card's whole width | the sample's pages |
| Home while the own day is on its way | stamp, Details, Settings; the status sentence with its rule or link | the same | Home's two buttons | the sample's pages |
| the own Home | date, Details, Settings; the day's sentence (on a day without one, the person's) | the line, 14 pt, until the first touch, one day at most | Home's two buttons | opens that page |
| a focus session | the session's words, "Then walk 10 min", "Remind me then" | no line | the session's row over the buttons | opens that page |
| "How it works", from Settings | stamp; "One picture …", then what the taken day means | nothing | Rested, Usual, Worn out over "Close" | on the person: the next day; no page |

## State

- Done: all six steps of the brief. Home; the sample day; the key row, the answers and their words and tests gone; the widget's link; VoiceOver's actions; the UI tests; the papers. Then, once
  nothing used them any more, the picture's marks (`SceneSkyMark`, `SceneRoadMark`) and, last and in a commit of its own, `SceneHighlight`.
- Next: nothing in this lane. The join is the lead's; what it has to watch is under "For the join".
- Open: nothing that needs the owner.

## For the join

- **The catalogue.** Two keys were changed on two lanes: `scene.answer.hint` and `scene.answer.hint.noPerson`. This lane's are the plan's (8.1: 点一点路、天空或小人; the pages lane has 点一下…), and
  `SceneTouchTests` holds them. `tools/strings.py merge` keeps the side it is merged into and names both keys on stderr.
- **Two files conflict, each in one place** (tried with `git merge-tree` on 26 December, 04:19 UTC). `WatercolorBackdrop.swift`: the scene lane put `Parts` where the highlight's environment value stood; keep
  `Parts`, without the `highlight` under it. `tools/linux-check/Package.swift.linux`: the pages lane's `SceneComposition+CloseUp.swift` on the line over the one that lost `SceneHighlight.swift` and
  `SceneMarkGeometry.swift`; keep the first line of the one and the second of the other.
- **Two tests quote sentences that the pages lane has rewritten** (read, not run together): `OneNameTests.person`, a child's and an old person's day ("You look old today"), and the table `ExampleSampleDayTests.partsSay`,
  which runs only on a Mac, so no check on Linux shows it.
- **SceneRendering's version** is still 3.41.0 here. `ScenePictureActions` (new, public), `SceneNotebookHandle`'s line under the grabber, and the end of `sceneHighlight` and the marks belong in the entry
  of the version that joins the lanes; 3.39.0's entry says already that the last two went.
- **Comments in the pages lane's files** that still tell of the key row or of the answer in the headline's place: `SceneAnswer.swift` (its first lines), `SceneLayoutMetrics.swift` ("the foot's card holds the key
  row too, 53 pt of this room": a session's row does now, while it runs), `tools/watercolor-art/check_scene_picture.py`, and the comments of the `scene.answer.…` keys in the catalogue.
- **`SceneDayAdvice.opening` and the `SceneTouch.Opening` it gives** have no user any more but the pages lane's test. `SceneDayAdvice.make` is the Steps page's.
- **`SampleDayTests.expectPages`** finds a page by `Detail.sheet`, `Detail.close` and `Detail.page(…)`, and the stamp by its words in a text inside the sheet: a page's new header has to keep them.
- **The shot list and the public test's texts** quote the pages lane's sentences, and Body age's as they were before it.

## Decisions

Chosen here, where the plan does not say:

1. **The line's place.** `SceneNotebookHandle` centres the grabber and the line in the band between the road's low end and the foot card, with 15 pt of air over and under them. The ground
   line runs from edge to edge, so on a hill it comes down to one end of a long line of words: the line stands only where all of it lies on the grass beside the road (`roadDepth`, 0.21 of the
   child's height under the ground line, which is the coast's path with the rough edge of its grass). Else it is left out: from about the first accessibility text size on, on steep
   roads. It never lies over the person or the foot card, on any phone, hill and text size (`SceneNotebookHandleTests`).
2. **Its size** is the lead's (16.5 pt) where it stands alone on the first screen and 14 pt under the grabber: two of three first-time readers nearly missed the small one there. Its ink is
   the ground zone's first (`inkWords(ink, .ground, plan)`, the one place the scene lane's change reaches it by): the second falls under 4.5:1 at nightfall.
3. **When it goes:** 0.6 s after the first touch, once the page covers it, so that nothing moves under the finger. It is not there under VoiceOver (which has the actions), in a
   focus session, and in "How it works". The own Home's one day counts from the first day the line is really drawn.
4. **A touch has no tick.** The page that rises is the answer. The open sky and the headline do nothing. On a morning without an energy reading nothing is painted in the sky, and the place its piece would have
   still answers (`SceneGeometry.skyPlace`): that page asks "How do you feel?". With body age off the person has no page, and the road he stands on takes the touch (`SceneTouchMap`'s `hasPerson`).
5. **The words of the line are part of the road:** a finger on them opens Recovery, not Details. The grabber's own target ends where they begin.
6. **"Use my data" alone, and "Close" alone, take the card's whole width.**
7. **The widget's link.** *Taken out on 26 December 2026 with the widget's words (D-UI-31): the widget's link is the plain `longroad://scene` again, and what follows is history.* (`longroad://scene?answer=person|recovery|energy`; the link names a part of the picture and nothing finer, so the line about a walk, the day's own sentence,
   opens plain Home) opens the part's page 0.6 s after Home is free: its readings read, no other sheet up. A person who opens something else first is not interrupted; a part without a page leaves Home as it is; a sample day drops
   the link. The root hears it (`AppRootView`) and keeps what it means until Home or the first run stands (`OpenedLinks`), because neither is there yet when the link starts the app; it is forgotten when the
   app leaves the screen. `-DVLink` (DEBUG only) hands a link to the root before the composition root is built, so that a UI test can follow it; `tools/check-release-harness.sh` looks for it.
8. **VoiceOver's actions** sit on the picture's one element, handed to `SceneView` through the environment (`ScenePictureActions`; two lines in `SceneView.swift`, which is the scene lane's file): an
   action on a view beside that element would not reach it. Nil everywhere but on the scene Home.
9. **`-DVSampleDay`** is gone: the first screen has one day, and the tour takes the others in "How it works".

## Checks

| check | result |
| --- | --- |
| `strings.py check` | passed |
| `tools/linux-check/run.sh --filter`: 217 tests in 40 suites (the handle, the touch map and the touch, the hint, the sample's plan, one name, the layout, the sketch, the text column, the straight hill, the geometry, the answers, the words, the link, the widget's facts, every guard) | passed (Linux) |
| type-check of the app in Debug, Release, Internal and Beta, and of the widget in all four | 0 errors, 0 warnings |
| type-check of SceneRendering's whole bodies, `SceneRenderingTests` and `AppPresentationTests` | 0 errors, 0 warnings |
| type-check of the UI tests | only the nine known errors of the Linux stubs (`NSPredicate(format:)`, `NSNumber`, `executionTimeAllowance`) |
| `stub-guard.py` | 0 findings |
| `repo_check.py` | conflicts, secrets, large files, Python 3.9, index: 0; 186 links, all into folders this checkout leaves out |

The UI tests have never run (there is no simulator on Linux), and neither have the tests that need a Mac: `ExampleSampleDayTests` and `ExampleHomeTests`, whose names changed here, are type-checked only.

## For the Mac round and the phone

- UI tests that are new or rewritten: `HomeTouchTests` (was `HomeAnswersTests`), `SampleDayTests`, `HomeTests.testSceneWordsNeverCoverTheFigure`,
  `FocusSessionTests.testAFirstSessionOnTheSceneHome`, `AccessibilityAuditTests.testHomeSceneTouchLine`, `testSampleFirstScreen`, `testSampleFirstScreenDark`, `testSampleLookingAround`, `testHowItWorks`.
- The tour's pictures: `home-scene-hint`, `home-scene-hintNight`, `home-scene-hint-small` (is the line whole, on the grass, off the road and the person?), `sample-first`, `sample-first-small`,
  `sample-looking`, `sample-looking-small`, `sample-howItWorks` with its two other days; and any `home-scene-*` beside its picture at `e3243a37`, which it should be again.
- On the phone, `docs/field-validation.md` item 84. What only a finger can tell: whether the page that rises on a single touch feels at once; whether a pull up that begins on the road still opens
  Details; whether VoiceOver offers the picture's three actions and comes back to the picture when a page closes.
- The widget's second tap: the page should come up by itself half a second after Home, also when the app was not running.
