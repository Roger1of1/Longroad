import AppPresentation
import SwiftUI
import WidgetKit

/// "Put the picture on your Home Screen": the card at the foot of Details' Today tab, for somebody who has their own picture and none of
/// Longroad's widgets (D-UI-25; `docs/plans/2026-12-24-clear-first-minute.md`, section 3.6). A tap unfolds the three steps the system
/// asks for (an app cannot place a widget itself); the close mark takes the card away for good, and so does a widget once it is placed.
struct WidgetOfferCard: View {
    let onClose: () -> Void

    @State private var isOpen = false
    @Environment(\.notebookMotion) private var motion
    @ScaledMetric(relativeTo: .body) private var markSize: CGFloat = NotebookMetrics.marginIcon

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .top, spacing: 0) {
                headline
                NotebookCloseButton(close: NotebookCloseAction(
                    identifier: AccessibilityID.Notebook.widgetCardClose, spokenLabel: Text("home.notebook.widget.close"), action: onClose
                ))
            }
            if isOpen {
                steps
                    .transition(.opacity)
            }
        }
        .padding(.leading, NotebookHubMark.cardInsets.leading)
        .padding(.trailing, 6)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .notebookPiece(seed: Self.seed)
    }

    private static let seed = 9

    private var headline: some View {
        Button {
            withAnimation(motion.movement(.easeOut(duration: 0.2))) { isOpen.toggle() }
        } label: {
            // Its mark in the middle under the cards' tiles, and its words under theirs, the steps' too.
            HStack(alignment: .center, spacing: NotebookHubMark.gap) {
                MarkImage(.phone)
                    .frame(width: markSize, height: markSize)
                    .frame(minWidth: NotebookHubMark.side)
                    .foregroundStyle(NotebookColor.ink.color)
                Text("home.notebook.widget.title")
                    .notebookText(.entrySentence, color: .pen)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: NotebookMetrics.minimumHitTarget, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityValue(Text(isOpen ? "scene.notes.expanded" : "scene.notes.collapsed"))
        .accessibilityIdentifier(AccessibilityID.Notebook.widgetCard)
    }

    private var steps: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(Self.stepKeys.enumerated()), id: \.offset) { index, key in
                HStack(alignment: .firstTextBaseline, spacing: NotebookHubMark.gap) {
                    Text(index + 1, format: .number)
                        .notebookText(.stamp)
                        .frame(minWidth: NotebookHubMark.side)
                    Text(key)
                        .notebookText(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.trailing, NotebookMetrics.pieceTextInset)
        .padding(.bottom, 8)
        .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Notebook.widgetSteps))
    }

    /// The last is for the builds in which he lives there (D-UI-31): no word on the widget itself says that he answers a touch.
    private static var stepKeys: [LocalizedStringKey] {
        var keys: [LocalizedStringKey] = [
            "home.notebook.widget.step.hold", "home.notebook.widget.step.add", "home.notebook.widget.step.pick",
        ]
        #if LONGROAD_FREE && !LONGROAD_STILL_WIDGET
        keys.append("home.notebook.widget.step.tap")
        #endif
        return keys
    }
}

/// Whether the card stands (`WidgetOfferCard`): not after its close mark, and not while one of Longroad's widgets is on a screen.
@MainActor
enum WidgetOffer {

    /// The close mark was tapped: one flag in this app's user defaults, never in the App Group, a backup or a record; absent reads as
    /// not closed, and Delete All Data forgets it. DEBUG keeps it for the run only and starts closed, so that the UI tests and the
    /// screenshots draw Details without the card; `-DVScreen widgetOffer` starts with the card there.
    static var isClosed: Bool {
        get {
            #if DEBUG
            return debugIsClosed
            #else
            return UserDefaults.standard.bool(forKey: closedKey)
            #endif
        }
        set {
            #if DEBUG
            debugIsClosed = newValue
            #else
            UserDefaults.standard.set(newValue, forKey: closedKey)
            #endif
        }
    }

    static func stands() async -> Bool {
        guard !isClosed else { return false }
        #if DEBUG
        // The simulator's Home Screen is not the test's subject.
        return true
        #else
        return await hasNoWidget()
        #endif
    }

    /// False too where the system does not say: the card is an extra, and somebody who has the widget must not be told to add it.
    /// Not on the main actor: WidgetKit calls back on a queue of its own.
    nonisolated private static func hasNoWidget() async -> Bool {
        await withCheckedContinuation { continuation in
            WidgetCenter.shared.getCurrentConfigurations { result in
                switch result {
                case .success(let widgets): continuation.resume(returning: widgets.isEmpty)
                case .failure: continuation.resume(returning: false)
                }
            }
        }
    }

    #if DEBUG
    private static var debugIsClosed: Bool = DebugLaunchScreen.current != .widgetOffer
    #else
    private static let closedKey = "LongroadWidgetOfferClosed"
    #endif
}
