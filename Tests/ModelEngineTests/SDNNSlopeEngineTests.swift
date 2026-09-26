import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// 阶段 7 车道 I T38 第二部分（ModelEngine 2.16.0）：只有 SDNN 的 Apple Watch 的 ln SDNN 只进坡度（SWC 带）。
/// 带与 7 日均值在没有 ln rMSSD 时读 ln SDNN、半宽下限 0.20；Kiviniemi 只看 ln rMSSD；有 ln rMSSD 的行（WHOOP 与写 RMSSD 的表）与 2.15.0 逐位相同。
@Suite("只有 SDNN 的表的坡度（车道 I T38 第二部分）")
struct SDNNSlopeEngineTests {

    private typealias F = WhoopShapedFixtures

    private static let epoch: TimeInterval = 1_700_000_000
    private static let m = 3.8

    /// 一行：`rmssd` 进 ln rMSSD、`sdnn` 进 ln SDNN（都是 ln 值）。
    private func row(_ day: Int, rmssd: Double?, sdnn: Double? = nil, isScored: Bool = true) -> FeatureRow {
        FeatureRow(
            cycleID: CycleID("c\(day)"), cycleStart: Date(timeIntervalSince1970: Self.epoch + Double(day) * 86_400), timezoneOffset: 0,
            labels: [], lnRMSSD: rmssd, sleepRHR: nil, spo2: nil, skinTemp: nil, isCalibrating: false, isScored: isScored,
            totalSleepTime: nil, remTime: nil, slowWaveTime: nil, respiratoryRate: nil, sleepOnset: nil, sleepEnd: nil,
            strain: nil, steps: nil, walkingSpeed: nil, vo2Max: nil, standHours: nil, lnSDNN: sdnn
        )
    }

    /// 29 个值：12 个交替 m ± 0.12、16 个 m、当夜 `today`。rows[0..<28] 的样本 SD = 0.08 → 0.5 × SD = 0.04，低于两个下限。
    private func values(today: Double) -> [Double] {
        (0..<12).map { $0 % 2 == 0 ? Self.m + 0.12 : Self.m - 0.12 } + Array(repeating: Self.m, count: 16) + [today]
    }

    private func run(_ rows: [FeatureRow]) -> (state: SWCState, steps: [SWCStep]) {
        var state = SWCState()
        let steps = rows.indices.map { SWCBand.step(&state, rows: rows, at: $0) }
        return (state, steps)
    }

    @Test("常量：SDNN 的下限 0.20、样本数门 1（第 29 节 AN 表预注册选中 f 0.20 · g 1），比 WHOOP 的 0.06 宽")
    func constants() {
        #expect(EngineParameters.SWC.sdnnMinimumHalfWidth == 0.20)
        #expect(EngineParameters.SWC.sdnnMinimumSamples == 1)
        #expect(EngineParameters.SWC.sdnnMinimumHalfWidth > EngineParameters.SWC.minimumHalfWidth)
    }

    @Test("只有 ln SDNN 的行：带读 ln SDNN、半宽下限 0.20；同样的值放在 ln rMSSD 里，下限仍是 0.06")
    func bandReadsSDNNWithWiderFloor() throws {
        let series = values(today: Self.m + 0.1)
        let sdnnRows = series.enumerated().map { row($0.offset, rmssd: nil, sdnn: $0.element) }
        let rmssdRows = series.enumerated().map { row($0.offset, rmssd: $0.element) }
        let sdnn = run(sdnnRows)
        let rmssd = run(rmssdRows)
        #expect(sdnn.state.bandHalfWidth == EngineParameters.SWC.sdnnMinimumHalfWidth)
        #expect(rmssd.state.bandHalfWidth == EngineParameters.SWC.minimumHalfWidth)
        let sdnnMean = try #require(sdnn.state.baselineMean)
        let rmssdMean = try #require(rmssd.state.baselineMean)
        #expect(sdnnMean == rmssdMean, "带中心同一组值、同一个求和顺序")
        #expect(sdnn.steps.last?.rolling7Mean == rmssd.steps.last?.rolling7Mean, "7 日均值读 ln SDNN")
        // 当夜 m + 0.1 的 7 日均值 ≈ m + 0.014，在带里；当夜 m + 1.0 → 7 日均值 ≈ m + 0.143：0.06 的带里 above，0.20 的带里仍 within。
        #expect(sdnn.steps.last?.position == .within)
        let jump = values(today: Self.m + 1.0)
        #expect(run(jump.enumerated().map { row($0.offset, rmssd: $0.element) }).steps.last?.position == .above)
        #expect(run(jump.enumerated().map { row($0.offset, rmssd: nil, sdnn: $0.element) }).steps.last?.position == .within)
    }

    @Test("两种都有时读 ln rMSSD、下限不变：与只有 ln rMSSD 的行逐位相同（ln SDNN 不掺进来）")
    func rmssdWinsWhenPresent() {
        let series = values(today: Self.m - 0.3)
        let both = run(series.enumerated().map { row($0.offset, rmssd: $0.element, sdnn: $0.element + 0.5) })
        let rmssdOnly = run(series.enumerated().map { row($0.offset, rmssd: $0.element) })
        #expect(both.state == rmssdOnly.state)
        #expect(both.steps == rmssdOnly.steps)
    }

    @Test("Kiviniemi 只看 ln rMSSD：同一组值放在 ln SDNN 里不触发")
    func kiviniemiIgnoresSDNN() {
        // 10 日窗 5 × 3.7 与 5 × 3.9 交替：均值 3.8、样本 SD 0.1054，阈值 3.6946；当夜 3.694 在 ln rMSSD 下触发（同 SWCBandTests）。
        let window = [9.0, 9.0, 3.7, 3.9, 3.7, 3.9, 3.7, 3.9, 3.7, 3.9, 3.7, 3.9, 3.694]
        var state = SWCState()
        let rmssd = SWCBand.step(&state, rows: window.enumerated().map { row($0.offset, rmssd: $0.element) }, at: 12)
        #expect(rmssd.kiviniemiDailyTrigger)
        state = SWCState()
        let sdnn = SWCBand.step(&state, rows: window.enumerated().map { row($0.offset, rmssd: nil, sdnn: $0.element) }, at: 12)
        #expect(!sdnn.kiviniemiDailyTrigger)
    }

    @Test("未打分的行：ln SDNN 不进带（与 ln rMSSD 同一条检测器可用门）")
    func unscoredSDNNIsIneligible() {
        let series = values(today: Self.m)
        // 前 28 行里一半未打分：有效夜 14，恰够建立；再多一行未打分就建立不了。
        let rows = series.enumerated().map { row($0.offset, rmssd: nil, sdnn: $0.element, isScored: $0.offset >= 28 || $0.offset % 2 == 0) }
        #expect(run(rows).state.bandHalfWidth != nil)
        var fewer = rows
        fewer[26] = row(26, rmssd: nil, sdnn: Self.m, isScored: false)
        #expect(run(fewer).state.bandHalfWidth == nil)
    }

    @Test("FeatureRow：recovery 的 hrvSDNN → lnSDNN（非正数为 nil）；swcHRV 取 ln rMSSD，没有时取 ln SDNN")
    func featureRowFromRecovery() throws {
        func recovery(rmssd: Double?, sdnn: Double?, state: ScoreState = .scored) throws -> RecoveryRecord {
            try RecoveryRecord(
                cycleID: CycleID("93845"), sleepID: SleepID("ecfc6a15-4661-442f-a9a4-f160dd7afae8"), scoreState: state,
                userCalibrating: false, restingHeartRate: 52, hrvRMSSD: rmssd, spo2Percentage: 96.3, skinTempCelsius: 33.2,
                updatedAt: F.iso("2026-09-10T23:10:00Z"), hrvSDNN: sdnn
            )
        }
        let sdnnOnly = try FeatureRow(cycle: F.cycle93845(), mainSleep: F.mainSleep93845(), recovery: recovery(rmssd: nil, sdnn: 45), labels: [])
        #expect(sdnnOnly.lnRMSSD == nil)
        #expect(sdnnOnly.lnSDNN == log(45.0))
        #expect(sdnnOnly.swcHRV == log(45.0))
        #expect(sdnnOnly.swcHRVIsSDNN)
        let whoop = try FeatureRow(cycle: F.cycle93845(), mainSleep: F.mainSleep93845(), recovery: recovery(rmssd: 61.5, sdnn: nil), labels: [])
        #expect(whoop.lnSDNN == nil && whoop.swcHRV == log(61.5) && !whoop.swcHRVIsSDNN)
        let zero = try FeatureRow(cycle: F.cycle93845(), mainSleep: F.mainSleep93845(), recovery: recovery(rmssd: nil, sdnn: 0), labels: [])
        #expect(zero.lnSDNN == nil && zero.swcHRV == nil)
        let pending = try FeatureRow(
            cycle: F.cycle93845(), mainSleep: F.mainSleep93845(), recovery: recovery(rmssd: nil, sdnn: 45, state: .pendingScore), labels: []
        )
        #expect(pending.lnSDNN == nil, "只在打分夜")
    }

    @Test("FeatureRow 的编码：没有 lnSDNN 的行不写这个键（WHOOP 与 2.15.0 逐字节相同）；有的往返相等；副本都带着它，检测器视图的未打分副本置 nil")
    func featureRowCodableAndCopies() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let plain = row(0, rmssd: 3.9)
        #expect(!String(decoding: try encoder.encode(plain), as: UTF8.self).contains("lnSDNN"))
        let sdnn = row(1, rmssd: nil, sdnn: 3.7)
        let data = try encoder.encode(sdnn)
        #expect(String(decoding: data, as: UTF8.self).contains("\"lnSDNN\""))
        #expect(try JSONDecoder().decode(FeatureRow.self, from: data) == sdnn)
        #expect(sdnn.adding(labels: [.weekend]).lnSDNN == 3.7)
        #expect(sdnn.withWorkday(true).lnSDNN == 3.7)
        #expect(sdnn.withHardwareChanged(true).lnSDNN == 3.7)
        #expect(sdnn.detectorRow.lnSDNN == 3.7, "打分且非校准夜：检测器视图就是自身")
        let unscored = row(2, rmssd: nil, sdnn: 3.7, isScored: false)
        #expect(unscored.detectorRow.lnSDNN == nil)
    }

    @Test("RecoveryRecord 的编码：没有 hrvSDNN 不写这个键（WHOOP 记录逐字节不变）；有的往返相等")
    func recoveryCodable() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let whoop = try F.recovery93845()
        #expect(whoop.hrvSDNN == nil)
        #expect(!String(decoding: try encoder.encode(whoop), as: UTF8.self).contains("hrvSDNN"))
        let apple = try RecoveryRecord(
            cycleID: CycleID("aw-2026-09-10"), sleepID: SleepID("aw-2026-09-10-main"), scoreState: .scored, userCalibrating: false,
            restingHeartRate: 55, hrvRMSSD: nil, spo2Percentage: nil, skinTempCelsius: nil, updatedAt: F.iso("2026-09-10T23:10:00Z"),
            hrvSDNN: 42.5
        )
        #expect(try JSONDecoder().decode(RecoveryRecord.self, from: encoder.encode(apple)) == apple)
    }
}
