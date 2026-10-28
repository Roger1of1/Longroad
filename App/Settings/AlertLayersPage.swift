import AppCore
import AppPresentation
import SwiftUI

/// 「Alert layers」页（阶段 6 裁定 R-P6-10；承接清单第五节「通知 readiness 切换」；样稿没画，按本系统）：页眉「Settings」、标题、导语（每层管什么、
/// 缺省全开、给微调用、Strain alerts 关着时这里怎么开都不发负荷提醒）；三个小方框（短期变化 → 负荷提醒；长期趋势与作息习惯 → 周日小结），
/// 每个下面一句它管什么。只写 readiness（`NotificationSettingsModel.setLayer`），不碰 Strain alerts。生效的夜间来源是 WHOOP 时再一条页边注：
/// 这些层按 WHOOP 数据调过，删除 WHOOP 数据时全部复位为开（readiness 在 `whoopDerivedDefaultsKeys` 里）。
/// Release 也有（TestFlight 是 Release 构建）；DEBUG 的 `-DVScreen alertLayers` 直达这一页（`SettingsRoute.initialPath`）。
///
/// The three boxes and the note are one card under the lead (D-UI-15 carried to settings, 28 October 2026).
struct AlertLayersPage: View {
    @State private var model: NotificationSettingsModel

    /// The page's card (a constant per place).
    private static let cardSeed: Int = 6

    init(model: NotificationSettingsModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        IndexPage(
            backLabel: Text("common.settings"),
            title: Text("settings.alertLayers.title"),
            lead: Text("settings.alertLayers.footer"),
            identifier: AccessibilityID.Settings.alertLayersScreen
        ) {
            NotebookCard(
                seed: Self.cardSeed, top: 4, bottom: model.mentionsWhoopAlerts ? 15 : 4, endsWithRuledRow: !model.mentionsWhoopAlerts
            ) {
                ForEach(NotificationLayer.allCases, id: \.self) { layer in
                    TickBoxRow(title: Text(Self.titleKey(layer)), subtitle: Text(Self.detailKey(layer)), isOn: binding(for: layer))
                }
                if model.mentionsWhoopAlerts {
                    MarginNote(mark: .band, text: Text("settings.alertLayers.whoopResetNote"))
                }
            }
            .padding(.top, NotebookMetrics.pieceSpacing)
        }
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
