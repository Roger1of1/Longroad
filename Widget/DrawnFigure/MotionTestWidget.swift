#if LONGROAD_FREE
import Foundation
import SwiftUI
import WidgetCore
import WidgetKit

/// The motion test (the night of 18 November 2026; Roger, after TestFlight 1953.2: "widget还是没动 … 只要让widget动起来我看到效果"):
/// "Longroad — motion test (MVP)", small and medium, Internal and Beta builds only (`LONGROAD_FREE`, registered beside the drawn
/// prototype in `LongroadWidgetBundle`; the release harness looks for its kind in Release). The drawn walk (`DrawnFigureLoopView`,
/// the prototype's own loop and fonts) always playing on a plain sky: no scene, no snapshot, no state, no decision but whether
/// the bundle can play the loop (`DrawnFigureMotion.motionTest`), with the prototype's diagnostic line (`DrawnFigureDiagnostic`,
/// starting with "TEST"). It plays through Reduce Motion and every rendering mode on purpose, saying so on the line.
///
/// What it tells: if it moves on the phone and the prototype does not, the prototype's gating is the cause; if neither moves, the
/// technique is. It moved on Roger's phone (TestFlight 1962.2, 18 November 2026) but looked soft ("清晰度感觉差（模糊）"): the 2x
/// walk tile was stretched to 0.7 of the widget's height, 2.7 device pixels a tile pixel. Since then the loops are baked at 3x and
/// the tile is drawn at its natural side (`MotionTestPlacement`), pixel for pixel on a 3x screen: the child stands 61-64 pt tall,
/// as in the prototype on the 170 pt reference.
///
/// The medium size adds two probes beside the loop: the shutter font alone (a square on even seconds: the system finds the loop's
/// fonts and redraws their timers once a second) and a plain timer in the system font (the system redraws timers at all). The loop
/// needs more than both: 180 timers redrawn at sub-second phases, through masks.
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
        .configurationDisplayName(WidgetCopy.motionTestName.text(WidgetLanguage.current))
        .description(WidgetCopy.motionTestDescription.text(WidgetLanguage.current))
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

/// The motion test's one entry: when it was made (the lanes count from its minute).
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

/// The walk loop on the sky over a short ground line, the medium size's two probes beside it, and the diagnostic line at the
/// bottom edge. The whole widget is one accessibility element named after the test, with the line (the simulator check,
/// tools/widget-sim-check.sh, finds the widget by it).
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
        let decision: DrawnFigureMotion.Decision = DrawnFigureMotion.motionTest(availability: DrawnFigureArt.availability(.walk))
        let line: String = DrawnFigureDiagnostic(subject: .motionTest, decision: decision, environment: environment)
            .line(WidgetLanguage.current)
        let reference: Date = DrawnFigureLanes.reference(for: entry.date)
        let name: String = WidgetCopy.motionTestName.text(WidgetLanguage.current)
        let loop: DrawnFigureLoops.Loop? = decision == .play(.walk) ? DrawnFigureArt.playable(.walk) : nil
        let blink: String? = DrawnFigureArt.blinkFont
        let probes: Bool = family == .systemMedium
        let _: Void = DrawnFigureBreadcrumb.record(.motionTest, line: line, picture: .test, family: family, entryDate: entry.date)
        GeometryReader { proxy in
            let size: CGSize = proxy.size
            let placement = MotionTestPlacement(size: size, loop: loop, probes: probes, displayScale: displayScale)
            ZStack(alignment: .topLeading) {
                MotionTestLoop(loop: loop, blinkFont: blink, reference: reference, edge: placement.edge)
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

/// Where the motion test draws its loop: the tile at its natural side (`DrawnFigureTile`: edgePx / scale points, one tile pixel on
/// one device pixel of a 3x screen; 66 pt for the 3x walk), never stretched to the widget, smaller only where the room above the
/// diagnostic line is smaller; centred, left of the probes in the medium size, its corner on the pixel grid so its pixels land on
/// the screen's. An empty square (the loop cannot play) is the walk's size.
private struct MotionTestPlacement {
    /// The empty square's side (points) when there is no loop: about the 3x walk's.
    static let emptyEdge: Double = 66
    /// The medium size's shutter probe (points).
    static let probeEdge: CGFloat = 24

    /// The tile's side (points).
    let edge: CGFloat
    /// The tile's top-left corner, from the widget's (points, whole device pixels).
    let corner: CGPoint
    /// The height above the diagnostic line (points).
    let band: CGFloat
    /// Where the medium size's probes start, from the widget's left edge (points).
    let probesX: CGFloat

    init(size: CGSize, loop: DrawnFigureLoops.Loop?, probes: Bool, displayScale: CGFloat) {
        let band: CGFloat = size.height * 0.8
        let room: Double = Double(min(band * 0.9, size.width * 0.9))
        let side: Double
        if let loop {
            side = loop.edge(fitting: room)
        } else {
            side = min(Self.emptyEdge, room)
        }
        let centre: Double = Double(probes ? size.width * 0.36 : size.width / 2)
        let scale = Double(displayScale)
        let x: Double = DrawnFigureTile.snapped(centre - side / 2, displayScale: scale)
        let y: Double = DrawnFigureTile.snapped((Double(band) - side) / 2, displayScale: scale)
        self.edge = CGFloat(side)
        self.corner = CGPoint(x: x, y: y)
        self.band = band
        self.probesX = size.width * 0.6
    }
}

/// The loop itself (the prototype's walk), or an empty outlined square when the bundle cannot play it (the line says why), over
/// a short ground line through the loop's origin pixel.
private struct MotionTestLoop: View {
    let loop: DrawnFigureLoops.Loop?
    let blinkFont: String?
    let reference: Date
    let edge: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let loop, let blink = blinkFont {
                let ground: CGFloat = edge * CGFloat(loop.origin?.y ?? Double(loop.edgePx)) / CGFloat(loop.edgePx)
                Rectangle()
                    .fill(Color(red: 0.45, green: 0.52, blue: 0.40))
                    .frame(width: edge, height: 1.5)
                    .offset(y: ground)
                DrawnFigureLoopView(loop: loop, blinkFont: blink, reference: reference, edge: edge)
                    .widgetAccentable()
            } else {
                Rectangle()
                    .stroke(Color.gray, lineWidth: 1)
                    .frame(width: edge, height: edge)
            }
        }
        .frame(width: edge, height: edge, alignment: .topLeading)
    }
}

/// The medium size's probes: the shutter font alone (a square on even seconds) and a plain system-font timer, each with a word.
private struct MotionTestProbes: View {
    let reference: Date
    let edge: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                if let blink = DrawnFigureArt.blinkFont {
                    DrawnFigureShutterProbe(blinkFont: blink, reference: reference, edge: edge)
                        .foregroundStyle(Color.black)
                } else {
                    Rectangle()
                        .stroke(Color.gray, lineWidth: 1)
                        .frame(width: edge, height: edge)
                }
                Text(verbatim: "1 s blink")
                    .font(.caption2)
                    .foregroundStyle(Color.black)
            }
            HStack(spacing: 6) {
                Text(reference, style: .timer)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Color.black)
                    .frame(width: 56, alignment: .leading)
                Text(verbatim: "timer")
                    .font(.caption2)
                    .foregroundStyle(Color.black)
            }
        }
    }
}
#endif
