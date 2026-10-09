import Foundation
import Insights

/// 置信刻痕（D-UI-10 第 5 条）：只给两处——坡度（报告的置信三档：高 3、中 2、低 1）与身体年龄的早期估计（一道，A10）。
/// 天气、今天的路、已出正式值的身体年龄**不画**（代码里没有它们的置信，不另造；天气的「6 点后不那么准」也不做）。纯函数。
public enum ConfidenceTally {

    /// 刻痕的满格数。
    public static let maximum = 3
    /// 身体年龄早期估计的刻痕（A10：「Early estimate」、一道）。
    public static let earlyEstimate = 1

    /// 坡度的刻痕：高 3、中 2、低 1；nil（haze 全时报告没有置信）→ nil，不画。
    public static func marks(_ level: ConfidenceLevel?) -> Int? {
        switch level {
        case .high?: 3
        case .medium?: 2
        case .low?: 1
        case nil: nil
        }
    }
}
