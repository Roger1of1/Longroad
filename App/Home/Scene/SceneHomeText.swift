import AppPresentation
import SceneEngine
import SwiftUI
import VitalsCore

/// The words of the scene Home's notes (`SceneHomeWords`) as text: each note's name and value. Since 1 December 2026 the scene
/// Home draws no notes (Roger: they covered the figure and were of no use; D-UI-23), and their views, leaders and list went with
/// them (`SceneAnnotationView`, `SceneLeaderView`). The onboarding tour's example still shows two notes in these words
/// (`TourExampleNotes`).
enum SceneHomeText {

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
}
