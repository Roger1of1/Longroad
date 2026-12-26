import ActionEngine
import AppPresentation
import Foundation
import Insights
import Testing
import VitalsCore

/// The walk in the day's sentence, as the Steps page needs it (D-UI-25 and D-UI-28, 25 December 2026).
struct SceneDayAdviceTests {

    /// Today's steps so far and where they are heading by bedtime, as the Steps page has them.
    private static func today(_ steps: Int, heading: Int?) -> RoadReadout.State {
        .reading(RoadReadout(position: 0.4, steps: steps, heading: heading))
    }

    @Test("Only the sentences that keep yesterday's walk up are read as that, in either language", arguments: CopyLanguage.allCases)
    func keepsUpTheWalk(language: CopyLanguage) throws {
        let walks = try #require(ActionConstants.Copy.consolidation[.walk])
        #expect(!walks.isEmpty)
        for sentence in walks {
            #expect(SceneDayAdvice.keepsUpTheWalk(sentence.text(language)), "\(sentence.text(language))")
        }
        for (action, sentences) in ActionConstants.Copy.consolidation where action != .walk {
            for sentence in sentences {
                #expect(!SceneDayAdvice.keepsUpTheWalk(sentence.text(language)), "\(sentence.text(language))")
            }
        }
        let walk = try #require(ActionCopy.render(.walk, parameters: ActionParameters(walkMinutes: 25), variant: 0, language: language))
        for sentence in [walk, "", "Last night isn't in yet"] {
            #expect(!SceneDayAdvice.keepsUpTheWalk(sentence), "\(sentence)")
        }
    }

    // MARK: The steps with the walk in them

    /// Until later on 25 December 2026 the sum was always a typical day's, and only where that day had given the walk its length: a
    /// sentence about today that did not count today's steps.
    @Test("What a walk makes of today: the steps by bedtime, as the Steps page gives them, and 100 for each minute", arguments: [
        // The sample's day: 2,610 so far, about 5,800 by bedtime.
        (2_610, 5_800, 25.0, 8_300),
        // 6 PM on a long day. A typical day of 5,800 would have said 8,300: fewer than there are already.
        (9_400, 10_000, 25, 12_500),
        // A quiet day heads for less than a typical one, and the walk is counted from there.
        (900, 3_100, 45, 7_600),
        // The pace leads no further than the steps so far, which are then the day's own number.
        (9_120, 9_120, 15, 10_600),
        // The first months' walk is as long for everyone; its sum is today's all the same.
        (1_400, 4_000, Double(ActionConstants.Parameters.walkColdStartMinutes), 4_000 + 100 * ActionConstants.Parameters.walkColdStartMinutes),
    ])
    func withAPace(steps: Int, heading: Int, minutes: Double, total: Int) {
        let road: RoadReadout.State = Self.today(steps, heading: heading)
        #expect(SceneDayAdvice.stepsWithWalk(minutes: minutes, road: road, typicalSteps: 5_800) == total)
        #expect(SceneDayAdvice.stepsWithWalk(minutes: minutes, road: road, typicalSteps: nil) == total, "a typical day is not asked for")
    }

    @Test("Without a number for bedtime the typical day stands in, never with fewer steps than there are; without either, nothing is said")
    func withoutAPace() {
        func total(_ road: RoadReadout.State, typical: Double?) -> Int? {
            SceneDayAdvice.stepsWithWalk(minutes: 25, road: road, typicalSteps: typical)
        }
        #expect(total(.waiting, typical: 5_640) == 8_100, "no steps today yet")
        #expect(total(Self.today(520, heading: nil), typical: 5_640) == 8_100, "no usual bedtime")
        #expect(total(Self.today(9_400, heading: nil), typical: 5_800) == 11_900, "late at night")
        #expect(total(.waiting, typical: nil) == nil)
        #expect(total(Self.today(520, heading: nil), typical: nil) == nil, "520 so far is no day's number")
        #expect(SceneDayAdvice.stepsWithWalk(minutes: .nan, road: Self.today(2_610, heading: 5_800), typicalSteps: nil) == nil)
    }
}
