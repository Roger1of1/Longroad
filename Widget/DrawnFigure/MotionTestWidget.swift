#if LONGROAD_FREE
import Foundation
import SwiftUI
import WidgetCore
import WidgetKit

/// The motion test (the night of 18 November 2026; Roger, after TestFlight 1953.2: "widget还是没动 … 只要让widget动起来我看到效果"):
/// "Longroad — motion test (MVP)", small and medium, Internal and Beta builds only (`LONGROAD_FREE`, registered beside the drawn
/// prototype in `LongroadWidgetBundle`; the release harness looks for its kind and its name in Release). Sequence A (or the drawn
/// walk, the prototype's own clips and fonts, `DrawnFigureClipView`) always playing on a plain sky: no scene, no snapshot, no
/// state, no decision but whether the bundle can play it (`DrawnFigureMotion.motionTest`), with the prototype's diagnostic line
/// (`DrawnFigureDiagnostic`, starting with "TEST", with the clip's lane count). It plays through every rendering mode, StandBy and
/// Always-On on purpose, saying so on the line; since 20 November 2026 Reduce Motion and the beta Settings' kill switch stop it
/// (the outside review's W-12: the Beta build carries it too, so a tester who turned on Reduce Motion gets a still).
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
/// starts with the walking still for a few seconds (`DrawnFigureWarmUp`), so a cold start does not show black.
///
/// Drawn unredacted since 26 November 2026 (Roger, TestFlight 2153.2: black, then a box, then the picture): WidgetKit draws the
/// placeholder under `.redacted(reason: .placeholder)`, which masked the walking still into a grey block and the line into a
/// bar. Nothing the test draws is anyone's data (a made-up figure on a plain sky, and words about the clip), so no entry is
/// masked. The still of its first seconds asks no font (`MotionTestPicture`); and where the test is still for another reason
/// (Reduce Motion, the kill switch) it draws the walking still too, not the empty square, which is left for a bundle that cannot
/// give even the tile or the still.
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
        .configurationDisplayName(DrawnFigureCopy.motionTestName.text(WidgetLanguage.current))
        .description(DrawnFigureCopy.motionTestDescription.text(WidgetLanguage.current))
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

/// The motion test's entry: when it was made (the lanes count from its day, `DrawnFigureSequenceLanes.reference`), and whether it
/// is a cold timeline's first seconds, drawn as the walking still (`DrawnFigureTimeline.warmUp`).
struct MotionTestEntry: TimelineEntry {
    let date: Date
    var startsStill: Bool = false
}

/// One entry now and one at each UTC day's start for `DrawnFigureTimeline.anchorDays` (so no entry's timers count past a day),
/// the next timeline within `DrawnFigureTimeline.renewal` (six hours until 23 November 2026); nothing in the test changes with
/// time but the timers, which the system redraws. A timeline this size has not had moving from this build within a day starts
/// with the still for `DrawnFigureTimeline.warmUp` seconds; the gallery and the placeholder draw the still.
struct MotionTestProvider: TimelineProvider {
    func placeholder(in context: Context) -> MotionTestEntry {
        DrawnFigureRequestLog.placeholder(kind: MotionTestWidget.kind, family: context.family)
        return MotionTestEntry(date: Date(), startsStill: true)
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
            entries[0].startsStill = true
            if let moving = DrawnFigureTimeline.movingFrom(first: now, next: anchors.first, now: now) {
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
        let picture = MotionTestPicture(startsStill: entry.startsStill, environment: environment)
        let line: String = DrawnFigureDiagnostic(
            subject: .motionTest, decision: picture.decision, environment: environment,
            assembledFromLoops: picture.clip?.assembledFromLoops != nil, sequenceMissing: picture.missing,
            lanes: picture.clip?.lanes
        ).line(WidgetLanguage.current)
        let reference: Date = DrawnFigureSequenceLanes.reference(for: entry.date)
        let name: String = DrawnFigureCopy.motionTestName.text(WidgetLanguage.current)
        // The probes move too: where the test is still (Reduce Motion, the kill switch, its first seconds), they are not drawn.
        let probes: Bool = family == .systemMedium && picture.clip != nil
        let besideProbes: Bool = family == .systemMedium && picture.besideProbes
        GeometryReader { proxy in
            let size: CGSize = proxy.size
            let placement = MotionTestPlacement(size: size, clip: picture.tile, probes: besideProbes, displayScale: displayScale)
            ZStack(alignment: .topLeading) {
                MotionTestLoop(clip: picture.clip, tile: picture.tile, still: picture.still, reference: reference, size: placement.tile)
                    .offset(x: placement.corner.x, y: placement.corner.y)
                if probes {
                    MotionTestProbes(reference: reference, edge: MotionTestPlacement.probeEdge)
                        .frame(width: size.width - placement.probesX, height: placement.band, alignment: .leading)
                        .offset(x: placement.probesX)
                }
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
        }
        .overlay(alignment: .bottom) {
            DrawnFigureDiagnosticLine(text: line)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: name + ". " + line))
    }
}

/// What the motion test draws for an entry (26 November 2026). Its first seconds (`DrawnFigureMotion.motionTestStartsStill`: the
/// placeholder, the gallery's snapshot, a cold timeline's first entry) are the walking still at the table's tile
/// (`DrawnFigureArt.motionTestTile`), decided before any clip's fonts are asked about, so the first picture costs one PNG and no
/// CoreText lookup. Otherwise, as before: sequence A, else the walk loop, their sampled fonts asked about
/// (`DrawnFigureMotion.motionTest`); where neither plays, the walking still at the tile, and an empty square only when the tile
/// or the still cannot be read.
private struct MotionTestPicture {
    let decision: DrawnFigureMotion.Decision
    /// The clip that plays; nil where the still or the empty square is drawn.
    let clip: DrawnFigureLoops.Clip?
    /// The tile the figure stands on: the clip's, else the table's.
    let tile: DrawnFigureLoops.Clip?
    /// The walking still, where no clip plays.
    let still: DrawnFigureArt.StillPicture?
    /// Sequence A, when it would play and cannot (the line says why).
    let missing: DrawnFigureDiagnostic.SequenceMissing?
    /// The figure stands where it does beside the medium size's probes: it moves, or will in a moment.
    let besideProbes: Bool

    @MainActor
    init(startsStill: Bool, environment: DrawnFigureMotion.Environment) {
        if DrawnFigureMotion.motionTestStartsStill(startsStill, environment: environment),
           let tile = DrawnFigureArt.motionTestTile, let still = DrawnFigureArt.stillPicture(.walking) {
            self.decision = .still(.startingUp)
            self.clip = nil
            self.tile = tile
            self.still = still
            self.missing = nil
            self.besideProbes = true
            return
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

/// The clip itself (sequence A, or the prototype's walk loop), or the walking still at the tile's place and scale (its origin
/// pixel on the tile's: the first seconds, Reduce Motion, the kill switch, a clip the bundle cannot play), over a short ground
/// line through the tile's origin pixel; an empty outlined square only when there is neither a tile nor a still to draw (the
/// line says why).
private struct MotionTestLoop: View {
    /// The clip that plays; nil for the still.
    let clip: DrawnFigureLoops.Clip?
    /// The tile the figure stands on (`MotionTestPicture.tile`).
    let tile: DrawnFigureLoops.Clip?
    let still: DrawnFigureArt.StillPicture?
    let reference: Date
    let size: CGSize

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let tile, clip != nil || still != nil {
                let ground: CGFloat = size.height * CGFloat(tile.groundFraction)
                Rectangle()
                    .fill(Color(red: 0.45, green: 0.52, blue: 0.40))
                    .frame(width: max(size.width, size.height), height: 1.5)
                    .offset(x: (size.width - max(size.width, size.height)) / 2, y: ground)
                if let clip {
                    DrawnFigureClipView(clip: clip, reference: reference, size: size)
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
