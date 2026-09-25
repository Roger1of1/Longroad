import AppCore
import SwiftUI

/// 数据权利（阶段 5 B 线，裁定 R-P5-B10、B11）：断开 WHOOP 并删除 WHOOP 数据、删除全部数据。两项都要确认；删除前不自动导出
///（加密导出在「数据」一节，是另一个显式动作）。文案是占位，定稿与英文本地化在 UI 阶段。
struct DataRightsSection: View {
    let environment: AppEnvironment

    @State private var confirmsWhoopPurge = false
    @State private var confirmsDeleteAll = false
    @State private var isWorking = false
    @State private var message: String?

    var body: some View {
        Section {
            if environment.whoopState != .notConfigured {
                Button("断开 WHOOP 并删除 WHOOP 数据", role: .destructive) { confirmsWhoopPurge = true }
                    .disabled(isWorking)
                    .confirmationDialog("删除 WHOOP 数据？", isPresented: $confirmsWhoopPurge, titleVisibility: .visible) {
                        Button("断开并删除", role: .destructive) {
                            Task { await run(done: "WHOOP 已断开，WHOOP 数据已从这台手机删除") { try await environment.disconnectWhoop(mode: .deleteWhoopData) } }
                        }
                        Button("common.cancel", role: .cancel) {}
                    } message: {
                        Text(Self.whoopPurgeExplanation)
                    }
            }
            Button("删除全部数据", role: .destructive) { confirmsDeleteAll = true }
                .disabled(isWorking)
                .confirmationDialog("删除全部数据？", isPresented: $confirmsDeleteAll, titleVisibility: .visible) {
                    Button("全部删除", role: .destructive) {
                        Task { await run(done: "已删除这台手机上 DualVitals 的全部数据") { try await environment.deleteAllData() } }
                    }
                    Button("common.cancel", role: .cancel) {}
                } message: {
                    Text(Self.deleteAllExplanation)
                }
            if let message {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("删除数据")
        } footer: {
            Text("删除不可撤销。需要保留的话先在「数据」里加密导出。苹果健康与 WHOOP 账户里的数据不受影响，App Store 的购买可以恢复。")
        }
    }

    static let whoopPurgeExplanation =
        "请 WHOOP 撤销本 app 的授权，删除手机上的 WHOOP 凭据、从 WHOOP 同步来的全部记录以及由它们算出的结果。专注会话与个人实验记录保留。"
    static let deleteAllExplanation =
        "删除这台手机上 DualVitals 存的一切（包括 WHOOP 凭据与设置），app 回到第一次打开的状态。"

    private func run(done: String, _ action: () async throws -> Void) async {
        isWorking = true
        defer { isWorking = false }
        do {
            try await action()
            message = done
        } catch {
            message = "没能删干净，下次打开 app 会接着删：\(String(describing: error))"
        }
    }
}
