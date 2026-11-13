import AppCore
import AppPresentation
import SceneEngine
import SceneRendering
import SwiftUI

/// What is laid over the scene Home's picture at one moment (`HomeScenePage`): the header (the date, the notebook button and the
/// settings button), a notification's landing card, the verdict and the why line, the four annotations placed from the picture's
/// own geometry (`SceneGeometry`, `SceneAnnotationLayout`), and the taps on the sky's piece and the figure. All of it in the ink of the
/// time of day (`SceneInk`).
///
/// The annotations' sizes are measured, not guessed: each is drawn three times, invisible (with its note, without it, and with its
/// value wrapped narrow), and the placement chooses among them (`SceneAnnotationLayout`: the note goes first, then the value wraps,
/// then the annotation moves). They scale with the text size up to `.xxxLarge` and no further; the verdict scales with all of it.
struct SceneHomeOverlay: View {
    let model: SceneScreenModel
    let frame: HomeFrame
    let date: Date
    let size: CGSize
    let insets: EdgeInsets
    let mentionsWhoop: Bool
    let noted: NotedSegment?
    let actions: HomeActions
    let opening: HomeOpening
    let onDataRead: () -> Void
    /// The annotations' measured sizes, by `"<kind>.<variant>"`.
    @Binding var measured: [String: CGSize]

    @ScaledMetric(relativeTo: .body) private var narrowWidth: CGFloat = 108
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.marginIcon

    private static let largestText: ClosedRange<DynamicTypeSize> = DynamicTypeSize.xSmall...DynamicTypeSize.xxxLarge

    var body: some View {
        let parameters: SceneParameters = model.parameters(at: date, under: model.chrome)
        let figureBody: SceneFigureBody? = SceneHomePicture.figureBody(model: model, parameters: parameters, at: date)
        let geometry = SceneGeometry(size: size, parameters: parameters, context: .appFullScreen(), figureBody: figureBody)
        let ink = SceneInk(daylight: SceneDaylight(at: date, calendar: .autoupdatingCurrent))
        let words: SceneHomeWords = homeWords()
        ZStack(alignment: .topLeading) {
            taps(geometry)
            column(words, ink)
            annotations(words, geometry, ink)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .background(alignment: .topLeading) { measurers(words, ink) }
        .onChange(of: frame.readouts.isLoaded, initial: true) { _, isLoaded in
            if isLoaded { onDataRead() }
        }
    }

    // MARK: - Words

    /// The why line and the annotations: nothing until the readouts are read, and during a focus session only the entries Home shows
    /// then (the session's own card sits where the ground pair would).
    private func homeWords() -> SceneHomeWords {
        guard frame.readouts.isLoaded, frame.layout.showsValues else { return .empty }
        let inSession: Bool = frame.layout.showsSessionEntry
        let entries: [HomeLayout.Entry] = frame.layout.entries.filter { !(inSession && $0 == .road) }
        return SceneHomeWords.make(
            slope: frame.readouts.slope, weather: frame.readouts.weather, road: frame.readouts.road,
            figureAge: frame.readouts.figureAge, entries: entries, now: date, calendar: .autoupdatingCurrent
        )
    }

    private func zone(of kind: SceneHomeWords.Annotation.Kind) -> SceneInkTable.Zone {
        switch kind {
        case .energy, .you: .skyMiddle
        case .recovery, .road: .ground
        }
    }

    private func openingPart(of kind: SceneHomeWords.Annotation.Kind) -> NotebookMotion.Opening.Part {
        switch kind {
        case .energy: .energyNote
        case .you: .youNote
        case .recovery: .recoveryNote
        case .road: .roadNote
        }
    }

    // MARK: - The column under the status bar

    private func column(_ words: SceneHomeWords, _ ink: SceneInk) -> some View {
        let top: SceneInk.Words = ink.words(in: .skyTop)
        return VStack(alignment: .leading, spacing: 8) {
            header(top)
            if let landing = model.landing {
                landingCard(landing)
            }
            verdictBlock(words, top)
        }
        .padding(.top, insets.top + 2)
        .frame(width: size.width, alignment: .topLeading)
    }

    private func header(_ ink: SceneInk.Words) -> some View {
        HStack(spacing: 0) {
            TimelineView(.everyMinute) { context in
                Text(AppClock.shown(context.date), format: .dateTime.weekday(.wide).month(.wide).day())
                    .notebookText(.headerLabel, ink: ink.secondary)
                    .textCase(.lowercase)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.leading, 22)
            Spacer(minLength: 8)
            Button(action: actions.openNotebook) {
                MarkImage(.page)
                    .frame(width: iconSize, height: iconSize)
            }
            .buttonStyle(SceneIconButtonStyle(ink: ink.primary))
            .accessibilityLabel(Text("scene.notebook.button"))
            .accessibilityIdentifier(AccessibilityID.Scene.notebookButton)
            Button(action: actions.openSettings) {
                MarkImage(.settings)
                    .frame(width: iconSize, height: iconSize)
            }
            .buttonStyle(SceneIconButtonStyle(ink: ink.primary))
            .accessibilityLabel(Text("common.settings"))
            .accessibilityIdentifier(AccessibilityID.Scene.settingsButton)
            .padding(.trailing, 6)
        }
        .frame(minHeight: NotebookMetrics.minimumHitTarget)
        .sceneVeil(ink)
        .accessibilitySortPriority(40)
    }

    private func landingCard(_ landing: NotificationLanding) -> some View {
        NotificationLandingCard(
            landing: landing,
            onFeedback: { notificationID, useful in
                Task { await model.landingFeedback(useful: useful, for: notificationID) }
            },
            onDismiss: { model.dismissLanding() },
            onCheckIn: actions.checkIn
        )
        // Each notification its own card: an answer given on one is never shown, or sent, as the next one's.
        .id(landing.notificationID)
        .padding(.horizontal, NotebookMetrics.trailingGutter)
        .transition(.opacity)
    }

    private func verdictBlock(_ words: SceneHomeWords, _ ink: SceneInk.Words) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let verdict = frame.verdict {
                sentence(verdict.state, ink)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier(AccessibilityID.Scene.chromeLine)
                    .accessibilitySortPriority(100)
                    .openingPart(.verdict, of: opening)
            }
            if frame.layout.showsSummary, let why = SceneHomeText.why(words.why) {
                why
                    .notebookText(.homeSummary, ink: ink.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 330, alignment: .leading)
                    .accessibilityIdentifier(AccessibilityID.Scene.summary)
                    .accessibilitySortPriority(99)
                    .openingPart(.summary, of: opening)
            }
        }
        .padding(.leading, 22)
        .padding(.trailing, 28)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sceneVeil(ink)
    }

    /// The verdict's words, in Home's largest type, at most three lines; the links the classic Home's line holds are here too.
    @ViewBuilder
    private func sentence(_ state: SceneChromeState, _ ink: SceneInk.Words) -> some View {
        switch state {
        case .notice(let notice):
            verdictText(Text(notice.key), state, ink)
        case .firstRun(let status):
            verdictText(Text(status.key), state, ink)
        case .subtitle(let text):
            verdictText(Text(verbatim: text), state, ink)
                .privacySensitive()
        case .setup(let prompt):
            Button(action: actions.openSetup) {
                verdictText(Text(prompt.key), state, ink)
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("scene.setup.hint"))
            .accessibilityIdentifier(AccessibilityID.Scene.setupPrompt)
        case .trialEndingSoon:
            Button(action: actions.openTrialPaywall) {
                verdictText(Text("scene.trialEndingSoon"), state, ink)
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("scene.trialEndingSoon.hint"))
            .accessibilityIdentifier(AccessibilityID.Scene.trialEndingSoon)
        case .pendingEntitlement, .locked, .empty:
            EmptyView()
        }
    }

    private func verdictText(_ text: Text, _ state: SceneChromeState, _ ink: SceneInk.Words) -> some View {
        text
            .notebookText(.homeVerdict, ink: ink.primary)
            .lineLimit(3)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .changesAsPaper(at: "home.verdict", content: MotionFingerprint.of(String(describing: state)))
    }

    // MARK: - Taps on the picture

    /// The sky's piece and the figure are buttons too: each opens the page its annotation does.
    @ViewBuilder
    private func taps(_ geometry: SceneGeometry) -> some View {
        let entries: [HomeLayout.Entry] = frame.readouts.isLoaded && frame.layout.showsValues ? frame.layout.entries : []
        if entries.contains(.weather), !geometry.skyRect.isEmpty {
            tap(on: geometry.skyRect, identifier: AccessibilityID.Scene.skyPiece) { actions.openDetail(.weather) }
        }
        if entries.contains(.figureAge) {
            tap(on: geometry.figureRect, identifier: AccessibilityID.Scene.figure) { actions.openDetail(.figureAge) }
        }
    }

    private func tap(on rect: CGRect, identifier: String, action: @escaping () -> Void) -> some View {
        let width: CGFloat = max(rect.width, NotebookMetrics.minimumHitTarget)
        let height: CGFloat = max(rect.height, NotebookMetrics.minimumHitTarget)
        return Button(action: action) {
            Color.clear
                .frame(width: width, height: height)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        // The annotation that names the same part is the accessible way in.
        .accessibilityHidden(true)
        .accessibilityIdentifier(identifier)
        .position(x: rect.midX, y: rect.midY)
    }

    // MARK: - Annotations

    private func annotations(_ words: SceneHomeWords, _ geometry: SceneGeometry, _ ink: SceneInk) -> some View {
        let placed: [SceneAnnotationLayout.Placed] = placements(words, geometry)
        return ForEach(placed, id: \.kind) { one in
            if let annotation = words.annotations.first(where: { $0.kind.rawValue == one.kind.rawValue }) {
                let zoneWords: SceneInk.Words = ink.words(in: zone(of: annotation.kind))
                SceneAnnotationView(
                    annotation: annotation, words: zoneWords, alignment: one.alignment, showsNote: one.showsNote,
                    wrapsAt: one.isNarrow ? narrowWidth - 8 : nil, action: { actions.openDetail(annotation.kind.entry) }
                )
                .dynamicTypeSize(Self.largestText)
                .frame(width: one.frame.width, height: one.frame.height, alignment: one.alignment == .trailing ? .trailing : .leading)
                .sceneVeil(zoneWords)
                .openingPart(openingPart(of: annotation.kind), of: opening)
                .position(x: one.frame.midX, y: one.frame.midY)
                .accessibilitySortPriority(Double(90 - order(of: annotation.kind)))
            }
        }
    }

    private func order(of kind: SceneHomeWords.Annotation.Kind) -> Int {
        SceneHomeWords.Annotation.Kind.allCases.firstIndex(of: kind) ?? 0
    }

    private func placements(_ words: SceneHomeWords, _ geometry: SceneGeometry) -> [SceneAnnotationLayout.Placed] {
        let items: [SceneAnnotationLayout.Item] = words.annotations.compactMap { annotation in
            guard let kind = SceneAnnotationLayout.Kind(rawValue: annotation.kind.rawValue) else { return nil }
            let key: String = annotation.kind.rawValue
            let full: CGSize = measured[key + ".full"] ?? CGSize(width: 150, height: annotation.note == nil ? 48 : 66)
            let compact: CGSize = annotation.note == nil ? full : (measured[key + ".compact"] ?? CGSize(width: full.width, height: 48))
            let narrow: CGSize = measured[key + ".narrow"] ?? CGSize(width: narrowWidth, height: 70)
            return SceneAnnotationLayout.Item(kind: kind, size: full, compactSize: compact, narrowSize: narrow)
        }
        let scene = SceneAnnotationLayout.Scene(geometry: geometry, topLimit: 0.29 * size.height, bottomLimit: size.height - 104)
        return SceneAnnotationLayout.place(items, on: scene)
    }

    /// Each annotation drawn invisibly in its three shapes, for their sizes.
    private func measurers(_ words: SceneHomeWords, _ ink: SceneInk) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(words.annotations, id: \.kind) { annotation in
                let zoneWords: SceneInk.Words = ink.words(in: zone(of: annotation.kind))
                let key: String = annotation.kind.rawValue
                measuring(SceneAnnotationView(annotation: annotation, words: zoneWords, alignment: .leading), key + ".full")
                measuring(
                    SceneAnnotationView(annotation: annotation, words: zoneWords, alignment: .leading, showsNote: false), key + ".compact"
                )
                measuring(
                    SceneAnnotationView(
                        annotation: annotation, words: zoneWords, alignment: .leading, showsNote: false, wrapsAt: narrowWidth - 8
                    ),
                    key + ".narrow"
                )
            }
        }
        .dynamicTypeSize(Self.largestText)
        .hidden()
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private func measuring(_ view: SceneAnnotationView, _ key: String) -> some View {
        view
            .fixedSize()
            .onGeometryChange(for: CGSize.self) { proxy in
                proxy.size
            } action: { newSize in
                if measured[key] != newSize { measured[key] = newSize }
            }
    }
}
