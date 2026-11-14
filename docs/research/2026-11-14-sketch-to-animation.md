# From the illustrator's drawing to animation: what must be added, hidden, derived and judged

14 November 2026. A research lane off the work branch `claude/sleepy-meitner-fcf9up` at `18c61f4e`. Research only: no code, clip,
art, drawing or engine output changed, and nothing here is adopted. Roger's question (14 November 2026): "讨论怎么让你真正理解动画。画师作出的其实是草图，你真正要融到动作里还是要添加（隐去）很多细节，这要如何实现。可以结合文献与github成熟方法"
(how can the AI on this app truly understand animation; the illustrator's drawing is in effect one pose, and to put it into motion
many details must be added or hidden: how is that done, drawing on the literature and mature GitHub and industry methods).

This note builds on, and does not repeat: the [open animation tools survey](2026-10-30-animation-tools-survey.md) (30 October), the
[key poses from a sketch](2026-11-02-keypose-from-sketch.md) note (`deform`, clip format version 5), the
[joint lines](2026-11-09-joint-lines.md) note, the [parts v2 delivery contract](../ui-artist/parts-v2-spec.md) and the
[characters handoff](../handoffs/characters.md) (the three painted bodies and their stand-ins).

**Sources.** Every source has a URL in section 9. Pages marked † were not opened in this session: docs.live2d.com and
esotericsoftware.com do not resolve from the cloud session (as on 30 October), so Live2D and Spine rest on search-result summaries of
their pages and on the 30 October survey; other † rows are search summaries too. GitHub pages were opened. Statements marked
*(inference)* are this lane's reasoning, not a source's.

## 1. Summary (one page)

**The answer in one paragraph.** A painted figure in one pose is what Live2D calls a key form: it shows one moment and hides the
rest. Moving it needs three different kinds of addition, and the work goes wrong when they are mixed up. **Paint** only the
illustrator can supply: what the pose hides (the far arm, the torso under the near arm, the coat's inside), what changes shape
(hands, eyelids, mouths, a turned head) and the overlaps at the joints. **Derived geometry** tooling can take from her own pixels
without inventing imagery: extending a joint end, softening a seam line, splitting a torso, a stand-in until she paints. **Behaviour**
is code: how parts bend, which part is in front, what swings and settles, how a clip fits another body, how a cane is planted. "Hiding"
is the same three kinds in reverse: her outline at a covered joint end is softened (tooling), a part goes behind another (code), a
swap replaces the open eye (paint plus code). For an AI, "understanding" animation means turning motion into things it can read and
check: stills (contact sheets, onion skins, motion paths), numbers (contacts, speed, jerk, joint ranges, gait against reference
data) and a rubric made from the animation principles, then letting Roger judge what no number measures ("自然传神").

**Five findings.**

1. **The gap is mostly paint, not code.** Every mature tool asks the artist for the same few things: each moving or swapping part on
   its own layer, the hidden areas painted, round overlapping joints with no line on the covered end, alternate drawings in the same
   place, names the tool can read, marked pivots (section 3). The three bodies arrived without most of them (unnamed Procreate layers,
   no `pivots` layer, the grown-up's far arm missing, no half or closed eye on the grown-up or the older man, the pupil and mouth in one
   layer, a long coat as one sheet), so stand-ins carry them. The updated brief (section 6) is the cheapest visible improvement.
2. **The rig already has the industry's concepts.** Slots and attachments (Spine, DragonBones, Unity's Sprite Swap), deform shapes
   (Spine deform keys, Live2D blend shapes), per-bone springs (Spine physics, Live2D pendulums), joint patches (Toon Boom's patch
   articulation, our `joint_lines.py`), IK with contacts, retargeting by body. Three things are missing: **drivers** (a corrective
   shape driven by a joint angle, as Live2D parameters drive key forms), a **reveal audit** (which hidden pixels each clip shows, on
   each body) and a **review pack** that scores every clip the same way.
3. **Research methods fit as re-implemented tooling, generative ones not at all for shipped art.** As-rigid-as-possible deformation
   (Igarashi 2005), bounded biharmonic weights (Jacobson 2011) and ARAP image registration (Sýkora 2009) can improve folds, weights and
   sketch fitting, re-implemented (no dependency). Example-based and generative methods (ToonSynth, ToonCrafter, AnimeInbet) make new
   pixels and cannot paint what the app shows (D-UI-2); AnimeInbet's code is non-commercial and BetweenIT is patented. Animated
   Drawings (Meta, MIT) shows what one flat layer gives (ARAP on a single drawing: there is no hidden paint to reveal), and
   its twisted perspective (head and body seen from different sides) is the cheapest way past "side view only".
4. **The AI's review loop exists in pieces.** Contact sheets, onion skins, motion paths, side-view checks, smoothness and jerk, the
   transitions audit and the calm-hands rule are built (prompt-to-motion handoff, `tools/motion/`). Missing: one pack per clip and
   body, reference bands for gait (an open CC BY dataset of young and older walkers, Fukuchi 2018), contact checks for the cane tip, a
   reveal and line-stretch check, and a scored rubric. Taste stays with Roger: a learned critic of 3D motion agrees with people only
   81–85 % of the time (MotionCritic, 2025) and knows nothing of this figure.
5. **One side view carries walking, sitting and most gestures, not turning.** A three-quarter head (face, hair, eye) with the body in
   profile covers looking around and greeting; full turnarounds (Toon Boom templates, 2.5D cartoon models) are not worth their cost
   here. Squash and stretch belong in poses (the crouch before standing, the reach of a stretch), not in scaling her painted limbs:
   Lasseter notes an object need not deform to squash and stretch.

**The plan** (section 7): send the P1 brief; build the review pack; run the reveal audit on every clip and body; corrective shapes
driven by joint angles from her bend sketches; gait reference bands; later a three-quarter head and twisted-perspective look-around.

## 2. What "adding" and "hiding" mean for a cut-out figure

| What a single drawing cannot show | What motion needs | Industry name | Who supplies it |
| --- | --- | --- | --- |
| Areas covered in the drawn pose (far thigh 56 % hidden, torso 32 %, far upper arm 58 %, neck 84 %: parts v2 spec, section 2) | paint there, as finished as the visible parts | "paint the hidden parts" (Live2D, Spine) | illustrator; tooling only as an interim stand-in |
| The joint: two parts meeting, one drawn on top | an overlap that stays covered at every angle, no line across the limb | round joints, patch articulation (Spine, Toon Boom) | illustrator (round ends, no line); tooling (soften, extend); code (blend near the pivot) |
| A line drawn for one pose | line continuity when the part bends, no seam, no doubled edge | outline / line art layer (Harmony), mesh weights | illustrator (lighter line at joints); code (bending that keeps widths) |
| One stacking order | parts changing order (an arm raised in front of the head) | draw-order keys (Spine), z-order per view (2.5D models) | code (order tracks), clips |
| One hand, one eye, one mouth | other shapes: open, fist, hold; blink; yawn | attachments, skins, drawing substitution, visemes | illustrator; tooling (stand-ins) |
| Nothing moves on its own | follow-through: scarf, coat hem, hair | physics constraints, pendulums, springs | code |
| Fixed volumes | squash and stretch, or its absence | squash and stretch (Thomas and Johnston) | code, as poses |
| One view (side) | other views (three-quarter head) | turnarounds, views, twisted perspective | illustrator (a head set); code (swap by look) |
| One body | the same motion on other proportions | skins, retargeting | illustrator (one set per body); code (retarget, contacts) |
| A prop in one place | a prop held, planted, put down | props, constraints | illustrator (prop layer, grip); code (plant, IK) |

## 3. Industry practice: what each tool asks of the artist

| Tool | The rig | What it asks of the artist | Swaps and views | Secondary motion | Licence | In Longroad |
| --- | --- | --- | --- | --- | --- | --- |
| **Live2D Cubism** † | ArtMeshes inside warp deformers (Bézier grids) and rotation deformers, all driven by **parameters** with key forms interpolated between parameter values; Cubism 5 adds blend shapes | Separate the material generously; **paint what other parts hide** (its manual warns that the eye white hidden by the eyeball shows when the eyeball moves); eyelashes, eyeball and eye white apart; every layer a unique name; keep an unmerged "separation" PSD and a flattened import PSD | Eye blink and lip sync as parameter groups (Modeling menu); head angles as parameters (Angle X, Y, Z) | Physics: input parameters drive pendulum chains whose swing is written to output parameters; fixed physics fps (60 by default since Cubism 5) | Core proprietary; framework Live2D Open Software License; a release licence above a revenue threshold (30 October survey) | Not the route (D-UI-16). Taken: blend shapes as `deform` (v5), linked swaps. Missing: **parameter-driven** shapes |
| **Spine** † | Bones; slots (draw order) holding one attachment each (region, mesh, clipping, path, point); weighted meshes; **skins**; IK, transform, path and (4.2) **physics** constraints; timelines for draw order and deform | Its blog: "it's crucial to draw even the parts that are usually covered", make the overlap of arm and forearm "as close to a circle as possible"; forum advice: heavy outlines cause joint problems, round joints or one mesh per limb | Attachments swapped per slot; skins combine sets per character | Physics constraint: inertia, strength, damping, mass, wind, gravity; 30–60 fps advised | Editor commercial; runtimes under the Spine Runtimes License (every user needs an editor licence) | Concepts taken: slots, attachments, draw-order track, deform keys (v5), per-bone springs, hold constraint for the cane. Not linked |
| **Rive** † | Bones, meshes over raster images, vertex weights that sum to 100 % (auto-weights by nearest bone, editable, lockable), constraints (IK with bone count and a keyable strength), state machine | Raster art per part; vertices keyed or bound | State machine with layers (30 October survey) | Constraints and state machine; no physics in the cited pages | Runtime MIT; editor proprietary | Concepts taken: director with conditions and weighted idles (`states.json`) |
| **DragonBones** | Armature, slots, display swaps; animation states on layers and groups with bone masks (30 October survey) | Parts per slot | Display swap per slot | — | Runtime MIT (DragonBonesJS, opened) | Concepts taken: animation layers and groups |
| **Toon Boom Harmony** (cut-out) † | **Pegs** (transform nodes) in a hierarchy; **deformation chains** (bone or curve deformers) on drawings; **drawing substitution** from the library; **master controllers** (slider, grid and stack wizards: a grid that picks a view or a mouth) | A **breakdown**: the character cut into pieces at the pivots; joints covered by a **patch** (a colour fill on its own layer) or the **Auto Patch** node on the line art; line art and colour art on separate layers; extra drawings for hands, mouths, eyelids | Mouth chart A–G and X (rest) for lip sync, drawn shapes named by letter; views (front, three-quarter, side) kept as action templates and switched as a whole | — (in the pages found) | Commercial | Taken: patch idea (`joint_lines.py` fades the line where a joint covers it). Not taken: views |
| **Adobe Character Animator** † | A puppet from a layered Photoshop or Illustrator file; behaviours (Face, Lip Sync, Auto Blink, Triggers); layer warping | **Layer names are the contract**: `Head`, `Left Eye`, `Left Blink`, `Mouth` with `Ah`, `D`, `Ee`, `F`, `L`, `M`, `Oh`, `R`, `S`, `Uh`, `W-Oo`, `Neutral`, `Smile`, `Surprised`; a name auto-tags the layer; a `+` prefix makes a layer warp independently | A `Blink` layer replaces the eye completely while the eye is closed; Auto Blink at regular or random intervals with a duration and a randomness | Dangle and physics behaviours (not opened) | Commercial | Taken: names as the contract (`slot.attachment`), blink by replacement |
| **After Effects with Duik Ángela** | Bones, IK and controllers adapted to 2D layers; automations (wiggle, spring, swing, wheel) | Layers per part, pivots set in the comp | Layer swaps by expression | Spring and swing automations | GPL-3.0 (opened) | Nothing to take that is not above |
| **Unity 2D Animation** † | PSD Importer makes a sprite per layer; Skinning Editor (bones, mesh, weights); **Sprite Swap** with a Sprite Library (category and label) | Group the layers that swap ("all layers with mouth positions in a group called mouth"); swapped sprites need **an identical rig** | Sprite Swap per category | — | Unity's terms | Same rule as ours: an attachment is drawn in place on its slot's pivot |

### The rig-ready art rules, distilled

Each rule is in at least two of the tools above; the last column says where Longroad stands.

| # | Rule | Sources | Longroad today |
| --- | --- | --- | --- |
| R1 | Everything that moves or swaps is its own layer, named so the tool can read it | Spine blog; Live2D (unique names); Character Animator (names auto-tag); Unity (swap groups) | Contract has it (`slot.attachment`, parts v2 spec section 3); the older man and the grown-up came unnamed and were mapped by hand (`deliveries/<id>/layers.json`) |
| R2 | Paint what the pose hides, as finished as what shows | Spine blog; Live2D (eye white); Clip Studio's Live2D tutorials (back hair) | First PSD: painted but flat (32 % of the torso, 56 % of the far thigh); the grown-up's far arm not painted (a darker copy of the near arm) |
| R3 | Joints overlap with round ends centred on the pivot | Spine blog ("as close to a circle as possible"); Toon Boom breakdown at the pivots | Spec section 3 lengths (hip 80 px, elbow 55, …); `art_fill.py` extends the covered ends meanwhile |
| R4 | No line across a covered end; patch the joint | Toon Boom patch articulation and Auto Patch; Spine forum (heavy outlines cause joint problems) | 11 of 12 covered ends carried a contour in v1; `joint_lines.py` fades them (near knee −67 %, near elbow −78 %) |
| R5 | Alternate drawings in the same place, size and rig | Character Animator (blink replaces the eye); Harmony substitution; Unity (identical rig) | Attachments drawn in place; the reference's half and closed eyes and hands are derived stand-ins; the other two bodies have copies, so they do not blink |
| R6 | Pivots marked by the artist | Harmony pegs and breakdown; Spine and Rive bones | A `pivots` layer in the contract; none delivered yet (landmarks measured by hand) |
| R7 | Keep a working file and an export | Live2D (separation PSD and import PSD) | Her Procreate file is the working file; ask for a duplicate kept as the "rig file" |
| R8 | Views only where the motion needs them | Harmony view templates; Rivers et al. (several drawn views) | Side view only (section 5, gap h) |
| R9 | Light that does not depend on the pose: no cast shadow of one part painted onto another | *(inference)*: a shadow painted on the torso by the near arm stays when the arm moves; consistent with R1 and R2 | Not in the brief yet; her light is from above and soft, so this is a note, not a defect |
| R10 | Line art separate from colour inside each part (optional) | Harmony's line art and colour art layers (the Auto Patch works on them) | Our extractor composites a part's group; a separate line layer would let tooling fade lines without touching paint (a tooling change) |

## 4. Research methods

"Fit" is for Longroad's figure: painted raster parts on a code skeleton, side view, lab in JavaScript with a Swift port. No method is
linked: the project adds no third-party dependency, so anything taken is re-implemented from the paper. "D-UI-2" says whether the
method would put pixels on screen that she did not paint.

| Method | Problem it solves | Fit for Longroad | D-UI-2 | Code and licence |
| --- | --- | --- | --- | --- |
| **As-rigid-as-possible shape manipulation** (Igarashi, Moscovich, Hughes 2005) | Bend a drawn shape by dragging a few handles while each triangle stays as rigid as it can (two closed-form steps: rotation, then scale) | Medium. Our parts bend by bones and curve bending; an ARAP term would keep triangles from collapsing at deep bends (backlog 3, the fold on the inside of a knee or elbow) and could regularise the `deform` lattice fits | Moves her pixels only | Paper; re-implement (small 2D solver) |
| **Bounded biharmonic weights** (Jacobson, Baran, Popović, Sorkine 2011) | Smooth, local, bounded skin weights from any handles (points, bones, cages), computed once at bind time | Medium, build-time. Weights for irregular parts the hand-coded blends handle poorly: the coat's skirt (today four bones blended by rules), the scarf, the hand on the cane | Moves her pixels only | libigl's `bbw.h` (MPL-2.0, opened) as a reference; re-implement, not link |
| **Skeletal strokes** (Hsu, Lee, Wiseman 1993) | Map a picture along a bent path (bend, shear, twist) | Already what curve bending does: a point keeps its distance along the limb and its offset from the centre line | — | Paper |
| **ARAP image registration for cartoons** (Sýkora, Dingliana, Collins 2009) | Register one drawing to another with large free-form changes (block matching plus ARAP regularisation); used for inbetweening, auto-painting, retargeting | Medium. (1) Fit her parts to her key-moment sketch when it differs more than `keypose.js` tolerates; (2) *(inference)* register an unnamed new body's layers to the reference's parts to propose the layer map and landmarks that are made by hand today | Moves her pixels only | Paper; re-implement |
| **LazyBrush** (Sýkora et al. 2009) | Fill colour regions in line drawings from rough scribbles | Low: her parts are painted. At most masks for a layer holding two parts (the older man's pupil and mouth) | Masks only | Paper |
| **Adding depth with sparse depth (in)equalities** (Sýkora et al. 2010) | Infer layering and relief from a few "A in front of B" hints | Low to medium. *(inference)* draw order per pose as a few inequalities (near hand in front of the face when it is ahead of the face's line) instead of hand-keyed `order` tracks | — | Paper |
| **TexToons** (Sýkora et al. 2011), **Ink-and-Ray** (Sýkora et al. 2014) | Texture that stays on a hand-drawn character across frames; bas-relief meshes for global illumination on drawn characters | Low: her texture moves with the parts by construction; lighting from relief would change her painting's look | Ink-and-Ray adds rendered shading | Papers |
| **2.5D cartoon models** (Rivers, Igarashi, Durand 2010) | Several drawn views of each stroke give any in-between view and its z-order | Low now: needs vector strokes in three or more views. The idea (an order and a shape per view) shapes the three-quarter head (gap h) | Interpolates her strokes (new shapes) | Paper |
| **ToonSynth** (Dvorožňák, Li, Kim, Sýkora 2018) | From a few frames an artist stylised over a skeletal animation, a "style-aware puppet" transfers her look and her stylised motion to new skeletal motions | The closest research analogue to Longroad's problem. But it synthesises new frames from her exemplars | **New imagery**: tooling or review only, never shipped, unless Roger rules otherwise | Paper; Adobe Research |
| **Monster Mash** (Dvorožňák et al. 2020) | Sketch regions inflated into a 3D mesh, animated with a layered ARAP (ARAP-L) | Low: a 3D proxy of her parts could inform occlusion and shading, which we do not need | Rendered mesh | Apache-2.0 for `src` (opened); reference only |
| **Animated Drawings** (Smith, Zheng, Li, Jain, Hodgins 2023) | One drawing: detect, segment, estimate joints, ARAP mesh, retarget BVH motion capture; **twisted perspective** (head and torso from one side, legs from another) | Concept check: a single flat layer gives no hidden paint, so a limb drawn over the body cannot move off it without a hole or a smear *(inference)*; that is why the brief asks for parts. Two ideas to take: BVH retargeting as a route from reference motion to a draft clip (we have Vision for video), and twisted perspective for a three-quarter head on a side-view body | Moves the drawing's pixels; its segmentation is a learned model (not needed: her layers are the segmentation) | MIT for code, weights and the Amateur Drawings dataset (opened); repository archived on 3 September 2025 |
| **BetweenIT** (Whited et al. 2010) | Tight inbetweens of strokes between two keys (logarithmic-spiral trajectories, curvature averaging) | None: we never draw inbetweens; the skeleton interpolates | New strokes | US patent 8,451,277 (Disney): do not re-implement |
| **AnimeInbet** (Siyao et al. 2023) | Line inbetweening as vertex-graph matching and fusion | None for shipping | New lines | "Code is released for non-commercial uses only"; dataset CC BY-NC-SA 4.0 (opened) |
| **ToonCrafter** (Xing et al. 2024) | Generative (video diffusion) interpolation of two cartoon frames, with optional sketch guidance | Not recommended even as a motion reference: what it would show Roger is AI imagery (D-UI-11's "AI 味"), and a pose read off it would carry its errors | **Generative** | Apache-2.0 sidebar (opened); weights' licence metadata inconsistent † |
| **MotionCritic** (Wang et al. 2025) | A critic trained on 52,563 human preference pairs that scores 3D human motion | Concept only: proves a rubric can be partly learned (81–85 % agreement), not that it fits a stylised 2D figure | No pixels | Code and data public †; licence not checked |

What preserves her lines under deformation, in short: keep widths across a limb (curve bending does), keep strips from collapsing at
the inside of a bend (an ARAP-style rigidity term, backlog 3), never stretch a part along its length beyond a small bound (IK soft
reach already stops at 0.96–0.997 of the limb), and keep lines away from places that bend (R4). *(inference)* A check that measures
local stretch along each outline in every played frame would make this testable (section 7, step 2).

## 5. Animation craft, and how an AI can "understand" it

### The principles as they apply to this figure

Thomas and Johnston's twelve principles (The Illusion of Life, 1981), read through Lasseter (1987) for a rigged figure and narrowed to
a side-view cut-out with realistic proportions. "Check" is what exists (prompt-to-motion handoff, "Animation principles as checks").

| Principle | What it means here | Check that exists | Gap |
| --- | --- | --- | --- |
| Squash and stretch | Not scaling her painted limbs (D-UI-5, D-UI-13 realism, "自然"); as poses: the crouch before standing, the reach of a stretch, the chest of a deep breath. Lasseter: an object need not deform to squash and stretch | none named | A shape for the chest's breath and the sleeve's bunch (gap g), not a scale |
| Anticipation | A small opposite move before a big one (lean back before standing) | `moves` list; `anticipate` | — |
| Staging | The action reads in silhouette from the side | side-view checks; contact sheet | A silhouette view (black fill) of the key pose |
| Straight ahead / pose to pose | Pose to pose: key poses (her sketch at the strongest moment) and the player's in-betweens | beat sheets, `keypose.js` | — |
| Follow-through, overlapping action | Parts stop at different times; springs settle | `overlap`, `follow-through` notes; springs | Coat hem has no lag (gap f) |
| Slow in, slow out | Spacing close at the ends of a move | `slow in and out`; jerk and pops (`motion/smoothness.js`); calm hands (20 PSD px a frame) | — |
| Arcs | Wrists, head and hips travel on curves | `arcs`; motion paths in the editor | Paths in the review pack, not only in the editor |
| Secondary action | A small action under the main one (a breath, a glance) | layered idle, breeze | — |
| Timing | Speed fits the body, the age and the mood | `timing` (hand faster than 4 m/s), styles, `style.tempo` | Gait bands by age (below) |
| Exaggeration | Little: Roger wants natural before striking | variants ×0.6 / ×1 / ×1.4 | — |
| Solid drawing | Volumes hold as parts turn; the side view stays coherent | seam checks (`check_figure_seams.py`), joint lines | Reveal audit (gap a), line stretch (gap c) |
| Appeal | Roger's call | Roger's review | — |

### Walks, weight and age

| Source | What it gives | Longroad |
| --- | --- | --- |
| Williams, The Animator's Survival Kit (expanded edition 2009) † | The walk built from **contacts**, then the **passing** position between them, then the **down** (lowest, just after contact) and the **up** (push-off); a timing chart per step: as summarised secondarily, 12 frames a step at 24 fps is a brisk natural walk, 24 frames a slow old person's step (the book itself not opened) | Walk C: a cycle of 1.08 s, 0.54 s a step, about 16 frames at 30 fps; `older` 0.58 s a step. Williams's old-person timing is a cartoon's; ours follows clinical speeds (below), which is right for "自然" *(inference)* |
| Bohannon and Andrews 2011 (in the lab README) | Comfortable walking speed by age and sex (23,111 adults) | `middle` 6 % slower than C, `older` 17 % |
| Winter et al. 1990; Ko et al. 2009 (lab README) | With age: shorter steps, longer double support, flatter landing, less push-off | `older`: stride −12 %, double support 26 %, strike 12°, push −42° |
| Sutherland et al. 1980; Sutherland 1997 † | Children's gait matures by about 4 years; after that, changes in speed, cadence and step length follow limb length | `child` walk: a quicker beat on shorter legs |
| Fukuchi, Fukuchi, Duarte 2018 † | An open dataset (CC BY) of pelvis and lower-limb kinematics: 24 young and 18 older adults, overground and treadmill, at comfortable, faster and slower speeds | Not used. A reference band for hip, knee and ankle angles over the cycle, by age (section 7, step 5) |
| AAFP, Geriatric assistive devices (2011) † | "A cane should be held contralateral to a weak or painful lower extremity and advanced simultaneously with the contralateral leg"; cane top at the wrist with the arms relaxed | The older man's two-point cane gait (`holds.plant.with: far`, characters handoff) follows this |
| CDC Joint Range of Motion Study (Soucie et al. 2011) † | Passive range of motion by sex and age for elbow, shoulder, hip, knee and ankle; ranges fall with age | `rig.JOINT_LIMITS` are one table for every body; an older body could narrow them *(inference)* |

### What an AI can perceive, and the loop that uses it

An AI working here reads still images and numbers; it does not watch a moving picture the way Roger does. So motion has to be turned
into evidence it can read. Most of the tools exist; the new parts are marked.

| Evidence | What it shows | Exists | Note |
| --- | --- | --- | --- |
| Contact sheet (frames across the clip, onion-skinned) | poses, staging, the order of beats | `motion.js make`, `tools/motion/page.js` | The skill already asks to tile single frames with ffmpeg for fast moments |
| Onion skin around a moment | spacing and pops between frames | editor ghosts (by keys or every k-th frame) | in the pack, not only the editor |
| Motion paths with a dot per 30 fps frame | arcs and spacing | editor overlays (sharp turns marked) | in the pack |
| Speed, acceleration and jerk per point (240 Hz and 30 fps) | slow in and out, pops, C1 breaks | `motion/smoothness.js`, `motion.js smooth` | smoothness measures such as SPARC and log dimensionless jerk (Balasubramanian 2012) are defined on velocity; ours are per-step jumps, which suit a renderer *(inference)* |
| Contacts: foot skate, ground penetration, pins | weight, planted feet | `clip_check.js` lints (a pinned foot sliding more than 0.5 px), `walk_metrics.js` foot miss | Research thresholds (a toe under 5 cm moving faster than 0.2 m/s in NVIDIA's Kimodo benchmark; Kovar et al. 2002 for the cleanup) are far looser than ours: 0.5 px is about 1 mm at the figure's scale. Missing: the **cane tip** (characters handoff, "Still open") |
| Joint limits and side-view plausibility | broken-looking arms, backward elbows, arms across the face | `JOINT_LIMITS`, `SIDE` checks in `tools/motion/stats.js` | by age, *(inference)* |
| Transitions in context | jumps into and out of clips, draw-order switches inside the head | `motion.js audit --transitions` | — |
| Reference data | gait against people | walk metrics against Bohannon and Winter numbers | **new**: angle bands from Fukuchi 2018; CMU motion capture (free for research, may be included in commercial products, no resale, an acknowledgement asked: from a secondary copy of its terms †) for drafting clips offline |
| Revealed paint | hidden areas a pose shows, and whether they are painted | `parts_audit.py` tints the drawing's hidden areas; `pose_extremes.js --tex` for five poses | **new**: every clip, every body, ranked |
| Line integrity | seams, doubled outlines, stretched lines | `measure_joint_lines.py`, `check_figure_seams.py` | **new**: local stretch along outlines |
| A rubric | a score per principle with one line of evidence | none | **new** (section 8) |

**Where Roger stays in the loop.** The AI can say that a clip fails a rule, where, and by how much, and can prefer the variant that
fails fewer; it cannot say that a clip is alive. Roger's words so far ("要自然传神", "关节要弯不要甩", "围巾动的很不自然", "像骨折一样")
are the standard, recorded in [working-with-roger.md](../working-with-roger.md) and `clips/TUNING-LOG.md`. He chooses between
variants shown side by side in the side panel, in Chinese, with a recommendation (prompt-to-motion handoff, "Showing Roger"). A
learned critic is not a substitute (MotionCritic's agreement with people is 81–85 % on 3D motion); his picks in the tuning log are the
data a rubric's weights should follow *(inference)*.

## 6. Mapped onto Longroad

### The gaps

"Paint", "Derive" and "Code" say who closes each gap: the illustrator, tooling working on her pixels, or the rig and player.

| Gap | What exists | What is missing | Method | Paint / Derive / Code |
| --- | --- | --- | --- | --- |
| **a. Occluded regions that motion reveals** | Her first PSD painted the hidden areas, flatly (32 % of the torso, 56 % of the far thigh); `parts_audit.py` tints them; the pelvis's seat is cut from the near thigh's paint; the grown-up's far arm is the near arm moved and darkened (`make_standins.py`, `interim`) | The grown-up's far arm; the coat's inside where the front opens in a stride and where the back pools when seated; the trousers' seat under a seated hem; a list of which clip shows what on which body | A **reveal audit**: carry every pixel hidden in the drawing through each clip's frames on each body, mark where it becomes visible and how flat it is (low variance against its neighbours), rank, and turn the top of the list into the brief's "paint here" pictures | Paint (her); Derive (the audit, interim stand-ins); Code (none) |
| **b. Joint seams and overlaps** | Spec lengths past each pivot; `art_fill.py` extends covered ends from her paint; `joint_lines.py` fades the end lines measured on 22 poses; mesh blend near the pivot; folds drawn whole since 9 November | Her own round ends without an outline on all three bodies (the grown-up's elbow overlap 93 px where 140 is asked; ends under the coat) | Brief R3 and R4; meanwhile re-run `joint_lines.py` and `art_fill.py` on each new body (they ran on the reference only) | Paint; Derive |
| **c. Line weight and continuity under bending** | Curve bending keeps the offset across a limb (widths) and the distance along it; IK soft reach stops short of full extension; strips at 3 or 6 px | A measure of how much an outline stretches or compresses at deep bends (inside of the knee in the ground seat, the elbow at a head scratch); folds at the inside of a deep bend (backlog 3) | A line-stretch check per played frame; where it fails, an ARAP-style rigidity term in the bend or a corrective shape (gap g); her lighter line near joints | Paint (lighter line near joints); Code |
| **d. Draw-order changes** | `order` tracks: `nearArmFront`, `nearHandFront`, `farHandFront`; the transitions audit finds a switch inside the head's outline; props after the hand; the skirt after the legs | Rules rather than keys: a new clip must key its own order; the near hand on the knee when seated, the book and the cane against the coat are fixed orders | Keep the tracks (Spine's draw-order timeline); add a lint that names the overlapping pair at every switch and fails a switch while the two parts overlap visibly; *(inference)* later, order from a few depth inequalities per pose (Sýkora 2010) | Code |
| **e. Substitution drawings (hands, eyes, mouth, blink)** | Reference: six near hands and three far hands derived by warps from her two "mitten" hands (`art_fill.py`), half and closed eyes from her lid stroke, a yawn from her mouth stroke; the blink swaps `eye` (half, closed, half); the other two bodies: copies, so **they do not blink** | Her painted hands (a pointing hand cannot be derived), eyes and mouths on all three bodies; the pupil and mouth as separate layers | Brief items 3 and 6; meanwhile run the reference's lid-stroke method on the grown-up's and the older man's eye layers (both paint a dark upper lid over the eye, as she did on the first figure) so they blink; the asymmetric blink (closes fast, opens slowly, 1.6 times as long) is built but off (`blinkShape`, smooth-core item 5; the app plays `.even`): a candidate for Roger's look | Paint; Derive (interim blink); Code (timing) |
| **f. Secondary motion (coat, scarf, hair)** | Scarf: a chain on critically damped springs hanging under gravity, trailing with airflow; hair rigid with the head (Roger, 9 November); arm bow and head nod springs; the coat's skirt follows both thighs by rule, pools when seated | The coat's hem lags nothing (a stride's bell-like flare at full stride); `scarf_tail.hang` art; hair tufts (P2 art); springs do not scale with body size (characters handoff, "Known limits") | A small spring on the hem's turn with a lag (Spine physics: inertia, strength, damping); *(inference)* a pendulum's period grows with the square root of its length, so a longer body's scarf and hem should settle a little slower: scale the half-lives by √k; her two coat panels | Paint (panels, hanging tail); Code |
| **g. Squash and stretch on painted parts** | None on limbs, rightly; the coat's back panel shortens along its hang to rest on the ground; `deform` (v5) shapes keyed by a weight; her sketches can key a shape (`keypose.js`) | Shapes driven by a joint angle: the sleeve bunching as the elbow passes 90°, the trousers creasing at the knee, the chest filling on a deep breath (keypose note, "Limits") | A **driver**: a `deform` shape whose weight is a smooth function of a joint angle instead of a key track (Live2D parameters drive key forms; Spine's corrective deform keys); the shape fitted from her pencil sketch of the bend | Paint (bend sketches); Derive (fit); Code (driver, Swift parity) |
| **h. One view only (side)** | Walk, run, sit on the ground, stand, 25 actions and 133 poses read in profile; look-at by pitch; facing left would be a flip at draw time | Turning the head about the vertical, a three-quarter look around, facing the viewer to greet | A three-quarter head set (`face.turn`, `hair.turn`, `eye.turn`, spec P2) swapped by the look-at's yaw, the body kept in profile: twisted perspective (Animated Drawings); no full turnaround | Paint; Code |
| **i. Per-body proportions and retargeting** | `retargetMap`, `retargetClip`, `keepContacts` in both players; walks by age; `style.tempo`; the test bodies as fixtures; goldens per body | A child that looks like a child (the test child is the reference scaled); hand targets in ground space reaching full stretch on short arms; springs by size (gap f); each body's own joint-line and joint-end processing (gap b) | Her paintings per age (the daily age already picks the body); per-body spring scaling; lints per body (exists: `character_check.js lint`) in the review pack | Paint; Code |
| **j. Props (the cane)** | Planted cane: two-point gait with the far leg, stance 45 % of the cycle, the tip a ground point while it stands, the arm by two-bone IK, put down behind the hips when seated | A near hand that lets go of the cane for a clip (wave, pick up); the step clips slide the tip; a wrist speed jump of about 5,300 px/s in `crouch_tie_shoe` and `pick_up`; tip contact lints | A grip constraint with a keyable mix (Spine's IK mix, Rive's strength): the clip fades the hold out, the cane leans on the body or stands, then fades back; the tip counted as a foot in the contact lints; her drawing of the hand holding the cane (`hand_near.hold`) and a dot at its tip | Paint (grip, tip dot); Code |

### What the illustrator must paint: the updated delivery spec (in plain terms Roger can forward)

This adds a priority order to [parts-v2-spec.md](../ui-artist/parts-v2-spec.md) (which stays the technical contract) and to the
asks in [characters.md](../handoffs/characters.md). A Chinese copy for her would sit beside `step2-parts-v2.html` when Roger sends it.

**P1: fixes what shows on the phone today (for the grown-up and the older man, and any new body)**

1. Name each layer by the part list (`thigh_near`, `hand_near.open`, …) and add one layer called `pivots` with a dot on every joint.
   It replaces the two files we write by hand for each body.
2. The grown-up's **far arm** (upper arm, forearm, hand) as its own layers, even though it is mostly hidden: it shows in every step.
3. **Eyes half-closed and closed** for the grown-up and the older man, so they can blink; the yawn and content mouths; the pupil and
   the mouth on separate layers.
4. At each joint, **round ends** that reach past the joint (elbow, knee, hip, shoulder, wrist, ankle, neck: the spec's lengths), and
   **no outline on the end that goes under the other part**. Keep the outline lighter near joints.
5. Far limbs as long as the near ones; both shoes the same length; the far side one shade darker, as she does.

**P2: makes the actions read as hers (all bodies)**

6. **Hands**: open, fist, holding (the cane's grip, a cup), palm up, scratching, and a **pointing** hand; for the far hand at least
   open and fist.
7. **The coat in two panels**, front and back (`skirt_front`, `skirt_back`), with the **inside (lining)** painted where the front opens
   in a stride, and the hem as it lies on the ground when he sits.
8. **Paint the hidden places as fully as the visible ones**: the torso under the near arm, the far thigh behind the near thigh, the
   trousers' seat under the hem, the neck under the scarf collar. We will send pictures of exactly where (section 7, step 3).
9. **No shadow of one part painted onto another** (the arm's shadow on the sweater): it would stay behind when the arm moves.
10. The scarf's tail **hanging** (`scarf_tail.hang`) for standing and sitting.
11. Reference drawings: the older man **seated with his cane**; the grown-up **walking in his coat** (her sketch in layer 88 is that
    pose).

**P3: new range, when Roger wants it**

12. A **three-quarter head** (face, hair, eye turned toward the viewer) for looking around and greeting.
13. **Pencil sketches of key moments** for the hardest actions, one sheet each (the keypose note's spec: side view, outlines only, a
    ground line, photographed straight from above).
14. **Bend sketches**: the sleeve at the elbow bent 90° and fully bent, the trousers at the knee seated, a deep breath; outlines only.
    Each becomes a shape the figure takes as it bends.
15. Optional: each part's line art on its own layer inside the part's group (lets us soften lines without touching the paint).

What she does not need to do: inbetweens, timing, a rig, measurements, more than one view of the body.

### What tooling may derive from her own pixels (never inventing imagery)

| Exists | New (proposed) |
| --- | --- |
| Torso split into chest and pelvis at the waist; the pelvis's seat from the near thigh's paint; the shoulder cap; the skirt cut from a long coat; the far arm moved and darkened (each marked `interim`, `art/standins/parts.json`) | The reveal audit and its "paint here" pictures (gap a) |
| Joint ends continued past the pivot from her paint (`art_fill.py`); joint-line fading (`joint_lines.py`) | The same two passes on every new body (gap b) |
| Hands by warps of her hand, half and closed eyes from her lid stroke, a yawn from her mouth stroke | Half and closed eyes for the other two bodies by the lid-stroke method (gap e) |
| Display P3 to sRGB; layer maps and landmarks by hand | *(inference)* a layer map and landmarks proposed by registering a new body's layers to the reference's parts (Sýkora 2009), checked by a person |
| `deform` shapes fitted to her sketch (`keypose.js`) | Shapes fitted from her bend sketches for the drivers (gap g) |

Never: a generative model of any kind, inpainting, texture synthesis, a new drawing (D-UI-2, D-UI-11, the stand-ins' own rules).

### What is code

Deformation (strips, curve and mesh bending, the GPU meshes, `deform` lattices), a rigidity term at deep bends, angle drivers for
shapes, draw-order tracks and their lint, springs (and their scaling by body), IK, contacts and pins, retargeting, the cane's plant and
grip, blink timing, gaits by age, the trigger tables, and every check in the review pack. All of it in the lab first, ported to Swift
with goldens, as today.

## 7. A prioritised plan

Costs are agent-days in the lab plus the Swift port where noted; "visible" is what Roger would see on the phone.

| Step | What | Who | Cost | Visible benefit | Needs Roger |
| --- | --- | --- | --- | --- | --- |
| 1 | Send the P1 brief (section 6); import each delivery with `character.py add` | Illustrator; an agent for the import (about half a day a body) | Her time | The grown-up and the older man blink; the grown-up's far arm is his own; cleaner joints on both | Yes: to send it |
| 2 | **Review pack**: one command per clip and body that writes the contact sheet, onion skin, motion paths, the side-view and transition findings, the contact lints with the cane tip, a line-stretch measure, and a scored rubric (section 8) as one page | Agent (lab tools; nothing in the app) | 2–3 days | Indirect: every clip judged the same way, fewer rounds of Roger's time; the cane tip's slides found | No |
| 3 | **Reveal audit** on every clip and body, ranked, with pictures of where hidden paint shows | Agent | 1–2 days | Indirect at first: tells the illustrator exactly what to paint (P2 item 8); then her paint where it shows | No (Roger forwards the pictures) |
| 4 | **Corrective shapes driven by joint angles** (format: a driver on a `deform` shape; lab, then Swift with goldens and a Mac round), fitted from her bend sketches; first the elbow's sleeve and the seated knee | Illustrator (2–3 sketches); agent | 3–5 days | Bends read as cloth, not rubber: the head scratch, the ground seat, the stretch | Yes: the sketches; the look |
| 5 | **Gait reference bands**: the walk's hip, knee and ankle angles over the cycle against young and older adults (Fukuchi 2018, CC BY, attributed), as a check with a tolerance, not a fit | Agent | 1–2 days | Objective support for "natural"; catches a hunched or stiff older walk before Roger does | No (Roger still reviews the walks by age, unreviewed so far) |
| 6 | Later: the three-quarter head swapped by look-at yaw (twisted perspective) and the cane let-go | Illustrator (head set, grip); agent | 3–4 days after the art | Looking around and greeting toward the viewer; the older man can wave | Yes |

Order: 1 and 2 at once (independent), 3 feeds the brief's P2, 4 waits for her sketches, 5 is any time, 6 waits for art.

## 8. How the AI reviews animation from now on

A protocol for any agent changing the figure's motion, on top of the `figure-motion` skill's flows and hard rules.

1. **Intent.** Write the action's intent in one sentence, in Roger's words where he gave them (what it says, the body, the mood).
2. **Evidence on every body that plays it.** At 30 fps: the reference, `middle` and `old` (and the test bodies as fixtures): contact
   sheet, onion skin around the fastest moment, motion paths of both wrists, the head and the hip (and the cane tip on `old`), speed
   and jerk plots, the transitions in context. Look at each image with the Read tool; tile single frames where a GIF would hide a pop.
3. **Hard gates (numbers).** Must pass before anything is shown: `clip_check.js` and `motion.js audit --transitions` clean; no
   pinned foot or planted cane tip sliding over 0.5 px; nothing under the ground or the seat; joint limits held; the calm-hands
   rule (20 PSD px of change in a joint's step between frames) for Home's picks; no draw-order switch while the two parts overlap; no
   seam or doubled outline beyond the seam check's allowance; *(when built)* no unpainted reveal and no outline stretched beyond the
   line check's bound.
4. **Rubric (judgement, written down).** Score 0, 1 or 2 with one line of evidence each, from the images: silhouette at the key pose;
   anticipation; arcs; spacing; overlap and follow-through; weight and balance; timing for this body and age; joint plausibility from
   the side; the art's integrity (seams, reveals, swaps that flicker); the transitions; the intent. Any 0 is fixed or named to Roger.
5. **Compare.** Against the original or the closest library clip, side by side; for walks, against the reference bands (step 5).
6. **Variants when the call is taste.** Two or three, labelled in short Chinese, as the skill says.
7. **Roger decides.** In the side panel, in plain Chinese: one line a variant, a recommendation, one question; say plainly when a
   variant is only different. Record the pick and the rubric in `clips/TUNING-LOG.md`.
8. **Never.** Generate or paint pixels; call a clip natural from numbers alone; adopt a clip, a shape or a rule without Roger; change
   the walk's fingerprints outside a walk change he asked for.

## 9. Sources

Opened in this session: the GitHub pages marked "opened". † not opened (search-result summaries; for Live2D and Spine, the hosts do
not resolve from the cloud session). The 30 October survey's own sources are in its section 5.

| Source | URL |
| --- | --- |
| Live2D Cubism manual: About Material Separation † | https://docs.live2d.com/4.2/en/cubism-editor-manual/divide-the-material/ |
| Live2D: Notes on PSD creation † | https://docs.live2d.com/en/cubism-editor-manual/precautions-for-psd-data/ |
| Live2D: 1. Illustration Processing (tutorial) † | https://docs.live2d.com/en/cubism-editor-tutorials/psd/ |
| Live2D: About Deformers † | https://docs.live2d.com/4.2/en/cubism-editor-manual/deformer/ |
| Live2D: Glossary † | https://docs.live2d.com/en/cubism-editor-manual/glossary/ |
| Live2D: Modeling menu (eye blink and lip-sync settings) † | https://docs.live2d.com/en/cubism-editor-manual/modeling-menu |
| Live2D: About Physics; How to Set Up Physics † | https://docs.live2d.com/en/cubism-editor-manual/physics-operation/ ; https://docs.live2d.com/en/cubism-editor-manual/physical-operation-setting/ |
| Clip Studio Paint: Separate character parts for Live2D † | https://tips.clip-studio.com/en-us/articles/2684 |
| Spine blog: How to cut your assets for animation † | https://en.esotericsoftware.com/blog/How-to-cut-your-assets-for-animation |
| Spine forum: tips on drawing an image for Spine animation † | https://fr.esotericsoftware.com/forum/d/310-tips-on-drawing-an-image-for-spine-animation |
| Spine: Physics constraints † | https://esotericsoftware.com/spine-physics-constraints |
| Spine: User guide (skins, IK, clipping, draw order) † | https://esotericsoftware.com/spine-user-guide |
| Rive: bones; IK constraint; meshes † | https://rive.app/docs/editor/manipulating-shapes/bones ; https://rive.app/docs/editor/constraints/ik-constraint ; https://rive.app/docs/editor/manipulating-shapes/meshes.md |
| DragonBonesJS (MIT; opened) | https://github.com/DragonBones/DragonBonesJS |
| Toon Boom Harmony: Patch Articulation † | https://docs.toonboom.com/help/harmony-12-2/premium/rigging/patch-articulation.html |
| Toon Boom Harmony: Break Down, cutting the character in pieces † | https://docs.toonboom.com/help/harmony-12-2/premium/rigging/break-down-character-pieces.html |
| Toon Boom Harmony: How to Use Deformers † | https://docs.toonboom.com/help/harmony-22/premium/getting-started/deformation.html |
| Toon Boom Harmony: Animating Lip-Sync (mouth chart, drawing substitution) † | https://docs.toonboom.com/help/harmony-22/premium/cut-out-animation/animate-lip-sync.html |
| Toon Boom Harmony: About Master Controller Wizards † | https://docs.toonboom.com/help/harmony-21/premium/master-controller/about-master-controller-wizards.html |
| Toon Boom Harmony: Using Action Templates (views) † | https://docs.toonboom.com/help/harmony-12-2/premium/cut-out-animation/action-templates.html |
| Adobe Character Animator: Prepare artwork † | https://helpx.adobe.com/adobe-character-animator/desktop/creating-and-controlling-puppets/prepare-artwork.html |
| Adobe Character Animator: Control puppets using behaviors † | https://helpx.adobe.com/au/adobe-character-animator/using/behaviors-reference.chromeless.html |
| Adobe: Lip sync mouth shapes † | https://www.adobe.com/learn/adobe-character-animator/web/lip-sync-mouth-shapes |
| Duik (GPL-3.0; opened) | https://github.com/RxLaboratory/Duik |
| Unity 2D Animation: Sprite Swap; Preparing artwork † | https://docs.unity3d.com/Packages/com.unity.2d.animation@15.0/manual/SpriteSwap-swap-sprites-existing-rig.html ; https://docs.unity3d.com/Packages/com.unity.2d.animation@7.1/manual/PreparingArtwork.html |
| Igarashi, Moscovich, Hughes 2005, As-rigid-as-possible shape manipulation † | https://www-ui.is.s.u-tokyo.ac.jp/~takeo/research/rigid ; https://dblp.org/rec/journals/tog/IgarashiMH05 |
| Jacobson, Baran, Popović, Sorkine 2011, Bounded biharmonic weights † | https://www.cs.toronto.edu/~jacobson/weblog/1784.html ; https://homes.cs.washington.edu/~jovan/papers/jacobson-2011-bbw.pdf |
| libigl (MPL-2.0; opened) and its `bbw.h` (opened) | https://github.com/libigl/libigl ; https://github.com/libigl/libigl/blob/main/include/igl/bbw.h |
| Hsu, Lee, Wiseman 1993, Skeletal strokes † | https://dblp1.uni-trier.de/rec/conf/uist/HsuLW93.html |
| Sýkora, Dingliana, Collins 2009, ARAP image registration for hand-drawn cartoon animations † | https://dcgi.fel.cvut.cz/~sykorad/deform.html |
| Sýkora et al. 2009, LazyBrush † | https://dcgi.fel.cvut.cz/~sykorad/lazybrush.html |
| Sýkora et al. 2010, Adding depth to cartoons using sparse depth (in)equalities † | https://dcgi.fel.cvut.cz/~sykorad/depth.html |
| Sýkora et al. 2011, TexToons † | https://dcgi.fel.cvut.cz/~sykorad/textoons |
| Sýkora et al. 2014, Ink-and-Ray † | https://disneyanimation.com/publications/ink-and-ray-bas-relief-meshes-for-adding-global-illumination-effects-to-hand-drawn-characters |
| Rivers, Igarashi, Durand 2010, 2.5D cartoon models † | https://www-ui.is.s.u-tokyo.ac.jp/~takeo/papers/alec_siggraph2010_cartoon.pdf |
| Dvorožňák, Li, Kim, Sýkora 2018, ToonSynth † | https://dcgi.fel.cvut.cz/home/sykorad/toonsynth |
| Dvorožňák et al. 2020, Monster Mash † ; code (Apache-2.0 for `src`; opened) | https://dcgi.fel.cvut.cz/home/sykorad/monster_mash ; https://github.com/google/monster-mash |
| Smith, Zheng, Li, Jain, Hodgins 2023, A method for animating children's drawings of the human figure † ; code (MIT; opened) | https://arxiv.org/pdf/2303.12741 ; https://github.com/facebookresearch/AnimatedDrawings |
| Whited et al. 2010, BetweenIT † ; US patent 8,451,277 † | https://diglib.eg.org/handle/10.2312/CGF.v29i2pp605-614 ; https://patents.google.com/patent/US8451277 |
| Siyao et al. 2023, Deep geometrized cartoon line inbetweening (AnimeInbet; non-commercial; opened) | https://github.com/lisiyao21/AnimeInbet |
| Xing et al. 2024, ToonCrafter (Apache-2.0 sidebar; opened) | https://github.com/ToonCrafter/ToonCrafter |
| Wang et al. 2025, Aligning human motion generation with human perceptions (MotionCritic) † | https://arxiv.org/abs/2407.02272 |
| Thomas and Johnston 1981, Disney Animation: The Illusion of Life † | https://www.openculture.com/2015/04/disneys-12-timeless-principles-of-animation-demonstrated-in-12-animated-primers.html |
| Lasseter 1987, Principles of traditional animation applied to 3D computer animation † | https://www.evl.uic.edu/aej/527/papers/lasseter.pdf |
| Williams, The Animator's Survival Kit, expanded edition, Faber & Faber 2009 † ; a secondary summary of its walk method † | https://blackwells.co.uk/bookshop/product/The-Animators-Survival-Kit-by-Richard-Williams/9780571238347 ; https://animation.monmouth.edu/instruct/?p=351 |
| AAFP 2011, Geriatric assistive devices (cane) † | https://www.aafp.org/afp/2011/0815/p405.html |
| Sutherland et al. 1980, The development of mature gait (as cited) † | https://biomch-l.isbweb.org/forum/biomch-l-forums/biomch-l-1988-2010/140-development-of-walking |
| Fukuchi, Fukuchi, Duarte 2018, A public dataset of overground and treadmill walking kinematics and kinetics (CC BY) † | https://peerj.com/articles/4640 |
| CDC Joint Range of Motion Study (Soucie et al. 2011) † | https://archive.cdc.gov/www_cdc_gov/ncbddd/jointrom/index.html |
| Kovar, Schreiner, Gleicher 2002, Footskate cleanup for motion capture editing † | https://research.cs.wisc.edu/graphics/Gallery/kovar.vol/Cleanup |
| NVIDIA Kimodo benchmark metrics (foot skate, contact consistency) † | https://research.nvidia.com/labs/sil/projects/kimodo/docs/benchmark/metrics.html |
| Balasubramanian et al. 2012 smoothness measures (SPARC, LDLJ), as summarised † | https://monalysa.readthedocs.io/en/latest/smoothness.html |
| CMU Graphics Lab Motion Capture Database terms (a secondary copy) † | https://paperswithcode.com/dataset/cmu-motion-capture |

**Could not verify:** the Live2D and Spine pages themselves (both hosts unreachable); the contents of Williams's book (secondary
summaries only, including the frame counts quoted); the CMU database's own licence page (a secondary copy, which third-party mirrors
overstate as "no restrictions"); Harmony's turnaround workflow beyond its action templates; the ToonCrafter weights' licence (the model
card's metadata disagrees with its text); MotionCritic's licence; whether Character Animator's `+` prefix rule is the same in every
version (its localised pages disagree).
