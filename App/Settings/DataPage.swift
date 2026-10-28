import AppPresentation
import SwiftUI
import UniformTypeIdentifiers

/// 设置 › Data（阶段 6 第 3.4 节、Task 8；规格 11.1、11.7；样稿 `p-data`）：页眉「Settings」、标题「Data」、导语（一切都在这台 iPhone 上，不在 iCloud
/// 备份里）；五个读数条目样的动作行——Export encrypted backup、Import backup、Import WHOOP Journal、Share diagnostics（先预览全文、本人点分享才经
/// 系统分享面板发出）、Delete all data（锈红，A5：先列出删什么、不删什么，确认之后才删）；页尾一条页边注：导出、导入、删除不看解锁。
/// 按钮的名字与隐私政策一致（`PrivacyPolicyContent`）。各自的结果写在那一行下面的状态行里（不弹提示框）：导出好了「Share backup file」与一句说明、
/// 导入的计数、journal 的计数与跳过、打不开的文件、没删干净。
///
/// 锁定时整页照常可用（裁定 R-P6-9：隐私政策承诺导出与删除只凭本人操作、任何时候可做）——这里不看权益，四个模型也不看。
/// 判定（口令能否提交、错误映射、结果计数、删除的确认）都在 `AppPresentation` 的模型里；这里只排版、弹页、把枚举换成目录键。
///
/// Public build (`AppEnvironment.whoopAvailable == false`; public release scope): no Import WHOOP Journal row, and the diagnostics
/// row does not mention WHOOP IDs (`settings.data.diagnostics.detail.public`). Purchase-free build (`purchasesAvailable == false`):
/// no margin note about unlocking at the foot of the page.
///
/// 一个视图上只挂一个 `fileImporter`（挂两个时 SwiftUI 只认最后一个）：备份与 journal 共用，用途记在 `importKind`。DEBUG 的
/// `-DVScreen diagnostics` / `deleteAll`：设置推到本页（`SettingsRoute.initialPath`），本页再自动打开一次预览 / 删除确认。
///
/// The action rows, their outcomes and the note are one card under the lead (D-UI-15 carried to settings, 28 October 2026).
struct DataPage: View {
    @State private var backup: BackupModel
    @State private var journal: JournalImportModel
    @State private var diagnostics: DiagnosticsModel
    @State private var deleteAll: DeleteAllModel
    @State private var passphraseRequest: PassphraseRequest?
    @State private var showsImporter = false
    @State private var importKind: FileImportKind = .backup
    /// 文件选择器没能给出文件的那一种（提示写在对应的那一行下面）。
    @State private var unreadableFile: FileImportKind?
    @State private var showsDiagnostics = false
    @State private var openedDebugSheet = false
    @Environment(AppEnvironment.self) private var environment

    /// DEBUG 直达时等设置页的弹出动画走完再弹（同时弹两层会被系统丢掉）。
    private static let debugPresentationDelay: Duration = .milliseconds(800)
    /// The page's card (a constant per place).
    private static let cardSeed: Int = 0

    init(backup: BackupModel, journal: JournalImportModel, diagnostics: DiagnosticsModel, deleteAll: DeleteAllModel) {
        _backup = State(initialValue: backup)
        _journal = State(initialValue: journal)
        _diagnostics = State(initialValue: diagnostics)
        _deleteAll = State(initialValue: deleteAll)
    }

    var body: some View {
        IndexPage(
            backLabel: Text("common.settings"),
            title: Text("settings.data.title"),
            lead: Text("settings.data.lead"),
            identifier: AccessibilityID.Settings.dataScreen
        ) {
            NotebookCard(
                seed: Self.cardSeed, top: 2, bottom: environment.purchasesAvailable ? 15 : 4,
                endsWithRuledRow: !environment.purchasesAvailable
            ) {
                backupRows
                if environment.whoopAvailable {
                    journalRow
                }
                ActionEntryRow(mark: .page, title: Text("settings.data.diagnostics.button"), detail: diagnosticsDetail) {
                    openDiagnostics()
                }
                .accessibilityIdentifier(AccessibilityID.Settings.diagnosticsButton)
                deleteRow
                if environment.purchasesAvailable {
                    MarginNote(mark: .tag, text: Text("paywall.purchase.footer"))
                }
            }
            .padding(.top, NotebookMetrics.pieceSpacing)
        }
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
            await openSheetForDebugLaunch()
        }
    }

    // MARK: - 行

    @ViewBuilder
    private var backupRows: some View {
        ActionEntryRow(mark: .export, title: Text("settings.data.export.button"), detail: Text("settings.data.export.detail")) {
            backup.clearFailure()
            passphraseRequest = .export
        }
        .disabled(backup.isWorking)
        .accessibilityIdentifier(AccessibilityID.Settings.exportButton)
        if let file = backup.exportedFile {
            RowOutcome {
                StatusLine(Text("settings.data.export.ready"))
                ShareLink(item: file) {
                    Text("settings.data.export.share")
                }
                .buttonStyle(.notebookLink(.regular))
                .padding(.leading, -6)
                .accessibilityIdentifier(AccessibilityID.Settings.exportShare)
            }
        }
        ActionEntryRow(mark: .import, title: Text("settings.data.import.button"), detail: Text("settings.data.import.detail")) {
            pickFile(.backup)
        }
        .disabled(backup.isWorking)
        .accessibilityIdentifier(AccessibilityID.Settings.importBackupButton)
        if unreadableFile == .backup {
            RowOutcome {
                StatusLine(Text("settings.data.fileOpenFailed"))
            }
        }
        if let report = backup.importReport {
            RowOutcome {
                ImportReportText(report: report)
            }
        }
    }

    @ViewBuilder
    private var journalRow: some View {
        ActionEntryRow(mark: .band, title: Text("settings.data.journal.button"), detail: Text("settings.data.journal.detail")) {
            pickFile(.journal)
        }
        .disabled(journal.isWorking)
        .accessibilityIdentifier(AccessibilityID.Settings.importJournalButton)
        if journal.isWorking {
            RowOutcome {
                StatusLine(Text("settings.data.passphrase.working"))
            }
        }
        if unreadableFile == .journal {
            RowOutcome {
                StatusLine(Text("settings.data.fileOpenFailed"))
            }
        }
        if let outcome = journal.outcome {
            RowOutcome {
                JournalImportOutcomeText(outcome: outcome)
            }
        }
    }

    @ViewBuilder
    private var deleteRow: some View {
        ActionEntryRow(
            mark: .trash, title: Text("settings.data.deleteAll.button"), detail: Text("settings.data.deleteAll.detail"), tone: .rust
        ) {
            deleteAll.requestDelete()
        }
        .disabled(deleteAll.phase == .deleting)
        .accessibilityIdentifier(AccessibilityID.Settings.deleteAllButton)
        if deleteAll.phase == .incomplete {
            RowOutcome {
                StatusLine(Text("settings.data.deleteAll.incomplete"))
            }
        }
    }

    private var diagnosticsDetail: Text {
        environment.whoopAvailable ? Text("settings.data.diagnostics.detail") : Text("settings.data.diagnostics.detail.public")
    }

    // MARK: - 动作

    /// 删除的确认页随模型的阶段开关：确认中与删除中开着；删完（根路由随即回引导）或没删完（那一行如实说）就收起。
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

    /// 只在本人点「Share diagnostics」时生成（`DiagnosticsModel.generate`）；预览收起即丢弃（`.sheet` 的 `onDismiss`）。
    private func openDiagnostics() {
        showsDiagnostics = true
        Task { await diagnostics.generate() }
    }

    private func openSheetForDebugLaunch() async {
        let screen = DebugLaunchScreen.current
        guard screen == .diagnostics || screen == .deleteAll, !openedDebugSheet else { return }
        openedDebugSheet = true
        try? await Task.sleep(for: Self.debugPresentationDelay)
        if screen == .diagnostics {
            openDiagnostics()
        } else {
            deleteAll.requestDelete()
        }
    }
}

/// 动作行下面的结果（状态行、分享链接）：从正文列起，右留 24，上下各留一点，不画横线（属于上面那一行）。
private struct RowOutcome<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            content
        }
        .padding(.top, 8)
        .padding(.bottom, 10)
        .padding(.leading, NotebookMetrics.textLeading)
        .padding(.trailing, 24)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
