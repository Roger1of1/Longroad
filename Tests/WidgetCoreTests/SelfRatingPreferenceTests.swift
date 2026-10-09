import AppCore
import Foundation
import Testing
@testable import WidgetCore

/// 设置里关掉自评时，Live Activity 不放自评按钮、走动段不给分段自评（阶段 6 Task 10；与走动通知不带自评动作同一个开关，裁定 R-P7-B2）。
@Suite("组件读「自评」开关")
struct SelfRatingPreferenceTests {

    @Test("与主 app 同一份偏好：AppPreferences 存进 App Group 的，组件读得出来；没存过、解不开、缺键都按开")
    func readsTheAppsPreference() {
        let defaults = Fixture.makeDefaults()
        #expect(SelfRatingPreference.isEnabled(in: defaults), "没存过")

        AppPreferences(selfRatingEnabled: false).save(to: SharedDefaults(defaults))
        #expect(!SelfRatingPreference.isEnabled(in: defaults))

        AppPreferences(hidesAgeLine: true, selfRatingEnabled: true).save(to: SharedDefaults(defaults))
        #expect(SelfRatingPreference.isEnabled(in: defaults))

        defaults.set(Data("{}".utf8), forKey: AppCoreConstants.Settings.preferencesDefaultsKey)
        #expect(SelfRatingPreference.isEnabled(in: defaults), "缺键按开（与 AppPreferences 的缺省相同）")

        defaults.set(Data("not json".utf8), forKey: AppCoreConstants.Settings.preferencesDefaultsKey)
        #expect(SelfRatingPreference.isEnabled(in: defaults), "解不开按开，与 AppPreferences.load 同一取舍")
        #expect(AppPreferences.load(from: SharedDefaults(defaults)).selfRatingEnabled)
    }
}
