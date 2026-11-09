import Foundation

/// `EngineRunner` 一次运行（`replay` 的整个循环，或一次单独的 `advance`）内复用、但**不进快照**的派生量与缓存。
///
/// 全部由快照里的档案、δ_level 选择状态（`discountSelection`）与本次的 `rows` 纯函数派生，丢掉重建与一直复用的结果逐位相同，
/// 所以不属于状态：放进 `EngineSnapshot` 会让快照布局与版本无端变化。`replay` 在循环外建一次、逐日传入（选择状态变了由
/// `synchronize(with:)` 就地重建模型）；公开的单日 `advance` 每次调用按快照现建一份。
/// 同一个 context 只能配同一份 `rows` 与同一个档案（`replay` 的循环天然如此）。
struct EngineRunContext {
    /// 每个特征主滤波器的 DLM 派生量（G、回归下标、折扣因子），按档案与各键当前的 δ_level 建，不再每天每键重建。
    private var models: [FeatureKey: DLMModel]
    /// 建 `models` 时各键用的 δ_level（`DiscountSelectionState.levelDiscount(for:)`，阶段 4 Task 5）。
    private var levelDiscounts: [FeatureKey: Double]
    /// 收集期影子滤波器的 DLM 派生量：键 → δ → 模型。只为 `discountSelection.shadows` 里出现的 (键, δ) 建。
    private var shadowModels: [FeatureKey: [Double: DLMModel]] = [:]
    private let profile: UserProfile
    /// 长期层专用趋势滤波器的 DLM 派生量（裁定 R-F2）：`EngineParameters.LongTerm.trendFilterKeys` 各一份，只由档案与趋势折扣决定
    ///（趋势块不重选，建一次用到底；折扣取 `LongTermTrendSettings.trendDiscount`，裁定 R-F3）。
    private let longTermTrendModels: [FeatureKey: DLMModel]
    private let longTermTrendDiscount: Double
    /// 月经 Fourier 块的形式（阶段 7 Task 12，`MenstrualTuning.fourierForm`）：全部模型按它建。
    private let fourier: FourierForm
    /// 校准残差备忘：第 s 天只算 RHR 通道的基线 z（nil 也记）。见 `calibrationZ(at:compute:)`。
    private var calibrationZ: [Int: Double?] = [:]
    /// 基线从 s 往回读到的最远滞后夜（`AcuteTuning.baselineReach`：现行 max(49, 21) = 49；Qn 干净窗 67 + 红事件期 6 = 73；
    /// the Apple acute-gap C5 fallback window's s when it is larger).
    /// 改标作废备忘的范围按它算。
    private let baselineReach: Int
    /// The level interval's t quantiles by exact df (`EngineRunner.finiteOutput`, 31 October 2026). Every caller asks for
    /// `studentTQuantile` at the same p, a pure function of df, so a value kept from an earlier day of the run is the value the
    /// day would compute, bit for bit; nothing invalidates it. About 600 entries for two years (one per distinct n_t).
    private var levelQuantiles: [Double: Double] = [:]
    /// The behaviour layer's prefix anchors for the two weekly channels step 9 evaluates (`BehaviorTrendTest.PrefixAnchors`,
    /// engines review E14, 8 November 2026): pure functions of the run's rows, extended as the run goes, nothing invalidates them.
    var stepsAnchors = BehaviorTrendTest.PrefixAnchors(channel: .mean(.steps))
    var sleepMidpointAnchors = BehaviorTrendTest.PrefixAnchors(channel: .sleepMidpointSD)

    /// `discountSelection` 为 nil 时全部键按 δ_level = 0.97 建（与 2.5.0 相同，测试用）。引擎按快照的选择状态建：
    /// 已选定的键用选定的 δ，收集期的影子各建一份。`longTermTrendDiscount`：专用趋势滤波器的首块折扣（`LongTermTrendSettings`）。
    init(
        profile: UserProfile, discountSelection: DiscountSelectionState? = nil,
        longTermTrendDiscount: Double = LongTermTrendSettings.production.trendDiscount,
        baselineReach: Int = AcuteTuning.legacy.baselineReach,
        fourier: FourierForm = MenstrualTuning.production.fourierForm
    ) {
        self.profile = profile
        self.baselineReach = baselineReach
        self.fourier = fourier
        var models: [FeatureKey: DLMModel] = [:]
        var levelDiscounts: [FeatureKey: Double] = [:]
        for key in FeatureKey.allCases {
            let delta = discountSelection?.levelDiscount(for: key) ?? EngineParameters.FeatureModel.levelDiscount
            levelDiscounts[key] = delta
            models[key] = DLMModel(spec: FeatureModelSpecs.spec(for: key, profile: profile, levelDiscount: delta, fourier: fourier))
        }
        self.models = models
        self.levelDiscounts = levelDiscounts
        var longTermTrendModels: [FeatureKey: DLMModel] = [:]
        for key in EngineParameters.LongTerm.trendFilterKeys {
            longTermTrendModels[key] = DLMModel(
                spec: FeatureModelSpecs.longTermTrendSpec(
                    for: key, profile: profile, trendDiscount: longTermTrendDiscount, fourier: fourier
                )
            )
        }
        self.longTermTrendModels = longTermTrendModels
        self.longTermTrendDiscount = longTermTrendDiscount
        if let discountSelection {
            synchronize(with: discountSelection)
        }
    }

    /// 该键主滤波器的 DLM 派生量。`init` 已建齐 11 个键；取不到（不会发生）时按档案现建，结果相同。
    func model(for key: FeatureKey) -> DLMModel {
        models[key] ?? DLMModel(spec: FeatureModelSpecs.spec(
            for: key, profile: profile, levelDiscount: levelDiscounts[key] ?? EngineParameters.FeatureModel.levelDiscount,
            fourier: fourier
        ))
    }

    /// 该键长期层专用趋势滤波器的 DLM 派生量（R-F2）。`init` 已为 `trendFilterKeys` 建好；取不到时按档案现建，结果相同。
    func longTermTrendModel(for key: FeatureKey) -> DLMModel {
        longTermTrendModels[key] ?? DLMModel(
            spec: FeatureModelSpecs.longTermTrendSpec(
                for: key, profile: profile, trendDiscount: longTermTrendDiscount, fourier: fourier
            )
        )
    }

    /// 该键 δ_level = `levelDiscount` 的影子的 DLM 派生量。`synchronize` 已为快照里的影子建好；取不到时现建，结果相同。
    func shadowModel(for key: FeatureKey, levelDiscount: Double) -> DLMModel {
        shadowModels[key]?[levelDiscount]
            ?? DLMModel(spec: FeatureModelSpecs.spec(for: key, profile: profile, levelDiscount: levelDiscount, fourier: fourier))
    }

    /// 让模型跟上快照的选择状态（`EngineRunner` 每天第 6 步前调）：δ_level 变了的键就地重建主模型——选定日之后的第一天、
    /// 冷启动重置把已选 δ 清空的那天；收集期的影子缺模型的补建。模型是 spec 的纯函数，重建与从头按新 δ 建逐位相同。
    mutating func synchronize(with selection: DiscountSelectionState) {
        for key in FeatureKey.allCases {
            let delta = selection.levelDiscount(for: key)
            if levelDiscounts[key] != delta {
                levelDiscounts[key] = delta
                models[key] = DLMModel(spec: FeatureModelSpecs.spec(
                    for: key, profile: profile, levelDiscount: delta, fourier: fourier
                ))
            }
            for shadow in selection.shadows[key] ?? [] where shadowModels[key]?[shadow.levelDiscount] == nil {
                shadowModels[key, default: [:]][shadow.levelDiscount] = DLMModel(
                    spec: FeatureModelSpecs.spec(
                        for: key, profile: profile, levelDiscount: shadow.levelDiscount, fourier: fourier
                    )
                )
            }
        }
    }

    // MARK: - Level interval quantiles

    /// Hands the run's quantile table to one day's step 6 (`EngineRunner.advance`), which fills it and gives it back with
    /// `keepLevelQuantiles(_:)`. Moved out rather than copied, so the day's inserts do not copy the table.
    mutating func takeLevelQuantiles() -> [Double: Double] {
        defer { levelQuantiles = [:] }
        return levelQuantiles
    }

    /// Keeps the table the day filled for the rest of the run.
    mutating func keepLevelQuantiles(_ table: [Double: Double]) {
        levelQuantiles = table
    }

    // MARK: - 校准残差备忘

    /// 第 s 天的校准用 RHR 基线 z：有备忘直接取，否则 `compute()` 后记下。
    ///
    /// 依赖足迹：`RobustBaseline.assess(rows:at: s, labelOverrides: relabels, options:)` 只读 `rows[max(0, s−49)...s]`
    /// 与这些下标上的改标——标准窗 s−21…s−7、黄体期分层窗 max(0, s−49)…s−7、当夜 s 自己的有效标签（分层开关）。
    /// Qn 刻度（阶段 7 Task 10）另读干净窗 s−67…s−7 的改标与急性激活记录（红夜的撤销也按改标判，红事件期再往前 6 夜）：
    /// 足迹 = `baselineReach`。急性激活记录只追加当天的黄与红，下标 ≥ s − 6 > 窗终点，不改变已算过的 s。
    /// The Apple acute-gap candidates' C5 fallback window (lab only) reads the relabels of rows s−s₅…s−7, also within
    /// `baselineReach`.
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

    /// `relabels[day]` 变了：删掉依赖足迹覆盖到 `day` 的备忘，即 s ∈ [day, day + baselineReach]（现行 max(49, 21)）。
    mutating func invalidateCalibrationZ(affectedBy day: Int) {
        for s in day...(day + baselineReach) {
            calibrationZ.removeValue(forKey: s)
        }
    }
}
