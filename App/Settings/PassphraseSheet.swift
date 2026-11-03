import AppPresentation
import SwiftUI

/// 备份口令弹层（`PassphraseRequest`；样稿没画，按本系统的弹层）：页边栏导出或导入的记号、标签「Data」、关闭键；标题（设一个备份口令 / 输入备份口令）；
/// 口令字段（导出要输两遍）；下面一句状态行——失败的原因、两次不一致、或「忘了口令就打不开」的提醒；页脚一个主按钮（Export / Import，进行中
/// 「Working…」）。口令只在内存里、只在提交的这一次交给端口（`BackupModel`），不存任何地方；口令强度由本人负责（`VitalsExport.encrypt` 只拒绝空口令）。
/// 一致才可提交（`BackupModel.canSubmit`）；失败留在本页、如实说原因（`BackupFailure`，导入的每一种都说「没有导入任何内容」），成功收起。
/// 改口令时清掉上一次的原因。进行中收不起、没有关闭键。
///
/// The title, the fields and the note are one card on the sheet (D-UI-15 carried to the sheets, 28 October 2026); the button
/// stays in the sheet's footer.
struct PassphraseSheet: View {
    let request: PassphraseRequest
    let model: BackupModel

    /// The sheet's card (a constant per place).
    private static let cardSeed: Int = 5

    @Environment(\.dismiss) private var dismiss
    @State private var passphrase = ""
    @State private var confirmation = ""

    var body: some View {
        DetailSheetFrame(
            mark: request.requiresConfirmation ? .export : .import,
            label: Text("settings.data.title"),
            close: closeAction
        ) {
            NotebookCard(seed: Self.cardSeed, placement: .sheetColumn, top: 16, bottom: 18) {
                DetailPageTitle(Text(request.title))
                VStack(alignment: .leading, spacing: 14) {
                    PassphraseField(label: Text("settings.data.passphrase.field")) {
                        if request.requiresConfirmation {
                            SecureField("settings.data.passphrase.field", text: $passphrase, prompt: Text(verbatim: ""))
                                .textContentType(.newPassword)
                        } else {
                            SecureField("settings.data.passphrase.field", text: $passphrase, prompt: Text(verbatim: ""))
                                .textContentType(.password)
                        }
                    }
                    if request.requiresConfirmation {
                        PassphraseField(label: Text("settings.data.passphrase.confirmField")) {
                            SecureField("settings.data.passphrase.confirmField", text: $confirmation, prompt: Text(verbatim: ""))
                                .textContentType(.newPassword)
                        }
                    }
                    note
                }
            }
        } footer: {
            DetailSheetFooter {
                Button {
                    Task { await submit() }
                } label: {
                    Text(submitTitle)
                }
                .buttonStyle(.notebookPrimary)
                .disabled(!canSubmit)
            }
        }
        .presentationDetents([.medium, .large])
        .interactiveDismissDisabled(model.isWorking)
        .onChange(of: passphrase) {
            model.clearFailure()
        }
    }

    private var closeAction: NotebookCloseAction? {
        guard !model.isWorking else { return nil }
        return NotebookCloseAction(identifier: AccessibilityID.Settings.passphraseClose) {
            dismiss()
        }
    }

    @ViewBuilder
    private var note: some View {
        if let failure = model.failure {
            StatusLine(Text(failure.messageKey(for: request)))
        } else if request.requiresConfirmation && BackupModel.isTooShort(passphrase: passphrase) {
            StatusLine(Text("settings.data.passphrase.tooShort"))
        } else if request.requiresConfirmation && BackupModel.isMismatched(passphrase: passphrase, confirmation: confirmation) {
            StatusLine(Text("settings.data.passphrase.mismatch"))
        } else if request.requiresConfirmation {
            StatusLine(Text("settings.data.passphrase.footer"))
        }
    }

    private var submitTitle: LocalizedStringKey {
        model.isWorking ? "settings.data.passphrase.working" : request.actionTitle
    }

    private var canSubmit: Bool {
        !model.isWorking
            && BackupModel.canSubmit(passphrase: passphrase, confirmation: request.requiresConfirmation ? confirmation : nil)
    }

    private func submit() async {
        let succeeded: Bool
        switch request {
        case .export:
            succeeded = await model.export(passphrase: passphrase, confirmation: confirmation)
        case .importBackup(let url):
            succeeded = await model.importBackup(from: url, passphrase: passphrase)
        }
        if succeeded {
            dismiss()
        }
    }
}

/// 一个口令字段：小型大写的名字（读屏不重复读，输入框自己带名字）、输入（墨色）、1.5 pt 的钢笔蓝下划线，至少 44 高。
private struct PassphraseField<Field: View>: View {
    let label: Text
    let field: Field

    init(label: Text, @ViewBuilder field: () -> Field) {
        self.label = label
        self.field = field()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            label
                .notebookText(.factLabel)
                .accessibilityHidden(true)
            field
                .notebookFont(NotebookFont.lead)
                .foregroundStyle(NotebookColor.ink.color)
                .padding(.vertical, 8)
                .frame(minHeight: NotebookMetrics.minimumHitTarget)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(NotebookColor.pen.color)
                        .frame(height: 1.5)
                        .accessibilityHidden(true)
                }
        }
    }
}
