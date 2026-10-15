import AppPresentation
import Storage
import SwiftUI

/// 加密备份导入成功之后的结果（`ImportReport`）：表的四个计数；设置与个人参数恢复了几项，旧备份如实说它不含设置。写成状态行（数据页那一行下面）。
struct ImportReportText: View {
    let report: ImportReport

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            StatusLine(Text(
                "settings.data.import.summary \(report.summary.inserted) \(report.summary.updated) \(report.summary.unchanged) \(report.summary.skipped)"
            ))
            if let restored = report.restoredSettings {
                StatusLine(Text("settings.data.import.restoredSettings \(restored)"))
            } else {
                StatusLine(Text("settings.data.import.oldBackup"))
            }
        }
    }
}
