import AppPresentation
import SceneEngine
import SceneRendering
import SwiftUI
import VitalsCore

/// The words of the scene Home (`SceneHomeWords`) as text: the why line and each annotation's name, value and note.
enum SceneHomeText {

    // MARK: - The why line

    /// "Recovery is steady, and your energy is clear until 2:39 PM." (either part alone when the other is missing; nothing when both are).
    static func why(_ why: SceneHomeWords.Why) -> Text? {
        switch (why.recovery, why.energy) {
        case (let recovery?, let energy?):
            let lead: Text = Text(leadKey(recovery))
            let clause: Text = clauseText(energy, joined: true)
            return Text("scene.why.both \(lead) \(clause)")
        case (let recovery?, nil):
            let lead: Text = Text(leadKey(recovery))
            return Text("scene.why.single \(lead)")
        case (nil, let energy?):
            let clause: Text = clauseText(energy, joined: false)
            return Text("scene.why.single \(clause)")
        case (nil, nil):
            return nil
        }
    }

    static func leadKey(_ recovery: SceneHomeWords.Recovery) -> LocalizedStringKey {
        switch recovery {
        case .fullyRecovered: "scene.why.lead.flat"
        case .steady: "scene.why.lead.gentle"
        case .strained: "scene.why.lead.uphill"
        case .underStrain: "scene.why.lead.steep"
        }
    }

    /// The energy clause: lowercase after "and" when `joined`, a sentence of its own otherwise.
    static func clauseText(_ energy: SceneHomeWords.Energy, joined: Bool) -> Text {
        switch energy {
        case .clearUntil(let date):
            return joined
                ? Text("scene.why.clause.clearUntil \(date, format: .dateTime.hour().minute())")
                : Text("scene.why.alone.clearUntil \(date, format: .dateTime.hour().minute())")
        case .clear:
            let key: LocalizedStringKey = joined ? "scene.why.clause.clear" : "scene.why.alone.clear"
            return Text(key)
        case .fading(let afternoon):
            switch (afternoon, joined) {
            case (true, true): return Text("scene.why.clause.fadingAfternoon")
            case (true, false): return Text("scene.why.alone.fadingAfternoon")
            case (false, true): return Text("scene.why.clause.fading")
            case (false, false): return Text("scene.why.alone.fading")
            }
        case .low:
            let key: LocalizedStringKey = joined ? "scene.why.clause.low" : "scene.why.alone.low"
            return Text(key)
        }
    }

    // MARK: - The annotations

    /// The note's plain name, the Notebook's own (`ReadoutText.plainName`, one set; outside review A-15).
    static func name(_ kind: SceneHomeWords.Annotation.Kind) -> LocalizedStringKey {
        ReadoutText.plainName(kind.entry)
    }

    static func value(_ value: SceneHomeWords.Annotation.Value) -> Text {
        switch value {
        case .pending:
            return Text("scene.annotation.pending")
        case .weather(let title):
            return ReadoutText.weatherTitle(title)
        case .age(let level):
            return Text(ReadoutText.figureAgeTitle(level))
        case .recovery(let recovery):
            return Text(recoveryKey(recovery))
        case .road(let percent):
            // The locale's own percent (a later language may write "62 %" or "٪62").
            return Text(Double(percent) / 100, format: .percent.precision(.fractionLength(0)))
        }
    }

    /// Recovery in words, the one set (`ReadoutText.recoveryWord`).
    static func recoveryKey(_ recovery: SceneHomeWords.Recovery) -> LocalizedStringKey {
        switch recovery {
        case .fullyRecovered: ReadoutText.recoveryWord(SlopeTier.flat)
        case .steady: ReadoutText.recoveryWord(SlopeTier.gentle)
        case .strained: ReadoutText.recoveryWord(SlopeTier.uphill)
        case .underStrain: ReadoutText.recoveryWord(SlopeTier.steep)
        }
    }

    /// What VoiceOver says: "Energy: Clear until 2:39 PM", "You, today: An old-timer's day", "Day so far: 62% of today's road".
    static func spoken(_ annotation: SceneHomeWords.Annotation) -> Text {
        let name: Text = Text(name(annotation.kind))
        let value: Text
        if case .road(let percent) = annotation.value {
            value = Text("scene.annotation.road.spoken \(percent)")
        } else {
            value = Self.value(annotation.value)
        }
        return Text("scene.annotation.a11y \(name) \(value)")
    }
}

/// One note on the picture (notes v3.1): a quiet name and its value on one line, "Energy · Clear until 2:39 PM", the name in the
/// secondary scene ink, the value in the main one, 15 pt; the figure's note is its sentence alone. No chevron, no second line. A button
/// that opens its entry's page (`AccessibilityID.Scene.annotation`), 44 pt at the least in height; where it stands, and the leader that
/// ties it to what it names, are the placement's (`SceneAnnotationLayout`).
///
/// As a row of the list (`listRow`, when the notes do not fit the picture, outside review A-1): the same line while it fits the width,
/// else the name over the value, each wrapping; the figure's note keeps its name, since the list stands away from the figure.
struct SceneAnnotationView: View {
    enum Style {
        case onPicture
        case listRow
    }

    let annotation: SceneHomeWords.Annotation
    let words: SceneInk.Words
    var style: Style = .onPicture
    /// The button's action; nil: the view is only measured (no button).
    var action: (() -> Void)? = nil

    var body: some View {
        if let action {
            Button(action: action) {
                content
            }
            .buttonStyle(SceneAnnotationButtonStyle(ink: words.primary))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(SceneHomeText.spoken(annotation))
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier(AccessibilityID.Scene.annotation(annotation.kind.entry.rawValue))
        } else {
            content
        }
    }

    /// The name is shown on every note but the figure's on the picture, and on every row of the list.
    private var showsName: Bool {
        style == .listRow || annotation.kind != .you
    }

    @ViewBuilder
    private var content: some View {
        switch style {
        case .onPicture:
            oneLine
                .padding(.horizontal, SceneAnnotationLayout.paddingX)
                .padding(.vertical, SceneAnnotationLayout.paddingY)
                .frame(minHeight: NotebookMetrics.minimumHitTarget)
                .contentShape(.rect)
        case .listRow:
            ViewThatFits(in: .horizontal) {
                oneLine
                stacked
            }
            .padding(.horizontal, SceneAnnotationLayout.paddingX)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: NotebookMetrics.minimumHitTarget, alignment: .leading)
            .contentShape(.rect)
        }
    }

    /// "Energy · Clear until 2:39 PM" on one line; the separator is the catalog's (`scene.annotation.separator`).
    private var oneLine: some View {
        HStack(spacing: 0) {
            if showsName {
                Text(SceneHomeText.name(annotation.kind))
                    .notebookText(.sceneNoteName, ink: words.secondary)
                Text("scene.annotation.separator")
                    .notebookText(.sceneNoteName, ink: words.secondary)
            }
            SceneHomeText.value(annotation.value)
                .notebookText(.sceneNoteValue, ink: words.primary)
        }
        .lineLimit(1)
        .fixedSize()
    }

    /// The name over the value, each wrapping (the list at a large text size).
    private var stacked: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(SceneHomeText.name(annotation.kind))
                .notebookText(.sceneNoteName, ink: words.secondary)
                .fixedSize(horizontal: false, vertical: true)
            SceneHomeText.value(annotation.value)
                .notebookText(.sceneNoteValue, ink: words.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A faint wash under a press; the label is drawn in its own inks.
private struct SceneAnnotationButtonStyle: ButtonStyle {
    let ink: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                RoundedRectangle(cornerRadius: 10)
                    .fill(configuration.isPressed ? ink.opacity(0.1) : Color.clear)
            }
    }
}

/// The leader that ties a note to what it names (notes v3.1): a 1 pt line, 16 pt long, round caps, in the note's ink at half opacity,
/// with a dot of 2.2 pt radius (0.72 opacity) at the end that touches the thing. Drawn in the picture's own coordinates; no hit test,
/// hidden from VoiceOver (the note says it all).
struct SceneLeaderView: View {
    let leader: SceneAnnotationLayout.Leader
    let ink: Color

    var body: some View {
        ZStack(alignment: .topLeading) {
            Path { path in
                path.move(to: leader.touch)
                path.addLine(to: leader.tail)
            }
            .stroke(ink.opacity(0.5), style: StrokeStyle(lineWidth: 1, lineCap: .round))
            Circle()
                .fill(ink.opacity(0.72))
                .frame(width: 4.4, height: 4.4)
                .position(x: leader.touch.x, y: leader.touch.y)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
