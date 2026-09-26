import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import InspectCore

/// lr-inspect 第 9 节「急性刻度诊断」（阶段 7 Task 10）：干净夜的口径与诊断计数。整篇报告里有这一节由 `InspectReportTests` 的章节核对管。
@Suite("lr-inspect 第 9 节：急性刻度诊断")
struct AcuteScaleSectionTests {

    private func output(day: Int, labels: Set<ContextLabel>, z: [AcuteChannel: Double]) -> DailyEngineOutput {
        DailyEngineOutput(
            cycleID: CycleID("c\(day)"), dayIndex: day,
            activeLayers: ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: false, behavior: false, swcBand: false), labels: labels, features: [:], baselineZ: z,
            acute: .none, acuteIsYellow: false, cusumStatistic: 0, cusumIsRed: false, cusumGateWithheld: false, cusumThreshold: nil,
            band: .unavailable, swcRolling7Mean: nil, kiviniemiTrigger: false, longTermFindings: [], behaviorFindings: [],
            degradations: [], discountReselection: nil, recalibratingFeatures: nil
        )
    }

    @Test("干净 RHR z：剔除 R0 / EXOGENOUS / TRANSIENT_IMMUNE 夜与没有 z 的夜，裁到 ±3，带行下标")
    func cleanRHRSeries() {
        let outputs = [
            output(day: 0, labels: [], z: [.sleepRHR: 1.2]),
            output(day: 1, labels: [.weekend], z: [.sleepRHR: 2.5]),
            output(day: 2, labels: [], z: [.sleepRHR: 9]),
            output(day: 3, labels: [.exogenous], z: [.sleepRHR: 4]),
            output(day: 4, labels: [], z: [.respiratoryRate: 1]),
            output(day: 5, labels: [.travel], z: [.sleepRHR: -0.4]),
        ]
        let clean = AcuteScaleSection.cleanRHR(outputs: outputs)
        #expect(clean.map(\.day) == [0, 2])
        #expect(clean.map(\.value) == [1.2, 3])
    }
}
