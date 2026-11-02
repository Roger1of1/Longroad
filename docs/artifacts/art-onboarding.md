# Longroad: Onboarding for Art and Technical Art

Oct 9, 2026 · @Roger

We would like your help in two areas: bringing our hand-drawn character to life alongside our illustrator (Angie), and designing and building the app's UI. This doc explains what Longroad is, the science behind it, how the picture maps to a person's state, how we plan to make the character move smoothly (with an MVP you can play with), and where the project stands today. Key terms and a first-week checklist are near the end. It is an introduction, not a final spec; if anything is unclear, ask Roger at any time.

## What Longroad is

Longroad turns wearable health data into one illustrated scene: a person walking a long hillside path, whose look tells you how your body is doing. No health numbers appear on screen.

### The problem

Watches and recovery bands produce a lot of data, but in the morning most people want answers to three questions: how am I today, what is holding me back, and should I do anything about it. Existing apps answer with numbers, scores and charts that take effort to read and jump around for reasons that are hard to interpret.

### Our approach

- **One picture is the whole interface.** Every element of the scene encodes something about the user. You should be able to read your state in ten seconds from the app or the home-screen widget.
- **Quiet by default.** On normal days the picture says nothing. Only when the user drifts from their usual state does one short, concrete line appear under it, for example, "Walk 25 minutes today, that's enough."
- **Passive.** Data comes automatically from Apple Watch, WHOOP and Apple Health. The user never logs anything.
- **Honest about uncertainty.** When data is missing or still calibrating, the figure is drawn as an unfinished pencil sketch instead of showing stale values.
- **Predictions that feel uncanny.** The hill and the weather are forecasts. We want users to look at the picture and wonder how it knew.

### Platform

An iPhone app with widgets (home screen, lock screen, StandBy, Live Activity), built in Swift and SwiftUI. Everything runs on the device: no server and no AI-generated advice, so every rule can be audited. Data comes from Apple Watch in the day and WHOOP at night; The app also works with Apple Watch alone.&#32;

***The science behind it(read this, important):***

The algorithms are built and tested: over 3,300 automated tests plus replay simulations. You do not need them to draw, but knowing what each part of the picture stands for, and how sure we are of it, tells you how strongly to draw it.

| Model | What it does | Drives in the picture |
| --- | --- | --- |
| Personal baselines | A discount dynamic linear model (West and Harrison) per signal learns each person's normal level and adjusts for yesterday's strain, sleep length and late bedtimes; robust to outliers; travel, hard training and weekends are tagged automatically | Everything below |
| Readiness tiers | The 7-day average of overnight HRV is compared with a personal "smallest worthwhile change" band (half the day-to-day SD; Plews, Buchheit); four tiers Go, Steady, Care, Recover, with hysteresis so the tier changes only after a sustained shift | Slope of the hill, the figure's spirit |
| Body age | Slow markers (VO2 max, sleeping heart rate, sleep regularity, walking speed) become a risk-equivalent age offset from published hazard ratios, against the median person of the same age and sex; updated weekly, interval about ±1 to 2 years with a VO2 max calibration and about ±4 years without one | The figure's build: back, stride, cane |
| Microlives | Daily behaviour (steps, sleep) converted to microlives (Spiegelhalter 2012, about 30 minutes of life expectancy each), 28-day average | Not shown; reports only |
| Alertness forecast | Borbély's two-process model (sleep pressure plus circadian rhythm), with sleep inertia, a post-exercise dip and sleep debt; a population model shaped by the user's own sleep | Weather: clear, cloudy, rain |
| Change detection | Acute layer flags sudden deterioration against a lagged robust baseline, at most 6 pushes a year in healthy periods; long-term layer checks 8-week trends every 4 weeks | Notifications and weekly report |
| Personal experiments | Randomizes walking-break length (5 or 10 min) and interval (25 or 50 min) in reading focus sessions, scored by a one-tap self-rating | The verdict on whether advice works for this person |
| Activity recognition | Heart rate and steps in 5-minute buckets classify still, walking or exercising | The figure's pose |

The body age conversion is:

```latex
\text{age offset} = \frac{\ln(HR)}{b}, \quad b = 0.09 \text{ per year}
```

Roughly, 9% higher mortality risk counts as one year. Only the difference is shown, never an absolute age, so a fit 70-year-old and a fit 30-year-old look the same. Where evidence is weak the app says so on its Methods page, and most visual parameters (how far the spine bends per tier, for example) are low-confidence product choices we expect to tune once real art exists.

## The picture: how the scene maps to the person

The hill and sky describe the day; the figure describes the person, in three layers that change at different speeds and never override each other.

| In the picture | What it means | Changes |
| --- | --- | --- |
| Slope: flat, gentle, uphill, steep | The body's resistance today (Go, Steady, Care, Recover) | Daily |
| Weather: clear, cloudy, rain | Alertness in the next 1 to 3 hours (clear: good time to focus; cloudy: a dip is coming; rain: in the dip, get up and walk) | Every few hours |
| Position on the path | How far the user has walked today | Continuously |
| Build: straight or bent back, long or short stride, light or heavy backpack, cane at the worst tier | Body age relative to peers, 5 tiers | Over months |
| Spirit: head up or down, foot lift, walking pace | This morning's state, 4 tiers | Daily |
| Pose: standing looking ahead, walking, reading on a rock, running with a headband, resting | What the user is doing now | Any time |
| Unfinished pencil sketch, dashed slope | Not enough data yet | As needed |

A young build can still drag its feet today, and a heavy backpack can still walk briskly; the slope and the figure are read together ("the road is steep, and he really is tired").

Two interactions sit on the picture. Tapping the figure shows the app's only number, the body age difference and its interval, for three seconds. Tapping the scene starts a reading focus session: the figure walks to a rock and reads, gets up to walk at set intervals, and at the end one short sentence says what the session cost the body.

## How the character will move

The figure is a set of hand-drawn parts pinned to a skeleton that code moves every frame. Three things decide whether it looks alive or like a puppet: how the parts join, how the joints bend, and how the motion is timed. The two interactive pictures below let you try each one.

### The skeleton

&#91;embedded content: neutral side pose · joints from spec section 10.2 plus the animation plan\]

The hip is the root: the spine, neck and head stack on it, the arms hang from the chest, the legs from the hip. Rotating one joint moves everything below it (forward kinematics); for the legs, code works backwards from where each foot must land on the slope and solves the knee and hip (inverse kinematics), so feet never slide. Body age bends the hip, mid-spine and neck together (up to 40 degrees in total); the morning's spirit tilts the neck between +8 and -8 degrees.

### Why stiff parts look like a puppet, and how bending fixes it

Classic cut-out animation pins stiff parts together, like a shadow puppet. Each part is drawn a little longer at the joint with a round end, so no gap opens when it turns, but the joint still reads as a hinge.

&#91;embedded content: interactive · drag the slider to bend the elbow\]

Mesh deformation fixes this. A part is laid on a grid of points (a mesh); each point is tied to one or more bones with a weight, so points near the elbow move partly with the upper arm and partly with the forearm, and the drawing curves. Rayman Legends and Child of Light use this approach. We plan it for the back (body age bends the spine), elbows, knees, coat hem and scarf. Choosing where the mesh goes and how the weights spread is a large part of Area one.

### What makes motion smooth

Bending removes the hinge; timing removes the stutter. Three habits do most of the work, and you can switch each one on the right-hand arm below.

&#91;embedded content: interactive · switch each habit on the right arm; the left arm stays a puppet\]

1. **Frame rate.** Hand-drawn animation often holds each drawing for two frames (12 per second, "on twos"). That suits flip-book drawings but makes moving parts step. We recompute the pose on every screen refresh, 60 or 120 times a second, which is why the art is drawn as parts rather than as frames.
2. **Easing.** Real limbs slow down before they turn around and speed up after. Constant speed reads as mechanical. Our curves come from the illustrator's key poses, with code filling the frames in between.
3. **Follow-through.** Loose parts arrive a moment after what carries them: the forearm after the upper arm, the head after the body, the backpack, scarf and headband after the torso. Code does this with springs, so the illustrator draws nothing extra.

Slow motion helps you judge the spacing. In the motion lab the same switches exist for the whole figure.

### From a drawing to a moving figure

&#91;embedded content: asset pipeline · from the animation plan, section 5\]

The highlighted step, rig data, is the bridge between the drawings and the code, and the place you will spend most time in Area one. The same pose solver feeds the app and the widgets, so a widget always shows exactly the figure the app would draw at that moment.

## Where we are now

The engine is done; the art and UI are the remaining big piece. Data ingestion, personal models, body age, notifications, the action engine, experiments and reporting are built and merged, and a gray-box app screen with placeholder drawing exists.

### Art direction decided so far

- **Reference:** the game Old Man's Journey (Broken Rules, 2017) for the character's look and the landscape's feel. A reference, not a copy; we want our illustrator's own hand.
- &#91;image: old-mans-journey.png\]**Hand-drawn:** an early attempt to draw the scene in code looked plastic. A person draws the final picture; code only moves it.
- **The character:** an adult of no clear age with a hat, backpack and scarf, and no face; it reads through silhouette and posture. Not anime, not an old man. Coral red appears in one place only: the scarf, the running headband or the book.
- **Detail stays:** a flat paper-silhouette style was rejected; the figure keeps line work, folds and volume.
- **Very smooth motion:** continuous playback at the display's refresh rate (60 or 120 Hz), not animation on twos.
- **Technique:** cut-out animation. Hand-drawn parts on a code skeleton with inverse kinematics, spring-based secondary motion and mesh deformation, in the spirit of Ubisoft's UbiArt games (Rayman Legends, Child of Light). This assumed no one on the team could use Spine or Rive, so all rigging was planned in code.
- **Background:** painted layers (sky, sun, clouds, 3 to 4 mountain ranges, mist, grass slope, path, rocks, grass clumps); weather and time of day are composited in code.
- **Widgets:** still frames only; iOS may tint the picture to one colour or a white silhouette, or drop the background in StandBy, so line art sits on its own layer and the silhouette must read at small sizes.

### The animation MVP

Our illustrator, a classmate of Roger's who draws in Procreate on iPad, is the character's main artist. She is not technical, so the plan has her deliver layered drawings while code and the team handle the rest, through six gates. Each gate must pass on a real phone before the next starts, and every drawing is reused by the next gate.

&#91;embedded content: animation MVP · 6 gates, gate 1 in progress\]

Gate 1 is where we are now; gate 2's brief is written and goes to the illustrator next.

The skeleton follows the spec's 12 joints (head, neck, mid-spine, hip, two shoulders, two elbows, two knees, two ankles) plus a few additions (wrists, balls of the feet, a backpack spring, a scarf chain, the cane). Tools already exist for the stick-figure test, for freezing the four key walking poses and overlaying the illustrator's drawing, for checking foot sliding automatically, and for importing her Procreate PSD files.

## What we would like you to work on

You would work alongside the illustrator, not replace her: she stays the main hand for the character so the style stays consistent. Your role is art and technical-art support in two areas.

### Area one: bringing the character to life

The question is how a hand-drawn character can move as smoothly as possible, with an illustrator who draws, an AI coding agent that implements, and you in between. The stick-figure motion lab, the illustrator's first brief, the PSD importer and a written animation plan (skeleton, joint ranges, part list, architecture) already exist.

- **Support the illustrator:** check her parts against the brief, mark joints that need more overlap or a different pivot, draw over to show fixes, and turn technical needs into plain drawing instructions.
- **Own motion quality with Roger:** tune the walk, run and idle cycles, match them to her key poses, and judge on a real phone whether the figure reads as alive or as a puppet.
- **Prepare parts for animation:** pivots and draw order now; meshes and weights for bending areas (torso, elbows, knees, coat hem, scarf) later.
- **Recommend the implementation:** with someone on the team who can use animation tools, the "all rigging in code" decision is open again. Compare Spine or Rive (editor-made rigs and meshes) with a custom Metal renderer, on smoothness at 120 Hz, widget still frames, licence cost and iteration speed.

Open questions: how to shade parts that rotate (painted soft shadow, a separate shadow layer adjusted in code, or lighting computed in code); how much the torso can deform before it looks rubbery; whether book pages or the scarf are better as short hand-drawn loops; how to keep the figure crisp from full screen down to a 76-point lock-screen widget.

Deliverables: an approved walk cycle on device using her parts, a short written recommendation on rig technology, and rig data (pivots, draw order, meshes, weights) in the format we choose.

### Area two: the app UI, design and build

Apart from the character, the interface has written specs and placeholder code but no visual design.

- **Full-screen scene:** background layers, parallax, cloud and mist drift, rain, day and dusk skies, the dashed forecast slope, the subtitle line and its type, and the gestures (tap the figure for the age line, tap the scene for reading focus, double-tap for exercise focus).
- **Widgets:** small and medium home screen; lock screen rectangular, circular and inline; StandBy; the Live Activity and Dynamic Island during focus sessions.
- **System modes:** dark mode (a repainted dusk sky, not a dimmed one), tinted and clear widget looks, Reduce Motion, VoiceOver labels.
- **Static pages:** settings, the Methods page that explains the science in plain words, and the five-step first launch.

We would like a visual system for these (light and dark palette tokens, type, spacing, icons), a mockup per surface, then SwiftUI implementation with the AI agent through the existing renderer interface, so the rest of the app stays unchanged.

Constraints: no health numbers except the two one-off moments above; coral once; meaning carried by shape and pose, never colour alone, since widgets may be tinted; widgets cannot animate beyond short system transitions and have a small memory budget.

## How we work

| Who | Role |
| --- | --- |
| Roger | Product owner and art director: picks directions, reviews every gate on his phone, makes the final call |
| Illustrator | Main hand for the character, later the background |
| You | Art and technical-art support: connect the drawings and the code |
| AI coding agent (Claude Code) | Writes and tests code, runs research, keeps the docs current; you can work with it directly |

- **One gate at a time:** each step has a written pass condition and moves on only after it passes on a real phone.
- **Decisions are written down:** each agreed design decision gets a numbered entry (D-UI-1, D-UI-2 and so on) with the question, the decision and the reason.
- **All art is hand-made:** no AI-generated imagery in the final art; the illustrator is credited on the app's About page.
- **Nothing here is fixed if there is a better way:** if something is unclear or you disagree, raise it with Roger.

## Key terms (just scan it, not really important)

The words below come up in every conversation about the character. The right-hand column says where each one touches your work.

| Term | What it means | Where you meet it |
| --- | --- | --- |
| Cut-out animation | A character drawn as separate parts that rotate at joints, like a shadow puppet | Everything the illustrator delivers |
| Skeleton, rig | The joints and their parent-child links; the rig is the skeleton plus the parts and meshes on it | Rig data |
| Pivot | The point a part turns around, the centre of its round joint end | Setting up each part |
| Forward kinematics (FK) | Turn a joint and everything below it follows | Spine, head, arms |
| Inverse kinematics (IK) | Give the end point (a foot on the slope) and solve the joint angles | Legs on four slopes, the cane, hands on the book |
| Key pose | A drawing of the moment that defines a motion; a walk has four: contact, down, passing, up | The illustrator's key poses; motion curves are fitted to them |
| Cycle | A motion that loops without a seam: walk, run, breathing | Motion lab |
| Frame rate, on twos | Frames per second; on twos holds each drawing for two frames, 12 per second | Why we recompute every refresh |
| Easing | Speed changing through a move: slow out, fast, slow in | Motion curves |
| Follow-through, secondary motion | Loose parts lag behind and settle after the main motion | Backpack, scarf, headband, head |
| Spring | The code model behind follow-through: a target, a stiffness, a damping | Tuning the feel |
| Mesh deformation, skinning | An image laid on a grid of points that follow the bones | Back, elbows, knees, coat hem, scarf |
| Weights | How much each mesh point follows each bone | Rig data |
| Draw order | Which part sits in front of which | Near and far limbs, backpack |
| Line, colour and shadow layers | Each part split into three layers; line alone gives the sketch state and the tinted widget look | Illustrator's files, widget tint mode |
| Atlas | All parts packed into one image so the phone draws them fast | Import |
| SceneParameters | The data the engine hands the renderer for one picture: slope, weather, position, body, spirit, pose, animation phase, sketch flags | Where art meets the engine |
| Tint mode, StandBy | iOS widget looks that recolour the picture or drop its background | Area two |

## Your first week（Read, important)

- [ ] Look at the app UI on a phone and work out how you would change it; open your own branch to try the changes
- [ ] Write a one-page first take on rig technology: Spine, Rive or our own Metal renderer
- [ ] Talk through the main character's design and the art direction as a group

## Where to find things

Code and documents live in the private GitHub repository Roger1of1/Longroad; ask Roger for access. The design documents are in Chinese, and the AI agent can translate any of them on request.

| What | Where |
| --- | --- |
| Full product and algorithm spec (section 10: the picture and UI) | `docs/superpowers/specs/2026-09-12-dual-wearable-health-app-design.md` |
| UI design decisions D-UI-1 to D-UI-7 | `docs/superpowers/specs/ui-design-decisions.md` |
| Animation plan: gates, skeleton, parts, architecture | `docs/superpowers/specs/ui-animation-plan.md` |
| Art pipeline research: precedents, asset list, review rubric | `docs/superpowers/specs/ui-art-pipeline-research.md` |
| Stick-figure motion lab | [Longroad motion lab](https://claude.ai/artifact/4bMkfft4BH2bTG6RwoCLPw), `tools/motion-lab/index.html` |
| Illustrator's first brief | [Illustrator step 1](https://claude.ai/artifact/XRpEg25SdBZiqNgkfPooVh), `docs/ui-artist/step1-pencil-parts.html` |
| PSD importer | `tools/rig-assets/import_psd.py` |
| Project progress | `docs/progress.md` |

The two hosted pages are private until Roger shares them with you.
