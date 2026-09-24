#!/usr/bin/env python3
"""
`.regressionOnly` 部分更新的独立对拍（控制者裁定 R4-5-2，ModelEngine 2.8.0）。

用 numpy 按**全矩阵 Joseph 形式、增益的非回归分量强制为 0** 直接算一步后验，不走 Swift 里的分块展开：

    C′ = (I − K F̃ᵀ) R (I − K F̃ᵀ)ᵀ + K V′ Kᵀ

F̃ 只在回归分量上等于 F（其余为 0），K_r = R_rr F_r / q_R，q_R = F_rᵀ R_rr F_r + V′，K 的非回归分量为 0。
Swift 的实现是它的分块展开（C′_rr 不变式、C′_oo′ = R_oo′、跨块 C′_oj = R_oj − (Σ_{l∈回归} R_ol F_l)·K_j）；
`Tests/ModelEngineTests/RegressionOnlyJosephTests.swift` 把本脚本打印的 25 个数钉成常量，与 Swift 逐项对拍（容差 1e-12）。

例子（5 维）：trend(δ 0.97) + regression(2, δ 0.995) + indicator(δ 0.99)，回归块夹在中间，两侧都有非回归分量；
先验协方差稠密（各块之间都有相关）；观测 y = 54.3、回归量 (0.8, −1.1)、指示值 1、噪声倍数 1.5；
ν = 4、裁剪 ±3、观测方差折扣 0.98（与生产超参数相同）。|z| < 3，不裁剪。

一步的每个量都按 `DiscountDLM.step` 的定义独立重算：
  a = G m，R = D (G C Gᵀ) D，D = diag(1/√δ)，对称化；f = Fᵀa，Q = FᵀRF + S·k_obs；
  e = y − f，z = clip(e/√Q, ±3)，w = (ν+1)/(ν+z²)，V′ = S·k_obs/w，e_c = e（未裁剪）；
  m′ = a + K e_c，C′ 如上并对称化；n、S 不变。

用法：python3 tools/regression_only_joseph.py
"""
import numpy as np

# 先验（观测尺度的 C，R-3-8）
m = np.array([52.0, 0.05, -0.4, 0.6, 1.2])
C = np.array([
    [2.0, 0.05, 0.30, -0.20, 0.10],
    [0.05, 0.01, 0.004, -0.003, 0.002],
    [0.30, 0.004, 0.50, 0.08, 0.05],
    [-0.20, -0.003, 0.08, 0.40, -0.04],
    [0.10, 0.002, 0.05, -0.04, 0.30],
])
n_df, S = 12.0, 3.2
y, regressors, indicator, noise = 54.3, [0.8, -1.1], 1.0, 1.5
nu, clip = 4.0, 3.0

# 块：trend(0.97) | regression(2, 0.995) | indicator(0.99)
G = np.eye(5)
G[0, 1] = 1.0
discounts = np.array([0.97, 0.97, 0.995, 0.995, 0.99])
regression = [2, 3]
F = np.array([1.0, 0.0, regressors[0], regressors[1], indicator])

assert np.all(np.linalg.eigvalsh(C) > 0), "先验协方差必须正定"

# 1. 折扣先验
a = G @ m
factors = 1.0 / np.sqrt(discounts)
R = (G @ C @ G.T) * np.outer(factors, factors)
R = (R + R.T) / 2

# 2. 预测、残差、稳健权重
f = F @ a
Q = F @ R @ F + S * noise
e = y - f
z = np.clip(e / np.sqrt(Q), -clip, clip)
assert abs(e / np.sqrt(Q)) <= clip, "本例设计为不裁剪"
w = (nu + 1) / (nu + z * z)
V = S * noise / w
e_c = e

# 3. 限制增益的全矩阵 Joseph 形式
F_tilde = np.zeros(5)
F_tilde[regression] = F[regression]
R_rr = R[np.ix_(regression, regression)]
F_r = F[regression]
q_R = F_r @ R_rr @ F_r + V
K = np.zeros(5)
K[regression] = R_rr @ F_r / q_R
M = np.eye(5) - np.outer(K, F_tilde)
C_post = M @ R @ M.T + V * np.outer(K, K)
C_post = (C_post + C_post.T) / 2
m_post = a + K * e_c

# 性质：非回归块不变、半正定
others = [0, 1, 4]
assert np.array_equal(C_post[np.ix_(others, others)], R[np.ix_(others, others)])
assert np.all(np.linalg.eigvalsh(C_post) > 0)

# 旧实现（跨块留在先验值）作对照：它与正确值差多少、是否仍正定
C_old = C_post.copy()
for o in others:
    for j in regression:
        C_old[o, j] = R[o, j]
        C_old[j, o] = R[j, o]


def swift_array(values):
    return "[" + ", ".join(repr(float(v)) for v in values) + "]"


print(f"// f = {float(f)!r}, Q = {float(Q)!r}, e = {float(e)!r}, z = {float(z)!r}, w = {float(w)!r}, V′ = {float(V)!r}, q_R = {float(q_R)!r}")
print(f"// K = {swift_array(K)}")
print(f"let expectedMean: [Double] = {swift_array(m_post)}")
print(f"let expectedCovariance: [Double] = {swift_array(C_post.flatten())}")
print(f"// 跨块修正量的最大绝对值 max|C′_or − R_or| = {float(np.max(np.abs(C_post - C_old)))!r}")
print(f"// 新 C′ 最小特征值 {float(np.min(np.linalg.eigvalsh(C_post)))!r}；旧实现最小特征值 {float(np.min(np.linalg.eigvalsh(C_old)))!r}")
