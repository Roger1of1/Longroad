import Foundation
import VitalsCore

/// 序列上的标注（计划 Task 23）：换设备、出行、身体不适、公共假日、引擎修订（报告带修订的日）、周期建模暂停（只标「暂停」、不写原因）、
/// 实验定案日、高原与时钟拨动（阶段 7 Task 15 的标签，经 `labelSegments`）；body age alone also has the day its present formula begins。只取与窗相交的；渲染用键（`detailKey`）在
/// `ReportCopy` 的 `series.annotation.<kind>`，不存文字。顺序：起始日升序，同日按 `AnnotationKind` 的声明顺序，再按 id。纯函数。
public enum SeriesAnnotator {

    /// `metric` 的全部标注。换设备只标这个指标的来源那一侧（WHOOP / Apple；派生的身体年龄两侧都标）。
    public static func annotations(
        for metric: MetricID, inputs: SeriesInputs, days: ClosedRange<LocalDay>
    ) -> [SeriesAnnotation] {
        var result: [SeriesAnnotation] = []
        for change in deviceChanges(for: metric, inputs: inputs) where days.contains(change) {
            result.append(annotation(.deviceChange, change...change))
        }
        for segment in labelSegments(inputs.nights, label: .travel) where segment.overlaps(days) {
            result.append(annotation(.travel, segment))
        }
        // 阶段 7 Task 15 的两个标签。
        for segment in labelSegments(inputs.nights, label: .altitude) where segment.overlaps(days) {
            result.append(annotation(.altitude, segment))
        }
        for segment in labelSegments(inputs.nights, label: .clockShift) where segment.overlaps(days) {
            result.append(annotation(.clockShift, segment))
        }
        for segment in inputs.userTagged where segment.overlaps(days) {
            result.append(annotation(.feelingUnwell, segment))
        }
        for day in inputs.holidays.sorted() where days.contains(day) {
            result.append(annotation(.holiday, day...day))
        }
        for day in inputs.revisionDays.sorted() where days.contains(day) {
            result.append(annotation(.engineRevision, day...day))
        }
        for segment in inputs.reproductivePauses where segment.overlaps(days) {
            result.append(annotation(.reproductiveStatus, segment))
        }
        for day in inputs.experimentLocks where days.contains(day) {
            result.append(annotation(.experimentLocked, day...day))
        }
        if metric == .bodyAge, let start = inputs.bodyAgeFormulaStart, days.contains(start) {
            result.append(annotation(.formulaChange, start...start))
        }
        let order = Dictionary(uniqueKeysWithValues: AnnotationKind.allCases.enumerated().map { ($1, $0) })
        return result.sorted {
            ($0.days.lowerBound, order[$0.kind] ?? 0, $0.id) < ($1.days.lowerBound, order[$1.kind] ?? 0, $1.id)
        }
    }

    /// 这个指标看的换设备日（升序）。
    public static func deviceChanges(for metric: MetricID, inputs: SeriesInputs) -> [LocalDay] {
        switch MetricStyleCatalog.style(for: metric, nightSource: inputs.nightSource).source {
        case .whoop: inputs.whoopDeviceChanges.sorted()
        case .appleWatch, .iPhone: inputs.appleDeviceChanges.sorted()
        case .derived, .userLogged: (inputs.whoopDeviceChanges + inputs.appleDeviceChanges).sorted()
        }
    }

    /// 连续带某个标签的夜合成一段（按日历日连续；中间隔了一天就断开）。
    public static func labelSegments(_ nights: [SeriesInputs.Night], label: ContextLabel) -> [ClosedRange<LocalDay>] {
        var segments: [ClosedRange<LocalDay>] = []
        var current: ClosedRange<LocalDay>?
        for night in nights where night.row.labels.contains(label) {
            if let open = current, LocalDay.days(from: open.upperBound, to: night.day) <= 1 {
                current = open.lowerBound...max(open.upperBound, night.day)
            } else {
                if let open = current { segments.append(open) }
                current = night.day...night.day
            }
        }
        if let open = current { segments.append(open) }
        return segments
    }

    /// 标注 id = `<kind>-<起始日序号>`（同一种同一天至多一段）。
    static func annotation(_ kind: AnnotationKind, _ days: ClosedRange<LocalDay>) -> SeriesAnnotation {
        SeriesAnnotation(
            id: "\(kind.rawValue)-\(days.lowerBound.dayNumber)", kind: kind, days: days, detailKey: "series.annotation." + kind.rawValue
        )
    }
}
