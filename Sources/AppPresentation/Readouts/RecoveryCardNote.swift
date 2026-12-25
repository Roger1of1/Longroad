import SceneEngine

/// The line under recovery's word on its card in Details (D-UI-25, 25 December 2026). Last night and the last seven nights are two
/// different times, and on some mornings they point different ways: an old man on a flat road. Then the line says so, because the
/// card stands right under "Last night" and nothing else would explain it. Otherwise it says where the week stands against the usual.
/// Pure.
public enum RecoveryCardNote: Sendable, Equatable {
    /// "Above your usual", "Inside your usual", "Below your usual".
    case band(SlopeReadout.BandWord)
    /// "Last night was rough. Your week is still good." (or "... still normal.")
    case roughNight(weekIsGood: Bool)
    /// "Last night was good. Your week is still low."
    case goodNight

    /// `person`: how he looks today and why. Only a reason from the night itself speaks of last night: yesterday's movement, a few hard
    /// nights, travel or feeling unwell do not. Nil where the average and the word disagree (the slope waits for a clear shift, or a
    /// high sleeping heart rate sets it, `SlopeReadout.Conclusion`): "Very low. Inside your usual" needs the page's sentence.
    public static func make(_ reading: SlopeReadout, person: FigureAgeReadout.State) -> RecoveryCardNote? {
        if case .reading(let today) = person, isAboutTheNight(today) {
            switch (today.level, reading.slope) {
            case (.old, .go): return .roughNight(weekIsGood: true)
            case (.old, .steady): return .roughNight(weekIsGood: false)
            case (.child, .care), (.child, .recover): return .goodNight
            default: break
            }
        }
        switch (reading.slope, reading.bandWord) {
        case (.go, .above?), (.steady, .within?), (.care, .below?), (.recover, .below?): return reading.bandWord.map(RecoveryCardNote.band)
        default: return nil
        }
    }

    private static func isAboutTheNight(_ person: FigureAgeReadout) -> Bool {
        switch person.shownReason {
        case .nightHeart, .sleepLength, .lateBedtime: true
        case .movement, .strain, .travel, .unwell, .usual: false
        }
    }
}
