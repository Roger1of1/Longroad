# Progress and handoff

> **Read this first when taking over.** This page holds the current state: what is where, the latest builds and checks, what
> Roger has to do or decide, his recent decisions, and the next steps. Update the part a step changes in the same commit as the
> step (CLAUDE.md, "Handoff discipline"). Below the current state come the entries of the last two weeks, newest first, and
> three standing sections (owner rulings, blockers, intentional deviations). Older entries are in the history folder, moved
> verbatim: those from 6 to 20 November 2026 in
> [history/progress-2026-11-06-to-2026-11-20.md](history/progress-2026-11-06-to-2026-11-20.md) (moved on 5 December 2026), those
> before, and the old sections 1, 2, 5 and 6, in [history/progress-before-2026-11-06.md](history/progress-before-2026-11-06.md)
> (moved on 19 November 2026); still older versions are in git history (`git show 14299a3:docs/progress.md`, before 9 October
> 2026). Phase summaries: [CHANGELOG.md](../CHANGELOG.md). Dates are Seattle dates; a time in UTC says so (CLAUDE.md, "Dates and
> times").
>
> When the current state changes, rewrite the lines below instead of adding a "Before that" chain: the story belongs in the
> dated entries.

## Current state (18 December 2026, afternoon, Seattle)

- **The work branch** `claude/sleepy-meitner-fcf9up` carries all the recent work, about 550 commits ahead of `main` (Roger,
  17 November 2026: a TestFlight build should have everything). Its latest additions: on the morning of 18 December the
  drawn widget made the test builds' one Home Screen widget, under the Hillside Walker's name (Roger: "只留会动的"), and on
  the afternoon of 17 December its motion test taken out of the Beta's gallery (Roger: "把多余的widget删掉就只剩下成品"; the
  bullet on the widgets below); Three Ages v4 on the night of 16 December (`claude/v4-integration`, merged as `1ceb5c1f` at Roger's
  word; the next bullet) and, on the morning of 17 December, a fix found while reading it against the scene Home (the
  words keep off the drawn figure at its drawn height, SceneRendering 3.38.0); the moving widget's fix of 7 December; and
  on 6 December, with Roger's approval, `claude/ci-green`, `claude/tour-slopes` and `claude/slope-lean`, the slope lean A
  adopted, and the repository kept for the long run (the round's unchanged screenshots kept as committed, one command for
  the checks and a hygiene check on every push, the names a phone keeps data under pinned by a test). The last full green Mac
  round was on `9d93520a` (17 December, results `c49c4b0d`): it built all of that but the two changes to the widgets' gallery
  (17 and 18 December). A shorter round on 18 December (`c806f1c8`, at `90bf4a71`) ran the package tests on them, green,
  and built Debug; their Release, Internal and Beta builds and the release harness are still owed ("Checks" below).
  What the branch holds, by area:
  - the action pruning: the figure's packs by age, energy and recovery (14-15 November);
  - product v3 (merged 17 November): the scene Home in Internal and Beta (their default), the Notebook hub and the metric pages
    in every build, the public one included (Roger, 19 November: the Notebook is for everyone);
  - the UI plan (Roger's twelve decisions of 20 November; joined 24 November), the UI text pass (28 November) and the
    Notebook's fit on every phone and text size (30 November);
  - the drawn frames: the scene Home's figure (1 December) and the drawn Home Screen widget, Internal and Beta only (D-UI-21;
    [handoffs/widget-animation.md](handoffs/widget-animation.md));
  - the four kinds of slope and the drawn figure on the ground (2 December), the idle moves composed from one table (2 and 3
    December), the slopes and seats in the screenshot tour (5 December) and the drawn figure's lean into the slope (6 December);
  - Three Ages v4 (16 December): the grown-up's and the older man's new drawings, their rests that blink and their drawn
    changes of posture ([handoffs/v4-integration.md](handoffs/v4-integration.md));
  - the pricing baseline and the subscription plan, as documents only (below; the code is on `claude/pricing-storekit`,
    merged at launch). Another session brought that branch up to `0db3657b` on 5 December (01:02 to 01:34, Seattle).
  The way in for a reviewer: [handoffs/2026-11-20-review-guide.md](handoffs/2026-11-20-review-guide.md) (written on 19 November;
  the entries below say what came since).
- **Three Ages v4** is in the work branch since the night of 16 December 2026 (Roger, about 22:10: merge
  `claude/v4-integration`, run the full Mac round, report). It is the character baseline (Roger, 14 December; "可以，放进去吧",
  15 December): the grown-up's and the older man's v4 drawings on the scene Home and the widget, as still rests that blink,
  and their drawn transitions of posture on the scene Home (SceneRendering 3.37.0). One page sums it up, with what the Mac
  round must check, the phone checklist, six choices made without Roger and one open point for him:
  [handoffs/v4-integration.md](handoffs/v4-integration.md). One fix since, on the morning of 17 December: v4's older man
  is drawn taller than the space the scene Home's words left over the figure, so that space now follows the drawn frames'
  height (SceneRendering 3.38.0; the entry of that morning). The full Mac round Roger asked for ran on 17 December on
  `9d93520a`, v4 and the fix together, and was green (the entry of that midday). **Owed:** the widget's simulator check
  (running on Roger's Mac at about 13:00 that day), then Roger's look on a Beta (Next steps, item 3).
- **The widgets a build offers.** Roger, about 13:05 on 17 December 2026: "能不能把多余的widget删掉就只剩下成品"; asked
  which of the two left is the finished one, about 08:35 on 18 December: "只留会动的".
  - Release: the Hillside Walker alone, the painted scene in all five sizes, as ever.
  - Beta, the build testers get: one Hillside Walker on the Home Screen, the drawn figure that moves (small and medium:
    the drawn widget under the Hillside Walker's name and description), and the painted scene's Hillside Walker in the
    three Lock Screen sizes only.
  - Internal: the same, and "Longroad — motion test (MVP)", a test widget that the simulator check films there
    (`LONGROAD_MOTION_TEST`, project.yml).
  - Until 17 December Beta's Home Screen gallery had three: the still Hillside Walker, "Longroad — drawn figure
    (prototype)" and the motion test.
  - Both changes are checked on Linux and pushed (`2fe46b65` and `6f278c77`; the entries of 17 December, afternoon, and
    of 18 December, morning). On a Mac so far: the package tests, green, and the Debug build (the round of 18 December,
    14:44 to 15:16). **Owed:** Release, Internal and Beta with zero warnings and the release harness (that round's
    command lacked `--with-app`: the entry of 18 December, afternoon); the widget's simulator check (running on Roger's
    Mac from 15:17; its verdict comes by his paste); then the one Beta that carries both (Next steps, item 3). **Open,
    for Roger:** whether the finished widget keeps its line of diagnosis over a still picture (Owner to-dos, item 18).
- **Branches not merged.** `claude/ground-contact` (another session, 13:46 to 14:43 on 3 December, four commits from
  `c841ef48`, waiting for a Mac round): the scene Home's drawn figure bent to the slope by a Metal shader (`standOnSlope`) and
  a level ground under the widget's figure, with each clip's ground measured by `tools/widget-bake/ground_contact.py`. It does
  what the work branch's own ground contact (SceneRendering 3.32.0, 2 December) and the widget's bend (`815cc6e3`) do, another
  way, so one way has to be chosen before it comes in. Also not merged: `claude/pricing-storekit` (at launch), the drawn
  frames' earlier lanes and their generation kit (`claude/drawn-frames-gen`, `claude/drawn-frames-next`,
  `claude/drawn-frames-r9`, `claude/v3-frames-*`, `claude/v3-figure-frames*`), `claude/source-clips-transfer` (the paid
  sources, for the T7) and two `-wip` safety copies of 10 November. Roger deleted the 24 branches wholly in the work branch
  on the evening of 6 December (D-18, by 20:38): GitHub keeps 15, `main`, the work branch and these 13. Four of the deleted
  (`claude/ci-green`, `claude/tour-slopes`, `claude/slope-lean`, `claude/integrate-drawn-packs`) were merged here only; the
  push of that evening put their commits on GitHub, in the work branch.
- **A second session works on the UI** (Roger, 4 December 2026: "我叫新的 agent 去做 UI。你们各做各的"): the App's screens, among
  them the age page's advice by reason, which Roger approved that night (the entry of 4 to 5 December). This session keeps to
  the widget, the drawn figure's code, the tools and the documents.
- **`main`** is at `515231d2` (Roger1of1/Longroad#6, merged at 23:10 on 13 November 2026). Nothing since is in `main`. Draft
  pull request Roger1of1/Longroad#7 (`main` ← the work branch) is open for the outside team's line comments (D-15). A merge
  needs a green Mac round on the branch's final head and Roger's explicit approval.
- **Versions:** ModelEngine 2.19.0, AgeEngine 3.7.0, SceneEngine 3.14.0 (the four kinds of slope, 2 December 2026), Insights
  1.4.0, SceneRendering 3.38.0 (the scene Home's words kept off the drawn figure at its drawn height, 17 December 2026;
  3.37.0 the drawn figure's transitions of posture, Three Ages v4, 16 December; 3.36.0 the drawn
  widget's shadow and its figure without the pale box, 3.35.0 the drawn figure's lean into the slope, 3.34.0 the drawn
  widget's weather and slope; the numbering since product v3 is in
  [architecture.md](architecture.md) and the CHANGELOG).
- **Checks:**
  - **The latest Mac round, at `9d93520a`** (results `c49c4b0d`, 09:42 to 12:22 on 17 December 2026; Roger started it by
    hand), was green, slow tests included: 5,552 package tests in 848 suites with `DV_SLOW_TESTS=1` (2 known issues), 0
    warnings in Debug, Release, Internal and Beta, the release harness clean (the 415 loop fonts and the 28 frame files of
    the drawn Home in Internal and Beta, none in Release), and the UI suite (119 run, 20 skipped, 0 failures) with the Pro
    Max fit test. It built Three Ages v4, the fix of 17 December and the widget's fix of 7 December for the first time on
    a Mac. Of 271 screenshots 64 changed: 6 show v4's grown-up and older man on the scene Home, the other 58 what moves
    in every round (the weather's animation in 46, the classic Home's walking step, a clock time, the build number, a
    progress dot, the first run's timing). The entry of that midday has every number. A merge still needs a round on its
    final head.
  - **Since that round:** its record (documents) and two changes to the widgets' gallery, each checked on Linux (its
    entry): on the afternoon of 17 December the motion test's own compile flag (project.yml, the widget's bundle and the
    test's file, the release harness, the guard tests); on the morning of 18 December the Hillside Walker's sizes by
    build and the drawn widget's name (the two widgets' declarations, the release harness's needles, the guard tests,
    the simulator check's gallery name).
  - **The round of 18 December, at `90bf4a71`** (results `c806f1c8`, 14:44 to 15:16; Roger started it by hand): the
    package with its tests and the Debug app and widget built, 0 warnings; the fast suite green, 5,554 tests in 848
    suites with 2 known issues, which is every `@Test` line of `Tests/`; the Python tools' tests passed. It did **not**
    build Release, Internal or Beta and did not run the release harness: its command had `--skip-replay` alone, and
    those come with `--with-app` (the entry of that afternoon; [working-with-roger.md](working-with-roger.md), "A round
    without `--ui-tests` builds Debug alone"). Owed before the Beta: those three builds with zero warnings and the
    harness (`--with-app --skip-tests --skip-replay`), and the widget's simulator check, whose UI test looks for the
    drawn widget under "Hillside Walker" for the first time (chained after the round, running from 15:17; its verdict
    comes by Roger's paste; it also stands in for the check on `4f3792f8`, whose verdict was never reported here). Then
    Roger's look on his phone, on that Beta.
  - **Before every push:** `tools/check.sh` (about 3 minutes; `--full` adds the Swift package and the app's type-check, about
    45, before a Mac round), all passed on 6 December. GitHub then runs `tools/repo-check/repo_check.py` on every push
    ("Repository check", new on 6 December: conflict markers, broken links, secrets, large files, Python 3.9).
    `StoredNameGuardTests` keeps an update from losing what a phone holds under a renamed key, kind or file.
  - **GitHub Actions** has runners again since 1 December; it had none from 14 to 30 November, as the month's minutes were
    spent by 14 November (review D-1). `claude/ci-green`, merged on 6 December, makes both Linux workflows pass and run less,
    about 1,200 to 1,400 minutes a month, within the 2,000 of GitHub Free: the figure job's app probe only on `main` and by
    hand, the tools job only on the work branch and `main` ("Owner to-dos", item 1). On the push of `3d3d9aba` (20:42 on 6
    December) all three passed: "Figure (Linux)" in 14 minutes (without the app probe, as (b) sets), "Tools and logic
    (Linux)" in 7, "Repository check" in under one. Xcode Cloud's weekend check builds on Xcode 27.1
    ([xcode-cloud.md](xcode-cloud.md)).
  - **The widget's simulator check** at `7b4ff08d` (it builds Internal, since 17 December the only build with both
    drawn widgets): both draw the figure in every screenshot and change action; the timed check found 88 of 88
    screenshots in the sequence's phase
    (`docs/ui-screenshots/widget-sim-7b4ff08d/`). The simulator cannot show the phone's flicker. The check cannot set an
    age or a posture either: its erased simulator has no snapshot, so both widgets draw the child. After v4 it still shows
    that the fonts register and the child moves within the memory limit; the grown-up's and the older man's v4 packs are
    seen on Roger's phone (the entry of the night of 16 to 17 December).
- **TestFlight:** the latest upload on record is Beta 1.0.0 (2258.2) from `49332d05` (2 December 2026). Beta 2290.2
  (`0db3657b`) was skipped (Roger, 20:41 on 6 December: "跳过"), and no upload from the heads of 6 and 7 December is
  recorded. Beta 2332.2 (`4f3792f8`, the head that records the green round of 17 December) was never uploaded
  (Roger, about 14:46 on 18 December: "2332.2 还没传") and is skipped, as recommended to him that morning: one Beta
  instead of two. The next Beta comes from the work branch's head once its shipping builds, the release harness and the
  widget's simulator check have passed ("Checks" above); its number is the commit count there. It carries the widget's
  fix of 7 December, Three Ages v4, the fix of 17 December and the gallery with one Hillside Walker (Next steps, item
  3). Every upload: [release/builds.md](release/builds.md).
- **The drawn widget** (details: [handoffs/widget-animation.md](handoffs/widget-animation.md)): sequences A (walk, stop,
  stretch, 10 s) and B (a tired yawn, 6 s) and the six loops on relay lanes at 10 fps, the idle cycles on hold lanes composed
  from the app's moves table (3 December), and since `815cc6e3` the painted scene's sky, hill and weather behind the moving
  figure, with the figure bent to the slope; since 7 December the figure at full strength with no pale box round it, and the
  painted scene's shadow under it. Since 16 December the grown-up's and the older man's packs are the v4 walks and run, and
  their stand and seat are cycles (the still rest on hold lanes, its blink on relay lanes): 415 fonts, 20,129,856 bytes of
  the 25,000,000-byte budget (487 fonts and 24,580,376 bytes before). Open:
  - the phone's verdict on all of it, memory and battery on a device;
  - the older man only sits (Roger, 7 December): since v4 his rest is one still picture that blinks (Roger's rule of 15
    December: no breathing loop), and no idle move of his or the grown-up's is drawn (only the child's three); which moves
    come first, and their cost, wait for Roger (Owner to-dos, item 16);
  - Roger's report of 4 December that the picture changes only when he swipes to its page: a question to him (the entry of 4
    to 5 December) decides whether iOS's snapshot or the widget is at fault.
- **Toolchain:** the Mac builds with Xcode 26.3 (iOS 26.2 SDK), so every upload warns; from April 2027 App Store Connect takes
  only iOS 27 SDK builds. The upgrade is proposed for December 2026
  ([release/xcode27-upgrade-and-energy.md](release/xcode27-upgrade-and-energy.md), first section; to-do 7). The rounds' build
  cache is on the T7 (CLAUDE.md's command; working-with-roger.md).
- **The outside review** of 19 November 2026: 179 items against `0fd5c496`, none that crashes the beta or lets health data leave
  the phone. Six lanes fixed them that night; one note per lane in `docs/reviews/2026-11-20-fixes-*.md`. Roger's answers are
  below; what only he can do is under "Owner to-dos".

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

Only Roger can do these. Each has a recommendation; anything he leaves unanswered follows it.

1. **The Actions minutes (D-1).** The runners came back on 1 December with the month's new minutes; November's were spent by
   14 November, and every job then failed in seconds. December's first four days spent about 900 minutes, nearly all on
   "Figure (Linux)" (a second run of each push through the draft pull request, and runs cut off at 40 minutes): at that pace
   the 2,000 a month of GitHub Free last about nine days. `claude/ci-green` (5 December 2026) runs that job only on pushes to
   the work branch and `main`, never twice for a pull request from this repository, and lets it finish; "Tools and logic
   (Linux)" runs at last. Recommendation, and the default the branch applies: (b), within the 2,000, free. Roger may choose
   (a) instead.
   - **(b), the default, free:** the figure job's app probe (its 77 seam checks, about 67-90 minutes) only on a push to `main`
     and by hand; on the work branch's pushes the job is the intake and the tests (about 18-24 minutes). The tools job only on
     pushes to the work branch and `main`. A lane, and the work branch's session before a figure push, runs the probe and the
     Python tests itself. Expected, from the pushes of 20 November to 3 December: the figure job about 510-650 minutes a month
     on the work branch (33 runs) and about 170-230 on `main` (two merges a month, 85-115 minutes each, as in November), the
     tools job about 380 (68 runs of 6 billed minutes; its first run on GitHub took 5.3), the logic job about 100 (30 minutes
     a push while the pull request into `main` is ready for review): about 1,200-1,400 in all. A run by hand with the probe
     costs 85-115.
   - **(a), pay the overage:** the probe on every figure push to the work branch and the tools job on every lane's push again:
     about 3,200-3,700 minutes a month, so a spending limit above zero (only Roger sees the plan and the usage, in GitHub's
     billing settings; a Linux minute costs under one US cent: under about 20 dollars a month). What it gains: a seam or hole
     in the rig's drawing, or a broken Python tool, shows on GitHub within two hours of the push that made it, on a lane's own
     branch too, rather than when a session runs the steps itself or at the next merge into `main`.
   - **(c), a self-hosted runner** (the Mac mini; D-13), which uses none of the hosted minutes.
   If runs start failing in seconds again before the month is out, its minutes are spent: the sessions run the checks
   themselves until the next month. (The probe's times above are from before the night of 5 December, when its seam check was
   made about four times faster on one processor, and parallel: the whole probe took 23 minutes in a cloud session with four
   processors, so its runs should cost well under them; GitHub's own runs will tell.)
2. **An App Store Connect API key on the Mac (D-12).** Every upload is clicked through the Organizer by hand (six builds in four
   days). With a key (`~/.appstoreconnect/private_keys/AuthKey_<KEY ID>.p8`, its IDs in `~/.config/longroad/asc.env`, never in
   the repository) `tools/testflight-upload.sh` uploads by itself; or Xcode Cloud archives and uploads.
3. **Settled: the illustrator's consent (B-1).** Roger, about 00:20 on 5 December 2026 (Seattle), to the outside session:
   "她已经全部授权了不要折腾了" (she has granted everything; stop pursuing it). Nobody raises it with him again: not a written
   document, not its scope, not her look at the generated frames before they ship (the questions this item asked since 16
   November). `Widget/DrawnFigure/PROVENANCE.md` records it since 6 December 2026, as do D-UI-23, the drawn handoffs and the
   reviews that listed it.
4. **The paid source clips (B-30).** Decided on 19 November (the owner decisions above): on his T7, in "Longroad 生成素材
   (generation sources)/2026-11", copied from the transfer branch `claude/source-clips-transfer` with every SHA-256 checked. No
   entry records the copy yet; it needs a Mac session with the T7 connected. Recommendation: with the next Mac round.
5. **The attribution SDK by name** (the pricing baseline's open item): Apple Ads' own attribution first; any SDK needs his
   approval by name (CLAUDE.md).
6. **The build machine (D-13).** The Mac mini is the only machine that builds, has about 11 GB free, and its cache shares the
   T7 with his own files. Free space on the Mac or give the cache a drive of its own; later a self-hosted runner or Xcode Cloud
   can share the load.
7. **The Xcode 27 date (D-5).** Upgrade macOS (Tahoe 26.6 or later) and Xcode in December 2026, after freeing disk space
   ([release/xcode27-upgrade-and-energy.md](release/xcode27-upgrade-and-energy.md)).
8. **A look at the widget on the next Beta** (2290.2 was skipped on 6 December): Three Ages v4 by its phone checklist
   ([handoffs/v4-integration.md](handoffs/v4-integration.md), "The phone checklist (Beta)"); the seated figure without the
   pale box and
   with a shadow under it (the entry of 7 December); and the question of 4 December about the swipe: does the figure move
   while he watches and only jump as the page arrives (the system shows the page's last picture during the swipe), or stay
   still until he swipes away and back (a bug of ours)? The entry of 4 to 5 December. A screenshot of the box as it was, if
   he still has one, would confirm its cause.
9. **The subscription plan's open decisions**
   ([plans/2026-11-20-subscription-analytics-plan.md](plans/2026-11-20-subscription-analytics-plan.md), section 6: what is paid,
   the web price, the region, the business, the source of truth, how the web button is turned off, the build variants for
   testing, the two promises to retire). None blocks before the pricing code is written; decision 9 is needed at launch.
10. **Tags for the uploads (D-11, optional):** `testflight/<build>` tags as proposed in [release/builds.md](release/builds.md);
    pushing them needs his go.
11. **Still open from before 6 November** (unchanged; the details are in the history file's section 5, item 4, "Waiting for
    Roger"): LP6 (decisions LP6-Q1–Q12) and the remaining LP4 items in the
    [research handoff](plans/2026-10-14-state-energy-research-handoff.md); the two draft preregistrations awaiting approval
    ([behaviour week](plans/2026-10-30-behavior-week-sunday-night-preregistration.md),
    [SWC early phase](plans/2026-10-30-swc-early-phase-cold-start-preregistration.md)); after the Apple acute-gap Mac run,
    the decision by its section 9; TS-6's follow-ups; the release-scope plan's section 7, items 5–11; whether Settings hints at
    an "unusual" cross-source offset; the shape of the age `dataNotes` source label; the focus-end stretch's version and its
    closed eyes; WHOOP one-tap sign-in (waiting on WHOOP).
12. **The UI plan's open questions** ([handoffs/2026-11-24-ui-plan.md](handoffs/2026-11-24-ui-plan.md), "Open, for Roger" and
    "What only a phone can show"):
    - **The first day on a phone:** install the Beta fresh on a phone whose Apple Watch holds months of nights, and watch
      from Health access to the first picture. It decides whether the last onboarding page may say "Your first picture
      arrives today". Recommendation: before the Beta goes to anyone else.
    - **Deleting the classic Home** (the plan's change 1, last step) changes Release and needs his yes. Recommendation: keep
      it until he has seen the scene Home through a first day on his phone; it stays until he says so.
    - **"Hillside" or "picture"** in the English first-run strings (Chinese says 画 in both). Recommendation: "picture".
13. **The UI text pass on screen** (in the work branch since 28 November 2026): a look at its screens, on his phone or in the
    round's screenshots (`docs/ui-screenshots/`): the scene Home without the why line, the Notebook without glosses, the tour's
    example, the focus card and the session-end sheet.
14. **The Notebook's fit** (merged into the work branch on 30 November 2026; entries below): his phone is an iPhone 17 Pro under
    Display Zoom (he said so that morning; the 320-pt layout the guard checks). The round of 3 December ran the fit test green;
    a look at its screenshots (the six tour stops and the Pro Max pictures, `fit_*`) and, on his phone, the "Last 7 days" tab
    and the "You, today" page at his own text size.
15. **Done: the 24 merged branches deleted (D-18).** Roger ran the command on the evening of 6 December 2026 (by 20:38,
    Seattle): GitHub keeps 15 branches (`main`, the work branch, the 13 not merged). The four merged here only
    (`claude/ci-green`, `claude/tour-slopes`, `claude/slope-lean`, `claude/integrate-drawn-packs`) reach GitHub again inside
    the work branch with its next push.
16. **The older man's and the grown-up's idle moves (a paid generation).** Roger, 7 December 2026: the widget's figure acts
    too rarely ("我一直看着那个老人是在坐着"). Only the child's idle moves are drawn (3 of the 24 planned in
    `tools/drawn-moves/moves.json`); the older man's 8 and the grown-up's 10 are planned, not drawn, and since Three Ages v4
    (16 December) their rests are still pictures that only blink, so whatever is drawn is drawn in v4. Drawing is paid
    generation (Veo 3.1 on Replicate, 0.80 dollars a 4-second clip; the ages lane spent about 2.90 dollars a delivered pack):
    about 25 dollars for the older man's 8, about 30 for the grown-up's 10. Talked over with Roger on 14 and 15 December,
    nothing decided:
    - the seated moves first, the older man's before the others: a figure sits once the person has been still for ten
      minutes (`PostureMapper`), so the seat is what a glance at the phone mostly shows;
    - a few moves of character (adjusting the red scarf, a look into the distance) beside the moves that show the body's
      state, which would amend his rule of 14 November 2026, and moves played in a set order as short phrases (code only);
    - the widget takes a new move only with a larger font budget and a memory reading on a phone: a move of 3 to 4 seconds
      is about 1 MB or more.

    Recommendation: after the v4 round and his look at v4 on his phone, the older man's seated moves first. Nothing is
    generated before his go.
17. **Three Ages v4: six choices to confirm, and one open point** ([handoffs/v4-integration.md](handoffs/v4-integration.md),
    "Choices made without Roger" and "Open for Roger"). The choices: no scrolling road on Home (stops and starts play in
    place); the joins dissolve on a slope instead of cutting; the last posture is kept in memory only; the grown-up's run has
    no transition; only the played frames of the transitions are in the repository; the tired and recovering rests blink
    too. The open point: `google/nano-banana` made several keys and the belly edit, and the rights section of
    `Widget/DrawnFigure/PROVENANCE.md` does not cover that service yet. Recommendation: keep the six as built, and add the
    service's terms to that section before any public release.
18. **The finished widget's line of diagnosis.** Which widget is the finished one is settled: asked at about 13:20 on 17
    December 2026 (after "能不能把多余的widget删掉就只剩下成品"), Roger answered at about 08:35 on 18 December: "只留会动的",
    the recommended way. Built that morning (the entry of 18 December): on the test builds' Home Screen only the moving
    widget, named "Hillside Walker" / "山坡小人"; the still one keeps its Lock Screen sizes there and everything in the public
    build. **Still his to say:** when its figure cannot move (the beta Settings' switch, Reduce Motion, the Always-On
    display, a clip the build cannot play), the widget draws a still picture and writes one line at its top edge that says
    why ("■ still: Reduce Motion is on · full colour"). Keep that line on the finished widget, or take it out?
    Recommendation: keep it while the builds are test builds (it is the only thing on a tester's phone that says why a
    figure stands still, and the tester guide asks for it in screenshots), and take it out when the drawn figure goes to
    the public build. Not asked yet (one question at a time: first the Mac round on this change).

## Next steps (18 December 2026)

1. **Done: Beta 2290.2 skipped** (Roger, 20:41 on 6 December: "跳过") and the branch pushed that evening.
2. **Done: the Linux checks on GitHub** passed on the push of `3d3d9aba` (20:42 on 6 December), the first runs with
   `claude/ci-green`'s settings: "Figure (Linux)" in 14 minutes, "Tools and logic (Linux)" in 7, "Repository check" in
   under one.
3. **The next Beta: one, with everything since 2 December.** Three Ages v4 (16 December) and the fix of 17 December
   (the scene Home's words and the drawn figure's height, SceneRendering 3.38.0) passed the full Mac round on `9d93520a`
   on 17 December, with the UI tests and the slow suite (results `c49c4b0d`). The two changes to the widgets' gallery
   (no test widget in the Beta, 17 December; one Hillside Walker on the Home Screen, the drawn one, 18 December; Roger:
   "只留会动的") passed the package tests on a Mac on 18 December (`c806f1c8`). Beta 2332.2 is skipped (Roger, 18
   December: not uploaded). Owed, in this order:
   - the widget's simulator check on the head (`tools/widget-sim-check.sh`; chained after the round of 18 December,
     running from 15:17; Roger pastes its last lines). Its UI test looks for the drawn widget under "Hillside Walker"
     for the first time: a failure to find it stops the check at that step, with the labels SpringBoard showed. It
     films the child only (the entry of the night of 16 to 17 December): it shows that the 415 fonts register and the
     child still moves, not v4's grown-up or older man;
   - the shipping builds and the release harness, which the round of 18 December left out:
     `tools/mac-close-out.sh --with-app --skip-tests --skip-replay` (Release, Internal and Beta with zero warnings; the
     harness, which now also refuses a Beta with the test widget);
   - the Beta: Roger archives the head (`tools/testflight-upload.sh`, which checks the archived app with the harness
     once more) and uploads it from the Organizer. Its row goes into [release/builds.md](release/builds.md);
   - his look on his phone: the Home Screen gallery shows one "山坡小人", which moves; a drawn widget placed before is
     still there; a still one placed before is blank or gone. Then the v4 phone checklist
     ([handoffs/v4-integration.md](handoffs/v4-integration.md)), with each v4 pack put on the widget by Settings'
     "Widget clip (beta)" row; the widget's figure without the pale box and with a shadow under it; the lean in motion;
     the widget's weather and slope; and the swipe (item 4).
4. **The swipe** (Roger, 4 December: the widget's picture changes only when he swipes to its page): his answer to the question
   of that night says which of three causes it is (the entry of 4 to 5 December).
5. **The UI session's work** comes in from its own branch; this session stays out of the App's screens.
6. **Before a merge into `main`:** a green round on the final head (the round of 17 December ran on `9d93520a`, slow tests
   included; its records and the two changes to the widgets' gallery of 17 and 18 December lie on top of it), Roger's
   approval for that merge.
7. **Before launch:** the Xcode 27 upgrade and the widget re-checked on it; the drawn widget's code and copy kept out of
   Release or the claim corrected (W-2, A-38); if the drawn figure goes to the public build, which widget kind draws its
   Home Screen sizes and whether the line of diagnosis stays ([handoffs/widget-animation.md](handoffs/widget-animation.md),
   "One Hillside Walker on the Home Screen"; Owner to-dos, item 18); the StoreKit 2 pricing code on
   `claude/pricing-storekit`, merged only when Roger says the app is ready; the two retired promises reworded (plan
   decision 9); the App Store material ([release/app-store-submission.md](release/app-store-submission.md), section 8).
8. **Device checks** still owed from earlier work: [field-validation.md](field-validation.md) items 76–79 and those the wave
   notes list (the walk's 30 fps and battery, the stretch, a time-zone change, a second Watch, the update latency), the lr-inspect
   6f check of LP4 Step C on Roger's store.
9. **Repository weight (review D-14, partly done on 6 December).** The round's screenshots, 2.24 of the 2.82 GiB of history,
   no longer churn: the status bar is pinned and an unchanged picture keeps its committed bytes (`tools/screenshot-diff`,
   the entry of 6 December afternoon). Still open, each for its lane and Roger's yes: a pin for what still moves in the
   tour's pictures, and MP4 instead of GIF for new mocks (`docs/specs` is 283 MB, 121 MB of GIFs). The round of 17
   December, the first to be compared with pinned pictures, added 64 (24 MB), and measured what moves: the weather's
   animation alone in 46 of them (the sun's rays, the rain, the stars; nothing pins it), the classic Home's walking step
   in 3 (the walk is not pinned, the posture clips are), a clock time, the build number and a progress dot in 7, and the
   first run caught before or after its history fetch ends in 2. Pinning the weather like the figure (`-DVFigureAt`)
   would leave about 12 a round besides real changes. No history rewrite.
10. **Update safety, the rest (proposed 6 December).** The stored names are pinned (`StoredNameGuardTests`); the events' own
    payloads are not. A "lived-in" store: the current version fills a store with every kind of row and App Group value,
    the store is kept in `Tests/` beside the Xcode 26.3 and 27.1 fixtures, and every later version must read every row back
    without loss. A Mac job of about an hour; after the next round, with Roger's yes.

## For an outside review (20 November 2026)

**For an outside review (20 November 2026, Roger: "所有进度全推git，我会派另一个团队去审查"):** everything is on this branch.
The way in is `docs/handoffs/2026-11-20-review-guide.md`. Committed with it:
- the scripts that generated the drawn widget frames on Replicate, for provenance (`tools/widget-bake/generation/`, no token);
- the two research reports that had stayed outside the repository (`docs/research/2026-11-01-backend-prediction-improvements.md`,
  `docs/research/2026-11-17-idle-animation-glanceable-pet.md`).

## The last two weeks: entries, newest first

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
the gallery with one Hillside Walker.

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
1.0.0 (2332.2). Neither the check's verdict nor the upload is known here yet.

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

## The moving widget: no pale box round the figure, and a shadow under it (7 December 2026, morning, Seattle)

- **Roger's report**, on Beta 2258.2: "现在小组件上，就是那个小人坐着的时候，他没有影子，反而是有一个透明的方框，就是淡颜色的。
  这是一个 bug，肯定要改。然后包括小组件的人，他动的频率也不高。我一直看着那个老人是在坐着，这些都要修改。"
- **The box.** Since 20 November 2026 the light picture (the moving widget's) faded a figure with a wide body-age range, or a
  sketch, without a group effect over the timers: it drew the backdrop again over the figure's box at 1 − α. Off the figure
  that copy should not show; on the phone it showed as a pale box the size of the clip's picture (likely WidgetKit draws a
  still view laid over live timers as a layer of its own, which does not match the backdrop under it; not provable off the
  phone). Removed: the moving figure is drawn at full strength with nothing over it; the fade stays with the app and the still
  widgets. A screenshot from Roger would confirm the cause (asked for).
- **The shadow.** The light picture drew none. Its backdrop now lays the painted scene's pool under the figure, as the app lays
  one under its drawn frames: the rig's still pose at the clip's age (`WidgetStoreAccess.figureBody(level:)`), lit by the
  picture's light, on the hill and under the line. The painted scene multiplies the pool over the hill with a view blend; the
  light picture keeps to plain pictures, so it multiplies the pool's pigment by the hill wash's mean colour first
  (`WatercolorArt.Shadow.hillTint`) and lays it with a plain opacity. Details and the pitfall:
  [handoffs/widget-animation.md](handoffs/widget-animation.md), "The pool of shadow, and no veil".
- **Versions and checks:** SceneRendering 3.35.0 → 3.36.0 (the drawn widget only; the app, the painted widgets and Release
  draw as before). New and changed tests in `SceneDrawnFigureTests` (Mac). Here: the stub type-check of the app, the widget and
  the Mac-only tests (`tools/linux-check/app-typecheck/run-all.sh`; the stub SDK gained `GraphicsContext.addFilter`,
  `Filter.colorMultiply`, `CGImage.colorSpace` and `CGColorSpace.model`) and `tools/check.sh`. Owed: a Mac round and the
  phone.
- **The older man who only sits.** Each age plays its drawn loop on the widget. Only the child has drawn idle moves (3 of the
  24 planned in `tools/drawn-moves/moves.json`: the seated yawn, the stretch, the standing yawn), and only his tired seat is
  baked as a widget cycle that rests and acts. The older man's 8 moves and the grown-up's 10 are planned but not drawn, so the
  older man sits and breathes. Drawing them is a paid generation: Roger's go is asked for (Owner to-dos, item 16).

## The round on `3d3d9aba`: green, and the slopes and seats seen (6 December 2026, 20:54 to 23:34, Seattle)

- **Run by Roger** in Terminal with CLAUDE.md's command, once the command of the entry below had made room on the Mac's own
  disk (the round's own check of it then passed). macOS 15.7.7, Xcode 26.3. The round's result commit, `f53b9fa2`, went up
  on top of `67ef1227`, pushed from here while it ran: the script rebases its result commit when the push is refused, as it
  should.
- **Results:**
  - the package and its tests built; 5,535 tests in 847 suites with `DV_SLOW_TESTS=1`, 2 known issues (28 minutes), among
    them `SceneDrawnFigureTests`, the render test of the widget's bent figure;
  - the Python tools' tests (the round ran `3d3d9aba`'s list, without the disk room's new suite);
  - the app and the widget: 0 warnings in Debug, Release, Internal and Beta; the release harness clean (Release with no drawn
    file; Internal and Beta with the 487 loop fonts, the widget's 6 drawings and the drawn Home's 16 frames);
  - the UI suite: 119 run, 20 skipped, 0 failures (89 minutes); the fit test on the iPhone 17 Pro Max: 4 run, 0 failures.
- **The screenshots:** 271, the first set with the status bar pinned at 9:41. 264 changed once, for nearly all first at the
  status bar's row (the clock), and 7 are new. From the next round, a picture that shows the same keeps its committed
  bytes.
- **The seven new pictures, looked at:** on the scene Home the grown-up walks up Care's 11°, leaning a little into it, both
  feet on the line. Seated on Care's uphill, on Go's downhill and on the steep slope in the rain, the seat and the heels
  rest on the ground, and the child's hand behind on the last two. On the classic Home the grown-up stands on the uphill in
  the card's picture, in English and Chinese, and the card's text is whole.
- **Next:** Beta 1.0.0 (2316.2), archived by Roger (Next steps, item 3), then his phone.

## The round stops short of room on the Mac's disk; its message now says what to clear (6 December 2026, evening, Seattle)

- **What happened:** Roger started the round on `3d3d9aba` (macOS 15.7.7, Xcode 26.3) soon after the push. It stopped
  before building anything, as `tools/mac-disk-room.sh` should: "only 5622 MB free on the Mac's own disk after clearing the
  regenerable caches; 6144 MB are needed". The largest folders in `~/Library/Developer` were `CoreSimulator` (11 GB) and
  `Xcode` (9.2 GB). Nothing was built and nothing of his was touched.
- **Given to Roger:** one command that clears only what rebuilds itself and holds none of his files: `xcrun simctl delete
  unavailable` (simulators whose iOS is no longer installed; they cannot start), the simulators' caches
  (`~/Library/Developer/CoreSimulator/Caches`, rebuilt when a simulator next starts) and the iPhone's debug symbols
  (`~/Library/Developer/Xcode/iOS DeviceSupport`, copied again when Xcode next debugs on it), then the free space; the
  round's command again if it reads above 6,144.
- **The fix, so the next time needs no session:** when the room is still short, the script's message now ends with those
  three (the two folders with their sizes) and the one command that clears them. It never runs that command itself:
  clearing them stays Roger's call, as `docs/working-with-roger.md` says ("Room on the Mac's own disk", which now says this
  too).
  - Tests: `tools/mac-disk-room/tests` (5, standard library, with a stand-in `df` and a scratch `HOME`): enough room clears
    nothing; a short disk clears only Longroad's DerivedData and the UI tests' `uitest-*` stores; still short, it names the
    two folders with their sizes and ends with the command, and clears neither; without those folders it still ends with the
    command; the room must be whole MB. Run against the script before this change, two fail. In
    `tools/linux-check/python-tests.sh` and the tools job's push paths; Python 3.13 and 3.9 pass.
- **Then:** the command made enough room, and Roger started the round at 20:54 (the entry above). Whether to add the
  simulators' caches to what the script clears by itself is his call; it is not proposed now, since the simulators rebuild
  them at every start and a round would pay that time.

## The repository kept for the long run (6 December 2026, from about 14:00, Seattle)

- **The ask** (Roger, before going out): "现在目前需要解决什么问题？我需要出门一趟，把数据库当自己的家，按照长远规划去清理一下。
  然后，因为现在有很多 bug，然后我还需要做一些更新，所以确保以后更新的时候不会有后顾之忧。然后把检查什么的都提升一下水平。"
  (what needs solving now; clean the repository up as if it were home, for the long run; make sure later updates leave nothing
  to fear; raise the checks). Answered with the open problems first (the push waiting on 2290.2, the widget's swipe, the
  phone checks, Xcode 27 and the API key before launch, the repository's size); the work follows, one commit each.
- **The round's screenshots stop bloating the history** (review D-14):
  - Measured: of the branch's 2.82 GiB of packed history, 2.24 GiB is `docs/ui-screenshots/`: 8,517 versions of about 264
    pictures of about 330 KB, since every full round replaced the whole set. Between the rounds on `7f1a7d9b` and `0db3657b`
    all 264 changed: 181 only in the status bar's clock, 24 by rendering noise (at most 3 levels in a channel, at most 974
    pixels), 59 in what they show (mostly the walking figure's step on Home and the scene Home, a time or the build number in
    the text, and real changes). Nothing else comes close: the mocks are 352 MiB, added once each; the lab fixtures, rewritten
    47 to 78 times, only 9 MiB packed.
  - `tools/mac-close-out.sh` pins each UI-test simulator's status bar at 9:41 (booted first and run by UDID, as
    `tools/store-screenshots.sh` and `tools/widget-sim-check.sh` already did; cleared after both passes; the summary says when
    it could not be pinned), and after the new set is written runs `tools/screenshot-diff/screenshot_diff.py keep
    docs/ui-screenshots`: a picture that shows the same within the noise (same size, no channel more than 3 levels apart, at
    most 1% of the pixels different) gets its committed bytes back, so git stores nothing new for it. The commit message
    lists the pictures that did change, with the first row that differs, at most 80: a reviewer sees what moved.
  - On the two rounds' real pictures, with their status bars made equal: 205 kept, 59 changed, 38 s on Python 3.9 at worst
    (every picture decoded; a picture with the same bytes skips that). A round should add about 60 pictures (about 20 MB)
    instead of 264 (about 85 MB), from the second round with the pin on: the first one changes all of them once (9:41).
  - Left for the UI lane: the walking figure keeps walking in the tour (`LaunchScenario.figurePin` stops the posture clips
    only), and it is most of the 59.
  - Tests: `tools/screenshot-diff/tests` (20: the reader against pictures filtered the textbook way, all five filters, RGB
    and RGBA; the verdict's limits; `keep` in a git checkout; where the round pins and calls it; the simulator picker), run
    by `tools/linux-check/python-tests.sh`, so in every Mac round and in CI's tools job; passed on Python 3.13 and 3.9.
  - No history rewrite: the 2.8 GiB stays; this slows the growth.
- **One command for the checks, and a hygiene check on every push** (Roger: raise the checks):
  - `tools/check.sh`: every check off the Mac, before a push, the steps side by side in about 3 minutes here: the
    repository's hygiene, the string catalog, the Notebook's icons, the figure's intake check, the drawn Home against its
    sources, the Python tools' tests on the pinned imaging versions, and the same suites on Python 3.9 (the Mac's). It makes
    its pinned environments itself (the figure's numpy and Pillow as figure-linux.yml installs them, the bake's PINS), so a
    fresh session needs nothing first; a step that cannot run is listed as skipped (`--strict` fails it). `--full` adds the
    Swift package's tests and the app's type-check (about 45 minutes), before a Mac round. It ends with a table and what the
    unpushed commits add to the history. Until now these were eight commands in four documents. First run: all 7 passed,
    199 s.
  - `tools/repo-check/repo_check.py`, about 10 seconds: conflict markers; relative links in the 216 Markdown files; what looks
    like a token (Replicate, GitHub, Anthropic, AWS, Google, Slack; each its own shape, not inside a longer run of base64,
    which the mocks' inline GIFs hold by chance) or a private key, named by file and line, never printed, and key files by
    name; files over 5 MiB not in `tools/repo-check/large-files.txt` (one listed: the action editor, 6.4 MiB); standard-
    library Python that the Mac's 3.9 cannot run (its grammar, and `X | Y` annotations 3.9 evaluates). The tree passes all
    five. Tests: `tools/repo-check/tests` (13, on 3.13 and 3.9), in python-tests.sh.
  - GitHub: a new workflow, `.github/workflows/repo-check.yml`, runs it on every push to the work branch and `main` (about 70
    one-minute runs a month; the month's sum in figure-linux.yml's header is now about 1,270 to 1,470 of the 2,000), and the
    tools job runs every standard-library suite on Python 3.9 instead of only the simulator check's.
- **Updates keep what a phone holds** (Roger: no worries about later updates):
  - Already guarded: the store's schema and migrations (V4, V4.1, V5, opened from fixture stores made by Xcode 26.3 and 27.1),
    the shapes of the values a backup carries (docs/schemas and their tests, the raw values of the store's kind columns among
    them), the background task identifiers; the widget opens only a store whose schema marker matches.
  - The gap: the names it is all kept under. An update that renames a defaults key, an event kind or a file finds nothing
    under the new name and starts over, with no error, and the old data stays behind. About 120 such names were pinned by
    nothing (most of the defaults keys appeared in no test).
  - `Tests/VitalsCoreTests/StoredNameGuardTests.swift` pins them, each with every file that keeps a copy (135 places): the
    App Group's and the standard defaults' keys (36), the event log's kinds (42), the engine state's feature keys, the keys
    readers look for inside events and the made-up cycle IDs' prefixes (22), the App Group in the code and both
    entitlements, the store's files, the MetricKit folder, the drawn stopwatch file and the Keychain items (13), the widgets'
    kinds and the notifications' identifier prefixes (7). A second test finds every constant named like a stored name
    (…Key, …Kind, …Identifier, …FileName, …Prefix; 138 today) and fails on one the tables lack, so a new name is pinned in
    its own commit; 11 that no phone keeps (accessibility identifiers, a report line, Apple's and WHOOP's bundle prefixes)
    are listed with the reason. A failure says what to do: a migration first, then the table. Rule added to
    `docs/architecture.md` (section 5, "Stored names", and section 9).
  - Checked by breaking it on purpose: a renamed defaults key (`engine.seed`) and the widget's App Group changed in its
    entitlements; both tests failed, naming the file and the advice; restored. 3 tests, about 1 s; the slow type-check
    guard is clean. It is in VitalsCoreTests, so it runs on Linux (`tools/check.sh --full`, the logic job of a pull
    request) and in every Mac round.
  - Not covered yet: the shapes of the events' own payloads (docs/schemas names them only). The way to close it: a
    "lived-in" store, filled by the current version with every kind of row and kept in the repository, that every later
    version must read without loss (a Mac job; in Next steps).
- **The house cleaned** (Roger: the repository kept like a home):
  - The tools' index, `tools/README.md`, did not name 14 of the tools in `tools/`, the Mac's own helpers among them (the
    build lock, the T7 volume, staying awake, the disk room), the widget's simulator check, Xcode Cloud's script, the drawn
    Home's packer and the moves table: a row each now. `repo_check.py` gained a sixth check, `index`: a script or folder
    in `tools/` without a row fails the push's check (tests 13 to 15, on Python 3.13 and 3.9).
  - The review response's open list was stale in four rows: B-1 settled (Roger, 5 December), D-3 done (the slow tests ran
    on `2f3645ee`), D-13 partly done (the build cache on the T7), D-18 brought up to date. Its summary had counted one fixed
    item as needing Roger since 20 November; the counts now follow the rows (Fixed 121, Needs Roger 11, Partly fixed 11,
    Owner decision 3).
  - Branches: of the 39 on GitHub, 24 are wholly in the work branch once it is pushed (checked one by one); the command for
    Roger (D-18) was "Owner to-dos", item 15, and he ran it that evening (by 20:38), before the push. The 13 not merged
    stay.
- **Pushed** (the evening): Roger skipped Beta 2290.2 at 20:41 ("跳过"), so the branch's 23 commits since `0db3657b` went
  to GitHub: the merges and the lean of the night, and this afternoon's work. The first push with "Repository check".
  - Looked at and left: the four research files with Chinese names (the same in NFC and NFD, so the Mac and Linux agree on
    them), and the few Markdown files no index links (the October research maps, some mock folders' notes).

## Three branches merged and the slope lean adopted (6 December 2026, from about 01:00, Seattle)

- **The ask** (Roger, about 00:58, relaying the outside session, which he approves on all three): merge `claude/ci-green`
  (`e28591de`) and `claude/tour-slopes` (`e9f3bb1c`), adopt the slope lean A from `claude/slope-lean` (`bd7e466e`), all three
  from `0db3657b`, then a Mac round: "这些建议怎么样" (what do you think of these). Answered: all three are fine and merged here;
  the lean's version is 3.35.0, as 3.34.0 went to the widget's weather and slope (`815cc6e3`); the widget's figure stays
  upright. Asked whether 2290.2 is uploaded: the push waits for that answer.
- **`claude/ci-green`** (merge `169639a6`): both lines fixed GitHub's Linux checks on the night of 5 December; where both
  changed a file, its version was kept (the art fix, both workflows, CONTRIBUTING's rows, the figure handoff's CI line). Kept
  from the work branch: the seam check's speed-up and `make_standins.py`'s lengths. `make_standins.py --check` and
  `tools/figure-rig/intake.py --check` pass on the merged tree with numpy 2.5.3 and Pillow 12.3.0. The review notes' D-1 and
  D-2 now point at the adopted fix, and a comment cut short in `figure-linux.yml` is finished.
- **`claude/tour-slopes`** (merge `a1b0e1e4`): the screenshot tour's slopes and seats (its two entries below), the UI tests
  only, with a posture in the sample day; no conflict in code. The next round takes its seven new screenshots.
- **`claude/slope-lean`** (merge `4ea502d9`, the option off), then **the lean A adopted** (SceneRendering 3.35.0):
  - the frames table's grounds: the walks and runs of the three ages lean 0.3° a degree of slope, forward uphill and the same
    share back downhill (3.3° on Care's 11°, 5.4° on Recover's 18°, 1.8° back on Go's −6°). `pack.py grounds`, a new command,
    rewrites only the grounds, so no frame is encoded again; `pack.py check` passes;
  - the child's walk-stop-stretch, which his walking plays, takes the lean frame by frame (`Lean.weights`, one a frame): plumb
    over frames 43 to 76, eased out over 37 to 43 and back in over 76 to 81. Measured on its played frames: the ink below his
    hip changes by about 85 thousandths a frame while he walks, falls through his last step over 37 to 43 (53, 47, 52, 26, 14,
    then under 1) and climbs again over 76 to 80 (8, 26, 31, 54, 109) as he sets off. The stretch his standing idle plays
    (frames 44 to 74) lies inside, so it stands as plumb as his stand; the packer refuses a move that would play a leaning
    frame;
  - in the code: `SceneFrameGround.stand(…, frame:)` takes the frame's share; a share of 0 goes through the code as before,
    byte for byte; the table's reader takes one weight a frame; `SceneFigureFrames` passes each frame's index;
  - the widget is unchanged: its whole figure is bent to the slope by a vertical shear (`815cc6e3`) and stays upright;
  - docs: D-UI-24 (and its widget line, which still described the level landing), drawn-home's "The ground", the proposal's
    status, the CHANGELOG, the architecture table.
- **The illustrator's consent (B-1)** is recorded as settled in `Widget/DrawnFigure/PROVENANCE.md` and wherever it was still
  called owed (`e1d760c1`).
- **Checks here:** the packer's tests (22) and `pack.py check`; `tools/linux-check/run.sh --filter
  "SceneRenderingTests|DrawnFigureLoopsTests"`: 138 tests in 17 suites passed, the slow type-check guard clean over the 40
  modules (it had flagged one widget test's literal arithmetic at 2.0 s, now in typed steps as its neighbour was on 2
  December); `tools/linux-check/app-typecheck/run-all.sh`: status 0, no error or warning but the UI tests' six known
  Linux-only ones, no slow type-check.
- **Not pushed yet:** the push waits for Roger's answer about 2290.2 (next steps, item 1); then the Mac round, on the work
  branch.

## The drawn figure leans into the slope: a proposal for Roger (5 December 2026, Seattle; branch `claude/slope-lean`)

*Adopted on 6 December 2026 as SceneRendering 3.35.0, since 3.34.0 had gone to the drawn widget's weather and slope
(`815cc6e3`): the entry of 6 December.*

- **Why:** in the 3 December Mac round's scene screenshots the child walks up Recover's 18° road bolt upright: the ground code
  (SceneRendering 3.32.0) shears the low body onto the line and keeps everything from the hip up upright. The coordinating
  session asked for a proposal with pictures, so Roger can pick today's upright figure, A (a little lean) or B (more lean), or
  reject it. Nothing is adopted until he picks.
- **Built** (the note: [reviews/2026-12-05-slope-lean-proposal.md](reviews/2026-12-05-slope-lean-proposal.md)): an option of
  `SceneFrameGround`, `Lean` (degrees of lean per degree of slope, forward on an uphill and back on a downhill; `.upright` by
  default), for the `shear` only (a lean on a seat's `turn` is refused); the frames table's ground may name one (`"lean":
  {"uphill": …, "downhill": …}`, absent: upright). The figure leans from its ground point: a horizontal shear by each pixel's
  height over the drawn ground's row, before the low body is sheared onto the line, so nothing moves up or down (the feet,
  the stick's tip, a run's flight keep their heights) and nothing bends (the older man's stick stays one straight stick in his
  hand; the arms, the scarf and the coat lean with the body). Leaning the trunk from the hip, tried on the same frames, read
  as a bow at the waist, deepened the older man's stoop and bent his stick where he holds it.
- **Off, as asked:** the app's table names no lean, so every frame is drawn byte for byte as before: no version bump, nothing
  in `App/DrawnHome/` or the packer changed. A new test pins it (`SceneFrameGroundTests`, "the lean off …": a painted figure's
  walk, stand, run and seat on −6°, 0°, 11° and 18°, built with the old initializer and with `.upright`, against the main
  line's fingerprints), and the repository test now says that no clip of the table leans; off the repository, all 1,840
  frame-and-slope outputs of the 16 clips came out the same through the main line's code and this branch's.
- **A and B:** A 0.3° of lean a degree (the rig's walk value): 3.3° on Care's 11°, 5.4° on Recover's 18°, 1.8° back on Go's
  −6°; B 0.5° (the rig's run value): 5.5°, 9°, 3° back. The gait studies give the direction (Leroux, Fung and Barbeau 2002:
  forward with the climb, back on a descent, plumb when standing), not a per-degree figure to change them by. Recommendation:
  A; downhill the same share back (a downhill share of 0 keeps the figure upright instead).
- **Pictures** for Roger, from the real frames through this branch's Swift code (sent by the coordinating session): 18°, 11°
  and −6° sheets of the three ages, a run in flight on 11°, the child's and the older man's walk cycles on 18° as GIFs, and
  the two ways side by side.
- **Checks on Linux:** `tools/linux-check/run.sh --filter SceneRenderingTests` (SceneRendering's pure set, with
  `SceneFrameGroundTests`' 10 tests): 122 tests in 16 suites passed, the slow type-check guard clean;
  `tools/linux-check/app-typecheck/run-all.sh` on this branch and on its base (`0db3657b`): both status 0, every step's
  errors and warnings the same (none but the UI tests' 6 known Linux-only errors), no slow type-check.
- **Adopting it** (the note's last section): `grounds()` names the chosen lean for the walks and runs and the table is
  rewritten; the child's walk-stop-stretch, which his walking plays, needs a per-frame lean (its stop and stretch stand
  plumb); SceneRendering 3.34.0 with its test pins; the widget, on its level landing, needs nothing.
- **Decision:** Roger chose A on 6 December 2026, shortly before 01:00, Seattle ("a看着可以", "A looks fine", after the 18°
  sheet and the child's walk cycle on 18°): 0.3° of lean a degree of slope, forward uphill, the same share back downhill.
- **Next:** the main line adopts A (the note's last section: `grounds()` names it for the walks and runs and the table is
  rewritten, the child's walk-stop-stretch stands plumb through its stop and stretch, SceneRendering 3.34.0 with its test
  pins), then a Mac round.

## The figure seated on a slope in the screenshot tour (5 December 2026, about 02:35 to 03:10, Seattle; branch `claude/tour-slopes`)

- **The ask** (the follow-up to the entry below): build the seated stops it could not, with the one app change it named, a
  posture in the sample day: the grown-up reading on Care's 11° uphill, the child resting on Recover's 18° slope, the child
  reading on Go's −6° downhill; each placed with margin on both layouts for every frame of the seat it draws; on the scene
  Home, light, English only, at the tour's usual pin.
- **The app change**, in `Sources/AppPresentation/Example/ExampleDay.swift`: `ExampleDay.Script.posture`, `.walking` by
  default and documented with its neighbours, which `Assembly.snapshot()` passes on where it wrote `.walking` (its doc line
  says so); nothing else in the file changes.
  **Nothing that existed changes:** no script in the repository sets it but the three new UI-test days, so "See an example"
  (`ExampleHome`'s calm and steep, rainy days) and every older UI-test day draw the same snapshot as before, field for field,
  and encode the same bytes. No test, golden or fingerprint pins the example's snapshot: `ExampleHomeTests` compares the
  example with itself (determinism) and with the scene model's copy and checks plausible readouts, and the shadow isolation
  guard lists the file for the figure's age, which this does not touch. No version or fingerprint moves.
- **Built:** three UI-test days made from the tour's walking days, each in the seat `PostureMapper` gives that morning (ten
  minutes' sitting, no workout, bedtime 13 h away): `homeCareUphillSeat` (`careUphill`, reading, at the same u 0.6),
  `homeGoDownhillSeat` (`goDownhill` later on, reading, u 0.68 after 6,800 steps) and `homeSteepRainSeat` (`steepRain`,
  resting, u 0.64 after 6,400 steps). Their stops, `home-scene-careUphillSeat`, `home-scene-goDownhillSeat` and
  `home-scene-steepRainSeat` (the scene Home, light, English only, the pin at 0 s: the seat clip's first frame), are named
  after their walking days, so each pair sorts together. The smoke test takes the three days.
- **Proved from the engine, on Linux** (the scratch package of the entry below, now also standing every frame of each seat with
  `SceneFrameGround.stand` itself, the frames decoded with Pillow; not committed):

  | Day | Tier, slope | Posture | Body | Band, state | Drawn |
  |---|---|---|---|---|---|
  | `homeCareUphillSeat` | Care, 11° | reading | the grown-up (`middle`) | steady (cloudy), `seated` | `middle.seat` (no idle cell: no move of his seat is drawn) |
  | `homeGoDownhillSeat` | Go, −6° | reading | the child (the reference) | high (clear), `seated` | `child.seat` (no idle cell) |
  | `homeSteepRainSeat` | Recover, 18° | resting | the child | low (rain; Recover's ceiling is steady), `seatedTired` | the tired seat's idle cell: rests on `child.seat`, yawns now and then (`child.seatYawn`) |

  - **Places** (`PlaceholderLayout`, full screen; the slope runs from x 86 to 316 pt on the 402 × 874 simulator and from 80.2
    to 294.8 in the 375 × 667 layout, to 267.0 there on the 18° road, which is shortened): the Care seat at u 0.6, ground point
    (201.9, 633.0) and (194.3, 454.8), every frame of `middle.seat` 41.8 pt or more inside the slope (u 0.34 to 0.86 would do);
    the Go seat at u 0.68, (214.4, 644.8) and (208.7, 468.0), every frame of `child.seat` 37.5 pt or more inside (0.44 to
    0.88); the Recover seat at u 0.64, (208.2, 615.8) and (201.5, 437.6), every frame of `child.seat` and `child.seatYawn` 18.1
    pt or more inside (0.53 to 0.74; his frames reach up to 104 pt behind the ground point).
  - **The pinned frame** (frame 0 of the rest clip) stood on its slope: the child's hand behind him and his shoes on the line
    (within 2 px), his seat 13.0 px over it on Go's downhill and 13.6 px on Recover's slope (4.5 and 4.8 pt on the simulator;
    the drawing has the same 13 px on level ground); the grown-up's seat on the line (0 px), his coat along it behind him (1
    to 4 px over it, 9 at its far end), his shoes on it, his hands on his knees. No ink more than 0.2 px under the line. What
    rests on the ground turns with the whole slope, his head and shoulders with 0.4 of it (`SceneFrameGround`'s `turn`): 4.4°
    on Care's road, 7.2° on Recover's, −2.4° on Go's.
- **`HomeTests.testSceneWordsNeverCoverTheFigure`: no case added.** The stops shoot the 402 × 874 layout, and there each
  seat's reach (`SceneGeometry.figureZones`: `FigureReach` for its body, posture and slope) tops out no higher than its day's
  walking case, which the test holds, under the same sentence: the grown-up's seat at y 382.4, as high as his walk at the same u
  (his seated reach, which includes sitting down, is as tall as his walk's), the child's at 406.1 on Recover's slope against
  the steep rainy walk's 386.0, and at 436.1 on Go's against the downhill walk's 392.6. A comment in the test says so.
- **What the next Mac round's screenshots must show** (`docs/ui-screenshots/`, English, light, default text size):
  - `home-scene-careUphillSeat_en_light_default.png`: the grown-up sitting on Care's road rising to the right, where he walks
    in `home-scene-careUphill` (about the middle of the screen's width), inside the slope (level ground only left of x 86 and
    right of 316 of 402 pt): his seat and the coat behind him on the line, both shoes on it ahead of him, his hands on his
    knees, nothing sunk into the ground or floating over it; his head and shoulders turned back a little with the slope (about
    4°).
  - `home-scene-goDownhillSeat_en_light_default.png`: the child sitting on Go's road descending to the right, under a clear
    sky, a little right of the middle, inside the slope: his hand behind him and his shoes on the line, his seat the drawing's
    13 px (about 4.5 pt) over it, which Roger keeps until it is redrawn (2 December 2026); his head and shoulders turned
    forward a little with the downhill (about 2°).
  - `home-scene-steepRainSeat_en_light_default.png`: the child sitting on Recover's very steep road in the rain, a little right
    of the middle, inside the slope: his hand and his shoes on the line, his seat the same 13 px (about 5 pt) over it; his
    head and shoulders turned back with the slope (about 7°).
- **Checks on Linux:**
  - the app type-check (`tools/linux-check/app-typecheck/run-all.sh`) on `bcf0da94` (the entry below) and on this change,
    status 0 both times: AppPresentation in full with the `ExampleDay` change, its tests (`AppPresentationTests`, where
    `ExampleHomeTests` lives) and its SIL pass, 0 errors and 0 warnings; the app and the widget in Debug, Release, Internal and
    Beta and their SIL pass, and every other Mac-only package body and test target, 0 and 0; the UI tests' 6 known Linux-only
    errors before and after, the same six line for line, 0 warnings; no slow type-check in its 58 logs;
  - `tools/strings.py check`: clean (no new string);
  - no Linux test reaches `ExampleDay` (the example is in AppPresentation's Mac-only part), so the type-check is the check
    there, and the scratch proof above is the run of the pure code.
- **Next:** the Mac round on `claude/tour-slopes` with `--ui-tests`: the seven new screenshots of this entry and the one below.

## Care's uphill and the grown-up in the screenshot tour (5 December 2026, about 01:30 to 02:35, Seattle; branch `claude/tour-slopes`)

- **The ask** (for the next Mac round, so Roger can see whether the figure meets the ground naturally there): photograph three
  Home situations the tour never showed: the figure seated on a slope (Care's 11°, Recover's 18°, and Go's −6° if a seat can
  happen there), Care's uphill with the figure walking on it, and the grown-up (the middle of the figure's daily ages) on Home.
  Test scenarios and tour stops only: nothing the app draws changes, and no version or fingerprint moves.
- **Built** on `claude/tour-slopes` (from `claude/sleepy-meitner-fcf9up` at `0db3657b`), one UI-test day for the second and
  third situations together, `homeCareUphill` (`UITestReadouts.careUphill`): the calibrated day after three Care mornings, each
  recorded as a grown-up's day, HRV easing to just under its usual range (the last seven nights' mean about 39.6 ms against
  41–55), cloudy since waking and clear in 3 h, 5,960 steps, the grown-up walking at u 0.6. Two stops, light only:
  `home-careUphill` (the classic Home, for its summary line) and `home-scene-careUphill` (the scene Home, with `-DVFigureAt 0.3`:
  the drawn walk held at frame 4, its widest stride, where the tour's pin of 0 s holds frame 0, the shoes side by side).
  `HomeTests.testSceneWordsNeverCoverTheFigure` (the grown-up is the tallest body, and the reach the words keep off is the
  day's body's) and `SmokeTests.testHomeScenariosLaunchScene` take the day too.
- **Proved from the engine, on Linux** (not committed: a scratch package of VitalsCore, SceneEngine, FigureRig and
  SceneRendering's pure files that builds the snapshot as `ExampleDay.Assembly.snapshot()` builds it and expands it as the
  screen does, `SceneTimelineBuilder.parameters(at:snapshot:)`; and the drawn frames' ink measured with Pillow):
  - Care → `SlopeTier.care`, 11°; posture `walking`; the day's age `middle` → the DEBUG catalog's `middle` body → the
    grown-up's drawings; the band `steady` (cloudy) → `SceneFrameState.walking` → `middle.walk` (walking has no idle cell).
  - Where he stands (`PlaceholderLayout`, the full-screen composition): on the 402 × 874 pt simulator (bottom inset 34) Care's
    slope runs from x 86 to 316 pt, with level ground left of 86 and right of 316, and u 0 to 1 maps to x 108.1 to 264.5; u 0.6
    is the ground point (201.9, 633.0). In the 375 × 667 pt layout the slope runs from 80.2 to 294.8 and u 0.6 is
    (194.3, 454.8). Over all 15 frames of his walk the shoes stay 50 pt or more inside both ends of the slope in both (all his
    ink, scarf included, 45 pt or more): no frame puts a shoe on the level ground. Frame 4 sets the front shoe flat 48 pt ahead
    of the ground point and the back toe 66 pt behind it, so on the 11° line about 9 pt higher and 13 pt lower.
- **Not shot: the figure seated on a slope** (the first situation; shot the same night once the sample day could carry a
  posture, the entry above). The UI tests' Home scenarios draw the sample day's
  snapshot (`AppEnvironment+ScenePort`), and `ExampleDay.Assembly.snapshot()` (`Sources/AppPresentation/Example/ExampleDay.swift`)
  writes `posture: .walking` and no posture timeline for every script; `ExampleDay` has no public initializer, so
  `App/Debug/UITest/` cannot change that. Nothing else seats the drawn figure in a Home scenario: on the drawn frames the clip
  follows the posture alone (`-DVFigureClip` and the other previews reach only the rig), and a focus session does not reach a
  Home scenario's picture. **What it would take** (the main line's to decide; not done here): a posture in `ExampleDay.Script`
  (default `.walking`, so "See an example" and every scenario stay as they are) that `Assembly.snapshot()` passes on. Then, by
  `PostureMapper`, ten minutes of sitting on a Go or Care morning is `reading` and on a Recover morning `resting`; both draw
  `SceneFrameState.seated` (`seatedTired` when the band is low or drained): `child.seat` (the idle cell's rest, tired or not),
  `middle.seat`, `old.seat`. Frame 0 of each seat, as packed (before the seat's turn for the slope), stays over the slope in
  both layouts for about u 0.48–0.88 (the child, Go and Care) and 0.48–0.73 (the child, Recover); 0.32–0.85 and 0.32–0.70 (the
  grown-up); 0.20–0.64 and 0.20–0.55 (the older man).
- **Seen on the way, not changed:** `homeGoDownhill`'s u 0.12 stands the child's ground point on the downhill, but frame 0 of
  his walk there (`child.walkStopStretch`, mid-stride) sets the back shoe 51 pt behind it: 10.5 pt past the downhill's high end
  on the 402 × 874 simulator and 11.5 pt in the 375 × 667 layout, over the level ground. At −6° that leaves the shoe's far end
  at most about 1 pt over the level line. From u 0.19 both shoes stay on the slope.
- **What the next Mac round's screenshots must show** (CLAUDE.md's command with `--ui-tests`, on this branch; in
  `docs/ui-screenshots/`):
  - `home-careUphill_en_light_default.png` and `home-careUphill_zh-Hans_light_default.png` (the classic Home): the summary line
    "A grown-up's day · Uphill · Cloudy · 60% of today's road" (大人的一天 · 上坡 · 多云 · 今天的路走了 60%), which no stop
    showed before (the tour had no Care day and no grown-up's day); in the framed picture the grown-up walking on the road
    rising to the right, both feet on the line.
  - `home-scene-careUphill_en_light_default.png` and `home-scene-careUphill_zh-Hans_light_default.png` (the scene Home): the
    drawn grown-up (yellow coat, red scarf, taller than the child) mid-stride about the middle of the screen's width, on the
    road rising to the right at 11°, inside the slope and not on the level ground at its left end (x 0 to 86 of 402 pt) or its
    right end (from 316); his front shoe flat on the line and his back toe on it, no shoe sunk into the ground or floating over
    it; the day's sentence above his head, not touching it.
  - No seated stop in this entry (the entry above has them).
- **Checks on Linux:**
  - the app type-check (`tools/linux-check/app-typecheck/run-all.sh`) on `0db3657b` and on this change, status 0 both times:
    the app and the widget in Debug, Release, Internal and Beta and their SIL pass, AppCore, AppPresentation, SceneRendering,
    WidgetCore and the Mac-only package bodies and test targets, 0 errors and 0 warnings; the UI tests with their 6 known
    Linux-only errors before and after, the same six line for line (`NSPredicate(format:)` four times, `NSNumber` as
    `CVarArg`, `executionTimeAllowance`), 0 warnings; no slow type-check in its 58 logs;
  - `tools/strings.py check`: clean (no new string);
  - `tools/linux-check/run.sh` not run: no file the Linux package builds changes, and its source guards that read the app skip
    `App/Debug/`.
- **Next:** a Mac round on `claude/tour-slopes` with `--ui-tests`, then the four screenshots above; the seats came the same
  night (the entry above).

## GitHub's Linux checks run again, and a cleanup (5 December 2026, from about 01:00, Seattle)

*Merged on 6 December 2026 with `claude/ci-green` (its entry below), which fixed the same three things its own way that night.
Where both changed a file, its version was kept: the art fix (a plain length, and no colour under a fully transparent pixel;
9 stand-ins regenerated, nothing visible), both workflows, CONTRIBUTING's rows and the handoff's CI line. What stands from
this entry: the seam check four times faster, `make_standins.py`'s three lengths through `art_fill.length`, the cleanup, the
history move and the links (the entry of 6 December).*

Roger, the night of 4 December 2026, going to sleep before uploading Beta 2290.2: "帮我干一点未来需要做的活，顺便把代码库当自己的家
去清理优化一下" (do some of the work the future needs, and clean up and tidy the codebase as if it were your own home). The night's
commits stay on this machine until he has uploaded 2290.2: its build number counts the branch's commits.

**GitHub Actions** (the outside review's D-1 and D-2), read through the GitHub API:
- **Why no job got a runner from 14 November: the monthly minutes.** "Figure (Linux)" used about 2,000 minutes in November up
  to 14 November (GitHub Free's monthly allowance for a private repository), got no runner until 16:00 on 30 November (00:00
  UTC on 1 December, when the month's minutes start over), then used about 920 more in three days. The rest of December's
  allowance lasts about 50 pushes that touch the figure, at the 20 minutes a push takes now; Roger's to-do 1 above.
- **"Figure (Linux)" had not passed since 14 November (`12276d65`), for two reasons.**
  - The stand-ins check inside `intake.py --check` (`make_standins.py --check`) failed on some runners:
    `hand_near.scratch.png` (12 pixels, up to 29 levels apart) and `hand_near.hold.png` (5 pixels). On `2f3645ee` the push's
    run passed it and the pull request's failed. The cause: `np.linalg.norm` of a 2-vector goes through OpenBLAS, whose kernel
    follows the CPU. The AVX-512 kernel of the cloud sessions that drew the hands fuses the last multiply-add; the AVX2 kernel
    of some of GitHub's runners does not. One of the 25 lengths a rebuild takes then comes out one bit apart, and so does
    whether a few fully transparent pixels at the derived hand's edge hold a colour (nothing visible). Reproduced here with `OPENBLAS_CORETYPE=Haswell` (also Zen and Prescott).
  - The runs that passed it stopped at the job's 40-minute limit, in the app probe: the tests now take 13 to 19 minutes and
    the probe more than 23 (the whole job took 25 on 14 November). A run stopped at its limit costs its minutes and reports
    nothing.
- **Fixed:**
  - `art_fill.length`: a 2-vector's length as a fused multiply-add, which is what the AVX-512 kernel gave for all 25 lengths. It
    uses `math.fma`, or exact fractions before Python 3.13 (the same images without `math.fma`, checked). It replaces
    `np.linalg.norm` at the six places in `art_fill.py` and `make_standins.py`. No image changes. `make_standins.py --check` and
    the whole `intake.py --check` pass under the SkylakeX, Haswell, Zen and Prescott kernels.
  - The app probe runs only when the workflow is started by hand (Actions, "Figure (Linux)", "Run workflow"). Here it ran close
    to an hour on the branch's head before this session's limit for a background command stopped it; nothing had failed (23
    minutes since its seam check was made faster, below). A push runs the tests and the intake check, about 20 minutes, each
    step with a limit of its own (10, 35 and 10 minutes; the probe 75 on a manual run).
  - One run a push: each push ran the job twice, for the push and again for draft pull request #7, on the same tree (`main`
    is an ancestor of the work branch). The job no longer runs on pull requests; the pull request's page shows the push's
    run, which is on its head commit. Likewise the `tools` job below.
  - **"Tools and logic (Linux)"** (`39d5273a`, 20 November) had never run. Its `logic` job's `env` read
    `${{ runner.temp }}`, and the `runner` context exists only inside steps, so GitHub could not parse the file: its runs
    carry the file's path as their name and fail in 0 seconds. The setting moved to the two steps that read it.
- Checked here: `intake.py --check` under both kernels (about 2 minutes each), and the `tools` job's steps with the bake's
  pinned packages (`tools/strings.py check`, and every suite of `tools/linux-check/python-tests.sh`); its run on Python 3.9
  needs a 3.9, which this container does not have. GitHub runs both workflows after the push.
- Docs: CONTRIBUTING's validation table (with a row for the second workflow), the figure-animation handoff's CI line, dated
  notes in the review's fixes note (D-1, D-2) and under the standing B6 row.

**The app probe's seam check, about four times faster on one processor, its reports unchanged**
(`tools/watercolor-art/check_figure_seams.py`, most of the probe's time: 102 s for the 289 poses of one 240 Hz window):
- each part's strips are cut once for the app's drawing and the reference (`figure_parts.draw_pose` hands them over), where
  they were cut twice;
- the holes and doubled outlines are counted in the part's neighbourhood, not on the whole sheet (the interior's 5 px filter
  over the whole sheet was a third of the time), with a margin that gives the filter the same pixels;
- the loose paint is counted from each row's runs of opaque pixels, joined where they touch, instead of pixel by pixel;
- the poses are checked in parallel, one a processor (`--jobs`), and reported in their order.

The same window takes 27 s on one processor and 7 s on four. The 77 checks of `app-probe/run.sh check`, recorded on the
branch's head, print the same reports as before, byte for byte (on this machine's four processors 19 minutes before, four checks
at a time, and 5 minutes now), and the whole probe passes in 23 minutes here, 10 of them its Swift checks. On GitHub it stays a
manual run (to-do 1).

**Cleanup:**
- Two leftover agent worktrees under `.claude/worktrees/` removed from this machine (1.4 GB). Both were clean, and their last
  commits are in the work branch.
- The motion test's shutter probe removed: `DrawnFigureShutterProbe` and `DrawnFigureArt.probeShutterFont`, unused since 20
  November 2026, when the medium size's probe became the seated loop (the 10 and 15 fps pair since 23 November), and its needle in
  `BuildVariantGuardTests`. The widget type-checks clean in its four configurations, and the guard's 16 tests pass on Linux. A
  search of SceneRendering, WidgetCore, Shared and the widget for declarations that nothing else names found nothing more.
- **Branches wholly in the work branch** (its head on GitHub, `0db3657b`), which could be deleted with Roger's go, as the 53
  of 20 November were (D-18): `claude/action-packs-matrix`, `claude/drawn-frames-handover`, `claude/drawn-frames-handover-bake`,
  `claude/drawn-frames-handover-swift`, `claude/drawn-home`, `claude/fix-middle-walk`, `claude/fix-scene-home-handle-notes`,
  `claude/fix-widget-first-frame`, `claude/idle-cycles`, `claude/integrate-next`, `claude/mac-build-lock`,
  `claude/mac-build-volume`, `claude/notebook-fit`, `claude/notebook-fit-fixes`, `claude/slope-four`, `claude/ui-plan`,
  `claude/ui-plan-first-day`, `claude/ui-plan-scene-home`, `claude/ui-text-pass`, `claude/widget-smooth-start`. Not deleted.
- **Groundwork for the swipe** (Roger, 4 December: the widget's picture changes only when he swipes to its page): the warm-up
  still plays only when the widget has not drawn moving for a day and a renewal (`DrawnFigureTimeline.warmWithin`) or on a new
  build, so it does not explain a jump on every swipe. The beta's stopwatch page (Settings, "Widget start times (beta)",
  组件启动计时（测试版）) lists each request the system makes and each picture drawn: right after a jump it shows whether the system
  asked for a new timeline as the page arrived (ours to look at) or drew nothing new (its snapshot of the page, then the live
  picture).
- **This page:** its entries of 20 November and earlier (28 entries, about 3,360 lines) moved verbatim to
  [history/progress-2026-11-06-to-2026-11-20.md](history/progress-2026-11-06-to-2026-11-20.md), their relative links rewritten
  for that folder, as the page's rule keeps the last two weeks. The current state, to-dos 4, 8, 13 and 14 and the next steps
  are rewritten for 5 December; the docs index lists the new file.
- **Links:** 83 relative links led nowhere, in two files: the older history file's, written for `docs/` (now rewritten for its
  folder, as its header says), and the idle-animation research's (`../docs/…` from `docs/research/`). A scan of the
  repository's 215 Markdown files finds none now.

## CI green again, and the Actions minutes (5 December 2026, from about 00:30, Seattle; branch `claude/ci-green`)

- **Asked** (the coordinating session, 5 December 2026): both Linux workflows green again, far fewer of the month's Actions
  minutes, and the records of D-1 and B6 corrected.
- **The runners:** none from 14 to 30 November (every run failed in 2-4 s: the month's minutes were spent by 14 November);
  back since 1 December, 03:11 UTC. December's first four days spent about 900 minutes on "Figure (Linux)" alone: 19 push
  runs (532 minutes) and 12 runs of the draft pull request `main` ← work branch (369), which ran again on every push to the
  work branch, a docs-only one too, as the pull request's whole diff touches the figure; most were cancelled at the 40-minute
  limit or failed after 21 minutes. At that pace the 2,000 a month of GitHub Free would have lasted about nine days.
- **"Tools and logic (Linux)" had never run** (0 of 278 runs since 20 November): GitHub rejected the file, so every push on
  every branch made a failed run with no job, named by the file's path. The `logic` job's `env` read `${{ runner.temp }}`,
  and a job's `env` cannot read the `runner` context; a first step now writes `LINUX_CHECK_DIR` to `$GITHUB_ENV`. Every other
  expression in the two files is where its context is available (actionlint 1.7.7: clean).
- **"Figure (Linux)" was red, two ways, by the runner it got:**
  - **The intake check failed on some runners:** `make_standins.py --check`: "stand-ins differ: hand_near.scratch.png,
    hand_near.hold.png". Not the libraries: with the workflow's pins (Python 3.13.18, numpy 2.5.3, Pillow 12.3.0) the check
    passes here, as with these sessions' Pillow 13.0.0. Not a generator or input changed without regenerating: the two hands
    were last written on 9 November (`ee14e86a`, in a cloud session), and the generators' change of 14 November (`5d2224ff`)
    and the landmarks of 15 November (`7e7b3cf8`) leave them as committed. The CPU: `art_fill.py` took the hand frame's length
    with `np.linalg.norm`, whose sum of squares numpy hands to OpenBLAS, which picks its kernel by the CPU. On an AVX-512
    machine (these sessions, and by all signs GitHub's Intel runners) the kernel rounds it once (a fused multiply-add), on an
    AVX2 one (by all signs GitHub's AMD runners; all 7 failures of December ran on Azure machines) twice; the near hand's axis
    came out a last bit apart, and with it whether 12 and 5 fully transparent pixels at the hands' edge held a colour (alpha 0
    either way: nothing anyone could see). The same tree passed the intake on one runner and failed it on another
    (`2f3645ee`, runs 47073646155 and 47073664586, 3 December). Reproduced here with `OPENBLAS_CORETYPE=Haswell`: CI's
    message, word for word.
    **Fixed in `art_fill.py`:** a length in plain IEEE steps (`length`), and a pixel whose 8-bit alpha is 0 written as
    (0, 0, 0, 0). **Regenerated** with the workflow's pins: 9 stand-ins (the near hand's open, fist, scratch and hold, the far
    hand's fist and scratch, `eye.smile`, `mouth.yawn`, the far upper arm's fill), 157 pixels, each fully transparent before
    and after. `parts.json`, every visible pixel, the app's part images and attachments (`build_figure_parts.py --check`),
    `FigureRigArt.swift`, the bodies' tables and the goldens are unchanged: the app and the test fixtures show exactly what
    they showed. The rebuild is now the same under AVX-512 and AVX2 dispatch (OpenBLAS's kernel and numpy's own SIMD paths,
    five combinations), and the whole intake check passes under the AVX2 settings, the part after the stand-ins included,
    which no AMD runner had reached.
  - **The app probe ran into the job's 40-minute limit** on the other runners. Of December's 31 runs, 15 passed the tests
    and the intake and were cancelled at 40 minutes inside the probe, 7 failed at the stand-ins, and 9 were cancelled by a
    newer push; none was green. The probe has grown (the four slopes, the three bodies' seats, the seated tables):
    87 minutes here (77 seam checks, all within their allowances), about 67 on GitHub's faster runners by the runs of 3
    December; a full run about 85 minutes there and 115 on the slower runners. The limit is now 150 minutes for a run with
    the probe and 50 for one without (below).
- **Fewer runs** (the coordinating session's rules, in the two files' headers; the third commit applies option (b) of "Owner
  to-dos", item 1, to keep the month within GitHub Free's 2,000 minutes: "not spending is the safe default", the coordinating
  session, 5 December 2026):
  - "Figure (Linux)" on a push only to the work branch and `main`; on a lane's branch by hand (workflow_dispatch), its session
    running the same three steps before it pushes; a pull request from this repository skipped (a fork's still runs). The app
    probe only on a push to `main` and by hand: on the work branch's pushes the job is the intake and the tests, and its
    session runs the probe itself before it pushes a figure change. Its paths drop the root `Package.swift` and
    `tools/linux-check/` other than `setup-swift.sh`, which the job does not read (7 of the work branch's 22 figure pushes
    from 20 November to 3 December touched only those). The intake runs first: a stale generated file fails in two minutes,
    not after twenty of tests.
  - "Tools and logic (Linux)": `tools` on a push to the work branch or `main` that touches what it checks (now also the suites
    python-tests.sh gained after 20 November and what they read; a lane runs python-tests.sh and `strings.py check` itself),
    on a fork's pull request, and on this repository's once it is ready for review; `logic` as before (a pull request ready
    for review, or by hand).
  - Both keep `concurrency` cancelling a superseded run.
- **Expected minutes a month** (from the 278 pushes of 20 November to 3 December at their real times, a run cancelled by
  the next push to its branch counted to that push, each job rounded up to the minute; Linux counts 1 to 1):
  - "Figure (Linux)": 15 pushes to the work branch touched its new paths (22 with the old; 49 with lanes'), about 33 runs a
    month without the probe at 18 to 24 minutes (setup, Swift and the intake about 4; the tests about 14 and 20 on the
    faster and slower runners): about 510 to 650; a push to `main` with the probe, 85 to 115 minutes (two in November, the 9th and
    the 14th): about 170 to 230;
  - "Tools and logic (Linux)": `tools`, 31 of the 103 pushes that touched its paths went to the work branch (none to `main`;
    the 72 lanes' no longer start it): about 68 runs at 6 billed minutes (its first run on GitHub took 5.3: python-tests.sh
    3.2, the Python 3.9 suite 1.25): about 380; `logic`, about 30 minutes a push while the pull request into `main` is ready
    for review: about 100;
  - in all about 1,200 to 1,400, within the 2,000 of GitHub Free (about 1,000 to 1,150 in a month like 20 November to 3
    December, which had no push to `main`); the rest leaves room for about six runs with the probe by hand. With the probe on
    every work-branch push and the tools job on lanes', as the second commit had them: about 3,200 to 3,700 ("Owner to-dos",
    item 1, (a)).
- **Checks here (Linux), on this tree:**
  - the workflow files: YAML parses; actionlint 1.7.7 is clean on both (on `macos-verify.yml` it knows no `macos-26` label,
    which ran on 2 October);
  - "Figure (Linux)"'s steps with its versions (Python 3.13.18, numpy 2.5.3, Pillow 12.3.0, Node 22.23.5, Swift 6.2.4,
    `LONGROAD_REQUIRE_IMAGING=1`): the intake check passed (107 s; again after the commit, 157 s; under the AVX2 settings,
    113 s); FigureRig's and SceneEngine's tests with 512 KB stacks passed (569 tests in 99 suites, 934 s); the app probe
    passed (87 minutes; 77 seam checks, all within their allowances). They ran in the old order (tests, intake, probe;
    the probe on its own once more, as a time limit of this session's cut the first run short), which changes nothing
    they read;
  - the tools job's: `python3 -I tools/strings.py check` clean; `tools/linux-check/python-tests.sh` with the bake's pins
    (numpy 2.4.6, Pillow 13.0.0, fontTools 4.67.0, `LONGROAD_REQUIRE_IMAGING=1`): every suite passed (219-226 s); the
    simulator check's suite on Python 3.9.25: 80 tests, OK (2 skipped), 91 s;
  - `tools/test_character.py` (the bodies' stand-ins against a rebuild): OK, also under the AVX2 settings;
  - not run here: the `logic` job's `tools/linux-check/run.sh` (it runs once the pull request into `main` is ready for review).
- **On GitHub:** the push of the second commit (`8a201906`) ran the `tools` job, the first run of that workflow ever: run
  47511338137, success in 5 minutes 15 seconds (`logic` skipped, as on any push). Since the third commit a push to this
  branch, a lane, starts nothing. Since `figure-linux.yml` is on `main`, the work branch's session or Roger can start the
  figure job by hand on this branch before the merge, the probe included (85 to 115 minutes).
- **What only the work branch's next push after the merge can show:** the figure job's first green run on GitHub (the intake
  and the tests, on whichever kind of runner it gets: both should now pass) and its length against the limit of 50; the tools
  job on the work branch; and the real minutes of both, for the month's sum above. The probe's first run on GitHub comes with
  the next merge into `main` or a run by hand.
- **Roger, about 00:20 on 5 December 2026 (Seattle), to the outside session,** on the illustrator's consent (B-1):
  "她已经全部授权了不要折腾了" (she has granted everything; stop pursuing it). "Owner to-dos", item 3, now says it is settled and
  that nobody raises it with him again. `Widget/DrawnFigure/PROVENANCE.md`'s "still owed" list is left for the widget's
  session, which is working in that folder, to update.

## The drawn widget shows the weather and the slope (the night of 4 to 5 December 2026, Seattle)

- **Roger's words** (4 December 2026, of the moving drawn widget on his phone): "widget 的背景它过于草率了，就是完全没有显示天气的
  效果，以及包括我坡度完全没有看到", and "我要滑动到那个页面，它才会突然变。就是我不知道这是不是一个 bug". He split the work:
  this session fixes the widget's bugs, and a new session he starts does the app's UI ("你们各做各的"). This session keeps to
  `Widget/`, the light picture (`SceneDrawnLightView`), the landing (`SceneDrawnLanding`) and the layout's landing line.
- **Owner decision, for the UI session** (4 December 2026, Roger: "这个想法可以"): the age page's advice follows the reason it
  shows. Today it says, for every older figure, "今晚早点睡，明天的人物就会变" ("An earlier night tonight changes tomorrow's
  figure."), which does not fit a day of few steps and promises too much. It is to say the line for the reason: later to bed
  than usual, "今晚早点躺下"; less sleep than usual, "今晚早点上床"; fewer steps than usual, "今天多走一会儿"; a higher heart rate
  than usual, "今天别上强度，早点歇"; the grown-up, "照常过，不用特意做什么"; the child, "昨天做对了，今天照着来". No algorithm
  changes; about a day's work, in the UI session's lane.
- **Why the widget showed neither** (handoff [handoffs/widget-animation.md](handoffs/widget-animation.md), "The landing" and
  "The light picture's sky and ground"):
  - no weather: since the black box of 18 November 2026 the moving widget's light picture drew a plain gradient and the line,
    on purpose; the UI plan's U-3 listed the sky's piece as missing from it, and it was never added;
  - no slope: the level landing of 2 December 2026 (the clip's frames are drawn on level ground) lay level under the figure,
    and with its joins it covered about 120 pt of the small widget's 97 pt slope.
- **Built** (SceneRendering 3.34.0):
  - the light picture's backdrop draws the painted scene's art, each piece one plain picture: the sky's wash for the weather,
    the hill's wash under the line with a rainy day's shade, the line in pencil and the projection's dashes, and the sun, moon,
    cloud or rain where the painted scene puts them; the night's art from the middle of dusk. Not drawn, because each needs a
    blend or a group: the night falling from the top, the twilight's glow, the sun's tint, the dissolve between sides;
  - the figure is bent to the slope: a vertical shear about its ground point at the road's gradient
    (`PlaceholderLayout.figureShear`, a `transformEffect`), so the line keeps its slope; the landing only straightens the line
    under the figure where the road turns; the veil covers the bent box;
  - the type-check's SwiftUI stub gained `transformEffect`;
  - `SceneDrawnLandingTests`, 6 tests: the bend is the line's own gradient on every slope and both sizes (none on Steady or
    without ground); a landing at the road's gradient leaves the straight part alone and carries the slope on at a turn; the
    walk mid-slope leaves the small widget's slope whole; the seated child's hand at the slope's foot lies on the slope carried
    on.
- **Checks on Linux:** `tools/linux-check/run.sh --filter "SceneDrawnLanding|PlaceholderLayout"`: 17 tests in 2 suites passed,
  the slow type-check guard clean (with the pinned numpy and Pillow; this container's Pillow 13 fails `build_figure_parts
  --check` on its own, as the script warns). The app type-check (`tools/linux-check/app-typecheck/run-all.sh`, and `build-ui.sh` again after
  the render test of the bend was added): the app and the widget in Debug, Release, Internal and Beta, SceneRendering's
  bodies and its tests, WidgetCore and its tests, the SIL checks: 0 errors, 0 warnings, no slow type-check; only the UI
  tests' 6 known Linux-only errors, as in every run.
- **Not yet seen:** the Mac round (the simulator check, its memory step: the art adds about 3.8 MB of decoded images on a rainy
  day) and the phone. The bend is a transform over the timers and has not been on a phone; if the moving widget turns black or
  flickers, the beta Settings' switch shows the painted still, and the bend is the first suspect.
- **The jump on the swipe:** open. Asked Roger whether the figure moves while he watches and only jumps as the page arrives
  (the system shows the page's last picture during the swipe, then the live one, which has moved on: expected for an
  animation that follows the clock), or stays still until he swipes away and back (a bug of ours).
- **Also:** Roger's answers go straight into the chat as plain text, no pages (4 December 2026; working-with-roger.md).

## The widget's idle cycles, composed from the same table (the night of 2 to 3 December 2026, Seattle)

- **Roger's request** of the entry below, its second half: the widget's figure, too, should change every few seconds, composed
  from the reusable packs rather than forced.
- **Built** ([handoffs/widget-animation.md](handoffs/widget-animation.md), "Hold lanes: a period that rests and acts";
  [tools/drawn-moves/README.md](../tools/drawn-moves/README.md), "The widget"):
  - **One reader of the moves table**, `tools/drawn-moves/moves.py`: its format, the child's loops and sequences under the
    app's clip names, `check`, and the app's seeded draws (mulberry32, the FNV-1a seed). The app's packer uses it (`pack.py
    check` passes, the frames' table byte for byte as before), and so does the widget's bake. 5 tests in
    `tools/drawn-moves/tests/`, added to `tools/linux-check/python-tests.sh`.
  - **A cycle's period of 20, 30 or 60 s** (`lanes.CYCLE_PERIODS`, `DrawnFigureCycle.periods`): every lane opens once a period,
    so a shorter one plays the same lanes more often. The pulse and the window shutter of the period (`LRDrawnPulse30`,
    `LRDrawnWindow15Of30`); chain fonts whose pattern repeats every period. `isUsable` checks every relay lane in every period
    of the minute, and a window shutter of at most half the period (it allowed up to 59 s; every bake had 30).
  - **Lanes with the same two pictures share one place** in a chain font: a move played twice is stored once.
  - **Composition** (`compose_cycle`): an entry `{"moves": "<age>.<state>"}` in cycles.json is drawn as the app's
    `SceneIdleTimeline` draws it from a glance at second 0 (the same seed and numbers, pinned in Swift by
    `SceneMovesTests.sameNumbersAsTheBake` and in Python by the bake's tests). The bake keeps the longest run of moves that the
    period holds round its end (each ends inside it; the rest and the cooldowns hold across its end; the last is not the first;
    at most 100 lanes) and picks the period that plays them most often a minute. The table records `moves` and `plays`.
  - **The tired seated child's cycle** is now composed from `child.seatedTired`: 30 s; his seated yawn (2 s) from 3.3 s and
    19.2 s of each half minute, that is about seconds 3, 19, 33 and 49 of the clock's minute; four yawns a minute where the
    placeholder had one. 42 relay and 4 hold lanes (134 timers); 7 pictures in one chain font of 209,276 bytes; the drawn fonts
    487, 24,580,376 bytes (419,624 under the cap). Against the fonts before: only the cycle's font changed, `LRDrawnPulse60`
    and `LRDrawnWindow30` went, `LRDrawnPulse30` and `LRDrawnWindow15Of30` came; the other 484 are byte for byte the same.
  - The beta row now reads "Child · Tired idle seat (a cycle)" ("小孩 · 累了坐着歇（一轮动作）"), the diagnostic words
    "▶ cycle: child tired idle seat · 46 lanes (4 held)" ("▶ 一轮动作：小孩累了坐着歇 · 46 条车道（4 条长停）").
- **Pitfalls** (in the handoff): the second yawn was first stored in fonts of its own (three chain fonts, the drawn fonts
  1,116 bytes under the cap), hence the shared places; stopping the composition at the first move that broke a rule kept two
  moves where four fit; `isUsable` let a window shutter of more than half the period pass.
- **Checks on Linux:**
  - the bake with `--install` (the handoff's command): every check of the cycle on its baked fonts at 1 ms (on time, two
    lanes on the picture due at every millisecond, the hold lanes' edges included; every timer up to a frame late, 11 runs of
    62 s, no blank and no wrong picture; 150 ms late fails, so the bound is one frame) and the budget;
  - the bake's tests: 98 passed (6 skipped, as before). One of them still named the minute's shutters and now checks each
    cycle's against its period;
  - `tools/drawn-moves/tests` (5), the packer's 19 and `pack.py check`;
  - `tools/linux-check/run.sh --filter "DrawnFigure|SceneMoves|SceneFrameReels"`: 76 tests in 8 suites passed, the slow
    type-check guard clean;
  - the app type-check (`tools/linux-check/app-typecheck/run-all.sh`): the app and the widget in Debug, Release, Internal and
    Beta, WidgetCore and its tests, 0 errors and 0 warnings; only the UI tests' 6 known Linux-only errors, as in every run.
- **The limit, honestly:** only three child moves are drawn (a standing stretch, a standing yawn, a seated yawn), so the widget
  gains only the tired seated child's yawns. The standing child keeps sequences A and B, which move more than his one-move
  compositions would. The fine seated child, the recovering child, the grown-up and the older man have no drawn move yet. "Every
  few seconds" needs the 24 planned packs, each a generated clip: Roger's go is needed before any paid generation.
- **Next:** a Mac round (`swift test --filter "DrawnFigure|SceneMoves|SceneFrameReels"`, 0 warnings, the release harness's 487
  fonts), then the phone: the first cycle of half a minute on a phone; look at the hold lanes' edges (the handoff's "What the
  Mac round and the phone must show").

## The idle moves, composed from one table of packs (2 December 2026, evening, Seattle)

- **Roger** (after the Mac round): the standing figure sometimes stops moving; it should change a couple of times every few
  seconds so it looks alive, as discussed before; "但是我希望你不是硬把它弄成灵活，而是把那些动作的组件包去把它组合起来，因为我要可持续
  发展、可利用复用" (not forced into liveliness, but composed from the packs of moves, sustainable and reusable).
- **Found:** standing, the app played the child's stand loop (a breath, nearly still) for as long as the state lasted; tired, a
  6 s loop with a yawn; the tired seated child yawned once a minute (the idle minute, second 50); the grown-up and the older man
  have no drawn gesture at all. The widget holds one picture for about 50 s of each minute.
- **Built** (SceneRendering 3.33.0; [handoffs/drawn-home.md](handoffs/drawn-home.md), "The idle moves"):
  - one table, `tools/drawn-moves/moves.json` (its README: how to add a pack): the packs (a run of one drawn clip's frames from
    its age's rest back to it; a hold and a cooldown drawn per play), each idle state's composition at each age (rest clip,
    moves by weight, the rig's waits: standing first 1–3 s, then 3–8 s, tired 4–9 s, the older man a second calmer; seated 2–5
    s, then 5–12 s, tired 6–12 s), and 24 names planned but not drawn (the rig's packs of 14 November 2026, by age);
  - `pack.py` embeds and checks it (`pack.py moves` writes the moves alone; the frames' bytes are as before);
  - the app (`SceneMoves`, `SceneFrameTable.idleCell(_:age:)`, `SceneIdleGlances`, `SceneIdleTimeline`,
    `SceneFramePlayhead.Reel`): from each glance on, the first move within the first wait, the next a few seconds after one
    ends, never the same move twice in a row while another is ready, a glance never opening with the last glance's opener,
    each move after its own cooldown, each played from its first frame and dissolved in and out over 0.3 s; a new glance after
    10 s away (the idle research of 17 November 2026). Replaces the idle minute (`SceneIdleSchedule`, removed).
  - **Today, with the drawings there are:** the child standing stretches (frames 44–74 of sequence A; within 1–3 s of a
    glance, then every 15–25 s or so), tired he yawns (frames 0–41 of sequence B), seated tired he yawns on his seat. Their
    ends match the stand loop's first frame to a pixel or two (overlaid at the ground point), so the dissolves join. The fine
    seated child, the recovering child, the grown-up and the older man play their loops as before: none of their moves is drawn.
- **Checks on Linux:** `tools/linux-check/run.sh` with `SceneMovesTests` (13: the table and its refusals, a composition
  resolved, the opener's wait, ten minutes' pace and cooldowns, the holds, determinism in and out of order, a new opener each
  glance, the glances, the playhead's runs, the repository's table), `SceneFrameReelsTests`, `SceneFrameGroundTests`: 29 tests
  passed, the slow type-check guard clean; the packer's 19 tests and `pack.py check`.
- **Not done yet:** the widget (task 2 of this request; done the same night, the entry above): its idle cycles are to be
  composed from the same table; its timer-font lanes allow about 9 s of motion a minute at 10 fps. The packs for the other
  ages (each a generated clip; Roger's go needed before any paid generation). A Mac round and the phone.

## The drawn figure meets the ground on every slope (2 December 2026, 08:30 to about 10:30, Seattle)

- **Roger, about 08:25 PST:** 2258.2 is uploaded; he saw problems on it and had another session fix them; that session stopped
  for want of tokens: look at GitHub's latest and go on straight along its line ("按他那条思路直线优化"). Its last step,
  `claude/drawn-frames-handover` at `c841ef48` (the night's lanes: no line over the widget's moving figure, the scarf held still,
  the idle minute, the four slopes), was 15 commits ahead of the work branch and none behind: **the work branch was
  fast-forwarded to it.** Its next step was the ground contact on the four slopes (its study, not committed: bend the low body
  in the app, level the ground under the figure in the widget).
- **The first try, and Roger's look.** A Python prototype sheared the low body (walking, standing) and turned the seats; the
  before-and-after picture went to Roger. He found at once: "脚就穿进了地里，然后手和屁股撑在完全没有的这个地方" (feet into the
  ground, a hand and a seat over nothing), "你找一个 agent 审查仔细看一下". Measured: the drawings themselves float. On flat
  ground the child's walk lifts both feet off the ground in 8 of its 15 frames (up to 16 px: his far foot, drawn higher for
  depth, bears the weight), the walk-stop-stretch up to 20 px, the older man's walk up to 10 px; the seated child's seat is
  drawn 13 px over his line and his hand 3 px; the older man's stick 4 px.
- **Built in steps** (SceneRendering 3.32.0; [handoffs/drawn-home.md](handoffs/drawn-home.md), "The ground"; D-UI-24's last
  item): `SceneFrameGround` (pure, its tests on Linux) bends each frame for the slope (shear from the hip down; a seat turned
  with the slope, its body by 0.4 of it), drops a held pose onto the line (a run only out of it, a walk not at all), then
  snaps; `SceneFigureFrames` stands each frame as it decodes it, keyed by the slope; each clip's numbers come in the drawn
  Home's table (`ground`, from `tools/drawn-home/pack.py`'s `grounds()`; the frames byte for byte as before). The drawn widget
  stands on a level landing in its ground line (`SceneDrawnLanding`); its fonts cannot bend. On the way:
  - a walk dropped frame by frame onto its lowest foot bobbed the child's head 21 px where the drawing bobs it 8: a limp. The
    walks are not dropped; their bodies rise and fall as drawn;
  - the outside review (an agent with the prototype, every frame of the 16 clips on the four slopes, contact by contact; 19
    crops) found the first snap unfit: catches up to 18 px with a fade measured from each column's own lowest ink dragged the
    child's chin and smile 12.6 px, a coat edge 10.7 px and a thigh 15.5 px, tore the hand on the stick and the scarf by 2 to 4
    px, stretched socks by a third, left faint toe slivers in the air and glued swinging feet. Those commits (`14020735`) were
    on the work branch for about an hour and in no build;
  - **the snap now** moves parts, not columns: a part (columns with any ink within 15 px of the line) whose lowest strong ink
    is within 6 px comes onto the line whole, faint edge and all (easing out from 6 to 10 px); a walk snaps only its lowest
    part at least 25 columns wide (the foot bearing the weight); the move fades up 100 px from the part's floor. Measured on all 1,840 frame-and-slope outputs: no ink 100 px or more over the line changes; the largest
    step between neighbouring pixels 0.84 px (was 15), the largest stretch 9 % (was 34 %), no ink more than 0.64 px under the
    line; in the walks no foot but the lowest moves (one walk-stop-stretch frame, both feet landing, excepted). The
    reviewer's re-check confirmed each fix and found the older man's planted stick standing for his foot (his foot 4 to 6 px
    up in 11 frames); the widest-foot rule fixed it (his foot over 1.5 px in 17 of 45 frames, from 35: all drawn more than
    6 px up, for the redraw).
- **Roger, about 09:55 PST** (asked with the review's two drawn floats): "先保留，以后重画" (keep them, redraw later). So what the
  drawings put more than 6 px off the line stays as drawn: the far foot of the stands and seats (4 to 11 px, the painter's
  depth), the seated child's seat (13 px) and the older man's (17 px, his feet on his stick lying on the ground), the child's
  far foot while it bears the weight (up to 16 px in his walk, 20 in the walk-stop-stretch), the older man's (up to 10 px).
  They go to the generation session with the next drawings (stand up, scratch the head, sit down): far feet on the line, the
  seats on the ground.
- **Checks on Linux** (on the last commit): `tools/linux-check/run.sh` with `SceneFrameGroundTests` (a chin far over the
  ground that must not move, a faint edge that must, a planted stick lower than the foot that must not stand for it),
  `SceneDrawnLandingTests`, `SceneFrameReelsTests`, `PlaceholderLayoutTests`, `FullScreenLayoutTests` and
  `DrawnFigureLoopsTests`: 61 tests in 6 suites passed, the slow type-check guard clean (40 modules, no expression over
  2000 ms; one test's literal arithmetic, measured at 2,031 ms on a busy machine, split into typed steps); the Python tools'
  tests, the packer's among them, and `pack.py check`; the prototype of the last rule over all 1,840 outputs: nothing 100 px
  or more over the line changes, the largest neighbour step 0.85 px, the largest stretch 9.3 %, no foot but the weight-bearing
  one moves in a walk (one landing frame of the walk-stop-stretch), the only ink 1 px under the line the older man's stick tip
  as drawn;
  `tools/linux-check/app-typecheck/run-all.sh` (on the first snap; the Mac-only files did not change since): status 0, the UI
  tests' 6 known Linux-only errors only, no slow type-check.
- **The Mac round** (Roger, 10:44 to 13:10 PST, on `2ee7b36a`; results `7f1a7d9b`): all green but one bound in
  `RigPoseSourceTests` (the drawn hip 54 px below the walk's still on Go's downhill, where the shortest stride's still stands
  higher; the bound 50 went to 55, as `tools/figure-rig/app-probe` already had it). The scene Home's screenshots show the feet
  on the line on Go's downhill, Steady's flat and Recover's steep slope, and the older man's.
- **Next:** Roger's look on his phone; the widget's fonts still carry the drawings' floats (re-baking them dropped and snapped
  on level ground would fix them under the landing); the redraws above.

## The hand-over branch gathers the night's lanes (2 December 2026, about 04:40, Seattle; branch `claude/drawn-frames-handover`)

- **On this branch now, for one Mac round and one test build:** no line over the moving figure (`36e3e639`); the scarf held
  still in the still poses (`4d605878`); Roger's taste noted in working-with-roger.md (`2513f054`); the idle minute
  (`claude/idle-cycles`, merged as `38a2453f`, rebaked with the held scarves: 487 fonts, 24,580,396 bytes); the four kinds of
  slope (`claude/slope-four`, D-UI-24, merged here). Each has its own entry below.
- **The merge of the slopes:** conflicts in CHANGELOG.md, docs/progress.md (both kept) and `SceneRendering.swift`'s version: the
  idle minute and the slopes had both taken 3.30.0 in parallel, so the slopes are 3.31.0 here (the note, the package test's pin,
  `FigureReach`'s measured-at line, the architecture table, D-UI-24 and ui-scene-elements.md say so). `SlopeTier`'s cases are
  `go`, `steady`, `care`, `recover` now (raw values kept); the idle minute's code named none of the old ones.
- **Linux on the merge:** `tools/linux-check/run.sh` over SceneEngine, SceneRendering, WidgetCore, FigureRig, VitalsCore,
  AppPresentation, Experiment and FocusSession: 1,276 tests in 217 suites passed; the Python tools' tests (the bake's 90, the
  packer's 12); `tools/linux-check/app-typecheck/run-all.sh` clean apart from the UI tests' 6 known Linux-only errors.
- **Next:** the ground contact on the four slopes (the study's recommendation: the app bends the low body with a Metal
  `distortionEffect`, the widget levels the ground under the figure), built on this branch; then the Mac round (the
  screenshots of every tier, the UI suite) and the phone. The new drawings wait on Roger's own go in the generation session.

## Four kinds of slope: downhill, flat, uphill, very steep (2 December 2026, from 00:35, Seattle; branch `claude/slope-four`)

- **Roger, about 00:35 PST:** "那个路的坡度要有下坡、平地、上坡和很陡坡，然后选 A 就去测试吧" (the road's slope must come in four
  kinds, downhill, flat, uphill and very steep; build it and send it to test). Go draws a downhill (−6°), Steady flat ground
  (0°), Care an uphill (11°), Recover a very steep slope (18°); a missing tier draws Steady's flat ground, dashed. Until now Go
  was flat (0°) and Steady a gentle slope (5°). Downhill descends to the right, the way the figure faces and walks. What "选 A"
  points to is not in this session's record; the build follows the four kinds as quoted (D-UI-24).
- **State:** done on `claude/slope-four`, six commits from `487c8450` (`5b2a307c` the names, `d1b30a58` the rig, `f54c9e38` the
  slope, `8cbe6694` the words, `0b052d02` a seam allowance, then the UI tests' Go morning with this entry), pushed; not merged
  into the work branch. Waits for a Mac round on this branch (CLAUDE.md's command with `--ui-tests`) and Roger's look on his
  phone.
- **What changed** (D-UI-24 in `docs/specs/ui-design-decisions.md`; the spec's slope rule; `docs/specs/ui-scene-elements.md`):
  - **SceneEngine 3.14.0:** `SlopeTier.degrees` is −6, 0, 11 and 18 (`SceneConstants.Scene.Slope.downhillDegrees`,
    `flatDegrees`, `uphillDegrees`, `steepDegrees`). `SlopeTier`'s cases are named after the morning tier (`go`, `steady`,
    `care`, `recover`; they were `flat`, `gentle`, `uphill`, `steep`). The raw values the snapshots, the replay lab's tallies,
    the widget bake's banks and the probe's `--slope` options store or read stay "flat", "gentle", "uphill", "steep", so no
    stored byte and no replay number moves (`MorningTierGoldenTests` unchanged), and an old case name left on another branch
    fails to compile instead of drawing the wrong slope.
  - **The ground line** (`PlaceholderLayout`, both compositions): its low end stands on the baseline whatever the sign (a
    downhill's right end), the high end over it, shortened at its angle where the head would not fit; `groundLowY` for the
    backdrop's and the light's gradients; the Notebook's handle already took the lower end. The Python copy
    (`tools/watercolor-art/scene_picture.py`) follows, value for value.
  - **The figure on a downhill** (FigureRig; level ground and uphill are as before, bit for bit): the walk and the run take it
    as the parts lab carries its uphill rules below level (shorter steps, the heel nearer the hip); a stop takes as long as on
    level ground (the trailing foot swung up 74 PSD px in a frame, against the stride's 56; now 64.5); the older man's stick
    stands nearer him (its tip came 11 px off the ground as his chest lifted; now 0.01); the grown-up's hands resting on his legs
    are carried straight down the front of the shin (round the knee they jumped 86 and 119 px as he breathed; now 1.7 and 3.6 a
    frame at most). Over the seat, his far hand follows his chest's catch in the doze down his knee, 8.8 px a frame at most
    (`StateClipsTests` holds it to 9 on the downhill, 8 elsewhere).
  - **Words** (String Catalog through `tools/strings.py`, English and Chinese): "Downhill / Flat / Uphill / Very steep" (下坡 /
    平地 / 上坡 / 很陡的坡; "Very steep" and 很陡 in the Slope page's four cells; "Very steep slope" in Home's summary) in
    VoiceOver, the Lock Screen's line, Home's summary, the Slope page (its conclusions name the slope: "so the slope is
    downhill", "所以是下坡"), the tour, the rhythm settings, the methods page and Inspect's replay section; VoiceOver's position
    words "just setting out / halfway / nearly there" (刚出发 / 走到半路 / 快到了; "halfway up" and "near the top" until now). The
    Notebook's slope marks: `tier-downhill` new, `tier-flat` redrawn level, `tier-gentle` removed.
  - **SceneRendering 3.30.0** (the ground line, the figure and the words on the new slopes): `FigureReach` re-measured;
    `release-poses`: 47 of the 48 cases moved, every one drawn on Go's or Steady's slope; `walk care body 2` (Care's 11°) is
    as before, digit for digit, as level ground and uphill should be.
  - **A Go morning for the UI tests** (`homeGoDownhill`): the calibrated day after four Go mornings, early on, the figure at
    u 0.12 near the road's high left end. Shot as `home-goDownhill` (classic Home, light and dark), `home-scene-goDownhill`
    (light and dark) and `home-scene-goDownhill-small` (375 × 667); `HomeTests.testSceneWordsNeverCoverTheFigure` and the smoke
    test take it too.
- **Checks on Linux** (Swift 6.2, `tools/linux-check/run.sh` in a check directory of its own):
  - the figure, the scene and the widget: `--filter "FigureRigTests|SceneEngineTests|SceneRenderingTests|WidgetCoreTests"`,
    699 tests in 116 suites passed (the rig on the four tiers, the layouts and the reach table on every tier, the words);
  - with the slow type-check guard (40 modules, no expression over 2000 ms) and the Python tools' tests: `SceneEngineTests`,
    `SceneRenderingTests`, `WidgetCoreTests`, `AppPresentationTests`, `VitalsCoreTests` (the String Catalog), `ExperimentTests`,
    `FocusSessionTests` and `FigureOriginTests`, 1,007 tests in 174 suites passed; the Notebook marks' generator is
    byte-identical (`tools/notebook-icons/build.py --check`), and `tools/strings.py check` is clean;
  - `tools/linux-check/app-typecheck/run-all.sh`: clean, status 0 (the app, the widget and every configuration's SIL; the UI
    tests with their 6 known Linux-only errors, none new), no slow type-check;
  - the app probe (`tools/figure-rig/app-probe/run.sh`, with Pillow 13.0.0 and numpy 2.4.6): `check-reach` holds the new table;
    `release-poses` matches the new fixture; every other Swift check of `check` passes (two now take Steady's walk at 0°; the
    slope change from Steady's level ground to Care's 11° is held to 20 % over the walks' own fastest, 65.1 px against 56.5; the
    drawn hip's drop to 55 px, 54 on Go's downhill for the shortest stride); the Python picture matches the Swift on all 48
    layouts (44,100 values) and keeps the figure 17.9 pt inside the full screen's edges; the seam checks pass on
    Go's downhill and Steady's level ground with four pin-pricks held to their measure (the level seat's far shin, 2 px, in the
    focus end's reading seat and in the seated picks' windows, as the child's sit checks already allowed on level ground; one
    1 px speck off the oldest body's near shoe in one 240 Hz pose of the downhill walk; one 1 px hole in the young body's far
    shin in one pose of the run on level ground with Steady's spirit). Care's and Recover's seam checks were not re-run: their
    drawing is unchanged (`walk care body 2` digit for digit, the rig's new rules act below level only). The full `check` in one
    go is left for the next Linux run.
- **What the Mac round's screenshots must show** (on `claude/slope-four`; CLAUDE.md's command with `--ui-tests`):
  - **Go, downhill:** `home-goDownhill`, `home-scene-goDownhill` and `home-scene-goDownhill-small`, English and Chinese: the
    road falls from the upper left to the lower right at a gentle angle (−6°), its right end on the same ground line as the
    other tiers' low end (compare the Notebook handle's height with `home-scene`), the figure near the left (high) end with its
    feet on the line; the date and the verdict above the figure, not touching it; nothing cut off at the left edge or under
    the top margin, also on 375 × 667. The summary line reads "Downhill · …" (下坡 · …) on the classic Home.
  - **Steady, flat:** `home`, `home-scene`, `home-scene-oldTimer`, the sky stops and every other calibrated-day screenshot:
    level ground where there was a 5° rise; "Flat · …" (平地 · …) in Home's summary; the Slope page (`detail-slope`) titled
    "Flat · Steady" with its four cells "Downhill, Flat, Uphill, Very steep" (下坡、平地、上坡、很陡) and the new marks.
  - **Recover, very steep:** `home-steepRain`, `home-scene-steepRain`, `home-scene-small`: the 18° slope as before; "Very
    steep slope · …" (很陡的坡 · …) in the summary.
  - **No tier yet:** `home-firstRun`, `home-scene-firstRun`, `home-scene-firstRunPainted`, `home-appleWatchOnly`: dashed
    level ground, where there was a dashed 5° slope.
  - **Care, uphill (11°)** has no screenshot in the tour; it is unchanged. Neither has a widget: the round shoots no widget.
    Small and medium widgets are drawn by the same `PlaceholderLayout` (the downhill's high left end shortened under the top
    margin at its angle, the low right end on the ground line); look at them on Roger's phone on a Go morning, or in Xcode's
    previews (`SceneWidgetPreviews`' `ageLine` is Go).
  - **The onboarding tour** (`onboarding-tour`) and the Notebook's slope card: the four marks, a downhill mark for Go.
- **For Roger:**
  - the angles are first values (the spec's "初值，置信低"); the downhill's −6° is the value this lane was given, gentler than
    Care's 11° so a good day does not read as a fall: he can ask for it steeper or gentler on his phone;
  - CLAUDE.md's reading list names D-UI-1 through D-UI-23; adding D-UI-24 there needs his say (not changed here);
  - a branch that still uses the old case names (`SlopeTier.flat`, `.gentle`, `.uphill`, `.steep`) stops compiling when it meets
    this one, by design: rename to `.go`, `.steady`, `.care`, `.recover` (same raw values, same stored bytes);
  - not changed, and saying so: the replay lab's report still names the picture's slopes the old way ("Go 平地", "Steady 缓坡"),
    so that no replay output moves; the widget bake's dormant Plan A/B catalog keeps its old angles; the drawn frames on the
    scene Home and in the drawn widgets stand on the line as they do on the uphill tiers (their own lanes).

## Idle cycles: the widget and the scene Home rest and act within a minute (2 December 2026, from 00:40, Seattle; branch `claude/idle-cycles`)

- **Roger** ("主要是现在把微静的很僵硬的动态问题改掉"): sitting or standing, the figure played a loop of a second or two for hours,
  which looks stiff. He agreed to the plan: the figure rests most of the time, and about once a minute it does something (stands
  up, scratches the back of his head with the far hand, walks a few slow steps, sits back down). The drawings are being made in
  another lane; this lane builds the machinery with existing drawings as placeholders. Branch `claude/idle-cycles`, from the work
  branch at `487c8450`.
- **The widget: hold lanes** (handoff: [handoffs/widget-animation.md](handoffs/widget-animation.md), "Hold lanes"). A minute
  on relay lanes would be 600 lanes. Now a run of one picture plays on hold lanes: a plain text between two window shutters,
  `LRDrawnWindow30`. Every other frame plays on relay lanes of period 60 whose pictures share chain fonts. The relay invariant is
  proved where the relay lanes' was: lanes.py plays the baked fonts at 1 ms, on time, with every timer up to a frame late and
  5 ms early; `DrawnFigureCycleTests` play every 10 ms of the minute; six injected faults are caught. The table gains an optional
  `cycles` key (version 2). The idle states list their cycles first in `DrawnFigurePlays`, and a cycle starts on its own frame due.
- **The test cycle** `child.idleTiredSeat`: the tired seated child's seat held, his seated yawn twice from second 50 of every
  minute. 21 relay and 5 hold lanes (73 timers). **211,100 bytes in 3 fonts**: 487 drawn fonts, 24,643,360 bytes, 356,640 under
  the 25 MB cap. It was installed alone, every other font rebuilt byte for byte. Another lane is re-baking the loops' fonts:
  after both merge, bake once with every option and install. **Merged** into `claude/drawn-frames-handover` (with the held
  scarves and no line over the moving figure) and baked with every option: 487 fonts, 24,580,396 bytes; the bake's checks, the
  Python tools' tests (the bake's 90), 425 Swift tests in 70 suites and the app type-check pass on Linux.
- **The scene Home: the idle minute** (handoff: [handoffs/drawn-home.md](handoffs/drawn-home.md), "The idle minute";
  SceneRendering 3.30.0). `SceneIdleSchedule` gives an idle state at an age a rest clip and action clips from second 50 of every
  minute, each from its first frame, dissolving in and out; deterministic from the clock. The tired seated child rests on his
  seated loop and yawns twice (a placeholder); the fine seated child keeps his loop. The grown-up and the older man keep their
  loops; their lists are the hook for their drawn idle actions. The widget's cycle acts at the same second.
- **Review from the outside session (2 December 2026):** the design, proofs and checks are good, but the placeholder made the
  fine seated child yawn once a minute. A yawn says tired, and Roger's rule ([working-with-roger.md](working-with-roger.md): no
  action out of nowhere; tired shows tiredness, a fine day does not) means the fine seat must not yawn. Fixed by renaming the
  test cycle `child.idleSeat` → `child.idleTiredSeat`, rebaked and reinstalled (its font is now
  `LRDrawnCycleChildIdleTiredSeat0`; every other font unchanged). The plays table already lists `idleTiredSeat` for the tired
  seat only, so no `byAge` line is needed, and `idleSeat` stays free for the fine minute. The beta row now reads "Child · Tired
  idle seat (a minute)" and still plays it on any day. On the scene Home only `.seatedTired` has the child's minute.
- **Linux:** `tools/linux-check/run.sh` on every test target touched (`WidgetCoreTests`, `SceneRenderingTests`,
  `VitalsCoreTests`): 425 tests in 70 suites pass; the slow type-check guard is clean. The Python tools' tests pass with the bake's
  environment, the bake's 89 among them (6 skipped), and the bake's checks pass on every clip and on the cycle. The app type-check
  (`run-all.sh`, about 19 minutes): the app and the widget in all four configurations with 0 errors and 0 warnings, every Mac-only
  test target clean, only the UI tests' 6 known Linux-only errors. After the review's fix, all again: the same 425 tests, the
  Python tools' tests, the bake with `--install` (every check on every clip and on the renamed cycle; only the cycle's font,
  the table and the two plists changed) and the app type-check, clean.
- **Next:** the Mac round on this branch, then Roger on the phone: in Settings' "Widget clip (beta)" pick
  "小孩 · 累了坐着歇（一分钟循环）" and watch the widget for a minute or two. It must hold perfectly still for about 50 seconds,
  with no blink at the hold lanes' edges (seconds 6.6, 21, 35.5, 50 and 52), then yawn twice. A plain text masked by timers has
  never been drawn on a phone: this is the one new thing it must prove.

## Drawn frames: the scarf held still in the still poses (2 December 2026, about 01:05, Seattle; branch `claude/drawn-frames-handover`)

- **Roger, 1 December 2026, about 23:30:** "你累了坐着或者是静态的时候，你的围巾是不会动的呀，对吧？就是一个完全静态的状态"
  (sitting tired or standing still, the scarf would not move: it is a still state). In seven loops the scarf's tail swung as in
  a breeze (the stand prompts had asked for one): the child's stand, standYawn, seated, seatedYawn and knees, the grown-up's
  seat and stand. The older man's scarf is short and does not swing.
- **The fix**, composited by an agent of the outside session in a scratch folder, nothing generated: a zone round the scarf
  takes each loop's frame 0 there in every frame, carried by the torso's tracked motion (still in five loops; a turn under 1°
  in the two yawns); every pixel outside the zone byte-identical (loopdiff), frame 0 and the seams unchanged, no new holes.
  Reviewed by the outside session at 3x. Record: `tools/widget-bake/generation/ages/NOTES.md` ("The scarf held still in the
  still poses"), `review/scarf-2026-12-02.md`, `tools/scarf/` (rebuilds the frames byte for byte); on
  `claude/drawn-frames-r9` at `2486fc9c`.
- **In the app and the widget:** the grown-up's seat and stand are `middle-seat-b` and `middle-stand2b` (`ages.json`), the
  child's five loops are replaced in place; the widget rebaked and installed (484 fonts, 24,368,612 bytes; 24,432,260
  before), the app's drawn Home repacked (`tools/drawn-home/pack.py`: the seven clips, 14.19 MB, `check` passes).
- **The bake's seam check:** the child's stand now barely moves (its median step 0.04 levels), so the step back to its first
  frame (0.11, the same size as its first step, invisible at 8x) failed the ratio to the median. A loop whose median step is
  at most 0.1 now closes when its seam is no larger than its own largest other step (`STILL_MEDIAN`), with a test either way.
- **Checks (Linux):** the bake (every check, a second bake byte-identical, installed), the Python tools' tests, the drawn
  figure's Swift suites.
- **Next:** with the line change (`36e3e639`), ready for the main line's next Mac round and test build.

## The drawn widgets: no line over the moving figure (2 December 2026, about 00:25, Seattle; branch `claude/drawn-frames-handover`)

- **Roger, 1 December 2026, about 23:30**, on the drawn widget: it now shows at once, but "下面还有那一行字遮住" (the line at
  the bottom still covers it); the seated figure sits for hours with no life; its scarf swings while it sits still; it sits on
  flat ground. The outside session's page (Chinese, private), with two questions for him (new drawings to stand up and scratch
  the head, about $15; what the slope should be): https://claude.ai/artifact/L5zH4y1kWwk1GawvbWXihX.
- **The line:** the diagnostic line (`DrawnFigureDiagnostic`) is drawn only over a still now (the prototype's painted scene, at
  the top; the motion test's still, at the bottom). Over the moving picture its words are the picture's accessibility label
  (`DrawnFigureLightScene.words`: the scene's words, a placeholder's caption, the line; without the line or a private caption
  where the system hides private content), so VoiceOver and the simulator check (`WidgetSimCheckTests`, by the ▶ or ■) still
  find them. `analyze.py` keeps the bottom band out of the figure's ink as before. The app type-check's SwiftUI stub gained
  `RedactionReasons` and `EnvironmentValues.redactionReasons` (both in the iOS SDK).
- **Linux:** `tools/linux-check/app-typecheck/run-all.sh` clean (0 errors, 0 warnings outside the UI tests' 6 known Linux-only
  ones). Its first run found the stub's missing `redactionReasons`.
- **Next:** the scarf held still in the static loops (in progress, local compositing, nothing bought), then the Mac round and
  the phone.


## The archive opens the Organizer by itself (1 December 2026, about 23:00, Seattle)

- **Roger, 22:55 PST:** "给我弹出那个推的页面" (pop the upload page up for me). No Mac was attached to this session (Remote
  Control has been off since 17:23), so he got one line for Terminal: it opens the Beta archive of the checked-out commit in
  Xcode's Organizer, and archives it first when there is none yet (`tools/testflight-upload.sh --scheme "Longroad Beta"
  --archive-only`). Tried here with a stand-in home folder and `open`, both cases.
- **`tools/testflight-upload.sh`** now opens the Organizer at the new archive itself whenever it stops before the upload
  (`--archive-only`, or no API key): on a Mac only, and `LONGROAD_NO_ORGANIZER=1` skips it. The tests that run the script stop
  before the archive, so none of them reach the new lines; the Python tools' tests pass.

## The round on `5e7dafdb`: green, run by Roger in Terminal; Beta 2258.2 next (1 December 2026, 17:23 to 19:53, Seattle)

- **The Mac session was gone.** At 17:23 PST the Mac's Remote Control session could not start: `environment_deleted`, the
  environment it ran on no longer existed, and no Mac folder was listed. Roger asked for the command ("给我应该终端代码") and
  ran the round himself in Terminal from 17:28 (CLAUDE.md's command on `claude/sleepy-meitner-fcf9up`, `--skip-replay
  --ui-tests`, without `--slow`). The pitfall is in working-with-roger.md.
- **Green, results `49332d05` at 19:53** (2 hours 25 minutes; the background wait here ran out once and was re-armed):
  - the package with its tests, and the app and widget for the simulator, built; `swift test`: 5,489 tests in 842 suites
    passed (2 known issues) in 1,108 s;
  - the Python tools' tests passed, the drawn Home packer's 12 among them (the widget bake's were skipped: the Mac's python3
    has no fontTools, as before);
  - Debug, Release, Internal and Beta built with 0 warnings;
  - the release harness was clean: Release carries no drawn Home file, and the Internal and Beta apps carry `drawn-home.json`
    and the 16 frame files it names (its new check 4), besides the widget's drawings and the 484 loop fonts;
  - the UI suite: 119 tests, 20 skipped, 0 failures (5,094 s); `NotebookFitTests` on the iPhone 17 Pro Max: 4 tests,
    0 failures; 256 screenshots back in `docs/ui-screenshots/`.
- **What the pictures show** (the scene Home in English and Chinese, light and dark, the 18:00 and 22:00 skies, the small
  layout, steep rain, the older body, the first run, AX5; the tour's example): the figure is drawn from the frames, the child
  in the drawn walk and the older man with his cane, and no note, leader or list is left on the picture. At AX5 the headline
  still runs over the sun and the action card over the figure's legs, as in the round before (`6b715e00`), so neither is new.
  Roger got a before-and-after picture in Chinese (the rig with its notes, then the drawn child and the older man).
- **Next:** Roger archives Beta from `49332d05`
  (`LONGROAD_LOG_ROOT="/Volumes/Longroad Build/close-out-logs" tools/testflight-upload.sh --scheme "Longroad Beta"
  --archive-only`): 1.0.0 (2258.2), 2258 being the full clone's commit count at `49332d05`. He uploads it from the Organizer,
  and its row goes into [release/builds.md](release/builds.md) then. On his phone the scene Home should show the drawn figure
  and the clean picture; the widgets are unchanged.

## The scene Home: the figure from the drawn frames, the notes gone (1 December 2026, 15:30 to 17:40, Seattle)

- **Roger, about 15:30 PST** (D-UI-23, his words there): the animation is mostly done; the figure in the app, running
  included, should move from it, and the widget play a reduced version; he very much dislikes the rig, whose run and other
  motions are stiff; the notes over the figure (Energy, You today, Recovery) are a burden that covers it: remove that whole
  block and make the app cleaner. He then asked for the progress in Chinese ("中文", "进度").
- **The plan page** (Chinese, private): https://claude.ai/artifact/7XvttpuMMYz8fWgWNRFKHY. What exists and what is missing,
  and five items with recommendations (unanswered ones follow them): (1) a 0.3 s dissolve between clips, (2) the order of the
  next drawn clips, each batch with his go, (3) one drawn widget in the test builds, after Home, (4) the tour's notes go too,
  (5) the App Store build later. Three read-only surveys came first (the rig on the scene Home, the drawn packs, the notes).
- **The notes removed** (`claude/scene-home-no-notes`, `8e042abb`..`3e9f6858`, by a helper agent in a worktree from the
  survey's checklist, fast-forwarded into the work branch): no note, leader or list on the scene Home's picture; the text column
  stands on the picture or scrolls above the figure (`SceneTextColumn`); the handle's band starts at the ground line's low end;
  the tour's example has no notes; the UI tests wait for the day's verdict (`scene.dayVerdict`), and `-DVSceneMarks YES`
  (was `-DVFigureReach`) also marks the handle's target; the words' ink has two zones. The container restarted during the
  agent's last check; its four commits were all in, and the checks below ran on the merge.
- **The drawn figure** (`claude/drawn-home`, `280a4145`, `ef240504`, `da023699`, merged as `b1b94204`):
  `tools/drawn-home/pack.py` packs the widget bake's sources into `App/DrawnHome/` (16 clips, 14.2 MB, lossy WebP with lossless
  alpha, every second frame of the 30 fps loops; checked against the sources: alpha exact, colour within 3 levels; the eight
  packs alone 7.3 MB against 37.9 MB as PNG); `SceneFrameReels` chooses the clip per state and age (the widget's table),
  `SceneFramePlayhead` plays it at the clock's time with a 0.3 s dissolve, `SceneFigureFrames` decodes the frames (ImageIO, up
  to 24 MB kept, so a short loop stays decoded), `WatercolorFigureLayer` draws them, moving and still, where the scene Home
  sets them. SceneRendering 3.29.0. Release carries none of it (project.yml; the release harness's new check 4; a guard test).
  Handoff: [handoffs/drawn-home.md](handoffs/drawn-home.md).
- **Linux, on the merge:** `tools/linux-check/run.sh` with the affected suites (the new `SceneFrameReelsTests`,
  `SceneTextColumnTests`, the handle, geometry, layout, motion, sketch, ink, onboarding, build-variant and string catalog
  tests): 127 tests in 15 suites passed; the Python tools' tests, the packer's 12 among them, passed. The app type-check
  (`run-all.sh`): 0 errors and 0 warnings outside the UI tests' 6 known Linux-only ones; no slow type-check. It first found
  `CGImageSourceCreateWithData` and `kCGImageSourceShouldCacheImmediately` missing from its ImageIO stub (both in the iOS
  SDK); the stub has them now.
- **Next:** a full Mac round on the work branch (`--skip-replay --ui-tests`: the UI suite with the screenshot tour, since the
  scene Home and the tour changed), then the Beta archive if it is green; the scene Home's screenshots to Roger first.

## Beta 2245.2: the Notebook fits every phone, archived for Roger (30 November 2026, 14:23 to 15:40, Seattle)

- **The round on `f97c3c92`** (the fit test alone: `LONGROAD_UI_ONLY=NotebookFitTests`, `--skip-tests`, started detached at
  14:23 PST; results `1f3dac45` at 15:26): `NotebookFitTests` passed its 4 tests on the iPhone 17 Pro (1,897 s), in the 320-pt
  layout at eight text sizes from the smallest to AX5 and at the phone's own 402 pt at four (the smallest, the default,
  xxxLarge, AX5), in English and Chinese; and on the iPhone 17 Pro Max, 440 pt, at the same four (584 s). Debug, Release and
  Internal built with 0 warnings; the release harness was clean for Release and Internal.
- **The Pro Max pictures came back named** (`docs/ui-screenshots/fit_*_440pt.png`, 12: the Notebook's Today and Last 7 days and
  You, today, at the default size and AX5, in English and Chinese). Everything sits inside its card. At AX5 the ledger puts the
  names over their rows with one letter per day, and "Recovery" is whole; the sky strip's times are whole. Only the Pro Max pass
  takes pictures; the 320-pt and 402-pt layouts were checked by their edges. Four of the pictures went to Roger.
- **Beta did not build in the round: the Swift compiler crashed**, in the LLVM pass "Live Variable Analysis" while compiling
  `Insights` for the simulator (arm64), on `ReadinessInputsBuilder.logged(latestCheckIn:…)`, a plain function of seven `if`s;
  the log has no Swift error. Nothing under `Sources/Insights` had changed since `8b45bab5`,
  whose Beta built that morning with the same cache. At 15:29 the Mac rebuilt Beta alone, with the round's command and cache:
  built, 0 warnings. So the crash was a one-off. The release harness on that Beta product: clean (30 needles absent, the privacy
  manifests complete, the 484 loop fonts in the widget and the app, the 6 drawings in the widget). The pitfall is in
  working-with-roger.md ("A compiler crash is not a code error until it repeats").
- **Beta 1.0.0 (2245.2)** archived from `1f3dac45` at 15:40 (`tools/testflight-upload.sh --scheme "Longroad Beta"
  --archive-only`; the release harness on the archived app clean), open in the Organizer for Roger, not uploaded. Its row goes
  into [release/builds.md](release/builds.md) once Roger has uploaded it. The Mac has 18 GB free.
- **What 2245.2 brings over 2233.2** (`093b23f9..1f3dac45`, only the Notebook): every page laid out for every phone and text
  size (this morning's entry and the one below). "You, today"'s last seven days stay within the screen; the "Last 7 days"
  ledger's columns close up before they stack, and its names stay whole; the detail pages' charts (Energy, Body age) fit at the
  large sizes, with their times whole and the forecast's words only where they fit; the sky strip's times stay whole; and
  VoiceOver's frames on the hatched charts stay within the screen.
- **`docs/release/builds.md` caught up:** it stopped at 2062.2 (20 November), though Roger has since used three more uploads on
  his phone: 2153.2 (25 November), 2171.2 (27 November) and 2233.2 (30 November). Their rows are added, with how each is known
  (2153.2's commit, `b94b954b`, worked out from its commit count).
- **Next:** Roger uploads 2245.2 from the Organizer (Distribute App → TestFlight Internal Only) and looks at the Notebook on his
  phone at his own text size; his answer on the detail pages' header line at AX5 (below); `claude/notebook-fit-fixes` is
  merged and can be deleted (D-18).

## The fit test's first full run, and what its pictures showed (30 November 2026, afternoon, Seattle)

- **The round on `8b45bab5`** (10:55 to 13:49 PST, started detached; the Mac held awake, with no sleep in the power log;
  results `6b715e00`): the compile step, `swift test --slow` (5,502 tests passed, 2 known issues), the Python tools' tests,
  Debug, Release, Internal and Beta with 0 warnings, the release harness clean. UI tests: 121 run, 20 skipped, 282 failure
  lines; on the iPhone 17 Pro Max, `NotebookFitTests` alone, 94. Every failure is in `NotebookFitTests`, its four tests in both passes (the Mac session's list of
  failed cases); the rest of the UI suite passed. Red, so nothing was archived.
- **The fit test's failures: none in the "Last 7 days" ledger's columns**, which fitted at every size (this morning's change
  held). Four causes, each fixed at the root on `claude/notebook-fit-fixes` (pushed during the round, merged here after it):
  1. **Hatching drawn past its frame.** `HatchLines` ran every line a whole height past both edges and left the trimming to
     the caller's clip. Nothing showed, but the views it is drawn in took the path's reach as their frame for VoiceOver and for
     the tests: the Body age chart (150 pt high) read 150 pt wider than itself on each side, its veil 136 pt, so their focus
     frames ran 99-116 pt past the screen at every size. Each line is now cut at the frame's left and right edges; the drawing
     is the same (checked: the lines stay inside the frame and cover a fifth of it, as before).
  2. **The cards' shadow.** A card's soft shadow reaches 19 pt past the card, so 3 pt past the screen beside the cards that run
     16 pt from its edges, on every page. XCUITest's snapshots keep what VoiceOver skips (the shadow picture, and texts hidden
     from VoiceOver), and the page groupings took the shadow into their frames. The test no longer measures decoration (a
     picture with neither words nor an identifier) or a grouping with no words of its own, whose frame is only the union of
     what it holds (each of those is measured itself).
  3. **A real overflow, on Energy.** At AX5 on a 402-pt screen the forecast strip printed "Rain" in its last block, which met
     the mock's 64 pt but not the word: it ran 4.6 pt past the screen's right edge. A word is now printed only when its block
     holds it with 8 pt either side (`ForecastChart`, the words measured as drawn), as the strip already meant ("块太窄就不印").
  4. **The test's own reach.** At AX5 on 320 pt, Body age's Show was never found where it could be tapped: `AppLaunch.reveal`
     swipes, and a swipe coasts on. The test now drags in measured steps, as it does through a page.
- **What the pictures showed that the test cannot** (it checks the edges, not where a text breaks):
  5. **"Recovery" broke inside the word** in the ledger at AX3 on the 402-pt phone and at AX5 on the Pro Max ("RECOVE" over
     "RY", "RECO" over "VERY"). This morning's closer columns kept the names' column within the design's 132 pt, which
     "Recovery" in small capitals outgrows. The names' column now always holds the names on one line (wider than 132 when it
     must), and the names go over the days only when the days would then be narrower than 22 pt (`NotebookWeekLedgerFit`; a
     new test, `namesWhole`; the 17 fit-rule tests pass on Linux).
  6. **The Notebook's sky strip broke its start time** at AX5 on the Pro Max ("10:30 A" over "M", "上午" over "10:30"): its two
     times sat in an `HStack` with a `Spacer`. Now they sit side by side while both fit, else the end's under the start's, at
     the right (`RowOrColumnLayout`), each time whole.
  7. **The Energy page's strip** places its labels at fixed points and draws them at their own sizes. By the sizes measured
     in the pictures its two times overlap at AX5 on a 402-pt phone (about 350 pt of times on a 296-pt strip), and with a
     fixed 30 pt over the strip and 38 under it, "Now" and the times reach past the chart onto the words around it at the
     larger sizes. The end's time now goes a line lower when the two do not fit side by side, and the room over and under the
     strip is the mock's or the stamps' measured line, whichever is more; the chart grows by what it needs. Not yet seen in a
     picture.
  8. **The round script:** the Pro Max pass's 60 pictures came back under their export names (`<UUID>.png`, still in
     `docs/ui-screenshots/` from `6b715e00`): they had been exported into the main set's folder. They are now exported and
     named in a folder of their own, and a failure shot's name carries the window's width, so the two passes' "native" shots
     differ.
- **Seen, not changed: Roger's call.** At AX5 the detail pages' header line does not fit a 320-pt layout: its stamp breaks
  inside its words ("Forecas" over "t at", "10:24 A" over "M"), and on every phone the sheet's pencil grabber crosses the
  header's label at AX5. The app caps no text size anywhere. iOS's own navigation bars stop growing at the accessibility sizes
  and show their text large on a long press; the same for the sheets' header line is the smallest change.
- **Linux:** the app type-check at `f3388d33` (the first four fixes): the app and widget in all four configurations, their SIL
  passes and every package and test target with 0 errors and 0 warnings; the UI tests only their 6 known Linux-only errors
  (swift-corelibs-foundation), none in `NotebookFitTests`; no slow type-check. The same
  type-check at `b508a07d` (fixes 5 to 8): the same result, 0 errors and 0 warnings outside the UI tests' 6 known ones.
- **Next:** the fit test alone on this commit (`LONGROAD_UI_ONLY=NotebookFitTests`, with the Pro Max pass and its pictures),
  then the Beta archive if it is green.

## The Mac slept through the round; the guard widened to every phone (30 November 2026, morning, Seattle)

- **The round on `e5b3b3e7` did not finish.** It was sent to the Mac session at 03:05 PST, while the Mac mini slept: it ran in
  a dark wake and the Mac kept falling asleep ("Dark Wake Thermal Emergency" in the power log), so `swift test` crawled until
  the Mac session's two-hour limit stopped it at about 05:20. No test had failed; nothing was committed or archived. The
  `send_later` check-in for it ended `ACCESS_DENIED`, so nobody saw it until Roger asked at 09:58.
- **The fix:** `tools/mac-stay-awake.sh` wakes the Mac fully (`caffeinate -u`) and holds idle, disk and system sleep off until
  the calling script ends (`caffeinate -ims -w <PID>`); the round, the widget check and the archive call it after their macOS
  check, before the build lock. Tests: `tools/mac-stay-awake/tests` (a stand-in caffeinate; the order in the three scripts),
  and the caller tests of the build volume. The Mac session starts the next round with `nohup`. Pitfall in
  working-with-roger.md.
- **Roger, the same morning:** his phone is an iPhone 17 Pro under Display Zoom; and "其他手机，比如说 Pro Max，还有其他的正常
  字体或者缩小字体，或者放更大的字体也都要没问题". So `NotebookFitTests` now checks two widths: the 320-pt layout at eight sizes
  (the smallest, xSmall, joins), and the simulator's own width at the smallest, the default, xxxLarge and AX5 (402 pt on the
  round's iPhone 17 Pro). `tools/mac-close-out.sh --ui-tests` then runs it once more on an iPhone 17 Pro Max at its own 440
  pt (`DV_FIT_WIDTHS=native`), with each page's top at the default size and AX5 attached as a picture (`fit_*`,
  `DV_FIT_SHOTS=1`). About 108 launches in the main pass and 36 on the Pro Max.
- **Roger, the same morning, on the fix's three forms:** "解决方案不是做多个版本，而是说把这个系统的显示做成一个自适应的一个状态",
  then "就根据苹果原生态的逻辑，如果真要换排版没办法才能看得舒服的话那就换". It is one adaptive layout already (one set of views, laid
  out by the width each piece is given; the phones named above are the guard's samples). One place moved more than it had to:
  the "Last 7 days" ledger stacked its names over the days whenever the design's names' column did not fit, so a 320-pt layout
  (his phone) stacked them at every size. Now it first draws the columns closer (`NotebookWeekLedgerFit.arrangement`): the
  names' column as narrow as the names, each day's drawing giving way to its column down to 22 pt (about three quarters of the
  head), the weekday stamps "W" and "三" when "Wed" and "周三" do not fit; only then the names go over the days, and the list
  comes only when not even "W" fits seven across (Chinese at AX5 on 320 pt). Estimated from the fonts (the app measures): on
  320 pt English keeps the columns up to xxLarge and Chinese up to AX1; at xLarge, his size, the head is about 22 pt in
  English and 28.7 in Chinese (30 in the design). The Mac round's screenshots will show it.
  Linux: the 16 fit tests pass. His preference is in working-with-roger.md, "Product taste".

## The Notebook fits every phone and text size (30 November 2026, early morning, Seattle; branch `claude/notebook-fit`)

- **Roger, 30 November 2026, on Beta 2233.2:** in the Notebook, the "Last 7 days" tab and the "You, today" page (今天的你)
  have parts that run off the right edge of the screen; he suspects his large text size. Every phone size and every text size
  must fit. His model and size are not known yet, so the worst case was assumed: Display Zoom's 320-pt layout, at every size
  from the default to AX5. (His phone as recorded on 9 November: an iPhone 17 Pro under Display Zoom, laid out 320 pt wide, one
  size above the default.)
- **What ran off**, worked out from the code (points; a page's content is the screen less 104 pt, the hub's cards' less 64):
  - **"You, today", the last seven days:** a 34-pt head scaled as body in a 46-pt cell, seven of them 322 pt in a column of
    216 on 320 pt and 298 on the round's 402-pt phone: 106 and 24 pt too wide at the default size, 610 and 528 at AX5. The
    page was laid out wider than the screen and centred on every phone under 426 pt, at every size; the round's own
    `detail-figureAge_en_light_default.png` shows it (the text column 12 pt left of its place).
  - **Last 7 days:** the names' column (76 pt scaled as caption) beside seven 30-pt heads at every size below AX1, whatever
    the width: 286 pt in a 256-pt card at the default size on 320 (30 over), 299 at xLarge (43), 324 at xxxLarge (68; 13 on a
    375-pt phone). A weekday wider than its column was cut to "…" (Chinese at xxxLarge on 402).
  - **The hub's "You, today" card:** seven heads and today's ring, 258-260 pt of a 256-pt card on 320 from xLarge.
  - **Found in the sweep:** the detail sheets' close button in a fixed 54-pt column (69 pt at AX5: 15 pt past the sheet's
    edge on every phone, 7 at AX4); Recovery's four tier cells two by two (233 pt at AX3 and 301 at AX5 in 216 on 320; 3 over
    at AX5 on 402); Body age's veil before its words in an `HStack` (the veil 287 pt at AX5: 15 over at AX3 on 320, 85 at AX5,
    3 at AX5 on 402); the charts' value at the line's end (Recovery, Body age; hidden from VoiceOver) in a fixed 34-pt room,
    past the card from AX3 and past the screen at AX5 on 320. Not an overflow, the same pattern: a calibration check's count
    beside its words below AX1 at any width (the words left 66 pt at xxxLarge on 320).
- **The fixes**, each by whether it fits the width it is given, never by a text-size threshold; the rules are pure and tested
  (`Sources/AppPresentation/Readouts/NotebookLayoutFit.swift`), the layouts in `App/Notebook/FitLayouts.swift`:
  - the ledger in three forms: the names beside seven columns (the design), the names over seven columns, a list; a day's
    column is its head or its weekday stamp as drawn. Unchanged at the default size from 375 pt up; on 320 the names stack;
  - the strips of heads (the page, the card) in equal columns, each head giving way to its column, four over three when the
    letters do not fit (Chinese from AX3 on 320). The page's heads are 30.6 pt at the default size on 402 (34 drew the page
    off the screen) and 18.9 on 320; the card's unchanged from 375 pt up, 28.6 on 320;
  - the close column at least 54 pt; `RowOrColumnLayout`'s two-column grid one column when two do not fit; the veil and the
    count beside their words while the words keep their line or half of it, else under or over them
    (`BesideOrUnderLayout`); the charts' end value measured and given its room.
- **The guard:** `UITests/NotebookFitTests.swift` lays the Notebook out 320 pt wide on the round's simulator
  (`-DVLayoutWidth 320`, which the hub and the detail sheets now follow, `DebugSheetLayoutWidth`; no simulator is narrower
  than 375 pt) at the default, xLarge, xxLarge, xxxLarge, AX1, AX3 and AX5. It scrolls each page from top to foot and fails on
  any element of the sheet more than 1 pt past the layout's left or right edge, naming the page, language, size and element,
  with the screen attached (`failure_notebookFit_*`). Pages: the hub's two tabs (old-timer's day: all four rows), "You, today",
  Energy, Day so far, Recovery, Body age veiled, shown and calibrating; English everywhere, Chinese on the hub and "You, today",
  Chinese everywhere in Roger's full check (`--full-audit`). About 63 launches, roughly 10 minutes, not yet timed.
- **For the eye:** six tour stops, `notebook-week-xxxL`, `-AX3` and `detail-figureAge-xxxL`, `-AX3` on the 402-pt phone, and
  `notebook-weekZoomed` and `detail-figureAgeZoomed` at Roger's recorded setting (320 pt, xLarge, light and dark).
- **AX5, not AX3:** the UI tests' `ContentSize.accessibility3` was `UICTContentSizeCategoryAccessibilityXXXL`, the largest
  size, AX5; so the tour's "AX3" shots were AX5. It is `accessibility5` now and the tour's size "AX5"; a true AX1 and AX3 join.
- **Linux:** `tools/linux-check/run.sh` green (3,355 tests in 487 suites, the 15 new fit tests among them; the imaging checks
  with numpy 2.5.3 and Pillow 12.3.0; no slow type-check). `tools/linux-check/app-typecheck/run-all.sh` green: the App and
  the widget in Debug, Release, Internal and Beta with 0 errors and 0 warnings, the SIL checks clean, the UI tests with only
  the six known Linux-only errors (none in the new test). `tools/strings.py check` clean (no strings changed).
- **Only the Mac round and a phone can show:** that SwiftUI lays these out as reasoned (the guard's first run); the forms and
  rows on screen (the six stops); the guard's run time; and on Roger's phone, at his real setting, that nothing runs off.
- **Merged into the work branch** the same morning (`claude/notebook-fit` at `b979ca8b`), after a read of the diff: Roger asked
  for the fix, and his next test build should carry it. Next, a Mac round on the work branch with the UI tests (the guard's
  first run and the six stops), then a Beta archive if it is green.

## Beta 2233.2: smooth start, eight packs and the new words, archived for Roger (29 November 2026, 16:43 to 18:46, Seattle)

- **After Roger's restart** the round ran on `af855cd4`; `tools/mac-close-out.sh` attached the T7's image itself and the volume
  read. Results `d1baa2ce`: 5,486 package tests passed (2 known issues); Debug, Release, Internal and Beta at 0 warnings; the
  release harness clean; the UI suite with the slow tests, 117 run, 20 skipped, 0 failures.
- **The widget's simulator check** (`093b23f9`, evidence in `docs/ui-screenshots/widget-sim-d1baa2ce/`): passed, first frames
  clean, memory within its budget. Two things to watch:
  - the widget's peak memory was **57.7 MB against the check's 58 MB budget** (54.0 MB in the round before): the older man's
    walk added fonts. If the phone shows a blank or frozen widget, this is the first suspect;
  - the check does not exercise the older man's walk (`LRDrawnOldWalk`, `LRDrawnPulse3`), so only the phone can show that
    it draws, through Settings, "Widget clip (beta)".
- **Beta 1.0.0 (2233.2)** archived from `093b23f9`, the release harness clean, left in the Organizer, not uploaded. Its row
  goes into [release/builds.md](release/builds.md) once Roger has uploaded it.
- **The UI text pass, on real screenshots:** the before (`9f9ade8c`, 26 November) and after (`d1baa2ce`) of items 1, 4, 5, 6
  and 7, in Chinese, were sent to Roger as three sheets; all seven answers show as decided.
- **A check-in that did not fire:** the one-shot reminder armed for 18:26 failed with `ACCESS_DENIED` and never reached this
  session, so the result reached Roger only when he asked, at 01:49 on 30 November. When a reminder matters, read its
  `last_run` with `get_trigger` at the next chance rather than trusting it fired.

## Student competitions: which fits, and two letters to the Buerk Center (29 November 2026, evening, Seattle)

A discussion with Roger, not a decision. Nothing in the code or the release changes with it.

- **Roger:** he is a UW student, and he wondered whether the app's theme fits the competitions, whose past winners look
  "高大上". The three competitions on his roadmap page were checked at the organisers' pages (29 November; the UW pages read
  through a fetch tool):
  - **Hollomon Health Innovation Challenge:** opens 1 December 2026, due at noon on 25 January 2027, Challenge Day 25 February.
    Its scope reads "any product, process, or service that highlights a new approach to wellness, care and treatment, safety,
    or access", so a consumer wellness app is inside it; no consumer app won in 2026, and the criteria include a regulatory
    path. Teams must be student-led; solo entry is not stated. A 5 to 7 page Business Summary. Prizes $15k, $10k, $5k, $5k and
    three of $2.5k, no equity. Contact: Marghe Guaita, the Challenge's manager.
  - **Dempsey Startup Competition:** opens late February, a 5 to 7 page summary due 5 April 2027, the Investment Round on 6 May,
    the final on 27 May. One person may enter but should add people before the Investment Round. A Consumer Product prize; its
    Health & Wellness prize is worded "prevent, diagnose, or treat diseases", wording Longroad must not use. Contact: Yuko
    Oaku, the program manager (office hours bookable on the page).
  - **Swift Student Challenge 2027:** 8 to 28 February; an Xcode app or an app playground, judged offline, no sign-in, "created
    entirely by you as an individual"; others' art only under narrow terms (the eligibility page names open-source code and
    public-domain images). Winners get a Developer Program year and a gift; 50 Distinguished Winners a three-day WWDC trip;
    Apple's Newsroom profiles 3 or 4 a year.
- **The advice given:** Dempsey as the main aim (by April the app may be launched, with real numbers); Hollomon as practice,
  since the same summary serves both; the Swift Student Challenge only if Roger wants Apple's network or a job there, given
  February's load, the illustrator's art and a question over AI-written code under "entirely by you".
- **Two letters drafted in English** for Roger to send from his UW address: to the Challenge's manager (solo entry, scope for a
  consumer wellness app, launch or revenue before Challenge Day, incorporation) and to the Dempsey manager (team, the Consumer
  Product category, entering both competitions in 2027, demoing on an iPhone and an Apple Watch). Each has an optional line
  on prize money for an international student, which Roger keeps or deletes; whether he is one is still not stated.

## Eight drawn packs in the work branch, for Roger's test build (29 November 2026, about 01:15, Seattle)

- **Roger, about 01:10:** "你顺便把另外一个 agent 推上去的完整的动作包融合，然后形成一个比较完整版本的一个 app，我来测试一下" (merge the
  complete action packs the other agent pushed, so he can test a fuller app).
- `claude/drawn-frames-handover` (`c275b3a7`, the entry below) is merged into the work branch: the older man's walk, his stand
  and seat mended at the ear; eight packs, 484 fonts, 24,432,260 bytes, under the 25 MB cap. Only this page conflicted (both
  sides added an entry at the top); both entries are kept.
- The next Mac round, after Roger's restart, runs on this head: the full round, the widget check, then a Beta archive in the
  Organizer for Roger to upload. That build carries the smooth start, the eight packs and the UI text pass together.

## A replug does not clear the dead mount; only a restart does (29 November 2026, about 01:05, Seattle)

- Roger ejected the T7 and plugged it back in. At 01:02 Seattle the Mac session checked again: "Longroad Build" still gives the
  Input/output error, and `hdiutil info` still lists the image as `/dev/disk9` under the same helper (PID 9563). The image's
  helper holds the attachment, so a replug leaves it. Roger is asked to restart the Mac with the T7 plugged in.
- `tools/mac-build-volume.sh`: when even `hdiutil detach -force` is refused, the message now says to restart the Mac (and why
  ejecting or replugging will not help), not "eject or replug"; its test checks that. The pitfall in
  [working-with-roger.md](working-with-roger.md) ("A dead mount after the T7 drops off") says the same.
- The round, the widget check and the Beta archive wait for the restart; the Mac session holds the instructions.

## Drawn frames: the older man's walk joins the packs (28 November 2026, 22:22 to 22:46, Seattle)

- **Roger, about 22:22, on `old-walk11-3s` playing at the top of his review page beside his stand:** "可以的看着". It is the
  older man's walk (`old.walk`). The stick stays the straight one; her crook is a separate step only if he asks for it.
- **How it got here.** At 12:50 that day Roger had sent round 9's walk (`old-walk7-3s`) back for two details, keeping the
  posture and the hands: "他下巴完全是扁掉的，就是头型都不对了" (the chin flattened, the head's shape wrong) and "他那个马甲下面有一个穿模的
  那一条，穿到了那个黄色的外衣上面" (a strip under the waistcoat lying across the yellow sweater, there since round 6). Round 10 (the
  outside session's local lane on `claude/drawn-frames-r9`; composition only, nothing bought, the ledger still $22.87 of $40):
  - the chin and jaw are the illustrator's own, from her face layer (`examples/character-parts-lab/characters/old/face.png`),
    where her drawing's collar had hidden them; her head's outline against her layered head, 0 px missing in every frame;
  - the waist: measured to be one rigid drawing through the loop, it was mended once on a master in the torso's own
    coordinates and carried to the 90 frames, with the sleeve and the fist as a layer of their own (a first build that
    re-measured the waist in every frame gave stepped edges and dotted lines, and was not shown to him);
  - nothing else changed: against round 9, 0 pixels differ outside the head and the waist in all 90 frames.
  Every round's notes: `tools/widget-bake/generation/ages/NOTES.md` (rounds 6 to 10f) and the outside session's entries on
  `claude/drawn-frames-next`.
- **The generation lane's later work, brought by path** from `claude/drawn-frames-r9` (never merged), as the first hand-over
  brought the earlier: its notes, its tools (`tools/widget-bake/generation/ages/tools/`: the rounds 7 to 10 composition
  tools), the outside session's review tools (`ages/review/`: `headmatch.py`, `regions.py`, `loopscan.py`, `torsotrack.py`,
  `loopdiff.py`), `generations.jsonl` and the ledger (`ages/ledger.md`, from the branch's `ages/out/ledger.md`: 49 rows,
  $22.87). The generated outputs (`ages/out/`) stay on that branch.
- **The stand and the seat, mended at the ear** (announced on his page and in chat before his answer): a hole in the matte
  beside the lobe (round 5's keyed-out earring; alpha down to 46 in the stand, 111 in the seat) that the dithered alpha shows
  as a see-through dot. `ear_dot.py` filled it in copies, `old-stand3b` and `old-seat3b` (`61205cb6` on
  `claude/drawn-frames-r9`); every changed pixel lies within an 11 px box at the lobe, 0 elsewhere in all 60 frames of each.
- **This branch** (`claude/drawn-frames-handover`) fast-forwarded to the work branch's `85155519`, then: the three loops copied
  by path from `claude/drawn-frames-r9`; `ages.json` gains `old.walk` (`3ecfcb91`) and points `old.stand` and `old.seat` at the
  mended loops; its `from` is now `claude/drawn-frames-r9`, which holds `claude/drawn-frames-gen`'s history; `old-stand3` and
  `old-seat3` removed.
- **The bake** (`tools/widget-bake/bake.sh ... --ages tools/widget-bake/drawn-ages --install`, the pinned tools), run twice:
  every check of every clip passes; the walk on 30 lanes `LRDrawnOldWalk0` ... `29` with the first 3 s shutter
  `LRDrawnPulse3`, tile 104 x 201 px, 1,709,640 bytes against its 3,000,000; four of its 30 baked frames stand about 1 pt
  above the ground line (the far foot in its swing), noted as the runs' flight is; the repro bake byte-identical; installed,
  0 differ. **484 fonts, 24,432,260 bytes** (453 and 22,721,760 before), under the 25 MB cap. Only the older man's fonts,
  the table's `ages` and the two plists' font lists change.
- **One test fixed at its cause.** `test_the_installed_sequences` required exactly three shutters at the end of the table's
  file list (the loops', A's and B's); the walk brings a fourth period, and the first bake's run of the tests failed on it.
  The test now expects those three, then each period a pack adds, in the table's order (`table_files`), and that the older
  man's walk brings `LRDrawnPulse3`; checked against the table before the walk (three, as before) and after (four).
- **Checks on Linux:** the bake's tests (77 run, 6 skipped) pass; `tools/linux-check/python-tests.sh` with the pinned Python
  (the simulator check 80, the build lock 9, the build volume 20, the bake 77) passes; `tools/linux-check/run.sh --filter`
  on `BuildVariantGuardTests`, `DrawnFigureAgesTests` (`bundledPacks` reads the real table: eight packs, the walk 3 s on
  `LRDrawnPulse3`), `DrawnFigureLoopsTests`, `DrawnFigureStartFrameTests` and `DrawnFigurePrototypeTests`: 51 tests in 5
  suites passed, and its type-check timing of 40 modules is clean.
- **No Swift change** (one test comment). The main line merges this branch, a fast-forward while the work branch is at
  `85155519`; the Mac round then covers it, and the phone shows the first 3 s shutter. Notes updated:
  `tools/widget-bake/drawn-ages/NOTES.md`, `Widget/DrawnFigure/PROVENANCE.md`, `docs/handoffs/drawn-ages.md`, `CHANGELOG.md`.

## The Mac round waits on the T7 again; the UI text pass joins the work branch first (28 November 2026, about 14:20, Seattle)

- **The round on `e7d07761` did not start.** At 12:58 Seattle the Mac session ran it; `tools/mac-close-out.sh` stopped before
  the pull, as it should: "Longroad Build" is attached as `/dev/disk9` but cannot be read (Input/output error),
  `hdiutil detach -force` gives "资源忙" (resource busy), and a fresh `hdiutil attach` gives "错误的文件描述符" (bad file
  descriptor). The Mac had not been restarted (`uptime`: up 1 day, 16:07); only Claude or Remote Control had. Nothing was
  quit, killed or deleted. The image on the T7 still reads (its `bands` folder lists 6,934 entries).
- **Roger's step:** eject "Longroad Build" in Finder, or unplug the T7 and plug it back in, or restart the Mac (the sure one).
  Building on the Mac's own disk instead is advised against: 26 GiB free, and a round with its archive took about 22 GiB.
- **The UI text pass is merged into the work branch** (`7f008904`, from `491bf3bd`), ahead of the round rather than after
  its Beta as first planned: the round had not started, so one round now validates both, takes the screenshots Roger is to
  compare, and its Beta carries the smooth start, the seven packs and the new words together. If the text pass's UI tests
  fail, that round is red and gets fixed before any archive.
- **A false alarm fixed at its cause:** the text pass's lane saw `build_figure_parts --check` fail on 9 part images on an
  untouched `e7d07761`. It had run the check with the widget bake's Python (Pillow 13.0.0); the figure's images are made
  with Pillow 12.3.0 and numpy 2.5.3, the versions the two Linux workflows install. With those, the check passes. A failed
  check now names the installed versions when they are not the pinned ones (`PINNED_VERSIONS`, `version_note()` in
  `tools/watercolor-art/build_figure_parts.py`), so nobody regenerates the art over a version difference.
- **Next:** once the volume reads, the Mac session runs the full round on the work branch's head, then the widget's simulator
  check (evidence in `docs/ui-screenshots/widget-sim-<head>/`), then a Beta archive left in the Organizer for Roger. The
  screenshots to show Roger for the text pass are listed in the entry below.

## The UI text pass: Roger's seven answers (28 November 2026, afternoon, Seattle)

Branch `claude/ui-text-pass`, off the work branch at `e7d07761`, pushed for the next Mac round; merged into the work branch as `7f008904` (entry above).

- **Roger's words** (about 13:00 Seattle, after the before and after mockups of the
  [UI text audit](reviews/2026-11-25-ui-text-audit.md)'s section 4):
  "首先那个开始专注的现在就挺好，然后那个就是专注结束页专注时的进度，这个 UI 做的还是有点，就是有点令人困惑……但是专注功能不是我们的主推功能，我们主推是动画，所以也不用改太多。那目前这样的话就就先改吧"
  ("Start focus is fine as it is; the end page and the progress during focus are a little confusing… but focus is not our lead
  feature, the animation is, so it need not change much. As it is now, make the changes").
- **What changed, item by item** (the rule is D-UI-22; the D-UI entries touched say the same with the date):
  1. **L1, done:** the scene Home has no why line under its verdict ("Recovery is steady, and your energy is clear until 2:39
     PM."; the 16 keys `scene.why.*`). The Recovery and Energy notes say it. `SceneHomeWords` holds the annotations only (its
     `Why`, `Energy` and the clock parameters went); `SceneHomeOverlay` draws the date, a landing card and the verdict (with the
     first run's links). The text block is measured, so its freed height is the notes' without any constant changing:
     `SceneAnnotationLayout` (comments only) and `SceneGeometry` are unchanged, and the list fallback stands under the verdict.
     A new layout test, `verdictWithoutTheWhyLine`, sweeps every screen, tier, sky, body, place and posture with the block one
     why line (54 pt) shorter: every state whose notes stood on the picture still does, none comes nearer the figure than 8 pt,
     and there are no more lists than before (with the block 120 pt taller instead, it fails, as it should). D-UI-19 item 2.
  2. **L3, no change:** "Start focus" / "开始专注" and its first-use lines stay.
  3. **L4, no change:** the handle's caption "Swipe up for the Notebook" / "上滑打开笔记本" keeps its first three openings.
  4. **L6, done:** no picture glosses. The Notebook's cards show the plain name alone (`home.notebook.word.*` removed, and the
     card face's `word`); the Recovery card has no sub line ("Gentle" / "缓坡", `ReadoutText.tierSlopeWord`; VoiceOver now reads
     "Recovery. Steady. 46 milliseconds, Within range"); the week's rows read "You" and "Recovery" (the sleep and steps
     rows keep their units); the four metric pages drop "In the picture: …" / "在画里：…" from `detail.gloss.*` and keep the
     first sentence ("How far through today's movement you are." / "今天的活动量走到哪了。"); body age's line had none.
     `tierSlopeWord` stays where it is the tiers' own word (the Recovery page's tier scale, the tour's tiers, the rhythm
     settings). D-UI-19 item 6.
  5. **L12, done:** the tour's example carries Home's own notes for its state, through the same code (`SceneHomeText`):
     "Recovery · Strained" / "恢复 · 很吃力" under the steep slope and "Energy · Clear until 2:40 PM" / "精力 · 晴到 下午2:40"
     by the sun (Home's usual form; the example's time is `TourPage.exampleClearUntil`, and a time is not a measured number.
     Home's other form, "Clear for the rest of the day", is about 205 pt wide in English at the default size and would reach
     the sun on a 320-pt screen one text size up). The sky card's title "The sky is the next few hours" / "天空是接下来几个小时"
     is gone, with its mark (it repeated the first sky's); its three skies stay in the slope card's column. "The slope is today's resistance" stays. Keys removed:
     `onboarding.tour.note.sky`, `.note.slope`, `.weather.note`, `.slope.note`, `.weather.title`. D-UI-19 item 6.
  6. **L13, done:** the focus card no longer prints the progress word ("Just started / Halfway through / Almost done"). The
     timer shape is one VoiceOver element (`AccessibilityID.Focus.progress`), named for the stretch with the Live Activity's
     words ("Reading progress", "Walk break progress", and "Exercise progress"; three new `focus.progress.*.a11y` keys) and
     valued with the word, updated every second as before. The next step stands alone under the shape: `focus.reading.next`
     "Then walk %lld min" / "然后走 %lld 分钟", `focus.walk.next` "Then back to the book" / "然后回去读书", with no "· ". The
     timer shapes lost their own `accessibilityHidden` (the entry's element ignores their children). D-UI-9 and D-UI-10 (A2).
  7. **L14, done:** the session-end sheet has no cost sentence title and no caption ("What this session cost your body. It
     isn't a score."; `focus.endSheet.caption` removed). The three facts open the card: no printed rule over them
     (`SessionFactsRow(ruleAbove: false)`) and the card's top 5 pt, so the first label stands 16 pt under the card's edge, where
     the title stood. "Focus ended <times>" is the sheet's heading for VoiceOver (`DetailSheetFrame(labelIsHeading:)`, off for
     every other sheet), then the facts ("Seated, 95 min, 4 stretches"), the question, the five figures and Skip. AppCore's
     cost sentence is unchanged and still ends the Live Activity. Spec 10.5 amended; D-UI-10.
  8. **D-UI-20 item 2 reworded**, as agreed: "every state on five screen sizes has a clear place for every note"
     (每种情况都给每条文字一个位置) became "when they do not fit, the notes become a list, and nothing ever covers the figure"
     (放不下就用列表，但任何时候都不挡人).
- **Not part of this pass:** the audit's other rows (about 290). They stay proposals. In focus nothing else changes.
- **Strings:** 26 keys removed, 3 added, 6 values changed (four metric pages' lines, the two next steps), four comments
  updated; `tools/strings.py` and `UIStringCatalogTests` no longer list the why line's lowercase clauses.
- **Tests:** `SceneHomeWordsTests` (the why tests replaced by the notes' values), `SceneAnnotationLayoutTests`
  (`verdictWithoutTheWhyLine`, new), `OnboardingCatalogTests.tourPagesExist` (the removed keys stay gone; Home's keys the
  example needs exist), `UIStringCatalogTests` (the lowercase list; the punctuation case on a neutral key). UI tests: the
  scene Home's tests and the tour's scene stops wait for the Recovery note (`LaunchScenario.sceneReadoutsAnchor`) instead of
  the why line; `HomeTests` asserts the why line is absent and holds the notes off the verdict and the figure;
  `AccessibilityAuditTests.testHomeScene*` use the new anchor; `FocusSessionTests` checks the timer shape's element and value.
  The classic Home's tests and stops keep `Scene.summary` (its summary line is unchanged).
- No engine, SceneRendering drawing, storage or encoding change; no version or fingerprint moves (SceneRendering's only change
  is a comment and a test).
- **Checks on Linux (28 November 2026):**
  - `tools/linux-check/run.sh`, everything: 3,340 tests in 484 suites passed (one more than the 3,339 of `claude/integrate-next`'s
    entry below: the new layout test); the slow type-check guard clean (40 modules, no expression over 2000 ms, no function body over 6000 ms);
    the Python tools' stdlib tests passed (the simulator check 80, the build lock 9, the build volume 20). It ran with a Python
    without numpy and Pillow: `build_figure_parts --check` reports pixel differences in nine of the grown-up's and the older
    man's part images on this machine with the bake's pinned venv too, and this branch touches none of its inputs or outputs,
    so that check and the bake's tests ran separately (below);
  - `tools/linux-check/app-typecheck/run-all.sh`: status 0. The app and the widget in Debug, Release, Internal and Beta, their
    SIL passes and the package test targets with 0 errors and 0 warnings; only the six known Linux-only UITests errors
    (`NSPredicate(format:)`, `CVarArg`, `executionTimeAllowance`), none on a line this branch changed; no expression over
    2000 ms, no function body over 6000 ms;
  - `python3 -I tools/strings.py check` and `selftest`: clean;
  - `verdictWithoutTheWhyLine` made to fail on purpose (the block 120 pt taller instead of 54 pt shorter): it fails;
  - `tools/linux-check/python-tests.sh` with the bake's pinned venv (Pillow 13.0.0, numpy 2.4.6, fontTools 4.67.0) and
    `LONGROAD_REQUIRE_IMAGING=1`: the simulator check 80, the build lock 9, the build volume 20, the bake 77 (6 skipped); all
    passed;
  - `build_figure_parts --check` with that venv on an untouched export of the work branch's `e7d07761`: the same nine
    differences (`figure-part-middle-farm_far`, `…-farm_near`, `…-shin_far`, `…-shin_near`, `…-thigh_far`, `…-thigh_near`,
    `…-uarm_far`, `…-uarm_near`, `figure-part-old-cane`), so they come before this branch; `claude/integrate-next`'s entry
    below reports the full run green with imaging, so the cause is this machine or that check's inputs, for the figure lane to
    look at.
- **The Mac round must show Roger** (screenshot tour stops, both languages where the tour takes both):
  - L1: `home-scene` (light and dark), `home-scene-steepRain`, `home-scene-oldTimer`, `home-scene-sky2200`,
    `home-scene-sky1800`, `home-scene-small`, `home-scene-largestText`, `home-scene-largestTextNight`;
  - L6: `notebook` and `notebook-week` (light and dark), `detail-slope`, `detail-weather`, `detail-road`, `detail-figureAge`;
  - L12: `onboarding-tour`, `onboarding-tour-rows`, `onboarding-tour-small` (and the store's `07-the-picture`);
  - L13: `focus`, `segmentRating` (and the store's `06-focus`);
  - L14: `sessionEnd` (light and dark), `sessionEndExercise`.
- **The Mac round** (CLAUDE.md, "Build and validation"):

```sh
cd ~/Longroad && git fetch origin && git checkout claude/ui-text-pass && git pull --rebase && LONGROAD_DERIVED_DATA="/Volumes/Longroad Build/DerivedData-LongroadCloseOut" LONGROAD_LOG_ROOT="/Volumes/Longroad Build/close-out-logs" caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow
```

## One integration for the next Mac round: `claude/integrate-next` (28 November 2026, about 03:00 to 04:00, Seattle)

Branch `claude/integrate-next`, pushed for the next Mac round; not merged into the work branch. It is the hand-over's line, the
T7's fix (below) and one port.

- **Which integration was kept, and why.** Two sessions merged the drawn packs with the work branch's smooth start (`977ad308`:
  the 1 s first frame, the stopwatch) in parallel on 28 November: the hand-over's own session on `claude/drawn-frames-handover`
  (`cbcb5ad8`, `3a31b45c`, `58a9c039`), and this session on `claude/integrate-drawn-packs` (`f111d2c2`). Both give the same
  picture on the phone: a pack's cold start on its own first frame. The hand-over's is kept. Its session keeps delivering on its
  branch (the older man's walk is still to come there), so the work branch follows its line, and each later hand-over commit
  merges without a second layout of the same files to untangle. `claude/integrate-drawn-packs` is superseded; it stays
  unmerged, for reference.
- **How it was built.**
  - Start: `claude/drawn-frames-handover` at `58a9c039` (it already holds the work branch's `977ad308`).
  - `bdee4761` merges `claude/mac-build-volume` (`10c9958a`, "The T7's dead mount" below). One conflict, this file: both
    sides' entries kept, newest first. The hand-over touched none of the Mac scripts, so they merged cleanly.
  - `cf86325b` ports what only `f111d2c2` had and was right, onto the hand-over's structure (below).
  - The hand-over moved on meanwhile (`8cc66772`: round 9's notes, documents only); this entry's commit merges it again. One
    conflict, this file: both sides' entries kept, newest first (round 9, 02:05 to 02:15, above the T7's, 02:14).
- **Ported.**
  - **The stopwatch names a picked pack.** `DrawnFigureStopwatch.Event.clip`, optional: the pack's name (`middle.walk`) on a
    drawn entry, only where it was picked in "Widget clip (beta)" (the widget's `packBody` passes `chosen ? pack.rawValue :
    nil`). The day's own choice is never written: its name would say the day's age and state. No key at all when there is
    none; the record's version stays 1, and a record written before reads with no pack. The page shows a line under such an
    entry: "Picked in Settings: Grown-up · Walk", "设置里选的：大人 · 走路" (one new string, `settings.widgetStopwatch.clip %@`;
    the row's words now come from one helper, `DrawnFigureClipPreviewRow.words`).
  - **Pack entries in the stopwatch at all:** checked; nothing was missing. The hand-over's `packBody` already records every
    pack entry, first frame, still or moving, as a drawing's (`3a31b45c`).
  - **Broader start-clip tests,** written against the hand-over's API: `DrawnFigureAgesTests.entryStartClip` (for every
    posture, band, recovery, age and beta pick, with the eight planned packs, without the older man's walk, and with no packs:
    the clip an entry starts on is the clip its moving copy plays; the pack's where one plays, its first frame in the pack's
    own fonts and never the child's drawing's; else the drawing's sequence or loop; the older man's walk, when held, is 3 s on
    30 lanes); a 3 s clip in `DrawnFigureStartFrameTests.firstFrameIsWhatTheLanesDraw`; `DrawnFigureStopwatchTests.pickedClip`.
  - **`DrawnFigurePrototypeTests` on Linux.** Its two scene tests (`drawingForParameters`, `decisionForParameters`) moved,
    unchanged, to the Mac-only `DrawnFigurePrototypeSceneTests`, beside the hand-over's `DrawnFigureAgesSceneTests`; the rest
    joins `pureWidgetCoreTests` in `tools/linux-check/Package.swift.linux`.
  - Comments: the release harness's note (`settings.widgetClip.*` among the beta words that are not needles; the packs' types
    unreachable in Release; a sentence that had lost its last word), the diagnostic's first-frame flag. Documents:
    [handoffs/widget-animation.md](handoffs/widget-animation.md) (the stopwatch, the files, the checks, the packs),
    [handoffs/drawn-ages.md](handoffs/drawn-ages.md) (the branch, the Mac runs, Roger's steps on the phone, Linux, the state),
    [architecture.md](architecture.md) section 7, CHANGELOG.md.
- **Not ported, on purpose.** `f111d2c2`'s `DrawnFigureLoops.startClip(for:play:)` and its single
  `firstFrameMotion(_:play:at:)`: the hand-over's two bodies each start on their own clip, which is the same answer, and
  `entryStartClip` holds it. Its gathering of every scene test into one `DrawnFigureSceneTests`, with `sceneStartClip` (which
  needs `startClip(for:play:)`). Its order of the beta rows in Settings (the hand-over's stays: the kill switch, the stopwatch,
  the clip).
- **Merge relation.** `claude/integrate-next` contains `977ad308`: while the work branch is there, its merge is a fast-forward.
- No engine, SceneRendering drawing, storage or encoding change; no version or fingerprint moves. Internal and Beta only.
- **Checks on this branch (Linux, 28 November 2026):**
  - `tools/linux-check/run.sh`, everything, with the bake's venv (Pillow 13.0.0, numpy 2.4.6, fontTools 4.67.0, bake.sh's
    pins) and `LONGROAD_REQUIRE_IMAGING=1`: 3,339 tests in 484 suites passed; the slow type-check guard clean (40 modules, no
    expression over 2000 ms, no function body over 6000 ms). Among them the drawn-figure suites: `DrawnFigureAgesTests`
    (with `bundledPacks` on the real table, fonts and manifest, and `entryStartClip`), `DrawnFigureStartFrameTests`,
    `DrawnFigureLoopsTests`, `DrawnFigurePrototypeTests` (in this run for the first time; before only in a scratch package) and `DrawnFigureStopwatchTests` (with
    `pickedClip`). Before that, a run of those five alone: 45 tests passed; with `entryStartClip` made to start every play on
    the drawing's clip instead, it failed, as it should. After two comment-only reflows, `--filter
    "WidgetCoreTests|SceneRenderingTests"` on the final tree: 138 tests in 16 suites passed, the type-check guard clean;
  - `bash tools/linux-check/python-tests.sh` with the same venv and `LONGROAD_REQUIRE_IMAGING=1`: the simulator check 80, the
    build lock 9, the build volume 20, the bake 77 (6 skipped; `InstalledFirstFrames` over every installed clip and pack);
    all passed;
  - `tools/linux-check/app-typecheck/run-all.sh`: status 0. The app and the widget in Debug, Release, Internal and Beta, their
    SIL passes and the package test targets with 0 errors and 0 warnings; only the six known Linux-only UITests errors
    (`NSPredicate(format:)`, `CVarArg`, `executionTimeAllowance`); no expression over 2000 ms, no function body over 6000 ms;
  - `python3 -I tools/strings.py check`: clean; shellcheck 0.9.0 and `bash -n` clean on `tools/mac-build-volume.sh`,
    `tools/mac-close-out.sh`, `tools/testflight-upload.sh`, `tools/widget-sim-check.sh` and `tools/check-release-harness.sh`.
- **Only the Mac and the phone can confirm:**
  - the full round on this branch: the Mac-only `DrawnFigureAgesSceneTests` and `DrawnFigurePrototypeSceneTests`, the app and
    widget builds with 0 warnings in every configuration, the UI tests, the release harness (no `DrawnFigureClipPreview`,
    `LongroadDrawnFigureClip` or stopwatch needle in Release; every `LRDrawn` font registered in Internal and Beta);
  - the T7's scripts under the Mac's bash 3.2 and BSD awk; only a real dead mount shows the repair (below);
  - `tools/widget-sim-check.sh` for the drawn widgets;
  - on the phone: a picked pack's line on "Widget start times (beta)", and how fast a pack's first frame comes and moves with
    453 fonts registered.
- **The Mac round** (CLAUDE.md, "Build and validation"):

```sh
cd ~/Longroad && git fetch origin && git checkout claude/integrate-next && git pull --rebase && LONGROAD_DERIVED_DATA="/Volumes/Longroad Build/DerivedData-LongroadCloseOut" LONGROAD_LOG_ROOT="/Volumes/Longroad Build/close-out-logs" caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow
```

## Drawn frames: the hand-over is built (28 November 2026, Seattle)

Branch `claude/drawn-frames-handover`, for the main-line session to merge and run on the Mac. The one document to act on:
[docs/handoffs/drawn-ages.md](handoffs/drawn-ages.md), "For the main-line session".

- **The lanes' commits.** Lane A, the bake (merged in `32845ab6`): `3b18e93f` the ages lane's tools, notes and ledger;
  `120e9c24` the final loops' frames; `081731aa` the manifest `tools/widget-bake/drawn-ages/ages.json`; `06ae52a4`
  `bake --ages`; `6064c7ef` the packs installed. Lane B, the Swift side (merged in `60bac6ff`): `b51f359f` the widget plays
  the day's age as packs (`DrawnFigurePlays`); `f81c49c4` the beta row "Widget clip (beta)". Close-out: `6bb8aca1`, and this
  entry's commit (the documents).
- **Installed:** seven packs in `Widget/DrawnFigure/drawn-loops.json` under `ages`: `child.run`; `middle.walk`,
  `middle.stand`, `middle.seat`, `middle.run`; `old.stand`, `old.seat`. Each 2 s on 20 lanes. **The older man's walk is not
  in:** Roger turned down two versions (27 and 28 November); a new one is being drawn. It is added with one manifest entry,
  its frames and a bake; no Swift change.
- **Numbers** (counted on the branch): 453 drawn fonts, 22,721,760 bytes (313 fonts, 14,447,312 bytes at `17a546eb`); 453
  `LRDrawn` fonts in each `Info-Prototype.plist`. `TOTAL_FONT_BYTES_CAP` raised on purpose to 25,000,000. Each font ships
  twice in Internal and Beta. Fallback (lane A's measurement): the grown-up's walk alone, 15,753,096 bytes.
- **The fix the merge exposed (`6bb8aca1`):** `DrawnFigureAgesTests.bundledPacks` required "the first bake's eight" packs;
  the table holds seven, so it would have failed on the Mac. It now compares the table with the manifest's keys: exactly
  those packs, each usable, with every per-pack check kept; a pack named `old.walk`, when present, is 3 s.
  `DrawnFigurePack.firstBake` left WidgetCore for a test fixture of the eight planned packs. Comments that said eight packs
  or a baked older man's walk now say seven. No behaviour change; the plays table is unchanged.
- **Checks on the merged lanes (Linux, before the work branch was merged in):**
  - `tools/linux-check/run.sh --filter BuildVariantGuardTests`: 15 of 15 passed;
  - `tools/linux-check/app-typecheck/run-all.sh`: status 0; app and widget in debug, release, internal and beta, the SIL
    passes and the package test targets with 0 errors and 0 warnings; only the known Linux-only UITests gaps (6 errors in
    `src-uitests`: `NSPredicate(format:)`, `CVarArg`, `executionTimeAllowance`); no expression over 2000 ms and no function
    body over 6000 ms. It ran after the code change of `6bb8aca1` and before three comment-only edits of the same commit;
    the outside session ran it again on the final tree (`2a5ba956`, 28 November, 01:25 to 01:50): status 0, the same six
    UITests gaps and nothing else, the same timing line;
  - `python3 -I tools/strings.py check`: clean;
  - `tools/linux-check/python-tests.sh` with the bake's venv and `LONGROAD_REQUIRE_IMAGING=1`: widget bake 74 tests (6
    skipped), simulator check 77, build lock 9; all passed;
  - `bash -n tools/check-release-harness.sh`: no syntax error (the script needs the Mac's builds to do more);
  - `DrawnFigureAgesTests` and `DrawnFigureLoopsTests` in a scratch package outside the repository: 28 tests in 2 suites
    passed, `bundledPacks` against the installed table, fonts and manifest. The package held the branch's own VitalsCore,
    SceneEngine and the four pure WidgetCore files (`DrawnFigureLoops`, `DrawnFigureAges`, `DrawnFigurePlays`,
    `DrawnFigurePrototype`), linked, not copied. Stood in: SceneRendering, replaced by one extension that gives
    `SceneParameters.figureEnergyBand` from the eye brightness (the real one reads the rig's pose). With one more manifest
    entry (`old.walk`) in the scratch copy, `bundledPacks` failed as it should. A preview, not the Mac's run.
- **The work branch merged in (28 November 2026, Seattle).** The work branch moved to `977ad308` after the
  hand-over was cut (`27291de6`: a drawn widget moves within a second from its clip's own first frame; the phone's stopwatch;
  WidgetCore's drawn-figure files on Linux). A trial merge conflicted in ten files. `cbcb5ad8` merges it into this branch,
  keeping both sides (the stopwatch row and the clip row; both diagnostic flags and lines; both sets of Release-only needles;
  both bake test classes; every progress and changelog entry, newest first; the work branch's entry "The drawn widgets move
  within a second" sits by its merge time, 28 November 00:22). `3a31b45c` makes the packs follow the start rule: a pack's
  cold start draws its own first frame (`DrawnFigureLoops.startClip(for:)` for a pack, `DrawnFigureArt.firstFrameMotion` for
  a pack), the line says "first frame", the stopwatch records it; where that frame cannot be drawn, the stills as before. A
  pack's scene state moved, unchanged, beside the drawing's (`DrawnFigurePrototype+Scene.swift`), so the packs' files and
  `DrawnFigureAgesTests` build and run on Linux (`pureWidgetCore`); the scene-based tests moved to
  `DrawnFigureAgesSceneTests`. With no `ages` in the table the widget takes the work branch's own path, untouched. The
  merge relation: `git merge-base --is-ancestor 977ad308 claude/drawn-frames-handover` succeeds, so the main line's merge
  is a fast-forward while the work branch stays at `977ad308`. The fonts, the table, both plists, the frames and the
  manifest are byte-identical to `4ed531cd` (`git diff --stat 4ed531cd` on them is empty).
- **Checks on the merged tree (Linux, 28 November 2026, after `3a31b45c`'s code):**
  - `tools/linux-check/run.sh --filter WidgetCoreTests`: 32 tests in 3 suites passed (`DrawnFigureLoopsTests`,
    `DrawnFigureStartFrameTests`, `DrawnFigureAgesTests` with `bundledPacks` on the real table, fonts and manifest). The run
    itself exited 1 for its type-check timing: `Tests/WidgetCoreTests/DrawnFigureLoopsTests.swift:435:25` 2415 ms and
    `Sources/FigureRig/FigureSkin.swift:90:16` 2413 ms (limit 2000), two files this merge did not change. Run again on a quiet
    machine: the same 32 tests passed, those two under the limit, and one other file over it,
    `Tests/InsightsTests/WellnessExportTests.swift:77:9` 2083 ms, also unchanged here: the timing moves with the machine's
    load, not with this merge;
  - `tools/linux-check/run.sh --filter BuildVariantGuardTests`: 15 of 15 passed, its timing clean;
  - `tools/linux-check/app-typecheck/run-all.sh`: first run status 1, only for timing
    (`DrawnFigureLoopsTests.swift:435:25` 2301 ms, `:151:25` 2070 ms; the work branch's file, unchanged here); run again on a
    quiet machine: status 0, every app, widget, SIL and package configuration with 0 errors and 0 warnings, only the known six
    UITests gaps, "no expression over 2000 ms and no function body over 6000 ms";
  - `python3 -I tools/strings.py check`: clean;
  - `tools/linux-check/python-tests.sh` with the bake's venv and `LONGROAD_REQUIRE_IMAGING=1`: widget bake 77 tests (6
    skipped; with the work branch's `InstalledFirstFrames`, now over the installed packs too, and `DrawnAges`' first frames of
    a 1, 2 and 3 s pack), simulator check 77, build lock 9; all passed;
  - `bash -n tools/check-release-harness.sh`: no syntax error;
  - the scene-based tests in a scratch package outside the repository: 40 tests in 5 suites passed
    (`DrawnFigureAgesSceneTests`, `DrawnFigurePrototypeTests`, and the three pure suites again). Linked, not copied: the
    branch's VitalsCore, SceneEngine, the seven drawn-figure WidgetCore files, the five test files, `Widget/`, `examples/` and
    `ages.json`. Stood in: SceneRendering, one extension that gives `SceneParameters.figureEnergyBand` from the eye
    brightness. A preview, not the Mac's run.
- **Linux could not run:** the rest of WidgetCore's test target, SceneRendering's SwiftUI side, the widget and the app
  (type-checked only), `tools/widget-sim-check.sh`, and the release harness itself.
- **Still open:**
  - the older man's walk (being drawn; recipe in `tools/widget-bake/drawn-ages/NOTES.md`);
  - the Mac round: `swift test --filter DrawnFigure`, the close-out, `tools/widget-sim-check.sh`,
    `tools/check-release-harness.sh`;
  - Roger's look on the phone with "Widget clip (beta)", and his answers: the mapping; a recovering grown-up (stand or sit);
    a tired running child (his yawn or his run);
  - only the phone can tell the extension's start and memory with 453 fonts, and whether a pack's first frame comes at once
    and moves within a second (the stopwatch's page shows it);
  - the illustrator's written consent for the generated frames, the coat's front vent included, before any public release.

## Drawn frames: round 9's stills pass the outside session's look; the hand-over meets a moved work branch (28 November 2026, 02:05 to 02:15, Seattle)

- **Who made round 9.** The operator's session stayed idle after the interrupt, asking its own user for a go-ahead and not
  acting on the scheduled messages (a "start now" at 01:26 changed nothing). So the stills were made by an agent of the
  outside session, by composition only (no network, nothing bought), in a worktree of the generation branch on
  `claude/drawn-frames-r9` (`33c0a872`; tool `ages/tools/round9_neck.py`; the notes' section "Round 9 (the outside
  session's own lane)").
- **The stills** (`out/review/old-walk7-key-neck.jpg`, `old-walk7-key-groundline.jpg`): her head unedited above the mouth
  (eye, brow, temple strokes, cheek stroke, blush, mouth, hair), on round 7's body, aligned to round 6 by the jaw; three
  heights of the jaw over the scarf. Chosen: 3 px over the scarf (a thin shaded strip of neck, as in round 6); touching is
  the second choice; 6 px was rejected by the lane itself as heading back to round 8. With the face covered the neck and
  scarf outline is round 6's. Edits to record, all below the mouth: the lower face filled to one smooth jaw curve with her
  own wash, one thin jaw line drawn (not hers), a ragged tuft of hair cut; the scarf's front lifted with its own paint by
  at most 4.2 px so that it meets her flatter jaw.
- **The outside session's look** (whole, at the page's size, beside round 6 and his stand; the review rule written down
  after rounds 7 and 8): the head rests on the scarf, nothing is stuck in anything, the neck is not longer than round 6's,
  he looks ahead and reads as an old man. Passed, and shown to Roger at 02:05 (the page's version 15) with one question:
  whether the head and the scarf are right. His answer is awaited.
- **The loop without a new clip.** Five trial frames (0, 11, 22, 33, 44) composed on round 7's clip hold together: no
  chin or mouth of the video's own head shows, the strip stays 2 to 3 px. The lane is building all 90 frames as
  `old-walk7-3s` with the per-frame lift smoothed over time, with per-frame checks and a preview beside round 6. Nothing is
  bought; the ledger stays at $22.87.
- **The loop, 02:15: `old-walk7-3s`** (`96431e2b`, `4aa7471f` on `claude/drawn-frames-r9`; tool `ages/tools/round9_loop.py`):
  all 90 frames composed on round 7's frames at the chosen placement, the scarf's lift smoothed along the loop and round
  the seam; nothing bought. The lane's per-frame checks: no pixel of the video's own head showing, the jaw 2 to 4 px over
  the scarf (1 px at one column in eight frames, never 0), nothing over the hair, no specks. The outside session's own
  measures: the hair 5,834 px with axes 117.8 x 67.6 against his stand's 5,979 and 117.8 x 69.4 (2.4% in area; his own
  size, no longer hidden by the scarf); the top of his head 582 to 590 px over the ground (575 standing); the placed
  head's steps at most 2.1 px, the seam 1.1 px; the back hand as round 7's (3.5 px in x, 4.9 in y); no detached piece in
  any frame. Looked at whole at the page's size beside round 6, every fifth frame, on both grounds: passes. **Neither the
  lane nor the outside session can watch it play**; it is on Roger's page (version 16), moving, beside round 6, with that
  said plainly and one question: whether it will do. It is not final and not in the hand-over until he says so.
- **The hand-over.** All of it was merged and checked (the final app type-check on Linux: status 0, only the six known
  UITests gaps), and the outside session's latest notes were merged in (`4ed531cd`). Then, before telling Roger it could be
  merged, the outside session found that this branch had moved after the hand-over was cut: `977ad308` (28 November,
  00:24, "drawn widgets move within a second from their clip's first frame", `27291de6`). A trial merge conflicts in
  about ten files and the packs were written against the old start. The integration agent is merging this branch's head
  into the hand-over branch, making the packs follow the new start rule and running every check again. Roger was told
  the hand-over is not ready yet, and why.

## The T7's dead mount: the scripts repair it themselves (28 November 2026, early morning, Seattle)

- **What happened.** At 00:25 PST a full round on Roger's Mac mini stopped after a minute, before it built anything:
  `hdiutil: attach failed - 错误的文件描述符`, then `mkdir: /Volumes/Longroad Build: Input/output error` (exit 1).
  - The T7 had most likely dropped off and come back. "T7 Shield" was mounted and readable, but the build cache image's old
    attachment was still listed (`/dev/disk9s2` at "Longroad Build"), and every read of it gave "Input/output error".
  - The scripts tested the volume with `[ -d … ]`, which fails on a dead mount. They then ran `hdiutil attach`, which failed
    because the image was still attached, and the round died on its first mkdir in the volume.
- **The fix.** Branch `claude/mac-build-volume`, from the work branch at `977ad308`; not merged.
  - `tools/mac-build-volume.sh` is new. It makes sure the volume is mounted and readable, and says so in one line:
    - readable (a real listing succeeds, and it is writable): exit 0, no hdiutil call;
    - the image not there (the T7 not connected): exit 1, no hdiutil call;
    - attached but unreadable: it detaches the device of the `hdiutil info` block whose image-path is exactly the build image
      (`hdiutil detach`, then `-force`), and attaches the image again; not attached: it attaches it;
    - then it reads the volume again. When that fails it says why, Chinese first and then English, and exits 1.
    - A live volume macOS will not let the script read ("Operation not permitted") is a permission, not a dead mount: it is
      left alone, with a message.
  - It only ever detaches that one image's whole-disk device: never another image, never "T7 Shield", and it deletes nothing.
  - `tools/mac-close-out.sh` calls it right after the build lock, before the pull; until now it mounted after the pull.
    `tools/testflight-upload.sh` calls it after the lock, before it builds. `tools/widget-sim-check.sh` now takes the lock
    first, then checks the volume, then picks its run folder and DerivedData.
  - When the volume cannot be had and `LONGROAD_DERIVED_DATA`, `LONGROAD_LOG_ROOT` or `LONGROAD_SWIFT_SCRATCH` points into it
    (the widget check: `WIDGET_SIM_OUT` or `LONGROAD_DERIVED_DATA`), the script stops at once and names the variable, before
    it pulls or builds. Otherwise it uses the Mac's own disk, as before. `LONGROAD_BUILD_VOLUME` and `LONGROAD_BUILD_IMAGE`
    override the two paths (for the tests).
- **Linux.**
  - `tools/mac-build-volume/tests`: 20 tests, now part of `tools/linux-check/python-tests.sh`. hdiutil is a stand-in that logs
    its calls and plays `hdiutil info` in Apple's layout (both the padded and the tab-only device lines); a dead mount is a
    volume path that is listed but cannot be read. Covered: healthy (no hdiutil call), the dead attachment (exactly
    `/dev/disk9` detached, then the attach), a detach that needs `-force`, one that fails even forced (no attach), not attached
    (attach), the image missing (exit 1, no call), four other images attached on other devices (never detached, one of them
    at a path that starts with the build image's), an attach that fails, a volume still unreadable after it, the permission
    case, and the real paths' spaces and Chinese characters. Six more run copies of the round and the archive: each stops
    before the pull or the build when a variable points into a volume that cannot be had, repairs a dead mount and goes on,
    and goes on without the volume when no variable needs it.
  - The widget check's script test stands in for the helper, and its environment drops the `LONGROAD_` variables a Mac round
    sets. Three new tests: the volume holds the build cache when it can be had, the home folder when not, and a variable
    pointing into a volume that cannot be had stops the check before anything starts.
  - `bash tools/linux-check/python-tests.sh`: the simulator check 80, the build lock 9, the build volume 20, the bake 67 with
    6 skipped; all passed. shellcheck and `bash -n` are clean on the new and the changed scripts.
- **Owed on the Mac.** The next round runs the scripts under the Mac's bash 3.2 and BSD awk, and these tests too. Only a real
  dead mount can show that `ls` fails on it at once (on 28 November it did, with "Input/output error"), that `hdiutil
  detach` of the dead device returns (or `-force` does), and that the image then mounts again at "Longroad Build" and not at
  "Longroad Build 1".

## The coming months: fundraising, partnerships and what else Roger can do (28 November 2026, about 01:05 to 01:25, Seattle)

A discussion with the outside session, not a plan adopted. Nothing in the code or the release changes with it.

- **Roger asked** when to start fundraising and partnership talks, and what he can do besides software updates, "作为一个
  学生单独开发者"; then: "我跟你谈的是未来几个月的规划，不是说现在立刻马上做的事情。我只是探讨一些可能性和发展的路线。"
- **What he said of his aims:** earning comes first, and a chance to grow large would be welcome ("肯定是以开始赚钱为主，但是
  如果有做大的机会的话，也不失为一种体验"); he graduates in spring 2028 and would work on it full-time only if it earns
  well, otherwise keep it as a long-term part-time project; the running cost he accepts is about $200 to $500 a month
  besides AI subscriptions; the illustrator is a friend helping, and a revenue share later is fine; he sees the project as a
  trial run for a larger venture later. He asked whether it could apply to Y Combinator or other investors or incubators.
- **The outside session's view, given as judgement:** the main line is the indie route (launch, subscriptions); student
  competitions and small student money can run beside it; the venture route is decided by data after launch, with its
  natural decision point in autumn 2027 (a student route into a batch after graduation); money is not his constraint at
  this spend, outside usage evidence and his own time are. The one thing besides software it would choose: telling the
  making of the app in public and keeping a waiting list, because the arithmetic of the category says distribution is the
  hard part.
- **Facts gathered by a research agent** (generic web queries only; it could open Apple's developer site alone, so
  everything else is second-hand and marked so): the page for Roger, in Chinese, with each fact marked "read at the
  source", "second-hand" or "judgement": https://claude.ai/artifact/AV8XhAY5eYH3BycNLH5pAa (private). It holds the dated
  mileposts (two student competitions open to students in Washington, Apple's student challenge in February 2027), the
  category's base rates, what the accelerators ask, precedents and counter-examples, the privacy duties that follow from
  Washington State and from an EU release, and Apple's account and programme rules.
- **Corrected in the same discussion:** the outside session first listed WHOOP's permission and user limit as things to
  check; both were settled in October (the decisions table: B4 on 7 October, B5 on 8 October), and the first public release
  is Apple-Watch-only.
- **Left with Roger, unanswered:** the monthly net income at which he would go full-time; and one premise the outside
  session asked about twice and he did not answer, so nothing here assumes it either way: whether he holds a student visa,
  which would limit running and being paid by his own business and belongs before any plan to charge money (his school's
  international student office is the place to ask).

## Drawn frames: Roger rejects round 8's key; round 9 is stills first (28 November 2026, 00:56, Seattle)

- **Roger, about 00:53, on the three heads of round 8's key:** "抬头走路现在3张也没有1张能用的，因为就是你把那个嘴角的皱纹放大
  一点是一个好的选择，但是现在脖子就是以一种很诡异的拉长的一个角度，根本就完全不自然。然后就你还是得重点改一下，然后包括这个那个
  旧的和新的领子围绕着脖子，下巴在前面的这张图，还是就是下巴和围巾去卡模型了，感觉就是有一种下巴穿模的感觉。"
- **Decided by him:** the cheek stroke stays at her strength (bringing it back "is a good choice"). **Not accepted:** the
  neck of round 8 (long, stretched, at a strange angle), and the chin through the scarf in her head-down drawing, which is
  the head of `old-stand3` and `old-seat3` as well as of the superseded walk.
- **Why round 8 went wrong: the outside session's brief.** It asked for a visible neck and for the skull to sit where
  round 6's sat. Her head is larger and her chin shorter than round 6's invented one, so that left a long gap under the
  jaw, filled with a wedge of neck. The outside session then showed Roger the key as "pick the face" while listing the
  wedge's edges as a detail, and had not judged the neck as a whole.
- **What he has already approved, looked at again at 4x:** `old-walk4-3s` (round 6) from the collar to the shoulders. The
  scarf is a roll round the whole neck and comes forward under the chin; the jaw rests just above its top edge; under the
  jaw there is only a thin shaded strip. Round 7 buried the chin in it; round 8 lifted the head off it. In her head-down
  drawing the collar ends at the cheek and the mouth and chin hang beyond its front edge with nothing under them: that is
  the "下巴穿模".
- **Round 9, sent at 00:56** (the operator's turn was interrupted first so that no clip is bought from the rejected key;
  the ledger still stands at $22.07 in 48 rows as pushed): stills only, nothing bought until the outside session has
  looked. (A) her head unedited, aligned to round 6 by the jaw line, on round 6's roll of scarf with its thin strip of
  neck, in three heights over the scarf, beside round 6's frame; (B) a study for the stand and the seat with the scarf's
  front brought forward under the chin, and whether it can be laid into the existing frames; (C) the whole figure beside
  round 6 and his stand at the page's size. One clip, at most $2.00, only on the outside session's go; at most $24.07
  in all.
- **Roger, about 00:58, on the stand and the seat:** "呃，行吧，现在至少就是坐着新的下巴已经到正确位置了，然后站着头沉的少，
  确实也少一点了。呃，走路的还没看到，但是整体来说有一些进步了。" **`old-seat3` and `old-stand3` are accepted as they
  are** (the seat's chin, the stand's smaller nod). His "chin through the scarf" was about the picture of round 5's
  head-down walk, which the new walk replaces, so part B of round 9 (the stand and seat scarf study) was withdrawn at
  01:01 and neither loop is touched. Whether his stand should also lift its head is no longer an open question.
- The operator's turn had already bought round 8's clip before the interrupt (`acaff017`, "round 8 paused: key, clip and an
  unfinished loop"): `old-walk-v8`, $0.80, at 00:46. **The ledger sums to $22.87 of $40 in 49 rows** (summed at 01:24). The
  notes are to say whether its frames below the scarf can serve round 9, so that a second clip is bought only if it must be.
- **The operator then waited.** After the interrupt its session sat idle asking whether to start round 9, although the
  round's message had been delivered; 25 minutes passed before the outside session looked. A plain "start now" was sent at
  01:26. The pitfall is in `docs/working-with-roger.md`.
- **Roger's page** (version 14, 01:00): round 8's three heads are gone from it; the top says what round 9 changes and that
  the stills come to him only after the outside session's look.

## Drawn frames: Roger rejects round 7's walk; round 8 (28 November 2026, 00:35, Seattle)

- **Roger, about 00:28, on `old-walk5-3s`, which the outside session's review had passed:** "现在又感觉老人改得太年轻了，而且他
  的脖子卡进围巾里面了，非常的不好。然后他走路的时候，在那个文档里还是低头走路，然后坐下来的姿势是可以的，然后新的裤子可以。
  再继续修改".
- **Decided by him:** the older man's seat stays as it is; the new trousers are right. Not accepted: the walk.
- **What was wrong, and why the review missed it:**
  - too young: the cheek stroke of her drawing had been painted out of this loop's head to answer his "过于沧桑", and the
    outside session approved that. Her older man's age is in that stroke, the temple strokes and the stoop; with the head
    level and the stroke gone he reads as a grey-haired boy. Round 6 was too weathered by what the repaint invented; round 7
    went too far the other way;
  - the neck stuck in the scarf: the head was laid on the collar's corner as in her head-down drawing, so the collar's
    edge comes up to just under the mouth and its back point covers the hair. On one ruler (frame 0, from the ground
    point) round 6's hair centre is 44 px ahead of the origin and the face's front at 97; round 7's are 32 and 90 on a body
    6% larger: the head sits further back and lower than in the posture he had approved;
  - "still walks head down": that carriage reads as head down although the head is level, and the page still showed the
    superseded head-down loops beside it.
  The review had measured likeness to her drawing, the head's size, the height and each part, and had not put the loop
  beside the version Roger had approved for the property he approved, nor judged how old he reads at the page's size.
  Both checks are now in `docs/working-with-roger.md`.
- **Round 8, sent at 00:34** (a one-shot scheduled task; up to $2.00, at most $24.07 in all): her head unedited, the
  cheek stroke included, level, placed where round 6's head rode on the shoulders; a visible neck between the jaw and the
  collar; the back of the hair over the collar; a sheet of the head with the stroke as drawn, at half strength and without
  it, for Roger to choose (the head is laid in rigidly after the clip, so the choice costs nothing); loop `old-walk6-3s`
  with three new measures over all 90 frames (the jaw's clearance over the collar, no collar pixel over the hair, the
  head's carriage against `old-walk4-3s`).
- The collar's peg and the specks were cut from `old-walk5-3s` at 00:27 (`058b242a`); that loop is not used.
- **Round 8's key, 00:45** (`c438cb60`, `285cf99c`; nothing bought yet): the head rides forward and up as in round 6, the
  neck shows, the hair lies over the collar; three heads that differ only in the cheek stroke (A as she drew it, B at half
  strength, C none). Shown to Roger at 00:52 (the page's version 12) with the outside session's recommendation, B, which is
  the nearest to his own "嘴角的皱纹稍微减少一点"; the choice is his and can still change after the clip. Sent back at 00:52,
  seen at 4x: the jaw's lower edge is a row of dark dots like stubble; the neck is a flat wedge with ruler-straight sides
  and a smudge under the ear; a pale yellow triangle and the tan peg stick out at the collar's front tip.
- **Roger's page** (version 11, 00:35): the superseded head-down walks are gone from it; round 6 beside round 7 with what
  he said of each, and what round 8 changes.

## Drawn frames: round 7, the older man walks head up with his own face (28 November 2026, 00:25, Seattle)

- **Round 7** (the operator, 23:54 to 00:15; `7652a0fd`, `f3dbc6c9`; $0.89; **$22.07 of $40**, 48 ledger rows): pose A's
  body re-prepared at his own size (it had come out about 6% small in every part), round 5's head turned 36 degrees as one
  rigid piece and laid on it unscaled, the clothes graded to his stand, no repaint kept (one was tried and dropped: it
  redrew the face); the clip `old-walk-v7`; loop `old-walk5-3s`, two cycles in 3 s.
- **Roger's "过于沧桑" answered in the same round** (his words in the entry below): her painting has one tan stroke across
  the cheek under the eye; with the head turned level it slants towards the mouth and reads as a fold, and the video drew
  it in every frame. The operator painted that stroke out of this loop's head from the skin beside it and laid the head
  rigidly into all 90 frames. **This is an edit to the illustrator's drawing, made at Roger's request; his stand and seat
  keep the stroke as she drew it. It joins the coat's vent on the list for her look and consent.**
- **Reviewed at 00:20: passed by the outside session, with one free clean-up; rejected by Roger at 00:28 (the entry
  above).** It is her older man: beside his stand, seat and old walk at one
  pixel scale, the same hair, eye, brow, temple strokes, blush and mouth, and no line beside the mouth in the frames
  enlarged. The hair measures 5,466 to 5,488 px, axes about 111 x 67, against the stand's 5,979 px and 118 x 69: the head
  itself is his own size (the operator's measure of the head alone agrees with round 5's painting), and the rest is the
  collar over the back of the turned head, so the 3% set for round 7 is met in substance and not in the number. The top of
  his head stands about 580 px over the ground line against 575 standing. The placed head moves smoothly (largest step
  1.8 px, seam 1.2 px). The back hand: 3.5 px in x and 4.9 px in y on the canvas over the 90 frames, area 344 to 399 px.
  Legs, hem, boots, stick and seam pass on both grounds.
- **The clean-up, sent at 00:24:** a tan peg of about 8 x 3 px at the collar's front lower corner in every frame, and a
  1 or 2 px detached speck in six frames; cut from the matte, nothing painted in. The loop is named to the hand-over's
  bake lane when that has landed and been checked.
- **Roger's page** (version 10, 00:25): the head-down walk beside this one, the three heads at one scale (his stand, round
  6's rejected face, this one), and one question: whether this face and expression will do.

## The drawn widgets move within a second, with no visible switch, and a stopwatch on the phone (27 November 2026, evening, Seattle)

Roger, on TestFlight 2171.2 on his iPhone 17 Pro, after adding both drawn widgets: the picture came at once (the 26 November
fix), but both stood still for a long, unpredictable time before they moved; the motion test after a while, the prototype only
later. "主要是想要杜绝，就是用户刚一打开小组件的时候，这种就是要等半天的这种落差感……要保证这个打开的体验要丝滑". Branch
`claude/widget-smooth-start` (from the work branch at `17a546eb`); not merged. The handoff's new pitfall,
[a warm-up must look like the first frame](handoffs/widget-animation.md#pitfall-a-warm-up-must-look-like-the-first-frame-27-november-2026),
has the reasoning.

- **No idle wait.** A cold timeline's still lasts 1 s, not 8 (`DrawnFigureTimeline.warmUp`). The 8 s of 23 November covered a
  black start; since the placeholder became the finished picture on 26 November they were only waiting. The still-first entry
  stays: it gives the system one cheap picture while it renders the heavy moving entry.
- **The still is the clip's own first frame.** Until now it was another drawing (the prototype's painted still, the motion
  test's walking still), so the figure jumped in pose and place when the clip began. Now it is the frame due at the moving
  entry's date, drawn as one glyph of one font, at the clip's place, size and scale (WidgetCore's `DrawnFigureStartFrame`):
  - The frame due at the moving entry's date d is k. The lanes open at d are k (its timer shows a seconds value 0 mod L:
    frame k, its own) and k + 1 (L − 1 mod L: frame k, the one before its own). The still is the plain text "0:00" in lane
    k's font, whose "00" ligature is frame k, laid twice as the two lanes lay it.
  - Both lanes hold the same PNG, its alpha binary, so the still and the moving entry's first frame are the same pixels.
    Checked on every baked clip and frame (the bake's `InstalledFirstFrames`).
  - Where the table entry or that one font is missing, today's stills; the kill switch, Reduce Motion and Always-On as before.
    The line says `■ first frame: moves in a moment`.
- **A stopwatch Roger can read without a cable.** The Internal and Beta widget extension writes a small JSON file (the latest
  60 events) in the App Group container: its launch, each placeholder, snapshot and timeline request with how long it took,
  and each entry drawn, its first frame, a still or moving, and how late against its date. Settings, "Scene & focus",
  **Widget start times (beta)** shows each drawn widget's latest start in milliseconds from its first step, with the build.
  Only event kinds, widget kinds and sizes, the build and times; no required-reason API (the privacy manifests are unchanged).
  Delete All Data removes the file. Release carries none of it (three new Release-only needles). It cannot see when the Home
  Screen shows an entry, only when the extension made it.
- **Linux.** WidgetCore's drawn-figure files now build on Linux (`pureWidgetCore` in `tools/linux-check/Package.swift.linux`;
  the two functions that read a scene moved to `DrawnFigurePrototype+Scene.swift`), so `DrawnFigureLoopsTests` (13 tests)
  runs there too. New: `DrawnFigureStartFrameTests` (6), `DrawnFigureStopwatchTests` (8), the bake's `InstalledFirstFrames`
  (2: every baked clip and every frame). Results:
  - `tools/linux-check/run.sh`, everything: 3,320 tests in 482 suites passed; the slow type-check guard clean (40 modules);
    the Python tools' tests passed (the simulator check 77, the build lock 9, the bake 67 with 6 skipped).
  - `tools/linux-check/app-typecheck/run-all.sh`: the App and the widget in all four configurations with 0 errors and 0
    warnings, SIL clean, the Mac-only test targets clean, only the six known Linux-only UI-test errors. It caught one real
    error, a missing `import SceneRendering` in `MotionTestWidget.swift`, fixed and checked again.
  - `python3 -I tools/strings.py check`: clean.
- **Owed.** A Mac round (the widget and app builds with 0 warnings, the release harness, `tools/widget-sim-check.sh`: the first
  frames clean and both widgets moving), then a Beta. On the phone: add each drawn widget, after a restart and after the update,
  and watch that the figure moves within about a second with no jump; then read the stopwatch's page and send a screenshot.
  The page's numbers say where the long wait came from (the extension's start, the timeline, or the moving entry made late).

## Drawn frames: round 6 reviewed, the older man's head sent back (27 November 2026, 23:55, Seattle)

- **Round 6** (the operator, 23:18 to 23:41; `156c63e5`; $1.07; **$21.18 of $40**, 46 ledger rows): three key paintings of
  his walk with the head lifted (A: the stoop kept; B; C: nearly upright), made by bending round 5's painting
  (`ages/tools/headup_warp.py`) and repainting it; the clip from A, the operator's choice against the brief's B because B
  came out the most rounded (accepted); loop `old-walk4-3s`, two cycles in 3 s.
- **Reviewed at 23:50. Passes:** the pose (A reads as "a normal walk, only a little laboured"), the legs and the hem on
  both grounds, the stick, the head level through the loop (the operator's track: -1.0 to +2.0 degrees against frame 0),
  and the hand on the small of his back, measured: over the 90 frames it moves 2.6 px in x and 6.5 px in y on the canvas
  and its area stays 332 to 373 px.
- **Rejected for likeness: the head is not her older man.** The repaint was shown no face it had to keep and drew
  another: a realistic profile (a pointed nose with a nostril, a lidded small eye, folds from the nose to the mouth, a jowl)
  where hers is a soft round face (one round dark eye, a short brow, three strokes at the temple, a small open mouth, a
  round blush). And the head is smaller: the grey hair measures 4,433 to 4,531 px with equivalent-ellipse axes of about
  101 x 61, against 5,888 to 5,979 px and 118 x 69 in his old walk, his stand and his seat, about 13% in length; the top
  of his head stands 541 to 548 px over the ground line against 572 to 575 standing. The widget changes from his stand to
  his walk, so the same man has to be in both. This is the failure of the child's first textured run again, found by the
  check written down after it (heads at one scale beside the original, then a measure).
- **Round 7, sent at 23:54** (a one-shot scheduled task bound to the operator's session; up to $2.00, at most $23.18 in
  all): his own head from round 5's painting, turned level as one rigid piece and composed on pose A's body at his own size,
  no repaint over the face; hair area and axes within 3% of his stand's before any clip and within 5% on every frame after
  it; the hues of collar, shirt, waistcoat and trousers held to his stand's; loop `old-walk5-3s`.
- **Roger's page** (version 8, 23:55): the head-down and the head-up walk side by side, the three heads at one scale, and
  one question put to him: whether this posture is the walk he meant. It also carries the correction about the widget's
  bytes (the entry below).
- **Roger, 28 November, about 00:05, on that page:** "抬头动作是对的，但是感觉表情有点过于沧桑了，可能嘴角的皱纹稍微减少
  一点，不要让用户看得难受". **The posture is decided** (pose A's head-up walk). The face must not look weathered or pained:
  the folds at the mouth are round 6's repaint, and his own head, which round 7 puts back, has none. Sent to the operator
  at 00:10 as a check of its own: no fold or jowl line round the mouth in the key or in any frame, a mild expression, and
  only her own drawing chosen and placed, nothing repainted. The preference is in `docs/working-with-roger.md`.
- **The hand-over started at 23:47** on two lanes cut from `claude/drawn-frames-handover` (`fb61a942`):
  `claude/drawn-frames-handover-bake` (the frames, the bake, the table, the plists, the Python tests and font guards) and
  `claude/drawn-frames-handover-swift` (the model, the widget and app wiring, the preview row, the tests, the hand-over
  note). Their contract is the table's optional `ages` key. The older man's walk is left out until one passes review:
  seven clips are baked, the 3 s path is tested without committed frames, and adding the walk is one entry and a bake.
- **Roger, 28 November, about 00:12: the clips are packs to be combined.** "然后记得把动画和动作就是能分成一种组件技能包，因为
  之后根据不同的运动状态，可能就是需要把动作和这种年龄按小组件一样打出不同的组合，就是确保能灵活调用，然后就是不要说做了一套动作就
  定型了，以后都是要灵活穿插的". Sent to both lanes at 00:15 as changes to the hand-over: the action part of a clip's key
  is an open name (the bake validates its form only; the model keeps unknown names), which pack a state plays is one typed
  table of ordered fallbacks (so a pack drawn later, such as an age's tell of the action-packs matrix, section 8, plays
  without other changes), a play is a list of steps so that packs can be mixed, the preview row lists whatever packs the
  table has, and both notes carry the recipe for adding a pack. Whether several packs can already be played in a row in
  the widget's timeline is for lane B to establish and report, not to assume.


## Drawn frames: the whole set goes to the main line (27 November 2026, 23:45, Seattle)

Roger, about 23:30: "我主要是想把整一套动画都推到主线上，然后合一下看看效果怎么样". The delivery branch is
`claude/drawn-frames-handover`, cut at this branch's head `17a546eb` and merged with `claude/drawn-frames-next`; the outside
session builds on it and pushes neither this branch nor `main`. Nothing below is built yet: this entry is the plan and its
numbers, from a read-only planning pass over this branch at `17a546eb`.

- **What the widget does today:** the drawn-figure widgets (Internal and Beta only) never read the day's age, so on a
  grown-up's or an older man's day they play the child. `SceneParameters.figureAge` reaches the snapshot; only
  `WidgetStoreAccess.figureBody` reads it, for the Hillside Walker.
- **What is delivered:** the eight final loops (grown-up: walk, stand, seat, run; older man: walk, stand, seat; child: run)
  baked as the widget's fonts; the table gains `ages` (age, then role, then a clip of the present shape); the drawn-figure
  widget asks for the age's clip first and falls back to today's behaviour when one is missing; a Beta-only row in the app
  that previews each clip. The child's other loops stay the November set.
- **Bytes** (estimated from lane counts and the frames' measured sizes at 3x, within about 3%): today's 313 fonts are
  14.45 MB. All eight clips bring the total to about 24.3 MB in 484 fonts (grown-up: walk 1.30, stand 1.15, seat 1.19, run
  1.46; older man: stand 1.05, seat 1.05, walk 1.65; child's run 1.01). Without the three runs about 21.8 MB; the
  grown-up's three postures alone 18.1 MB; the grown-up's walk alone 15.75 MB, the only step that stays under the bake's
  16 MB guard (`TOTAL_FONT_BYTES_CAP`; the outside review's B-16: "raise it on purpose, never quietly"). A 2x bake of
  everything is about 19.2 MB and blurry (Roger, 18 November).
- **Chosen for the test build:** all eight at 3x, the guard raised on purpose to 25,000,000 with the measured total and
  Roger's request written beside it. The guard is about the bundle's size, not memory. Internal and Beta carry each font
  twice (the widget and the app), so a Beta build holds about 48 MB of these fonts. **Fallback if the phone objects:** the
  grown-up's walk alone, one line in `tools/widget-bake/drawn-ages/ages.json` and a new bake.
- **Only the phone can tell:** the widget extension's start with about 484 fonts registered, its memory, and the first
  3-second pulse (the older man's walk) on a device.
- **U-3 competes for the same bytes.** The larger figure of U-3 (0.40 to 0.50 of the widget's height) is 21.47 MB for
  today's clips alone; with the eight age clips at that size the total would be roughly 35 MB (scaled by the same ratio,
  not measured). To be put to Roger after he has seen the ages on the phone.
- **Still owed before any release:** the illustrator's written consent for the generated frames, the coat's vent included
  (owner to-do 3). Roger's request covers test builds.

## Drawn frames: Roger's second look, and round 6 (27 November 2026, about 23:15, Seattle)

- **Roger, after looking at the whole batch:** "我看了一下，做的都挺好的" and "更新的整体挺好，但是就是老人走路的时候，我不想让他头
  看地面，就是呈现一个正常走路，只是略显吃力的一个状态". The older man walks looking ahead, an ordinary walk that is only a
  little laboured; everything else of round 5 stays.
- **Round 6, sent to the operator at 23:18** (up to $2.50; $20.11 of the $40 cap spent before it): three key paintings of his
  walk that differ in the head and the back (her stoop with the head lifted; the head level and the stoop about halved;
  nearly upright), a clip from the middle one, the loop `old-walk4-3s` with the back hand pinned from the start, and the
  face's tilt measured through the loop so that the head does not sink back in mid-stride. His stand and seat stay (he
  rests with his head low) until Roger says otherwise.
- **Decided by Roger at about 23:30:**
  - **the child's other loops are not repainted now:** "小孩儿就先不用加笔触了吧，现在就挺好". The child keeps the November
    set; only his run is the new painting. (His earlier "以后都做有笔触的" stands for new work; this batch is not widened.)
  - **the whole set goes to this branch's session to be merged and looked at:** "我主要是想把整一套动画都推到主线上，然后合一下
    看看效果怎么样，然后把这波跟完之后，把所有的进度都推到 GitHub 上吧". After round 6 the outside session delivers the
    final loops and what the widget needs to play them on `claude/drawn-frames-handover` (cut from this branch at
    `17a546eb`), for this branch's session to merge and run on the Mac. The outside session pushes neither this branch nor
    `main`.
- **Unanswered, so unchanged:** the coat's cut; whether the older man's stand and seat also get the head lifted.

## Drawn frames: Roger's look at the first batch, and round 5 (27 November 2026, afternoon, Seattle)

Roger looked at the eight loops and their variants (the page of the entry below) and answered in the outside session.
Still nothing in the widget or the app.

- **Decided by Roger:**
  - the grown-up is done as drawn: walk, stand, seat, and the fast run (three cycles in 2 s; "姿势挺好的"). He likes the
    coat's front vent ("我喜欢这个设计"); the illustrator's yes for it is still owed;
  - the older man walks slowly (two cycles in 3 s), nods little while standing, and the hand behind his back does not
    move;
  - the child runs like the grown-up, arms bent, the fast run;
  - **every frame is painted with the brush texture from now on**, the child's set included ("以后都做有笔触的").
- **Rejected by Roger: the older man's walk as drawn**, which the outside session's review had passed: his head slides
  through the collar, the back hem passes through the thigh, the thigh's joint lines show (the rig parts' edges, carried
  into the repaint), the back hand swings, and he has too little texture ("现在主要是老人最不精致，而且没有笔触，这个是要重点
  改的"). The child's run is rejected for its arms. What the review now checks is in `docs/working-with-roger.md`
  (27 November 2026).
- **Round 5, sent to the operator at 15:35** (up to $9 more; $14.23 of the $40 cap spent before it): the older man from a
  new key painting (the grown-up's texture, trousers as one garment, the collar and the jaw layered one way, the hem clear
  of the thigh, the far hand resting on the small of his back), then his slow walk, his stand and his seat from that one
  look, with the back hand's travel measured; the child's run from a new key painting in the grown-up's pose with the
  texture; the proposed boots grade on the grown-up's run. Close-up strips of the trouble spots in every frame come with
  each loop.
- **Round 5, the older man** (27 November, 15:36 to 16:35; `claude/drawn-frames-gen` at `91b62f85`; $18.06 of $40 by the
  ledger; the operator's State said $19.86 at the time, an error it corrected): five candidate key paintings from a reference with the rig's joint lines painted out first
  (`ages/tools/clean_pose.py`), two walk clips, then his stand and his seat from the chosen painting; loops
  `old-walk3-3s`, `old-stand3`, `old-seat3`, each with close-up strips of the head and collar, the hips and legs and the
  back hand in every frame. **Reviewed by the outside session at 16:45: it passes on Roger's five points** (trousers one
  garment in every frame checked; one layering of head and collar all through; no hem through the thigh; texture on the
  vest and trousers as on the grown-up's coat, a little less on the shirt; the back hand rests on his back, its x on the
  canvas within 3.2 px over the loop). Three small free fixes sent: the back hand's fingers show in two thirds of the
  frames and hide in the rest, to be made constant; three frames where the far boot blurs; a white dot by the ear to check
  against her painting. The grown-up's run has its boots graded. The child's run is being made.
- **Round 5, the follow-up and the child's run** (27 November, to 17:02; `954647b1`; **$19.13 of $40**, 39 ledger rows):
  - the older man's three fixes, free: the back hand pinned (one hand, cut by geometry, laid behind the waistcoat's edge in
    every frame and following the collar; the same four fingers in every frame the outside session looked at), the far
    boot in frames 19 to 21 rebuilt from the second cycle, a hole in the matte at the ear filled. **The older man is done:
    walk, stand and seat pass** (reviewed 19:45);
  - the child's run from a new painting (`child-run3-2s`): the pose is right (upright, elbows bent, fists) and so is the
    texture, but **the outside session rejected it for likeness**: the head is smaller, and the face, the hair and the
    colours are the grown-up's, so he reads as a small grown-up and not as her child. Sent back at 19:46: only the paint
    changes; his head, proportions and hues stay, measured against the November child before any clip.
- **Round 5, the child again** (27 November, 19:46 to 20:04; `7d685f25`; **$20.11 of $40**, 42 ledger rows): the pose
  of the rejected try with her child's own head put back at his head-to-figure ratio, his hues, and the grown-up's run cut
  below the scarf as the brush reference, so no other face is in it (`ages/tools/child_compose.py`,
  `child_measure.py`); two candidates, the second graded to his yellow and red; one clip; loop `child-run4-2s` (three
  cycles in 2 s). **Reviewed at 22:45: it is her child again** (head width and height within 2% and 5% of the November
  child's, the same eye, blush and hair, elbows bent, fists, washes on the jumper). One free fix sent: the trousers' shins
  turn olive-gold for five frames of every step and back, which would flicker; the hue is to be held and the brushwork kept
  as light and dark.
- **The trousers' fix** (27 November, 23:00; `33711174`; free, still $20.11): the hue held, the brushwork kept as light and
  dark, the scarf's tail brought to his red; reviewed on frames 10 to 18 on both grounds, passes.
- **Roger, 27 November, about 23:05, after looking at the page:** "我看了一下，做的都挺好的". He asks what is his to decide.
- **Where the batch stands (27 November, 23:15):** the grown-up final; the older man's walk, stand and seat and the child's
  run passed by the outside session and seen by Roger. Put to Roger: whether the child's other six loops and two
  sequences are repainted with the texture now (the outside session's estimate: $12 to $18 at this batch's prices, inside
  the cap). For this branch's session: at the present figure size the three ages would need roughly 24 MB of widget fonts
  against the 16 MB cap (an estimate from lane counts: about 170 lanes more than today's 313 fonts in 14.45 MB).
  **Corrected on 27 November, 23:45:** this entry first ended "the figure at one half would fit", which is wrong and was
  also said to Roger. U-3 makes the widget's figure larger, not smaller (about 0.40 of the widget's height today, 0.50
  in the plan: 14.87 MB to 21.47 MB, `docs/plans/2026-11-21-ui-plan.md`, section 3), so it competes for the same bytes.
  The only smaller bake is 2x, which Roger called blurry on 18 November. The real choices are in the entry "Drawn
  frames: the whole set goes to the main line" above.
- **Not answered, so unchanged:** the coat's cut (a straight column standing, a wide A-line walking).

## Drawn frames: the first batch and the outside session's reviews (26 November 2026, evening, to 27 November, 07:50, Seattle)

Not in the widget, not in the app, not baked: everything below sits on `claude/drawn-frames-gen` until Roger has chosen.

- **Roger's go, given in the operator session itself** (26 November, evening): "我现在账户里还有40多块钱，你可以花", quality
  first, a $40 cap. After batch 1 he wrote: "中年走路的围巾有点卡顿，老人走路手可以一只一直放在背面不动，衣服有点穿模。大人坐的
  姿势很喜欢衣服和腰带围巾很有质感我希望跑步时也有这些细节，去打磨".
- **Who generates:** a child session of the outside session, "Replicate 生成操作员（人物逐帧）", on that account's "Longroad"
  cloud environment, with its own Replicate key entered by Roger in the secure form. It read the terms of Replicate, Google
  and BytePlus and recorded them (`Widget/DrawnFigure/PROVENANCE.md` on its branch; a record, not legal advice).
- **What exists after round 2** (`claude/drawn-frames-gen`, `3dc93f71`; lane `tools/widget-bake/generation/ages/`, its
  `NOTES.md` and `out/ledger.md`): 14 Veo 3.1 clips and 5 Seedream stills, $11.65 of $40. Loops of 30 frames: the
  grown-up's walk, run, stand and seat; the older man's walk and stand, and a still of his seat; the child's run.
- **The outside session's review** (every frame of the walks and runs on contact sheets, the stands and seats, the key frames
  beside her parts), sent to the operator on 27 November at 02:00:
  - passes: the grown-up's seat (the one Roger likes). The run is upright with a flight phase and bent arms, which the rig
    never gave; the repaint stays close to her parts; the older man's back hand stays behind him;
  - to mend, free: the scarf's seam in the grown-up's walk (the warp's ghosting in frames 20 to 29, a crisp frame 00, so it
    still catches the eye once a second); pale matte fringes on the run's scarf; three blurred frames of the child's run;
    the older man's walk is played 1.42 times too fast (a natural-speed variant, two cycles in 3 s, beside it); a faster
    run (three cycles in 2 s) beside the one-second jog; checks at the widget's 10 fps as well as Home's 30;
  - to redo, paid (approved up to $5 more in all): both stands, which are round 1's flat washes beside the textured walk,
    run and seat, so the coat's paint and colour would change when the figure starts to walk; the older man's stand barely
    moves (0.3% of his pixels) and his seat is a still.
- **Round 3, the operator's answer to that review** (27 November, 02:00 to 02:40; `297fe26c`; $2.58 more, **$14.23 of
  $40**; 17 clips and 7 stills in all): both stands repainted from each body's walk and animated again; the scarf's seam
  spread over both ends of the loop; the run's grey fringe removed; the older man's stand given a breath and his seat made
  a loop; variants beside the one-second loops (the older man's walk, two cycles in 3 s; the grown-up's and the child's
  run, three cycles in 2 s); a contact sheet for every loop and seam checks at 30 and 10 fps
  (`ages/out/review/`). Not mended: the child's run, whose passing leg is blurred in the clip itself.
- **The outside session's second review** (the operator's sheets, and at full size on a paper and a sky ground: the walk's
  scarf, the run's scarf tip, every head, the older man's back hand, each body's postures on one ground line), 27 November,
  04:50:
  - passes: the grown-up's walk (the seam is gone, every frame crisp), stand and seat; the older man's seat and both of
    his walks; one paint across each body's postures;
  - small and free, sent as round 4: a softer variant of the older man's stand (his head travels about 17 px and 29% of
    his pixels change every 2 s, which may read as nodding); the child's one-second run rebuilt from the clip's cleanest
    cycle; detached hair-thin streaks at the run's scarf tip; numbers for the hair's, the boots' and the trousers' colour
    across loops (the run's hair looks lighter), no regrade without a before and after.
- **Round 4** (27 November, 04:50 to 05:00; `8477a490`; free, still $14.23): `old-stand2-soft`, where the older man's head
  moves 4 px against the first stand's 12; the child's one-second run from the clip's sharpest cycle (the passing-leg blur is
  less, not gone: the video model draws it at every step); the strays round the run's scarf removed; frame 64 of the slow
  walk remade, 65 kept; the colour numbers, with two small grades proposed and not applied (the run's boots less olive, the
  older man's standing trousers less grey). **Reviewed by the outside session at 07:45: all of it passes.** The two grades
  are approved for the operator's next pass, together with whatever Roger chooses. Nothing is running; the eight loops and
  their variants wait for Roger's eye.
- **Roger's to choose by eye** (the page below plays the variants side by side):
  - the speeds: the older man's walk at 1 s or two cycles in 3 s (the outside session would take the slow one), the run at
    1 s or three cycles in 2 s (it would take the fast one). In the widget a 3 s clip costs about three times, a 2 s clip
    twice, a one-second loop's font bytes;
  - how far the older man's head sinks while he stands (both variants exist; the outside session would take the soft one,
    because the loop repeats for as long as he stands);
  - the coat: standing it is a straight column and walking it flares into a wide A-line even with the legs together; and
    the front vent with an orange lining, which the video model added and her painting does not have (the illustrator's
    yes is needed);
  - whether the child's November set is repainted with the same texture (the three ages never share a picture, one age a
    day, but the style would change from day to day). The blur left in the child's run would take a new clip ($0.80), with
    no promise that it comes out sharper.

  Still owed: his word that the key pasted into chat is revoked; the illustrator's written consent (owner to-do 3) before
  anything ships.
- **For this branch's session, when Roger has chosen:** take only the chosen loops; nothing of `out/clips` or of a rejected
  loop comes to the work branch. Home's drawn walk still needs the app lane from `claude/v3-figure-frames-app`.
- **A pitfall met on the way:** messages between the two cloud sessions were lost for a night
  (`docs/working-with-roger.md`, "Messages between cloud sessions").
- **The page shown to Roger** (Chinese, private): https://claude.ai/artifact/Lx7WbWECyx7tAnwVqyVCFo. The operator's own
  comparison page: https://claude.ai/artifact/67S2A1DHCDPBaSJVDgqFpp.

## The round on `8c6baa02`: green, and the evidence the rounds had deleted, back (26 November 2026, night, Seattle)

- **The round** (results `9f9ade8c`, 21:41 to 23:32, re-run after the restart; `--skip-replay --ui-tests --slow`):
  - `swift test`, the full suite: 5,453 tests in 834 suites passed (2 known issues);
  - the Python tools' tests passed (76);
  - Debug, Release, Internal and Beta built with 0 warnings, and the release harness is clean on all three shipped builds;
  - UI tests: 117 ran, 0 failures. 20 were skipped, 18 of them the full-check audits. 230 screenshots came back.
  - The 2153.2 fixes (the widget's first frame, the Notebook pull and the notes clear of the figure, the grown-up's coat)
    therefore pass on the Mac. The phone checks are still Roger's (below, when the Beta is archived).
- **One line in that summary is not this round's.** "App compile errors: … build.db … database is locked" was written by
  the other round that ran at the same time (`bf8b8e0e`, see the entry below). Both used one log folder, so both wrote the
  same `build.log`. This round's own Debug build succeeded, and its summary says so.
- **The rounds had been deleting committed evidence.** Before it brings its screenshots back, the round ran
  `rm -rf docs/ui-screenshots`. That also removed the folders committed by hand beside the shots, and every full round
  since 20 November had deleted some: `9f9ade8c` took `figure-walk-middle/` (the coat fix's before and after) and
  `round-9b78f651/review-checks.md`. Before it, `796430f3` took `round-63921028/`, `cd2e457f` took `review-checks-ff36aab3/`
  and `widget-sim-63f4ba13/`, and `89973be8` took `failures-477ff45c/` and five `widget-sim-*` folders. The docs cite seven
  of them, so those links were broken.
  - All are restored from the commit before each deletion (91 files; their bytes were already in the history).
  - The script is fixed (`5f574058`, merged here with the build lock): the round now replaces only the files directly in
    `docs/ui-screenshots/`, and its counts count only those.
- **The widget simulator check** (23:32 to 23:41, on `9f9ade8c`; evidence in `docs/ui-screenshots/widget-sim-8c6baa02/`,
  `c6f4f34d`): **CHECK PASSED**.
  - Both drawn widgets move: 39 and 43 different pictures in the film. Each changed its action 3 times, and the figure was
    in every screenshot.
  - Memory: the widget extension's peak was 54.0 MB and its steady footprint 45.0 MB, under the 58 MB budget.
  - **FIRST FRAMES CLEAN**, the 2153.2 box problem: the picture came 0.09 s (motion test) and 0.33 s (prototype) after Add
    Widget and stayed. Before it the prototype showed the gallery's own preview once, without the figure. There was no
    grey box.
- **Beta archived for Roger:** Longroad Beta 1.0.0 (**2171.2**) from `c6f4f34d` (the validated `8c6baa02` plus docs
  commits only). It is open in the Organizer on the Mac, not uploaded, and the release harness is clean on the archived app.
  Its row goes into `docs/release/builds.md` once the build shows in App Store Connect. The Mac has 28 GB free.
## Two Mac rounds at once: one Longroad build at a time (26 November 2026, night, Seattle)

- **What happened.**
  - The round on `8c6baa02` started at 17:19 on 26 November. Swift tests passed (5,453), and so did the Release, Internal
    and Beta builds and the release harness.
  - The round stopped during the UI tests, and no result was pushed. The terminal running `claude remote-control` had
    closed, and the Mac had restarted by 20:51.
  - At 21:41, after Roger restarted it, the old Mac session resumed by itself, although `get_session` still called it
    "disconnected". A new session the coordinating session had started for the same round began too. Each started a full
    round within one second of the other, with the same DerivedData folder and log names.
  - One round stopped on "build.db … database is locked" and pushed "Stopped after the compile step" (`bf8b8e0e`). The
    other ran on. The old session was told to start nothing more.
- **The fix at the root.** `tools/mac-build-lock.sh` is new.
  - `tools/mac-close-out.sh` takes it before it pulls. `tools/widget-sim-check.sh` and `tools/testflight-upload.sh` take it
    before they build. A second one stops at once and names the first: what it is, since when, its PID, and how to stop it.
  - The lock is a folder in `/tmp`. It counts as held only while the PID in it is alive and still runs one of those
    scripts. So a killed round or a restart leaves nothing to clean up, and a PID reused by another program does not count.
  - A round that runs the branch's copy of itself after a pull (`exec`, the same PID) keeps its lock.
  - Linux: `tools/mac-build-lock/tests` has 9 tests, now part of `tools/linux-check/python-tests.sh`, which the round runs
    too. They cover two builds started together, on a free lock and on a stale one, and the folder made but its PID not yet
    written. The widget check's script test stands in for the helper and checks that a held lock stops the check before
    the simulator or a build. shellcheck is clean. The Mac's own bash 3.2 runs it at the next round.
- **Handoff.** `docs/working-with-roger.md`, under "The Mac rounds": keep that terminal open, and never start a second
  session for the same round.

## Drawn frames for the two older bodies and the run: Roger's direction (26 November 2026, afternoon, Seattle)

Roger, to the outside session: "现在就小孩儿的动画能看，老人和中年人的动画都十分的僵硬、木偶、卡顿" and "跑步的姿势十分不自然，
也是个大问题". He means to go on generating the figure's animation ("我要开始继续生成动画了") and asked who had connected the
Replicate API.

- **Who connected Replicate:** this branch's coordinating session, on 17 to 19 November 2026 (every commit that brought the
  generated frames and the generation scripts carries its session). The token is not in the repository
  (`tools/widget-bake/generation/README.md`: `REPLICATE_API_TOKEN`). The outside session's account has no Replicate secret
  in either of its cloud environments, and its network does not allow `api.replicate.com`.
- **Decided by Roger the same afternoon** (two questions with their options; these are his picks):
  - **Where the generated frames go: "两处都用，分两步".** Both the widget and Home's figure, in two steps. The frames are
    generated once, at a resolution Home can use, and the sources are kept. Step one puts them in the widget, in the order
    of the action packs' section 8. Step two draws them on Home, first only the grown-up's walk, for him to judge on his
    phone before anything else follows. As the outside session reads it, this replaces the premise of the action-packs
    decision that Home's figure stays on the rig (`plans/2026-11-24-action-packs-matrix.md`, row 10 and section 11): that
    matrix has to shrink to what drawn frames can carry when Home's figure moves over.
  - **When: "先不生成".** Nothing is generated yet; he says when. No key was asked for, nothing was paid, no code changed.
- **Not decided:**
  - who generates. The outside session recommended itself, with the key given through the secure credential form, because
    the frames have to be judged one by one and the coordinating session is on the four fixes. Roger left it open;
  - the run's place in the order. The outside session proposed it after the older man's three loops. The run was parked on
    18 November 2026 after three rig candidates ("姿势还是太猥琐了，先放到一边").
- **The first batch when he says go** (section 8's order): the grown-up's walk, stand and seat; then the older man's walk
  with the cane, his stand on the cane and his seat. The outside session's estimate from the child's ledger
  (`tools/widget-bake/generation/ledger.md`: 36 generations, about $23.33, itself an estimate): about $15 to $40 for those
  six loops, $10 to $30 for the five that follow, $5 to $20 for a run on each body. Section 8 says $90 to $150 for the six,
  counting $15 to $25 a loop. Each run is still started with Roger's go at that time.
- **Open before a paid run:**
  - the illustrator's written consent (owner to-do 3): these frames would be made from her grown-up and her older man;
  - the terms of Replicate, Google and BytePlus, recorded as not checked (`Widget/DrawnFigure/PROVENANCE.md`, "Rights");
  - the widget's room: 14.45 MB of a 16 MB cap, so each age gets four loops first;
  - what Home needs before it can draw a walk from frames: the unmerged prototype on `claude/v3-figure-frames-app` draws
    one seated action of the child from eight key drawings, and never the walk or the run.
- **The page shown to Roger** (Chinese, private): https://claude.ai/artifact/ApGPHV1XL71FPBkNQz36YT.

## Roger's look at 2153.2: four problems and a rule for the UI's words (25 November 2026, night, Seattle)

Roger reported on the evening of 25 November 2026, after using the Beta:
1. **The widget's first seconds.** Right after an install, the drawn widget shows black, then a box, and only after a few
   seconds the picture.
2. **The middle-aged man's walk jitters and stutters in the app.** He saw it on 24 November. On 25 November the daily age
   made him old, and the old man walks smoothly.
3. **The handle at the foot of the scene Home cannot be dragged.** Only a tap opens the Notebook.
4. **The four notes cover the figure.** These are Energy ("Clear until …"), You/today, Recovery and Day so far.

He also set rules:
- the UI's words: no secondary text the layout already says (D-UI-22);
- complex answers as an HTML page;
- bugs fixed at the root;
- pitfalls written into the handoffs (`docs/working-with-roger.md`).

Four lanes, one per problem, each fixing the root cause on its own branch. All three fixes are merged into the work branch
(`223667e4`, `73ec2643`, `39bb3a59`):

1. **The widget's box** (`claude/fix-widget-first-frame`, `53460b75`).
   - Before a widget's first timeline, WidgetKit draws `placeholder(in:)` under `.redacted(reason: .placeholder)`. That masks
     every image and text into grey blocks, so the drawn still became a box and the diagnostic line a bar.
   - The 23 November warm-up only changed the first timeline entry, which comes after that.
   - The fix: the placeholder and the gallery snapshot are the gallery's sample (`SceneEntry.isSample`, no one's data), drawn
     `.unredacted()`. Real entries keep the redaction.
   - Guarded by `WidgetPlaceholderGuardTests`.
   - The simulator check now films the first 10 s after each Add Widget (`first_frames.py`).
   - Each drawn widget logs its requests' timings (`DrawnFigureRequestLog`), to measure whatever black remains. The suspects are
     the cold start with 313 registered fonts, or the night sky itself.
2. **The grown-up's walk** (`claude/fix-middle-walk`, `a1041f0e`, SceneRendering 3.28.0).
   - His long coat traded thighs within one 240 Hz step as the knees passed (`FigureSkin.skirtCross` 0.08 lab units). Each edge
     of the coat reversed in a frame, twice a stride: the back hem corner moved +101 then −32 PSD px.
   - It now trades over 0.8 of the thigh's length. The coat's kink measure fell from 31–73 to 7–8; the legs' own is 8–14.
   - A full stride opens the coat as before. Standing, it hangs a little nearer the drawing (up to about 6 pt).
   - `BodyMotionTests` holds every body's parts to their legs' smoothness.
   - The bug was in every build since 11 November. Before and after: `docs/ui-screenshots/figure-walk-middle/`.
   - A phone frame-time reading is still owed: he draws about 2.7 times the child's strips.
3. **The handle** (`claude/fix-scene-home-handle-notes`).
   - With the notes as a list, the page's swipe was switched off (`including: .subviews`), and the handle was a plain button.
     On the picture, the swipe opened only on release past 70 pt, and nothing moved under the finger.
   - Now a drag up from the handle, the picture, its words or the strip pulls the Notebook's paper up 1:1. It opens past 96 pt
     or on a throw (`NotebookMotion.Pull`, `NotebookPull`). The list keeps its own scrolling.
4. **The notes over the figure** (same branch).
   - The list ran down to the strip, over the figure. On the picture, the notes kept off only a small box, and "You, today" was
     exempt; the arms, hands and cane reach much further.
   - Now every note keeps 8 pt off the figure's measured reach (`FigureReach`, held by the app probe's `check-reach`), and the
     list ends above the figure. About 1.4% of states show the list instead, mostly at 375 x 667.
   - D-UI-20's "every state has a clear place for every note" no longer strictly holds; its rewording is Roger's call.
5. **The UI text audit** is `docs/reviews/2026-11-25-ui-text-audit.md`: 300 rows, keep 163, remove 87, rewrite 50. Seven of
   them change a recorded decision and wait for Roger (its section 4: L1, L3, L4, L6, L12, L13, L14).

**Linux on the merged head.**
- `app-typecheck/run-all.sh`: 0 errors and 0 warnings in every configuration. The only errors are the six known Linux-only
  UI-test ones.
- The widget lane's tests pass: the simulator check's Python, `WidgetPlaceholderGuardTests` and `BuildVariantGuardTests`.

**Next:** a full Mac round, the widget simulator check (with the first-frames films), then a Beta.

## Keeping the Mac's disk from filling again (25 November 2026, evening, Seattle)

- **What Roger did.** He ran one Terminal command at 20:47. It deleted the failed archive's DerivedData and two pending
  app-update downloads, erased the "Longroad Widget Check" simulator, and moved the old archives (2.3 GB) to the T7 under
  `/Volumes/Longroad Build/Xcode Archives (from the Mac)/`. The Mac went from 0 to 9.8 GB free, and the Mac session runs
  commands again. Roger asked "你就不能帮我做这些或者把多余的放在t7吗", but neither session could reach a full disk:
  - the Mac session cannot start a command without room for its temporary files;
  - no Mac folder is offered to the cloud session.
- **What changed so it does not happen again.** Roger's T7 stays plugged in, so the scripts lean on it.
  - `tools/mac-disk-room.sh` is new. `tools/mac-close-out.sh` (6 GB), `tools/testflight-upload.sh` (1.5 GB) and
    `tools/widget-sim-check.sh` (4 GB) call it before they build.
    - With too little room, it clears only the regenerable caches. If that is still not enough, the script stops before it
      builds.
    - Linux: tested with a fake home folder; shellcheck is clean.
  - `tools/testflight-upload.sh` moves the older Longroad archives to the T7 after a good archive. The newest two stay in the
    Organizer, so Roger does not have to.
  - `tools/widget-sim-check.sh` puts its DerivedData on the T7 by default too. It was the last script still defaulting to the
    Mac.
- **The package's build folder moved to the T7 as well.** `tools/mac-close-out.sh` passes `--scratch-path` to every `swift build`,
  `swift test` and `swift run`, and to the triage's re-runs. The folder is `/Volumes/Longroad Build/SwiftPM-Longroad`, or
  `LONGROAD_SWIFT_SCRATCH`. Without the volume, rounds use `.build` as before. The first round after this builds the package from
  scratch.
- **The survey of the Mac's disk** (read-only, at 20:53, after the archive). 228 GB in all, 181 GB used, 9.2 GB free. What
  Longroad and Xcode hold on it:

  | Item | Size | Notes |
  | --- | --- | --- |
  | `~/Library/Developer/Xcode/iOS DeviceSupport` | 6.8 GB | the phone's symbols, one folder per iOS version; Xcode makes the current one again when the phone is connected |
  | `~/Library/Developer/Xcode/DerivedData-LongroadCloseOut` | 1.7 GB | the rounds' old cache from before the T7, now unused |
  | `~/Longroad/.build` | 2.6 GB | now on the T7 for rounds |
  | the simulators' devices | 3.9 GB | 18 devices |
  | the simulator runtimes | 11.4 GB of images | iOS 26.2 and watchOS 26.2 |
  | the simulators' caches | 6.3 GB | rebuilt on demand |
  | `~/Library/Caches` | 5.5 GB | mostly Roger's other apps: Codex 2.5 GB, Lark 0.9 GB, Perplexity 0.7 GB, Google 0.6 GB |

  The rest is Xcode, macOS and Roger's own files, which the survey did not read. Freeing any of the items above is Roger's call.

## The subset on `1dfbae54`: green; the Beta archive filled the Mac's disk (24 November 2026, night, Seattle)

- **The subset run is green** (`b02b1d52`, 20:09–21:12 Seattle). It ran `AccessibilityAuditTests` and
  `ScreenshotTourTests` on `1dfbae54`:
  - Debug, Release, Internal and Beta all built with 0 warnings, and the release harness is clean.
  - 58 tests ran with 0 failures; the 18 full-check audits were skipped as usual.
  - All 224 screenshots were replaced.
  - `settings-rhythm_en_light_default` came back, so the earlier miss was a one-off.
  - The coordinating session looked at `notebook_en_light_default` and `notebook_en_dark_default`. "Clear", "Cloudy" and
    "Rain" are dark ink by day and light chalk at night, and nothing else on those screens moved.
- **The Beta archive failed three times.** Nothing reached the Organizer. It would have been 1.0.0 (2151.2) from `b02b1d52`.
  - `tools/testflight-upload.sh` built in Xcode's default DerivedData, which is on the Mac's own disk. It was the only Mac
    script that did not use the T7.
  - In the first two attempts, the Mac session's own disk watch kept clearing that folder while the archive built in it.
  - The third attempt took the last ~700 MB. After that, the Mac session could not run any command, the cleanup included.
- **Fixed in the script.**
  - The archive now builds in `LONGROAD_DERIVED_DATA`. The default is `/Volumes/Longroad Build/DerivedData-LongroadCloseOut`,
    and the script mounts the T7's image first, as the close-out does.
  - Only the `.xcarchive` itself is written to the Mac's disk, where the Organizer lists it.
  - The script stops before building when that disk has under 1 GB free (`LONGROAD_ARCHIVE_MIN_FREE_MB`).
  - `docs/working-with-roger.md` is updated to match.
- **Next: Roger frees space at the Mac**, because the Mac session cannot run commands on a full disk.
  - `~/Library/Developer/Xcode/DerivedData/Longroad-*` is the failed archive's build output and can be deleted (about 700 MB).
  - The rest needs his say:
    - the "Longroad Widget Check" simulator (2.7 GB);
    - two pending app-update caches in `~/Library/Caches` (`com.todesktop…ShipIt`, `com.anysphere…ShipIt`, about 2.3 GB);
    - the archives of builds already uploaded in `~/Library/Developer/Xcode/Archives`.
  - Then the archive is run again, and the subset's review note is added to `round-9b78f651/review-checks.md`.

## The round at `9b78f651`: the Energy bar's words, and the tour's one stop (24 November 2026, night, Seattle)

The coordinating session read the round below (`796430f3`, `48605360`):
- **The Energy bar's words were too faint: fixed.** The hub's sky bar wrote "Clear", "Cloudy" and "Rain" in the margin
  label's ink-2.
  - On the washes ink-2 gives 2.7:1 on rain (light and dark) and 4.1:1 on clear and cloudy at night. These are the audit's
    own figures, and the tokens give the same.
  - The words are now in the ink, as on the detail page's strip: 5.0:1 on rain by day, 4.7:1 at night, more on the others
    (`tokens.json` notes those figures under `wash-rain`). `App/Notebook/Hub/NotebookHubDrawings.swift`.
  - The words and the bar are the same in the `63921028` screenshots, so the contrast was low before too. Why the audit
    reached them only in this round is not known.
- **`ScreenshotTourTests.testTour`: one stop did not open.** settings-rhythm in English "did not open (no settings.screen)":
  the launch never showed Settings.
  - Settings opened for every other English stop of the tour (purchase, region, resting heart rate, VO2 max, WHOOP…) and for
    the same stop in Chinese. The walk-rhythm screen itself opened in `LayoutDefectTests`, in both languages.
  - The Mac's disk was down to 149 MB at one point during the UI tests.
  - It is rerun once below rather than taken as a flake.
- **Checks on Linux:** the app type-check and the SIL check pass in Debug, Release, Internal and Beta.
- **Next:** a Mac subset run of `AccessibilityAuditTests` and `ScreenshotTourTests`, which builds all four configurations
  and runs the release harness again. Everything else was green on `9b78f651`, and the change is one colour in one view. If
  the subset run is green, the Beta archive follows.

## The hub's road line drawn right of its place: fixed (24 November 2026, evening, Seattle)

The UI-only re-check on `70b990f1` (results `6c68b204`) failed `testNotebookRoadValueStaysOnItsCard` again at AX3, now
measured only under the tabs: 6.7 to 10.3 pt of ink in the pad.
- **The cause, from its screenshots (`roadCardPad_*`):** the road line itself sat about 35 pt right of its place. Its dashed
  end and ring ran past the card's edge.
- **Why:** the "now" stamp's alignment guide was its centre, so half the stamp lay left of the plot's origin. The ZStack grew
  leftwards by that half and drew the whole plot as far right. At the default size the shift was about 14 pt: the ring stood
  on the value's tilde, where U-8 meant a 10 pt gap.
- **The fix (`App/Notebook/Hub/NotebookHubDrawings.swift`):**
  - The stamp is aligned by its leading edge: centred under the "now" dot and kept inside the plot.
  - The room under the plot scales with the stamp's text style. It was a fixed 22 pt, which left "now" hanging under the
    card's foot at the largest sizes.
  - The same file's "Your usual" note (the recovery card) now sits centred over the bracket. A GeometryReader ignored its
    centred guide, so its leading edge had stood on the bracket's middle.
- **The default screenshots change:** `notebook*` shows the line from the text column, and the ring 10 pt before the value.
- **Checks on Linux:** the app type-check and the SIL check pass in Debug, Release, Internal and Beta.
- **Not yet checked:** this is not built on the Mac yet. The full round below runs on this commit.

## `claude/ui-plan` merged into the work branch for the next Mac round (24 November 2026, evening, Seattle)

Roger asked for the UI plan branch and the next round by its hand-over ([handoffs/2026-11-24-ui-plan.md](handoffs/2026-11-24-ui-plan.md)).
The hand-over's fast-forward from `63921028` no longer applied: the work branch had three commits on top (the round's
results, its review checks, and the fixes `70b990f1`). It took `origin/claude/ui-plan` at `be0bf281` as a plain merge, as the
hand-over says for that case, with no conflicts. The only file both sides changed is this page.
- **What it adds:** the first paint's bloom (`f1d722c0`), the pen's marks on a painted first run (`9ec56c25`, with the new tour
  stop `home-scene-firstRunPainted`), the lane's Seattle dates, CHANGELOG's entries, and the hand-over.
- **Next:** the full round with the UI tests and the slow tests, then the hand-over's "What the Mac round must show". The Beta
  archive follows that round once it is green, so that one Beta carries the widget fixes and the whole UI plan.

## The round at `63921028`: what failed and the fixes (24 November 2026, evening, Seattle)

The coordinating session read the round below (`cd2e457f`, `ba808899`) and fixed what kept it from being green:
- **The road card's test measured past the hub's scroll view (a test fault; the card is right).** At AX3
  (`UICTContentSizeCategoryAccessibilityXXXL`, the largest size) the road card is taller than the part of the hub the scroll
  view shows. Once dragged so that its foot is on screen, its frame reaches up under the tabs, the header and past the sheet's
  top. The strip measured from the screen's top took in the status bar and the dimmed Home above the sheet: the same 12.0 pt, the
  strip's whole width, in all four cases, English and Chinese alike. At the default size the card is on screen whole and passed.
  The test now measures only what the scroll view shows: under the tabs and above the screen's bottom. It asks for the card's
  foot to be on screen with at least 80 pt of it shown, and attaches the screen when a pad holds ink (`roadCardPad_…`).
  `UITests/LayoutDefectTests.swift`.
- **The widget's memory budget, calibrated as planned.** 24 MB was the phone's limit (about 30 MB) less 6 MB, set to be
  calibrated by this first reading.
  - The simulator read a steady 46.0 MB, with a peak of 53.8 MB, flat across the eight renders.
  - On Roger's phone on 18 November the prototype read 17-26 MB. No simulator baseline exists, so the simulator's figure says
    nothing about the phone's limit.
  - The simulator budget is now 58 MB: the peak and about 4 MB more, a guard against a regression (`memory.py`, its tests,
    `tools/widget-sim-check.sh`).
  - **The phone's own reading is owed** on the next Beta, as on 18 November (the footprint read from the phone on the Mac,
    or Xcode's gauge). A widget that turns black at once, every time, would point at the 30 MB limit.
- **The Mac's disk.** Each UI-test launch made a store in `tmp/uitest-<UUID>/` and nothing removed it: 2.6 GB after a full round.
  A launch now removes the earlier launches' stores first (`App/Debug/UITest/UITestComposition.swift`, DEBUG only).
- **Not changed, for Roger:** at the largest text size the scene Home's words still run over the sun and the figure. At the
  default size they do not (`home-scene_en_light_default.png`).
- **Next:** a Mac re-check of `LayoutDefectTests/testNotebookRoadValueStaysOnItsCard` and the widget check, then the Beta
  archive.

## Mac round at `9b78f651` (the UI plan merged): not green, no Beta (24 November 2026, night, Seattle)

The full round on `a0f789ab` (`claude/ui-plan` merged) plus `9b78f651` (the hub's road line). Results: `796430f3`. Checks:
[ui-screenshots/round-9b78f651/review-checks.md](ui-screenshots/round-9b78f651/review-checks.md).
- Green:
  - the four builds at 0 warnings;
  - `swift test`, 5435 tests;
  - the release harness, including `DVFirstPicture`, `NotebookOpensCount` and `LongroadNotebookOpens`;
  - `testNotebookRoadValueStaysOnItsCard`, now passing;
  - the first-run, handle, tour and focus UI tests.
- Failed, new since `63921028`:
  - `AccessibilityAuditTests.testNotebook` and `testNotebookDark`: contrast of the Energy bar's "Rain" label is 2.7:1;
    "Clear" and "Cloudy" in dark are 4.1:1.
- Failed:
  - `ScreenshotTourTests.testTour`: settings-rhythm (en) "did not open". Its zh-Hans stop was captured later in the run.
- `home-scene-firstRunPainted`: no pen blue in the words, the rule or the links; the strip keeps its pen-blue buttons.
- No Beta archive.

The UI-only re-check at `70b990f1` (results `6c68b204`) had found the road card's failure real at AX3: the dashed end ran past
the card. `9b78f651` fixed it.

## Mac round at `63921028`: not green, no Beta (24 November 2026, evening, Seattle)

The full round (`--skip-replay --ui-tests --slow`) on the UI plan merge and the drawn-widget fixes. Results: `cd2e457f`. Checks
point by point: [ui-screenshots/round-63921028/review-checks.md](ui-screenshots/round-63921028/review-checks.md).
- Green: the four builds at 0 warnings; the full `swift test` run (5430 tests); the release harness (313 fonts in Internal and
  Beta, none in Release); the widget motion check; the timed check (IN ORDER, 83 of 83).
- Failed: `LayoutDefectTests.testNotebookRoadValueStaysOnItsCard`, at AX3 only. The road value inks 12 pt past the card in
  homeCalibrated and homeLongValues, in en and zh-Hans.
- Failed: the widget's memory. Peak 53.8 MB, steady 46.0 MB, against a 24 MB budget. It does not grow over the eight renders.
  This is the first, calibrating run.
- To look at: the scene Home at AX3. The text runs over the sun and the figure, and the grabber sits on the figure's legs.
- Not shown: the medium motion test's "10 fps" / "15 fps" captions. The sim check places only small widgets.
- No Beta archive: the brief asked for one only after a green round.
- The Mac's disk filled during the widget check. The UI suite leaves its `tmp/uitest-*` stores in Longroad's container on the
  "iPhone 17 Pro" simulator: 2.6 GB this time, now deleted.

## The drawn widgets: black after days, black at the start, the flicker, the stutter (23 November 2026, evening, Seattle)

**What Roger saw (TestFlight 2062.2, iPhone 17 Pro):**
- "会有轻微闪烁和卡顿感": a slight flicker and stutter remain.
- "过几天widget会变黑要点进去再出来才能继续": after a few days the widget turns black until he opens the app.
- "一开始下载进去会黑屏，卡住好几秒才正常": after an install or update, each drawn widget is black for several seconds.
- "faded肉眼可见闪，plain看起来挺稳定": the motion test's probe confirms the group effect as the prototype's flicker, fixed since
  `63f4ba13`.
- "小号组件好很多": the small widgets are much better.

Notes, each cause confirmed or ruled out with evidence, and the sheets:
[reviews/2026-11-24-widget-black-and-flutter.md](reviews/2026-11-24-widget-black-and-flutter.md).

**Changes (a lane off `cbf649ee`, commits `3447e7fa` and `70c30a96`; not pushed):**
- **Timelines.**
  - The drawn widgets never wait for the app: the next timeline within 3 h, a placeholder within 1 h, never `.never`.
  - A copy of the entry shown at each UTC day's start, so no entry's timers count past a day (WidgetCore's
    `DrawnFigureTimeline`, `SceneWidgetTimeline.renewedForDrawnFigure`). The prototype has its own
    `DrawnFigureTimelineProvider`; the motion test was renewed every 6 h, now within 3 h.
  - A cold timeline starts with the still for 8 s (one picture, no timers), then moves. The gallery and the placeholder draw the
    still. Renewals go straight to the moving entries.
  - Fonts are checked only for the clip about to play.
- **Before the first unlock after a restart** the store's marker could not be read and was taken for a version mismatch
  ("Open Longroad to finish updating", `.never`). It is now `SceneWidgetStoreGate.unreadable`: retry in 30 min. **This changes
  the Release Hillside Walker too.**
- **Flicker.** Every picture's alpha is binary, blue-noise dithered (`tools/widget-bake/blue_noise.py`), so the one, two or three
  lanes drawing a frame give identical pixels. Before, a lone copy was up to 57 levels lighter on the 14-18 % of the ink that is
  partly transparent. New bake checks: `check_dither`, and `lanes.simulate_sequence` reading every picture back from the fonts.
- **Stutter.** Sequences A and B play frames retimed from 12 to 10 fps by optical flow: the nearer drawn frame moved to its time
  (`tools/widget-bake/generation/sequences/tools/retime.py`, committed in `drawn-sequences/*-played/`, +16 MB of PNG).
  - Before, the nearest drawn frame skipped one in six: the step there was 1.52x the others. Now 1.12x.
  - Blending two frames was tried and dropped: ghost legs, sharp every fifth frame.
- **The 15 fps probe.** A 15 fps seated loop (30 lanes, the table's `probes.seated15`) beside the 10 fps one in the medium motion
  test, "10 fps" / "15 fps", replacing the plain/faded probe.
- **Memory.** `tools/widget-sim-check.sh` step 5 (`memory.py`) reads the widget extension's footprint and peak on the Mac, after
  4 forced renders, and fails above 24 MB.
- **Fonts:** 313, 14.45 MB (were 283 and 14.87 MB).

**Checks (Linux):**
- `bake.sh --drawn ... --install`, three runs. Each bakes twice: 313 fonts and the table, 0 differ. Installed byte for byte, every
  check of every clip passing. Bake tests: 65 (59 run, 6 skipped). `blue_noise.py --check` passes.
- The widget-sim-check suites: 58 tests (analyze 19, names 3, timed check 13, memory 7, script 16).
- `linux-check/run.sh --filter "BuildVariantGuardTests|ReleaseHarness"`: 13 tests passed, both Python suites passed, no slow
  type-check.
- WidgetCore's drawn-figure tests in a scratch package: 17 of 17.
- `app-typecheck/run-all.sh`: every unit clean except `LongroadUITests`' 6 known stub errors. Two findings were fixed and their
  units rerun clean (the widget in four configurations and its SIL, and `WidgetCoreTests`):
  - a Double literal in the new test;
  - the motion test's `kind` made `nonisolated`, for its provider.
- `strings.py check` clean; `bash -n` and shellcheck clean on `tools/widget-sim-check.sh`.

**Merged into the work branch** (fast-forward to `b3acc20c`, then the action-packs record at `16b51006`). The full Linux check
on the merged head found one failure the lane's filtered run had not: `PrivacyManifestGuardTests` ("the widget reads its own
standard defaults (CA92.1)"). The cold start's record (`DrawnFigureWarmUp`) used `UserDefaults.standard`, a required-reason API
the widget's privacy manifest does not declare (it declares the App Group's 1C8F.1 only, for every build). Fixed by keeping the
record in a small property list in the extension's own Caches instead: plain file reads and writes need no reason, Release is
unchanged (the prototype folder is excluded from it), and a purged or unreadable file still reads as "never", so the widget
starts with the still. The guards (38 tests in 5 suites) pass; the rest of the run: 3271 tests in 475 suites, that one issue.

**Mac round and phone:** the notes' last two sections.

## Action packs by age, slope and weather: decided with Roger (23 November 2026, evening, Seattle; branch `claude/action-packs-matrix`)

Roger asked for a session to discuss with him how the figure's action packs should follow age, slope and weather ("怎么设置
不同年龄坡度天气对应的动作包"). The record and the decided matrix are
[plans/2026-11-24-action-packs-matrix.md](plans/2026-11-24-action-packs-matrix.md), on its own branch cut from the work branch
at `cbf649ee`. Documentation and review media only: no code, clip, art or engine output changes. **Decided, not built;**
implementation is planned separately (the plan's section 10 is the outline).

- **Found while reading:** the weather is the energy forecast and already moves the figure (with no check-in in force, rain
  means the tired column); the slope reaches the figure only as the ground and a lean of the walk; the rain is a piece in the
  sky beside the figure; the widget's drawn child is shown on every day's age, and its set of clips already fills the font cap.
- **Owner decision (Roger, the evening of 23 November 2026):** "先全部按推荐吧，每个年龄/坡度/天气有各自的合理的动作就行": every
  recommendation, for now, judged on review media; the bar is that each age, slope and weather has its own sensible action.
  So:
  - one channel per variable instead of a table of 720 cells: age the body and its own gestures (built), energy the tempo,
    the yawns and how often the figure stops (built), the slope the manner of the walk and whether a fine figure stops, the
    weather one glance when the sky has changed;
  - the slope: the stride opens on the flat and shortens on the steeper tiers at the same beat, a fine figure walks on on
    the flat and takes a breather on the steep slope at every age, the tired column unchanged; the gentle tier stays today's
    walk; no signature gait for a tier;
  - the older man on the steep slope pauses with both hands on his cane first and sits when tired;
  - the weather: the glance once per change of the sky (then the yawns under new rain, a stretch under a cleared sky); no
    umbrella, no prop;
  - the widget's figure ignores slope and weather; its drawn clips come in this order: his look at the flicker on 2062.2,
    the grown-up's walk, stand and seat, the older man's, then each age's tell (six sets about $90–150, eight about
    $120–200; each generation run still takes his go);
  - the illustrator: the grown-up's and the older man's half-closed and closed eyes first; nothing new for the slope or the
    weather.
- **Not covered by his answer** (shown as optional, not recommended): shading the eyes under a clear sky. It stays out.
- **Media:** [specs/ui-mocks/action-packs/](specs/ui-mocks/action-packs/README.md), the page shown to him and the options on
  the lab's rig.
- **Next:** the implementation plan (the walk by slope, the stops by slope, the sky's cue, review media of the three ages on
  the four slopes before anything is adopted); the widget lane after his look at 2062.2; the eyes to the illustrator through
  him. Entering the decision in the UI decisions waits for this branch's integration (other branches add decisions in
  parallel). **Integrated** into the work branch on the night of 23 November 2026 (Seattle), after the drawn-widget fixes;
  the UI decisions entry is still to be written.

## The UI plan: Roger's twelve decisions, the lanes started (21 November 2026, branch `claude/ui-plan`)

**What:** the outside session looked at the screens after its code review (the simulator screenshots, checked against the
code), gave Roger twelve places to change (U-1 to U-12) and, on his answers of 20 November 2026, a plan; that night he
approved it whole and asked for it to be built ("都可以，上手去改…做出来要符合审美和顶级app页面设计交互"). The plan, his words for
each item and the five follow-up answers: [plans/2026-11-21-ui-plan.md](plans/2026-11-21-ui-plan.md).

**Decided (the short form; the plan has the detail):**
- the scene Home becomes the only Home ("测试板"); the classic Home and the switch go in three steps, and Release changes
  only with the last one, after asking him again;
- the onboarding's last page says the truth for a person with Apple Watch history (a picture the same day), and reading
  starts when Health access is granted;
- the moving widget's figure at about half the widget's height, with the sky's piece as plain shapes;
- the scene Home's figure keeps its size ("人太大了不精致"): the ground moves down, the sky's piece stays where it is (decided
  on rendered pictures, the plan's change 4), and a visible handle opens the Notebook;
- no confidence tally and no High, Medium or Low confidence in the UI ("用户要确定性"); "Early estimate" keeps its words;
- the tour's picture page stays one page with two rows; the hub's "This week" is "Last 7 days"; the paywall and "An
  old-timer's day" are left alone.

**Where:** `claude/ui-plan`, cut from the work branch at `cbf649ee`, with the lanes `claude/ui-plan-small-fixes`,
`claude/ui-plan-scene-home` and `claude/ui-plan-first-day`. The work branch merged the first-day lane, which carried the
others, at `63de62c7` on 23 November 2026 (`70cd0f98`); `claude/ui-plan` then merged the work branch at `63921028`
(`c1aa8ffb`, no conflicts) and holds what the work branch still lacks: the first paint's bloom (`f1d722c0`), the pen's
marks on a painted first run (`9ec56c25`), the lane's dates in Seattle time (`15dab2e7`), CHANGELOG's entries for the first
day and the small fixes, and the hand-over. Nothing has run on the Mac. The lanes' notes: `docs/reviews/2026-11-21-ui-plan-*.md`. **The hand-over for the work branch's session
and the Mac round:** [handoffs/2026-11-24-ui-plan.md](handoffs/2026-11-24-ui-plan.md) (what the branch holds, what the round
and a phone must show, what is open for Roger).

**State on 24 November 2026, early morning (Seattle):** every lane is merged, the work branch's head (`63921028`) is merged
in, and the final tree at `9ec56c25` passes the full Linux run (3276 tests in 476 suites), the app type-check on stub SDKs
and the app probe's check ("all passed"). Left: the plan's change 1, last step (deleting the classic Home; Roger's yes), and
change 3 (the widget; the phone's verdict on the work branch's fixes first).

**Lost and started again (21 to 23 November 2026).** The lanes `claude/ui-plan-scene-home` and
`claude/ui-plan-first-day` were close to done on 21 November (the designs drawn and reviewed, the Swift written, the Linux
checks running) when a usage limit stopped them; the cloud machine was reclaimed before the session ran again, and neither
lane had been pushed. Nothing on GitHub was lost: `claude/ui-plan` held the plan and the first lane. On 23 November both
lanes were started again from `claude/ui-plan` at `521e1e52`, from the decisions already taken (the plan's change 4; the
first day's analysis, forms and words) and the code recovered from the lead's review; each lane now pushes its own branch
after every commit, and its note's "State" section says where it stands (`docs/working-with-roger.md`, "After a usage
limit").

**Landed on `claude/ui-plan` (each lane reviewed line by line by the lead before its merge):**
- **The small ones** (`claude/ui-plan-small-fixes`, merged 21 November 2026; note
  [reviews/2026-11-21-ui-plan-small-fixes.md](reviews/2026-11-21-ui-plan-small-fixes.md)):
  - U-8: the projected steps ("~9,100", "约 9,100") are measured and stay inside the hub's road card and the Day so far
    chart (`ProjectionLabelFit`, pure and tested; beside the dashed line's end, or over it at the largest text sizes).
  - U-9: the confidence tally and High, Medium and Low confidence are gone from the UI; "Early estimate" stays as two quiet
    words; the Recovery page says "There isn't enough data yet, so the slope holds at gentle." The engine is untouched.
  - U-11: the hub's tab is "Last 7 days" / "最近 7 天"; the UI tests' week has all four rows. Filling it showed the figure's
    heads one column early (a record is keyed by its night's anchor day, a column by the morning): fixed in
    `NotebookWeek.headLevels`, tested.
  - Linux: 3212 tests in 467 suites pass with the catalogue fix (`2787077d`); the app type-check on stub SDKs has 0 errors
    and 0 warnings outside the UI tests' known Linux-only ones. The Mac-only tests, the new `LayoutDefectTests` case and
    every screenshot wait for the Mac round; the note lists what it must look at.
- **The scene Home's composition and the Notebook's handle** (`claude/ui-plan-scene-home`, rebuilt and merged 23 November
  2026, Seattle; note [reviews/2026-11-21-ui-plan-scene-home.md](reviews/2026-11-21-ui-plan-scene-home.md)):
  - U-4: SceneRendering 3.27.0. In the full-screen composition the ground's low end is at 0.75 of the height (0.707
    before), the figure with it, and never nearer the foot strip's top than 112 pt (it binds on 375 x 667 and 390 x 844 pt);
    the foot's top comes from the screen's bottom inset and fixed metrics, never from measured text. The figure's size, the
    sky's piece, the framed picture and every widget family are unchanged; no stored fingerprint moves.
  - U-5: the handle between the ground notes and the strip: a 36 x 5 pt grabber and, until the Notebook has been opened
    three times, "Swipe up for the Notebook" / "上滑打开笔记本"; a tap opens the Notebook; hidden from VoiceOver. The count
    of openings is kept in the Internal and Beta builds only (`LongroadNotebookOpens`, a Release-only harness needle).
  - The prototype (`docs/specs/ui-mocks/product-v3/`, `?comp=b` the default, `?comp=now` kept) is the design source; on the
    reference phone the gap from the sky's piece to the head goes from 47 to 85 pt.
  - Linux: 3226 tests in 468 suites pass; the app type-check is clean outside the UI tests' known Linux-only errors; the
    Python mirror and the ink check pass (the handle's caption at 4.80:1 at the least).
  - **Not this lane's, found by it:** `tools/figure-rig/app-probe/run.sh check` ends "10 failed" ("head pitch on steep" and
    "foot lift on steep", five each) on the base commit `521e1e52` too. It needs an owner on the work branch.
    **Fixed on the work branch (23 November 2026, evening, Seattle):** the probe still expected the walk's spirit to pass
    through unchanged, but F-7 (approved 20 November) floors the drained walk at `RigPoseSource.tiredFloor` (-4°, 0.55); the
    probe now expects `max(spirit, tiredFloor)`: `app-probe/run.sh check` prints "app-probe check: all passed", and every seam
    window it reached in 50 minutes was within its allowance (the run was then stopped by the time limit, not by a failure). No
    engine output changes.
  - The Mac round must look at every scene Home stop, the smallest phone and the largest text, and the new UI test (a swipe
    up that starts on the handle).
- **The first day, part 1** (`claude/ui-plan-first-day`, rebuilt and merged 23 November 2026, Seattle; note
  [reviews/2026-11-21-ui-plan-first-day.md](reviews/2026-11-21-ui-plan-first-day.md)):
  - U-2, the pipeline: before "Get started" a HealthKit observer's delivery is counted and drives nothing; the Apple Watch
    history is read early without the engine (after the Health request and on the last page); "Get started" replays the
    whole history first and settles once, then the foreground trigger, so the first picture is drawn once. The trial's
    admission (`entitlementChanged`) is not touched: an open item for the pricing lane.
  - U-2, the words: a read-only probe (`AppleNightHistory`, held to the real engine by parity tests) and one pure model
    (`FirstPictureOutlook`) drive the onboarding's last page, Home's first-run page and Home's first-run line. With a
    scored last night: "Your first picture arrives today" / "第一张画，今天就到", the reading's rule, and when the slope will
    follow the person's own normal (from today, after n more nights, or once there is enough on record). Without one:
    "...arrives tomorrow". Without a history: the page as it was. Never a promise the engine may not keep (Roger: "用户要
    确定性").
  - U-10: the tour's picture page is one page with two rows that fits 402 x 874 and 375 x 667 without scrolling, its example
    a soft rounded piece with two notes in the scene Home's style; focus is taught in the session entry until the first walk
    has begun once (`AppPreferences.focusIntroduced`, additive, written only when true).
  - Linux, on the tree merged with the two lanes above: 3265 tests in 474 suites pass; the app type-check is clean outside the
    UI tests' known Linux-only errors.
  - **Nobody has run the check that decides the word "today":** a fresh install on a phone whose Apple Watch holds months of
    nights, timing Health access, the last page, "Get started" and the first picture. It must be done before the Beta goes
    to anyone.
  - Open, for Roger: English says "hillside" in the older strings and "picture" in the new ones (Chinese already says 画).
- **The first day, part 2: the scene Home's own first run, and the Beta's switch gone** (`claude/ui-plan-first-day`, merged
  23 November 2026, Seattle; the note's "Part 2" sections):
  - U-1 step 1: where the scene Home is chosen it now draws every state but the locked one (`showsSceneHome` is chosen and
    not locked). Before there is a day to paint the page is the notebook's paper, in the appearance's colours, with the
    pencil's road and the figure composed as the scene Home is, the first-run words where the verdict stands, the backfill's
    rule, and two quiet links, "See an example" and "What comes when"; no notes and no handle on a first run (no settled
    picture, whatever the line says); a morning without a sleep record keeps only the notes that hold a reading
    (`SceneHomeSketch`, pure and tested). No SceneRendering change: the full-screen composition is drawn as a sketch on the
    page (`sketchesOnPage`).
  - The first painted picture, arriving while Home is on screen, blooms in over the paper with the opening's own bloom
    (`NotebookMotion.Opening.paintBlooms`): only that direction, only in session.
  - U-1 step 2: the Internal and Beta builds' "Home: Picture / Classic" switch is removed; under `LONGROAD_FREE` the scene
    Home is the Home. Release still draws only the classic Home, and DEBUG keeps `-DVHome` with classic as its default until
    step 3, which changes Release and waits for Roger's yes.
  - Linux: 3275 tests in 476 suites pass on the lane's tree; the app type-check is clean outside the UI tests' known
    Linux-only errors.
  - **No one has seen the app draw the full-screen sketch, and nothing but a real first day shows the bloom.** Two states
    have no UI-test scenario (a morning without a sleep record, the entitlement's pending seconds).
  - Follow-up, 24 November 2026: over a painted, unsettled picture the first run's two links and the backfill's rule take the
    words' ink, not the pen's colours (`SceneHomeSketch.Plan.penTakesWordsInk`; mock `?state=painted`; tour stop
    `home-scene-firstRunPainted`).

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
