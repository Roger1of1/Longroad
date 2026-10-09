import AppCore
import AppPresentation
import SwiftUI

/// 「Alert Layers (Advanced)」页（阶段 6 裁定 R-P6-10；承接清单第五节「通知 readiness 切换」）：三层检测器各一个开关，只写 readiness
///（`NotificationSettingsModel.setLayer`），不碰 Strain Alerts。Release 也有（TestFlight 是 Release 构建，没有调试页）。
///
/// 脚注说明每层管什么（短期变化 → 负荷提醒；长期趋势与作息习惯 → 周日小结）、缺省全开、给微调用，且 Notifications 里的 Strain Alerts
/// 关着时这里怎么开都不发负荷提醒。生效的夜间来源是 WHOOP 时再说一句：这些层按 WHOOP 数据调过，删除 WHOOP 数据时全部复位为开
///（readiness 在 `whoopDerivedDefaultsKeys` 里）。DEBUG 的 `-DVScreen alertLayers` 直达这一页（`SettingsRoute.initialPath`）。
struct AlertLayersPage: View {
    @State private var model: NotificationSettingsModel

    init(model: NotificationSettingsModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        Form {
            Section {
                ForEach(NotificationLayer.allCases, id: \.self) { layer in
                    Toggle(isOn: binding(for: layer)) {
                        VStack(alignment: .leading) {
                            Text(Self.titleKey(layer))
                            Text(Self.detailKey(layer))
                                .font(.footnote)
                                .foregroundStyle(ChromeColors.secondaryText)
                        }
                    }
                }
            } footer: {
                VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing / 2) {
                    Text("settings.alertLayers.footer")
                    if model.mentionsWhoopAlerts {
                        Text("settings.alertLayers.whoopResetNote")
                    }
                }
                .sectionCaption()
            }
        }
        .accessibilityIdentifier(AccessibilityID.Settings.alertLayersScreen)
        .navigationTitle("settings.alertLayers.title")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func binding(for layer: NotificationLayer) -> Binding<Bool> {
        Binding {
            model.isLayerOn(layer)
        } set: { on in
            model.setLayer(layer, on: on)
        }
    }

    private static func titleKey(_ layer: NotificationLayer) -> LocalizedStringKey {
        switch layer {
        case .acute: "settings.alertLayers.shortTerm"
        case .longTerm: "settings.alertLayers.longTerm"
        case .behavior: "settings.alertLayers.habits"
        }
    }

    private static func detailKey(_ layer: NotificationLayer) -> LocalizedStringKey {
        switch layer {
        case .acute: "settings.alertLayers.shortTerm.detail"
        case .longTerm: "settings.alertLayers.longTerm.detail"
        case .behavior: "settings.alertLayers.habits.detail"
        }
    }
}
