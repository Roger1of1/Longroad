import AppCore
import Experiment
import FocusSession
import Foundation
import Observation
import VitalsCore

/// 走动节奏表（设置 › Scene & Focus › Walk Rhythm；规格 10.5 节奏表「可在设置页改」；阶段 6 Task 7 把旧页里的逻辑迁来）。
///
/// 按今晨坡度四格（平 → 陡，与规格 10.5 表同序），每格读段与走动段各一个步进器：
/// - 显示值 = 本人的覆盖，没有就用这一档的默认（`PersonalRhythm.resolve`）：规格默认表，个人比较已定案的因子换成赢家。It is the
///   rhythm a session of such a day gets, and the one Home's focus button names (25 December 2026; before, the winners were missing here).
/// - 改读段只改读段、改走动段只改走动段（另一段沿用当前显示值，覆盖或默认），越界钳到设置范围
///  （`AppCoreConstants.Settings.readingMinutesRange` / `walkingMinutesRange`）；写进那一格的覆盖（值没变不写）。
/// - 「Restore Default」删那一格的覆盖。
///
/// 覆盖过的那一档不参加个人实验（`ExperimentPlanner.skipReason` 的 `userOverride`：用户亲手定的节奏优先），页脚注写明。
@Observable @MainActor
public final class RhythmTableModel {

    /// 坡度从平到陡（规格 10.5 表的顺序）。
    public static let tiers: [StatusTier] = [.go, .steady, .care, .recover]

    /// 读段可设的分钟范围与步长、走动段可设的分钟范围（走动段按 1 分钟）。
    public let readingRange: ClosedRange<Int> = AppCoreConstants.Settings.readingMinutesRange
    public let readingStep: Int = AppCoreConstants.Settings.readingMinutesStep
    public let walkingRange: ClosedRange<Int> = AppCoreConstants.Settings.walkingMinutesRange

    @ObservationIgnored private let settings: any SettingsPort
    /// What the personal comparison has settled (`ExperimentWiring.lifecycle(defaults:)`), read whenever a time is shown.
    @ObservationIgnored private let modes: @Sendable () -> [ExperimentFactor: FactorMode]

    public init(settings: any SettingsPort, modes: @escaping @Sendable () -> [ExperimentFactor: FactorMode]) {
        self.settings = settings
        self.modes = modes
    }

    /// 这一格此刻的节奏：覆盖或默认。
    public func rhythm(for tier: StatusTier) -> Rhythm {
        PersonalRhythm.resolve(tier: tier, userOverrides: settings.preferences.rhythmOverrides, modes: modes())
    }

    /// This hill's times without the person's own: what "Restore default" goes back to, and what the page names beside a changed time.
    public func standard(for tier: StatusTier) -> Rhythm {
        PersonalRhythm.personalDefault(tier: tier, modes: modes())
    }

    /// 这一格本人改过（有覆盖）；视图据此显示「Restore Default」。
    public func isOverridden(_ tier: StatusTier) -> Bool {
        settings.preferences.rhythmOverrides[tier] != nil
    }

    /// 改读段分钟数（钳到读段范围）；走动段沿用当前值。
    public func setReadingMinutes(_ minutes: Int, for tier: StatusTier) {
        let current = rhythm(for: tier)
        write(Rhythm(readingMinutes: Self.clamped(minutes, to: readingRange), walkingMinutes: current.walkingMinutes), for: tier)
    }

    /// 改走动段分钟数（钳到走动段范围）；读段沿用当前值。
    public func setWalkingMinutes(_ minutes: Int, for tier: StatusTier) {
        let current = rhythm(for: tier)
        write(Rhythm(readingMinutes: current.readingMinutes, walkingMinutes: Self.clamped(minutes, to: walkingRange)), for: tier)
    }

    /// 「Restore Default」：删这一格的覆盖；本来没有就不写。
    public func resetToDefault(_ tier: StatusTier) {
        guard isOverridden(tier) else { return }
        settings.updatePreferences { preferences in
            preferences.rhythmOverrides[tier] = nil
        }
    }

    /// 写这一格的覆盖；与已有的覆盖相同就不写。
    private func write(_ rhythm: Rhythm, for tier: StatusTier) {
        guard settings.preferences.rhythmOverrides[tier] != rhythm else { return }
        settings.updatePreferences { preferences in
            preferences.rhythmOverrides[tier] = rhythm
        }
    }

    /// 钳到范围里（范围下限都 ≥ 1，`Rhythm` 的前置条件因此总成立）。
    nonisolated static func clamped(_ value: Int, to range: ClosedRange<Int>) -> Int {
        min(max(value, range.lowerBound), range.upperBound)
    }
}
