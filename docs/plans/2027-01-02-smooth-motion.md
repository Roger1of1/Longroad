# The widget's film at thirty pictures a second

Roger on 2 January 2027 at 00:50 (Seattle time, as all times here), two minutes after the yes to the film that is in the package now: "就是动作搞这么僵硬诡异有点不像你的风格，
我以为会完全丝滑仿真像真的动漫一样" (the movement is stiff and uncanny, which is not like you; I thought it would be silky and lifelike, like real anime). So what the person does
(D-UI-36) has its yes, and how they move has not. This paper says why it is stiff, what the next film is made of, and how a widget can show it.

Two lanes work on it, `claude/widget-film-takes` (the takes) and `claude/widget-film` (the film); the experiment of section 3 is in the Internal build. **Nothing of it goes into the
fonts before Roger has seen the film as a video and said yes, and no new take is generated before a yes to a stated sum.**

## 1. Why it is stiff

1. **Ten pictures a second.** The loops of walking are drawn at thirty, the takes of December at 24, and the widget shows ten of them.
2. **Put together from parts.** Some acts use only the head and the far arm of a take, laid on a body that was there already (the waves), some were bent out of old drawings by script
   (the breath of air, the cane, the hands on the knees, the hand at the waist, the ways into the runs). One part moves, the rest is a picture standing still.
3. The takes themselves are good: 29 of them, whole bodies, 4 s each (`claude/living-actions`).

## 2. What the next film is made of

- **Only what is drawn whole:** the loops and ways at thirty a second (walk, run, stop, set off, sit down, get up) and the takes at thirty: the wave out walking, the child's jump, the
  grown-up's dance, the older man's bow, both stretches after getting up, laughing, "enough", yawning, nodding off.
- **Out, until a whole take of it exists:** hands on the knees, a hand at the waist, the breath of sea air, leaning on the cane, the waves standing and seated, falling asleep and waking
  up as they were put together. Eighteen takes would bring them back whole (at most $12, asked of Roger on 2 January at 01:25); their words and their order lie ready: [whole-acts-2027-01-02](../specs/ui-mocks/whole-acts-2027-01-02/README.md).
- **Fewer acts, all of them silky, rather than more of them.** The scenes, their causes and the rules of D-UI-36 stay.
- **The clock of the table stays in tenths** (parts, rests, answers, moments), and every tenth has three pictures of the person and three places of the ground. The engine's rules for
  entries, fingers and the day's moments do not change.

## 3. How a widget can show it

A widget runs no code; what moves in it is a text that the system itself writes anew, in a font whose letters are pictures (docs/handoffs/widget-animation.md). Until now that text is a
timer, which changes once a second.

| way | texts in an entry for the person and the ground | what is known |
| --- | --- | --- |
| today: 20 lanes each, ten pictures a second | 120 | in the package of 2 January; no phone has shown it yet |
| lanes of their own, thirty a second: 60 timers, each open for a thirtieth of every other second | 120 for the person alone, 180 and more with the ground | the loops of 1970.2 ran like that on Roger's phone in November: "一直在走，清晰度也好得多" |
| **one text that counts hundredths of a second**, whose font reads them | **2** | not known; the experiment below |

**One text.** Since iOS 18 a text can show a stopwatch or a duration with hundredths ("412:07:38.46"), and Apple names widgets among the places where such a text goes on by itself
([TimeDataSource](https://developer.apple.com/documentation/swiftui/timedatasource), [Stopwatch](https://developer.apple.com/documentation/swiftui/systemformatstyle/stopwatch)). How often
it is drawn there Apple does not say. If it is thirty times a second, a font that reads two digits more is the whole film: no lanes, no shutters, nothing to flicker, one tile of memory
instead of forty, a tiny archive, and so a quicker answer to a finger.

**The experiment** (`Widget/DrawnFigure/TextRates.swift`, the pick `try.rates`, Internal build alone). Eight self-changing texts stand in the place of the picture. The simulator's check films
them for eight seconds and says how many different pictures a second each line shows and its longest time without a new one. It fails nothing. In the report: the line `RATES`, and
`recording-rates.png`, two dozen pictures in a row.

| line | what it answers |
| --- | --- |
| stopwatch in hundredths, in thirtieths, in tenths; duration in hundredths (digits) | is a widget's text drawn more than once a second, and how often; do the digits go on evenly |
| stopwatch and duration in the font of the shutters | does a font get the digits and the colons of several fields together (then only the last pair of digits is a square, and what stands before a colon is blank); the stopwatch marks its fields, the duration is a plain string |
| ten timers in one text, a tenth apart | does the system keep the time of each of them, or only of the first |
| one timer | the control: once a second |

What an open copy of SwiftUI says ([OpenSwiftUI](https://github.com/OpenSwiftUIProject/OpenSwiftUI), audited against 6.5.4; not Apple's word): a text has three paces, a minute, a second and
**a thirtieth of a second** for everything finer, and a widget's text is no exception. But it adds up to a thirtieth of a second **at random** to the time it shows, so that the last digits look
busy. For a film that would be a picture too early now and then. Therefore the line in thirtieths: asked for at its own steps, the text has the least of it. On the sheet the digits of two
neighbouring pictures say how even it is.

How to read it: 25 or more a second for a line in squares, with the squares in the place of the seconds and the hundredths: the one text is worth building. Once a second: the way is closed, and it is the lanes of
their own.

**A phone decides, not the simulator.** A widget that stands still is the worst fault this one has had. So the one text comes onto a phone beside the widget that is proven, in one build, for Roger to
compare, and the public link gets only what has run there.

## 4. What it may cost

- Pictures: about 1,000 an age. A picture of the grown-up is 8.9 KB, and 12.1 KB in the font, which holds it as text inside an SVG; the table `sbix`, in which the emoji are, holds the
  picture itself. With each picture stored once that is 25 to 35 MB for three people, and the ground.
- Memory of the widget's process: 30 MB at the most, as the system has it; the budgets for an entry (section 6 of [the film's plan](2027-01-01-widget-film.md)) stay for the lanes.
- Bytes of all fonts: 45 MB at the most, as before.

## 5. The order

1. The film as a video, for Roger's eyes: first half a minute of the child, then all three ages.
2. The Mac's next check says what the experiment says.
3. With Roger's yes: fonts and engine, the simulator's check, and then the phone.
