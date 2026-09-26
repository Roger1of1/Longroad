import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

@Suite("RobustBaseline 滞后稳健基线")
struct RobustBaselineTests {

    // MARK: - 夹具

    /// 固定纪元起点，引擎内外都不用 Date()。每行相隔 1 天。
    private static let epoch: TimeInterval = 1_700_000_000

    /// 构造一行。全部 21 个存储属性显式传入，按契约声明顺序。
    private func row(
        _ day: Int,
        rhr: Double? = nil,
        rr: Double? = nil,
        skin: Double? = nil,
        ln: Double? = nil,
        isScored: Bool = true,
        isCalibrating: Bool = false,
        labels: Set<ContextLabel> = []
    ) -> FeatureRow {
        FeatureRow(
            cycleID: CycleID("c\(day)"),
            cycleStart: Date(timeIntervalSince1970: Self.epoch + Double(day) * 86_400),
            timezoneOffset: 0,
            labels: labels,
            lnRMSSD: ln,
            sleepRHR: rhr,
            spo2: nil,
            skinTemp: skin,
            isCalibrating: isCalibrating,
            isScored: isScored,
            totalSleepTime: nil,
            remTime: nil,
            slowWaveTime: nil,
            respiratoryRate: rr,
            sleepOnset: nil,
            sleepEnd: nil,
            strain: nil,
            steps: nil,
            walkingSpeed: nil,
            vo2Max: nil,
            standHours: nil
        )
    }

    /// 30 行，sleepRHR(i) = 50 + 0.5·i，严格递增。
    /// t = 29 时窗口 = 8...22，中位数 = rhr(15) = 57.5，MAD = median(0.5·|i−15|, i∈8...22) = 2.0。
    /// 严格递增的意义：窗口错位一格中位数就变（7...21→57.0，9...23→58.0，8...23→57.75，7...22→57.25）。
    private func linearRHRRows() -> [FeatureRow] {
        (0..<30).map { row($0, rhr: 50 + 0.5 * Double($0)) }
    }

    /// 110 行，skinTemp(i) = 33.00 + 0.001·i 的缓慢背景漂移（其 60 日滚动中位数会被逐值去趋势精确
    /// 抵消——纯线性漂移下去趋势后 MAD 恒为 0，这正是「逐值去趋势对线性趋势是精确的」这件事本身，
    /// 也是本任务修正前「整窗减同一常数」不会露馅的原因：常数漂移谁都能减掉）。
    /// 为了让去趋势后 MAD ≠ 0（否则皮温通道会因「常数序列没有尺度」缺席），在 t−21...t−7 这 15 夜
    /// （下标 68...82）另外叠加 −0.07 + 0.01·k（k = 0...14，对称、中位数为 0）的扰动；
    /// 第 89 夜（t）再整体 +0.5 °C 模拟发热尖峰。
    private func driftingSkinRows() -> [FeatureRow] {
        var rows = (0..<110).map { row($0, skin: 33.0 + 0.001 * Double($0)) }
        for k in 0...14 {
            let day = 68 + k
            rows[day] = row(day, skin: 33.0 + 0.001 * Double(day) + (-0.07 + 0.01 * Double(k)))
        }
        rows[89] = row(89, skin: 33.0 + 0.001 * 89 + 0.5)
        return rows
    }

    /// 40 行，皮温背景全部是常量 33.00（趋势永远是 33.00，ties，对单点扰动稳健），
    /// t−21...t−7 窗内 15 夜按 33.00 + 0.01·k（k = 0...14）区分。用于精确钉住「某夜自己的 60 日趋势
    /// 历史是否 ≥14」这件事：窗口最靠前的几夜历史尚短，会被逐值剔除，但不影响皮温通道整体
    /// （剩余样本只要 ≥ `minimumValidNights`）。
    private func boundarySkinRows(t: Int) -> [FeatureRow] {
        var rows = (0..<40).map { row($0, skin: 33.00) }
        let windowStart = t - 21
        for k in 0...14 {
            let day = windowStart + k
            rows[day] = row(day, skin: 33.00 + 0.01 * Double(k))
        }
        rows[t] = row(t, skin: 33.00 + 0.5)
        return rows
    }

    /// 浮点近似相等（全局约束：abs(a−b) <= tol）。容差在每处断言旁说明。
    private func isApproximatelyEqual(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
        abs(a - b) <= tolerance
    }

    // MARK: - 窗口与 z

    @Test("窗口取 rows[t−21...t−7] 的中位数与 MAD，第 t 夜 +4 bpm 的 z 与手算一致")
    func windowMedianMADAndZ() throws {
        var rows = linearRHRRows()
        // 哨兵：窗口两侧紧邻的行放极端值，窗口多取一格就会污染中位数。
        rows[7] = row(7, rhr: 200)
        rows[23] = row(23, rhr: 200)
        rows[29] = row(29, rhr: 57.5 + 4)

        let a = try #require(RobustBaseline.assess(rows: rows, at: 29))
        #expect(a.validNights == 15)
        let median = try #require(a.median[.sleepRHR])
        let mad = try #require(a.mad[.sleepRHR])
        let z = try #require(a.z[.sleepRHR])
        // 容差 1e-9：输入是 0.5 的整数倍，中位数与 MAD 在二进制下精确，只防实现里多余的浮点运算。
        #expect(isApproximatelyEqual(median, 57.5, tolerance: 1e-9))
        #expect(isApproximatelyEqual(mad, 2.0, tolerance: 1e-9))
        // 手算：z = (61.5 − 57.5) / (1.4826 × 2.0) = 4 / 2.9652 = 1.3489815189531904
        #expect(isApproximatelyEqual(z, 1.3489815189531904, tolerance: 1e-9))
    }

    @Test("t 越界或 t−21 < 0（窗口不完整）返回 nil，t = 21 起窗口完整")
    func incompleteWindowOrOutOfRangeReturnsNil() throws {
        let rows = linearRHRRows()
        #expect(RobustBaseline.assess(rows: rows, at: -1) == nil)
        #expect(RobustBaseline.assess(rows: rows, at: 30) == nil)
        #expect(RobustBaseline.assess(rows: rows, at: 20) == nil)
        // t = 21：窗口 0...14，15 个下标，全部有效，中位数 = rhr(7) = 53.5
        let a = try #require(RobustBaseline.assess(rows: rows, at: 21))
        #expect(a.validNights == 15)
        let median = try #require(a.median[.sleepRHR])
        #expect(isApproximatelyEqual(median, 53.5, tolerance: 1e-9))
    }

    // MARK: - 有效夜规则（R-1-3：最少 10）

    @Test("有效夜 9 返回 nil，有效夜 10 建立基线且中位数按剩余 10 个值算")
    func minimumValidNightsIsTen() throws {
        var rows = linearRHRRows()
        // 未打分的行即使有观测值也不算。抠掉 8...12 五行 → 剩 13...22 共 10 个值。
        for day in 8...12 {
            rows[day] = row(day, rhr: 50 + 0.5 * Double(day), isScored: false)
        }
        let ten = try #require(RobustBaseline.assess(rows: rows, at: 29))
        #expect(ten.validNights == 10)
        // 剩余 rhr(13)...rhr(22) = 56.5...61，中位数 = (rhr(17) + rhr(18)) / 2 = (58.5 + 59) / 2 = 58.75
        // MAD = median(|rhr(i) − 58.75|, i∈13...22) = median(2.25,1.75,1.25,0.75,0.25,0.25,0.75,1.25,1.75,2.25) = 1.25
        let median = try #require(ten.median[.sleepRHR])
        let mad = try #require(ten.mad[.sleepRHR])
        #expect(isApproximatelyEqual(median, 58.75, tolerance: 1e-9))
        #expect(isApproximatelyEqual(mad, 1.25, tolerance: 1e-9))

        // 再抠一行 → 9 个有效夜 → nil（若门槛仍是 14，上面的 10 会失败；若门槛是 9，这里会失败）
        rows[13] = row(13, rhr: 56.5, isScored: false)
        #expect(RobustBaseline.assess(rows: rows, at: 29) == nil)
    }

    @Test("带 EXOGENOUS / TRANSIENT_IMMUNE / TRAVEL 的夜不进窗口（R-7-1）",
          arguments: [ContextLabel.exogenous, .transientImmune, .travel])
    func excludedLabelsLeaveWindow(label: ContextLabel) throws {
        var rows = linearRHRRows()
        // 第 22 行带标签且值极端：若被错误纳入，15 个值的第 8 小仍是 rhr(15)=57.5；正确剔除后 14 个值中位数是 57.25
        rows[22] = row(22, rhr: 200, labels: [label])
        let a = try #require(RobustBaseline.assess(rows: rows, at: 29))
        #expect(a.validNights == 14)
        let median = try #require(a.median[.sleepRHR])
        let mad = try #require(a.mad[.sleepRHR])
        #expect(isApproximatelyEqual(median, 57.25, tolerance: 1e-9))
        // 剔除 rhr(22) 后 MAD = median(|rhr(i) − 57.25|, i∈8...21) = 1.75
        #expect(isApproximatelyEqual(mad, 1.75, tolerance: 1e-9))
    }

    @Test("TRAINING / LATE / WEEKEND 夜照常进窗口（它们归 R0 调阈，不归基线）",
          arguments: [ContextLabel.training, .late, .weekend])
    func contextLabelsStayInWindow(label: ContextLabel) throws {
        var rows = linearRHRRows()
        rows[22] = row(22, rhr: 61, labels: [label])   // 61 = rhr(22)，值不变只加标签
        let a = try #require(RobustBaseline.assess(rows: rows, at: 29))
        #expect(a.validNights == 15)
        // 若被错误剔除，中位数会变成 57.25
        let median = try #require(a.median[.sleepRHR])
        #expect(isApproximatelyEqual(median, 57.5, tolerance: 1e-9))
    }

    @Test("labelOverrides 与行自带标签取并集：窗内改标剔除该夜，窗外改标与非剔除标签无影响；行自带剔除标签不会被 override 的非剔除标签替换掉")
    func labelOverridesMergeWithRowLabels() throws {
        var rows = linearRHRRows()
        rows[22] = row(22, rhr: 200)   // 行自身没有标签

        // 事后改标第 22 夜为 EXOGENOUS（R1 次夜确认写进 snapshot.relabels 的形式）→ 剔除 → 57.25
        let relabelled = try #require(RobustBaseline.assess(rows: rows, at: 29, labelOverrides: [22: .exogenous]))
        #expect(relabelled.validNights == 14)
        let relabelledMedian = try #require(relabelled.median[.sleepRHR])
        #expect(isApproximatelyEqual(relabelledMedian, 57.25, tolerance: 1e-9))

        // 改标落在窗外（第 23 行）→ 第 22 行的 200 仍在窗内，15 个值第 8 小 = 57.5
        let outside = try #require(RobustBaseline.assess(rows: rows, at: 29, labelOverrides: [23: .exogenous]))
        #expect(outside.validNights == 15)
        let outsideMedian = try #require(outside.median[.sleepRHR])
        #expect(isApproximatelyEqual(outsideMedian, 57.5, tolerance: 1e-9))

        // 改标是非剔除标签（TRAINING）→ 不剔除 → 57.5
        let training = try #require(RobustBaseline.assess(rows: rows, at: 29, labelOverrides: [22: .training]))
        #expect(training.validNights == 15)
        let trainingMedian = try #require(training.median[.sleepRHR])
        #expect(isApproximatelyEqual(trainingMedian, 57.5, tolerance: 1e-9))

        // 审查发现 4：行自身已带 EXOGENOUS（剔除性），override 传的是 TRAINING（非剔除性）——
        // 若实现把 override 当「替换」而不是「并集」，会错误地把这夜救回来（57.5）；
        // 并集语义下 EXOGENOUS 仍在，继续剔除（57.25）。
        var mergeRows = linearRHRRows()
        mergeRows[22] = row(22, rhr: 200, labels: [.exogenous])
        let merged = try #require(RobustBaseline.assess(rows: mergeRows, at: 29, labelOverrides: [22: .training]))
        #expect(merged.validNights == 14)
        let mergedMedian = try #require(merged.median[.sleepRHR])
        #expect(isApproximatelyEqual(mergedMedian, 57.25, tolerance: 1e-9))
    }

    @Test("窗内某夜该通道为 nil：validNights 不减（行级），该通道有效值减一；减到 9 则通道缺席")
    func nilObservationCountsAgainstChannelNotNights() throws {
        var rows = linearRHRRows()
        // 抠掉 18...22 五个值 → RHR 剩 rhr(8)...rhr(17) 共 10 个，中位数 = (rhr(12) + rhr(13)) / 2 = 56.25
        for day in 18...22 {
            rows[day] = row(day, rhr: nil)
        }
        let a = try #require(RobustBaseline.assess(rows: rows, at: 29))
        #expect(a.validNights == 15)   // 行仍已打分、无标签，所以行级有效夜不变
        let median = try #require(a.median[.sleepRHR])
        #expect(isApproximatelyEqual(median, 56.25, tolerance: 1e-9))

        // 再抠一个：RHR 只剩 9 个有效值，而 RHR 是唯一通道 → 整体 nil；validNights 仍是 15 但救不了它
        rows[17] = row(17, rhr: nil)
        #expect(RobustBaseline.assess(rows: rows, at: 29) == nil)
    }

    // MARK: - MAD = 0

    @Test("MAD 为 0 的通道缺席（常数序列没有尺度），其他通道照常")
    func zeroMADChannelAbsent() throws {
        let rows = (0..<30).map { row($0, rhr: 50 + 0.5 * Double($0), rr: 15.0) }
        let a = try #require(RobustBaseline.assess(rows: rows, at: 29))
        #expect(a.z[.sleepRHR] != nil)
        #expect(a.z[.respiratoryRate] == nil)
        #expect(a.median[.respiratoryRate] == nil)
        #expect(a.mad[.respiratoryRate] == nil)
        #expect(a.validNights == 15)
    }

    @Test("所有通道 MAD 都为 0 时返回 nil")
    func allChannelsZeroMADReturnsNil() {
        let rows = (0..<30).map { row($0, rhr: 55, rr: 15, skin: 33.5, ln: 3.8) }
        #expect(RobustBaseline.assess(rows: rows, at: 29) == nil)
    }

    // MARK: - 当夜观测

    @Test("当夜观测缺失：z 缺席，但 median / mad 仍在字典里")
    func missingObservationTonightOmitsZKeepsBaseline() throws {
        var rows = linearRHRRows()
        rows[29] = row(29, rhr: nil)
        let a = try #require(RobustBaseline.assess(rows: rows, at: 29))
        #expect(a.z.isEmpty)
        let median = try #require(a.median[.sleepRHR])
        let mad = try #require(a.mad[.sleepRHR])
        #expect(isApproximatelyEqual(median, 57.5, tolerance: 1e-9))
        #expect(isApproximatelyEqual(mad, 2.0, tolerance: 1e-9))
    }

    @Test("lnRMSSD 的 z 不翻转符号：低于基线为负，下游 R1 用 ≤ −2 判定")
    func lnRMSSDSignNotFlipped() throws {
        // ln(i) = 3.5 + 0.02·i；窗口 8...22 中位数 = ln(15) = 3.8，MAD = 0.02 × 4 = 0.08
        var rows = (0..<30).map { row($0, ln: 3.5 + 0.02 * Double($0)) }
        rows[29] = row(29, ln: 3.5)
        let a = try #require(RobustBaseline.assess(rows: rows, at: 29))
        let median = try #require(a.median[.lnRMSSD])
        let mad = try #require(a.mad[.lnRMSSD])
        let z = try #require(a.z[.lnRMSSD])
        // 容差 1e-9：0.02 的倍数在二进制下有 ~1e-16 的舍入，除以 0.08 后放大到 ~1e-14，远小于容差
        #expect(isApproximatelyEqual(median, 3.8, tolerance: 1e-9))
        #expect(isApproximatelyEqual(mad, 0.08, tolerance: 1e-9))
        // 手算：z = (3.5 − 3.8) / (1.4826 × 0.08) = −0.3 / 0.118608 = −2.5293403480372425
        #expect(isApproximatelyEqual(z, -2.5293403480372425, tolerance: 1e-9))
        #expect(z < 0)
    }

    // MARK: - 皮温去趋势（审查发现 1：逐值去趋势，不是整窗减同一常数）

    @Test("皮温逐日先减自己的 60 日滚动中位数再算 z：去趋势后 MAD ≠ 0，median 加回 t 时刻趋势")
    func skinTempDetrended() throws {
        // 本任务起草期审查发现 1 指出「整窗减 t−14 处一个常数」不改变 MAD、等于没去趋势；修正为
        // 逐值减「各自那天」的 60 日滚动中位数后，15 个数各自的趋势不再相同，不能再像 RHR 那样心算
        // 中位数/MAD。以下期望值由与本文件同构的参考实现（逐值去趋势 + 60 下标滚动中位数）算出，
        // 并额外与「整窗减常数」的旧算法版本对照过——两者结果不同（旧算法 mad=0.044、z=7.695，
        // 新算法 mad=0.04、z=8.465），证明这条测试确实在检验「去趋势」本身，不是恰好碰上退化情形。
        let rows = driftingSkinRows()
        let a = try #require(RobustBaseline.assess(rows: rows, at: 89))
        #expect(a.validNights == 15)
        let median = try #require(a.median[.skinTemp])
        let mad = try #require(a.mad[.skinTemp])
        let z = try #require(a.z[.skinTemp])
        #expect(isApproximatelyEqual(median, 33.087, tolerance: 1e-9))
        #expect(isApproximatelyEqual(mad, 0.04, tolerance: 1e-9))
        #expect(isApproximatelyEqual(z, 8.464859031431372, tolerance: 1e-9))

        // 典型范围在原始单位上：不放宽 = median ± 2·MAD；女性用户放宽到 ±0.3 °C（规格 7.1「女性用户」）
        let plain = try #require(a.typicalRange(for: .skinTemp))
        #expect(isApproximatelyEqual(plain.lowerBound, 33.007, tolerance: 1e-9))
        #expect(isApproximatelyEqual(plain.upperBound, 33.167, tolerance: 1e-9))
        let female = try #require(a.typicalRange(
            for: .skinTemp, minimumHalfWidth: EngineParameters.Baseline.femaleSkinTempMinimumHalfWidth))
        #expect(isApproximatelyEqual(female.lowerBound, 32.787, tolerance: 1e-9))
        #expect(isApproximatelyEqual(female.upperBound, 33.387, tolerance: 1e-9))
    }

    @Test("皮温窗剔除 EXOGENOUS/TRANSIENT_IMMUNE/TRAVEL 夜；labelOverrides 与自带标签同样生效（R-7-1、R-8-4）")
    func skinTempTrendExcludesLabelledNights() throws {
        // 第 75 夜（窗口正中，k=7）给 200 °C 极端值：
        //   不贴标签、不改标 → 错误纳入 → validNights 15、median ≈ 33.0975（被极端值显著拉高）
        //   贴 TRAVEL 标签 → 正确剔除 → validNights 14、median ≈ 33.086749999999995
        //   不贴标签但用 labelOverrides 覆盖为 TRAVEL → 结果与「贴标签」逐位相同（R-8-4：改标只影响
        //   后续基线窗，这里验证的是「改标确实生效」，不是「改标与原生标签有差异」）
        // 三者在 1e-9 容差下两两可分，由参考实现逐位核对。
        var labelledRows = driftingSkinRows()
        labelledRows[75] = row(75, skin: 200.0, labels: [.travel])
        let labelled = try #require(RobustBaseline.assess(rows: labelledRows, at: 89))
        #expect(labelled.validNights == 14)
        let labelledMedian = try #require(labelled.median[.skinTemp])
        let labelledMAD = try #require(labelled.mad[.skinTemp])
        let labelledZ = try #require(labelled.z[.skinTemp])
        #expect(isApproximatelyEqual(labelledMedian, 33.086749999999995, tolerance: 1e-9))
        #expect(isApproximatelyEqual(labelledMAD, 0.040749999999999176, tolerance: 1e-9))
        #expect(isApproximatelyEqual(labelledZ, 8.313202060052252, tolerance: 1e-9))

        var overrideRows = driftingSkinRows()
        overrideRows[75] = row(75, skin: 200.0)   // 行自身不带任何标签
        let overridden = try #require(
            RobustBaseline.assess(rows: overrideRows, at: 89, labelOverrides: [75: .travel])
        )
        #expect(overridden.validNights == 14)
        let overriddenMedian = try #require(overridden.median[.skinTemp])
        #expect(isApproximatelyEqual(overriddenMedian, labelledMedian, tolerance: 1e-9))

        var unlabelledRows = driftingSkinRows()
        unlabelledRows[75] = row(75, skin: 200.0)
        let wronglyIncluded = try #require(RobustBaseline.assess(rows: unlabelledRows, at: 89))
        #expect(wronglyIncluded.validNights == 15)
        let wronglyIncludedMedian = try #require(wronglyIncluded.median[.skinTemp])
        #expect(isApproximatelyEqual(wronglyIncludedMedian, 33.0975, tolerance: 1e-9))
    }

    @Test("皮温 60 日趋势有效值门槛精确为 14（R-7-2）：窗口最靠前几夜自己的趋势历史不足会被逐值剔除")
    func skinTempTrendMinimumValidNightsIsExactlyFourteen() throws {
        // t=33：windowStart=12，该夜自己的 60 日趋势窗 = rows[0...12]，13 个下标 < 14 → 该夜从去趋势
        //       样本里剔除，剩 14 夜参与，median = 33.075、MAD = 0.035。
        let t33 = try #require(RobustBaseline.assess(rows: boundarySkinRows(t: 33), at: 33))
        #expect(t33.validNights == 15)   // 行级有效夜不受影响，只是该夜的皮温趋势本身算不出
        let median33 = try #require(t33.median[.skinTemp])
        let mad33 = try #require(t33.mad[.skinTemp])
        #expect(isApproximatelyEqual(median33, 33.075, tolerance: 1e-9))
        #expect(isApproximatelyEqual(mad33, 0.035, tolerance: 1e-9))

        // t=34：windowStart=13，该夜自己的趋势窗 = rows[0...13]，恰好 14 个下标 → 保留，15 夜全部参与，
        //       median = 33.07、MAD = 0.04。若门槛误为 13（提前一天达标）或 15（多等一天）都会导致
        //       上面 t=33 或这里 t=34 的断言之一失败。
        let t34 = try #require(RobustBaseline.assess(rows: boundarySkinRows(t: 34), at: 34))
        #expect(t34.validNights == 15)
        let median34 = try #require(t34.median[.skinTemp])
        let mad34 = try #require(t34.mad[.skinTemp])
        #expect(isApproximatelyEqual(median34, 33.07, tolerance: 1e-9))
        #expect(isApproximatelyEqual(mad34, 0.04, tolerance: 1e-9))

        // t=32：windowStart=11，窗口最早两夜自己的趋势历史只有 12、13 天，都被剔除，剩 13 夜参与，
        //       median = 33.08、MAD = 0.03——与 t=33（剔 1 夜）、t=34（不剔）三个结果两两可分，
        //       精确定位门槛在 14 而不是任何相邻的整数。
        let t32 = try #require(RobustBaseline.assess(rows: boundarySkinRows(t: 32), at: 32))
        #expect(t32.validNights == 15)
        let median32 = try #require(t32.median[.skinTemp])
        let mad32 = try #require(t32.mad[.skinTemp])
        #expect(isApproximatelyEqual(median32, 33.08, tolerance: 1e-9))
        #expect(isApproximatelyEqual(mad32, 0.03, tolerance: 1e-9))
    }

    @Test("rollingMedian 窗口是 rows[max(0,end−59)...end]，60 个下标（审查发现 2/3：不是 61）")
    func rollingMedianWindowIsSixtyIndices() throws {
        // 纯线性序列 skin(i) = 33 + 0.1·i：60 个下标（偶数）的中位数是中间两个的平均，
        // 59 或 61 个下标（奇数，窗口少取/多取一天）会退化成单个中间值——三者精确相差 0.05 的整数倍，
        // 不会被舍入抵消。这条直接调用 internal 的 rollingMedian，绕开 assess() 的稳健统计量
        // （单点边界差异经常被全窗中位数吸收，见该函数的文档注释），专门钉住窗口长度本身。
        let rows = (0..<200).map { row($0, skin: 33.0 + 0.1 * Double($0)) }
        // end=150，正确窗口 rows[91...150]（60 个下标）：中位数 = (skin(120)+skin(121))/2 = (45.0+45.1)/2 = 45.05
        let trend = try #require(RobustBaseline.rollingMedian(rows: rows, endingAt: 150, overrides: [:]))
        #expect(isApproximatelyEqual(trend, 45.05, tolerance: 1e-9))
        // 若窗口误为 59（rows[92...150]，少一天）中位数会是单值 45.1；
        // 若误为 61（rows[90...150]，多一天，草稿的原始 bug）中位数会是单值 45.0。两者都与 45.05 可分。
    }

    // MARK: - 典型范围

    @Test("典型范围 = median ± 2·MAD；半宽下限只在大于 2·MAD 时生效；无基线的通道为 nil")
    func typicalRange() throws {
        let a = try #require(RobustBaseline.assess(rows: linearRHRRows(), at: 29))
        // 57.5 ± 2 × 2.0
        let plain = try #require(a.typicalRange(for: .sleepRHR))
        #expect(isApproximatelyEqual(plain.lowerBound, 53.5, tolerance: 1e-9))
        #expect(isApproximatelyEqual(plain.upperBound, 61.5, tolerance: 1e-9))
        // 下限 3 < 4，不生效
        let smallFloor = try #require(a.typicalRange(for: .sleepRHR, minimumHalfWidth: 3))
        #expect(isApproximatelyEqual(smallFloor.lowerBound, 53.5, tolerance: 1e-9))
        #expect(isApproximatelyEqual(smallFloor.upperBound, 61.5, tolerance: 1e-9))
        // 下限 5 > 4，生效 → 57.5 ± 5
        let bigFloor = try #require(a.typicalRange(for: .sleepRHR, minimumHalfWidth: 5))
        #expect(isApproximatelyEqual(bigFloor.lowerBound, 52.5, tolerance: 1e-9))
        #expect(isApproximatelyEqual(bigFloor.upperBound, 62.5, tolerance: 1e-9))
        #expect(a.typicalRange(for: .respiratoryRate) == nil)
    }

    // MARK: - 常量

    // MARK: - 阶段 3 Task 2：校准夜、黄体期分层、皮温下限、通道子集

    @Test("校准夜不进基线窗的有效夜计数：15 夜里 6 夜 user_calibrating → 有效 9 → nil；5 夜 → 有效 10 → 建立")
    func calibratingNightsLeaveWindow() throws {
        var rows = linearRHRRows()
        // 8...13 六夜校准（已打分、有观测），只靠 isDetectorEligible 剔除；若仍按 isScored 算，validNights 是 15。
        for day in 8...13 {
            rows[day] = row(day, rhr: 50 + 0.5 * Double(day), isCalibrating: true)
        }
        #expect(RobustBaseline.assess(rows: rows, at: 29) == nil)

        rows[13] = row(13, rhr: 56.5)
        let ten = try #require(RobustBaseline.assess(rows: rows, at: 29))
        #expect(ten.validNights == 10)
        // 剩余 rhr(13)...rhr(22)：中位数 58.75（与 minimumValidNightsIsTen 同一手算）
        let median = try #require(ten.median[.sleepRHR])
        #expect(isApproximatelyEqual(median, 58.75, tolerance: 1e-9))
    }

    @Test("第 t 夜自己是校准夜：median / mad 照常、z 为空（规格 5.7：校准夜不给检测器残差）")
    func calibratingTodayHasNoZ() throws {
        var rows = linearRHRRows()
        rows[29] = row(29, rhr: 90, isCalibrating: true)
        let a = try #require(RobustBaseline.assess(rows: rows, at: 29))
        #expect(a.validNights == 15)
        #expect(a.median[.sleepRHR] != nil)
        #expect(a.mad[.sleepRHR] != nil)
        #expect(a.z.isEmpty)
        // 对照：同一夜非校准 → z ≈ (90 − 57.5) / (1.4826 × 2) = 10.96
        rows[29] = row(29, rhr: 90)
        let z = try #require(RobustBaseline.assess(rows: rows, at: 29)?.z[.sleepRHR])
        #expect(z > 10)
    }

    /// 女性黄体期夹具：周期 28 天，第 d 夜相位 = d mod 28；黄体期（14...27）RHR 58、卵泡期（0...13）RHR 55，
    /// 各自叠加四级抖动 {+0.3, −0.1, +0.1, −0.3}（按 d mod 4，对称、四个水平保证任何子集的 MAD > 0）。
    /// 黄体期夜带 LUTEAL 标签。共 `days` 行。
    private static let lutealJitter: [Double] = [0.3, -0.1, 0.1, -0.3]

    private func lutealRHR(day: Int) -> Double {
        (day % 28 >= 14 ? 58 : 55) + Self.lutealJitter[day % 4]
    }

    private func lutealRows(days: Int) -> [FeatureRow] {
        (0..<days).map { day in
            row(day, rhr: lutealRHR(day: day), labels: day % 28 >= 14 ? [.luteal] : [])
        }
    }

    private let femaleOptions = BaselineOptions.forProfile(
        UserProfile(sex: .female, ageYears: 30, isRegularlyTrained: false, menstrualCycleLengthDays: 28)
    )

    @Test("LUTEAL 夜且分层开启：窗改为 rows[t−49...t−7] 里同为 LUTEAL 的夜，中位数是黄体期水平、|z| < 2；标准窗混入卵泡期夜时 z ≥ 2")
    func lutealStratifiedWindowUsesSamePhaseNights() throws {
        // t = 70：周期第 14 夜（黄体期首夜）。t−49...t−7 = 21...63：LUTEAL 夜 = 21...27（7 夜）+ 42...55（14 夜）= 21 夜。
        let rows = lutealRows(days: 71)
        #expect(rows[70].labels.contains(.luteal))
        let stratified = try #require(RobustBaseline.assess(rows: rows, at: 70, options: femaleOptions))
        #expect(stratified.validNights == 21)
        let median = try #require(stratified.median[.sleepRHR])
        #expect(isApproximatelyEqual(median, 58, tolerance: 0.3))   // 四级抖动内
        let z = try #require(stratified.z[.sleepRHR])
        #expect(abs(z) < EngineParameters.AcuteRules.rhrZTrigger)

        // 对照：标准选项（不分层）→ 窗 49...63 = 黄体期 49...55（7 夜）+ 卵泡期 56...63（8 夜）：
        // 中位数 = 第 8 小 = 最大的卵泡值 55.3，MAD = 0.6 → 当夜 58.1 的 z = 2.8 / (1.4826 × 0.6) ≈ 3.15 ≥ 2。
        let standard = try #require(RobustBaseline.assess(rows: rows, at: 70, options: .standard))
        #expect(standard.validNights == 15)
        let standardMedian = try #require(standard.median[.sleepRHR])
        #expect(isApproximatelyEqual(standardMedian, 55.3, tolerance: 1e-9))
        let standardZ = try #require(standard.z[.sleepRHR])
        #expect(isApproximatelyEqual(standardZ, 2.8 / (EngineParameters.Baseline.madToSigma * 0.6), tolerance: 1e-9))
        #expect(standardZ >= EngineParameters.AcuteRules.rhrZTrigger)
    }

    @Test("同相位夜不足 10 时退回标准窗：t = 21 分层窗 0...14 只有 1 个 LUTEAL 夜 → 标准窗；t = 42 分层窗 0...35 有 14 夜 → 分层；恰 10 夜用、9 夜退回")
    func lutealFallsBackToStandardWindowWhenFewerThanTen() throws {
        var rows = lutealRows(days: 71)
        // t = 21：周期第 21 夜（黄体期），分层窗 max(0, 21−49)...14 = 0...14 里只有第 14 夜是 LUTEAL → 退回标准窗 0...14
        let fallback = try #require(RobustBaseline.assess(rows: rows, at: 21, options: femaleOptions))
        #expect(fallback.validNights == 15)
        let fallbackMedian = try #require(fallback.median[.sleepRHR])
        #expect(isApproximatelyEqual(fallbackMedian, 55, tolerance: 0.3))   // 0...14：14 个卵泡夜 + 1 个黄体夜
        // 与标准选项逐位相同
        #expect(fallback == RobustBaseline.assess(rows: rows, at: 21, options: .standard))

        // t = 42（第 2 个黄体期首夜）：分层窗 max(0, 42−49)...35 = 0...35 里 LUTEAL = 14...27（14 夜）≥ 10 → 分层
        // （历史不足 49 天时窗起点截到 0，不整体放弃）
        let early = try #require(RobustBaseline.assess(rows: rows, at: 42, options: femaleOptions))
        #expect(early.validNights == 14)
        let earlyMedian = try #require(early.median[.sleepRHR])
        #expect(isApproximatelyEqual(earlyMedian, 58, tolerance: 0.3))

        // 分层窗里恰好 10 夜 → 用；9 夜 → 退回。t = 70 的 21 个 LUTEAL 夜里把 11 夜改成未打分。
        for day in 21...27 { rows[day] = row(day, rhr: 58, isScored: false) }
        for day in 42...45 { rows[day] = row(day, rhr: 58, isScored: false) }
        let exactlyTen = try #require(RobustBaseline.assess(rows: rows, at: 70, options: femaleOptions))
        #expect(exactlyTen.validNights == 10)
        rows[46] = row(46, rhr: 58, isScored: false)
        let nine = try #require(RobustBaseline.assess(rows: rows, at: 70, options: femaleOptions))
        #expect(nine.validNights == 15)   // 标准窗 49...63 全部可用
        #expect(nine == RobustBaseline.assess(rows: rows, at: 70, options: .standard))
    }

    @Test("分层只在第 t 夜带 LUTEAL 时生效：卵泡期夜与分层关闭时都用标准窗；labelOverrides 里的 LUTEAL 同样算")
    func stratificationRequiresLutealTonightAndOption() throws {
        let rows = lutealRows(days: 71)
        // t = 60：卵泡期（60 mod 28 = 4）→ 标准窗
        let follicular = try #require(RobustBaseline.assess(rows: rows, at: 60, options: femaleOptions))
        #expect(follicular == RobustBaseline.assess(rows: rows, at: 60, options: .standard))
        // t = 70 但分层关闭（男性档案）→ 标准窗
        let male = BaselineOptions.forProfile(
            UserProfile(sex: .male, ageYears: 30, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        )
        #expect(RobustBaseline.assess(rows: rows, at: 70, options: male)
                == RobustBaseline.assess(rows: rows, at: 70, options: .standard))
        // 第 70 行自身不带标签、由 override 补上 LUTEAL → 分层
        var unlabeled = rows
        unlabeled[70] = row(70, rhr: lutealRHR(day: 70))
        let viaOverride = try #require(
            RobustBaseline.assess(rows: unlabeled, at: 70, labelOverrides: [70: .luteal], options: femaleOptions)
        )
        #expect(viaOverride.validNights == 21)
    }

    @Test("女性皮温 z 分母不低于 0.3：MAD 极小的合成序列，z = (x − median) / 0.3 而不是 / (1.4826 × MAD)")
    func femaleSkinTempScaleFloor() throws {
        // 皮温背景常量 33.00，窗内 15 夜 33.00 + 0.001·k（k = 0...14）：去趋势后 MAD = 0.004（极小）；当夜 +0.4 °C。
        // 与 boundarySkinRows(t: 39) 同构，只把扰动步长从 0.01 缩到 0.001、当夜从 +0.5 改成 +0.4。
        var rows = (0..<40).map { row($0, skin: 33.00) }
        for k in 0...14 {
            rows[18 + k] = row(18 + k, skin: 33.00 + 0.001 * Double(k))
        }
        rows[39] = row(39, skin: 33.00 + 0.4)

        let standard = try #require(RobustBaseline.assess(rows: rows, at: 39, options: .standard))
        let mad = try #require(standard.mad[.skinTemp])
        #expect(EngineParameters.Baseline.madToSigma * mad < 0.3)
        let unfloored = try #require(standard.z[.skinTemp])
        #expect(unfloored > 10)   // 无下限：0.4 °C 的升温是几十个 z

        let female = try #require(RobustBaseline.assess(rows: rows, at: 39, options: femaleOptions))
        let floored = try #require(female.z[.skinTemp])
        let median = try #require(female.median[.skinTemp])
        // 容差 1e-9：分母恰为 0.3 时 z = (33.4 − median) / 0.3
        #expect(isApproximatelyEqual(floored, (33.4 - median) / 0.3, tolerance: 1e-9))
        #expect(floored < EngineParameters.AcuteRules.secondaryZTrigger)   // +0.4 °C 不再单独凑成次要通道
        // mad 字典仍报原始 MAD；median 相同；下限不碰其它通道
        #expect(female.mad[.skinTemp] == standard.mad[.skinTemp])
        #expect(female.median[.skinTemp] == standard.median[.skinTemp])

        // 下限低于 1.4826 × MAD（≈ 0.0059）时不干预：0.001 的下限与无下限逐位相同
        let tiny = BaselineOptions(skinTempScaleFloor: 0.001)
        #expect(RobustBaseline.assess(rows: rows, at: 39, options: tiny) == standard)
    }

    @Test("channels 只含 sleepRHR 时不算皮温去趋势：结果只有 RHR 通道且与全算的 RHR 逐位相同；110 行夹具上省算 ≥ 3 倍")
    func channelSubsetSkipsSkinTempDetrending() throws {
        // 110 行：RHR 递增 + 皮温缓慢漂移（driftingSkinRows 的皮温 + linearRHRRows 的 RHR 形状）
        let rows: [FeatureRow] = (0..<110).map { day in
            let rhrBump: Double = day % 3 == 0 ? 0.25 : 0
            let skinBump: Double = day % 5 == 0 ? 0.02 : 0
            let rhr: Double = 50 + 0.5 * Double(day) + rhrBump
            let skin: Double = 33.0 + 0.001 * Double(day) + skinBump
            return row(day, rhr: rhr, skin: skin)
        }
        let rhrOnlyOptions = BaselineOptions.standard.restricted(to: [.sleepRHR])
        let all = try #require(RobustBaseline.assess(rows: rows, at: 100, options: .standard))
        let rhrOnly = try #require(RobustBaseline.assess(rows: rows, at: 100, options: rhrOnlyOptions))
        #expect(all.median[.skinTemp] != nil)   // 全算时皮温通道在
        let medianKeys: Set<AcuteChannel> = Set(rhrOnly.median.keys)
        let zKeys: Set<AcuteChannel> = Set(rhrOnly.z.keys)
        #expect(medianKeys == [AcuteChannel.sleepRHR])
        #expect(zKeys == [AcuteChannel.sleepRHR])
        #expect(rhrOnly.z[.sleepRHR] == all.z[.sleepRHR])
        #expect(rhrOnly.median[.sleepRHR] == all.median[.sleepRHR])
        #expect(rhrOnly.validNights == all.validNights)

        // 计时替身：皮温分支要对 t 与窗内 15 夜各做一次 60 值中位数，RHR 只做一次 15 值中位数。先预热，再交替各测 7 轮、每轮 200 次，
        // 各取最短的一轮比较。原先各只测一轮：机器满载时只算 RHR 的那一轮被抢占一次就测成 7.5 ms（本应 < 1 ms），
        // 与全算的 18 ms 只差 2.4 倍，测试偶发失败（2026-09-23 满载压测复现，见阶段 3 收尾的偶发失败排查）。
        // 最短一轮是「这段代码不被打扰时要多久」的估计：抢占只会让一轮变长，不会变短，7 轮里只要各有一轮没被打扰就测得准。
        let iterations = 200
        let rounds = 7
        _ = RobustBaseline.assess(rows: rows, at: 100, options: .standard)
        _ = RobustBaseline.assess(rows: rows, at: 100, options: rhrOnlyOptions)
        let clock = ContinuousClock()
        var allDuration = Duration.seconds(Int64.max)
        var rhrDuration = Duration.seconds(Int64.max)
        for _ in 0..<rounds {
            allDuration = min(allDuration, clock.measure {
                for _ in 0..<iterations { _ = RobustBaseline.assess(rows: rows, at: 100, options: .standard) }
            })
            rhrDuration = min(rhrDuration, clock.measure {
                for _ in 0..<iterations { _ = RobustBaseline.assess(rows: rows, at: 100, options: rhrOnlyOptions) }
            })
        }
        // 实测差 20 倍以上；阈 3 倍留给机器负载。若皮温分支没被跳过，两者同量级。
        #expect(allDuration >= rhrDuration * 3, "全算 \(allDuration) vs 只算 RHR \(rhrDuration)（各 \(rounds) 轮取最短）")
    }

    @Test("阶段 3 Task 2 的基线常量：皮温下限 0.3、分层窗起点 49、同相位夜门槛 10（= minimumValidNights）")
    func taskTwoBaselineConstants() {
        #expect(EngineParameters.Baseline.femaleSkinTempScaleFloor == 0.3)
        #expect(EngineParameters.Baseline.femaleSkinTempScaleFloor == EngineParameters.Baseline.femaleSkinTempMinimumHalfWidth)
        #expect(EngineParameters.Baseline.lutealWindowStartDays == 49)
        #expect(EngineParameters.Baseline.lutealWindowStartDays > EngineParameters.Baseline.lagStartDays)
        #expect(EngineParameters.Baseline.lutealMinimumValidNights == 10)
        #expect(EngineParameters.Baseline.lutealMinimumValidNights == EngineParameters.Baseline.minimumValidNights)
    }

    @Test("本任务裁定的基线常量与 R-7-1 / R-7-2 一致")
    func constantsMatchRulings() {
        #expect(EngineParameters.Baseline.excludedLabels == [.exogenous, .transientImmune, .travel, .altitude, .feelingUnwell])
        #expect(EngineParameters.Baseline.skinTempTrendMinimumValidNights == 14)
        // 趋势门槛与基线门槛是两个量（R-1-3 把后者改为 10）
        #expect(EngineParameters.Baseline.skinTempTrendMinimumValidNights > EngineParameters.Baseline.minimumValidNights)
    }
}

// MARK: - AcuteChannel（审查发现 7）

@Suite("AcuteChannel 原始值与编码形态")
struct AcuteChannelTests {

    @Test("原始值与 CaseIterable 遍历顺序 = 引擎遍历顺序")
    func rawValuesAndOrder() {
        #expect(AcuteChannel.allCases.map(\.rawValue) == [
            "sleepRHR", "respiratoryRate", "skinTemp", "lnRMSSD",
        ])
    }

    @Test("[AcuteChannel: Double] 编码为 JSON 对象（CodingKeyRepresentable），往返相等")
    func dictionaryEncodesAsObjectAndRoundTrips() throws {
        let value: [AcuteChannel: Double] = [.sleepRHR: 1.5, .skinTemp: -2.5]
        let data = try JSONEncoder().encode(value)
        let json = try #require(String(data: data, encoding: .utf8))
        // 对象形态：键是原始字符串，不是交替出现的数组元素。
        #expect(json.contains("\"sleepRHR\""))
        #expect(json.contains("\"skinTemp\""))
        let decoded = try JSONDecoder().decode([AcuteChannel: Double].self, from: data)
        #expect(decoded == value)
    }
}
