import Foundation
import VitalsCore

/// 一次合成的快照（规格 10.6「刷新」：条目预先算好）：基参数 + 当日天气时刻表 + 会话姿态时刻表 + 晚间条目 + 年龄行收回时刻。
/// 主 app 进程写、widget 进程读（Task 10 `SceneSnapshotRecord`），两边都用 `SceneTimelineBuilder` 展开成条目。
///
/// 3.3.0（阶段 4b Task 16）：加 `eveningSubtitle`——20:00 晚间条目起的字幕行（动作引擎的 B / C 晚间动作、A / D / E 的 20:00 清空）。
/// 解码手写：旧快照（3.2.0 及之前，没有这个键）解出 nil，展开与 3.2.0 逐位相同；编码仍是合成的（nil 不写键），新旧同形。
///
/// 3.9.0 (30 October 2026, `docs/research/2026-10-30-update-latency.md`): `basePostureTimeline`, the base posture's own changes over
/// the rest of the snapshot's day (`BasePostureSchedule`), so the widget and the app change the pose on time with no refresh.
/// Absent in older snapshots and nil (not written) whenever the posture holds: the expansion is then bitwise as 3.8.0.
///
/// 31 October 2026 (LP4 Step C evidence; no version bump): `currentEnergyInputs`, the current-energy reading's inputs as composed.
/// Nothing in the expansion reads them (`SceneTimelineBuilder`), so every snapshot draws and expands as before; under today's
/// `.morningTier` policy they are the shadow: the check-in's exposure takes the reading from them at the check-in's opening
/// (`spiritReading(at:)`). Absent in older snapshots (nil).
///
/// 3.11.0 (LP4 Step C): when `base.spiritReading` is set (production, `.currentEnergy`), the expansion draws the spirit from these
/// inputs at every entry (`CurrentEnergyInputs.drawnReading(at:)`, with the strain-day `ceiling`), so they are the snapshot's spirit
/// timeline (LP4 addendum, deviation 4). The encoding is unchanged apart from the new optional keys (`spiritReading`, `ceiling`).
///
/// 3.13.0 (the action pruning, `docs/research/2026-11-14-action-pruning.md` section 10): `recoveringUntil`, when the base's
/// `recovering` ends (E(t) at or below the resting threshold), so the expansion turns it off on time with no refresh. Absent in
/// older snapshots and nil (not written) whenever the base is not recovering or stays so past the window.
///
/// 3.15.0 (D-UI-25): `eveningAdvice`, what `eveningSubtitle` asks for, as `base.advice` is what `base.subtitle` asks for;
/// `figureAgeSetAt`, when the settlement that gave him today's age recorded it, so that a morning's words can end on time; and
/// `lastNightUntil`, until when the settled night is last night. Absent in older snapshots and nil (not written) without an evening
/// line of advice, without a recorded age, and where the picture is not of a settled night.
public struct SceneSnapshot: Sendable, Equatable, Codable {
    /// `SceneComposer.compose` 在 `generatedAt` 的结果。
    public let base: SceneParameters
    public let generatedAt: Date
    /// 当日天气转换（Task 6 `WeatherForecaster.timeline`），按 `at` 升序；`base.sketch` 含 `emptySky` 时不生效（天空保持空白）。
    public let weatherTimeline: [WeatherTransition]
    /// 会话中的读 / 走交替段，非会话为空。
    public let postureTimeline: [PostureInterval]
    /// 20:00 晚间动作条目时刻（规格 10.6「20:00 晚间动作条目」；当地钟面 20:00）。When the words change once more the same day: before the
    /// first settled night that is 14:00 (`AppCore.SubtitleComposer.AwaitedNight`).
    public let eveningEntryAt: Date?
    /// 年龄行显示到何时（点小人后 3 秒收回）；nil = 不显示。
    public let ageLineUntil: Date?
    /// `eveningEntryAt` 起的字幕行（阶段 4b Task 16，规格 8.3「晚间动作由组件 timeline 在 20:00 再渲染一次」）：
    /// nil = 沿用 `base.subtitle`（旧快照、系统状态句在显示时、没有动作决定）；"" = 20:00 起清空；其余 = 20:00 起换成这句。
    public let eveningSubtitle: String?
    /// 3.9.0: where no session interval applies, the base posture from each interval's start (`[start, end)`, `positionDelta` 0,
    /// contiguous to the end of the snapshot's day; the last one holds past it): reading 10 minutes into sitting, resting from
    /// habitual bedtime − 30 minutes, reading again when E(t) falls to the resting threshold, computed at `generatedAt` for the
    /// recognized state as it is then (`BasePostureSchedule`). nil = the base posture holds (older snapshots, sessions, any state
    /// but sitting).
    public let basePostureTimeline: [PostureInterval]?
    /// The current-energy reading's inputs this snapshot was composed with (`CurrentEnergyInputs(inputs)`, under every spirit policy);
    /// nil = not recorded (older snapshots, fixtures). Not drawn under `.morningTier` (type doc).
    public let currentEnergyInputs: CurrentEnergyInputs?
    /// 3.13.0: the first whole minute at which the base's `recovering` ends (`BasePostureSchedule.recoveryEnd`, the instant E(t) of
    /// the last workout falls to the resting threshold), computed at `generatedAt`; the expansion draws `recovering` false from it.
    /// nil = the base's `recovering` holds over the expansion (older snapshots, no workout, a recovery past the window).
    public let recoveringUntil: Date?
    /// 3.15.0: what `eveningSubtitle` asks for (`DayAdvice`), read with it from `eveningEntryAt` on; nil when it asks for nothing or
    /// clears the line.
    public let eveningAdvice: DayAdvice?
    /// 3.15.0: when the record `base.figureAge` comes from was written (its `recordedAt`): the settlement that decided the
    /// day's age, whatever refreshes follow it. nil without a level, and in older snapshots. Nothing in the expansion reads it; the
    /// Home Screen widget says last night for the morning after it (`WidgetFacts.morningEnds`).
    public let figureAgeSetAt: Date?
    /// 3.15.0: until when the settled night this picture is of counts as last night (`AppCore.LastNight`: twenty hours after its main
    /// sleep ended). A picture composed later than that already says nothing of it; this is for whoever reads the night's own numbers
    /// beside the picture (Home's hours of sleep, `HomeReadoutsModel`), so that they fall silent together, without a refresh too. nil:
    /// no settled night, its main sleep is not on record, or an older snapshot. Nothing in the expansion reads it.
    public let lastNightUntil: Date?

    /// `eveningSubtitle` **不给缺省值**：逐字段复制快照的地方（WidgetCore 的年龄行两处）在编译期就必须带上它——给缺省会静默丢字段
    ///（阶段 4b 计划附录 B 第 2 条）。`basePostureTimeline` and `currentEnergyInputs` have a default (nil) so that the many fixtures
    /// need not change; copies of a snapshot go through `replacing(base:ageLineUntil:)`, which carries every field. So do
    /// `recoveringUntil` (3.13.0), `eveningAdvice`, `figureAgeSetAt` and `lastNightUntil` (3.15.0).
    public init(
        base: SceneParameters,
        generatedAt: Date,
        weatherTimeline: [WeatherTransition],
        postureTimeline: [PostureInterval],
        eveningEntryAt: Date?,
        ageLineUntil: Date?,
        eveningSubtitle: String?,
        basePostureTimeline: [PostureInterval]? = nil,
        currentEnergyInputs: CurrentEnergyInputs? = nil,
        recoveringUntil: Date? = nil,
        eveningAdvice: DayAdvice? = nil,
        figureAgeSetAt: Date? = nil,
        lastNightUntil: Date? = nil
    ) {
        self.base = base
        self.generatedAt = generatedAt
        self.weatherTimeline = weatherTimeline
        self.postureTimeline = postureTimeline
        self.eveningEntryAt = eveningEntryAt
        self.ageLineUntil = ageLineUntil
        self.eveningSubtitle = eveningSubtitle
        self.basePostureTimeline = basePostureTimeline
        self.currentEnergyInputs = currentEnergyInputs
        self.recoveringUntil = recoveringUntil
        self.eveningAdvice = eveningSubtitle?.isEmpty == false ? eveningAdvice : nil
        self.figureAgeSetAt = base.figureAge == nil ? nil : figureAgeSetAt
        self.lastNightUntil = lastNightUntil
    }

    /// This snapshot with another base and age-line end, every other field carried (the widget's age-line copies).
    public func replacing(base: SceneParameters, ageLineUntil: Date?) -> SceneSnapshot {
        SceneSnapshot(
            base: base, generatedAt: generatedAt, weatherTimeline: weatherTimeline, postureTimeline: postureTimeline,
            eveningEntryAt: eveningEntryAt, ageLineUntil: ageLineUntil, eveningSubtitle: eveningSubtitle,
            basePostureTimeline: basePostureTimeline, currentEnergyInputs: currentEnergyInputs, recoveringUntil: recoveringUntil,
            eveningAdvice: eveningAdvice, figureAgeSetAt: figureAgeSetAt, lastNightUntil: lastNightUntil
        )
    }

    /// The current-energy policy's reading at `date` from the inputs this snapshot was composed with (`CurrentEnergyInputs.reading(at:)`),
    /// before the strain-day ceiling (the drawn one is `SceneTimelineBuilder.parameters(at:snapshot:).spiritReading`), from nothing
    /// recorded after `generatedAt`. nil when the snapshot carries no inputs (older snapshots).
    public func spiritReading(at date: Date) -> SpiritReading? {
        currentEnergyInputs?.reading(at: date)
    }

    /// 手写解码：可选键一律 `decodeIfPresent`（旧快照没有 `eveningSubtitle`），其余键与合成的一致。
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        base = try container.decode(SceneParameters.self, forKey: .base)
        generatedAt = try container.decode(Date.self, forKey: .generatedAt)
        weatherTimeline = try container.decode([WeatherTransition].self, forKey: .weatherTimeline)
        postureTimeline = try container.decode([PostureInterval].self, forKey: .postureTimeline)
        eveningEntryAt = try container.decodeIfPresent(Date.self, forKey: .eveningEntryAt)
        ageLineUntil = try container.decodeIfPresent(Date.self, forKey: .ageLineUntil)
        eveningSubtitle = try container.decodeIfPresent(String.self, forKey: .eveningSubtitle)
        basePostureTimeline = try container.decodeIfPresent([PostureInterval].self, forKey: .basePostureTimeline)
        currentEnergyInputs = try container.decodeIfPresent(CurrentEnergyInputs.self, forKey: .currentEnergyInputs)
        recoveringUntil = try container.decodeIfPresent(Date.self, forKey: .recoveringUntil)
        eveningAdvice = try container.decodeIfPresent(DayAdvice.self, forKey: .eveningAdvice)
        figureAgeSetAt = try container.decodeIfPresent(Date.self, forKey: .figureAgeSetAt)
        lastNightUntil = try container.decodeIfPresent(Date.self, forKey: .lastNightUntil)
    }
}
