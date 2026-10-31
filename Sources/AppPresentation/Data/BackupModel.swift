import AppCore
import Foundation
import Observation
import os
import Storage

/// 设置 › Data 的加密导出与导入（阶段 6 Task 8；规格 11.1「加密 JSON 导出为唯一备份路径」）。
///
/// - 导出只在本人点按、交了口令之后生成（没有任何自动导出，隐私政策承诺）；口令至少 `minimumNewPassphraseLength` 个字符且两次一致
///   才可提交（`canSubmit`），不然连端口都不调。成功给出文件 URL（视图经 `ShareLink` 分享）。
/// - 导入：文件选择器给的 URL + 口令。成功给出 `ImportReport`；失败映射成 `BackupFailure`（每种都如实：什么都没有导入）。
/// - 口令只在这一次调用里交给端口，模型不存。进行中重复提交不再调用端口（返回 false，状态不动）。
/// - 锁定时照常可用（裁定 R-P6-9）：模型不看权益。
@Observable @MainActor
public final class BackupModel {

    public private(set) var isWorking = false
    /// 最近一次导出或导入的失败（新的一次开始时清掉；口令页据它显示原因，打开口令页之前视图调 `clearFailure()`）。
    public private(set) var failure: BackupFailure?
    /// 最近一次成功导出的文件（新的导出开始时清掉）。
    public private(set) var exportedFile: URL?
    /// 最近一次成功导入的结果（新的导入开始时清掉）。
    public private(set) var importReport: ImportReport?
    @ObservationIgnored private let port: any DataRightsPort
    @ObservationIgnored private let logger = Logger(subsystem: "com.longroad.app", category: "backup")

    public init(port: any DataRightsPort) {
        self.port = port
    }

    /// The shortest passphrase a new backup takes (Roger, 29 October 2026): a backup holds years of health data and travels by
    /// AirDrop or email, and a one-character passphrase falls to guessing in seconds even at 600,000 PBKDF2 rounds. Imports take
    /// any non-empty passphrase, so a backup made before the rule still opens.
    public static let minimumNewPassphraseLength = 8

    /// 口令可以提交：非空；要确认时（导出）至少 `minimumNewPassphraseLength` 个字符且两次一致。导入不要确认（`confirmation == nil`）。
    public static func canSubmit(passphrase: String, confirmation: String?) -> Bool {
        guard !passphrase.isEmpty else { return false }
        guard let confirmation else { return true }
        return !isTooShort(passphrase: passphrase) && passphrase == confirmation
    }

    /// A new backup's passphrase has been typed but is shorter than `minimumNewPassphraseLength` (the sheet says so; an empty
    /// field says nothing yet).
    public static func isTooShort(passphrase: String) -> Bool {
        !passphrase.isEmpty && passphrase.count < minimumNewPassphraseLength
    }

    /// 确认框已经输了、但与口令不一致（口令页据此提示；确认框还空着时不提示）。
    public static func isMismatched(passphrase: String, confirmation: String) -> Bool {
        !confirmation.isEmpty && passphrase != confirmation
    }

    /// 加密导出。返回是否成功（口令页据此收起）；口令不可提交或进行中时不调端口、返回 false。
    @discardableResult
    public func export(passphrase: String, confirmation: String) async -> Bool {
        guard !isWorking, Self.canSubmit(passphrase: passphrase, confirmation: confirmation) else { return false }
        isWorking = true
        failure = nil
        exportedFile = nil
        defer { isWorking = false }
        do {
            exportedFile = try await port.exportEncryptedBackup(passphrase: passphrase)
            return true
        } catch {
            let mapped = BackupFailure(error)
            logger.error("加密导出失败（\(String(describing: mapped), privacy: .public)）：\(String(describing: error), privacy: .private)")
            failure = mapped
            return false
        }
    }

    /// 导入一份加密备份。返回是否成功（口令页据此收起）；空口令或进行中时不调端口、返回 false。
    @discardableResult
    public func importBackup(from url: URL, passphrase: String) async -> Bool {
        guard !isWorking, Self.canSubmit(passphrase: passphrase, confirmation: nil) else { return false }
        isWorking = true
        failure = nil
        importReport = nil
        defer { isWorking = false }
        do {
            let result = try await port.importEncryptedBackup(from: url, passphrase: passphrase)
            importReport = ImportReport(summary: result.summary, appState: result.appState)
            return true
        } catch {
            let mapped = BackupFailure(error)
            logger.error("导入备份失败（\(String(describing: mapped), privacy: .public)）：\(String(describing: error), privacy: .private)")
            failure = mapped
            return false
        }
    }

    /// 清掉上一次的失败（打开新的口令页之前：不让上一次的原因出现在这一次的口令页上）。
    public func clearFailure() {
        failure = nil
    }
}
