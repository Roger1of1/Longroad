import Foundation
import VitalsCore

extension ReportCopy {
    // MARK: - 图表序列的标注（Task 23：`SeriesAnnotation.detailKey` = `series.annotation.<kind>`，渲染用键，不存文字）

    /// 一种标注的句子。
    public static func seriesAnnotation(_ kind: AnnotationKind) -> LocalizedCopy {
        switch kind {
        case .deviceChange:
            LocalizedCopy(en: "New device from here, so readings before and after aren't compared", zhHans: "从这里起换了设备，前后的读数不放在一起比")
        case .travel: LocalizedCopy(en: "Traveling across time zones", zhHans: "跨时区出行")
        case .feelingUnwell: LocalizedCopy(en: "You marked that you're feeling unwell", zhHans: "你标了身体不适")
        case .altitude: LocalizedCopy(en: "At high altitude", zhHans: "在高海拔")
        case .holiday: LocalizedCopy(en: "Public holiday", zhHans: "公共假日")
        case .clockShift: LocalizedCopy(en: "The clocks changed", zhHans: "时钟调整")
        case .engineRevision: LocalizedCopy(en: "Updated after it was first shown", zhHans: "显示之后又更新过")
        case .reproductiveStatus: LocalizedCopy(en: "Cycle tracking paused", zhHans: "周期建模暂停")
        case .experimentLocked: LocalizedCopy(en: "An experiment reached a result", zhHans: "一个实验有了结论")
        case .formulaChange:
            LocalizedCopy(
                en: "Body age has a new formula from here, so the weeks before it aren't drawn with these",
                zhHans: "从这里起身体年龄换了新公式，之前的几周不和这些画在一起"
            )
        }
    }

    /// Task 23 加进目录的条目。
    public static let seriesCatalog: [CopyEntry] = AnnotationKind.allCases.map {
        CopyEntry("series.annotation." + $0.rawValue, seriesAnnotation($0))
    }
}
