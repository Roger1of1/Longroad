# Clear first minute, lane D: the first launch

Lane D of [the plan](../plans/2026-12-24-clear-first-minute.md) (D-UI-25), on branch `claude/clear-first-launch`, cut from `claude/clear-first-minute` at
`42d8f9a7`. Begun just after midnight on 25 December 2026 in Seattle. Every check here ran on Linux; how anything looks, feels or sounds on a phone waits
for the Mac round and is listed at the end.

## What this lane builds

- Plan 3.1 with 3.10 (f) and 3.11: in the builds that draw the scene Home, a fresh install opens on a painted sample day with three choices (Rested, Usual,
  Worn out) in place of the six-page tour. Health is asked only after "Use my data"; "Look around first" asks for nothing, that day and at every later launch.
- Plan 3.2: until the person's own first picture exists, the sample day stands where the blank grid page stood, with one honest line about where the
  person's own day is.
- Plan 3.9, first row: "How it works" in Settings opens the same page again, with "Close".
- The three sample days as data (`Sources/AppPresentation/Example/`), and the pure mapping of the status line (`SampleStatus`).
- The public (Release) build and a Debug build on the classic Home keep their present first run.

## State

- **Done:** this note.
- **Next, in order:** the three sample days with their test per day; `SampleStatus`; `HealthChoice` and the one way to start reading Health; the sample
  page itself; the Health page behind "Use my data"; "What do I need?"; the row in Settings; the launch arguments and UI tests for each state.
- **Open:** nothing yet.

## Decisions

Chosen here because the plan does not say.

## Checks

| Commit | Command | Result |
|---|---|---|

## For the Mac round and the phone

Nothing yet.
