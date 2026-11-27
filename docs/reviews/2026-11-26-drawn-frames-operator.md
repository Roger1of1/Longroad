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

Prices: the API returns none. See section 4 for what the model pages say.

## 3. Where outputs are served from

The models' example predictions give output URLs on `replicate.delivery` (`https://replicate.delivery/xezq/…`), with a
stream URL on `stream.replicate.com`. `replicate.delivery` was blocked by the environment's network; it was added on 26
November 2026 (with `replicate.com`, `policies.google.com`, `docs.byteplus.com` for the terms) and a public example file
then downloaded (HTTP 200). The scripts download from the `output` URL, so `stream.replicate.com` is not needed.

## State

- Done: key saved; free model reads; output host reachable.
- Next: read and record the terms (section 4, PROVENANCE.md); the kit from a clean venv and one `--dry-run`; report.
- Paid calls: none. None until the lead names a batch and a budget.
