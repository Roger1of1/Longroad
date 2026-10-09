import AppCore
import AppPresentation
import Foundation
import Testing

/// 通知的两层开关（阶段 6 裁定 R-P6-10）：负荷提醒 = `!defersAcuteAlertsToWhoop`；高级层逐层加减 readiness。纯函数。
@Suite("通知两层开关（纯函数）")
struct AlertLayerTogglesTests {

    @Test("负荷提醒：defers false → 开；拨关写 defers true；拨开写 false")
    func strainAlertsAreTheInverseOfDeferral() {
        var preferences = AppPreferences()
        #expect(!preferences.defersAcuteAlertsToWhoop)
        #expect(AlertLayerToggles.strainAlertsOn(preferences))

        AlertLayerToggles.setStrainAlerts(false, in: &preferences)
        #expect(preferences.defersAcuteAlertsToWhoop)
        #expect(!AlertLayerToggles.strainAlertsOn(preferences))

        AlertLayerToggles.setStrainAlerts(true, in: &preferences)
        #expect(!preferences.defersAcuteAlertsToWhoop)
        #expect(AlertLayerToggles.strainAlertsOn(preferences))
    }

    @Test("负荷提醒只改 defersAcuteAlertsToWhoop 一项，偏好的其余字段不动")
    func strainAlertsTouchOnlyTheDeferral() {
        let original = AppPreferences(hidesAgeLine: true, selfRatingEnabled: false, experimentEnabled: false)
        var preferences = original
        AlertLayerToggles.setStrainAlerts(false, in: &preferences)
        var expected = original
        expected.defersAcuteAlertsToWhoop = true
        #expect(preferences == expected)
    }

    @Test("高级层：逐层加减只动那一层；三层全关允许；重复加或减幂等")
    func layersToggleIndependently() {
        let all = Set(NotificationLayer.allCases)
        let withoutAcute = AlertLayerToggles.toggled(.acute, on: false, in: all)
        #expect(withoutAcute == [.longTerm, .behavior])
        #expect(AlertLayerToggles.toggled(.acute, on: false, in: withoutAcute) == withoutAcute)
        #expect(AlertLayerToggles.toggled(.acute, on: true, in: withoutAcute) == all)
        #expect(AlertLayerToggles.toggled(.longTerm, on: true, in: all) == all)

        var layers = all
        for layer in NotificationLayer.allCases {
            layers = AlertLayerToggles.toggled(layer, on: false, in: layers)
        }
        #expect(layers.isEmpty, "三层全关允许")
    }
}
