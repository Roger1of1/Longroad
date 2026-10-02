import Foundation
import Testing
@testable import ModelEngine

@Suite("FeatureKey：存储键与遍历顺序")
struct FeatureKeyTests {

    @Test("rawValue 与 Storage 的 EngineStateRecord.featureKey 字符串逐字一致")
    func rawValuesArePinned() {
        // 改任何一个 rawValue 都会让已落盘的引擎状态失配，所以逐个钉死。
        let expected: [FeatureKey: String] = [
            .lnRMSSD: "lnRMSSD", .sleepRHR: "sleepRHR", .respiratoryRate: "respiratoryRate",
            .skinTemp: "skinTemp", .spo2: "spo2", .vo2Max: "vo2Max", .walkingSpeed: "walkingSpeed",
            .steps: "steps", .standHours: "standHours", .sleepOnsetShift: "sleepOnsetShift",
            .totalSleepTime: "totalSleepTime", .walkingHeartRate: "walkingHeartRate", .heartRateRecovery: "heartRateRecovery",
        ]
        #expect(expected.count == FeatureKey.allCases.count)
        for key in FeatureKey.allCases {
            #expect(key.rawValue == expected[key])
            #expect(FeatureKey(rawValue: key.rawValue) == key)
        }
    }

    @Test("allCases 顺序固定：生理特征在前、睡眠与行为特征在后（字典遍历顺序靠它）；阶段 7 Task 18 的两个心肺通道追加在末尾")
    func allCasesOrderIsPinned() {
        #expect(FeatureKey.allCases == [
            .lnRMSSD, .sleepRHR, .respiratoryRate, .skinTemp, .spo2, .vo2Max, .walkingSpeed,
            .steps, .standHours, .sleepOnsetShift, .totalSleepTime, .walkingHeartRate, .heartRateRecovery,
        ])
    }

    @Test("下划线前缀保留给快照行：没有 case 以下划线开头，且 _snapshot 不是特征键")
    func underscorePrefixIsReserved() {
        #expect(FeatureKey.allCases.allSatisfy { !$0.rawValue.hasPrefix("_") })
        #expect(FeatureKey(rawValue: "_snapshot") == nil)
    }

    @Test("JSON 编码为裸字符串，与存储列同形")
    func encodesAsBareString() throws {
        let data = try JSONEncoder().encode(FeatureKey.sleepRHR)
        #expect(String(decoding: data, as: UTF8.self) == "\"sleepRHR\"")
        let decoded = try JSONDecoder().decode(FeatureKey.self, from: Data("\"sleepOnsetShift\"".utf8))
        #expect(decoded == .sleepOnsetShift)
    }
}
