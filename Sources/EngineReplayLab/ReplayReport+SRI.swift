import AgeEngine
import Foundation
import VitalsCore

/// 阶段 7 Task 6 的 SRI 节（`--sri-only`）：U 表的两个变体（现行 V₀ 与覆盖感知 3.4.0）并排、作息不规律注入的响应、身体年龄 SRI 项的
/// 新旧之差与预注册判定。只跑 SRI 通道（不跑引擎）；第 16 节的 U 表（`sriChannel`）照旧只有现行一行，逐位不变。
extension ReplayReport {

    public static func sriMarkdown(_ tally: SRITally, configuration: ReplayConfiguration, command: String, section: Section) -> String {
        let out = sriSections(tally, configuration: configuration, command: command)
        return section.prefixingHeadings(out)
    }

    static func sriSections(_ tally: SRITally, configuration: ReplayConfiguration, command: String) -> String {
        var out = sriRunInfo(tally, configuration: configuration, command: command)
        out += sriWeekly(tally)
        out += sriSmoothed(tally)
        out += sriIrregularity(tally)
        out += sriAgeShift(tally)
        out += sriVerdict(tally)
        return out
    }

    // MARK: - A. 运行信息

    static func sriRunInfo(_ tally: SRITally, configuration: ReplayConfiguration, command: String) -> String {
        let seeds = configuration.populationSeeds.map(String.init).joined(separator: "、")
        let counts = SRIVariant.allCases.map { "\($0.shortTitle) \(tally.users($0).flatMap { $0 }.count)" }.joined(separator: "、")
        return """
        ### A. 运行信息

        - `AgeEngine` \(AgeEngine.version)；生成命令 `\(command)`
        - 总体种子 \(seeds)，每个种子 \(configuration.usersPerSeed) 人，共 \(tally.users(.production).count) 人；\
        每人 \(configuration.dayRange.lowerBound)–\(configuration.dayRange.upperBound) 夜；周更行（周一清晨）：\(counts)
        - 只跑 SRI 通道（不跑引擎，SRI 不在 `ModelEngine` 里）：真值 = 全部计划睡眠（含没戴的夜）、观测 = 生产口径的睡眠记录；\
        每个变体的真值与观测都用该变体的算法（真值是全覆盖），年数用该变体所在版本的剂量。
        - 变体：\(SRIVariant.allCases.map(\.title).joined(separator: "；"))。


        """
    }

    // MARK: - U.1 周值

    static func sriWeekly(_ tally: SRITally) -> String {
        var rows: [[String]] = []
        for variant in SRIVariant.allCases {
            for bin in SRITally.weekBinTitles.indices {
                let users = tally.users(variant).map { $0.filter { SRITally.weekBin($0) == bin } }
                let flat = users.flatMap { $0 }
                let clusters = users.map { user in
                    (sum: user.compactMap(\.weeklyBias).reduce(0, +), count: user.compactMap(\.weeklyBias).count)
                }
                rows.append([
                    variant.shortTitle, SRITally.weekBinTitles[bin], "\(flat.count)",
                    percent(share(flat.filter { $0.observedWeekly != nil }.count, of: flat.count)),
                    fixed(DeterministicStats.mean(flat.compactMap(\.truthWeekly)), 1),
                    fixed(ratio(clusters), 1),
                    ClusterBootstrap.ratioInterval(clusters).map { fixedRange($0, 1) } ?? "—",
                ])
            }
        }
        let evaluable = SRIVariant.allCases.map { variant -> String in
            let all = tally.users(variant).flatMap { $0 }
            let weekly = share(all.filter { $0.observedWeekly != nil }.count, of: all.count)
            let smoothed = share(all.filter { $0.observedSmoothed != nil }.count, of: all.count)
            return "\(variant.shortTitle) 周值 \(percent(weekly))、4 周平滑值 \(percent(smoothed))"
        }
        return "### U.1 周值（8 日窗，周一清晨、以周日为末日），按与该窗相交的 9 夜里没戴 WHOOP 的夜数分箱\n\n"
            + table(["变体", "窗内没戴的夜", "周更次数", "观测可评估", "真值周 SRI 均值", "观测 − 真值", "95% 区间"], rows)
            + "\n区间按用户整群自助（\(ClusterBootstrap.replicates) 次，百分位法）。覆盖感知的「观测可评估」= 可比对 ≥ 4；现行 = 有效日 ≥ 5。"
            + "全部周更里观测可评估：" + evaluable.joined(separator: "；") + "（平滑值要 5 窗里 ≥ 4 个周值；身体年龄的 SRI 项与校准门都读它）。\n\n"
    }

    // MARK: - U.2 平滑值与年数

    static func sriSmoothed(_ tally: SRITally) -> String {
        var rows: [[String]] = []
        for variant in SRIVariant.allCases {
            for bin in SRITally.smoothingBinTitles.indices {
                let users = tally.users(variant).map { $0.filter { SRITally.smoothingBin($0) == bin } }
                let flat = users.flatMap { $0 }
                let sri = users.map { user in
                    (sum: user.compactMap(\.smoothedBias).reduce(0, +), count: user.compactMap(\.smoothedBias).count)
                }
                let years = users.map { user in
                    (sum: user.compactMap(\.yearsBias).reduce(0, +), count: user.compactMap(\.yearsBias).count)
                }
                rows.append([
                    variant.shortTitle, SRITally.smoothingBinTitles[bin], "\(flat.count)",
                    percent(share(flat.filter { $0.observedSmoothed != nil }.count, of: flat.count)),
                    fixed(ratio(sri), 1),
                    ClusterBootstrap.ratioInterval(sri).map { fixedRange($0, 1) } ?? "—",
                    fixed(ratio(years), 2),
                    ClusterBootstrap.ratioInterval(years).map { fixedRange($0, 2) } ?? "—",
                ])
            }
        }
        return "### U.2 4 周平滑值与身体年龄 SRI 项的年数（收缩之前），按平滑窗（36 日，与之相交 37 夜）的漏戴率分箱\n\n"
            + table(
                ["变体", "平滑窗漏戴率", "周更次数", "观测可评估", "平滑 SRI：观测 − 真值", "95% 区间", "SRI 项年数：观测 − 真值", "95% 区间"],
                rows
            )
            + "\n年数：现行 = r 0.85 · w 0.5 · ln(0.87)/0.09/10 ·（截断 SRI − 80）；覆盖感知 = r 0.85 · w 0.5 ·（ln HR(SRI) − ln HR(81)）/ 0.09，"
            + "Windred 2024 五分位节点、两端平坦。正 = 漏戴让身体年龄偏老。\n\n"
    }

    // MARK: - U.3 作息不规律注入

    static func sriIrregularity(_ tally: SRITally) -> String {
        var rows: [[String]] = []
        for variant in SRIVariant.allCases {
            for magnitude in ReplayScenario.SlowMagnitude.allCases {
                guard let truth = tally.irregularityTruthDeltasByVariant[variant]?[magnitude], !truth.isEmpty else { continue }
                let observed = tally.irregularityObservedDeltasByVariant[variant]?[magnitude] ?? []
                let response = DeterministicStats.mean(truth).flatMap { t in DeterministicStats.mean(observed).map { t != 0 ? $0 / t : .nan } }
                rows.append([
                    variant.shortTitle, magnitude.title,
                    "\(fixed(DeterministicStats.mean(truth), 1))（\(truth.count) 周）", "\(fixed(DeterministicStats.mean(observed), 1))（\(observed.count) 周）",
                    percent(response),
                ])
            }
        }
        guard !rows.isEmpty else { return "" }
        return "### U.3 作息不规律注入：保持段内注入跑 − 成对空跑的周值差\n\n"
            + table(["变体", "幅度", "真值周 SRI 变化", "观测周 SRI 变化", "观测 / 真值"], rows) + "\n"
    }

    // MARK: - U.4 身体年龄 SRI 项的新旧之差

    static func sriAgeShift(_ tally: SRITally) -> String {
        let legacy = tally.users(.production)
        let current = tally.users(.coverageAware)
        guard legacy.count == current.count, !legacy.isEmpty else { return "" }
        struct Shift { let bin: Int; let total: Double; let dose: Double; let coverage: Double }
        // 同一用户同一周：两版都有平滑值的周。剂量 = 新剂量在旧观测上 − 旧剂量在旧观测上；覆盖 = 新剂量在新观测上 − 新剂量在旧观测上。
        var perUser: [[Shift]] = []
        for (old, new) in zip(legacy, current) {
            let newByWeek = Dictionary(uniqueKeysWithValues: new.map { ($0.weekEndingDayNumber, $0) })
            perUser.append(old.compactMap { row -> Shift? in
                guard let oldSmoothed = row.observedSmoothed, let newRow = newByWeek[row.weekEndingDayNumber],
                      let newSmoothed = newRow.observedSmoothed else { return nil }
                let oldYears = SRIVariant.production.itemYears(smoothed: oldSmoothed)
                let newDoseOnOld = SRIVariant.coverageAware.itemYears(smoothed: oldSmoothed)
                let newYears = SRIVariant.coverageAware.itemYears(smoothed: newSmoothed)
                return Shift(
                    bin: SRITally.smoothingBin(row), total: newYears - oldYears, dose: newDoseOnOld - oldYears, coverage: newYears - newDoseOnOld
                )
            })
        }
        var rows: [[String]] = []
        for bin in [nil] + SRITally.smoothingBinTitles.indices.map(Optional.some) {
            let users = perUser.map { $0.filter { bin == nil || $0.bin == bin } }
            let flat = users.flatMap { $0 }
            guard !flat.isEmpty else { continue }
            let clusters = users.map { (sum: $0.reduce(0) { $0 + $1.total }, count: $0.count) }
            let sorted = flat.map(\.total).sorted()
            rows.append([
                bin.map { SRITally.smoothingBinTitles[$0] } ?? "全部", "\(flat.count)",
                fixed(ratio(clusters), 2), ClusterBootstrap.ratioInterval(clusters).map { fixedRange($0, 2) } ?? "—",
                fixed(DeterministicStats.mean(flat.map(\.dose)), 2), fixed(DeterministicStats.mean(flat.map(\.coverage)), 2),
                fixed(quantile(sorted, 0.1), 2), fixed(quantile(sorted, 0.5), 2), fixed(quantile(sorted, 0.9), 2),
            ])
        }
        return "### U.4 身体年龄 SRI 项：3.4.0 − 3.3.0（同一周的观测侧，收缩之前；负 = 升版后更年轻）\n\n"
            + table(["平滑窗漏戴率", "两版都有平滑值的周", "变化均值", "95% 区间", "其中剂量曲线", "其中覆盖修正", "P10", "中位", "P90"], rows)
            + "\n剂量曲线 = 3.4.0 的剂量在 3.3.0 的观测平滑值上 − 3.3.0 的剂量；覆盖修正 = 3.4.0 的剂量在 3.4.0 与 3.3.0 两个观测平滑值上的差。"
            + "两项相加即变化。年龄中心还要乘收缩 s(age) 并与其余四项相加。\n\n"
    }

    // MARK: - U.5 预注册判定

    static func sriVerdict(_ tally: SRITally) -> String {
        let verdict = SRIPreregistration(tally: tally)
        typealias R = SRIPreregistration
        var rows: [[String]] = []
        for (bin, bias) in verdict.smoothedBias.enumerated() {
            rows.append([
                "平滑 SRI 偏差，\(SRITally.smoothingBinTitles[bin]) 箱", "绝对值 < \(fixed(R.maximumSmoothedBias, 0)) 分", fixed(bias, 2),
                bias.map { abs($0) < R.maximumSmoothedBias ? "达标" : "**不达标**" } ?? "无周",
            ])
        }
        rows.append([
            "SRI 项年数偏差，\(SRITally.smoothingBinTitles[R.yearsBin]) 箱", "绝对值 < \(fixed(R.maximumYearsBiasIn5To10, 1)) 岁",
            fixed(verdict.yearsBias, 3),
            verdict.yearsBias.map { abs($0) < R.maximumYearsBiasIn5To10 ? "达标" : "**不达标**" } ?? "无周",
        ])
        for magnitude in ReplayScenario.SlowMagnitude.allCases {
            guard let response = verdict.irregularityResponse[magnitude] else { continue }
            rows.append([
                "作息不规律（\(magnitude.title)）观测 / 真值", "≥ \(percent(R.minimumIrregularityResponse))", percent(response),
                response >= R.minimumIrregularityResponse ? "达标" : "**不达标**",
            ])
        }
        return "### U.5 预注册判定（覆盖感知；预注册于计划 Task 6，未改动）\n\n"
            + table(["判据", "阈值", "结果", "判定"], rows)
            + "\n合计：**\(verdict.passes ? "全部达标" : "未全部达标")**。\n\n"
    }
}
