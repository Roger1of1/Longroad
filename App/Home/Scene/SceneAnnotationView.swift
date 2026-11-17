import AppPresentation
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

    static func name(_ kind: SceneHomeWords.Annotation.Kind) -> LocalizedStringKey {
        switch kind {
        case .energy: "scene.annotation.energy"
        case .you: "scene.annotation.you"
        case .recovery: "scene.annotation.recovery"
        case .road: "scene.annotation.road"
        }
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
            return Text("scene.annotation.road.value \(percent)")
        }
    }

    static func recoveryKey(_ recovery: SceneHomeWords.Recovery) -> LocalizedStringKey {
        switch recovery {
        case .fullyRecovered: "scene.annotation.recovery.flat"
        case .steady: "scene.annotation.recovery.gentle"
        case .strained: "scene.annotation.recovery.uphill"
        case .underStrain: "scene.annotation.recovery.steep"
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
struct SceneAnnotationView: View {
    let annotation: SceneHomeWords.Annotation
    let words: SceneInk.Words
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

    private var content: some View {
        HStack(spacing: 0) {
            if annotation.kind != .you {
                Text(SceneHomeText.name(annotation.kind))
                    .notebookText(.sceneNoteName, ink: words.secondary)
                Text(verbatim: "\u{2009}\u{B7}\u{2009}")
                    .notebookText(.sceneNoteName, ink: words.secondary)
            }
            SceneHomeText.value(annotation.value)
                .notebookText(.sceneNoteValue, ink: words.primary)
        }
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, SceneAnnotationLayout.paddingX)
        .padding(.vertical, SceneAnnotationLayout.paddingY)
        .frame(minHeight: NotebookMetrics.minimumHitTarget)
        .contentShape(.rect)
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
