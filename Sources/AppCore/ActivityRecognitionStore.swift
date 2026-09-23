import Foundation
import SceneEngine

/// 识别状态与 HR_base 缓存的持久化（App Group UserDefaults，JSON）。解不开（旧版本布局）按冷启动初值处理。
public struct ActivityRecognitionStore: Sendable {
    private let defaults: SharedDefaults
    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()
    private static let decoder = JSONDecoder()

    public init(defaults: SharedDefaults) {
        self.defaults = defaults
    }

    public func load() -> ActivityRecognitionSnapshot {
        guard let data = defaults.data(forKey: AppCoreConstants.Intraday.recognitionDefaultsKey),
              let snapshot = try? Self.decoder.decode(ActivityRecognitionSnapshot.self, from: data) else {
            return ActivityRecognitionSnapshot()
        }
        return snapshot
    }

    public func save(_ snapshot: ActivityRecognitionSnapshot) {
        guard let data = try? Self.encoder.encode(snapshot) else { return }
        defaults.set(data, forKey: AppCoreConstants.Intraday.recognitionDefaultsKey)
    }

    /// HR_base 缓存的查询结果。
    enum BaselineLookup: Equatable {
        /// 当地日内已算出。
        case resolved(HeartRateBaselineResolver.Resolution)
        /// 同一当地日、同一结算周期已算过且三级回退都不可得。
        case unavailable
        /// 没算过（换日、换了结算周期、解不开）。
        case miss
    }

    /// `cycleID` 为 nil 时只认有值的缓存（不知道当前周期，否定结果无从比对）。
    func loadBaseline(dayKey: String, cycleID: String?) -> BaselineLookup {
        guard let data = defaults.data(forKey: AppCoreConstants.Intraday.baselineCacheKey),
              let cache = try? Self.decoder.decode(HeartRateBaselineCache.self, from: data),
              cache.dayKey == dayKey else {
            return .miss
        }
        if let resolution = cache.resolution { return .resolved(resolution) }
        return cycleID != nil && cache.cycleID == cycleID ? .unavailable : .miss
    }

    /// 存当地日的结果；`resolution` 为 nil 存否定结果（绑定 `cycleID`）。
    func saveBaseline(_ resolution: HeartRateBaselineResolver.Resolution?, dayKey: String, cycleID: String) {
        guard let data = try? Self.encoder.encode(HeartRateBaselineCache(dayKey: dayKey, cycleID: cycleID, resolution: resolution)) else { return }
        defaults.set(data, forKey: AppCoreConstants.Intraday.baselineCacheKey)
    }
}
