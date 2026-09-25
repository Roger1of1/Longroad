import Foundation
import Testing
@testable import HealthKitSource

/// 来源分类（规格 4.2 / 4.5；实地核对 1）。真机上 iPhone 与 Apple Watch 自己记录的样本来源都是 `com.apple.health.<设备 UUID>`，
/// 设备只能从样本上读（`productType` / `deviceModel`）；bundle id 只决定「是不是 Apple 设备自己记录的」。
@Suite("HealthKit 来源分类")
struct SourceAllowlistTests {

    /// 真机形态：两台设备的来源 bundle id 同一个前缀，只有 UUID 不同。
    private let watch = SourceDescriptor(
        bundleIdentifier: "com.apple.health.A1B2C3D4-0000-1111-2222-333344445555", name: "Roger 的 Apple Watch",
        productType: "Watch7,5", deviceModel: "Watch"
    )
    private let phone = SourceDescriptor(
        bundleIdentifier: "com.apple.health.F0E1D2C3-4444-5555-6666-777788889999", name: "Roger 的 iPhone",
        productType: "iPhone17,1", deviceModel: "iPhone"
    )
    private let whoop = SourceDescriptor(bundleIdentifier: "com.whoop.iphone", name: "WHOOP")

    @Test("真机形态：同为 com.apple.health.<UUID>，按样本的 productType 分出手表与 iPhone")
    func appleDeviceSourcesSplitByProductType() {
        #expect(SourceAllowlist.classify(watch) == .appleWatch)
        #expect(SourceAllowlist.classify(phone) == .iPhone)
    }

    @Test("productType 缺失时退到 HKDevice.model；两者都有时 productType 优先")
    func deviceModelIsFallback() {
        let bundle = "com.apple.health.UUID"
        #expect(SourceAllowlist.classify(SourceDescriptor(bundleIdentifier: bundle, name: "", deviceModel: "Watch")) == .appleWatch)
        #expect(SourceAllowlist.classify(SourceDescriptor(bundleIdentifier: bundle, name: "", deviceModel: "iPhone")) == .iPhone)
        #expect(
            SourceAllowlist.classify(SourceDescriptor(bundleIdentifier: bundle, name: "", productType: "iPhone16,2", deviceModel: "Watch"))
                == .iPhone
        )
    }

    @Test("认不出的 Apple 设备（iPad、耳机、探不到样本）不当手表也不当 iPhone")
    func unknownAppleDeviceIsExcluded() {
        let bundle = "com.apple.health.UUID"
        let unknown = [
            SourceDescriptor(bundleIdentifier: bundle, name: "iPad", productType: "iPad14,1", deviceModel: "iPad"),
            SourceDescriptor(bundleIdentifier: bundle, name: "AirPods", productType: nil, deviceModel: "AirPods"),
            SourceDescriptor(bundleIdentifier: bundle, name: "没探到样本"),
        ]
        for source in unknown {
            #expect(SourceAllowlist.classify(source) == .otherAppleDevice)
            for quantity in HealthQuantity.allCases {
                #expect(!SourceAllowlist.isAllowed(.otherAppleDevice, for: quantity))
            }
        }
    }

    @Test("第三方 app 用 HKDevice.local() 在 iPhone 上写入：设备字段像 iPhone，照样是 other")
    func thirdPartyWithLocalDeviceIsNotIPhone() {
        let spoof = SourceDescriptor(
            bundleIdentifier: "com.example.fitness", name: "某健身 app", productType: "iPhone17,1", deviceModel: "iPhone"
        )
        #expect(SourceAllowlist.classify(spoof) == .other)
        #expect(SourceAllowlist.filter([spoof, phone], for: .walkingSpeed) == [phone])
        #expect(SourceAllowlist.filter([spoof, watch], for: .vo2Max) == [watch])
    }

    @Test("健康 app 自身（com.apple.Health，手动添加的数据）不是传感器来源，哪个量都不收")
    func healthAppManualEntriesAreExcluded() {
        let manual = SourceDescriptor(bundleIdentifier: "com.apple.Health", name: "健康", productType: "iPhone17,1")
        #expect(SourceAllowlist.classify(manual) == .healthApp)
        for quantity in HealthQuantity.allCases {
            #expect(SourceAllowlist.filter([manual], for: quantity).isEmpty)
        }
    }

    @Test("WHOOP app 的 bundle id")
    func classifiesWhoop() {
        // 规格 4.5：实测来源为 com.whoop.iphone
        #expect(SourceAllowlist.classify(whoop) == .whoop)
    }

    @Test("第三方 app 归为 other")
    func classifiesOther() {
        #expect(SourceAllowlist.classify(SourceDescriptor(bundleIdentifier: "com.strava.stravaride", name: "Strava")) == .other)
    }

    @Test("按规格 4.2 来源表，六个量各自的白名单（真机形态的两台设备 + WHOOP）")
    func perQuantityAllowlistMatchesSpecTable() {
        let all = [watch, phone, whoop]
        #expect(SourceAllowlist.filter(all, for: .stepCount) == [watch, phone])
        #expect(SourceAllowlist.filter(all, for: .appleStandTime) == [watch])
        #expect(SourceAllowlist.filter(all, for: .walkingSpeed) == [phone])
        #expect(SourceAllowlist.filter(all, for: .vo2Max) == [watch])
        #expect(SourceAllowlist.filter(all, for: .restingHeartRate) == [watch])
        #expect(SourceAllowlist.filter(all, for: .heartRate) == [watch])
    }

    @Test("步数只接受 Apple Watch 与 iPhone")
    func stepsExcludeWhoop() {
        #expect(SourceAllowlist.isAllowed(.appleWatch, for: .stepCount))
        #expect(SourceAllowlist.isAllowed(.iPhone, for: .stepCount))
        // WHOOP 把 24 小时步数整批倾倒进 Health，会让步数翻倍
        #expect(!SourceAllowlist.isAllowed(.whoop, for: .stepCount))
        #expect(!SourceAllowlist.isAllowed(.other, for: .stepCount))
        #expect(!SourceAllowlist.isAllowed(.healthApp, for: .stepCount))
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
        #expect(!SourceAllowlist.isAllowed(.iPhone, for: .restingHeartRate))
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

    @Test("锻炼来源只留 Apple Watch：iPhone 与 WHOOP 记录的锻炼都不收")
    func workoutSourcesAreWatchOnly() {
        let filtered = SourceAllowlist.workoutSources([watch, phone, whoop])
        #expect(filtered == [watch])
    }

    @Test("日志与报告里的来源写法：不出现设备 UUID 与第三方 app 名")
    func redactedBundleHidesIdentifiers() {
        #expect(SourceAllowlist.redactedBundle(watch.bundleIdentifier) == "com.apple.health.<device>")
        #expect(SourceAllowlist.redactedBundle("com.apple.Health") == "com.apple.Health")
        #expect(SourceAllowlist.redactedBundle("com.whoop.iphone") == "com.whoop.iphone")
        #expect(SourceAllowlist.redactedBundle("com.strava.stravaride") == "(third-party app)")
    }
}
