#!/bin/bash
# The app's pure figure and picture code (SceneRendering's FigurePartArt, FigurePlacement, FigurePoseSource, RigPoseSource,
# FigureActionClips, the Metal path's pure pieces RigPoseSource+Mesh and FigurePartArt+Mesh, the clock's hold SceneAnimationHold,
# the one rule both paths stop by FigureHold,
# SceneFocusTimer with its Travel, the power and heat policy SceneEnergy, SceneRenderingConstants with its Animation,
# FigureSignposts (no os here: the work alone), and the picture's composition (PlaceholderLayout with SceneLayoutMetrics,
# SceneCanvas, SceneLayoutInsets, WatercolorSky, SceneDaylight), which import only Foundation,
# Synchronization, SceneEngine and FigureRig, with the bundled clip
# Resources/figure-clip-stretch.json) built off the Mac, in a scratch SwiftPM package outside the repository
# (FIGURE_PROBE_DIR, default $TMPDIR/longroad-figure-probe) with the repository's own files linked in, then main.swift run on
# it (optimized):
#
#   tools/figure-rig/app-probe/run.sh check                     # the adapter's mapping and caches, the stretch at a focus
#                                                               # session's end, the placement maths, the Metal path's mesh
#                                                               # frames against the strips (every branch) and its art table,
#                                                               # the seams of the walk's drawing and the shoes' specks across
#                                                               # slopes, bodies and rates (with Pillow)
#   tools/figure-rig/app-probe/run.sh measure                   # strips per pose and the time a pose takes, per tolerance
#   tools/figure-rig/app-probe/run.sh export OUT.json [frames]  # the app's walk at 30 fps and its stills, for
#                                                               # tools/watercolor-art/render_figure_walk.py
#   tools/figure-rig/app-probe/run.sh export-walk OUT.json [--slope flat|gentle|uphill|steep] [--body ROW] [--rate HZ]
#       [--seconds S] [--tolerance PX]                          # walk set C for one slope tier and body row (Home's strips,
#                                                               # or FigureRig's at PX), for check_figure_seams.py --specks-only
#   tools/figure-rig/app-probe/run.sh clips [--adaptive]        # each bundled clip as the DEBUG preview plays it: strips per
#                                                               # pose and a frame's time, per tolerance or with the budget
#   tools/figure-rig/app-probe/run.sh shimmer [OUT.json] [--rate HZ]
#                                                               # the strip budget's tolerance switches and strip-count changes
#                                                               # per clip at 30 fps (or HZ), a part's drawn change from the
#                                                               # tolerance alone, and the re-cut jump (the same pose drawn with
#                                                               # the previous frame's tiles and its own) for the walk, the
#                                                               # stretch and the actions (for tools/motion.js smooth --shimmer)
#   tools/figure-rig/app-probe/run.sh export-actions OUT.json CLIP|director|triggers SECONDS [FREEZE_AT]
#                                                               # the pose source playing actions, for render_figure_walk.py
#   tools/figure-rig/app-probe/run.sh export-focus-end OUT.json # Home at a focus session's end: stretch, then walk on
#   tools/figure-rig/app-probe/run.sh export-alive OUT.json [FPS] [FROM-TO ...] [--script alive|sit|tour]
#                                                               # Release's figure through walking, standing (the breath and the
#                                                               # trigger table's picks), resting, walking: every frame's posture
#                                                               # and clips, the poses inside the windows (seconds), for
#                                                               # tools/watercolor-art/render_figure_alive.py; --script tour: the
#                                                               # one take through every posture (walking 4 s, standing 30,
#                                                               # resting 22, reading 24, running 9, walking 6)
#   tools/figure-rig/app-probe/run.sh export-sit OUT.json [--slope TIER] [--fps F] [FROM-TO ...]
#                                                               # walking, resting and reading on the ground, walking again
#                                                               # (3, 20, 30 and 6 s), for render_figure_alive.py
#   tools/figure-rig/app-probe/run.sh measure-alive             # what those holds cost at 30 and 15 fps (strips, frame time)
#   tools/figure-rig/app-probe/run.sh export-home OUT.json SCRIPT [--slope TIER] [--fps N] [--before] [--body ID] [--clip NAME]
#       [--pick CLIP] [CELL] [FROM-TO ...]                      # Release's figure through a posture script ("walking:3,reading:45"),
#                                                               # or what Release played 4-9 November 2026 (--before), for
#                                                               # tools/watercolor-art/render_figure_home.py; --body: another
#                                                               # body (FigureRig's resources or App/Debug/FigureBodies); --clip:
#                                                               # the DEBUG preview's clip instead of the postures; --pick: every
#                                                               # posture of clips picking one clip (to look at a candidate pick
#                                                               # over a hold); CELL, a cell of the packs: --band
#                                                               # high|steady|low|drained (a predicted reading and its band's
#                                                               # spirit), --level child|middle|old|none (the day's age; the body
#                                                               # follows it as Release picks it unless --body), --recovering,
#                                                               # --seed N (Home opened N s later: another seeded run of picks
#                                                               # and walking stops), --floor (probe-only, decision 2: the head
#                                                               # pitch at least -4 degrees, the foot lift at least 0.55)
#   tools/figure-rig/app-probe/run.sh export-cell OUT.json --posture P [--seconds S] [the options above]
#                                                               # the same, Home opened on one posture for S s (default 30)
#   tools/figure-rig/app-probe/run.sh export-clips OUT.json     # the lab's three clips played by the Swift player
#   tools/figure-rig/app-probe/run.sh export-walk-change OUT.json [cut]
#                                                               # Home's walk changing body at 0.8 s, blended (or cut, as before)
#   tools/figure-rig/app-probe/run.sh export-run OUT.json [--slope TIER] [--body ROW] [--seconds S] [--fps F] [--script NAME]
#                                                               # Release's running figure on Home (9 November 2026), or the
#                                                               # walk-run-walk or run-stand-run script, captioned in Chinese, for
#                                                               # tools/watercolor-art/render_figure_walk.py
#   tools/figure-rig/app-probe/run.sh export-seated OUT.json [--rate HZ] [--from S] [--to S] [--legacy-budget]
#                                                               # the sit chain within the strip budget (or the old rule)
#                                                               # (both for tools/watercolor-art/render_figure_pair.py)
#   tools/figure-rig/app-probe/run.sh export-layout OUT.json    # every family's layout (PlaceholderLayout, the weather place,
#                                                               # the sky's pieces), for tools/watercolor-art/check_scene_picture.py
#
# SceneRendering itself builds only on macOS; its tests (SceneRenderingTests) hold the same checks for the Mac round.
set -euo pipefail
# The toolchain tools/linux-check/setup-swift.sh installs, as tools/linux-check/run.sh uses it (a fresh shell does not have it).
export PATH=/opt/swift-root/usr/bin:$PATH
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
WORK=${FIGURE_PROBE_DIR:-${TMPDIR:-/tmp}/longroad-figure-probe}
mkdir -p "$WORK/Sources/Probe/Resources"
for target in VitalsCore SceneEngine FigureRig; do
    ln -sfn "$ROOT/Sources/$target" "$WORK/Sources/$target"
done
for file in FigurePartArt FigurePartArt+Mesh FigurePlacement FigurePoseSource RigPoseSource RigPoseSource+Mesh FigureActionClips \
    SceneAnimationHold FigureHold SceneFocusTimer SceneFocusTimer+Travel SceneEnergy SceneRenderingConstants SceneRenderingConstants+Animation \
    FigureSignposts SceneCanvas SceneLayoutInsets SceneLayoutMetrics PlaceholderLayout FigurePlacement+Scene FigureBodyFit FigureGroundShadow SceneDaylight \
    SceneRenderingConstants+Daylight WatercolorSky; do
    ln -sf "$ROOT/Sources/SceneRendering/$file.swift" "$WORK/Sources/Probe/$file.swift"
done
# The clips the app bundles (FigureActionClips reads them through Bundle.module, as SceneRendering does).
for clip in "$ROOT"/Sources/SceneRendering/Resources/figure-clip-*.json; do
    ln -sf "$clip" "$WORK/Sources/Probe/Resources/$(basename "$clip")"
done
ln -sf "$ROOT/tools/figure-rig/app-probe/main.swift" "$WORK/Sources/Probe/main.swift"
# The picture's composition, light and life (picture 2, 10 November 2026), in a file of its own.
ln -sf "$ROOT/tools/figure-rig/app-probe/picture.swift" "$WORK/Sources/Probe/picture.swift"
cat > "$WORK/Package.swift" <<'MANIFEST'
// swift-tools-version: 6.2
import PackageDescription

// Written by tools/figure-rig/app-probe/run.sh: the app's pure figure code beside the packages it imports.
let package = Package(
    name: "FigureProbe",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "VitalsCore", resources: [.process("Resources")]),
        .target(name: "SceneEngine", dependencies: ["VitalsCore"]),
        .target(name: "FigureRig", resources: [.process("Resources")]),
        .executableTarget(name: "Probe", dependencies: ["SceneEngine", "FigureRig", "VitalsCore"], resources: [.process("Resources")]),
    ]
)
MANIFEST
cd "$WORK"
if ! swift build -c release --product Probe > build.log 2>&1; then
    # The compiler's errors, or, when the build stopped before compiling (no toolchain, a manifest problem), the log's end.
    { grep -E "error:" build.log || tail -20 build.log; } | sort -u | awk 'NR <= 40'
    echo "app-probe: the build failed (log: $WORK/build.log)" >&2
    exit 1
fi
if grep -E "^/.*warning:" build.log | grep -E "/Sources/(Probe|FigureRig|SceneRendering)/" | sort -u | grep .; then
    echo "app-probe: warnings in the probed sources"
    exit 1
fi
cd "$ROOT"
if [ "${1:-}" = check ]; then
    "$WORK/.build/release/Probe" check
    # The Python tools' copy of the picture's composition (tools/watercolor-art/scene_picture.py) is the Swift's: every family's
    # layout, weather place and sky pieces, value for value (standard library only).
    "$WORK/.build/release/Probe" export-layout "$WORK/layout.json" > /dev/null
    python3 -I "$ROOT/tools/watercolor-art/check_scene_picture.py" --layout "$WORK/layout.json"
    # The joined parts over two cycles of the app's walk, drawn as WatercolorFigure draws them (figure_parts.draw_pose): no
    # hole through the paint where a part folds, no outline laid down twice (tools/watercolor-art/check_figure_seams.py).
    if python3 -I -c "import PIL.Image" 2> /dev/null; then
        "$WORK/.build/release/Probe" export "$WORK/seam-poses.json" 66 > /dev/null
        python3 -I "$ROOT/tools/watercolor-art/check_figure_seams.py" --poses "$WORK/seam-poses.json"
        # The same for the stretch at a focus session's end (the hair in strips, the arms overhead) and the step after it.
        "$WORK/.build/release/Probe" export-focus-end "$WORK/seam-focus-end.json" > /dev/null
        python3 -I "$ROOT/tools/watercolor-art/check_figure_seams.py" --poses "$WORK/seam-focus-end.json"
        # And for the standing figure (since 4 November 2026): the change from the walk, the breath, the first pick (a look up
        # at the sky, 2.6 s after it stands, since 10 November 2026) and the next (a nod).
        "$WORK/.build/release/Probe" export-alive "$WORK/seam-alive.json" 15 2.5-9.5 31-33 > /dev/null
        python3 -I "$ROOT/tools/watercolor-art/check_figure_seams.py" --poses "$WORK/seam-alive.json"
        # (The resting figure's picks, which the main line checked here from 9 November 2026, play over the ground seat since the
        # reconciliation of 10 November: they are drawn with the seat's folds, below.)
        # No paint torn off a shoe at push-off (since 4 November 2026, docs/research/2026-11-04-shoe-specks.md): walk set C at
        # the four slope tiers, the young and the oldest body, at 30 fps and 240 Hz with Home's strips, and at 30 fps with the
        # widget bake's 1 px strips.
        for slope in flat gentle uphill steep; do
            for body in 0 4; do
                for run in "--rate 30" "--rate 240" "--rate 30 --tolerance 1"; do
                    # shellcheck disable=SC2086
                    "$WORK/.build/release/Probe" export-walk "$WORK/specks.json" --slope $slope --body $body --seconds 1.2 $run > /dev/null
                    python3 -I "$ROOT/tools/watercolor-art/check_figure_seams.py" --poses "$WORK/specks.json" --specks-only
                done
            done
        done
        # The folds (9 November 2026, docs/research/2026-11-09-run-cycle.md, "Folds"): a limb bent far past the walk's knee is cut
        # finer and drawn without the seam's reach (StripLayout, "The limbs' folds"). The run at the four slope tiers, the young
        # and the oldest body, 240 Hz over a cycle, and the walk changing into the run and back: no hole (1-3 px holes in 1-11 poses
        # of each before), at most 3 speck px a part in a pose (up to 9 before), at most 8 doubled outline px a pose (10-12 before).
        # The ground seat on 5° and 18°, 240 Hz through the deepest second of sitting down and of standing up: at most 6 hole px and
        # 40 speck px a part in a pose (up to some 180 and 420 before; mostly under the coat, and the Metal mesh draws it clean);
        # seated, resting and reading (30 fps): no hole, at most 4 speck px (up to some 70 and 100 before).
        fold_check() {
            python3 -I "$ROOT/tools/watercolor-art/check_figure_seams.py" --poses "$WORK/folds.json" --all-parts --doubled-per-pose 8 "$@"
        }
        for slope in flat gentle uphill steep; do
            for body in 0 4; do
                "$WORK/.build/release/Probe" export-run "$WORK/folds.json" --slope $slope --body $body --seconds 0.8 --fps 240 > /dev/null
                fold_check --speck-px 3
            done
        done
        "$WORK/.build/release/Probe" export-run "$WORK/folds.json" --script walk-run-walk --fps 30 > /dev/null
        fold_check --speck-px 3
        for slope in gentle steep; do
            for window in 4.7-5.7 53-54.5; do
                "$WORK/.build/release/Probe" export-sit "$WORK/folds.json" --slope $slope --fps 240 $window > /dev/null
                fold_check --hole-px 6 --speck-px 40
            done
            "$WORK/.build/release/Probe" export-sit "$WORK/folds.json" --slope $slope --fps 30 8-12 30-36 > /dev/null
            # (11 November 2026: one hole pixel in one pose is allowed here: with the main line's seeds the reading loop's page turn
            # lands at 35.3 s of this script, and the near forearm's fold leaves 1 px open in that one frame (8x zoom: not visible).)
            fold_check --hole-px 1 --speck-px 4
            # The seated tables' picks (the packs since 14 November 2026), at the seat's own level. Gentle (steady): Home opened on
            # a resting figure, its deep breaths at 5.5 and 47.6 s; on a reading one, a glance up over the page at 34.3 s.
            if [ "$slope" = gentle ]; then
                "$WORK/.build/release/Probe" export-home "$WORK/folds.json" resting:53 --slope $slope --fps 30 5.5-9 46.5-52.5 > /dev/null
                fold_check --speck-px 4
                "$WORK/.build/release/Probe" export-home "$WORK/folds.json" reading:38 --slope $slope --fps 30 35-37.5 > /dev/null
                fold_check --speck-px 4
            else
                # Steep (drained): resting, its seated yawn at 5.5 s (back in the resting table since 15 November 2026: its hand's
                # way back to the knee tore the near arm's fold open by up to 153 px until a folded arm stopped bowing,
                # `ClipKinematics.bowRoom`) and its doze at 50.8 s; reading, its seated yawn at 22 s. On 18° the near forearm's fold
                # over the seat (the fold export-sit's allowance above notes) opens up to 2 hole px, with up to 6 speck px resting
                # and 11 reading (Home draws about 0.1 pt a PSD px), measured on 14 November 2026: the seat's art on the steepest
                # tier, in the seat's own loop as in these picks.
                "$WORK/.build/release/Probe" export-home "$WORK/folds.json" resting:53 --slope $slope --fps 30 5.5-12 46.5-53 > /dev/null
                fold_check --hole-px 2 --speck-px 6
                "$WORK/.build/release/Probe" export-home "$WORK/folds.json" reading:38 --slope $slope --fps 30 21.5-27.5 > /dev/null
                fold_check --hole-px 2 --speck-px 11
            fi
            # The recovering stand's first pick (15 November 2026): bent over, the hands on the knees, two breaths, up again
            # (hands_on_knees_once from 2.07 s): no hole; the near shin's, arm's and forearm's strips leave a stray pixel or two in
            # some poses (the library's looped clip, the same bend, as many or more).
            "$WORK/.build/release/Probe" export-home "$WORK/folds.json" standing:9 --recovering --slope $slope --fps 30 1.8-7 > /dev/null
            fold_check --speck-px 2
        done
        # The hands to the face on the bodies whose arms fold furthest for them (15 November 2026): the older man's tired stand,
        # his yawn at 12.2 s (its hand coming down tore his far sleeve open, 364 hole px, until a folded arm stopped bowing), and
        # his brow wipe after a workout at 3.0 s; the grown-up's tired stand, his yawn at 12.8 s. No hole; the far arm folded
        # past 140 degrees for them (his long far arm, the older man's drawn bent behind his back) sheds up to 10-11 speck px a
        # pose (his yawn shed 9 before), 5 on the grown-up.
        "$WORK/.build/release/Probe" export-cell "$WORK/folds.json" --posture standing --band drained --level old --seed 5 --seconds 19 \
            --slope gentle 12.2-18.6 > /dev/null
        fold_check --speck-px 12
        "$WORK/.build/release/Probe" export-cell "$WORK/folds.json" --posture standing --band steady --level old --seed 6 --seconds 7 \
            --slope gentle --recovering 3.0-7.0 > /dev/null
        fold_check --speck-px 12
        "$WORK/.build/release/Probe" export-cell "$WORK/folds.json" --posture standing --band drained --level middle --seed 4 --seconds 19 \
            --slope gentle 12.8-18.4 > /dev/null
        fold_check --speck-px 6
    elif [ "${LONGROAD_REQUIRE_IMAGING:-}" = 1 ]; then
        # CI (.github/workflows/figure-linux.yml): a skipped check would pass silently.
        echo "app-probe: the seam check needs Pillow, which this python3 lacks (LONGROAD_REQUIRE_IMAGING=1)" >&2
        exit 1
    else
        echo "app-probe: the seam check skipped: this python3 has no Pillow"
    fi
    exit 0
fi
exec "$WORK/.build/release/Probe" "$@"
