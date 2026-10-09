import Foundation

extension FeelAgreementStats {

    /// 滚动一致率（计划 Task 22）：`outcomes` 是按时间升序的早上打卡的一致性（每天一条，`FeelCheckInRules.effective` 之后）；
    /// `noData`（那天没有档）不进分母；取最近 `InsightsConstants.CheckIn.statisticsWindow` 条可比的；少于 `statisticsMinimum` 条 → nil。
    /// 一致率的 95% 区间用 Wilson（比 Wald 在 p 靠近 0 或 1、n 小时可靠；Agresti & Coull 1998）。
    public static func compute(_ outcomes: [FeelAgreement]) -> FeelAgreementStats? {
        typealias C = InsightsConstants.CheckIn
        let comparable = outcomes.filter { $0 != .noData }.suffix(C.statisticsWindow)
        guard comparable.count >= C.statisticsMinimum else { return nil }
        let count = comparable.count
        let agree = comparable.filter { $0 == .agrees }.count
        let better = comparable.filter { $0 == .feelsBetterThanData }.count
        let worse = comparable.filter { $0 == .feelsWorseThanData }.count
        return FeelAgreementStats(
            count: count, agreeRate: Double(agree) / Double(count), betterRate: Double(better) / Double(count),
            worseRate: Double(worse) / Double(count), agreeInterval95: wilson(successes: agree, trials: count)
        )
    }

    /// Wilson 区间：(p̂ + z²/2n ± z·√(p̂(1−p̂)/n + z²/4n²)) / (1 + z²/n)。0 次成功的下界取 0、全成功的上界取 1（解析值，免得浮点差一点）。
    public static func wilson(successes: Int, trials: Int, z: Double = InsightsConstants.CheckIn.wilsonZ95) -> ClosedRange<Double> {
        guard trials > 0 else { return 0...1 }
        let n = Double(trials)
        let p = Double(successes) / n
        let z2 = z * z
        let denominator = 1 + z2 / n
        let center = (p + z2 / (2 * n)) / denominator
        let half = z * (p * (1 - p) / n + z2 / (4 * n * n)).squareRoot() / denominator
        let lower = successes == 0 ? 0 : max(0, center - half)
        let upper = successes == trials ? 1 : min(1, center + half)
        return lower...upper
    }
}
