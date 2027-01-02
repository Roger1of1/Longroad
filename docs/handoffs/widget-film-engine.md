# The widget's film: the engine

The Swift lane of [the plan of 1 January 2027](../plans/2027-01-01-widget-film.md) (D-UI-35): the widget that plays one long film for each age, always on the same twenty lanes, in entries that change only where nothing moves.
Branch `claude/widget-film-swift`. What the film shows is the film lane's ([widget-film.md](widget-film.md)). The engine in use until this one is switched on: [living-widget.md](living-widget.md). Dates are Seattle time.

## State

**1 January 2027, evening. Steps 1 to 3 of 8 are done.**

Done:

1. **The table** (`DrawnFilm`, `DrawnFilm+Table`, `DrawnFilm+Problems` in `Sources/WidgetCore`): reads `drawn-film.json` as section 5 of the plan has it, and refuses a table that does not add up, with the reason in words. The tests read the example out of the plan itself, and play a film made up for
   them (`DrawnFilmMadeUp`: three ages, every channel, every answer at every place of the ground).
2. **The lanes** (`DrawnFilmPlace`, `DrawnFilmLane`): a place in a film is a channel and the moment its first picture was due; the twenty lanes and their forty shutters follow from it, and the ground's are the same. The tests write every timer's text as the phone does, read it as the font does, and look at
   every millisecond: on time exactly two lanes show the picture that is due; with every timer up to a tenth of a second late, each change on its own, there is always somebody, in that picture or the one before it. Over the film's seam, over the full hour, to the last tenth of the lanes' hours, in every
   channel of every age.
3. **The day** (`DrawnFilmDay`, `DrawnFilmCourse`, `DrawnFilmWays`, `DrawnFilmLife`): what the day wants of him, by the rules of the engine in use; an entry for every change of it, at the next rest that stands for 0.7 s before and after it; his ways from one film to another through the rests both have;
   a new timeline that goes on with the film, the place and the picture on the screen (`DrawnFilmRecord`); the next one asked for after two hours. The tests play two days of 24 stories made up by a die, the system late by minutes or hours and the app asking at any moment: no change can be seen, what the day
   wants is on the screen, no timeline has more than 800 timers and no entry more than 120, and at the end of every one he stands still.

Open: the touch, the view and the switch, the ladder, the change of the person, the simulator's check.

What only a Mac or a phone can say: everything that is drawn. Nothing has been drawn yet.

## The pieces

| file | what it is |
| --- | --- |
| `DrawnFilm` | the table between the bake and the widget: ages, channels, parts, answers, ground, passage |
| `DrawnFilm+Table` | how it is read |
| `DrawnFilm+Problems` | what does not add up in it, in words; empty for a film that can be played |
| `DrawnFilmPlace` | a place in a film, and the timers of its lanes |
| `DrawnFilmWays` | where an entry may change in the films of one age, and how he gets from one thing to the next |
| `DrawnFilmEntry` | an entry of the timeline: who, what plays, and the picture round him (`DrawnFilmLook`) |
| `DrawnFilmDay` | what the day wants at every moment: the app's pictures, his hours, the light, the words for VoiceOver |
| `DrawnFilmCourse` | his day from one moment on, entry after entry |
| `DrawnFilmLife` | the timeline and the record of it |
| `DrawnFigureDay` | the hours of his day and the rule of a touch, which both engines read |

## The day, in short

- **A wish** (`DrawnFilmWish`) is what the day wants from a moment on: who, what he does (`walk`, `walkTired`, `seat`, `seatTired`, `sleep`, `run`), and the picture round him. It changes only at a picture of the app's, an hour of his day, a half hour of the twilights, or the end of the morning.
- **An entry** follows each change at the next rest of the film that plays. Until the next timeline every change gets one; after that, for a system that is late, only what he does and the fall of the night. 240 timers of the 800 are kept for that evening. Where the near changes find no room the next timeline is asked for
  sooner, but never within the hour.
- **What he does, by the picture:** a workout runs and a very low morning, a workout he has not got over and the late evening sit; a tired day walks and sits slowly; a picture that waits walks, a locked one sits; the first hour of a new widget walks whatever the hour. After a workout he sits (the hands on the knees are gone).
- **Somebody of another age** comes at a stand, and nobody is woken for it. Until step 7 the one is simply there in the other's place.
