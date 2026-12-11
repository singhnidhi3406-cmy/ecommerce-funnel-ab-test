"""Two-proportion sample size per group. Baseline comes from the SQL funnel (42,122 / 392,941).
n = (z_a * sqrt(2*pbar*qbar) + z_b * sqrt(p1*q1 + p2*q2))^2 / (p2 - p1)^2
Assumption: relative uplifts of 3%, 5%, 10% (see README)."""
from math import sqrt, ceil
from statistics import NormalDist

ALPHA, POWER = 0.05, 0.80
p1 = 0.1072                       # session view-to-cart baseline (rounded)
z_a = NormalDist().inv_cdf(1 - ALPHA / 2)
z_b = NormalDist().inv_cdf(POWER)
daily_view_sessions = 392941 / 19  # sample traffic over the 19-day window

for rel in (0.03, 0.05, 0.10):
    p2 = p1 * (1 + rel)
    pbar = (p1 + p2) / 2
    n = (z_a * sqrt(2 * pbar * (1 - pbar)) + z_b * sqrt(p1 * (1 - p1) + p2 * (1 - p2))) ** 2 / (p2 - p1) ** 2
    n = ceil(n)
    per_group_per_day = daily_view_sessions / 2
    print(f"uplift {rel:.0%}: p2={p2:.5f}, n per group={n:,}, days at sample traffic={n/per_group_per_day:.1f}")
