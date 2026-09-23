import AppCore
import SwiftUI

/// 画面与专注（规格 10.6「设置页」：隐藏年龄行、急性预警交给 WHOOP、自评开关、走动节奏表）。
struct SceneFocusSection: View {
    let environment: AppEnvironment

    var body: some View {
        Section {
            Toggle("隐藏年龄行", isOn: preference(\.hidesAgeLine))
            Toggle("专注结束时自评", isOn: preference(\.selfRatingEnabled))
            Toggle("急性预警交给 WHOOP", isOn: preference(\.defersAcuteAlertsToWhoop))
            NavigationLink("走动节奏表") {
                RhythmSettingsScreen(environment: environment)
            }
        } header: {
            Text("画面与专注")
        } footer: {
            Text("隐藏年龄行后点小人不再出年龄。自评是个人实验与精神预报唯一的校准标签，建议开着。「急性预警交给 WHOOP」打开后，本 app 以后只看长期变化、不推急性提示（通知在后续版本启用）。")
        }
    }

    private func preference(_ keyPath: WritableKeyPath<AppPreferences, Bool>) -> Binding<Bool> {
        Binding {
            environment.preferences[keyPath: keyPath]
        } set: { value in
            environment.updatePreferences { $0[keyPath: keyPath] = value }
        }
    }
}
