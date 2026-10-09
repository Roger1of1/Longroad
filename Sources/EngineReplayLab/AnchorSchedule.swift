import Foundation
import ModelEngine

/// 引擎逐日拿到的月经锚点（阶段 7 Task 1「登记行为」）。
///
/// 生产的 `EngineService` 每次运行前调组合根的 `cycleProvider`：旧相位规则（现行生产）下是 HealthKit 里**当时**已登记、且在最近 180 天之内的
/// 经期起点（`AppEnvironment.legacyMenstrualLookbackDays`）+ 档案的中位周期。旧规则下锚点变化**不触发重放**：新锚点写进快照、行按新锚点
/// 重打 LUTEAL，已处理过的天不重算（缺陷 10，记录在案的例外；锚定规则下从检查点续跑，R-P7-21，T12 未采纳）。实验室在每一行照同一语义给锚点：
/// - `fixed`：整段一个锚点（阶段 6 人群的全知锚点；男性、不记经期的女性为 nil）。
/// - `asLogged`：结算第 t 行（夜 n）的那次运行在夜 n 之后的清晨（当地日 n + 1）；可见的起点 = 登记日 ≤ 当地日 n（运行日之前已登记）
///   且起点 ≥ 运行日 − 180 天。漏登的周期不在任何一天的锚点里。
public enum AnchorSchedule: Sendable, Equatable {

    /// 一次已登记的经期起点。
    public struct LoggedStart: Sendable, Equatable {
        /// 经期首日的当地日序号。
        public let startDayNumber: Int
        /// 登记那天的当地日序号（≥ 首日）。
        public let loggedDayNumber: Int
        /// 首日的当地零点（`MenstrualAnchor.periodStarts` 的元素）。
        public let date: Date

        public init(startDayNumber: Int, loggedDayNumber: Int, date: Date) {
            self.startDayNumber = startDayNumber
            self.loggedDayNumber = loggedDayNumber
            self.date = date
        }
    }

    case fixed(MenstrualAnchor?)
    case asLogged(starts: [LoggedStart], cycleLengthDays: Double)

    /// HealthKit 的回看天数：与 `AppEnvironment.legacyMenstrualLookbackDays`（app target，库里引用不到）同一个数，写字面量。
    public static let lookbackDays = 180

    /// 整段只有一个锚点。
    public var isFixed: Bool {
        if case .fixed = self { return true }
        return false
    }

    /// 在当地日 `runDayNumber` 清晨那次运行拿到的锚点。
    public func anchor(runDayNumber: Int) -> MenstrualAnchor? {
        switch self {
        case .fixed(let anchor):
            return anchor
        case .asLogged(let starts, let cycleLengthDays):
            let visible = starts.filter { start in
                start.loggedDayNumber <= runDayNumber - 1 && start.startDayNumber >= runDayNumber - Self.lookbackDays
            }
            return MenstrualAnchor(periodStarts: visible.map(\.date), cycleLengthDays: cycleLengthDays)
        }
    }

    /// 阶段 7 Task 12：在当地日 `runDayNumber` 清晨那次运行拿到的周期模型——起点 = 运行日之前已登记的（登记日 ≤ 运行日 − 1），
    /// **不设回看窗**（裁定 R-P7-M4：相对今天的回看会让旧夜的相位随日期变化，破坏增量 = 全量）；档案周期长 = 锚点的周期长（中位）；
    /// 生殖健康区间由调用方给（Q2 未获批 = `.unavailable`）。`fixed` 给出同一组起点的模型（全知）。没有锚点（男性、不记经期）为 nil。
    public func cycleModel(runDayNumber: Int, reproductiveStatus: ReproductiveStatusCoverage) -> CycleModel? {
        switch self {
        case .fixed(let anchor):
            return anchor.map { anchor in
                CycleModel(
                    periodStarts: anchor.periodStarts, fallbackCycleLengthDays: anchor.cycleLengthDays,
                    reproductiveStatus: reproductiveStatus
                )
            }
        case .asLogged(let starts, let cycleLengthDays):
            let visible = starts.filter { $0.loggedDayNumber <= runDayNumber - 1 }
            return CycleModel(
                periodStarts: visible.map(\.date), fallbackCycleLengthDays: cycleLengthDays, reproductiveStatus: reproductiveStatus
            )
        }
    }

    /// 结算第 `night` 夜的那次运行拿到的周期模型（运行日同 `anchor(night:nights:)`）。
    public func cycleModel(night: Int, nights: [NightPlan], reproductiveStatus: ReproductiveStatusCoverage) -> CycleModel? {
        guard !nights.isEmpty else { return cycleModel(runDayNumber: 0, reproductiveStatus: reproductiveStatus) }
        let index = min(max(night, 0), nights.count - 1)
        let runDay = nights[index].dayNumber + (night - index) + 1
        return cycleModel(runDayNumber: runDay, reproductiveStatus: reproductiveStatus)
    }

    /// 结算第 `night` 夜（生活计划下标）的那次运行拿到的锚点：运行日 = 该夜入睡日 + 1。
    public func anchor(night: Int, nights: [NightPlan]) -> MenstrualAnchor? {
        guard !isFixed, !nights.isEmpty else { return anchor(runDayNumber: 0) }
        let index = min(max(night, 0), nights.count - 1)
        let runDay = nights[index].dayNumber + (night - index) + 1
        return anchor(runDayNumber: runDay)
    }
}
