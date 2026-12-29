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
/// Roger's phone. It asks no store, the day is no one's, and its touches are its own (`WidgetTouch`). Its medium size takes his picture apart
/// under the control, to find what keeps a finger from him (`TouchKind`).
///
/// Its kind is that of the test it took the place of (the words test, 25 December 2026), so one already on a phone stays where it is.
struct TouchTestWidget: Widget {
    nonisolated static let kind = "com.longroad.app.widget.words-test"

    var body: some WidgetConfiguration {
        let provider = DrawnFigureTimelineProvider(kind: Self.kind, day: TouchTestDay.timeline, choice: .walking(.old))
        return StaticConfiguration(kind: Self.kind, provider: provider) { entry in
            TouchTestView(entry: entry)
                .unredacted()
                .sceneTint()
                .widgetLanguageEnvironment()
                .widgetURL(WidgetCoreConstants.sceneURL)
                .containerBackground(for: .widget) {
                    TouchKindContainer(entry: entry)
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

    /// The same morning where the road does not climb.
    static func onLevelGround(_ morning: SceneParameters) -> SceneParameters {
        SceneParameters(
            slopeTier: .steady, position: morning.position, projectedPosition: nil, weather: morning.weather, body: morning.body,
            spirit: morning.spirit, posture: morning.posture, keyframePhase: 0, sketch: morning.sketch, figureOpacity: 1, subtitle: "",
            ageLine: "", sceneVersion: morning.sceneVersion, figureAge: morning.figureAge, figureAgeCause: morning.figureAgeCause,
            readout: morning.readout
        )
    }

    private static let parameters = SceneParameters(
        slopeTier: .care, position: 0.08, projectedPosition: nil, weather: .cloudy, body: .level,
        spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .walking, keyframePhase: 0, sketch: [], figureOpacity: 1,
        subtitle: "", ageLine: "", sceneVersion: SceneEngine.version, figureAge: .old, figureAgeCause: .sleepLength,
        readout: DayReadout(night: NightHours(asleepHours: 5 + 50.0 / 60, usualHours: 7.6))
    )
}

// MARK: - What keeps a finger from him

/// His picture taken apart under the control (28 December 2026). At the simulator check's third run a touch opened the app a third time, while
/// each of the twenty ways of laying a control over a plain page took it, the one on him among them: so the cause is not the control but what
/// it lies on. The medium size has a button for each of these; it sets how the small one is drawn, and the check touches him in every one
/// (`WidgetSimCheckTests.testTouchKinds`). For information, so it fails nothing. It goes when he answers (docs/handoffs/living-widget.md,
/// "The touch").
enum TouchKind: String, CaseIterable {
    // What lies under the control: the widget itself, the same put together here, nothing, all but him, him alone, him standing still.
    case asHeIs = "as-he-is"
    case takenApart = "taken-apart"
    case white
    case backdrop
    case him
    case still
    // The picture with one thing less: the accent's layer, the one element VoiceOver has, him looking at us in the toggle's other state, his
    // shutters, the hill, what keeps his face straight on it.
    case noAccent = "no-accent"
    case noVoiceOver = "no-voiceover"
    case noLook = "no-look"
    case noMasks = "no-masks"
    case level
    case slant
    // Timers and nothing else: one; sixty, each on its own tenth of a second; sixty on the same second; sixty beside the finger. And the whole
    // picture under a button one can see, and under the button alone.
    case oneTimer = "one-timer"
    case timers
    case timersInStep = "timers-in-step"
    case timersBeside = "timers-beside"
    case buttonSeen = "button-seen"
    case buttonAlone = "button-alone"
    // Ways out: the picture takes no touches, it is the control's background, or the widget's own; it is the button's label, or he alone is;
    // the control is of the accent's layer too.
    case noHits = "no-hits"
    case behind
    case container
    case label
    case himLabel = "him-label"
    case accented
}

/// The buttons, one each in reading order, plain ones one can see: on this page the system takes every touch.
struct TouchKindsView: View {
    private static let columns = 6
    private static let rows = 4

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

/// The small picture taken apart: the drawn widget's own pieces (`DrawnFigureEntryView`), put together again without one of them.
struct TouchKindPicture: View {
    let entry: DrawnFigureEntry
    let kind: TouchKind

    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.displayScale) private var displayScale

    /// What the check knows the toggle's other state by, where it touches (`WidgetSimCheckTests.him`): a colour nothing else here has.
    private static let on = Color(red: 1, green: 0, blue: 1)
    private static let widget = DrawnFigureWidgetName(kind: TouchTestWidget.kind, size: "small")

    var body: some View {
        if let picture = DrawnFigurePicture(entry: drawn, environment: .reading(
            renderingMode: renderingMode, luminanceReduced: false, reduceMotion: false, showsContainerBackground: true
        )) {
            GeometryReader { proxy in
                laid(picture, size: proxy.size)
            }
        }
    }

    /// The entry as this kind has it.
    private var drawn: DrawnFigureEntry {
        var drawn: DrawnFigureEntry = entry
        if kind == .still { drawn.holds = DrawnFigureMinute.tenth(at: entry.date) }
        if kind == .slant { drawn.pick = .without(.straightFace) }
        return drawn
    }

    private var parameters: SceneParameters {
        let parameters: SceneParameters = entry.scene.content.parameters
        return kind == .level ? TouchTestDay.onLevelGround(parameters) : parameters
    }

    @ViewBuilder
    private func laid(_ picture: DrawnFigurePicture, size: CGSize) -> some View {
        switch kind {
        case .behind:
            control(picture, size: size)
                .frame(width: size.width, height: size.height, alignment: .topLeading)
                .background(alignment: .topLeading) { scene(picture) }
        case .label:
            Button(intent: TouchHimIntent(Self.widget, through: .button)) { scene(picture) }
                .buttonStyle(.plain)
        case .himLabel:
            ZStack(alignment: .topLeading) {
                backdrop(picture)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(name)
                Button(intent: TouchHimIntent(Self.widget, through: .button)) { figure(picture.motion) }
                    .buttonStyle(.plain)
            }
        default:
            ZStack(alignment: .topLeading) {
                under(picture, size: size)
                over(picture, size: size)
            }
        }
    }

    // MARK: What lies under the control

    @ViewBuilder
    private func under(_ picture: DrawnFigurePicture, size: CGSize) -> some View {
        switch kind {
        case .white: page
        case .container: SceneTouchArea().accessibilityElement().accessibilityLabel(name)
        case .backdrop: backdrop(picture).accessibilityElement(children: .ignore).accessibilityLabel(name)
        case .him:
            page
            figure(picture.motion)
        case .noVoiceOver:
            page
            both(picture)
        case .noMasks:
            page
            backdrop(picture)
            if let bare = bare(picture) { figure(bare) }
        case .oneTimer:
            page
            Text(Date(), style: .timer)
        case .timers, .timersInStep, .timersBeside:
            page
            timers
                .frame(width: size.width / 2, height: size.height, alignment: .topLeading)
                .offset(x: kind == .timersBeside ? size.width / 2 : 0)
        case .noHits: scene(picture).allowsHitTesting(false)
        default: scene(picture)
        }
    }

    /// A white page that says to the check which kind it is.
    private var page: some View {
        Color.white
            .accessibilityElement()
            .accessibilityLabel(name)
    }

    private var name: String { "Slept 5h 50m, so you look old. KIND " + kind.rawValue }

    /// The picture as `DrawnFigureEntryView` lays it, one element for VoiceOver.
    private func scene(_ picture: DrawnFigurePicture) -> some View {
        ZStack(alignment: .topLeading) { both(picture) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(name)
    }

    @ViewBuilder
    private func both(_ picture: DrawnFigurePicture) -> some View {
        backdrop(picture)
        figure(picture.motion)
    }

    private func backdrop(_ picture: DrawnFigurePicture) -> some View {
        SceneDrawnLightView(parameters: parameters, context: context(.backdrop), motion: picture.motion)
            .environment(\.sceneFigureBody, WidgetStoreAccess.figureBody(level: picture.minute.age))
            .environment(\.sceneCoast, DrawnFigureCoast.coast)
    }

    @ViewBuilder
    private func figure(_ motion: SceneDrawnFigure.Motion) -> some View {
        if kind == .noAccent {
            SceneDrawnLightView(parameters: parameters, context: context(.figure), motion: motion)
        } else {
            SceneDrawnLightView(parameters: parameters, context: context(.figure), motion: motion)
                .widgetAccentable()
        }
    }

    /// His lanes without their shutters, every picture of them seen at once.
    private func bare(_ picture: DrawnFigurePicture) -> SceneDrawnFigure.Motion? {
        let minute: DrawnFigureMinute = picture.minute
        guard let table = DrawnFigureTable.clips, let box = table.box(minute.age) else { return nil }
        let layers: [DrawnFigureMinute.Layer] = minute.layers.map { layer in
            DrawnFigureMinute.Layer(pack: layer.pack, font: layer.font, picture: layer.picture, masks: [])
        }
        let reference: Date = DrawnFigureMinute.reference(for: entry.date)
        return SceneDrawnFigure.Motion(
            pixelSize: CGSize(width: box.widthPx, height: box.heightPx), pixelsPerUnit: table.pxPerUnit,
            originPixel: CGPoint(x: box.originPx[0], y: box.originPx[1]), tall: picture.tall
        ) { size in
            AnyView(DrawnFigureMinuteView(layers: layers, clip: { minute.clip($0) }, box: box, reference: reference, size: size))
        }
    }

    /// Sixty timers in one of the system's fonts, in six columns.
    private var timers: some View {
        let reference: Date = DrawnFigureMinute.reference(for: entry.date)
        return VStack(spacing: 0) {
            ForEach(0..<10, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<6, id: \.self) { column in
                        let tenths: Int = kind == .timersInStep ? 0 : row
                        DrawnFigureGlyph(
                            date: reference.addingTimeInterval(-Double(tenths) / 10), font: "HelveticaNeue", size: CGSize(width: 13, height: 13)
                        )
                        .id(column)
                    }
                }
            }
        }
    }

    // MARK: What lies over it

    @ViewBuilder
    private func over(_ picture: DrawnFigurePicture, size: CGSize) -> some View {
        switch kind {
        case .buttonSeen:
            placed(picture, size: size) {
                Button(intent: TouchHimIntent(Self.widget, through: .button)) { Color(red: 1, green: 0.75, blue: 0.2) }
                    .buttonStyle(.plain)
            }
        case .buttonAlone:
            placed(picture, size: size) {
                Button(intent: TouchHimIntent(Self.widget, through: .button)) { SceneTouchArea() }
                    .buttonStyle(.borderless)
            }
        case .accented: control(picture, size: size).widgetAccentable()
        default: control(picture, size: size)
        }
    }

    private func place(_ picture: DrawnFigurePicture, size: CGSize) -> SceneTouchPlace? {
        SceneTouchPlace(parameters: parameters, canvas: .systemSmall, size: size, body: picture.outline, tall: picture.tall)
    }

    @ViewBuilder
    private func placed<Control: View>(_ picture: DrawnFigurePicture, size: CGSize, @ViewBuilder control: () -> Control) -> some View {
        if let column = place(picture, size: size)?.column {
            control()
                .frame(width: column.width, height: column.height)
                .offset(x: column.minX, y: column.minY)
        }
    }

    /// The very control that is on him.
    @ViewBuilder
    private func control(_ picture: DrawnFigurePicture, size: CGSize) -> some View {
        if let place = place(picture, size: size) {
            DrawnFigureTouch(
                place: place, size: size, daylight: daylight, isOneInk: renderingMode != .fullColor, hasStrokes: true, widget: Self.widget
            ) {
                ZStack(alignment: .topLeading) {
                    if showsTheLook { look(picture, size: size) }
                    Self.on
                        .frame(width: 16, height: 16)
                        .offset(x: 0.26 * size.width - 8, y: 0.6 * size.height - 8)
                }
            }
        }
    }

    private var showsTheLook: Bool {
        switch kind {
        case .white, .noLook, .oneTimer, .timers, .timersInStep, .timersBeside: false
        default: true
        }
    }

    @ViewBuilder
    private func look(_ picture: DrawnFigurePicture, size: CGSize) -> some View {
        if let looking = picture.looking, let room = picture.roomLookedFrom {
            let frame: CGRect = SceneTouchPlace.frame(
                of: room, tall: picture.tall, parameters: parameters, canvas: .systemSmall, size: size, displayScale: Double(displayScale)
            )
            DrawnFigureLooksView(
                covers: looking.looks.covers, frame: frame, size: size, reference: DrawnFigureMinute.reference(for: entry.date)
            ) {
                backdrop(picture)
            } figure: {
                figure(looking.motion)
            }
        }
    }

    private var daylight: SceneDaylight { SceneDaylight(at: entry.date, calendar: .autoupdatingCurrent) }

    private func context(_ layers: SceneLayers) -> SceneRenderContext {
        .widget(.systemSmall, monochrome: renderingMode != .fullColor, layers: layers, daylight: daylight, composition: .living)
    }
}

/// The widget's own background: in one of the kinds his whole picture, behind the control alone.
struct TouchKindContainer: View {
    let entry: DrawnFigureEntry

    @Environment(\.widgetFamily) private var family

    var body: some View {
        if family == .systemSmall, TouchKindRecord.picked == .container {
            TouchKindBackground(entry: entry)
        } else {
            SceneContainerBackground()
        }
    }
}

private struct TouchKindBackground: View {
    let entry: DrawnFigureEntry

    var body: some View {
        if let picture = DrawnFigurePicture(entry: entry, environment: .reading(
            renderingMode: .fullColor, luminanceReduced: false, reduceMotion: false, showsContainerBackground: true
        )) {
            let parameters: SceneParameters = entry.scene.content.parameters
            let daylight = SceneDaylight(at: entry.date, calendar: .autoupdatingCurrent)
            ForEach([SceneLayers.backdrop, .figure], id: \.rawValue) { layers in
                SceneDrawnLightView(
                    parameters: parameters,
                    context: .widget(.systemSmall, monochrome: false, layers: layers, daylight: daylight, composition: .living), motion: picture.motion
                )
            }
            .environment(\.sceneFigureBody, WidgetStoreAccess.figureBody(level: picture.minute.age))
            .environment(\.sceneCoast, DrawnFigureCoast.coast)
        }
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
