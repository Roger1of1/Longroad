import SwiftUI

/// 场景渲染包的命名空间（规格 10.2 / 10.6 / 10.8 / 13）。
///
/// 依赖边界：SwiftUI、SceneEngine、VitalsCore, and FigureRig (the figure's pose, since 28 October 2026)。视图只读 `SceneParameters` 画图，
/// 不做语义计算。
/// 对外入口只有 `SceneView(parameters:context:)`；渲染实现经 `SceneRenderer` 抽象选择（替换点见 `SceneRendererRegistry`）：
/// the watercolor renderer since 24 October 2026 (D-UI-13), the placeholder as its fallback.
///
/// 3.1.0（阶段 6）：旁白补位置与精神头（Task 2）；肢体动画时钟下沉到渲染层（Task 9，裁定 R-P6-6）——`LimbClock` 由 AppCore 迁入，
/// app 屏只按 `SceneSchedule` 取语义参数，`context.animatesLimbs` 为真时渲染实现自己驱动动画。
///
/// 3.2.0 (24 October 2026, D-UI-13): the watercolor renderer draws every family (the illustrator's figure, watercolor sky,
/// hill, sun, cloud and rain from the package's resources); the placeholder is its fallback.
///
/// 3.3.0 (28 October 2026, the walk): the watercolor figure is the illustrator's 20 PSD parts placed by a pose source
/// (`FigurePoseSource`) and drawn strip by strip in a `Canvas`, in place of the five pieces with their bob and scarf swing. The
/// walk is the skeleton's (`RigPoseSource` over FigureRig, walk set C): moving on the app screen at up to 30 fps, a settled still
/// in widgets and under Reduce Motion; the other postures keep the PSD's drawn pose.
///
/// 3.4.0 (1 November 2026, the smooth-player research, item 4): a new body, spirit or slope while the figure walks on the app
/// screen blends in over half a second (`RigPoseSource.Walk.blend(from:at:)`, the old and the new walk mixed joint by joint)
/// instead of replacing the walk in one frame (13–28 PSD px at the largest joint). With it, from FigureRig's player (not a
/// versioned engine): the start step after the focus-end stretch turns its foot in the air about a blended pivot near flat, so
/// that foot moves by up to about 2 PSD px for a few frames and the knee no longer breaks its speed (557 px/s). Every other frame,
/// every still and the widgets draw as in 3.3.0.
///
/// 3.5.0 (3 November 2026, the player and its pipeline ready for new animation): a posture change on the app screen (walking to
/// reading, standing, running or resting and back) blends over half a second (`RigPoseSource`, the drawn pose as a skeleton mixed
/// joint by joint with the walk) instead of cutting in one frame (the hip moved 16–48 PSD px). What each posture plays comes from
/// the postures manifest (FigureRig's `FigurePostures`), whose bundled entries play what 3.4.0 played; every frame without a
/// posture change, every still and the widgets draw as in 3.4.0 (`tools/figure-rig/app-probe`'s `release-poses` digests).
///
/// 3.6.0 (3 November 2026, the GPU mesh plan's phase P2): a second renderer for the app screen's moving figure, Metal
/// (`FigureMetalRenderer`, `FigureMetalView`: the fixed meshes in a `CAMetalLayer` on a `CADisplayLink` at the 30 fps cap, posed at
/// each frame's target time, version 5 deformations included), selected only by the DEBUG launch argument `-DVFigureRenderer
/// metal` (`SceneFigureRenderer`); the pose source gives mesh frames from the same choices as the strips (`meshPose(for:)`).
/// Without the switch every build draws as in 3.5.0: the same `TimelineView` and `Canvas`, every still and the widgets.
///
/// 3.7.0 (3 November 2026, the player's efficiency): the app screen's figure moves at 15 frames a second under Low Power Mode or
/// when the device is seriously hot, and shows the still when it is critically hot (`SceneEnergy`), back to 30 when conditions
/// clear; on the `Canvas` path and the Metal path alike. Under normal conditions every frame is drawn as in 3.5.0; the clock only
/// leaves out frames identical to the one on screen while nothing moves (`SceneAnimationHold`; the Metal path's display link
/// stops by the same rule). Stills and widgets are unchanged.
///
/// 3.8.0 (4 November 2026, Roger: "全面开干"; the figure-alive notes, docs/research/2026-11-04-figure-alive.md): the standing and
/// resting figures are alive. Moving, a standing figure plays the postures manifest's breathing hold (the cyclic `idle_breathe`
/// with the player's layered idle) instead of the PSD's drawn stride, and the trigger table on it (`FigurePoseSources.triggers`,
/// now the recommended table): a seeded look around, nod or shift of weight every 20–40 s while it idles, and the library's
/// stretch when a focus session ends while it stands. A resting figure breathes the same way, without picks. Posture changes
/// into and out of them blend as 3.5.0's do. Stills (widgets, Reduce Motion, critical heat) of standing and resting draw the
/// breath's first frame, the player's stand, instead of the drawn stride. Their frames are no longer held by the clock: a
/// standing or resting Home asks for frames as a walking one does, at 30 fps (15 under Low Power Mode or serious heat). The
/// actions the player plays are the library's since 4 November too (nine clips calmer or smoother; Release's stretch after a
/// focus session is the frozen version 1, unchanged). Walking, running and reading, their stills and the walk's stretch draw as
/// in 3.7.0; a drawn reading figure also holds its frame now with the table on.
///
/// 3.9.0 (4 November 2026, the shoe specks; docs/research/2026-11-04-shoe-specks.md): no paint torn off the walking figure's
/// shoes. At push-off the strips carried the instep's paint across its fold, 7–15 stray pixels a walk around each push-off on
/// Home and in the widget bake. Now a shoe that creases (FigureRig's `PartPose.creases`: a strip squeezed under
/// `StripPose.creaseArea`) is cut finer (4-px tiles at most) and its strips meet without `FigureDrawing.seamOverlap`. That
/// changes the shoes, and only the shoes, in the walk's frames where one creases (about 40 % of them; the walking still's far
/// shoe too: 34 device pixels at the crease on Home @3x): no stray pixel across the four slope tiers and the bodies at 30 fps and
/// 240 Hz (2,613 before), no hole, the seam check's doubled outline pixels fewer. Every other part, posture, clip and still draws
/// as in 3.8.0 (`release-poses`: the walking cases changed, the rest the same).
///
/// 3.10.0 (9 November 2026, Roger on TestFlight 1567.2: "现在首页还是没在动，你尝试让它动起来我看看"; the figure-animation
/// handoff, "The figure visibly alive"): Home's figure visibly moves in every posture. Reading, the posture Home shows most of a
/// seated day, plays the standing breath and the standing figure's picks (no seat in the art, no clip holding a book up) instead
/// of the PSD's still stride with its book; running walks (walk set C, in place) instead of the still stride; resting plays its
/// own quiet picks. The trigger tables (`FigurePoseSources.triggers`, now `FigurePostureTriggers.recommended`) pick sooner and
/// more often: standing and reading within 2–5 s of a stage starting or of the figure coming back into sight, then every
/// 6–15 s, from a look around, a look up at the sky, a deep breath and a nod (the breath itself, which showed nothing, and a
/// shift of weight, which popped the upper body about 5 pt as it started over the breath, are no longer picks); resting within
/// 3–6 s, then every 8–18 s, with a yawn among them. Stills (widgets, Reduce Motion, critical heat): reading draws the stand
/// without a book, running the walk's contact pose; standing, resting and walking as in 3.9.0. No posture of the bundled
/// manifest holds its frame any more, so every Home draws at 30 fps (15 under Low Power Mode or serious heat) while the figure is
/// in sight. Walking, its stretch, the first second of standing and resting, and every still but reading's and running's draw as
/// in 3.9.0 (`release-poses`: reading and running moving and still changed, to standing's and walking's; the new cases of
/// Home opened on a standing or resting figure for 20 s pin the picks).
///
/// 3.11.0 (9 November 2026, the light through the day; UI decision D-UI-17, Roger: "按真实时间"): a painted picture is lit by
/// the local time of day (`SceneRenderContext.daylight`, `SceneDaylight`) instead of by the appearance. By day (07:30–16:30) it draws the light art
/// exactly as 3.9.0 drew it in the light appearance, now in the dark appearance too; by night (19:45–04:45) the `-dark` art the
/// dark appearance drew all day, with the moon (`watercolor-moon`, new) in the sun's place and the figure in a cool light; the
/// twilights crossfade the two from the top of the sky down, multiply a glow over the sky and the hill (muted under cloud and
/// rain), sink and warm the sun, and turn the pencil, the projection and the focus track from the day's ink to the night's.
/// The default light is `.day`, so a context without a clock (previews, the onboarding example) draws the light art in both
/// appearances. Unchanged: full sketches (pencil on the page) and monochrome pictures, which keep the appearance's paper and
/// ink (monochrome weather silhouettes follow the time: the sun by day, the moon by night); the figure's poses
/// (`release-poses`), the layout and every engine output.
///
/// 3.12.0 (10 November 2026, Roger on TestFlight 1594.2: "不够在手机里活动度，感觉有时候卡住了也不确定"; the figure-animation handoff,
/// "Home's figure lively and never stuck"): Home's standing, reading and resting figure is never still. Between its picks the hold
/// breathes twice as deep (the shoulders and the hanging arms about 1.5 pt each breath) and a light breeze that comes and goes
/// over seconds leans and waves the scarf's tail and lifts the hair (FigureRig's `FigureActionStage.standingBreath` and
/// `standingBreeze`, the player's opt-in `breath` and `breeze`). The tables pick sooner, more often and from more clips, never the
/// same twice in a row: standing and reading within 1–3 s, then after every 3–8 s of the hold, from ten calm actions with
/// `shift_weight` back as a slow weight sway (an additive clip no longer drops the held breath under it, which popped the upper
/// body about 5 pt); resting within 2–5 s, then after 5–12 s, from seven. A posture's stage is seeded by the second it starts
/// (`RigPoseSource.Staged.seed(startingAt:)`), so Home does not repeat one order of picks on every launch; and a clock set back no
/// longer freezes it (`Staged.offset`). Unchanged: walking, running, the stretch after a session, every still (widgets, Reduce Motion,
/// critical heat), the stages frozen for the UI tests, the frame rate and its power policy (`release-poses`: the moving standing,
/// reading and resting cases and the two Home cases changed, every other case as in 3.11.0).
///
/// 3.13.0 (10 November 2026, figures of other ages and builds; docs/handoffs/characters.md, "Adding a figure to the app"): the
/// watercolor figure can be drawn as another body (`SceneFigureBody`, the environment's `sceneFigureBody`; FigureRig's
/// `FigureBody`): its own walk on its legs, every clip retargeted onto it, its own painted slots
/// (`figure-part-<id>-<key>.png`), on `Canvas` only. Only the app's DEBUG launch argument `-DVFigureBody <id>` sets one until the
/// choice of body is wired (`SceneFigureBody.resolved(family:age:)`, FigureRig's `FigureBodyCatalog`). Without a body every
/// build draws exactly as in 3.12.0 (`release-poses`: all cases as before).
///
/// 3.14.0 (10 November 2026, the calm hands; Roger's "可以" to slowing the fast hands of Home's picks; the figure-animation
/// handoff, "Calm hands"): five of FigureRig's bundled clips that Home's figure plays move their hands more slowly where they were
/// fast: `shade_eyes` and `wipe_sweat` (the hand's way up to the brow and down again), `yawn` (the hand's last move to the mouth),
/// `stretch` (the arms' first drop from the top; the standing figure's focus-end cue and an idle pick) and `scratch_head` (the
/// arm's drop from the head). Each key-to-key stretch where a joint's step changed by more than 20 PSD px (about 2 pt on Home) from
/// one 30 fps frame to the next was lengthened by whole frames, until none does (the largest change 74.5 → 19.4 px); the poses
/// and beats are the same, each clip 0.1–0.53 s longer. Unchanged: the frozen version 1 stretch a walking figure plays at a focus
/// session's end (`FigureActionClips.stretch`), every other clip, the tables, the stills and the frame rate (`release-poses`:
/// the two "home" cases changed, their first 20 s picking some of these clips; every other case as in 3.13.0).
///
/// 3.15.0 (10 November 2026, the older man; docs/handoffs/characters.md, "The older man"): the illustrator's older man ships as
/// a body (FigureRig's `figure-body-old.json` and his images `figure-part-old-<key>.png`), with a prop slot, the cane, held in his
/// near hand (character.json `holds`: the near arm keeps one pose against the chest, the cane drawn rigidly with the hand, its
/// tip never under the ground), and an older body's pose source plays calmer standing picks (`FigurePostureTriggers.forAge`:
/// `FigureActionTriggers.older`, without the kick and the stretch). Only the DEBUG launch argument `-DVFigureBody old` draws him
/// until the choice of body is wired. Without a body every build draws exactly as in 3.14.0 (`release-poses`: all cases as before).
///
/// 3.16.0 (11 November 2026, the figure's daily age, phase 2; design note `docs/plans/2026-11-10-figure-daily-age-design.md`): the
/// day's age picks the body every build draws. `SceneFigureBody.resolved(family:level:)` maps `SceneParameters.figureAge` (child,
/// middle, old) to the catalog's age in the person's figure family, and Home and every widget family set it as `sceneFigureBody`,
/// so the older man is drawn on old-timer's days (the reference on the others until more ages are painted); a sketched figure and
/// parameters without an age draw the reference exactly as in 3.15.0 (`release-poses` unchanged). New: `SceneFigureHead` (the week
/// strip's small heads), `FigureAgeOverride` (the beta preview, drawing only), and VoiceOver naming the day's age
/// (`SceneVocabulary.figureAgeWord`).
///
/// 3.17.0 (11 November 2026, the grown-up; docs/handoffs/characters.md, "The grown-up and his coat"): the illustrator's grown-up ships as a body (FigureRig's `figure-body-middle.json` and his
/// images `figure-part-middle-<key>.png`, the first family's middle age), in a long coat: a new optional slot, `skirt` (the
/// coat's part below the hips), is drawn over the legs and under the pelvis and follows both legs (FigureRig's
/// `SlotSkin.skirtBinding`: its front on the thigh in front, its back on the thigh behind, its hem hanging from the knees when
/// the hips flex), so walking opens the coat and sitting lays it on the lap. His far arm, which she did not paint, is a stand-in
/// (the near arm copied to the far side, darker). A grown-up's day draws him (the wiring of 3.16.0 resolves the first family's middle age to him). Without a body every build draws exactly as before (`release-poses`: all cases as before).
///
/// 3.18.0 (11 November 2026, the older man's cane steps; Roger: "老人背后的那个手不用动，前面那个手应该提起拐杖去走"; docs/handoffs/
/// characters.md, "Props held: the cane (version 2)"): the older man (`old`, drawn on old-timer's days) walks with his cane as a
/// third contact. It moves with his far leg: lifted a little, swung forward and planted with that foot's heel strike, its tip then
/// on one spot of the ground while he moves over it (it moves with Home's in-place ground as a planted foot does), leaning from
/// forward to back; standing, it stays planted ahead of him while the breath moves the body. His near arm reaches the cane's top by
/// two-bone IK from the shoulder (FigureRig's `RigSkeleton.plantArm`, the body table's `holds.plant`); his far arm keeps its drawn
/// pose behind his back in the walk and the stand (`arms.far` "still"), and his clips move it from there. The reference and every
/// other body draw exactly as in 3.17.0 (`release-poses`: all cases as before).
///
/// 3.19.0 (10–11 November 2026: the run-cycle branch's work of 9 November, `claude/run-cycle`, reconciled with 3.12.0 to 3.18.0 on
/// `claude/aesthetic-figure`; Roger: "全面开干", "继续优化", then, after a one-take video of every posture, "现在围巾动的很不自然，
/// 头发没必要动，可以减弱手脚关节连接的线使其更加真实" and "跑步姿势的手臂摆动很不自然，其他的姿势都还好"): the running figure
/// runs, resting and reading sit on the ground, the scarf hangs and sways in 3.12.0's breeze, the hair stays, and the joint lines
/// are softened.
/// - **Running** (docs/research/2026-11-09-run-cycle.md) plays the procedural run (`FigurePostures.Plan.run`, FigureRig's walk
///   with `WalkGait.run`: 171 steps a minute at Steady, a flight every step, the hip lowest at mid-stance, a forward lean)
///   instead of the walk it played from 3.10.0 on, on the same rigs, caches, frame rates and Metal path. Walking to running and back on screen
///   changes the gait of the rig shown, easing one into the other over 0.7 s with the phase running on and the feet on the
///   ground where they landed; leaving the run for another posture slows it to the walk on that rig first, then blends as the
///   walk does; coming into it from another posture blends into a walk that speeds up into the run. Its arms swing against the
///   legs from the shoulder (docs/research/2026-11-09-run-arms.md: the arm and elbow targets lead by the springs' own lag,
///   `armLead`; each arm furthest back as its own foot lands, 60° from the shoulder, the elbow 79–93°, the hand from beside the
///   hip to the chest; through a change of gait the arms read it 0.2 s ahead, `WalkSolver.armGait`). A session that ends while
///   the figure runs plays no stretch (the walking run stretched). Another body (3.13.0) runs the same run with its lengths on
///   its own legs, from and back to its own walk (`RigPoseSource.running`, `Caches.walkGait`).
/// - **Resting and reading sit on the ground** (docs/research/2026-11-09-sit-ground.md), the hillside under the figure's feet,
///   instead of the standing breath of 3.10.0 to 3.14.0. Moving, either posture sits down (`sit_ground_down`: the back foot steps up, the
///   knees give, the hips go down behind the heels, a hand down for support, the hips land on the slope at their own x), then
///   rests with the knees up and the forearms over them (`sit_ground_idle`) or, after a moment of that, brings the book up and
///   reads (`read_ground_idle`: the head bowed, a page turned now and then); leaving, it stands up, pushing on the ground with
///   the near hand (`sit_ground_up`), before the next posture blends in. Resting and reading change over seated (the seat's
///   stage goes on with the other hold and table: no standing up between them). The reading book is drawn again, at the far
///   hand, only while the posture is reading (`WatercolorFigureStyle`, `FigurePostures.readingHoldsBook`; 3.10.0's standing
///   reading drew none). The seat's clips are retargeted onto another body as every clip is (3.13.0).
/// - **Picks** (`FigurePoseSources.triggers`, `FigurePostureTriggers.recommended`): the standing figure's table, its deeper
///   breath and its breeze are 3.12.0's as they are. Resting and reading, seated, keep the pace 3.12.0 gave resting (a pick
///   within 2–5 s of the figure settling on the seat or coming back into sight, then after every 5–12 s of the seat alone, never
///   the same clip twice in a row) with their own tables of gestures that are right for a seated figure and keep the seat: no
///   standing clip plays over a seat (`FigureActionStage.keepsSeat(_:over:)`), whatever a table names; 3.12.0's resting picks
///   that are standing clips of the whole body (a deep breath, a look up, a look around, a shift of the weight) would stand the
///   figure up. The seat breathes as deep and has the same breeze as the standing hold (`FigureActionStage.seatedBreath`,
///   `seatedBreeze`), so 3.12.0's never-stuck measure holds seated too (FigureRig's `HomeLivelyTests`).
/// - **Folds drawn whole**: a limb folding over at a bent joint (the run's knee in mid-swing, the seated knees and the coat)
///   is cut finer and puts the strips its fold turns over first in the fold's layer (FigureRig's `StripLayout`), so their
///   unpainted corners no longer cut holes or leave specks in the paint around them.
/// - **The scarf hangs, the hair stays** (docs/research/2026-11-09-scarf-hair.md), in every posture, still and moving. The
///   scarf's tail (FigureRig's `ScarfModel`, the lab's `scarf`) streamed back as the PSD paints it, swung on the chest's
///   accelerations and flapped 4° at a fixed 1.4 Hz even standing or seated. It now hangs from the knot like a knitted tail:
///   under gravity, resting on the back when the figure stands, sits or reads; trailing a little walking (about 13° from
///   straight down at the tip) and about 40° running (the relative airflow); lagging and settling on critically damped
///   springs, within about a second of a stop; never in front of the back's line, so never round to the face or the book;
///   with a slow, light drift (1.5° at the tip, none in a widget loop). It is drawn behind the near arm (after the torso;
///   `FigureSkin.drawOrder`); the collar stays on top. The hair no longer turns against the head (the action player's
///   follow-through, mix 0; a clip may still ask for it), and the posture players draw it as one strip, as the walk always did.
///   3.12.0's breeze now moves the tail through this model and leaves the hair alone ("头发没必要动"): in a gust that comes and
///   goes over seconds it lifts the tail off where it hangs (up to 11° at the tip's segment) and sways it slowly on top (0.6 Hz,
///   up to 12°), after the back's line has held each segment, so the tail still never comes in front of the back; the tip moves
///   at least 1.5 pt in every second on Home with no step changing by more than 0.4 PSD px between frames (3.12.0 leaned the
///   streaming tail 9° and waved it 5° at 0.55 Hz over the 1.4 Hz flap, and lifted the hair's tips).
/// - **The joint lines softened** (docs/research/2026-11-09-joint-lines.md) in the reference body's part images
///   (`Resources/figure-part-*.png`, from the parts lab's art through examples/character-parts-lab/tools/joint_lines.py and
///   3.13.0's per-body pipeline, tools/watercolor-art/build_figure_parts.py): each part's own pencil outline
///   across the limb at a joint end is faded into her paint where the moving figure lays it over the part it joins (the
///   thighs' ends over the shins at the knees, the near forearm's over the upper arm at the elbow, the near upper arm's at the
///   shoulder, most of the way; the ends the joined part covers all the way). Silhouettes and her clothing edges keep their
///   lines. The part images' resampling no longer brightens the one-pixel ring just inside every edge. Only colours change:
///   every alpha, paint mask, strip, mesh and pose is as before, on the `Canvas` path, the Metal path, the stills and the
///   widgets alike.
/// - **The older man's cane** (3.15.0) goes on with the new postures: running, his near arm keeps the walk's pose on the cane
///   (`RigSkeleton.holdArm`, the run being the walk's solver with another gait); resting and reading, his hand with the cane
///   turns forward about the wrist until the cane's tip is on the ground, as the hold always does for a lower shoulder, so the
///   cane is never under the ground. His standing hold plays 3.15.0's calmer table (`FigureActionTriggers.older`); his reading
///   plays the reading table of the seat (standing picks would be refused over the seat), his resting the resting one.
/// - **On every body Release draws** (3.16.0 to 3.18.0 resolve the morning's age to the child, the grown-up or the older man): the
///   run with its arms, the ground seat with the seated picks and tables, the hanging scarf in the breeze, the still hair and the
///   softened joint lines are the same on each, on its own skeleton. The grown-up's coat (the `skirt` slot, which follows both legs)
///   runs with him and pools on the ground behind his hips when he sits; the older man's stepping cane keeps its hold in the run, and he puts it down to sit, standing behind his hips (his near hand free for the seat's clips and the book), so it stays within the body's own reach.
/// Stills (widgets, Reduce Motion, critical heat): standing the stand and walking the walk's contact pose, as in 3.18.0;
/// resting the seat's first frame (`sit_ground_idle` at 0 s) instead of the stand; reading the book up (`read_ground_idle` at
/// 2 s) instead of the stand without a book; running the settled run mid-flight (`RigPoseSource.runStillPhase`) instead of the
/// walk's contact pose. 3.11.0's light by the time of day, the colour rule, the layout and the 30 fps cap are unchanged, and the
/// walk's skeleton is the lab's bit for bit but the scarf's tail (`release-poses`: every case changed, the tail being in every
/// frame; the walking and standing cases by the tail alone).
///
/// 3.20.0 (10–11 November 2026, picture 2, branch `claude/aesthetic-picture` merged on `claude/aesthetic`; Roger: "现在用你的判断来
/// 升级审美与动画", "主要显得顶尖设计而且没有ai味道"; D-UI-18; docs/research/2026-11-10-picture-v2.md): the figure is the subject of
/// Home's picture, it stands on the ground with a shadow, and the sky moves gently.
/// - **Composition** (`SceneLayoutMetrics`, Foundation only, checked on Linux and in the app probe): on Home the child stands 34 % of
///   the frame's height (26 % before), its feet on a ground line a fifth of the way up, on a road over the middle 47 % of the scene
///   (the furthest frame of any body in any posture, the older man's cane included, keeps 21 pt inside the frame); every body is drawn at one common scale (`FigureBodyFit`), so the grown-up stands 41 % and the older man 34 %, as the
///   illustrator drew them. The top of a slope leaves room for the drawn figure's hair (`figureHeadroom`). The sky's piece (sun,
///   moon, cloud, rain) keeps to the half of the sky the figure is not in (`PlaceholderLayout.weatherPlace(figureAt:)`) and moves
///   across with a 1.6 s eased cross-dissolve (`WeatherPlaceDissolve`, `WeatherPlaceClock`), never a jump; widgets, Reduce Motion,
///   critical heat and a paused host show the new place at once. The figure keeps 21 pt inside Home's frame and clear of the sky's
///   pieces in every posture (the app probe's picture check, all three bodies).
/// - **A pool of ground pigment under the feet** (`FigureGroundShadow`, `WatercolorGroundShadow`, `Resources/watercolor-shadow.png`
///   from the hill wash): read from the pose's ground contact, so it follows a stand, a walk, a run and the ground seat, lengthens
///   with the older man's planted cane and turns away from the sun as the sky's piece changes sides; longer at dusk, almost none at
///   night, lighter under cloud and rain. One sprite: widgets and stills draw it too.
/// - **The living sky** (`SkyLife`, `SkyLifeClock`, `WatercolorBackdrop`), procedural on the painted sheets: the sun's rays breathe
///   (±6 % over 6 s) and turn (±2° over 20 s) round a still disc; a cloud sways ±6 pt about its own place (40 s, 52 s with rain), so
///   it always half covers the sun; rain slides down; at night three stars dim to 55 % and back (3.1, 4.3, 5.2 s). A function of the
///   seconds since the sky began, on the picture's own clock (`SceneAnimationClock`), so the frame-rate policy and the 30 fps cap are
///   unchanged; widgets, Reduce Motion and critical heat draw its rest phase.
/// `release-poses` unchanged (figure space); the pictures of Home, the widgets and the onboarding example move.
///
/// 3.21.0 (14 November 2026, the eye drawn as her PSD layers it): the reference's half-closed blink
/// (`Resources/figure-part-features@eyesHalf.png`) keeps her eye from right under the lowered lid (row 55 of the features layer,
/// where the lid ends; row 58 before), so its pupil no longer shows a band of the eye white across it; the eye white stays under
/// the features, as her PSD layers them (eye_hi 31 under features 32) and as the open eye has been drawn since 29 October 2026.
/// The grown-up's far arm (`figure-part-middle-uarm_far`, `-farm_far`, `-hand_far@relaxed`, `@open`, `@fist`) is regenerated
/// against the reference's parts as they are now (its shade was measured on her parts before their joint lines were softened):
/// colour only, at most 1/255 a channel. The rig v2 eye stand-ins the lab and FigureRig's slots use (examples/character-parts-lab,
/// make_standins.py) lay the eye white under the pupil too; FigureRig's paint mask of `eye.half` gains the cell under the lid.
/// Paint masks of every part, boxes, `release-poses` and the Home, widget and example pictures between blinks are unchanged.
///
/// 3.22.0 (14 November 2026, the action pruning, `docs/research/2026-11-14-action-pruning.md` section 10; Roger: only actions
/// that show the body's state, a pack for each age, nothing that reads as sad or unwell, "得给不同年龄段分出真正有意义的走路的姿势包与
/// 相对应的交互体验"): the moving figure plays FigureRig's `FigurePacks` (`FigurePoseSources.packs`).
/// - **The cell** (`RigPoseSource.cell(_:body:)`): the body drawn and the day's age (the reference is the child on a child day, the
///   no-level young figure otherwise; the grown-up and the older man their own), the energy column (the reading's band, steady when
///   unknown) and SceneEngine 3.13.0's `recovering`. Each posture of clips plays its cell's table: standing at least three
///   body-state picks (a weight shift, a deep breath, a stretch, the child's bounce on the toes, the grown-up's shoulder roll and
///   hand on his back, the older man's lean on his cane, a yawn when tired; after a workout the brow wipe and the hands on the
///   knees), within 1–3 s of Home showing the figure, then every 3–8 s (tired a second slower, the older man a second calmer);
///   the ground seat a deep breath, with a seated yawn and a doze when tired resting and a seated yawn when tired reading (no doze
///   over the person's reading; the seated yawn waited over the resting seat until the hands-to-the-face fixes below). The looks, the
///   nod, the shrug, the head scratch, the eyes shaded, the pebble kick and the stone chain are in no table (`FigurePacks.retired`;
///   still bundled). A new cell on the same stand or seat is taken by the stage drawn, in place (`FigureActionStage.change(to:triggers:)`).
/// - **The tired column blinks heavily** (FigureRig's `FigureActionPlayer.BlinkProfile.heavy`: longer blinks that open slowly, now
///   and then a held half lid), set on the stage drawn when the band crosses from fine to tired and back
///   (`RigPoseSource.blinkProfile(_:)`); only the reference's painted lids show it. **The child day walks livelier**: the reference
///   walks `WalkGait.childDay` (a 1.00 s beat, a higher swing) when the day's age is child, C with no level and on other days.
/// - **The check-in's tell** (`energyReported`): a new energy report the picture draws (`SpiritReading.observedAt`, within 30 s)
///   plays once: a yawn when tired (seated, the seated yawn), a stretch when high (the older man leans on
///   his cane), nothing when steady. The dead long-seat cue is gone.
/// - **The walk's stops** (`FigureWalkBreaks`, `FigureBreakSchedule`): a temporary posture instead of the walk now and then, through
///   the posture changes: the tired child stops for a deep breath; the grown-up stops with a hand on his lower back, rarely when
///   fine, sooner and longer when tired; the older man pauses on his cane and sits down on the ground (`sit_ground_*`), sooner and
///   longer when tired, drained sooner and longer than low. Seeded by the second the walk began showing; Home starting on the walk
///   joins at a random phase (a glance sometimes finds him sitting down), otherwise the first stop comes 3–8 s in; never while a
///   focus session's walk moves the figure (`FigurePoseRequest.travels`), during the stretch after a session, in a run or a still.
///   VoiceOver says the walk stops now and then (`SceneVocabulary.accessibilityLabel(for:language:walkStops:)`).
/// Stills (widgets, Reduce Motion) are unchanged. `release-poses`: the "home standing" and "home reading" cases change (the new
/// tables' picks); every still, walk, run and stretch case as before.
///
/// 3.22.0 also (15 November 2026, the grown-up's hands on a raised knee; lane C of the action pruning): on the ground seat the
/// grown-up's knee comes up to his shoulder on the gentle, uphill and steep tiers and as he stands up, nearer than his arm can fold
/// to, and his elbows turned over from frame to frame (his hands jumping 22 to 600 PSD px in a frame). From FigureRig (not a
/// versioned engine): a hand on a leg its arm cannot fold to rests further down the shin (`ClipKinematics.restOnLeg`), so on a
/// grown-up's day his resting seat holds his hands on his shins with the elbows folded forward, and he sits down and stands up
/// (resting or reading; the book's hold itself is as before) without a flip; on an old-timer's day the older man's far hand no longer jumps as he stands up on the steeper tiers (227 px on
/// the steep one). The reference (the child), walking, running, standing and every still are unchanged (`release-poses`: all
/// cases as before). (Replaced at 3.24.0's merge, 17 November 2026, by product v3's limits for a hand resting on a leg or below
/// its shoulder, `ClipKinematics.resting(onLeg:)` and `opened`, which hold the same seat: `GroundSitTests.grownUpRestingSeat`.)
///
/// 3.22.0 also (15 November 2026, the older man sitting down on the ground and getting up; lane E1 of the action pruning, Roger:
/// "老头走着要坐下来"): on an old-timer's day his near hand no longer jumps (111 to 157 PSD px in a frame) as he puts his cane down
/// and takes it up, no elbow turns back, and the cane no longer sweeps under the ground. From FigureRig: the hand lifts the cane
/// straight off its spot as his hips start to sink and lets go of it before his shoulder comes down past the grip, the arm turned
/// segment by segment to the clips'; the cane travels on and is set straight down behind where his hips come to rest, its tip
/// still while he settles; rising, the same the other way (`RigSkeleton.propShares`, `carryPlan`, `releaseProp`). On a grown-up's
/// day his far hand no longer drops 68 px as he stands up on the steep tier: a covered clip's IK target gives way with the new
/// clip's own while that one lets go (`FigureActionPlayer.coverTargets`). `FigureBodyFit.measured["old"]` reach 1.041 → 1.023 (the
/// cane no longer swings out ahead as he sits; no placement moves). The reference (the child), walking, running, standing, the
/// seated holds and every still are unchanged (`release-poses`: all cases as before). (The hand-over is replaced at 3.24.0's merge,
/// 17 November 2026, by product v3's stick, which he keeps on the ground: `SeatedCane.swift`; `coverTargets` stays.)
///
/// 3.22.0 also (15 November 2026, the hands on the knees; lane E3 of the action pruning): a figure standing after a workout
/// (`recovering`) now and then bends over with its hands on its knees, catches its breath twice and pushes off to stand
/// (`hands_on_knees_once`, drawn by weight with the brow wipe and the deep breath; Roger: "随机", no first pick); the weight shift
/// that stood in for the hands on the knees is out of those cells. FigureRig's library clip held a loop and brought its near hand
/// onto the knee in four frames (31 PSD px change of step); the one-shot slides both palms down the thighs and back. The child, the
/// no-level young figure and the grown-up; the older man's recovering stand is as before (his near hand holds the cane). Every
/// other cell, posture and still is unchanged (`release-poses`: all cases as before: none is recovering).
///
/// 3.22.0 also (15 November 2026, the hands to the face; lane E2 of the action pruning): from FigureRig, the yawn, the brow wipe
/// and the seated yawn read right on every body at Home's size. The far hand comes up elbow first and covers the mouth below the
/// eyes (it swung out at arm's length at shoulder height, and on the grown-up's long far arm covered his eye); the brow wipe lays
/// the back of the wrist on the brow with the elbow in front (it went straight up over the head with the elbow turning over, a
/// wave on the grown-up); a hand target in the head's space lands on each body's own face (`RigSkeleton.faceMap`: the older man's
/// is painted turned down about 18 degrees, so his yawning hand covered his eye); and a folded arm no longer bows
/// (`ClipKinematics.bowRoom`: the bowed limb crossed itself, tearing the older man's sleeve open as his yawning hand came down,
/// 364 px of hole, and the near arm as the seated yawn's hand went back to the knee on the steepest tier, 153 px), so the seated
/// yawn is back in the resting seat's tired picks, its check-in's tell and the older man's seat on a walking stop. `release-poses`:
/// "home resting 20 s" and "home reading 45 s" (the near arm unbowed as it folds onto the knee at the sit-down's end and in the
/// seated picks); every other case as before.
///
/// 3.22.0 also (17 November 2026, the drawn-figure widget prototype; D-UI-21): a drawn still can stand in for the figure's still
/// (`SceneDrawnFigure`, the environment's `sceneDrawnFigure`: a picture, its pixels per figure unit and its pixel at figure space's
/// origin), placed where the rig figure's origin lands at the reference's scale, lit, inked in monochrome and faded in a sketch as
/// the rig's figure is; the moving figure ignores it. `SceneParameters.figureEnergyBand` names the band the figure is drawn at
/// (the packs' column) for choosing a still. Only the Internal and Beta builds' prototype widget sets one; nil, the default, draws
/// exactly as before (`release-poses`: all cases as before).
///
/// 3.23.0 (13 November 2026, product v3, branch `claude/v3-scene`; docs/plans/2026-11-13-product-v3.md; built as 3.21.0 on
/// `claude/product-v3` while the work branch took 3.21.0 and 3.22.0, and renumbered when it was merged after them, 17 November
/// 2026, as docs/architecture.md's rule for parallel bumps says): a second composition of the
/// app screen, **the picture over the whole screen** (`SceneComposition.fullScreen`, `SceneRenderContext.appFullScreen`), for the scene
/// Home, which names each part of it in words and opens its page, and the public geometry a host places those words from
/// (`SceneGeometry`, Foundation only). The washes run to every edge; the ground's low end is at 0.707 of the height, the child stands
/// 0.224 of the height tall (196 pt on a 402 x 874 pt screen, every body at the one common scale `FigureBodyFit`), the sky's piece is
/// 92 pt wide at 0.79 of the width and 0.364 of the height, and nothing of it or of the figure rises above 0.29 of the height; the
/// road keeps every body's furthest frame 16 pt inside both edges, so it is shorter than the prototype's (it was drawn 0.214 to 0.786
/// of the width, which let the running older man out of the screen: `SceneLayoutMetrics.FullScreen.reachAhead`, `reachBehind`), and
/// the sky's piece changes sides at 0.48 of the width instead of the middle. The app probe's `check` holds all of it for the three
/// bodies, every posture Release plays, the four tiers and every twentieth of the road on five screens, 375 x 667 to 440 x 956 pt.
/// The hill's wash fills the band the hill can occupy (`PlaceholderLayout.hillTop`), not the whole screen. `SceneAnnotationLayout`
/// (public, Foundation only, tested on the real geometry) places a host's four annotations against those parts.
/// The framed picture, every widget family, the figure's poses and the frame-rate policy are exactly as in 3.20.0 (`release-poses`
/// unchanged, no frame-rate constant touched; the full-screen picture is paused by the same clock as the framed one).
///
/// 3.24.0 (13 November 2026, `claude/v3-figure-calm`; built as 3.22.0 on `claude/product-v3`, renumbered at its merge, as 3.23.0;
/// Roger, after using the app: "这个人物得去掉有一些莫名其妙的动作，比如说走着走着突然蹲下来，
/// 就是非常不自然"; D-UI-19): **a calm figure**: nothing the figure does may look unmotivated, and it never looks frozen. (1) A change of
/// level is bridged: walking or running to a seat or a stand, the stride finishes, slows and stops on a planted foot (the player's own
/// stop), the figure stands a beat (0.8 s), then lowers itself (`FigureActionStage.Entry.walking`); a seat to the walk, it rises, stands
/// a beat, takes one step and the walk's rig takes over at that step's gait phase (`FigureActionStage.stepOff()`, `Caches.stepsOff`,
/// `seedWalk`), instead of the stride being blended into the stand or the seat into mid-stride. (2) Nothing nobody watched is acted out:
/// when the picture comes into sight (a cold launch, the app back from the background, a sheet closing over it: no frame asked for in
/// `Walk.showing`), a stage made now begins in its posture, somewhere in its loop (`FigureActionStage.Entry.settled`), and a change
/// under way is over. (3) The idle gestures: standing keeps four (a look around, a slow shift of the weight, a deep breath, a look up at
/// the sky), the first 2-4 s after the figure comes into sight and then every 6-14 s (an older body's 8-16 s); the kick, the shrug, the
/// head scratch, shading the eyes, the nod and the idle stretch are gone, and so is the resting seat's nod. The breath and the breeze
/// between picks are as they were. The stretch stays as the cue of a focus session's end; the long-seat cue plays `seat_deep_breath`.
/// The engine's posture, `PostureMapper` and the frame-rate constants are untouched. `release-poses` moves for the postures of clips
/// (their first frames and picks); the walk, the run, the stretch at a focus session's end and the widgets' stills do not.
///
/// 3.24.0 also (14 November 2026, product v3's figure as animation: `claude/v3-figure-motion`, `-coat`, `-cane`, `-picks`, merged by
/// `claude/v3-figure-integration`; Roger: "这个姿势还是穿透模型了 … 现在这些动作还远远不够，过于僵硬", "目前这个还是像木偶一样"): the ground
/// seat's lowering and rise are new choreography from beat sheets (`sit_ground_down` 3.8 s, `sit_ground_up` 2.55 s; the beat before
/// the lowering is the clip's own, `FigureActionStage.standBeat` 0, and the step off follows `stepOffBeat`, 0.25 s); the scarf's
/// tail falls faster once unsupported; the grown-up's long coat is cloth once the hips are low (`FigureSkin`: hung from the hips to
/// the ground line, a blunt tail, drawn right over the hip part when seated); a hand below its shoulder keeps its elbow below it
/// and a hand resting on a leg keeps its arm from folding shut (`ClipKinematics.opened`, `resting(onLeg:)`); the older man keeps
/// his stick to sit and to rise (`SeatedCane.swift`: the tip pinned beyond his toes, the shaft on his near shoulder, the hand
/// sliding on it; `figure-body-old.json` gains an optional `seat.feetAhead`); the reader's book is the near cover with its page
/// edge, drawn in front of a cane (`WatercolorFigure.drawBook`), and `read_ground_idle` looks at it; `look_around`, `shift_weight`,
/// `read_glance_up`, `nod` and `seat_deep_breath` are keyed afresh; a clip's look-at leaves with the clip; the pool of shadow
/// under a seated figure reaches out to the feet (`FigureGroundShadow`). `FigureBodyFit.measured["old"].reach` 0.966.
///
/// 3.24.0 also (17 November 2026, `claude/product-v3` merged into the work branch; Roger: one line carrying all the recent work,
/// for a TestFlight build with everything): the two lines' figure in one. What plays when is the action pruning's (3.22.0): the
/// packs by age, energy and recovery, their cues and walking stops, its six clips and `hands_on_knees_once`, the yawn and the wipe
/// re-keyed with the face map and `bowRoom`; product v3's four calm idle gestures and its tables are replaced by the packs, and
/// the clips the pruning retired (`look_around`, `nod` among them) stay bundled but in no table. How the body moves into and out
/// of the ground seat, the coat, the stick, the reader, the look-at and the elbow are product v3's (3.24.0 above): its rise and
/// lowering under the packs' seated picks and the older man's walking stops; its stick in place of lane E1's hand-over; its elbow
/// limits in place of lane C's `restOnLeg`; the calm figure's bridged changes and settled entry for the walking stops too (a stop
/// is a posture change from the walk: the stride stops on a planted foot first). Combined where both changed one rule: a covered
/// clip's target gives way as the new clip's own lets go (lane E1's `coverTargets`, kept) on top of product v3's seat; the face
/// map over product v3's look-at; the older man's seated yawn takes his near hand off the stick to his mouth, the stick staying on
/// his shoulder (`RigSkeleton.SeatCane.release` counts a near-hand target in the head's space, as it counts the book's in the
/// chest's); his hand comes off the shaft to the knee gradually (`RigSkeleton.seatHandOff`: it jumped 178 PSD px in a frame as he
/// rose on the steep tier, 31 in the seated doze); product v3's hand-on-leg rule applies as the hips come down only (the
/// recovering stand's hands on its knees keep their targets); and the body track's look gives way to an override gesture that
/// turns the head (the reading hold's look held the head down through the seated yawn, the grown-up's arm folding shut).
/// `release-poses`: "moving reading", "moving resting", "home standing 20 s", "home resting 20 s" and "home reading 45 s" move
/// against both lines; "moving standing" and "still reading" are product v3's; every other case as on both. Found and not cured:
/// the grown-up's resting seat on the flat tier pops his near hand 65 PSD px down the shin and back from its second turn (product
/// v3's carry of a hand on a leg, `ClipKinematics.resting(onLeg:)`, as on its own branch). The drawn-figure widget prototype
/// (3.22.0 above, merged with the work branch's later head the same day) is unchanged: a drawn still stands in for the still
/// only where the Internal and Beta builds' prototype widget sets one, and nil draws every picture as this line draws it.
///
/// 3.24.0 also (18 November 2026, the drawn-figure widget prototype moves; D-UI-21): a drawn still may carry a moving picture
/// (`SceneDrawnFigure.Motion`: a view its host draws, a picture of a given size with its pixels per figure unit and its origin
/// pixel), drawn instead of the still at the same placement (its origin pixel on the rig figure's origin), lit and at the figure's
/// opacity, in full colour and unsketched only (in one ink and in a sketch the still was drawn; since the night of 18 November 2026
/// the moving picture is drawn there too, inked and faded as the still, `SceneDrawnMotionView`); the figure's anchor stays the
/// still's picture. Since 20 November 2026 (the outside review's W-8 and W-9) the painted scene draws the still again (its moving
/// path was never reached: the prototype draws the light picture wherever its figure moves), and the light picture's figure is
/// colourless and faded in a sketch, as the still; only the prototype draws either, so the version is not bumped. Only the Internal and Beta builds' prototype widget sets one (its timer-font loop); without it nothing is
/// drawn differently (`release-poses`: all cases as before), so the version is not bumped, as for the drawn still.
///
/// 3.24.0 also (18 November 2026; Roger, TestFlight 1962.2: the prototype was a black box on his phone while its motion test, a
/// plain sky and the loop alone, moved): `SceneDrawnLightView`, a light picture for a moving drawn figure (a plain sky gradient
/// in the picture's sky colours, the ground line, the loop at the still's place with its corner on the pixel grid; no painted
/// art, no blend or fade over the figure), which the prototype draws instead of the watercolour picture while its loop plays.
/// Only the prototype draws it; every other picture is drawn as before, so the version is not bumped.
///
/// 3.25.0 (20 November 2026, the outside review's F-3): from FigureRig, `bounce_toes` (the child day's standing pick) keys its
/// heels' rolls on whole frames: its ten roll keys, written in seconds by `bounce_toes.feet.js` and 0.1 to 0.3 of a frame off the
/// 1/30 s grid, are each on their nearest frame, so the heels peel and land up to 0.01 s sooner or later; every other key and
/// clip as before. `release-poses`: `child home standing 20 s` moved; every other case as before.
///
/// 3.26.0 (20 November 2026; Roger approved decision 2 of the action pruning that day, the outside review's F-7: the drained walk
/// reads tired, not sad): the figure's head is drawn no lower than -4 degrees and its feet lift no less than 0.55 of the walk's
/// lift (`RigPoseSource.tiredFloor`, in `parameters(for:)`: the walk and every stage, the stills too). Only the drained band's
/// Recover vector (-8 degrees, 0.4) is under it, so a drained figure walks and stands with its head at -4 degrees and its feet at
/// 0.55; Care (-3 degrees, 0.6) and above, and SceneEngine's vectors, are unchanged. `release-poses`: the three `walk stops ...
/// drained 60 s` cases moved; every other case as before.
///
/// 3.27.0 (21 November 2026, the scene Home's composition; the lead's decision on Roger's look at the gaps of 20-21 November, "人太大了
/// 不精致": the figure keeps its size; `docs/reviews/2026-11-21-ui-plan-scene-home.md`): in the full-screen composition only, the
/// ground's low end at 0.75 of the height (0.707 before), the figure with it, and never nearer the foot's top than 112 pt
/// (`SceneLayoutMetrics.FullScreen.groundRoom`: the ground notes and the Notebook's handle), the foot's top from the screen's
/// bottom safe-area inset (`SceneRenderContext.screenBottomInset`, new, default 0) and fixed metrics, never from a measure. The sky's
/// piece, its size, the top's clear line, the side change and the road's width are as in 3.26.0; a steep road is no longer
/// shortened on the 402 x 874 pt screen (the lower ground leaves the head's room). The framed picture, every widget family and
/// the figure's poses are exactly as in 3.26.0 (`release-poses` unchanged: the full-screen path is the only one that reads the
/// new metrics).
///
/// 3.27.0 also (26 November 2026; Roger, on his phone: the scene Home's notes covered the figure): `FigureReach`, where each
/// body's frames reach round its ground point by posture group, slope tier and band of height (measured and held by the app
/// probe's check), carried by
/// `SceneGeometry.figureZones`; `SceneAnnotationLayout` keeps every note's words, "You, today" included, and the text block off
/// it, and the notes' list ends above it (`listBottom`); `SceneNotebookHandle.bandTop` keeps under the figure's feet. These are
/// the host's geometry for the words over the picture: nothing is drawn differently (`release-poses` unchanged), so the version
/// is not bumped.
/// 3.28.0 (26 November 2026; Roger on TestFlight, most likely 2062.2, of the grown-up on Home: "走路的时候会非常地就是会抖动卡顿，完全就是 bug",
/// and the older man the next day walked fine): from FigureRig (not a versioned engine), the grown-up's long coat trades thighs
/// over 0.8 of the thigh's length of the knees' separation (`FigureSkin.skirtCross`; the lab's `SKIRT_CROSS`), not 0.08 lab units.
/// His knees pass at about 10 units a second, so the coat's front and back changed thighs within one 240 Hz step while the two
/// thighs swung opposite ways, and each edge of the coat reversed in that step: twice a stride its back hem corner came forward
/// 100 PSD px in a 30 fps frame and went back 32 px in the next (the lab's kink measure on the coat 31 to 73, on the legs' own
/// meshes 8 to 14). Now the trade is a smooth function of the stride: the corner turns over three frames (+107, +71, +1, -48 px), the
/// coat measures 7 to 8 (`BodyMotionTests`), and a full stride still opens it to the thighs (`CoatTests.strideOpensFully`). Where
/// his knees are close (standing, the kick, the step forward) the coat is now a blend of the two thighs, not whichever knee was 0.08
/// units ahead: standing it hangs nearer her drawing (its hem up to 35 PSD px, about 6 pt on Home, from before); seated on the
/// ground it is unchanged. Only a body with a coat draws a skirt: the child and the older man are unchanged. `release-poses`: every
/// `middle` case and `walk stops middle drained 60 s` moved (the coat is in every frame of his); every other case as before.
///
/// 3.28.0 also (1 December 2026; Roger on the Beta: the scene Home's notes over the figure are a burden and cover it, remove the
/// whole block; D-UI-23): `SceneAnnotationLayout` goes with the notes. What it held for the text over the picture stays as
/// `SceneTextColumn` (the column on the picture while it ends 8 pt above the figure's reach, else in a scroll view that ends
/// there), and `SceneNotebookHandle.bandTop(geometry:)` starts the handle's band at the ground line's low end or the figure's lowest
/// reach. The host's geometry only, and the composition keeps its 112 pt of ground room: nothing is drawn differently
/// (`release-poses` unchanged), so the version is not bumped.
///
/// 3.29.0 (1 December 2026, D-UI-23; Roger: "我非常不喜欢那个骨架，……跑步的动作啊什么的都十分僵硬"): the scene Home draws its figure from
/// the drawn frames (`SceneFigureFrames`, set as the environment's `sceneFigureFrames` by the app's scene Home only; the frames
/// from tools/drawn-home/pack.py, in the Debug, Internal and Beta app), moving and still: the clip the day's state plays at the
/// day's age (`SceneFrameReels`: the grown-up's and the older man's walk, stand, seat and run, the child's eight clips), each
/// frame placed as a drawn still is, at 15 frames a second (the child's two sequences at 10), a change of clip dissolving over
/// 0.3 s (`SceneFramePlayhead`). No bone of the rig is drawn there; the pool of ground shadow under the figure is the rig's
/// still's. Without the environment's frames everything is drawn exactly as in 3.28.0: the classic Home, the onboarding
/// example, every widget family (`release-poses` unchanged).
///
/// 3.30.0 (2 December 2026; Roger: "主要是现在把微静的很僵硬的动态问题改掉", the idle states played a loop of a second or two for
/// hours): the scene Home's idle states rest most of each minute and act now and then (`SceneIdleSchedule`), deterministic from
/// the clock. The tired seated child, who played his seated yawn without end, rests on his seated loop and plays the yawn twice
/// from second 50 of every minute, each time from its first frame (`SceneFramePlayhead.advance(to:at:reading:frames:)`),
/// dissolving in and out over 0.3 s; his still (Reduce Motion, a frozen UI test) is the seat's first frame. The fine seated child
/// keeps his loop (a yawn says tired). A stand-in until the drawn idle actions exist; the grown-up and the older man play their
/// loops as before, their lists the hook for theirs. The widget's cycle acts at the same second. Everything else is drawn as in
/// 3.29.0; nothing of it reaches Release, which draws no drawn frames (`release-poses` unchanged).
///
/// 3.31.0 (2 December 2026, D-UI-24; built as 3.30.0 on `claude/slope-four` in parallel with the idle minute's 3.30.0,
/// renumbered when both met on `claude/drawn-frames-handover`; Roger: "那个路的坡度要有下坡、平地、上坡和很陡坡"): the four kinds of slope, with SceneEngine 3.14.0
/// (Go a downhill at −6°, Steady flat ground, Care an uphill at 11°, Recover a very steep slope at 18°). The ground line takes a
/// negative angle: its low end, the right one on a downhill, stands on the composition's ground line on every tier
/// (`PlaceholderLayout`, `groundLowY` for the backdrop's and the light's gradients), so the room under the ground is the same. The
/// figure on a downhill (FigureRig, below level only): a stop takes as long as on level ground, the older man's stick stands
/// nearer him, the grown-up's hands resting on his legs are carried straight down the shin. The words: "Downhill", "Flat",
/// "Uphill", "Very steep" in VoiceOver and the Lock Screen's line (下坡、平地、上坡、很陡的坡), and the position words "just setting
/// out", "halfway", "nearly there". `FigureReach` re-measured (the Go and Steady rows). `release-poses`: 47 of the 48 cases moved,
/// every one drawn on Go's or Steady's slope; `walk care body 2`, on Care's, is as before.
///
/// 3.32.0 (2 December 2026; Roger: sitting and walking should meet the ground naturally, "坐着和走路的自然的地面接触", and on the
/// first try "脚就穿进了地里，然后手和屁股撑在完全没有的这个地方"): the drawn figure meets the ground on every slope. On the scene
/// Home each drawn frame is stood on the line as it is decoded (`SceneFrameGround`, its numbers in each clip's `ground` in the
/// packer's table): bent for the slope (the low body sheared about the ground point, the whole slope at the ground and none from
/// the hip up; a seat turned with the slope, its body by 0.4 of it), a held pose dropped until its lowest ink lies on the line (a
/// run's flight frames only raised out of it, a walk not moved: its body rises and falls as drawn), and its parts drawn within
/// 6 px of the line brought onto it as one piece, faint edge and all (the seated child's hand, the older man's stick, the
/// grown-up's walking foot; a walk only its lowest wide part, the foot bearing the weight),
/// easing out from 6 to 10 px, the move fading up from the part's floor so nothing far over the ground moves. What the drawings put further off the line (the far foot drawn higher for depth, the seats over the ground)
/// stays as drawn until it is redrawn (Roger, 2 December 2026). The drawn widget, whose timer fonts cannot bend,
/// stands on a level landing in its ground line instead, easing into the line on each side (`SceneDrawnLanding`,
/// `PlaceholderLayout.groundPolyline(landingAt:from:to:join:step:)`). Release draws no drawn frame and no drawn widget, so
/// `release-poses` is unchanged; the rig's figure is drawn exactly as in 3.31.0.
///
/// 3.33.0 (2 December 2026, evening; Roger: the standing figure sometimes stops moving, it should change every few seconds,
/// composed from packs of moves that can be reused, "把那些动作的组件包去把它组合起来，因为我要可持续发展、可利用复用"): the scene Home's idle states compose their
/// moves from one table (`SceneMoves`, tools/drawn-moves/moves.json, embedded in the frames' table by the packer): each move a run
/// of one drawn clip's frames from its age's rest back to it, each idle state at each age a rest clip and the moves it draws by
/// weight. From each glance on (`SceneIdleGlances`: a change of state or age, or the picture back after 10 s away) the first move
/// comes within 1–3 s standing (2–5 s seated), the next a few seconds after one ends, never the same twice in a row while another
/// is ready, each after its own cooldown and with a hold drawn per play (`SceneIdleTimeline`, seeded from the glance's start); the
/// playhead plays a move once from its first frame and holds its last (`SceneFramePlayhead.Reel`). It replaces the idle minute of
/// 3.30.0 (`SceneIdleSchedule`, the tired seated child's yawn at second 50 of every minute). Today: the child standing stretches,
/// standing tired yawns, seated tired yawns on his seat (the moves drawn so far); every other idle state plays its loop as before
/// until its moves are drawn. Release draws no drawn frames (`release-poses` unchanged).
///
/// 3.34.0 (4 December 2026; Roger, of the moving drawn widget: "完全没有显示天气的效果，以及包括我坡度完全没有看到"): the light
/// picture (`SceneDrawnLightView`) draws the painted scene's sky wash for the weather, the hill's wash under the line in pencil,
/// the projection's dashes and the sky's piece (the sun, the moon, the cloud, the rain), each one plain picture, where it drew a
/// plain gradient and the line; and the figure is bent to the slope (a vertical shear about its ground point at the road's
/// gradient, `PlaceholderLayout.figureShear`), the line straight under it, where the ground lay level under the figure and hid
/// the small widget's slope (`SceneDrawnLanding`). Only the Internal and Beta builds' drawn widget draws it; Release draws
/// neither (`release-poses` unchanged).
///
/// 3.35.0 (6 December 2026; Roger chose the slope lean A, "a看着可以", docs/reviews/2026-12-05-slope-lean-proposal.md): on the
/// scene Home's slopes the drawn figure's walks and runs lean into the road, 0.3° a degree of slope, forward uphill and the same
/// share back downhill (3.3° on Care's 11°, 5.4° on Recover's 18°, 1.8° back on Go's −6°): `SceneFrameGround.Lean`, a horizontal
/// shear by each pixel's height over the drawn ground's row before the low body is sheared onto the line, so the feet, the
/// stick's tip and a run's flight keep their heights and nothing bends. The child's walk-stop-stretch stands plumb from his last
/// step to his first (frames 43 to 76, the lean easing out over 37 to 43 and back in over 76 to 81: `Lean.weights`), so the
/// stretch his standing idle plays from it is as plumb as his stand. Stands, seats, crouches and yawns, the widget and Release
/// are drawn as in 3.34.0 (`release-poses` unchanged).
///
/// 3.36.0 (7 December 2026; Roger, of the moving drawn widget: "小人坐着的时候，他没有影子，反而是有一个透明的方框，就是淡颜色的"):
/// the light picture (`SceneDrawnLightView`) draws its figure at full strength with nothing over it, where a veil of the backdrop
/// over the figure's box faded it (a wide body-age range, a sketch) and showed as a pale box round it on his phone; and its
/// backdrop lays the painted scene's pool of shadow under the figure (`FigureGroundShadow`: the rig's still at the clip's age, lit
/// by the picture's light), on the hill and under the line, its pigment multiplied by the hill's own colour beforehand
/// (`WatercolorArt.Shadow.hillTint`) and laid plainly, with no blend. Only the Internal and Beta builds' drawn widget draws it;
/// the app, the painted widgets and Release are drawn as in 3.35.0 (`release-poses` unchanged).
/// 3.37.0 (16 December 2026; Three Ages v4, Roger approved the round-2 videos on 15 December 2026, "可以，放进去吧"; "完全没有
/// 衔接动作，也没有灵性，这就非常不好" of a figure that stopped dead and flashed into a seat): on the scene Home a change of
/// posture plays its drawn transition once where one is drawn (`SceneFrameTransitions`, `SceneFrameChanges`): stop, start, sit,
/// rise, or two of them, for the grown-up and the older man. A stop starts at the walk's frame 0 and a start ends there; a change
/// seen at a glance's start waits a seeded 0.6 to 1.4 s, then plays once and is remembered; none while a focus walk travels.
/// Its joins cut on level ground (`SceneFramePlayhead.Reel.cuts`) and dissolve on a slope. In place, as the walk: the picture
/// does not scroll. Only the Internal and Beta builds' scene Home draws the drawn figure; Release is drawn as in 3.36.0
/// (`release-poses` unchanged).
/// 3.38.0 (17 December 2026; found reading Three Ages v4 against the scene Home's words, before its Mac round): the space the
/// words keep off the figure (`FigureReach`, the rig's frames as the probe measures them) also holds, in height, the drawn
/// frames the scene Home plays (`FigureReach.drawnUp`, held to `App/DrawnHome/drawn-home.json` by `FigureReachTests`). Since v4
/// the older man is 0.96 of the grown-up's height: his drawn walk rises to 1.219 of the rig's older man, his row's top was
/// 1.100, 23 pt lower on a 402 x 874 pt screen; the grown-up's run stood 15 pt over the row and the rise 11 pt, the child's
/// stretch 9 pt. At a large text size the text column's scroll view ended 8 pt over the row, on the older man's head. The
/// rows' tops are now 1.285 upright and 1.075 seated for the child (1.240, and 1.065 to 1.070), 1.145 upright for the grown-up
/// (1.075 to 1.080; the seated row stays) and 1.220 for the older man (1.100 upright, 1.085 seated). Every top stays inside
/// the composition's headroom (1.49 child heights at the top of a slope; the highest is the grown-up's, 1.36), and a column
/// that ends at a quarter of the height stands on the picture on every screen, slope, body and place, as before
/// (`SceneTextColumnTests`). Only the scene Home (Internal and Beta) reads the reach; nothing is drawn differently, and
/// Release is as in 3.37.0 (`release-poses` unchanged).
/// 3.39.0 (25 December 2026, D-UI-25; `docs/plans/2026-12-24-clear-first-minute.md`, 3.3 and 3.10): the painting can answer a touch.
/// `View.environment(\.sceneHighlight, .sky)` lets the sky's piece stand at 1.06 of its size, `.hill` draws the ground's pencil line
/// 1.7 times as wide in its own colour, behind him, both over 0.18 s and at once under Reduce Motion (`SceneHighlight`). Which part a
/// touch meets is pure (`SceneTouchMap`: him, the grabber, the hill, the sky, each at least 44 pt). The scene's own pieces also stand
/// as small marks beside a word (`SceneSkyMark`, `SceneRoadMark`). Without a highlight nothing is drawn differently: only the scene
/// Home asks for one, and Release is as in 3.38.0 (`release-poses` unchanged). The highlight and the marks went later the same day
/// with Home's answers and its three cells (D-UI-29); only those had asked for them, so no other picture changed. The touch map stays.
/// 3.40.0 (25 December 2026, D-UI-25): the Home Screen widgets' pictures leave a band along their top for one line of words
/// (`SceneLineBand`: 10 to 28 of 170 pt on the small one, 10 to 30 on the medium one). The sky's piece moves under it and is drawn smaller and whole on either side: centre (0.82, 0.375) and size 0.135 on the
/// small one ((0.84, 0.17) and 0.20 before, its rays over the corner; at (0.79, 0.37) and 0.165, this change's first numbers, the
/// running grown-up and the child's stretch reached into the sun), (0.80, 0.33) and 0.165 on the medium one ((0.91, 0.20) and
/// 0.22). His head stays under the words: the medium one's top margin is 0.19 (0.06 before), so its two steep roads are shorter
/// at the same angles (162 pt on Care's 11°, 97 on Recover's 18°, of a road of 262). Every build's Home Screen widgets and the tour's
/// example draw it so; the app's own pictures and the Lock Screen's are as before. After a touch two more words stand on the Internal
/// and Beta widgets' picture, by the sky's piece and in the hill; `SceneLinePlaces` finds their rooms beside what is drawn and moves
/// nothing of it.
/// 3.41.0 (25 December 2026, D-UI-26; Roger, of the first pictures of the clarity pass: one hill through the whole picture, not a
/// level piece and a corner; plan `docs/plans/2026-12-24-clear-first-minute.md`, section 3.11; 3.39.0 and 3.40.0 are that pass's two
/// other pictures): in every picture with a ground the line is one straight line from the canvas's left edge to its right edge, at
/// the slope's own angle, through the road he walks (`PlaceholderLayout.groundY(at:)`, `groundPolyline`); it was level before the
/// road and after it. The hill's wash, the dashed hill and the pool of shadow follow the line, and the landing under the drawn
/// widgets' figure (`SceneDrawnLanding`, 2 to 4 December 2026) is gone: it straightened the line where the road turned. The sky's
/// piece keeps 0.95 of its size and 4 pt clear of the line, at right angles to it: that moves it toward the middle on Recover's hill
/// on the medium widget and the tour's example (94 and 92 pt), nowhere on the app's own pictures or the small widget. The flat Lock
/// Screen widget draws the four slopes at 0.55 of their angle (`SceneLayoutMetrics.slopeScale`), its sky's piece kept clear the same
/// way. He does not move: the road, his size, his lean and his ground point are as before to the pixel, but for that flat widget,
/// where his ground is up to 3.1 pt lower. The sky's own light stands where it stood. Every build draws it.
/// 3.42.0 (25 December 2026, D-UI-27 to D-UI-29; plan `docs/plans/2026-12-25-coast-and-pages.md`): the coast, the close-ups, and Home as
/// clear as it was.
/// The coast (section 3): where the environment names one (`sceneCoast`, beside `sceneFigureFrames`), the drawn figure walks along it: a bay
/// with its own sky and a lighthouse, dunes, a path and grass before his feet (`SceneCoast`, `SceneCoastLayout`, `WatercolorCoast`) stand
/// where the sky's wash, the hill and the pencil line stood, on the same ground line. The road goes back under him by exactly what his
/// planted shoe covers in the drawings on screen (`SceneFramePlayhead.travelled`, `SceneFigurePlayer`), and the rest slower the farther off
/// it is; he stops and it stops. His shadow lies flat on the path, round his shoes (`WatercolorPathShadow`). By day, evening and night the
/// coast is lit as the painted picture is; a sky or a road not known is pale. Each picture has its own player, and in each the lighthouse
/// begins ahead of him (`SceneCoastLayout.towerAhead`). A picture of the backdrop alone draws the coast at rest. At the top of a page the
/// bay stands low enough to show the whole lighthouse, the night dims the whole low picture at once, and the evening's gold lies on a strip
/// of the sea (`SceneCoastLayout.Twilight`). `SceneCoastRoad` is the Recovery page's one road in the same paint. Only the scene Home of the
/// Debug, Internal and Beta builds and its pages name a coast; every other picture, and Release, is as in 3.41.0 (`release-poses` unchanged).
/// After its first reading (26 December 2026): a drawn change of posture cuts only into the clip it ends on; what the day asks for meanwhile
/// dissolves in at its end, and two changes within one dissolve no longer take a drawing away at once (`SceneFramePlayhead`). A focus
/// session's line is ink by day and chalk once the night has made the ground dark enough (`SceneCoastLight.track`). Over the coast the
/// date's veil is deeper just after it turns, and words set large or low stand on a stronger one, the date with them (AppPresentation's
/// `SceneInkTable`).
/// The close-ups (4.3): the picture 196 pt high, for the top of the pages behind Home's picture (`SceneComposition.closeRoad`, `closeChild`,
/// `closeMiddle`, `closeOld`, `closeSeated`, `closeSky`; `SceneLayoutMetrics.CloseUp`, `SceneRenderContext.closeUp`). He stands at one place
/// at every hour, and the sky's piece stands in the sky's own close-up only (`PlaceholderLayout.showsSkyPiece`). Every build has them.
/// Two small stills for the pages and Details: a drawing of his walk (`SceneFigureStill`) and a sky's own pieces (`SceneSkyStill`).
/// Home (section 8): `SceneNotebookHandle` places one line under the grabber again, and a host can give the picture's element actions
/// (`ScenePictureActions`); neither changes what the picture draws.
/// 3.43.0 (25 December 2026, D-UI-27; the same plan, section 5): the coast behind him in the moving Home Screen widget too. The light picture
/// (`SceneDrawnLightView`) draws it where its environment names one: the bay with its own sky, the sky's piece, the dunes, the path with
/// the soft pool of shadow (`WatercolorPathShadow`) and the grass, each a plain picture under one transform, all of them behind his clip and
/// at rest (`SceneDrawnLightCoast`, `SceneCoastLayout+Widget`). The art is a small set of its own (`tools/coast/bake.py`, `Widget/Coast/`): the
/// bay with Home's whole sky over it, and grass that begins under his soles, because nothing may lie over the clip. The lighthouse stands
/// clear of him, of the sky's piece and of every word, at a few places a road (`SceneCoastLighthouse`); the word in the ground begins 0.06
/// of his height under the line (3 pt before) and is chalk by day too on the coast (`SceneLinePlaces`, `SceneLineInk`). The path's grass
/// stands higher than the old hill's edge, so on the medium widget's two climbing roads the light picture's sky piece stands nearer to the
/// middle (`weatherPlaceOverGrass`), and the words end before the grass. One ink and a full sketch are drawn as before but for that. Only the
/// Internal and Beta builds' widget names a coast or draws the light picture; every other picture, and Release, is as in 3.42.0
/// (`release-poses` unchanged).
/// 3.44.0 (26 December 2026, D-UI-30; docs/plans/2026-12-26-picture-alone-and-living-widget.md, section 2): Home is the picture alone, and the
/// picture takes the room. On the full screen (`SceneLayoutMetrics.FullScreen`) the child stands 220 of 874 pt high (196 before) and the
/// others by their own measure, the coast to their scale; the road's low end lies at 0.765 of the height (0.75) and at least 99 pt over the
/// strip's place (112); the sky's piece hangs at 0.32 (0.364), no part of it above a quarter (`skyTopY`), and the lighthouse begins 0.28 of the
/// width ahead of him (0.25). `SceneNotebookHandle` places what stands on the grass at the foot: the grabber and the quick note's mark on one
/// line, the line of words over the grabber, and over a card one of the two; `SceneTouchMap` knows the note's place, and a ground that runs
/// to the screen's lower edge. Framed pictures, the pages' tops, widgets and Release are as in 3.43.0 (`release-poses` unchanged).
/// 3.45.0 (26 December 2026, D-UI-32; plan `docs/plans/2026-12-26-picture-alone-and-living-widget.md`, section 3): the sun, the moon, the
/// clouds and the rain repainted in the coast's own paint (`tools/watercolor-art/build_sky_pieces.py`): no outline and no rays, a pale sun in
/// a warm light that runs out into the sky, a wide low cloud before its lower third, a darker cloud of its own over a veil of rain, a crescent
/// in the same light. The clouds stand out toward the picture's edge and are turned over in its left half; the sun's light breathes where its
/// rays turned (`SkyLife.light`); the clouds and the rain take the evening's glow (`WatercolorArt.Daylight.cloud`) and pass to the night's
/// paint as the sky at their height does (`SceneDaylight.night(at:band:)`). The weather place, the sun's counted size and every clearance to
/// him and the ground are as before. Every picture with a sky's piece draws them, Release's too (its poses are as in 3.44.0, `release-poses`
/// unchanged).
/// 3.46.0 (26 December 2026, D-UI-31; the same plan, section 4): the Home Screen widget in which he lives (`SceneComposition.living`, the Internal and
/// Beta builds' small and medium one) is a picture without a word: the lines' and words' rooms are gone, and `SceneTouchPlace` says where a
/// finger finds him and where three pencil strokes answer it (`SceneTouchStrokes`). Its roads begin where the seated child is whole, and the
/// small one's ends (0.247 to 0.405 of the width, 0.10 to 0.66 before) where every clip in the widget's table keeps 2 pt from the sky's
/// piece. A day not known yet has the pale coast and its dashes, he the drawn person on it with his pool of shadow. Every other picture, and
/// Release, is as in 3.45.0 (`release-poses` unchanged).
/// 3.47.0 (28 December 2026, D-UI-33): his face stays straight on a hill in the Home Screen widget in which he lives. The slope is in him where
/// he touches the road and gone under his eyes (`SceneFigureBend`: a projection over his lanes), where the whole drawing was sheared until then
/// and his face with it. The marks at a finger's touch stand by the hair as it is now bent, and the lighthouse keeps clear of him so. The
/// seated child is wider behind his foot on a road that climbs, so there he begins his day further along it, by up to 7 pt on a picture 170 pt
/// high (`SceneLayoutMetrics.livingBehind`); the road, the sky and the coast stay. On level ground, on the scene Home (whose frames bend at
/// the feet alone, `SceneFrameGround`), in every other picture and in Release nothing changes (`release-poses` unchanged).
/// 3.48.0 (1 January 2027, D-UI-35; docs/plans/2027-01-01-widget-film.md): the light picture takes a ground that goes back under him from its
/// host (`SceneDrawnGround`): a strip with the path and the grass in it, baked to his own scale, laid out smaller than it is seen and grown in
/// the one transform that leans it with the road, over the colours that run on under it. The coast's own path and grass are neither drawn nor
/// read then, nor are the dashes of a road not known; his pool of shadow lies on the strip. Somebody else can be on the road with him, as far along
/// it as he is (`SceneDrawnPerson`), bent about his own feet. And `SceneLivingStand` names the one place of the picture at which the widget's
/// person stands while the road goes back under him. Without a ground the picture is as in 3.47.0, and so is every other one
/// (`release-poses` unchanged).
/// 3.49.0 (1 January 2027, D-UI-35; the same plan, 3.4 and 3.5): in the Home Screen widget one pool of shadow lies under everything a person
/// does, halfway between the walk's and the seat's (`SceneLivingShadow`): a film sits down and gets up over one still pool, and where the next
/// entry began on the same seat it grew at once under somebody who sat still. Every other picture is as in 3.48.0 (`release-poses` unchanged).
/// 3.50.0 (1 January 2027, D-UI-35; the same plan, 3.5): more than one person on the road of the light picture for a while. Somebody may have a pool of
/// shadow of their own that goes with the picture (`SceneDrawnPerson.Shadow`), shutters of the host's over both (`SceneDrawnPerson.Cover`) and a
/// picture laid out smaller than it is seen; where nobody is, no pool lies on the road. And where one entry of the widget takes over from another
/// nothing of the people, the ground under them and their shadow is animated by the system (`changesAtOnce`). The picture of one person is as in
/// 3.49.0, and so is every other one (`release-poses` unchanged).
public enum SceneRendering {
    public static let version = "3.50.0"
}
