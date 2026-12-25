import Foundation

/// 序列上的标注种类（设备更换、出行、身体不适、高原、假日、夏令时、引擎修订、生殖状态、实验锁定；and the first week of a new
/// body-age formula, 25 December 2026）。
public enum AnnotationKind: String, Sendable, Codable, CaseIterable {
    case deviceChange
    case travel
    case feelingUnwell
    case altitude
    case holiday
    case clockShift
    case engineRevision
    case reproductiveStatus
    case experimentLocked
    case formulaChange
}
