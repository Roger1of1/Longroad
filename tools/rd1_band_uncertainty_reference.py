#!/usr/bin/env python3
"""
Independent reference values for RD-1's band uncertainty (`Sources/ModelEngine/Baseline/SWCBandUncertainty.swift`);
`Tests/ModelEngineTests/SWCBandUncertaintyTests.swift` pins the numbers this script prints. Nothing here reuses the Swift code:

1. The statistics with numpy matrices: the AR(1) correlation matrix R = phi^|i-j| over the union of both windows' days, the
   weight vector a (1/n7 on the week nights, minus 1/nb on the baseline nights), v = a^T R a, and on the baseline nights
   A = M R with M = I - 11^T/n, nu = tr(A)^2 / tr(A A) (Satterthwaite 1946) and sigma_hat = s sqrt((n - 1) / tr(A)). phi is the
   adjacent-pair correlation with shrinkage (the formula in `AdjacentPairPhi`'s documentation, written out again here).
2. P(U <= tau) = E[Phi((tau max(0.5 sigma, f) - d) / (sigma sqrt v))] with sigma^2 = nu sigma_hat^2 / Q, Q ~ chi^2_nu, integrated
   over q itself (not over log q as the Swift code does) with the chi-square density normalised by lgamma, 64-point
   Gauss-Legendre on 600 pieces of q in [0, nu + 60 sqrt(2 nu) + 200], plus the piece near 0 refined on a log grid.
3. The positions: the daily rule (U < -1 below, U > 1 above) and the hysteresis rule of `SustainedBandState` with the production
   (m, n) = (0.1, 1), written out per previous position: from within, below for U < -1.1 and above for U > 1.1; from below, below
   for U < -0.9 and above for U > 1.1; from above, above for U > 0.9 and below for U < -1.1.

Usage: python3 tools/rd1_band_uncertainty_reference.py
"""
import math

import numpy as np

# The fixtures (ln HRV values written out; the Swift test holds the same literals).
FIXTURES = {
    # A: Apple Watch RMSSD nights, band recomputed today (L = t = 100), 24 baseline nights with four gaps, 6 week nights.
    "A": {
        "t": 100, "L": 100, "floor": 0.06,
        "baseline": [(72, 4.02), (73, 4.11), (74, 3.95), (76, 4.08), (77, 4.20), (78, 4.05), (79, 3.90), (80, 3.98),
                     (82, 4.15), (83, 4.10), (84, 4.01), (85, 3.87), (86, 3.93), (87, 4.06), (89, 4.18), (90, 4.12),
                     (91, 4.00), (92, 3.96), (94, 3.84), (95, 3.89), (96, 3.80), (97, 3.86), (98, 3.91), (99, 3.83)],
        "week": [(94, 3.84), (95, 3.89), (96, 3.80), (97, 3.86), (98, 3.91), (99, 3.83), (100, 3.79)],
    },
    # B: SDNN-only nights, the floor 0.20 binds (0.5 s < f); the week mean about one half-width below the centre.
    "B": {
        "t": 60, "L": 60, "floor": 0.20,
        "baseline": [(32 + i, v) for i, v in enumerate(
            [3.70, 3.62, 3.81, 3.75, 3.66, 3.59, 3.88, 3.72, 3.64, 3.79, 3.83, 3.69, 3.61, 3.74,
             3.80, 3.67, 3.71, 3.86, 3.63, 3.77, 3.68, 3.73, 3.52, 3.55, 3.49, 3.58, 3.50, 3.47])],
        "week": [(54, 3.52), (55, 3.55), (56, 3.49), (57, 3.58), (58, 3.50), (59, 3.47), (60, 3.41)],
    },
    # C: a band kept from L = 95 (the window [67, 95)), 16 baseline nights, the week [94, 100] sharing day 94.
    "C": {
        "t": 100, "L": 95, "floor": 0.06,
        "baseline": [(67, 4.30), (69, 4.21), (70, 4.42), (72, 4.35), (74, 4.18), (75, 4.27), (77, 4.39), (79, 4.24),
                     (81, 4.31), (83, 4.45), (85, 4.22), (87, 4.33), (89, 4.28), (91, 4.36), (93, 4.19), (94, 4.40)],
        "week": [(94, 4.40), (96, 4.52), (97, 4.47), (99, 4.58), (100, 4.49)],
    },
}

PHI0, PRIOR_PAIRS, MIN_PAIRS, BOUNDS = 0.4, 30.0, 10, (0.0, 0.8)


def seq_sum(xs):
    total = 0.0
    for x in xs:
        total = total + x
    return total


def phi_adjacent(nights):
    pairs = [(nights[i - 1][1], nights[i][1]) for i in range(1, len(nights)) if nights[i][0] == nights[i - 1][0] + 1]
    if len(pairs) < MIN_PAIRS:
        return min(max(PHI0, BOUNDS[0]), BOUNDS[1]), len(pairs)
    m = seq_sum([x for p in pairs for x in p]) / (2 * len(pairs))
    cross = seq_sum([(a - m) * (b - m) for a, b in pairs])
    first = seq_sum([(a - m) ** 2 for a, _ in pairs])
    second = seq_sum([(b - m) ** 2 for _, b in pairs])
    r1 = cross / math.sqrt(first * second)
    n = len(pairs)
    return min(max((n * r1 + PRIOR_PAIRS * PHI0) / (n + PRIOR_PAIRS), BOUNDS[0]), BOUNDS[1]), n


def statistics(fx):
    week, base = fx["week"], fx["baseline"]
    n7, nb = len(week), len(base)
    week_mean = seq_sum([v for _, v in week]) / n7
    base_mean = seq_sum([v for _, v in base]) / nb
    s = math.sqrt(seq_sum([(v - base_mean) ** 2 for _, v in base]) / (nb - 1))
    phi, pairs = phi_adjacent(base)
    days = sorted(set(d for d, _ in week) | set(d for d, _ in base))
    index = {d: i for i, d in enumerate(days)}
    a = np.zeros(len(days))
    for d, _ in week:
        a[index[d]] += 1 / n7
    for d, _ in base:
        a[index[d]] -= 1 / nb
    dd = np.array(days, dtype=float)
    r = phi ** np.abs(dd[:, None] - dd[None, :])
    v = float(a @ r @ a)
    bd = np.array([d for d, _ in base], dtype=float)
    rb = phi ** np.abs(bd[:, None] - bd[None, :])
    m = np.eye(nb) - np.ones((nb, nb)) / nb
    am = m @ rb
    tr = float(np.trace(am))
    tr2 = float(np.trace(am @ am))
    nu = tr * tr / tr2
    sigma_hat = s * math.sqrt((nb - 1) / tr)
    wd = np.array([d for d, _ in week], dtype=float)
    rw = phi ** np.abs(wd[:, None] - wd[None, :])
    shared = len(set(d for d, _ in week) & set(d for d, _ in base))
    return {
        "n7": n7, "nb": nb, "shared": shared, "weekMean": week_mean, "baselineMean": base_mean, "s": s, "phi": phi,
        "pairs": pairs, "v": v, "nu": nu, "sigmaHat": sigma_hat, "weekEff": n7 * n7 / float(rw.sum()),
        "baseEff": nb * nb / float(rb.sum()), "d": week_mean - base_mean, "floor": fx["floor"],
    }


def normal_cdf(x):
    return 0.5 * math.erfc(-x / math.sqrt(2))


GL_X, GL_W = np.polynomial.legendre.leggauss(64)


def chi2_expectation(nu, g):
    """E[g(Q)], Q ~ chi^2_nu, by Gauss-Legendre in q with the exact density."""
    log_c = -(nu / 2) * math.log(2) - math.lgamma(nu / 2)

    def density(q):
        return math.exp(log_c + (nu / 2 - 1) * math.log(q) - q / 2)

    top = nu + 60 * math.sqrt(2 * nu) + 200
    # Near 0 the density behaves like q^(nu/2 - 1): integrate [1e-30, 1] on a log grid, then [1, top] on equal pieces.
    total = 0.0
    edges = list(np.geomspace(1e-30, 1.0, 300)) + list(np.linspace(1.0, top, 601)[1:])
    for lo, hi in zip(edges[:-1], edges[1:]):
        mid, half = (lo + hi) / 2, (hi - lo) / 2
        for x, w in zip(GL_X, GL_W):
            q = mid + half * x
            total += w * half * density(q) * g(q)
    return total


def cdf(st, tau):
    d, f, s_hat, nu, root_v = st["d"], st["floor"], st["sigmaHat"], st["nu"], math.sqrt(st["v"])

    def g(q):
        sigma = s_hat * math.sqrt(nu / q)
        w = max(0.5 * sigma, f)
        return normal_cdf((tau * w - d) / (sigma * root_v))

    return float(chi2_expectation(nu, g) / chi2_expectation(nu, lambda q: 1.0))


def positions(st, previous):
    thresholds = {"daily": (-1.0, 1.0), "within": (-1.1, 1.1), "below": (-0.9, 1.1), "above": (-1.1, 0.9)}[previous]
    lo, hi = cdf(st, thresholds[0]), cdf(st, thresholds[1])
    if previous == "daily" or previous == "within":
        return lo, hi - lo, 1 - hi
    if previous == "below":
        # U < -0.9 stays below; -0.9 <= U <= 1.1 goes within; U > 1.1 goes above.
        return lo, hi - lo, 1 - hi
    # from above: U < -1.1 goes below; -1.1 <= U <= 0.9 within; U > 0.9 stays above.
    return lo, hi - lo, 1 - hi


def main():
    for name, fx in FIXTURES.items():
        st = statistics(fx)
        print(f"Fixture {name}: t={fx['t']} L={fx['L']} floor={fx['floor']}")
        for key in ("n7", "nb", "shared", "pairs", "weekMean", "baselineMean", "s", "phi", "v", "weekEff", "baseEff", "nu",
                    "sigmaHat", "d"):
            print(f"   {key} = {st[key]!r}")
        for tau in (-1.1, -1.0, -0.9, 0.0, 0.9, 1.0, 1.1):
            print(f"   P(U <= {tau:+.1f}) = {cdf(st, tau)!r}")
        for previous in ("daily", "within", "below", "above"):
            below, within, above = (float(x) for x in positions(st, previous))
            print(f"   {previous:>6}: below {below!r}  within {within!r}  above {above!r}")


if __name__ == "__main__":
    main()
