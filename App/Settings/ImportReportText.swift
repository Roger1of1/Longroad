import AppPresentation
import Storage
import SwiftUI

/// 加密备份导入成功之后的结果（`ImportReport`）：表的四个计数；设置与个人参数恢复了几项，旧备份如实说它不含设置。
struct ImportReportText: View {
    let report: ImportReport

    var body: some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing / 2) {
            Text(
                "settings.data.import.summary \(report.summary.inserted) \(report.summary.updated) \(report.summary.unchanged) \(report.summary.skipped)"
            )
            if let restored = report.restoredSettings {
                Text("settings.data.import.restoredSettings \(restored)")
            } else {
                Text("settings.data.import.oldBackup")
            }
        }
        .font(.footnote)
        .foregroundStyle(ChromeColors.secondaryText)
    }
}
