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

    func loadBaseline(dayKey: String) -> HeartRateBaselineResolver.Resolution? {
        guard let data = defaults.data(forKey: AppCoreConstants.Intraday.baselineCacheKey),
              let cache = try? Self.decoder.decode(HeartRateBaselineCache.self, from: data),
              cache.dayKey == dayKey else {
            return nil
        }
        return cache.resolution
    }

    func saveBaseline(_ resolution: HeartRateBaselineResolver.Resolution, dayKey: String) {
        guard let data = try? Self.encoder.encode(HeartRateBaselineCache(dayKey: dayKey, resolution: resolution)) else { return }
        defaults.set(data, forKey: AppCoreConstants.Intraday.baselineCacheKey)
    }
}
