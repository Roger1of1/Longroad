# The widget's film: the engine

The Swift lane of [the plan of 1 January 2027](../plans/2027-01-01-widget-film.md) (D-UI-35): the widget that plays one long film for each age, always on the same twenty lanes, in entries that change only where nothing moves.
Branch `claude/widget-film-swift`. What the film shows is the film lane's ([widget-film.md](widget-film.md)). The engine before it: [living-widget.md](living-widget.md). Dates are Seattle time.

## State

**2 January 2027, 1:30 am. All eight steps are done: the widget plays from the film, plays the change of the person, gives less to a phone that does not draw it, the clips' engine is out of the repository, and the simulator's check watches the film in movies. The findings of a fresh review are worked in ("What the review found", below),
and the day's moments are there, a commit each ("The moments"): getting up, the owner's answer, the workout, the energy that drops. Everything has been played on the whole bake of 1 January too, which is the one in the repository.**

**The film is in the repository since Roger's yes** (2 January 2027, 00:48: "可以放进小组件", it may go into the widget): `Widget/DrawnFigure/drawn-film.json` and its 33 fonts (`LRFilm*.ttf`, `LRGround*.ttf`), in place of the clips' table and their 244. A build without them would show the painted widget with its words, and
`tools/check-release-harness.sh` fails every shipping build that has not got them.

Done:

1. **The table** (`DrawnFilm`, `DrawnFilm+Table`, `DrawnFilm+Problems` in `Sources/WidgetCore`): reads `drawn-film.json` as section 5 of the plan has it, and refuses a table that does not add up, with the reason in words. The tests read the example out of the plan itself, and play a film made up for
   them (`DrawnFilmMadeUp`: three ages, every channel, every answer at every place of the ground, every moment).
   **Its second round** (late the same evening, after the film lane had drawn the walk in): the ground takes up the one who comes, over eight or nine tenths, in a channel of its own (`arrive`); the one who stays behind has a list of steps, which has to be the ground's own; the shutter for what is seen once also stays open from one second on, or up
   to one; and the day's moments (`moments`) are stretches from a rest to a rest, read and refused like the answers.
   **Its third and fourth round** (the same night, after the film's first pages and its first version had been read cold): doors every three minutes at the most out walking and a stand every four where he sits; nobody wakes in the sleep's own film, `asleep` and `up` or `upShort` lead into it and out; the single pictures of the change of the
   person are whole ways (`walkOut`, `walkIn`, `comeUp`, `behind`), and a film takes the child or the grown-up over in the middle of a step (`arrive.film`). The reader holds every one of these lists against the ground and against the film that goes on with it.
2. **The lanes** (`DrawnFilmPlace`, `DrawnFilmLane`): a place in a film is a channel and the moment its first picture was due; the twenty lanes and their forty shutters follow from it, and the ground's are the same. The tests write every timer's text as the phone does, read it as the font does, and look at
   every millisecond: on time exactly two lanes show the picture that is due; with every timer up to a tenth of a second late, each change on its own, there is always somebody, in that picture or the one before it. Over the film's seam, over the full hour, to the last tenth of the lanes' hours, in every
   channel of every age.
3. **The day** (`DrawnFilmDay`, `DrawnFilmCourse`, `DrawnFilmWays`, `DrawnFilmLife`): what the day wants of him, by the rules of the engine in use; an entry for every change of it, at the next rest that stands for 0.7 s before and after it; his ways from one film to another through the rests both have, and through the moments in which
   he falls asleep and gets up; what an entry begins (an answer, a moment) is ended in the same timeline;
   a new timeline that goes on with the film, the place and the picture on the screen (`DrawnFilmRecord`); the next one asked for after two hours. The tests play two days of 24 stories made up by a die, the system late by minutes or hours and the app asking at any moment: no change can be seen, what the day
   wants is on the screen, no timeline has more than 800 timers and no entry more than 120, and at the end of every one he stands still.
4. **The touch** (`DrawnFilmTouch`): the new entry begins in the lead-in of the answer, in the same step and over the same ground; the answer's first picture comes 1.8 to 2.8 s after the finger (the older man's up to 3.3, his round is longer). In the middle of an act the film on the screen goes on to its end, and a second
   entry brings the answer. Tried from every third tenth of every film of the day at every age, and in 16 days of touches one after the other with the app asking in between.

5. **The view**:
   - the ground in the scene's picture (SceneRendering 3.48.0: `SceneLivingStand`, `SceneGroundStrip`, `SceneDrawnGround`): where he stands on every widget and road, the strip leaning with the road with its line under his soles, the colours that run on under it, and the order of the picture from back to front.
     Tested on all 14 sizes of widget and four roads; the pixel tests need a Mac and have not run;
   - what an entry shows (`DrawnFilmShown`): his lanes or one picture of him, the strip that lies still and its lanes, the strip of the light, the day's own picture under it all; and what a tester can pick (`DrawnFilmPick`);
   - **one pool of shadow** (SceneRendering 3.49.0, `SceneLivingShadow`): the same under everything he does, halfway between the walk's and the seat's, so that no entry that begins on a seat lays a wider one than the entry before it. Checked on the rig itself for every age, posture and road (`tools/figure-rig/app-probe/run.sh
     check-picture`); `export-widgets` writes the same pool for the film lane's preview;
   - the widget's own files (`Widget/DrawnFigure/DrawnFilm*.swift`): the lanes' view, the entry's, the timeline provider, the tester's line. Type-checked in the widget's four configurations against the stub SDKs, and held to the phone's laws by `WidgetPictureGuardTests`;
   - **the switch** (`19e057ae`, one commit, so that it can be reverted alone): the widget and the Internal build's touch test play from the film. The touch test's medium size is the drawn widget too, its ways of showing a look at the finger (`TouchKind`) are gone. "Widget clip (beta)" offers
     every film of every age and the layers that can be left out (the ground's movement, the coast, the strokes, the straight face). The release harness, the simulator's check and the guards ask for the film's table and fonts;
   - **the clips' engine is out** (the commit after it; whoever wants it back reverts that one first, then the switch): `DrawnFigureClips`, `Life`, `Looks`, `Minute`, `Pack`, `Programme`, `TesterPick`, `Timeline` and their views. Its table and fonts (`drawn-clips.json`, `LRDrawn*.ttf`) went out of `Widget/DrawnFigure/`
     when the film's bake took their place ([widget-film-fonts.md](widget-film-fonts.md), "Into the app").

6. **The ladder** (`DrawnFigureWeight`, `DrawnFigureReceipt` in SceneRendering): "The ladder" below. Tried on every kind of phone, one that draws all, two, one or none of the three, and one whose process ends now and then for another reason.

7. **The change of the person** (`DrawnFilmChange`; in SceneRendering 3.50.0 `SceneDrawnPerson`, `SceneDrawnPersonBox`): one entry in which one goes and another comes (the plan, 3.5). "The change of the person" below. The tests read its texts and shutters as a phone does, millisecond by millisecond, on time and late, for all six pairs; count its timers
   and its memory on every widget and road; and play days in which it happens, with timelines asked for in the middle of it.

8. **The simulator's check** watches the film (`tools/widget-sim-check`): "What the simulator's check looks at" below. The widget logs every entry it gives the system, and shows what a day seldom has on demand. The recorder, the reader and the judge are tested on Linux, on made-up movies; no real one has been read yet, because there is no Mac here.

9. **The day's moments** (D-UI-36), each a commit of its own: **getting up** (the hours of his night, `DrawnFigureDayClock`; the two ways of waking, `DrawnFilmWays.waking`; a finger in the morning wakes him);
   **the owner's answer** (`DrawnFilmCall`, `DrawnFilmDay.said`, `DrawnFilmLife.says`); **the workout that is over** (`DrawnFilmDay.calls`, `DrawnFilmCourse.called`, `DrawnFilmWays.turn(to:from:after:)`); **the energy that drops** (`SceneWidgetPersonDay.drops`, `DrawnFilmCall.isTooSoon`). "The moments" below.
   The made-up days (`DrawnFilmLifeTests.anyDay`) have all of them in them: no change seen, none played twice, none outside its time, and a workout or a drop with nothing in its way is played. Played once over 800 such stories (2 January 2027) they showed one fault, a yawn a tenth of a second before its own sky, which is mended;
   the stories that found something stay in the test, which has 32 of them now.
   **To take one out again:** the owner's answer, the workout and the drop go with their rows in the table's `moments` (for every age), and his page changes without them; nothing else has to be done. Getting up stays, for the reader refuses a film without `asleep` and `up`: nobody could sleep in it. When he gets up is three numbers in `DrawnFigureDayClock`.

**The tests play the baked film as soon as there is one:** the day, the touch and the change of the person run on the made-up film and on `Widget/DrawnFigure/drawn-film.json`, or on the table that `LONGROAD_DRAWN_FILM` names (`DrawnFilmBaked.swift`). On the whole bake of the same night (`4673c91b`, 23:34) all of it passes.

**What the review found** (2 January 2027, after midnight; a fresh reader of steps 1 to 7). Masks, dates, budgets and doors were sound. What was not has mostly to do with a system that is late, and that is where the stutter was seen. Done so far:

- **No cut before a quick answer** (finding 2). The new timeline is on the screen half a second to 1.7 s after the finger, and until then the old film goes on. The answer's film took over where he still walked or rested for 0.6 s, so after one touch in nine he had begun his next act already and was thrown back into the walk before it. Now it
  takes over only where the old film shows the same picture 1.6 s after the timeline was made and 1.8 s after the finger. "The touch, in short" has what that costs: a few tenths of a second more to wait.
- **What was due just then is taken along** (finding 8). An entry of the last timeline that is due within three seconds goes into the new one as it was, and what is new comes after it. So for three seconds both show the same, whichever is on the screen.
- **Three seconds for a late entry, wherever he sits or sleeps** (finding 3). It was one: with a later entry he had got up already when it sat him down again. The film that comes is entered three seconds before the end of a rest, at one that is long enough; and the day waits for a seat in the film on the screen in which he still rests for three
  seconds too, for without that the old film was the one that got up. Counted over the film lane's pages that is a median of 32 s to wait for a seat and not 28, and 3.0 s for every change into another film and not 0.7 for the worst. A stand is still a second and a half long, and the rest in which a moment of the day begins two seconds.

- **His evening after a touch** (finding 5). A touched timeline has 600 timers and not 480 (360 over a still ground), 360 of them kept for his evening as in every other, and no entry for other words alone. After a touch in the evening he had walked on through the night if the system came late; now whoever touches him after eight finds him
  asleep at two though no other timeline has come. (Before that the dusk has the room, and the next timeline is asked for after an hour.)
- **The next one stands there, however late the system is** (finding 6). Where the change of the person is an empty road for two seconds, the next person's picture is in that very entry, under one shutter that opens after them.
- **A new widget begins with a short timeline** (finding 1): "The ladder" below. And the one after a timeline that was not drawn comes in five minutes, not in two hours.
- **Before the first unlock after a restart** (finding 9) neither the store nor the widget's own files can be read, and a child may stand where the older man was. The next timeline is asked for after ten minutes then, not after thirty.

- **Nobody answers twice** (finding 4). An answer, a moment and a coming end in a rest of fifteen seconds and not three (`DrawnFilm.Answer.calmAtLeast`). The day's page takes over in the first second of it as before; if the system brings that entry late, he only rests on. After 3.8 s he had answered once more, and nobody had touched him.
  **A table of before the film lane's `6e2c14ec` is refused since then.**

All nine findings are worked in (the seventh was the film lane's).

What the film's bake brought, all in one commit: the table and its fonts in `Widget/DrawnFigure/`; the fonts in `UIAppFonts` of `App/Info.plist` and `Widget/Info.plist`, after the notebook's and in one order; and out of all three the clips' (`drawn-clips.json`, `LRDrawn*.ttf`).

What only a Mac or a phone can say: everything that is drawn. Nothing has been drawn yet.

## The pieces

| file | what it is |
| --- | --- |
| `DrawnFilm` | the table between the bake and the widget: ages, channels, parts, answers, moments, ground, passage |
| `DrawnFilm+Table` | how it is read |
| `DrawnFilm+Problems` | what does not add up in it, in words; empty for a film that can be played |
| `DrawnFilmPlace` | a place in a film, and the timers of its lanes |
| `DrawnFilmWays` | where an entry may change in the films of one age, and how he gets from one thing to the next |
| `DrawnFilmEntry` | an entry of the timeline: who, what plays, and the picture round him (`DrawnFilmLook`) |
| `DrawnFilmDay` | what the day wants at every moment: the app's pictures, his hours, the light, the words for VoiceOver |
| `DrawnFilmCourse` | his day from one moment on, entry after entry |
| `DrawnFilmCall` | something has happened in the owner's day: the moment he answers it with, and in what time; and what he has played already |
| `DrawnFilmChange` | one goes and another comes: who is where in which tenth of it, and what of the road a widget shows |
| `DrawnFilmTouch` | his answer to a finger: which one, and where the film of it is entered |
| `DrawnFilmLife` | the timeline and the record of it |
| `DrawnFilmShown` | what an entry puts on the screen: lanes or a character, the ground, the picture round him |
| `DrawnFilmPick` | what a tester has picked in the Internal build's Settings |
| `DrawnFilmView` (Widget) | the lanes, somebody under shutters of their own, and one text that is a picture |
| `DrawnFilmPicture` (Widget) | the table and the fonts of the bundle; him and the ground as the scene lays them |
| `DrawnFilmEntryView` (Widget) | the entry drawn: the scene in two layers, the touch beside it, the words for VoiceOver |
| `DrawnFilmTimelineProvider` (Widget) | what the system asks: the placeholder, a snapshot, the timeline |
| `DrawnFilmDiagnostic` (Widget, Internal only) | the tester's line: "▶ moving old.walk at 43.2 s · 120 timers · full color" |
| `DrawnFigureDay` | the hours of his day and the rule of a touch, as the film's table has them |
| `DrawnFigureMotion` | whether anything may move here at all, and why not |
| `WidgetTouch` | the last finger on him, kept for the next timeline |
| `DrawnFigureWidget` (Widget) | the widget itself, its gallery's words, the emergency stop |
| `DrawnFigureTouch` (Widget) | the control over him and the three pencil strokes |
| `DrawnFigureCoast` (Widget) | the coast behind him |
| `DrawnFigureRecords` (Widget) | what the widget keeps between two timelines: the film on the screen, the touch, the receipt |
| `DrawnFigureStopwatchLog`, `TouchTestWidget` (Widget, Internal only) | the log of what was drawn when, and the widget with the walking old man for a finger's test |

## The day, in short

- **A wish** (`DrawnFilmWish`) is what the day wants from a moment on: who, what he does (`walk`, `walkTired`, `seat`, `seatTired`, `sleep`, `run`), and the picture round him. It changes only at a picture of the app's, an hour of his day, a half hour of the twilights, or the end of the morning.
- **An entry** follows each change at the next rest of the film that plays. Until the next timeline every change gets one; after that, for a system that is late, only what he does and the fall of the night. Of the 800 timers as many are kept for that evening as is left of it, 360 at the most. Where a near change finds no room beside them
  the next timeline is asked for sooner, but never within the hour; and for a change within the hour, before any other timeline could come, nothing is kept: then he may sit through a night in which nobody asks.
- **How long a change waits for its door:** out walking three minutes at the most (a seat; six where the next one is too short for a late system), seated a few seconds, and for a stand, into a workout or for somebody else, four minutes more.
- **His night** is the owner's (`DrawnFigureDayClock`, since 2 January 2027; until then he got up at six). In the hour before the usual bedtime he sits with a heavy head (`seatTired`, on a good day too), and from then on he sleeps **until the picture of the new day is there**. Where nobody knows a bedtime these are the table's 22:00 and 23:00.
  If no new day comes he gets up by himself, **half an hour** later by the clock than the owner did last, **at seven** where the picture does not know when that was. A picture that is made before four in the morning is still of the last day and wakes nobody, and whoever gets up between two in the afternoon and four in the morning has told nothing of a morning.
  What the picture knows of the owner's hours (`SceneWidgetPersonDay`: the usual bedtime, when the day was settled, when the owner got up) is read out of the snapshot the widget has, also of one that has expired, and goes with the widget's timeline in memory; nothing new is stored. Whoever has the phone in hand in the last **two hours** before he would get up by himself
  is up as well: after a finger on him, after saying in the app how they feel, or with a widget just put on the Home Screen. The finger he answers with his eyes as at any hour of the night; when that is over he gets up and sets off. Earlier than that somebody is awake in the middle of the night, and he only opens his eyes.
  The three numbers (`later`, `byHimself`, `inHand`) were 120 minutes, nine o'clock and four hours for some hours. They are so short now because a widget that hardly moves beside an owner who is up and looks at it is what was wrong for a week: if the owner sleeps longer nobody sees him walk, and if the night's record is late he is up all the same, and whom it makes of him comes when it does.
- **Into sleep and out of it** he goes through the moments `asleep` and `up` or `upShort`. Somebody else who is due in the morning comes in the stand before he sets off.
- **What he does, by the picture:** a workout runs and a very low morning sits; until the body has recovered from a hard workout he sits with a heavy head (`seatTired`, on a good day too); a tired day walks and sits slowly; a picture that waits walks, a locked one sits; the first hour of a new widget walks whatever the hour.
- **Somebody of another age** comes at a stand, and nobody is woken for it: "The change of the person" below.
- **The ground's lanes are left out where nobody walks until the next entry.** An entry knows when the next one takes over (`DrawnFilmEntry.until`), so a seat on the way costs 60 timers and not 120. A change of the person takes a third of the 800, so in the hour in which it happens a third change of the day may have to wait for the next timeline.
- **An age that is not known never changes the person.** The day has none until a night is scored, from twenty hours after he got up, and all through a day without the watch. He stays who he was: the last picture that says it, else the person on the screen (the record, another build's too). Only where nobody was ever
  known is he the child, and where the trial has ended or everything was deleted. Nothing is said of the age of a person who is only kept. **Since SceneEngine 3.16.0 the picture itself says who he was last** (`SceneParameters.drawnFigureAge`, asked through `WidgetStoreAccess.figureAge`), as on Home; the widget's own record is asked only where
  the picture does not say it.

## The touch, in short

- **The numbers a phone will change** are the constants at the head of `DrawnFilmTouch`, in tenths of a second: `soonest` 18 (finger to the answer's first picture), `margin` 8 (the answer's entry to that picture), `goesOn` 16 (so long after the timeline is made the old film may still be on the screen, and has to show the same as the answer's),
  `walks` 6 and `rests` 3 (how long he still has to walk or rest where an entry that is due later takes over), `patience` 130 (for so long he may go on with what he is doing; only in a workout's run nobody is answered: the strokes have shown that he felt it).
- **How long a finger waits,** counted over every moment of the whole bake of 1 January: the middle one of all fingers 2.2 s (child), 2.1 (grown-up) and 2.4 (older man); nine of ten no more than 4.7, 4.5 and 5.8; the last ones 9.0, 9.2 and 10.5, at the start of a dash or of getting up slowly. Since then the film lane has shortened what lasts
  longest: by its own count 5.3 s at the most for the older man.
- **Which answer:** the rows and orders are `life.json`'s, as they were. Out of the walk the widget takes the answer whose ground lies where it lies now; if there is none, the nearest, and the ground changes its place while the system holds the picture. Out of a rest it takes only one over the same ground.
- **In a workout** he answers at a stand if one comes in good time, and not in the run.
- **In the morning a finger wakes him** ("His night", above). The last touch is kept for the answer anyway; the timelines after it read it too, and find him up.
- **A touched timeline** has at most 600 timers (360 over a still ground), his evening in it as in every other, no entry for other words alone, and asks for the next one after an hour.
- **Answered is what is on the screen.** If the app asks for a timeline before the answer has come, it is worked out again.

## A lane that is shut

Every lane of the film shows another picture each time it opens, and it takes that picture 0.9 s before, **while it is shut**. Only one build on a phone has ever done the same: 1975.2 (20 November 2026), whose sequences used each lane for other pictures every two seconds. It
flickered badly ("MVP闪的很严重"), and the explanation written down then ([history](../history/progress-2026-11-06-to-2026-11-20.md), "Every frame change was two timers meeting", the second point) is that a picture timer that is covered up whole is not drawn again and opens on what it
drew last, two seconds old. Every build since has kept to lanes whose font had only two neighbouring pictures, so nothing since has tried it again. For the film it would be a picture 1.9 s old beside the right one, ten times a second, in every act, in the older man's walk (whose round is not a whole second)
and in the ground; the plain walk of the child and of the grown-up, which repeats every second, would not show it. Found on 2 January 2027 by reading, before a phone had run the film.

**What is done against it:** a shutter that is shut is not empty. It leaves a speck open in its upper left corner (`PIN` and `GROUND_PIN` in `tools/widget-film/fonts.py`: 1.6 % of his tile's height either way, one pixel high over the ground), and every picture is empty there, which `phone.py` proves for all of them. So
no lane is ever covered up whole, and nothing more is seen than before. It costs no timer, no layer and no Swift; four fonts of a few KB changed.

**What is not known:** whether that explanation was right, and whether a speck is enough. The simulator draws every timer in step and never showed the flicker of 1975.2, so only a phone can say. If acts flicker on a phone and the child's plain walk does not, it is this; the way out is then a font whose lanes show one picture from the
closing on (two lanes more a tenth, or relay lanes as in November).

## The change of the person

Once a morning at the most, in the stand before he sets off or at the next one. Who comes is the entry's own person; all there is to see follows from three things, who leaves, when it began and how far the widget shows the road (`DrawnFilmChange`), so a timeline made in the middle of it asks for the very texts that are on the screen.

- **Somebody older follows:** the younger one goes ahead and out at the right, over a ground that stands still, and while the last of that one is to be seen the older one comes in at the left, stops at the place and stands there. For 0.8 s one sees both.
- **Somebody younger passes:** they come up from behind, the ground gathers speed, and the one who stood there stays behind and goes out at the left. Out of single pictures the film of `arrive` takes over in the middle of a step.
- **A single picture** is one timer's text in the font of `frames`, right for one second, with two shutters of the font `once` that are open together for the tenth it is due in, somewhere on the road. The value before the picture's own shows the one before it, where that one stood: a timer may be a tenth late. Picture and pool of shadow are one view, laid out
  at 2 pixels a point and seen half as large again.
- **Only what the widget shows is made into texts** (`DrawnFilmEdges`). On the whole bake: 260 timers and 36.6 MB at the most.
- **Never more than one entry of it, and no touch in it.** A finger gets its three strokes. 0.7 s after the one who came stands there, the day's page takes over, and sits down first.
- **In a lighter weight, or with a film without the lists,** nobody walks in or out: an empty road for two seconds, then the next one stands there. That is one entry with one timer, the shutter over the picture of the next one, so the road is never empty for longer.
- **New to a phone:** a timer's text and a soft pool together under two shutters. So far a shutter has always covered one text alone. And a hundred texts that are seen once, for a tenth of a second each. The simulator's check plays all six pairs on demand and looks at both.

**Nothing of it is animated by the system.** WidgetKit animates what differs between one entry and the next: what is new comes up softly, and what lies elsewhere moves there. The films' pictures are cut to different sizes, so their views lie a little apart though the person stands in one place; without `changesAtOnce` (SceneRendering) somebody who sits still could slide
for a third of a second wherever a film takes over from another.

## The ladder

How much a timeline holds. In each step he is in the film of his day and moves.

| weight | what it is | timers in an entry | in a timeline, at the most |
| --- | --- | --- | --- |
| `whole` | his day, and the ground that goes back with his steps | 120 while he walks, 60 seated or asleep | 800 (600 after a touch, 240 in the first ones) |
| `still ground` | his day, over a ground that stands still | 60 | 420 (360, 120) |
| `one entry` | what the day wants of him now, over a ground that stands still; the next change comes with the next timeline | 60 | 60 (an answer and the day after it have an entry each) |

- **A new widget and a new build begin with the whole.** In the film that is lighter than what the phone moved with 2932.2.
- **But with a short timeline of it** (`DrawnFigureReceipt.Next.Pace`): what he does now and the next change, 240 timers at the most, and the next one is asked for after five minutes. As soon as one has been drawn to its end, or after an hour, the widget has its day as long as ever. If a phone ended the process over a long first one, the system's
  placeholder would stand still for two hours.
- **After a timeline that was not drawn to its end** the next one is asked for in five minutes too, at whatever hour, and it is a step lighter. (The process that made it may still be drawing it for a minute; that is no miss.) Below the lightest there is nothing to hurry to: after `one entry` the next one comes as on any day. Otherwise a phone on which
  nothing is ever said to be drawn would ask 288 times a day and have used up the system's allowance by noon. Where the widget cannot write its files at all, nothing comes sooner from the first one on.
- **An answer, and what a tester has picked,** have the entries they need in a first timeline too.
- **The entry in which the person changes** is the heaviest by far (260 timers). If it is not drawn, the next timeline is a step lighter and the next one simply stands there.
- **The receipt** says which entries of a timeline the system has drawn. Another process of the widget, or the same one more than a minute later, finds that the last one was not drawn to its end: the next one is a step lighter. Drawn: the next one is a step heavier again. The same weight missed twice, with no drawn one of it between: the lighter one is the most this build gives this phone.
- **What is drawn once more is not held against it any more:** a process ends for many reasons, and a phone that was short of memory once has the whole again two timelines later.
- "Share diagnostics" in the Settings names it ("still ground, missed whole"), the widget's log too, and in the Internal build the tester's line ("lighter: still ground").

## The moments

What he does once when something happens in the owner's day (the plan, 3.7). The table has them.

| moment | when it is played | built |
| --- | --- | --- |
| `asleep` | at the usual bedtime: the way into sleep | yes |
| `up`, `upShort` | as soon as the picture of the new day is there, after a finger on him in the morning, or when he gets up by himself ("His night", above): the way out of sleep. With a yawn (`upShort`) to a page of little energy, `walkTired` or `seatTired`; with a stretch (`up`) to any other. Once, for whoever is up does not wake again | yes |
| `saidGood`, `saidTired` | the owner has just said in the app how much energy they have: much (4 and 5 of 5) or little (1 and 2). Nothing for a middling answer, and on a day of strain nothing for much either, as on Home (`FigurePacks.cues`, the capped reading). Within two minutes of the answer, **at once and standing, whatever he was doing**, for the app is in front of the widget then. Who is on the screen plays it; whom the day wants instead comes after it | yes |
| `workoutOver` | a hard or long workout is over, and the body recovers from it (`SceneSnapshot.recoveringUntil`): at his next rest he stops, hands on the knees, and sits down; then he sits with a heavy head until it has recovered. Within half an hour of the moment the widget first heard of it (`DrawnFilmRecord.heard`), however many timelines are made meanwhile. Not while he runs (the next workout) or sleeps, and not in the first hour of a new widget; somebody else who is due comes first and does it then | yes |
| `energyDrops` | the energy the day is predicted to have goes down into a band in which there is little of it (`low`, `drained`; from `high` to `steady` nobody tires): at his next rest he yawns and sits down while the sky changes, and then he has the page of a tired day. Within ten minutes of it. Only between two predicted bands: not while an answer of the owner's counts, nor when it runs out. Not within half an hour after another moment, not in the hour before bed, asleep or in a workout, and not in the first hour of a new widget | yes |

- **One is an entry like an answer's.** It begins in a rest of the film on the screen that shows its first picture, 0.7 s before the change and 0.7 s after: asleep and seated almost at once, out walking at the next seat, three minutes at the most. It ends in a rest of 15 s, in whose first second the day's page takes over.
- **It costs** 120 timers where he walks in it, 60 where he only gets up and sits down again or sinks his head, and the page after it its own.
- **Once:** the record keeps which ones he has begun in the last three hours, when, and for what (`DrawnFilmRecord.played`); a timeline made in the middle of one goes on at the same place. Nothing of the day changes inside it (`DrawnFilm.Age.stretches`); a finger is answered as soon as he rests or walks in it, and then it is over and does not begin again.
- **Standing still** (Reduce Motion) it is the posture it ends in.
- **Two at once:** the owner's answer first, then getting up, then the workout, then the drop. What cannot begin in its time is dropped, and his page changes without it; so it is for somebody whose film has no such row.
- **One workout is known by when the body has recovered from it.** That is worked out anew with every picture and may move by some minutes as more is known of the workout, so two that end within half an hour of each other are one (`DrawnFilmCall.isAnswered`). The same goes for a drop that the next forecast puts some minutes later.

## Known

- **A phone that is locked for hours after a restart** (iPhones restart by themselves at night for an update) is asked for a timeline every ten minutes until somebody unlocks it, if the system runs the widget before that at all: some 25 in four hours, out of the 40 to 70 the system allows a widget in a day. Nothing can be kept in a file before
  the first unlock, so the widget cannot count how often it has asked. Whoever restarts a phone by hand sees somebody walk meanwhile.
- **The light of a morning nobody asks in.** A timeline ends after 24 hours at the latest, and he stands still then in the light and the sky of its last entry. If the system brings no new one for longer than that (it has been seen to take hours, never a day), the morning may still be dark.
- **Where nobody hears of a night he sleeps until seven.** That is so without a watch, also when the owner opens the app at six: a picture that is made then knows of no night. (A finger on him wakes him, and so does saying there how they feel.) And while the last night's record still waits for its score, a picture that is made meanwhile does not say when the owner got up last, so there it is seven
  too, until the score is there.
- **Digits.** Before he is drawn the widget's own process looks whether each of the entry's fonts is registered, and shows a still picture or the painted scene instead. The system draws the timers in a process of its own. If that one lacked a font it would write the timer's digits in a stand-in, and nobody would notice but the person who looks.
  The simulator's check looks for it, with the largest font there is too, and tries the letters in a clear colour (below).

## Later

- **Longer rests at the head of the moments that begin seated or asleep.** They begin with two seconds of rest, so a system that is later than 1.7 s with such an entry shows a small jump there; everywhere else he sits or sleeps it is three seconds. Four seconds at their head would do. That needs the film lane's pages and a bake.

## What the simulator's check looks at

`tools/widget-sim-check.sh` runs on the Mac before a package is archived. It places the two widgets, takes its screenshots, reads the memory and tries the touches as before. Since 2 January 2027 it also records the simulator's screen (`simctl io recordVideo`) and reads the movies with the Mac's own tools. That is some nine minutes more: 24 to 26 in
all, by estimate. `--skip-movies` leaves them out. Once both widgets stand there the app asks for their next timelines: the first one of a widget is a short one, and what is filmed and weighed has to be a whole day's.

| movie | what is on it |
| --- | --- |
| `recording-minute.mov` | a minute of the Home Screen: the drawn widget, whoever walks there, and the touch test's older man |
| `recording-touches.mov` | the touches; after the second answer nobody looks for some forty seconds, until the day has taken over in the seat |
| `recording-scenes.mov` | what a day seldom has: the six changes of the person on the small widget and the heaviest one (`old.middle`) on a medium one; whoever is in the largest font, with three digits of hours; the road with nobody on it; letters of a clear colour; and seven texts that change by themselves (`try.rates`) |

- **How it knows what ought to be there.** The widget logs each entry it gives the system (`DrawnFilmEntry.lines`: "3 17988012345 same old film seat 17988000000"). With the film's table that says for every tenth of a second who walks, rests or acts, and how far the ground goes back. The movie's clock is set by the walk itself: every tenth of it
  has another picture, a rest has none.
- **What fails the check** (exit 3): only what cannot be mistaken. These are black letters, which are the digits of a timer without its font, and somebody who stands still out walking for three seconds in one piece in the minute's movie while the other widget goes on (`HOLD` in `recording.py`).
- **"FILM NOT OK (said, holds nothing yet)":** every other fault. Somebody stands still out walking for more than a second, or three times for more than 0.35 s; the ground does not go back as far as it should, to a third; one sees an entry change; in a change of the person there is an empty road, a third person, or shadows that do not go with them. The limits
  of these were guessed on Linux, and a wrong guess would keep the package on the Mac for an hour. **After the first real run, look at the sheets and tighten `HOLD`.** Whatever the verdict, the three sheets and `recording.json` go into the report's commit; where the film is NOT OK the widget's log goes with them, and all three movies stay on the Mac.
- **Said, and no fault:** one or two short stands (a simulator is no phone); times at which nothing on the whole screen changed (the Mac was busy); how long the picture stood after a touch; whether letters of a clear colour show their pictures. **If they do,** every text of ours can have a clear colour (`DrawnFilmEntryView`, one line), and a stand-in font
  could never be seen. If they do not, all stays as it is.
- **`RATES`, said and no fault:** how often the system drew each of the eight texts of `TextRates`, and two dozen pictures of them in `recording-rates.png`. What it is for and how to read it: [the plan of 2 January](../plans/2027-01-02-smooth-motion.md), section 3.
- **To look at:** `recording-changes.png`, `recording-medium.png` (each change of the person, a picture every 0.6 s) and `recording-entries.png` (what stood there 0.4 and 0.2 s before an entry's change and after it); they go into the report's commit.
- **On demand by hand:** the same picks are in the Internal build's Settings, "Widget clip (beta)": with `old.child` the one who is there leaves and the other comes, twelve seconds after the tap and once. On a phone without a day the gallery's clear day is the picture round them.
- **Not tried:** all of it was written without a Mac. The recorder ran against a stand-in for `simctl`, the reader against a stand-in for AVFoundation, the judge on movies put together from the film lane's drawn pictures, with each fault built in once. A movie that cannot be made, compiled or read is said and fails nothing.
