#!/usr/bin/env python3
"""阶段 4 Task 9 实验分析的独立参考实现（金标准测试的期望值来源）。

用法：python3 tools/experiment_analysis_reference.py（需要 numpy；在 numpy 2.4.2 / Python 3.14 上生成）。
输出的数字原样抄进 `Tests/ExperimentTests/AnalysisGoldenTests.swift`，不许从 Swift 的输出反推。

与 Swift 实现刻意不同的写法（为了独立）：
- 正规方程用 `numpy.linalg.solve` / `numpy.linalg.inv`（LU 分解），Swift 用逐列加入的 Cholesky；
- Newey–West 在补零的完整日序列上按教科书式 Ω = Γ₀ + Σ_l w_l (Γ_l + Γ_l') 求，Swift 按「有单元的日」向前回看；
- 置信序列乘数按 Waudby-Smith 等（2021/2024, "Time-uniform central limit theory and asymptotic confidence sequences"）
  第 2 节均值半宽的原始写法（均值半宽 σ̂ · √[2(tρ²+1)/(t²ρ²) · ln(√(tρ²+1)/α)]）再乘 √t 换成「SE 的倍数」，
  Swift 用简报的化简式 √[(1 + 1/(nρ²)) · (2 ln(1/α) + ln(1 + nρ²))]；两式代数等价。
- 延滞载荷 carry 取「上一单元的处理列值」，Swift 取「本单元记录的 carry 水平 − 上一单元的 p」；按构造相同。

模型（阶段 4 计划 Task 9；规格 9.3）：
  行 = 合格且有该结局的单元，按 (日, 会话, 读段序号) 排序；
  X = [1, W−p_w, I−p_i, (W−p_w)(I−p_i), isFirst, c_w, c_i, ȳprev, tier, rest]
      p 为 None / 0 / 1 或水平为 None → 该处理列取 0；k = 0 的走动列恒 0；
      tier：go 0 / steady 1 / care 2 / recover 3，None 取 1；rest：True 1，否则 0；
      ȳprev = 前一个有结局的日的均值 − 当日之前全部结局的均值（只用严格更早的日；没有则 0）；
  零方差列（截距除外）丢弃；β̂ = (X'X)⁻¹X'y；e = y − Xβ̂；
  S_d = Σ_{k∈d} x_k e_k；Ω = Σ_d S_d S_d' + Σ_{l=1}^{L} (1 − l/(L+1)) Σ_d (S_d S_{d−l}' + S_{d−l} S_d')（空日计入间隔）；
  V = n/(n−q) · (X'X)⁻¹ Ω (X'X)⁻¹；
  半宽：置信序列 m(n_j)·√V_jj（n_j = 处理列非 0 的行数，α 0.05，n* 60）；固定 n 1.959963984540054·√V_jj。
远端结局（日级）：按周期分组合格单元，暴露 = 组内处理列的均值；y = 次个周期的 d；X = [1, 暴露_w, 暴露_i, 当晨 d（缺取 0）, tier, rest]。
"""

import math

import numpy as np

Z975 = 1.959963984540054  # Φ⁻¹(0.975)
ALPHA = 0.05
TARGET_N = 60
LAG = 7

TIER_CODE = {"go": 0.0, "steady": 1.0, "care": 2.0, "recover": 3.0, None: 1.0}


def cs_multiplier(n, alpha=ALPHA, target_n=TARGET_N):
    """Waudby-Smith 等第 2 节均值半宽的原式，再乘 √n。"""
    rho2 = (-2.0 * math.log(alpha) + math.log(-2.0 * math.log(alpha) + 1.0)) / target_n
    half_width_over_sigma = math.sqrt(2.0 * (n * rho2 + 1.0) / (n * n * rho2) * math.log(math.sqrt(n * rho2 + 1.0) / alpha))
    return half_width_over_sigma * math.sqrt(n)


# ---------------------------------------------------------------------------------------------
# 金标准数据集（与 AnalysisGoldenTests.swift 的 table 逐行相同）。
# (日, 会话, k, pW, W, pI, I, tier, rest, rating, hr, hrCoverage, 排除原因)
H = 0.5
GOLDEN = [
    (0, 1, 0, None, None, H, 1, "steady", False, 3, 4.2, 0.9, None),
    (0, 1, 1, H, 1, H, 0, "steady", False, 4, 6.1, 0.8, None),
    (0, 1, 2, H, 0, H, 1, "steady", False, 3, 2.5, 1.0, None),
    (0, 1, 3, H, 1, H, 1, "steady", False, 5, 7.7, 0.7, None),
    (1, 2, 0, None, None, H, 0, "go", False, 4, 3.3, 0.95, None),
    (1, 2, 1, H, 0, H, 0, "go", False, 2, 1.9, 0.5, None),
    (1, 2, 2, H, 1, H, 1, "go", False, 4, 5.4, 0.85, None),
    (2, 3, 0, None, None, H, 1, "care", True, 2, 8.0, 0.9, None),
    (2, 3, 1, H, 1, H, 0, "care", True, 3, 6.6, 0.9, None),
    (2, 3, 2, H, 0, H, 0, "care", True, 2, 3.1, 0.6, None),
    (4, 4, 0, None, None, H, 0, "steady", False, 3, 2.2, 0.9, None),
    (4, 4, 1, 1.0, 1, H, 1, "steady", False, 4, 5.0, 0.9, None),
    (4, 4, 2, 1.0, 1, H, 0, "steady", False, 4, 4.4, 0.9, None),
    (4, 4, 3, 1.0, 1, H, 1, "steady", False, 5, 6.8, 0.9, None),
    (5, 5, 0, None, None, H, 0, None, None, 3, None, None, None),
    (5, 5, 1, H, 0, H, 1, None, None, 2, 3.9, 0.75, None),
    (5, 5, 2, H, 1, H, 0, None, None, 4, 5.5, 0.7, None),
    (5, 6, 0, None, None, H, 1, None, None, 3, 4.0, 0.9, None),
    (5, 6, 1, H, 1, H, 1, None, None, 5, 7.1, 0.9, None),
    (7, 7, 0, None, None, None, None, "recover", True, 2, 1.0, 0.9, None),
    (7, 7, 1, None, None, None, None, "recover", True, 1, 0.5, 0.9, None),
    (7, 7, 2, None, None, None, None, "recover", True, 2, 1.2, 0.9, None),
    (8, 8, 0, None, None, H, 0, "steady", False, 4, 3.0, 0.9, None),
    (8, 8, 1, H, 1, H, 1, "steady", False, 5, 6.2, 0.9, None),
    (8, 8, 2, H, 0, H, 1, "steady", False, 3, 4.8, 0.9, None),
    (8, 8, 3, H, 0, H, 0, "steady", False, 3, 2.7, 0.9, None),
    (9, 9, 0, None, None, H, 1, "go", False, 4, 5.9, 0.9, None),
    (9, 9, 1, H, 0, H, 0, "go", False, 3, 2.0, 0.9, None),
    (9, 9, 2, H, 1, H, 0, "go", False, 4, 3.6, 0.9, None),
    (11, 10, 0, None, None, H, 0, "care", True, 2, 2.9, 0.9, None),
    (11, 10, 1, H, 1, H, 1, "care", True, 4, 7.3, 0.9, None),
    (11, 10, 2, H, 1, H, 0, "care", True, 3, 4.1, 0.3, None),
    (13, 11, 0, None, None, H, 1, "steady", False, 4, 6.0, 0.9, None),
    (13, 11, 1, H, 0, H, 1, "steady", False, 3, 5.2, 0.9, None),
    (13, 11, 2, H, 1, H, 0, "steady", False, 4, 3.8, 0.9, None),
    (13, 11, 3, H, 0, H, 0, "steady", False, None, 2.4, 0.9, None),
    (14, 12, 0, None, None, H, 0, "steady", True, 3, 2.6, 0.9, None),
    (14, 12, 1, H, 1, H, 0, "steady", True, 4, 4.9, 0.9, None),
    (14, 12, 2, H, 0, H, 1, "steady", True, 3, 4.3, 0.9, None),
    (15, 13, 0, None, None, H, 1, "steady", False, 1, 9.0, 0.9, "exogenous"),
    (15, 13, 1, H, 1, H, 1, "steady", False, 5, 9.9, 0.9, "exogenous"),
    (16, 14, 0, None, None, H, 0, "steady", False, 5, 0.0, 0.9, "truncated"),
    (16, 14, 1, H, 0, H, 1, "steady", False, 1, 0.0, 0.9, "truncated"),
    (17, 15, 0, None, None, H, 1, "steady", False, 5, 9.5, 0.9, "acute"),
]

# 周期 = "c%02d" % 日。次个周期的 d 与当晨 d（c02 无次夜值；c08 无当晨值 → 取 0）。
NEXT_DEVIATION = {
    "c00": 0.05, "c01": -0.03, "c04": 0.08, "c05": -0.02, "c07": -0.10, "c08": 0.04,
    "c09": 0.01, "c11": -0.06, "c13": 0.07, "c14": 0.02, "c15": 0.30, "c16": -0.30, "c17": 0.25,
}
MORNING_DEVIATION = {
    "c00": 0.02, "c01": -0.05, "c02": 0.01, "c04": 0.06, "c05": -0.04, "c07": -0.12,
    "c09": 0.03, "c11": -0.02, "c13": 0.05, "c14": -0.01,
}


def unit_dicts():
    units = []
    for day, sess, k, pw, w, pi, i, tier, rest, rating, hr, cov, excl in GOLDEN:
        units.append(dict(day=day, sess=sess, k=k, pw=pw, w=w, pi=pi, i=i, tier=tier, rest=rest,
                          rating=rating, hr=hr, cov=cov, excl=excl, cycle="c%02d" % day))
    units.sort(key=lambda u: (u["day"], u["sess"], u["k"]))
    return units


def treat(level, p):
    if p is None or level is None or p <= 0.0 or p >= 1.0:
        return 0.0
    return float(level) - p


def walk_col(u):
    return 0.0 if u["k"] == 0 else treat(u["w"], u["pw"])


def interval_col(u):
    return treat(u["i"], u["pi"])


def previous_unit(units, u):
    for v in units:
        if v["sess"] == u["sess"] and v["k"] == u["k"] - 1:
            return v
    return None


def unit_design(units, rows):
    """rows：已排序、合格且有结局的单元（含 'y'）。返回 (X, y, days, 列名)。"""
    # ȳprev：按日分组（只用严格更早的日）。
    by_day = {}
    for r in rows:
        by_day.setdefault(r["day"], []).append(r["y"])
    days_sorted = sorted(by_day)
    prev_cov = {}
    for idx, d in enumerate(days_sorted):
        earlier = days_sorted[:idx]
        if not earlier:
            prev_cov[d] = 0.0
            continue
        last = earlier[-1]
        all_before = [y for e in earlier for y in by_day[e]]
        prev_cov[d] = float(np.mean(by_day[last])) - float(np.mean(all_before))

    names = ["intercept", "walkLength", "readingInterval", "interaction", "isFirst",
             "carryWalk", "carryInterval", "previousOutcome", "tier", "restDay"]
    X, y, days = [], [], []
    for r in rows:
        prev = previous_unit(units, r)
        cw = walk_col(prev) if prev is not None else 0.0
        ci = interval_col(prev) if prev is not None else 0.0
        wc, ic = walk_col(r), interval_col(r)
        X.append([1.0, wc, ic, wc * ic, 1.0 if r["k"] == 0 else 0.0, cw, ci, prev_cov[r["day"]],
                  TIER_CODE[r["tier"]], 1.0 if r["rest"] is True else 0.0])
        y.append(float(r["y"]))
        days.append(r["day"])
    return np.array(X), np.array(y), np.array(days), names


def drop_zero_variance(X, names):
    keep = [0] + [j for j in range(1, X.shape[1]) if np.ptp(X[:, j]) != 0.0]
    dropped = [names[j] for j in range(X.shape[1]) if j not in keep]
    return X[:, keep], [names[j] for j in keep], dropped


def hac_sandwich(X, e, days, lag):
    """补零完整日序列上的 Bartlett Newey–West；返回未做小样本校正的夹心。"""
    q = X.shape[1]
    d0, d1 = int(days.min()), int(days.max())
    S = np.zeros((d1 - d0 + 1, q))
    for x, r, d in zip(X, e, days):
        S[int(d) - d0] += x * r
    omega = S.T @ S
    for l in range(1, lag + 1):
        w = 1.0 - l / (lag + 1.0)
        gamma = S[l:].T @ S[:-l] if l < S.shape[0] else np.zeros((q, q))
        omega += w * (gamma + gamma.T)
    bread = np.linalg.inv(X.T @ X)
    return bread @ omega @ bread


def fit(X, y, days, names, lag=LAG):
    X, kept, dropped = drop_zero_variance(X, names)
    n, q = X.shape
    assert np.linalg.matrix_rank(X) == q, "金标准数据不应有共线列"
    beta = np.linalg.solve(X.T @ X, X.T @ y)
    e = y - X @ beta
    V = n / (n - q) * hac_sandwich(X, e, days, lag)
    return kept, dropped, beta, V, n


def report(label, X, y, days, names, factor_columns):
    kept, dropped, beta, V, n = fit(X, y, days, names)
    Xk = X[:, [names.index(c) for c in kept]]
    print(f"// {label}: n = {n}, q = {len(kept)}, dropped = {dropped}")
    for col in factor_columns:
        if col not in kept:
            print(f"//   {col}: 无估计（列被丢弃）")
            continue
        j = kept.index(col)
        nj = int(np.count_nonzero(Xk[:, j]))
        b = float(beta[j])
        se = math.sqrt(float(V[j, j]))
        m = cs_multiplier(nj)
        print(f'    "{col}": .init(n: {nj}, estimate: {b!r}, standardError: {se!r}, '
              f'csLower: {b - m * se!r}, csUpper: {b + m * se!r}, '
              f'fixedNLower: {b - Z975 * se!r}, fixedNUpper: {b + Z975 * se!r}),')


def main():
    print("// ConfidenceSequence.multiplier 参考值（α, n*, n → m）")
    for alpha, target, n in [(0.05, 60, 1), (0.05, 60, 10), (0.05, 60, 60), (0.05, 60, 150), (0.05, 60, 365),
                             (0.05, 60, 1000), (0.1, 150, 150), (0.01, 30, 500)]:
        print(f"    ({alpha}, {target}, {n}, {cs_multiplier(n, alpha, target)!r}),")

    # 独立的 HAC 夹心（公开 API DayClusteredHAC.covariance 的对拍）。
    hac_days = np.array([0, 0, 1, 3, 3, 3, 4, 6, 7, 7, 9, 12])
    x1 = [0.5, -0.5, 0.5, -0.5, 0.5, 0.5, -0.5, 0.5, -0.5, -0.5, 0.5, -0.5]
    x2 = [1.2, 0.3, -0.7, 2.1, 0.0, 1.5, -1.1, 0.8, 0.4, -0.2, 1.9, -0.6]
    resid = np.array([0.31, -0.42, 0.15, 0.88, -0.27, -0.05, 0.61, -0.73, 0.12, 0.44, -0.36, 0.09])
    Xh = np.column_stack([np.ones(12), x1, x2])
    for lag in (0, 2, 7):
        s = hac_sandwich(Xh, resid, hac_days, lag)
        print(f"// DayClusteredHAC lag {lag}")
        print("    " + repr([[float(v) for v in row] for row in s]))

    units = unit_dicts()
    eligible = [u for u in units if u["excl"] is None]
    factors = ["walkLength", "readingInterval", "interaction"]

    rating_rows = [dict(u, y=u["rating"]) for u in eligible if u["rating"] is not None]
    X, y, days, names = unit_design(units, rating_rows)
    report("rating", X, y, days, names, factors)

    hr_rows = [dict(u, y=u["hr"]) for u in eligible if u["hr"] is not None and u["cov"] is not None and u["cov"] >= 0.6]
    X, y, days, names = unit_design(units, hr_rows)
    report("heartRate", X, y, days, names, factors)

    # 远端：按周期分组（组序 = 组内首个单元的排序位置）。
    groups = {}
    order = []
    for u in eligible:
        if u["cycle"] not in groups:
            groups[u["cycle"]] = []
            order.append(u["cycle"])
        groups[u["cycle"]].append(u)
    Xd, yd, dd = [], [], []
    for c in order:
        if c not in NEXT_DEVIATION:
            continue
        g = groups[c]
        first = g[0]
        Xd.append([1.0, float(np.mean([walk_col(u) for u in g])), float(np.mean([interval_col(u) for u in g])),
                   MORNING_DEVIATION.get(c, 0.0), TIER_CODE[first["tier"]], 1.0 if first["rest"] is True else 0.0])
        yd.append(NEXT_DEVIATION[c])
        dd.append(min(u["day"] for u in g))
    report("distal", np.array(Xd), np.array(yd), np.array(dd),
           ["intercept", "walkLength", "readingInterval", "morningDeviation", "tier", "restDay"],
           ["walkLength", "readingInterval"])


if __name__ == "__main__":
    main()
