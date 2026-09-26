## Task 4：硬件更换触发（ModelEngine 2.5.0）

**目标**：规格 5.7「检测到 WHOOP 硬件更换：水平项过程噪声临时 ×10 持续 14 天」的状态机早在（`FeatureFilterState.hardwareChangeDaysRemaining`），缺的是触发。

**裁定**
- 触发 = 用户在设置里登记的更换日期（UI 以后做，本任务只消费 `ProfileSettings` 字段）。**自动检测不做**：WHOOP v2 `/v2/user/measurement/body` 只有身高、体重、最大心率，没有设备型号；「HRV 水平突变」与真实生理变化不可区分，做成检测器就要有自己的误报预算。
- 除规格的 ×10 之外，**同日重置急性检测器、SWC 带，急性基线只取更换日之后的夜**。理由：设备间的系统偏差是一个阶跃，滞后 21…7 夜的稳健基线会把它读成连续多夜的 z 偏移，R2 与 CUSUM 会连报约 3 周。代价：更换后约 17 夜（10 个合格夜 + 7 夜滞后）急性层静默，与冷启动同理。

**Files**
- `Sources/Ingestion/ProfileSettings.swift`（`whoopHardwareChanges`）、`FeatureRowBuilder.swift`、`EngineService.swift`（init 读设置）、`FeatureRowDigest.swift`（域 v3）
- `Sources/ModelEngine/FeatureRow.swift`（`hardwareChanged`）、`EngineRunner.swift`（第 0 步）、`RobustBaseline.swift`（窗口下界）、`Degradation.swift`、`EngineParameters.swift`、`ModelEngine.swift`（2.5.0）

**Interfaces**

Consumes：`EngineSnapshot.resetDetectors()`、`SWCState()`、`EngineParameters.{hardwareChangeProcessNoiseMultiplier, hardwareChangeDurationDays}`、`RobustBaseline.assess(rows:at:labelOverrides:options:)`。

Produces：
```swift
// Ingestion
extension ProfileSettings { public var whoopHardwareChanges: [Date] }   // decodeIfPresent → []
extension FeatureRowBuilder { /* rows(...) 末尾加 */ hardwareChanges: [Date] = [] }   // 每个日期标记 cycleStart ≥ 该日期的第一行
extension EngineService { /* init 末尾加 */ hardwareChanges: @escaping @Sendable () -> [Date] = { [] } }
// ModelEngine
extension FeatureRow { public let hardwareChanged: Bool }   // init 末尾缺省 false
extension EngineParameters {
    /// 规格 5.7：WHOOP 来源的生理特征。行为特征与 Apple 特征不受设备更换影响。
    public static let hardwareChangeFeatureKeys: [FeatureKey] = [.lnRMSSD, .sleepRHR, .respiratoryRate, .skinTemp, .spo2]
}
extension Degradation { static let hardwareChange: Degradation }   // key "engine.hardwareChange"
```

**规则**
- `EngineRunner` 第 0 步：`rows[t].hardwareChanged` → 对 `hardwareChangeFeatureKeys` 的滤波器置 `hardwareChangeDaysRemaining = 14`；`snapshot.resetDetectors()`；`snapshot.swc = SWCState()`；输出带 `.hardwareChange`。
- `RobustBaseline.assess`：窗口 `[t−49, t−7]` 内若有 `hardwareChanged` 的行 c（取最晚者），只保留下标 ≥ c 的夜。下界由 `rows[0...t]` 算出，不进快照（保持「增量 = 全量」）；`EngineRunContext` 的校准 z 缓存键不变（下界只影响 s ≥ c 的评估，而它们都发生在 c 那天之后）。
- 空列表时 2.5.0 与 2.4.0 逐位相同。

**测试清单**
- `更换后 14 天水平过程噪声 ×10，第 15 天回到 ×1`
- `只作用于五个 WHOOP 生理键，行为键与 Apple 键不变`
- `更换日重置检测器：CUSUM 统计量归零、急性状态机回初值、lastRedDay 保留、SWC 回初值`
- `急性基线不含更换前的夜：更换后第 9 个合格夜 assess 为 nil、第 10 个非 nil`
- `合成 +8 bpm 设备偏移：有标记时 21 天内无确认红，无标记时出红`
- `同一日期在全量重放与逐日推进里标在同一行`
- `hardwareChanges 为空时 2.5.0 与 2.4.0 逐位相同`
- `ProfileSettings 旧 JSON 无该键解出空列表`

**变异验证**
1. `assess` 忽略下界 → 「急性基线不含更换前的夜」「+8 bpm」红。
2. 键列表加上 `.steps` → 「只作用于五个键」红。

**提交信息**：`feat(engine): WHOOP 硬件更换——设置里的更换日期标记行，水平过程噪声 ×10 持续 14 天、检测器与 SWC 重置、急性基线从更换日起算（ModelEngine 2.5.0）`

---

