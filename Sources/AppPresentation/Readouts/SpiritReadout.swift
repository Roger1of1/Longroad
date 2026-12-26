import Foundation
import SceneEngine

/// The Energy readout (LP4 Step C, SceneEngine 3.11.0, 10 November 2026; LP4-D7: a fifth Home entry after the weather, and its
/// detail page). Pure: it reads only the reading the figure draws now (`SceneTimelineBuilder.parameters(at:snapshot:)
/// .spiritReading`), as the slope and weather readouts read the drawn snapshot, so the words never disagree with the picture.
///
/// - **Reported**: the person's energy answer, valid until its end (3 hours, cut by a recorded sleep and the 04:00 scene day).
/// - **Estimated**: no answer is valid, so the figure follows the body's prediction from the same forecast as the sky (LP4-D10 as
///   changed on 30 October 2026); text must say "estimated". `lastAnswerAt` is the expired answer's time when there was one today.
/// - **Unknown**: neither an answer nor an estimate (no forecast: no sleep record this morning). Never called "steady", although
///   the figure draws the Steady vector (LP4-D6).
/// - **Waiting**: no snapshot to read (first run, locked), a line-art frame (`SpiritReading.notAssessed`), or a snapshot without a reading (composed before 3.11.0 or
///   under the `.morningTier` rollback): the readout says "Not yet" rather than guess from the figure.
///
/// `heldBack`: on a strain day (acute yellow or red) the person is drawn at a lower band than the answer or the estimate
/// (`SceneConstants.Scene.CurrentEnergy.strainCeiling`, plan row R3). The words keep what was said (`ownBand`): to somebody who has just
/// answered "very high", "Medium" was somebody else's word (26 December 2026). What the picture does with it stands behind "See the numbers".
public struct SpiritReadout: Sendable, Equatable {

    public enum Source: Sendable, Equatable {
        /// The answer to "How do you feel?": its value 1–5 and when it was given.
        case reported(value: Int?, observedAt: Date?)
        /// The body's prediction; `lastAnswerAt` is today's expired answer, if any.
        case estimated(lastAnswerAt: Date?)
    }

    public enum State: Sendable, Equatable {
        case reading(SpiritReadout)
        /// Neither a valid answer nor an estimate; `lastAnswerAt` is today's expired answer, if any.
        case unknown(lastAnswerAt: Date?)
        case waiting
    }

    /// The band the figure draws.
    public let band: SpiritBand
    public let source: Source
    /// When the drawn reading next ends (an answer's end, the estimate's next change, the scene day's end); nil when unknown.
    public let until: Date?
    /// The strain-day ceiling lowered the band (`SpiritReading.uncappedBand`).
    public let heldBack: Bool

    /// The band of the answer or the estimate itself. The ceiling is medium, so whatever it lowered was high.
    public var ownBand: SpiritBand { heldBack ? .high : band }

    public init(band: SpiritBand, source: Source, until: Date?, heldBack: Bool) {
        self.band = band
        self.source = source
        self.until = until
        self.heldBack = heldBack
    }

    /// `snapshot` is the one the picture draws (nil while locked or before the first snapshot).
    public static func make(snapshot: SceneSnapshot?, at now: Date) -> State {
        guard let snapshot else { return .waiting }
        guard let reading = SceneTimelineBuilder.parameters(at: now, snapshot: snapshot).spiritReading else { return .waiting }
        return make(reading: reading)
    }

    /// The state for one drawn reading (`make(snapshot:at:)`; table-tested).
    public static func make(reading: SpiritReading) -> State {
        switch reading.source {
        case .reported:
            guard let band = reading.band else { return .unknown(lastAnswerAt: nil) }
            return .reading(SpiritReadout(
                band: band, source: .reported(value: reading.value, observedAt: reading.observedAt), until: reading.expiresAt,
                heldBack: reading.uncappedBand != nil
            ))
        case .predicted:
            guard let band = reading.band else { return .unknown(lastAnswerAt: reading.lastReportAt) }
            return .reading(SpiritReadout(
                band: band, source: .estimated(lastAnswerAt: reading.lastReportAt), until: reading.expiresAt,
                heldBack: reading.uncappedBand != nil
            ))
        case .unknown:
            if reading.noReport == .notAssessed { return .waiting }
            return .unknown(lastAnswerAt: reading.lastReportAt)
        }
    }
}
