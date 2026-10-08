import AppCore
import AppPresentation
import SwiftUI

/// 「WHOOP Device Changes」页（阶段 6 裁定 R-P6-15；承接清单第三节「硬件更换」、第五节「UI 待做」）：按日期登记换了新 WHOOP 的那一天
///（日期选择器不晚于今天；存当地当天 12:00，`HardwareChangeDay`），列表降序、左滑删。脚注写更换之后的影响（设置页允许数字）。
/// 每次增删经 `ProfileSettingsModel` 写一次 `updateProfileSettings`：组合根重建引擎，下一次运行全量重放。
struct HardwareChangesPage: View {
    @State private var model: ProfileSettingsModel
    @State private var pickedDate = Date.now

    init(model: ProfileSettingsModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        Form {
            Section {
                DatePicker(
                    "settings.hardwareChanges.date", selection: $pickedDate, in: ...model.latestSelectableDate, displayedComponents: .date
                )
                Button("settings.hardwareChanges.add") {
                    model.addHardwareChange(on: pickedDate)
                }
                .disabled(!model.canAddHardwareChange(on: pickedDate))
            } footer: {
                Text("settings.hardwareChanges.footer").sectionCaption()
            }
            Section {
                if model.hardwareChangeDays.isEmpty {
                    Text("settings.hardwareChanges.empty")
                        .foregroundStyle(ChromeColors.secondaryText)
                } else {
                    ForEach(model.hardwareChangeDays, id: \.self) { day in
                        Text(model.date(for: day), format: .dateTime.year().month(.wide).day())
                    }
                    .onDelete { offsets in
                        model.removeHardwareChanges(at: offsets)
                    }
                }
            } header: {
                Text("settings.hardwareChanges.recorded").sectionCaption()
            }
        }
        .accessibilityIdentifier(AccessibilityID.Settings.hardwareChangesScreen)
        .navigationTitle("settings.hardwareChanges.title")
        .navigationBarTitleDisplayMode(.inline)
    }
}
