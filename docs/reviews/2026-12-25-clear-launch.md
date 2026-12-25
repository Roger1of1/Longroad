# Clear first minute, lane G: launch

Dated 25 December 2026 in UTC (the evening of 24 December in Seattle). Branch `claude/clear-launch`, cut from `claude/clear-first-minute` at
`2c1519f0`. The specification is the [plan](../plans/2026-12-24-clear-first-minute.md), section 6.7, with 3.10 and 3.11 over the sections before them (D-UI-25).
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
- **Next:** the last merge of `claude/clear-first-minute`, the checks and a hostile read of everything.

## Decisions

- **Which build a text is about.** The App Store text, its review notes and its screenshots are about Release. The tester guide, the shot list, the launch kit and
  the public test are about the Beta. The support page serves both, so it names a build where they differ.
- **No text quotes the focus button.** "Start focus" may become "Focus 40 min" (plan 3.10 (i)).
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
- **Who made it** is said with the AI tools in the sentence: Google's policy for its generated pictures forbids passing them off as made by people alone
  (`Widget/DrawnFigure/PROVENANCE.md`, "To decide", item 2). The illustrator's agreement is settled since 5 December 2026 and is not a question here; the store
  document's old line that it "must be signed first" is corrected, and so is its claim that About names the illustrator (it does not).
- **The public test's texts are written for the Beta,** apart from the App Store build's: other Home, no purchases, the moving widget named openly in the review notes.
- **"A recent cardio fitness reading"** in the checklists and the store document, with both numbers of days: lane B builds the rule for when there is a body age as AgeEngine 3.7.1 (28 days)
  and the new formula, with its 90 days, as 3.8.0. The texts for strangers name no number of days.
- **The kit's Chinese** is the one-sentence pitch, one post and the short answers. English first (Roger, the night of 24 December).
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

## Checks

| Command | Result |
|---|---|
| `python3 tools/repo-check/repo_check.py`, after part 1 | conflicts 0, secrets 0, large 0, index 0; the only broken links that are mine are the four to the documents of parts 2 and 4 |
| Apple's field limits, counted by script | promotional text 163 of 170 characters, description 2,797 of 4,000, keywords 90 of 100 bytes, review notes 3,625 of 4,000 bytes (3,829 with the optional paragraph) |
| `support.html` parsed, every tag closed | yes |
| the shot list, by script: words in each caption, characters in each Chinese caption, spoken words for each second, width in the app's font at 60 px | at most 7 words, 10 characters, 3 words a second; one caption takes two lines |
| the launch kit, by script | posts 89 and 87 words, the Chinese post 161 characters, the spoken pitch 78 words (30 seconds at 2.6 words a second), answers at most 41 words |
| the public test's texts, by script | description 1,209 characters, What to Test 911, review notes 3,060 of 4,000 (plain ASCII) |
| Apple's limits and review rules, read on developer.apple.com on 25 December 2026 (UTC) | as the page says; what Apple does not state is marked "not verified" there |

## For the Mac round and the phone

- Item 84 of the field checklist is the phone's pass over the whole of D-UI-25. Every quoted sentence in it must match the screen word for word; if a lane
  changed a word, change the texts of this lane with it.
