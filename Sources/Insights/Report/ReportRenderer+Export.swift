import Foundation
import ModelEngine
import VitalsCore

extension ReportRenderer {

    /// 一条方法说明的句子（Task 24；`WellnessExport.methodNotes` 的键）；认不得的键为 nil。分位取导出的常量，趋势一句的周数与区间水平取长期层的常量。
    public static func exportNote(_ key: String, language: CopyLanguage) -> String? {
        guard let copy = ReportCopy.exportNotes.first(where: { $0.key == key })?.copy else { return nil }
        return copy.text(language, [
            "lower": ReportNumber.text(InsightsConstants.Export.lowerQuartile * 100, fractionDigits: 0),
            "upper": ReportNumber.text(InsightsConstants.Export.upperQuartile * 100, fractionDigits: 0),
            "weeks": String(EngineParameters.LongTerm.cumulativeWindowDays / 7),
            "level": ReportNumber.text(EngineParameters.LongTerm.credibleLevel * 100, fractionDigits: 0),
        ])
    }

    /// 一类片段的句子。
    public static func exportEpisode(_ episode: EpisodeSummary, language: CopyLanguage) -> String {
        ReportCopy.exportEpisode(episode.kind).text(language, ["count": String(episode.count), "days": String(episode.days)])
    }

    /// 导出的说明文字，按方法说明、片段的顺序（受众标题在第一行）。
    public static func lines(for export: WellnessExport, language: CopyLanguage) -> [String] {
        [ReportCopy.exportAudience(export.audience).text(language)]
            + export.methodNotes.compactMap { exportNote($0, language: language) }
            + export.episodes.map { exportEpisode($0, language: language) }
    }
}
