# One film for the person on the Home Screen

1 January 2027, Seattle. Branch `claude/widget-film`, cut from `claude/clear-first-minute` at `2842884e`. Roger saw the film first (the rule of 10 December 2026: new motion is shown first) and said yes, 2 January 2027, 00:48: "可以放进小组件" (it may go into the widget). In the branch in
front since then.

## 1. What Roger saw

Beta 1.0.0 (2932.2) on the phone, 1 January 2027, about 14:50:

> 现在组件能动了，但是诡异的是它走着走着会卡顿2下，然后体验不是那么丝滑，而且走的时候就是它那个路没在动，就是像人在原地踏步，然后它的这个交互也不够频繁，而且它转头，像我看到的是老人转头笑，它就非常诡异，就笑得很不自然。但是点击然后交互这个方式还是挺好的 … 就是怎么把这个场景和人的走路做得更就是动态更加自然一点，然后这个动作包切换的快一点，而且切换要无缝，不是说卡一下然后瞬间切，然后以及人物形象的切换，不要人卡一下就突然从老人变成小孩了，这样的话像 bug 一样

| What was seen | What this plan does | Section |
| --- | --- | --- |
| It walks, and stalls twice while walking; a switch stalls and then cuts | One film for each age on the same twenty lanes; a change of entry only where nothing moves | 3.1 to 3.3 |
| The road stands still: he marches on the spot | The ground goes back with his steps and stops when he stops | 3.4 |
| Too little happens | Small scenes with a cause, after 28 seconds of plain walk at the most (D-UI-36) | 4 |
| The older man turns his head and smiles: uncanny | The older man never turns to us by himself, and no fixed smile waits for an answer | 3.6 |
| The older man is suddenly a child | The change is played: one comes up from behind, the other stays behind or goes ahead | 3.5 |
| The touch and its answer are good | They stay, and the answer comes sooner | 3.3 |

## 2. Why it stalls, as far as we can tell

A judgement, until a recording of the phone says more. The system draws a whole timeline ahead and swaps entries; at every swap (a new entry, a new timeline, the
other state of a control) it holds the picture for some tenths of a second, and then shows what the new one has by then. In the simulator his legs do not move by a pixel
from 0.6 to 1.0 s after a tap. 2932.2 swaps in the middle of his walk: two new timelines in the first ten minutes, a new entry every half hour, and inside a minute every clip has
fonts and lanes of its own, so that two joins a scene switch up to 300 texts. All of that goes.

## 3. The design

### 3.1 A font that reads hours, minutes and seconds

Today a font turns the last two digits of a timer into a picture, so a clip can be a minute long at the most and every clip has fonts of its own (245 files).
`Text(date, style: .timer)` writes `H:MM:SS`. **The new font reads all of it: the hour says which lane and which channel, minutes and seconds where in the film he is.** One
font holds every picture of its channels once and all their films.

**A font belongs to a channel, not to an age** (settled 1 January, evening). One age's pictures come to some 12 MB, and the largest font a phone has shown so far is 0.58 MB. So the bake is free to cut an age into
several fonts (out walking, resting, answers) and to change the cut later without any Swift: each channel names its own font, and several channels may name the same one. The hours stay different over all channels of an age, so that the ground's lanes have the same dates as his.

Ligatures alone do it, the one rule that the phone has already shown to work, in four steps:

1. two digits → a pair (`PAIR`);
2. the hour's pair, its last digit and the colon → the lane of a channel (`HOUR`). Hours run from 100 to 999 and nothing below, so that a minute is never taken for an hour;
3. the lane, the minute's pair and the colon → the lane at that minute of its film (`MINUTE`), the film repeating after 1, 2, 3, 4, 5, 6, 10, 12, 15, 20, 30 or 60 minutes;
4. that and the second's pair → the picture (`PICTURE`).

Tried on 1 January with HarfBuzz: ten channels, 95 minutes of film, 650 pictures: 941 KB of tables, 83,680 texts shaped, none wrong. (Tables are built directly with
fontTools' objects, subtables under 64 KB behind extension lookups: 2 seconds. Written as feature text the same font takes more than five minutes.) Three digits of hours are what developers report the style
to write (`584:00:00`, `173:12:45`); our own simulator check has to see it, and a font with hours from 1 to 99 is the way out: fewer hours a lane.

### 3.2 The lanes: always the same twenty

Ten pictures a second. The film of a channel is S[0], S[1], …, one picture a tenth. Lane (p, b), p = 0…9 and b = 0, 1:

- its timer's value, counted from the start of its hours, is v = ⌊(n − p) / 10⌋ at the film's tenth n;
- it is open from n = 10v + p − 1 to n = 10v + p + 1 for every v with v mod 2 = b;
- so its font shows S[10v + p] where v mod 2 = b, and S[10(v + 1) + p − 1] where it is not;
- two shutters, as today: a text that is full in even seconds and empty in odd ones. The first is full from the opening on, the second until the closing.
- "Empty" is not quite empty: a shut shutter leaves a speck open in the upper left corner, where no picture has anything (2 January 2027). A lane takes its next picture while it is shut, and a lane that is covered up whole may not be drawn again:
  [the engine's note](../handoffs/widget-film-engine.md), "A lane that is shut".

At each moment two lanes show the same picture, and every timer may be 100 ms late on its own, as today. **An entry is sixty texts of him, whatever he does in it**, and an entry is nothing but a place in the film:
`reference(lane) = date − (n − p) / 10 s − (the lane's first hour)`. No lane is laid out at run time, nothing joins, nothing is opened or closed.

### 3.3 Entries change where nothing moves

- **A day's change** (another light, another posture, a new timeline that was due) waits for the next rest in the film, at least 1.5 s in which one picture stands, with 0.7 s before and after it. Both entries show that picture and the same ground.
  Where another film takes over while he sits or sleeps, both rest on for three seconds after it, for a system that is late with the entry (review of 2 January 2027); the day waits for a seat that is long enough.
- **A new timeline that nobody can place** (the app asks for it) goes on with the same film at the same place. Only the system's own hold is left. What the last timeline has due within the next three seconds goes into the new one as it was, because until then either of them may be on the screen.
- **A touch**: the answer begins 1.8 to 2.8 s after the finger. Walking, the new entry begins in the lead-in of an answer, in the same step of the walk. In the middle of an act the old film goes on to the act's end and a second entry brings the answer.
  For that second entry a rest of 3 tenths is enough, which every page has between two scenes, and after the short stop of a dash too (`stopShort`, before the hands on the knees or the seat): it is made by then and has only to be put up. There is no waiting look with a fixed smile any more.
  An answer takes over at once only where the film on the screen still shows the same picture 1.8 s after the finger: until then the old timeline may be there, and a cut would be seen by somebody who is looking closely. Half of all fingers wait two to two and a half seconds, nine of ten no more than six.
- **Fewer timelines**: a film of twenty minutes repeats by itself for hours, so a timeline holds one entry for each change of the day and the next one is asked for after an hour or more, no longer twice in the first ten minutes. Two exceptions: a widget that has just come begins with a short timeline (240 timers) and asks again after five minutes, until the system has drawn one to its end; and after one that was not drawn the next is asked for in five minutes as well.

### 3.4 The ground

The proof of 26 December ([coast-widget.md](../handoffs/coast-widget.md), "The ground that moves") is the basis: one strip, the path with its grass, twenty lanes of its own, whole pixels, his sway. What is new:

- **Its film is his film.** The ground's font has the same channels and hours, so its lanes have the same dates as his. At every tenth it knows the strip's place from his own travel: it gathers speed with the setting-off, runs at one pace, slows with the stop.
- **Every rest lies at the strip's place 0**, in every channel, always. So every rest has the same ground, and an entry that changes there changes nothing on it. This asks for whole numbers of rounds between a setting-off and the next stop: 2 more than a multiple
  of 6 rounds of the child's and the grown-up's walk (8, 14, 20, 26 s), 2 more than a multiple of 4 of the older man's (6, 18, 30 s). What is left over (10, −50, −8 px) is spread over the steps.
- **One ground for all ages.** In one light the strips of the three ages show the same first 1,160 px from place 0 (the widest widget), so the ground at a rest is one picture for everybody, and a change of the person moves no blade of grass.
- **A still strip lies under the lanes**, one text that is no timer, so that there is a ground if the lanes should fail on a phone. It lies there while he walks too, and its bank and blades would stand still behind the moving ones: so it is cut above the row from which
  the moving strip is solid everywhere (row 38 of 144), and at a rest the lanes show the strip whole, with its bank and blades. A picture without lanes (Reduce Motion, the gallery, the placeholder, him alone over a still ground) shows it whole. To be checked: at every
  place the moving strip covers every pixel of the cut one.
- **After a touch the ground does not jump.** He walks on in the same step, but in another place of the film the ground lies up to five rounds off. To move the whole ground of that entry does not work out: the tile would have to be twice as wide, and at the next change of
  the person another strip would show. So an answer stands in the film several times, with the ground at another place in its lead-in, one for each round of the strip (the child's and the grown-up's 6, the older man's 8 of a second and a half); they differ in how many
  rounds he walks afterwards until the stop at 0. The widget takes the one whose ground lies, at that step, where it lies now. Where there is none, it takes another, and the ground changes its place inside the hold the system makes at a touch anyway: so one of each is
  enough to begin with. Inside an answer he may rest with the ground at another place; no entry of the day changes there, and touched there he answers with the ground at that place or, where there is no such answer, as soon as he walks again.
- **He stands at one place of the picture**, at 0.36 of the small widget's width and 0.32 of the medium one's, with room behind him for the seated child and the older man's cane. The road moves, so the picture follows him, as a film follows somebody who walks. Where he stands
  no longer says how many steps were taken; Home still does. The widget puts the constant in the position's place where it hands its snapshot over, so Home and its pictures do not change. On the medium widget's steepest road that place lies past the road's end, where his
  hair would leave the picture: there he stands at the end, at 0.27 (`SceneLivingStand`).
- **One pool of shadow for everything he does** (found by the film lane on the evening of 1 January 2027). In one film he walks, stands and sits over one still pool, because it can only change where an entry does; and the pool was made for the posture he is in for most of the film. Under somebody seated it is longer
  (the older man's 0.91 of the child's height, not 0.54; the grown-up's 0.80, not 0.60). So where one entry ended on the walking film's seat and the next began on the same seat in the seated one, it grew at once under a person who sat still. Now it is the same in every entry, halfway between the walk's and the seat's: the
  child's 0.55 of the child's height, the grown-up's 0.70, the older man's 0.72 (`SceneLivingShadow`). A pool that grows slowly was the other way; whether the system animates anything between two entries cannot be proven here, and this needs nothing of it.
- **Softer while it runs.** At 7 points a picture a sharp stone flickers. The moving strip is blurred along the road by about half a step and drawn with 2 pixels a point; the still one is sharp with 3. To be judged in the film against a sharp one. A coarser picture in the font
  alone would save nothing, because a text's layer is as large as it stands on the screen: the widget lays these lanes out at two thirds of their size and draws them three halves as large, in the one transform that leans them on a hill. So at a rest inside the day, too,
  the strip has two pixels a point on the phone; the sharp one with three is for the pictures in which nothing may move. The preview has to show it so.
- **In every light the coast has:** clear, cloudy, rain, night, pale, pale-night (`SceneCoastLight`'s strips), a font each. A new widget without data is pale and walks: it is the first thing a new person sees. Where a light has no font the ground stands still as today.
- **Small: 60 texts, 7.8 MB of layers. Medium: 16.8 MB.** (At 3 pixels a point 17.6 and 37.7.) Its shutters are as wide as a widget and as high as the strip.

### 3.5 The change of the person

The night makes the person younger or older, once a morning (the age is fixed for the day; energy in the day changes what the person does, not who it is). A day whose age is not known yet changes nobody: the person of the last known day stays. Until 1 January 2027 the widget and Home drew the child then, which is very likely the sudden child Roger saw (mended in SceneEngine 3.16.0: the picture carries who he was last). Nobody is ever swapped on the spot, and the road is never without anybody. Two short scenes, both with the drawings there are, each in one entry of its own:

- **Somebody younger comes up from behind** (a good night). The one who is there stands. The next one walks in from the left over the still ground, comes level, and the picture goes with the next one: the ground begins to go back, and the one who stands on it stays behind and is out of the picture at the left edge in one or two seconds. The next one never breaks step,
  and stops some seconds later.
- **The younger one goes ahead** (a poor night). The child sets off and walks out at the right edge; the ground stands still, because we stay. Seven tenths before the last of the child is gone the older one comes into the picture on the left, walks along over the same resting ground at their own pace, stops at the place and sits down: one sees that they are tired. Nothing
  goes round in that entry, neither a film nor the ground.

After both the day's page takes over in the stand at the place, and sits down first. Each tenth of such a walk is a lane of its own, opened once, with a plain offset along the road: 30 texts a second, small tiles. Seated or asleep, the person first gets up as the day's ways already have it. Budget: 260 texts and 40 MB for an entry that lasts less than 20 seconds.

- **The ground takes up the one who comes up from behind.** Were it to run at once, that one would stand still on the screen from one tenth to the next. So it gathers speed over nine tenths (under the child 1, 4, 6, 8, 11, 13, 16, 18, 21 px a tenth, then 24), and in the same tenths the one who comes still comes forward on the screen, less and less. Both together are always one
  step of the walk, so the shoes stand. Level with the place the next one is in the middle of a round, in the picture at which the ground lies there in every film.
- **The next one's own film takes over a little before the place.** The twenty lanes are there from the first moment of the entry and show nobody until then. Why not sooner: on a hill a tile is bent about the point somebody stands on, and a film's about the place. As its ground sets off the child is 118 px before the place and would be drawn a fifth too small on the steepest road, and jump
  where the film takes over. The single pictures are bent each about its own foot, so there are some more of them, until he is 20 to 30 px away.

  | | child | grown-up |
  | --- | --- | --- |
  | the ground sets off, px before the place | 118 | 95 |
  | in the walk's picture (of 10, from 0) | 0 | 2 |
  | the film takes over, px before the place | 28 | 29 |
  | level in the walk's picture, nine tenths after the ground has set off | 9 | 1 |
  | the ground's place then, px | 98 | 97 |

- **Who stays behind** is the picture of the stand, moved back by the ground's own steps.
- **The older man comes slowly**, 9.5 px a tenth, so from the left edge he is half a hundred pictures. He has every second one where he is more than 300 px before the place, for there only his front is in the picture, and where he stands already and settles; the one before it stands a tenth longer.
- **Together** on the medium widget, out of the whole bake of 1 January (the most over its seven sizes and four roads, each picture with its pool of shadow; `DrawnFilmChangeTests` counts it for whatever table there is):

  | | timers | layers |
  | --- | --- | --- |
  | the child comes up from behind, past the grown-up or the older man | 248 | 34.5 MB |
  | the grown-up, past the older man | 260 | 36.6 MB |
  | the child goes ahead, the grown-up comes | 212 | 21.2 MB |
  | the child goes ahead, the older man comes | 260 | 25.9 MB |
  | the grown-up goes ahead, the older man comes | 260 | 29.5 MB |

  260 is all there is: no picture more in `walkOut`, `walkIn`, `comeUp` or `behind`.

  What is opened once is drawn with two pixels a point, and where the ground goes, it with one and a half in place of two: it is softened along the road in any case, and everybody looks at the person. (With two it would be seven megabytes more. Why not more than 40: section 6.) Were the ground to take up the older one too, the second story would have 320 to 390 timers and 45 to 54 MB.
- **Where it begins:** in the morning in the stand of 1.5 s with which the person ends getting up (`up`, `upShort`; 3.7), and the rest of that scene is not played. At any other hour in the stand of a seat page; out walking, the person sits down first, as the day's ways have it.
- **Everybody has their pool of shadow with them**, step by step: the picture and the pool under it are one view, under the picture's own two shutters, so it costs no timer. Only under the one whom the film takes up from behind it is a thing of its own, at the place, with one shutter that opens as that one is there: the film's twenty lanes stay bare.
- **On a phone that has not drawn the whole** (the lighter weights) nobody walks out or in. Between the two lies an entry with the empty road for two seconds; after them the next one stands there, in the same entry under one shutter, so that the road is never empty for longer, however late the system is.

### 3.6 The older man

- **Out of the day:** the head that turns to us in the walk (`glance`), standing (`turnToUs` with `standLaugh`) and seated (`seatTurnToUs` and its company). The turned head is a flat front face on a body in profile, it comes within a tenth of a second and its smile does not move.
- **Stay as answers to a finger:** the wave, the bow, the raised finger, the start. There his hand gives the turn a reason, and Roger likes the touch.
- **Come in its place:** he looks up at the sky, looks down at the road, nods; all in profile, his own head turned a little in its plane, with the scarf over the seam. And what he has in profile already: looks far, strokes his chin, straightens his back, nods off, yawns on a tired day.
- **All of the two lines above is overtaken by D-UI-36** (the evening of 1 January): the looks up and down, the nods, the hand over the eyes, the stroked chin, the straightened back and the glances of the child and the grown-up are out. What takes their place: [acts by reason](2027-01-01-acts-by-reason.md).

### 3.7 The day's moments

What the person does once, when something happens in the owner's day (the owner is up, a workout is over, energy drops, the owner says how they feel: `docs/plans/2027-01-01-acts-by-reason.md`, section 4), is an answer without a finger: a stretch of a film that begins in a rest and ends in one (`moments` in section 5).

- **It begins where an entry may change:** in a rest of the film on the screen that shows the moment's first picture, 0.7 s of it before the change and 0.7 s after. Asleep and seated that is almost at once; out walking on the next seat, which comes within three minutes (section 5, "Doors"). The day's changes are known
  ahead and can wait. (A stand of 1.5 s on the way with nothing in it would come sooner, and be a bare stop: D-UI-36 has none.)
- **It ends on the seat** (`asleep` in sleep), in a rest of 15 s or more, and there the day's page takes over within the first second, as after an answer. Nobody stands for three seconds and does nothing.
- **It costs one entry more:** 120 timers where somebody walks in it, 60 where nobody does, and the page after it its own.
- **It is played once.** The widget keeps which one it has played. A timeline made in the middle of it goes on at the same place. What comes too late is not made up for: each counts only for a while (half an hour after a workout), and then only its page is there.
- **The owner says how they feel** (`saidGood`, `saidTired`) in the app, so the app is in front of the widget when its new timeline comes, and nobody sees the change: this moment alone waits for no rest. Much energy is `saidGood`, little `saidTired`, a middling answer neither, as on Home; and it counts for two minutes. It begins at once, standing, whatever the person did before. Until the owner is back on the Home Screen some seconds
  pass, or a minute: it is one stretch of two and a half to three minutes with its scene three times, after about 4, 30 and 90 s, and the page's own life between.
- **The person is up when the owner is.** From the usual bedtime the person sleeps until the picture of the new day is there, whatever the clock says; if none comes, until half an hour later by the clock than the owner got up last, or seven where nobody knows when that was. In the last two hours before that a finger wakes the person too: the eyes open, as at any
  hour of the night, and then the day takes the person up. To a page with little energy the person gets up with a yawn (`upShort`), to any other with a stretch (`up`).
- **A hard workout is over** (`workoutOver`): within half an hour of the moment the widget first hears of it, for a watch may send it late. Then the page is the seat with a heavy head (`seatTired`) until the body has recovered, on a good day too. Two recoveries that end within half an hour of each other are one workout.
- **The energy drops** (`energyDrops`) from one predicted band into a deeper one with little of it (`low`, `drained`; from much to a middling one nobody tires), while the sky changes: within ten minutes, not within half an hour after another moment, not in the hour before bed. That the owner's own answer runs out is no drop.
- **Two at once:** the owner's answer first, then getting up, the workout, the drop. In the first hour of a new widget somebody is out walking, whatever has happened.
- **Three of them are the ways into sleep and out of it.** Nobody wakes in the page `sleep`. So the person comes into it only through `asleep` (at bedtime the head sinks, and stays down) and out of it only through `up` or `upShort` (or a finger), whatever the day wants next.
- **Yesterday's person wakes.** If the night made it somebody else, the other one comes while the first still stands there, before setting off (3.5).
- **The hour before bed** is no moment but a page, `seatTired`.

## 4. The film: what the person does

**What there is to see is decided in [acts by reason](2027-01-01-acts-by-reason.md)** (D-UI-36, the evening of 1 January): scenes with a cause, how often each comes, the day's moments, what is out. Rules 1 to 3 and the second column of the table below are the plan of that afternoon and give way to it; rules 4 to 6 and the channels stay. The ones in force are in the film lane's `tools/widget-film/rules.py`: scenes with their cause just before them, no stop without one, and an entry changes on the seats (section 5).

Rules that `score.py` keeps and checks:

1. From the start of one act to the start of the next 5 to 12 s, walking or seated. Asleep 8 to 25 s.
2. Out walking, a stop after every 14 to 26 s (the older man 18 to 30), and never more than 9 s on the spot. A stop has one act, sometimes two; 0.8 to 1.5 s of rest before an act and after it. Every second or third stop has a rest of at least 3 s for a change of entry.
3. No act twice within 60 s, no small act of the walk twice within 25 s, and never the same order of three acts twice in the film.
4. What is true stays true (the action matrix of 23 November): a fine day has no yawn and no nodding off; a tired one has no stretch and no run. No props, no weather.
5. Each act begins and ends in the very picture its neighbours show. No cut, no cross-fade.
6. The film closes: its last tenth goes over into its first, the ground too.

| channel | minutes | what is in it |
| --- | --- | --- |
| `walk` | 20 | out walking on a fine day. In the walk: looks up, looks down, nods along, blinks, glances at us (not the older man), perhaps the child runs a few steps. At the stops: looks far, stretches, scratches the head, strokes the chin, straightens the back, looks up |
| `walkTired` | 10 | the same on a tired day, with yawns and more looking down |
| `seat` | 10 | seated: blinks, looks up, down, nods, turns to us and laughs (not the older man); every two to three minutes gets up, does something, sits down again. Through these the person comes to the seat and leaves it. At least every four minutes a stand of 1.5 s or more: there another person can come |
| `seatTired` | 10 | with nodding off and yawns |
| `sleep` | 10 | asleep: the head has sunk; every minute or two, never in a rhythm, it comes up a little and sinks again. Nobody wakes in it: the person comes to sleep through `asleep` and leaves it through `up`, `upShort` or a finger (3.7) |
| `run` | 1 | a workout (the child and the grown-up; the older man walks): a stand of 1.5 s or more, sets off, a round or two of the walk, the run for three quarters of a minute, the walk, a stop, and a hand on the knee until the breath is back. Afterwards everybody sits |
| `walkAnswers`, `seatAnswers`, `sleepAnswers` | 6, 4, 2, or as many as they need | every answer to a finger, each with a lead-in of at least three rounds of steady walk (or 2 s of rest) and ordinary life behind it up to a rest of 15 s on the seat (asleep: asleep), where the day takes over; the answers out of the walk once for each place of the ground (3.4) |
| `moments` | as many as they need | what is done once when something happens in the owner's day (3.7) |
| `arrive` | 1 | the next one comes up from behind (the child and the grown-up; 3.5): nobody is there, then the next one where the ground has nearly taken them up, some eight seconds of walk, a stop, and a stand in which the day takes over |
| `frames` | - | the single pictures of the walks out and in, and of the one who stays behind (3.5) |

## 5. The table between the bake and the widget

`Widget/DrawnFigure/drawn-film.json`, written by the bake and read by WidgetCore. Lengths of time are tenths of a second, lengths of road pixels of a widget 170 pt high at 3 a point.

```json
{
  "format": "longroad-drawn-film", "version": 1, "fps": 10, "pxPerUnit": 0.21, "scale": 3,
  "shutter": {"font": "LRFilmShutter-Regular", "file": "LRFilmShutter-Regular.ttf"},
  "once": {"font": "LRFilmOnce-Regular", "file": "LRFilmOnce-Regular.ttf", "second": 360000, "from": 720000, "until": 1440000},
  "day": {"evening": 22, "night": 23, "morning": 6},
  "touch": {"soonest": 6, "margin": 15, "wait": 40, "peace": 600, "orders": [[1, 2, 3, 4], [2, 1, 3, 4], [1, 3, 2, 4], [3, 1, 2, 4]]},
  "ages": {
    "child": {
      "tall": 1030,
      "channels": {
        "walk": {
          "font": "LRFilmChildWalk-Regular", "file": "LRFilmChildWalk-Regular.ttf",
          "stills": {"walk": "A", "stand": "B", "seat": "C"},
          "hour": 100, "hours": 6, "minutes": 1,
          "widthPx": 220, "heightPx": 290, "originPx": [120, 286], "tops": {"from": -84, "column": 6, "heights": [0, 120, 210, 120, 0]},
          "moves": true,
          "parts": [
            {"at": 0, "for": 30, "is": "way", "name": "rise"},
            {"at": 30, "for": 5, "is": "rest", "name": "stand"},
            {"at": 35, "for": 32, "is": "way", "name": "start"},
            {"at": 67, "for": 20, "is": "walk", "round": 10, "place": 602, "road": 480},
            {"at": 87, "for": 30, "is": "act", "name": "dashWalk", "walks": true, "round": 10, "place": 1082, "road": 1200},
            {"at": 117, "for": 10, "is": "walk", "round": 10, "place": 842, "road": 240},
            {"at": 127, "for": 23, "is": "way", "name": "stop"},
            {"at": 150, "for": 4, "is": "rest", "name": "stand"},
            {"at": 154, "for": 29, "is": "act", "name": "kneesRest"},
            {"at": 183, "for": 4, "is": "rest", "name": "stand"},
            {"at": 187, "for": 32, "is": "way", "name": "start"},
            {"at": 219, "for": 20, "is": "walk", "round": 10, "place": 602, "road": 480},
            {"at": 239, "for": 23, "is": "way", "name": "stop"},
            {"at": 262, "for": 4, "is": "rest", "name": "stand"},
            {"at": 266, "for": 30, "is": "way", "name": "sit"},
            {"at": 296, "for": 44, "is": "rest", "name": "seat"},
            {"at": 340, "for": 4, "is": "act", "name": "seatBlink"},
            {"at": 344, "for": 256, "is": "rest", "name": "seat"}
          ]
        },
        "walkAnswers": {
          "font": "LRFilmChildAnswers-Regular", "file": "LRFilmChildAnswers-Regular.ttf",
          "stills": {"walk": "A", "stand": "B", "seat": "C"},
          "hour": 740, "hours": 1, "minutes": 2,
          "widthPx": 230, "heightPx": 300, "originPx": [124, 296], "tops": {"from": -84, "column": 6, "heights": [0, 120, 210, 120, 0]},
          "moves": true,
          "parts": [
            {"at": 0, "for": 30, "is": "walk", "round": 10, "place": 602, "road": 720},
            {"at": 30, "for": 30, "is": "act", "name": "waveWalk", "walks": true, "round": 10, "place": 1322, "road": 720},
            {"at": 60, "for": 20, "is": "walk", "round": 10, "place": 602, "road": 480},
            {"at": 80, "for": 23, "is": "way", "name": "stop"},
            {"at": 103, "for": 4, "is": "rest", "name": "stand"},
            {"at": 107, "for": 30, "is": "way", "name": "sit"},
            {"at": 137, "for": 150, "is": "rest", "name": "seat"},

            {"at": 287, "for": 30, "is": "walk", "round": 10, "place": 842, "road": 720},
            {"at": 317, "for": 23, "is": "way", "name": "stop"},
            {"at": 340, "for": 4, "is": "rest", "name": "stand", "place": 480},
            {"at": 344, "for": 34, "is": "act", "name": "laugh"},
            {"at": 378, "for": 7, "is": "rest", "name": "stand", "place": 480},
            {"at": 385, "for": 32, "is": "way", "name": "start"},
            {"at": 417, "for": 23, "is": "way", "name": "stop"},
            {"at": 440, "for": 4, "is": "rest", "name": "stand"},
            {"at": 444, "for": 30, "is": "way", "name": "sit"},
            {"at": 474, "for": 726, "is": "rest", "name": "seat"}
          ]
        },
        "arrive": {
          "font": "LRFilmChildAnswers-Regular", "file": "LRFilmChildAnswers-Regular.ttf",
          "stills": {"walk": "D", "stand": "E"},
          "hour": 760, "hours": 1, "minutes": 1,
          "widthPx": 198, "heightPx": 290, "originPx": [108, 286], "tops": {"from": -84, "column": 6, "heights": [0, 120, 270, 120, 0]},
          "moves": true,
          "parts": [
            {"at": 0, "for": 91, "is": "nobody"},
            {"at": 91, "for": 9, "is": "act", "name": "comes", "walks": true, "round": 10, "first": 0, "place": 0, "road": 98},
            {"at": 100, "for": 1, "is": "walk", "round": 10, "first": 9, "place": 98, "road": 24},
            {"at": 101, "for": 100, "is": "walk", "round": 10, "place": 122, "road": 2400},
            {"at": 201, "for": 23, "is": "way", "name": "stop"},
            {"at": 224, "for": 376, "is": "rest", "name": "stand"}
          ]
        },
        "moments": {
          "font": "LRFilmChildMoments-Regular", "file": "LRFilmChildMoments-Regular.ttf",
          "stills": {"stand": "A", "seat": "B", "sleep": "C"},
          "hour": 780, "hours": 1, "minutes": 1,
          "widthPx": 220, "heightPx": 300, "originPx": [120, 296], "tops": {"from": -84, "column": 6, "heights": [0, 120, 160, 120, 0]},
          "moves": true,
          "parts": [
            {"at": 0, "for": 20, "is": "rest", "name": "sleep"},
            {"at": 20, "for": 24, "is": "way", "name": "wakeUp"},
            {"at": 44, "for": 22, "is": "rest", "name": "seat"},
            {"at": 66, "for": 30, "is": "way", "name": "rise"},
            {"at": 96, "for": 3, "is": "rest", "name": "stand"},
            {"at": 99, "for": 28, "is": "act", "name": "stretch"},
            {"at": 127, "for": 15, "is": "rest", "name": "stand"},
            {"at": 142, "for": 32, "is": "way", "name": "start"},
            {"at": 174, "for": 20, "is": "walk", "round": 10, "place": 602, "road": 480},
            {"at": 194, "for": 23, "is": "way", "name": "stop"},
            {"at": 217, "for": 4, "is": "rest", "name": "stand"},
            {"at": 221, "for": 30, "is": "way", "name": "sit"},
            {"at": 251, "for": 150, "is": "rest", "name": "seat"},

            {"at": 401, "for": 20, "is": "rest", "name": "seat"},
            {"at": 421, "for": 24, "is": "way", "name": "fallAsleep"},
            {"at": 445, "for": 155, "is": "rest", "name": "sleep"}
          ]
        },
        "frames": {
          "font": "LRFilmChildWalk-Regular", "file": "LRFilmChildWalk-Regular.ttf",
          "hour": 800, "hours": 1, "minutes": 60,
          "widthPx": 170, "heightPx": 290, "originPx": [80, 286], "tops": {"from": -80, "column": 6, "heights": [0, 120, 270, 120, 0]}
        }
      },
      "answers": [
        {"name": "wave", "order": 1, "from": "walk", "channel": "walkAnswers", "lead": 0, "act": 30, "calm": 137},
        {"name": "laugh", "order": 2, "from": "walk", "channel": "walkAnswers", "lead": 287, "act": 317, "calm": 474}
      ],
      "moments": [
        {"name": "up", "from": "sleep", "channel": "moments", "begin": 0, "calm": 251, "to": "seat"},
        {"name": "asleep", "from": "seat", "channel": "moments", "begin": 401, "calm": 445, "to": "sleep"}
      ],
      "ground": {
        "strip": 1440, "widthPx": 1160, "heightPx": 144, "originPx": [0, 40], "scale": 2, "stills": {"cut": "A", "full": "B"},
        "shutters": [
          {"font": "LRFilmShutterSmall-Regular", "file": "LRFilmShutterSmall-Regular.ttf", "widthPx": 516},
          {"font": "LRFilmShutterWide-Regular", "file": "LRFilmShutterWide-Regular.ttf", "widthPx": 1160}
        ],
        "fonts": {
          "clear": "LRGroundChildClear-Regular", "cloudy": "LRGroundChildCloudy-Regular", "rain": "LRGroundChildRain-Regular",
          "night": "LRGroundChildNight-Regular", "pale": "LRGroundChildPale-Regular", "pale-night": "LRGroundChildPaleNight-Regular"
        },
        "below": {
          "clear": [[136, "#c9b183"], [150, "#b8a06f"]], "cloudy": [[136, "#b9a884"], [150, "#a89770"]], "rain": [[136, "#a29a86"], [150, "#918972"]],
          "night": [[136, "#4b4a52"], [150, "#403f48"]], "pale": [[136, "#d8d0bd"], [150, "#ccc3ad"]], "pale-night": [[136, "#56555a"], [150, "#4a494f"]]
        }
      },
      "passage": {
        "walkOut": {"first": 0, "for": 46, "x": [5, 11, 20, 33, 48, 65, 83, 102, 122, 142, 162, 182, 201, 220, 239, 258, 278, 298, 319, 340, 362, 385, 409, 433, 458, 482, 506, 530, 554, 578, 602, 626, 650, 674, 698, 722, 746, 770, 794, 818, 842, 866, 890, 914, 938, 962]},
        "comeUp": {"first": 92, "for": 21, "x": [-478, -454, -430, -406, -382, -358, -334, -310, -286, -262, -238, -214, -190, -166, -142, -118, -95, -75, -57, -41, -28]},
        "arrive": {"channel": "arrive", "from": 0, "comes": 91, "film": 96, "level": 100, "calm": 224}
      }
    }
  }
}
```

The example is a whole table that adds up, with films of one minute and one age; the real films are as long as section 4 says. The widget's tests read it out of this page, so it is what the reader takes.

- **A channel's font.** Each channel has its own `font`, `file` and `stills`: the characters of that very font that show one picture standing still, in that channel's tile. Several channels may name the same font. The hours are different over all channels of an age.
- **A line of a font**, as the widget lays it out: the em is the tile's height (the strip's, the shutter's), ascent one em, no descent, no gap. The picture is the end of the line, one glyph or several side by side, together as wide as the tile, or as the shutter's `widthPx` or square; the same for a
  character that stands still, which is the whole line. What stands before the picture is blank and together at most nine heights wide (digits that no rule has taken).
- **A lane's hours.** Channel c, lane j = p + 10b: from hour `hour + hours · j`, `hours` of them. Its timer's value at the film's tenth n: 3,600 · (that hour) + ⌊(n − p) / 10⌋. The film repeats after `minutes`; an entry may live until its first lane leaves its hours.
- **A channel's tile.** One for all its pictures, never wider than high: the shutter that opens it is a square as high as the tile. `originPx`: the point he stands on in it. `tops`: how high he comes over that point, in columns `column` wide from `from` on, in the posture he is
  in there most of the time: walking and standing in the channels in which he walks, seated in those in which he sits or sleeps, and in `moments` all his rests together, because there he does both. No act and no way is counted, so a raised arm is not: a finger finds him in these columns, and the three
  pencil strokes that answer it stand 5 points over the highest of them, by his hair.
- **Standing still.** For every posture in which an age rests, and for the one it is in for most of a channel, one of its fonts has the character (`stills`): with Reduce Motion, in the gallery and at the very end of a timeline that picture stands for the film, and for a moment, or for the one who comes, the posture it ends in. `walk` is the first
  picture of the round, `stand`, `seat` and `sleep` are the rests themselves, pixel for pixel. `sleep` is the person seated with the head sunk: at this size nobody sees closed eyes.
- **The channels** are those of section 4, by these names, an age without one that it does not need: `walk`, `walkTired`, `seat`, `seatTired`, `sleep`, `run`, `walkAnswers`, `seatAnswers`, `sleepAnswers`, `moments`, `arrive`, `frames`.
- **`frames`** is a channel like the others, with one hour, 60 minutes and no `parts`: the single pictures of the walks out and in, and of the one who stays behind (3.5). Its tile has room for these alone, and says how far somebody reaches before the place he stands on and behind it.
- **Parts** follow each other without a gap from 0 to the channel's end.
  - `walk`: whole rounds from the round's first picture, steady, so that another film can go on in the same step. Only after the ground has taken up the next one does it begin elsewhere: `first` is the round's picture it begins with (0 when it is missing), and the rest of that round is a part of its own. The run is an
    act that walks, or a `walk` with `"name": "run"`: in the channel `run` the widget takes whatever goes round for it.
  - `act` with `walks`: in the walk, its rounds in step with it: it begins and ends with a whole round, but for `comes` (see `arrive`), which goes over into the walk in the middle of one. `act` without: on the spot. Inside an act that walks the ground may go back unevenly, as in the child's dash (24, 33, 45, 33 px a tenth): it is one part all the same, `place` and `road` say where it begins and how far it
    goes in all, and nobody asks for the tenths between. No entry begins inside an act, and a finger that comes during one is answered when it is over.
  - `way`: from one posture to another.
  - `rest`: one picture all the time, its `name` the posture (`stand`, `seat`, `sleep`); a blink is an act. An entry changes only in a rest of at least 15 with the ground at 0.
  - **Doors.** The day comes into a film and leaves it only through such rests. In every film of the day (`walk`, `walkTired`, `seat`, `seatTired`, `sleep`, `run`) the next one begins 180 seconds after the last one ended, at the latest, the film going round; until then the day's changes and its moments wait. In `walk` and
    `walkTired` they are the seats: a stand there is as short as it likes, for with nothing in it a long one would be a bare stop. In `seat` and `seatTired` there is besides, every 240 seconds at the latest, a stand of at least 15: there another person can come, and from there he sets off for a workout. `run` has such a
    stand where its film begins. `sleep` rests in sleep alone.
  - **Ways.** From every rest of the day a way leads to everything else of it, through the seat: a film is left and entered by the same picture. Only between the seat and sleep there is none in the films; the moments `asleep`, `up` and `upShort` are the ways there.
  - `nobody`: nobody is in the picture, and the ground lies at 0: its lanes show the strip whole, as at every rest (the strip under them is cut, so without them the bank would be gone). Only `arrive` has such a part.
- **The ground's place.** In a `walk` it is, at the part's tenth i, `place + ⌊(2 · road · i + for) / (2 · for)⌋`, modulo `strip`; an act that walks begins at its `place`. The next stretch, walk or act, goes on where the last one ends: at `place + road`, modulo `strip`. At every rest it is 0, but in a rest inside an answer or a moment, which then says its `place`. Where a walk begins in the middle of a round the formula is true
  of its first tenth and its end: between them the steps are the round's own.
- **Answers.** `lead`: from where he walks (or rests) steadily; `act`: where the answer begins, at least three rounds (or 20 tenths of rest) after it, because it begins 1.8 s after the finger or up to a round of his walk later (2.8 s, the older man's 3.3); `calm`: the rest of at least 150 where the day takes over. It does in the first second of it; fifteen are there because the system may be late, and in the next part of the film the person would answer once more though nobody has touched them. `order` is the place in a row of touches, as in `life.json` today. Several answers with the
  same `from` and `order` are the same answer with the ground at different places; the widget takes the one whose ground fits.
- **Moments** (3.7) are answers without a finger, a row each, and one for each posture the person can be found in. `begin`: in a rest in the posture `from`, the ground at 0, with 15 tenths of it or more still to come; `calm`: as in an answer, a rest of 150 or more with the ground at 0, in the posture `to`, where the day takes over. What lies between is one
  piece, and nothing of the day changes in it. Each has rests of its own: what the one ends in is not what the next one begins in, though they may follow each other. `name` says when it is played, and no other is read:

  | name | when | from | to |
  | --- | --- | --- | --- |
  | `up` | the owner is up: wakes, gets up, sets off | `sleep` | `seat` |
  | `upShort` | the same, to a day with little energy | `sleep` | `seat` |
  | `asleep` | bedtime: the head sinks and stays down | `seat` | `sleep` |
  | `workoutOver` | a hard or long workout is over | `stand` (out of the run), `seat` | `seat` |
  | `energyDrops` | the energy the day is predicted to have goes down a band | `seat`, `stand` | `seat` |
  | `saidGood`, `saidTired` | the owner says how they feel; the scene at about 4, 30 and 90 s | `stand`, `seat` | `seat` |

  In `up` and `upShort` the person stands for at least 15 after getting up, the ground at 0, before setting off: there another person comes, if the night has made one. An age that sleeps has `asleep` and `up`, or it could not get there and back; any other moment it has no row for, or none out of the posture the person is in, is not played, and the page changes without it.
- **`day` and `touch`** are `life.json`'s, copied. From `day` the widget takes `evening` and `night`, for somebody whose usual bedtime it does not know; when the person gets up is the owner's affair (3.7), so `morning` is not read any more and may stay or go. From `touch` it takes `peace` and `orders`; when an answer begins is its own affair (3.3).
- **The ground** has the channels of his font with the same hours, for those that move (`moves`). Its fonts go by the names of `SceneCoastLight`'s strips, each file by its font's name. `stills`: the characters that are the sharp strip from place 0 on, `cut` the one that lies under the lanes, `full`
  the one that is shown alone. `originPx`: the widget's left edge and the line he walks on. `scale`: the pixels a point the moving lanes are drawn with. `shutters`: full in even seconds and empty in odd ones, as high as the tile, for widgets up to `widthPx` wide. `below`: for each light the colours of the
  still ground that runs on under the strip: from the line he walks on down to the first row the first colour, evenly from each row's to the next one's, under the last row the last.
- **The dashes of a road not known** are in the pale strips (`pale`, `pale-night`) themselves. The widget draws none over a ground that goes back: they would stand still and march on the spot. Along the line he walks on, as the widget draws them today (`SceneTheme.dashedGroundPattern`,
  6 points and a gap of 4), but twice as long: at 21 or 24 px a tenth the short ones seem to creep forward. 36 px of every 60 from place 0 on, 4.5 px thick with round ends, `#2B2620` at 0.6 by day, `#F2EAD8` at 0.6 at night. The same for all ages up to the twentieth, and from 1,200 px on spread evenly to the strip's end
  (1,440, 1,498 or 1,278 px), so that they join where it begins again. Where the ground goes more than 30 px a tenth, in the child's dash and in a run, they are one faint line.
- **Passage.** The pictures that are opened once, in lists that are each a whole way: from the place until the person is out of the widest widget, or from outside of it to the place (460 px behind the place, 940 before it). The widget takes of a list what can be seen in its own width. `x`: where each picture stands on the screen, px from the place along the
  road. `at`: when each is due, in tenths from the first one's, which is 0; when it is missing, one after the other. `for`: how many tenths the list lasts; its last picture stands until then. The pictures are read from `frames`, two values (seconds) a picture: at `first + 2i` the picture before it in the list, standing where it stood, seen from picture i's place; at `first + 2i + 1`
  picture i. An age has the lists of what it can do; the youngest never comes after somebody younger, the oldest never goes ahead.
  - `walkOut` (child, grown-up): sets off from the place and walks out at the right, over the resting ground. Until the first picture the stand is there, so the first ones, in which nobody has moved yet, are left out.
  - `walkIn` (grown-up, older man): comes from the left over the resting ground, stops, and stands at the place, `x` 0; after `for` tenths the stand itself is there, for the day to take over. The older man's has `at`: every second picture where he is more than 300 px before the place, and where he stands and settles:
    `{"first": 200, "for": 58, "at": [0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 19, 20, …, 50, 51, 53, 55, 57], "x": [-465, -446, -427, -408, -389, -370, -351, -332, -314, -295, -285, -276, …, -1, 0, 0, 0, 0]}`.
  - `comeUp` (child, grown-up): comes from the left while the ground rests, then while it gathers speed. Its last picture is the first one the film shows (`film`), 20 to 30 px before the place: both are there for a moment, the same picture at the same place.
  - `behind`, by the age of the next one, each younger than the one who stays: `{"child": {"first": 84, "for": 24, "x": [-1, -5, -11, -19, -30, -43, -59, -77, -98, -122, …]}}`. All of it is the stand, and `x` is the ground's own way under the next one: its first picture is due a tenth after `comes`.
  - `arrive` (the ages that have `comeUp`): in `channel` nobody is in the picture from `from` on, for 80 tenths or more, the ground at 0. At `comes` the ground begins to gather speed, under an act that walks, with the name `comes`; in its tenths before `film` the font still shows nobody, from `film` on the next one. At `level` the next one is at the place and the ground runs at the
    walk's own pace: 8 s or more of plain walk, in which the one who stays behind goes out of the picture. `calm`: a rest of 150 or more, in the stand, where the day takes over.
- **`once`** is a shutter like the other one, a square as high as the tile, that is full in the one second `second` and in no other second up to `from`, full from the second `from` on for fifty hours or more, full for the fifty hours before the second `until`, and empty from `until` on. (So with these numbers: full at 100:00:00 and
  from 200:00:00 to 399:59:59.)

A word that is missing here is asked for, not guessed: this section belongs to the swift lane, and it is changed first.

## 6. Budgets

| | at the most |
| --- | --- |
| timers in an entry | 120, and the still strip, which is none; while somebody goes or comes 260 |
| layers (texts × tile × 4 bytes, the tile as large as it is laid out) | small 30 MB, medium 35; while somebody goes or comes 40 |
| timers in a timeline | 800; 600 after a touch; 240 in the first ones of a widget or a build |
| fonts | 45 MB in all, 45 files, and every one under 5 MiB (the repository check asks for Roger's yes above that) |
| the widget's process | 30 MB (the simulator's check reads it) |

**Why 40 and not more.** Beta 1.0.0 (2062.2), on the phone from 20 to 23 November 2026, had entries of 300 texts and 38 MB by the same count. Roger saw it black, and the person stuck for seconds. So 260 texts and 40 MB are the edge of what we have seen a phone do, for one entry that is there for less than 20 seconds, once a
morning. It is the one scene in which a stall must not happen. Where it does not fit, something is drawn with fewer pixels, and the limit stays.

## 7. Who does what

| lane | branch | what it owns |
| --- | --- | --- |
| film | `claude/widget-film` | `tools/widget-film/` (score, ground, preview film, fonts, table, checks); the strips |
| acts | `claude/widget-film-acts` | new packs in `tools/widget-bake/drawn-actions/`: looks up, looks down, nods, walking blinks, the sleeping head; the older man's set |
| swift | `claude/widget-film-swift` | `Sources/WidgetCore/DrawnFilm*.swift`, `Widget/DrawnFigure/DrawnFilm*.swift`, their tests, the simulator check |

The engine of 2932.2 stays where it is until the new one has walked on a Mac; then the old one goes, with its 245 fonts.

## 8. Checks

**Here:** HarfBuzz over every lane, minute and second of every font, against the score; the pictures read back from the fonts; the lanes played at 1 ms, on time and up to 100 ms late; the planted shoe against the ground on all four roads (at most 0.5 pt a step); every seam of the film picture by picture; the rules of section 4; days simulated at every age and
state (never an entry that changes while something moves, never more than the budgets); types and SIL as always.

**On the Mac:** the simulator check films the widget (`simctl io recordVideo`) for a minute and over one tap. It fails where the picture stands for more than 0.3 s while he walks, where the ground does not go back, and where an entry's change shows. It looks for digits with the largest font there is: every letter of ours that is no picture is empty, but where the system's own process could not load a font, its stand-in would write "412:07:38". And it tries one line with a clear colour:
if the pictures in the letters are still drawn then, every text of ours gets one, and no stand-in can ever be seen.

## 9. The film for Roger

About 80 seconds, a phone's shape, as the widget will look, in chapters: the road goes with the steps and stops with them; something every ten seconds; the older man on a hill; a touch; the two changes of the person. What is in the film is what goes in; if something is left out or changed afterwards, Roger is told in one plain sentence.
