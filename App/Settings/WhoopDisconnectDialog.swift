import AppCore
import SwiftUI

/// WHOOP 页「Disconnect…」的确认框（阶段 6 第 3.4 节；裁定 R-P5-B9、B10）：两个破坏性选项（保留历史 / 同时删除 WHOOP 数据）+ 取消。
/// 说明兑现隐私政策的两句：断开即删除手机上的 WHOOP 凭据；可选同时删除 WHOOP 数据，专注会话与实验记录保留。
/// 确认之后才调 `onDisconnect`（模型 `WhoopDisconnectModel.disconnect(_:)`）；确认之前什么也不删。
struct WhoopDisconnectDialog: ViewModifier {
    @Binding var isPresented: Bool
    let onDisconnect: (WhoopDisconnectMode) -> Void

    func body(content: Content) -> some View {
        content
            .confirmationDialog("settings.whoop.disconnect.title", isPresented: $isPresented, titleVisibility: .visible) {
                Button("settings.whoop.disconnect.keepHistory", role: .destructive) {
                    onDisconnect(.keepHistory)
                }
                Button("settings.whoop.disconnect.deleteData", role: .destructive) {
                    onDisconnect(.deleteWhoopData)
                }
                Button("common.cancel", role: .cancel) {}
            } message: {
                Text("settings.whoop.disconnect.message")
            }
    }
}

extension View {
    /// WHOOP 断开的确认框（见 `WhoopDisconnectDialog`）。
    func whoopDisconnectDialog(isPresented: Binding<Bool>, onDisconnect: @escaping (WhoopDisconnectMode) -> Void) -> some View {
        modifier(WhoopDisconnectDialog(isPresented: isPresented, onDisconnect: onDisconnect))
    }
}
