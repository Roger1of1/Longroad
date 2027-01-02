# The widget's film: the engine

The Swift lane of [the plan of 1 January 2027](../plans/2027-01-01-widget-film.md) (D-UI-35): the widget that plays one long film for each age, always on the same twenty lanes, in entries that change only where nothing moves.
Branch `claude/widget-film-swift`. What the film shows is the film lane's ([widget-film.md](widget-film.md)). The engine before it: [living-widget.md](living-widget.md). Dates are Seattle time.

## State

**1 January 2027, evening. Steps 1 to 6 of 8 are done: the widget plays from the film, gives less to a phone that does not draw it, and the clips' engine is out of the repository.**

**There is no film in the repository yet.** `Widget/DrawnFigure/drawn-film.json` and its fonts (`LRFilm*.ttf`, `LRGround*.ttf`) come from the film lane. Until then a build of this branch shows the painted widget with its words, `tools/check-release-harness.sh` fails every shipping build, and `BuildVariantGuardTests.drawnFigureFonts` has a
known issue, which ends by itself when the table is there.

Done:

1. **The table** (`DrawnFilm`, `DrawnFilm+Table`, `DrawnFilm+Problems` in `Sources/WidgetCore`): reads `drawn-film.json` as section 5 of the plan has it, and refuses a table that does not add up, with the reason in words. The tests read the example out of the plan itself, and play a film made up for
   them (`DrawnFilmMadeUp`: three ages, every channel, every answer at every place of the ground, every moment).
   **Its second round** (late the same evening, after the film lane had drawn the walk in): the ground takes up the one who comes, over eight or nine tenths, in a channel of its own (`arrive`); the one who stays behind has a list of steps, which has to be the ground's own; the shutter for what is seen once also stays open from one second on, or up
   to one; and the day's moments (`moments`) are stretches from a rest to a rest, read and refused like the answers. **No day asks for a moment yet** ("The moments" below).
2. **The lanes** (`DrawnFilmPlace`, `DrawnFilmLane`): a place in a film is a channel and the moment its first picture was due; the twenty lanes and their forty shutters follow from it, and the ground's are the same. The tests write every timer's text as the phone does, read it as the font does, and look at
   every millisecond: on time exactly two lanes show the picture that is due; with every timer up to a tenth of a second late, each change on its own, there is always somebody, in that picture or the one before it. Over the film's seam, over the full hour, to the last tenth of the lanes' hours, in every
   channel of every age.
3. **The day** (`DrawnFilmDay`, `DrawnFilmCourse`, `DrawnFilmWays`, `DrawnFilmLife`): what the day wants of him, by the rules of the engine in use; an entry for every change of it, at the next rest that stands for 0.7 s before and after it; his ways from one film to another through the rests both have;
   a new timeline that goes on with the film, the place and the picture on the screen (`DrawnFilmRecord`); the next one asked for after two hours. The tests play two days of 24 stories made up by a die, the system late by minutes or hours and the app asking at any moment: no change can be seen, what the day
   wants is on the screen, no timeline has more than 800 timers and no entry more than 120, and at the end of every one he stands still.
4. **The touch** (`DrawnFilmTouch`): the new entry begins in the lead-in of the answer, in the same step and over the same ground; the answer's first picture comes 1.8 to 2.8 s after the finger (the older man's up to 3.3, his round is longer). In the middle of an act the film on the screen goes on to its end, and a second
   entry brings the answer. Tried from every third tenth of every film of the day at every age, and in 16 days of touches one after the other with the app asking in between.

5. **The view**:
   - the ground in the scene's picture (SceneRendering 3.48.0: `SceneLivingStand`, `SceneGroundStrip`, `SceneDrawnGround`): where he stands on every widget and road, the strip leaning with the road with its line under his soles, the colours that run on under it, and the order of the picture from back to front.
     Tested on all 14 sizes of widget and four roads; the pixel tests need a Mac and have not run;
   - what an entry shows (`DrawnFilmShown`): his lanes or one picture of him, the strip that lies still and its lanes, the strip of the light, the pool of shadow that fits, the day's own picture under it all; and what a tester can pick (`DrawnFilmPick`);
   - the widget's own files (`Widget/DrawnFigure/DrawnFilm*.swift`): the lanes' view, the entry's, the timeline provider, the tester's line. Type-checked in the widget's four configurations against the stub SDKs, and held to the phone's laws by `WidgetPictureGuardTests`;
   - **the switch** (`19e057ae`, one commit, so that it can be reverted alone): the widget and the Internal build's touch test play from the film. The touch test's medium size is the drawn widget too, its ways of showing a look at the finger (`TouchKind`) are gone. "Widget clip (beta)" offers
     every film of every age and the layers that can be left out (the ground's movement, the coast, the strokes, the straight face). The release harness, the simulator's check and the guards ask for the film's table and fonts;
   - **the clips' engine is out** (the commit after it; whoever wants it back reverts that one first, then the switch): `DrawnFigureClips`, `Life`, `Looks`, `Minute`, `Pack`, `Programme`, `TesterPick`, `Timeline` and their views. Its table and fonts (`drawn-clips.json`, `LRDrawn*.ttf`) stay in `Widget/DrawnFigure/`
     until the film's bake takes their place. Still read there by `tools/watercolor-art/render_living_widget.py` and `Tests/SceneRenderingTests/HomeScreenWidgets.swift`, which have to read the film's table then.

6. **The ladder** (`DrawnFigureWeight`, `DrawnFigureReceipt` in SceneRendering): "The ladder" below. Tried on every kind of phone, one that draws all, two, one or none of the three, and one whose process ends now and then for another reason.

Open: the change of the person; the simulator's check; when the day plays its moments (`docs/plans/2027-01-01-acts-by-reason.md` on `claude/widget-alive`), which waits for Roger's yes to their film.

What the film's bake has to bring, all in one commit: the table and its fonts in `Widget/DrawnFigure/`; the fonts in `UIAppFonts` of `App/Info.plist` and `Widget/Info.plist`, after the notebook's and in one order; and out of all three the clips' (`drawn-clips.json`, `LRDrawn*.ttf`).

What only a Mac or a phone can say: everything that is drawn. Nothing has been drawn yet.

Left for the lead: **Home has the same rule to get as the widget, that an age which is not known never changes the person** ("The day, in short"). Where the day has none, Home draws the reference figure, the child, today:

- `App/Home/DrawnFigure.swift`, `DrawnFigure.body(for:family:at:previews:)`: the one place the classic Home (`HomePage.figureBody`), the scene Home and its pages (`SceneHomePicture.figureBody`) ask; a nil level resolves to the reference body.
- `App/Home/Detail/RecoveryRoad.swift`, `person ?? .child`, fed by `HomeReadouts.drawnPerson` (`App/Home/HomeReadouts+Make.swift`), and the hub's `RecoveryRoadMark` (`App/Notebook/Hub/NotebookHubToday.swift`) with it.
- `Sources/SceneRendering/RigPoseSource.swift` reads `SceneParameters.figureAge` for his walk (a child day has its own), so the body and the walk have to get the same answer.
- The widget's painted stand-in and the Lock Screen: `WidgetStoreAccess.figureAge(for:at:)`, which `LayeredSceneView` asks.
- Who he was last is known to the app from the morning records (`FigureAgeShadowLog`), better than to the widget, which has only its own record: a widget put on the Home Screen while the age is unknown shows the child.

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
| `DrawnFilmTouch` | his answer to a finger: which one, and where the film of it is entered |
| `DrawnFilmLife` | the timeline and the record of it |
| `DrawnFilmShown` | what an entry puts on the screen: lanes or a character, the ground, the picture round him |
| `DrawnFilmPick` | what a tester has picked in the Internal build's Settings |
| `DrawnFilmView` (Widget) | the lanes, and one text that is a picture |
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
- **An entry** follows each change at the next rest of the film that plays. Until the next timeline every change gets one; after that, for a system that is late, only what he does and the fall of the night. 240 timers of the 800 are kept for that evening. Where the near changes find no room the next timeline is asked for
  sooner, but never within the hour.
- **What he does, by the picture:** a workout runs and a very low morning, a workout he has not got over and the late evening sit; a tired day walks and sits slowly; a picture that waits walks, a locked one sits; the first hour of a new widget walks whatever the hour. After a workout he sits (the hands on the knees are gone).
- **Somebody of another age** comes at a stand, and nobody is woken for it. Until step 7 the one is simply there in the other's place.
- **An age that is not known never changes the person.** The day has none until a night is scored, from twenty hours after he got up, and all through a day without the watch. He stays who he was: the last picture that says it, else the person on the screen (the record, another build's too). Only where nobody was ever
  known is he the child, and where the trial has ended or everything was deleted. Nothing is said of the age of a person who is only kept.

## The touch, in short

- **The numbers a phone will change** are the constants at the head of `DrawnFilmTouch`, in tenths of a second: `soonest` 18 (finger to the answer's first picture), `margin` 8 (the answer's entry to that picture), `goesOn` 6 and `settles` 1 (how long he has to rest or walk before and after the change), `patience` 80 (later than that
  nobody is answered; the strokes have shown that he felt it).
- **Which answer:** the rows and orders are `life.json`'s, as they were. Out of the walk the widget takes the answer whose ground lies where it lies now; if there is none, the nearest, and the ground changes its place while the system holds the picture. Out of a rest it takes only one over the same ground.
- **In a workout** he answers at a stand if one comes in good time, and not in the run.
- **A touched timeline** has at most 480 timers and asks for the next one after an hour.
- **Answered is what is on the screen.** If the app asks for a timeline before the answer has come, it is worked out again.

## The ladder

How much a timeline holds. In each step he is in the film of his day and moves.

| weight | what it is | timers in an entry | in a timeline, at the most |
| --- | --- | --- | --- |
| `whole` | his day, and the ground that goes back with his steps | 120 while he walks, 60 seated or asleep | 800 (480 after a touch) |
| `still ground` | his day, over a ground that stands still | 60 | 420 (240) |
| `one entry` | what he does now, over a ground that stands still; the next change comes with the next timeline | 60 | 60 (an answer and the day after it have an entry each) |

- **A new widget and a new build begin with the whole.** In the film that is lighter than what the phone moved with 2932.2.
- **The receipt** says which entries of a timeline the system has drawn. Another process of the widget finds that the last one was not drawn to its end: the next one is a step lighter. Drawn: the next one is a step heavier again. The same weight missed twice, with no drawn one of it between: the lighter one is the most this build gives this phone.
- **What is drawn once more is not held against it any more:** a process ends for many reasons, and a phone that was short of memory once has the whole again two timelines later.
- "Share diagnostics" in the Settings names it ("still ground, missed whole"), the widget's log too, and in the Internal build the tester's line ("lighter: still ground").

## The moments

What he does once when something happens in the owner's day (the plan, 3.7). The table has them, and nothing plays them yet.

- **One is an entry like an answer's.** It begins in a rest of the film on the screen that shows its first picture, 0.7 s before the change and 0.7 s after: asleep and seated almost at once, out walking at the next stop, some 30 to 40 s at the most. It ends in a rest of 3 s, where the day's page takes over.
- **It costs** 120 timers, and the page after it another 120, of the timeline's 800.
- **Once:** the record has to keep which one was played (its name and the time of what happened), and a timeline made in the middle of it goes on at the same place. Nothing changes inside it (`DrawnFilm.Age.stretches`); a finger is answered when it is over.
- **Standing still** (Reduce Motion) it is the posture it ends in, and so is its pool of shadow.
- **How it says something by itself** is worked out from what the widget has: he sleeps from the usual bedtime until the picture of the new day is there (`settledAt`, `figureAgeSetAt`) and gets up then, or by himself two hours after the last known waking (`lastNightUntil` less 20 h), at 9:00 where none is known; a workout is over at
  `recoveringUntil` less 62 minutes, and its scene is played for half an hour after that; energy drops where one predicted band goes over into a lower one; the hour before bedtime is the page `seatTired`.
