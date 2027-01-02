# The widget's film: the engine

The Swift lane of [the plan of 1 January 2027](../plans/2027-01-01-widget-film.md) (D-UI-35): the widget that plays one long film for each age, always on the same twenty lanes, in entries that change only where nothing moves.
Branch `claude/widget-film-swift`. What the film shows is the film lane's ([widget-film.md](widget-film.md)). The engine in use until this one is switched on: [living-widget.md](living-widget.md). Dates are Seattle time.

## State

**1 January 2027, evening. Steps 1 and 2 of 8 are done.**

Done:

1. **The table** (`DrawnFilm`, `DrawnFilm+Table`, `DrawnFilm+Problems` in `Sources/WidgetCore`): reads `drawn-film.json` as section 5 of the plan has it, and refuses a table that does not add up, with the reason in words. The tests read the example out of the plan itself, and play a film made up for
   them (`DrawnFilmMadeUp`: three ages, every channel, every answer at every place of the ground).
2. **The lanes** (`DrawnFilmPlace`, `DrawnFilmLane`): a place in a film is a channel and the moment its first picture was due; the twenty lanes and their forty shutters follow from it, and the ground's are the same. The tests write every timer's text as the phone does, read it as the font does, and look at
   every millisecond: on time exactly two lanes show the picture that is due; with every timer up to a tenth of a second late, each change on its own, there is always somebody, in that picture or the one before it. Over the film's seam, over the full hour, to the last tenth of the lanes' hours, in every
   channel of every age.

Open: the day, the touch, the view and the switch, the ladder, the change of the person, the simulator's check.

What only a Mac or a phone can say: everything that is drawn. Nothing has been drawn yet.

## The pieces

| file | what it is |
| --- | --- |
| `DrawnFilm` | the table between the bake and the widget: ages, channels, parts, answers, ground, passage |
| `DrawnFilm+Table` | how it is read |
| `DrawnFilm+Problems` | what does not add up in it, in words; empty for a film that can be played |
| `DrawnFilmPlace` | a place in a film, and the timers of its lanes |
