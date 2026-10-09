import Foundation

/// 月经 Fourier 块的形式（阶段 7 Task 12，裁定 R-P7-20）。
/// - `rotation`：生产（`MenstrualTuning.legacy`）——`StateBlock.fourier` 的旋转块，相位由 G 从第 0 行转起，与锚点无关（缺陷 12）。
/// - `anchoredRegression`：`StateBlock.anchoredFourier`——F_j = [cos jφ_t, sin jφ_t]、G_j = I，φ_t 取周期模型的锚定相位角；
///   相位未知的夜 F = 0（该块只折扣、不学）。
public enum FourierForm: String, Sendable, Hashable, CaseIterable {
    case rotation
    case anchoredRegression
}
