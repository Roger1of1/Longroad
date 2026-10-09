import AppCore
import AppPresentation
import SwiftUI

/// 设置的「You」页（阶段 6 第 3.4 节；规格 10.6「设置页」、6.3、6.6、16 第 4 条）：性别 / 出生年份 / 经期（读自健康 app，只读）、
/// 规律训练、地区（寿命表与公共假日，R-P6-16）、VO2 max 校准、睡眠 RHR 参照点、WHOOP 换设备日期 ▸（R-P6-15）。
///
/// 性别与生日来自健康 app，这里只显示、不另存一份——两份会各说各话；没填给去健康 app 的入口。其余存 `ProfileSettings`，
/// 每改一项组合根就重建引擎一侧（`ProfileSettingsModel`）。
struct ProfileSettingsPage: View {
    @State private var model: ProfileSettingsModel
    /// VO2 与 RHR 两个数字框共用：数字键盘没有回车键，`TextField(value:format:)` 只在提交（回车或失焦）时写回绑定——
    /// 不给一个收键盘的「完成」，输入的值落不进绑定，「Save」一直是灰的。
    @FocusState private var editingNumber: Bool

    init(model: ProfileSettingsModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        Form {
            Section {
                ProfileFactsView(facts: model.healthFacts)
                Button("settings.profile.reload") {
                    Task { await model.reloadFacts() }
                }
                if model.facts.needsHealthDetails, let health = URL(string: AppCoreConstants.Links.health) {
                    Link("settings.profile.openHealth", destination: health)
                }
            } header: {
                Text("settings.profile.health.header").sectionCaption()
            } footer: {
                Text("settings.profile.health.footer").sectionCaption()
            }
            Section {
                Toggle("settings.profile.regularlyTrained", isOn: $model.isRegularlyTrained)
            } footer: {
                Text("settings.profile.regularlyTrained.footer").sectionCaption()
            }
            Section {
                RegionPicker(selection: $model.region)
            } footer: {
                Text("settings.region.footer").sectionCaption()
            }
            Section {
                VO2CalibrationRow(model: model, editing: $editingNumber)
            } footer: {
                Text("settings.vo2.footer").sectionCaption()
            }
            Section {
                SleepRHRReferenceRow(model: model, editing: $editingNumber)
            } footer: {
                Text("settings.rhr.footer").sectionCaption()
            }
            Section {
                NavigationLink(value: SettingsRoute.hardwareChanges) {
                    Text("settings.hardwareChanges.title")
                }
                .accessibilityIdentifier(AccessibilityID.Settings.hardwareChanges)
            } footer: {
                Text("settings.hardwareChanges.linkFooter").sectionCaption()
            }
        }
        .accessibilityIdentifier(AccessibilityID.Settings.profileScreen)
        .navigationTitle("settings.you.title")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("common.done") { editingNumber = false }
            }
        }
        .task {
            await model.loadFactsIfNeeded()
        }
    }
}
