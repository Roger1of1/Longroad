import Foundation
import ModelEngine
import VitalsCore

/// 阶段 7 的新表（计划第 6.1 节）：Task 1 的 U（SRI 通道）、V（按记录状态 × 真实相位）；Task 2 的 W（高原与夏令时）、
/// X（白天零步心率与跨源 RHR）、AA（行为真值）、AB（急性诊断）、AD（心肺通道模型）。只在阶段 7 人群的结果里出现。
extension ReplayReport {

    // MARK: - U：SRI 通道

    static func sriChannel(_ results: ReplayResults) -> String {
        let tally = results.sri
        guard !tally.users.isEmpty else { return "" }

        let weekRows = (0..<SRITally.weekBinTitles.count).map { bin -> [String] in
            let rows = tally.users.map { $0.filter { SRITally.weekBin($0) == bin } }
            let flat = rows.flatMap { $0 }
            let clusters = rows.map { user in
                (sum: user.compactMap(\.weeklyBias).reduce(0, +), count: user.compactMap(\.weeklyBias).count)
            }
            return [
                SRITally.weekBinTitles[bin], "\(flat.count)",
                percent(share(flat.filter { $0.observedWeekly != nil }.count, of: flat.count)),
                fixed(mean(flat.compactMap(\.truthWeekly)), 1),
                fixed(ratio(clusters), 1),
                ClusterBootstrap.ratioInterval(clusters).map { fixedRange($0, 1) } ?? "—",
            ]
        }

        let smoothRows = (0..<SRITally.smoothingBinTitles.count).map { bin -> [String] in
            let rows = tally.users.map { $0.filter { SRITally.smoothingBin($0) == bin } }
            let flat = rows.flatMap { $0 }
            let sriClusters = rows.map { user in
                (sum: user.compactMap(\.smoothedBias).reduce(0, +), count: user.compactMap(\.smoothedBias).count)
            }
            let yearClusters = rows.map { user in
                (sum: user.compactMap(\.yearsBias).reduce(0, +), count: user.compactMap(\.yearsBias).count)
            }
            return [
                SRITally.smoothingBinTitles[bin], "\(flat.count)",
                percent(share(flat.filter { $0.observedSmoothed != nil }.count, of: flat.count)),
                fixed(ratio(sriClusters), 1),
                ClusterBootstrap.ratioInterval(sriClusters).map { fixedRange($0, 1) } ?? "—",
                fixed(ratio(yearClusters), 2),
                ClusterBootstrap.ratioInterval(yearClusters).map { fixedRange($0, 2) } ?? "—",
            ]
        }

        let all = tally.users.flatMap { $0 }
        let evaluableWeeks = share(all.filter { $0.observedWeekly != nil }.count, of: all.count)
        let unwornShare = share(all.filter { $0.unwornNightsInWeek > 0 }.count, of: all.count)
        var irregular: [String] = []
        for magnitude in ReplayScenario.SlowMagnitude.allCases {
            guard let truth = tally.irregularityTruthDeltas[magnitude], !truth.isEmpty else { continue }
            let observed = tally.irregularityObservedDeltas[magnitude] ?? []
            irregular.append(
                "\(magnitude.title)：真值周 SRI \(fixed(mean(truth), 1))（\(truth.count) 周）、观测 \(fixed(mean(observed), 1))（\(observed.count) 周）"
            )
        }
        var out = "### U. SRI 通道：漏戴造成的偏差（生产口径空跑；真值 = 全部计划睡眠，含没戴的夜）\n\n"
            + "U.1 周值（8 日窗，与 `AgeInputsBuilder` 同一周界：周一清晨、以周日为末日），按与该窗相交的 9 夜里没戴 WHOOP 的夜数分箱：\n\n"
            + table(["窗内没戴的夜", "周更次数", "观测可评估", "真值周 SRI 均值", "观测 − 真值", "95% 区间"], weekRows)
            + "\nU.2 4 周平滑值（5 窗里 ≥ 4 个非 nil 周值的均值，截断 [60, 95]）与身体年龄 SRI 项的年数（收缩之前，"
            + "r = 0.85、w = 0.5、每 +10 分 HR 0.87、b = 0.09，参照 80），按平滑窗（36 日，与之相交 37 夜）的漏戴率分箱：\n\n"
            + table(["平滑窗漏戴率", "周更次数", "观测可评估", "平滑 SRI：观测 − 真值", "95% 区间", "SRI 项年数：观测 − 真值", "95% 区间"], smoothRows)
            + "\n可评估周（观测周值非 nil，有效日 ≥ 5）占 \(percent(evaluableWeeks))；最近一窗至少漏 1 夜的周占 \(percent(unwornShare))。"
            + "区间按用户整群自助（\(ClusterBootstrap.replicates) 次，百分位法）。年数偏差为正 = 漏戴让身体年龄偏老。"
        if !irregular.isEmpty {
            out += "作息不规律注入（保持段内、注入跑 − 成对空跑的周值差）：" + irregular.joined(separator: "；") + "。"
        }
        return out + "\n\n"
    }

    // MARK: - V：按记录状态 × 真实相位

    static func cyclePhases(_ results: ReplayResults) -> String {
        let tally = results.cyclePhases
        guard !tally.cells.isEmpty else { return "" }
        let rows = tally.cells.keys.sorted().map { cell -> [String] in
            let counts = tally.cells[cell] ?? CyclePhaseCounts()
            return [
                cell.title,
                fixed(Double(counts.cusumDays) / 365.25, 1),
                fixed(NullTally.rate(counts.redEvents, perDays: counts.cusumDays)),
                fixed(NullTally.rate(counts.yellowClusters, perDays: counts.acuteRulesDays)),
                counts.infections > 0 ? "\(counts.infectionsDetected)/\(counts.infections)（\(percent(share(counts.infectionsDetected, of: counts.infections)))）" : "—",
                percent(counts.share(.go)), percent(counts.share(.steady)), percent(counts.share(.care)), percent(counts.share(.recover)),
                percent(share(counts.missingTierDays, of: counts.swcDays)),
            ]
        }
        let labelRows = CycleRecordStatus.allCases.compactMap { status -> [String]? in
            guard let accuracy = tally.lutealLabels[status] else { return nil }
            return [status.title, "\(accuracy.labeled)", "\(accuracy.trueLuteal)", percent(accuracy.precision), percent(accuracy.recall)]
        }
        return "### V. 月经周期：按记录状态 × 真实相位（生产口径空跑；感染检出 = 急性注入，按簇首夜的相位）\n\n"
            + table(
                ["记录状态·真实相位", "确认层人年", "红色事件 / 人年", "黄簇 / 人年", "感染检出", "Go", "Steady", "Care", "Recover", "缺档"],
                rows
            )
            + "\n真实相位是实验室真值：黄体期 = 有排卵周期里排卵夜起到下次开始前；无相位 = 无排卵周期、激素避孕、男性。"
            + "红色事件按事件首个红色夜、黄簇按簇首夜的相位归格；坡度档占 SWC 激活日（`StatusItem.tier`）。"
            + "各格确认层人年之和 = 结论表的确认层激活人年。\n\n"
            + "LUTEAL 标签（现行引擎按逐日锚点——当时已登记、HealthKit 180 天回看之内的起点——在行上打的标签）对真黄体：\n\n"
            + table(["记录状态", "打了 LUTEAL 的夜", "真黄体夜", "精确率", "召回率"], labelRows)
            + "\n只数真实行（占位行没有标签）。未记录的女性引擎没有锚点、不打标签；激素避孕有记录者把撤退性出血登记为经期，"
            + "现行引擎照样按周期后半打 LUTEAL（没有真黄体，精确率无定义时记「—」）。\n\n"
    }

    // MARK: - W：高原行与夏令时

    static func confounders(_ results: ReplayResults) -> String {
        let tally = results.confounders
        guard !tally.segments.isEmpty else { return "" }
        let rows = ConfounderSegment.allCases.compactMap { kind -> [String]? in
            guard let counts = tally.segments[kind] else { return nil }
            func per100(_ count: Int) -> String {
                counts.segments > 0 ? fixed(100 * Double(count) / Double(counts.segments), 1) : "—"
            }
            return [
                kind.title, "\(counts.segments)", "\(counts.nights)",
                per100(counts.redEvents), per100(counts.controlRedEvents),
                per100(counts.yellowClusters), per100(counts.controlYellowClusters),
                percent(share(counts.travelLabeledNights, of: counts.nightsWithRows)),
                "—",
            ]
        }
        return "### W. 高原行与夏令时：段内的红色、黄簇与标签（高原 = `.altitudeTrips` 对成对空跑；夏令时 = 空跑里对提前 28 夜的同长窗）\n\n"
            + table(
                [
                    "段", "段数", "段内夜数", "红色事件 / 100 段（= 无意义推送）", "对照", "黄簇 / 100 段", "对照",
                    "段内 TRAVEL 标签", "ALTITUDE 标签（T15 起）",
                ],
                rows
            )
            + "\n窗 = 段首到段尾 + 2 夜；红色事件 7 天合并、按「窗内开始」计。高原段内 SpO₂ −3.5 点 / 千米、睡眠 RHR +12 bpm / 千米"
            + "（1500 m 以上部分，逐夜 × 0.8^k）、呼吸率 +0.3…1.2 rpm；跨时区的段生产序列器打 TRAVEL（阈值 ×1.5、不单独触发），"
            + "不跨时区的段现在没有任何标签。ALTITUDE 标签的灵敏度（段内第 2 夜）与空跑误标段数由 T15 加。\n\n"
    }

    // MARK: - X：白天零步心率与跨源 RHR

    static func daytimeHeart(_ results: ReplayResults) -> String {
        let tally = results.daytimeHeart
        guard tally.users > 0 else { return "" }
        let offsets = tally.offsets.sorted()
        let learned = tally.learnedMinusLongRun.map(abs).sorted()
        let structural = tally.longRunMinusStructural.sorted()
        let delays = tally.stepFlagDelays.sorted().map(Double.init)
        let personYears = Double(tally.crossSourceDays) / 365.25
        let rows: [[String]] = [
            ["零步心率：个人偏移（零步 − 睡眠 RHR 基线）", "均值 \(fixed(mean(offsets), 2)) bpm（中位 \(fixed(quantile(offsets, 0.5), 1))、\(tally.users) 人）"],
            ["零步心率：有值的天", "\(percent(share(tally.validDays, of: tally.days)))（手表基本不记白天心率的用户 \(tally.nonRecordingUsers)/\(tally.users)）"],
            ["零步心率：空跑对滞后基线的 z", "SD \(fixed(tally.z.sd))、z ≥ 2 占 \(percent(tally.z.beyondTwoShare))（\(tally.z.count) 天）"],
            ["感染簇首夜前 1–2 天 z ≥ 2（急性注入）", "\(tally.prodromeHits)/\(tally.infectionClusters)（\(percent(share(tally.prodromeHits, of: tally.infectionClusters)))）"],
            ["饮酒次日 z ≥ 2（空跑）", "\(tally.drinkingHits)/\(tally.drinkingDays)（\(percent(share(tally.drinkingHits, of: tally.drinkingDays)))）"],
            ["其余天 z ≥ 2（空跑）", "\(tally.otherHits)/\(tally.otherDays)（\(percent(share(tally.otherHits, of: tally.otherDays)))）"],
            [
                "跨源：前 56 个日学到的偏移对长程真值的绝对误差",
                "中位 \(fixed(quantile(learned, 0.5), 2)) bpm、P90 \(fixed(quantile(learned, 0.9), 2))（\(learned.count) 人）",
            ],
            [
                "跨源：长程真值 − 结构真值（个人偏移 − Apple 差）",
                "中位 \(fixed(quantile(structural, 0.5), 2)) bpm（四分位 \(fixed(quantile(structural, 0.25), 2))–\(fixed(quantile(structural, 0.75), 2))）",
            ],
            [
                "跨源（现行固定带 [0, 10]）：空跑被判「不一致」",
                "\(percent(share(tally.inconsistentDays, of: tally.crossSourceDays))) 的天、\(fixed(personYears > 0 ? Double(tally.inconsistentSegments) / personYears : nil, 2)) 段 / 人年",
            ],
            [
                "WHOOP 阶跃 +6 bpm：被判「不一致」",
                "\(tally.stepsFlagged)/\(tally.steps) 人；延迟中位 \(fixed(quantile(delays, 0.5), 0)) 天；阶跃后 112 夜被判的天 \(percent(share(tally.postStepFlaggedDays, of: tally.postStepDays)))",
            ],
            [
                "WHOOP 阶跃后 112 夜的红色事件",
                "\(tally.postStepRedEvents)（其中落在「不一致」日、推送被挡 \(tally.postStepRedEventsOnFlaggedDays)）；成对空跑同窗 \(tally.pairedNullPostStepRedEvents)",
            ],
        ]
        return "### X. 白天零步心率与跨源 RHR（生产口径；阶段 7 人群）\n\n"
            + table(["量", "值"], rows)
            + "\n零步心率 z 的滞后基线与夜间同一窗形（第 d−21…d−7 天，≥ 8 个值，1.4826 × MAD）；「首夜前 1–2 天」取簇首夜前的两个白天任一。"
            + "跨源检查是生产的 `CrossSourceRHRCheck`（28 日窗两源均值之差、连续 14 天越出 [0, 10] 即不一致），逐日按当日可见的数据跑。"
            + "学到的偏移用 R-P7-22 的学习期（前 56 个有 D 的日的中位）作参考学习器，T5 实现后在这里对照。\n\n"
    }

    // MARK: - AA：行为真值（T25 加检验部分）

    static func behaviorTruth(_ results: ReplayResults) -> String {
        let tally = results.behaviorTruth
        guard tally.users > 0 else { return "" }
        func average(_ sum: Int, _ count: Int) -> String {
            count > 0 ? fixed(Double(sum) / Double(count), 2) : "—"
        }
        let personYears = Double(tally.nights) / 365.25
        let rows: [[String]] = [
            ["用 journal 的用户", "\(tally.journalUsers)/\(tally.users)"],
            ["饮酒夜（用 journal 的人里被登记）", "\(percent(share(tally.drinkingNights, of: tally.nights))) 的夜（\(percent(share(tally.loggedDrinkingNights, of: tally.journalDrinkingNights)))）"],
            ["晚间咖啡因夜（被登记）", "\(percent(share(tally.lateCaffeineNights, of: tally.nights)))（\(tally.loggedLateCaffeineNights) 夜）"],
            ["晚锻炼夜（占前一白天训练的夜）", "\(percent(share(tally.lateWorkoutNights, of: tally.trainingDayNights)))"],
            ["掷币（零效应，全部登记）", "\(percent(share(tally.coinFlipNights, of: tally.nights))) 的夜"],
            ["早上打卡", "\(percent(share(tally.checkIns, of: tally.mornings))) 的早上；感觉均分 \(average(tally.feelSum, tally.checkIns))"],
            ["饮酒次晨 / 感染簇内的感觉均分", "\(average(tally.afterDrinkingFeelSum, tally.afterDrinkingCheckIns)) / \(average(tally.infectionFeelSum, tally.infectionCheckIns))"],
            [
                "身体不适标签",
                "空跑无效应标签 \(fixed(personYears > 0 ? Double(tally.spuriousUnwellTags) / personYears : nil, 2)) 次 / 人年；急性注入里被标的感染簇 \(percent(share(tally.taggedInfectionClusters, of: tally.infectionClusters)))",
            ],
        ]
        return "### AA. 行为关联的真值（行为、打卡、身体不适标签；检验部分在 T25）\n\n" + table(["量", "值"], rows)
            + "\n行为真值与打卡模型是产品假设（计划 Task 2），只供关联检验与一致率的测试用，不作任何参数的依据。\n\n"
    }

    // MARK: - AB：急性诊断

    static func acuteDiagnostics(_ results: ReplayResults) -> String {
        let tally = results.acuteDiagnostics
        guard !tally.phi.isEmpty else { return "" }
        func biases(_ estimate: (PhiEstimate) -> Double?) -> [Double] {
            tally.phi.compactMap { phi in estimate(phi).map { $0 - phi.truePhi } }.sorted()
        }
        func row(_ title: String, _ estimate: @escaping (PhiEstimate) -> Double?) -> [String] {
            let values = tally.phi.compactMap(estimate).sorted()
            let bias = biases(estimate)
            return [
                title, "\(values.count)", fixed(quantile(values, 0.5)),
                "\(fixed(quantile(bias, 0.5)))（四分位 \(fixed(quantile(bias, 0.25)))–\(fixed(quantile(bias, 0.75)))）",
            ]
        }
        let truePhis = tally.phi.map(\.truePhi).sorted()
        let phiRows = [
            ["真 φ（特质）", "\(truePhis.count)", fixed(quantile(truePhis, 0.5)), "—"],
            row("生产拼接估计（干净 z 按行序拼接）", \.concatenated),
            row("相邻对估计 r₁（干净 z，日历相邻）", \.adjacent),
            row("相邻对 + 向 0.4 收缩（n₀ = 30）", { $0.shrunkAdjacent }),
            row("AR(1) 噪声本身·拼接（同一掩码）", \.noiseConcatenated),
            row("AR(1) 噪声本身·相邻对（同一掩码）", \.noiseAdjacent),
        ]
        var channelRows: [[String]] = []
        let channelTitles: [AcuteChannel: String] = [
            .sleepRHR: "睡眠 RHR", .respiratoryRate: "呼吸率", .skinTemp: "皮温", .lnRMSSD: "ln rMSSD（z ≤ −2）",
        ]
        for data in [ReplayScenario.DataVariant.production, .noiseOnly] {
            guard let channels = tally.channels[data] else { continue }
            for channel in AcuteChannel.allCases {
                guard let moments = channels[channel] else { continue }
                channelRows.append([
                    ReplayScenario(effects: .none, data: data).title, channelTitles[channel] ?? channel.rawValue, "\(moments.count)",
                    fixed(moments.sd), percent(moments.beyondTwoShare),
                ])
            }
        }
        let perUser = results.perUserRedEventRates().sorted()
        return "### AB. 急性诊断：φ 的估计、干净夜 z 的刻度、校准后的实际 ARL0（生产口径空跑）\n\n"
            + table(["φ", "人数", "中位", "对真 φ 的偏差：中位（四分位）"], phiRows)
            + "\n干净夜 = 有效标签不含 R0 / EXOGENOUS / TRANSIENT_IMMUNE、有 RHR 基线 z（与校准残差同一口径）；z 裁到 ±3（R-14-4）。"
            + "「AR(1) 噪声本身」两行在同一组干净夜上对生成用的 AR(1) 噪声估，只量估计器；引擎 z 那几行另含滞后基线（第 t−21…t−7 夜的中位）"
            + "带来的相邻夜相关。收缩是 T10 的公式（R-P7-13），这里只是实验室参考版，引擎未用。\n\n"
            + table(["空跑", "通道", "干净夜", "z 的 SD", "恶化方向越过 2"], channelRows)
            + "\n校准 \(tally.calibrations) 次；校准后到下一次越阈的暴露 \(tally.atRiskRows) 天、越阈 \(tally.crossings) 次，"
            + "实际 ARL0 ≈ \(fixed(tally.arl0, 0)) 天（设计 \(fixed(EngineParameters.CUSUM.targetARL0Days, 0)) 天；右删失指数模型，截尾到下一次校准）。"
            + "每人红色事件率（每激活人年）：P10 \(fixed(quantile(perUser, 0.1)))、中位 \(fixed(quantile(perUser, 0.5)))、"
            + "P90 \(fixed(quantile(perUser, 0.9)))、最大 \(fixed(perUser.last))。\n\n"
    }

    // MARK: - AD：心肺通道（模型部分；T18 加发现率与检出）

    static func cardio(_ results: ReplayResults) -> String {
        let tally = results.cardio
        guard tally.users > 0 else { return "" }
        let walking = tally.walkingInjectionDeltas
        let recovery = tally.recoveryInjectionDeltas
        let rows: [[String]] = [
            [
                "步行平均心率", percent(share(tally.walkingDays, of: tally.days)),
                fixed(CardioTally.differenceNoise(squares: tally.walkingDifferenceSquares, count: tally.walkingDifferences)),
                "\(fixed(mean(walking), 2))（\(walking.count) 人）", "+4",
            ],
            [
                "一分钟心率恢复", percent(share(tally.recoveryDays, of: tally.days)),
                fixed(CardioTally.differenceNoise(squares: tally.recoveryDifferenceSquares, count: tally.recoveryDifferences)),
                "\(fixed(mean(recovery), 2))（\(recovery.count) 人）", "−4",
            ],
        ]
        return "### AD. 心肺通道：步行平均心率与心率恢复（模型；空跑发现率与检出在 T18）\n\n"
            + table(["通道", "有值的天", "差分噪声 √(Var(Δx)/2)，bpm", "VO2 大幅度下降注入保持段：注入 − 空跑，bpm", "设计值"], rows)
            + "\n步行心率只在当天步数 ≥ 3000 且手表记了白天心率时有；心率恢复只在训练日的一半有。注入与慢变化场景的 VO2 max −4 同一时点、"
            + "系数 1 bpm / (mL/kg/min)。\n\n"
    }

    // MARK: - 小工具

    static func share(_ part: Int, of whole: Int) -> Double? {
        whole > 0 ? Double(part) / Double(whole) : nil
    }

    static func mean(_ values: [Double]) -> Double? {
        values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }

    static func ratio(_ clusters: [(sum: Double, count: Int)]) -> Double? {
        let count = clusters.reduce(0) { $0 + $1.count }
        return count > 0 ? clusters.reduce(0) { $0 + $1.sum } / Double(count) : nil
    }

    static func fixedRange(_ range: ClosedRange<Double>, _ digits: Int) -> String {
        fixed(range.lowerBound, digits) + " … " + fixed(range.upperBound, digits)
    }
}
