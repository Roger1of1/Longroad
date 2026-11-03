import AppPresentation
import SwiftUI

/// 运行报告的预览（阶段 6 Task 8；承接清单「分享诊断」；样稿没画，按本系统的弹层）：本人点「Share diagnostics」后弹出——页边栏 `page`、标签、
/// 关闭键；生成中一句状态行，生成好先一句说明（不点分享什么都不离开这台 iPhone），再是**全文**（Reddit Mono、可选中、可滚动）；页脚一个
/// 「Share」主按钮，本人点了才经系统分享面板发出（`ShareLink`），不自动上传。关掉即丢弃（呈现它的 `DataPage` 在 `onDismiss` 里调
/// `DiagnosticsModel.discard()`）。中文界面叫「运行报告」，与隐私政策同名（「诊断」二字在一般健康口径的禁用表里）。
///
/// The preface and the report are one card on the sheet (D-UI-15 carried to the sheets, 28 October 2026); Share stays in the
/// sheet's footer.
struct DiagnosticsSheet: View {
    let model: DiagnosticsModel

    @Environment(\.dismiss) private var dismiss

    /// The sheet's card (a constant per place).
    private static let cardSeed: Int = 8

    var body: some View {
        DetailSheetFrame(
            mark: .page,
            label: Text("settings.data.diagnostics.title"),
            close: NotebookCloseAction(identifier: AccessibilityID.Settings.diagnosticsClose) {
                dismiss()
            }
        ) {
            NotebookCard(seed: Self.cardSeed, placement: .sheetColumn, top: 16, bottom: 18) {
                if let report = model.report {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("settings.data.diagnostics.preface")
                            .notebookText(.fine)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(verbatim: report)
                            .notebookFont(NotebookFont.fact)
                            .foregroundStyle(NotebookColor.ink.color)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier(AccessibilityID.Settings.diagnosticsPreview)
                    }
                } else {
                    StatusLine(Text("settings.data.diagnostics.generating"))
                }
            }
        } footer: {
            if let report = model.report {
                DetailSheetFooter {
                    ShareLink(item: report) {
                        Label {
                            Text("settings.data.diagnostics.share")
                        } icon: {
                            MarkImage(.export)
                        }
                    }
                    .buttonStyle(.notebookPrimary)
                    .accessibilityIdentifier(AccessibilityID.Settings.diagnosticsShare)
                }
            }
        }
        .presentationDetents([.large])
    }
}
