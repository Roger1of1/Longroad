import AppPresentation
import FocusSession
import Insights
import SwiftUI
import VitalsCore

/// The scene Home's quick note (D-UI-30, 26 December 2026; `docs/plans/2026-12-26-picture-alone-and-living-widget.md`, 2.3): "How do you
/// feel?", five faces, and one line for feeling unwell, on a slip of paper as high as what is written on it, under the person in the picture.
///
/// - **One touch on a face keeps the note and closes the sheet** (`CheckInModel.keep(feel:)`): the face is ringed, the phone answers with the
///   tap of a saved thing, and the slip goes. It asks for no energy and has no Save; those are the full sheet's (`CheckInSheet`, from the
///   Energy page). Opened again on the same day, the last face is ringed, and another touch is another note.
/// - **"Not feeling well today"** sets the mark there is (`CheckInUnwell`): the slip stays, and grows by the line that says how long the mark
///   lasts and the link that takes it back.
/// - **Its height is its content's**, measured. At the largest text sizes that is more than the screen has, and it scrolls.
/// - It has no close button: a touch above it or a pull puts it away, as every sheet of the system; VoiceOver and Switch Control find
///   "Close" among the question's actions too.
struct QuickNoteSheet: View {
    @State private var model: CheckInModel
    /// When the note was kept (the success tap is felt then); a touch after it changes nothing any more.
    @State private var keptAt: Date?
    /// The height of what is written, once it has been laid out.
    @State private var writtenHeight: CGFloat?
    /// Before that, about what it comes to, so that the slip does not rise and then grow.
    @ScaledMetric(relativeTo: .body) private var usualHeight: CGFloat = 225
    @Environment(\.dismiss) private var dismiss

    init(port: any CheckInPort, exposure: CheckInExposure?) {
        _model = State(initialValue: CheckInModel(port: port, exposure: exposure))
    }

    private static let margins: NotebookMargins = .even
    /// What the words keep from the cards' edge, which is the faces' and the line's.
    private static let wordInset: CGFloat = margins.textLeading - margins.pieceLeading
    /// How long the ring is seen before the slip goes.
    private static let ringSeen: Duration = .milliseconds(300)

    var body: some View {
        ScrollView {
            written
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.height
                } action: { height in
                    writtenHeight = height
                }
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        #if DEBUG
        // `-DVLayoutWidth 320`: the slip laid out as a 320-pt layout lays it out (`DebugSheetLayoutWidth`; the UI tests).
        .modifier(DebugSheetLayoutWidth())
        #endif
        .presentationBackground {
            NotebookPaper(.sheet, pattern: .plain, margins: Self.margins)
                #if DEBUG
                .modifier(DebugSheetLayoutWidth(isPaper: true))
                #endif
        }
        .presentationCornerRadius(NotebookMetrics.sheetCornerRadius)
        .presentationDetents([DebugLaunchScreen.forcesLargeQuickNote ? .large : .height(writtenHeight ?? usualHeight)])
        .presentationDragIndicator(.hidden)
        .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.CheckIn.quickNote))
        .savedFeedback(keptAt)
        .task { await model.load() }
    }

    private var written: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("scene.link.checkIn")
                .notebookText(.cardState)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Self.wordInset)
                .accessibilityAddTraits(.isHeader)
                .accessibilityAction(named: "common.close") { dismiss() }
            faces
                .padding(.top, 10)
            if model.failure == .recordFailed {
                Text("scene.checkIn.failure.record")
                    .notebookText(.fine, color: .ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Self.wordInset)
                    .padding(.top, 6)
            }
            Rectangle()
                .fill(NotebookColor.rule.color)
                .frame(height: NotebookMetrics.hairline)
                .accessibilityHidden(true)
                .padding(.top, 12)
            CheckInUnwell(model: model, line: .quick)
                .padding(.horizontal, Self.wordInset)
                // The pressed wash is a rounded patch round the line, not a bar across the slip.
                .environment(\.notebookCardEdges, NotebookCardEdges(leading: -14, trailing: -14))
        }
        .padding(.leading, Self.margins.pieceLeading)
        .padding(.trailing, Self.margins.pieceTrailing)
        .padding(.top, 24)
        .padding(.bottom, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var faces: some View {
        RatingFigureStrip(question: .feeling, style: .labeledLarge, selection: ringed) { rating, figure in
            Button {
                keep(rating)
            } label: {
                figure
            }
            .buttonStyle(RatingFigureButtonStyle())
            .accessibilityIdentifier(AccessibilityID.CheckIn.feel + "." + String(rating.rawValue))
        }
    }

    private var ringed: SelfRating? {
        model.ringed.flatMap { SelfRating(rawValue: $0) }
    }

    private func keep(_ rating: SelfRating) {
        guard keptAt == nil else { return }
        Task {
            guard await model.keep(feel: rating.rawValue) else { return }
            keptAt = Date()
            try? await Task.sleep(for: Self.ringSeen)
            dismiss()
        }
    }
}

#if DEBUG
#Preview("Quick note, light") {
    Color.clear.sheet(isPresented: .constant(true)) {
        QuickNoteSheet(port: PreviewCheckInPort(marked: false), exposure: nil)
    }
}

#Preview("Quick note, marked, dark") {
    Color.clear.sheet(isPresented: .constant(true)) {
        QuickNoteSheet(port: PreviewCheckInPort(marked: true), exposure: nil)
    }
    .preferredColorScheme(.dark)
}
#endif
