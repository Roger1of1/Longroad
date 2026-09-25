import Foundation

/// LUTEAL 标签对真黄体的精确率与召回率（V 表；可相加）。只数真实行（占位行没有标签也没有观测）。
public struct LutealLabelAccuracy: Sendable, Equatable {
    /// 打了 LUTEAL 的夜。
    public var labeled = 0
    /// 真黄体夜。
    public var trueLuteal = 0
    /// 两者都是。
    public var truePositive = 0

    public init() {}

    public init(labeled: Int, trueLuteal: Int, truePositive: Int) {
        self.labeled = labeled
        self.trueLuteal = trueLuteal
        self.truePositive = truePositive
    }

    public var precision: Double? { labeled > 0 ? Double(truePositive) / Double(labeled) : nil }
    public var recall: Double? { trueLuteal > 0 ? Double(truePositive) / Double(trueLuteal) : nil }

    public static func + (lhs: LutealLabelAccuracy, rhs: LutealLabelAccuracy) -> LutealLabelAccuracy {
        LutealLabelAccuracy(
            labeled: lhs.labeled + rhs.labeled, trueLuteal: lhs.trueLuteal + rhs.trueLuteal,
            truePositive: lhs.truePositive + rhs.truePositive
        )
    }
}
