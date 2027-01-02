# The widget's film out of whole takes

What this is: the acts of the person in the widget's film (a wave, a jump, a stretch, a run ...) cut as whole-body takes at thirty pictures a second, instead of a head and an arm
laid on an old body. One picture of a take is one picture of the clip. The code is in `tools/widget-film/takes/`; the pictures it makes are large and are not in the repository.

## State

(Seattle time; the lane's branch is `claude/widget-film-takes`.)

- **2 January 2027, 03:00.** The child's wave out of the walk (78 pictures) and the child's jump (72) are made, and the thirty drawings of the child's walk without the brown patch on the
  coat (`child.walk`). The dash is next, then the child's smile and the colours of the seat, then the grown-up and the older man.

## How it is made

| File | What it does |
| --- | --- |
| `stage.py` | The raw take off its blue ground, the widget's own drawings beside it at the same size, and moving a picture by its optical flow. |
| `feet.py` | Where the soles are, how far a planted shoe goes back from picture to picture: the way of the road. |
| `join.py` | Two drawings of one pose run into each other (`meld`), pictures between two near poses, a clip put together out of runs of takes (`Row`). |
| `heads.py` | The whole turn of a head out of one take, laid under the collar of one still body of another take of the same age. |
| `colour.py` | The brown patch on the coat evened out, and each of his things brought to the walk's own colours, slowly over time. |
| `clips.py` | The clips: which pictures of which takes, in which order. `clips.py child.jump` makes one. |
| `finish.py` | Writing a clip's folder: pictures, `build.json`, the sheet, the sheet of its seams. |
| `measure.py` | The seams in numbers: the change from picture to picture, for head, arms and legs by themselves, against the loop beside it. |
| `look.py` | The clip on the coast, three times over, as a film to look at. |
