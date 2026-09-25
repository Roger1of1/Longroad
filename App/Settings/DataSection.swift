import AppCore
import Storage
import SwiftUI
import UniformTypeIdentifiers

/// 数据（规格 10.6「设置页」、11.1「加密 JSON 导出为唯一备份路径」、11.7 WHOOP journal 导入）。
struct DataSection: View {
    let environment: AppEnvironment

    @State private var passphraseRequest: PassphraseRequest?
    @State private var fileImport: FileImportKind?
    @State private var exportedFile: URL?
    @State private var message: String?

    var body: some View {
        Section {
            Button("加密导出备份") {
                passphraseRequest = .export
            }
            if let exportedFile {
                ShareLink("分享备份文件", item: exportedFile)
            }
            Button("从备份导入") {
                fileImport = .backup
            }
            Button("导入 WHOOP journal（journal_entries.csv）") {
                fileImport = .journal
            }
            if let message {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("数据")
        } footer: {
            Text("存储文件不进 iCloud 备份，加密导出是唯一的备份路径；换手机时在新手机导入。口令丢了备份就打不开。journal 只导入饮酒、晚间咖啡因、旅行、生病、疫苗五问，供事后分析。")
        }
        .sheet(item: $passphraseRequest) { request in
            PassphraseSheet(request: request) { passphrase in
                await run(request, passphrase: passphrase)
            }
        }
        .fileImporter(isPresented: importerPresented, allowedContentTypes: fileImport?.contentTypes ?? [.data]) { result in
            let kind = fileImport
            fileImport = nil
            switch (result, kind) {
            case (.success(let url), .backup):
                passphraseRequest = .importBackup(url)
            case (.success(let url), .journal):
                Task { await importJournal(url) }
            case (.success, nil):
                break
            case (.failure(let error), _):
                message = "没能打开文件：\(error.localizedDescription)"
            }
        }
    }

    private var importerPresented: Binding<Bool> {
        Binding {
            fileImport != nil
        } set: { presented in
            if !presented { fileImport = nil }
        }
    }

    /// 口令页交回口令后执行；返回 nil 表示成功（口令页收起），否则是留在口令页上的错误说明。
    private func run(_ request: PassphraseRequest, passphrase: String) async -> String? {
        do {
            switch request {
            case .export:
                exportedFile = try await environment.exportEncryptedBackup(passphrase: passphrase)
                message = "备份已生成，点「分享备份文件」存到文件或隔空投送"
            case .importBackup(let url):
                let result = try await environment.importEncryptedBackup(from: url, passphrase: passphrase)
                message = Self.describe(result.summary, appState: result.appState)
            }
            return nil
        } catch ExportError.wrongPassphrase {
            return "口令不对，或文件被改过"
        } catch ExportError.corrupted {
            return "文件已损坏"
        } catch ExportError.unsupportedVersion {
            return "备份来自更新版本的 app，先升级再导入"
        } catch let refusal as PipelineMaintenanceRefusal {
            return Self.describe(refusal)
        } catch {
            return "失败：\(String(describing: error))"
        }
    }

    private func importJournal(_ url: URL) async {
        do {
            let result = try await environment.importJournal(from: url)
            message = "journal：新增 \(result.summary.inserted)、更新 \(result.summary.updated)、未变 \(result.summary.unchanged)；"
                + "跳过五问以外 \(result.parse.skippedUnmapped) 行、坏行 \(result.parse.skippedMalformed) 行"
        } catch JournalCSVError.missingColumns(let columns) {
            message = "列头对不上，缺：\(columns.joined(separator: "、"))"
        } catch JournalCSVError.empty {
            message = "文件是空的"
        } catch let refusal as PipelineMaintenanceRefusal {
            message = Self.describe(refusal)
        } catch {
            message = "导入失败：\(String(describing: error))"
        }
    }

    /// 导入没做（本机维护被拒，R-P5-B15）：什么都没写。
    private static func describe(_ refusal: PipelineMaintenanceRefusal) -> String {
        switch refusal {
        case .erasurePending: "数据删除还没做完，删完之后再导入"
        case .pipelinesBusy: "正在同步数据，稍后再试"
        }
    }

    /// 表的四个计数；再说 App Group 那一段（种子、档案项、实验与预报的个人状态等）恢复了几项，旧备份说明它不含这一段。
    private static func describe(_ summary: ImportSummary, appState: AppStateRestore?) -> String {
        let tables = "已导入：新增 \(summary.inserted)、更新 \(summary.updated)、未变 \(summary.unchanged)、跳过 \(summary.skipped)"
        guard let appState else {
            return tables + "。这份备份来自旧版本，不含设置与个人参数"
        }
        return tables + "；设置与个人参数恢复 \(appState.restoredCount) 项"
    }
}
