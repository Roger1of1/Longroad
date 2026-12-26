import Foundation
import Insights
import SceneEngine
import VitalsCore

/// The page behind the road (`docs/plans/2026-12-25-coast-and-pages.md`, 4.2, Recovery; since the evening of 25 December 2026 without a number
/// before "See the numbers"). Pure.
public enum RecoveryPage {

    /// `percent`: how far the last nights stand from the usual (`ReadinessSummary.percentOffUsual`); `call`: what Home asks of the day.
    public static func answer(slope: SlopeReadout.State, percent: Int?, call: DayCall) -> PageAnswer {
        switch slope {
        case .reading(let reading):
            PageAnswer(headline: headline(reading.tier), line: line(reading, percent: percent), advice: advice(reading.tier, call: call))
        case .waiting(let wait):
            waiting(wait)
        }
    }

    /// The four answers. The road's own words (`SceneAnswer.hill`) end with them.
    public static func headline(_ tier: StatusTier) -> CatalogLine {
        switch tier {
        case .go: CatalogLine("detail.slope.answer.good")
        case .steady: CatalogLine("detail.slope.answer.normal")
        case .care: CatalogLine("detail.slope.answer.low")
        case .recover: CatalogLine("detail.slope.answer.veryLow")
        }
    }

    // MARK: Against what

    /// Where the week stands beside the usual, as far as it bears the headline out. The road can be held for some days, or stand very steep
    /// because the heart ran fast at night, whatever the week's average is (`SlopeReadout.Conclusion`).
    private enum Standing {
        case above, about, below, farBelow
        /// Very steep, and the week itself is not below: the sleeping heart rate.
        case fastHeart
        /// The week says something else than the road.
        case held
    }

    private static func standing(_ reading: SlopeReadout, percent: Int?) -> Standing {
        let isAbove: Bool = isBeyond(.above, reading, percent)
        let isBelow: Bool = isBeyond(.below, reading, percent)
        switch reading.tier {
        case .go where isAbove: return .above
        case .steady where !isAbove && !isBelow && reading.bandWord != nil: return .about
        case .care where isBelow: return .below
        case .recover: return reading.bandWord == .below ? .farBelow : .fastHeart
        case .go, .steady, .care: return .held
        }
    }

    /// The week beside the usual in words; where it does not bear the headline out, what does, or simply what is read.
    private static func line(_ reading: SlopeReadout, percent: Int?) -> CatalogLine {
        let nights: CatalogLine.Value = .count(InsightsConstants.Series.rolling7Days)
        return switch standing(reading, percent: percent) {
        case .above: CatalogLine("detail.slope.line.good \(CatalogLine.number)", nights)
        case .about: CatalogLine("detail.slope.line.normal \(CatalogLine.number)", nights)
        case .below: CatalogLine("detail.slope.line.low \(CatalogLine.number)", nights)
        case .farBelow: CatalogLine("detail.slope.line.veryLow \(CatalogLine.number)", nights)
        case .fastHeart: CatalogLine("detail.slope.line.heartRate")
        case .held: CatalogLine("detail.slope.line.nights \(CatalogLine.number)", nights)
        }
    }

    /// The same on its card in Details, in a few words ("Less rested than usual"): the card's name says which nights. Nil where the week does
    /// not bear the word out; the page has the room to say why.
    public static func cardLine(_ reading: SlopeReadout, percent: Int?) -> CatalogLine? {
        switch standing(reading, percent: percent) {
        case .above: CatalogLine("home.notebook.recovery.line.good")
        case .about: CatalogLine("home.notebook.recovery.line.normal")
        case .below: CatalogLine("home.notebook.recovery.line.low")
        case .farBelow: CatalogLine("home.notebook.recovery.line.veryLow")
        case .fastHeart, .held: nil
        }
    }

    /// The week stands on that side of the usual: out of the usual range, or by as much as every sentence about it takes for a difference
    /// (`ReadinessSummary.leastPercentOffUsual`). Inside the range a normal road needs no more than that: it is about the usual.
    private static func isBeyond(_ side: SlopeReadout.BandWord, _ reading: SlopeReadout, _ percent: Int?) -> Bool {
        if reading.bandWord == side { return true }
        guard reading.tier != .steady, let percent else { return false }
        let least: Int = ReadinessSummary.leastPercentOffUsual
        return side == .above ? percent >= least : percent <= -least
    }

    /// The same in per cent, behind "See the numbers": "12% below"; "About the same" within the difference every sentence takes for none.
    public static func againstUsual(percent: Int) -> CatalogLine {
        guard abs(percent) >= ReadinessSummary.leastPercentOffUsual else { return CatalogLine("detail.slope.against.usual") }
        let key: String = percent < 0
            ? "detail.slope.against.below \(CatalogLine.number)" : "detail.slope.against.above \(CatalogLine.number)"
        return CatalogLine(key, .count(abs(percent)))
    }

    // MARK: What to do

    /// Low and very low have advice of their own, and it is an easy day whatever else the day asks for; only the person's own mark says it
    /// in its own words.
    private static func advice(_ tier: StatusTier, call: DayCall) -> CatalogLine {
        switch tier {
        case .go: call.sentence ?? CatalogLine("detail.advice.goodDay")
        case .steady: call.sentence ?? CatalogLine("detail.slope.action.steady")
        case .care: call == .easy(.unwell) ? CatalogLine("detail.advice.unwell") : CatalogLine("detail.slope.action.care")
        case .recover: call == .easy(.unwell) ? CatalogLine("detail.advice.unwell") : CatalogLine("detail.slope.action.recover")
        }
    }

    // MARK: No reading

    private static func waiting(_ wait: SlopeReadout.Wait) -> PageAnswer {
        switch wait.kind {
        case .waiting:
            return PageAnswer(
                headline: CatalogLine("detail.slope.answer.waiting"), line: CatalogLine("detail.slope.wait.lead.lastNight"),
                advice: CatalogLine("detail.advice.comes")
            )
        case .learning:
            return PageAnswer(
                headline: CatalogLine("detail.slope.answer.learning"), line: CatalogLine("detail.slope.wait.lead.learning"),
                advice: CatalogLine("detail.advice.nights")
            )
        case .noReading:
            guard case .notAssessed(let reason) = wait else { return missing("detail.slope.answer.notEnough") }
            return switch reason {
            case .travelNotAssessed:
                PageAnswer(
                    headline: CatalogLine("detail.slope.answer.travel"), line: CatalogLine("detail.slope.wait.lead.travel"),
                    advice: CatalogLine("detail.advice.settle")
                )
            case .weekWindowThin: missing("detail.slope.answer.thinWeek", lead: "detail.slope.wait.lead.thinWeek")
            case .unscorable: missing("detail.slope.answer.unscorable")
            case .stale: missing("detail.slope.answer.stale")
            case .awaitingScore, .noSleepRecord, .bandNotEstablished, .watchWearLow, .appleDataUnavailable, .bodyAgeCalibrating:
                missing("detail.slope.answer.notEnough")
            }
        }
    }

    /// The headline names what is missing, not that a reading is: "No recovery reading today" told the first people who read it nothing
    /// (25 December 2026). Under it, until when the road is dashed; and what fills it is always a night with the watch.
    private static func missing(_ headline: String, lead: String = "detail.slope.wait.lead.nextNight") -> PageAnswer {
        PageAnswer(headline: CatalogLine(headline), line: CatalogLine(lead), advice: CatalogLine("detail.advice.wear"))
    }

    /// Why there is no reading today, in a few words: the second line of its card in Details.
    public static func why(_ reason: HazeReason) -> CatalogLine {
        switch reason {
        case .unscorable: CatalogLine("home.slope.reason.unscorable")
        case .travelNotAssessed: CatalogLine("home.slope.reason.travel")
        case .weekWindowThin: CatalogLine("home.slope.reason.thinWeek")
        case .stale: CatalogLine("home.slope.reason.stale")
        case .awaitingScore, .noSleepRecord, .bandNotEstablished, .watchWearLow, .appleDataUnavailable, .bodyAgeCalibrating:
            CatalogLine("home.slope.reason.other")
        }
    }
}
