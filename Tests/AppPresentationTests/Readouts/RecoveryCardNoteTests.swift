import Insights
import SceneEngine
import Testing
import VitalsCore
@testable import AppPresentation

/// The recovery card's second line in Details: a rough night in a normal week is said as such, everything else is the place of the
/// week against the usual, and a word and a place that disagree say nothing.
@Suite("Readouts: the recovery card's second line")
struct RecoveryCardNoteTests {

    private static func week(_ tier: StatusTier, _ band: SlopeReadout.BandWord?) -> SlopeReadout {
        SlopeReadout(tier: tier, milliseconds: 46, usualRange: 41...55, bandWord: band, isSDNN: false)
    }

    private static func person(_ level: FigureAgeLevel, _ reason: DailyFigureAge.Reason) -> FigureAgeReadout.State {
        .reading(FigureAgeReadout(level: level, reason: reason))
    }

    @Test("Old after a rough night, with the week still good or normal: the line says both", arguments: [
        DailyFigureAge.Reason.nightHeart, .sleepLength, .lateBedtime,
    ])
    func roughNight(reason: DailyFigureAge.Reason) {
        let old = Self.person(.old, reason)
        #expect(RecoveryCardNote.make(Self.week(.steady, .within), person: old) == .roughNight(weekIsGood: false))
        #expect(RecoveryCardNote.make(Self.week(.go, .above), person: old) == .roughNight(weekIsGood: true))
        #expect(RecoveryCardNote.make(Self.week(.care, .below), person: old) == .band(.below), "both point the same way: nothing to explain")
    }

    @Test("A kid after a good night, with the week still low or very low: the line says both")
    func goodNight() {
        let kid = Self.person(.child, .sleepLength)
        #expect(RecoveryCardNote.make(Self.week(.care, .below), person: kid) == .goodNight)
        #expect(RecoveryCardNote.make(Self.week(.recover, .within), person: kid) == .goodNight)
        #expect(RecoveryCardNote.make(Self.week(.go, .above), person: kid) == .band(.above))
    }

    @Test("Old for another reason than the night, or no morning record: last night is not mentioned", arguments: [
        DailyFigureAge.Reason.movement, .strain, .unwell, .usual,
    ])
    func otherReasons(reason: DailyFigureAge.Reason) {
        #expect(RecoveryCardNote.make(Self.week(.steady, .within), person: Self.person(.old, reason)) == .band(.within))
        #expect(RecoveryCardNote.make(Self.week(.steady, .within), person: .waiting) == .band(.within))
    }

    @Test("A word and a place that disagree say nothing: the page explains the waiting slope and the high sleeping heart rate")
    func disagreement() {
        let usual = Self.person(.middle, .usual)
        for (tier, band) in [
            (StatusTier.go, SlopeReadout.BandWord.within), (.care, .within), (.steady, .above), (.steady, .below), (.recover, .within),
            (.recover, .above),
        ] {
            #expect(RecoveryCardNote.make(Self.week(tier, band), person: usual) == nil, "\(tier) \(band)")
        }
        #expect(RecoveryCardNote.make(Self.week(.recover, .below), person: usual) == .band(.below))
        #expect(RecoveryCardNote.make(Self.week(.steady, nil), person: usual) == nil)
    }
}
