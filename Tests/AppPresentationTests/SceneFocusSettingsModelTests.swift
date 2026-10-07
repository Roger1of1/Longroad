import AppCore
import AppPresentation
import Foundation
import Testing

/// 设置 › Scene & Focus 的三个开关（阶段 6 Task 7；裁定 R-P6-21）：各写对应的那一项偏好，值没变不写，别的偏好不动。
@Suite("画面与专注设置模型")
@MainActor
struct SceneFocusSettingsModelTests {

    @Test("隐藏年龄行、自评开关各写对应偏好（只改那一项；值没变不写）")
    func ageLineAndSelfRatingWriteTheirPreferences() {
        let settings = FakeSettingsPort()
        let model = SceneFocusSettingsModel(settings: settings)
        #expect(!model.hidesAgeLine && model.selfRatingEnabled, "缺省：显示年龄行、自评开着")

        model.hidesAgeLine = true
        #expect(settings.preferences.hidesAgeLine)
        #expect(settings.preferences.selfRatingEnabled && settings.preferences.experimentEnabled, "别的偏好不动")
        #expect(settings.calls == ["updatePreferences"])

        model.hidesAgeLine = true
        #expect(settings.calls == ["updatePreferences"], "值没变不写")

        model.selfRatingEnabled = false
        #expect(!settings.preferences.selfRatingEnabled)
        #expect(settings.preferences.hidesAgeLine && settings.preferences.experimentEnabled)
        #expect(!model.selfRatingEnabled)
        #expect(settings.calls == ["updatePreferences", "updatePreferences"])
    }

    @Test("实验开关写 experimentEnabled（缺省开；关了再开；不碰节奏表与通知偏好）")
    func experimentToggleWritesExperimentEnabled() {
        let settings = FakeSettingsPort()
        let model = SceneFocusSettingsModel(settings: settings)
        #expect(model.experimentEnabled)
        let before = settings.preferences

        model.experimentEnabled = false
        #expect(!settings.preferences.experimentEnabled)
        var expected = before
        expected.experimentEnabled = false
        #expect(settings.preferences == expected, "只改 experimentEnabled 一项")
        #expect(settings.calls == ["updatePreferences"])

        model.experimentEnabled = true
        #expect(settings.preferences.experimentEnabled)
        #expect(settings.calls == ["updatePreferences", "updatePreferences"])
    }

    @Test("身体年龄开关写取反的 bodyAgeOptOut（缺省开；关了再开；只改那一项）")
    func bodyAgeToggleWritesOptOut() {
        let settings = FakeSettingsPort()
        let model = SceneFocusSettingsModel(settings: settings)
        #expect(model.showsBodyAge, "缺省：身体年龄开着")
        let before = settings.preferences

        model.showsBodyAge = false
        var expected = before
        expected.bodyAgeOptOut = true
        #expect(settings.preferences == expected, "只改 bodyAgeOptOut 一项")
        #expect(!model.showsBodyAge)
        #expect(settings.calls == ["updatePreferences"])

        model.showsBodyAge = false
        #expect(settings.calls == ["updatePreferences"], "值没变不写")

        model.showsBodyAge = true
        #expect(!settings.preferences.bodyAgeOptOut)
        #expect(settings.calls == ["updatePreferences", "updatePreferences"])
    }

    @Test("开关的显示值随端口的偏好变（别处改了偏好，这里读到的是新的）")
    func readsThroughThePort() {
        let settings = FakeSettingsPort()
        let model = SceneFocusSettingsModel(settings: settings)
        settings.preferences.hidesAgeLine = true
        settings.preferences.experimentEnabled = false
        #expect(model.hidesAgeLine)
        #expect(!model.experimentEnabled)
        #expect(settings.calls.isEmpty)
    }
}
