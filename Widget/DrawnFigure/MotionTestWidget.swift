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
/// The medium size adds, since 20 November 2026, a flicker probe beside the clip: the seated loop plain and faded
/// (`MotionTestProbes`). Before that it had two probes: a shutter font alone (the loops' pulse of period two, a square on even
/// seconds: the system finds the clips' fonts and redraws their timers once a second) and a plain timer in the system font (the
/// system redraws timers at all). The clip needs more than both: 60 timers (the walk loop) or 300 (sequence A) redrawn at
/// sub-second phases, through masks.
///
/// Its timeline is one entry, renewed every six hours; the loop needs none (iOS redraws timer text itself).
struct MotionTestWidget: Widget {
    static let kind = "com.longroad.app.widget.motion-test"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: MotionTestProvider()) { entry in
            MotionTestView(entry: entry)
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

/// The motion test's one entry: when it was made (the lanes count from its day, `DrawnFigureSequenceLanes.reference`).
struct MotionTestEntry: TimelineEntry {
    let date: Date
}

/// One entry now, the next timeline in six hours: nothing in the test changes with time but the timers, which the system redraws.
struct MotionTestProvider: TimelineProvider {
    static let renewal: TimeInterval = 6 * 3600

    func placeholder(in context: Context) -> MotionTestEntry {
        MotionTestEntry(date: Date())
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (MotionTestEntry) -> Void) {
        completion(MotionTestEntry(date: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<MotionTestEntry>) -> Void) {
        let now = Date()
        completion(Timeline(entries: [MotionTestEntry(date: now)], policy: .after(now.addingTimeInterval(Self.renewal))))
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
        let sequenceAvailability: DrawnFigureMotion.Availability = DrawnFigureArt.availability(.walkStopStretch)
        let decision: DrawnFigureMotion.Decision = DrawnFigureMotion.motionTest(
            environment: environment, sequence: sequenceAvailability, loop: DrawnFigureArt.availability(.walk)
        )
        let clip: DrawnFigureLoops.Clip? = DrawnFigureArt.clip(decision)
        let missing: DrawnFigureDiagnostic.SequenceMissing? = sequenceAvailability == .ready
            ? nil : DrawnFigureDiagnostic.SequenceMissing(name: .walkStopStretch, availability: sequenceAvailability)
        let line: String = DrawnFigureDiagnostic(
            subject: .motionTest, decision: decision, environment: environment,
            assembledFromLoops: clip?.assembledFromLoops != nil, sequenceMissing: missing, lanes: clip?.lanes
        ).line(WidgetLanguage.current)
        let reference: Date = DrawnFigureSequenceLanes.reference(for: entry.date)
        let name: String = DrawnFigureCopy.motionTestName.text(WidgetLanguage.current)
        // The probes blink too: where the test is still (Reduce Motion, the kill switch), so are they.
        let probes: Bool = family == .systemMedium && clip != nil
        GeometryReader { proxy in
            let size: CGSize = proxy.size
            let placement = MotionTestPlacement(size: size, clip: clip, probes: probes, displayScale: displayScale)
            ZStack(alignment: .topLeading) {
                MotionTestLoop(clip: clip, reference: reference, size: placement.tile)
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

/// The clip itself (sequence A, or the prototype's walk loop), or an empty outlined square when the test is still (the line says
/// why: the bundle can play neither, Reduce Motion, the kill switch), over a short ground line through the tile's origin pixel.
private struct MotionTestLoop: View {
    let clip: DrawnFigureLoops.Clip?
    let reference: Date
    let size: CGSize

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let clip {
                let ground: CGFloat = size.height * CGFloat(clip.groundFraction)
                Rectangle()
                    .fill(Color(red: 0.45, green: 0.52, blue: 0.40))
                    .frame(width: max(size.width, size.height), height: 1.5)
                    .offset(x: (size.width - max(size.width, size.height)) / 2, y: ground)
                DrawnFigureClipView(clip: clip, reference: reference, size: size)
                    .widgetAccentable()
            } else {
                Rectangle()
                    .stroke(Color.gray, lineWidth: 1)
                    .frame(width: size.width, height: size.height)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }
}

/// The medium size's flicker probe (20 November 2026; Roger, TestFlight 2056.2: "就mvp做的好，proto还是会闪", the prototype's seated
/// loop flickering while the motion test was steady): the seated loop twice, side by side, bare ("plain") and wrapped as the
/// prototype wrapped its moving figure until this build, in a mask and an opacity ("faded"). If only "faded" flickers on the
/// phone, the group effect was the cause (the prototype no longer applies one: `SceneDrawnMotionView`); if both do, the seated
/// loop itself is. Replaces the shutter and system-timer probes, whose question (does the system redraw these timers) is answered.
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
                    Text(verbatim: "plain")
                        .font(.caption2)
                        .foregroundStyle(Color.black)
                }
                VStack(spacing: 2) {
                    DrawnFigureClipView(clip: clip, reference: reference, size: tile)
                        .frame(width: tile.width, height: tile.height)
                        .mask { Rectangle() }
                        .opacity(0.85)
                    Text(verbatim: "faded")
                        .font(.caption2)
                        .foregroundStyle(Color.black)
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
