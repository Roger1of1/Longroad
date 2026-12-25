import AgeEngine
import Foundation

/// 身体年龄的四道校准门逐条打勾（A10，D-UI-10 第 4 条；调研地图 map-mock-dark-states 第 6.2 节）。纯函数。
///
/// 计数来自最新一次周更（`AgeWeeklyEvent.gate` 的六个数，「as of」那个星期一）；每道门过没过**只经引擎公开的
/// `CalibrationGate.isCalibrating` 探出来**：把另外三道用公开门槛（`AgeParameters.Display.CalibrationExit`）填满，只留这一道的实数——
/// 不改 AgeEngine、不复写它的规则。过了的门里窗内计数为 0 的（步速；AgeEngine 3.7.1 起不再有 VO2 max）是 8 周豁免：手机一直没有这一项，不再拦着（`.waived`）。
///
/// 四行：打分夜（≥ 21）、睡眠规律（≥ 4 个有效周）、心肺适能（近 8 周 ≥ 1 条且累计 ≥ 3 条）、步速（近 8 周 ≥ 4 周有样本）。
/// 「还差几」只是减法（`remaining`）；「大约还要几周」不做（U6：那是新的预测规则）。
public struct CalibrationChecklist: Sendable, Equatable {

    public enum Gate: String, Sendable, Equatable, CaseIterable {
        case scoredNights
        case sleepRegularity
        case cardioFitness
        case walkingSpeed
    }

    public enum Status: String, Sendable, Equatable {
        case done
        case waiting
        /// 8 周豁免（不算这一项）。
        case waived
    }

    public struct Row: Sendable, Equatable {
        public let gate: Gate
        public let status: Status
        /// 显示的计数：打分夜与 VO2 max 是累计，睡眠规律与步速是窗内（与门的口径一致）。
        public let count: Int
        public let required: Int
        /// 近 8 周窗内的计数（VO2 max 的「近 8 周没有新的」用；其余与 `count` 相同）。
        public let windowCount: Int

        public init(gate: Gate, status: Status, count: Int, required: Int, windowCount: Int) {
            self.gate = gate
            self.status = status
            self.count = count
            self.required = required
            self.windowCount = windowCount
        }

        /// 还差几（只在等待时；够数但近 8 周没有新样本的 VO2 max 为 0，见 `needsRecentSample`）。
        public var remaining: Int? {
            status == .waiting ? max(0, required - count) : nil
        }

        /// 累计够了、只差近 8 周里有一条新的（VO2 max）。
        public var needsRecentSample: Bool {
            status == .waiting && count >= required && windowCount == 0
        }
    }

    public let rows: [Row]

    public init(rows: [Row]) {
        self.rows = rows
    }

    /// 门的总数。
    public static let gateCount = Gate.allCases.count

    /// 过了的门（含豁免）。
    public var passedCount: Int {
        rows.filter { $0.status != .waiting }.count
    }

    /// 六个计数（`CalibrationGateInputs` 的字段，调用方逐个传：`Readouts/` 不 import Ingestion）。
    public static func make(
        vo2MaxSamples: Int, vo2MaxSamplesTotal: Int, scoredNights: Int, sriValidWeeks: Int, walkingSpeedWeeks: Int, daysSinceFirstScored: Int
    ) -> CalibrationChecklist {
        typealias Exit = AgeParameters.Display.CalibrationExit
        /// 只留一道门的实数、其余三道填满公开门槛，问引擎这一道过没过。
        func passes(vo2: Int = Exit.vo2MaxSamples, vo2Total: Int = Exit.vo2MaxSamples, scored: Int = Exit.scoredNights,
                    sri: Int = Exit.sriValidWeeks, walking: Int = Exit.walkingSpeedWeeks) -> Bool {
            !CalibrationGate.isCalibrating(
                // The age from which walking speed holds the gate, so that every row asks its own question.
                ageYears: AgeParameters.Metric.WalkingSpeed.weightAge50,
                vo2MaxSamples: vo2, vo2MaxSamplesTotal: vo2Total, scoredNights: scored, sriValidWeeks: sri,
                walkingSpeedWeeks: walking, daysSinceFirstScored: daysSinceFirstScored
            )
        }
        func status(passed: Bool, windowCount: Int?) -> Status {
            guard passed else { return .waiting }
            return windowCount == 0 ? .waived : .done
        }
        return CalibrationChecklist(rows: [
            Row(gate: .scoredNights, status: status(passed: passes(scored: scoredNights), windowCount: nil),
                count: scoredNights, required: Exit.scoredNights, windowCount: scoredNights),
            Row(gate: .sleepRegularity, status: status(passed: passes(sri: sriValidWeeks), windowCount: nil),
                count: sriValidWeeks, required: Exit.sriValidWeeks, windowCount: sriValidWeeks),
            Row(gate: .cardioFitness,
                status: status(passed: passes(vo2: vo2MaxSamples, vo2Total: vo2MaxSamplesTotal), windowCount: vo2MaxSamples),
                count: vo2MaxSamplesTotal, required: Exit.vo2MaxSamples, windowCount: vo2MaxSamples),
            Row(gate: .walkingSpeed, status: status(passed: passes(walking: walkingSpeedWeeks), windowCount: walkingSpeedWeeks),
                count: walkingSpeedWeeks, required: Exit.walkingSpeedWeeks, windowCount: walkingSpeedWeeks),
        ])
    }
}
