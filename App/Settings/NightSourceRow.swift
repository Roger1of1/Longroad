import AppPresentation
import SwiftUI
import VitalsCore

/// 设置 Connections 最上面一行「Night Data」（阶段 6 附录 C 裁定 R-P6-35）：WHOOP / Apple Watch 两选一。选择器显示组合根生效的来源；
/// 选另一个先弹确认（换来源等于换设备：从下一夜起按新来源、基线重建要几周、之前的数据保留不混用），确认才写设置（判定在
/// `NightSourceChoiceModel`）。组合根随后自己重算来源、记换来源、重建、需要时补申请 Apple 的夜间读项。
struct NightSourceRow: View {
    @State private var model: NightSourceChoiceModel

    init(model: NightSourceChoiceModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        Picker("settings.nightData.title", selection: selection) {
            Text("settings.nightData.whoop").tag(NightSource.whoop)
            Text("settings.nightData.appleWatch").tag(NightSource.appleWatch)
        }
        .accessibilityIdentifier(AccessibilityID.Settings.nightSource)
        .confirmationDialog(
            "settings.nightData.confirm.title", isPresented: confirming, titleVisibility: .visible, presenting: model.pendingChoice
        ) { choice in
            // 选择随按钮传回：对话框收起时系统可能先把 isPresented 置假（这里据此 cancel）再跑按钮动作。
            Button(Self.switchKey(choice)) { model.confirm(choice) }
            Button("common.cancel", role: .cancel) { model.cancel() }
        } message: { choice in
            Text(Self.messageKey(choice))
        }
    }

    /// 选择器读生效的来源；点了别的交给模型（同值什么也不做，不同值等确认）。
    private var selection: Binding<NightSource> {
        Binding {
            model.current
        } set: { source in
            model.choose(source)
        }
    }

    private var confirming: Binding<Bool> {
        Binding {
            model.isConfirming
        } set: { presented in
            if !presented { model.cancel() }
        }
    }

    private static func switchKey(_ source: NightSource) -> LocalizedStringKey {
        switch source {
        case .whoop: "settings.nightData.confirm.switchToWhoop"
        case .appleWatch: "settings.nightData.confirm.switchToAppleWatch"
        }
    }

    private static func messageKey(_ source: NightSource) -> LocalizedStringKey {
        switch source {
        case .whoop: "settings.nightData.confirm.messageWhoop"
        case .appleWatch: "settings.nightData.confirm.messageAppleWatch"
        }
    }
}
