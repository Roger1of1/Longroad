"""Two short tables about AgeEngine 3.8.0 for the person who decides on it: how often the number falls on the real age, and what everyday
people read, today's formula (3.7) beside 3.8.0.

The people are simulate.py's, made up: fitness spread as in the FRIEND registry, read by a watch with the error the validation studies
found. The first table reads the same people as the last block of watch_error.py (the preregistration's section 5) in finer classes. In
the second, "how fit" is a place among people of the same age and sex: a fifth of them are less fit than "not fit" and a fifth fitter than
"fit"; sleeping heart rate, sleep regularity and walking speed are what goes with that fitness on average.

Usage: python3 tools/age-sim/everyday.py (numpy; about 2 s).
"""
import contextlib
import io
import pathlib

src = (pathlib.Path(__file__).parent / 'simulate.py').read_text().split("runs=[")[0].replace("N=200_000", "N=60_000")
g = {}
with contextlib.redirect_stdout(io.StringIO()):
    exec(src, g)
np, A, L, FR, FSD, HUNT, SPD = (g[k] for k in ('np', 'A', 'L', 'FR', 'FSD', 'HUNT', 'SPD'))
N = 60_000


def rounded(years):
    """The whole number shown: half away from zero, as IntegerLag rounds."""
    return np.trunc(years + np.copysign(.5, years))


def both(age, sex, vo2, hr, speed, regularity):
    """The number shown by today's formula and by 3.8.0 for one age."""
    at = lambda table: float(np.interp(age, A, table[sex]))
    return tuple(rounded(g['delta'](age, sex, vo2, hr, speed, regularity, at(table), f)) for table, f in ((HUNT, g['OLD']), (FR, g['NEW'])))


# 1. How often the number falls on the real age.
rng = np.random.default_rng(38)
today, new = [], []
for sex in 'MF':
    for i, age in enumerate(A):
        z = rng.standard_normal((N, 4)) @ L.T
        true = np.clip(FR[sex][i] + FSD[sex][i] * z[:, 0], 12, 85)
        watch = .66 * true + 10.3 + rng.normal(0, 4.5, N)
        t, n = both(age, sex, watch, (56 if sex == 'M' else 59) - 7 * z[:, 1], SPD[i] + .18 * z[:, 2], g['sri'](z[:, 3]))
        today.append(t)
        new.append(n)
today, new = np.concatenate(today), np.concatenate(new)
print('| The number shown is | Today (3.7) | 3.8.0 |\n|---|---|---|')
for words, test in (
    ('exactly the real age', lambda r: r == 0), ('1 year off', lambda r: abs(r) == 1), ('2 to 4 years off', lambda r: (abs(r) >= 2) & (abs(r) <= 4)),
    ('5 years off or more', lambda r: abs(r) >= 5), ('of these, older', lambda r: r >= 5), ('of these, younger', lambda r: r <= -5),
):
    print(f'| {words} | {np.mean(test(today)):.0%} | {np.mean(test(new)):.0%} |')

# 2. Everyday people.
print('\n| | not fit | in the middle | fit |\n|---|---|---|---|')
FIFTH = .8416212335729143  # the normal quantile of 0.8
for age, sex in ((30, 'M'), (30, 'F'), (45, 'M'), (45, 'F'), (60, 'M'), (60, 'F')):
    cells = []
    for place in (-FIFTH, 0, FIFTH):
        fitness, heart, speed, regularity = place * g['R'][0]
        true = np.interp(age, A, FR[sex]) + np.interp(age, A, FSD[sex]) * fitness
        vo2, hr = .66 * true + 10.3, (56 if sex == 'M' else 59) - 7 * heart
        t, n = both(age, sex, vo2, hr, np.interp(age, A, SPD) + .18 * speed, float(g['sri'](np.array([regularity]))[0]))
        cells.append(f'{age + int(t)} → **{age + int(n)}** (VO₂ max {vo2:.0f}, {hr:.0f} bpm)')
    print(f"| {'man' if sex == 'M' else 'woman'} of {age} | " + ' | '.join(cells) + ' |')
