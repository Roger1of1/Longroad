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
/// Roger's phone. It asks no store, the day is no one's, and its touches are its own (`WidgetTouch`). Its medium size asks which controls the
/// system touches at all (`TouchKindsView`).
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
                    SceneContainerBackground()
                }
        }
        .configurationDisplayName(TouchTestCopy.name.text(WidgetLanguage.current))
        .description(TouchTestCopy.description.text(WidgetLanguage.current))
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

/// Small, his picture; medium, the kinds of control.
struct TouchTestView: View {
    let entry: DrawnFigureEntry

    @Environment(\.widgetFamily) private var family

    var body: some View {
        if family == .systemMedium {
            TouchKindsView()
        } else {
            DrawnFigureEntryView(entry: entry, kind: TouchTestWidget.kind)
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

// MARK: - Which controls the system touches

/// The ways of laying a control over a picture, side by side, each with an intent that says which it was (28 December 2026). Two runs of the
/// simulator check, a quarter of an hour each, had found that a touch on him opened the app, and each could try one guess; this tries them all
/// in one. The check touches every one (`WidgetSimCheckTests.testTouchKinds`) and says which ran its intent, which opened the app, and which
/// toggle showed its other state at once, the look's own need: a square of `TouchKindCell.on`, a colour nothing else here has. For
/// information, so it fails nothing. It goes when the control on him is settled (docs/handoffs/living-widget.md, "The touch").
struct TouchKindsView: View {
    private static let columns = 5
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
                            TouchKindCell(kind: kinds[row * Self.columns + column])
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .padding(3)
                                .border(Color.gray, width: 0.5)
                        }
                    }
                }
            }
        }
    }

    /// What the check reads: how the kinds stand, their names, how many touches they have taken and which took the last.
    private static var label: String {
        "KINDS \(columns) \(rows) " + TouchKind.allCases.map(\.rawValue).joined(separator: " ") + " LAST " + TouchKindRecord.last
    }
}

/// One way each, in reading order.
enum TouchKind: String, CaseIterable {
    // A button one can see, and fainter and fainter ones.
    case button
    case buttonTwoPercent = "button-2-percent"
    case buttonFaint = "button-faint"
    case buttonThousandth = "button-thousandth"
    case buttonBorderless = "button-faint-borderless"
    // Toggles one can see: the system's style, one that draws the label, one that draws a face of its own instead, one with a button in it,
    // and the second hidden from VoiceOver.
    case toggleSystem = "toggle-system"
    case toggleLabel = "toggle-label"
    case toggleFace = "toggle-face"
    case toggleInner = "toggle-inner-button"
    case toggleHidden = "toggle-label-hidden"
    // Toggles one cannot see.
    case toggleTwoPercent = "toggle-2-percent"
    case toggleFaint = "toggle-faint"
    case toggleThousandth = "toggle-thousandth"
    case toggleFaintFace = "toggle-faint-face"
    case toggleFaintHidden = "toggle-faint-hidden"
    // The one before it moved from its place; the one that was on him until this day; the two that are on him now; a button hidden from
    // VoiceOver; and a toggle whose other state holds live timers, as the look does.
    case toggleOffset = "toggle-faint-offset"
    case toggleAsItWas = "toggle-as-it-was"
    case toggleOverButton = "toggle-over-button"
    case buttonHidden = "button-faint-hidden"
    case toggleLiveLook = "toggle-live-look"
}

private struct TouchKindCell: View {
    let kind: TouchKind

    /// What a kind shows that shows itself, and what every toggle shows in its other state.
    private static let seen = Color(red: 1, green: 0.75, blue: 0.2)
    static let on = Color(red: 1, green: 0, blue: 1)

    private var intent: TouchKindIntent { TouchKindIntent(kind.rawValue) }

    var body: some View {
        switch kind {
        case .button: button(Self.seen)
        case .buttonTwoPercent: button(SceneTouchArea(opacity: 0.02))
        case .buttonFaint: button(SceneTouchArea())
        case .buttonThousandth: button(SceneTouchArea(opacity: 0.001))
        case .buttonBorderless: borderless(intent)
        case .buttonHidden: button(SceneTouchArea()).accessibilityHidden(true)
        case .toggleSystem: Toggle(isOn: false, intent: intent) { Self.seen }.toggleStyle(.button)
        case .toggleLabel: toggle(Self.seen)
        case .toggleFace: faced(Self.seen)
        case .toggleInner: Toggle(isOn: false, intent: intent) { Self.seen }.toggleStyle(TouchKindInnerStyle())
        case .toggleHidden: toggle(Self.seen).accessibilityHidden(true)
        case .toggleTwoPercent: toggle(SceneTouchArea(opacity: 0.02))
        case .toggleFaint: toggle(SceneTouchArea())
        case .toggleThousandth: toggle(SceneTouchArea(opacity: 0.001))
        case .toggleFaintFace: faced(SceneTouchArea())
        case .toggleFaintHidden: toggle(SceneTouchArea()).accessibilityHidden(true)
        case .toggleOffset: GeometryReader { proxy in offset(proxy.size) }
        case .toggleAsItWas: GeometryReader { proxy in asItWas(proxy.size) }
        case .toggleOverButton: overButton
        case .toggleLiveLook: Toggle(isOn: false, intent: intent) { Self.seen }.toggleStyle(TouchKindLiveStyle())
        }
    }

    private func button<Face: View>(_ face: Face) -> some View {
        Button(intent: intent) { face }
            .buttonStyle(.plain)
    }

    private func borderless(_ intent: TouchKindIntent) -> some View {
        Button(intent: intent) { SceneTouchArea() }
            .buttonStyle(.borderless)
    }

    private func toggle<Face: View>(_ face: Face) -> some View {
        Toggle(isOn: false, intent: intent) { face }
            .toggleStyle(TouchKindLabelStyle())
    }

    private func faced<Face: View>(_ face: Face) -> some View {
        Toggle(isOn: false, intent: intent) { EmptyView() }
            .toggleStyle(TouchKindFaceStyle(face: face))
    }

    private func offset(_ size: CGSize) -> some View {
        toggle(SceneTouchArea())
            .frame(width: size.width / 2, height: size.height / 2)
            .offset(x: size.width / 4, y: size.height / 4)
    }

    private func asItWas(_ size: CGSize) -> some View {
        faced(SceneTouchArea(opacity: 0.001))
            .frame(width: size.width / 2, height: size.height / 2)
            .contentShape(.rect)
            .offset(x: size.width / 4, y: size.height / 4)
            .transition(.identity)
            .accessibilityHidden(true)
    }

    /// The button says which it was by a name of its own.
    private var overButton: some View {
        ZStack {
            borderless(TouchKindIntent("button-under-toggle"))
            toggle(SceneTouchArea())
        }
    }
}

/// The toggle's label, and its other state over it: the style on him.
private struct TouchKindLabelStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        ZStack {
            configuration.label
            if configuration.isOn { TouchKindCell.on }
        }
    }
}

/// A face alone, no label and no control in it: the style on him until 28 December 2026.
private struct TouchKindFaceStyle<Face: View>: ToggleStyle {
    let face: Face

    func makeBody(configuration: Configuration) -> some View {
        ZStack {
            face
            if configuration.isOn { TouchKindCell.on }
        }
    }
}

/// A button in it turns the state, as an app's own toggle style has to do.
private struct TouchKindInnerStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            ZStack {
                configuration.label
                if configuration.isOn { TouchKindCell.on }
            }
        }
        .buttonStyle(.plain)
    }
}

/// Sixty live timers in the other state.
private struct TouchKindLiveStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        ZStack {
            configuration.label
            if configuration.isOn {
                ForEach(0..<60, id: \.self) { _ in
                    Text(Date(), style: .timer)
                        .font(.caption2)
                        .lineLimit(1)
                }
                TouchKindCell.on
            }
        }
    }
}

/// Which kind was touched: one more, and its name.
struct TouchKindIntent: AppIntent {
    static let title: LocalizedStringResource = "Touch a Kind"
    static let isDiscoverable = false

    @Parameter(title: "Kind")
    var kind: String

    init() {}

    init(_ kind: String) {
        self.kind = kind
    }

    /// Two seconds long, for the check to see the toggle's other state, which stands until the timeline that comes after it.
    func perform() async throws -> some IntentResult {
        TouchKindRecord.touched(kind)
        try await Task.sleep(for: .seconds(2))
        return .result()
    }
}

/// How many touches the kinds have taken, and which took the last ("7 toggle-faint"), in the App Group.
enum TouchKindRecord {
    static let key = "LongroadTouchKinds"

    static var last: String { defaults?.string(forKey: key) ?? "0 none" }

    static func touched(_ kind: String) {
        let count: Int = Int(last.prefix { $0 != " " }) ?? 0
        defaults?.set("\(count + 1) \(kind)", forKey: key)
    }

    private static var defaults: UserDefaults? { UserDefaults(suiteName: VitalsSchema.appGroupIdentifier) }
}
#endif
