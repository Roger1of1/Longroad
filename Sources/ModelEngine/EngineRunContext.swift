import Foundation

/// `EngineRunner` 一次运行（`replay` 的整个循环，或一次单独的 `advance`）内复用、但**不进快照**的派生量与缓存。
///
/// 全部由快照里的档案与本次的 `rows` 纯函数派生，丢掉重建与一直复用的结果逐位相同，所以不属于状态：放进 `EngineSnapshot`
/// 会让快照布局与版本无端变化。`replay` 在循环外建一次、逐日传入；公开的单日 `advance` 每次调用现建一份。
/// 同一个 context 只能配同一份 `rows` 与同一个档案（`replay` 的循环天然如此）。
struct EngineRunContext {
    /// 每个特征的 DLM 派生量（G、回归下标、折扣因子），按档案每个键建一次，不再每天每键重建。
    private let models: [FeatureKey: DLMModel]
    private let profile: UserProfile
    /// 校准残差备忘：第 s 天只算 RHR 通道的基线 z（nil 也记）。见 `calibrationZ(at:compute:)`。
    private var calibrationZ: [Int: Double?] = [:]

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

    // MARK: - 校准残差备忘

    /// 第 s 天的校准用 RHR 基线 z：有备忘直接取，否则 `compute()` 后记下。
    ///
    /// 依赖足迹：`RobustBaseline.assess(rows:at: s, labelOverrides: relabels, options:)` 只读 `rows[max(0, s−49)...s]`
    /// 与这些下标上的改标——标准窗 s−21…s−7、黄体期分层窗 max(0, s−49)…s−7、当夜 s 自己的有效标签（分层开关）。
    /// 同一次运行里 rows 与档案（选项）不变，能让它过期的只有改标，由 `invalidateCalibrationZ(affectedBy:)` 负责。
    /// 硬件更换下界（阶段 4 Task 4，`HardwareChangeFloor`）也只由 rows 决定：它回看到 s−108 找 `hardwareChanged` 标记，
    /// 但标记在同一次运行里不变，键仍然只是 s。
    /// 残差序列因此由 O(t) 次 `assess` 降为每天至多一次，与每次从 0 重算逐位相同（同一函数、同一输入）。
    mutating func calibrationZ(at s: Int, compute: () -> Double?) -> Double? {
        if let cached = calibrationZ[s] {
            return cached
        }
        let value = compute()
        calibrationZ[s] = value
        return value
    }

    /// `relabels[day]` 变了：删掉依赖足迹覆盖到 `day` 的备忘，即 s ∈ [day, day + max(49, 21)]。
    mutating func invalidateCalibrationZ(affectedBy day: Int) {
        let reach = max(EngineParameters.Baseline.lutealWindowStartDays, EngineParameters.Baseline.lagStartDays)
        for s in day...(day + reach) {
            calibrationZ.removeValue(forKey: s)
        }
    }
}
