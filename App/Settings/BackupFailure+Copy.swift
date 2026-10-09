import AppPresentation
import SwiftUI

/// 备份失败的说法（模型只给语义枚举，视图在这里 `switch` 成目录键；裁定 R-P6-2）。
///
/// 导出只有一种如实的说法：没生成、也没有存下任何文件（导出不经本机维护，不会被删除或同步挡住；加密在写之前，写是原子的）。
/// 导入按原因分，每一种都说「没有导入任何内容」——失败时库与设置都没动（`BackupFailure` 的类型注释）。
extension BackupFailure {

    func messageKey(for request: PassphraseRequest) -> LocalizedStringKey {
        switch request {
        case .export: "settings.data.export.failure"
        case .importBackup: importMessageKey
        }
    }

    var importMessageKey: LocalizedStringKey {
        switch self {
        case .wrongPassphrase: "settings.data.import.failure.wrongPassphrase"
        case .corrupted: "settings.data.import.failure.corrupted"
        case .unsupportedVersion: "settings.data.import.failure.unsupportedVersion"
        case .notABackup: "settings.data.import.failure.notABackup"
        case .erasurePending: "settings.data.failure.erasurePending"
        case .pipelinesBusy: "settings.data.failure.pipelinesBusy"
        case .other: "settings.data.import.failure.other"
        }
    }
}
