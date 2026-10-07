import AppPresentation
import SwiftUI

/// 运行报告的预览（阶段 6 Task 8；承接清单「分享诊断」）：本人点「Share Diagnostics」后弹出，生成中显示进度，生成好显示**全文**
///（等宽、可选中、可滚动）；本人点「Share」才经系统分享面板发出（`ShareLink`），不自动上传。关掉即丢弃（呈现它的 `DataPage` 在
/// `onDismiss` 里调 `DiagnosticsModel.discard()`）。中文界面叫「运行报告」，与隐私政策同名（「诊断」二字在一般健康口径的禁用表里）。
struct DiagnosticsSheet: View {
    let model: DiagnosticsModel

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("settings.data.diagnostics.title")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("common.close") { dismiss() }
                            .accessibilityIdentifier(AccessibilityID.Settings.diagnosticsClose)
                    }
                    ToolbarItem(placement: .primaryAction) {
                        if let report = model.report {
                            ShareLink("settings.data.diagnostics.share", item: report)
                                .accessibilityIdentifier(AccessibilityID.Settings.diagnosticsShare)
                        }
                    }
                }
        }
    }

    @ViewBuilder
    private var content: some View {
        if let report = model.report {
            ScrollView {
                VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing) {
                    FootnoteText("settings.data.diagnostics.preface")
                    Text(verbatim: report)
                        .font(.footnote.monospaced())
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier(AccessibilityID.Settings.diagnosticsPreview)
                }
                .padding(ChromeMetrics.screenPadding)
            }
        } else {
            ProgressView("settings.data.diagnostics.generating")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
