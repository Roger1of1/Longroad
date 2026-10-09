import Foundation

// 规格 7.1 没给数值、由 Task 8 裁定的急性规则常量（骨架 R-1-2）。
// 规格给了数值的 16 个 `AcuteRules` 常量（含 R-8-1 改值后的 `inBandZ`）在 Task 1 的 `EngineParameters+Detection.swift`，这里不重复。
// 阶段 3 Task 2 把 LUTEAL 追加进 `contextLabels`：静态常量不能在 extension 里重声明，改动落在
// `EngineParameters+Detection.swift` 的原声明处，理由写在那条注释里。
extension EngineParameters.AcuteRules {

    /// R1「REM 时长下降」的最小幅度（秒）：较前一夜缩短 ≥ 15 分钟才算睡眠结构变差。
    /// 裁定值，规格未给：规格 7.1 R1 只写「REM 时长下降」没给幅度；WHOOP 整夜 REM 汇总的夜间波动
    /// 常在 10 分钟量级，取 15 分钟避免把噪声当成恶化。骨架 R-8-3，录入 2026-09-17。
    /// ModelEngine 2.14.0 起生产不再用（R1 的 REM 条款改为滞后基线 z ≤ −1.5，裁定 R-P7-16、R-P7-C13），只留给 `AcuteTuning.legacy`。
    public static let remReductionMinimum: TimeInterval = 900

    /// R1「总睡眠缩短」的最小幅度（秒）：较前一夜缩短 ≥ 30 分钟才算。
    /// 裁定值，规格未给：同上，总睡眠时长的夜间波动比 REM 大一倍，取 30 分钟。骨架 R-8-3，录入 2026-09-17。
    public static let tstReductionMinimum: TimeInterval = 1_800
}
