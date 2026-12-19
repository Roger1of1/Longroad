#if LONGROAD_FREE && LONGROAD_MOTION_TEST
import Foundation
import SceneRendering
import SwiftUI
import VitalsCore
import WidgetCore
import WidgetKit

/// The motion test (the night of 18 November 2026; Roger, after TestFlight 1953.2: "widget还是没动 … 只要让widget动起来我看到效果"):
/// "Longroad — motion test (MVP)", small and medium, the Internal build only since 17 December 2026 (`LONGROAD_MOTION_TEST` on
/// top of `LONGROAD_FREE`, project.yml; registered beside the drawn prototype in `LongroadWidgetBundle`; the release harness
/// looks for its type and its name in Release and in Beta). Until then the Beta carried it too; Roger, that day: "把多余的widget
/// 删掉就只剩下成品": it is a test, so it stays where tests are run, the simulator check (tools/widget-sim-check.sh builds
/// Internal and films it beside the prototype) and Roger's own build, and the gallery of the build testers get has none.
///
/// What it draws: sequence A (or the drawn walk, the prototype's own clips and fonts, `DrawnFigureClipView`) always playing on a
/// plain sky: no scene, no snapshot, no state, no decision but whether the bundle can play it (`DrawnFigureMotion.motionTest`),
/// with the prototype's diagnostic line (`DrawnFigureDiagnostic`, starting with "TEST", with the clip's lane count). It plays
/// through every rendering mode, StandBy and Always-On on purpose, saying so on the line; since 20 November 2026 Reduce Motion
/// and the beta Settings' kill switch stop it (the outside review's W-12: the Beta build carried it too then, so a tester who
/// turned on Reduce Motion got a still).
///
/// What it tells: if it moves on the phone and the prototype does not, the prototype's gating is the cause; if neither moves, the
/// technique is. It moved on Roger's phone (TestFlight 1962.2, 18 November 2026) but looked soft ("清晰度感觉差（模糊）"): the 2x
/// walk tile was stretched to 0.7 of the widget's height, 2.7 device pixels a tile pixel. Since then the loops are baked at 3x and
/// the tile is drawn at its natural side (`MotionTestPlacement`), pixel for pixel on a 3x screen: the child stands 61-64 pt tall,
/// as in the prototype on the 170 pt reference.
///
/// Since 19 November 2026 (Roger, TestFlight 1970.2: "一直在走 … 但是没有动作变化") it plays sequence A, walk-stop-stretch, ten
/// seconds (`DrawnFigureSequenceView`, a 44 x 81 pt tile pixel for pixel, the raised arms inside it), and the walk loop only
/// where the bundle cannot play the sequence; its line names which. After TestFlight 1975.2 flickered on Roger's phone ("MVP闪的很
/// 严重") the sequence plays at 10 frames a second on 100 relay lanes (300 timers), which stand up to any timer being a frame late;
/// the walk loop on 20 relay lanes (60 timers) since 20 November 2026.
///
/// The medium size adds a probe beside the clip (`MotionTestProbes`): since 23 November 2026 the seated loop at 10 fps and at 15
/// fps, labelled so, for Roger to compare on his phone (the 15 fps one a probe of the table, `DrawnFigureProbeName.seated15`).
/// From 20 November 2026 it was the seated loop plain and faded (wrapped in a mask and an opacity, as the prototype wrapped its
/// lanes until then); on TestFlight 2062.2 Roger saw the faded one flicker and the plain one steady ("faded肉眼可见闪，plain看起来
/// 挺稳定"), which confirmed the group effect as the prototype's flicker (it draws its lanes bare since). Before that, a shutter
/// font alone and a plain timer in the system font.
///
/// Its timeline (23 November 2026, `DrawnFigureTimeline`): one entry now and one at each UTC day's start for two days, renewed
/// within three hours; the loop needs no more (iOS redraws timer text itself). A timeline this size has not had moving lately
/// starts with a still (`DrawnFigureWarmUp`), so a cold start does not show black: since 27 November 2026 for one second, not
/// eight, and the still is the clip's own first frame at the clip's place (`DrawnFigureStartFrame`; Roger, TestFlight 2171.2:
/// the walking still stood a long while, then the figure jumped to another pose and place when it began to move), so the move
/// begins with no visible switch. The medium size's probes still appear only once the clip moves.
///
/// Drawn unredacted since 26 November 2026 (Roger, TestFlight 2153.2: black, then a box, then the picture): WidgetKit draws the
/// placeholder under `.redacted(reason: .placeholder)`, which masked the walking still into a grey block and the line into a
/// bar. Nothing the test draws is anyone's data (a made-up figure on a plain sky, and words about the clip), so no entry is
/// masked. The still of its first second asks one font, its first frame's (`MotionTestPicture`); and where the test is still for
/// another reason (Reduce Motion, the kill switch) it draws the walking still, not the empty square, which is left for a bundle
/// that cannot give even the tile or a still.
struct MotionTestWidget: Widget {
    /// Nonisolated: the provider, which is not on the main actor, keys its warm-up mark by it.
    nonisolated static let kind = "com.longroad.app.widget.motion-test"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: MotionTestProvider()) { entry in
            MotionTestView(entry: entry)
                .unredacted()
                .widgetLanguageEnvironment()
                .containerBackground(for: .widget) {
                    MotionTestSky()
                }
        }
        .configurationDisplayName(MotionTestCopy.name.text(WidgetLanguage.current))
        .description(MotionTestCopy.description.text(WidgetLanguage.current))
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

/// The motion test's name and description in the widget gallery (the night of 18 November 2026): the drawn figure always
/// playing on a plain sky, so a look tells whether the Home Screen plays it at all. Beside the drawn widget's words in
/// `DrawnFigureDiagnostic.swift` until 17 December 2026 (`DrawnFigureCopy`, which went on 18 December, when the drawn widget
/// took the Hillside Walker's name); here they are in the Internal build alone, as the test is, and
/// tools/check-release-harness.sh fails a Beta or a Release build that holds the name's "(MVP)".
enum MotionTestCopy {
    static let name = LocalizedCopy(en: "Longroad — motion test (MVP)", zhHans: "Longroad 动画测试（MVP）")
    static let description = LocalizedCopy(
        en: "A test: the drawn figure walks without stopping, to see whether the Home Screen plays it.",
        zhHans: "测试：手绘小人一直走，看主屏幕能不能播。"
    )
}

/// The motion test's entry: when it was made (the lanes count from its day, `DrawnFigureSequenceLanes.reference`), whether it is
/// a cold timeline's first second, drawn as the clip's first frame (`DrawnFigureTimeline.warmUp`, `DrawnFigureStartFrame`), and
/// when the moving entry after it starts (the first frame is the frame due then; nil for the placeholder and the snapshot,
/// `DrawnFigureTimeline.firstFrameDate`).
struct MotionTestEntry: TimelineEntry {
    let date: Date
    var startsStill: Bool = false
    var movesAt: Date?
}

/// One entry now and one at each UTC day's start for `DrawnFigureTimeline.anchorDays` (so no entry's timers count past a day),
/// the next timeline within `DrawnFigureTimeline.renewal` (six hours until 23 November 2026); nothing in the test changes with
/// time but the timers, which the system redraws. A timeline this size has not had moving from this build within a day starts
/// with the still (the clip's first frame) for `DrawnFigureTimeline.warmUp`; the gallery and the placeholder draw the first frame
/// too. Each request is logged and timed (`DrawnFigureRequestLog`).
struct MotionTestProvider: TimelineProvider {
    func placeholder(in context: Context) -> MotionTestEntry {
        let started = Date()
        let entry = MotionTestEntry(date: started, startsStill: true)
        DrawnFigureRequestLog.placeholder(kind: MotionTestWidget.kind, family: context.family, started: started)
        return entry
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (MotionTestEntry) -> Void) {
        let started = Date()
        DrawnFigureRequestLog.snapshot(kind: MotionTestWidget.kind, family: context.family, preview: context.isPreview, started: started)
        completion(MotionTestEntry(date: started, startsStill: true))
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<MotionTestEntry>) -> Void) {
        let now = Date()
        let anchors: [Date] = DrawnFigureTimeline.anchorDates(for: [now])
        var entries: [MotionTestEntry] = ([now] + anchors).map { MotionTestEntry(date: $0) }
        let cold: Bool = DrawnFigureWarmUp.startsStill(kind: MotionTestWidget.kind, family: context.family, now: now)
        if cold {
            let moving: Date? = DrawnFigureTimeline.movingFrom(first: now, next: anchors.first, now: now)
            entries[0].startsStill = true
            entries[0].movesAt = moving ?? anchors.first
            if let moving {
                entries.insert(MotionTestEntry(date: moving), at: 1)
            }
        }
        DrawnFigureWarmUp.record(kind: MotionTestWidget.kind, family: context.family, now: now)
        let reload: Date = DrawnFigureTimeline.reloadDate(.never, lastEntry: entries.last?.date, placeholder: false, now: now)
        DrawnFigureRequestLog.timeline(
            kind: MotionTestWidget.kind, family: context.family, entries: entries.count, startsStill: cold, started: now
        )
        completion(Timeline(entries: entries, policy: .after(reload)))
    }
}

/// The plain sky behind the test: no scene, no daylight.
struct MotionTestSky: View {
    var body: some View {
        LinearGradient(
            colors: [Color(red: 0.78, green: 0.87, blue: 0.95), Color(red: 0.94, green: 0.96, blue: 0.97)],
            startPoint: .top, endPoint: .bottom
        )
    }
}

/// The clip on the sky over a short ground line, the medium size's two probes beside it, and the diagnostic line at the bottom
/// edge (where tools/widget-sim-check/analyze.py leaves it out of the figure's ink). The whole widget is one accessibility element
/// named after the test, with the line (the simulator check, tools/widget-sim-check.sh, finds the widget by it).
struct MotionTestView: View {
    let entry: MotionTestEntry

    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.isLuminanceReduced) private var luminanceReduced
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.showsWidgetContainerBackground) private var showsContainerBackground
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let environment = DrawnFigureMotion.Environment.reading(
            family: family, renderingMode: renderingMode, luminanceReduced: luminanceReduced, reduceMotion: reduceMotion,
            showsContainerBackground: showsContainerBackground
        )
        let firstFrameAt: Date = DrawnFigureTimeline.firstFrameDate(entry: entry.date, movesAt: entry.movesAt)
        let picture = MotionTestPicture(startsStill: entry.startsStill, firstFrameAt: firstFrameAt, environment: environment)
        let line: String = DrawnFigureDiagnostic(
            subject: .motionTest, decision: picture.decision, environment: environment,
            assembledFromLoops: picture.clip?.assembledFromLoops != nil, sequenceMissing: picture.missing,
            lanes: picture.clip?.lanes, firstFrame: picture.start != nil
        ).line(WidgetLanguage.current)
        // The stopwatch (27 November 2026): this entry drawn, once, and what it showed.
        let shown: DrawnFigureStopwatch.Picture = picture.start != nil ? .firstFrame : (picture.clip != nil ? .moving : .still)
        let _: Void = DrawnFigureStopwatchLog.rendered(
            kind: MotionTestWidget.kind, family: family, entry: entry.date, startsStill: entry.startsStill, picture: shown
        )
        let reference: Date = DrawnFigureSequenceLanes.reference(for: entry.date)
        let name: String = MotionTestCopy.name.text(WidgetLanguage.current)
        // The probes move too: where the test is still (Reduce Motion, the kill switch, its first second), they are not drawn.
        let probes: Bool = family == .systemMedium && picture.clip != nil
        let besideProbes: Bool = family == .systemMedium && picture.besideProbes
        GeometryReader { proxy in
            let size: CGSize = proxy.size
            let placement = MotionTestPlacement(size: size, clip: picture.tile, probes: besideProbes, displayScale: displayScale)
            ZStack(alignment: .topLeading) {
                MotionTestLoop(
                    clip: picture.clip, tile: picture.tile, start: picture.start, still: picture.still, reference: reference,
                    size: placement.tile
                )
                .offset(x: placement.corner.x, y: placement.corner.y)
                if probes {
                    MotionTestProbes(reference: reference, edge: MotionTestPlacement.probeEdge)
                        .frame(width: size.width - placement.probesX, height: placement.band, alignment: .leading)
                        .offset(x: placement.probesX)
                }
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
        }
        // The line only over a still (2 December 2026, as the prototype: Roger, "下面还有那一行字遮住"); while the clip plays or
        // its first frame waits, the words are only in the accessibility label below.
        .overlay(alignment: .bottom) {
            if picture.clip == nil && picture.start == nil {
                DrawnFigureDiagnosticLine(text: line)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: name + ". " + line))
    }
}

/// What the motion test draws for an entry (26 November 2026). Its first second (`DrawnFigureMotion.motionTestStartsStill`: the
/// placeholder, the gallery's snapshot, a cold timeline's first entry) is, since 27 November 2026, the first frame of the clip
/// that will play, the frame due at `firstFrameAt`, in the table's tile (`DrawnFigureArt.motionTestTile`: sequence A, else the
/// walk loop), decided before any clip's sampled fonts are asked about: one glyph in one font, asked about once
/// (`DrawnFigureArt.firstFrame(of:at:)`). Where that font is not registered, the walking still at the tile, as from 26 November
/// (one PNG). Otherwise, as before: sequence A, else the walk loop, their sampled fonts asked about
/// (`DrawnFigureMotion.motionTest`); where neither plays, the walking still at the tile, and an empty square only when the tile
/// or the still cannot be read.
private struct MotionTestPicture {
    let decision: DrawnFigureMotion.Decision
    /// The clip that plays; nil where a still or the empty square is drawn.
    let clip: DrawnFigureLoops.Clip?
    /// The tile the figure stands on: the clip's, else the table's.
    let tile: DrawnFigureLoops.Clip?
    /// The first second's still: the tile's clip's first frame.
    let start: DrawnFigureStartFrame?
    /// The walking still, where no clip plays and no first frame is drawn.
    let still: DrawnFigureArt.StillPicture?
    /// Sequence A, when it would play and cannot (the line says why).
    let missing: DrawnFigureDiagnostic.SequenceMissing?
    /// The figure stands where it does beside the medium size's probes: it moves, or will in a moment.
    let besideProbes: Bool

    @MainActor
    init(startsStill: Bool, firstFrameAt: Date, environment: DrawnFigureMotion.Environment) {
        if DrawnFigureMotion.motionTestStartsStill(startsStill, environment: environment), let tile = DrawnFigureArt.motionTestTile {
            let start: DrawnFigureStartFrame? = DrawnFigureArt.firstFrame(of: tile, at: firstFrameAt)
            let still: DrawnFigureArt.StillPicture? = start == nil ? DrawnFigureArt.stillPicture(.walking) : nil
            if start != nil || still != nil {
                self.decision = .still(.startingUp)
                self.clip = nil
                self.tile = tile
                self.start = start
                self.still = still
                self.missing = nil
                self.besideProbes = true
                return
            }
        }
        // Only sequence A's fonts are asked about (four of them, `Clip.sampledFontNames`), and the walk loop's only where A cannot
        // play (23 November 2026).
        let sequence: DrawnFigureMotion.Availability = DrawnFigureArt.availability(.walkStopStretch)
        let loop: DrawnFigureMotion.Availability = sequence == .ready ? .ready : DrawnFigureArt.availability(.walk)
        let decision: DrawnFigureMotion.Decision = DrawnFigureMotion.motionTest(environment: environment, sequence: sequence, loop: loop)
        let clip: DrawnFigureLoops.Clip? = DrawnFigureArt.clip(decision)
        let tile: DrawnFigureLoops.Clip? = clip ?? DrawnFigureArt.motionTestTile
        self.decision = decision
        self.clip = clip
        self.tile = tile
        self.start = nil
        self.still = clip == nil && tile != nil ? DrawnFigureArt.stillPicture(.walking) : nil
        self.missing = sequence == .ready
            ? nil : DrawnFigureDiagnostic.SequenceMissing(name: .walkStopStretch, availability: sequence)
        self.besideProbes = clip != nil
    }
}

extension DrawnFigureLoops.Clip {
    /// The tile's natural size (points), for the motion test's placement: one tile pixel on one device pixel of a 3x screen.
    fileprivate var naturalCGSize: CGSize {
        CGSize(width: naturalSize.width, height: naturalSize.height)
    }

    /// The origin's row in the tile, as a share of its height, for the ground line.
    fileprivate var groundFraction: Double {
        (origin?.y ?? Double(heightPx)) / Double(max(heightPx, 1))
    }
}

/// Where the motion test draws its clip: the tile at its natural size (`DrawnFigureTile`: pixels / scale points, one tile pixel on
/// one device pixel of a 3x screen; 39 x 66 pt for the walk loop, 44 x 81 pt for sequence A), never stretched to the widget,
/// smaller only where the room above the diagnostic line is smaller (both sides by the same factor, so the whole figure, raised
/// arms included, stays in view); centred, left of the probes in the medium size, its corner on the pixel grid so its pixels land
/// on the screen's. An empty square (nothing can play) is the walk's size.
private struct MotionTestPlacement {
    /// The empty square's side (points) when there is no loop: about the 3x walk's.
    static let emptyEdge: Double = 66
    /// The medium size's shutter probe (points).
    static let probeEdge: CGFloat = 24

    /// The tile's size (points).
    let tile: CGSize
    /// The tile's top-left corner, from the widget's (points, whole device pixels).
    let corner: CGPoint
    /// The height above the diagnostic line (points).
    let band: CGFloat
    /// Where the medium size's probes start, from the widget's left edge (points).
    let probesX: CGFloat

    init(size: CGSize, clip: DrawnFigureLoops.Clip?, probes: Bool, displayScale: CGFloat) {
        let band: CGFloat = size.height * 0.8
        let roomHeight: Double = Double(band * 0.9)
        let roomWidth: Double = Double(size.width * 0.9)
        let natural: CGSize = clip?.naturalCGSize ?? CGSize(width: Self.emptyEdge, height: Self.emptyEdge)
        var factor: Double = 1
        if natural.width > 0, natural.height > 0, roomWidth > 0, roomHeight > 0 {
            factor = min(1, roomWidth / Double(natural.width), roomHeight / Double(natural.height))
        }
        let width: Double = Double(natural.width) * factor
        let height: Double = Double(natural.height) * factor
        let centre: Double = Double(probes ? size.width * 0.36 : size.width / 2)
        let scale = Double(displayScale)
        let x: Double = DrawnFigureTile.snapped(centre - width / 2, displayScale: scale)
        let y: Double = DrawnFigureTile.snapped((Double(band) - height) / 2, displayScale: scale)
        self.tile = CGSize(width: width, height: height)
        self.corner = CGPoint(x: x, y: y)
        self.band = band
        self.probesX = size.width * 0.6
    }
}

/// The clip itself (sequence A, or the prototype's walk loop); its first frame in the same tile (`DrawnFigureFirstFrame`, the
/// first second); or the walking still at the tile's place and scale (its origin pixel on the tile's: Reduce Motion, the kill
/// switch, a clip the bundle cannot play, a first frame whose font is missing), over a short ground line through the tile's
/// origin pixel; an empty outlined square only when there is neither a tile nor a still to draw (the line says why).
private struct MotionTestLoop: View {
    /// The clip that plays; nil for a still.
    let clip: DrawnFigureLoops.Clip?
    /// The tile the figure stands on (`MotionTestPicture.tile`).
    let tile: DrawnFigureLoops.Clip?
    /// The first second's still, the tile's clip's first frame.
    let start: DrawnFigureStartFrame?
    let still: DrawnFigureArt.StillPicture?
    let reference: Date
    let size: CGSize

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let tile, clip != nil || start != nil || still != nil {
                let ground: CGFloat = size.height * CGFloat(tile.groundFraction)
                Rectangle()
                    .fill(Color(red: 0.45, green: 0.52, blue: 0.40))
                    .frame(width: max(size.width, size.height), height: 1.5)
                    .offset(x: (size.width - max(size.width, size.height)) / 2, y: ground)
                if let clip {
                    DrawnFigureClipView(clip: clip, reference: reference, size: size)
                        .widgetAccentable()
                } else if let start {
                    DrawnFigureFirstFrame(start: start, size: size)
                        .widgetAccentable()
                } else if let still {
                    // Points per tile pixel, and tile pixels per still pixel (both drawn at the figure's scale).
                    let pointsPerPixel: CGFloat = size.width / CGFloat(max(tile.widthPx, 1))
                    let factor: CGFloat = pointsPerPixel * CGFloat(tile.pxPerUnit / max(still.pixelsPerUnit, 1e-9))
                    let origin = CGPoint(
                        x: CGFloat(tile.origin?.x ?? 0) * pointsPerPixel, y: CGFloat(tile.origin?.y ?? 0) * pointsPerPixel
                    )
                    still.picture
                        .resizable()
                        .interpolation(.high)
                        .frame(width: still.pixelSize.width * factor, height: still.pixelSize.height * factor)
                        .offset(x: origin.x - still.originPixel.x * factor, y: origin.y - still.originPixel.y * factor)
                        .widgetAccentable()
                }
            } else {
                Rectangle()
                    .stroke(Color.gray, lineWidth: 1)
                    .frame(width: size.width, height: size.height)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }
}

/// The medium size's frame-rate probe (23 November 2026; Roger, TestFlight 2062.2: "会有轻微闪烁和卡顿感"): the seated loop at 10
/// fps (20 lanes, what every loop plays) beside the same drawn second at 15 fps (30 lanes, a frame of lag tolerated 67 ms;
/// `DrawnFigureProbeName.seated15`), both bare, labelled "10 fps" and "15 fps", so Roger can see on his phone whether 15 fps
/// reads smoother and stays steady. The 15 fps one is left out where the table has no probe (an older bake). It replaces the
/// plain-and-faded probe of 20 November 2026, whose answer is in: the faded one flickered, the plain one did not.
private struct MotionTestProbes: View {
    let reference: Date
    let edge: CGFloat

    var body: some View {
        if let clip = DrawnFigureArt.playable(.seated) {
            let fitted = clip.size(fittingWidth: Double(edge * 2), height: Double(edge * 2))
            let tile = CGSize(width: fitted.width, height: fitted.height)
            HStack(alignment: .top, spacing: 8) {
                VStack(spacing: 2) {
                    DrawnFigureClipView(clip: clip, reference: reference, size: tile)
                        .frame(width: tile.width, height: tile.height)
                    Text(verbatim: "\(clip.fps) fps")
                        .font(.caption2)
                        .foregroundStyle(Color.black)
                }
                if let faster = DrawnFigureArt.playable(.seated15) {
                    let fast = faster.size(fittingWidth: Double(edge * 2), height: Double(edge * 2))
                    let fastTile = CGSize(width: fast.width, height: fast.height)
                    VStack(spacing: 2) {
                        DrawnFigureClipView(clip: faster, reference: reference, size: fastTile)
                            .frame(width: fastTile.width, height: fastTile.height)
                        Text(verbatim: "\(faster.fps) fps")
                            .font(.caption2)
                            .foregroundStyle(Color.black)
                    }
                }
            }
        } else {
            Rectangle()
                .stroke(Color.gray, lineWidth: 1)
                .frame(width: edge, height: edge)
        }
    }
}
#endif
