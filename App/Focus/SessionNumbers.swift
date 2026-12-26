import AppPresentation
import FocusSession
import SwiftUI

/// What the row "See the numbers" on the sheet a focus session ends with holds (25 December 2026, D-UI-28): one sentence that says what the numbers
/// are, then `SessionEndFacts` as the pages' own rows (`DetailRows`), a name and its value in words.
///
/// Until then these were two or three columns that opened the sheet ("Heart rate +6 bpm, Over your usual", "After walks ≤ 5 min"). A column is 90 pt
/// wide on the smallest phone: too narrow for "5 min or less" and "Higher than what's normal for you", which is why it had signs and clipped words.
struct SessionNumbers: View {
    let items: [SessionEndFacts.Item]

    @Environment(\.copyLanguage) private var language

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            FoldMethod(Text("focus.endSheet.how"))
            DetailRows(rows: items.map { row($0) })
        }
        .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.Focus.endNumbers))
    }

    private func row(_ item: SessionEndFacts.Item) -> DetailRowItem {
        switch item {
        case .seated(let minutes, let stretches):
            DetailRowItem(
                label: Text("focus.endSheet.fact.seated"), value: length(minutes),
                note: stretches == 1 ? Text("focus.endSheet.oneStretch") : Text("focus.endSheet.stretches \(stretches)")
            )
        case .heartRate(let delta, let relation):
            DetailRowItem(
                label: Text("focus.endSheet.fact.heartRate"),
                value: Text(delta, format: .number.sign(strategy: .always(includingZero: false))), isNumeric: true,
                unit: Text("focus.endSheet.unit.bpm"), note: Self.note(for: relation)
            )
        case .afterWalks(let status):
            DetailRowItem(label: Text("focus.endSheet.fact.afterWalks"), value: value(for: status))
        case .session(let minutes, let ending):
            DetailRowItem(label: Text("focus.endSheet.fact.session"), value: length(minutes), note: Self.note(for: ending))
        }
    }

    /// Written as the sheet's sentence writes it.
    private func length(_ minutes: Int) -> Text {
        Text(verbatim: FocusCostCalculator.length(minutes: minutes, language: language))
    }

    private static func note(for relation: SessionEndFacts.HeartRateRelation) -> Text {
        switch relation {
        case .above: Text("focus.endSheet.overUsual")
        case .about: Text("focus.endSheet.aboutUsual")
        }
    }

    private func value(for status: SessionEndFacts.AfterWalks) -> Text {
        switch status {
        case .recovered(let minutes, let isAtMost):
            isAtMost ? Text("focus.endSheet.minutes.atMost \(minutes)") : length(minutes)
        case .slow(let minutes): Text("focus.endSheet.minutes.atLeast \(minutes)")
        case .noWalkYet: Text("focus.endSheet.noWalkYet")
        case .walkNotFinished: Text("focus.endSheet.walkNotFinished")
        case .tooSoonToTell: Text("focus.endSheet.tooSoon")
        }
    }

    private static func note(for ending: SessionEndFacts.SessionEnding) -> Text {
        switch ending {
        case .onItsOwn: Text("focus.endSheet.wrappedUp")
        case .timeLimit: Text("focus.endSheet.timeLimit")
        case .byYou: Text("focus.endSheet.endedByYou")
        }
    }
}
