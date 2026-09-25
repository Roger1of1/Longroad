import AgeEngine
import Foundation
import VitalsCore

/// 观测侧 SRI 的算法变体（阶段 7 Task 1 的 U 表；Task 6 加覆盖感知的 `.coverageAware`）。
public enum SRIVariant: String, Sendable, CaseIterable {
    /// 现行 `SleepRegularityIndex.weekly`：有效日 = 有非小睡记录与该日相交，没戴的夜在相邻两日里被算成清醒。
    case production

    /// 以 `weekEnding` 所在当地日为最后一日的 8 日窗周值；nil = 有效日不足。
    public func weekly(sleeps: [SleepRecord], weekEnding: Date, calendar: Calendar) -> Double? {
        switch self {
        case .production: SleepRegularityIndex.weekly(sleeps: sleeps, weekEnding: weekEnding, calendar: calendar)
        }
    }

    public var title: String {
        switch self {
        case .production: "现行（有效日 = 有非小睡记录）"
        }
    }
}
