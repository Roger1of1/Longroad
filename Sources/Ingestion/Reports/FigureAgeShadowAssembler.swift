import Foundation
import Insights
import ModelEngine
import VitalsCore

/// The figure's daily age of the cycle being settled, as a shadow record (`Insights.FigureAgeShadow`; design note
/// `docs/plans/2026-11-10-figure-daily-age-design.md` §10): the settlement's fresh engine output for today plus the stored outputs
/// of the days before it, read as mornings (`DailyFigureAge.mornings`) and run through rule A (`DailyFigureAge.today`, production
/// parameters). Pure, on the pure packages only, so it builds and is tested on Linux (`FigureAgeShadowAssemblerTests`); its caller
/// (`FigureAgeShadowLog`) reads the store and is macOS only.
///
/// The history is rebuilt from the stored outputs each morning, as Insights rebuilds its windows (`InsightsNightRows`): each
/// cycle's last `engineRun` (`DailyReportAssembler.latestOutputs`), keyed by its `dayIndex`, so it depends only on engine outputs
/// and their labels. Only days before today are read (a cycle settled after a later one, as in a backfill, never sees the later
/// day), at most `DailyFigureAge.lookbackDays` of them, which give today's outcome exactly.
public enum FigureAgeShadowAssembler {

    /// The cycles the settlement reads outputs for start at most this long before the settled cycle: the rule's look-back plus a
    /// week for the jitter of cycle starts and for gaps (a gap's placeholder rows take day indices but have no cycle). Outputs
    /// outside the look-back by index are dropped (`shadow`).
    public static let cycleLookback: TimeInterval = TimeInterval(DailyFigureAge.lookbackDays + 7) * 86_400

    /// The mornings for `output` (today): the outputs of `earlier` whose day index lies in the look-back before today's, one per
    /// day index (the cycle sorting first by ID when two share one), then today's.
    public static func mornings(output: DailyEngineOutput, earlier: [DailyEngineOutput]) -> [DailyFigureAge.Morning] {
        let first = output.dayIndex - DailyFigureAge.lookbackDays
        let history = earlier
            .filter { $0.dayIndex >= first && $0.dayIndex < output.dayIndex }
            .sorted { ($0.dayIndex, $0.cycleID.rawValue) < ($1.dayIndex, $1.cycleID.rawValue) }
        return DailyFigureAge.mornings((history + [output]).map(DailyFigureAge.Night.init(output:)))
    }

    /// The record for the settled cycle, or nil when today has no level (no night or sleep reading and no override).
    /// `backfilled`: the week strip's backfill writes it after the fact (`FigureAgeShadow.backfilled`).
    public static func shadow(
        output: DailyEngineOutput, earlier: [DailyEngineOutput], day: LocalDay, recordedAt: Date, settlementKind: SettlementKind,
        engineVersion: String = ModelEngine.version, backfilled: Bool = false
    ) -> FigureAgeShadow? {
        guard let outcome = DailyFigureAge.today(mornings(output: output, earlier: earlier)), outcome.day == output.dayIndex else {
            return nil
        }
        return FigureAgeShadow(
            outcome: outcome, cycleID: output.cycleID, day: day, recordedAt: recordedAt, settlementKind: settlementKind,
            engineVersion: engineVersion, backfilled: backfilled
        )
    }

    // MARK: - The week strip's backfill (phase 2)

    /// How many settled cycles the week strip shows and the backfill looks at: the last seven mornings.
    public static let backfillCycles = 7

    /// The cycles the week strip's backfill records (phase 2, 11 November 2026; `FigureAgeShadowLog.backfill`): of the last `limit`
    /// settled cycles (`settled`, oldest first, each once), those without a record, oldest first. A cycle that has one is never
    /// touched, and nothing older than the last `limit` is ever recorded after the fact.
    public static func cyclesToBackfill(settled: [CycleID], recorded: Set<CycleID>, limit: Int = backfillCycles) -> [CycleID] {
        var seen: Set<CycleID> = []
        let unique = settled.filter { seen.insert($0).inserted }
        return unique.suffix(max(0, limit)).filter { !recorded.contains($0) }
    }
}
