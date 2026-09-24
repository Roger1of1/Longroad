import Foundation
import Testing
@testable import Ingestion

@Suite("档案设置项：默认值与往返")
struct ProfileSettingsTests {

    @Test("ProfileSettings 默认值与往返")
    func defaultsAndCodableRoundTrip() throws {
        let defaults = ProfileSettings()
        #expect(defaults.isRegularlyTrained == false)
        // 阶段 3 Task 11：nil = 跟随设备「地区」（`LifeTableRegion.resolve`），不再硬编码 CN。
        #expect(defaults.lifeTableRegion == nil)
        #expect(defaults.vo2MaxCalibration == nil)
        #expect(defaults.vo2MaxCalibrationOffset == nil)
        #expect(defaults.sleepRHRReferenceOverride == nil)

        let custom = ProfileSettings(
            isRegularlyTrained: true, lifeTableRegion: "JP",
            vo2MaxCalibration: 47.5, vo2MaxCalibrationOffset: 3.5, sleepRHRReferenceOverride: 52
        )
        let data = try JSONEncoder().encode(custom)
        let decoded = try JSONDecoder().decode(ProfileSettings.self, from: data)
        #expect(decoded == custom)
    }

    @Test("保存到 UserDefaults 后读回相等；没存过时返回默认值")
    func userDefaultsRoundTrip() throws {
        let suiteName = "ProfileSettingsTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        #expect(ProfileSettings.load(from: defaults) == ProfileSettings())

        let custom = ProfileSettings(isRegularlyTrained: true, lifeTableRegion: "US", vo2MaxCalibration: 51)
        custom.save(to: defaults)
        #expect(ProfileSettings.load(from: defaults) == custom)
    }

    @Test("阶段 1 存的 JSON（region 为 \"CN\"、没有 offset 键）仍解得开：region 照读、offset 为 nil")
    func decodesPhaseOneLayout() throws {
        let legacy = Data(#"{"isRegularlyTrained":false,"lifeTableRegion":"CN","sleepRHRReferenceOverride":null,"vo2MaxCalibration":null}"#.utf8)
        let decoded = try JSONDecoder().decode(ProfileSettings.self, from: legacy)
        #expect(decoded.lifeTableRegion == "CN")
        #expect(decoded.vo2MaxCalibrationOffset == nil)
    }

    @Test("阶段 4 Task 4：whoopHardwareChanges 缺省空、往返相等、存进 UserDefaults 读回相等；阶段 4 之前存的 JSON 没有这个键解出空列表")
    func whoopHardwareChangesDefaultsAndLegacy() throws {
        #expect(ProfileSettings().whoopHardwareChanges.isEmpty)
        let changes = [Date(timeIntervalSince1970: 1_790_000_000), Date(timeIntervalSince1970: 1_760_000_000.5)]
        let custom = ProfileSettings(isRegularlyTrained: true, lifeTableRegion: "CN", whoopHardwareChanges: changes)
        #expect(try JSONDecoder().decode(ProfileSettings.self, from: JSONEncoder().encode(custom)) == custom)

        let suiteName = "ProfileSettingsTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        custom.save(to: defaults)
        #expect(ProfileSettings.load(from: defaults).whoopHardwareChanges == changes)

        // 阶段 3 设置页存的形状（五个键、没有 whoopHardwareChanges）：照读，更换列表为空，不退回整份默认值。
        let legacy = Data(
            #"{"isRegularlyTrained":true,"lifeTableRegion":"JP","sleepRHRReferenceOverride":55,"vo2MaxCalibration":48,"vo2MaxCalibrationOffset":2.5}"#.utf8
        )
        let decoded = try JSONDecoder().decode(ProfileSettings.self, from: legacy)
        #expect(decoded == ProfileSettings(
            isRegularlyTrained: true, lifeTableRegion: "JP", vo2MaxCalibration: 48, vo2MaxCalibrationOffset: 2.5,
            sleepRHRReferenceOverride: 55
        ))
        #expect(decoded.whoopHardwareChanges.isEmpty)
    }

    @Test("存的内容损坏时退回默认值而不是崩溃")
    func corruptStoredValueFallsBackToDefaults() throws {
        let suiteName = "ProfileSettingsTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        defaults.set(Data("garbage".utf8), forKey: ProfileSettings.defaultsKey)
        #expect(ProfileSettings.load(from: defaults) == ProfileSettings())
    }
}
