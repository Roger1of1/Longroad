import AppPresentation
import SwiftUI
import UniformTypeIdentifiers

/// 设置 › Data（阶段 6 第 3.4 节、Task 8；规格 11.1、11.7）：Export Encrypted Backup、Import Backup、Import WHOOP Journal、
/// Share Diagnostics（先预览全文、本人点分享才经系统分享面板发出）、Delete All Data（先列出删什么、不删什么，确认之后才删）。
/// 按钮的名字与隐私政策一致（`PrivacyPolicyContent`）。
///
/// 锁定时整页照常可用（裁定 R-P6-9：隐私政策承诺导出与删除只凭本人操作、任何时候可做）——这里不看权益，四个模型也不看。
/// 判定（口令能否提交、错误映射、结果计数、删除的确认）都在 `AppPresentation` 的模型里；这里只排版、弹页、把枚举换成目录键。
///
/// 一个视图上只挂一个 `fileImporter`（挂两个时 SwiftUI 只认最后一个）：备份与 journal 共用，用途记在 `importKind`（收起之后仍在，
/// 不怕完成回调与收起的先后）。DEBUG 的 `-DVScreen diagnostics`：设置推到本页（`SettingsRoute.initialPath`），本页再自动打开一次预览。
struct DataPage: View {
    @State private var backup: BackupModel
    @State private var journal: JournalImportModel
    @State private var diagnostics: DiagnosticsModel
    @State private var deleteAll: DeleteAllModel
    @State private var passphraseRequest: PassphraseRequest?
    @State private var showsImporter = false
    @State private var importKind: FileImportKind = .backup
    /// 文件选择器没能给出文件的那一种（提示显示在对应的那一节）。
    @State private var unreadableFile: FileImportKind?
    @State private var showsDiagnostics = false
    @State private var openedDebugDiagnostics = false

    /// DEBUG 直达预览时等设置页的弹出动画走完再弹（同时弹两层会被系统丢掉）。
    private static let debugPresentationDelay: Duration = .milliseconds(800)

    init(backup: BackupModel, journal: JournalImportModel, diagnostics: DiagnosticsModel, deleteAll: DeleteAllModel) {
        _backup = State(initialValue: backup)
        _journal = State(initialValue: journal)
        _diagnostics = State(initialValue: diagnostics)
        _deleteAll = State(initialValue: deleteAll)
    }

    var body: some View {
        Form {
            backupSection
            journalSection
            diagnosticsSection
            DeleteAllSection(model: deleteAll)
        }
        .accessibilityIdentifier(AccessibilityID.Settings.dataScreen)
        .navigationTitle("settings.data.title")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $passphraseRequest) { request in
            PassphraseSheet(request: request, model: backup)
        }
        .sheet(isPresented: $showsDiagnostics, onDismiss: { diagnostics.discard() }) {
            DiagnosticsSheet(model: diagnostics)
        }
        .sheet(isPresented: deleteConfirmationPresented) {
            DeleteAllConfirmationSheet(model: deleteAll)
        }
        .fileImporter(isPresented: $showsImporter, allowedContentTypes: importKind.contentTypes) { result in
            filePicked(result, for: importKind)
        }
        .task {
            await openDiagnosticsForDebugLaunch()
        }
    }

    // MARK: - 节

    private var backupSection: some View {
        Section {
            Button("settings.data.export.button") {
                backup.clearFailure()
                passphraseRequest = .export
            }
            .disabled(backup.isWorking)
            .accessibilityIdentifier(AccessibilityID.Settings.exportButton)
            if let file = backup.exportedFile {
                ShareLink("settings.data.export.share", item: file)
                    .accessibilityIdentifier(AccessibilityID.Settings.exportShare)
                FootnoteText("settings.data.export.ready")
            }
            Button("settings.data.import.button") {
                pickFile(.backup)
            }
            .disabled(backup.isWorking)
            .accessibilityIdentifier(AccessibilityID.Settings.importBackupButton)
            if unreadableFile == .backup {
                FootnoteText("settings.data.fileOpenFailed")
            }
            if let report = backup.importReport {
                ImportReportText(report: report)
            }
        } header: {
            Text("settings.data.backup.header").sectionCaption()
        } footer: {
            Text("settings.data.backup.footer").sectionCaption()
        }
    }

    private var journalSection: some View {
        Section {
            Button("settings.data.journal.button") {
                pickFile(.journal)
            }
            .disabled(journal.isWorking)
            .accessibilityIdentifier(AccessibilityID.Settings.importJournalButton)
            if journal.isWorking {
                ProgressView()
            }
            if unreadableFile == .journal {
                FootnoteText("settings.data.fileOpenFailed")
            }
            if let outcome = journal.outcome {
                JournalImportOutcomeText(outcome: outcome)
            }
        } header: {
            Text("settings.data.journal.header").sectionCaption()
        } footer: {
            Text("settings.data.journal.footer").sectionCaption()
        }
    }

    private var diagnosticsSection: some View {
        Section {
            Button("settings.data.diagnostics.button") {
                openDiagnostics()
            }
            .accessibilityIdentifier(AccessibilityID.Settings.diagnosticsButton)
        } footer: {
            Text("settings.data.diagnostics.footer").sectionCaption()
        }
    }

    // MARK: - 动作

    /// 删除的确认页随模型的阶段开关：确认中与删除中开着；删完（根路由随即回引导）或没删完（本页那一节如实说）就收起。
    /// 本人下滑收起或点取消 = 取消（模型只在确认中认取消，删除开始之后收不起、也取消不了）。
    private var deleteConfirmationPresented: Binding<Bool> {
        Binding {
            deleteAll.phase == .confirming || deleteAll.phase == .deleting
        } set: { presented in
            if !presented { deleteAll.cancel() }
        }
    }

    private func pickFile(_ kind: FileImportKind) {
        unreadableFile = nil
        importKind = kind
        showsImporter = true
    }

    private func filePicked(_ result: Result<URL, any Error>, for kind: FileImportKind) {
        switch result {
        case .success(let url):
            switch kind {
            case .backup:
                backup.clearFailure()
                passphraseRequest = .importBackup(url)
            case .journal:
                Task { await journal.importJournal(from: url) }
            }
        case .failure:
            unreadableFile = kind
        }
    }

    /// 只在本人点「Share Diagnostics」时生成（`DiagnosticsModel.generate`）；预览收起即丢弃（`.sheet` 的 `onDismiss`）。
    private func openDiagnostics() {
        showsDiagnostics = true
        Task { await diagnostics.generate() }
    }

    private func openDiagnosticsForDebugLaunch() async {
        guard DebugLaunchScreen.current == .diagnostics, !openedDebugDiagnostics else { return }
        openedDebugDiagnostics = true
        try? await Task.sleep(for: Self.debugPresentationDelay)
        openDiagnostics()
    }
}
