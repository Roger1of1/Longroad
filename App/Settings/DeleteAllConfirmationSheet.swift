import AppPresentation
import SwiftUI

/// 删除全部数据的确认页（阶段 6 Task 8；裁定 R-P5-B11、R-P6-9）：先列清删什么（库里的历史、设置、WHOOP 凭据——不假定连过 WHOOP、
/// 留在 app 里的备份文件）与不删什么（Apple 健康、WHOOP 账户、App Store 的购买可恢复、已存到别处的备份），再给破坏性的确认按钮。
/// 只有点了确认才调端口（`DeleteAllModel.confirm`，一次）；取消或下滑收起什么也不删。删除中收不起、按钮不可再点。
///
/// 用自建的页而不是 `confirmationDialog`：两张清单放得下，确认与取消都带无障碍标识符（XCUITest 只按标识符定位，系统确认框的按钮
/// 不一定带上标识符）。确认按钮在底部常驻栏里，大字号下不用滚动也看得到。
struct DeleteAllConfirmationSheet: View {
    let model: DeleteAllModel

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("settings.data.deleteAll.lead")
                }
                Section {
                    Label("settings.data.deleteAll.removes.history", systemImage: "clock.arrow.circlepath")
                    Label("settings.data.deleteAll.removes.settings", systemImage: "gearshape")
                    Label("settings.data.deleteAll.removes.whoop", systemImage: "key")
                    Label("settings.data.deleteAll.removes.backups", systemImage: "doc")
                } header: {
                    Text("settings.data.deleteAll.removes.header").sectionCaption()
                }
                Section {
                    Label("settings.data.deleteAll.keeps.health", systemImage: "heart")
                    Label("settings.data.deleteAll.keeps.whoop", systemImage: "person.crop.circle")
                    Label("settings.data.deleteAll.keeps.purchase", systemImage: "bag")
                    Label("settings.data.deleteAll.keeps.savedBackups", systemImage: "folder")
                } header: {
                    Text("settings.data.deleteAll.keeps.header").sectionCaption()
                } footer: {
                    Text("settings.data.deleteAll.exportFirst").sectionCaption()
                }
            }
            .safeAreaInset(edge: .bottom) {
                confirmBar
            }
            .navigationTitle("settings.data.deleteAll.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") {
                        model.cancel()
                    }
                    .disabled(model.phase == .deleting)
                    .accessibilityIdentifier(AccessibilityID.Settings.deleteAllCancel)
                }
            }
        }
        .interactiveDismissDisabled(model.phase == .deleting)
    }

    private var confirmBar: some View {
        VStack(spacing: ChromeMetrics.itemSpacing) {
            if model.phase == .deleting {
                ProgressView("settings.data.deleteAll.deleting")
            }
            Button(role: .destructive) {
                Task { await model.confirm() }
            } label: {
                Text("settings.data.deleteAll.confirm")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
            .controlSize(.large)
            .disabled(model.phase != .confirming)
            .accessibilityIdentifier(AccessibilityID.Settings.deleteAllConfirm)
        }
        .padding(ChromeMetrics.screenPadding)
        .background(.bar)
    }
}
