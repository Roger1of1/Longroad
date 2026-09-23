import Foundation

/// 口令页的用途：导出（输两遍）或导入某个文件（输一遍）。
enum PassphraseRequest: Identifiable {
    case export
    case importBackup(URL)

    var id: String {
        switch self {
        case .export: "export"
        case .importBackup(let url): "import:\(url.absoluteString)"
        }
    }

    var requiresConfirmation: Bool {
        if case .export = self { return true }
        return false
    }

    var title: String {
        switch self {
        case .export: "设一个备份口令"
        case .importBackup: "输入备份口令"
        }
    }

    var actionTitle: String {
        switch self {
        case .export: "导出"
        case .importBackup: "导入"
        }
    }
}
