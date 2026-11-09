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
/// 3.10.0 (9 November 2026, Roger: "全面开干", "继续优化"): the running figure runs, and resting and reading sit on the ground.
/// - **Running** (docs/research/2026-11-09-run-cycle.md, `claude/run-cycle`). The scene's running posture (the watch reporting
///   exercise) played the PSD's drawn stride, still; the postures manifest now has it play the procedural run
///   (`FigurePostures.Plan.run`, FigureRig's walk with `WalkGait.run`: 171 steps a minute at Steady, a flight every step, the hip
///   lowest at mid-stance, a forward lean, bent elbows), on the same rigs, caches, frame rates and Metal path as the walk; it never
///   holds a frame. Walking to running and back on screen changes the gait of the rig shown, easing one into the other over 0.7 s
///   with the phase running on and the feet on the ground where they landed; leaving the run for another posture slows it to the
///   walk on that rig first, then blends as the walk does; coming into it from another posture blends into a walk that speeds up
///   into the run. Its still (widgets, Reduce Motion, critical heat) is the settled run mid-flight (`RigPoseSource.runStillPhase`)
///   instead of the drawn stride.
/// - **Resting and reading sit on the ground** (docs/research/2026-11-09-sit-ground.md, `claude/sit-ground`), the hillside under
///   the figure's feet, instead of the standing breath (resting) and the PSD's drawn stride with the book (reading). Moving,
///   either posture sits down (`sit_ground_down`: the back foot steps up, the knees give, the hips go down behind the heels, a
///   hand down for support, the hips land on the slope at their own x), then rests with the knees up and the forearms over them
///   (`sit_ground_idle`) or, after a moment of that, brings the book up and reads (`read_ground_idle`: the book SceneRendering
///   draws at the far hand while the posture is reading, held over the knees, the head bowed, a page turned now and then);
///   leaving, it stands up, pushing on the ground with the near hand (`sit_ground_up`), before the next posture blends in.
///   Resting and reading change over seated (the seat's stage goes on with the other hold: no standing up between them). The
///   trigger table plays over the resting seat too, its long-seated cue only (the head scratch, after 25 minutes); reading plays
///   none (its far hand holds the book), and no standing pick is ever played over a seat. Stills (widgets, Reduce Motion,
///   critical heat): resting draws the seat's first frame, reading the book up at 2 s, instead of the standing breath's first
///   frame and the drawn stride. Resting and reading Homes ask for frames as the walk does (a drawn reading figure held its frame
///   before).
/// - **Folds drawn whole** (`claude/run-cycle`): a limb folding over at a bent joint (the run's knee in mid-swing, the seated
///   knees and the coat) puts the strips its fold turns over first in the fold's layer (FigureRig's `StripLayout`), so their
///   unpainted corners no longer cut holes or leave specks in the paint around them.
/// Walking, standing, the walk's stretch and their stills draw as in 3.9.0 (`release-poses`: the running, resting and reading cases
/// changed, the rest the same).
///
/// 3.11.0 (9 November 2026, Roger: "现在围巾动的很不自然，头发没必要动"; docs/research/2026-11-09-scarf-hair.md,
/// `claude/scarf-hair`): the scarf hangs, and the hair stays with the head, in every posture, still and moving.
/// - **The scarf's tail** (FigureRig's `ScarfModel`, the lab's `scarf`) streamed back as the PSD paints it, turned with the chest,
///   swung on the chest's accelerations (a whip sitting down and standing up, up to 257°/s) and flapped 4° at a fixed 1.4 Hz even
///   standing, seated or reading. It now hangs from the knot like a knitted tail: under gravity, resting on the back when the
///   figure stands, sits or reads; trailing a little walking (about 13° from straight down at the tip) and about 40° running
///   (the relative airflow); lagging and settling on critically damped springs (no bounce), within about a second of a stop;
///   never in front of the back's line, so never round to the face or the book; with a slow, light drift (two unrelated sines,
///   1.5° at the tip, none in a widget loop). Sitting down and standing up it turns with the back it rests on, no faster.
/// - **Draw order**: the tail is drawn behind the near arm (after the torso; FigureRig's `FigureSkin.drawOrder`), since it now
///   hangs down the back where the near arm swings in front of it. The collar stays on top.
/// - **The hair** no longer turns against the head (the action player's follow-through, mix 0; a clip may still ask for it): it
///   moves only as the head moves, and the posture players draw it as one strip, as the walk always did (`StripLayout`).
/// Every other part of every frame draws as in 3.10.0: the skeleton is unchanged (the lab's rig bit for bit over 27,840 poses but
/// the tail; FigureRig's goldens within 0.01 px). `release-poses` changed in every case (the tail is in every frame).
///
/// Also in 3.11.0 (9 November 2026, Roger: "可以减弱手脚关节连接的线使其更加真实"; docs/research/2026-11-09-joint-lines.md): the lines where
/// the figure's parts join are softened in the part images (`Resources/figure-part-*.png`, from the parts lab's art through
/// examples/character-parts-lab/tools/joint_lines.py). Each part's own pencil outline across the limb at a joint end is faded into
/// her paint where the moving figure lays it over the part it joins: the thighs' ends over the shins at the knees, the near
/// forearm's over the upper arm at the elbow, the near upper arm's at the shoulder (most of the way), and the ends the joined part
/// covers (the shins at the knees and in the shoes, the upper and fore arms at the elbows, the hands in the cuffs, the thighs under
/// the sweater, the far upper arm at the shoulder: all the way). Silhouettes and her clothing edges (cuffs, shoe tops, the
/// trousers' hems, the sweater's hem) keep their lines. The part images' resampling no longer brightens the one-pixel ring just
/// inside every edge (up to 22/255, the filter's ringing clipped channel by channel). Only colours change: every alpha, every
/// paint mask, strip, mesh and pose is as before this change (it moves no `release-poses` digest), and the `Canvas` path, the Metal path, the stills
/// and the widgets draw the same new images.
///
/// 3.12.0 (9 November 2026, Roger: "跑步姿势的手臂摆动很不自然，其他的姿势都还好"; docs/research/2026-11-09-run-arms.md,
/// `claude/run-arms`): the running figure's arms swing like a runner's. The run's arm followed its target through the walk's
/// springs, which trail a swing at the run's cadence by 0.13 of a cycle: the arms swung about a quarter cycle off the legs,
/// the elbow bent most as the arm came back, and the hand paddled a loop in front of the body up to the chin. FigureRig's
/// `WalkGait.run` now leads its arm and elbow targets by the springs' own lag (`armLead`) and swings mostly behind the body: each
/// arm furthest back as its own foot lands, 60° from the shoulder, the elbow 79–93°, the hand from beside the hip to the chest.
/// Running and its still (the settled run mid-flight) draw the new arms, and so does a change of gait between the walk and the
/// run while it lasts (the arms read it 0.2 s ahead, `WalkSolver.armGait`, so they bend into the run's swing a little before the
/// legs, and a hand moves no faster than before). The legs, the hips, the trunk, the head and the scarf are bit for bit as they
/// were, and walking, standing, the stretch, resting, reading and every still but running's draw as in 3.11.0 (`release-poses`:
/// the running cases changed, the rest the same).
public enum SceneRendering {
    public static let version = "3.12.0"
}
