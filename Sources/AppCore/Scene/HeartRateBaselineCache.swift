import Foundation

/// HR_base 的当地日缓存（`ActivityRecognitionStore`）：14 天桶的统计查询每天只跑一次。
///
/// `resolution` 为 nil 是「三级回退都不可得」的否定结果，只对算它时的结算周期 `cycleID` 有效——结算换了（例如今晨 recovery
/// 打完分，RHR 有了）就重算；有值的结果整个当地日有效。旧布局（没有 `cycleID`、`resolution` 必有）照样解得开。
struct HeartRateBaselineCache: Sendable, Equatable, Codable {
    var dayKey: String
    var cycleID: String?
    var resolution: HeartRateBaselineResolver.Resolution?
}
