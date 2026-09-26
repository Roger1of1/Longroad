import Foundation
import ModelEngine

/// 第 25 节的 AK 表（阶段 7 车道 I T33c，诊断，引擎未改）：Apple 口径的测量层一样一样换成理想（`AppleAblation`），看感染检出与红色、推送
/// 各差在哪一样。各消融与原 Apple 口径逐夜成对（同一组随机数），与 WHOOP 口径是同一批人同一段生活。
extension ReplayReport {

    /// `--preset apple-ablation` 的生成段：运行信息 + AK。
    public static func appleAblationMarkdown(_ results: ReplayResults, command: String, section: Section) -> String {
        let out = runInfo(results, command: command)
            + "### AK. Apple 检出差距的拆解：测量层逐项换成理想（车道 I T33c 诊断；引擎未改）\n\n" + appleAblationTable(results)
        return section.headingPrefix.isEmpty ? out : out.replacingOccurrences(of: "### ", with: "### \(section.headingPrefix)")
    }

    static func appleAblationTable(_ results: ReplayResults) -> String {
        func null(_ outcomes: [UserOutcome], _ scenario: ReplayScenario) -> NullTally {
            outcomes.compactMap { $0.nullTallies[scenario] }.reduce(NullTally(), +)
        }
        func infection(_ outcomes: [UserOutcome], _ scenario: ReplayScenario) -> String {
            let clusters = outcomes.flatMap(\.effectOutcomes).filter { $0.kind == .infection && $0.scenario == scenario }
            guard !clusters.isEmpty else { return "—" }
            let hits = clusters.filter(\.detected).count
            return percent(Double(hits) / Double(clusters.count)) + "（\(hits)/\(clusters.count)）"
        }
        func pushes(_ tally: NullTally) -> Double? {
            let red = NullTally.rate(tally.redEvents, perDays: tally.cusumDays) ?? 0
            let weeks = NullTally.rate(tally.findingWeeks, perDays: tally.behaviorDays) ?? 0
            return tally.days > 0 ? red + weeks : nil
        }
        let devices = AppleDeviceClass.allCases.map { device in
            results.outcomes.filter { $0.appleDevice == device }
        }
        let arms: [(title: String, null: ReplayScenario, acute: ReplayScenario)] =
            [(title: "WHOOP 口径", null: .null, acute: .acute)]
            + AppleAblation.allCases.map { ablation in
                (title: ablation.title, null: .apple(ablation, effects: .none), acute: .apple(ablation, effects: .acute))
            }
        let rows = arms.map { arm -> [String] in
            let tally = null(results.outcomes, arm.null)
            return [arm.title, infection(results.outcomes, arm.acute)]
                + devices.map { infection($0, arm.acute) }
                + [fixed(NullTally.rate(tally.redEvents, perDays: tally.cusumDays)), fixed(pushes(tally))]
        }
        let header = ["口径", "感染簇检出（全体）"] + AppleDeviceClass.allCases.map { "检出：\($0.title)" }
            + ["红色事件 / 激活人年", "无意义推送 / 人年"]
        return table(header, rows) + "\n"
            + "每一行只把一样测量换成理想（「以上全部」一起换），随机数逐夜与原 Apple 口径成对；与原口径的差就是这一样的代价。"
            + "WHOOP 口径是同一批人同一段生活的参照。机型分列按 Apple 手表档（WHOOP 行也按同一批人分）。\n\n"
    }
}
