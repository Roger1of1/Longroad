import SwiftUI

/// 备份口令页（`PassphraseRequest`）。口令只在内存里交给 `VitalsExport`，不存任何地方；口令强度由本人负责
///（`VitalsExport.encrypt` 只拒绝空口令）。
struct PassphraseSheet: View {
    let request: PassphraseRequest
    /// 返回 nil = 成功（收起），否则是要显示的错误。
    let perform: (String) async -> String?

    @Environment(\.dismiss) private var dismiss
    @State private var passphrase = ""
    @State private var confirmation = ""
    @State private var isWorking = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("口令", text: $passphrase)
                        .textContentType(.newPassword)
                    if request.requiresConfirmation {
                        SecureField("再输一遍", text: $confirmation)
                            .textContentType(.newPassword)
                    }
                } footer: {
                    if let error {
                        Text(error).foregroundStyle(.red)
                    } else if request.requiresConfirmation {
                        Text("口令丢了备份就打不开，app 无法找回。")
                    }
                }
                Section {
                    Button(isWorking ? "处理中…" : request.actionTitle) {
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
                }
            }
        }
        .presentationDetents([.medium])
        .interactiveDismissDisabled(isWorking)
    }

    private var canSubmit: Bool {
        guard !isWorking, !passphrase.isEmpty else { return false }
        return !request.requiresConfirmation || passphrase == confirmation
    }

    private func submit() async {
        isWorking = true
        error = await perform(passphrase)
        isWorking = false
        if error == nil {
            dismiss()
        }
    }
}
