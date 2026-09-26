## Task 2：warmup 先验——裁定「接受宽先验」，用测试钉住理由

**目标**：规格 5.6 的四个起步先验中心（RHR 前 7 夜中位数、VO2 max 前 3 次均值、步速前 4 周均值、呼吸率前 14 夜中位数）在滤波器里是**冗余**的，明文裁定不实现，并把理由变成会红的测试，而不是一句注释。

**裁定与定量理由**
- 局部水平、δ ≈ 1 时，N 个观测后先验中心在后验均值里的权重 w_N = (σ²/s₀²) / (N + σ²/s₀²)；δ < 1 只会让它衰减得更快。宽先验 s₀ 与观测噪声 σ 取现值（`fallbackPrior`、观测噪声初值）：
  | 特征 | s₀ / σ | 规格窗口 N | w_N |
  |---|---|---|---|
  | 睡眠 RHR | 15 / 2.0 bpm | 7 夜 | 0.25% |
  | 呼吸率 | 3 / 1.0 rpm | 14 夜 | 0.79% |
  | VO2 max | 12 / 1.2 | 3 次 | 0.33% |
  | 步速 | 0.5 / 0.08 m/s | 28 天 | 0.09% |
- 所以到规格窗口结束时，宽先验下的后验水平已经等于「窗口内观测的稳健平均」，也就是规格想要的中心；此时再用窗口统计量替换中心等于把同一批数据用两次。
- 规格的窗口真正保护的是「窗口内别用这个水平」。这件事已由各消费方的门控做到：年龄引擎校准门 RHR ≥ 21 夜（≥ 7）、VO2 max ≥ 3 次、步速 ≥ 4 周；急性层用滞后稳健基线不读 DLM；DLM 呼吸率水平没有下游消费方。
- 唯一的残余差别是趋势块的斜率先验 SD（= 水平 SD / 56，宽先验下大 3 倍）。长期层第 27 周才启用，那时斜率后验早被数据主导（测试钉住）。
- lnRMSSD 第 15 夜替换保留（已实现、无害），不再推广到其它特征。

**Files**
- `Tests/ModelEngineTests/WarmupPriorRulingTests.swift`（新）、`Tests/AgeEngineTests/CalibrationGateCoversWarmupTests.swift`（新）
- `Sources/ModelEngine/FeatureModelSpecs.swift`、`EngineSnapshot.swift`（只改注释：写明裁定与本任务测试名）
- 规格 5.6「其他特征」表加一列「实现」：宽先验 + 门控等价（指向本任务）；`docs/phase3-carryover.md` 该条标「阶段 4 Task 2 裁定」

**Interfaces**

Consumes：`FeatureModelSpecs.prior(for:profile:warmup:)`、`FeatureFilter.step(_:key:spec:row:regressors:cusumFrozen:)`、`DLMState.init(prior:covariance:degreesOfFreedom:scale:)`、`EngineParameters.FeatureModel.{sleepRHRWarmupNights, vo2MaxWarmupCount, walkingSpeedWarmupDays, respiratoryRateWarmupNights, fallbackPrior(for:)}`、`AgeParameters` 的校准门计数。Produces：无（只加测试与注释）。

**测试清单**（「平移」= 用同协方差、中心平移的 `DLMState` 起跑，同一观测序列）
- `睡眠 RHR：先验中心平移 10 bpm，第 7 夜水平差 < 0.3 bpm`（即 w < 3%）
- `呼吸率：先验中心平移 3 rpm，第 14 夜水平差 < 0.09 rpm`
- `VO2 max：先验中心平移 10，第 3 次估计后水平差 < 0.3`
- `步速：先验中心平移 0.3 m/s，第 28 天水平差 < 0.009 m/s`
- `趋势斜率先验 SD 宽 3 倍，第 182 天后验斜率相对差 < 1%`
- `年龄引擎校准门计数不小于对应 warmup 窗口`（常量交叉核对，AgeEngineTests）

**变异验证**：把 `fallbackPrior(.sleepRHR).sd` 临时改成 1 → 第一条红。

**提交信息**：`test(engine): warmup 先验裁定为接受宽先验——规格窗口结束时先验中心权重 <1%，消费方门控覆盖窗口`

---

