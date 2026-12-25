# Clear first minute, lane G: launch

Dated 25 December 2026 in UTC (the evening of 24 December in Seattle). Branch `claude/clear-launch`, cut from `claude/clear-first-minute` at
`2c1519f0`. The specification is the [plan](../plans/2026-12-24-clear-first-minute.md), section 6.7, with 3.10 to 3.12 over the sections before them (D-UI-25).
Documents only: no Swift, no build. The texts describe the app **after the other lanes are merged**; they merge together with them.

## What this lane builds

1. The texts strangers and reviewers read, brought to the app as it is after the other lanes: the App Store submission texts, the README, the
   support page, the tester guide, the field checklist, and any other living document that states what is no longer true.
2. `docs/release/launch-shot-list.md`: three vertical videos and a loop, shot by shot.
3. `docs/release/launch-kit.md`: what to say, post and print, and ten honest answers.
4. `docs/release/public-test.md`: a public TestFlight link, as a proposal and a hand-over to the main line.

## State

- **Done:** part 1.
  - [app-store-submission.md](../release/app-store-submission.md), sections 3 (promotional text, description, keywords), 4 (what each screenshot shows), 5 (review
    notes), 8 item 14 and 9 (dated corrections). It describes the App Store build, which keeps the classic Home, Notes and the painted widget.
  - `docs/privacy-site/support.html`, English and a short Chinese part. One page for the App Store build and the TestFlight build.
  - `README.md`, the introduction, the table "What it does" and one design principle.
  - [pilot-tester-guide.md](../release/pilot-tester-guide.md), rewritten, English first.
  - [field-validation.md](../field-validation.md): items 14, 18, 46, 49, 52, 55, 57 to 69 (a sentence), 68 and 83 where they had become false; new item 84, the
    clear first minute on a phone.
  - [ui-scene-elements.md](../specs/ui-scene-elements.md) (a dated note and three places), [notebook-motion.md](../specs/notebook-motion.md) (two places),
    [drawn-ages.md](../handoffs/drawn-ages.md) (one line), the weekly question of the [pilot plan](../plans/2026-11-03-testflight-pilot.md).
- **Done:** part 2, [launch-shot-list.md](../release/launch-shot-list.md).
- **Done:** part 3, [launch-kit.md](../release/launch-kit.md).
- **Done:** part 4, [public-test.md](../release/public-test.md). A proposal: the owner has not said yes, and nothing was uploaded or created.
- **Done:** round three of the plan (3.12) in all of them: the widget's first tap answers and the next one opens the app, "Touch the road", the waiting sample, the
  focus session, the card "Last night", the five faces. The second video is rewritten for the widget's new rule.
- **Done:** the hostile read, as an App Review person and as a student who skims (below).
- **Next:** nothing in this lane. The texts wait for the other lanes; item 84 of the field checklist is where they are compared with the screens.

## Decisions

- **Which build a text is about.** The App Store text, its review notes and its screenshots are about Release. The tester guide, the shot list, the launch kit and
  the public test are about the Beta. The support page serves both, so it names a build where they differ.
- **No text quotes the focus button.** "Start focus" may become "Focus 40 min" (plan 3.10 (i)). (It did, on 25 December. Its minutes change with the day, so the texts still name none.)
- **"The person", never "he" in a text for strangers.** Women use the app. The internal checklists that say "him" stay.
- **The tester guide speaks as "I"** and names nobody. The repository is public.
- **A tester's note on what TestFlight shows.** Apple shows the developer crash reports, sessions and feedback, so "nothing leaves the phone" is said of the app only.
- **The videos' order.** The plan's single list (widget, sample, touches, body age) became three videos with one idea each. The sample day goes first: it explains
  the picture in nine seconds and shows no personal number.
- **A finger on the screen needs a second iPhone.** The first shot of each video shows a finger, and a phone cannot film itself being touched. The list says which
  shots, for how long nothing else needs it, and what to do without one.
- **The sample's hill and sky answer only after "Look around first" on a fresh install.** Settings > "How it works" has the three choices and "Close" (lane C's
  `SceneSampleChrome`, its table of modes). So the video with those touches is filmed on the borrowed phone.
- **The end card shows no screen of the app,** so no number of anyone's stands on it.
- **Who made it** is said with the AI tools in the sentence: an image service's policy forbids passing its pictures off as made by people alone
  (`Widget/DrawnFigure/PROVENANCE.md`, "To decide", item 2). The illustrator's agreement is settled since 5 December 2026 and is not a question here; the store
  document's old line that it "must be signed first" is corrected, and so is its claim that About names the illustrator (it does not).
- **The public test's texts are written for the Beta,** apart from the App Store build's: other Home, no purchases, the moving widget named openly in the review notes.
- **"A recent cardio fitness reading"** in the checklists and the store document, with both numbers of days: lane B builds the rule for when there is a body age as AgeEngine 3.7.1 (28 days)
  and the new formula, with its 90 days, as 3.8.0. The texts for strangers name no number of days.
- **The kit's Chinese** is the one-sentence pitch, one post and the short answers. English first (Roger, the night of 24 December).
- **The widget video is filmed from about 11 AM.** Before that its line may already be the reason for the person's look (3.12 (a)), and the first tap would answer with
  the day's line.
- **The running club's post asks "Is this week wearing you out?"**, not "Easy day or not?": the app does not say yet whether to run, and the hill is the week.
- **"Your number may say older"** stands in the kit as a warning for the owner, with the simulation's shares: of men of 25 about two in three read at least a year older,
  one in five 5 or more. Fitness is the biggest reason in 88 of 100 of them.

## Left as it is, and why

- History and research: `docs/history`, `docs/research`, `docs/reviews`, `docs/artifacts`, dated plans, dated entries of living documents, the
  specification (the lanes that change behaviour amend it) and the Chinese checks from September and October that are still true.
- "Notebook" where it is the name of code or of the design system: "Field Notebook", `NotebookMotion`, `SceneNotebookHandle`, "the Notebook's handle" in
  [drawn-home.md](../handoffs/drawn-home.md) and [the plan of 24 November](../handoffs/2026-11-24-ui-plan.md).
- `docs/handoffs/widget-animation.md`: the widget lane changes that part of the app and its handoff.
- `docs/architecture.md`: other lanes are in it.
- For the lead, who alone edits them: `docs/README.md` (new rows for the three documents of parts 2 to 4; the tester guide is "English first" now),
  `docs/progress.md`, `CLAUDE.md`.

## The hostile read

As an App Review person:

- Would object to nothing in the store texts and the review notes that the code or the plan contradicts. Open risks, named in [public-test.md](../release/public-test.md): the
  moving widget has never been reviewed (2.5.1, 2.4.2); body age is one number whose uncertainty stands only in Methods (1.4.1); and the binary holds the Internal build's
  second night source, unreachable (2.5.19; the store document's optional paragraph says so, the owner's to take or leave).
- Found and corrected on the way: the claim that About names the illustrator (it does not); "90 days" for the fitness reading, true only with AgeEngine 3.8.0; a sentence that
  the sample "tells you why"; "you look old" without a condition.

As a student who skims:

- The first line of every text says what it is and that it needs an Apple Watch worn to sleep. "You look old" is said only of a short or rough night.
- Corrected: "Get outside for a brisk walk or run" is a sentence of the weekly summary, never the day's; "below what is typical" was wrong for a heart rate, where lower is better;
  "Touch the hill" on a day without one.

## Sentences for the owner

1. **A public link, yes or no, by Monday 28 December.** Recommended: yes, for at most 200 people with iOS 26 or later. The texts and steps are in
   [public-test.md](../release/public-test.md). **Answered on 25 December: yes.**
2. **The privacy policy** (in the app, `docs/privacy-policy.md`, the hosted page) speaks of the 14-day trial and the one-time purchase, which the TestFlight build does not have, and says
   nothing of what TestFlight shows a developer. A paragraph "Test versions." is proposed in public-test.md, English and Chinese (taken on 25 December, in all three places). The Chinese policy says 精神预报, the app will say 精力.
   Its address contains the account's name.
3. **The README's last line** says "This repository is private." GitHub shows it as public.
4. **The store subtitle:** "Your day, drawn as a hillside" stands; "Your body today in one picture" (30 characters) is what the app says now.
5. **Two sentences of the kit:** "The App Store version is planned as a paid app; no price is announced", and "One independent developer".
6. **A second iPhone** for one day of filming. Without one, the finger is a dot added in the edit.

## What others must know

- **Before a public link:** the terms of one image service are not in the rights section of `Widget/DrawnFigure/PROVENANCE.md` yet ([progress.md](../progress.md), "Owner to-dos", item 17).
- **The widget lane and the main line:** if App Review objects to the moving widget, a Beta without it should be possible within a day.
- **Lane B:** Methods must keep its section on uncertainty. The README, the review notes and public-test.md send people there.
- **If AgeEngine 3.8.0 is ever taken back** (Roger said yes to it on 25 December), these sentences change: in the kit the answer "Why is my body age older than I am?", the note for students (its shares) and point 5
  of "To confirm"; in public-test.md the body-age line of the review notes ("typical people of the same age and sex"); in the shot list the second spoken line of Video 3
  ("typical people my age"). The rule for when there is a number stays (3.7.1).
- **Whoever changes a word** on the first screen, Home, Details, body age or the widget: the shot list, item 84, the tester guide and public-test.md quote them.
- **The lead:** three new rows in `docs/README.md` (launch-shot-list.md, launch-kit.md, public-test.md), and the tester guide is "English first" there now.

## Checks

| Command | Result |
|---|---|
| `python3 tools/repo-check/repo_check.py`, at the end | conflicts 0, secrets 0, large 0, python39 0, index 0; links 183 and exit code 1, because this checkout leaves folders out: by script against the repository's own list of files, all 183 targets exist |
| `python3 tools/strings.py check` | clean |
| every sentence quoted from the app in the shot list, the kit, the tester guide, public-test.md and the support page, looked up in the plan by script | all there but the two answers with an example time |
| Apple's field limits, counted by script | promotional text 163 of 170 characters, description 2,797 of 4,000, keywords 90 of 100 bytes, review notes 3,625 of 4,000 bytes (3,829 with the optional paragraph) |
| `support.html` parsed, every tag closed | yes |
| the shot list, by script: words in each caption, characters in each Chinese caption, spoken words for each second, width in the app's font at 60 px | at most 7 words, 10 characters, 3 words a second; one caption takes two lines |
| the launch kit, by script | posts 89 and 89 words, the Chinese post 161 characters, the spoken pitch 78 words (30 seconds at 2.6 words a second), answers at most 41 words |
| the public test's texts, by script | description 1,209 characters, What to Test 949, review notes 3,150 of 4,000 (plain ASCII) |
| Apple's limits and review rules, read on developer.apple.com on 25 December 2026 (UTC) | as the page says; what Apple does not state is marked "not verified" there |

## For the Mac round and the phone

- Item 84 of the field checklist is the phone's pass over the whole of D-UI-25. Every quoted sentence in it must match the screen word for word; if a lane
  changed a word, change the texts of this lane with it.
- The widget's first tap: does the line change within a second on Roger's phone? Video 2 begins with it.
- Nothing of this lane was seen on a phone. No Swift was changed and nothing was built.
