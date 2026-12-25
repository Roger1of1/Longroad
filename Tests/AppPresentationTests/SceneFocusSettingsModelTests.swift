import AppCore
import AppPresentation
import Foundation
import Testing

/// 设置 › Scene & Focus 的三个开关（阶段 6 Task 7；裁定 R-P6-21）：各写对应的那一项偏好，值没变不写，别的偏好不动。Body age's switch
/// stands over two stored preferences since 25 December 2026 (D-UI-25), so its tests pin which of them it writes; until then it
/// wrote `bodyAgeOptOut` alone and a second switch wrote `hidesAgeLine`.
@Suite("画面与专注设置模型")
@MainActor
struct SceneFocusSettingsModelTests {

    @Test("自评开关写 selfRatingEnabled（缺省开；只改那一项；值没变不写）")
    func selfRatingWritesItsPreference() {
        let settings = FakeSettingsPort()
        let model = SceneFocusSettingsModel(settings: settings)
        #expect(model.selfRatingEnabled, "缺省：自评开着")
        var expected = settings.preferences
        expected.selfRatingEnabled = false

        model.selfRatingEnabled = false
        #expect(settings.preferences == expected, "只改 selfRatingEnabled 一项")
        #expect(!model.selfRatingEnabled)
        #expect(settings.calls == ["updatePreferences"])

        model.selfRatingEnabled = false
        #expect(settings.calls == ["updatePreferences"], "值没变不写")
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

    @Test("Show body age, off: writes hidesAgeLine alone, so the daily figure and the reports go on")
    func offHidesTheNumberAlone() {
        let settings = FakeSettingsPort()
        let model = SceneFocusSettingsModel(settings: settings)
        #expect(model.showsBodyAge, "on by default")
        var expected = settings.preferences
        expected.hidesAgeLine = true

        model.showsBodyAge = false
        #expect(settings.preferences == expected, "bodyAgeOptOut, which also draws the figure as a grown-up, is not written")
        #expect(!model.showsBodyAge && !model.keepsFigureGrownUp)
        #expect(settings.calls == ["updatePreferences"])

        model.showsBodyAge = false
        #expect(settings.calls == ["updatePreferences"], "nothing changed, nothing written")
    }

    @Test("Show body age, on: clears both stored preferences in one write, whichever of them hid it", arguments: [
        (true, false), (false, true), (true, true),
    ])
    func onClearsBoth(hidesAgeLine: Bool, bodyAgeOptOut: Bool) {
        let settings = FakeSettingsPort()
        settings.preferences.hidesAgeLine = hidesAgeLine
        settings.preferences.bodyAgeOptOut = bodyAgeOptOut
        let model = SceneFocusSettingsModel(settings: settings)
        #expect(!model.showsBodyAge, "either of them hides it")
        #expect(model.keepsFigureGrownUp == bodyAgeOptOut)
        var expected = settings.preferences
        expected.hidesAgeLine = false
        expected.bodyAgeOptOut = false

        model.showsBodyAge = true
        #expect(settings.preferences == expected)
        #expect(model.showsBodyAge && !model.keepsFigureGrownUp)
        #expect(settings.calls == ["updatePreferences"], "both in one write")

        model.showsBodyAge = true
        #expect(settings.calls == ["updatePreferences"], "nothing changed, nothing written")
    }

    @Test("A person who turned the older switch off finds this one off; switching it off again changes nothing")
    func theOlderSwitchIsLeftAlone() {
        let settings = FakeSettingsPort()
        settings.preferences.bodyAgeOptOut = true
        let before = settings.preferences
        let model = SceneFocusSettingsModel(settings: settings)
        model.showsBodyAge = false
        #expect(settings.preferences == before && settings.calls.isEmpty)
    }

    @Test("开关的显示值随端口的偏好变（别处改了偏好，这里读到的是新的）")
    func readsThroughThePort() {
        let settings = FakeSettingsPort()
        let model = SceneFocusSettingsModel(settings: settings)
        settings.preferences.hidesAgeLine = true
        settings.preferences.experimentEnabled = false
        #expect(!model.showsBodyAge)
        #expect(!model.experimentEnabled)
        #expect(settings.calls.isEmpty)
    }
}
