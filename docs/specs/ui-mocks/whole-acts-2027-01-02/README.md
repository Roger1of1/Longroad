# Eighteen whole acts for the widget's film (a proposal, 2 January 2027, Seattle)

**Nothing of it has been generated, and nothing is before Roger says yes to the sum** (Roger, 1 January 2027: "先不花钱，你把想法写出来，再找我批准"). Asked on 2 January at 01:25: eighteen takes at $0.40, $7.20 together, **at most $12** with second takes. This folder is what a yes needs in order to begin at once:
the words, the order, the keys and what a take has to show.

Why: the widget's film has acts that were put together from a head and an arm on a body that was there already, or bent out of old drawings, and Roger sees it ("僵硬诡异"). The plan: [2027-01-02-smooth-motion.md](../../../plans/2027-01-02-smooth-motion.md). What each act means, and when the person does it: [2027-01-01-acts-by-reason.md](../../../plans/2027-01-01-acts-by-reason.md) (D-UI-36).

## The takes, in the order in which they are worth making

`tools/shots.py` holds the words and prints this list with keys and seeds; `prompts/` is what it writes.

| Takes | For | It has to show |
| --- | --- | --- |
| `child-wave-stand`, `middle-wave-stand`, `old-wave-stand` | a finger on somebody who stands | the face from the front, the whole body in it, the forearm swinging three times; the older man's near hand never leaves the cane |
| `child-wave-seat`, `middle-wave-seat`, `old-wave-seat` | a finger on somebody seated | the same; the seat and the shoes stay |
| `child-wake`, `middle-wake`, `old-wake`, and `old-asleep` before it | the morning, and bedtime | the head up in two soft steps, the eyes late; the child rubs an eye, the grown-up rolls the shoulders, the older man pushes the glasses up |
| `child-knees`, `middle-knees` | the end of a run, and of a hard workout | two breaths in the back and the shoulders, never in the belly; up over the hands |
| `middle-waist` | after the knees, and after getting up | relief, one hand, the coat stays closed |
| `old-yawn-2`, `old-deep-breath`, `old-cane-rest` | a low day; a good day out walking; a long walk | the near hand on the crook from the first picture to the last (in December's yawn the cane stands alone for a while) |
| `child-dash`, `middle-jog` | the child's joy, the grown-up's fresh day | **only if the free ways in and out of the drawn run look patched:** the model is weak at legs |

- **A second take** is made only where the first one fails at what the table asks for, with the words changed to say what went wrong; there is money for twelve.
- Falling asleep for the child and the grown-up is in December's `nod-off` takes already.

## The keys

- `<age>-stand`, `<age>-seat`, `<age>-walk`: December's (`claude/living-actions`, `docs/specs/ui-mocks/living-actions-2026-12-26/keys/`), 720 by 1280, flat blue.
- `asleep.child`, `asleep.middle`: the picture of December's raw takes `child-nod-off-1`, `middle-nod-off-1` in which the head is lowest, the very one the film sleeps in. `asleep.old`: the last picture of `old-asleep-1`; so that take comes first, with no last key.

## How to run it, with a yes

In a session whose environment has the key for the service (this one has not, and the key is never written anywhere): put the keys into `keys/`, then, one line of `shots.py` after the other,

```sh
python3 tools/veo.py NAME keys/FIRST.png keys/LAST.png prompts/NAME.txt prompts/AGE-neg.txt SEED --limit 12.00
```

`veo.py` counts what `clips/log.jsonl` says was spent, refuses to go over the limit, and writes its record before it fetches the clip. Look at every take large before the next age is begun: first the three standing waves, for they show whether the words work. Commit takes and log to the branch of the raw takes, not into the app.

Then the film shows them to Roger as a video, and only with that yes they go into the fonts.
