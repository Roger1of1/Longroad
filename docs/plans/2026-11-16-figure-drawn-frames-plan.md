# The figure as drawn frames: plan for the prototype (16 November 2026)

Owner decision: [D-UI-21](../specs/ui-design-decisions.md). Research behind this plan:
[how comparable projects make AI frame-by-frame character animation](../research/2026-11-16-figure-drawn-frames.md).
State and results: [docs/progress.md](../progress.md), first section. Nothing in the app changes with this plan: it produces a
prototype for Roger to judge.

## The idea in three lines

- **The illustrator's painting says what the figure looks like.** It is the identity and style reference of every generation.
- **The rig says how the figure moves.** It gives the key poses and the timing ("blocking"); the model does not invent the
  action. Nobody else who documents this kind of pipeline has that half; their recurring failure is a model that moves by
  itself and drifts.
- **A model only paints.** It repaints the figure as whole drawings in her style, so that folds, overlaps and silhouettes are
  drawn and not assembled from parts. A frame player shows the drawings, each held, at 15 a second for an action and 10 for a
  hold (12 does not divide the 30 frames a second cap and would stutter).

## The prototype

One action on one body: the child stands, sits down on the ground, rests, rises. Flat ground, side view facing right. Shown
to Roger as the rig's version and the drawn version side by side at the phone's scale, with the rulers' numbers in plain
words and an honest list of what looks generated.

## Who does what (the workflow)

| Who | Where | Does |
|---|---|---|
| The lead | the long-running session; it has the rig and the tools, but its network cannot reach the generator | plans; writes each generation as an instruction with its files; takes results in (frames, matte, registration, rulers); builds the page; reviews by eye |
| The operator | a session on the cloud environment "Longroad", whose network may reach `dreamina.capcut.com`; a browser signed in by Roger himself | presses the buttons: uploads the named files, enters the prompt verbatim, chooses the stated settings, downloads the result, logs everything |
| Tool lanes | Opus agents in their own worktrees | `tools/figure-frames/kit/` (what the model is given) and `tools/figure-frames/ingest/` (what happens to what comes back), the prototype page |

The lead and the operator cannot message each other. They work through the branch `claude/v3-frames-ops`, a desk that is
never merged: the lead writes `ops/inbox/NN-*.md` (instructions, in order) and `ops/kit/` (the files to upload); the operator
writes `ops/out/` (the downloaded files, `log.md` with one block per generation: mode, model, references in order, the prompt
verbatim, settings, credits, a verdict) and `ops/STATUS.md`. The protocol and the rules that do not bend (only this site, no
purchases or settings changes, no passwords or codes in chat, prompts that name no person or project, never remove a
watermark or an AI label, credits are Roger's money) are in `ops/README.md` on that branch.

**The generator's terms.** Dreamina's Terms of Service forbid automated interaction with the service, forbid commercial use
of the web product's results unless expressly permitted, and take a broad licence over uploads (quoted in
`ops/out/dreamina-live.md` on the ops branch). Roger was told and chose, for the prototype, to have the operator drive the
page at his account's risk (16 November 2026). So the web page is for the prototype only. The lasting workflow, and
anything that ships, goes through a route whose terms allow it: the same model family is offered to developers through an
API, which needs a developer account and is a later decision.

## What the model is given (the kit, `tools/figure-frames/kit/make_kit.py`)

- **The character sheet:** the child exactly as she painted it (her original parts at their painted positions, nothing of
  ours), on white, large. One single-figure image; not a turnaround sheet, and never a rig pose as the identity reference.
- **Key poses** of the action, eight to ten, named and timed, in one fixed framing, in two variants: the rig's colour render
  and a grey "mannequin" (flat shapes, near and far limbs in two tones, a dot for the eye). Reports say an image model takes
  a pose more cleanly from a neutral mannequin, while a video model's reference video pulls the style toward itself, so the
  driving video is the colour render.
- **Blocking videos** of the lowering, the rest and the rise, and the same frames as stills for the rulers.
- **The run sheet:** every generation made concrete, in English and in Chinese.

## Three routes on the same blocking, judged by the same rulers

- **A, repainted keys carried over the rig's render.** A handful of key poses are repainted as whole drawings (by the image
  model, or by the illustrator), and their paint is propagated onto the in-between frames of the rig's own render by a
  patch-based, non-neural method. The texture is her strokes, the timing is exact, and nothing can drift toward a generic
  look; what no key shows (a limb coming into view) needs another key. The propagation tool is third-party and offline: using
  one is Roger's decision before anything depends on it.
- **B, the generator's video model.** B1: between each pair of neighbouring repainted keys, a "first and last frame"
  generation, so both ends are pinned and the model only fills the motion; the rest is a loop with the same image at both
  ends. B2, for comparison: an "Omni reference" generation with the character sheet as the image and the blocking video as
  the motion reference, to see whether it follows the rig and lands on the key by itself. The two modes cannot be mixed in one
  generation.
- **C, a control with a tool built for motion transfer** (Kling's Motion Control or Viggle), if Roger wants a second
  generator tried; it needs another account.

A lower-risk variant to keep in mind, from the research: keep the rig's render of her own parts and let a model repaint only
masked regions (joints, folds, the seat's contact). It is the fall-back if whole frames look generated.

## The generations, in order (each is an inbox file; a branch that clearly fails is stopped)

- **01, identity (image model).** G0: the character sheet as the only reference, the pose changed to standing still. Pass:
  at the phone's scale it is her child in her paint. If three tries fail, this generator is not the one. G1: one
  three-quarter view, for Roger to look at; the research found other angles are drafts for the illustrator to correct, one
  view at a time, so nothing depends on it.
- **02, key poses (image model, two references).** The pose image first and the character sheet second, "change only the
  pose", the mannequin as the pose image; the two hardest keys first (the deepest crouch, the seat).
- **03, motion (video model).** B1 segments between neighbouring keys; the rest loop; then B2 on the lowering. A flat blue
  background (blue is the colour this figure does not contain; white eats pale skin and soft edges), a fixed camera, strict
  side view, the style named in words so the model does not drift toward 3D or anime, no paper texture asked for.
- Every prompt names no person, project or product.

## What happens to what comes back (`tools/figure-frames/ingest/`)

Sample the frames; matte the flat background to alpha with clean soft edges; register every frame to the blocking's framing
(one scale for a clip, the ground under the feet or the seat); write frames, an atlas and a small description. Then the
rulers, per frame against the blocking: the silhouettes' overlap (pose), the distance of the main colours from her painting
(palette), change in the head's region beyond what the motion explains (drift), the distance of the lowest point from the
ground (contact), the share of half-transparent pixels (matte). Paper grain is one still layer over the figure, not something
each frame carries, so it cannot boil. The page plays the rig's version and the drawn version side by side.

## What is recorded

For every generation: the model's name as the page shows it, the mode, the references in order, the prompt verbatim, the
settings, the credits, the file, a verdict. The generator's terms as read on the day. The outputs are kept unedited beside
the processed frames.

## Decisions that are Roger's

The research's table of eight is in the report he was sent on 16 November. In short: a written note of the illustrator's
agreement (she has agreed, he says; the research recommends putting it on one page); which account and plan (a free plan's
downloads are watermarked and not for commercial use); whether routes A and C are wanted beside B; 15 and 10 drawings a
second; a still paper layer; other angles later and drafted for her to correct; how the app says who made what; a budget.
