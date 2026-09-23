import Foundation

/// `EngineRunner` 一次运行（`replay` 的整个循环，或一次单独的 `advance`）内复用、但**不进快照**的派生量。
///
/// 全部由快照里的档案纯函数派生，丢掉重建与一直复用的结果逐位相同，所以不属于状态：放进 `EngineSnapshot` 会让
/// 快照布局与版本无端变化。`replay` 在循环外建一次、逐日传入；公开的单日 `advance` 每次调用现建一份。
struct EngineRunContext {
    /// 每个特征的 DLM 派生量（G、回归下标、折扣因子），按档案每个键建一次，不再每天每键重建。
    private let models: [FeatureKey: DLMModel]
    private let profile: UserProfile

    init(profile: UserProfile) {
        self.profile = profile
        var models: [FeatureKey: DLMModel] = [:]
        for key in FeatureKey.allCases {
            models[key] = DLMModel(spec: FeatureModelSpecs.spec(for: key, profile: profile))
        }
        self.models = models
    }

    /// 该键的 DLM 派生量。`init` 已建齐 11 个键；取不到（不会发生）时按档案现建，结果相同。
    func model(for key: FeatureKey) -> DLMModel {
        models[key] ?? DLMModel(spec: FeatureModelSpecs.spec(for: key, profile: profile))
    }
}
