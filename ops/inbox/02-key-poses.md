# 02: the key poses as whole drawings (image model, two references)

Do this after 01, and only if G0 passed (the model keeps her child and her paint). It does not wait for the lead.

**What this is for.** The rig's key poses of one action (the child stands, sits down on the ground, rests, rises) are in
`ops/kit/keys/`: `mannequin/key-NN-name.png` (flat grey shapes: the body mid grey, the far arm and leg darker, the near arm
and leg lighter, a dot for the eye, the scarf in dull pink; a thin grey line is the ground) and `colour/key-NN-name.png` (the
same pose as the app draws it today from cut-out parts: this is the look we want to lose, so it is the fall-back pose image
only). `ops/kit/keys/keys.json` says in one line what the body is doing in each key. The model is to redraw the child of the
character sheet in each of these poses as one whole painting.

**Model and settings:** the image model and the language that passed G0; ratio 1:1; the same resolution as G0. References,
in this order: **first the pose image** (`mannequin/key-NN-...png`), **second the character**
(`ops/kit/character-sheet.png`). If the page lets you say what each reference is for, the first is pose or composition, the
second is character and style.

**Prompt template** (replace `{POSE}` with the key's `line` from `keys.json`; if G0 only passed in Chinese, translate the
whole template faithfully and say so in the log):

> Use the first image only for the pose and the framing: the position of the head, the torso, both arms and both legs, the
> size of the figure and where it stands in the frame. Use the second image for who it is and how it is painted. Paint the
> child of the second image in exactly the pose of the first image: {POSE} Strict side view, the child faces right. Keep the
> child's face, short brown hair, large black oval eye, pink blush, red scarf with its tail, soft yellow coat with wide round
> sleeves, brown trousers and dark grey shoes, and the same proportions. Paint it as ONE whole hand-painted watercolour
> picture-book drawing: soft flat watercolour washes, a thin dark-brown hand-drawn outline, the coat and the sleeves folding
> naturally where the body bends, the scarf hanging by its own weight. No separate cut-out parts, no joints showing, no grey
> mannequin shapes, nothing showing through anything else. Not 3D, not a photo, not anime, no glossy shading. Plain flat
> pure blue background (#1040FF) filling the whole frame, no ground line, no cast shadow, no texture in the background, no
> text, no border, no watermark.

**Order and budget.** The two hardest first, then the ones the videos need, then the rest:
`key-06-seat`, `key-04-crouch`, `key-01-stand`, `key-08-hips-up`, `key-10-standing`, then `key-03-hips-back`,
`key-05-land`, `key-07-press`, `key-09-nearly-up`, `key-02-look-down`. Up to 2 tries a key (a try is one press of the
button). At most 16 presses for this whole file: if the first five keys are done and the budget or the account's credits are
running low, stop and go on to 03.

**Try 2, when try 1 is not good enough:** the same prompt with `colour/key-NN-...png` as the first image instead of the
mannequin, and this sentence added after "exactly the pose of the first image": "The first image is assembled from cut-out
parts; do not copy its seams or its overlaps, only its pose."

**Judge every result at full size, and write it in the log in plain words:**
1. Is it her child and her paint (as in G0)?
2. Is it the pose of the pose image: head, torso, each arm, each leg where they are there? Near and far limbs not swapped?
   Facing right, strict side view (not turned toward the viewer)? For the seat: sitting on the ground, knees drawn up, both
   hands on the knees. For the crouch: hips low behind the heels, the near hand reaching back toward the ground.
3. Is it one drawing: no seams, no part cutting through another, cloth that folds?
4. Is the whole figure in the frame, about the size of the pose image, on a flat blue background with no shadow and no
   ground?

A key passes with a yes to all four. Save the chosen image of each key, the file as downloaded, as
`ops/out/keys/K06-seat.png`, `K04-crouch.png` and so on (if neither try passes, save the better one as
`K06-seat-FAILED.png` and say what is wrong). Make `ops/out/02-keys.jpg`: one row per key, the pose image on the left and
the chosen result on the right, both scaled to the same height.

Commit and push with the log, then go on to 03.
