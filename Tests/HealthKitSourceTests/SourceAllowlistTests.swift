import Foundation
import Testing
@testable import HealthKitSource

@Suite("HealthKit 来源分类")
struct SourceAllowlistTests {

    @Test("Apple Watch 的 bundle id 带 UUID 后缀")
    func classifiesAppleWatch() {
        #expect(SourceAllowlist.classify("com.apple.health.A1B2C3D4-0000-1111-2222-333344445555") == .appleWatch)
    }

    @Test("iPhone 自身写入的来源")
    func classifiesIPhone() {
        #expect(SourceAllowlist.classify("com.apple.Health") == .iPhone)
    }

    @Test("WHOOP app 的 bundle id")
    func classifiesWhoop() {
        // 规格 4.5：实测来源为 com.whoop.iphone
        #expect(SourceAllowlist.classify("com.whoop.iphone") == .whoop)
    }

    @Test("第三方 app 归为 other")
    func classifiesOther() {
        #expect(SourceAllowlist.classify("com.strava.stravaride") == .other)
    }

    @Test("步数只接受 Apple Watch 与 iPhone")
    func stepsExcludeWhoop() {
        #expect(SourceAllowlist.isAllowed(.appleWatch, for: .stepCount))
        #expect(SourceAllowlist.isAllowed(.iPhone, for: .stepCount))
        // WHOOP 把 24 小时步数整批倾倒进 Health，会让步数翻倍
        #expect(!SourceAllowlist.isAllowed(.whoop, for: .stepCount))
        #expect(!SourceAllowlist.isAllowed(.other, for: .stepCount))
    }

    @Test("步速只接受 iPhone —— 它由手机而非手表产生")
    func walkingSpeedIsIPhoneOnly() {
        #expect(SourceAllowlist.isAllowed(.iPhone, for: .walkingSpeed))
        #expect(!SourceAllowlist.isAllowed(.appleWatch, for: .walkingSpeed))
    }

    @Test("VO2 max 只接受 Apple Watch —— 该类型第三方可写")
    func vo2MaxIsWatchOnly() {
        #expect(SourceAllowlist.isAllowed(.appleWatch, for: .vo2Max))
        #expect(!SourceAllowlist.isAllowed(.iPhone, for: .vo2Max))
        #expect(!SourceAllowlist.isAllowed(.whoop, for: .vo2Max))
    }

    @Test("日间静息心率只接受 Apple Watch")
    func restingHeartRateIsWatchOnly() {
        #expect(SourceAllowlist.isAllowed(.appleWatch, for: .restingHeartRate))
        // WHOOP 每天写一条睡眠期 RHR，与 Apple 的清醒期 RHR 不是同一个生理量
        #expect(!SourceAllowlist.isAllowed(.whoop, for: .restingHeartRate))
    }

    @Test("站立时长只接受 Apple Watch")
    func standTimeIsWatchOnly() {
        #expect(SourceAllowlist.isAllowed(.appleWatch, for: .appleStandTime))
        #expect(!SourceAllowlist.isAllowed(.iPhone, for: .appleStandTime))
    }

    @Test("白天心率只接受 Apple Watch —— WHOOP 会写锻炼与睡眠时段的心率")
    func heartRateIsWatchOnly() {
        // 规格 4.5：WHOOP 往 Health 写「仅锻炼与睡眠时段的心率」。桶数是佩戴时长代理，
        // 混进 WHOOP 的样本会让没戴手表的日子也显得佩戴充足。iPhone 不产生心率。
        #expect(SourceAllowlist.isAllowed(.appleWatch, for: .heartRate))
        #expect(!SourceAllowlist.isAllowed(.whoop, for: .heartRate))
        #expect(!SourceAllowlist.isAllowed(.iPhone, for: .heartRate))
        #expect(!SourceAllowlist.isAllowed(.other, for: .heartRate))
    }

    @Test("锻炼来源只留 Apple Watch")
    func workoutSourcesAreWatchOnly() {
        let sources = [
            SourceDescriptor(bundleIdentifier: "com.apple.health.UUID", name: "Watch"),
            SourceDescriptor(bundleIdentifier: "com.apple.Health", name: "iPhone"),
            SourceDescriptor(bundleIdentifier: "com.whoop.iphone", name: "WHOOP"),
        ]
        let filtered = SourceAllowlist.workoutSources(sources)
        #expect(filtered.map(\.name) == ["Watch"])
    }
}
