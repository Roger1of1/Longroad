import Foundation
import Insights

extension ReplayReport {

    // MARK: - AA：行为关联的检验（阶段 7 Task 25，`--associations`）

    /// 第 28 节（`--associations`；Mac 分支上是第 20 节，合入时重编）：运行信息、AA 表的真值部分（T2）与检验部分（T25）。
    public static func associationsMarkdown(_ results: ReplayResults, command: String, section: Section) -> String {
        let out = runInfo(results, command: command) + behaviorTruth(results) + associationTable(results)
        return section.headingPrefix.isEmpty ? out : out.replacingOccurrences(of: "### ", with: "### \(section.headingPrefix)")
    }

    /// 预注册判定（计划 Task 25）：掷币报出 ≤ 10% 的运行；饮酒 → 次夜 HRV 检出 ≥ 50%；效应中位偏差 < 30%。两个 q 门各一列：计划原设定的 0.10
    /// 与预注册的唯一备选 0.05（生产采纳，裁定 R-P7-E34）。比例带一位小数（10.5% 不能印成「10%」再判不达标）。
    static func associationTable(_ results: ReplayResults) -> String {
        let tally = results.associations
        guard tally.users > 0 else { return "" }
        func verdict(_ met: Bool?) -> String {
            guard let met else { return "" }
            return met ? "（达标）" : "（**不达标**）"
        }
        let coinLimit = 0.10
        let detectionTarget = 0.50
        let biasLimit = 0.30
        let personYears = Double(tally.nights) / 365.25
        let coinPlanned = share(tally.coinReportedPlanned, of: tally.coinRuns)
        let coin = share(tally.coinReported, of: tally.coinRuns)
        let detectedPlanned = share(tally.alcoholDetectedPlanned, of: tally.alcoholRuns)
        let detected = share(tally.alcoholDetected, of: tally.alcoholRuns)
        let bias = quantile(tally.alcoholRelativeErrors.sorted(), 0.5)
        func perYear(_ count: Int, _ digits: Int) -> String {
            fixed(personYears > 0 ? Double(count) / personYears : nil, digits)
        }
        let rows: [[String]] = [
            ["运行（每人每 120 个行为日一次）；人年", "\(tally.runs)；\(fixed(personYears, 1))", ""],
            ["可评估的对 / 运行", fixed(tally.runs > 0 ? Double(tally.evaluatedPairs) / Double(tally.runs) : nil, 1), ""],
            [
                "掷币（零效应）被报出的运行（预注册 ≤ 10%）",
                "\(percent1(coinPlanned))（\(tally.coinReportedPlanned)/\(tally.coinRuns)）\(verdict(coinPlanned.map { $0 <= coinLimit }))",
                "\(percent1(coin))（\(tally.coinReported)/\(tally.coinRuns)）\(verdict(coin.map { $0 <= coinLimit }))",
            ],
            ["掷币被报出 / 人年", perYear(tally.coinReportedPlanned, 2), perYear(tally.coinReported, 2)],
            [
                "登记饮酒 → 次夜 HRV 检出（用 journal、登记 ≥ 10 天的运行；预注册 ≥ 50%）",
                "\(percent1(detectedPlanned))（\(tally.alcoholDetectedPlanned)/\(tally.alcoholRuns)）\(verdict(detectedPlanned.map { $0 >= detectionTarget }))",
                "\(percent1(detected))（\(tally.alcoholDetected)/\(tally.alcoholRuns)）\(verdict(detected.map { $0 >= detectionTarget }))",
            ],
            ["饮酒效应的中位相对偏差（预注册 < 30%）", "\(percent1(bias))\(verdict(bias.map { abs($0) < biasLimit }))", "（同左：估计不随 q 变）"],
            ["报出的对 / 人年", perYear(tally.reportedPlanned, 1), perYear(tally.reported, 1)],
        ]
        return "### AA2. 行为关联的检验（计划 Task 25，裁定 R-P7-31、R-P7-E34；生产 `BehaviorAssociationRunner`；生产口径空跑）\n\n"
            + table(["量", "q ≤ 0.10（计划原设定）", "q ≤ 0.05（预注册备选，生产采纳）"], rows)
            + "\n行为 = 掷币、登记的饮酒与晚间咖啡因、晚锻炼、有训练的白天、前一夜睡不到 6 小时、次夜 LATE；结局 = 次夜 ln rMSSD 与睡眠 RHR 的 d_t、"
            + "睡眠时长、次晨打卡；BH 在每次运行的全部可评估对上。真值 = 回归用到的日子里饮酒对 ln rMSSD 的真实贡献在「是」「否」两组的均值之差。\n\n"
    }
}
