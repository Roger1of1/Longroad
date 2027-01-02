# The widget's film out of whole takes

What this is: the acts of the person in the widget's film (a wave, a jump, a stretch, a run ...) cut as whole-body takes at thirty pictures a second, instead of a head and an arm
laid on an old body. One picture of a take is one picture of the clip. The code is in `tools/widget-film/takes/`; the pictures it makes are large and are not in the repository.

## State

(Seattle time; the lane's branch is `claude/widget-film-takes`.)

- **2 January 2027, 06:05.** Done and final: the child's set, the grown-up's and the older man's.
  - **Child:** the wave out of the walk (78 pictures), the jump (72), the dash (63 pictures, 2.1 s), the long dash (123, 4.1 s), and for a workout the way into the run (45), the round
    (`child.run`, 60 drawings) and the way out (18); the thirty drawings of his walk without the brown patch on the coat (`child.walk`), and his two stills (`child.stand`, `child.seat`). The
    walk's smile goes through all of them, and through the film's own stop, start and sitting down (`mend.py` lays it there), without a break; only seated he keeps the small flat line.
  - **Grown-up:** the stretch (93), the wave out of the walk (75), the dance (78), the jog (66 pictures, 2.2 s), the long jog (126, 4.2 s), and for a workout the way into the run (12), the
    round (`middle.run`, 30 drawings) and the way out (24).
  - **Older man:** the wave out of the walk (90), the bow (78), the back stretch (81), the yawn (72). He never looks as if he suffered: in the back stretch the take opens his mouth wide
    with his head back, and he keeps his small smile instead (`old_face.py`).
  - Next: the laugh (out of the walk into the stand) and "enough" for all three, the grown-up's yawn, the nodding off.
- The child's run pack (`drawn-ages/child-run4-2s`) has a fault of its own: from drawing 40 to 59 the near arm stays behind for a step too long (six steps, the arm swings with four). `child.run`
  leaves that stretch out: drawings 0 to 39, then 20 to 39 once more, run into each other over three pictures.

## How it is made

| File | What it does |
| --- | --- |
| `stage.py` | The raw take off its blue ground, the widget's own drawings beside it at the same size, and moving a picture by its optical flow. |
| `feet.py` | Where the soles are, how far a planted shoe goes back from picture to picture: the way of the road. |
| `join.py` | Two drawings of one pose run into each other (`meld`), pictures between two near poses, a clip put together out of runs of takes (`Row`). |
| `heads.py` | The whole turn of a head out of one take, laid under the collar of one still body of another take of the same age. |
| `colour.py` | The brown patch on the coat evened out, and each of his things brought to the walk's own colours, slowly over time. |
| `face.py` | The child's smile out of his walk, laid on every picture that shows him from the side: where his head lies there is found by fitting the walk's head on it. |
| `dress.py` | What the takes invent, taken out: the grown-up's shirt and tie, the lilac in a hand that moves fast. |
| `cane.py` | The older man's far hand on the cane wherever the near one is away from it, out of a picture in which the take shows it. |
| `swing.py` | The older man's yawn, which the take has on twos: the arm between two of its pictures, carried by points read by hand, and the hand's own colours. |
| `old_face.py` | The older man's face in two takes: no far glass beyond his nose as he bows, and his mouth shut and smiling in the back stretch. |
| `mend.py` | Stills and finished clips of others brought to the walk's colours and smile, in place (`mend.py stills`, `mend.py child.stop`). |
| `marks.py`, `jogger.py` | The grown-up's run: his belt and shoes, marked by hand; and the eighty points by which he goes from the walk into the run and back, each of his layers bent by itself (coat, slit, legs, arms, scarf). The wave's last four pictures come into the walk the same way. |
| `bridge.py` | The pictures between a walk and a run: body, near arm and the scarf's tail are layers; some sixty points read by hand in one drawing are followed through its neighbours; both drawings are bent to a pose between them and only then run into each other. |
| `runs.py` | The run's drawings in the walk's colours, a round of them, and the clips out of the walk into it and back. |
| `clips.py` | The clips: which pictures of which takes, in which order. `clips.py child.jump` makes one. |
| `finish.py` | Writing a clip's folder: pictures, `build.json`, the sheet, the sheet of its seams. |
| `measure.py` | The seams in numbers: the change from picture to picture, for head, arms and legs by themselves, against the loop beside it. |
| `look.py` | The clip on the coast, three times over, as a film to look at. |
