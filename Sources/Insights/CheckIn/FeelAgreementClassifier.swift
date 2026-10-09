import Foundation
import VitalsCore

/// 感觉对显示档（裁定 R-P7-40，计划 Task 22）：两边各分三档再比——
/// - 感觉 {1, 2} → 低、3 → 中、{4, 5} → 高；
/// - 显示档 Recover / Care → 低、Steady → 中、Go → 高；
/// - 相同或相邻（低–中、中–高）→ 一致；低对高 → 感觉更好（感觉高、数据低）或更差（感觉低、数据高）；显示档 nil（haze 全）→ 没有数据可比。
/// 相邻算一致：五点量表与四档的边界本来就对不齐，只把「一个说能冲、一个说要歇」这种两头相反的记成分歧（Ibrahim 2024：用户倚重自己的判断）。
/// 只记录与报告，不据此改任何阈值（校准清单第 57 条是将来的规则）。纯函数。
public enum FeelAgreementClassifier {

    /// 三档。
    public enum Band: Int, Sendable, Comparable {
        case low = 0
        case middle = 1
        case high = 2

        public static func < (lhs: Band, rhs: Band) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    /// 感觉 1…5 的档；超出为 nil。
    public static func band(feel: Int) -> Band? {
        switch feel {
        case 1, 2: .low
        case 3: .middle
        case 4, 5: .high
        default: nil
        }
    }

    /// 显示档的档。
    public static func band(tier: StatusTier) -> Band {
        switch tier {
        case .recover, .care: .low
        case .steady: .middle
        case .go: .high
        }
    }

    public static func classify(feel: Int, displayTier: StatusTier?) -> FeelAgreement {
        guard let displayTier, let felt = band(feel: feel) else { return .noData }
        let data = band(tier: displayTier)
        if abs(felt.rawValue - data.rawValue) <= 1 { return .agrees }
        return felt > data ? .feelsBetterThanData : .feelsWorseThanData
    }
}
