#if LONGROAD_FREE && LONGROAD_MOTION_TEST
import AppIntents
import Foundation
import SceneEngine
import SceneRendering
import Storage
import SwiftUI
import VitalsCore
import WidgetCore
import WidgetKit

/// The touch test (26 December 2026, D-UI-31): "Longroad — touch test (MVP)", small and medium, in the Internal build only.
///
/// It is the drawn widget itself (`DrawnFigureEntryView`, `DrawnFigureTimelineProvider`) over a made-up morning, always the same one. A
/// simulator, or a phone before its first night, has no day: its Hillside Walker waits by the road, and a touch on him opens the app. Here
/// he walks from the start and at every hour, in the evening and at night too (`DrawnFigureLife.Choice.walking`), so that a touch can be tried
/// and the check on the Mac says the same whenever it runs: tools/widget-sim-check.sh (`WidgetSimCheckTests.testTouchHim`), and a finger on
/// Roger's phone. It asks no store, the day is no one's, and its touches are its own (`WidgetTouch`). Its medium size takes apart what a touch
/// was to show at once, to find what of it keeps the finger out (`TouchKind`).
///
/// Its kind is that of the test it took the place of (the words test, 25 December 2026), so one already on a phone stays where it is.
struct TouchTestWidget: Widget {
    nonisolated static let kind = "com.longroad.app.widget.words-test"

    var body: some WidgetConfiguration {
        let provider = DrawnFigureTimelineProvider(kind: Self.kind, day: TouchTestDay.timeline, choice: .walking(.old))
        return StaticConfiguration(kind: Self.kind, provider: provider) { entry in
            // Unredacted for the gallery's sample alone, as the widget itself: `.unredacted()` lifts every reason to redact, `.invalidated`
            // among them, which `TouchKindWaiting` waits for (the sixth check, 29 December 2026, asked it under one).
            TouchTestView(entry: entry)
                .unredactedSample(entry.scene.isSample)
                .sceneTint()
                .widgetLanguageEnvironment()
                .widgetURL(WidgetCoreConstants.sceneURL)
                .containerBackground(for: .widget) {
                    SceneContainerBackground()
                }
        }
        .configurationDisplayName(TouchTestCopy.name.text(WidgetLanguage.current))
        .description(TouchTestCopy.description.text(WidgetLanguage.current))
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

/// Small, his picture, as he is or as the medium one asks (`TouchKind`); medium, what it can be asked for.
struct TouchTestView: View {
    let entry: DrawnFigureEntry

    @Environment(\.widgetFamily) private var family

    var body: some View {
        if family == .systemMedium {
            TouchKindsView()
        } else {
            switch TouchKindRecord.picked {
            case .asHeIs: DrawnFigureEntryView(entry: entry, kind: TouchTestWidget.kind)
            case let kind: TouchKindPicture(entry: entry, kind: kind)
            }
        }
    }
}

/// Its name and sentence in the widget gallery, in the Internal build alone; tools/check-release-harness.sh fails a Beta or a Release build
/// that holds the name's "(MVP)".
enum TouchTestCopy {
    static let name = LocalizedCopy(en: "Longroad — touch test (MVP)", zhHans: "Longroad 点击测试（MVP）")
    static let description = LocalizedCopy(
        en: "A test: a made-up morning, to try a touch on him.", zhHans: "测试：一个编出来的早晨，用来试着点他。"
    )
}

/// The made-up morning: a short night, so an old man, on a low hill with half the energy.
enum TouchTestDay {
    /// One picture from now on, a morning's at any hour; only the light is the clock's.
    @Sendable static func timeline() async -> SceneWidgetTimeline {
        let now = Date()
        let morning = SceneWidgetEntry(
            date: now, parameters: parameters, showsAgeLine: false, focusActive: false, focusTimer: nil, placeholder: nil
        )
        return SceneWidgetTimeline(entries: [morning], policy: .never, morningEnds: now.addingTimeInterval(2 * 86_400))
    }

    private static let parameters = SceneParameters(
        slopeTier: .care, position: 0.08, projectedPosition: nil, weather: .cloudy, body: .level,
        spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .walking, keyframePhase: 0, sketch: [], figureOpacity: 1,
        subtitle: "", ageLine: "", sceneVersion: SceneEngine.version, figureAge: .old, figureAgeCause: .sleepLength,
        readout: DayReadout(night: NightHours(asleepHours: 5 + 50.0 / 60, usualHours: 7.6))
    )
}

// MARK: - What a touch may show at once

/// Him looking at us at the finger, tried in the ways that are still open (29 December 2026). With the whole look in the toggle's other state
/// the finger went through to the app, at five simulator checks out of five. The sixth took it apart in twelve kinds: what counts in the
/// control on tenths of a second of its own keeps the finger out, whatever it draws, and a still picture does not. So the widget does without
/// it for now, and he looks at us with the new timeline (`DrawnFigureTouch`).
///
/// The medium size has a button for each; it sets how the small one is drawn, and the check touches him in every one
/// (`WidgetSimCheckTests.testTouchKinds`). For information, so it fails nothing. It goes when the look is back, or given up
/// (docs/handoffs/living-widget.md, "The touch").
enum TouchKind: String, CaseIterable {
    // The widget itself, the strokes alone; and him looking at us in the toggle, held still.
    case asHeIs = "as-he-is"
    case lookStill = "look-still"
    // Outside of every control, there while the widget waits for the new timeline: the whole look, his timers counting; the still one; and
    // nothing but the check's square, to see whether the system shows anything of ours so.
    case waiting
    case waitingStill = "waiting-still"
    case waitingPlain = "waiting-plain"

    /// What it has for a touch stands outside of the control.
    var waits: Bool { self == .waiting || self == .waitingStill || self == .waitingPlain }
}

/// The buttons, one each in reading order, plain ones one can see: on this page the system takes every touch.
struct TouchKindsView: View {
    private static let columns = 5
    private static let rows = 1

    var body: some View {
        let kinds: [TouchKind] = TouchKind.allCases
        ZStack {
            Color.white
                .accessibilityElement()
                .accessibilityLabel(Self.label)
            VStack(spacing: 0) {
                ForEach(0..<Self.rows, id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(0..<Self.columns, id: \.self) { column in
                            Button(intent: TouchKindIntent(kinds[row * Self.columns + column].rawValue)) {
                                Color(red: 1, green: 0.75, blue: 0.2)
                            }
                            .buttonStyle(.plain)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .padding(3)
                        }
                    }
                }
            }
        }
    }

    /// What the check reads: how the buttons stand, their names, when he was touched last, and how he is drawn now.
    private static var label: String {
        "KINDS \(columns) \(rows) " + TouchKind.allCases.map(\.rawValue).joined(separator: " ") + " LAST " + TouchKindRecord.last
    }
}

/// The small picture: the drawn widget's own pieces (`DrawnFigureEntryView`), with the look where a kind has it.
struct TouchKindPicture: View {
    let entry: DrawnFigureEntry
    let kind: TouchKind

    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.displayScale) private var displayScale

    /// What the check knows a look by, where it touches (`WidgetSimCheckTests.him`): a colour nothing else here has.
    private static let on = Color(red: 1, green: 0, blue: 1)
    private static let widget = DrawnFigureWidgetName(kind: TouchTestWidget.kind, size: "small")

    var body: some View {
        if let picture = DrawnFigurePicture(entry: entry, environment: .reading(
            renderingMode: renderingMode, luminanceReduced: false, reduceMotion: false, showsContainerBackground: true
        )) {
            GeometryReader { proxy in
                laid(picture, size: proxy.size)
            }
        }
    }

    private func laid(_ picture: DrawnFigurePicture, size: CGSize) -> some View {
        ZStack(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                backdrop(picture)
                figure(picture.motion)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(name)
            if kind.waits {
                TouchKindWaiting { tried(picture, size: size) }
                    .invalidatableContent()
            }
            if let place = SceneTouchPlace(parameters: parameters, canvas: .systemSmall, size: size, body: picture.outline, tall: picture.tall) {
                // The very control that is on him.
                DrawnFigureTouch(
                    place: place, size: size, daylight: daylight, isOneInk: renderingMode != .fullColor, hasStrokes: true, widget: Self.widget
                ) {
                    if !kind.waits { tried(picture, size: size) }
                }
            }
        }
    }

    private var name: String { "Slept 5h 50m, so you look old. KIND " + kind.rawValue }
    private var parameters: SceneParameters { entry.scene.content.parameters }

    private func backdrop(_ picture: DrawnFigurePicture) -> some View {
        SceneDrawnLightView(parameters: parameters, context: context(.backdrop), motion: picture.motion)
            .environment(\.sceneFigureBody, WidgetStoreAccess.figureBody(level: picture.minute.age))
            .environment(\.sceneCoast, DrawnFigureCoast.coast)
    }

    private func figure(_ motion: SceneDrawnFigure.Motion) -> some View {
        SceneDrawnLightView(parameters: parameters, context: context(.figure), motion: motion)
            .widgetAccentable()
    }

    // MARK: What a touch shows

    /// What this kind has for a touch, and over it the square the check looks for; laid in the picture's own coordinates.
    private func tried(_ picture: DrawnFigurePicture, size: CGSize) -> some View {
        ZStack(alignment: .topLeading) {
            part(picture, size: size)
            Self.on
                .frame(width: 16, height: 16)
                .offset(x: 0.26 * size.width - 8, y: 0.6 * size.height - 8)
        }
    }

    @ViewBuilder
    private func part(_ picture: DrawnFigurePicture, size: CGSize) -> some View {
        if let looking = picture.looking, kind != .waitingPlain {
            if kind == .waiting {
                look(picture, covers: looking.looks.covers, size: size) { figure(looking.motion) }
            } else {
                look(picture, covers: [[]], size: size) {
                    if let held = held(looking, tall: picture.tall) { figure(held) }
                }
            }
        }
    }

    /// The look as the widget would lay it (`DrawnFigureEntryView.look`): pieces of the backdrop under `covers`, and `him` on them.
    @ViewBuilder
    private func look<Him: View>(
        _ picture: DrawnFigurePicture, covers: [[DrawnFigureMinute.Layer.Mask]], size: CGSize, @ViewBuilder him: () -> Him
    ) -> some View {
        if let room = picture.roomLookedFrom {
            let frame: CGRect = SceneTouchPlace.frame(
                of: room, tall: picture.tall, parameters: parameters, canvas: .systemSmall, size: size, displayScale: Double(displayScale)
            )
            DrawnFigureLooksView(covers: covers, frame: frame, size: size, reference: reference) {
                backdrop(picture)
            } figure: {
                him()
            }
        }
    }

    /// Him looking at us in the first picture of it, held, laid on the road as the counting one is.
    private func held(_ looking: DrawnFigurePicture.Looking, tall: Double?) -> SceneDrawnFigure.Motion? {
        guard let table = DrawnFigureTable.clips, let box = table.box(looking.looks.age), let layer = looking.looks.layers.first,
              let clip = looking.looks.clip(layer), let place = clip.lanes.first
        else { return nil }
        let still = DrawnFigureMinute.Layer(pack: layer.pack, font: clip.fonts[place.font], picture: .held(value: place.value), masks: [])
        let looks: DrawnFigureLooks = looking.looks
        let reference: Date = reference
        return SceneDrawnFigure.Motion(
            pixelSize: CGSize(width: box.widthPx, height: box.heightPx), pixelsPerUnit: table.pxPerUnit,
            originPixel: CGPoint(x: box.originPx[0], y: box.originPx[1]), tall: tall
        ) { size in
            AnyView(DrawnFigureMinuteView(layers: [still, still], clip: { looks.clip($0) }, box: box, reference: reference, size: size))
        }
    }

    private var reference: Date { DrawnFigureMinute.reference(for: entry.date) }
    private var daylight: SceneDaylight { SceneDaylight(at: entry.date, calendar: .autoupdatingCurrent) }

    private func context(_ layers: SceneLayers) -> SceneRenderContext {
        .widget(.systemSmall, monochrome: renderingMode != .fullColor, layers: layers, daylight: daylight, composition: .living)
    }
}

/// What it holds is there while the widget waits for the timeline a touch asked for: the system marks what is `invalidatableContent` so.
private struct TouchKindWaiting<Shown: View>: View {
    @ViewBuilder let shown: Shown

    @Environment(\.redactionReasons) private var redactionReasons

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Something of it is always there to be marked.
            SceneTouchArea()
            if redactionReasons.contains(.invalidated) { shown.unredacted() }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// One of the page's buttons: how the small picture is drawn from the next timeline on.
struct TouchKindIntent: AppIntent {
    static let title: LocalizedStringResource = "Pick a Kind"
    static let isDiscoverable = false

    @Parameter(title: "Kind")
    var kind: String

    init() {}

    init(_ kind: String) {
        self.kind = kind
    }

    func perform() async throws -> some IntentResult {
        TouchKindRecord.pick(kind)
        return .result()
    }
}

/// The kind picked last, in the App Group, and the touch on him last kept there (`WidgetTouch`).
enum TouchKindRecord {
    static let key = "LongroadTouchKinds"

    static var picked: TouchKind { defaults?.string(forKey: key).flatMap(TouchKind.init(rawValue:)) ?? .asHeIs }

    static func pick(_ kind: String) { defaults?.set(kind, forKey: key) }

    /// When he was touched last, in milliseconds (0: never), and how he is drawn.
    static var last: String {
        let widget = DrawnFigureWidgetName(kind: TouchTestWidget.kind, size: "small")
        let touch: WidgetTouch? = defaults.flatMap { WidgetTouch.stored(widget: widget.full, in: $0) }
        let milliseconds: Int = Int(((touch?.at.timeIntervalSince1970 ?? 0) * 1000).rounded())
        return "\(milliseconds) \(picked.rawValue)"
    }

    private static var defaults: UserDefaults? { UserDefaults(suiteName: VitalsSchema.appGroupIdentifier) }
}
#endif
