import Foundation
import Testing
import VitalsCore
@testable import AppPresentation

/// 数据来源行照实写（D-UI-10 第 9 条，A7）：只戴 Apple Watch 时整页不出现 WHOOP；WHOOP 的读数标「Data by WHOOP」；步速是 iPhone 的。
@Suite("Readouts：数据来源行 DataSourceRows")
struct DataSourceRowsTests {

    @Test("只戴 Apple Watch：四页都不出现 WHOOP，也不写 Data by WHOOP")
    func appleWatchOnlyNeverNamesWhoop() {
        for page in DataSourceRows.Page.allCases {
            let rows = DataSourceRows.rows(for: page, nightSource: .appleWatch, includesBloodPressure: true)
            #expect(!rows.contains { $0.source == .whoop }, "\(page)")
            #expect(!DataSourceRows.showsDataByWhoop(for: page, nightSource: .appleWatch), "\(page)")
        }
    }

    @Test("夜间来源 WHOOP：坡度页一行 WHOOP（夜间 HRV、睡眠心率），写 Data by WHOOP；不列白天心率")
    func whoopNightAddsDataByWhoopOnSlope() {
        #expect(DataSourceRows.rows(for: .slope, nightSource: .whoop) == [
            DataSourceRows.Row(source: .whoop, inputs: [.overnightHRV, .sleepingHeartRate]),
        ])
        #expect(DataSourceRows.showsDataByWhoop(for: .slope, nightSource: .whoop))
        #expect(DataSourceRows.rows(for: .slope, nightSource: .appleWatch) == [
            DataSourceRows.Row(source: .appleWatch, inputs: [.overnightHRV, .sleepingHeartRate]),
        ])
    }

    @Test("身体年龄：步速记 iPhone、心肺适能记 Apple Watch；收缩压只在有读数时列（健康 app）")
    func walkingSpeedIsIPhone() {
        let rows = DataSourceRows.rows(for: .bodyAge, nightSource: .whoop)
        #expect(rows == [
            DataSourceRows.Row(source: .appleWatch, inputs: [.cardioFitness]),
            DataSourceRows.Row(source: .whoop, inputs: [.sleepingHeartRate, .sleepRegularity]),
            DataSourceRows.Row(source: .iPhone, inputs: [.walkingSpeed]),
        ])
        let withBP = DataSourceRows.rows(for: .bodyAge, nightSource: .appleWatch, includesBloodPressure: true)
        #expect(withBP == [
            DataSourceRows.Row(source: .appleWatch, inputs: [.cardioFitness, .sleepingHeartRate, .sleepRegularity]),
            DataSourceRows.Row(source: .iPhone, inputs: [.walkingSpeed]),
            DataSourceRows.Row(source: .healthApp, inputs: [.bloodPressure]),
        ])
    }

    @Test("天气：起床与睡眠随夜间来源，锻炼与白天心率是 Apple Watch（WHOOP 来源时 WHOOP 的锻炼也用）；今天的路：步数 + 睡眠")
    func weatherAndRoad() {
        #expect(DataSourceRows.rows(for: .weather, nightSource: .whoop) == [
            DataSourceRows.Row(source: .whoop, inputs: [.wakeTime, .lastNightsSleep, .workouts]),
            DataSourceRows.Row(source: .appleWatch, inputs: [.workouts, .daytimeHeartRate]),
        ])
        #expect(DataSourceRows.rows(for: .weather, nightSource: .appleWatch) == [
            DataSourceRows.Row(source: .appleWatch, inputs: [.wakeTime, .lastNightsSleep, .workouts, .daytimeHeartRate]),
        ])
        #expect(DataSourceRows.rows(for: .road, nightSource: .whoop) == [
            DataSourceRows.Row(source: .appleWatch, inputs: [.steps]),
            DataSourceRows.Row(source: .whoop, inputs: [.lastNightsSleep]),
        ])
        #expect(DataSourceRows.showsDataByWhoop(for: .road, nightSource: .whoop))
    }
}
