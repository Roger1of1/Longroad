# What the first outfit's frames cost (16-19 November 2026)

Every paid generation, from `generations.jsonl` (one line each, reconstructed on 20 November 2026 from the scratch folder's
requests, results, logs and the lane ledgers; the Dreamina presses from `ops/out/log.md` on `claude/v3-frames-ops`). The
lane ledgers beside the lanes (`loops/ledger.md`, `loops2/ledger.md`, `sequences/ledger.md`) are the lanes' own records;
the 17 November stills lane kept none, so its lines here are new.

**All dollar amounts are estimates**, the lanes' per-second or per-image figures times the seconds or images made, not
Replicate's bill. Veo 3.1 $0.20/s, Seedance 2.0 $0.18/s and Kling 2.5 Turbo Pro $0.07/s are the figures the lanes were given;
Seedance 2.5 $0.2312/s (720p) and Seedream 5 Pro $0.09 an image (2K) come from web search results quoting Replicate's model
pages, not from Replicate itself (replicate.com was not reachable from this session; `lib/models.json`). The real amounts
are on Replicate's billing page (Dashboard, Billing, usage by prediction): **Roger to read them**, as no one may call the API
for it here. Failed and refused requests were not billed.

| Day | Lane | Service and model | Requests | Made | Kept | Estimate |
| --- | --- | --- | --- | --- | --- | --- |
| 16 Nov | key poses (operator) | Dreamina web, Seedream 5.0 Pro | 13 presses (+2 that hung, not sent) | 26 images at 2K | 3 in the shipped chain (K01, K03, K05); 9 passed review | 312 credits of Roger's Basic plan (12 an image); no dollar figure |
| 16 Nov | key poses (operator) | Dreamina web, Seedance 2.0 Fast | 1 | 0 (refused by risk control) | - | 0 credits |
| 17 Nov | stills | Replicate, Kling 2.5 Turbo Pro | 1 | 5 s | 0 (four-model comparison) | $0.35 |
| 17 Nov | stills | Replicate, Seedance 2.5 | 1 | 4 s | 0 (comparison) | $0.92 |
| 17 Nov | stills | Replicate, Seedance 2.0 | 3 | 12 s | 1 (s20-sit: the seated frame) | $2.16 |
| 17 Nov | stills | Replicate, Veo 3.1 | 1 | 4 s | 1 (the knees frame) | $0.80 |
| 17 Nov | stills | Replicate, Seedream 5 Pro | 7 | 7 images | 5 (the five AI-made stills) | $0.63 |
| 18 Nov | loops | Replicate, Seedance 2.0 | 3 | 14 s | 0 | $2.52 |
| 18 Nov | loops | Replicate, Kling 2.5 Turbo Pro | 1 | 5 s | 0 | $0.35 |
| 18 Nov | loops | Replicate, Veo 3.1 | 5 | 20 s | 2 (walk-v2, stand-v2) | $4.00 |
| 18 Nov | loops2 | Replicate, Veo 3.1 | 5 | 20 s | 4 | $4.00 |
| 19 Nov | sequences | Replicate, Veo 3.1 | 9 (+2 refused, 402) | 38 s (1 failed, E6802) | 4 shipped, 1 for sequence C (not shipped) | $7.60 |
| **All** | | **Replicate** | **36** | **122 s of video, 7 images** | **18** | **$23.33** |

The first outfit, everything included (failed, rejected and comparison runs): about **$23.33 on Replicate** (estimate; half of it,
$11.57, on the 18 clips and images that were kept) and **312 Dreamina credits**. The lanes' budgets added up to $72 ($20 + $12 + $40;
17 November had none), so the outfit stayed well inside Roger's ceiling ("100美元以下都没关系", 16 November 2026, `docs/working-with-roger.md`).

**A new outfit, estimated** (the November method, model choice already made, Dreamina replaced by Seedream on Replicate for
the key poses because of its terms; PROVENANCE.md, "Rights"):

| Step | Generations (at November's retry rate) | Estimate |
| --- | --- | --- |
| key poses (Seedream 5 Pro, 2K) | about 13 images for 3 kept | $1.17 |
| the five stills (Seedream 5 Pro) | about 7 images | $0.63 |
| the knees and seated frames (Veo 3.1, Seedance 2.0) | 2 clips of 4 s | $1.52 |
| the six loops (Veo 3.1, 4 s each) | about 8 clips for 6 kept | $6.40 |
| sequences A and B (Veo 3.1) | about 7 clips (4 s and 6 s) | $6.40 |
| **Total** | about 37 | **about $16, say $15-25** |

Unknowns that could change it: the models' prices by then, more retries for a harder outfit, and longer sequences.
