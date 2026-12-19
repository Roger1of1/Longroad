# The outside review of 19 November 2026: the figure's items (F-1 to F-47)

The lane for the figure (FigureRig, SceneRendering's pose source, the parts lab and the probe's checks), 20 November 2026, on
`claude/sleepy-meitner-fcf9up` from `b528e6a1`. The review was written against `0fd5c496`; each claim was checked on this tree
before anything was changed. F-42 (the two drawn-figure views) is the widget lane's (W-8, W-9). Nothing here was pushed.

## Commits

| Commit | Items | Output |
| --- | --- | --- |
| `cafcb789` | F-6 | none (31 new digests) |
| `4501c3d3` | F-5, F-14 | none |
| `df8cdaa2` | F-13, F-16, F-18, F-19, F-20, F-21, F-22, F-25, F-26, F-29, F-30, F-46 | none (`release-poses` 48 cases as before) |
| `99463564` | F-4 | none (allowances only) |
| `c70ebb96` | F-3 | SceneRendering 3.25.0: `child home standing 20 s` |
| `4d42e2f7` | F-7 | SceneRendering 3.26.0: the three `walk stops ... drained 60 s` |

## What was done

| ID | Outcome | Evidence and notes |
| --- | --- | --- |
| F-1 | Confirmed, deferred | The probe measures it (`run.sh check`, "calm: the first frame of a cold launch"): Home opened on resting takes 49.9 ms for its first frame on Linux (optimized), reading 47.4 ms, standing 8.2 ms: the settled stage runs its enter chain and up to a loop of its hold (12 to about 24 s, some 3,000 to 5,800 player steps) before the first frame. A cache does not give the same frames (the grid times depend on the absolute time), so the fix changes output: build the settled stage off the main thread on the source's first sight, as the stretch's hand-over is (`RigPoseSource.prepareHandover`), or begin the seat from its hold's still. Needs a Mac measurement (the cold-launch signpost) and a lane of its own. |
| F-2 | Not measured, deferred | The carry in `ClipKinematics.resting(onLeg:)` and `opened` is up to 60 + 20 (and 30 + 20) trial reaches a hand a step when a seated hand is outside the limits; a warm start from the last step's carry changes the frames (the carry is found anew each step). The trial copy of the joints is the cheap part to cut; neither was done tonight. `run.sh measure-alive` gives the seat's frame cost for the before and after. |
| F-3 | Fixed | `bounce_toes`'s ten heel-roll keys were 0.1 to 0.3 of a frame off the 1/30 s grid (`bounce_toes.feet.js` keyed seconds); each is now its nearest frame, and feet.js writes the clip as the editor does (its JSON.stringify layout would have failed the test's byte-for-byte check next). `clip_check.js` refuses a key off the grid (every keyed track and the events); `intake.py` (the CI's intake check) runs `test_motion_tune.js`, which passes again (22 tests). The six lab fixtures also carried a stale hash of lab/rig.js (`cf0b0bc8` changed it without regenerating them), so `intake.py --check` failed before tonight; regenerated. An output change: SceneRendering 3.25.0. |
| F-4 | Fixed (tightened) | Re-measured on every tier (table below): the grown-up's seat had been allowed 520 hole px, 2,300 speck px and 27 doubled px a pose; it measures at most 18, 8 and 8. |
| F-5 | Fixed | Four new sequences on every body's fixture (`CHARACTER_EXTRA_SEQUENCES` in `export_clip_poses.js`): on 11° and 18°, off the walk down onto the ground seat, the seated yawn, the book, up again; and standing, the yawn, the brow wipe and the pause on the stick. The samples carry the stick's line where the player sets it apart from the hand (the older man seated), and `CharacterGoldenTests` holds the Swift player to it. The four fixtures' first ten sequences are unchanged. |
| F-6 | Fixed | 31 new `release-poses` digests (Linux, from `b528e6a1` with nothing drawn differently): the grown-up and the older man on a day of their level (every posture's still and a second of it moving, Home opened standing, resting, reading), the child day (its pack's `bounce_toes`), and a minute of the drained walk with its stops on each age's body; the check also holds those cases to the stops and picks they pin. These digests are Linux's, as the 17 before them: the Mac has no copy to re-record. |
| F-7 | Fixed (Roger approved, 20 November 2026) | The drained walk's floor in `RigPoseSource.parameters(for:)`: the head no lower than -4 degrees, the foot lift no lower than 0.55, on the walk and the stand. Only the Recover vector is under it (-8 degrees, 0.4); Care (-3, 0.6) and above are unchanged. SceneRendering 3.26.0. |
| F-8 | Not reproduced | 18 runs of three minutes (the grown-up and the older man; steady, low and drained; three seeds; 5 degrees): every `hand_on_back` played its whole clip (3.73 s, on top 3.87 to 3.93 s with its fades) and every `cane_rest` its whole (on top 5.50 s at the older man's tempo), each followed by the rest on the stand before he walked on. The stop's length is the gesture's at the body's tempo plus the rest, counted from the stand (`FigureBreakSchedule.Lengths`), and the step to a planted foot comes before the stand. |
| F-9, F-10, F-11 | Deferred | Per-frame work (the request's cell and table resolved several times; the coat's 29 hem samples rebuilt; arrays made each step). Each is a cache or a buffer that leaves the frames as they are; none was measured tonight, and none is a P1. |
| F-12 | Deferred | The 20 retired clips are 131 KB of the 328 KB of clips; FigureRig's goldens and tests play them from the bundle. Moving them to a test-only bundle needs a second resource bundle for the tests (or the tests reading the lab's files). |
| F-13 | Fixed (part) | `FigurePacks.waiting`, empty since 15 November 2026 and read by nothing but two tests, is removed. `FigureActionStage.standBeat` (0) stays: it is a documented knob with its test (`CalmFigureTests`). |
| F-14 | Fixed | A body file is refused with a step of its prop whose lift is not above 0, or a prop with no length (its tip at the near wrist): the seated stick divides by both (`CharacterGoldenTests.refusals`). |
| F-15 | Deferred | A very short coat squeezed to nothing standing: no such body exists; a guard belongs with the next body's intake. |
| F-16 | Fixed (part) | The seated range is one named pair (`ClipKinematics.seatedHips`, 0.5 to 1.7) read by the kinematics, the coat and the retargeting, and `seatedShare(_:)` is the one function the two arm limits use. The coat still reads the hips' height unscaled by the body's leg where the kinematics scale it: making them agree moves the grown-up's coat (an output change for its own lane). The lab's rig.js still writes the numbers out. |
| F-17 | Deferred | The cane's grip constants in `SeatedCane.swift`: a naming refactor; not reached. |
| F-18 | Fixed (Swift) | The arm-limit margin is one function (`ClipKinematics.armLimitMargin`), bit for bit. The lab's two copies in rig.js remain. |
| F-19 | Fixed | `GroundSitTests.seatPlacesAreTheClips` binds `ClipRetarget.seatedFeet`, `stanceFeet` and `seatedHip` to the bundled clips' keys. The "0.03 against 0.05" is the rise's back foot, which steps to 0.05 on its way up: an in-between key, 0.07 of the way for the ramp, not a stance (the test says so). |
| F-20 | Fixed (part) | The probe's copy of the book (`bookCorners`) takes the body's size as the app does (`bookScale`, `FigureBodyFit`); its only check is on the reference, so nothing measured moves. The Python mirror is still a third copy. |
| F-21 | Fixed | `bookHand` is `bookGrip` in both comments. |
| F-22 | Fixed (part) | The handoff's three dated sections (9 to 11 November) are marked history. The 421 lines of version notes in `SceneRendering.swift` stay: moving them to `CHANGELOG.md` is outside this lane (another lane owns that file tonight). |
| F-23 | Needs Roger | See "Numbering" below. |
| F-24 | Deferred | A walk's stops and a posture's stage seeded by the same second: they start in different seconds in every path measured (a stop's stage starts 3 s or more after its schedule). A salt re-rolls every walk's stops (an output change) for no visible gain. |
| F-25 | Fixed | The cue windows are `FigureCueDetector`'s named defaults, read once by the pose source; `awayGap` (2 s) and `Walk.showing` (0.25 s) answer different questions, and each now names the other. |
| F-26 | Fixed | The pose source maps the day's level to FigureRig's age through `FigureAge(level:)` (moved to `FigureAge+Level.swift` so the probe builds it), not by comparing the names' strings. |
| F-27 | Deferred | The spirit band converted twice (`RigPoseSource`, `SceneDrawnFigure`): the second is the widget lane's file. |
| F-28 | Deferred | The uncached `FigureBody` loading behind a public entry: needs a look at every caller on the Mac side. |
| F-29 | Fixed | The three force unwraps in `RigPoseSource` are safe bindings, same frames. |
| F-30 | Fixed | The looped `hands_on_knees` is out of `FigurePacks.bodyStateClips`, and `PacksTests.noLoopedPicks` refuses a looped pick, cue or stop gesture in any cell. |
| F-31 | Deferred | `optd/point_sky.beats.json` is read by the Option D prototype's `preview.js`, and `picks_phase2.js` is how the tuning log says the phase 2 picks were made: archive them with Roger's say. |
| F-32 | Fixed (table), ratchet deferred | The debt table below. A check that fails when a measure improves needs the allowance per tier (one allowance covers four tiers today): left for the seam check's next change. |
| F-33 | Deferred | Long files (RigPoseSource 1,500 lines, the probe 3,400, rig.js 3,400): splits by responsibility, best done when nobody else edits them. |
| F-34 | Out of this lane | `SceneParameters`' coding is SceneEngine's. |
| F-35 to F-41 | Deferred (known art issues) | Plans below. |
| F-42 | The widget lane's | |
| F-43, F-44, F-45, F-46 | F-46 fixed; the rest deferred | F-46: `FigureClipTests.bundled` now also holds every lab clip file to the bundled library by name (a file skipped for an error or a misspelled `format` fails it); FigureRig has no logging by rule (`SignpostGuardTests`). F-43 (two widths of the figure), F-44 (the shadow's per-frame array), F-45 (the older man's still and an unbounded cache): small, not reached. |
| F-47 | Report only | `493c1c25`, `86076e2c`, `92320b4c` and `dd69af34` are "wip" commits; no history was rewritten. Squash or reword them at the merge into `main`, if Roger wants a clean history. |

## Numbering (F-23)

SceneRendering 3.22.0 named two different outputs on two lines, and 3.23.0 and 3.24.0 were taken by product v3's renumbering
(17 November 2026). This lane adds 3.25.0 (F-3, the bounce's keys) and 3.26.0 (F-7, the floor). Other lanes tonight may bump it
too. Recommendation: at the integration, renumber the lanes' bumps in merge order (the next free number each, as
`docs/architecture.md` section 6 already says), and from then on keep one number per merged lane, never "x.y.z also" for a
change after a TestFlight build has carried x.y.z. FigureRig has no version of its own: its output moves with SceneRendering's
(the only package that draws it), and `release-poses` (now 48 cases, every body) is its fingerprint on Linux; a FigureRig
version would only duplicate that, so the recommendation is no second number.

## The seam allowances, measured (F-4) and owed (F-32)

Measured on 20 November 2026 on Linux (Swift 6.2.4), the grown-up's seat and rise on every tier (`run.sh check`'s `sit_check
middle` windows), the worst of the four tiers:

| Window | Hole px a part (was allowed) | Speck px a part (was) | Doubled px a pose (was) | Now allowed |
| --- | --- | --- | --- | --- |
| The hand-over and the seat, 7.4-12.3 s | 18 (520) | 8 (2,300) | 7.9 (27) | 22, 10, 10 |
| The rise, 52.9-56.5 s | 8 (520) | 13 (2,300) | 31.4 (33) | 10, 16, 33 |

The debt: every allowance in `run.sh check` that holds a measured fault rather than none, with when and why it was set.

| Check (run.sh) | Allowed | Since | Why (what it holds) |
| --- | --- | --- | --- |
| `sit_check middle`, seat | 22 hole, 10 speck, 10 doubled a pose | 20 November 2026 (was 520 / 2,300 / 27 from 14 November) | The grown-up's coat over his near thigh in the seat (5 to 18 px of hole, worst on 11 degrees) |
| `sit_check middle`, rise | 10 hole, 16 speck, 33 doubled a pose | 20 November 2026 (was 520 / 2,300 / 33) | The coat as he rises; the doubled outline is the skirt over both legs |
| `sit_check old` | 410 hole, 85 speck, 10 doubled | 14 November 2026 | The older man's far arm in the first 0.4 s of the rise (the far hand held on the knee while the back leans); not cured |
| `sit_check reference`, seat 30 fps | 2 hole, 5 speck | 14 November 2026 | The far shin's 1 px hole, the near forearm's 2 px at the crossfade on 18 degrees |
| `sit_check reference`, rise 30 fps | 3 hole, 25 speck | 14 November 2026 | The child's rise, the legs' deep fold |
| `sit_check reference`, 240 Hz | 6 hole, 40 speck | 9 November 2026 | The deepest second of sitting down and standing up, mostly under the coat |
| Reading's page turn | 2 hole, 5 speck | 14 November 2026 | The near forearm's fold at the page turn (35.0-35.3 s), a pin-prick at 10x |
| Home's seated picks | 1 hole, 4 to 5 speck | 17 November 2026 | The reading seat's 1 px after the glance up; the sleeves' loose edge pixels |
| The older man's yawn | 14 speck | 17 November 2026 | His far forearm folded past 140 degrees |
| The older man's brow wipe | 12 speck | 15 November 2026 | The same arm |
| The grown-up's yawn | 8 speck | 17 November 2026 | The same, on his arm |
| The recovering stand | 2 speck | 15 November 2026 | Stray pixels of the near shin, arm and forearm in `hands_on_knees_once` |
| The run | 3 speck, 8 doubled a pose | 9 November 2026 | The run's folds |

Allowances elsewhere that the review lists (the rise's kick of 55 px, the book's -25 px over the knees, the older man's yawn
of 14 px) are in `GroundSitTests` and `checkGroundSit` with their dates and reasons beside them.

## The known art issues (F-35 to F-41): the plans

- **F-35, the grown-up's hem dashed when seated.** The coat is squeezed upright (`FigureSkin`, the skirt's squeeze), which
  squeezes the hem's painted outline into dashes. Plan: a hem without an outline from the illustrator, or a limit on the squeeze
  with the part under the ground clipped. Needs art or Roger's choice.
- **F-36, the coat's front gap while walking.** The coat's top follows the pelvis and the torso the chest. Plan: blend the coat's
  top towards the chest's turn near the belt (an output change), or more overlap in the art.
- **F-37, the older man's book at his chin.** The book follows the far hand only. Plan: a rule that keeps the book's top under the
  chin (an output change), with a probe check on his body now that the probe's book scales by the body (F-20).
- **F-38, the older man's stick through the rise.** The rise uses the lowering's path backwards, and the handle swings past his
  neck. Plan: a path of its own for the rise in `SeatedCane`, with a test of the handle's way.
- **F-39, the child's sleeve.** The folded forearm's strips. Plan: cut a folded forearm another way (`StripLayout`), not a wider
  allowance.
- **F-40, the stretch at a session's end from mid-stride.** Plan: let the walk reach a planted foot before the stretch, as the
  stops do; an output change of `focus end, stretch and walk`.
- **F-41, the widget's bakes.** Re-bake on the Mac, and keep the inputs' checksum in the bake for the release check. The widget
  lane's.

## What the Mac round must re-record

- `SceneRenderingPackageTests`: the version pin, 3.26.0 (3.25.0 at F-3's commit).
- `RigPoseSourceTests.mapping` now expects the floor on the steep tier's Recover spirit, and `RigPoseSourceTests.tiredFloor`
  is new: both run on the Mac only.
- No bitwise Mac fingerprint covers the figure: `release-poses` is Linux's (the digests moved by F-3 and F-7 are re-recorded in
  this lane: `child home standing 20 s` by F-3; the three `walk stops ... drained 60 s` by F-7).
- The widget's baked stills (F-41, the widget lane): a drained day's figure now holds its head at -4 degrees, not -8; a bake that
  holds a Recover pose is out of date.

## Checks run (Linux, Swift 6.2.4, 4 cores shared with the other lanes)

- Before (`b528e6a1`): `app-probe/run.sh check` passed everything up to its seam checks (release poses "17 cases as before",
  the picture, the ground sit, the cold-launch costs above) and was stopped by the session's time limit inside the seam checks
  (every seam check it reached passed); `test_motion_tune.js` failed at its first test (F-3, as the review says), and would
  next have failed on `bounce_toes`'s layout (feet.js wrote JSON.stringify's, not the editor's); `intake.py --check` would have
  failed on the six lab fixtures' stale hash of lab/rig.js (`cf0b0bc8`); the FigureRig and SceneEngine tests (`ci-tests.sh`):
  565 tests in 98 suites passed, none failed (none of the "about 16 known Linux failures" either: the glibc values cover them).
- After: the FigureRig and SceneEngine tests (`ci-tests.sh`, at `4d42e2f7`'s sources): 567 tests in 98 suites passed (the two
  new are `seatPlacesAreTheClips` and `noLoopedPicks`), none failed; `intake.py --check`: everything regenerates as committed
  (the clip checker with the grid lint, the art checks with Pillow, the goldens, `test_player.js` 48, `test_characters.js` 9,
  `test_motion_tune.js` 22); `release-poses` (48 cases) as recorded at each commit, changed only where each output commit says;
  the probe builds with no warning in the probed sources; after the floor (F-7), the 16 seam checks of `run.sh check` that draw
  the Recover spirit (every steep-tier seat, rise, pick, page turn, 240 Hz window and run, and the drained yawns) pass with
  `run.sh`'s allowances, the grown-up's tightened ones included.
- Not run here: the whole `app-probe/run.sh check` after the changes (about 40 minutes on this machine; its seam checks on the
  other tiers draw nothing F-7 moved, and the grown-up's windows were measured one by one, above), `tools/linux-check/run.sh`
  and `app-typecheck/run-all.sh` (the SceneRendering tests edited here, `RigPoseSourceTests` and `SceneRenderingPackageTests`,
  compile only on the Mac or in the type-check): run them before the Mac round.
