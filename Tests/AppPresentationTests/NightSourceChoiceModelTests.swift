import AppPresentation
import Foundation
import Ingestion
import Testing
import VitalsCore

/// 设置里换夜间来源（阶段 6 附录 C 裁定 R-P6-35）：当前值取组合根生效的来源；选另一个先确认，确认之前不写；选当前值不弹确认；
/// 写入的 `ProfileSettings` 只改 `nightSource`。
@Suite("夜间来源选择")
@MainActor
struct NightSourceChoiceModelTests {

    @Test("夜间来源：当前值取端口生效的来源，不取设置里存的选择")
    func currentIsTheEffectiveSource() {
        let whoop = FakeWhoopConnectionPort(state: .connected)
        let settings = FakeSettingsPort()
        settings.profileSettings.nightSource = .appleWatch
        let model = NightSourceChoiceModel(whoop: whoop, settings: settings)
        #expect(model.current == .whoop)
        whoop.nightSource = .appleWatch
        #expect(model.current == .appleWatch)
    }

    @Test("夜间来源：选另一个先进确认，确认之前不写设置；确认写一次；取消不写")
    func confirmationGatesTheWrite() {
        let whoop = FakeWhoopConnectionPort(state: .connected)
        let settings = FakeSettingsPort()
        let model = NightSourceChoiceModel(whoop: whoop, settings: settings)

        model.choose(.appleWatch)
        #expect(model.pendingChoice == .appleWatch && model.isConfirming)
        #expect(settings.calls.isEmpty)

        model.cancel()
        #expect(model.pendingChoice == nil && !model.isConfirming)
        #expect(settings.calls.isEmpty)
        #expect(settings.profileSettings.nightSource == nil)

        model.choose(.appleWatch)
        model.confirm(.appleWatch)
        #expect(settings.calls == ["updateProfileSettings"])
        #expect(settings.profileSettings.nightSource == .appleWatch)
        #expect(model.pendingChoice == nil)

        // 对话框收起时系统可能先置 isPresented 假（视图调 cancel）再跑按钮动作：确认照样写（选择随按钮传回）。
        let other = FakeSettingsPort()
        let reordered = NightSourceChoiceModel(whoop: whoop, settings: other)
        reordered.choose(.appleWatch)
        reordered.cancel()
        reordered.confirm(.appleWatch)
        #expect(other.calls == ["updateProfileSettings"] && other.profileSettings.nightSource == .appleWatch)
    }

    @Test("夜间来源：选当前值不弹确认、不写；确认的正是生效的来源也不写")
    func choosingTheCurrentSourceIsANoOp() {
        let whoop = FakeWhoopConnectionPort(state: .notConfigured)
        whoop.nightSource = .appleWatch
        let settings = FakeSettingsPort()
        let model = NightSourceChoiceModel(whoop: whoop, settings: settings)

        model.choose(.appleWatch)
        #expect(model.pendingChoice == nil && !model.isConfirming)
        model.confirm(.appleWatch)
        #expect(settings.calls.isEmpty)

        // 先选了另一个、再改选回当前值：收起确认。
        model.choose(.whoop)
        #expect(model.pendingChoice == .whoop)
        model.choose(.appleWatch)
        #expect(model.pendingChoice == nil)
        #expect(settings.calls.isEmpty)
    }

    @Test("夜间来源：写入的 ProfileSettings 只改 nightSource")
    func confirmChangesOnlyTheNightSource() throws {
        let whoop = FakeWhoopConnectionPort(state: .connected)
        let settings = FakeSettingsPort()
        let original = ProfileSettings(
            isRegularlyTrained: true, lifeTableRegion: "GB", vo2MaxCalibration: 48.5, vo2MaxCalibrationOffset: 2.25,
            sleepRHRReferenceOverride: 57, whoopHardwareChanges: [Date(timeIntervalSince1970: 1_790_000_000)], nightSource: nil
        )
        settings.profileSettings = original
        let model = NightSourceChoiceModel(whoop: whoop, settings: settings)

        model.choose(.appleWatch)
        model.confirm(.appleWatch)
        var expected = original
        expected.nightSource = .appleWatch
        #expect(settings.profileSettings == expected)

        // 换回 WHOOP（生效来源随组合根重算变成 Apple Watch 之后）：同样只改这一项。
        whoop.nightSource = .appleWatch
        model.choose(.whoop)
        model.confirm(.whoop)
        expected.nightSource = .whoop
        #expect(settings.profileSettings == expected)
        #expect(settings.calls == ["updateProfileSettings", "updateProfileSettings"])
    }
}
