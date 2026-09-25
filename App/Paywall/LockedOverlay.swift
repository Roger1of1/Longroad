import AppPresentation
import SwiftUI

/// 锁定叠层（阶段 6 第 3.3、3.5 节）：原因相关的标题、主按钮、恢复购买、What's Included、Settings；独占，不显示任何上次的数据。
///
/// 跨车道视图桩（Task 1）：init 签名经地基闸冻结，Task 4 只改 body 与私有成员（What's Included 与 Settings 由叠层自己弹出）。
struct LockedOverlay: View {
    let reason: LockReason
    let onUnlock: () -> Void
    let onRestore: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label {
                Text(verbatim: "Locked")
            } icon: {
                Image(systemName: "lock")
            }
        }
        .accessibilityIdentifier(AccessibilityID.Locked.overlay)
    }
}
