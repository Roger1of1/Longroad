import AppPresentation
import SwiftUI

/// 设置 › Scene & Focus（阶段 6 第 3.4 节；规格 10.2、10.5、9.2）：隐藏年龄行、专注结束时自评、走动节奏表 ▸；个人实验开关单独一节
///（`experimentEnabled`，裁定 R-P6-21：数据不离开手机、是本人的 n = 1 自我实验工具；透明度靠这里的开关与脚注、方法页的实验一节，
/// 「Learn More」推到方法页）。三个开关经 `SceneFocusSettingsModel` 各写对应的偏好。
struct SceneFocusSection: View {
    @State private var model: SceneFocusSettingsModel
    let onLearnMore: () -> Void

    init(model: SceneFocusSettingsModel, onLearnMore: @escaping () -> Void) {
        _model = State(initialValue: model)
        self.onLearnMore = onLearnMore
    }

    var body: some View {
        Section {
            Toggle("settings.sceneFocus.hideAgeLine", isOn: $model.hidesAgeLine)
                .accessibilityIdentifier(AccessibilityID.Settings.sceneFocus)
            Toggle("settings.sceneFocus.selfRating", isOn: $model.selfRatingEnabled)
            NavigationLink(value: SettingsRoute.rhythm) {
                Text("settings.rhythm.title")
            }
            .accessibilityIdentifier(AccessibilityID.Settings.rhythmTable)
        } header: {
            Text("settings.sceneFocus.header")
        } footer: {
            Text("settings.sceneFocus.footer")
        }
        Section {
            Toggle("settings.experiment.title", isOn: $model.experimentEnabled)
                .accessibilityIdentifier(AccessibilityID.Settings.experimentToggle)
        } footer: {
            FootnoteText("settings.experiment.footer", learnMore: onLearnMore)
        }
    }
}
