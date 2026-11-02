#!/usr/bin/env python3
"""
Independent reference values for the EV-3 scoring harness (`Sources/ForecastScoring`); `Tests/ForecastScoringTests` pins the
numbers this script prints. Nothing here reuses the Swift formulas:

1. CRPS by numerical integration of its definition, CRPS(F, y) = ∫_{−∞}^{y} F(x)² dx + ∫_{y}^{∞} (1 − F(x))² dx, with the
   closed-form CDFs of the t distribution for ν = 2…5 (elementary for integer ν) and of the normal (erfc). Each half-line is mapped
   to (0, 1) by x = y ∓ u/(1 − u) and integrated with 20-point Gauss–Legendre on 2,000 equal pieces. The Swift code evaluates the
   scoringRules closed form instead (Jordan, Krüger & Lerch 2019); the two agree to about 1e-14.
2. For ν = 2 the CRPS has an elementary form, from the kernel representation CRPS = E|T − y| − ½E|T − T′| (Gneiting & Raftery
   2007): with density f₂(x) = (2 + x²)^(−3/2), E|T − y| = √(2 + y²) and E|T − T′| = ∫ (2 + y²)^(−1) dy = π/√2, so
   CRPS(t₂, y) = √(2 + y²) − π/(2√2).
3. Log scores and PIT values from the elementary densities and CDFs (t₂, t₃, normal), and the t₂ quantile
   t_p = (2p − 1)/√(2p(1 − p)).
4. A CORP example in exact rationals, with the isotonic fit found by brute force over all contiguous partitions (not by
   pool-adjacent-violators): the fit is the partition with nondecreasing block means and the least squared error.
5. Weigel et al. (2007): the exact expected RPS of a random M-member ensemble drawn from a climatology, by enumerating every
   ensemble and outcome in exact rationals, against ⟨RPS_Cl⟩ + D with D = (1/M) Σ Pₖ(1 − Pₖ).

Usage: python3 tools/forecast_scoring_reference.py
"""
import itertools
import math
from fractions import Fraction

import numpy as np


def t_cdf(nu, x):
    if nu == 2:
        return 0.5 + x / (2 * math.sqrt(2 + x * x))
    if nu == 3:
        return 0.5 + (x / (math.sqrt(3) * (1 + x * x / 3)) + math.atan(x / math.sqrt(3))) / math.pi
    if nu == 4:
        s = 1 + x * x / 4
        return 0.5 + 0.375 * x / math.sqrt(s) * (1 - x * x / (12 * s))
    if nu == 5:
        s = 1 + x * x / 5
        return 0.5 + (x / (math.sqrt(5) * s) * (1 + 2 / (3 * s)) + math.atan(x / math.sqrt(5))) / math.pi
    raise ValueError(nu)


def normal_cdf(x):
    return 0.5 * math.erfc(-x / math.sqrt(2))


NODES, WEIGHTS = np.polynomial.legendre.leggauss(20)


def integrate_unit(f, pieces=2000):
    total = 0.0
    edges = np.linspace(0.0, 1.0, pieces + 1)
    for a, b in zip(edges[:-1], edges[1:]):
        mid, half = (a + b) / 2, (b - a) / 2
        for t, w in zip(NODES, WEIGHTS):
            total += w * half * f(mid + half * t)
    return total


def crps_numeric(cdf, y):
    left = integrate_unit(lambda u: cdf(y - u / (1 - u)) ** 2 / (1 - u) ** 2)
    right = integrate_unit(lambda u: (1 - cdf(y + u / (1 - u))) ** 2 / (1 - u) ** 2)
    return float(left + right)


def rps(probabilities, observed):
    total, cumulative = Fraction(0), Fraction(0)
    for k in range(len(probabilities) - 1):
        cumulative += probabilities[k]
        total += (cumulative - (1 if observed <= k else 0)) ** 2
    return total


def compositions(total, parts):
    if parts == 1:
        yield (total,)
        return
    for first in range(total + 1):
        for rest in compositions(total - first, parts - 1):
            yield (first,) + rest


def main():
    print("1. Standard t CRPS by numerical integration (z: value)")
    for nu, points in ((2, (0.0, 0.5, 1.0)), (3, (0.0, 1.0)), (4, (-1.5,)), (5, (3.0,))):
        for z in points:
            print(f"   t{nu}  z={z:+.1f}  {crps_numeric(lambda x: t_cdf(nu, x), z)!r}")
    for z in (0.0, 1.0, -1.5):
        print(f"   normal z={z:+.1f}  {crps_numeric(normal_cdf, z)!r}")

    print("2. t2 elementary CRPS sqrt(2 + z^2) - pi/(2 sqrt 2)")
    for z in (0.0, 1.0):
        print(f"   z={z:+.1f}  {math.sqrt(2 + z * z) - math.pi / (2 * math.sqrt(2))!r}")

    print("3. Log scores, PIT values, the t2 quantile")
    print(f"   t2 logS(z=1) = 1.5 ln 3 = {1.5 * math.log(3)!r}")
    print(f"   t3 logS(z=0) = ln(pi sqrt3 / 2) = {math.log(math.pi * math.sqrt(3) / 2)!r}")
    print(f"   t3 logS(z=1, sigma=2) = ln 2 + ln(pi sqrt3 / 2) + 2 ln(4/3) = "
          f"{math.log(2) + math.log(math.pi * math.sqrt(3) / 2) + 2 * math.log(4 / 3)!r}")
    print(f"   normal logS(z=1) = 0.5 ln(2 pi) + 0.5 = {0.5 * math.log(2 * math.pi) + 0.5!r}")
    print(f"   t2 PIT(z=1) = {t_cdf(2, 1.0)!r}; t3 PIT(z=1) = {t_cdf(3, 1.0)!r}; t3 PIT(z=-2) = {t_cdf(3, -2.0)!r}")
    print(f"   normal PIT(z=1) = {normal_cdf(1.0)!r}")
    p = 0.9
    print(f"   t2 quantile(0.9) = {(2 * p - 1) / math.sqrt(2 * p * (1 - p))!r}")

    print("4. CORP example: forecasts 0.1, 0.3, 0.3, 0.6, 0.8; outcomes 0, 1, 0, 0, 1")
    forecasts = [Fraction(1, 10), Fraction(3, 10), Fraction(3, 10), Fraction(6, 10), Fraction(8, 10)]
    outcomes = [0, 1, 0, 0, 1]
    values = sorted(set(forecasts))
    groups = [(sum(1 for f in forecasts if f == v), sum(o for f, o in zip(forecasts, outcomes) if f == v)) for v in values]
    best = None
    for cuts in itertools.product((False, True), repeat=len(groups) - 1):
        blocks, current = [], [groups[0]]
        for cut, group in zip(cuts, groups[1:]):
            if cut:
                blocks.append(current)
                current = [group]
            else:
                current.append(group)
        blocks.append(current)
        means = [Fraction(sum(e for _, e in b), sum(c for c, _ in b)) for b in blocks]
        if any(a > b for a, b in zip(means, means[1:])):
            continue
        sse = sum(sum(e for _, e in b) * (1 - m) ** 2 + (sum(c for c, _ in b) - sum(e for _, e in b)) * m ** 2
                  for b, m in zip(blocks, means))
        if best is None or sse < best[0]:
            best = (sse, blocks, means)
    n = len(forecasts)
    mean_score = sum((f - o) ** 2 for f, o in zip(forecasts, outcomes)) / n
    calibrated = best[0] / n
    rate = Fraction(sum(outcomes), n)
    uncertainty = rate * (1 - rate)
    print(f"   blocks (count, events) {[[g for g in b] for b in best[1]]}, rates {[str(m) for m in best[2]]}")
    print(f"   S = {mean_score}, S_C = {calibrated}, UNC = {uncertainty}, "
          f"MCB = {mean_score - calibrated}, DSC = {uncertainty - calibrated}")

    print("5. Weigel et al. 2007: expected RPS of a random M-member ensemble = <RPS_Cl> + D")
    for climatology in ((Fraction(1, 5), Fraction(1, 2), Fraction(3, 10)),
                        (Fraction(1, 10), Fraction(1, 5), Fraction(2, 5), Fraction(1, 5), Fraction(1, 10))):
        k = len(climatology)
        cumulative = [sum(climatology[: j + 1]) for j in range(k - 1)]
        climatology_score = sum(q * rps(climatology, o) for o, q in enumerate(climatology))
        for members in range(1, 5):
            expected = Fraction(0)
            for counts in compositions(members, k):
                weight = Fraction(math.factorial(members))
                for c, q in zip(counts, climatology):
                    weight *= q ** c / math.factorial(c)
                forecast = [Fraction(c, members) for c in counts]
                expected += weight * sum(q * rps(forecast, o) for o, q in enumerate(climatology))
            d = sum(p * (1 - p) for p in cumulative) / members
            print(f"   K={k} M={members}: E[RPS_ens] = {expected}, <RPS_Cl> + D = {climatology_score + d}, D = {d}")


if __name__ == "__main__":
    main()
