# The picture alone: Home without words, a widget with somebody alive in it, and a softer sky

Date: 26 December 2026 (Seattle), about 00:50. Lead branch: `claude/coast-and-pages`. Lanes: `claude/quiet-home` (section 2), `claude/soft-sky` (section 3), `claude/coast-ground` (running; 4.6),
`claude/living-widget` (section 4), `claude/living-actions` (section 5), later the last polish of the pages (section 6).
What stood before: [2026-12-25-coast-and-pages.md](2026-12-25-coast-and-pages.md). **Where this plan differs from it, this plan wins.** Freeze: 8 January.

## 1. What the owner asked for

Roger, 26 December 2026, about 00:01 Seattle (in full, because the lanes build from it):

> 我还是觉得那个就是在主页的 focus 50 minutes 这个没人会实际去使用，我觉得这个按钮也去掉，就是 how do you feel 留下一个那个笔记本的 icon 就行了。我说白了也没人会去记录，但是如果有人想记录的话，可以就是很简约的
> 帮他记一下，主要是就是保留那个吧台来显示说可以上滑来看一些详细的信息。然后这些信息的话，我不要展现的过于花哨了，像我觉得你现在更新就可能挺好的。我觉得对我觉得你现在的更新就挺好，但是就是 UI 还可以再跟进一下，
> 包括最上面 take a 25 minutes walk for example， 这个就有点多余，因为就显得有点不简洁嘛。然后右上角的那个 icon 就是显示 detail， 我觉得你就不用写 details 了。然后我还想确保就是它的 widget 的交互也是能就是如此的
> 这么变动，或者说至少现在没变动，如果是因为软件没有更新足够的话，我的意思是动作包没有更新足够的话，那以后它一定是要它的 widget 桌面小组件 widget 一定是要交互性拉满，多变性拉满，而且能体现这个人是活人的，就是这是
> 对于 widget 和我们核心卖点的一个主要的要求。然后同时我还不太喜欢就是这个手机界面里这个太阳和云朵的这个画，我觉得因为它这个画的风格有点突兀，所以你看看能不能稍微改一下画风，把它做得好一点。然后 widget 的话，
> 你就不要有其他的文字了，就是显示背景啊、人啊什么的，就是完全就是个画面。我想要用户觉得就是养了一个桌面宠物，大概是这么一个效果。

In English, as decisions:

- **Home (D-UI-30):** no focus button (nobody will use it there); "How do you feel?" shrinks to the notebook icon, and whoever wants to note something does it in the simplest way; the bar at the foot stays, because
  it says that one can pull up for details; the sentence at the top ("Take a 25-min walk") goes, it makes the page less clean; at the upper right the icon alone opens the details, without the word.
- **The pages:** good as they are now, not to be made showy; the finish can go one step further.
- **The widget (D-UI-31):** no words at all, a picture of the background and the person; people should feel they keep a pet on their desktop. Interactivity and variety at the maximum, and he must read as somebody alive:
  this is the main demand on the widget, and the product's core selling point. If today's actions are too few for it, new ones come.
- **The sun and the clouds (D-UI-32):** the way they are painted stands out; change the style so that they fit.

About ten minutes later, on money: up to 40 US dollars until he is back, spent only on a step that is decided and ripe, never on trying things out; "也要避免之前我们踩过的坑，比如说人物悬浮啊，或者是动作不自然啊，或者是完全没有交互性、
没有设计感啊之类的" (avoid the pits we fell into: a person who floats, unnatural movement, no interactivity, no sense of design).

He is travelling. Nothing here waits for him but this: **new drawn actions are shown to him as videos before they are merged** (his rule of 14 December: "在正式融入代码之前，记得把视频给我过一下目，等我批准再说"). They are built
complete on their own branch, so that his yes is one merge.

## 2. Home is the picture (lane `claude/quiet-home`)

### 2.1 What stands on the scene Home

| Place | What | Touch |
| --- | --- | --- |
| Upper left | the date, small, as now (on a sample day the stamp) | none |
| Upper right | **one icon**, no word: Details | opens Details |
| The picture | the coast, the sky's piece, the person, the road | the part's page, as now (D-UI-29) |
| Foot, middle | the grabber; under it, until the first touch and for one day at most, the line "Tap the road, the sky or the person" | pull or tap: Details |
| Foot, right | **a notebook icon**, no word | the quick note (2.3) |

Nothing else on an ordinary day: no sentence, no focus button, no card at the foot, no settings icon. Both icons are drawn alike (the notebook's pen marks, the ink of their zone of the picture, 44 by 44 pt to touch), and speak under
VoiceOver ("Details", "How do you feel?").

The picture takes the room that is free now: with no sentence and no card the person may stand a little lower and larger. The lane tries it in composed pictures (at most 15 per cent larger; the road's low end stays over the
grabber; every clearance test holds) and shows before and after.

### 2.2 Where the rest goes

- **The day's sentence** ("Take a 25-min walk", "Take it easy today") is the first line of Details, under the tabs of Today: one line of the page's own text, no card, no label.
- **Focus** starts from one quiet row at the end of Details' Today ("Focus timer"), and from Shortcuts as now. Nothing about the sessions changes. While one runs, Home shows what it shows today (its words, its row with the time and
  "End"): that is a thing somebody started, and it needs its end.
- **Settings** opens from Details: its icon stands in Details' header, beside the close button. On the first screen of a fresh install and in "How it works" nothing changes.
- **Words that ask for something stay on Home, and only those:** Health not yet asked for, readings that cannot be read, the first days' setup, a trial that ends (small, one line with its link), a landing card from a notification. A
  state that only comments on the day (the subtitle, the notice that he is still learning) goes to Details.
- **The first screen after install** keeps its one sentence and its two buttons: it is the only place where the app says what it is.
- The public build's classic Home is not touched.

### 2.3 The quick note

A touch on the notebook icon opens a small sheet, as high as its content: "How do you feel?", the five faces in a row, and one quiet line "Not feeling well today". **One touch on a face keeps the note and closes the sheet**; the
haptic and the closing are the answer. Opened again the same day, the face chosen last is ringed; another touch replaces it as a new note, as the model does now. The line "Not feeling well today" sets the mark there is today (with its
"Feeling better" and "Added by mistake, delete" once it is set). The question about energy, with its five boxes and Save, stays where it helps: on the Energy page, whose link opens the sheet there is now.

### 2.4 Proof

Every state of today's table (`docs/handoffs/coast-home.md`, "What stands on Home, in every state") has a line in the lane's note saying what it is now. The UI tests follow; the screenshot tour's names stay where the picture is the
same thing. Pictures: composed from the real numbers at 402 by 874 and 375 by 667 points, day, night, a steep road, the largest text.

## 3. The sky in the coast's paint (lane `claude/soft-sky`)

Today the sun is an even yellow disc with a broken ink line round it and twelve orange strokes; the cloud a grey shape with the same line. The coast behind them is wet watercolour without a line: they look stuck on.

- **What they become:** the same signs, painted as the bay is. The sun a warm, pale disc whose paint is a little denser at its edge, with a wide, very soft light round it that runs out into the sky; no line, no strokes. The cloud a wide,
  low bank of two or three washes, light above and grey-blue below, its lower edge soft and its upper edge with one or two hard wet borders. Rain as a soft slanting veil with a few fine darker threads. The moon a pale
  crescent with the same soft light and two or three small stars. At night and at dusk in that light's colours.
- **They stay signs.** Sun, sun behind cloud, rain cloud: told apart at a glance in the small widget (the piece is about 34 pt there) and by somebody who does not see colours well (shape and lightness, not hue alone).
- **Painted by our own code**, not by an image model: D-UI-27 allows AI-made imagery for this one bay and nothing more. `tools/watercolor-art/` has the washes, the paper grain and the edges to start from; the bay's own colours are measured from
  the plate.
- Everywhere the pieces are drawn: Home, the pages' headers, Details' cards, the widget, the classic Home if they look right there too (else the classic keeps its own). Their life (the drift, the light) stays.
- **Three directions first,** side by side on the real pictures (Home by day, cloudy, in the rain, at dusk, at night; the small and the medium widget; Details' card), then one of them finished. The lead chooses.

## 4. The widget: somebody lives there (lanes `claude/coast-ground`, `claude/living-widget`)

### 4.1 What one sees

The coast, the sky's piece, the person. No word, no button, no number, in no state. He is larger: **0.6 of the widget's height** (102 pt for the grown-up in a widget of 170; today 76). He walks his road; now and then he stops, does something, and
goes on. In the evening he sits down and looks at the sea. At night he sleeps, sitting. Touched, he answers. Two looks at the widget, minutes apart, almost never show the same thing.

What his age, his gait, the hill and the sky mean stays as it is: they are the day's state. What he does in between is his own life and never says anything false: a tired gesture only on a tired day (a fine person does not yawn), no
umbrella, no props (his decisions of 23 November, [the action matrix](2026-11-24-action-packs-matrix.md)).

### 4.2 The engine: any action on twenty lanes

What works on the phone since November is kept to the letter: relay lanes at 10 frames a second, each a picture timer between two shutters, two lanes drawing every moment, any timer allowed to be 100 ms late, binary alpha
([widget-animation.md](../handoffs/widget-animation.md)). New is only how many lanes an action needs.

- **Today** an action of L seconds that plays once in a period needs a lane for every frame, 10 L lanes: ten seconds are 100 lanes and 300 texts.
- **From now on** lane i of twenty draws frames i, i + 20, i + 40 …: its picture timer's seconds value 2k − 1 shows frame i − 1 + 20 k and the value 2k shows frame i + 20 k, exactly as in a loop of two seconds. The picture for the next window
  is there 0.9 s before the window opens, as in the loops. So **an action of any length up to a minute takes 20 lanes, 60 texts.**
- **Shutters:** a loop's shutter shows its square on every even value. A *train* font shows it on the even values 0, 2, … 2(n − 1) and is blank for the rest: n windows, then silence for the rest of the minute. A train that repeats after 30 s does for
  two scenes a minute. Each is a font of about 1 KB.
- **The pause of the walk** while he does something else is the same train: the walk's lanes play the windows before and after it.
- **Chain fonts:** several lanes share a font, so each picture is stored once (today twice, and in loops of one second four times). Pictures with a palette of 256 colours if the eye sees no difference at true size.
- **Joins:** an action begins and ends on a picture the neighbour also draws (the walk's first frame; the standing or the seated rest), so a timer that is late shows a picture that was due.
- **Rests** (standing, sitting) are held pictures (a plain text between two shutters), with a blink now and then. Standing still is one picture and costs nothing.
- **Hard limits, tested:** at most 300 texts and 60 MB of layers an entry (the most the phone has drawn is 300 and 38 MB; the larger person needs more), at most 12 moving entries a timeline, the fonts under the cap of 25,000,000 bytes,
  and well under it if the palette holds.

### 4.3 A minute, and a day

- An entry is **a minute that repeats**: what he does on the whole (walks; sits by the road in the evening and when the day keeps him seated; runs where today he runs; sleeps at night) and up to two short scenes, about half a minute apart,
  never the same two in a row. Some scenes happen on the way (he looks at us and walks on); others from a stop: his own steps to a stand, he stands, does it, stands, sets off.
- Which scenes: from a table (age, state, time of day, weight, rest before it may come again), drawn from the date, the quarter of an hour and his age, so the same on every process and every reload. The names and packs are those of
  `tools/drawn-moves/moves.json`, so the app's Home and the widget share them.
- A new minute about every quarter of an hour; the timeline is asked for again within two hours. Entries change only while both show him doing the same thing in the same phase.
- Walking to sitting, sitting to walking, falling asleep: drawn, never a cut. The change is an entry of its own, shorter than a minute.
- **Asleep:** from his bedtime where it is known, else 23:00, to the hour the day's picture changes in the morning: seated, eyes closed; about once a minute he opens them, looks, and closes them.

### 4.4 A touch

- **At once, with the finger:** three short pencil strokes over his head (the toggle's other state, which WidgetKit has drawn already). No word.
- **Then he answers, and never makes one wait for a stop.** The touch is stored; the new timeline goes on with the same steps, and at the walk's next first picture (within about a second and a half) the answer begins, in the middle of his walk. (A stop
  first would take the grown-up two and a half seconds and the older man five before anything answered.) A scene that runs is finished first.
- **Touches in a row grow:** (1) he turns his head to us and **waves as he walks on**; (2) he **starts, stops and laughs**: the action itself brings him from the walk to a stand; (3) standing, he does **his best trick**; (4) then he has had **enough**, shows it,
  kindly, and sets off. After about a minute of peace it starts again from the wave. Each age has its own way. Seated, he waves from where he sits; the next touch makes him laugh there.
- Asleep, he opens his eyes, looks round, and falls asleep again.
- A touch beside him opens the app. A second touch while he answers counts and is answered after it.
- VoiceOver keeps the words the widget said until today (what the day is like, the numbers), as its label.
- The Internal build notes how long it took from the touch to the new picture (the stopwatch).

### 4.5 In this order, each layer able to go without the next

1. No words, the larger person, the ticks, the engine with the actions there are.
2. Scenes, the day, the touches.
3. The new actions (section 5).
4. The moving ground (4.6).

Every layer has its own switch in the Internal build ("Widget clip (beta)"), and the build whose widget does not move (`LONGROAD_STILL_WIDGET`) keeps working.

### 4.6 The ground moves back under him

`claude/coast-ground` proves it now for one walk: one strip of path and grass, moved by blank glyphs, on its own 20 low lanes, at an even pace; he sways by the difference, so his shoe stays on one stone. In the engine:

- The ground stands still while he stands: its lanes pause as the walk's do, and one held strip stands in their place. Because the ground's lanes go on by the clock, **a pause of the ground lasts a whole number of the strip's own periods** (six
  seconds for the grown-up's walk): the rests in a scene are as long as that asks.
- While he brakes and sets off, the ground still knows only "even pace" and "still": the braking and the first steps are his own movement in the picture, a few points back and forth, as a camera that stops a little before him. No shoe slides.
- It is switched on for all when the proof holds and Roger has seen the video.

## 5. The actions (lane `claude/living-actions`)

### 5.1 What there is, for nothing

- Child: walk, run, stand, hands on knees, seat, two yawns, and in sequence A a slow stop, a stretch and a setting off.
- Grown-up: walk, run, stand and seat with a blink, stop, set off, sit down, get up.
- Older man: walk, stand and seat with a blink, stop, set off, sit down, get up; and in a clip of 14 December he nods off twice, seated.
- Asleep: the closed eyes of the blinks.

### 5.2 What is worth drawing

Each reads at a hundred points' height from the outline of the body alone, lasts 1.2 to 4 seconds as played, and begins and ends on a picture his neighbours draw too: W is the walk's first picture, S the standing rest, T the seated rest of his age.

| | From, to | Child | Grown-up | Older man |
| --- | --- | --- | --- | --- |
| **1. Touched** | W, W | walks on, turns his head to us, waves with his arm high | walks on, looks at us, waves at the height of his head | walks on with his cane, looks at us, waves the free hand |
| **2. Again** | W, S | jumps with fright, stops, giggles behind his hand | a start, stops, laughs | a start, stops, laughs with his shoulders |
| **3. His trick** | S, S | jumps for joy, both arms up, twice | a few loose dance steps on the spot | taps the cane twice and does a little jig |
| **4. Enough** | S, S | folds his arms and turns his head away | raises a flat hand: that will do | wags a finger, smiling |
| **Seated, touched** | T, T | waves from the ground | the same | the same |
| **By himself, on the way** | W, W | a look at us and a smile | the same | the same |
| **By himself, from a stop** | S, S | looks far out, a hand over the eyes; scratches his head | looks far out; stretches; scratches his head | looks far out; a hand on his back, straightens up; strokes his chin |
| **Tired days** | S, S | (yawns already) | yawns | yawns |
| **Evening** | S, T; T, S; T, T | sits down; gets up; nods off | nods off | (nods off already) |
| **Touched while standing** | S, S | waves | waves | waves |

### 5.3 How, and at what price

The way of 14 to 16 December (its record is `docs/specs/ui-mocks/v4-motion-2026-12-15/README.md` on the branch `claude/v4-motion`): the rest picture on blue as first and last frame, `google/veo-3.1-fast` at 0.10 US dollars a second, four seconds, so
0.40 a take; matte, ground, retiming and joins by our own tools.

- **Stage 0, free:** the pieces of 5.1 cut and joined to one rest per age.
- **Stage 1, at most 2 dollars:** the first answer, the wave on the way, one age after the other: it holds the two things never tried, the face turned to us and an action that joins the walk at both ends. The lead looks. Only if the recipe holds, stage 2.
- **Stage 2, at most 9 dollars:** the other answers to a touch (rows 2 to 5). **Stage 3, at most 11 dollars:** by himself, tired, evening, in the table's order.
- One take each; a second only for a fault that our tools cannot mend; a third only with changed words. Stop at 36 dollars whatever is open. A ledger of every call.

**An action goes on only if it passes all of this:**

1. The soles stand: at most 1.5 px of drift at the pack's scale while a foot is planted; no floating, no sinking; the cane's tip planted or clearly lifted, the cane straight and whole. On the way: whole steps of the walk's own pace, and the planted foot goes
   back as fast as in the walk (within 8 per cent), so that he stays on the ground that moves with him.
2. The body keeps its size (head within 2 per cent), no swelling chest or belly, no breathing, the scarf hangs.
3. The mouth does not talk; the eyes are open unless he blinks, laughs or sleeps.
4. No jump at either end (no step larger than 1.3 times its neighbours), no cross-fade, no freeze of more than 0.4 s inside. The face that turns to us is drawn as well as his profile: two even eyes, the same nose, mouth and hair, and he is still himself.
5. It moves like a person: a small wind-up, the action, a settling; the weight goes with it.
6. At a hundred points and ten frames a second somebody who does not know the list says what he is doing.

### 5.4 What Roger sees

One video an age: the widget at true size on a Home Screen, he walks, stops, does each action, goes on; and a sheet with the names. His yes, action by action, lets them in.

## 6. The pages and Details, one more step of finish

After sections 2 and 3 have landed: the first line of Details (2.2), Settings in its header, the new sky's pieces on the cards; spacing, alignment and hierarchy read once more at 402 and 375 points, in the dark, in the largest text, against
the plan of 25 December. Nothing new is added; what can go, goes.

## 7. Joining

The lead merges each lane when its checks and pictures hold; then one independent review of the joined tree; the full Linux suite and all type-checks on the last tree; the sample page and its copy; the papers; then
`claude/clear-first-minute` and a new hash for the main line. A Mac round and a phone are still owed for everything since Beta 2258.2.
