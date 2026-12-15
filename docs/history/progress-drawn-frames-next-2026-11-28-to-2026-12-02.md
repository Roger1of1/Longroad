# The drawn-frames lane's own entries, 28 November to 2 December 2026

Carried verbatim on 14 December 2026 (Seattle) from `docs/progress.md` on the branch `claude/drawn-frames-next` (head
`dc183532`, 2 December 2026, 01:10), the outside session's lane for the figure's drawn frames. That branch was never merged:
what it built came into the work branch through `claude/drawn-frames-handover` (merged on 29 November 2026), and it kept
only two documents of its own. Its four preferences of Roger's are in [working-with-roger.md](../working-with-roger.md)
("Her outline is hers everywhere on the head" and the three bullets after it), and its progress entries are here: seven
entries, newest first, then one bullet it added to an older entry. With both carried, the branch holds nothing the work
branch lacks. One relative link was rewritten to resolve from this folder; nothing else changed. "This branch" in the entries
is `claude/drawn-frames-next`. The round-by-round technical notes are in
`tools/widget-bake/generation/ages/NOTES.md`; the work branch's own entries of the same days are in
[progress-2026-11-21-to-2026-11-30.md](progress-2026-11-21-to-2026-11-30.md) and [docs/progress.md](../progress.md).

## Drawn frames: Roger's widget verdict, four slopes, and the lanes started (2 December 2026, 00:35 to 01:15, Seattle)

- **Roger, 1 December, about 23:30, on the drawn widget:** it shows at once; the line at the bottom covers the figure; seated,
  the figure sits for hours with no life ("可以站起身，挠一挠后脑勺，然后继续慢慢走"); sitting or standing still, the scarf
  must not move; it sits on flat ground, against his design. Page (Chinese, private):
  https://claude.ai/artifact/L5zH4y1kWwk1GawvbWXihX.
- **Roger, 2 December, about 00:35:** "可以画" (the new drawings, about $15); the road comes in four slopes, "下坡、平地、上坡和
  很陡坡", option A, "去测试"; first the stiff idle motion, then natural ground contact sitting and walking; "去全面修改".
  Read as: Go downhill −6°, Steady flat 0°, Care uphill 11°, Recover very steep 18°; a missing tier flat and dashed.
- **Done and pushed on `claude/drawn-frames-handover`:** `36e3e639`, no diagnostic line over the moving figure (its words
  are the picture's accessibility label); `4d605878`, the scarf held still in the seven still loops (record on
  `claude/drawn-frames-r9` at `2486fc9c`), the widget rebaked (484 fonts, 24,368,612 bytes), the app's drawn Home repacked,
  the bake's seam check taught about loops that barely move. Each has its entry in that branch's `docs/progress.md`.
- **Lanes running** (background agents of this session): four slopes on `claude/slope-four`; ground contact explored in a
  scratch folder first (rotation into the slope, a hip-anchored leg shear, a flat landing for the widget); idle life on
  `claude/idle-cycles` (the widget's 60 s cycle with "hold lanes" whose still part costs one picture, and the app's schedule).
- **New drawings** (stand up, scratch the back of the head with the far hand, sit down; three ages; batch cap $15 on the ages
  ledger's $22.87 of $40): the generation session (`session_01M8PmnGpyrQ6etkpHLrJxja`, on the environment that holds the
  Replicate secret) got the brief by a one-shot task and, rightly, waits for Roger's own go in its conversation; asked of Roger
  at 01:05.

## Drawn frames: the app's Home plays the drawn packs; the next clips' order waits on Roger (1 December 2026, 20:40 check-in, Seattle)

- **Roger, about 15:40: which branches were pushed**, for another agent to put into the latest test build. Answered that none
  needs merging: the eight packs are in the work branch (and in Beta 2233.2 and 2245.2); `claude/drawn-frames-handover` is
  fully merged, `claude/drawn-frames-r9` is the generation lane's raw material and is never merged, this branch holds notes.
- **The work branch** (read only) moved from `fbb777ee` to `95685f75`. Roger's D-UI-23 (about 15:30): the scene Home's figure
  moves from the drawn frames instead of the rig, and the notes over the picture are gone. `tools/drawn-home/pack.py` packs
  this lane's sources (the eight age packs, the child's loops and sequences) as WebP at 15 drawings a second into
  `App/DrawnHome/` (16 clips, 14.2 MB; it keeps `old.seat`'s own `originPx`). The round on `5e7dafdb` is green (`49332d05`);
  Beta 2258.2 is next.
- **The round's screenshots, looked at 3x** (`home-scene-oldTimer`, `home-scene`, `home-scene-steepRain`): the older man is
  `old-walk11-3s` (head up, his own jaw, the cane), the child walks; nothing of this lane's to mend. The feet on the steep
  tiers are on the main line's list for the phone.
- **Moved to the main line:** the order of the next drawn clips (the grown-up's and the older man's tired and recovering
  clips, the sit-down and stand-up, the older man's run, small gestures) is item 2 of its plan page of 1 December
  (https://claude.ai/artifact/7XvttpuMMYz8fWgWNRFKHY), each batch with Roger's go; one drawn widget in the test builds
  instead of three is its item 3. This lane does not ask him again: it draws a batch when he says go, with a budget for any
  paid generation (ledger: 49 rows, $22.87 of his $40).
- **Still open with Roger here:** the space-saving changes and the half-day experiment (the space page), the crook, the
  grown-up's coat hem, the monthly income for full time. No phone verdict on the widget yet.

## Drawn frames: the Mac round on the eight packs is green; the widget's memory in the simulator is at its guard (29 November 2026, 20:41, Seattle)

- **The work branch's Mac round on `af855cd4`** (the eight packs, the UI text pass; results in `d1baa2ce`'s message, Sunday
  about 18:34): 5,486 package tests passed (`DV_SLOW_TESTS=1`), Debug, Release, Internal and Beta built with 0 warnings,
  the release harness clean, 117 UI tests with 0 failures.
- **The widget's simulator check** (`093b23f9`, `docs/ui-screenshots/widget-sim-d1baa2ce/`): both drawn widgets move and
  change action in every screenshot; first frames clean (the prototype's settled picture at 1.10 s after Add Widget).
  **Memory: peak 57.7 MB, steady 48.4 MB, against the check's 58 MB guard** (the guard is the simulator's own first reading
  plus about 4 MB, a regression line, not the phone's limit; `tools/widget-sim-check/memory.py`). The readings so far: 313
  fonts (24 November) steady 46.0, peak 53.8; 453 fonts (`8c6baa02`) steady 45.0, peak 54.0; 484 fonts now steady 48.4, peak
  57.7. The phone measured 17 to 26 MB on 18 November with fewer fonts; iOS ends a widget extension above about 30 MB and the
  widget then shows black. The phone's reading decides; the simulator says the margin is thin.
- **Why it matters for Roger's question of 01:25:** every registered font may cost the extension memory, not only bundle
  bytes. "Only the active pack registered at run time" (his page of 01:30) would keep both memory and the start flat as packs
  are added. Told to Roger at 20:45 with what to watch for on the Beta: the widget going black after a while.

## Drawn frames: the walk is in the work branch; two questions of Roger's answered on pages (29 November 2026, 01:15 to 09:41, Seattle)

- **The work branch merged the hand-over** at about 01:15 (`af855cd4`, from `c275b3a7`), at Roger's word to its session
  ("你顺便把另外一个 agent 推上去的完整的动作包融合，然后形成一个比较完整版本的一个 app，我来测试一下"). Its Mac round waits for the Mac's
  restart (the T7's dead mount; a replug did not clear it). At the 09:40 check-in the work branch was still at `af855cd4`: no
  round, no phone verdict yet.
- **Roger, about 01:10: are all ages and actions done, what does the widget still lack, is it missing a background?**
  Answered on a page (https://claude.ai/artifact/8kRyaYEW2izq5YHDPrJk6w): walk, stand and seat are drawn for all three ages
  (and the runs of the child and the grown-up); not drawn are the tired tell and tired seat of the grown-up and the older man
  and the grown-up's recovering (the plays table falls back to the age's own walk, stand or seat meanwhile). The widget's
  backdrop is a sky gradient by the hour and a ground line by the slope; U-3's sun, cloud, rain cloud and moon (plain
  shapes) and the figure at one half are not built; the painted scene stays out of the moving widget (TestFlight 1962.2's
  black box). Suggested order: the phone's look at the eight packs, then the sky's pieces, then the larger figure or the
  tired packs (both need space).
- **Roger, about 01:25: how was 25 MB set, and is there a way that does not keep adding up as characters, outfits and
  backgrounds grow?** Answered on a page (https://claude.ai/artifact/H4bkyP7L6DTmBWAtEdR99b): the cap is our own guard rail
  (16 MB on 20 November, "a little over the bake then", review B-16; 25 MB on purpose on 27 November); the real limits are
  the widget's memory (about 30 MB, only the clip on screen counts), the download size (every font twice in Beta) and the
  start with every font registered. Measured on `old.walk`: 1.71 MB of fonts, 73 % PNG and 27 % base64 and SVG markup, 60
  pictures of which 30 differ (the relay lanes store each twice); a 256-colour palette saves about 57 % of the picture bytes,
  but Pillow's quantizers lose the cheek blush. The ways out, with what each needs: backgrounds as pictures or shapes, never
  fonts; the app's copy of the fonts dropped (review W-6, a phone test); `sbix` instead of SVG (B-13, about a quarter, a
  phone test); only the active pack registered at run time (a phone test; device reports are mixed); one copy per picture
  through font features (an idea); a better palette quantizer (an idea); the library online through Apple-hosted Background
  Assets (iOS 26 and later, 200 GB included, TestFlight, no new build per pack), which works only if the widget's renderer
  can read a downloaded font (a 2021 report shows the renderer's sandbox denying an app-group font on a device), so a
  half-day experiment comes first. Roger was asked whether to prepare those changes and the experiment; no answer yet.

## Drawn frames: Roger takes round 10's walk; it joins the hand-over with the ear mended (28 November 2026, 22:22, Seattle)

- **Roger, about 22:22, on `old-walk11-3s` at the top of his page beside his stand:** "可以的看着". The session's model had
  been switched just before (his `/model` command); the work went on as planned.
- **The check-in of 20:40** (read at 22:22): the work branch moved from `e7d07761` to `85155519` (the UI text pass merged
  in, `7f008904`; a fix to the parts check's error, `85155519`). Its notes: the Mac round on `e7d07761` never started, the
  T7's volume unreadable (Roger's step: eject it, replug the T7 or restart the Mac); the next round runs on the work
  branch's head.
- **The ear** (promised on his page): the stand's and seat's hole beside the lobe filled in copies, `old-stand3b` and
  `old-seat3b`, on `claude/drawn-frames-r9` (`61205cb6`; notes there, the last section). A new review tool, `holes.py`,
  finds a loop's see-through holes inside the figure (pixels not opaque that the outside cannot reach); it found the ear in
  every frame of both, and nothing near the ear in the new walk.
- **The hand-over** (`claude/drawn-frames-handover`, fast-forwarded to `85155519`): one commit, `c275b3a7`, pushed at 22:47:
  `old.walk` = `old-walk11-3s` (`3ecfcb91`) and the stand and seat from the mended loops; the generation lane's later notes,
  tools, review tools and ledger brought by path; baked twice with the pinned tools, every check passing, byte-identical,
  installed (484 fonts, 24,432,260 bytes, under the 25 MB cap; the walk on 30 lanes and the first 3 s shutter, 1,709,640
  bytes, tile 104 x 201 px). The first bake's own tests failed once: `test_the_installed_sequences` required exactly three
  shutters at the end of the table's file list, and the walk brings a fourth period. Fixed at its cause (the test now expects
  each period a pack adds; checked against the table before and after). Linux: the bake's tests (77, 6 skipped),
  `python-tests.sh` with the pinned Python, and `BuildVariantGuardTests` with the drawn-figure suites (51 tests in 5 suites)
  pass. No Swift change but one test comment. The main line can fast-forward to it while the work branch is at `85155519`. Its
  record: `docs/progress.md` there, "Drawn frames: the older man's walk joins the packs".
- **Told Roger** at 22:47, with a line he can pass to the main-line session.

## Drawn frames: Roger sends round 9's walk back for the chin and a strip at the waist; round 10 (28 November 2026, 12:50, Seattle)

- **Roger, 12:50, on `old-walk7-3s` playing on his page:** "现在第9个的那个姿势，他下巴完全是扁掉的，就是头型都不对了。然后包括
  他那个马甲下面有一个穿模的那一条，穿到了那个黄色的外衣上面。然后这些细节是要改的，但是走路的姿势是可以的，就是手的位置啊，
  还有什么的都是对的。"
- **Decided by this:** the walk's posture, the hands' places and the rest of the motion are right and stay. Two details
  are wrong and are to be fixed.
- **The chin.** Beside his stand at five times the size, round 9's face ends in one straight line from the cheek to just
  under the mouth; in her drawing a small pointed chin comes down from the lower lip and turns back along the jaw. The
  cause is the lane's edit of 02:05 ("the lower face filled to one smooth jaw curve", a jaw line drawn, "a spur in front
  of the chin" removed: the spur was her chin). The outside session accepted that edit because it lay below the mouth.
  That was wrong twice: it is an edit to her drawing, which is Roger's to choose, and nobody compared the head's outline
  with hers.
- **The strip.** Along the waistcoat's bottom edge a grey-brown band in the trousers' colour lies across the yellow
  sweater, with a loose end near the stick hand, in every frame. It came with round 6's repaint and has been in rounds 6
  to 9; his stand (`old-stand3`) has nothing there but the sweater down to its hem. Four reviews missed it: each looked
  at what the last verdict had named (the head, the neck) and not at the whole figure against her drawing.
- **Round 10** (started 12:52, the same local lane on `claude/drawn-frames-r9`: composition only, no network, nothing
  bought; the ledger stays at $22.87 of $40):
  - her head piece goes in with her outline untouched from the forehead down the nose, the lips and the chin and back
    along the jaw as far as she drew it; only what her drawing never showed (the jaw's underside that her collar used to
    cover) is completed, in her line and her wash; the scarf's top edge meets it as before. Checked per frame against her
    head layer (differing pixels inside her drawn outline) and by an overlay of the two silhouettes;
  - the band becomes sweater in all 90 frames, in the sweater's own wash, tracked per frame and smoothed over time;
    nothing else in the frame changes;
  - stills first (`out/review/old-walk8-key-chin.jpg`, `-waist.jpg`, `-whole.jpg`), with the lane's own list of anything
    else that differs from his stand; the outside session looks at them whole before Roger sees anything; then the 90
    frames as `old-walk8-3s`.
- **Told to Roger at 12:54:** both seen, the cause of each, the posture and hands stay, stills first.
- **The outside session's own look at the waist, 12:58** (his stand beside walk frames 0, 15, 30, 45, 60 and 75 at four
  times the size): the strip is two pieces. A bluish-grey band runs along the waistcoat's bottom edge from the back to
  about the middle; in front of it a Y-shaped grey-brown piece runs down across the yellow hem into the trousers, just
  behind the stick. It stays with the body and does not follow the stick hand, so it is not the stick. Both go: under
  the waistcoat the sweater runs unbroken to its hem, the hem is one line from back to front, and below it there is
  only trousers, as in his stand. The lane was told at 12:59.
- **One more difference found by going over the whole figure against his stand:** her stick has a crook handle that
  comes out in front of the fist and hooks down; the walk's stick is a plain shaft in every frame. Roger has not
  mentioned it and has said the hands are right, so the loop does not change. The lane makes one extra still with her
  crook placed for this grip (`old-walk8-key-crook.jpg`), and he is asked whether to add it. Nothing else differed in
  the head, scarf, waistcoat, sweater, hands, trousers or shoes beyond what he has already approved (the rolled scarf,
  the back arm and hand, the wider trousers).
- **Her whole jaw exists, 13:05.** The brief said the jaw's underside behind the collar "was never drawn" and would be
  completed. That was wrong: her face part for the older man (`examples/character-parts-lab/characters/old/face.png`)
  is the whole outline of the face, chin point and jaw up to the ear, because the collar is a separate layer in her
  file. The lane was told to register that part to the placed head and take the hidden stretch of the jaw from it, so
  nothing below the chin is invented. Her stick (`cane.png` beside it) has a crossbar handle with both ends curved
  down; the crook still uses it.
- **Two review tools of the outside session** (in its scratch folder for now; they go into `ages/review/` on the
  generation branch with the lane's next commit): `headmatch.py` fits his stand's head onto a new frame's head by a
  turn and a shift on the upper head, counts her visible head that is missing in the new frame and draws her outline
  over it; `regions.py` puts the reference and the new frames side by side for six regions from head to shoes, and
  whole at the page's size. On round 9's frame 0 the first one reports a turn of 35.5 degrees and 34 px cut from her
  head, 28 of them one blob at the chin: the defect Roger saw, as a number a review can fail on. The second shows the
  band and the Y at the waist at a glance. Round 9's "smooth jaw curve" had also cut the end of the hair's side lock
  flat; the stills are checked for that too.
- **Confirmed by crops:** the band and the Y are in round 6 (`old-walk4-3s`), round 7 (`old-walk5-3s`) and round 9.
- **The first stills, 13:15, do not pass the outside session's look** (`051470b4`, `c2cb6ec3` on
  `claude/drawn-frames-r9`; `out/review/old-walk8-key-*.jpg`). Not shown to Roger.
  - The chin's front is hers again (`headmatch.py`: 0 px cut from her head in frames 0, 22 and 45; the lane's own
    check: 3 px differing inside her drawn area). But the lower face is a box: the outline drops from the lip to a
    corner and runs back level; at the page's size the face reads long and square, and at twice the size a pale block
    of fill and a white notch at the chin show.
  - Her layers put together without the collar (`characters/old/parts.json` gives each part's place) show the whole
    head: a rounded chin corner and a jaw that curves gently up to the ear, a short neck in shadow behind.
  - **A wrong turn, taken at 13:23 and withdrawn at 13:28.** The lane's fit of her face part to the still (front
    profile only, the scale left free: 0.38 px mean error, scale 0.82 at key size) put her chin about 5.5 loop px below
    the still's jaw, and the outside session read the painting's lower edge as "the collar's cut, not her chin" and
    told the lane to deepen the jaw. Measured properly that is wrong: her layered head scaled to the loops' own 0.48
    and fitted by the whole upper head (a turn and a shift, `headmatch.py`) has its smallest residual at 0.48 (0.00257;
    0.00536 at 0.46, 0.00565 at 0.50, 0.02063 at 0.54), and there the still's head and hers coincide: 3 px of her head
    missing, 22 px beyond it. In his stand the collar hides only a sliver of her jaw (46 px). A short profile cannot fix
    scale and turn at once; the free-scale fit landed about 12% too large. So the still's jaw is already where hers is,
    and the square look is her own face lifted. What is wrong with the still's head is smaller: the fill shows (a pale
    block, a stair-stepped edge, a white notch at the chin), and its chin corner is sharp where hers is round. The lane
    was told to take that stretch from her own part's pixels and outline, registered at 0.48, so that nothing is
    invented.
  - The waist: the band and the Y are gone in the three frames (trouser-grey left 0, 4 and 0 px). Left to do: a few
    dark crease pixels at the Y's foot, the waistcoat's bottom edge drawn ruler-straight with a sharp tip (his stand's
    is a soft curve), a small step in the hem's front.
  - The crook: the lane's try with her handle (`old-walk8-key-crook.jpg`) reads as a hook perched on the fist, because
    in the walk the fist holds the top of the shaft. Her handle would need the whole stick redrawn with the hand on it:
    a separate step, put to Roger after the chin and the waist. He was told so at 13:24.
  - Colours, measured by the outside session (median per part over four frames, Lab distance, stand against walk):
    hair 1.8, skin 1.4, scarf 3.0, waistcoat 3.4, sweater 2.3, trousers 4.0, shoes 1.8. No grading needed.
- **Round 10b, 13:23, as corrected at 13:28:** the chin and jaw from her own part (its pixels and its outline) where
  the painting's collar hid them, with no visible join; three ways of seating the head on the scarf shown whole (the
  head at round 9's height with the scarf's top lowered by up to about 7 px; the scarf kept and the head raised about
  6.75 px; halfway); the waist's four leftovers. Stills again, then stop. Roger was told of the wrong turn at 13:29.
- **The second stills, 13:40, pass the outside session's look** (`128a93a6` on `claude/drawn-frames-r9`;
  `out/review/old-walk8b-key-*`).
  - The jaw: where the collar hid it, the pixels and the outline are her own face part's, registered at 0.48 by the
    eye, brow, nose and cheek (the lane's turn 32.75 degrees, the outside session's 30.6 to 30.8), toned to the painting
    at the join; her painted area stays on top. `headmatch.py` against her layered head: 0 px missing and 0 px beyond
    in frames 0 and 22, 0 and 4 in frame 45; against his stand 0 px missing. At six times the size on paper, on sky and
    on a dark ground the join cannot be found. Fifteen near-white pixels of the generator's are left inside the painted
    area (the lobe's rim, round the mouth, the chin's front); they are toned in the build.
  - The seating: with her jaw where it truly is, the three ways differ by under a pixel. Taken: the head 0.75 px
    higher than round 9's, the scarf's top lowered by 3 px at most (11 of its 13 px left at the front), the gap 2 to
    5 px.
  - The waist: the waistcoat's own edge kept and softened, the hem one line, no trouser-grey left (0, 0, 0 px in
    frames 0, 22, 45). Three marks to polish in the build, none visible at the page's size: a pale hairline beside the
    front hem piece, a small kink in the hem's outline, one near-white dot.
  - Looked at whole beside his stand, round 6 and round 9 at the page's size on paper and on sky, and region by region
    at three times the size: he reads as her older man looking ahead, the jaw rests over the scarf with a thin strip of
    neck in shadow, nothing sits inside anything.
  - **The loop is being built, 13:42:** `old-walk8-3s`, 90 frames, with per-frame checks (the head against his stand,
    paper-bright pixels, the gap, the waist, nothing changed elsewhere, the seam) and a preview beside round 9. Nothing
    bought.
  - **Roger's page, version 20 (13:45):** the stills (her drawing, round 9 and the new head; the same for the waist;
    the whole figure beside round 9 and his stand), with what is still to be polished said plainly, and the stick's
    handle as his decision. He was told he can answer on the stills without waiting for the loop.
  - The ear's bluish dot in the final stand and seat (3 by 4 px beside the lobe): a pinhole between her face and neck
    layers that the generator painted in. `ear_dot.py` cleaned it in `old-walk3-3s` only. It is to be cleaned in the
    stand and the seat when the walk is delivered; the page says so.
- **The first 90 frames (`old-walk8-3s`, handed back at 15:11) pass at the head and fail at the waist; not shown to
  Roger** (`5d3a38ab`, `9876068e` on `claude/drawn-frames-r9`).
  - Head, chin and scarf pass in every frame. The lane: `headmatch.py` against his stand, 0 px cut in all 90, the turn
    36.1 degrees throughout; the jaw-to-scarf gap 1 px at a single column in ten frames, 2 to 4 px at the median, 5 at
    most. The outside session: every frame's head looked at (three sheets of thirty), and her layered head against
    frames 0, 11, 23, 37, 44, 52, 62, 71, 83 and 89: 0 px missing, 0 or 1 px beyond.
  - The waist fails, as the lane itself reported, and in every frame, not only at the front end: the waistcoat's lower
    edge is a fitted line drawn hard (flat runs, one-pixel stair steps); the whole band was repainted, paler and with a
    woolly grain, although only the strip and the crease were wrong; where the sleeve, the hand or the stick pass over
    the front end there are dotted lines, ticks beside the stick (frame 60) and a hem outline that is missing or stepped.
    None of it shows at the page's size; all of it shows at the phone's (the frames play at about one frame pixel per
    screen pixel there).
  - Why the build lost what the still had: the waist was measured again from colour in each frame, the measurements
    smoothed along the loop and the result drawn. The still that passed (frame 0 of 10b) kept the frame's own soft edge;
    frame 0 of the loop does not. And the still itself had the paler band: the outside session passed it at 13:40
    without laying the untouched part of the band beside round 9's. Its miss.
  - What the numbers saw: `loopscan.py` (a third review tool of the outside session: grids of every frame's head and
    waist, and the mean change from each frame to the next in three boxes) reports no step that stands out, in round 9
    or in this loop (head: median 6.72, largest 9.20, seam 7.34, against 6.72, 9.32, 7.37; waist: 8.68, 13.79, 8.39
    against 8.87, 13.99, 9.07; feet unchanged). A mean over a box finds a frame that jumps; it does not see a
    one-pixel edge or a fault that is in every frame. Those were found by looking, every fifth frame at three times
    the size beside round 9.
  - **Measured: the torso at the waist is one rigid drawing through the loop** (`torsotrack.py`, a fourth tool: a
    robust fit of each frame's waist onto frame 0's by a shift and a turn). In round 9's loop the shift is -1.4 to
    +0.4 px in x and -3.0 to +0.6 px in y, the turn -1.9 to +1.4 degrees, and the per-pixel median of the 90 frames
    brought together is sharp: the grey strip, the band with its outline, the Y crease and the small front piece are
    the same shapes in every frame; only the sleeve, the hand and the stick pass over them. Her torso layer
    (`characters/old/torso.png`) shows what belongs there: a waistcoat that ends in a smooth, soft, gently bowed edge
    with no drawn line, a band unbroken from the tail at the back to the front, one smooth outlined hem.
  - **Round 10c, briefed at 15:22** (the same lane; composition only, nothing bought): the waist is fixed once, in the
    torso's own coordinates. A master of the dirty waist (the median, worked at three times the size); one careful
    retouch of it (the strip becomes sweater from the band's own pixels, the waistcoat's edge soft like hers, the crease
    gone, the hem's outline carried through, the band joined to the front piece); and in each frame only the difference
    between the two is added, where the frame still shows the torso (a soft matte keeps the sleeve, the hand and the
    stick on top). Outside that difference's support no byte changes; the head and scarf rows come from `old-walk8-3s`
    unchanged. The loop is `old-walk9-3s`. One hand-back: the master before and after beside her layer, all ninety
    waists stabilised at four times the size, the checks, a preview.
  - **Roger's page, version 21 (15:23), and a message:** the loop exists and is not on the page; the head passes; the
    waist does not and why; it is being redone; the stills stay for the head shape.
- **Round 10c's loop (`old-walk9-3s`, handed back at 15:39) proves the method and does not pass yet; not shown to
  Roger** (`67142ee8`, `cca1f788` on `claude/drawn-frames-r9`; the lane took 17 minutes).
  - What holds: the waist is the same in all 90 frames (the uncovered support equals the master to within 1.4
    levels), the waistcoat's edge reads as a wash, the strip, the crease and the band's old top outline are gone, no
    byte changed outside the support (the lane's check; `loopdiff.py`, a fifth tool of the outside session, counts
    changed pixels per frame inside named boxes and outside them). The lane writes `out = frame + w (Mc - frame)`
    instead of adding the difference, because each frame's old outline sits about a pixel off the median; accepted.
    `loopscan.py`: waist median 8.51, largest 13.43, seam 8.25; nothing stands out.
  - The master's finish: pale arcs and faint seams in the yellow (the fill was made of patches and the band's old pale
    rim shows through), a ruler-straight and too heavy hem line at the front, a straight top and a covered back
    outline at the far left, small teeth on the waistcoat's edge under the cuff.
  - The sleeve's tip, in about 45 frames: the hem line drawn across the tip (an X in 22 to 29 and 70 to 75), the
    sleeve's lower outline ending in a stub (30 to 39, 76 to 87), the sleeve's corner left open (34 to 39). One fault:
    by colour the sleeve's yellow cannot be told from the band's, nor its dark outline from the old dark crease. No
    per-pixel rule decides that.
  - **Measured: the forearm is a rigid drawing too** (`torsotrack.py` with `--box -130,170,-420,-200 --fit
    -20,25,-300,-268`; shift -16.8 to +30.8 px in x, -12.0 to +9.5 px in y, turn -12.6 to +7.6 degrees, fit error 6.0,
    at least 94% of the fit's pixels kept). In its own coordinates the sleeve from the elbow's bend to the cuff is
    seen alike in every frame, outline included.
  - The lane's two "specks on the back at (114..118, 241)": those pixels are plain opaque sweater yellow in rounds 9,
    10 and 10c. Whatever its check counted is not a speck; the lane was asked to fix or drop the check.
  - **Round 10d, briefed at 15:45:** layers inside the support only. Under, the clean torso master; over it the
    sleeve, by a matte made once in the forearm's coordinates and carried by the forearm's track (inside it the frame's
    bytes stay, outside it the master shows right up to the sleeve); the hand and the stick by colour as before. The
    master's yellow from the band's wash as a smooth field with the band's own grain on it, the hem's new stretch in
    the existing outline's weight on one smooth curve, the far left and the wedge under the cuff put right. Loop
    `old-walk10-3s`; the master alone at six times the size on three grounds, the forearm with the matte's edge, all
    ninety waists, the sleeve's tip in seven frames beside round 9. Roger was told at 15:46.
- **Round 10d's loop (`old-walk10-3s`, handed back at 15:59) passes on the master and the sleeve** (`7870131b`,
  `4f32cf7e`). The master alone at six times the size on paper, sky and a dark ground: one clean wash with the band's
  grain, no arcs or seams, a soft waistcoat edge, the hem one curve in the old outline's weight, the trousers' fill not
  to be found. The sleeve's matte hugs its outline on the forearm's median; in the seven tip frames there is no X, no
  stub and the corner is closed. The outside session's own checks: `loopdiff.py` against round 9, 0 pixels changed
  outside the head box and the waist box in all 90; against `old-walk8-3s`, 0 outside the waist box (the head rows are
  the ones already reviewed); `loopscan.py`, waist median 8.53, largest 13.46, seam 8.41. Left, by the lane's own list
  and seen at six times the size: a ragged brown fringe under the wrist (frames 0 to 13 and 41 to 56), a tick of two
  or three pixels at the sleeve's corner (36, 38, 86), one dot in frame 22. The lane's speck check had only printed
  pixel values; it is dropped.
- **Round 10e (briefed at 16:02, handed back at 16:11): `old-walk11-3s`, the loop shown to Roger** (`3ecfcb91`,
  `b97269ee`). The fist joins the sleeve's layer (it tracks with the forearm; its outline neither thins nor doubles),
  and in the matte's soft edge a frame pixel that disagrees with the sprite's own median takes the master. Gone: the
  crumbs under the fist in frames 6 to 10 and 53 to 55, the tick at the corner, the dot in frame 22 (made by 10d's
  outline guard). The outside session's checks: against round 9, 0 changed outside the two boxes; against
  `old-walk8-3s`, 0 outside the waist box; against `old-walk10-3s`, a median of 61 pixels a frame, all within x -26
  to +33, y -273 to -251 about the origin (under the wrist and at the sleeve's corner); `loopscan.py`, waist median
  8.49, largest 13.42, seam 8.41, nothing stands out; `headmatch.py` against his stand in frames 0, 30 and 60, 0 px
  cut. All ninety waists looked at, at four times the size (the lane's sheets for frames 40 to 89 and 0 to 39 of 10d,
  which differs from 10e only in that small box), and frames 0, 12, 44 and 52 in the page's own cut.
  - What is left and said to Roger: under the cuff a small wedge of the waistcoat's front shows when the arm lifts
    (frames 0 to 2, 11 to 13, 41 to 52, 56 to 60); its lower edge is a little ragged at four times the size and above.
    It reads as waistcoat and lies outside the master's change.
  - **Round 10f (16:16 to 16:21), tried and not kept:** the lane carried the waistcoat's edge through under the wrist
    in the master (`old-walk12-3s`, `0a1e30c9`, committed for the record). Better in frames 11, 48 and 52; unchanged
    in 0 to 2 and 44 (their ragged bits lie inside the sleeve-and-fist matte); worse in about 18 frames (20 to 29 and
    64 to 75), where the new strip of waistcoat shows as a thin brown sliver between the low sleeve and the band. One
    waistcoat edge in the master cannot serve every pose of the arm; deciding it per frame by colour is the kind of
    rule the layers replaced. The lane's verdict, and the outside session's after looking at its wrist picture:
    `old-walk11-3s` stays, with the small ragged wedge Roger has been told about.
- **Roger's page, version 22 (16:14):** the walk moving at the top beside his stand; the chin and the waist each as her
  drawing, round 9 and the new frame; how the waist was made, in two lines; the whole figure; the crook as his
  decision; the three hours' delay and the ragged edge under the cuff said plainly. He was told in chat with the
  link. The walk joins the hand-over on his yes.
- **Lessons of the afternoon, for whoever fixes the next loop** (also in the generation notes on the lane's branch):
  measure first whether the part keeps one shape (`torsotrack.py`); if it does, fix it once on a master in its own
  coordinates and carry it; whatever passes over it and shares its colours (a sleeve over a sweater) is a layer of its
  own with a matte made once, because no per-pixel rule can tell them apart; and look at the master alone before any
  frame is built.
- **The 13:40 check-in** (the scheduled one, read at 13:46): this branch's head unchanged at `e7d07761`, no Mac round
  or phone news. The check-in's stored text was rewritten with the present state.
- **Roger's page, version 18 (13:00):** the two points, her drawing beside round 9 for each, the cause and the fix; the
  crook as a question; the older man's stand and seat as final; the hand-over's section says the main line has merged it.
- This branch's head is still `e7d07761` (fetched 12:56); the hand-over branch equals it. The walk joins the hand-over
  only after Roger's yes.
- The two lessons are in [working-with-roger.md](../working-with-roger.md): her outline is hers everywhere on the head; a
  review goes over the whole figure against her drawing, region by region.

## Drawn frames: this branch's session took the hand-over (28 November 2026, 04:45, Seattle)

- Seen by the outside session at its 04:40 check: this branch's head is `e7d07761` (03:55), "Merge
  claude/drawn-frames-handover (8cc66772) into claude/integrate-next", and `claude/integrate-next` is the same commit. The
  hand-over's line was kept over a parallel integration of this branch's own; its entry is "One integration for the next Mac
  round" on this branch, with its checks (the whole Linux run, 3,339 tests in 484 suites) and what it ported on top (the
  stopwatch names a picked pack; broader start-clip tests).
- `claude/drawn-frames-handover` was fast-forwarded to `e7d07761` by the outside session, so that what it delivers next
  starts from this branch's head: the older man's walk, when Roger has said yes to `old-walk7-3s` (one manifest entry, the
  frames, a bake). He has not answered yet.
- Nothing else changed since 03:00: the operator's session idle, the ledger at $22.87 of $40.

## A bullet that branch added to an entry kept elsewhere

Added at the end of "Drawn frames: round 9's stills pass the outside session's look; the hand-over meets a moved work
branch (28 November 2026, 02:05 to 02:15, Seattle)", which is in
[progress-2026-11-21-to-2026-11-30.md](progress-2026-11-21-to-2026-11-30.md) without it:

- **The hand-over is ready, 02:59.** `claude/drawn-frames-handover` at `8cc66772` contains this branch's head `977ad308`
  (`git merge-base --is-ancestor` holds), so merging it here is a fast-forward for as long as this branch stays there. The
  integration agent's work on it (`cbcb5ad8` the merge with every conflict resolved keeping both sides, `3a31b45c` the
  packs starting on their own first frame as the clips now do, `58a9c039` and `84d85fc6` the documents): the guard tests
  15 of 15; WidgetCore's pure tests 32 passed on Linux, the bundled-packs test among them on the real table and fonts; the
  app type-check status 0 on a quiet machine, with only the six known UITests gaps (two runs on a loaded machine flagged
  type-check times in files the merge did not change); the strings check clean; the Python tests passing (the bake 77 with
  6 skipped). The fonts, the table, both plists, the frames and the manifest are byte-identical to the state before the
  merge. Linux could not run the rest of WidgetCore's target, SceneRendering, the widget or the app (type-checked only),
  the simulator check or the release harness: those are the Mac round's. Its way in is
  `docs/handoffs/drawn-ages.md`, "For the main-line session". Seven packs; the older man's walk waits for Roger's yes on
  `old-walk7-3s`. Roger was told he can ask this branch's session to merge it.
