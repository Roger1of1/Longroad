# Progress and handoff

> **Read this first when taking over.** This page holds the current state: what is where, the latest builds and checks, what
> Roger has to do or decide, his recent decisions, and the next steps. Update the part a step changes in the same commit as the
> step (CLAUDE.md, "Handoff discipline"). Below the current state come the entries of the last two weeks, newest first, and
> three standing sections (owner rulings, blockers, intentional deviations). Older entries are in the history folder, moved
> verbatim: those from 21 to 30 November 2026 in
> [history/progress-2026-11-21-to-2026-11-30.md](history/progress-2026-11-21-to-2026-11-30.md) (moved on 14 December 2026), those
> from 6 to 20 November in [history/progress-2026-11-06-to-2026-11-20.md](history/progress-2026-11-06-to-2026-11-20.md) (moved
> on 5 December 2026), those before, and the old sections 1, 2, 5 and 6, in
> [history/progress-before-2026-11-06.md](history/progress-before-2026-11-06.md) (moved on 19 November 2026); still older versions are in git history (`git show 14299a3:docs/progress.md`, before 9 October
> 2026). Phase summaries: [CHANGELOG.md](../CHANGELOG.md). Dates are Seattle dates; a time in UTC says so (CLAUDE.md, "Dates and
> times").
>
> When the current state changes, rewrite the lines below instead of adding a "Before that" chain: the story belongs in the
> dated entries.

## Current state (7 December 2026, morning, Seattle; the cleanup lane, its Mac round and the list of branches as of 15 December)

- **The work branch** `claude/sleepy-meitner-fcf9up` carries all the recent work, about 520 commits ahead of `main` (Roger,
  17 November 2026: a TestFlight build should have everything). Pushed on the evening of 6 December, once Roger had skipped
  Beta 2290.2 ("跳过", 20:41), with everything since the round of 3 December (`0db3657b`): the drawn widget's weather and
  slope (`815cc6e3`), the Linux checks fixed and the night's cleanup (5 December), and on 6 December, with Roger's approval,
  `claude/ci-green`, `claude/tour-slopes` and `claude/slope-lean` merged and the slope lean A adopted (the entries of 4 to 6
  December); that afternoon, the repository kept for the long run: the round's unchanged screenshots kept as committed, one
  command for the checks and a hygiene check on every push, and the names a phone keeps data under pinned by a test (the
  entry of 6 December afternoon). The Mac round on that head was green the same night (results `f53b9fa2`). What the branch
  holds, by area:
  - the action pruning: the figure's packs by age, energy and recovery (14-15 November);
  - product v3 (merged 17 November): the scene Home in Internal and Beta (their default), the Notebook hub and the metric pages
    in every build, the public one included (Roger, 19 November: the Notebook is for everyone);
  - the UI plan (Roger's twelve decisions of 20 November; joined 24 November), the UI text pass (28 November) and the
    Notebook's fit on every phone and text size (30 November);
  - the drawn frames: the scene Home's figure (1 December) and the drawn Home Screen widget, Internal and Beta only (D-UI-21;
    [handoffs/widget-animation.md](handoffs/widget-animation.md));
  - the four kinds of slope and the drawn figure on the ground (2 December), the idle moves composed from one table (2 and 3
    December), the slopes and seats in the screenshot tour (5 December) and the drawn figure's lean into the slope (6 December);
  - the pricing baseline and the subscription plan, as documents only (below; the code is on `claude/pricing-storekit`,
    merged at launch). Another session brought that branch up to `0db3657b` on 5 December (01:02 to 01:34, Seattle).
  The way in for a reviewer: [handoffs/2026-11-20-review-guide.md](handoffs/2026-11-20-review-guide.md) (written on 19 November;
  the entries below say what came since).
- **A cleanup lane, not merged:** `claude/relaxed-curie-o7ykir` (14 December 2026, evening; from the work branch's head
  `8f60e44a`). Roger asked for an audit of the repository and a cleanup of what is not clean, bad for the long run or confirmed
  outdated. The entry of 14 December lists what was cleaned, commit by commit; Owner to-dos, item 17, lists what is left for him
  to choose. It changes no engine output, stored name, catalog string or Release drawing. Its Mac round was green on 15
  December (at `cac87d7a`, results `828b8725`: "Checks" below and the entry of that day), so it comes into the work branch as
  soon as Roger says yes. Since the round it gained tools and documents only, among them the round's own sign of life while
  the UI tests run (`tools/mac-progress.sh`), which no Mac has run yet.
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
  **Seen at 01:40 on 15 December:** GitHub holds 19 branches: `main`, the work branch, the cleanup lane, these 13 and three
  of other sessions, each from `8f60e44a`. `claude/old-redesign` (7 to 14 December): 18 commits that add only
  `docs/specs/ui-mocks/old-redesign-2026-12-08/`, 627 files. `claude/v4-motion` (23:28 to 23:50 on 14 December): 13 commits
  that add only `docs/specs/ui-mocks/v4-motion-2026-12-15/`, 525 files. `codex/recommended-coastal-walk` (two commits, 20:48
  and 22:01 on 14 December): `examples/coastal-walk/` (81 files), `docs/ui-artist/three-ages/` and four lines of the README.
  All three merge cleanly with the cleanup lane; the only file they share with it is that README.
  `claude/drawn-frames-next` holds nothing the work branch lacks once the cleanup lane is in: its two documents were carried
  there.
- **A second session works on the UI** (Roger, 4 December 2026: "我叫新的 agent 去做 UI。你们各做各的"): the App's screens, among
  them the age page's advice by reason, which Roger approved that night (the entry of 4 to 5 December). This session keeps to
  the widget, the drawn figure's code, the tools and the documents.
- **`main`** is at `515231d2` (Roger1of1/Longroad#6, merged at 23:10 on 13 November 2026). Nothing since is in `main`. Draft
  pull request Roger1of1/Longroad#7 (`main` ← the work branch) is open for the outside team's line comments (D-15). A merge
  needs a green Mac round on the branch's final head and Roger's explicit approval.
- **Versions:** ModelEngine 2.19.0, AgeEngine 3.7.0, SceneEngine 3.14.0 (the four kinds of slope, 2 December 2026), Insights
  1.4.0, SceneRendering 3.36.0 (the drawn widget's shadow and its figure without the pale box, 7 December 2026; 3.35.0 the
  drawn figure's lean into the slope, 3.34.0 the drawn widget's weather and slope; the numbering since product v3 is in
  [architecture.md](architecture.md) and the CHANGELOG).
- **Checks:**
  - **The latest Mac round, at `cac87d7a` on the cleanup lane** (results `828b8725`, 12:30 to 15:20 on 15 December 2026), was
    green, slow tests included: 5,535 package tests in 847 suites with `DV_SLOW_TESTS=1` (2 known issues), 0 warnings in
    Debug, Release, Internal and Beta, the release harness clean (the 487 loop fonts in the Internal and Beta widget and app,
    none in Release), and the UI suite (119 run, 20 skipped, 0 failures) with the Pro Max fit test. Of its 271 screenshots 61
    changed, each for a cause that is not the cleanup (the entry of 15 December); only the pictures that change are
    committed. That head holds the work branch's head `8f60e44a`, so it is also the round the moving widget's fix of 7
    December owed (no pale box round the figure, a shadow under it; SceneRendering 3.36.0): the fix's three render tests ran
    on a Mac for the first time, and passed. The round before it, at `3d3d9aba` on the work branch (results `f53b9fa2`, 20:54
    to 23:34 on 6 December), was green too. A merge into `main` still needs a round on its final head.
  - **Since that round**, on the lane: the round's record and `tools/mac-progress.sh`, which prints a line every five minutes
    while a UI pass writes only to its log (the entry of 15 December). Tools and documents only: no app, widget or package
    source changed after `cac87d7a`. The helper's nine tests pass here under bash 5.2 and under bash 3.2.57, the version macOS
    ships (built from source for the purpose); its first run on a Mac is the next round. Still owed for the widget's fix: the
    widget's simulator check (`tools/widget-sim-check.sh`, its memory step), and Roger's look on his phone, on the next Beta.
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
  - **The widget's simulator check** at `7b4ff08d`: both drawn widgets draw the figure in every screenshot and
    change action; the timed check found 88 of 88 screenshots in the sequence's phase
    (`docs/ui-screenshots/widget-sim-7b4ff08d/`). The simulator cannot show the phone's flicker.
- **TestFlight:** the latest upload is Beta 1.0.0 (2258.2) from `49332d05` (2 December 2026). Beta 2290.2 (`0db3657b`) was
  skipped (Roger, 20:41 on 6 December: "跳过"). The next was to be Beta 1.0.0 (2316.2) from the head that records the round of
  6 December; archived from the head with the widget's fix of 7 December instead, it carries that too, under the commit count
  there: Next steps, item 3. Every upload: [release/builds.md](release/builds.md).
- **The drawn widget** (details: [handoffs/widget-animation.md](handoffs/widget-animation.md)): sequences A (walk, stop,
  stretch, 10 s) and B (a tired yawn, 6 s) and the six loops on relay lanes at 10 fps, the idle cycles on hold lanes composed
  from the app's moves table (3 December), and since `815cc6e3` the painted scene's sky, hill and weather behind the moving
  figure, with the figure bent to the slope; since 7 December the figure at full strength with no pale box round it, and the
  painted scene's shadow under it. Open:
  - the phone's verdict on all of it, memory and battery on a device;
  - the older man only sits (Roger, 7 December): his idle moves are not drawn yet, nor the grown-up's (only the child's three);
    drawing them is a paid generation, waiting for Roger's go (Owner to-dos, item 16);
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
8. **A look at the widget on the next Beta** (2290.2 was skipped on 6 December): the seated figure without the pale box and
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
    `tools/drawn-moves/moves.json`); the older man's 8 and the grown-up's 10 are planned, not drawn. Drawing them is paid
    generation (Veo 3.1 on Replicate, 0.80 dollars a 4-second clip; the ages lane spent about 2.90 dollars a delivered pack):
    about 25 dollars for the older man's 8 (about 9 for his three seated ones alone: the deep breath, the doze, the yawn),
    about 30 for the grown-up's 10. Recommendation: the older man's 8 first, then the grown-up's; then the widget's cycles for
    both ages and a Mac round. Nothing is generated before his go.
17. **The audit's open choices (14 December 2026).** Found by the audit of that day and left as they were. Unlike the items
    above, nothing here is done on an unanswered recommendation: each waits for Roger's yes. The recommendation is in brackets.
    - **Branches (19 on GitHub with the cleanup lane; none deleted).** Four can go without losing a commit:
      `claude/v3-frames-kit`, `claude/v3-frames-proto` and `claude/v3-figure-frames` are contained in
      `claude/v3-figure-frames-app`, and `claude/drawn-frames-gen` in `claude/drawn-frames-r9` (`git merge-base --is-ancestor`).
      Three hold only what is stale or carried: the two `-wip` safety snapshots of 10 November (every file they touch is in the
      work branch in a later form) and, once the cleanup lane is in, `claude/drawn-frames-next`. [Delete these seven;
      `Widget/DrawnFigure/PROVENANCE.md` and the generation notes then name the containing branch.] To keep:
      `claude/v3-figure-frames-app` and `claude/v3-frames-ops` (the prototypes and the operator's log the provenance record
      cites), `claude/drawn-frames-r9` (everything paid for; packs are copied from it by path), `claude/source-clips-transfer`
      (until the T7 copy, item 4), `claude/pricing-storekit` (at launch), `claude/ground-contact` (one way to choose: "Branches
      not merged" above), and the three branches of other sessions.
    - **The rig figure's Metal renderer.** Only a DEBUG launch argument turns it on (`-DVFigureRenderer metal`); about 1,750
      lines in FigureRig and SceneRendering and 1,180 of tests, from the GPU mesh plan of 1 November, before the drawn frames.
      [Retire it, unless the mesh plan is still wanted for the classic Home.]
    - **`MotionTestWidget`**, the probe widget of the Internal and Beta builds, with its probe fonts. [Retire it when the drawn
      widget is settled on the phone.]
    - **`primaryActionFeedback(taps:)`** (`App/Notebook/Motion/NotebookFeedback.swift`) has no caller, while
      `docs/specs/notebook-motion.md` describes the feedback. [Wire it or delete both; the UI session's call.]
    - **The widget's rig-figure bake** is superseded by the drawn bake, which still imports parts of it
      (`tools/widget-bake/drawn_bake.py`). [A refactor lane after the drawn widget settles.]
    - **Helpers written more than once:** SplitMix64 six times in the test targets and SHA-256 twice in the sources
      (CalibrationTrial, SceneEngine); three sets of imaging pins in the tools (the workflows', the bake's, the generation
      kit's). [Fold each when its file is next touched, the pins when a bake is next rerun, since baked bytes depend on them; no
      lane of its own.]
    - **`.github/workflows/macos-verify.yml` and `tools/replay-fold.py`**: the hosted macOS path, on standby since 2 October
      (B6) and still in Chinese. [Remove both if the rounds stay on the Mac mini and Xcode Cloud; otherwise translate them.]
    - **The pose catalogue is stale for three poses.** `examples/character-parts-lab/clips/poses.json` no longer matches what
      `node tools/pose.js compile` writes for `cover_mouth`, `wipe_brow` and `gasp` (the far arm, up to 7 degrees), and
      `test_pose_maker.js`, which would say so, is one of nine lab tests no routine runs (the other eight pass). [The figure
      lane recompiles and looks at the three; the nine tests, about a minute and a half without `test_optd.py`, join the figure
      job if the Actions minutes allow.]
    - **Names that no longer fit:** `App/Home/Scene/HomeStyle.swift` (it holds `SceneHome`; there is no style to choose),
      `DrawnFigurePrototype*` in WidgetCore (no longer a prototype), and `examples/character-parts-lab/tools/picks_phase2.js`,
      kept as a record though running it would overwrite today's clips (F-31). [Rename, and move the record out of the tools, in
      a quiet week: other branches and the guard tests name these files.]
    - **Documents.** A fresh review guide before the next outside review (the guide of 19 November describes a branch 330
      commits younger). `docs/specs/ui-mocks` is about 280 MB of mock-ups and their media [keep; MP4 for new mocks, Next
      steps, item 9]. The two design branches of other sessions would add about 270 MB more: `claude/old-redesign` 136 MB,
      which its own last commit marks as superseded by Three Ages v4, and `claude/v4-motion` 134 MB (the checked-out tree
      is 651 MB today). [Merge the family that is chosen; a superseded one stays on its branch as the record.] [No bulk
      translation of the Chinese that remains.]

## Next steps (6 December 2026)

1. **Done: Beta 2290.2 skipped** (Roger, 20:41 on 6 December: "跳过") and the branch pushed that evening.
2. **Done: the Linux checks on GitHub** passed on the push of `3d3d9aba` (20:42 on 6 December), the first runs with
   `claude/ci-green`'s settings: "Figure (Linux)" in 14 minutes, "Tools and logic (Linux)" in 7, "Repository check" in
   under one.
3. **The next Beta.** Roger archives the work branch's head and uploads it from the Organizer: from the head with the
   widget's fix of 7 December, the Beta carries it (the build number is the clone's commit count there); if he archived
   2316.2 before that push, the fix rides the Beta after it; with the cleanup lane merged first (item 11), the Beta carries
   the cleanup too. Its row goes into [release/builds.md](release/builds.md). Then his look on his phone: the widget's figure
   without the pale box and with a shadow under it, the lean in motion, the widget's weather and slope, and the swipe (item
   4). The rounds behind it are green: on `3d3d9aba` (20:54 to 23:34 on 6 December) and, with the fix and its render tests,
   on the cleanup lane's head `cac87d7a` (12:30 to 15:20 on 15 December), which holds the work branch's head. Still owed:
   the widget's simulator check (`tools/widget-sim-check.sh`, its memory step).
4. **The swipe** (Roger, 4 December: the widget's picture changes only when he swipes to its page): his answer to the question
   of that night says which of three causes it is (the entry of 4 to 5 December).
5. **The UI session's work** comes in from its own branch; this session stays out of the App's screens.
6. **Before a merge into `main`:** a green round on the final head (the slow tests ran on `2f3645ee`), Roger's approval for that
   merge.
7. **Before launch:** the Xcode 27 upgrade and the widget re-checked on it; the prototype's code and copy kept out of Release or the claim corrected (W-2, A-38); the StoreKit 2 pricing code on `claude/pricing-storekit`, merged
   only when Roger says the app is ready; the two retired promises reworded (plan decision 9); the App Store material
   ([release/app-store-submission.md](release/app-store-submission.md), section 8).
8. **Device checks** still owed from earlier work: [field-validation.md](field-validation.md) items 76–79 and those the wave
   notes list (the walk's 30 fps and battery, the stretch, a time-zone change, a second Watch, the update latency), the lr-inspect
   6f check of LP4 Step C on Roger's store.
9. **Repository weight (review D-14, partly done on 6 December).** The round's screenshots, 2.24 of the 2.82 GiB of history,
   no longer churn: the status bar is pinned and an unchanged picture keeps its committed bytes (`tools/screenshot-diff`,
   the entry of 6 December afternoon). Still open, each for its lane and Roger's yes: the tour's walking figure pinned like
   the posture clips (the UI lane; most of the about 60 pictures a round still adds: 50 of the 61 on 15 December, beside 4
   for the check-in's time of day, 2 for the build number in the diagnostics and 3 for the first-run headline), MP4 instead
   of GIF for new mocks (`docs/specs` is 283 MB, 121 MB of GIFs). No history rewrite.
10. **Update safety, the rest (proposed 6 December).** The stored names are pinned (`StoredNameGuardTests`); the events' own
    payloads are not. A "lived-in" store: the current version fills a store with every kind of row and App Group value,
    the store is kept in `Tests/` beside the Xcode 26.3 and 27.1 fixtures, and every later version must read every row back
    without loss. A Mac job of about an hour; after the next round, with Roger's yes.
11. **The cleanup lane** (`claude/relaxed-curie-o7ykir`, 14 December 2026): its Mac round is done and green (at `cac87d7a`,
    12:30 to 15:20 on 15 December; the entry of that day). Left: its merge into the work branch, with Roger's yes, a
    fast-forward while the work branch stays at `8f60e44a`. One round served both branches: the lane's head holds the work
    branch's head, whose widget fix of 7 December owed its round (item 3). What the lane gained after the round is tools and
    documents (the round's record, the round script's sign of life), checked on Linux: the app that passed is the app that
    is merged. Its open choices: Owner to-dos, item 17.

## For an outside review (20 November 2026)

**For an outside review (20 November 2026, Roger: "所有进度全推git，我会派另一个团队去审查"):** everything is on this branch.
The way in is `docs/handoffs/2026-11-20-review-guide.md`. Committed with it:
- the scripts that generated the drawn widget frames on Replicate, for provenance (`tools/widget-bake/generation/`, no token);
- the two research reports that had stayed outside the repository (`docs/research/2026-11-01-backend-prediction-improvements.md`,
  `docs/research/2026-11-17-idle-animation-glanceable-pet.md`). The first was an older copy of
  `docs/research/2026-11-01-backend-and-prediction-research.md`, in the repository since 1 November, and was removed on 14
  December 2026.

## The last two weeks: entries, newest first

## The cleanup lane's Mac round: green (15 December 2026, Seattle; branch `claude/relaxed-curie-o7ykir`)

- **The round.** Roger started it by hand, with CLAUDE.md's command and the lane's name: no Mac was reachable from the cloud
  session (`list_computer_folders` empty). At `cac87d7a`, from 12:30 to 15:20, results `828b8725`, logs on the Mac in
  `20261215-123021-cac87d7a`. All of it passed:
  - the compile step, then the package's full suite with `DV_SLOW_TESTS=1`: 5,535 tests in 847 suites, 2 known issues, 30
    minutes;
  - the Python tools' tests;
  - Debug, Release, Internal and Beta, each built with 0 warnings; the release harness clean for Release, Internal and Beta;
  - the UI suite: 119 run, 20 skipped, 0 failures, 91 minutes; `NotebookFitTests` on the iPhone 17 Pro Max: 4 run, 0
    failures, 10 minutes.
- **The same count as on 6 December, for a reason.** 5,535 then and now: the widget's fix of 7 December added three tests (its
  render tests in `SceneDrawnFigureTests`) and the lane removed three with the code they tested. So the fix's render tests
  ran on a Mac for the first time here, and passed: this is the round the work branch's head `8f60e44a` owed.
- **What the removals needed a Mac for.** AppCore, AppPresentation and SceneRendering built with their tests, the app and the
  widget built in all four configurations without the four `tour-wash-*` image sets, and the screenshot tour ran through
  with every picture taken: nothing the lane removed was still in use.
- **The screenshots: 61 of 271 changed, none because of the cleanup.** 35 more were kept as committed (the same within
  rendering noise) and 175 were the same bytes; none new, none deleted. The result commit touches 63 files, all in
  `docs/ui-screenshots/`: the 61 pictures, the audit lab's text (two lines in another order, one probe's frame 2.67 pt
  higher) and that probe's crop. Each of the 61 was measured against its committed version, and eleven were looked at side
  by side:
  - 50 are Home, scene, tour and figure pictures: the figure caught at another step of its walk or its idle move, and the
    sun's rays or the stars at another phase (Next steps, item 9: the tour's walking figure is not pinned yet);
  - 4 `checkIn*`: the time of day in the check-in's stamp ("10:54 PM" in the round of 6 December, "2:38 PM" now);
  - 2 `settings-diagnostics_*`: the build number (2313 then, 2329 now);
  - `sceneFirstRun_zh-Hans`: the history backfill's progress bar, at another point;
  - `fit_notebook-today_en_AX5_440pt`: a hairline two pixels wide, at most 9 levels apart, where the noise rule allows 3;
  - `focus_en`, `focus_zh-Hans` and `segmentRating_zh-Hans`: the first-run headline, the next bullet.
- **A finding for the UI session: the first-run headline depends on timing.** Those three pictures show either "Getting your
  history" with its progress line or "Your first hillside arrives after tomorrow morning's data", by whether the history
  backfill has finished when the picture is taken (`SceneScreenModel`, `chrome == .firstRun(.fetchingHistory)`;
  `FirstPictureOutlook.make`). Not new and not from this lane: by the pictures' history, `focus_en` and `focus_zh-Hans` have
  flipped between rounds since 24 November and `segmentRating_en` did once, on 3 December; `segmentRating_zh-Hans` flipped
  for the first time now. Not fixed here (the App's screens are the UI session's): the tour would have to hold the backfill
  in one state before it takes these pictures.
- **"为什么终端还没跑好，是卡了吗"** (Roger, at 14:56, two and a half hours into the round). It was not stuck. The steps before
  the UI tests print as they go; the two UI passes send xcodebuild's output to their logs only, so after "== UI 测试" the
  terminal had said nothing for over an hour and a half, in a round that was fine. Done about it, after the round:
  - `tools/mac-close-out.sh` now says under each of the two headings how long the pass takes, and starts
    `tools/mac-progress.sh` beside it: a line every five minutes with the minutes so far and how many tests the log has seen
    end, stopped when the pass ends (and ending by itself if the round dies);
  - its nine tests (`tools/mac-progress/tests`) run in `tools/linux-check/python-tests.sh`, so in every round and in CI's
    tools job. They pass here under bash 5.2 and under bash 3.2.57, the version macOS ships, built from source for the
    purpose; the three scripts touched parse under it too. No Mac has run the helper: the next round is its first. The round
    does not read what the helper prints or returns, so a helper that failed would cost that round its progress lines, not
    its result;
  - the pitfall, and what to tell Roger when a round starts, in [working-with-roger.md](working-with-roger.md), "The Mac
    rounds".
- **Checks after these edits.** `tools/check.sh`: all seven steps passed (the hygiene check, the strings, the icons, the
  figure, the drawn Home's packs, and the tools' tests on the bake's pinned Python and on Python 3.9).
- **Where the lane stands.** Validated on a Mac at `cac87d7a`; after it only the round's pictures, this record and the tools
  above. Its merge into the work branch waits for Roger's yes (Next steps, item 11), the audit's open choices for his answers
  (Owner to-dos, item 17).

## The repository audited and cleaned (14 December 2026, evening, Seattle; branch `claude/relaxed-curie-o7ykir`)

- **Roger's request:** "去审核一下代码库，不干净的，不利于长久发展或者确认过时的可以清理掉。当作是你自己的项目". The audit read the whole tree at the work branch's head
  `8f60e44a` (533 commits ahead of `main`): the Swift package, the app and the widget, the tools, the documents, the assets and
  the branches on GitHub. What was certain is cleaned on this lane, one commit a theme, a bullet each below; what needs a choice
  is left as it was. Nothing the app computes, stores or draws changes: no engine output, no stored or encoded name, no version
  or fingerprint, no catalog string.
- **The progress records.** The 40 entries of 21 to 30 November moved verbatim to
  [history/progress-2026-11-21-to-2026-11-30.md](history/progress-2026-11-21-to-2026-11-30.md): this page went from 3,006 lines
  to about 1,500 and holds the entries since 1 December. Its three standing sections (owner rulings, blockers, intentional
  deviations) were still in Chinese from before the English rule of 14 October: translated row for row, the Chinese in git
  history. Documents that cited `docs/progress.md` for entries that had moved (on 19 November, on 5 December or now) name the
  history file that holds the entry, every title checked by script against the file named: twelve documents here, the rest with
  their documents in the commits below. `claude/drawn-frames-next`, never merged, kept two documents of its own: its four
  preferences of Roger's are in [working-with-roger.md](working-with-roger.md) ("Her outline is hers everywhere on the head" and
  the three after it) and its seven entries in
  [history/progress-drawn-frames-next-2026-11-28-to-2026-12-02.md](history/progress-drawn-frames-next-2026-11-28-to-2026-12-02.md),
  so the branch holds nothing the work branch lacks. working-with-roger.md also says what a round takes now: about two and a
  half hours with `--ui-tests --slow`, not 40 minutes.
- **Dead code out of the package.** Each of these had no caller outside its own tests (a search by name over every tracked file;
  dated plans still name some): `SceneService.showAgeLine(until:)` and the `ageLineUntil:` parameter of its private
  `writeSnapshot` (the widget's intent flips its own flag, `AgeLineFlag`, and never called it; the four other callers of
  `writeSnapshot` passed nil), `SceneService.shadowSpiritReading()` with the reading it kept and `DebugDigest.spiritReadingRows`
  (the debug digest prints the snapshot's own reading, `spiritSummary`; a code note in the LP4 design says so),
  `FirstPictureOutlook.picturesToday`, `ChartScrub.evenPositions`, `ChartRange.isShort` and `shown`, `PlayerTuning.standFront`
  and `standBack`, `SceneFigurePreview.clipNames`. Their tests went with them, or now test what the app calls.
  `ReloadBudget.Reason.ageLine` stays: the day's stored counts are keyed by raw value. `Package.swift`: `AppPresentationTests`
  no longer lists `TestSupport` (none of its files imports it), `EngineReplayLabTests` lists `AgeEngine`, which it imports. Two
  `#require` calls that checked nothing, the Linux build's only two warnings, now unwrap what they name.
- **Four image sets the app does not draw.** `tour-wash-edge`, `tour-wash-rim`, `tour-wash-recess-shadow` and
  `tour-wash-recess-lip` (16 files, 352 KB, in every build's asset catalog) were the onboarding example's wash edge of 28
  October. The example has been a rounded piece with no wash edge since U-10 of the UI plan (23 November; the first-day review
  listed these assets as a cleanup to come), and only `WashMasks.tourExample`, itself unused, still named them. Both are gone
  from the app. The parts lab draws its wide picture with two of the images (`lab/build.py`, `tools/motion/render.js`): those
  two moved, byte for byte, to `examples/character-parts-lab/lab/backdrop/`, and a motion preview and the lab's pages were built
  again to prove it (the pages' backdrop data is unchanged). `check_scene_picture.py` holds Home's figure against its mask as
  before (84 places, the mask at least 0.96 opaque under it) and the example's stills against their frame's bounds.
- **The tools' leftovers, and comments that said what is no longer so.** `tools/strings.py`: `NOT_CATALOG_KEYS` named two
  defaults keys the drawn widgets stopped writing on 20 November; it is empty now. `tools/linux-check/python-tests.sh` also runs
  the self-tests of `strings.py` and `store-screenshots.py`, which no routine ran (under a second). Comments corrected: where
  the build variants' flags are read (`BuildVariant.swift`, `project.yml`, `DrawnFigure.swift`, the guard test's header: the
  guard's own lists are the truth), the drawn packs (the older man's walk was baked on 29 November, so all eight are in the
  table, not "still being drawn"), the breadcrumb keys in `AppStateBackup`'s list, two needles' notes in
  `check-release-harness.sh`.
- **CLAUDE.md, facts only; for Roger to confirm.** No rule changed. Six statements were no longer true: "Read first" item 1
  named one history file of three; item 2 said the work branch is about 200 commits ahead of `main` (true when the guide was
  written; more than 500 by December); item 7 said the scene Home has a Settings row back to the classic Home (removed on 23
  November 2026; it is the Internal and Beta builds' only Home, and DEBUG builds choose with `-DVHome scene|classic`); item 8
  stopped at D-UI-23 (D-UI-24, the four kinds of slope, is of 2 December); "roughly 16 bitwise fingerprint tests are known Linux
  failures" (none since TS-4 of 1 November: the Linux run is expected fully green, and was here); "a full round takes roughly 40
  minutes" (about two and a half hours with `--ui-tests --slow`: the rounds of 1 and 6 December). One commit of its own, so that
  it can be taken back alone.
- **The guides in English.** CONTRIBUTING.md, docs/architecture.md, docs/README.md, tools/README.md and
  tools/notebook-icons/README.md were still in Chinese, against the rule of 14 October that team-facing documents are in
  English. Translated in full: architecture.md keeps every code span and number (checked by script) and its section numbers, and
  a note at the top of CONTRIBUTING.md, tools/README.md and architecture.md gives the former Chinese titles, because dated plans
  and preregistrations cite them and stay as written. Brought up to date in the same pass: architecture.md's version rows
  (FocusSession 3.2.0, AppCore 3.0.0, AppPresentation 1.0.0, the LP6 analysis 1.2.0, the forecast scoring 1.1.0) and a paragraph
  on Home's two forms; CONTRIBUTING's third-party rule, which now matches CLAUDE.md's (approval of each by name);
  tools/README.md, which names every tool (the drawn bake first, its 487 fonts). The comments of `.gitattributes`, `.gitignore`,
  `tools/linux-check/run.sh` and `setup-swift.sh` too.
- **Status lines that had stopped being true.** The root README (the pricing baseline, #6 in `main`, product v3, the latest
  build and rounds); CHANGELOG.md (a section headed "Not yet in `main`" that has been in `main` since #6 now carries its date
  and commit, and four "not yet on a Mac" lines the round of 6 December settled); the handoffs of the figure's animation, the
  drawn ages and the widget's animation; the review guide; the product v3 plan, the UI plan and the action packs matrix; the
  action pruning research; builds.md, app-store-submission.md and xcode-cloud.md (21 test targets); the pilot tester guide (Home
  and the Notebook as Beta 2258.2 has them, in both languages); the guides of the figure rig, the parts lab, the widget bake and
  the drawn ages; the figure-motion skill (two steps that no longer matched `intake.py`). Each got a dated status note or a
  corrected line; no plan's decisions were rewritten. One report was in the repository twice:
  `research/2026-11-01-backend-prediction-improvements.md` was an older copy of
  [2026-11-01-backend-and-prediction-research.md](research/2026-11-01-backend-and-prediction-research.md) (every line of it is
  in the latter) and is removed. The parts lab's README now says which of its tests no routine runs; run by hand, eight pass and
  `test_pose_maker.js` finds `clips/poses.json` stale for three poses (Owner to-dos, item 17).
- **The tools workflow's path filter.** `.github/workflows/tools-linux.yml` runs when a tool or what it reads changes; its list
  had fallen behind. Added: `tools/store-screenshots.py`, every `Sources/WidgetCore/DrawnFigure*.swift` (it named one of them),
  the widget example's tools, and three files of `tools/watercolor-art` the tests read. The last commit of the lane, on its own.
- **What the lane means for the branches not merged** (tried in memory with `git merge-tree` at 01:40 on 15 December).
  `claude/pricing-storekit`: its merge at launch gains one conflict, the "In-app purchase" row of `README.md` (the lane's row
  says what the code sells until launch; take the branch's row); its other two, `App/Debug/UITest/UITestFixtures.swift` and
  this page, are there without the lane. `claude/ground-contact`: the same 19 files conflict with the lane as without it.
  The three branches of other sessions merge cleanly. No branch that is still to merge names a symbol or a file the lane
  removed; the old prototypes' branches do (`claude/v3-figure-frames-app`, `claude/v3-frames-ops`, the two `-wip`), and they
  are records, not candidates.
- **Looked at and left alone.** The dated preregistrations and protocols (byte-frozen: they keep the Chinese titles they cite),
  the history files, WHOOP's code and tests, the pricing code on its branch, the eight folders of simulator evidence under
  `docs/ui-screenshots/` (about 20 MB, cited by the handoff and the entries), the generated review pages under
  `docs/specs/ui-mocks/` (dated snapshots, older than the lab's sources by design), and the Chinese in Swift comments, in the
  specification and in the plans from before 14 October (to be translated when a file is next rewritten, not in bulk).
- **Checks, all on Linux here (the evening of 14 December, Seattle).** `tools/check.sh --full` on the cleaned tree: 56 minutes,
  all nine steps passed. The Swift package: 3,391 tests in 493 suites (3,392 on the untouched `8f60e44a` an hour earlier; the
  one fewer is the removed `ChartRange` test), and no compiler warning left in the build. The app's type-check against the stub
  SDKs (`run-all status=0`): the app and the widget in their four builds, the Mac-only packages and their test targets, 41 units
  with no error and no warning. After the last edits `tools/check.sh` again: all passed. The picture's layout, exported by the
  app probe, holds in `check_scene_picture.py` (48 layouts, 44,100 values). A motion preview rendered and the lab's pages built
  with the two masks in their new place. Each commit passes `repo_check.py` and `strings.py check` on its own tree. Not possible
  here: building AppCore, AppPresentation, SceneRendering, WidgetCore, the app and the widget for real, their tests and the UI
  tests. That is the Mac round's.
- **Before it merges:** a Mac round on this lane (CLAUDE.md's command with `claude/relaxed-curie-o7ykir`), because it removes
  code from AppCore, AppPresentation and SceneRendering and four image sets from the app, none of which Linux builds for real;
  then Roger's yes. It is also the round the work branch's head still owes for the widget fix of 7 December (Next steps, item
  11). The choices the audit found and did not make are Owner to-dos, item 17. **15 December:** the round ran and was green
  (the entry above); Roger's yes is what remains.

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

## Standing reference: owner rulings, blockers, intentional deviations

The three sections below are kept from the old layout, numbered as before (sections 1, 2, 5 and 6 are in
[history/progress-before-2026-11-06.md](history/progress-before-2026-11-06.md)). They were written in Chinese before the
14 October 2026 English rule and translated on 14 December 2026, row for row; the Chinese text is in git history
(`git show 8f60e44a:docs/progress.md`). Titles quoted in Chinese name sections of plans that are still in Chinese.

## 3. Owner rulings still in force

The ruling tables in the plans (R-P7-1…, R-P7-I9…I18 and so on) remain in force; the rulings below are recorded only here.

| # | Question | Ruling |
|---|---|---|
| R-P7-I1 | Are users who wear only an Apple Watch supported? | **Yes** (lane I). Tasks already preregistered keep their preregistration; lane I re-validates them on the Apple population, and a parameter that cannot meet its budget there is set per source |
| R-P7-I2 | A single-device user who does not wear the watch at night | Wearing the watch to sleep is required (onboarding says so); a night without it counts as missing; the daytime items carry on as usual |
| R-P7-I3 | Sex not set, or set to "Other", in the Health app | As it is now: no profile is created, and the user is pointed to the Health app's settings |
| R-P7-I4 | Pregnancy, lactation, hormonal contraception | Read HealthKit's three reproductive-health types: on the device only, never written to the store (only into the engine snapshot), never in exports or diagnostics, requested only for female profiles |
| R-P7-I5 | False-alarm budgets and the differences between men and women | What is preregistered does not change; per-sex constraints enter only lane I's preregistrations; every other replay reports the sexes separately |
| R-P7-I6 | Older watches without a sensor | Only the channel whose sensor is missing is turned off |
| R-P7-I7 | Historical permission to publish merges into `main` | **Superseded on 14 October 2026:** GitHub publication and merges require Roger's explicit authorization for the action. |
| R-P7-I8 | How the packages only macOS can build, and the replay numbers, are validated | Originally GitHub Actions on macOS; no runner since 2 October 2026, so **the owner's Mac runs `tools/mac-close-out.sh`** (B6) |
| R-P7-I19 | Lane I's open questions Q-I1…Q-I3 | The recommended defaults: SDNN from older watches is validated in the lab first and used only after it passes a preregistration; one night source per profile, never mixed night by night; described to the public as "an Apple Watch is enough, WHOOP is optional" |
| R-P7-I20 | T33's per-sex constraint where the WHOOP measure is itself already over budget | That constraint on Apple becomes "no higher than the WHOOP value for the same sex"; the rest keep the hard budget (T11 has since resolved the WHOOP male excess) |
| R-P7-I21 | T33a's sanity check (ii) missed by 1 percentage point | A post-hoc amendment, recorded as one: (ii′) "nights entering the filter ÷ nights the watch was worn ≥ 85%" is added, and passing (ii) or (ii′) is enough; the budgets and the holdout do not move |
| R-P7-I22 | Product direction (the UI wants trend forecasts and broad reminders, not exact numbers) | ① Push precision and detection delay are product metrics; selecting a parameter that triggers a push gains a precision guardrail (no lower than the current value). ② Only high-confidence findings are pushed; low-confidence ones only cloud the picture. ③ Priority goes to the forecast scorecard, the readiness explanation, behaviour attribution and the weekly digest. ④ T38 is brought forward. ⑤ Parameters that affect only the picture get a relaxed preregistration (the basis written down, the holdout still run); parameters that trigger a push or a notification are preregistered first, as before. ⑥ The load column and the fine-tuning of the long-term layer come later |
| R-P7-I23 | How T37's second part is re-validated | The lane I plan, T37 "第二部分" (part two): hard budgets per sex, T16's production (m, n) on Apple, the possible and likely of T21's production settings; shared if both seed sets pass |
| R-P7-I24 | How T33b is executed | The lane I plan, T33 "T33b 执行口径" (how T33b is executed): active energy goes into the strain slot of the `aw-` rows, the Apple regression block has three columns, the L∅ / L0 / L1 verdicts |
| R-P7-I25 | HRV quality of an Apple night | Fewer than 3 RMSSD samples that night → reduced; a night whose sample count cannot be read is not downgraded; WHOOP nights are not examined (Insights 1.2.0) |
| R-P7-H12 | How T28's final replay is judged | The phase 7 plan, T28 "执行口径" (how it is executed): the four `--final` parts are written to section 37, the hard budgets are ticked off one by one, no parameter is selected |
| 2026-10-07 | WHOOP API terms (B4) | Written permission from WHOOP (option A); the owner keeps the written answer on file and attaches it if App Review asks. The architecture does not change. The options are recorded in [history/b4-whoop-terms-decision.md](history/b4-whoop-terms-decision.md) |
| 2026-10-07 | UI design | A separate session discussed the UI with the owner (discussion and records only, no code); the decisions were recorded on the branch `claude/ui-design-discussion` in `docs/specs/ui-design-decisions.md` (D-UI-1…9), the full-screen mock-ups in `docs/specs/ui-mocks/`, the implementation handoff in `docs/plans/2026-10-09-ui-notebook-handoff.md`. Read them before touching the UI |
| 2026-10-08 | Third-party SDKs | **No third-party analytics, crash collection, advertising or other external SDK**: the privacy label stays "Data Not Collected". Crashes and energy use rely on what the system provides (the Organizer; MetricKit, stored on the device only). Guard: `ThirdPartyDependencyGuardTests` |
| 2026-10-08 | Minimum system | Stays iOS 26, also after the move to Xcode 27; iOS 27 features are switched on by system version |
| 2026-10-08 | A master switch for WHOOP | A switch that turns WHOOP off entirely is wanted, in case WHOOP changes its mind; scheduled for later (the draft is in section 5) |
| 2026-10-09 | The 12 questions before the UI implementation | See D-UI-10 (A1…A12) and sections 2 and 3 of the implementation plan (10 exceptions and 24 implementation defaults, settled from the existing rulings while the owner was away; he can change any of them when he is back) |
| 2026-10-22 | Public release scope | The first public release is Apple-Watch-only; the WHOOP path is hidden from the public build through a compile-time variant (no runtime or remote switch) and stays available to Roger in an internal build. Release flow: TestFlight internal for daily use, App Review submission with manual release, art as a later reviewed build. Plan: [2026-10-22-public-release-apple-watch-only.md](plans/2026-10-22-public-release-apple-watch-only.md). Supersedes the 2026-10-08 "master switch for WHOOP" draft |
| 2026-10-23 | Release and adoption answers | Release-scope plan section 7 answered (public build without WHOOP; TestFlight internal + held App Store submission in parallel; 1.0.0; 9+; existing account; United States and EU; "14-day Trial"; review notes without a video; privacy policy on GitHub Pages). LP1 (nap-aware forecast) and LP2 (energy-only learning labels) are adopted: `claude/lanes-integration` is merged into the work branch once the UI tests are green. UI changes approved in principle (Home leads with the one-line verdict, onboarding cut to 5–6 pages, labels one size larger); screenshots go to Roger before they are final (D-UI-12; built on `claude/ui-refresh`, see "UI refresh" in the history file) |
| 2026-10-23 | Public privacy policy | The public text drops the WHOOP sections (in-app `PrivacyPolicyContent` and `docs/privacy-policy.md`, word for word; new test `publicTextNamesNoWHOOP`). The hosted page is `docs/privacy-site/index.html`, generated from the doc; it is hosted at https://roger1of1.github.io/longroad-privacy/ (public repository `Roger1of1/longroad-privacy`, GitHub Pages; Roger created the repository), and `AppCoreConstants.Links.privacyPolicy` holds that URL. Update the page whenever the policy changes |

Note (19 November 2026): the row of 2026-10-08 on third-party SDKs is superseded by Roger's decision of 18 November 2026: an SDK may come in when he approves it by name (CLAUDE.md; RevenueCat and PostHog approved, not added).

## 4. Blockers and risks

| # | Item | State |
|---|---|---|
| B1 | Lanes interrupted on the Mac were not pushed | Resolved (pushed on 26 September 2026; all resumed and merged) |
| B2 | No Swift toolchain in the cloud | Worked around: `tools/linux-check/` (the official image's layer from mirror.gcr.io). What builds and runs on Linux is in [architecture.md](architecture.md), section 7; since TS-4 (1 November 2026) the full run is expected to be fully green (the fingerprints carry a glibc value) |
| B3 | Platform differences in the replay numbers | Settled: the math libraries of Linux and macOS can differ in the last place, so the numbers written to `replay-results.md` and the validation before a merge always run on macOS; Linux gives previews only. TS-4 (1 November 2026): the fingerprint tests pin a glibc value beside the macOS authority and the decisions once for both platforms; bit-identity would need Longroad's own elementary functions (the report's option A, Roger's decision) |
| B4 | WHOOP API terms (how long data may be cached) | Resolved (7 October 2026, written permission) |
| B5 | WHOOP app approval (the 10-user limit) | Resolved (8 October 2026) |
| B6 | GitHub Actions' macOS runners do not start | Since 2 October 2026 (runs #53 and #54 were never given a runner, most likely a spending limit). **The current process is the owner's Mac** (section 6). When the owner has time, GitHub Settings → Billing and plans shows the Actions usage; once runners return, `macos-verify.yml` works as before |

Note (19 November 2026): since 14 November 2026 the Linux workflow ("Figure (Linux)") fails in 3-4 seconds without getting a runner, too (the outside review's D-1). Probably the same cause as B6 (Actions minutes or a spending limit on the private repository); only Roger can check Settings → Billing and plans ("Owner to-dos", above).
Note (5 December 2026): the Linux runners came back on 1 December with the month's new minutes (00:00 UTC; 16:00 on 30 November, Seattle): D-1's cause was the minutes, spent by 14 November. B6 was not tried again: `macos-verify.yml` runs only by hand, and a macOS minute counts as ten Linux minutes, so the Mac round stays on Roger's Mac. What `claude/ci-green` (merged into the work branch on 6 December) changes about the runs, and what they are expected to cost: its entry of 5 December 2026 and "Owner to-dos", item 1.

## 7. Intentional deviations and known small gaps (not bugs)

The list dates from the cleanup of 9 October 2026. Checked against the code on 14 December 2026: all six still hold (the
subtitle line has three system sentences, `SubtitleComposer.catalog`, and none for a first night; the detail pages now
exist, and their inputs are as listed).

- **Night source:** `AppleNightlyReader` implements `WhoopReading` / `WhoopBackfillReading` directly, so settlement, backfill
  and the engine service do not distinguish the sources (the WHOOP path is unchanged, bit for bit); the night source is
  computed when needed and never stored (R-P7-I10). Someone with Apple history who then connects WHOOP is not switched
  automatically (intended): the source is changed in Settings.
- **The readiness explanation for Apple users:** "yesterday's load" is active energy in kilocalories (shown without a unit,
  against the person's own range); the unit was to be added when the UI was finalized.
- **With no settlement yet**, the subtitle reuses the "waiting for this morning's data" sentence; there is no copy of its own
  for the first night (a UI decision).
- **The notification landing cards lack the measure rows of mock-ups p7 / p8** (the weekly digest's "98 bpm" + a small chart
  of four Sundays + "92 on Sep 14"; the load alert's "61 bpm" + seven nights + "usual 50–56"): `NotificationLanding` carries
  no measure, so the week or cycle number has to be derived from the notification id (`weekly.<n>` / `acute.<cycleID>`) and
  `InsightsPort.weeklyDigest` / `series` / `report` read with it (the research map map-ports-coverage, section 6, and
  critique P11's `LandingMeasure`; the digest's window is in fact 8 weeks, not the mock-up's 3). Section 4 of the
  implementation plan does not list this pure function, and whether to build it is the owner's call; if built, it goes in
  `Sources/AppPresentation/Readouts/` with tests, and the cards' initializers stay as they are.
- **Chart inputs production does not fill** (found in the 9 October 2026 cleanup, when the detail layer had no views; the
  detail pages exist since product v3, `App/Home/Detail/`, and these inputs are still unfilled; none affects the scene or
  the notifications): production's `SeriesInputs` (`SeriesInputsAssembler`) does not fill `activityEquivalents`,
  `userTagged`, `reproductivePauses`, `experimentLocks` or `appleDeviceChanges`, so charts lack those annotations;
  `vo2SampleSD` is the constant 1.2, not the person's own SD; `DataNoteKind.vo2HeatExcluded` and
  `.zeroStepHeartRateUnavailable` have no producer; the SpO₂ chart's band still uses Insights' own lagged MAD rule, not
  the T11 engine's auxiliary baseline.
- **Pitfalls of the replay CLI:** `--preset smoke --output docs/replay-results.md` writes into the frozen section 22,
  `--preset rf3 --output` overwrites the frozen section 15, and `--acute-grid` treats `--preset holdout` as full. For
  official numbers use only the command written at the head of each section.
