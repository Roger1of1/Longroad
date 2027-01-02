# Progress and handoff

> **Read this first when taking over.** This page holds the current state: what is where, the latest builds and checks, what
> Roger has to do or decide, his recent decisions, and the next steps. Update the part a step changes in the same commit as the
> step (CLAUDE.md, "Handoff discipline"). Below the current state come the entries of the last two weeks, newest first, and
> three standing sections (owner rulings, blockers, intentional deviations). Older entries are in the history folder, moved
> verbatim: those from 4 to 7 December 2026 in
> [history/progress-2026-12-04-to-2026-12-07.md](history/progress-2026-12-04-to-2026-12-07.md) (moved on 28 December 2026), those
> from 21 November to 3 December 2026 in
> [history/progress-2026-11-21-to-2026-12-03.md](history/progress-2026-11-21-to-2026-12-03.md) (moved on 18 December 2026),
> those from 6 to 20 November 2026 in
> [history/progress-2026-11-06-to-2026-11-20.md](history/progress-2026-11-06-to-2026-11-20.md) (moved on 5 December 2026), those
> before, and the old sections 1, 2, 5 and 6, in [history/progress-before-2026-11-06.md](history/progress-before-2026-11-06.md)
> (moved on 19 November 2026); still older versions are in git history (`git show 14299a3:docs/progress.md`, before 9 October
> 2026). Phase summaries: [CHANGELOG.md](../CHANGELOG.md). Dates are Seattle dates; a time in UTC says so (CLAUDE.md, "Dates and
> times").
>
> When the current state changes, rewrite the lines below instead of adding a "Before that" chain: the story belongs in the
> dated entries.

## Current state (2 January 2027, 03:04, Seattle)

- **The branch in front: `claude/clear-first-minute`.** Cut from the work branch at `e3243a37`, which has not moved since; it holds all of the
  work branch and everything built since 24 December, because people open the app and do not understand it (D-UI-25 to D-UI-33). The way in:
  [handoffs/clear-first-minute.md](handoffs/clear-first-minute.md).
  - **Home is only the picture:** the person walks along a coast that moves with his steps; a touch on the road, the sky or the person opens a
    page in plain words, with every number behind "See the numbers". The first launch is a sample day.
  - **The Home Screen widget is a picture without a word in which somebody lives.** A touch on him brings three pencil strokes at once; two to five
    seconds later he answers, not the same way twice running. Since 2 January 2027 he plays one long film for each age, over a road that goes with his steps
    ([handoffs/widget-film.md](handoffs/widget-film.md), [handoffs/widget-film-fonts.md](handoffs/widget-film-fonts.md),
    [handoffs/widget-film-engine.md](handoffs/widget-film-engine.md); the widget and its touch: [handoffs/living-widget.md](handoffs/living-widget.md)).
  - One name per reading, one straight hill, body age as one number with a new formula, a focus timer that names its minutes.
  - **The official version is the test version plus the purchase** (Roger's rule of 28 December, D-UI-34): in this branch since before dawn on 29
    December, so the App Store build has all of the above. Checked on Linux; the first full round after the Beta is the first time a Mac builds it.
  - **Roger's yes:** on 25 December to the formula, the timer, the coast, the pages and a public TestFlight link for at most 200 people
    ([release/public-test.md](release/public-test.md)); on 28 December, about 18:50, to all the new actions ("你先全都放进去吧").
  - **No Beta from `5d9c5b53` or before:** those show a Home and a widget he has taken back.
- **What comes first: the widget moves on Roger's phone since 1 January, and now it has to move well.** Roger, about 14:50, with Beta 1.0.0 (2932.2): "现在组件能动了"
  (the widget can move now). What is wrong, in Roger's order: it stalls twice while it walks, and a switch stalls and then cuts; the road stands still, so he marches on the
  spot; too little happens; the older man's turned head and smile are uncanny; the older man is suddenly a child. The touch and its answer are good, and so is the new app on the
  whole. **The answer is one continuous film for each age, over a road that goes with the steps:**
  [plans/2027-01-01-widget-film.md](plans/2027-01-01-widget-film.md) (D-UI-35), and what the person does comes in small scenes with their cause in them: [plans/2027-01-01-acts-by-reason.md](plans/2027-01-01-acts-by-reason.md) (D-UI-36).
  **Roger saw it as film and said yes on 2 January at 00:48 ("可以放进小组件").** It is in this branch since then, 33 fonts of 32.8 MB in place of 244, and since 03:04 with the day's moments: getting up when the owner does, the answer to what the owner says in the app, the breath
  after a hard workout, the drop of energy. Green in every check Linux can run; **no Mac and no phone has run it yet.** A new package is asked for with it (`Mac: new package`, its tests after the archive).
- **What comes after it: the movement itself.** Roger two minutes after that yes: "就是动作搞这么僵硬诡异有点不像你的风格，我以为会完全丝滑仿真像真的动漫一样" (stiff and uncanny; they had thought of silky and lifelike, like real anime). The widget shows ten pictures a second, and some acts were put together
  from parts. The next film is at thirty a second and has only what is drawn whole: [plans/2027-01-02-smooth-motion.md](plans/2027-01-02-smooth-motion.md); lanes `claude/widget-film-takes` and `claude/widget-film`. Roger sees it as a video first. **Open with Roger since 01:25:** eighteen takes drawn anew, at most $12.
  Nothing is generated before a yes to that sum (Roger, 1 January: "先不花钱，你把想法写出来，再找我批准").
- **The full round.**
  With Return in the terminal the Mac begins the full round (package tests with the slow ones, the four builds, the UI tests) on what is on the branch then; it has not
  reported one so far. No merge, into the work branch or into `main`, before that is green and Roger says yes.
- **The work branch** `claude/sleepy-meitner-fcf9up` (`e3243a37`) carries all the work from November to 19 December, about 550 commits ahead of
  `main`: product v3, the UI plan, the Notebook's fit, the drawn figure on the scene Home and the widget, the slopes, Three Ages v4
  ([handoffs/v4-integration.md](handoffs/v4-integration.md)), the pricing papers. The way in for a reviewer:
  [handoffs/2026-11-20-review-guide.md](handoffs/2026-11-20-review-guide.md) (written on 19 November).
- **`main`** is at `515231d2` (Roger1of1/Longroad#6, merged at 23:10 on 13 November 2026). Nothing since is in `main`. Draft pull request
  Roger1of1/Longroad#7 (`main` ← the work branch) is open for the outside team's line comments (D-15).
- **The widgets a build offers.** Every build: one Hillside Walker on the Home Screen, the person who lives there (small and medium), and the
  painted scene in the three Lock Screen sizes. Internal has a touch test besides, which the simulator check films (`LONGROAD_MOTION_TEST`,
  project.yml).
- **Branches not merged.** `claude/pricing-storekit` (at launch, when Roger says so). `claude/living-actions` (the raw clips and films of the
  new actions, 49 MB; it has to stay for them). `claude/coast-ground`'s moving ground behind the widget's person is a proof, in no build.
  `claude/ground-contact` (3 December; another way to do what the branches here do already), `claude/source-clips-transfer` (the paid sources,
  for the T7), `claude/v4-motion`, `claude/old-redesign`, `claude/relaxed-curie-o7ykir` and `codex/recommended-coastal-walk` (studies), the
  drawn frames' earlier lanes (`claude/drawn-frames-*`, `claude/v3-frames-*`, `claude/v3-figure-frames*`) and two `-wip` safety copies of 10
  November. The lanes `claude/clear-*`, `claude/coast-*`, `claude/quiet-home`, `claude/soft-sky`, `claude/living-widget`,
  `claude/living-actions-in`, `claude/instant-answer`, `claude/widget-mends`, `claude/widget-film`, `claude/widget-film-acts`, `claude/widget-film-fonts`, `claude/launch-papers-26`, `claude/release-is-beta` and
  `claude/v4-integration` are wholly
  in the branch in front.
- **Versions** on the branch in front: ModelEngine 2.19.0, AgeEngine 3.8.0, SceneEngine 3.16.0, SceneRendering 3.50.0, Insights 1.4.0,
  FocusSession 3.3.0, Experiment 1.3.0 (`rhythm-2x2-v2`), ActionEngine 1.2.0. What each step changed: [CHANGELOG.md](../CHANGELOG.md). The work
  branch is at AgeEngine 3.7.0, SceneEngine 3.14.0, SceneRendering 3.38.0, FocusSession 3.2.0 and Experiment 1.2.0.
- **Checks:**
  - **The Mac on this branch.** 30 December: the widget's simulator check passed on `9b0fce02` (10:36, report `da205a83`), and the Beta's archive on
    `23f07fa1a` with a clean release harness (10:40, report `8f9f6ba8`). 29 December: the full round on `8cfc43b2`, which Roger stopped at 23:48 for the new
    package, had passed 6,105 package tests, the slow ones among them, and 123 UI tests; 14 were red (the newest entry). The four builds, without a
    warning, and the harness were green on `c02c6fc1d` (02:24, result `1499c667f`), before the widget's mend. **Still to come:** all of it at once on the head,
    the App Store build of D-UI-34 in it.
  - **The last full green round** was the work branch's, at `9d93520a` (results `c49c4b0d`, 17 December, 09:42 to 12:22): 5,552 package tests
    with the slow suite, 0 warnings in the four builds, the release harness clean, 119 UI tests. Two shorter rounds on 18 December
    (`c806f1c8`, `cb9597f3`) and the widget's simulator check (54.9 MB of its 58 MB) covered the gallery changes after it.
  - **On Linux, before every push:** `tools/check.sh` (about 4 minutes). Before a Mac round `tools/check.sh --full` (about 40): the pure packages'
    tests (4,031 on this branch), every target type-checked against stubs with the search for the harness's needles, and since 28 December the
    tests of the seven packages only the Mac could run until then (2,841, of which 20 need the Mac;
    [tools/linux-check/app-tests/](../tools/linux-check/app-tests/README.md)).
  - **On GitHub** every push to the work branch and `main` runs "Repository check"; figure and tool changes run "Figure (Linux)" and "Tools and
    logic (Linux)". They do not run on `claude/clear-first-minute`: there the checks are the sessions' own.
- **TestFlight:** the latest upload is Beta 1.0.0 (2932.2) from `23f07fa1a` (by 1 January 2027), the second of this branch, after 2905.2. Every upload:
  [release/builds.md](release/builds.md).
- **Toolchain:** the Mac builds with Xcode 26.3 (iOS 26.2 SDK), so every upload warns; from April 2027 App Store Connect takes only iOS 27 SDK
  builds (to-do 7). The rounds' build cache is on the T7 (CLAUDE.md's command; working-with-roger.md).
- **The outside review** of 19 November 2026: 179 items against `0fd5c496`, none that crashes the beta or lets health data leave the phone. Six
  lanes fixed them that night; one note per lane in `docs/reviews/2026-11-20-fixes-*.md`. Roger's answers are below; what only he can do is
  under "Owner to-dos".

## Owner decisions: the outside review (the evening of 19 November 2026, Seattle; 20 November UTC)

- **Evening of 19 November 2026, Seattle (Roger):** the paid generation sources (156 files, 90 MB,
  `tools/widget-bake/generation/sources.sha256`) are kept on his T7, in "Longroad 生成素材 (generation sources)/2026-11"; the Mac
  copies them from the transfer branch `claude/source-clips-transfer` and checks every SHA-256 ("视频放t7"). The Dreamina outputs
  may be used directly: Roger says he has permission ("dreamina直接用有许可"); keep the written permission with the other
  rights records outside the repository and note its date in `Widget/DrawnFigure/PROVENANCE.md`.

Roger's answers to the review's questions, given to the coordinating session:
- **F-7, approved:** the exhausted walk gets the floor the action-pruning research proposed (decision 2 there: the head no lower
  than −4°, the foot's lift at least 0.55; "tired, not sad"), which Release did not yet apply. Built by the figure lane, with
  its version and fingerprints.
- **A-7, the Notebook is for everyone:** the Notebook's entry on the classic Home's header and the metric pages ship in every
  build, the public one included, as the product v3 plan says. No gating change; the documents that said "Beta-only" were wrong
  and are corrected. Only the scene Home stays in Internal and Beta.
- **W-3, keep animating:** the drawn widget keeps playing in StandBy and in Low Power Mode, with no fallback to the still there
  ("w3不要停，别管低电量").
- **D-15, approved:** a draft pull request `main` ← `claude/sleepy-meitner-fcf9up`, opened by the coordinating session, so the
  outside team can comment line by line. A draft is not a merge: merging still needs his approval after the full Mac round.
- **D-18, approved:** the 53 branches fully merged into the work branch are deleted by the coordinating session. The seven not
  merged stay (the review guide lists them); deleting one of them needs his say.

## Pricing baseline (Roger, 20 November 2026)

**Pricing baseline (Roger, 20 November 2026, owner decision: "以后就拿这个作为基准不改了"):** a three-tier paywall, StoreKit 2 at launch.

| Tier | Price | Trial | Role |
|---|---|---|---|
| Yearly (selected by default) | $39.99 a year | 14 days free, then renews automatically | The main plan: the easiest sale, a year paid up front |
| Monthly | $7.99 a month | none | The anchor: the yearly costs about five months |
| Lifetime | $99.99; $59.99 early-bird for the first three months after launch | none | For people who do not want a subscription |

How it differs from what came before:
- It replaces the one-time unlock ($12.99 after a 14-day trial, 26 October).
- Roger kept 14 days where the research recommended 7.
- It is recorded in CLAUDE.md.

He also asked for StoreKit 2 and an attribution SDK. The SDK is not chosen yet and needs his approval by name.

**Where the code goes:** the builds are still test builds, so Roger wants the pricing written into the plan and coded, but not
merged ("code写了但是不并"):
- the code is built on its own branch, `claude/pricing-storekit`, from this one;
- it is merged only when everything else is ready to launch;
- until then, TestFlight builds keep the current purchase-free Beta;
- the plan is `docs/plans/2026-11-20-subscription-analytics-plan.md`, and the branch's own notes are
  `docs/plans/2026-11-20-pricing-storekit-implementation.md`.

Still open:
- the attribution SDK (Apple Ads' own attribution first, then possibly one by name in a no-IDFA mode);
- the web checkout and RevenueCat, deferred until the ads;
- the LLC and when to move the Apple account.

**Subscription and analytics plan (20 November 2026, proposal):** Roger asked how to add PostHog and RevenueCat to pay Apple less,
with a demo of a user paying. `docs/plans/2026-11-20-subscription-analytics-plan.md` covers:
- the yearly subscription;
- Apple in-app purchase, plus web checkout (RevenueCat Web Billing on Stripe) from a US-only button and from ads;
- opt-in PostHog analytics with a fixed event list.

Its six decisions are Roger's. No SDK added; the demo is `docs/specs/ui-mocks/paywall-v2/`.
The research behind those decisions, the same day, Roger: "6个问题你做一下市场调研与专业分析给我一个方案，讨论":
`docs/research/2026-11-20-subscription-pricing-decisions.md`. It recommends:
- $39.99 a year with a 7-day trial, plus $7.99 a month behind "View all plans";
- the whole app paid after the trial, the paywall after the first painted reading;
- the web at the same price, US only, with the in-app button built but off until ads start;
- a Washington LLC before the first web sale;
- a hybrid source of truth (StoreKit for Apple purchases, RevenueCat for web ones).

It sets out eight decisions for Roger, still open. Its sources are mostly vendor benchmarks read from search excerpts.

*Added on 19 November 2026 (Seattle), after the outside review (S-1 to S-6):* the plan was revised the same night: it now sets out
nine decisions, the first settled by this baseline, among them how the web button is turned off (a compile-time flag or a
documented remote switch), the build variants for testing, and the two promises the subscription retires ("no automatic
charge", "no analytics services"). The demo has been in the repository since `9b70043e`, just after the plan's first commit.
The branch `claude/pricing-storekit` and its notes did not exist on GitHub yet that night.

## Owner to-dos

Only Roger can do these. Each has a recommendation; anything he leaves unanswered follows it. The numbers stay as they were given, because other
pages cite them; a settled one says so in a line.

1. **The Actions minutes (D-1).** The default (b) is in use since 6 December and free: the figure's app probe only on a push to `main` and by hand, the
   tools job only on the work branch and `main`, about 1,200 to 1,400 of the 2,000 minutes a month. Roger may choose (a), every check on every push for under about 20
   dollars a month, or (c), a runner on the Mac mini. The numbers:
   [history/progress-2026-12-04-to-2026-12-07.md](history/progress-2026-12-04-to-2026-12-07.md), "CI green again, and the Actions minutes". If runs start
   failing in seconds before the month is out, its minutes are spent.
2. **An App Store Connect API key on the Mac (D-12).** Every upload is clicked through the Organizer by hand. With a key
   (`~/.appstoreconnect/private_keys/AuthKey_<KEY ID>.p8`, its IDs in `~/.config/longroad/asc.env`, never in the repository)
   `tools/testflight-upload.sh` uploads by itself; or Xcode Cloud archives and uploads.
3. **Settled: the illustrator's consent (B-1).** Roger, about 00:20 on 5 December 2026: "她已经全部授权了不要折腾了" (she has granted everything; stop
   pursuing it). Nobody raises it with him again: not a written document, not its scope, not her look at the generated frames before they ship.
   `Widget/DrawnFigure/PROVENANCE.md` records it.
4. **The paid source clips (B-30).** Decided on 19 November (the owner decisions above): on his T7, in "Longroad 生成素材 (generation sources)/2026-11",
   copied from the transfer branch `claude/source-clips-transfer` with every SHA-256 checked. No entry records the copy yet; it needs a Mac session with
   the T7 connected. Recommendation: with a quiet hour of the Mac, after the Beta.
5. **The attribution SDK by name** (the pricing baseline's open item): Apple Ads' own attribution first; any SDK needs his approval by name (CLAUDE.md).
6. **The build machine (D-13).** The Mac mini is the only machine that builds, has little room free, and its cache shares the T7 with his own files. Free
   space on the Mac or give the cache a drive of its own; later a self-hosted runner or Xcode Cloud can share the load.
7. **The Xcode 27 date (D-5).** Upgrade macOS (Tahoe 26.6 or later) and Xcode after freeing disk space
   ([release/xcode27-upgrade-and-energy.md](release/xcode27-upgrade-and-energy.md)). It was proposed for December. Recommendation: after the videos of
   January, not before: the freeze of 8 January should be on the tools the app was tested with.
8. **The Beta of this branch on his phone, then his report** (28 December: "我自己去体验一下，然后再给你一份就是完整的体验报告"). One pass:
   [field-validation.md](field-validation.md), item 84, the widget first (twenty touches). It takes the place of the looks asked for before: Three Ages v4,
   the seated figure's shadow, the swipe of 4 December, the UI text pass (item 13) and the Notebook's fit (item 14: his phone is an iPhone 17 Pro
   under Display Zoom; the "Last 7 days" tab and the "You today" page at his own text size).
9. **The subscription plan's open decisions**
   ([plans/2026-11-20-subscription-analytics-plan.md](plans/2026-11-20-subscription-analytics-plan.md), section 6: what is paid, the web price, the region,
   the business, the source of truth, how the web button is turned off, the build variants for testing, the two promises to retire). None blocks before the
   pricing code is written; decision 9 is needed at launch.
10. **Tags for the uploads (D-11, optional):** `testflight/<build>` tags as proposed in [release/builds.md](release/builds.md); pushing them needs his go.
11. **Still open from before 6 November** (unchanged; the details are in the history file's section 5, item 4, "Waiting for Roger"): LP6 (decisions
    LP6-Q1–Q12) and the remaining LP4 items in the [research handoff](plans/2026-10-14-state-energy-research-handoff.md); the two draft preregistrations
    awaiting approval ([behaviour week](plans/2026-10-30-behavior-week-sunday-night-preregistration.md),
    [SWC early phase](plans/2026-10-30-swc-early-phase-cold-start-preregistration.md)); after the Apple acute-gap Mac run, the decision by its section 9;
    TS-6's follow-ups; the release-scope plan's section 7, items 5–11; whether Settings hints at an "unusual" cross-source offset; the shape of the age
    `dataNotes` source label; the focus-end stretch's version and its closed eyes; WHOOP one-tap sign-in (waiting on WHOOP).
12. **The UI plan's open questions** ([handoffs/2026-11-24-ui-plan.md](handoffs/2026-11-24-ui-plan.md), "Open, for Roger" and "What only a phone can show"):
    - **The first day on a phone:** install the Beta fresh on a phone whose Apple Watch holds months of nights, and watch from Health access to the first
      picture. Recommendation: before the public test link goes out.
    - ~~Deleting the classic Home.~~ Settled on 28 December (D-UI-34): no build people get has it. What is left of it is DEBUG's, for the UI suite.
    - ~~"Hillside" or "picture" in the English first-run strings.~~ Overtaken: the first launch is the sample day since 25 December.
13. **With item 8:** the UI text pass on screen.
14. **With item 8:** the Notebook's fit on his phone.
15. **Done:** the 24 merged branches deleted (D-18, 6 December). The lanes of 24 to 28 December that are wholly in this branch can go the same way after
    the merge, with his yes ("Branches not merged" above names those that have to stay).
16. **New idle moves for the older man and the grown-up: done for the widget** (28 December, "你先全都放进去吧"; 11.60 US dollars). On the scene Home the two
    still rest and only blink there; whether the widget's new actions go there too is his to say after the phone. Nothing is generated before his go.
17. **Three Ages v4: five choices to confirm** ([handoffs/v4-integration.md](handoffs/v4-integration.md), "Choices made without Roger"): the joins dissolve
    on a slope instead of cutting; the last posture is kept in memory only; the grown-up's run has no transition; only the played frames of the
    transitions are in the repository; the tired and recovering rests blink too. Recommendation: keep the five as built. (The sixth, no scrolling road on
    Home, was settled the other way on 25 December, D-UI-27.) **The two terms pages of the image service are read** (28 December, about 19:25): the
    [model page](https://replicate.com/google/nano-banana), "Outputs from this model can be sold or used in paid products", and
    [Google's API terms](https://ai.google.dev/gemini-api/terms) (effective 23 March 2026), "Google won't claim ownership over that content". Nothing in
    them speaks against the pictures in the app, the public test link or a paid build; word for word in the rights section of
    `Widget/DrawnFigure/PROVENANCE.md`.
18. **Settled: the widget's line of diagnosis.** The widget has no word in any state (D-UI-31, 26 December); only the Internal build still writes why a
    figure stands still.
19. **To know: the Mac's steps report by themselves.** The widget's check, the archive and `tools/mac-beta.sh` leave their outcome on the branch as an
    empty commit; nothing has to be pasted, and the status line offered on 19 December ("晚点再跑") is no longer needed. The repository is public, and a
    report is a commit message on it, as a round's result has always been: it holds no team or key ID, no signing identity, no e-mail address, no
    home-folder or file name of his own. Recommendation, and the default: keep the reports on. `LONGROAD_NO_REPORT=1` before a command turns them off
    for it.
20. **Before the first App Store submission** (new on 28 December, because the App Store build carries the drawings and the coast now): the legal review
    that the rights section of `Widget/DrawnFigure/PROVENANCE.md` asks for (the image services' terms), and a line on which tool made the bay and under
    what terms (`tools/coast/source/PROVENANCE.md`). The rest of what the store page needs again:
    [release/app-store-submission.md](release/app-store-submission.md), section 10.

## Next steps (28 December 2026)

1. **The package with the widget's film** ([plans/2027-01-01-widget-film.md](plans/2027-01-01-widget-film.md)): its check on the Mac, the archive, the upload, and then Roger's phone. The public test's build comes from that commit or a later one.
   **Beside it the smooth film** ([plans/2027-01-02-smooth-motion.md](plans/2027-01-02-smooth-motion.md)): a video for Roger, then fonts and engine, then a phone.
2. **The full round on the same branch** (slow tests, UI tests, screenshots), which `tools/mac-beta.sh` starts after his Return. After it, once each
   ([handoffs/clear-first-minute.md](handoffs/clear-first-minute.md), "What the Mac round has to show"); the same line runs the first two by itself:
   - `DV_SLOW_TESTS=1 DV_EXPERIMENT_MC_FULL=1 swift test --filter AttritionNullSimulationTests` (about 20 minutes): the comparison stops if its
     false-verdict rate with the gate is above 7.1%;
   - the replay lab on sleep regularity, `swift run -c release EngineReplayCLI --preset full --sri-only` and `--preset holdout --sri-only`: as recorded,
     apart from the version line;
   - `lr-inspect` on a copy of his phone's store: the table "新旧公式对照", for Roger to look at.
3. **Roger's pass on the phone and his report** (Owner to-dos, item 8). If the look at a touch does not work on a phone, `DrawnFigureLife.Choice.looks`
   takes it back.
4. **The public test link** ([release/public-test.md](release/public-test.md)): the first build to Beta App Review by Sunday, 3 January, the 6th at the
   latest. Nothing in the papers waits any more.
5. **The dates after that:** ten seconds with strangers on 5 or 6 January; a full Mac round on the last tree on 7 January; the freeze on 8 January, and the
   frozen build to review the same day; the videos from 12 to 14 January ([release/launch-shot-list.md](release/launch-shot-list.md)); the first about 15
   January.
6. **The merge** of `claude/clear-first-minute` into the work branch, and of that into `main`: after a green full round on its final head and Roger's yes.
7. **Before launch:** the Xcode 27 upgrade and the widget re-checked on it; the StoreKit 2 pricing code on `claude/pricing-storekit`, merged only when
   Roger says the app is ready, with the locked page drawn anew; the two retired promises reworded (plan decision 9); the App Store material
   ([release/app-store-submission.md](release/app-store-submission.md), section 8, and section 10 for what must be redone since the App Store build
   shows what the Beta shows). (Two older steps are settled by D-UI-34: the drawn widget belongs in Release, and its own kind draws the Home Screen sizes.)
8. **Device checks** still owed from earlier work: [field-validation.md](field-validation.md) items 76–79 and those the wave notes list (the walk's 30 fps
   and battery, the stretch, a time-zone change, a second Watch, the update latency), the lr-inspect 6f check of LP4 Step C on Roger's store.
9. **Repository weight (review D-14, partly done on 6 December).** The round's screenshots, 2.24 of the 2.82 GiB of history, no longer churn: the status bar
   is pinned and an unchanged picture keeps its committed bytes (`tools/screenshot-diff`). Still open, each with Roger's yes: a pin for what still moves in
   the tour's pictures (the weather's animation above all: 46 of the 64 pictures that changed on 17 December), and MP4 instead of GIF for new mocks. No
   history rewrite.
10. **Update safety, the rest (proposed 6 December).** The stored names are pinned (`StoredNameGuardTests`); the events' own payloads are not. A "lived-in"
    store: the current version fills a store with every kind of row and App Group value, the store is kept in `Tests/` beside the Xcode 26.3 and 27.1
    fixtures, and every later version must read every row back without loss. A Mac job of about an hour, with Roger's yes. Better before the public test
    link than after it: from then on strangers' phones hold data.
11. **The harness's `UITestComposition` needle (found 18 December)** is a source file's name and no type's, so the harness can find it only in a build that
    carries debug information, which an archive does not. The code is guarded by the needles beside it. To settle once the Beta is out: say so in the
    harness's own list, or give it a word the composition's code holds.
12. **The Mac steps' reports** (`tools/mac-report.sh`): read the first ones against what was assumed: the names of an archive's `Info.plist` keys, the
    layout PlistBuddy prints, whether an upload from the Organizer leaves a distribution record. If it does, the upload can be seen by itself, and Roger's
    Return is no longer needed as evidence.

## For an outside review (20 November 2026)

**For an outside review (20 November 2026, Roger: "所有进度全推git，我会派另一个团队去审查"):** everything is on this branch.
The way in is `docs/handoffs/2026-11-20-review-guide.md`. Committed with it:
- the scripts that generated the drawn widget frames on Replicate, for provenance (`tools/widget-bake/generation/`, no token);
- the two research reports that had stayed outside the repository (`docs/research/2026-11-01-backend-prediction-improvements.md`,
  `docs/research/2026-11-17-idle-animation-glanceable-pet.md`).

## The last two weeks: entries, newest first

## The movement has to be silky, and the day's moments join (2 January 2027, 00:50 to 03:04, Seattle; branch `claude/widget-alive`)

- **Why it is stiff,** told to Roger at 01:25 with a film of 18 s, the widget now beside whole takes at thirty pictures a second (four scenes): ten pictures a second, and acts put together from a head and an arm on a body that was there already. Free, and begun: whole takes of December and the drawn loops at thirty a second. Not there as
  whole takes: eighteen stretches (hands on the knees, the hand at the waist, the waves standing and seated, sleeping and waking, the breath of air, the cane); drawn anew they cost $7.20, at most $12 with second takes. Roger has not answered yet; the words and the order of the eighteen lie ready, and nothing is generated: [specs/ui-mocks/whole-acts-2027-01-02](specs/ui-mocks/whole-acts-2027-01-02/README.md).
- **The plan** is [plans/2027-01-02-smooth-motion.md](plans/2027-01-02-smooth-motion.md). Two lanes: `claude/widget-film-takes` cuts the takes, `claude/widget-film` scores the film. Nothing goes into the fonts before Roger has seen it as a video.
- **A question to the simulator:** can one text that counts hundredths of a second be the whole film? Eight self-changing texts stand in the place of the picture for eight seconds of the check's movie (`try.rates`, Internal build alone), and the check says how often each was drawn. Nothing fails by it.
- **The day's moments are in this branch** (`claude/widget-film-swift`, `593978c7`): the person sleeps until the owner is up, or half an hour longer than the owner slept last, and a finger wakes them; the owner's word in the app is answered, gladly or with a yawn, for two and a half minutes, so that somebody who comes back from the app sees it; after
  a hard workout out of breath, once, and then a heavy head in the seat until the body has recovered; when the predicted energy drops, a yawn and the seat while the sky changes. What each one costs and how to take it out again: [handoffs/widget-film-engine.md](handoffs/widget-film-engine.md), "The moments".
- **Checked on Linux, on the joined tree:** the whole suite on the joined tree, 3,847 tests in 556 suites, and its four other parts (142, 24, 38 and 57 tests): green. Twenty minutes before, its first run had been red in four source guards that did not know the experiment's file (`TextRates.swift`); they name it now with its reason,
  it is hidden from VoiceOver, and Release and Beta are searched for it. The app's packages: 2,918 tests in seven targets, the 22 known gaps, nothing new. The types of every target against the stand-ins (before the engine's last fix), and the widget's in all four builds on the final state: clean. The tests of the Mac's tools: green.
  Nothing of it has run on a Mac or a phone.

## Roger's yes, and the film goes into the widget (2 January 2027, 00:45 to 00:52, Seattle; branch `claude/widget-alive`)

- **Roger saw the clip of what had changed since the film** (00:47) **and said yes** (00:48: "可以放进小组件", it may go into the widget), to the question whether the acts of the film may go into the Home Screen widget and a new test package be made. Before it, at 00:45: "达到上限了自己检查，解锁了继续跑" (when the usage limit is reached look by yourself, go on once
  it is lifted): a scheduled task looks every hour.
- **In the branch since then:** the table `drawn-film.json` and 33 fonts (32.8 MB) in place of the clips' table and their 244 fonts; the engine with the review's nine findings worked in (`claude/widget-film-swift` at `02051aca`); the lanes' tools and papers. What was joined is what had passed on Linux just before (the entry below), and
  two small commits of the engine's lane after it, with their own tests; all of it runs there once more on this very state.
- **Not in it then:** the day's moments (they joined at 03:04, the entry above). New beside what the film shows: a finger in the morning wakes the sleeper, who gets up, stretches and sets off.
- **Roger, a minute after the yes:** "就是动作搞这么僵硬诡异有点不像你的风格，我以为会完全丝滑仿真像真的动漫一样" (the acts are this stiff and uncanny, which is not like you; I had expected it fully silky and lifelike, like real anime). True, and answered so: the widget shows ten pictures a second, and the new acts were bent out of old drawings because no money is
  spent. **This package is for the stutter, the road and the change of the person; the next work is the motion itself:** which stretches are stiffest, what can be made smooth without money (more pictures a second where the drawings are there, easing, what follows a movement: scarf, hair, cane), what has to be drawn anew, and what that costs, for Roger's yes.
- **A fault of November's that the film could have brought back, mended before a phone ran it (01:20).** A lane of the film takes its next picture while it is shut, as only build 1975.2 did, which flickered badly; the explanation of that time is that a timer that is covered up whole is not drawn again. A shut
  shutter leaves a speck open now, where no picture has anything ([handoffs/widget-film-engine.md](handoffs/widget-film-engine.md), "A lane that is shut"). Four small fonts; no Swift, no table. All proofs of the fonts pass on them. The package is asked for once more with it.
- **What a Mac and a phone have to show,** in the order to look: [handoffs/widget-film-fonts.md](handoffs/widget-film-fonts.md), "New to the phone". On the Mac only digits on the screen, and somebody who stands still for three seconds out walking, can hold the package; everything else the movies find is said.

## Acts with a reason, and why the older man became a child (1 January 2027, 16:50, to 2 January, 00:13, Seattle; branch `claude/widget-alive`)

- **Roger threw out the list of 24 acts** ("凭空捏造", about 16:50): no motive, no regard to our widget or to the evidence; think it through, discuss it with other agents, look at good designs on the market. It had been written without looking at the drawings or at Roger's own
  rulings of 14 and 23 November.
- **The new design** ([plans/2027-01-01-acts-by-reason.md](plans/2027-01-01-acts-by-reason.md), D-UI-36): three agents on the market, the body and our own drawings and signals; a first draft that all three were asked to break, and did; twelve acts shown without a word to a fourth. An act is
  understood when its cause stands just before it in the same scene. Nothing has to be bought and nothing new stored. Not built; Roger sees it as film first.
- **The sudden child.** Whenever a day has no age yet, the widget draws the child (`DrawnFigureLife.level(at:)`, `age(shown) ?? .child`): from the moment a newer night is in the store until it is scored, from twenty hours after waking, and on a day without the watch. Very likely what Roger
  saw on 1 January as "突然从老人变成小孩"; not proven, for want of the phone's report. On `claude/widget-film-swift` (`e96db85b`) an unknown age changes nobody.
- **Mended for Home and for the widget as it is today, too** (this branch and the one in front, SceneEngine 3.16.0): a picture without an age of today carries who he was last, from the newest morning's record (`SceneParameters.lastFigureAge`), and whoever draws him asks `drawnFigureAge`: Home and its pages, his walk, every widget, the no-data
  sketch. Nothing is said of an age that is not today's (`figureAge` is as it was). The film's engine takes it over through `WidgetStoreAccess.figureAge`. It changes no motion, so it may go into the next package without waiting for the film.
- **The plan said one thing wrong:** the person is not made younger or older by energy during the day, only by the night, once a morning ([widget-film.md](plans/2027-01-01-widget-film.md), 3.5, corrected).
- **Two tests that hung on luck** (`TriggerHubTests`, two triggers at once share one refresh): the second trigger now and then began after the first one's refresh was over, one run in ten on a busy machine. They wait for each other now; the app is as it was.
- **Checked on Linux for the person who is kept:** the whole suite (4,054 tests, none red), the seven Mac-only packages' tests (the 18 known gaps and nothing new), the types of the app, the widget and the UI tests in every build, the release needles. Not yet run on a Mac.
- **The film's first whole version, read cold** (20:07): a second agent that had been told nothing was sure of the night, the morning and the older man's wave, less so of the runs, and took the empty road between two people for a fault ([plans/2027-01-01-acts-by-reason.md](plans/2027-01-01-acts-by-reason.md),
  section 2, with what is changed for each). And the livelier of the two paces had a beat (26 of its 53 gaps 15 to 17 s long, because the child has three things to do on a fine day): his run gets three lengths, as children's own runs have.
- **The film for Roger** (third whole version, 180 s, sent at 21:11 with one uncut minute of the child's page): the road goes with the steps; the owner's day in seven scenes; uphill and downhill; a finger on the child and on the older man; both ways of changing the person; the wide widget. Since
  the cold reading: the grown-up jogs before he bends or puts a hand to his waist, both breathe at the mouth, the cane keeps its length, a run goes straight into the stop (1.3 s to the bend, was 2.4), the jump comes 3.6 s after the finger (was 4.7), and after a bad night the child goes ahead while the
  older man already comes, stops and sits down, with no empty road between them. Looked through at one picture a second, and at ten a second wherever two clips meet: no jump inside a scene.
- **How often something happens** (the livelier pace, which all pages have now): on a good day of the child or the grown-up 27 scenes in ten minutes, plain walking for 6 to 14 s in between, a seat of at most 12 s (child) or 15 s (grown-up); nine of ten looks of ten seconds see more than plain walking.
- **Told to Roger with it:** it has not run on a phone; "got up and stretches" is not shown by itself, because the morning shows the same movements; two small things follow as a short clip on 2 January (the child's smile that stays after the jump, the older man resting a moment with both hands on his cane); no
  money was spent.
- **The film as sent, read cold by a second stranger** (21:33): everything understood but the grown-up's hand at the waist ("a shop dummy") and, as before, who it is that comes and goes. So the hand is short now and comes only as he straightens up from his knees or has got up; the older man leans over his cane (slower,
  the knees half bent, the lids down for a second and a half) instead of standing with both hands on it; his waves at rest have a smile that comes, blinks and goes; two stains in December's drawings are gone. A short clip shows it to Roger on the morning of 2 January.
- **The pages are finished** (`claude/widget-film`, `4673c91b`, 23:30). Seats on good days are shorter than in the film as sent (child 9 to 12 s, grown-up 11 to 15, older man 8 to 11), nobody stands like a post at a stop for more than half a second, and after every run there are three tenths in which a finger finds the person. In ten minutes of a good
  day 27 scenes (the older man 15 to 16), on a low day 15 to 17. The older man never draws a deep breath within 50 seconds of the last one; the first page that had it repeated one in 31. Answers out of a rest begin half a second after the system's wait at the latest (the older man woken at night did not stir for 1.4 s). The numbers stand in
  the design page, section 3.
- **The clip for Roger's morning** (43.7 s, five takes: the smile after the jump, the deep breath, the low day's rest on the cane, the hand at the waist after the knees, the seated wave), looked through at five pictures a second: nothing jumps. It goes to Roger at about 9:00 on 2 January, with the question again.
- **Read cold a third and a fourth time** (22:10 and 22:42). The older man's leaning with his lids down was taken for unwell, and leaning with open eyes for a picture that hangs. On a good day he now takes a deep breath ("of sea air, which he enjoys"), out of his own standing picture bent at the hips; the leaning, lighter, is for the low day
  alone. After a run nobody stands "like a post" any more before he bends. The design page, section 2, has every reading.
- **A fresh reviewer read the engine** (22:20) and found its masks, dates, budgets and doors sound; its nine findings are nearly all about a system that is late, which is where Roger saw the stutter: an answer that begins before the new timeline is on the screen is a cut in a quarter of cases; an entry that brings another film may be only a second
  late; after a touch his evening can be missing. All nine are decided and being built on `claude/widget-film-swift`, two of them in the pages on `claude/widget-film`.
- **The four lanes joined in a local trial** (fonts installed there, never pushed), so that after a yes only the commit and the package are left. Checked there, with the pages of 22:00: the types of everything in every build, SIL and release needles (no error, no warning); the whole Linux suite (4,075 tests, none red); the seven Mac-only packages
  (2,884 tests: the 20 known gaps, two new tests that need the renderer Linux has not, and one that waited a second too short for another task on a busy machine, mended here with its neighbour: `DataErasureTests`, `ErasureDrainTests`). It all runs once more on the final pages.
- **The film as fonts is finished** (23:56, `claude/widget-film-fonts`, `f8abd79b`): 33 fonts of 32.8 MB, the largest 4.45 (the limits: 45 files, 45 MB, 5.24 MB a file); 3,766,946 texts, none wrong; an entry plays from at most 5.0 MB of them. One script does the whole bake in six minutes.
- **The review's nine findings are worked in** (`claude/widget-film-swift`, `dd8f38b2` to `02051aca`, read line by line): no answer begins before the new timeline can be on the screen, and none cuts off an act that has begun; what was due just then is taken along into the new timeline; every entry that brings another film has three seconds for a late system, but
  for a stand; after a touch the evening is there; the next person stands in the very entry in which the road is empty; a new widget or build begins with a short timeline and asks again after five minutes until one is drawn to its end; nobody answers twice; and nothing asks for timelines all day long where none is ever said to be drawn.
- **All of it joined once more in the local trial and checked** (23:43 to 00:13, the pages and fonts as they are now, the engine at `afbf2c4b`): the types of the app, the widget and the tests in every build, SIL and release needles: no error and no warning. The whole Linux suite: 4,086 tests, one red, a guard that
  found the app's own defaults read for a launch argument (mended in `02051aca`). The seven Mac-only packages: 2,895 tests, the 22 known gaps and nothing new.
- **Where the lanes are** (00:13): the acts (`claude/widget-film-acts`, `bd0986ac`), the pages (`claude/widget-film`, `4673c91b`) and the fonts are finished. The engine's lane builds the day's moments (getting up, after a workout, the drop of energy, the owner's own word), each whole by itself; the package can go without them. The simulator's check
  watches the film in movies and only says what it finds until real movies have set its limits (digits, and somebody who stands still for three seconds out walking, do fail it). Nothing of it goes into the app before Roger's yes, and none of it has run on a Mac or a phone.

## The widget moves on the phone, and what is wrong with how it moves (1 January 2027, 14:43 to about 15:40, Seattle; branch `claude/widget-film`)

- **14:43:** Beta 1.0.0 (2932.2) is uploaded (Roger). **About 14:50, on the phone:** "现在组件能动了，但是诡异的是它走着走着会卡顿2下，然后体验不是那么丝滑，而且走的时候就是它那个路没在动，就是像人在原地踏步，然后它的这个交互也不够频繁，而且它转头，像我看到的是老人转头笑，它就非常诡异，就笑得很不自然。但是点击然后交互这个方式还是挺好的 … 怎么把这个场景和人的走路做得 … 动态更加自然一点，然后这个动作包切换的快一点，而且切换要无缝，不是说卡一下然后瞬间切，然后以及人物形象的切换，不要人卡一下就突然从老人变成小孩了，这样的话像 bug 一样"
  (it moves now, but it stalls twice while walking; the road does not move, as if marching on the spot; it does too little; the older man's turned head and smile are
  uncanny; the touch and its answer are good; scene and walk are to move more naturally, the actions to change sooner and without a seam, and the person must not stall and
  be a child instead of an older man).
- **Two of the cuts were wrong pictures** and are mended in the engine in use, for the next package whatever comes first: the child's stop ended in the middle of a step, his setting off began with his arms over his head (the numbers of a sequence drawn at 12 pictures a second and played at 10), and
  his yawn on a seat had neither beginning nor end and is out ([living-widget.md](handoffs/living-widget.md), "What the phone said (1 January 2027)").
- **So the mend of 29 December held:** the first entry moves, the lightest timeline comes first, and the phone went on to at least the second weight, in which he turns his head.
- **The plan** is [plans/2027-01-01-widget-film.md](plans/2027-01-01-widget-film.md): a font that reads hours, minutes and seconds, so that twenty lanes play one long film for each age; a
  change of entry only at a rest; the ground on lanes of its own; something every 5 to 12 seconds; the older man without the turned smile; a played change of the person. Three lanes:
  the film and its fonts, the small new acts made from the drawings there are, the Swift.
- **Tried first:** the font's tables with ligatures alone, ten channels and 95 minutes of film: 941 KB, 83,680 texts through HarfBuzz, none wrong. No phone and no simulator has read such a font yet.

## A UI test whose app the simulator did not start runs once more by itself (30 December 2026, 14:36 to about 15:00, Seattle; tools and papers alone)

- **Why.** Two of the fourteen red UI tests of 29 December (the next entry) had seen nothing of the app: XCTest gives a launch one minute, and the simulator
  took longer. The four full rounds of December before that one had no such test, but one is enough to make a round of six hours red, and the only answer to it
  was another round.
- **Now** such a test runs once more, alone, on the same simulator, right after its pass (`tools/ui-again/ui_again.py`, called by `tools/mac-close-out.sh`). What comes
  out then counts, and the result's line on the UI tests names it either way. A test that has said anything else stays red; there is no third run; and when they
  are more than twelve none runs again, since the simulator is out of order then.
- **From the next round on:** a round takes the script from the branch when it begins, so the one after Roger's Return has it. **Checked** with a stand-in for
  the simulator, from the first pass to the result's words and to how `tools/mac-beta.sh` reads them (17 new tests); no Mac has run it yet.

## The stopped round's fourteen red UI tests, and a fault they showed (30 December 2026, 10:24 to about 11:00, Seattle; branch `claude/widget-alive`)

- **The Mac this morning** (macOS 15.7.7, Xcode 26.3): what the round stopped on 29 December had found among its UI tests (report `23f07fa1`: 123 passed, 14
  failed); the widget's simulator check, **passed**: the real widget changed 47 times in 48 pictures over a minute, 36.2 MB at the highest (budget 58), its
  three timelines drawn to their end; the archive, **made**: Beta 1.0.0 (2932.2).
- **One fault of the app** (one of the fourteen). In "How it works" (Settings) a touch on the person should draw the next day and did nothing: the map of what a finger can touch had
  no person in it there, because no page opens from him on that screen. It has him now (`SceneHomeOverlay.hearsThePerson`). Beta 2932.2 was made before this
  and still has the fault; the next package has it mended.
- **Right on the screen, wrong for whoever finds things by name** (VoiceOver and the tests; nine of the fourteen):
  1. The line on the grass, "Tap the road, the sky or the person", had no words to read and measured 10 pt more on every side, so it seemed to lie over the
     grabber and the person; a page's close button measured 64 pt and seemed to stand past the screen's edge. Both were named after the soft wash
     behind them had been laid, and so together with it. Named first now; `SceneVeilGuardTests` reads the sources for it.
  2. The first screen was not found by its name: the first run's container held nothing but the sample's, two such containers are one element, and
     the outer name won. The outer one has the sample's name while that page stands (`OnboardingContent`).
- **The tests' own** (two). The audit of "See the numbers" tried to bring back a paragraph that had scrolled off the top by a drag that began above the sheet, and
  measured nothing (`ScrollIntoView`: a drag down now runs about the middle of the page). The quick note's audit asked its clipping question on a slip lower than the screen,
  where it reports words whatever they do: asked on a whole page now, as the session's end has been since October (`-DVQuickNoteLarge`, DEBUG alone).
- **Not the code** (two): the simulator took more than its time to start the app. So did two lines of the pass on the widest iPhone: the window was closed just then.
- **Found beside them:** the tests of the Mac steps' own report still named a test of the simulator check that has had another name since the evening of 29 December,
  and expected its old verdict, so the round's Python part would have been red as well. Mended; every tool's tests pass here.
- **Checked on Linux:** the app in its four builds and the UI tests compile without an error or a warning, the shipping builds hold none of the DEBUG words, and
  the source guards pass (338, two of them new). Nothing under `Sources/` has changed, so the whole suite of the night stands (4,048). **Not run yet:** the UI tests
  themselves; they need the Mac, and come with the full round after the upload.

## The widget stands still on Roger's phone, and the mend (29 December 2026, from 18:20, Seattle; branch `claude/widget-alive`)

- **Roger, about 18:20, with Beta 1.0.0 (2905.2) on the phone:** "主要的问题就是那个 widget 完全就是静止不动的，视觉效果倒还可以". Moving is the
  widget's whole point (D-UI-31), so this comes before the rest of the report.
- **What is certain.** He was made to keep still far too often: on a tired day he stood or sat, before his first day's data he sat and waited, and
  from 20:00 he sat. In nearly half of those minutes he only blinked, and in the others he moved for a few seconds. The simulator check had said so
  of the drawn widget itself ("2 distinct picture(s), 2 change(s): CHANGED ONCE OR TWICE", 28 and 29 December), under a green verdict: it asked
  only the touch test, whose old man always walks, to move.
- **What is likely, and a phone alone can say:** that the system never put the moving pictures up. A day out walking was 2,400 to 3,000 texts
  a timeline, some 10 to 15 MB drawn; the simulator had never been given more than 1,600, and the build that did move on this phone (2343.2) had
  about 1,000. A timeline that is not drawn to its end leaves what was there before, for good. And each single picture of it was three to five times
  as heavy as that build's (up to 297 texts and 56 MB against 138 and 14), which may be slow to put up.
- **Mended:**
  1. *He is seen to move in every minute, whatever the day is.* He walks on a tired day too, before his first data, and until an hour before the usual
     bedtime (22:00 where that is not known). Seated he looks up at us, laughs, nods off, gets up or takes a stroll; asleep he stirs. Only clips Roger has
     seen (28 December), no new drawing; Home and SceneEngine are as they were. (`DrawnFigureMood`, `DrawnFigureProgramme`, `life.json`;
     `DrawnFigureLifeTests.neverStill` holds it, for every age, day and hour.)
  2. *A timeline is less than half as heavy:* 1,048 texts on the average, 1,614 at the most; 15 to 32 timelines a day (`DrawnFigureLife.Room`).
  3. *No entry stands still, the first one neither* (30 December, 00:30). Until then a new widget began with one still second and moved with the entry after
     it, and the phone does not always put that one up when it is due (2171.2 stood for a long time, 2062.2, whose first entry moved, walked at once).
  4. *A new widget and a new build begin with the lightest there is, and climb* (`DrawnFigureWeight`, `DrawnFigureReceipt.next`): him walking and
     nothing else, 60 texts and 9 to 11 MB, at most 300 texts a timeline, a tenth of what 2905.2 began with. Each one the system has drawn to its end is followed
     by one a step heavier (a look at us once a minute; then the whole day), five minutes later in the first hour; one that it has not is followed by a lighter one.
  5. *No picture that stays is heavier than what this phone has moved:* 40 MB where it was 60, and 50 for one that passes within a minute. **What that
     leaves out for now:** in the middle of the walk he does not stop to stretch, look far, scratch his head or yawn (the older man: his back, his chin). He
     does so where he stands or sits, and it comes back into the walk when a phone has shown the whole day moving.
  6. *In the first hour he is up and out walking, whatever the hour* (`DrawnFigureLife.newFor`): that is when somebody looks at a widget that has just come.
  7. *He walks where the phone cannot read his day* (`DrawnFigureReading`): where two processes in a row were ended before they had an answer, the next one
     gives him without the day, out walking, and tries the day again five minutes later. (His arithmetic was tried on 2,000 days put together at random:
     nothing stopped it.)
  8. *The report a person can share* (Settings, "Share diagnostics") has a table of the moving widgets: how many entries the last timeline had, how
     many were drawn, how heavy it was and what this phone has not drawn to its end, and whether he moves, or why not. No health value, no time of day.
  9. *The simulator check fails when the drawn widget itself stands still,* says how many timelines were drawn to their end and how large they are
     kept, and leaves its report on the branch when it passes too.
- **Where the next one stands still too:** the shared report parts the causes. "To its end: no": still too heavy. "Figure" not "moves": the switch, a
  setting of the phone, or a font that is not there. Drawn to its end, and he moves, and nothing is seen to move: the phone does not run the timers.
- **`tools/mac-beta.sh`:** a window that is still open takes up a new package (`Mac: new package`) by itself, after the step it is in; until now that
  needed the line pasted again. **This package comes before the tests:** with the line `Mac: tests later` beside the ask, the widget's check is first and
  the archive right after it (about half an hour, not an hour and a half), and the tests come with the full round after the upload. It also tells what the
  round stopped at 23:48 had found red among its UI tests, and which of them take so long (that round had run for six hours). Eleven more tests with
  stand-ins (50 in all).
- **Checked on Linux:** the whole suite (4,048 tests, none failed), the report's tests, the check's own tests (71) and the Mac script's (50); every type and
  SIL check and the release needles in the four builds, without an error or a warning. **Not seen yet:** the widget moving on a phone. That is what the
  next Beta is for.
- **For the papers of `main`'s side:** `CLAUDE.md`, "Read first", 7 to 9, still speak of the Internal and Beta builds alone (D-UI-34 has made it every
  build); that file is not this branch's to change.

## The App Store build is the Beta plus the purchase: built (28 December 2026, 22:11 to about 23:30, Seattle; branch `claude/release-is-beta`)

- **In `claude/clear-first-minute` since before dawn on 29 December.** It was to wait until the Beta is on Roger's phone. The Beta's package was made at 02:27 (2905.2, from `1499c667f`) and stays the package whatever is pushed after it (`tools/mac-beta.sh`), so what it waited for is
  met; and in the branch before Roger's Return, one full round asks both. After the merge with tonight's mends of the widget and the tools (`c11b2e8c`): the whole suite, 4,029 tests; every target type-checked and through SIL in the four builds, no error and no warning; the harness's
  needles; the tools' own tests. Then the first screen's line and the touch test's new questions (`eed2410d`, `7272d05f`) came in, and the type check and the guards ran once more.
- **What the full round shows for the first time:** the four builds with the same resources and Info.plists, the harness on real bundles (it asks the drawings, the fonts, the coast and the MIT notice of Release too), and the UI suite's pictures of Settings, whose rows changed.
- **The rule** (D-UI-34; Roger's words are in the entry below): Release = Beta + the purchase, Internal = Beta + WHOOP + the testers' tools. The specification is his sentence; nothing of it was reopened.
- **What a person who installs the store build sees now:** the sample day as the first screen, then Health and the trial; the scene Home with the drawn person on the coast, and its pages; on the Home Screen the person who lives
  there; "How it works" and "Moving widget" in Settings. Until now: the six-page tour, the classic Home and the painted widget.
- **How.** `LONGROAD_FREE` says that a build has no purchase, and `App/BuildVariant.swift` and `Widget/WidgetStoreAccess.swift` alone read it. `project.yml` gives every configuration the same resources and the same two Info.plists, with the
  245 fonts registered (`tools/widget-bake` writes the names into them); `App/Info-Prototype.plist` and `Widget/DrawnFigure/Info-Prototype.plist` are deleted. The painted scene's widget has the three Lock Screen sizes everywhere. The classic Home
  (`HomePage`, `HomeBody`, `ExampleHomeScreen`) is compiled in DEBUG alone, which took five `#if DEBUG`; the UI suite still runs on it there. Turning the suite to the scene Home and deleting the rest is U-1's step 3
  ([handoffs/2026-11-24-ui-plan.md](handoffs/2026-11-24-ui-plan.md), "Open, for Roger").
- **The guard that keeps it so:** `BuildVariantGuardTests.releaseIsBetaAndThePurchase` compares the two configurations in `project.yml` setting by setting (the flag and the build number's suffix may differ, nothing else) and lists who reads the
  flag; its message is Roger's sentence and what to do instead. `tools/check-release-harness.sh` asks the drawings' table, the fonts, the drawn Home and the coast of all three shipping builds, and has
  tests of its own now, on a stand-in bundle (`tools/release-harness/tests`).
- **Locked** (the trial has ended, nothing is bought), the one state a Beta never reaches. Right already: he sits and waits, asleep at night, no word over the picture, no toggle, a touch opens the app, VoiceOver says "Unlock in Longroad", the entry
  stands at the trial's end (at the next full minute), the app is asked again within the hour. Three faults mended in WidgetCore: he kept the last day's age, which is a reading; a picture gone stale during the trial had no locked entry; and
  going from stale to locked changed VoiceOver's words with no entry to say them. Home keeps its locked page: grid paper, a framed pencil sketch that opens the paywall, and the lock card. Beside the new Home it looks like the older design it is.
- **The first run in the store build, read in the code as a stranger would go through it.** The sample day ("Use my data", "Look around first"), the Health page, the trial page ("Start
  free trial", "Not now", "Restore purchases"), Home. "Not now" ends on the locked Home; "Look around first" keeps the sample there. Every sentence is true in that build: no "beta", "test" or "free" without cause, no WHOOP. Nothing the Beta hides is
  lost: the line that the trial ends within a day opens the paywall from the new Home, and restoring stands on the trial page, the lock card and in Settings. Seven English sentences of the purchase still say "hillside"; they wait for the
  three-tier paywall ([release/app-store-submission.md](release/app-store-submission.md), section 10, with the screenshots and store texts to redo).
- **Size:** about 94 MB more in the App Store build, about 75 MB zipped: the fonts 29.97 MB twice (the app and the widget), the drawn Home 29.64, the coast 3.49 and 0.67, the clips' table 0.09.
- **Checks on Linux** (on `9765d774`): the whole suite, 4,027 tests; the Mac-only packages' tests against the stand-ins, 2,841 with the 20 known gaps and nothing new; every target type-checked and through SIL in the four builds, no error and no
  warning; the harness's needles, 43 in Release and Beta and 34 in Internal, none found; the pictures' checks and the Python suites (`repo-check` cannot pass in that checkout, which leaves files out: every link it names is in the index). The
  harness itself has only run on a stand-in bundle, where the repository's tables and Info.plists pass as each of the three shipping builds. After the merge of `claude/clear-first-minute` at `57be98c8`: 112 filtered tests, the simulator
  check's 83, and the app, the widget and the UI tests type-checked again.
- **Read again by the session that gave the order (23:30):** the difference to the main branch line by line, and the logs of the checks above (4,027 and 2,841 stand as written). One thing was missing for a build that is sold: the MIT notice of the
  timer-font technique, which its licence asks for in every copy. It is `WidgetAnimation-MIT.txt` in the widget's bundle now, as the letters' OFL texts are; the harness asks for it in every shipping build and `BuildVariantGuardTests` holds it to
  the example's text. After it and a merge of `claude/clear-first-minute` at `4ccaab71`: 54 filtered tests, the harness's own four.
- **Owed on the Mac:** the four builds without a warning, the harness on the three that ship, the package tests of WidgetCore and SceneRendering, the UI suite (in Debug, Settings has the row "Moving widget" now and the card on how to add a widget one line more: their pictures change). **On a phone**, with the scheme `Longroad` and a sandbox account: the first run, the
  widget at the trial's end and after a purchase, the locked page. The store build inherits what the widget still owes there: at its third check (23:21, report `ebae24d6`) a touch on him opened the app
  still. Both are mended since: the memory (39.2 MB at its highest, 58 allowed) and the touch (green at 01:27 on 29 December).
- **For the main line: lines of `CLAUDE.md` that are out of date now** ("Read first when resuming"; not edited here): item 7, "only the scene Home is limited to the Internal and Beta builds (their default, with a Settings row back to the classic
  Home); Release always draws the classic Home"; item 9, "The drawn-figure Home Screen widget (Internal and Beta builds only, D-UI-21)", whose way in is [handoffs/living-widget.md](handoffs/living-widget.md) since 26 December; and item 8's
  "D-UI-1 through D-UI-23", which are thirty-four.

## The official version is the test version plus the purchase: Roger's rule (28 December 2026, about 22:07, Seattle; branch `claude/release-is-beta`)

- **Roger**, on hearing that the living widget is not in the build that will be sold: "因为我的想法是测试版总是要放到正式版上的，这是不用商量的。" What is in the test version always goes into the official
  one, and nobody asks again. The compile switch that has kept the scene Home, the drawn figure, the coast, the sample day and the living widget out of Release since November was our own caution, no rule of Apple's; no official version was ever
  submitted, so nothing went out without them.
- **It was built on `claude/release-is-beta`** (cut from `d0dcdd6d` at 22:11 by the outside session) and is in this branch since 29 December: the entry above. `LONGROAD_FREE` says one thing, that a build has no purchase; Release and Beta carry the same code, pictures and
  fonts, and a test keeps it so.
- **For the widget's third check** (the evidence of the second, `d0dcdd6d`): two findings, neither tried on a Mac, in [handoffs/living-widget.md](handoffs/living-widget.md), "Notes on the second check".

## The Beta first: the branch goes to the Mac (28 December 2026, from 19:05, Seattle; branch `claude/clear-first-minute`)

- Roger, about 19:05: this branch's Beta on the phone comes before everything else. The order: `tools/mac-close-out.sh
  --with-app --skip-replay` and `tools/widget-sim-check.sh`, with what they find mended on this branch; the Beta, with the
  upload window open for Roger (TestFlight Internal Only) and its row in [release/builds.md](release/builds.md); then the
  full round; the two terms pages of Owner to-do 17; no merge into `main` before that round is green and Roger says yes.
- No Mac can be reached from the cloud session, and this branch has never been compiled on one, so the first rounds may
  stop. Instead of a paste for each, `tools/mac-beta.sh` is one line for the terminal ([tools/README.md](../tools/README.md),
  "One line from the checks to the upload window"): it runs the round, the widget's check and the Beta's archive in order;
  where one is not green it waits for the fix on this branch, pulls it and goes on; at the archive the Organizer opens for
  Roger, and after his Return the full round runs the same way. It never uploads and never merges.
  - Its first version (`86678f77`, 19:15) only ran the round and waited for the branch, so that the first round could start at
    once; Roger was given the line then. The whole of it followed at about 19:25: a Mac that is in its first round takes it
    over by itself.
  - Checked on Linux with stand-ins for the three scripts, with today's bash and the Mac's own 3.2: 25 tests
    (`tools/mac-beta/tests`). Not run on a Mac yet.
- **The two terms pages of to-do 17 are read** (about 19:25): the image service's own page says that its pictures "can be sold or
  used in paid products", and Google "won't claim ownership" over them. The public test link no longer waits for this. The hosted
  privacy page was opened as well: it is the one of 25 December with its section on test versions.
- **The Mac's first round stopped at the compile step** (19:37, `7e466a5e`): one error, `SceneTouchMap`'s `.zero` in a public default
  argument, which on the Mac needs `import CoreGraphics` (Foundation carries it on Linux, so no check here saw it). Mended at 19:40;
  the Mac took the fix by itself and stopped at the next one two minutes later (19:42, `f386063f`): in `SceneCoastTests` a closure
  read the struct before every field was set. The Linux build of the tests (next item) had just found the same line; mended the same
  minute.
- **Five tests that had never run anywhere were red, and are mended before the Mac reached them.** They were found by running the
  tests of AppCore, AppPresentation, InspectCore, Ingestion, WhoopClient, WidgetCore and SceneRendering on Linux for the first time,
  against stand-ins for Apple's frameworks that work instead of only declaring (a store in memory, a keychain, SHA-256). The app
  itself was right in all five; the tests still expected what it did before:
  - the privacy page's sentence on TestFlight, reworded on 25 December;
  - the seven bars of "You today": the made-up person had no record for last night, so the week ended on today;
  - twice the alcohol answers of the reading-length comparison: with a session's first stretch no longer drawn, 70 days are 140
    stretches, under the 150 a factor needs. The made-up person reads for longer now;
  - the count of the scene's words: the check-in's five words for how the person feels came in on 25 December.
- **That run is a tool now** (about 20:30): `tools/linux-check/app-tests/run.sh` ([its README](../tools/linux-check/app-tests/README.md)). It builds
  the seven packages with their tests from the repository's own sources against the type check's stand-ins, and runs them: 2,837 tests in about
  eight minutes from scratch, one suite in seconds after an edit. Twenty need the Mac and are listed one by one, with the reason
  (`known-gaps.txt`: 16 look at a drawn picture, 2 at the backup's attribute, 2 at SQLite's own files); any other red test fails the run, and so
  does a listed one that passes. `tools/check.sh --full` runs it after the type check.
  - The stand-ins that work now (SwiftData's rows in memory, a keychain, SHA-256, AES-GCM, PBKDF2, a small bitmap, SwiftUI's environment) are the
    ones the type check uses, one set for both; the type check still has no error and no warning in any target.
  - **The Mac's first compile error has a check of its own** in `tools/repo-check` (`defaults`): a public default argument that names a value of
    CoreGraphics in a file that imports only Foundation. Linux accepts it and the Mac does not, so nothing here could have seen it. It finds the line
    that stopped the round at 19:37, and no other.
- **The Mac's first whole round** (19:43 to 20:45, on `a8bd78e6`, result `e7cbbf26`): the four builds have no warning, the release harness is
  clean, and 6,091 of 6,095 tests passed. None of the four red ones was a fault of the app:
  - the count of the scene's words, mended while the round ran;
  - two about the sky's pictures. SwiftPM never takes a file out of a resource bundle it has built, so the Mac still found the sun's night picture
    that was deleted on 26 December. The round takes the built bundles away first now, and they are copied afresh (its first version looked for
    them under a wrong name, so the two were red once more; below);
  - "Wear your watch to bed" is half a point wider than the twelve characters the small widget's line is reckoned in, 0.007 pt more than the test
    let pass. The widget draws such a line 1% smaller, so the test's allowance is a point now, and says why (`SubtitleWidth.slack`).
  - Two of the Python tools' suites were red there as well. The sky's painter was held to the last bit, and the Mac's `exp` rounds it the other way:
    700 of 652,864 values one step off, found here by shaking that bit. It now asks whether the painting is the same. What the other suite (the one
    line's own, `tools/mac-beta/tests`) complained of was cut from the message; the next round brings every failing suite's words.
  - From the next step on, the one line runs the widget's check before a second run of the tests: nothing here can foretell how it ends, so
    its fix and theirs come in one push. The results on the branch no longer show where the checkout is on the Mac.
  - After the upload comes the full round. UI tests that are red in it run again alone first (20 minutes instead of an hour and a half), and the
    whole suite once they pass.
  - The widget's check is the first Mac step that compiles the UI tests. They have no known errors in the type check any more (ten until now, what
    Linux's Foundation and XCTest lack is in the stand-in), and go through the compiler's later diagnostics too: 0 errors, 0 warnings.
- **The widget's simulator check failed** (21:14 to 21:26, on `f03a6b24`, report `b444e996`). Both widgets move, no screenshot is blank, and three things are not right:
  - **a touch on him opens the app** instead of being answered. The likely cause: before a touch the control draws nothing at all, and on the Home Screen a finger goes through such a control. It draws a thousandth of white now
    ([handoffs/living-widget.md](handoffs/living-widget.md), "The touch"); the next check says whether that was it;
  - **the memory:** 72.3 MB at its highest and 66.3 steady, over the check's 58 (54.9 and 46.1 on 18 December, the build on Roger's phone). iOS ends a widget that takes too much and shows it black, so this one holds the Beta. Where it is, is not known yet;
  - **one picture without him** 1.4 seconds after the widget was placed, in the switch from the still picture to the moving one.
- **The second run of the tests** (21:26 to 21:56, on `b444e996`, result `61a50c86`): 6,093 of 6,095 passed, every suite of the Python tools is green
  on the Mac too, the one line's own among them. The two red ones are the sky's pictures again: the built bundles are called `LongroadKit_…`, after the package, and the
  round looked for `Longroad_…`. A test takes the name from `Package.swift` now.
- **The widget's second check** (21:57 to 22:09, on `d9ee4dd3`, report `d0dcdd6d`): the first seconds are clean and nothing is blank; two things were still not right, and this is what was found and done:
  - **the touch:** the app opened again at both touches on him, and the widget's log says that his intent never ran, so the thousandth of white was not the cause, or not alone. Two controls lie on him now, both drawn by their label and open to VoiceOver: the
    toggle, which shows him looking at us at once, and under it a button with the same intent, for a touch the toggle lets through; he then answers about half a second later, without the look. The check says which of the two took a touch. And so that no
    further guess costs a run, the touch test's medium size holds twenty ways of laying a control over a picture, and the check touches every one and says which the system takes (`CONTROLS ...`; it fails nothing). If the look at once does not work
    in this Beta, Roger is to be told: he said yes to it;
  - **the memory** (67.5 MB at its highest, 63.9 steady, over 58): the evidence says where it was. For the pool of shadow under him the widget poses the old rig once, and that still kept the corners of its whole skin, twice: 29 MB for two bodies. A still keeps
    none now, in the widget and in the app. Measured here: half a megabyte a body in place of fifteen, and no pose changed by a bit;
  - **the picture without him** of the first check was the gallery's own sample going over into the widget. The gallery has the first two seconds, and the check judges from then on.
- **The widget's third check** (23:06 to 23:21, on `57be98c8`, report `ebae24d6`): the memory is right (39.8 MB at its highest, 35.5 steady, of 58), both widgets move, nothing is blank, the first seconds are clean. All twenty ways of laying a control
  over a plain page took the finger, the one that is on him among them, and a touch on him still opened the app. So the control is not at fault but what it lies on, and that is taken apart now, in one run: twenty-four ways of drawing him, with one thing less each or
  timers alone or the picture in another place, and a touch on him in every one ([handoffs/living-widget.md](handoffs/living-widget.md), "The touch"). Two of the ways out are on the widget itself already: the picture takes no touches of its own, and he is in the accent's layer only on a tinted or clear Home Screen.
  - While that was written the Mac was not left waiting: a red check no longer holds back the package's tests, which have nothing to do with it (`tools/mac-beta.sh`).
- **The third run of the tests** (23:26 to 23:58, on `93550504`, result `5c5f0139`): 6,097 of 6,098, and every suite of the Python tools. The sky's sheets are right since the built bundles are taken away first. The one red test asked whether the sun's picture is the same object
  by night as by day; the pictures lie in a cache that may let go of one between two calls, and the same file then comes back as another object. It asks for the file now.
- **The widget's fourth check** (23:58 to 00:19, on `5c5f0139`, report `1dad5f5a`) **says what keeps the finger from him: he himself, looking at you inside the control.** Of the twenty-four ways of drawing him, the nine whose control held nothing that moves were all answered, three of them
  over his whole moving picture; the fifteen whose control held him all opened the app, whatever lay under it. (The Mac ran the same check once more before the mend was there, 00:19 to 00:39, report `ef5217f4`: the same nine, the same fifteen.) All else is right: both widgets are there, nothing is blank, the first seconds are clean, 41.0 MB at the highest of 58. So for this Beta he is out of the control:
  - **a touch brings the three pencil strokes at once, and a second or two later he looks at you and answers.** Roger said yes to a head that turns with the finger, so this is to be told to Roger plainly with the Beta;
  - the two ways out of the third check did nothing and are taken back (the picture takes touches again, and he is in the accent's layer everywhere);
  - the touch test asks at the next check which part of the look is to blame (its timers, its shutters, its pictures, the view round it), and tries three ways of showing it all the same. For information: it holds nothing up, and it is in no Beta
    ([handoffs/living-widget.md](handoffs/living-widget.md), "The touch"). The papers for testers and for the videos say what a touch does now.
- **The fourth run of the tests is green** (00:40 to 01:12 on 29 December, on `ef5217f4`, result `032a6fcd`): 6,098 tests in 924 suites, the red one of the third run among them, and every suite of the Python tools. The mend of the touch (`e799a469`) came after it and changes the widget,
  the check and papers only; the tests that read the widget's sources are green on it on Linux (107), and the full round after the upload runs all of it again.
- **The widget's sixth check is green** (01:12 to 01:27 on 29 December, on `032a6fcd`, report `b2ca4ad2`): he answers a touch (2.1 s after the tap began, the next one 2.5 s), the strokes stand over him in the first picture after it, two taps at once are both taken, a touch beside him opens the app; no
  blank picture, the first seconds clean, 39.2 MB at the highest (54.9 on the build that is on Roger's phone). It also says why he could not look at you with the finger: **timers that tick at ten different tenths of a second inside a control keep the finger out**, whatever they draw. A still
  picture of him does not, and the system holds the picture for that moment anyway. So the look comes back in the next build: whole, if a view that waits for the new timeline outside of the control can show it (the touch test's own root may have hidden that one; asked again at the next check), and else as a
  still one, after a film for Roger ([handoffs/living-widget.md](handoffs/living-widget.md), "The touch").
- **A check that fails now sends what there is to look at** (`tools/mac-report.sh`, a step's `evidence/` folder): the pictures of the first seconds and round each touch, what the widget's process holds, by kind and by class, its log. Until now all of
  that stayed in a folder on the Mac. And the one line tries a mended check at once (12 minutes) instead of a whole round first.
- **After a green full round the long runs start by themselves** (`tools/mac-close-out.sh --long-runs`, about 25 minutes): the experiment's simulations in full, with their tables in the result, and the replays on sleep regularity, compared with the
  record.
- **This page is brought up to date:** the current state, the to-dos and the next steps were those of 19 December. The entries of 4 to 7 December are in
  [history/progress-2026-12-04-to-2026-12-07.md](history/progress-2026-12-04-to-2026-12-07.md), moved verbatim.
- **The shipping builds: Beta and Release green, Internal failed and nobody could say why** (01:27 to 01:49, on `b2ca4ad2`, result `a050579f`). The harness is clean for the two that are for people. The Internal build, the Mac's own (the widget's check runs on it, and had
  built it at 01:12), failed without one line that says `error:`, and the round brought back only such lines: so its result named no reason. A compiler that crashes or is killed, a script and a step of the packaging fail in that way. Now a build that fails so is made once more at
  once, in case the Mac and not the code was the reason, and the first one's own words (the commands that failed, a crash's own account, the end of the log) go into the result either way (`tools/mac-close-out.sh`, `build_app`; three tests). The Mac's line takes this push for the mend it
  waits for and builds again.
- **The Mac's line keeps a package that is made.** Fixes the full round should take are pushed while the archive waits for Roger; the same line pasted again would have spent an hour on another archive first, and a new version of the script itself, taken over
  after his Return, the same. Now an archive goes to its upload whatever has come since, and after the upload the full round is next; another package is asked for with the line `Mac: new package` in a commit (`tools/mac-beta.sh`; four tests, red on the old script).
  And last of all, after the long runs, it checks the widget once more where the app has changed since: the full round's fixes always change it, and the next package and a merge both ask for that check.
- **The shipping builds are green, all four** (01:55 to 02:24, on `c02c6fc1d`, result `1499c667f`): Debug, Release, Internal and Beta without a warning, the release harness clean for the three it looks at. The Internal build came through at the first try, with not a line of
  the app or the widget changed since it failed: so that failure was the Mac's, a passing one, and what it was is not known. Should it come again, the round builds it a second time and brings back its words. Everything the archive waits for is green; the archive is being made.
- **The Beta is made: 1.0.0 (2905.2)** (02:24 to 02:27, from `1499c667f`, report `c57238a8`), its release harness clean. The Organizer lies open on the Mac with it chosen. Roger clicks Distribute App, TestFlight Internal Only, Distribute, and presses Return in the terminal when it says
  uploaded; the full round begins then. The row in [release/builds.md](release/builds.md) comes with the upload. The same report shows that 2316.2 and 2343.2 were uploaded, which the list did not know; their rows are in.
- **Two mends came after the package** (pushed once its report was there, so that nothing was built twice; the full round takes them). Reading the UI tests against the app ahead of that round had found them, and `tools/check.sh` is green with both:
  - the first screen's one line, "Tap the road, the sky or the person", was left out on the four commonest iPhone sizes since 26 December: it needs 49.8 pt and had 45.8, because eight points of air that belong to the foot were counted as card (`NotebookMetrics.footerAir` now, taken off;
    `SceneFootGuardTests`). **2905.2 does not show that line to a new user.** Roger's own phone, which has data, never sees that screen; the public test's build has to have it;
  - in Debug, a mark the UI tests look for on the road lay under the card at the largest text size.
- **The touch test asks only what is still open** (with the same push; the Internal build's alone): can the look at a finger stand outside of the control while the widget waits for its new timeline? The sixth check could not say, because the test's root lifted the very mark the view waits for. Five
  kinds are left of the twelve ([handoffs/living-widget.md](handoffs/living-widget.md), "The touch"); the Mac asks last of all, after the full round and the long runs.
- **What the full round will build is checked on Linux as a whole** (04:22 on 29 December, `401a20768`: the mends above and the App Store build of the entry above together): `tools/check.sh --full` is green, 4,031 tests of the pure packages, 2,841 of the seven that are the Mac's with their 20 known gaps and
  nothing new, every target type-checked in the four builds without an error or a warning, the harness's needles, and the harness's own tests with the Mac's old bash too.
- **The slow tests ran here ahead of the full round** (until 06:28 on 29 December), the first time since this branch changed the engines: all 4,031 tests of the pure packages with `DV_SLOW_TESTS=1`, nothing red; and the two sleep-regularity replays say what
  [replay-results.md](replay-results.md) says, the age engine's version apart. What stays the Mac's own: its build, the UI tests with their accessibility audits, the screenshots.
- **The Linux run takes 7 minutes where it took 25,** so a fix the Mac waits for is checked that much sooner: a process for each test target, as many at once as there are processors (`tools/linux-check/run-tests.py`), and the figure's and the widget's code built optimised there.
  The longest of the widget's slow tests, a finger at every tenth of a minute, asked for the same pictures again at each of its 94,256 touches; it asks once now: 230 s instead of 408 as the Mac builds it, with the same counts. Nothing is left to do here until Roger's Return.

## Everything in, and a build for Roger's phone (28 December 2026, 18:50 to about 19:00, Seattle; branch `claude/clear-first-minute`)

Roger, after the film of everything the person does: "你先全都放进去吧，然后给我推送一下，我自己去体验一下，然后再给你一份就是完整的体验报告" (put it all in, push it to me, I will try it myself and then give you a full report).

- **In:** `claude/instant-answer`, with the forty-three new actions, the look at whoever touches him, and the straight face. The whole Linux suite had run on that branch before (18:27: 4,022 tests, all passed), and the type check of every target without an error or a warning, the UI tests' ten known gaps in the stubs apart. What changes with this entry is papers only.
- **He asked first whether a widget can really be touched like this.** Yes: a widget may hold buttons and toggles that run code without opening the app; a toggle shows its new state at once, because the system draws both states ahead; and a
  touch always brings a new timeline ([Apple](https://developer.apple.com/documentation/widgetkit/adding-interactivity-to-widgets-and-live-activities), [WWDC23, session 10028](https://developer.apple.com/videos/play/wwdc2023/10028)). Taps
  only: no other control works there. **Not said by Apple, and so not known before a phone has shown it:** whether live timers go on counting in the state a touch brings. If they do not, he stands still or vanishes until the new timeline
  is there, and then answers all the same; the way back is one word (`DrawnFigureLife.Choice.looks`, [handoffs/living-widget.md](handoffs/living-widget.md)).
- **Left as it is, by his word:** the face looks a little askew in the yawn ("这种小细节就不用管了"; [working-with-roger.md](working-with-roger.md), "How Roger likes work done").
- **Next, on the Mac:** the round before an archive, the widget's simulator check, the Beta, and the full round after it ([handoffs/clear-first-minute.md](handoffs/clear-first-minute.md), its first lines). No Mac is within this session's reach: the main line does it.

## His face straight on a hill (28 December 2026, 17:05 to about 18:05, Seattle; branch `claude/coast-and-pages`)

Roger, back from the trip, asked to be shown what was done with the actions, and saw what nobody here had: where the widget's person turns his
face and waves, it is flat, and uphill and downhill the whole face is crooked. "你这一点要改一下。然后其他的精修的话先放着吧": change this, and leave every other
polish for later (D-UI-33).

- **Why it was so.** The widget's drawings stand on level ground and are laid on a hill by one transform. Since 4 December that was a shear of the whole picture, so the face
  leaned by the road's full 18 degrees. In profile it passed. The drawings themselves are straight, at every age, standing and seated.
- **What it is now** (SceneRendering 3.47.0, [handoffs/widget-animation.md](handoffs/widget-animation.md), "His face straight"): one projection in the shear's place (`SceneFigureBend`). His soles lie on
  the road as before; under his eyes the slope is gone. On the steepest road a standing face is at most 3.3 degrees off level and a seated one 6.3, where both were 18. No drawing, no font and no cost
  changed. The marks at a touch and the room he takes on the picture follow the new bend, and so do the tools that paint the widget off the phone.
- **Shown to Roger** at about 17:15: a film of everything the person does in the widget, 38 seconds, a page for each age, and the wave on the steepest road before and after.
- **Checked on Linux, on the change's own tree:** the whole suite (4,014 tests, all passed; six are new, for the bend itself, and the older ones ask it of every action at every place of every road), the type check of every target (no error, no warning; the UI tests only the stubs' known gaps) and the small checks. By eye: every action of all three ages, head by head, on the steepest road with the new bend. What the Mac-only picture tests will measure was worked out beforehand and holds: the widget's colours, and how far he is bent on each road. `check_scene_picture.py` still asked for the room over Home's foot card from before 26 December and had failed since; it has the app's own number now.
- **Not seen on a phone:** no transform over the moving timers has been, neither the old one nor this. If he is missing or black on a hill, the Internal build's "Widget clip (beta)" has "Slanted on a hill, as
  before", which brings the shear back ([field-validation.md](field-validation.md), item 84).

## Home is only the picture, and somebody lives in the widget (26 December 2026, 00:01 to about 08:29, Seattle; branch `claude/coast-and-pages`)

Roger, 26 December: nobody will use the focus button on Home, the sentence at its top is one thing too many, and the mark of Details needs
no word; "How do you feel" becomes a small icon that takes a note in one touch; the sun and the clouds stand out from the picture; the widget
must have no words at all, answer every touch, change over the day and look alive, like a pet on the desktop. The plan is
[plans/2026-12-26-picture-alone-and-living-widget.md](plans/2026-12-26-picture-alone-and-living-widget.md); the decisions are D-UI-30 (Home is the
picture), D-UI-31 (the widget is a picture with somebody alive in it) and D-UI-32 (the sky painted as the coast is).

- **Home** (`claude/quiet-home`, [handoffs/quiet-home.md](handoffs/quiet-home.md)): no button, sentence, card or word; the date, two marks and the
  grabber. He is larger. A touch on the pencil opens five faces, and one more touch keeps the note and closes them. The focus timer is the last row of Details.
- **The sky** (`claude/soft-sky`, [handoffs/soft-sky.md](handoffs/soft-sky.md)): sun, cloud, rain cloud, rain and moon painted again by our own code
  (`tools/watercolor-art/build_sky_pieces.py`), in every build.
- **Both joined here** as `72d63c90` (SceneRendering 3.45.0): 896 tests in 145 suites pass on Linux, the types of the app and the widget hold in four builds, every
  word on the coast keeps 4.5:1 and no picture of the coast shows its edge. [Eight screens on one sheet](reviews/media/2026-12-26-picture-alone/screens.jpg).
- **The widget** (`claude/living-widget`, [handoffs/living-widget.md](handoffs/living-widget.md); SceneRendering 3.46.0): no word in any state and a larger person, who lives there. A clip of any length up to a minute now costs the same 60 texts,
  so his day is laid from one table (`tools/widget-bake/drawn-minutes/life.json`): he walks, stops and looks, stretches, sits from 20:00, sleeps until the morning, with something new about every quarter of an hour. A touch gets three pencil
  strokes at once and an answer at the next join of his walk, touches in a row get other ones. The timeline never waits for the app and goes on with the picture on the screen. 154 fonts, 10.51 MB (415 and 20.13 before). The widget with words of 25 December, its
  link into a page and the motion test are gone.
- **New drawings** (`claude/living-actions`; 43 packs, 11.60 of the 40 US dollars Roger allowed): shown to him as a film at about 04:50, with the question whether they may go into the app. Built in and checked on a branch of their own,
  `claude/living-actions-in`: 200 fonts, 27.32 MB, under a cap raised to 30 on purpose. In since 28 December 2026, about 18:50.
- **He looks at you the moment a finger touches him** (`claude/instant-answer`, on top of those actions; finished about 11:30): the toggle's drawn second state shows him with his head turned to you, his legs going on by the clock, before any new timeline
  is there; then he waves, laughs, does his trick or has had enough. Which comes first goes round (a wave, a laugh, a wave, his trick), so that he does not greet you the same way twice running; in the film it is always the wave, and Roger is told so. Forty-two packs put together from the drawings there were, nothing bought; 245 fonts, 29.97 MB. The timeline that answers goes on from the very picture the finger brought: in thirty
  simulated days on a slow phone none of 828 touches makes him jump, where a rule less had 44 of 825. The film went to Roger at about 09:45; in since 28 December 2026, about 18:50, with the actions.
- **The path that moves back behind the widget's person** is proved and not built in ([handoffs/coast-widget.md](handoffs/coast-widget.md)): it costs as much again as he does, and a phone has to show first what the living widget costs. Asked of Roger, with the advice to
  put it in once that is known.
- **An independent review of the living widget** ([reviews/2026-12-26-living-widget.md](reviews/2026-12-26-living-widget.md)): weeks of a Home Screen, some 9,000 timelines, run through its real sources by a reader who had built none of it. No way for it to
  go black, empty or frozen; seven faults, all mended on `claude/widget-mends`. The worst: most answers to a touch began before the phone could have drawn them, and where the system came late the evening never came. An ordinary timeline of the grown-up has 22
  entries now (12 before) and one that answers a touch is a third lighter than before. The coast's pictures stay decoded in one light only (`SceneCoast.load(keepsOneLight:)`), so more entries do not mean more pictures at once; the Mac's memory line says whether that holds.
- **Words.** The widget's English in the gallery and on Details' card no longer calls the person "him". Settings speaks of the focus timer's "Focus" stretch where it spoke of reading. The launch papers and the shot list are rewritten around the widget: the first video begins with a finger on him.
- **Checked on Linux:** the whole suite, 4,008 tests: 4,007 passed in one run, and the one that did not is a time measurement of the rig's player that lost to four heavy jobs beside it and passed three times by itself; every target type-checked against the stub SDKs, the app's and the widget's among them; strings, the coast's, the sky's and the widget's art, ink on every light, the bake's own tests. The links that `repo_check.py` calls missing lead into folders this
  checkout leaves out.
- **Nothing of this has run on a Mac or on a phone.** Next: the Mac round on `claude/clear-first-minute`, then a Beta for Roger's phone.

## Home as clear as it was, and pages in plain words first (25 December 2026, 19:16 to about 23:55, Seattle; branch `claude/coast-and-pages`)

**Roger, 19:16:** the three buttons Rested, Usual and Worn out are not needed; Home has to stay as clear as it was; what opens after a tap has to be easy to read, in plain words, with the scientific numbers only for whoever looks further ("然后复杂的信息除非用户想看，不然的话大多数时候是放在最后优先级的"). Decisions D-UI-28 (amended) and D-UI-29 in [ui-design-decisions.md](specs/ui-design-decisions.md); the plan's sections 4.5 and 8 say
how, and win over what the plan said before.

- **Taken back from the clarity pass of 24 December:** the three choices, the row of three cells over the buttons, the line under the headline, the answer in the headline with its second touch. A touch on the road, the sky or the person opens its page.
  "How it works" in Settings keeps the three days.
- **The pages:** picture, one sentence, one line, what to do today, at most one picture-like card. Every ms, bpm, per cent, range and chart is behind one closed row, "See the numbers".
- **The sample page** Roger can tap shows both since 19:38, with pictures of before and after. Six AI-played first-time readers in two rounds; what they stumbled over is changed (the plan's 4.5). One question for Roger: "You may feel old today" or "tired".
- **Built by four lanes and joined on the night of the 25th.** Each has its note: [coast-home.md](handoffs/coast-home.md) (Home as it was, one touch opens a page), [coast-scene.md](handoffs/coast-scene.md) (the coast on Home and at the
  head of the pages, moved by the step), [coast-pages.md](handoffs/coast-pages.md) (the pages, the cards in Details), [coast-widget.md](handoffs/coast-widget.md) (the coast behind the moving widget's person). Two readers who had built none of it found 23 faults in the
  joined tree, all mended: [reviews/2026-12-26-coast-and-pages.md](reviews/2026-12-26-coast-and-pages.md). The worst: Home said "You may feel old today" while the pages asked for a hard workout.
- **The end of a focus session** (`claude/coast-focus-end`, FocusSession 3.3.0): "You focused for 1h 35m" on the sheet, the Lock Screen and in the Shortcuts reply, in place of "Focused 1h 35m, HR a bit high, fast drop after walks"; the measured numbers are behind
  "See the numbers" on the sheet, and stored as before.
- **The pages are in here** since about 21:20 (`claude/coast-pages` at `bf9198ce`), with the coast at their top and the words of a third reading: two new AI-played readers, one of them with English as a second language, read every page in every
  state. What they stumbled over is changed (the plan's 4.6): "what's normal for you" for "your usual", a sentence of its own for each cause of a missing reading, a reason beside an easy day after good news, the walk's added steps for a
  new total. 167 tests of the pages, the words and the catalogue pass on Linux.
- **The moving widget** speaks the pages' words after a touch: on an easy day after a hard week "Your body needs more rest" (very low: "Your body needs a real rest") in place of "Recovery 12% below usual", whatever the number; no
  per cent is left on the Home Screen. Its lengths of time read "5h 50m", "7h 5m", "7h", as the pages' will.

## The coast that moves with his steps, and pages that answer first: Roger's yes (25 December 2026, 18:09 to about 19:20, Seattle; branch `claude/coast-and-pages`)

**Why.** Roger, about 18:09, on the sample page: what he wants changed is how well people understand after they tap into the UI, not Home; and the refined background he had made before, which moves
backward so that the person does not walk on the spot, belongs in the app in place of the bare one: "你去 GitHub 找一下，就是不要把我以前其他 agent 更新的全都忽略了".

**Found.** The coast is on `codex/recommended-coastal-walk` (`422abec0`, `a07aa0f2`, 14 December). The videos he approved on 15 December showed the new people on it; only the people went into the app, because
the lead session of 16 December answered "in place, no scrolling road" for him. Every branch on GitHub was then read against the work branch, the `codex/` one included: the table is in
[handoffs/coast-and-pages.md](handoffs/coast-and-pages.md). Besides the coast, only a clean-up nobody sees (`claude/relaxed-curie-o7ykir`) and the paywall (kept apart on purpose) are not in the app.

**Done, 19:20.**
- The sample page and a one-minute video show the coast moving with the steps of all three ages, and Recovery, Energy and You today rebuilt so that they answer first. AI-played first-time readers, three to a version: from
  the old Recovery page nobody could say what to do today, from the new one everybody could.
- **Roger said yes at about 19:12: "海边和新页面放进 app"**, the AI-made distance included. Decisions D-UI-27 and D-UI-28 in [ui-design-decisions.md](specs/ui-design-decisions.md); the papers that said he walks in place are
  corrected.
- The specification, [plans/2026-12-25-coast-and-pages.md](plans/2026-12-25-coast-and-pages.md), with the sample's pictures and code in [specs/ui-mocks/coast/](specs/ui-mocks/coast/README.md).

**Built** the same evening: the entry above. The Home Screen widget has the coast as a still picture.

## A clear first minute: why new users do not understand the app, and the plan (24 December 2026, 22:30 to about 23:59, Seattle; branch `claude/clear-first-minute`)

**Why.** Roger, about 22:30: people open the app and do not understand what it is about, the explanations are "沉浸在自己的世界里", the widget walks a moment and stops,
some things are needlessly hidden, and body age is too cautious. He asked for a swarm of experts to solve it, before the character animation, and wants
something he can show from about 15 January 2027.

**Done, documents and two small seams only.**
- Three simulated first-time users answered ten questions from pictures of today's screens
  ([research/2026-12-24-first-time-user-test.md](research/2026-12-24-first-time-user-test.md)): the sky is taken for the weather, the hill for scenery, the widget for a
  sticker. Eight experts proposed, four reviewers argued, one design lead decided: [the plan](plans/2026-12-24-clear-first-minute.md), decision D-UI-25.
- The fitness reference for the new body-age formula was read twice from the paper's official copy
  ([research/2026-12-24-fitness-reference-check.md](research/2026-12-24-fitness-reference-check.md)); the simulations behind it are in `tools/age-sim/`.
- `AccessibilityID` has the identifiers the lanes need, and the type-check stubs have a `Toggle` that performs an intent. Nothing on screen changes.
- Baseline on `e3243a37`: the app's type-check on Linux is clean in every configuration (22 minutes).

**Found on the way** (each is a fix in the plan): "Not now" for Apple Health is asked again at once (`completeOnboarding()` calls `appBecameActive()`); the steps page shows
two totals for the same moment; the figure is painted at 70% for nearly everyone, because its fade follows the width of the body-age range; the App Store build still
draws the classic Home without the moving widget, so a stranger cannot install what a video shows.

**The first pictures, and what Roger said (24 December, about 23:30).** A tappable web preview with the app's own art went to him (first screen, Home, body age, the
widget; a second first-time-user test on its pictures: every answer about the picture went up, the widget from 2–3 to 7 of 10). He asked for two things: the hill is one
straight line from the left edge to the right edge (D-UI-26, plan 3.11), and English is the main language. Both are in the preview since about midnight; the
app's own hill came with lane H, below.

**On the integration branch (25 December; all eight lanes are in since about 06:00):**
- SceneEngine 3.15.0: the figure is never painted pale; the picture carries the reason of the day's age, so the widget can answer a tap.
- Lane A, done ([note](reviews/2026-12-25-clear-body-age.md)): body age is one number and one sentence in every place, without the veil, the range, "on par" and
  the calibration checks; without a number it says what it takes; one switch in Settings.
- "How do you feel?" in five plain faces (all three testers took the five small hikers for other people).
- Lane G, done ([note](reviews/2026-12-25-clear-launch.md)): the [launch kit](release/launch-kit.md), the videos' [shot list](release/launch-shot-list.md), the
  [public-test plan](release/public-test.md), and the store, support and tester pages in the new words.
- The room for the widgets' line of words; the seam for the sample day.
- Lane H, done ([note](reviews/2026-12-25-clear-slope.md), with a picture of before and now): the hill is one straight line from the left edge to the right edge in
  every picture of the app, the widgets and the Lock Screen (D-UI-26, SceneRendering 3.41.0). He stands where he stood; the sky's piece keeps clear of the line. The small widget's sun is smaller
  (41 pt across, 50 before): the app probe had found the running grown-up touching it. The probe's full check passes now, and two tests hold the distance.
- Lane C, done ([note](reviews/2026-12-25-clear-home.md)): the scene Home answers. The foot card has a key row (Energy now, 7-night recovery, and the
  person with last night), each cell a piece of the picture; a touch on a cell, the sky, the hill or the person puts its answer in the headline's place with the number behind it, and a second touch
  opens the page. "Swipe up for the Notebook" is gone, the header's button says "Details". `longroad://scene?answer=recovery` opens Home on an answer, for the widget. Its UI tests
  (`HomeAnswersTests`) are written and type-checked; they run on the Mac.
- Lane B, done ([note](reviews/2026-12-25-clear-age-engine.md)): AgeEngine 3.8.0, the less cautious body-age formula, preregistered before its code, and the rule for
  when there is a number (7 nights and one cardio fitness reading; none without one). Roger's yes came on 25 December (below); the note has his two tables and the way
  back. Lane B checked it with 1,617 tests; on a Mac it has not run yet.
- Lane D, done ([note](reviews/2026-12-25-clear-first-launch.md)): a fresh install of a test build opens on the painted picture itself, on a sample day. Rested, Usual
  and Worn out each turn the hill, the sky and the person at once. "Use my data" asks for Health; "Look around first" asks for nothing, that day or later. The same page stands
  on Home until the person's own first picture, with one honest line about when that comes, and behind "How it works" in Settings. The public build keeps its present first
  run. Its UI tests (`SampleDayTests`) are written and type-checked; they run on the Mac.
- Lane E, done ([note](reviews/2026-12-25-clear-widget.md), with two pictures to show a person): the moving widget says one line and answers a touch (plan 3.13), and he walks
  through the day instead of stopping after a moment. The words read the picture and nothing else; no new timer, font or picture. SceneEngine 3.15.0 carries the numbers
  they say. The simulator check touches the words by itself (step 3c). For the day something does not hold on a phone there are three steps back, the last a build
  whose widget does not move (`LONGROAD_STILL_WIDGET`).
- Lane F, done ([note](reviews/2026-12-25-clear-words.md)): Details (the Notebook until now), its pages, focus and "How do you feel?" in the words Home uses, one name per
  reading on every surface, each page with the person's number beside their usual. A focus session on the scene Home speaks from the headline and has no card over the picture.
  Tests keep the retired words out of the app's English and hold Home, Details, the pages and the widget to one another. A tap on a day's head in Details' week says why he looked so,
  and a card there shows how to put the picture on the Home Screen.
- The sentence for a missing cardio fitness reading says where a reading comes from and tells nobody to walk, because it also meets people who use a wheelchair. Open for later:
  the day's advice still says "walk" and "steps" to them, as it always has.
- The page that explains the method (`MethodsContent`) opens in Home's words: the hill is your recovery over seven nights, the sky your energy, the person you. It
  still said a figure on a hillside, resistance, and that a strained morning is never drawn, although such a morning can draw you old. `opensInHomesWords` holds the text to
  the engines' own numbers and keeps the retired names out of every section. The page's text and its tests now run on Linux too.
- **Four independent reviews (about 08:45 to 09:10)**, by readers who had not built any of it: the first launch and what is stored, Home and Details, the widget,
  body age. What a person must never be told, and the rules that came out of it, are plan section 3.14 (D-UI-25, item 6). Body age, mended first: the number stands
  under its week ("Week of Dec 21") instead of a Monday on which nothing was worked out; the first week of a new formula says why the number may have jumped; somebody
  without a birthday or a sex in Health is asked for them, where the public build asked for a week of nights for ever; the public build's two first-days timelines have
  body age after a week of nights; lane B's way back names three passages of Methods that a revert brings back without a conflict.
- **The rest of what they found, mended by the lanes that built it** (each finding read against the code first, and a commit of its own; the notes have the lists):
  - *What was untrue.* After a night without the watch, the night before it was drawn and told as last night's: a settled night is "last night" for twenty hours now
    (`AppCore.LastNight`), and after that nothing speaks of it. The walk's sum on Home was an ordinary day's, not today's. In the evening the widget could name a time that had passed.
    People without a WHOOP read "Awaiting WHOOP score". Over somebody who sat and read, the widget said "Take a 25-min walk".
  - *What was silent.* On a day without advice (most days of the first six weeks) Home had no word at all; now the person says it, else the sky, else the hill. A dashed road says which of three
    things it is. VoiceOver heard only the widget's first line, never the answer.
  - *What Health was asked for.* After "Delete all data" an unlock on the first screen read and stored the person's nights before anything was answered; nothing is read before
    the answer now, by any way in (`HealthConsentGuardTests` holds it at the source). Whoever refused at first and allowed later never got the ninety days of history, because
    HealthKit answers a refusal like an empty record. Apple's sheet swiped away left "Drawing your own day now" standing until the next launch.
  - *One rule for a time that is estimated:* the quarter hour it falls on, or the next one, on every surface. Home had the nearest one, so it could say "until about 2:45 PM" where the widget said
    "until 3 PM". And one half hour for "as usual": hours stand for "slept less" only beyond it, on Home and in Details as on the widget.
- One rule each for two numbers that Home and the widget both print (from lane E): the week's recovery beside the usual
  (`ReadinessSummary.shareOffUsual`) and the steps of a typical day (`TypicalSteps`).
- Checked on the joined tree before the last five lanes came in (`65fe5833`): the app's type-check clean in every configuration, 3,503 Linux tests with one failure,
  `DynamicTypeSourceGuardTests` on `SceneSampleChrome.swift` (lane C is mending it).

**Round three of the first-time-user test (25 December, about 00:15):** the hill, the sky and the person 7 to 9 of 10 (from 5 to 7), "What should I do today?" 8 to 9
(from 6), the widget 6 to 7 (from 2 to 3), "Start focus" 2 to 5: all three simulated users prefer "Focus 40 min" with a timer (Roger's yes came at 11:14 that day). What they stumbled over
is plan section 3.12. The preview page has all of it.

**Runs four to seven: the widget alone (25 December, until about 04:15).** The same three users, four versions of its words. What held: last night with its hours at
rest, and one touch that sets the person's own number beside their usual ("Slept 5 h 50, usually 7 h 36") and names the sun and the hill. Plan section 3.13 is the final
rule; the preview page, the launch papers and the widget itself (lane E) have its words.

**The last hours (25 December, 10:00 to 10:40).** The lanes' last fixes joined, and three small things found while the checks ran: the app's English says "traveling", as people in the United States
write it; Methods draws "an old person", as the page You today does; and the UI tests' old day sleeps 5 h 50, because hours near the usual stand under no answer any more. A later merge with
`claude/pricing-storekit` was rehearsed without merging anything: eleven files meet, each in one or two places (fourteen since the policy's new section; the hand-over names them).

**One real error, found by the last full check.** The app would not have built on the Mac in any configuration: the main actor handed `FirstDayPicture` a closure that Swift 6 does not let leave it
(`2b121a3c` mends it). The plain type-check does not see such an error, only the SIL pass of `tools/linux-check/app-typecheck/run-all.sh`, which the lanes had not run. That pass covers the Mac-only tests
as well now (`silcheck.sh tests`).

**Checked on Linux on the last sources (`2b121a3c`).** The full Linux tests: 3,887 in 577 suites, all pass (on the tree before that one signature; the 220 tests that read the sources, again after it). The
type-check of the app and the widget in four configurations, and of every Mac-only package and test: no error, no warning, the SIL pass included. The release harness's words: none in a build that must not
have them. The pictures' probe, the bake's 98 tests (six of them, for the older figure's bake, are skipped without its poses) and the other Python suites pass; every link leads somewhere in the repository; the string catalog agrees with the code. **Not run: anything on a Mac or on a phone.** The UI tests, the store, the app itself and the simulator check wait for the Mac round; the
hand-over says what it has to show.

**Roger's three answers (25 December, about 11:14: "三件事都按建议"), and what was done with them.**
1. **The new body-age formula stays** (AgeEngine 3.8.0). Nothing to build; the papers that called it open say so now.
2. **The focus button says "Focus 40 min" with a timer** where "Start focus" stood beside an open book. The minutes are the day's own (50, 40, 30 or 25), or the person's own from Settings; while a
   workout is recognised it says "Start focus". The widget's button keeps "Start focus", with the timer: it does not know the person's own times.
   - *Underneath:* the button names the length before it is pressed, so a session's first stretch now has the day's own length and is no longer drawn (Experiment 1.3.0, `rhythm-2x2-v2`). The later stretches
     and every walk are drawn as before.
   - *The price:* the comparison of reading lengths learns from the second stretch on, more slowly, and nothing from a person who only ever does one stretch.
   - *After a review:* a press hands over the minutes the button showed, so they hold when the morning's settlement turns the hill in between; the first session's line on changing lengths stands only
     where they change; Settings' walk-rhythm table shows a settled comparison's minutes, as the button does.
   - *Checked:* the stopping and answering simulations again on the new planner, preregistered in [the paper](plans/2026-12-25-focus-first-stretch.md) before they ran. 1,000 sequences on the whole grid:
     all five criteria hold (previews page, [section 45](replay-previews-linux.md)). The official numbers are the Mac's, still to be run.
     The whole tree again after the button and its review (`2d51aeb0`, until 12:58): 3,891 Linux tests in 577 suites pass; the app and the widget in four configurations, every Mac-only package
     and test, and the SIL pass without an error or a warning; no release word where it must not be; the Python suites pass, and the pictures' probe did on `a830b75b` (no drawing code has
     changed since). Nothing has run on a Mac or on a phone.
3. **A public TestFlight link, for at most 200 people.** [release/public-test.md](release/public-test.md) is brought up to the yes. The privacy policy has a new section, "Test Versions", in the app, in
   `docs/privacy-policy.md` and on the hosted page (since 17:04 that day; below). Two pages on one image service's terms were left to open by hand (to-do 17; read on 28 December, nothing against it).

**Next.**
1. The main line's Mac round on `claude/clear-first-minute`, by 27 or 28 December, and the first Beta on Roger's phone by 30 December
   ([the hand-over](handoffs/clear-first-minute.md)).
2. The public TestFlight link: its page, the notes for App Review and the group of at most 200 people are set up from [release/public-test.md](release/public-test.md) by 28 December, by the
   main line in App Store Connect. **The hosted privacy policy is the new one** since 25 December, 17:04, on Roger's word ("更新隐私网页"): `Roger1of1/longroad-privacy`, `aa8b602`. The page before it was
   the first one, of 23 October, and still said that the app reads blood pressure. The support page has never been put up there: it needs an address people may write to, which is Roger's to choose, and
   goes up with the build that shows its words. A test link does not need it, the App Store does. Until then the hosted policy leaves out the link to it, its only difference from
   `docs/privacy-site/index.html`.
3. Ten seconds with strangers on the phone on 5 or 6 January, the freeze on 8 January, the videos from 12 to 14 January.
4. After that, the character's own animation, from the drawings there are first.
Nothing is merged into the work branch or `main` before his yes.

## A Mac report that cannot be pushed is printed, and says why (19 December 2026, 03:00 to about 04:50, Seattle)

**Why.** The report tool of the entry below is owed its first run on Roger's Mac: the status line, which Roger will
run later ("晚点再跑", 01:08). The watch of the branch ended at 03:00 with no change, as expected at that hour. The
script was read once more for what that first run does when it goes wrong, and it said too little in four ways:
- A push that failed left two lines on the terminal and no report. "Paste the terminal's last screen" then handed
  over nothing, and the reason was a list of three guesses. The likeliest failure on that Mac is known: more than
  one GitHub account is signed in to `gh` ([working-with-roger.md](working-with-roger.md)), and a public repository
  fetches with any of them, so a wrong one shows only at the push.
- A remote that could not be asked stopped the script before the report was written.
- A mistake in the script that `set -u` stops, while the report is written, ended it with nothing on the terminal:
  errors went to `/dev/null` there.
- A tool of macOS that does not behave as Linux's left an empty line in the report and no word of why.

Each would have cost Roger one more paste and one more round of questions.

**What changed** (`tools/mac-report.sh`, its tests and the documents; no app, widget or package source, and none of
the three scripts that call it):
- **Printed instead.** A report that cannot be pushed is printed on the terminal between two rules, with the IDs
  taken out as in a pushed one. The last lines ask for that part to be pasted, the same ask whatever failed. A remote
  that cannot be asked no longer stops the report from being written.
- **The kind of the failure, in Roger's words.** Git's words are kept in a file and read for their kind. A login that
  may not push names its fix (`gh auth switch --user Roger1of1`). The other kinds: the network, a branch that moved
  at every try, a push the remote refuses, a branch or a repository the remote does not have, no committer identity.
- **Tries.** Three at most, as before. A failure that a second try cannot change is tried once, so Roger hears of it
  ten seconds sooner. A fetch the network fails is asked once more before the report is written.
- **A stop the script did not plan** (an unset variable, a signal) says what it was doing and what bash said last.
  While the report is written its errors go to a file, so the terminal's own error stream is kept under a number of
  its own for that part, and only for that part: the fetch and the push run without it, so a helper that git or ssh
  leaves running cannot hold it open.
- **When the IDs cannot be taken out** (`sed` itself fails), nothing of the report is shown or pushed. `sed`'s own
  complaint is shown, which names the pattern's line and not its words.
- **The report shows its own trouble.** What the Mac's tools write to their error stream while the report is
  gathered is a part of it ("What the Mac's tools complained of", eight lines at most, usually absent). A mistake
  inside a command substitution, which bash does not stop for, shows there too.
- **Bytes.** The script's tools run in the `C` locale. In a UTF-8 one macOS's `cut`, `sed` and `tr` stop at a line
  that is not UTF-8 ("Illegal byte sequence"), a build's log can hold one, and git's words must be English to be
  read. Logs are searched as text (`grep -a`): with one NUL in a log, grep said "binary file matches" in place of
  the verdict lines.

**Decided here.** Git's own words are still never put into a report. On the terminal only their kind is named. For a
failure of no known kind, git's first two lines are shown with every address taken out (a URL, anything with an
`@`): a terminal's text is pasted into this session, not published, and a password inside an address is the one
thing that must not be pasted.

**Checks, all on Linux.**
- **The tool's own tests** (`tools/mac-report/tests`): 60, of which 41 are the report's (13 of them new) and 19 the
  three callers'. They pass under bash 5.2 and under bash 3.2.57 (built here; the version macOS ships), each with
  Python 3.13 and with Python 3.9.
- **Faults put into the script one at a time**, each run against both test files:
  - A first list of 43, while the tests were being written: 39 caught. The four that were not: no `C` locale; the way
    out writing to the error stream of the moment; a URL shown for a failure of no known kind; the report kept after
    `sed` had failed. Each got a test, or a stronger one.
  - The list again on the final tests, 49 by then: 47 caught. Of the other two, one did not match the script's text
    (corrected and run again: caught). The other took out a line that emptied the file of git's words before a try.
    Every git command of a try writes that file anew, so no test could see the line: it was dead, and was taken out
    of the script.
  - After that: both test files again (both bash versions, both Pythons), and the corrected fault with the six around
    the push's tries: 7 of 7 caught.
- **The status line as Roger runs it** (`git show origin/…:tools/mac-report.sh | bash`), on a stand-in for the Mac as
  the night of 18 December left it: a clone at `cb9597f3`, a bare repository for the remote that held this script, an
  empty environment, bash 3.2.57, a Chinese locale named.
  - The push denied to another account: the report between the two rules, "试了 1 次", the `gh auth switch` line and
    the ask to paste; exit status 0; the remote unchanged.
  - The push allowed: the two lines of a report that went, one empty commit on the stand-in remote, the checkout
    untouched.
  - This was made before the dead line was taken out. The suite's own test of the piped form passed after it.
- `tools/linux-check/python-tests.sh`: every suite passed. `tools/check.sh` on the staged tree: all 7 steps passed
  (5 minutes).
- **GitHub**, on the pushed commit `e55c3dfe`: "Repository check" passed at 04:40 and "Tools and logic (Linux)" at
  04:46.
- **Not run:** the Swift package's tests and the app's type-check (no Swift file changed).

**Limits.**
- Nothing of the tool has run on a Mac yet; this entry changes that for none of it. `grep -a` and the `C` locale on
  macOS are from knowledge of its tools, not seen there. The report's "complained of" part is the net under that.
- The kinds are read from the English words git and GitHub print today. A wording that is not in the list falls to
  "a kind this script does not know", which shows it.

**Roger.** Told in a few lines when this was pushed (`e55c3dfe`, 04:39): nothing for him to do, the line to run is
the same, and what the terminal shows if the report cannot be pushed. The branch is looked at again in the morning (a
check-in set for 09:15), and nothing is asked of him before he has run the line.

## The Mac's steps report their own outcome (the night of 18 to 19 December 2026, 23:40 to about 00:50, Seattle)

**Why.** Of the Mac's steps only a round that reached its end pushed anything. The widget's simulator check, the
archive, and a round stopped in its first steps left their outcome on the terminal, and it reached this session when
Roger pasted it. On 17 and 18 December nothing was pasted: the record spoke of an archive that had never been made,
and Roger's two lines of that night ("我没看到检查，直接跳出来我装到test flight", "你直接跳出来，我找不到") were what that
looked like from his side (the entry below the next). He was told at 23:00 and 23:08 that those steps would report by
themselves ("以后不用你贴"). This is that.

**What was built** (tools and documents only; no app, widget or package source changed):
- `tools/mac-report.sh` writes a step's outcome and the Mac's state into the message of one empty commit and pushes
  it to the work branch. What it holds: the step, its exit status and how far it got; the checkout (branch, head,
  commit count, what is uncommitted, how it stands to the remote); a build that is running (the build lock's owner);
  macOS, Xcode and the room on both disks; the newest four Longroad archives with the names of their `Info.plist`
  keys and any distribution record; the step's own log folder, and the log root's newest folders with the newest
  simulator check's verdict lines and the newest archive attempt's outcome.
- The commit is made on the remote branch's head with git's plumbing (`commit-tree`, then a push of that commit,
  never forced, tried three times). The Mac's checkout, index and local branch are never touched, so a report cannot
  dirty the tree an archive is built from and cannot conflict. It refuses `main` and a detached head.
- The three scripts call it from a trap set on their first lines, so every way out is covered, a refused argument
  and ^C included: `tools/widget-sim-check.sh` and `tools/testflight-upload.sh` always, `tools/mac-close-out.sh`
  only when its result commit was not pushed. The step's exit status is never changed. A report that cannot be made
  or pushed prints one line that asks for the terminal to be pasted, as before.
- One line gives the Mac's state with no step and no pull. It runs the remote branch's copy of the script, so it works
  on a checkout that is behind, not clean, or from before this change:
  `cd ~/Longroad && git fetch origin && git show origin/claude/sleepy-meitner-fcf9up:tools/mac-report.sh | bash`
- The rules for the next session are in [working-with-roger.md](working-with-roger.md) ("The Mac's steps report their
  own outcome") and the tool's page in [tools/README.md](../tools/README.md).

**Decided here, for Roger to overrule** (Owner to-dos, item 19). The repository is public, and a report is a commit
message on it, as a round's result has always been. So a report is held to a stricter rule than a round's result:
- taken out of every line: the team ID (the environment, `~/.config/longroad/asc.env`, the signing certificate), the
  App Store Connect key and issuer IDs, signing identities, e-mail addresses, the home folder's name, UUIDs, device
  identifiers, a key file's name;
- in an archive's distribution record, the value of a key that names a person, an account, a team, an identifier or
  a signing item is not shown;
- a path the Mac's head does not hold (untracked, or new in the index) is Roger's own file name until he commits it:
  the report gives its nearest tracked folder and its kind ("?? in docs/ui-screenshots/: .png (3)"), never its name;
- git's own error text, which can hold a remote's address, is never printed; no key file is read.

**Checks, all on Linux** (stand-ins for the Mac's tools, a bare repository for the remote):
- `tools/mac-report/tests/test_mac_report.py`, 28 tests: the commit and what it leaves alone; ahead and behind; the
  pipe form on a checkout that is behind and not clean; a push that loses a race, made again and never forced; the
  archives and their records; the log root; a log whose tail is not text (a NUL, a colour code, bytes that are not
  UTF-8); nothing secret going out, by each of the four sources of the IDs; new paths never named; and every way a
  report is not made (`main`, no remote, a remote that cannot be reached, a push refused three times, not a Mac).
- `tools/mac-report/tests/test_callers.py`, 19 tests: the three scripts with the report in place. A round given an
  unknown argument, stopped by the lock, the Swift version, a checkout that is not clean, the disk's room; a round
  that pushes its result leaves no report; one whose push is refused says its result stays on the Mac. An archive
  stopped before it builds, one that fails (its errors shown, the team removed), one the harness refuses, one that
  ends with the Organizer open and its row. A simulator check that passes, fails, or stops at a step.
- Both files pass on bash 5 and on bash 3.2.57, the version macOS ships (built here from source), and `bash -n` of
  the four scripts is clean on both.
- Mutations: 26 deliberate faults, one changed line each, in the report tool (18) and its callers (8): the push
  forced; the commit made on the local tree; one attempt only; `main` allowed; git's errors shown; each redaction
  left out in turn; a new path named; the control bytes kept; a trap removed; the exit status changed; the verdict
  not passed on. 25 failed at least one test. One did not: the upload script's own passing of the team and key IDs
  to the report, because the report finds them from the same sources itself. It is kept as a second guard.
- `tools/check.sh` on the staged tree, at about 00:30 on 19 December: all seven steps passed (the repository's
  hygiene: 7,651 files, no finding; the string catalog; the icons; the figure's intake; the drawn Home's 28 clips;
  the Python tools' tests on the pinned imaging versions and again on Python 3.9, the new suite's 46 tests in each).
  `tools/linux-check/python-tests.sh` with bash 3.2.57 as the shell: every suite passed (the widget bake's skipped,
  that Python having no fontTools). The first run of `tools/check.sh` that night had failed on one finding, the new
  tool missing from the tools' index; its row is in this commit.
- Pushed as `4779cbae` at 00:33 on 19 December. On GitHub "Repository check" passed on it (00:32 to 00:33), and
  "Tools and logic (Linux)" passed (00:33 to 00:40): its log shows the new suite's 46 tests run twice, on the pinned
  imaging versions and on Python 3.9, on a machine that is not this one.
- A second commit that night, after reading the script once more for what could make a step wait at its end: a
  remote reached over ssh asks for a passphrase at the terminal, past git's own switch, and a report that waited
  would keep its step and the build lock alive. The report's fetch and push now run ssh in batch mode, unless the
  Mac names an ssh command of its own (one more test, 47 in all; the fault of leaving it out fails it). The suite
  passed again on Python 3.9 with bash 5 and with bash 3.2.57, and the repository check is clean. Pushed as
  `e290a2c9` at 00:43; on GitHub "Repository check" (00:43 to 00:44) and "Tools and logic (Linux)" (00:43 to 00:51)
  passed on it.
- The status line, tried as Roger would run it, on a stand-in for the Mac as that night left it: a checkout of the
  real repository at `cb9597f3` (commit count 2343, no `tools/mac-report.sh` in it), a bare remote at `e290a2c9`,
  bash 3.2.57, an environment with nothing set, stand-ins for the Mac's tools and a made-up archive folder and log
  root. The line fetched, ran the remote's copy from the pipe and pushed one empty commit to the stand-in remote:
  "this checkout is 0 ahead and 3 behind", no uncommitted change, both archives, the simulator check's verdict
  lines and the archive attempt's outcome. The checkout was as before. The real remote was not touched.
- Not run: the Swift package's tests and the app's type-check. No Swift file changed; the one Swift test that reads
  a Mac script (`BuildVariantGuardTests`, the round's call of the release harness) looks for a line that is still
  there.

**Limits, and what is owed.**
- Nothing here has run on a Mac. The shell is covered (bash 3.2.57); macOS's own `sed`, `df`, `ps`, `date` and `ls`
  are not, and the script keeps to options both families have. The tests run in a Mac round too
  (`tools/linux-check/python-tests.sh`): a failure there shows as lines in the round's result and does not change
  its exit status.
- What Xcode writes into an archive's `Info.plist` when it is uploaded, and the layout PlistBuddy prints, are from
  memory. That is why a report lists the keys' names, and says "no distribution record", never "not uploaded".
- An upload made by hand in the Organizer comes after the upload script has ended: its report cannot see it. The
  next report shows the archive's record, if Xcode leaves one. Seeing an upload by itself is built only after a
  first real report (Next steps, item 12).
- A report commit counts in the commit count, so the build number of the next archive is higher than the head
  before it would give.

**The archive of the night of 18 December: still not known.** That night's copy of the upload script pushes
nothing, so nothing from the Mac was expected on the branch after the round's result (23:35), and nothing came; no
paste or word has come either. The status line above is the one action that shows it. This push cannot change that
archive: the round had ended, and the upload script does not pull.

**Told to Roger** at about 00:55, in a few lines: the steps report by themselves from the next command on; the
repository is public, and what a report never holds; the sentence of 23:08 that spoke of a build "uploaded tonight"
had no evidence behind it; the one line to run when convenient, which is also this tool's first run on a Mac. Asked
whether to run it then, he answered at about 01:08: "晚点再跑". Nothing else is owed from him until then.

## The shipping builds and the release harness pass on a Mac (18 December 2026, 23:09 to 23:35, Seattle)

**What ran.** The first half of the command Roger started at 23:09 (the entry below): `tools/mac-close-out.sh
--with-app --skip-tests --skip-replay`. It pulled `b27a6b32` (the push of 23:20 came after its pull), built, and
pushed its result at 23:35 as `cb9597f3`, which the round rebased over that push (`f3575eac`, documents only).

**What it shows** (macOS 15.7.7, Xcode 26.3):
- Debug, Release, Internal and Beta: each `BUILD SUCCEEDED`, 0 warnings.
- The release harness: clean in Release, Internal and Beta (exit status 0).
  - Release: 46 needles absent, the privacy manifests complete, no drawn-figure file and no drawn Home file.
  - Internal: 30 needles absent. The widget carries `drawn-loops.json` with its 415 fonts, each registered, and
    `drawn-figure.json` with its 6 drawings; the app carries the 415 fonts and `drawn-home.json` with its 28 frames.
  - Beta: 32 needles absent, the motion test's two among them (`MotionTestWidget`, `(MVP)`). It is the first Beta
    searched for them on a Mac, and it agrees with the search of the object code on Linux that evening. The same
    drawn files as Internal.
- No test ran (`--skip-tests`). The shipped sources (`App/`, `Widget/`, `Sources/`, `project.yml`) are those the
  round of that afternoon tested at `90bf4a71`. Changed since, outside the documents: one test file
  (`BuildVariantGuardTests.swift`, run on Linux), the Linux search of the needles, and the round's own script, which
  now says when the shipping builds were left out.

**With it, the Mac's checks of the head's two gallery changes are done,** short of a merge round: the package tests
and the Debug build (14:44), the widget's simulator check (15:17, passed), the three shipping builds and the harness
(23:35). A merge into `main` still needs a full round on its final head and Roger's approval.

**What follows by itself.** The command's second half, `tools/testflight-upload.sh`, on the Mac's head `cb9597f3`
(commit count 2343): the Beta that head makes is 1.0.0 (2343.2). Roger was told at about 23:37, in a few lines: the
result is good; the archive takes about ten minutes and opens the Organizer at the new build; then Distribute App,
TestFlight Internal Only, Distribute; then paste the terminal's last lines. **Not known:** that the archive was
made, that the Organizer opened, that anything was uploaded. The archive pushes nothing: until Roger's paste or
word, the record says "not known" (the rule of that night, [working-with-roger.md](working-with-roger.md)).

**Also on record:** GitHub's "Repository check" passed on `f3575eac` (23:20 to 23:21) and on `cb9597f3` (23:35 to
23:36).

## No archive since 7 December: the record corrected; the simulator check passed twice (18 December 2026, 22:51 to about 23:40, Seattle)

**What Roger wrote, and how it was read.** At 22:32 he had been asked for the simulator check's last line. 22:51:
"我没看到检查，直接跳出来我装到test flight". 22:54: "你直接跳出来，我找不到". Both were read as a report (a window came
up and he uploaded a build), and he was asked twice which build. They read at least as well as a request: he saw no
check, so pop the upload window up and he puts the build on TestFlight; pop it up, because he cannot find it. No
upload of that night is in evidence, and none is recorded.

**What his Mac showed** (his pastes of two read-only lines, 22:57 and 23:01; the Mac is not connected to this session):

- The archive folder's two newest: `Longroad Beta 1.0.0 (2316.2) 9d384bfa` (7 December) and `Longroad Beta 1.0.0
  (2290.2) 0db3657b` (3 December). Nothing from 17 or 18 December.
- The log folder: the newest two upload folders are of 7 December (`9d384bfa`, 07:25) and 3 December (`0db3657b`);
  the simulator checks of 18 December (`c806f1c8`, from 15:17) and 17 December (`4f3792f8`, from 12:59) are there.
  `tools/testflight-upload.sh` did not get as far as its log folder on 17 or 18 December. The paste's first lines (the
  Mac's head, its tree, the room on its disk) were cut off and are not known.
- **The simulator check passed both times.** Its own lines:
  - `c806f1c8` (both gallery changes): "CHECK PASSED: motion-test, prototype: each moves, changes action and shows
    the figure in every screenshot"; "VERDICT widget prototype at (26, 89) 164 x 164 pt: 46 distinct picture(s), 47
    change(s): MOVES; 4 change(s) of action: CHANGES ACTION (figure 19-37 pt wide, 59-74 pt high; changes at [3.74,
    6.34, 6.85, 7.89] s); 0 blank screenshot(s)"; "FIRST FRAMES CLEAN: every widget's first settled picture came
    within the film and stayed"; "MEMORY OK: the widget extension's peak 54.9 MB, steady 46.1 MB (budget 58 MB)".
  - `4f3792f8`: "CHECK PASSED" in the same words; 41 distinct pictures, 47 changes, 3 changes of action at [2.03,
    5.16, 8.22] s, no blank screenshot; first frames clean; peak 55.6 MB, steady 46.5 MB.

  The check of 18 December is the first whose UI test looked for the drawn widget under "Hillside Walker"
  (`6f278c77`): it placed it and filmed it moving. What the morning's entry feared, SpringBoard showing that name
  another way, did not happen.

**The mistake.** This page, the task list and the messages to Roger spoke of "Beta 2332.2, archived from `4f3792f8`
on 17 December" as a fact, and the entry below built its argument on it. Nothing ever showed that archive. What
there was: Roger's "做好了就推testflight，现在在跑" (17 December, 13:00: what he meant to do), the number this session
worked out for the build that head would make, and his "2332.2 还没传" (18 December, 14:46), which repeated the
number he had been given and was read as "archived, not uploaded". So:

- the afternoon's chain of 18 December did run to its end: the round green (`c806f1c8`), then the simulator check,
  passed;
- the line that builds Release, Internal and Beta, runs the harness and archives (given at about 15:40) came to no
  result: no result commit after `c806f1c8`, no upload folder, no new archive. Most likely it was never started: he
  had not seen the check end ("我没看到检查"). A round stopped in its first steps (the build lock, a tree that is not
  clean, the T7's volume, the disk's room) would leave no trace either;
- 2316.2, the newest archive, is the head of the night of 6 December (`9d384bfa`, 23:48): no Three Ages v4, no
  widget fix of 7 December (committed at 10:57 that day, after the archive of 07:25), neither gallery change. Whether
  it was ever uploaded is not recorded ([release/builds.md](release/builds.md)).

**Corrected in place:** the current state (the TestFlight bullet, "Checks", the widgets, Three Ages v4), Next steps
item 3, the line in the entry below ("The risk") and the line of the afternoon's entry; the entry of 17 December
that first named the number has a note; [release/builds.md](release/builds.md) names the two archives.

**So that it does not happen again.**

- [working-with-roger.md](working-with-roger.md), "The Mac rounds": a step on the Mac is a fact only with evidence (a
  commit on the branch, Roger's paste, a file he sent); without it the record and the messages say "not known". And
  "Talking to Roger": a short line of his may be a request and not a report.
- The cause under it: the simulator check and the upload script push nothing, so their outcome reaches this session
  only when Roger pastes it, and on both days he had not seen it himself. A step that reports the Mac's state to the
  branch comes next (Next steps, item 12). It changes scripts the Mac runs, so it is pushed only when no command is
  running there.

**The command, given again at 23:08** (the line of 15:40; each flag read again in the script's usage, and its exit
rule: the round ends with status 1 only when Debug does not compile or its result cannot be pushed). Roger, 23:09:
"现在跑". The round's result commit comes to the branch; the archive ends with the Organizer open at the new build; he
uploads and pastes the terminal's last lines. The build's number is the commit count of the Mac's head then: 2342.2
if the round's result is the next commit, one more for each push from here before it.

**Checked once more before the command:** that the Beta's two needles cannot fire on a Mac for a reason Linux does
not see. Every line of the shipped sources that holds `MotionTestWidget` or `(MVP)`, outside the motion test's own
file, is a comment, but the bundle's registration (`Widget/LongroadWidgetBundle.swift`), which is under the flag. And
a file fenced out whole leaves no name in a build: `DrawnFigureDiagnostic.swift`, wholly under `LONGROAD_FREE`, has a
Release-only needle for a name, and the round of 17 December read "Release harness: clean (Release, Internal, Beta)".

**Also on record:** GitHub's "Repository check" passed on `b27a6b32`, the push of the entry below (22:30 to 22:31); no
other push workflow starts for its paths.

**Not known:** whether anything went to TestFlight that night; the room on the Mac's disk and the state of its
checkout before the command (the round checks both first and stops with a message).

## The release harness's needles searched on Linux, ahead of the archive (18 December 2026, 21:16 to about 22:40, Seattle)

No word from Roger and no result from his Mac since the afternoon: the branch did not move between 19:25 and 21:16, and
the Mac is not connected to this session (asked again at 21:17: no folder listed). The wait went to the step most
likely to cost him an evening.

- **The risk.** `tools/testflight-upload.sh` checks the archived app with the release harness, and a finding stops it
  with nothing uploaded. The harness has searched a Beta for needles of its own only since `2fe46b65` (17 December:
  `MotionTestWidget` and `(MVP)`), and no Mac has built a Beta since: the full round of 17 December ran on
  `9d93520a`, before it, and the round of 18 December built Debug alone. The archive Roger is about to make
  would be the first build those two needles are searched in. (Corrected later that night: this line said "Beta
  2332.2 was archived from `4f3792f8`, the commit before it". No such archive was ever made: the entry above.)
- **Searched by hand first (21:20 to about 21:30).** The App and the Widget were compiled to object code here, against the
  type-check's stub modules, without optimisation, under the conditions of Release, Internal and Beta, and the objects
  searched for the harness's three lists by its rule: none of 46 needles in Release, none of 30 in Internal, none of 32
  in Beta. The controls were found: Internal's widget holds both of the motion test's needles; Beta and Internal each
  hold the 12 Release-only needles that are code; the Debug App holds 28 of the 30 every-build needles (the other two
  are no code: below). Read beside it:
  - the motion test's whole file is under both flags, from its first line to its last;
  - a file compiled empty leaves no name in a bundle: `UITestComposition.swift` and `DrawnFigureDiagnostic.swift` are
    such files in Release, their names are needles, and the rounds have been clean;
  - no tracked file but the motion test's own, the tests, the tools and the documents holds either word, binary
    files included (`git grep`);
  - the two gallery commits changed the package every build links in comments only.
- **Kept as a step of the app's type-check:** `tools/linux-check/app-typecheck/needles.sh`, which `run-all.sh` runs
  after the SIL diagnostics (about two minutes: eight objects, the App and the Widget in the four configurations).
  - It reads the three lists from the harness itself, so a needle added there is searched here with no second list.
  - Each needle must also be found where its code is compiled in on purpose (the every-build ones in Debug, the
    Release-only ones in Beta and Internal, the motion test's in Internal). One found nowhere guards nothing: its word
    left the source, and the harness would pass a build that holds the code.
  - `BuildVariantGuardTests` compares the step's `-D` flags with project.yml's, as it does the type-check's.
  - The folder's README says how to read a finding and what the step does not search.
- **Tried on planted mistakes.** One run with three: `-D LONGROAD_MOTION_TEST` given to Beta's widget in the step, a
  line holding `"DVClock"` at the end of `Widget/SceneWidget.swift`, and a needle `ZZNoSuchNeedle` in the harness's
  Release-only list. Reported: 7 findings (`DVClock` in the widget of Release, Internal and Beta; `MotionTestWidget`
  and `(MVP)` in Beta's; the control for `ZZNoSuchNeedle` in Beta and in Internal), exit status 1; and the guard test
  failed on the flag ("needles.sh: LongroadWidget beta is compiled with …"). All three were taken out again.
  `needles.sh --self-test`, which puts objects in another configuration's place: 4 of 4 cases as expected.
- **Found on the way: a needle that cannot fire in an archive.** The harness describes `UITestComposition` as "the
  DEBUG composition's file and type", but the file declares `extension AppEnvironment` and no type of that name, and
  no source holds the word. The Mac can find it only where a build carries debug information, which an archive does
  not. Nothing is exposed: the same code is guarded by the needles beside it (`DVUITest`, `ScriptedPurchaseStore`,
  `UITestReadouts`). Left as it is tonight, the harness being a script Roger's Mac may be running (Next steps, item
  11).
- **What this does not show.** It is not the Mac's check. The packages' object code, the resources (the strings
  catalog, Info.plists, tables, fonts, drawings) and what Apple's toolchain puts in a bundle are not searched, and the
  harness's other parts (privacy manifests, the drawn figure's files) are not run. Release, Internal and Beta with zero
  warnings and the harness on them are still owed (Next steps, item 3).
- **Checks, on the final files:** `run-all.sh` from scratch with the new step, status 0 in 20 minutes 27 seconds (the App
  and the Widget in the four configurations with 0 errors and 0 warnings, the UI tests with their six known Linux-only
  errors, the needles with 0 findings); `needles.sh --self-test`, 4 of 4, and 1 of 4 with one object taken away (a
  missing object is reported, never read as clean); `tools/linux-check/run.sh`, 3,408 tests in 494 suites passed, the
  changed guard suite among them; `tools/check.sh`, all seven steps passed; the repository check again with the new
  file tracked, clean. GitHub's check on the push is in the entry above. No Mac has run any of it: the step is
  Linux's own, and the changed guard test runs on the Mac with the next round that runs the tests.
- **Why it is pushed while the Mac's command is owed.** A Linux-only script with its README, one line of the Linux
  run, one guard test and this page: nothing the Mac's command builds or runs. The round in that command has
  `--skip-tests`, so it compiles no test, and the archive builds none. A round that is running now rebases its result
  commit over this push.
- **Also on record:** GitHub's "Repository check" passed on `b668eb2d`, the push of the entry below (19:25 to 19:26).

## This page back to its last two weeks (18 December 2026, about 19:20 to 19:50, Seattle)

The Mac's next step waits on Roger (the entry below; by 19:16 no result had come and nothing had been pasted). Meanwhile
this page went back to its own rule: it held four weeks of entries, 3,749 lines.

- **Moved, verbatim:** the 51 entries from 21 November to 3 December 2026 (2,009 lines), from "The widget's idle
  cycles, composed from the same table" back to "The UI plan: Roger's twelve decisions, the lanes started", to
  [history/progress-2026-11-21-to-2026-12-03.md](history/progress-2026-11-21-to-2026-12-03.md). Their 29 relative links
  were rewritten for that folder; nothing else in them changed.
- **On this page:** the preface names the new file. Two places pointed at "entries below" that are no longer here, the
  reviewer's way in (current state) and Owner to-do 14, and now name the file. 24 entries stay, from the night of 4 to 5
  December on.
- **The index** ([README.md](README.md)) lists the new file. CLAUDE.md is unchanged: it names this page, whose preface
  names the history files.
- **Checked:** the moved text was compared with the page as it was, line by line: 2,008 lines, 29 of them different,
  each in a link's target alone; outside the moved block only the three places above changed. The repository check
  finds no broken link in the 218 Markdown files. No document links to a heading of this page, and no tool or test
  reads it.
- Documents only, so it was pushed while Roger's Mac may be running: a round pushes its result commit over it.

## The Mac round on the two gallery changes: the tests green, the shipping builds left out (18 December 2026, 14:44 to about 15:40, Seattle)

**Roger, about 14:44:** "Mac 开跑了". He started the line of that morning by hand: the round, then the widget's
simulator check. The cloud session's container restarted at 14:53; the wait for the result commit was armed again
(nothing else was lost).

**The round's result** came at 15:16 as `c806f1c8`, after 32 minutes, at `90bf4a71` (macOS 15.7.7, Xcode 26.3, 10
cores; no file in the commit, as no UI test ran):

- the compile step built the package with its tests, and the app and the widget for the simulator in Debug, 0 warnings;
- `swift test`, the fast suite: 5,554 tests in 848 suites passed in 1,116 s, 2 known issues, exit status 0. That is
  every `@Test` line in `Tests/` (5,554), two more than the round of 17 December: the guard of each gallery change
  (`2fe46b65`, `6f278c77`). So `BuildVariantGuardTests.hillsideWalkerSizesByBuild` and the suites only a Mac runs passed
  on a Mac;
- the Python tools' tests passed (the simulator check's 82 among them); the widget bake's were skipped as in every round.

**What it did not do: my mistake in the command.** The line given to Roger at 09:50 ran `tools/mac-close-out.sh
--skip-replay`. Release, Internal and Beta are built, and the release harness is run, only with `--with-app`, which
`--ui-tests` implies. I had taken `--ui-tests --slow` out of CLAUDE.md's command to make the round short, and went on
describing it as "the package tests, the four configurations with zero warnings, the release harness". That
description fits `--with-app --skip-replay`. So no round has built either gallery change in Release, Internal or Beta,
and the harness has not run on them. The result showed it in one place only: "App and widget: Debug: BUILD SUCCEEDED",
with no other configuration named.

**What covers the gap.**

- The widget's simulator check, chained after the round, started at 15:17: it builds Internal with the UI tests' target.
  Its verdict comes by Roger's paste. It also stands in for the check on `4f3792f8`, whose verdict was never reported.
- The archive builds Beta for the device and runs the harness on the archived app, so a Beta that holds the test widget
  is not uploaded.
- Still to run: Release, Internal and Beta for the simulator with their warning counts, and the harness on the three:
  `tools/mac-close-out.sh --with-app --skip-tests --skip-replay` (the tests are green on this head already). Release is
  what neither of the two steps above builds.

**So that it does not happen again.**

- `tools/mac-close-out.sh`: a round that builds no shipping variant now says so in its summary and its result commit
  ("Shipping builds: Release, Internal and Beta NOT built and the release harness check NOT run …"), unless it stopped
  after the compile step, which has its own line. Checked on Linux: `bash -n`, and the changed block run alone in three
  situations (no `--with-app`: the new line; stopped after the compile step: nothing added; `--with-app` with nothing
  built: the old words).
- [working-with-roger.md](working-with-roger.md), "The Mac rounds": the pitfall, and the shorter rounds listed by what
  each checks. Before a command goes to Roger, the script's usage is read for each flag left in and each one taken out.
- This page's current state, "Checks" and Next steps item 3 name the flags now.

**Roger, about 14:46:** "2332.2 还没传". Beta 1.0.0 (2332.2), from `4f3792f8`, never went up. As recommended to him at
09:50, it is skipped: his Mac is on the new head already, and one Beta goes out with everything since 2 December and
the gallery with one Hillside Walker. (Corrected on the night of 18 December: 2332.2 never went up because it was
never archived. The number was this session's, worked out from the commit count, and Roger's line repeated it; the
Mac's newest archive was 2316.2 of 7 December. The entry of that night.)

**Checks of this commit, on Linux:** `bash -n tools/mac-close-out.sh`; the changed block alone in the three situations
above; `tools/check.sh`, all seven steps passed (the Python tests that read the close-out script among them: the build
lock's, the build volume's, the Mac kept awake's). The one Swift guard that reads the script looks for its call of the
release harness, which is unchanged. No Mac has run the changed script.

**After the push** (`f0a0c5d6`, 15:27): GitHub's two push checks passed on it, "Repository check" in one minute and
"Tools and logic (Linux)" in five. The `pull_request` runs read "skipped", as on every push while draft PR #7 is open.

**The next line, given to Roger at about 15:40.** He pastes the simulator check's last lines when it ends; when the
last one reads `CHECK PASSED` he goes on with this, and with anything else he waits for a fix:

```sh
cd ~/Longroad && git fetch origin && git checkout claude/sleepy-meitner-fcf9up && git pull --rebase && LONGROAD_DERIVED_DATA="/Volumes/Longroad Build/DerivedData-LongroadCloseOut" LONGROAD_LOG_ROOT="/Volumes/Longroad Build/close-out-logs" caffeinate -i tools/mac-close-out.sh --with-app --skip-tests --skip-replay && LONGROAD_DERIVED_DATA="/Volumes/Longroad Build/DerivedData-LongroadCloseOut" LONGROAD_LOG_ROOT="/Volumes/Longroad Build/close-out-logs" caffeinate -i tools/testflight-upload.sh
```

- Each flag was read in the script's usage first (the rule above). `--with-app`: Release, Internal and Beta with their
  warning counts, then the harness on the ones that built. `--skip-tests`: no `swift test`, no package compile, no
  Python tests (all three ran green on this code in `c806f1c8`); the Debug build stays. Left out on purpose: the UI
  tests and the slow suite, which the round before a merge into `main` runs.
- The round's exit status is 0 unless Debug does not compile or the result cannot be pushed: a shipping build that
  fails, a warning or a harness finding is in its result commit only, and the archive starts all the same. That is
  safe for this Beta, because the archive builds Beta itself and stops on a finding in the archived app. The result
  commit is read as soon as it arrives (a wait for it runs in the cloud session), and Roger is told before he uploads
  if it shows anything.
- The archive stops with the Organizer open at the new build; Roger uploads it (Distribute App, TestFlight Internal
  Only) and pastes the row the script printed.

**Owed, in this order** (Next steps, item 3): the simulator check's verdict; the shipping builds and the harness; the
archive and Roger's upload; his look on the phone.

## One Hillside Walker on the test builds' Home Screen: the one that moves (18 December 2026, 08:35 to about 09:50, Seattle)

**Roger, about 08:35:** "只留会动的". It answers the question of the day before (about 13:20 on 17 December, after
"能不能把多余的widget删掉就只剩下成品"): which of the two widgets left in the Beta's gallery is the finished one, the still
Hillside Walker or the moving "Longroad — drawn figure (prototype)". He chose the recommended way, as it was put to him:
on the Home Screen only the moving one, named "山坡小人" without "（原型）"; the still one keeps only the Lock Screen's
sizes; the public build as it is.

**What a build offers now.**

- **Release:** the Hillside Walker, the painted scene, in all five sizes. Nothing changed.
- **Beta and Internal, the Home Screen and StandBy:** one "Hillside Walker" / "山坡小人", small and medium: the drawn
  figure that moves.
- **Beta and Internal, the Lock Screen:** the painted scene's Hillside Walker in its three sizes, as before.
- **Internal only:** "Longroad — motion test (MVP)" (17 December).

**How it is built: both widget kinds stay, a name and a list of sizes change.**

- **The drawn widget takes the Hillside Walker's name and description** in the gallery (`WidgetCopy.displayName`,
  `.description`). Its own name and sentence are deleted with the type that held them (`DrawnFigureCopy`); the motion
  test's words are a small type in the test's own file (`MotionTestCopy`). The description, "Today's slope, how far
  you've come, and your energy ahead.", is true of the moving picture too: it draws the day's slope, the figure's place
  on it and the weather.
- **The painted scene's widget offers only its Lock Screen sizes in Internal and Beta** (`SceneWidget.families`, one
  `#if LONGROAD_FREE` in `Widget/SceneWidget.swift`), all five otherwise. Without that the Home Screen gallery would show
  two widgets named "山坡小人", a still one and a moving one.
- **The other way, not taken:** one kind, the public one, drawing the moving figure itself in the test builds. A public
  build with the drawn figure would most naturally look like that, and a still Hillside Walker on a tester's Home Screen
  would start to move where it is. But every drawn widget placed so far would go empty once (the tester guide told
  testers to add the drawn one, and Roger's own is one), the stopwatch's records and the warm-up marks are kept by kind,
  and the change is several times larger, on the eve of a Beta. It is left for the day the drawn figure goes public, to
  be decided once ([handoffs/widget-animation.md](handoffs/widget-animation.md), "One Hillside Walker on the Home
  Screen"; Next steps, item 7).

**On a phone that updates.** A drawn widget already on the Home Screen stays where it is and keeps moving: only its name
in the gallery changed. A still Hillside Walker in a small or medium size has lost its size: it goes blank or disappears
and is removed by hand; which of the two iOS does was not tried on a device. The Lock Screen's widgets are untouched.
The tester guide says all of this in both languages, and no longer says the line of diagnosis is at the widget's bottom
edge (since 2 December it is at the top, and only over a still picture).

**What keeps the word "prototype".** Only names nobody is shown: the kind `com.longroad.app.widget.drawn-prototype` (a
stored name, `StoredNameGuardTests`: a kind cannot be renamed without emptying the widgets placed under it), the
simulator check's tag, file names and report lines, the diagnostic's subject, the app's
`DrawnFigureStopwatchFile.prototypeKind`, `Info-Prototype.plist`. Renaming the rest would change nothing a person sees.

**The checks that follow the name.**

- **The release harness** (`tools/check-release-harness.sh`): two Release-only needles went, `DrawnFigureCopy` and
  `(prototype)`, because no source holds either any more. The drawn widget is still looked for in Release by its kind,
  its drawings' table, its fonts, its diagnostic's type, its stopwatch and its Settings keys.
- **The guards** (`BuildVariantGuardTests`): a new test, `hillsideWalkerSizesByBuild`, holds the two lists of sizes (the
  three Lock Screen ones under the flag, all five otherwise: lose the second and the App Store build has no Home Screen
  widget), the drawn widget's name, description, sizes and kind, and that no code line of the targets or the package
  says "(prototype)" or "（原型）". `Widget/SceneWidget.swift` joins the files that may read `LONGROAD_FREE`.
- **The simulator check** finds the drawn widget in the gallery by its English name, now "Hillside Walker"
  (`UITests/WidgetSimCheckTests.swift`). `tools/widget-sim-check/tests/test_names.py` ties that name to
  `WidgetCopy.displayName`, checks that each widget shows the name the UI test looks for, and that the painted scene's
  widget offers no Home Screen size in the build the check films, so the name finds one widget.
- **The documents:** the widget's handoff (a bullet of its own, with what is left for launch day), D-UI-21 (the owner's
  decision), architecture (the flag's third use), the tester guide, the Xcode 27 plan's widget step, the changelog, and the
  phone steps of the pack handoff ([handoffs/drawn-ages.md](handoffs/drawn-ages.md)): the widget's name, and a sentence
  that still said the widget's bottom line names a pack picked in Settings. Since 2 December the line is written only
  over a still picture, at the top, so a moving pack carries none; the steps say so now.

**Checks, all on Linux** (no Mac has built this):

- the simulator check's names (`python3 -I tools/widget-sim-check/tests/test_names.py`): 5 tests passed, 2 of them new;
- the guard suites (`tools/linux-check/run.sh --filter 'BuildVariantGuardTests|StoredNameGuardTests|
  WidgetPlaceholderGuardTests|DynamicTypeSourceGuardTests|PrivacyManifestGuardTests'`): 31 tests in 5 suites passed, the
  new one among `BuildVariantGuardTests`' 18;
- two breaks made on purpose and undone:
  - a type error put into the list of sizes under the flag: the widget's internal and beta configurations failed with
    that one error, debug and release passed. So the two test builds compile that list, and the public build the other;
  - the two lists swapped and the drawn widget's name set back to its old words: `test_names.py` failed 2 of its 5
    tests, and `BuildVariantGuardTests` failed with 4 issues, all in the new test (each list, the name's line, the line
    that says "(prototype)"); its other 17 passed;
- the app's type-check (`tools/linux-check/app-typecheck/run-all.sh`): status 0; the App and the widget in debug,
  release, internal and beta each with 0 errors and 0 warnings, their SIL diagnostics too; the UI tests' six known
  Linux-only errors and no other; no slow expression. After the breaks were undone, the widget alone once more in the
  four configurations (`typecheck.sh widget both`): 0 errors, 0 warnings in each;
- the harness's needle search, run with the script's own lists and functions on made-up app folders: a Release that
  holds the drawn widget's kind and its diagnostic's type gives 2 findings; a Release that holds only the name
  "Hillside Walker" none (that name is in every build on purpose); an Internal or a Beta none in either case;
- the whole Linux suite (`tools/linux-check/run.sh`): 3,408 tests in 494 suites passed (one more than the day before, the
  new guard), after the generators' checks and the tools' Python tests (the simulator check's 82 among them, 2 new; the
  widget bake's skipped, as in every run here: this python3 has no fontTools);
- `tools/check.sh` on this tree: all seven steps passed;
- the repository's hygiene (`tools/repo-check/repo_check.py`): clean.

**Not checked, and where it will show.** No Mac has built either change to the gallery. The simulator check's UI test
has never looked for "Hillside Walker": if SpringBoard's gallery shows that name differently, the check stops at that
step and prints the labels it saw. What iOS does with a widget whose size is gone is known only from the tester guide's
caution.

**Pushed** as `6f278c77` at 09:42. GitHub on that push: "Repository check" passed in under a minute and "Tools and logic
(Linux)" in six; "Figure (Linux)" does not start for these paths.

**Owed.** One Mac round on the head that carries both changes (the short one: the package tests, the four
configurations with zero warnings, the release harness), then the widget's simulator check, then the archive of the next
Beta (Next steps, item 3). Still not known here: the simulator check's verdict on `4f3792f8` and whether Beta 2332.2 went
up (the work branch on GitHub had no new commit at 09:14).

**Asked of Roger at about 09:50.** The Mac was not connected to this session (no Remote Control environment listed), so
he was given one line for his terminal: the short round on the work branch with the T7's variables, and after it
`tools/widget-sim-check.sh`; he pastes the check's last lines, the round pushes its own result. The check on this head
also stands in for the one on `4f3792f8`: it builds everything that head had. And one question: whether Beta 2332.2 went
up. Recommended, if it did not: skip it and archive once, from this head after its round, so testers get the gallery
with one Hillside Walker and never the one with three.

**Still open, for Roger** (Owner to-dos, item 18): whether the finished widget keeps the line it writes over a still
picture. Recommended: keep it while the builds are test builds. Not asked yet.

## The Beta's gallery without the test widget (17 December 2026, 13:00 to about 14:30, Seattle)

**Roger, about 13:00:** "做好了就推testflight，现在在跑". The widget's simulator check was running on his Mac, and he pushes
the Beta once it is done. He was given the upload's command and the Organizer's steps: the head is `4f3792f8`, the build
1.0.0 (2332.2). Neither the check's verdict nor the upload is known here yet. (Known since the night of 18 December:
the check passed, and the upload's command was not run, so no build 2332.2 was ever made. The entry of that night.)

**Roger, about 13:05:** "能不能把多余的widget删掉就只剩下成品": can the surplus widgets go, so that only the finished one
remains.

**What the builds offered.** The widget extension registers three widgets, and the Beta's gallery showed all three:

- **Hillside Walker** ("山坡小人"): the painted scene as a still picture, small, medium and the three Lock Screen sizes.
  The public build's only widget; in every build.
- **Longroad — drawn figure (prototype)** ("Longroad 手绘小人（原型）"): the same picture with the drawn figure moving,
  small and medium. Internal and Beta (D-UI-21).
- **Longroad — motion test (MVP)** ("Longroad 动画测试（MVP）"): the figure walking on a plain sky, a test of whether the
  Home Screen plays the technique at all (18 November). Internal and Beta until today.

**What was done.** The third is surplus under every reading of his words, so it went first:

- **Its own compile flag.** `LONGROAD_MOTION_TEST`, which project.yml sets for the Internal build alone, on top of
  `LONGROAD_FREE` (the test plays the prototype's clips). The test's whole file and its line in the widget's bundle are
  under both flags (`#if LONGROAD_FREE && LONGROAD_MOTION_TEST`); its name and description in the gallery moved from the
  prototype's words into the test's own file. So Beta compiles and registers none of it, and Internal compiles what it
  did. Release never had it.
- **The release harness refuses it in Beta.** `tools/check-release-harness.sh` has a list for Release and Beta
  (`RELEASE_AND_BETA_NEEDLES`: the test's type name and its name's "(MVP)"). `tools/testflight-upload.sh` runs the harness
  on the archive, so a Beta that holds the test widget is not uploaded. The test's kind,
  `com.longroad.app.widget.motion-test`, stays a Release-only needle: the Internal and Beta app names it for the label of
  the stopwatch page, where an older build's record may still list it.
- **The guards.** `BuildVariantGuardTests`: the flag is set for Internal alone and beside `LONGROAD_FREE`; only the bundle
  and the test's file read it, always with `LONGROAD_FREE`; the test's own names sit under both flags and the prototype's
  under `LONGROAD_FREE`; the harness's new list and its search outside Internal are pinned; and the Linux type-check's
  `-D` flags must be project.yml's conditions for every configuration (a new check: until now the two could drift
  apart unseen). `tools/widget-sim-check/tests/test_names.py` reads the test's gallery name from its new place.
- **The documents:** architecture (the flag and the Internal row), the widget's handoff, the tester guide in both
  languages (two widgets, and what to do with a test widget still on a Home Screen), the archive checklist, the Xcode 27
  checklist, the changelog.

**Why it is kept in Internal and not deleted.** The simulator check puts it beside the prototype and passes only when both
move. When the prototype stands still, the test tells its gating from the technique, as on 18 November, and that is the
question the Xcode 27 upgrade will ask again. Deleting it means reworking the check, its analyzers and their five test
files, and baking the table again without the probe, and nothing a tester sees would differ. It can still be deleted if
Roger wants it gone from the repository too.

**What stays as it was.** No stored name moves (`StoredNameGuardTests` unchanged). The Beta still bundles the probe's 30
fonts (`LRDrawnProbeSeated*`, 1,626,976 bytes in the widget and the same again in the app), which only the test's medium
size draws: taking them out of Beta needs a second widget Info.plist and a harness rule, not done. A motion test already
on a Home Screen is left without its widget by the update (an empty tile, or gone) and is removed by hand.

**Checks, all on Linux** (no Mac has built this):

- the guard suites (`tools/linux-check/run.sh --filter 'BuildVariantGuardTests|StoredNameGuardTests|
  WidgetPlaceholderGuardTests'`): 23 tests in 3 suites passed;
- three breaks made on purpose and undone (the flag set for Beta too; the test registered under `LONGROAD_FREE` alone;
  "(MVP)" taken out of the harness's list): `BuildVariantGuardTests` failed with 9 issues, in the two tests meant to
  catch them;
- the app's type-check (`tools/linux-check/app-typecheck/run-all.sh`): status 0; the App and the widget in debug,
  release, internal and beta each with 0 errors and 0 warnings, their SIL diagnostics too; the UI tests' six known
  Linux-only errors and no other;
- a type error put into the test's file on purpose and undone: the widget's internal configuration failed with that one
  error, debug, release and beta passed, so Internal alone compiles the file;
- the harness's needle search, run with the script's own lists and functions on two made-up app folders: a Beta or a
  Release that holds the test's words gives 2 findings, an Internal none, a Beta with the prototype alone none;
- the whole Linux suite (`tools/linux-check/run.sh`): 3,407 tests in 494 suites passed, after the generators' checks and
  the tools' Python tests (the simulator check's 80 among them, with the gallery names it looks for);
- `tools/check.sh` on this tree: all seven steps passed.

**Pushed** as `2fe46b65` at 14:17. GitHub on that push: "Repository check" passed in under a minute and "Tools and logic
(Linux)" in six; "Figure (Linux)" does not start for these paths.

**Owed.** A Mac round on the head that carries this before any Beta from it (the short one: the package tests, the four
configurations with zero warnings, the release harness), then the widget's simulator check, then the archive. It is not
in the Beta Roger archives from `4f3792f8`: the upload's script archives the Mac's own checkout and pulls nothing.

**Open, for Roger** (asked at about 13:20, Owner to-dos, item 18): which of the two that remain is the finished one.
Recommended: on the Home Screen only the moving one, without "(prototype)" in its name; the still Hillside Walker keeps
the Lock Screen sizes in the test builds and everything in the public build. Nothing of that is changed yet.

## The Mac round on Three Ages v4 and the fix of the words: green (17 December 2026, 09:42 to 12:40, Seattle)

- **Roger started the round by hand at 09:42** ("还没跑 现在启动": none had run before, the command of the night was
  never started). It pulled first and built `9d93520a`: Three Ages v4 (`1ceb5c1f`), the fix of that morning (`679e3d62`)
  and their records. This session pushed nothing while it ran. The result came at 12:22 as `c49c4b0d`, after 2 hours 40
  minutes (macOS 15.7.7, Xcode 26.3, 10 cores).
- **Green, every part:**
  - the compile step built the package with its tests, and the app and the widget for the simulator;
  - `swift test` with `DV_SLOW_TESTS=1`: 5,552 tests in 848 suites passed in 1,698 s, 2 known issues, exit status 0.
    That is every `@Test` line in `Tests/` (5,552; at `3d3d9aba` both numbers were 5,535), so no test was left out. The
    17 new ones: the 3 render tests of the widget's fix of 7 December (`SceneDrawnFigureTests`, on a Mac for the first
    time), v4's 10 (`SceneFrameTransitionsTests`) and the fix's 4 (`FigureReachTests`);
  - the Python tools' tests passed; the widget bake's were skipped as in every round (the Mac's python3 has no
    fontTools);
  - the app and the widget built with 0 warnings in Debug, Release, Internal and Beta;
  - the release harness is clean. Release carries no drawn-figure file and no drawn Home file. Internal and Beta carry
    `drawn-loops.json` and the 415 fonts it names, each registered, in the widget and in the app, `drawn-figure.json`
    and its 6 drawings, and `drawn-home.json` and its 28 frame files;
  - the UI tests: 119 run, 20 skipped, 0 failures in 5,281 s; `NotebookFitTests` on the iPhone 17 Pro Max, 4 tests, 0
    failures. The 20 skipped are the 18 full-check audits, the widget's simulator check and the store screenshots,
    which only their own scripts run. So all nine `HomeTests` ran, `testSceneWordsNeverCoverTheFigure` and
    `testNotebookHandleOpensTheNotebook` among them;
  - the audit lab: the same four "Text clipped" findings as in every round since 29 November.
- **Against the hand-over's list** ([handoffs/v4-integration.md](handoffs/v4-integration.md), "What the Mac round must
  check"):
  - zero warnings, SceneRendering's SwiftUI side among them: yes, in the four configurations;
  - the release harness: yes, none of the drawn Home or the drawn fonts in Release, all 415 registered in Internal and
    Beta;
  - the UI tests' frozen figure: the suite passed, and the pictures agree. The three of `FigureActionsTests` and every
    scene Home picture of the child differ from the committed ones only in the weather (below): the frozen figure
    draws as it did before v4;
  - the Mac-only suites `DrawnFigureAgesSceneTests` (3 tests), `DrawnFigurePrototypeSceneTests` (2) and
    `BuildVariantGuardTests` (16): part of the package's run, which passed whole. The round's summary gives totals; a
    line for each suite is in the Mac's log (`/Volumes/Longroad Build/close-out-logs/20261217-094218-9d93520a`);
  - for the fix of the morning: `SceneRenderingPackageTests` (the pin, 3.38.0) is in the same run, and the two
    `HomeTests` above ran and passed;
  - still owed from that list: the widget's simulator check.
- **The screenshots: 271, of which 64 changed, 0 new, 19 kept as committed, 188 the same bytes.** Each of the 64 was
  compared with its committed version (where a channel differs by more than 3 levels), and the larger changes looked at:
  - **6 show v4.** `home-scene-oldTimer` (3): the older man walking, white hair, round glasses, red scarf, yellow vest,
    his cane, his feet on the line. `home-scene-careUphill` (2): the grown-up in the lemon trench coat walking up Care's
    hill. `home-scene-careUphillSeat` (1): the grown-up seated on the slope, knees up, his shoes and his coat's hem on
    the line. In all six the words stand far above the figure and the handle is where it was. The older man's seat is in
    no stop of the tour: it is seen on the phone;
  - **46 differ only in the weather**, which is animated and not pinned: the sun's rays on the classic and the scene
    Home, the rain's drops, the stars by the moon. 4 to 930 pixels each, all inside the glyph;
  - **3** (`home-oldTimer`): the classic Home's older man at another step of his walk. The classic Home draws the rig's
    older man as before: v4 is the scene Home's and the widget's;
  - **4** (`checkIn`): the clock time in the text. **2** (`settings-diagnostics`): the build number, 2313 to 2329.
    **1** (`segmentRating_zh-Hans`): a progress dot;
  - **2** (`focus_en`, `sceneFirstRun_zh-Hans`): the first run caught after its history fetch ended ("Your first
    hillside arrives after tomorrow morning's data"), where the committed picture caught it during the fetch ("Getting
    your history"). Over their last eight versions (26 November to today) both pictures went back and forth between
    the two (`focus_en` showed today's state in 6 of 8, `sceneFirstRun_zh-Hans` in 2 of 8): a race in the tour, older
    than this round;
  - the largest text (`home-scene-largestText`, three pictures) is as committed but for the sun's rays and the stars.
    The verdict still runs over the sun and the action card over the figure's legs, both on record (the entries of 24
    November and 1 December).
    The fix shows nowhere in the tour: at every stop the words end above the zones, so they stand on the picture as
    before, and no scene Home picture moved outside the figure and the weather.
- **What the round does not show:** v4 in motion (the tour's pictures are stills: the transitions, the blinks and the
  joins are for the phone), the older man's seat, the v4 packs on the widget (the simulator check films the child), and
  memory on a device.
- **The round's commit** touched only `docs/ui-screenshots/`: 66 files changed, none added or deleted (the 64 pictures,
  24 MB, the audit lab's text and one of its pictures).
- **This record** was pushed as `01a6813b` (12:37), after `tools/check.sh` passed on its tree; GitHub's "Repository
  check" passed on that push in under a minute.
- **Next** (Next steps, item 3): the widget's simulator check, the Beta from the head that records this round, then
  Roger's look on his phone by the v4 checklist. A merge into `main` needs his approval.

## The scene Home's words kept off v4's drawn figure: the reach follows the drawn frames' height (17 December 2026, 04:35 to 09:05, Seattle)

- **No result of the round yet.** At 04:34 the third two-hour wait ended with the work branch still at `dc4daf96`. Roger
  has not answered since the command went to him (22:24 on 16 December, again about 02:35), and no Mac is attached to this
  session (`list_environments`: the cloud Default only; `list_computer_folders`: empty, asked again at 04:34). A round
  that reaches its end, green or red, pushes a result commit; one that stops at its first checks (the T7 not connected,
  the disk short, another build's lock) leaves nothing here. Most likely none has started. A fourth wait runs from 04:35.
- **Found while reading the UI tests against v4** (`HomeTests.testSceneWordsNeverCoverTheFigure`). The scene Home keeps its
  words off the figure by `FigureReach`: for each body, posture group and slope, how far the figure's paint reaches from
  its ground point, in shares of the body's height. That table was measured on the rig's frames (2 December,
  `app-probe/run.sh check-reach`). The scene Home has drawn its figure from the drawn frames since 1 December (D-UI-23),
  at the reference's scale whatever the body, and nothing held those frames to the table.
  - v4 made the older man 0.96 of the grown-up's height (Roger, 14 December). His drawn walk rises to 1.219 of the rig's
    older man's height and his stand to 1.210, and his row's top was 1.100: on a 402 x 874 pt screen his head stood 23 pt
    over the row. At `8f60e44a` his walk rose to 1.063 and his stand to 1.037, inside it.
  - The grown-up's run rises to 1.140 and his rise, new with v4, to 1.122, against a row of 1.075: 15 and 11 pt. The run
    was over its row before v4 too (1.118 at `8f60e44a`, 10 pt), and the child's stretch (1.284 against 1.240, 9 pt): this
    session's omission when the drawn frames came to Home.
  - What it did on screen: the text column stands on the picture while its bottom keeps 8 pt over the row's top, and
    otherwise scrolls in a view that ends there (`SceneTextColumn`). So where the column comes down to the figure (a
    large text size, a three-line verdict on a small screen, a landing card), its words lay up to 15 pt into the older
    man's head. At the usual sizes the column ends far above, and nothing showed.
- **The fix (SceneRendering 3.38.0).** `FigureReach.drawnUp` gives, for each body and posture group, how high the bundled
  drawn frames rise, and `FigureReach.of` raises a row's top to it where it is higher (`raised(to:)`). The tops now: the
  child's 1.285 upright and 1.075 seated (1.240; 1.065 to 1.070), the grown-up's 1.145 upright (1.075 to 1.080; his
  seated rows stay, the drawn frames lie under them), the older man's 1.220 upright and seated (1.100; 1.085). A seated
  row also holds what shows before the seat while it is already in force: the stand or the walk that holds until the
  change plays, the stop and the sit (5.2 and 5.4 s for the older man). The sides and the foot stay the rig's: the
  words read only the zones' top.
- **A check that reads the bundled frames** (`FigureReachTests`, four new tests, on Linux and on the Mac). The written
  table must lie at or just over the top of the frames in `App/DrawnHome/drawn-home.json` (a clip is cropped to its ink, so
  its origin's row is its highest paint); every row must hold them on every slope; and on three screens the older man's
  stand and walk, the grown-up's run and the child's stretch must lie under the zones' top. A taller drawing now fails,
  with the value to write. Tried with a wrong table (the older man at 1.200 and 1.235): 20 issues, each naming the value
  to write; then restored. The fourth test holds what the UI test relies on when it launches the walking days only: no
  seat's row is higher than its body's upright row.
- **Every bundled frame stood on the four slopes** (a one-off program: Pillow decodes, the app's own
  `SceneFrameGround.stand` stands each frame of the 28 clips on −6°, 0°, 11° and 18°; not in the repository). No stood
  frame rises over its row. The walks, the stops, the starts, the runs and the stretch keep their packed top exactly; a
  stand, a sit or a rise is moved by its drop, 0.8 px at most (a quarter of a point); a seat turns with the road, up to
  4.5 px higher on Go's downhill, far under its row. The older man's seat on level ground is lifted by 1 px, as the v4
  hand-over says. The foot was measured the same way and is not changed: the numbers are in
  [handoffs/drawn-home.md](handoffs/drawn-home.md), "Limits and open points" (the seated child's hand reaches 12 pt under
  his row's foot on Recover's slope; it shows only where the figure sits at the road's low end).
- **What does not move.** Nothing is drawn differently, and Release has no scene Home. At the usual text sizes the words
  stand where they stood: every top stays inside the composition's headroom (1.49 child heights; the highest is the
  grown-up's, 1.36), and `SceneTextColumnTests` pass unchanged. Where the column comes down to the figure, it now ends
  higher by what the row rose: 9 pt over the child upright (1 to 2 pt seated), 15 to 16 pt over the grown-up upright, 23
  pt over the older man upright and 26 pt seated. Not held: a frame a dissolve is still fading out of where no
  transition is drawn (the child sitting down out of a stretch, the grown-up out of a run), a fraction of a second.
- **Checked on Linux, on the tree with the fix:**
  - `tools/linux-check/run.sh` without a filter, on the final sources: status 0, 3,406 tests in 494 suites passed (the
    3,402 of the merged head and the four new ones), the 40 modules type-checked with no slow expression. A first whole
    run, before the fourth test and before one sentence of a comment in `FigureReach.swift` was corrected from the slopes'
    measurement (it said a slope does not move the top at all), had passed with 3,405;
  - `tools/linux-check/app-typecheck/run-all.sh`: status 0, every module with no error and no warning but the UI tests'
    six known Linux-only errors, which the script allows; 58 logs, no slow type-check. It ran before those two changes
    and before a comment in `UITests/HomeTests.swift` was brought up to date; of the three, only the new test is code,
    and it is in the Swift package, which the first line covers. Run again after the push, on the head `7dc8d12a`, the
    tree a round builds (08:19 to 08:35): status 0, the same six errors and nothing else, 58 logs, no slow type-check;
  - `tools/check.sh`: all seven steps passed, on the final tree before the push;
  - the app probe, by hand on `7dc8d12a` (08:35 to 09:00). GitHub runs it only on `main`, and it compiles
    `FigureReach.swift` among its sources, so a merge would have been its first run with the fix.
    `tools/figure-rig/app-probe/run.sh check-reach` passed: it holds the rig's frames to `FigureReach.measured`, which
    the fix leaves alone. Then the whole `check`, in 18 minutes on a built probe: "app-probe check: all passed", every
    seam check within the allowed. Of all the probe compiles or reads (its own two files, the 32 files of SceneRendering
    it lists, the three packages, the clips, `tools/watercolor-art`), `FigureReach.swift` is the only file changed since
    the last green Mac round's head (`3d3d9aba`).
  - Not run here: `SceneRenderingPackageTests`, the version's pin, is Mac-only (one string changed, 3.37.0 to 3.38.0), and
    the UI test of the words and the figure runs in the round.
- **Pushed as `679e3d62`** (05:58). GitHub's checks on that push: "Repository check" passed in under a minute and "Figure
  (Linux)" in 16 minutes. "Tools and logic (Linux)" did not start: its path filter names the tools' own folders, which
  this push does not touch (it ran on the merge's push because v4 changed `tools/widget-bake`). A fifth wait for the
  round's result ran from 05:58, from that head, and again from 06:19, from `7dc8d12a`, the record of those checks: a
  push of this session's own moves the head the wait watches, so each one starts the wait again.
- **Why code is pushed while the round is owed** (the two entries below said it would not be). Nothing shows that a round
  has started. The round's command pulls before it builds, so a round Roger starts after this push validates v4 and the
  fix together and saves a second round of two and a half hours. If a round is running after all, its result names the
  head it built (`dc4daf96`), the fix then needs a round of its own, and that is the same number of rounds as waiting
  would have cost. The risk taken: a red round would have to be read for which of the two caused it. The fix is small
  for that: one pure file of SceneRendering (the same code on Linux and on a Mac) and its tests, and the Mac-only edits
  are the pin's string and a comment in the UI test.
- **Still no result at 09:00.** The wait from 06:19 ended at 08:17 with the branch at `7dc8d12a`, and it is there at
  09:00. Roger has not written since his request at about 22:10 on 16 December, and no Mac is attached to this session
  (asked again at 08:17 and at 09:00). He was told at 06:20 what was found and fixed and that the code went up before
  the round, given the command again, and asked whether a round was started (again at 08:42): one that stops at its
  first checks leaves nothing here, and the terminal's last lines would say why. A sixth wait ran from 08:18 and starts
  again from this record's push.
- **What only a Mac runs, read again before the round** (08:20 to 08:45).
  - The four test files that build a `SceneGeometry` (`FigureReachTests`, `SceneGeometryTests`,
    `SceneNotebookHandleTests`, `SceneTextColumnTests`) all run on Linux, so no Mac-only unit test reads the zones.
  - In the UI tests only `HomeTests` reads them, through the marks the app lays from the same zones.
    `testSceneWordsNeverCoverTheFigure` holds by construction: the scroll view ends 8 pt over the zones and the test
    allows 7. The last pull of `testNotebookHandleOpensTheNotebook` starts 40 pt under the text's scroll view, which now
    ends about 7 pt higher for the child on the smallest layout: still on the picture, over the strip.
  - `SceneRenderingPackageTests` holds the only pin of the version.
- **Owed, as before:** the full Mac round on the branch's head (Next steps, item 3). Roger starts it with CLAUDE.md's
  command, the terminal kept open and the T7 connected.

## The merged head checked on Linux and on GitHub; the Mac-only tests read ahead of the round (the night of 16 to 17 December 2026, 22:23 to 02:34, Seattle)

- **No result of the round yet.** At 02:24 on 17 December the work branch was still at `87545fa5`, and Roger had not
  answered the command given at 22:24. Whether a round is running cannot be seen from here: the script pushes nothing when
  it starts. No Mac is attached to this session (`list_environments`: the cloud Default only; `list_computer_folders`:
  empty, asked again at 02:24). The background wait goes on in two-hour pieces.
- **The two long Linux checks on the merged head `1ceb5c1f`, both passed.**
  - `tools/linux-check/app-typecheck/run-all.sh`: status 0 after 15 minutes. Every module ends with no error and no
    warning; 58 logs, no expression over 2,000 ms and no function body over 6,000 ms.
  - `tools/linux-check/run.sh` without a filter: status 0 after 22 minutes. 3,402 tests in 494 suites passed; the 40
    modules type-checked in 97 s. `BuildVariantGuardTests`, one of the three suites the hand-over names for the Mac round,
    is among them: it has run and passed here.
- **GitHub's checks on the push of `87545fa5`** (22:23 on 16 December), all three passed: "Figure (Linux)" in 16 minutes,
  "Tools and logic (Linux)" in 6, "Repository check" in under one.
- **The Mac-only tests, read against what v4 changed.** Nothing found that v4 should break. This is a reading, not a run:
  the round decides.
  - `DrawnFigureAgesSceneTests` and `DrawnFigurePrototypeSceneTests` build their own tables in code
    (`DrawnFigureAgesTests.ages(without:)`, `loop(family:)`) and do not read the baked table. The merge changed no Swift in
    `Sources/WidgetCore`, `Widget/` or `App/Home`: for the widget, v4 is data only.
  - `DrawnFigureTimelineTests` reads the baked `Widget/DrawnFigure/drawn-loops.json` for its probe test. The table's
    `loops`, `sequences` and `probes` are what they were at `8f60e44a`, value for value, and each thing the test asks of
    the `seated15` probe was checked by hand on the table: 15 fps, 2 s, 30 lanes, 30 frames, its fonts' names, its size,
    origin and pulse font equal to the seated loop's, all 30 files present. The tests that run on Linux decode the same
    table and find nothing unreadable in it.
  - `SceneRenderingPackageTests`, the one Mac-only test file v4 changed, expects version 3.37.0, which is what
    `SceneRendering.version` says. No other Mac-only test of SceneRendering names a type v4 changed (`SceneFigureFrames`,
    `SceneFramePlayhead`, `SceneFrameChanges`, `SceneFrameTransitions`).
  - The release harness's conditions on the drawn fonts (`tools/check-release-harness.sh`), tried by hand on the tree: its
    pattern finds 415 font names in the table, the same 415 files are on disk and no other, both prototype plists list
    every one (`Widget/DrawnFigure/Info-Prototype.plist`, `App/Info-Prototype.plist`), and each file carries the name it
    is filed under. No test and no script pins the old count of 487.
- **What v4 changed in the widget's table.** `middle.run`, `middle.walk` and `old.walk` are baked again. The packs
  `middle.seat`, `middle.stand`, `old.seat` and `old.stand` are gone, replaced by cycles of the same names: the
  grown-up's seat (60 s, 3 pictures on 80 lanes) and stand (30 s), the older man's seat (60 s, 2 pictures on 60 lanes)
  and stand (20 s). The code reaches them as before, through `.seat` and `.stand` in `DrawnFigurePlays.table`, in the
  tired and recovering states too. The child's run and his cycle are unchanged. One thing is new for a phone: the table
  at `8f60e44a` held one cycle, the child's of 30 s, so the cycles of 20 s and of 60 s, with their shutters
  (`LRDrawnPulse20`, `LRDrawnPulse60`, `LRDrawnWindow10Of20`, `LRDrawnWindow30`), are first seen on a device with v4. The
  cycle's own rule accepts them (a window no longer than half the period); how they look is for the phone checklist.
- **A limit of the widget's simulator check, found on the way.** `tools/widget-sim-check.sh` has no way to set an age or a
  posture. On its erased simulator the widgets draw the day with no snapshot, the child, whose data v4 left as it was.
  After the round the check therefore shows that the 415 fonts register and that the child still moves and changes
  action within the memory limit. It does not show the grown-up's or the older man's v4 rests and seats, nor the shadow
  of 7 December under the older man. Those are seen on Roger's phone, where the Beta's "Widget clip (beta)" row in
  Settings puts each pack on the widget. The hand-over asks for the check "on a grown-up's and an older man's standing or
  seated day if the round can set one": it cannot yet. Letting the check film a chosen pack needs a launch argument in
  the Beta app, so it waits for Roger's yes and is not started.
- **Why this entry is pushed while the round is owed.** A round's result commit adds only `docs/ui-screenshots` and,
  after a replay, `docs/replay-results.md`, and the script rebases it over what the cloud pushed meanwhile
  (`tools/mac-close-out.sh`, its last step). A commit of documents cannot collide with it. Code is not pushed before the
  result arrives: the result would then describe an older head. (Set aside once, on the morning of 17 December, for the
  fix of the entry above, which says why.)

## Three Ages v4 merged into the work branch; the round's command given to Roger (16 December 2026, about 22:10 to 22:23, Seattle)

- **Roger**, about 22:10, of `claude/v4-integration` (head `06e66276`): "Please merge it into your work branch, run the full
  Mac close-out with UI tests and the slow suite, and report the results. Merging into main still needs my approval."
- **The merge.** The branch was six commits ahead of the work branch's head `8f60e44a` and none behind. It came in as a merge
  commit, `1ceb5c1f`, with no conflict: the merged tree is `06e66276`'s exactly. 1,318 files change, nearly all of them
  drawings and baked data (1,113 under `tools/widget-bake`, 161 under `Widget/DrawnFigure`, 20 under `App/DrawnHome`), with
  five source files and five test files of SceneRendering and the documents; the history grows by 165.6 MiB, its largest
  file 3.2 MiB. What v4 is: the four entries below and [handoffs/v4-integration.md](handoffs/v4-integration.md).
- **Checked here before the push:** `tools/check.sh` on the merged head, all seven steps passed (the repository check, the
  strings, the icons, the figure, the drawn Home's 28 clips at 27.87 MB, the Python tools' tests, and the same on Python
  3.9). The lane's own checks of this tree are in the entry below (`app-typecheck/run-all.sh` status 0; `run.sh` with three
  filters, 467 tests). Both were started again here before the push, `run.sh` without a filter this time; their result
  is in the entry above.
- **The round is not started from here.** This session sees no Remote Control environment and no folder of the Mac
  (`list_environments`: the cloud Default only; `list_computer_folders`: empty), so Roger got CLAUDE.md's command for the
  branch, with the UI tests and the slow suite, to paste in the Mac's Terminal
  ([working-with-roger.md](working-with-roger.md), "The Mac rounds"). A background wait here watches for the round's result
  commit; no code is pushed to the branch until it arrives (documents may be: the entry above says why). (One fix was
  pushed before it, on the morning of 17 December: the entry of that morning.)
- **What the round must show for v4** (the hand-over's list): the app and the widget built with no warning; the release
  harness (Release carries nothing of `App/DrawnHome` and none of the drawn fonts, Internal and Beta register all 415);
  the UI tests with their frozen figure; the Mac-only suites `DrawnFigureAgesSceneTests`, `DrawnFigurePrototypeSceneTests`
  and `BuildVariantGuardTests`. It is also the first Mac build of the widget's fix of 7 December.
- **Then:** the widget's simulator check, the Beta and Roger's phone checklist (Next steps, item 3). Owner to-dos 16 (the
  idle moves, now to be drawn in v4) and 17 (v4's six choices and one open point) are his. A merge into `main` waits for
  his approval.
- **Expected later:** `claude/relaxed-curie-o7ykir`, a cleanup lane cut from the same `8f60e44a` (14 commits at `f8ed5236`),
  is not merged and was not asked for. A trial merge here conflicts in documents only: this page,
  `docs/architecture.md` and `docs/handoffs/widget-animation.md`. Keep both sides, v4's entries on top (the hand-over's
  last section).

## Three Ages v4: the older man's seat redone, and the branch as one latest version (16 December 2026, night, Seattle; branch `claude/v4-integration`)

- **Roger**, 16 December 2026: about 19:15 Seattle, "现在坐着是改好了做的可以" (the older man's redone seat is good), with a
  quicker rhythm asked for ("停顿时间太长了才坐下，节奏可以快一点", since done); about 19:20, "做好了打包成新推送，结合所有新内容
  给我一个最新版本" (when it is done, package it as a new push with all the new content: one latest version).
- **Done:** the older man's seat and blink, sit and rise from `claude/v4-motion` at `085b8c5` (`round2/old-seat2/`): the seat
  made from the painting (his body moved down 49 px onto the line, his own cane flat on it in front of his feet); the sit
  and rise Veo 3.1 Fast first-and-last-frame takes retimed to 5.4 s and 5.3 s, their ends the rests exactly; the redo cost
  $3.278. The blink changes only the eye (its recorded eye box predates the move; `blink_mend.py` now applies
  `seat2.bodyShiftPx`). Repacked: the drawn Home 28 clips, **27.87 MB**; the widget's `old.seat` cycle rebaked: 415 fonts,
  **20,129,856 bytes** of 25,000,000.
- **The ground, with the app's own code** (`SceneFrameGround.stand` on every decoded frame of the seat, the blink, the sit and
  the rise; level ground, −6°, 11° and 18°): nothing more than half a pixel under the line anywhere (sit frame 31 on −6° by
  0.54 px), so his hand reaches only the ground while he lays the cane down and picks it up; the seat, the shoes and the
  cane form one ground part on the line. The crook's end reaches 1 px under his origin row, so the drop lifts the picture
  by 1 px: in the app the seat's lowest ink is 1 px and the cane's shaft about 3 px over the line, where the painting's
  crook curls (less than a point on the phone); the snap leaves them, the part already touching.
- **The hand-over** ([handoffs/v4-integration.md](handoffs/v4-integration.md)) is rewritten as one summary for the main line.
- **Checked on Linux:** `pack.py check` (28 clips, 27.87 MB) and `test_pack.py` (28 OK, the joins of the new sit and rise
  decoding as the new seat and stand exactly); `blink_mend.py check` (all four, only the eye); the widget's bake (every check,
  byte-identical twice, installed, its 98 tests OK); `run.sh --filter "WidgetCoreTests|SceneRenderingTests|VitalsCoreTests"`
  (467 tests in 75 suites, the Python suites and the type-check guard clean); `app-typecheck/run-all.sh` (status 0, the UI
  tests' six known Linux-only errors only); `repo-check` clean.

## Three Ages v4: the grown-up's seat with the flat belly, on the ground (16 December 2026, evening, Seattle; branch `claude/v4-integration`)

- **Roger**, 16 December 2026, about 17:10 Seattle: "大人放进去老人重做" (put the grown-up in, redo the older man). He had
  chosen the flat belly (平) that day, about 12:30, after "肚子太夸张", and then saw "现在坐着都出现了悬空问题": the grown-up's
  shoes hovered 12 px above his coat's hem, so the app's drop (the lowest ink onto the line) left his feet in the air.
- **Done:** the grown-up's seat (rest and blink), sit and rise from `claude/v4-motion` at `31d082b`
  (`round2/ground/middle/`): the belly a nano-banana edit composited on the belly only ($0.39 in all), the feet warped down
  with no generation. The blink differs from the rest at the eye only as delivered (no mend). Repacked: the drawn Home 28
  clips, **29.35 MB**; the widget's `middle.seat` cycle rebaked: 415 fonts, **20,131,712 bytes** of 25,000,000. The older
  man's seat, blink, sit and rise are left as they were; they are being redone.
- **The ground, checked with the app's own code** (`SceneFrameGround.stand` run on the decoded frames, level ground and the four
  slopes, −6°, 0°, 11°, 18°): in the seat, every blink frame, the sit's last nine frames and the rise's first six, the coat's
  hem and the shoes both lie on the line within 0.5 px; nothing hovers. The app's rules undo none of it. One thing in the
  drawing itself: in the rise's frames 6 and 7 at 15 fps (drawn 12 and 14), as he starts to push up, the feet are 3 px over the
  line on every slope alike, joined to the coat's ground part, so the snap leaves them.
- **Checked on Linux:** `pack.py check` (28 clips, 29.35 MB) and `test_pack.py` (28 OK, the joins of the new sit and rise
  decoding as the new seat exactly); `blink_mend.py check` (only the eye changes); the widget's bake (every check, byte-identical
  twice, installed, its 98 tests OK); `run.sh --filter "WidgetCoreTests|SceneRenderingTests|VitalsCoreTests"` (467 tests in 75
  suites, the Python suites and the type-check guard clean); `app-typecheck/run-all.sh` (status 0, the UI tests' six known
  Linux-only errors only).

## Three Ages v4: Phase 2, transitions of posture on the scene Home (16 December 2026, Seattle; branch `claude/v4-integration`)

- **Why.** Roger, 15 December 2026: "完全没有衔接动作，也没有灵性，这就非常不好" (of a figure that stopped dead and flashed into a
  seat). The coordinating session gave Phase 2 the go once Phase 1 (`508870cc`) was reviewed, and answered the one question
  that came up: stop and start **play in place**, as Home's walk does over a still picture. The brief's "the ground follows
  the feet" assumed a scrolling road, which Home does not have; it does not apply here. No scrolling road was added (that
  would be a product change for Roger).
- **Done:**
  - the eight round-2 transitions, the grown-up's and the older man's stop, start, sit and rise, are packed as app clips.
    The drawn Home is 28 clips, **29.35 MB** (13.13 MB before). Every join is the rest picture or the walk's frame 0 exactly.
    The sources are the played frames only (86.8 MB), each `build.json` whole with its road per frame;
  - **SceneRendering 3.37.0**: `SceneFrameTransitions` (the paths) and `SceneFrameChanges` (when they play), pure and
    seeded. A change plays once and is remembered. One seen at a glance's start waits a seeded 0.6 to 1.4 s; one during a
    glance waits only for the blink on screen. A stop starts on the walk's frame 0 and a start ends there. None plays while
    a focus walk travels, and one that starts travelling ends a change holding or playing (fixed after the coordinating
    session's review of `ea41663a`: the older man could otherwise rise while the focus walk carried him); a transition left
    part-way dissolves out. Joins cut on level ground and dissolve on a slope;
  - the choices taken without asking, as the coordinating session asked, are listed in
    [handoffs/v4-integration.md](handoffs/v4-integration.md), "Phase 2"; the widget keeps its cuts.
- **Checked on Linux:** `pack.py check` (28 clips) and `test_pack.py` (28 OK); `run.sh --filter
  "WidgetCoreTests|SceneRenderingTests|VitalsCoreTests"` (466 tests in 75 suites, the 8 new transition tests among them, the
  Python suites and the type-check guard clean); `app-typecheck/run-all.sh` (status 0, SceneRendering with full bodies clean,
  the UI tests' six known Linux-only errors only); the widget's bake tests (98 OK); `tools/check.sh`. After the travel fix:
  `run.sh --filter "WidgetCoreTests|SceneRenderingTests|VitalsCoreTests"` 467 tests in 75 suites passed (9 transition tests,
  the new one for travel starting while a change holds or plays), the Python suites and the type-check guard clean;
  `app-typecheck/run-all.sh` status 0, the UI tests' six known Linux-only errors only.
- **Owed:** the Mac round on this branch (SceneRendering's SwiftUI side, the UI tests, the release harness), then the phone
  (the hand-over's checklist, the older man's feet as he straightens among it).

## Three Ages v4 into the drawn Home and the widget: Phase 1, the drawings (16 December 2026, Seattle; branch `claude/v4-integration`)

- **Why.** Roger approved the grown-up's and the older man's v4 animation on 15 December 2026, about 16:00 Seattle: asked
  "这一版能交给主线放进 App 吗？", he answered "可以，放进去吧". The session that owns the drawn Home, the widget and the test
  builds was not available, so an integration lane made a hand-over branch, `claude/v4-integration`, cut from the work branch
  at `8f60e44a`: [handoffs/v4-integration.md](handoffs/v4-integration.md) (what changed, what only the Mac and the phone can
  check, the conflicts to expect with `claude/relaxed-curie-o7ykir`). His standing rules for this animation went into
  [working-with-roger.md](working-with-roger.md).
- **Done (data and tests, no Swift code):**
  - the sources: the grown-up's walk and run and the older man's walk (`old-walk-v4b`) as packs; the four rests (the
    grown-up's and the older man's stand and seat, seat A) as still pictures with their blinks, under `ages.json`'s new
    `rests`; the November folders removed;
  - the grown-up's two blinks mended so that only the eye changes (`tools/widget-bake/drawn-ages/blink_mend.py`): as
    delivered, about 5,600 semi-transparent outline pixels changed colour too, which would have flickered the outline;
  - the app's drawn Home repacked: 20 clips, 13.13 MB; the rests one frame, the blinks at 15 fps ending on the rest, both
    lossless (lossy, the blink decoded a level or two off the rest over the whole body: a shimmer at every blink);
  - the moves table: the blinks as four moves in every idle composition of both ages, led in by the rest held 0.4 s (so the
    move's 0.3 s dissolve in ends between identical pictures), a lid every 2.9 to 5.9 s; recovering included, which would
    otherwise freeze on the still stand;
  - the widget rebaked and installed: **415 fonts, 20,131,664 bytes** of the 25,000,000-byte budget (487, 24,580,376
    before); the stand and seat are cycles named `stand` and `seat` (the rest on hold lanes, the blink on relay lanes), which
    `DrawnFigurePlays` finds for every state that played those packs;
  - three Swift tests updated for the repository's table (20 clips, the blinks' cells) and `test_pack.py`'s `RestTests`.
- **Checked on Linux:** `pack.py check` (20 clips, 13.13 MB) and `test_pack.py` (26 OK); the moves' tests (5 OK);
  `blink_mend.py check` (only the eye changes, all four); the widget's bake with every check, the second bake byte-identical
  (415 fonts, 0 differ), installed (0 differ) and its tests after the install (98, 6 skipped, OK); `tools/linux-check/run.sh
  --filter "WidgetCoreTests|SceneRenderingTests|VitalsCoreTests"` (457 tests in 74 suites passed, the Python suites and the
  slow type-check guard clean; run with the pinned Pillow 12.3.0 and numpy 2.5.3, as `build_figure_parts --check` needs, and
  with two skip-worktree files of this container's checkout written from HEAD); `tools/linux-check/app-typecheck/run-all.sh`
  (status 0: the app and the widget in all four configurations 0 errors and 0 warnings, the UI tests only the six known
  Linux-only errors the script allows, no slow type-check). No version moved (data only, as on 2 December).
- **Owed:** a Mac round on this branch (UI tests and the slow suite), the widget's simulator check, the phone. **Phase 2**
  (the scene Home's transitions: stop, start, sit, rise, with the road following the feet) follows on this branch.
- **Open for Roger** (no action taken): the round-1 and round-2 keys of the seats and the run were made by google/nano-banana,
  a service the rights section of `Widget/DrawnFigure/PROVENANCE.md` does not cover yet. (His words for the 10 December rule,
  videos before code, are now quoted in working-with-roger.md.)

## Standing reference: owner rulings, blockers, intentional deviations

The three sections below are kept from the old layout, numbered as before (sections 1, 2, 5 and 6 are in the history file). They are still in Chinese, written before the 14 October 2026 English rule.

## 3. 仍有效的 owner 裁定

计划里的裁定表（R-P7-1…、R-P7-I9…I18 等）照旧有效；下面是只记在这里的。

| # | 问题 | 裁定 |
|---|---|---|
| R-P7-I1 | 支持只戴 Apple Watch 的用户吗 | **支持**（车道 I）。已预注册的任务不改预注册，由车道 I 在 Apple 人群上复验，过不了预算的参数按来源分设 |
| R-P7-I2 | 单持用户夜里不戴表 | 要求戴表睡觉（引导页讲明）；没戴的夜按缺失；白天项照常 |
| R-P7-I3 | 健康 app 性别没填或选「其他」 | 维持现状：不建档案，提示去健康 app 设置 |
| R-P7-I4 | 妊娠、哺乳、激素避孕 | 读 HealthKit 生殖健康三类：只在本机、不落库（只进引擎快照）、不进导出与诊断、只对女性档案请求 |
| R-P7-I5 | 男女差异的误报预算 | 已预注册的不改；按性别的约束只进车道 I 的预注册；其余回放按性别分开报告 |
| R-P7-I6 | 旧款手表缺传感器 | 缺哪个就只关哪个通道 |
| R-P7-I7 | Historical permission to publish merges into `main` | **Superseded on 14 October 2026:** GitHub publication and merges require Roger's explicit authorization for the action. |
| R-P7-I8 | macOS 才能编的包与回放数字怎么验证 | 原为 GitHub Actions macOS；2026-10-02 起 runner 不可用，**改由 owner 的 Mac 跑 `tools/mac-close-out.sh`**（B6） |
| R-P7-I19 | 车道 I 开放问题 Q-I1…Q-I3 | 按推荐缺省：旧表 SDNN 先在实验室验、过预注册才用；一个档案一个夜间来源、不按夜混；对外描述为「Apple Watch 即可，WHOOP 可选」 |
| R-P7-I20 | T33 的按性别约束碰上 WHOOP 口径自己已超预算 | 对 Apple 的那一项约束改为「不高于同性别 WHOOP 值」，其余照硬预算（WHOOP 男性超额已由 T11 解决） |
| R-P7-I21 | T33a 健全性检查 (ii) 差 1 个百分点 | 事后修订、如实记录：加 (ii′)「入滤波的夜 ÷ 戴表的夜 ≥ 85%」，(ii) 或 (ii′) 过即可；预算与留出不动 |
| R-P7-I22 | 产品取向（UI 不要严密的数字，要趋势预测与大体提醒） | ① 推送精度与检出延迟是产品指标，触发推送的选参加精度护栏（不低于现行）；② 只推高把握的，低把握的只让画面变阴；③ 优先预报记分卡、准备度解释、行为归因与周报；④ T38 提前；⑤ 只影响画面的参数放宽预注册（写明依据、留出照跑），触发推送或通知的参数照旧先预注册；⑥ 负荷列、长期层细调排后 |
| R-P7-I23 | T37 第二部分怎么复验 | 车道 I 计划 T37「第二部分」：按性别硬预算、T16 生产 (m, n) 对 Apple、T21 生产设置的 possible 与 likely；两组种子都过则共用 |
| R-P7-I24 | T33b 执行口径 | 车道 I 计划 T33「T33b 执行口径」：活动能量进 `aw-` 行的 strain 槽、Apple 回归块三列、L∅ / L0 / L1 判定 |
| R-P7-I25 | Apple 夜的 HRV 质量 | 当夜 RMSSD 样本 < 3 → reduced；读不到样本数不降；WHOOP 的夜不看（Insights 1.2.0） |
| R-P7-H12 | T28 终版回放怎么判 | 阶段 7 计划 T28「执行口径」：`--final` 四段写第 37 节，硬预算逐条勾，不选参 |
| 2026-10-07 | WHOOP API 条款（B4） | WHOOP 书面许可（选项 A）；书面答复由 owner 存档，审核问到时附上。架构不改。选项记录在 [history/b4-whoop-terms-decision.md](history/b4-whoop-terms-decision.md) |
| 2026-10-07 | UI 设计 | 另开会话与 owner 讨论 UI（只讨论与记录、不写代码），决定记在分支 `claude/ui-design-discussion` 的 `docs/specs/ui-design-decisions.md`（D-UI-1…9）；全屏样稿 `docs/specs/ui-mocks/`，实施交接 `docs/plans/2026-10-09-ui-notebook-handoff.md`。动 UI 前先读 |
| 2026-10-08 | 第三方 SDK | **不接任何第三方统计、崩溃收集、广告或外部 SDK**：隐私标签一直是「不收集数据」。崩溃与耗电只用系统自带的（Organizer、MetricKit 只存本机）。守门 `ThirdPartyDependencyGuardTests` |
| 2026-10-08 | 最低系统 | 留 iOS 26，升 Xcode 27 也不改；iOS 27 的功能按系统版本开关 |
| 2026-10-08 | WHOOP 总开关 | 要一个彻底关掉 WHOOP 的开关以防变卦，排在后面（草案见第 5 节） |
| 2026-10-09 | UI 实施前 12 问 | 见 D-UI-10（A1…A12）与实施计划第 2、3 节（10 个例外、24 条实施缺省，owner 不在时按已有裁定定，回来可逐条改） |
| 2026-10-22 | Public release scope | The first public release is Apple-Watch-only; the WHOOP path is hidden from the public build through a compile-time variant (no runtime or remote switch) and stays available to Roger in an internal build. Release flow: TestFlight internal for daily use, App Review submission with manual release, art as a later reviewed build. Plan: [2026-10-22-public-release-apple-watch-only.md](plans/2026-10-22-public-release-apple-watch-only.md). Supersedes the 2026-10-08 "WHOOP 总开关" draft |
| 2026-10-23 | Release and adoption answers | Release-scope plan section 7 answered (public build without WHOOP; TestFlight internal + held App Store submission in parallel; 1.0.0; 9+; existing account; United States and EU; "14-day Trial"; review notes without a video; privacy policy on GitHub Pages). LP1 (nap-aware forecast) and LP2 (energy-only learning labels) are adopted: `claude/lanes-integration` is merged into the work branch once the UI tests are green. UI changes approved in principle (Home leads with the one-line verdict, onboarding cut to 5–6 pages, labels one size larger); screenshots go to Roger before they are final (D-UI-12; built on `claude/ui-refresh`, see "UI refresh" above) |
| 2026-10-23 | Public privacy policy | The public text drops the WHOOP sections (in-app `PrivacyPolicyContent` and `docs/privacy-policy.md`, word for word; new test `publicTextNamesNoWHOOP`). The hosted page is `docs/privacy-site/index.html`, generated from the doc; it is hosted at https://roger1of1.github.io/longroad-privacy/ (public repository `Roger1of1/longroad-privacy`, GitHub Pages; Roger created the repository), and `AppCoreConstants.Links.privacyPolicy` holds that URL. Update the page whenever the policy changes |


Note (19 November 2026): the row of 2026-10-08 on third-party SDKs is superseded by Roger's decision of 18 November 2026: an SDK may come in when he approves it by name (CLAUDE.md; RevenueCat and PostHog approved, not added).

## 4. 阻断与风险

| # | 项 | 状态 |
|---|---|---|
| B1 | Mac 上中断的车道未推送 | 已解除（2026-09-26 推送、全部接续合入） |
| B2 | 云端没有 Swift 工具链 | 有替代：`tools/linux-check/`（mirror.gcr.io 的官方镜像层）。Linux 上能编、跑的范围见 [architecture.md](architecture.md) 第 7 节；since TS-4 (1 November 2026) the full run is expected to be fully green (the fingerprints carry a glibc value) |
| B3 | 回放数字的平台差异 | 已定：Linux 与 macOS 的数学库末位可能不同，写进 `replay-results.md` 的数字与合入验证一律在 macOS 上跑；Linux 只做预览。TS-4 (1 November 2026): the fingerprint tests pin a glibc value beside the macOS authority and the decisions once for both platforms; bit-identity would need Longroad's own elementary functions (the report's option A, Roger's decision) |
| B4 | WHOOP API 条款（缓存期限） | 已解除（2026-10-07，书面许可） |
| B5 | WHOOP 应用审批（10 人上限） | 已解除（2026-10-08） |
| B6 | GitHub Actions 的 macOS runner 起不来 | 2026-10-02 起（run #53、#54 都没分到 runner，多半是花费上限）。**现行流程是 owner 的 Mac**（第 6 节）。owner 有空可在 GitHub Settings → Billing and plans 看 Actions 用量；恢复后 `macos-verify.yml` 照旧可用 |

Note (19 November 2026): since 14 November 2026 the Linux workflow ("Figure (Linux)") fails in 3-4 seconds without getting a runner, too (the outside review's D-1). Probably the same cause as B6 (Actions minutes or a spending limit on the private repository); only Roger can check Settings → Billing and plans ("Owner to-dos", above).
Note (5 December 2026): the Linux runners came back on 1 December with the month's new minutes (00:00 UTC; 16:00 on 30 November, Seattle): D-1's cause was the minutes, spent by 14 November. B6 was not tried again: `macos-verify.yml` runs only by hand, and a macOS minute counts as ten Linux minutes, so the Mac round stays on Roger's Mac. What `claude/ci-green` (merged into the work branch on 6 December) changes about the runs, and what they are expected to cost: its entry of 5 December 2026 and "Owner to-dos", item 1.

## 7. 有意的偏差与已知的小缺口（别当成 bug）

- **夜间来源**：`AppleNightlyReader` 直接实现 `WhoopReading` / `WhoopBackfillReading`，结算、回填、引擎服务不分来源（WHOOP 路径逐位不变）；
  夜间来源现算、不落盘（R-P7-I10）。已有 Apple 历史的人再连 WHOOP 不会自动换来源（有意），要在设置里换。
- **Apple 用户的准备度解释**：「昨天的负荷」是活动能量千卡数（无单位、按人的范围比），UI 定稿时标单位。
- **没有结算时**字幕沿用「等今晨数据」句，没有专门的「第一晚」文案（UI 定）。
- **通知落点卡片没有样稿 p7 / p8 的量值行**（周报「98 bpm」+ 四个周日的小图 +「92 on Sep 14」；负荷提醒「61 bpm」+ 七晚 +「usual 50–56」）：
  `NotificationLanding` 不带度量，要从通知 id 推周号 / 周期号（`weekly.<n>` / `acute.<cycleID>`）再读 `InsightsPort.weeklyDigest` / `series` / `report`
  （调研地图 map-ports-coverage 第 6 节、critique P11 的 `LandingMeasure`；周报窗口实为 8 周，不是样稿的 3 周）。实施计划第 4 节没列这个纯函数，
  做不做待 owner 定；要做就放 `Sources/AppPresentation/Readouts/`、带测试，卡片的初始化器不变。
- **详情层（图表与报告详情）还没有视图**，读口 `InsightsPort` 已接好；视图接上时一并补这几处输入（2026-10-09 清理时查到，都不影响场景屏与推送）：
  生产的 `SeriesInputs` 没填 `activityEquivalents`、`userTagged`、`reproductivePauses`、`experimentLocks`、`appleDeviceChanges`（图表少这几类标注）；
  `vo2SampleSD` 恒为常数 1.2、不是个人的 SD；`DataNoteKind.vo2HeatExcluded` 与 `.zeroStepHeartRateUnavailable` 没有产出方；
  SpO₂ 图表的带仍用 Insights 自己的滞后 MAD 规则，不是 T11 引擎的辅助基线。
- **回放 CLI 的坑**：`--preset smoke --output docs/replay-results.md` 会写进冻结的第 22 节、`--preset rf3 --output` 会覆盖冻结的第 15 节、
  `--acute-grid` 把 `--preset holdout` 当 full——写正式数字时只用各节节首写着的命令。
