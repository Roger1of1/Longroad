# Hand-over: Home as clear as it was, and one touch opens the page

Lane `claude/coast-home`, cut from `claude/coast-and-pages` at `b00c31c3` on 25 December 2026 (Seattle). Specification:
[the plan](../plans/2026-12-25-coast-and-pages.md), section 8. What it takes back in part is the plan of 24 December
([clear-first-minute](../plans/2026-12-24-clear-first-minute.md), 3.1 to 3.4 and 3.10 to 3.14). The work around it is
[coast-and-pages.md](coast-and-pages.md).

## What this lane builds

The owner, 25 December 2026, 19:16 in Seattle: "主页那个 rested usual workout 这几个按键不需要，就是主页要保持清晰，像原来的一样，只是说你点进那些解释要易读一点". The
scene Home (the Internal, Beta and Debug builds) is again the date, the day's sentence, the picture, the grabber and two buttons, as it
was at `e3243a37`; one touch on the road, the sky or the person opens the page that explains it.

1. Home itself: the foot card without the row of cells, nothing under the headline, a touch opens the page, one quiet caption under the
   grabber until the picture has been touched once.
2. The sample day: one day, no choices on the first screen and on Home; its pages open from the first screen too.
3. What nothing uses any more goes, with its strings and tests.
4. The widget's link opens the part's page.
5. VoiceOver's three actions on the picture; the UI tests of the new behaviour.
6. The papers that told of cells, of a second touch or of three choices.

## State

- Done: nothing yet; this note.
- Next: 1, Home itself.
- Open: nothing yet.

## Decisions

Anything chosen here that the plan does not say.

## Checks

| check | result |
| --- | --- |
| none yet | |

## For the Mac round and the phone

Nothing yet.
