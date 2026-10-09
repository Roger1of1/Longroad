import UniformTypeIdentifiers

/// 数据页（`DataPage`）打开文件选择器的用途：一个视图上只挂一个 `fileImporter`（挂两个时 SwiftUI 只认最后一个），备份与 journal 共用。
enum FileImportKind {
    case backup
    case journal

    var contentTypes: [UTType] {
        switch self {
        case .backup: [.data]
        case .journal: [.commaSeparatedText, .plainText]
        }
    }
}
