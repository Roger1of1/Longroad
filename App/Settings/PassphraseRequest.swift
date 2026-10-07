import Foundation
import SwiftUI

/// 口令页的用途：导出（输两遍）或导入某个文件（输一遍）。标题与提交按钮的字是目录键（阶段 6 Task 8）。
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

    var title: LocalizedStringKey {
        switch self {
        case .export: "settings.data.passphrase.exportTitle"
        case .importBackup: "settings.data.passphrase.importTitle"
        }
    }

    var actionTitle: LocalizedStringKey {
        switch self {
        case .export: "settings.data.passphrase.export"
        case .importBackup: "settings.data.passphrase.import"
        }
    }
}
