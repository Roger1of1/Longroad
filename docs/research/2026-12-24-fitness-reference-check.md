# The fitness reference for body age, checked against the paper

24 December 2026 (Seattle). For AgeEngine 3.8.0 (docs/plans/2026-12-24-clear-first-minute.md, section 4): body age will compare a person's
cardio fitness with the FRIEND treadmill medians instead of the HUNT means.

## The table

Kaminsky LA, Arena R, Myers J. Reference Standards for Cardiorespiratory Fitness Measured With Cardiopulmonary Exercise Testing: Data From
the Fitness Registry and the Importance of Exercise National Database. Mayo Clin Proc 2015;90(11):1515-1523.
doi 10.1016/j.mayocp.2015.07.026, PMID 26455884, PMC4919021. Table 3, treadmill tests with measured VO2max, 50th percentile, in mL/kg/min.

| Age group | 20-29 | 30-39 | 40-49 | 50-59 | 60-69 | 70-79 |
|---|---|---|---|---|---|---|
| Men | 48.0 | 42.4 | 37.8 | 32.6 | 28.2 | 24.4 |
| Women | 37.6 | 30.2 | 26.7 | 23.4 | 20.0 | 18.3 |

For orientation, the same paper's means and spreads (Table 2): men 47.6±11.3, 43.0±9.9, 38.8±9.6, 33.8±9.1, 29.4±7.9, 25.8±7.1; women 37.6±10.2,
30.9±8.0, 27.9±7.7, 24.2±6.1, 20.7±5.0, 18.3±3.6. Its Table 4 sets them beside HUNT (Loe and colleagues, reference 19 there): HUNT's people are 6 to
10 mL/kg/min fitter at every age, which is why a typical wearer in the US reads about two years older on today's formula.

## How it was checked

The author manuscript in the National Library of Medicine's open data (`pmc-oa-opendata`, `PMC4919021.1`) was read twice by script on 24 December
2026: once from the XML's table cells, once from the plain-text copy. The two readings agree with each other and with the twelve numbers above.
The files' MD5 sums are the ones the library's own record gives: text `a59d2660ea12b815707c4be34cf22544`, XML `ae8d503ac2e214c235fb3b32c0c0e2da`.

## Two more sources read in full the same day

- **No discount by age.** Spiegelhalter D. How old are you, really? BMC Med Inform Decis Mak 2016;16:104 (PMC4974726): under proportional hazards and a
  hazard that grows exponentially with age, "the shift in effective age should be approximately independent of chronological age". The factor
  s(age) in today's formula (1.0 to 0.7) turns a difference in age into years of life left; it does not belong in an age.
- **How far the watch is off.** Lambe and colleagues, PLoS ONE 2025;20(5):e0323741 (PMC12080799): 30 people, 21 of them of superior or excellent fitness by
  FRIEND; the watch read 6.07 mL/kg/min low (SD 6.22). Caserman and colleagues 2024 (PMC11325102): 4.51 low overall (SD 7.82); 3.80 high for people of
  poor fitness, 3.37 low for good, 12.00 low for excellent. The watch pulls everyone toward the middle. No correction is added for it: Apple applies
  the same registry to the same reading, and an offset in the person's favour would flatter.
