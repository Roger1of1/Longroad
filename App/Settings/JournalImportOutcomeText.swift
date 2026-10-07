import AppPresentation
import SwiftUI

/// WHOOP journal 导入的结果（`JournalImportModel.Outcome`）：成功给计数（有跳过的行再说跳过几行）；失败如实说原因，
/// 每一种都说没有导入任何内容（缺列时列出缺的列名）。
struct JournalImportOutcomeText: View {
    let outcome: JournalImportModel.Outcome

    var body: some View {
        switch outcome {
        case .imported(let report):
            VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing / 2) {
                Text("settings.data.journal.summary \(report.inserted) \(report.updated) \(report.unchanged)")
                if report.hasSkippedRows {
                    Text("settings.data.journal.skipped \(report.skippedUnmapped) \(report.skippedMalformed)")
                }
            }
            .font(.footnote)
            .foregroundStyle(ChromeColors.secondaryText)
        case .failed(let failure):
            Self.failureText(failure)
                .font(.footnote)
        }
    }

    private static func failureText(_ failure: JournalImportModel.Failure) -> Text {
        switch failure {
        case .empty:
            Text("settings.data.journal.failure.empty")
        case .missingColumns(let columns):
            Text("settings.data.journal.failure.missingColumns \(columnList(columns))")
        case .erasurePending:
            Text("settings.data.failure.erasurePending")
        case .pipelinesBusy:
            Text("settings.data.failure.pipelinesBusy")
        case .other:
            Text("settings.data.journal.failure.other")
        }
    }

    /// 缺的列名原样列出（列名是 WHOOP 导出文件的英文表头，不翻译）。
    private static func columnList(_ columns: [String]) -> String {
        columns.joined(separator: ", ")
    }
}
