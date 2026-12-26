# Hand-over: the coast and the pages

Lead branch `claude/coast-and-pages`, cut from `claude/clear-first-minute` at `5d9c5b53`. The specification: [plans/2026-12-25-coast-and-pages.md](../plans/2026-12-25-coast-and-pages.md). The lanes'
own notes: `coast-scene.md`, `coast-pages.md` (each on its lane until joined).

## State

25 December 2026, about 19:20 Seattle. **Roger said yes at about 19:12:** "海边和新页面放进 app" (D-UI-27 the coast with its AI-made bay, D-UI-28 the pages). Both lanes are being built
(`claude/coast-scene`, `claude/coast-pages`); they join here, are reviewed and checked, and then go into `claude/clear-first-minute`, whose head is `5d9c5b53` until then.

**19:16, two corrections from him** (D-UI-28, D-UI-29): the pages open in plain words, with every scientific number behind one closed row; and Home stays as clear as it was, without the three choices, the row of cells and the
answers in the headline. A third lane, `claude/coast-home`, does the second (the plan's section 8).

**The words are final since about 19:40** (the plan's 4.5, read twice by first-time readers); the four road tiles became one road that steepens (3.4).

**Left for the lead at the join:**

- Done, 20:35: the widget's line after a touch on a day of low recovery is the page's headline ("Your body needs more rest"), without a per cent; its lengths of time read "5h 50m". The words live in `WidgetFacts+Copy.swift`, not in
  the catalogue: a test holds the two equal after the join (`WidgetOneNameTests`).
- Lengths of time in English "5h 50m" everywhere else (`scene.answer.duration…`), with the Watch's fitted widths; the pages lane does it last.
- The papers that quote the old words: the launch papers, the methods page, `docs/release/`.
- **No Beta from `5d9c5b53`:** it shows the Home that Roger has taken back.

## What other agents' branches hold that the app does not (checked on GitHub, 25 December 2026, about 18:46 Seattle)

Roger, 25 December: "不要把我以前其他 agent 更新的全都忽略了". Every branch on the remote was listed, the `codex/` one included, and read against the work branch.

| branch | what is in it | in the app? |
| --- | --- | --- |
| `codex/recommended-coastal-walk` (`a07aa0f2`, 14 December) | the three v4 characters; the coast that moves with the steps; MOTION.md, what a person does with whom at which moment | The characters, yes. The coast, no: put off by our own answer of 16 December, which Roger was never plainly told. Now being built, with Roger's yes. MOTION.md: "use the walk for travel and reserve the stop for a cue" is taken with it; the gestures with a cause (one visible response per glance) wait for the character round |
| `claude/relaxed-curie-o7ykir` (`f8ed5236`, 14 and 15 December) | a clean-up: unused code and the tour's wash masks out, guides into English, facts in CLAUDE.md, repairs to tools; 14 commits, with a Mac result at `cac87d7a` | No. Nothing a user sees. The main line's to take; it was expected there (`docs/progress.md`, "Expected later") |
| `claude/pricing-storekit` (`2559bc9b`) | the paywall and the three prices | No, on purpose: not before launch (CLAUDE.md, "Pricing baseline") |
| `claude/ground-contact` (`019261a1`, 3 December) | feet on the ground on slopes | Done another way since (SceneRendering 3.32.0 and `815cc6e3`); not needed |
| `claude/aesthetic-figure-wip`, `claude/aesthetic-picture-wip` (10 November) | safety copies of two lanes under way | The finished lanes were merged (SceneRendering 3.19.0 and 3.20.0) |
| `claude/old-redesign` (`75edd2d4`) | an older man before v4 | Superseded by v4 |
| `claude/v4-motion`, `claude/v4-integration` | the v4 clips and their way into the app | Yes. The stops and starts at 30 drawings a second exist only on `claude/v4-motion` (the app has every second one) |
| `claude/drawn-frames-gen`, `-next`, `-r9`, `claude/v3-frames-*`, `claude/v3-figure-frames*` | earlier rounds of the drawn figure and the tools that made them | Superseded; kept as the record of how the drawings were made |
| `claude/source-clips-transfer` | the paid source clips, for Roger's own disk | Not for the app |
| `claude/clear-*` | the lanes of the clear first minute | Yes, all joined in `claude/clear-first-minute` |

## Papers corrected with Roger's yes

Each said that he walks in place over a still picture, and now says what holds: `docs/handoffs/v4-integration.md` (section 2, "In place, no scrolling road", and the first of the "Choices made without Roger"), `docs/progress.md` (the v4
entry's choices), `docs/specs/ui-design-decisions.md` (D-UI-16, item 2, "it walks in place at its spot on the hill"), `docs/specs/notebook-motion.md` (parallax "Not in the language").
[The smooth player's research](../research/2026-11-01-smooth-player-research.md) had already found it: "On Home a planted foot slides backwards at about 78 pt/s … It is the biggest unnatural".
