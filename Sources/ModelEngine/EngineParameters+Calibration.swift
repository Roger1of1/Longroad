import Foundation

/// 规格 7.1 确认层「h 由设备端 10⁴ 条 AR(1) 模拟校准」里**规格没给数值**的常量（Task 10 裁定，R-1-2、R-2-4）。
/// 规格给了数值的（k = 0.5、目标 ARL0 = 120、10⁴ 条）只在 Task 1 的 `EngineParameters.CUSUM` 出现，这里不重复；
/// Task 14 调 `ARCalibrator.calibrate` 时把 Task 1 的三个与这里的 `productionSimulationLength` 一起传入。
extension EngineParameters {

    public enum Calibration {

        /// `ARCalibrator.estimatePhi` 所需的最少残差数：n < 30 返回 nil。
        // 契约值（接口契约「Yule-Walker 一阶，n<30 返回 nil」），规格未给：30 个点时 φ̂ 的标准误
        // √((1 − φ²)/n) ≈ 0.15–0.18（φ = 0.3–0.6），再少估计噪声就与 φ 本身同量级。
        // Task 14 的重校准门槛「自上次校准以来新增有效残差 ≥ 30」也用它。
        public static let minimumResidualCount: Int = 30

        /// 每条模拟路径的长度 = 该倍数 × 目标 ARL0。
        // 裁定值，规格未给：未越阈的路径按 maxLength 截断计入，会低估 ARL0；运行长度近似几何分布，
        // P(T > 4·ARL0) ≈ e⁻⁴ ≈ 1.8%，截断偏差约 2%，校准出的 h 上抬约 0.02，可接受（R-2-4）。
        public static let lengthMultiplier: Int = 4

        /// 生产路径长度 = 4 × 120 = 480 天（`lengthMultiplier × EngineParameters.CUSUM.targetARL0Days`）。
        // 裁定值，规格未给：R-2-4「生产 maxLength = 480」。Task 14 传给 `calibrate(maxLength:)`；
        // 测试钉住它等于 `lengthMultiplier × targetARL0Days`。
        public static let productionSimulationLength: Int = 480

        /// φ 的裁剪边界：|φ| ≤ 0.95。
        // 裁定值，规格未给：近单位根时 1 − φ² → 0 使模拟噪声退化、ARL0 对 h 失去响应；规格 7.1 说健康人夜间
        // RHR 残差 φ 常在 0.3–0.6，裁剪只防病态输入。
        public static let phiBound: Double = 0.95

        /// 二分搜索 h 的区间下限。
        // 裁定值，规格未给：k = 0.5 时 h = 1 对应 ARL0 ≈ 10 天，低于任何合理目标。
        public static let thresholdLowerBound: Double = 1.0

        /// 二分搜索 h 的区间上限。
        // 裁定值，规格未给：k = 0.5 时 h = 20 的 Siegmund 近似 ARL0 ≈ 10⁹ 天，覆盖一切合理目标与 φ ≤ 0.95。
        public static let thresholdUpperBound: Double = 20.0

        /// 二分迭代次数。
        // 裁定值，规格未给：R-2-4「二分 20 轮」，最终区间宽度 19 / 2²⁰ ≈ 1.8e−5，远细于蒙特卡洛噪声
        // （2000 条时 h 的标准误约 0.03）。`ARCalibrator.bisectThreshold` 返回的 `evaluations` 由测试钉住等于它。
        public static let bisectionIterations: Int = 20
    }
}
