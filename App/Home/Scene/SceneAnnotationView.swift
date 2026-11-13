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

    static func note(_ note: SceneHomeWords.Annotation.Note) -> Text {
        switch note {
        case .focusLeft(let seconds):
            guard let parts = DurationParts.make(countdown: seconds) else { return Text("scene.annotation.energy.light") }
            let duration: Text = ReadoutText.duration(parts)
            return Text("scene.annotation.energy.focus \(duration)")
        case .lightWork:
            return Text("scene.annotation.energy.light")
        case .restOrEasy:
            return Text("scene.annotation.energy.rest")
        case .milliseconds(let ms, let band):
            switch band {
            case .within?: return Text("scene.annotation.recovery.within \(ms)")
            case .below?: return Text("scene.annotation.recovery.below \(ms)")
            case .above?: return Text("scene.annotation.recovery.above \(ms)")
            case nil: return Text("scene.annotation.recovery.plain \(ms)")
            }
        case .steps(let steps):
            return Text("scene.annotation.road.steps \(steps, format: .number)")
        }
    }

    /// What VoiceOver says: "Energy: Clear until 2:39 PM".
    static func spoken(_ annotation: SceneHomeWords.Annotation) -> Text {
        let name: Text = Text(name(annotation.kind))
        let value: Text = value(annotation.value)
        return Text("scene.annotation.a11y \(name) \(value)")
    }
}

/// One annotation on the picture: a small-caps name with a small chevron, the value in medium weight and, under it, a note, in the
/// ink of its zone. A button that opens its entry's page (`AccessibilityID.Scene.annotation`), 44 pt at the least in height. Which
/// way it reads (`alignment`), whether it has its note and whether its value wraps narrow is the placement's (`SceneAnnotationLayout`);
/// the same view, drawn in each shape, is what the page measures to place them.
struct SceneAnnotationView: View {
    let annotation: SceneHomeWords.Annotation
    let words: SceneInk.Words
    let alignment: SceneAnnotationLayout.Alignment
    var showsNote: Bool = true
    /// The width the value wraps at (narrow); nil: its own.
    var wrapsAt: CGFloat? = nil
    /// The button's action; nil: the view is only measured or drawn (no button).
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

    private var textAlignment: HorizontalAlignment { alignment == .trailing ? .trailing : .leading }

    private var content: some View {
        VStack(alignment: textAlignment, spacing: 1) {
            HStack(spacing: 4) {
                Text(SceneHomeText.name(annotation.kind))
                    .notebookText(.marginLabel, ink: words.secondary)
                    .textCase(.lowercase)
                MarkImage(.chevron)
                    .frame(width: 10, height: 10)
                    .foregroundStyle(words.secondary)
                    .opacity(0.8)
            }
            SceneHomeText.value(annotation.value)
                .notebookText(.entrySentence, ink: words.primary)
                .multilineTextAlignment(alignment == .trailing ? .trailing : .leading)
                .frame(maxWidth: wrapsAt, alignment: alignment == .trailing ? .trailing : .leading)
                .fixedSize(horizontal: wrapsAt == nil, vertical: true)
            if showsNote, let note = annotation.note {
                SceneHomeText.note(note)
                    .notebookText(.secondary, ink: words.secondary)
                    .multilineTextAlignment(alignment == .trailing ? .trailing : .leading)
                    .fixedSize(horizontal: wrapsAt == nil, vertical: true)
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 6)
        .frame(minHeight: NotebookMetrics.minimumHitTarget, alignment: .center)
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
