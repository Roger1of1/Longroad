# Drawn frames: the generation operator's phase 0 (26 November 2026, Seattle)

The operator session for the figure's drawn frames (Roger's direction of 26 November 2026, `docs/progress.md`, "Drawn
frames for the two older bodies and the run"). Phase 0 is connect and unblock only: **nothing was paid for**. Every call
below is a free read (`GET`); no prediction was created. Times are Seattle (PST); tools spoke UTC.

## 1. The Replicate key

- Asked for with the secure credential form for `api.replicate.com` (bearer). Saved on the cloud environment "Longroad";
  the network proxy adds it to requests to that host. The session never saw the value; commands set
  `REPLICATE_API_TOKEN=r8_dummy`.
- Not known to this session: whether the key entered is a new one, and whether the key pasted into the lead's chat on
  26 November has been revoked. Roger was asked to do both.

## 2. The models (free `GET /v1/models/OWNER/NAME`, 26 November 2026 evening)

| Model | Latest version | Same as `lib/models.json`? |
| --- | --- | --- |
| `google/veo-3.1` | `2a3e73bb959fcfa3500e33a287ca93aa70b2ca1f6b57b32d8f62d649cf569a3a` (created 2026-11-18 02:34 UTC) | **no**: recorded `9c6ca0c2…` (2026-03-25) |
| `bytedance/seedance-2.0` | `e0b34a0c…` | yes |
| `bytedance/seedance-2.5` | `859db97a…` | yes |
| `kwaivgi/kling-v2.5-turbo-pro` | `929c6b4f…` | yes |
| `bytedance/seedream-5-pro` | `dca1bd47…` | yes |

Veo 3.1's new version: its input schema matches the old one field for field (prompt; `image` first frame; `last_frame`;
`reference_images` 1-3, 8-second clips only, `last_frame` ignored with them; `duration` 4, 6 or 8, default 8; `resolution`
720p or 1080p, default 1080p; `aspect_ratio` 16:9 or 9:16; `negative_prompt`; `seed`; `generate_audio`, default on). Only
the schema's encoding changed (enums moved to shared components). Whether the model behind it changed is not shown by the
API. `lib/models.json` is not changed: a paid Veo call stops at the version check until the lead decides on
`--accept-version 2a3e73bb…` (README: compare a sample first).

Input fields that matter, per model (from each latest version's schema):

- **Seedance 2.0:** `image` (first frame), `last_frame_image` (needs `image`), `reference_images` up to 9 (not with
  first/last frames), `reference_videos` up to 3, `duration` -1 or 1-15 s (default 5), `resolution` 480p, 720p, 1080p, 4k
  (default 720p), `aspect_ratio` 16:9, 4:3, 1:1, 3:4, 9:16, 21:9, 9:21, adaptive, `seed`, `generate_audio` (default on).
  No negative prompt, no watermark switch.
- **Seedance 2.5:** as 2.0, but `reference_images` up to 30, `duration` -1 or 1-30 s, `resolution` 480p or 720p only,
  `aspect_ratio` without 9:21 (first/last-frame mode requires a set value, see the schema), `watermark` (default off),
  `output_format` mp4 or mov, `generate_audio` (default on). No negative prompt.
- **Kling 2.5 Turbo Pro:** `start_image`, `end_image`, `duration` 5 or 10, `aspect_ratio` 16:9, 9:16, 1:1 (ignored with a
  start image), `negative_prompt`. `seed`, `resolution`, `cfg_scale` and others are kept but unused.
- **Seedream 5 Pro:** `image_input` 1-10 references, `size` 1K, 1.5K, 2K, auto (default 2K), `aspect_ratio`
  (default match_input_image), `output_format` png or jpeg, `layer_decomposition`.

Prices: the API returns none; each model page on `replicate.com` carries them (read 26 November 2026). They match
`lib/models.json`:

| Model | Price on the model page |
| --- | --- |
| Veo 3.1 | $0.20 a second of video without audio, $0.40 with audio |
| Seedance 2.0 | 720p $0.18 a second (no video input), $0.22 with video input; 480p $0.08 / $0.10; 1080p $0.45 / $0.55; 4k $1 / $1.25 |
| Seedance 2.5 | 720p $0.2312 a second (no video input), $0.9676 with video input; 480p $0.1028 / $0.4304 |
| Kling 2.5 Turbo Pro | $0.07 a second |
| Seedream 5 Pro | $0.045 an image at 1K, $0.09 at 2K |

Audio doubles Veo's price and is on by default: every request must keep `generate_audio: false` (the November requests do).

## 3. Where outputs are served from

The models' example predictions give output URLs on `replicate.delivery` (`https://replicate.delivery/xezq/…`), with a
stream URL on `stream.replicate.com`. `replicate.delivery` was blocked by the environment's network; it was added on 26
November 2026 (with `replicate.com`, `policies.google.com`, `docs.byteplus.com` for the terms) and a public example file
then downloaded (HTTP 200). The scripts download from the `output` URL, so `stream.replicate.com` is not needed.

## 4. The terms

Read on 26 November 2026 and written into `Widget/DrawnFigure/PROVENANCE.md`, "The services' terms" (quoted clauses, dates,
links) and "To decide", item 2. In short, not legal advice:

- **Replicate** (Terms of Service, last update 1 April 2026): the customer owns inputs and outputs and may use outputs
  "for commercial purposes such as sale or publication, subject to any Third Party Terms"; its Additional Terms list no
  terms for Google, ByteDance or Kuaishou, and their model pages link no licence. Replicate's licence over uploads is
  limited to providing the service (no training of its own models). API predictions' inputs, outputs and logs are deleted
  **after one hour** by default.
- **Google** (Generative AI Prohibited Use Policy, last modified 17 December 2024): no infringing others' rights; no passing
  generated content off as solely human-made "in order to deceive". Veo marks every video with SynthID (model page).
  Google's own API terms were not read: `ai.google.dev` is not allowed, and nothing says they reach a Replicate customer.
- **BytePlus** (General Terms for AI Services; Service Specific Terms): BytePlus does not claim the outputs; no training on
  customer data without opt-in; the user must follow labelling laws for AI content. These are terms for BytePlus's own
  customers (here Replicate); whether they bind Longroad is for the legal review.
- **Kling**: no terms on Replicate; Kling's own not read (no shipped frame uses it).

## 5. The kit from a clean checkout

- A fresh clone of this branch; Python 3.13.18; a venv outside the repository with `requirements.txt`: numpy 2.5.5,
  opencv-python-headless 5.1.0.95, pillow 13.0.0, scipy 1.18.1, all as pinned. ffmpeg and ffprobe are on the PATH.
- `replicate/img.py --dry-run replicate/specs/standing.json` with `REPLICATE_API_TOKEN=r8_dummy`: printed the request
  (model, recorded version, prompt, the two images by name and SHA-256, size 2K, ratio 1:1, PNG), exit 0, no network call
  (the dry run returns before the version check and the POST), `generations.jsonl` unchanged.
- The inputs were **placeholders** (two 64 x 64 blue JPEGs under the recorded names), so the SHA-256 in that print are not
  November's. No request can be dry-run with its real inputs from a clean checkout: every lane's prep starts from the 2K
  mattes in `bake/matte/` (`loops/tools/prep.py` stops: "a prep input is missing: bake/matte/standing.png"), and those are
  on Roger's T7 ("Longroad 生成素材 (generation sources)/2026-11", PROVENANCE.md, "To decide", item 4), not in the
  repository or this container.

## Blocked or open

1. **Veo 3.1 has a new version** (`2a3e73bb…`, 18 November 2026). Every Veo request stops at the version check until the
   lead decides to pass `--accept-version 2a3e73bb959fcfa3500e33a287ca93aa70b2ca1f6b57b32d8f62d649cf569a3a` and record it in
   `lib/models.json` (the input schema is the same; whether the model is, the API does not say; README suggests a sample).
2. **The source files** (mattes, her parts as composed, prepped inputs) must come from the T7 into a work folder here
   before any real request, dry run or paid. The new bodies (the grown-up, the older man) also need their own key stills,
   which do not exist yet.
3. **The key:** whether the key in the form is newly made, and whether the key pasted into the lead's chat is revoked, is
   Roger's to confirm.
4. Open before a paid run (unchanged from progress.md): the illustrator's written consent, the legal review of the terms
   above, the widget's room, and a stated budget from Roger.

## 6. Batch 1, on Roger's own go (26 November 2026, evening, Seattle)

Roger, in this session: "我现在账户里还有40多块钱，你可以花", quality first, save where possible; and the older bodies' walks
and the run need real movement detail. The lead was told before the first paid call. Spent **$8.18 of $40**, 13 generations:
the grown-up's walk, stand, seat and run; the older man's walk, stand and seat; the child's run. What was kept and why:
`tools/widget-bake/generation/ages/NOTES.md`; clips, inputs, ledger and loops: `ages/out/`. Veo 3.1's new version was
accepted (`lib/models.json`). Nothing is baked or wired into the app.

## State

- Done: round 7, the older man's walk with **his own head** (loop **old-walk5-3s**): round 5's head turned level and laid
  unscaled on pose A's body (re-prepped at his own size), the clothes graded to old-stand3, one clip; his face holds in
  every frame, the top of his head 571-582 px over the ground (stand 575), head turn -1.0 to +1.0 degrees, two blinks
  mended. Roger's word on the face (28 November, about 00:05: not so weathered): the one cheek stroke that turned into a
  fold beside the mouth is painted out and his head laid rigidly in every frame: no line by the mouth in any frame, a
  mild face. `ages/NOTES.md`, "Round 7" and "Roger on the older man's face".
- Short of the target: the visible hair reads 9.2 to 10.5 % under old-stand3 (asked: 5 %). His head itself is his own
  size (5,623 px alone, -3.6 %); the standing collar covers the back of his hair when the head is turned up.
- Spent: **$22.07** of Roger's $40, the sum of `ages/out/ledger.md` (48 rows), computed. This round $0.89 of its $2.00. No
  paid call is running.
- Waiting for: the lead's review and Roger's look (page https://claude.ai/artifact/67S2A1DHCDPBaSJVDgqFpp). Nothing is
  baked or handed to the work branch before both.
