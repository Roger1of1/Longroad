# Ledger: sequences lane (budget $20, raised to $40 by the coordinator on 19 Nov 2026)

| Date (UTC) | Clip | Model | Prediction | Status | Seconds | Cost |
| --- | --- | --- | --- | --- | --- | --- |
| 2026-11-19 09:32 | stop-v1 | google/veo-3.1 | 0bsc1vphx9rmt0d1ycjvrc771c | succeeded | 4 | $0.80 |
| 2026-11-19 09:33 | stretch-v1 | google/veo-3.1 | bm90thcz89rmw0d1yckbf4defc | succeeded | 4 | $0.80 |
| 2026-11-19 09:34 | start-v1 | google/veo-3.1 | mabtkr6awsrmr0d1yckr01mtmw | succeeded | 4 | $0.80 |
| 2026-11-19 09:35 | yawn-v1 | google/veo-3.1 | 08nm2cn7esrmw0d1ycma7bq32r | succeeded | 6 | $1.20 |
| 2026-11-19 09:38 | stop-v2 | google/veo-3.1 | jtfdp1983hrmt0d1ycnrcy0vtr | succeeded | 4 | $0.80 |
| 2026-11-19 09:44 | yawn-v2 | google/veo-3.1 | cnbzj3aqrnrmt0d1ycr84vwv7r | succeeded | 6 | $1.20 |
| 2026-11-19 10:02 | seated-v1 | google/veo-3.1 | 6326n8mbv5rmw0d1yd0rkh57hw | failed | 0 | $0.00 |
| 2026-11-19 10:03 | stretch-v2 | google/veo-3.1 | 8p6gx8z2yxrmr0d1yd0t6m1j18 | succeeded | 4 | $0.80 |
| 2026-11-19 10:03 | seated-v2 | google/veo-3.1 | ajjzeb9rdxrmw0d1yd18xdvvz8 | succeeded | 6 | $1.20 |

**Total: $7.60 of $40** (budget $20, raised to $40 by the coordinator during the run after Roger topped up Replicate). Eight Veo 3.1
clips at $0.20/s, 38 s in all (stop-v1, stretch-v1, start-v1, stop-v2, stretch-v2 at 4 s; yawn-v1, yawn-v2, seated-v2 at 6 s); seated-v1
failed at Replicate (E6802) and was not billed. Two earlier seated-v1 requests (between 09:45 and 10:00) were refused with 402 "insufficient
credit" (the top-up had not reached the API yet) and never ran. Delivered from: stop-v2, stretch-v1, start-v1 (A), yawn-v2 (B),
seated-v2 (C). Rejected: stop-v1, yawn-v1, stretch-v2.
