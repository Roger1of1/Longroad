# Response to the outside review of 19 November 2026

The review (179 items, against `0fd5c496`, written in Chinese by an outside team; Roger forwarded it on the evening of 19
November 2026, Seattle) was worked through the same night in six lanes. Each lane checked every claim in the code before
changing anything. This page lists every item once ("Fixed" includes items fixed with a question left for Roger); the details, evidence and checks are in each lane's notes.

| Outcome | Items |
|---|---|
| Fixed | 122 |
| Deferred | 25 |
| Needs Roger | 10 |
| Partly fixed | 11 |
| Needs Mac or phone | 3 |
| Report only | 3 |
| Owner decision | 3 |
| Not reproduced | 1 |
| Already resolved | 1 |

Roger's decisions that night: F-7 approved, A-7 the Notebook is for everyone, W-3 the widget keeps animating (no StandBy or Low
Power still), D-15 a draft PR (Roger1of1/Longroad#7), D-18 delete the merged branches (Roger runs the command).

| ID | Level | Outcome | Details |
|---|---|---|---|
| A-1 | P1 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-2 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-3 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-4 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-5 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-6 | P2 | Partly fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-7 | P1 | Owner decision: the Notebook is for everyone (no gating change) | `docs/reviews/2026-11-20-fixes-app.md` |
| A-8 | P2 | Deferred | `docs/reviews/2026-11-20-fixes-app.md` |
| A-9 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-10 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-11 | P2 | Needs Roger | `docs/reviews/2026-11-20-fixes-app.md` |
| A-12 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-13 | P2 | Needs Mac or phone | `docs/reviews/2026-11-20-fixes-app.md` |
| A-14 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-15 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-16 | P3 | Fixed (Mac or phone to confirm) | `docs/reviews/2026-11-20-fixes-app.md` |
| A-17 | P3 | Partly fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-18 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-19 | P3 | Needs Roger | `docs/reviews/2026-11-20-fixes-app.md` |
| A-20 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-21 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-22 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-23 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-24 | P3 | Deferred | `docs/reviews/2026-11-20-fixes-app.md` |
| A-25 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-26 | P3 | Needs Roger | `docs/reviews/2026-11-20-fixes-app.md` |
| A-27 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-28 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-29 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-30 | P3 | Needs Roger | `docs/reviews/2026-11-20-fixes-app.md` |
| A-31 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-32 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-33 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-34 | P3 | Partly fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-35 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-36 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-37 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-app.md` |
| A-38 | P3 | Needs Roger | `docs/reviews/2026-11-20-fixes-widget.md` |
| B-1 | P0 | Owner decision: settled (Roger, 5 December 2026: "她已经全部授权了不要折腾了", she has granted everything; `Widget/DrawnFigure/PROVENANCE.md`) | `docs/reviews/2026-11-20-fixes-generation.md` |
| B-2 | P1 | Fixed | `docs/reviews/2026-11-20-fixes-generation.md` |
| B-3 | P1 | Fixed | `docs/reviews/2026-11-20-fixes-generation.md` |
| B-4 | P1 | Fixed | `docs/reviews/2026-11-20-fixes-generation.md` |
| B-5 | P1 | Fixed | `docs/reviews/2026-11-20-fixes-generation.md` |
| B-6 | P1 | Fixed; needs Roger (real amounts from Replicate billing) | `docs/reviews/2026-11-20-fixes-generation.md` |
| B-7 | P1 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| B-8 | P1 | Fixed | `docs/reviews/2026-11-20-fixes-checks.md` |
| B-9 | P1 | Fixed | `docs/reviews/2026-11-20-fixes-checks.md` |
| B-10 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| B-11 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| B-12 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| B-13 | P2 | Report only | `docs/reviews/2026-11-20-fixes-widget.md` |
| B-14 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| B-16 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| B-17 | P2 | Needs Roger | Deferred: moving the source frames out of the repository or to Git LFS needs Roger (with D-14)  |
| B-18 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| B-19 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| B-20 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| B-21 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| B-22 | P2 | Partly fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| B-23 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| B-24 | P1 | Fixed | `docs/reviews/2026-11-20-fixes-checks.md` |
| B-25 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-checks.md` |
| B-26 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-checks.md` |
| B-27 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-generation.md` |
| B-28 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-generation.md` |
| B-29 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-generation.md` |
| B-30 | P2 | Fixed: checksums recorded; Roger chose his T7, the Mac copies them from claude/source-clips-transfer | `docs/reviews/2026-11-20-fixes-generation.md` |
| B-31 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| B-32 | P3 | Partly fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| B-33 | P3 | Partly fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| B-34 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| B-35 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-generation.md` |
| B-36 | P3 | Deferred | `docs/reviews/2026-11-20-fixes-generation.md` |
| B-37 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| B-38 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-generation.md` |
| B-39 | P3 | Report only | `docs/reviews/2026-11-20-fixes-widget.md` |
| B-40 | P3 | Fixed (Mac or phone to confirm) | `docs/reviews/2026-11-20-fixes-checks.md` |
| B-41 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-generation.md` |
| B-42 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-generation.md` |
| D-1 | P1 | Needs Roger | Needs Roger: GitHub Actions gets no runner (jobs end in 3 s with no logs since 14 November); check Settings → Billing → Actions `docs/history/progress-2026-11-06-to-2026-11-20.md`, "The outside review's document items" |
| D-2 | P1 | Fixed | `docs/reviews/2026-11-20-fixes-checks.md` |
| D-3 | P0 | Fixed | The full Mac rounds since have run the UI tests and the slow tests on the merged line, the latest on `2f3645ee` (3 December 2026, green); a merge still needs one on its final head  |
| D-4 | P1 | Fixed | Fixed in 64d97024: CLAUDE.md carries the T7 variables; mac-close-out.sh uses the "Longroad Build" volume by default `docs/history/progress-2026-11-06-to-2026-11-20.md`, "The outside review's document items" |
| D-5 | P1 | Fixed | Fixed in c89f1925, fd9a595c: Xcode 27 upgrade proposed for December 2026; Roger picks the date `docs/history/progress-2026-11-06-to-2026-11-20.md`, "The outside review's document items" |
| D-6 | P2 | Fixed | Fixed in 64d97024: "Read first when resuming" rewritten `docs/history/progress-2026-11-06-to-2026-11-20.md`, "The outside review's document items" |
| D-7 | P2 | Fixed | Fixed in 43c623e4, 5cf438df: progress.md cut to current state and the last two weeks; history moved verbatim `docs/history/progress-2026-11-06-to-2026-11-20.md`, "The outside review's document items" |
| D-8 | P2 | Fixed | Fixed in 45479cf4: docs/README.md and README.md index every plan, report and handoff `docs/history/progress-2026-11-06-to-2026-11-20.md`, "The outside review's document items" |
| D-9 | P2 | Fixed | Fixed in 3d1b9ea3: CHANGELOG entries for 3x tiles, the light picture, sequences and relay lanes `docs/history/progress-2026-11-06-to-2026-11-20.md`, "The outside review's document items" |
| D-10 | P2 | Fixed | Fixed in de5ff4b5: docs/handoffs/widget-animation.md rewritten for the current mechanism `docs/history/progress-2026-11-06-to-2026-11-20.md`, "The outside review's document items" |
| D-11 | P2 | Needs Roger | Fixed in 9b10a21d: builds.md tidied; tags proposed, none created (needs Roger) `docs/history/progress-2026-11-06-to-2026-11-20.md`, "The outside review's document items" |
| D-12 | P2 | Needs Roger | Needs Roger: an App Store Connect API key on the Mac, or Xcode Cloud uploads  |
| D-13 | P2 | Partly fixed | The build cache and the logs moved to a disk image on Roger's T7 (18 November 2026; `tools/mac-build-volume.sh`); the Mac's own disk still has about 11 GB free, and the cache shares the T7 with his files (`docs/progress.md`, "Owner to-dos", item 6) |
| D-14 | P2 | Partly fixed | Confirmed (1.81 GiB pack; 2.82 GiB of history on 6 December 2026, 2.24 GiB of it the round's screenshots). Partly fixed on 6 December 2026: the round pins the simulators' status bar and keeps the committed bytes of every screenshot that did not change (`tools/screenshot-diff`), about 60 new pictures a round instead of 264; no history rewrite. The rest (the mocks' GIFs, the fixtures) is in the next steps `docs/progress.md`, "The repository kept for the long run" |
| D-15 | P2 | Fixed | Fixed: draft PR Roger1of1/Longroad#7 opened for the review (Roger approved)  |
| D-16 | P2 | Fixed | Fixed in 4f4510d6: tester guide updated in both languages `docs/history/progress-2026-11-06-to-2026-11-20.md`, "The outside review's document items" |
| D-17 | P3 | Fixed | Fixed in 64d97024, 14b38482: the time convention is in CLAUDE.md `docs/history/progress-2026-11-06-to-2026-11-20.md`, "The outside review's document items" |
| D-18 | P3 | Fixed | Fixed in 9c3ce2e8 (7 unmerged branches listed); the 53 merged ones deleted after 20 November, and the 24 merged since by Roger on 6 December 2026 (evening, Seattle): 15 branches left, `main`, the work branch and 13 not merged (`docs/progress.md`, "Owner to-dos", item 15) |
| F-1 | P1 | Deferred | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-2 | P1 | Fixed | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-3 | P1 | Fixed | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-4 | P1 | Fixed | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-5 | P1 | Fixed | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-6 | P1 | Fixed | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-7 | P1 | Fixed (Roger approved) | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-8 | P2 | Not reproduced | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-9 | P2 | Deferred | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-10 | P2 | Deferred | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-11 | P2 | Deferred | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-12 | P2 | Deferred | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-13 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-14 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-15 | P3 | Deferred | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-16 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-17 | P2 | Deferred | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-18 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-19 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-20 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-21 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-22 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-23 | P2 | Needs Roger | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-24 | P2 | Deferred | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-25 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-26 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-27 | P3 | Deferred | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-28 | P2 | Deferred | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-29 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-30 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-31 | P3 | Deferred | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-32 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-33 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-34 | P3 | Deferred (SceneEngine, outside the figure lane) | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-35 | P3 | Deferred | Deferred: known art issue, with a plan in the figure notes `docs/reviews/2026-11-20-fixes-figure.md` |
| F-36 | P3 | Deferred | Deferred: known art issue, with a plan in the figure notes `docs/reviews/2026-11-20-fixes-figure.md` |
| F-37 | P3 | Deferred | Deferred: known art issue, with a plan in the figure notes `docs/reviews/2026-11-20-fixes-figure.md` |
| F-38 | P3 | Deferred | Deferred: known art issue, with a plan in the figure notes `docs/reviews/2026-11-20-fixes-figure.md` |
| F-39 | P3 | Deferred | Deferred: known art issue, with a plan in the figure notes `docs/reviews/2026-11-20-fixes-figure.md` |
| F-40 | P3 | Deferred | Deferred: known art issue, with a plan in the figure notes `docs/reviews/2026-11-20-fixes-figure.md` |
| F-41 | P3 | Deferred | Deferred to the widget bake: the widget banks are re-baked on the Mac; see the figure notes `docs/reviews/2026-11-20-fixes-figure.md` |
| F-42 | P3 | Fixed with W-9 (the unused moving path removed) | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-43 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-44 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-45 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-46 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-figure.md` |
| F-47 | P3 | Report only | `docs/reviews/2026-11-20-fixes-figure.md` |
| S-1 | P1 | Already resolved (demo merged after the reviewed commit) | Not reproduced at the current head: the demo landed in 9b70043e, after the reviewed 0fd5c496 `docs/history/progress-2026-11-06-to-2026-11-20.md`, "The outside review's document items" |
| S-2 | P1 | Fixed | Fixed in 6ab2916f: now plan decision 7 (compile-time recommended) `docs/history/progress-2026-11-06-to-2026-11-20.md`, "The outside review's document items" |
| S-3 | P1 | Fixed | Fixed in 6ab2916f: now plan decision 8 (build variants) `docs/history/progress-2026-11-06-to-2026-11-20.md`, "The outside review's document items" |
| S-4 | P1 | Fixed | Fixed in 6ab2916f: now plan decision 9 (the two promises the subscription retires) `docs/history/progress-2026-11-06-to-2026-11-20.md`, "The outside review's document items" |
| S-5 | P2 | Fixed | Fixed in 6ab2916f, hedged: certiorari granted 30 June 2026 in No. 25-1311 (search summaries only) `docs/history/progress-2026-11-06-to-2026-11-20.md`, "The outside review's document items" |
| S-6 | P2 | Fixed | Fixed in 6ab2916f: tax, dispute fees, counsel, email recovery added `docs/history/progress-2026-11-06-to-2026-11-20.md`, "The outside review's document items" |
| W-1 | P1 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-2 | P0 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-3 | P1 | Owner decision: keep animating everywhere | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-4 | P1 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-5 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-6 | P2 | Needs Mac or phone | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-7 | P1 | Partly fixed: A unchanged; lane cap 100, lane count shown, kill switch | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-8 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-9 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-10 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-11 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-12 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-13 | P2 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-14 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-15 | P3 | Partly fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-16 | P3 | Needs Mac or phone | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-17 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-18 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-19 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-20 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-21 | P3 | Deferred | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-22 | P3 | Partly fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-23 | P3 | Deferred | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-24 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-25 | P3 | Deferred | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-26 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-27 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-28 | P3 | Fixed | `docs/reviews/2026-11-20-fixes-widget.md` |
| W-29 | P1 | Fixed; needs Roger (show the MIT notice in the app before shipping beyond TestFlight?) | `docs/reviews/2026-11-20-fixes-widget.md` |

## The full Mac round on the merged fixes (night of 19 to 20 November 2026, Seattle)

At `ff36aab3`: 110 UI tests with 0 failures; Debug, Release, Internal and Beta built with 0 warnings; the release harness clean,
the new Release needles absent. Three suite failures were fixed in `4ba343cb` and pass on the Mac. The widget checks pass after
`2f0197ff` (CHECK PASSED; timed check 83 of 83, IN ORDER). Point by point:
`docs/ui-screenshots/review-checks-ff36aab3/review-checks.md`. Two follow-ups:
- `notebookWeek` shows only the Recovery row. That is not a regression: the screenshot is identical at `89973be8^`, before
  tonight's fixes. The tour's sample data has no steps rows for the week, so the Steps row (A-20's rename) is not drawn there.
  Follow-up: give the tour's sample week some steps, so the row shows.
- `home-scene-largestText` in English: the notes' list falls below the screen and the veil reads weaker over the sun and figure
  than in Chinese. This is an A-1 / A-5 follow-up: put the list in view, or strengthen the veil at accessibility sizes.

The Beta build 1.0.0 (2056.2) was archived from `266dacd4` (the same app code as the validated `ff36aab3`) and left open in
the Organizer for Roger to upload. The paid generation sources are on his T7 ("Longroad 生成素材 (generation sources)/2026-11",
159 files, every SHA-256 OK); the transfer branch `claude/source-clips-transfer` can be deleted.
