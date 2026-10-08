import AppPresentation
import SwiftUI

/// 备份口令页（`PassphraseRequest`）。口令只在内存里、只在提交的这一次交给端口（`BackupModel`），不存任何地方；口令强度由本人负责
///（`VitalsExport.encrypt` 只拒绝空口令）。导出要输两遍、一致才可提交（`BackupModel.canSubmit`）；失败留在本页、如实说原因
///（`BackupFailure`，导入的每一种都说「没有导入任何内容」），成功收起。改口令时清掉上一次的原因。
struct PassphraseSheet: View {
    let request: PassphraseRequest
    let model: BackupModel

    @Environment(\.dismiss) private var dismiss
    @State private var passphrase = ""
    @State private var confirmation = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if request.requiresConfirmation {
                        SecureField("settings.data.passphrase.field", text: $passphrase)
                            .textContentType(.newPassword)
                        SecureField("settings.data.passphrase.confirmField", text: $confirmation)
                            .textContentType(.newPassword)
                    } else {
                        SecureField("settings.data.passphrase.field", text: $passphrase)
                            .textContentType(.password)
                    }
                } footer: {
                    footer.sectionCaption()
                }
                Section {
                    Button(submitTitle) {
                        Task { await submit() }
                    }
                    .disabled(!canSubmit)
                }
            }
            .navigationTitle(request.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { dismiss() }
                        .disabled(model.isWorking)
                }
            }
            .onChange(of: passphrase) {
                model.clearFailure()
            }
        }
        .presentationDetents([.medium, .large])
        .interactiveDismissDisabled(model.isWorking)
    }

    @ViewBuilder
    private var footer: some View {
        if let failure = model.failure {
            Text(failure.messageKey(for: request))
                .foregroundStyle(.red)
        } else if request.requiresConfirmation && BackupModel.isMismatched(passphrase: passphrase, confirmation: confirmation) {
            Text("settings.data.passphrase.mismatch")
        } else if request.requiresConfirmation {
            Text("settings.data.passphrase.footer")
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
