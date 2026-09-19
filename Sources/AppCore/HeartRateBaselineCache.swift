import Foundation

/// HR_base 的当地日缓存（`ActivityRecognitionStore`）：14 天桶的统计查询每天只跑一次。
struct HeartRateBaselineCache: Sendable, Equatable, Codable {
    var dayKey: String
    var resolution: HeartRateBaselineResolver.Resolution
}
