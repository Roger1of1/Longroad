import FocusSession
import Foundation
import Testing
import VitalsCore
@testable import AppCore

@Suite("设置页偏好与节奏表（规格 10.5 / 10.6）", .serialized)
struct AppPreferencesTests {

    @Test("设置页节奏表覆盖 Rhythm.standard：改过的格用改过的值，没改的格与 nil 档按规格表")
    func rhythmOverridesStandard() {
        var overrides = RhythmOverrides()
        #expect(overrides.isEmpty)
        for tier in [StatusTier.go, .steady, .care, .recover] {
            #expect(overrides.rhythm(for: tier) == Rhythm.standard(for: tier))
        }
        #expect(overrides.rhythm(for: nil) == Rhythm.standard(for: nil))

        let custom = Rhythm(readingMinutes: 35, walkingMinutes: 7)
        overrides[.care] = custom
        #expect(overrides.rhythm(for: .care) == custom)
        #expect(overrides.rhythm(for: .go) == FocusConstants.Rhythms.go, "别的格不受影响")
        #expect(!overrides.isEmpty)

        // nil 档（状态档缺失）与 Steady 同一格。
        overrides[nil] = Rhythm(readingMinutes: 45, walkingMinutes: 6)
        #expect(overrides.steady == Rhythm(readingMinutes: 45, walkingMinutes: 6))
        #expect(overrides.rhythm(for: .steady) == overrides.rhythm(for: nil))

        overrides[.care] = nil
        #expect(overrides.rhythm(for: .care) == FocusConstants.Rhythms.care, "清掉覆盖回到规格表")
    }

    @Test("偏好往返：写进 App Group defaults 再读回逐字段相等；没存过给默认值")
    func preferencesRoundTrip() {
        let defaults = makeDefaults()
        #expect(AppPreferences.load(from: defaults) == AppPreferences())
        #expect(AppPreferences().selfRatingEnabled, "自评默认开（规格 10.5）")
        #expect(!AppPreferences().hidesAgeLine)
        #expect(AppPreferences().experimentEnabled, "节奏实验默认开（规格 9.2）")

        let stored = AppPreferences(
            hidesAgeLine: true, selfRatingEnabled: false, defersAcuteAlertsToWhoop: true,
            rhythmOverrides: RhythmOverrides(go: Rhythm(readingMinutes: 55, walkingMinutes: 5), recover: Rhythm(readingMinutes: 20, walkingMinutes: 12)),
            onboardingCompleted: true, experimentEnabled: false
        )
        stored.save(to: defaults)
        #expect(AppPreferences.load(from: defaults) == stored)
    }

    @Test("旧版本存的 JSON 缺键：缺的字段取默认，已有字段保留；坏 JSON 退回默认")
    func tolerantDecoding() throws {
        let defaults = makeDefaults()
        defaults.defaults.set(Data(#"{"hidesAgeLine":true}"#.utf8), forKey: AppCoreConstants.Settings.preferencesDefaultsKey)
        let loaded = AppPreferences.load(from: defaults)
        #expect(loaded.hidesAgeLine)
        #expect(loaded.selfRatingEnabled && loaded.rhythmOverrides.isEmpty && !loaded.onboardingCompleted)
        #expect(loaded.experimentEnabled, "阶段 4 之前存的偏好没有 experimentEnabled 键 → 开")
        defaults.defaults.set(Data(#"{"experimentEnabled":false}"#.utf8), forKey: AppCoreConstants.Settings.preferencesDefaultsKey)
        #expect(!AppPreferences.load(from: defaults).experimentEnabled)

        defaults.defaults.set(Data("not json".utf8), forKey: AppCoreConstants.Settings.preferencesDefaultsKey)
        #expect(AppPreferences.load(from: defaults) == AppPreferences())
    }

    @Test("会话服务按注入的节奏表开读书会话（设置页覆盖生效），未注入时仍是规格表")
    func focusServiceUsesRhythmResolver() async throws {
        let harness = try await FocusSessionServiceTests.Harness()
        let custom = Rhythm(readingMinutes: 33, walkingMinutes: 8)
        let overrides = RhythmOverrides(steady: custom)
        let service = FocusSessionService(
            store: harness.scene.store, scene: harness.scene.service, health: harness.scene.health,
            activity: FakeLiveActivityPresenter(), notifications: FakeNotificationScheduler(),
            now: harness.scene.clock.closure, idGenerator: { UUID() },
            rhythmForTier: { overrides.rhythm(for: $0) },
            language: .zhHans
        )
        let state = try await service.start(kind: .reading)
        #expect(state.statusTier == .steady)
        #expect(state.rhythm == custom)
        let active = try #require(try await harness.scene.store.activeFocusSession())
        #expect(active.readingMinutes == 33 && active.walkingMinutes == 8)
    }

    @Test("关闭身体年龄（阶段 7 Task 7）：旧 JSON 解码 bodyAgeOptOut = false；打开时不改存着的隐藏年龄行；往返与备份合并都带上它")
    func bodyAgeOptOut() throws {
        let legacy = Data(#"{"hidesAgeLine":false,"selfRatingEnabled":true,"defersAcuteAlertsToWhoop":false,"onboardingCompleted":true,"experimentEnabled":true}"#.utf8)
        let decoded = try JSONDecoder().decode(AppPreferences.self, from: legacy)
        #expect(decoded.bodyAgeOptOut == false)
        var optedOut = decoded
        optedOut.bodyAgeOptOut = true
        #expect(!optedOut.hidesAgeLine, "关闭身体年龄不改存着的隐藏年龄行")
        #expect(try JSONDecoder().decode(AppPreferences.self, from: JSONEncoder().encode(optedOut)) == optedOut)
        let merged = AppStateBackup.mergedPreferences(local: AppPreferences(), backup: optedOut)
        #expect(merged.bodyAgeOptOut)
    }

    @Test("The figure family seam: default first, not encoded while default (stored JSON unchanged), round-trips and restores")
    func figureFamily() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let plain = AppPreferences()
        #expect(plain.figureFamily == AppCoreConstants.Settings.defaultFigureFamily && plain.figureFamily == "first")
        let plainJSON = String(decoding: try encoder.encode(plain), as: UTF8.self)
        #expect(!plainJSON.contains("figureFamily"))
        #expect(try JSONDecoder().decode(AppPreferences.self, from: Data(plainJSON.utf8)) == plain)
        var chosen = plain
        chosen.figureFamily = "woman"
        let chosenJSON = String(decoding: try encoder.encode(chosen), as: UTF8.self)
        #expect(chosenJSON.contains(#""figureFamily":"woman""#))
        #expect(try JSONDecoder().decode(AppPreferences.self, from: Data(chosenJSON.utf8)) == chosen)
        // An empty or unreadable value reads the default.
        #expect(try JSONDecoder().decode(AppPreferences.self, from: Data(#"{"figureFamily":""}"#.utf8)).figureFamily == "first")
        #expect(try JSONDecoder().decode(AppPreferences.self, from: Data(#"{"figureFamily":3}"#.utf8)).figureFamily == "first")
        #expect(AppStateBackup.mergedPreferences(local: plain, backup: chosen).figureFamily == "woman")
    }

    @Test("The Health choice: not encoded while there is none (stored JSON unchanged), round-trips, an unknown value reads as none, a restore keeps the device's own")
    func healthChoice() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let plain = AppPreferences(onboardingCompleted: true)
        #expect(plain.healthChoice == nil)
        let plainJSON = String(decoding: try encoder.encode(plain), as: UTF8.self)
        #expect(!plainJSON.contains("healthChoice"))
        #expect(try JSONDecoder().decode(AppPreferences.self, from: Data(plainJSON.utf8)) == plain)
        for choice in [HealthChoice.requested, .deferred] {
            var chosen = plain
            chosen.healthChoice = choice
            let json = String(decoding: try encoder.encode(chosen), as: UTF8.self)
            #expect(json.contains(#""healthChoice":"\#(choice.rawValue)""#))
            #expect(try JSONDecoder().decode(AppPreferences.self, from: Data(json.utf8)) == chosen)
        }
        let unknown = try JSONDecoder().decode(AppPreferences.self, from: Data(#"{"healthChoice":"later","hidesAgeLine":true}"#.utf8))
        #expect(unknown.healthChoice == nil && unknown.hidesAgeLine)
        let here = AppPreferences(healthChoice: .deferred)
        let there = AppPreferences(healthChoice: .requested)
        #expect(AppStateBackup.mergedPreferences(local: here, backup: there).healthChoice == .deferred)
        #expect(AppStateBackup.mergedPreferences(local: plain, backup: there).healthChoice == nil)
        // Home hears of the look around, and of its end, among the preferences it reads.
        #expect(HomePreferences(here).isLookingAround)
        #expect(!HomePreferences(there).isLookingAround && !HomePreferences(plain).isLookingAround)
    }
}
