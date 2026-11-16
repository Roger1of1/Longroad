# Dreamina's official CLI (inbox 05): what was found, 16 November 2026, 17:45-18:10 UTC

Status: **installed and signed in; nothing generated.** The first run of the installer was refused by this session's own
permission check; Roger allowed it in chat ("允许", about 17:48 UTC). Installed `dreamina-canvas` **1.3.0** (commit
75e0270c, built 2026-11-05, edition "public", distribution "global") at `~/.local/bin/dreamina-canvas`, Skill at
`~/.agents/skills/dreamina-canvas-cli/`. Sign-in: `auth login --non-interactive` returned a device challenge
(`https://dreamina.capcut.com/ai-tool/cli-auth-os?agent_role=claude_code&cli_name=canvas_cli&user_code=...`, valid ten
minutes); Roger confirmed it in his browser; `auth wait --device-code ...` returned `logged_in` at 17:56 UTC, sign-in valid
until 2027-01-15, stored in a local file. This desk did not open the web page in a browser.

## Account (from `auth account`, read only)

- Credits available: **1503** (all expiring 2026-12-14). Membership: `isVip: true`, `vipLevel: "standard"`, from
  2026-11-14 to 2026-12-14. (The web page's menu called it "Basic".)

## The pages (read with curl, no browser)

- `https://dreamina.capcut.com/tools/dreamina-cli` ("Dreamina CLI: Automate Image and Video Creation with AI Agents"):
  "Dreamina CLI is a local command-line tool for agents and automated workflows. It lets you access Dreamina's image and
  video generation capabilities from a terminal or Agent environment." Install: "visit the official installation page
  https://dreamina.capcut.com/ai-tool/install and follow the setup instructions." Credits: "Dreamina CLI generation tasks
  consume account benefits or credits. The credit usage follows the same generation standards as the equivalent Agent
  capabilities on the Dreamina web version." Results: "save the returned submit_id. You can check its status with
  dreamina query_result --submit_id=your_submit_id ... You can also use --download_di[r] ...". Skill file:
  "~/.dreamina_cli/dreamina/SKILL.md". Batch: "1–10 image variations ... generate_num".
- `https://dreamina.capcut.com/ai-tool/install` is drawn by JavaScript; its HTML carries no install command, and the
  command was not found in the page's scripts that could be fetched.
- The one real installer on the international site: `https://dreamina.capcut.com/canvas-cli/install.sh` (301, then 302
  to Dreamina's CDN, `dreamina_canvas_cli_oversea/2_0_0_25/install.sh`, 384 lines, read in full). It installs a binary
  named **`dreamina-canvas`** (version 2.0.0.25, `linux_amd64` here) into `~/.local/bin` and an Agent Skill into
  `~/.agents/skills/dreamina-canvas-cli`, downloading both from `https://dreamina.capcut.com/canvas-cli/install/2_0_0_25/`
  (the CDN host is already allowed), and sends a best-effort "install completed" event by running the binary once.
  Other paths (`/cli/install.sh`, `/dreamina-cli/install.sh` ...) only return the web app's HTML.
- Not settled: whether `dreamina-canvas` is the same tool the CLI page calls `dreamina` (the page's Skill path
  `~/.dreamina_cli/dreamina/` differs from this installer's `~/.agents/skills/dreamina-canvas-cli/`). Community guides
  quote `curl -fsSL https://jimeng.jianying.com/cli | bash`, which is the mainland product's host, not used here.

## So it is `dreamina-canvas`

The installed tool calls itself `dreamina-canvas` and works on Dreamina's canvases: a generation is a canvas **node**
(`node create image|video|audio ... --run`), or a **workflow** of nodes. The CLI page's `dreamina query_result` commands
are not part of this tool.

## What it offers, in plain words (from `model list --type image|video`, read only)

### image models

- **GPT Image 2.5 Flare** (`dreamina_gpt_image_2_5_flare`)
  - `i2i`: references 1-16 (image 1-16); ratio ['1:1', '1:2', '2:1', '9:16', '16:9', '3:4', '4:3', '2:3', '3:2', '4:5', '5:4', '9:21', '21:9', '1:3', '3:1']; resolution ['1K', '2K', '4K']; duration -; count 1-1; vipRequired False
  - `t2i`: references 0-0 (none); ratio ['1:1', '1:2', '2:1', '9:16', '16:9', '3:4', '4:3', '2:3', '3:2', '4:5', '5:4', '9:21', '21:9', '1:3', '3:1']; resolution ['1K', '2K', '4K']; duration -; count 1-1; vipRequired False
- **GPT Image 2.5 Sunburst** (`dreamina_gpt_image_2_5_sunburst`)
  - `i2i`: references 1-16 (image 1-16); ratio ['1:1', '1:2', '2:1', '9:16', '16:9', '3:4', '4:3', '2:3', '3:2', '4:5', '5:4', '9:21', '21:9', '1:3', '3:1']; resolution ['1K', '2K', '4K']; duration -; count 1-1; vipRequired False
  - `t2i`: references 0-0 (none); ratio ['1:1', '1:2', '2:1', '9:16', '16:9', '3:4', '4:3', '2:3', '3:2', '4:5', '5:4', '9:21', '21:9', '1:3', '3:1']; resolution ['1K', '2K', '4K']; duration -; count 1-1; vipRequired False
- **Nano Banana Pro** (`gemini_3_image_pro`)
  - `i2i`: references 1-14 (image 1-14); ratio ['1:1', '3:4', '16:9', '4:3', '9:16', '2:3', '3:2', '21:9']; resolution ['1K', '2K', '4K']; duration -; count 1-4; vipRequired False
  - `t2i`: references 0-0 (none); ratio ['1:1', '3:4', '16:9', '4:3', '9:16', '2:3', '3:2', '21:9']; resolution ['1K', '2K', '4K']; duration -; count 1-2; vipRequired False
- **GPT Image 2** (`gpt_image_2`)
  - `i2i`: references 1-16 (image 1-16); ratio ['1:1', '1:2', '2:1', '9:16', '16:9', '3:4', '4:3', '2:3', '3:2', '4:5', '5:4', '9:21', '21:9', '1:3', '3:1']; resolution ['1K', '2K', '4K']; duration -; count 1-4; vipRequired False
  - `t2i`: references 0-0 (none); ratio ['1:1', '1:2', '2:1', '9:16', '16:9', '3:4', '4:3', '2:3', '3:2', '4:5', '5:4', '9:21', '21:9', '1:3', '3:1']; resolution ['1K', '2K', '4K']; duration -; count 1-4; vipRequired False
- **Seedream 4.0** (`seedream_4.0`)
  - `i2i`: references 1-6 (image 1-6); ratio ['1:1', '3:4', '16:9', '4:3', '9:16', '2:3', '3:2', '21:9']; resolution ['2K', '4K']; duration -; count 1-8; vipRequired False
  - `t2i`: references 0-0 (none); ratio ['1:1', '3:4', '16:9', '4:3', '9:16', '2:3', '3:2', '21:9']; resolution ['2K', '4K']; duration -; count 1-8; vipRequired False
- **Seedream 4.1** (`seedream_4.1`)
  - `i2i`: references 1-6 (image 1-6); ratio ['1:1', '3:4', '16:9', '4:3', '9:16', '2:3', '3:2', '21:9']; resolution ['2K', '4K']; duration -; count 1-8; vipRequired False
  - `t2i`: references 0-0 (none); ratio ['1:1', '3:4', '16:9', '4:3', '9:16', '2:3', '3:2', '21:9']; resolution ['2K', '4K']; duration -; count 1-8; vipRequired False
- **Seedream 4.5** (`seedream_4.5`)
  - `i2i`: references 1-6 (image 1-6); ratio ['1:1', '3:4', '16:9', '4:3', '9:16', '2:3', '3:2', '21:9']; resolution ['2K', '4K']; duration -; count 1-8; vipRequired False
  - `t2i`: references 0-0 (none); ratio ['1:1', '3:4', '16:9', '4:3', '9:16', '2:3', '3:2', '21:9']; resolution ['2K', '4K']; duration -; count 1-8; vipRequired False
- **Seedream 4.6** (`seedream_4.6`)
  - `i2i`: references 1-14 (image 1-14); ratio ['1:1', '3:4', '16:9', '4:3', '9:16', '2:3', '3:2', '21:9']; resolution ['2K', '4K']; duration -; count 1-8; vipRequired False
  - `t2i`: references 0-14 (image 0-14); ratio ['1:1', '3:4', '16:9', '4:3', '9:16', '2:3', '3:2', '21:9']; resolution ['2K', '4K']; duration -; count 1-8; vipRequired False
- **Seedream 5.0 Flash** (`seedream_5.0_flash`)
  - `i2i`: references 1-10 (image 1-10); ratio ['1:1', '9:16', '16:9', '3:4', '4:3', '2:3', '3:2', '21:9']; resolution ['1.5K', '2K', '4K']; duration -; count 1-4; vipRequired False
  - `t2i`: references 0-0 (none); ratio ['1:1', '9:16', '16:9', '3:4', '4:3', '2:3', '3:2', '21:9']; resolution ['1.5K', '2K', '4K']; duration -; count 1-4; vipRequired False
- **Seedream 5.0 Pro** (`seedream_5.0_pro`)
  - `i2i`: references 1-10 (image 1-10); ratio ['1:1', '9:16', '16:9', '3:4', '4:3', '2:3', '3:2', '9:21', '21:9']; resolution ['1.5K', '2K', '4K']; duration -; count 1-4; vipRequired False
  - `t2i`: references 0-0 (none); ratio ['1:1', '9:16', '16:9', '3:4', '4:3', '2:3', '3:2', '9:21', '21:9']; resolution ['1.5K', '2K', '4K']; duration -; count 1-4; vipRequired False

### video models

- **Dreamina Seedance 2.0** (`seedance_2.0`)
  - `first_last_frame`: references 2-2 (image 2-2); ratio ['21:9', '16:9', '4:3', '1:1', '3:4', '9:16']; resolution ['720p', '1080p', '4k']; duration 4-15; count 1-4; vipRequired False
  - `first_last_frame`: references 1-1 (image 1-1); ratio ['21:9', '16:9', '4:3', '1:1', '3:4', '9:16']; resolution ['720p', '1080p', '4k']; duration 4-15; count 1-4; vipRequired False
  - `m2v`: references 1-12 (image 0-9, video 0-3, audio 0-3); ratio ['21:9', '16:9', '4:3', '1:1', '3:4', '9:16']; resolution ['720p', '1080p', '4k']; duration 4-15; count 1-4; vipRequired False
  - `t2v`: references 0-0 (none); ratio ['21:9', '16:9', '4:3', '1:1', '3:4', '9:16']; resolution ['720p', '1080p', '4k']; duration 4-15; count 1-4; vipRequired False
- **Dreamina Seedance 2.0 Fast** (`seedance_2.0_fast`)
  - `first_last_frame`: references 2-2 (image 2-2); ratio ['21:9', '16:9', '4:3', '1:1', '3:4', '9:16']; resolution ['720p']; duration 4-15; count 1-4; vipRequired False
  - `first_last_frame`: references 1-1 (image 1-1); ratio ['21:9', '16:9', '4:3', '1:1', '3:4', '9:16']; resolution ['720p']; duration 4-15; count 1-4; vipRequired False
  - `m2v`: references 1-12 (image 0-9, video 0-3, audio 0-3); ratio ['21:9', '16:9', '4:3', '1:1', '3:4', '9:16']; resolution ['720p']; duration 4-15; count 1-4; vipRequired False
  - `t2v`: references 0-0 (none); ratio ['21:9', '16:9', '4:3', '1:1', '3:4', '9:16']; resolution ['720p']; duration 4-15; count 1-4; vipRequired False
- **Dreamina Seedance 2.0 Mini** (`seedance_2.0_mini`)
  - `first_last_frame`: references 2-2 (image 2-2); ratio ['21:9', '16:9', '4:3', '1:1', '3:4', '9:16']; resolution ['720p']; duration 4-15; count 1-4; vipRequired False
  - `first_last_frame`: references 1-1 (image 1-1); ratio ['21:9', '16:9', '4:3', '1:1', '3:4', '9:16']; resolution ['720p']; duration 4-15; count 1-4; vipRequired False
  - `m2v`: references 1-12 (image 0-9, video 0-3, audio 0-3); ratio ['21:9', '16:9', '4:3', '1:1', '3:4', '9:16']; resolution ['720p']; duration 4-15; count 1-4; vipRequired False
  - `t2v`: references 0-0 (none); ratio ['21:9', '16:9', '4:3', '1:1', '3:4', '9:16']; resolution ['720p']; duration 4-15; count 1-4; vipRequired False
- **Dreamina Seedance 2.5** (`seedance_2.5`)
  - `first_last_frame`: references 2-2 (image 2-2); ratio ['21:9', '16:9', '4:3', '1:1', '3:4', '9:16']; resolution ['480p', '720p', '1080p']; duration 4-30; count 1-4; vipRequired False
  - `first_last_frame`: references 1-1 (image 1-1); ratio ['21:9', '16:9', '4:3', '1:1', '3:4', '9:16']; resolution ['480p', '720p', '1080p']; duration 4-30; count 1-4; vipRequired False
  - `m2v`: references 1-50 (image 0-30, video 0-10, audio 0-10); ratio ['21:9', '16:9', '4:3', '1:1', '3:4', '9:16']; resolution ['480p', '720p', '1080p']; duration 4-30; count 1-4; vipRequired False
  - `t2v`: references 0-0 (none); ratio ['21:9', '16:9', '4:3', '1:1', '3:4', '9:16']; resolution ['480p', '720p', '1080p']; duration 4-30; count 1-4; vipRequired False
- **Dreamina Seedance 2.5 Draft** (`seedance_2.5_draft`)
  - `first_last_frame`: references 2-2 (image 2-2); ratio ['21:9', '16:9', '4:3', '1:1', '3:4', '9:16']; resolution ['480p']; duration 4-30; count 1-4; vipRequired False
  - `first_last_frame`: references 1-1 (image 1-1); ratio ['21:9', '16:9', '4:3', '1:1', '3:4', '9:16']; resolution ['480p']; duration 4-30; count 1-4; vipRequired False
  - `m2v`: references 1-50 (image 0-30, video 0-10, audio 0-10); ratio ['21:9', '16:9', '4:3', '1:1', '3:4', '9:16']; resolution ['480p']; duration 4-30; count 1-4; vipRequired False
  - `t2v`: references 0-0 (none); ratio ['21:9', '16:9', '4:3', '1:1', '3:4', '9:16']; resolution ['480p']; duration 4-30; count 1-4; vipRequired False


- **First and last frames:** yes (`--mode first_last_frame`, one or two image references, in order).
- **Reference images and a reference video together (Omni reference):** yes, `--mode m2v`: Seedance 2.5 takes up to 30
  images, 10 videos and 10 audio files (50 in all); Seedance 2.0 / 2.0 Fast up to 9 images, 3 videos, 3 audio (12).
  References are named inside the prompt as `{{res:<resourceId>}}` (an uploaded file) or `{{node:<nodeId>}}`.
- **Uploads:** `resource upload`; **downloads:** `resource download <resource-id> -o <file or dir>` ("used verbatim; no
  transcoding").
- **Settings per mode:** ratio, resolution and duration are required; 1:1 is offered for every video model; Seedance 2.5:
  480p/720p/1080p, 4-30 s; 2.0 Fast and Mini: 720p only, 4-15 s. `--count` 1-4 for video.
- **Credits:** `node quote --node-id ...` estimates before running; `node create ... --run` "estimate[s] credits, obtain[s]
  approval when required, and run[s]"; `--credit-ceiling <n>` stops before execution if the estimate is higher;
  `--dry-run` validates locally without contacting the service or charging. The CLI page: "The credit usage follows the
  same generation standards as the equivalent Agent capabilities on the Dreamina web version."
- **Seed / "same as before":** no seed flag in any help text.
- The Skill's own rules (quoted): "A quote is not authorization." and, for multiple outputs, "create one node per output".
  Nothing in the help or the Skill speaks about commercial use or rate limits; the Terms of Service quoted in
  `dreamina-live.md` still apply to the account.

## Help text, verbatim (`dreamina-canvas <command> --help`, 1.3.0)

```
### dreamina-canvas  --help
Usage:
  dreamina-canvas [flags]
  dreamina-canvas [command]

Available Commands:
  auth        Manage sign-in and authentication state
  canvas      Manage canvases
  completion  Generate the autocompletion script for the specified shell
  director    Author, synchronize and export Director Stage projects
  help        Help about any command
  model       Query generation models and their callable specifications
  node        Create, edit, delete, read, or run typed canvas nodes
  operation   Inspect or wait for recoverable operations
  resource    Query, upload, and download canvas resources
  schema      Return the command contract for this artifact
  version     Return version and build information
  voice       Query voices available for audio generation
  workflow    Canvas workflow quotes, runs, and templates

Flags:
      --format string     Output format: json or table
  -h, --help              Show help for dreamina-canvas
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
  -v, --version           Show version information
      --yes               Approve permitted operations without an interactive prompt

Use "dreamina-canvas [command] --help" for more information about a command.

### dreamina-canvas auth --help
Usage:
  dreamina-canvas auth [flags]
  dreamina-canvas auth [command]

Available Commands:
  account     Read the currently signed-in account
  login       Sign in to Dreamina Canvas
  logout      Sign out of the current profile
  refresh     Refresh the current sign-in credentials
  status      Read local sign-in state
  wait        Wait for an existing sign-in authorization

Flags:
  -h, --help   Show help for dreamina-canvas auth

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

Use "dreamina-canvas auth [command] --help" for more information about a command.

### dreamina-canvas canvas --help
Usage:
  dreamina-canvas canvas [flags]
  dreamina-canvas canvas [command]

Available Commands:
  create      Create a canvas
  current     Read the current canvas and its permissions
  ls          List accessible canvases with locator fields only (projectId/name/createdAt/updatedAt/webUrl)
  use         Verify access and select the current canvas

Flags:
  -h, --help   Show help for dreamina-canvas canvas

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

Use "dreamina-canvas canvas [command] --help" for more information about a command.

### dreamina-canvas model --help
Usage:
  dreamina-canvas model <name...> [flags]
  dreamina-canvas model [command]

Available Commands:
  find        Find a callable canonical model by display name or alias
  list        List generation models and accepted flags

Flags:
  -h, --help          Show help for dreamina-canvas model
      --type string   Resource type: image, video, or audio; omit to search all generation types

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

Use "dreamina-canvas model [command] --help" for more information about a command.

### dreamina-canvas node --help
Usage:
  dreamina-canvas node [flags]
  dreamina-canvas node [command]

Available Commands:
  confirm     Approve a credit ceiling for the specified nodes and return a short-lived token
  create      Create typed canvas nodes without starting generation
  cutout      Cut out images
  delete      Delete a batch of nodes after approval; groups are not supported
  edit        Edit saved typed canvas nodes without starting generation
  find        Find nodes by filter and return locator fields only (nodeId/type/title/status/tags)
  interpolate Interpolate videos
  promote     Promote a sample into a final video
  quote       Estimate credits for the specified nodes before running them
  run         Run the specified nodes
  show        Read views of the specified nodes
  upscale     Upscale generated images or videos into new nodes

Flags:
  -h, --help   Show help for dreamina-canvas node

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

Use "dreamina-canvas node [command] --help" for more information about a command.

### dreamina-canvas resource --help
Usage:
  dreamina-canvas resource [flags]
  dreamina-canvas resource [command]

Available Commands:
  download    Safely download a successful image resource
  get         Read stable resource facts in any state (running/success/failed/canceled)
  upload      Upload local image, video, or audio media and register it as a project resource

Flags:
  -h, --help   Show help for dreamina-canvas resource

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

Use "dreamina-canvas resource [command] --help" for more information about a command.

### dreamina-canvas workflow --help
Usage:
  dreamina-canvas workflow [flags]
  dreamina-canvas workflow [command]

Available Commands:
  cancel       Request cancellation of a workflow run (write)
  capabilities Show workflow capabilities and limits (read-only)
  confirm      Approve a quote ceiling and get a short-lived confirmation token (write)
  get          Show the full view of a workflow run (read-only)
  list         List workflow runs in a project (read-only)
  quote        Save a quote plan without running the workflow or charging credits
  run          Start a workflow run (write; replay with the same submitId to resume)
  template     Workflow template discovery and instantiation
  wait         Wait for a terminal workflow run; exit 20 on timeout, rerun to resume waiting

Flags:
  -h, --help   Show help for dreamina-canvas workflow

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

Use "dreamina-canvas workflow [command] --help" for more information about a command.

### dreamina-canvas operation --help
Usage:
  dreamina-canvas operation [flags]
  dreamina-canvas operation [command]

Available Commands:
  status      Query a generation operation once
  wait        Wait for a generation operation to reach a terminal state

Flags:
  -h, --help   Show help for dreamina-canvas operation

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

Use "dreamina-canvas operation [command] --help" for more information about a command.

### dreamina-canvas director --help
Usage:
  dreamina-canvas director [flags]
  dreamina-canvas director [command]

Available Commands:
  apply         Atomically apply scene, camera, pose, motion or storyboard commands
  catalog       Discover built-in primitives, presets, characters or motions
  create        Create a Director Stage node on the canvas
  export        Export an image or video (needs a local browser) or an FBX motion
  freeze        Freeze an evaluated performance frame into staging (needs a local browser)
  preview       Preview a camera or storyboard frame (needs a local browser)
  pull          Pull a canvas Director Stage into a new file
  push          Save the body and atomically adopt its canvas version
  resume-export Resume an interrupted canvas export
  show          Inspect and validate a canvas or local scene

Flags:
  -h, --help   Show help for dreamina-canvas director

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

Use "dreamina-canvas director [command] --help" for more information about a command.

### dreamina-canvas voice --help
Usage:
  dreamina-canvas voice [flags]
  dreamina-canvas voice [command]

Available Commands:
  list        List voices and IDs available for text-to-speech (TTS)

Flags:
  -h, --help   Show help for dreamina-canvas voice

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

Use "dreamina-canvas voice [command] --help" for more information about a command.

### dreamina-canvas auth account --help
Usage:
  dreamina-canvas auth account [flags]

Flags:
  -h, --help   Show help for dreamina-canvas auth account

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas auth login --help
Usage:
  dreamina-canvas auth login [flags]

Flags:
      --force   Clear the current profile's sign-in state and authorize again
  -h, --help    Show help for dreamina-canvas auth login

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas auth logout --help
Usage:
  dreamina-canvas auth logout [flags]

Flags:
  -h, --help   Show help for dreamina-canvas auth logout

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas auth refresh --help
Usage:
  dreamina-canvas auth refresh [flags]

Flags:
  -h, --help   Show help for dreamina-canvas auth refresh

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas auth status --help
Usage:
  dreamina-canvas auth status [flags]

Flags:
  -h, --help   Show help for dreamina-canvas auth status

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas auth wait --help
Usage:
  dreamina-canvas auth wait [flags]

Flags:
      --device-code string   Device authorization reference returned by auth login
  -h, --help                 Show help for dreamina-canvas auth wait
      --timeout duration     Maximum time to wait for sign-in (default 10m0s)

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas model find --help
Usage:
  dreamina-canvas model find <name...> [flags]

Flags:
  -h, --help          Show help for dreamina-canvas model find
      --type string   Resource type: image, video, or audio; omit to search all generation types

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas model list --help
Usage:
  dreamina-canvas model list [flags]

Flags:
  -h, --help          Show help for dreamina-canvas model list
      --type string   Resource type: image, video, or audio

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas node confirm --help
Usage:
  dreamina-canvas node confirm [flags]

Flags:
      --credit-ceiling int   Approved credit ceiling; no token is issued when it is below the latest service estimate
  -h, --help                 Show help for dreamina-canvas node confirm
      --node-id strings      node_id values to approve; repeatable
      --project-id string    Project UUID, also used as draft-id; omit to use the current project

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas node create --help
Usage:
  dreamina-canvas node create [flags]
  dreamina-canvas node create [command]

Available Commands:
  audio       Create an audio node; with --run, save it, estimate credits, obtain approval when required, and run it
  element     Create an element node without starting generation
  image       Create an image node without starting generation
  text        Create a text node without starting generation
  timeline    Create a timeline that arranges multiple media clips without starting generation
  video       Create a video node without starting generation

Flags:
  -h, --help   Show help for dreamina-canvas node create

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

Use "dreamina-canvas node create [command] --help" for more information about a command.

### dreamina-canvas node cutout --help
Usage:
  dreamina-canvas node cutout [flags]
  dreamina-canvas node cutout [command]

Available Commands:
  image       Submit post-editing immediately on submission; use --wait for a terminal state (no --run)

Flags:
  -h, --help   Show help for dreamina-canvas node cutout

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

Use "dreamina-canvas node cutout [command] --help" for more information about a command.

### dreamina-canvas node delete --help
Usage:
  dreamina-canvas node delete [flags]
  dreamina-canvas node delete [command]

Available Commands:
  confirm     Approve the specified batch and issue a deletion token without deleting nodes
  status      Read the first deletion result without issuing a token or deleting nodes

Flags:
      --delete-token string   Short-lived token issued by node delete confirm; reuse the same --update-id
  -h, --help                  Show help for dreamina-canvas node delete
      --node-id strings       Specified Node IDs; repeat or separate with commas; deduplicated in order; groups are unsupported
      --project-id string     Project UUID; defaults to the current canvas
      --update-id string      Stable update UUID; generated when omitted; reuse it for confirmation and retries

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

Use "dreamina-canvas node delete [command] --help" for more information about a command.

### dreamina-canvas node edit --help
Usage:
  dreamina-canvas node edit [flags]
  dreamina-canvas node edit [command]

Available Commands:
  audio       Edit an audio node; with --run, save it, estimate credits, obtain approval when required, and run it
  element     Edit an element node without starting generation
  image       Edit an image node without starting generation
  text        Edit a text node without starting generation
  timeline    Edit a timeline that arranges multiple media clips without starting generation
  video       Edit a video node without starting generation

Flags:
  -h, --help   Show help for dreamina-canvas node edit

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

Use "dreamina-canvas node edit [command] --help" for more information about a command.

### dreamina-canvas node find --help
Usage:
  dreamina-canvas node find [flags]

Examples:
  Filters combine in two layers:
    Across dimensions = AND (--type image --status success)
    Multiple --type or --status values = OR (--type image --type video)
    Multiple --tag values = AND (the node must have every tag)

  Names are query-only; always use Node IDs for writes because nodes can be renamed or deleted.
  The response contains locator fields and no signed URLs. Use node show for details and resource download for content.

  A page contains at most 50 items. Use --offset from 0 through 1000.
  total is the filtered total and hasMore indicates another page. Advance offset by the returned item count.
  Pages do not share a draft snapshot, so a changing canvas can produce repeats or omissions. Narrow the filters if more items remain at the offset limit.

Flags:
  -h, --help                Show help for dreamina-canvas node find
      --limit int32         Items per page, from 1 through 50 (default 50)
      --name string         Text match across title, description, text body, and generation prompt
      --offset int32        Filtered offset from 0 through 1000; pages do not share a draft snapshot
      --project-id string   Project UUID, also used as draft-id; omit to use the current project
      --status strings      Job state; repeatable, with same-dimension values combined by OR. Values: empty, running, success, partial_success, failed, canceled, unknown
      --tag strings         Color tag ID; repeatable, with same-dimension values combined by AND. Values: default-tag-1, default-tag-2, default-tag-3, default-tag-4, default-tag-5
      --type strings        Node type; repeatable, with same-dimension values combined by OR. Values: image, video, audio, element, timeline, text

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas node interpolate --help
Usage:
  dreamina-canvas node interpolate [flags]
  dreamina-canvas node interpolate [command]

Available Commands:
  video       Submit post-editing immediately on submission; use --wait for a terminal state (no --run)

Flags:
  -h, --help   Show help for dreamina-canvas node interpolate

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

Use "dreamina-canvas node interpolate [command] --help" for more information about a command.

### dreamina-canvas node promote --help
Usage:
  dreamina-canvas node promote [flags]
  dreamina-canvas node promote [command]

Available Commands:
  video-sample Quote and approve a video sample promotion into a new node

Flags:
  -h, --help   Show help for dreamina-canvas node promote

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

Use "dreamina-canvas node promote [command] --help" for more information about a command.

### dreamina-canvas node quote --help
Usage:
  dreamina-canvas node quote [flags]

Flags:
  -h, --help                Show help for dreamina-canvas node quote
      --node-id strings     node_id values to estimate; repeatable
      --project-id string   Project UUID, also used as draft-id; omit to use the current project

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas node run --help
Usage:
  dreamina-canvas node run [flags]

Examples:
  node run --node-id <nodeId> --submit-id <uuid>
  # The returned submitId is the recovery identity:
  operation wait <submitId> --project-id <projectId>

Flags:
      --credit-token string   creditConfirmationToken returned after credit approval
  -h, --help                  Show help for dreamina-canvas node run
      --node-id strings       node_id values to run; repeatable
      --project-id string     Project UUID, also used as draft-id; omit to use the current project
      --submit-id strings     Stable per-node submission UUIDs; repeatable and ordered with --node-id; generated when all are omitted

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas node show --help
Usage:
  dreamina-canvas node show [flags]

Flags:
  -h, --help                Show help for dreamina-canvas node show
      --node-id strings     node_id values to read; repeatable
      --project-id string   Project UUID, also used as draft-id; omit to use the current project

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas node upscale --help
Usage:
  dreamina-canvas node upscale [flags]
  dreamina-canvas node upscale [command]

Available Commands:
  image       Upscale images immediately on submission; use --wait for a terminal state (no --run)
  video       Submit post-editing immediately on submission; use --wait for a terminal state (no --run)

Flags:
  -h, --help   Show help for dreamina-canvas node upscale

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

Use "dreamina-canvas node upscale [command] --help" for more information about a command.

### dreamina-canvas resource download --help
Usage:
  dreamina-canvas resource download <resource-id> [flags]

Flags:
  -h, --help                Show help for dreamina-canvas resource download
  -o, --output string       Output file (used verbatim; no transcoding) or existing directory (uses the service-provided file name) (default ".")
      --project-id string   Project UUID; omit to use the current project

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas resource get --help
Usage:
  dreamina-canvas resource get <resource-id> [flags]

Examples:
  Query any state: running / success / failed / canceled.
  Use this command to poll generation or inspect failures; success is not required.

  It returns stable facts only and never signs or returns a URL. Use resource download for content.
  Storage identities (URI / VID) are internal and omitted.

  creditsAmount is the pre-authorized snapshot at submission, not final net usage.
  Refunds and settlement do not rewrite it; use the credit ledger for reconciliation.

Flags:
  -h, --help                Show help for dreamina-canvas resource get
      --project-id string   Project UUID; omit to use the current project

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas resource upload --help
Usage:
  dreamina-canvas resource upload [flags]

Flags:
      --file string          Local image, video, or audio file path; mutually exclusive with --source-url
  -h, --help                 Show help for dreamina-canvas resource upload
      --import-kind string   Registration intent: local_upload (default) or external_generated (output imported from another platform)
      --name string          Resource display name; omit to use the file name
      --project-id string    Target project UUID; required, including when resource-id is supplied
      --resource-id string   Resource ID idempotency key; generated when omitted and reused for retries across processes
      --source-url string    Image URL accessible to the service; mutually exclusive with --file (images only)
      --type string          Media type override: image, video, or audio; omit to infer it from the extension

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas workflow cancel --help
Usage:
  dreamina-canvas workflow cancel <run-id> [flags]

Flags:
  -h, --help                Show help for dreamina-canvas workflow cancel
      --request-id string   Idempotent request UUID; generated when omitted

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas workflow capabilities --help
Usage:
  dreamina-canvas workflow capabilities [flags]

Flags:
  -h, --help                Show help for dreamina-canvas workflow capabilities
      --project-id string   Project UUID

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas workflow confirm --help
Usage:
  dreamina-canvas workflow confirm [flags]

Flags:
  -h, --help                Show help for dreamina-canvas workflow confirm
      --max-credits int     Approved credit ceiling; at least the quote totalMaxCredits
      --quote-id string     quoteId returned by workflow quote
      --request-id string   Idempotent request UUID; generated when omitted

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas workflow get --help
Usage:
  dreamina-canvas workflow get <run-id> [flags]

Flags:
  -h, --help   Show help for dreamina-canvas workflow get

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas workflow list --help
Usage:
  dreamina-canvas workflow list [flags]

Flags:
      --cursor string          nextCursor from the previous page
      --group-node-id string   Restrict to one group node
  -h, --help                   Show help for dreamina-canvas workflow list
      --limit int32            Page size, 1..100
      --project-id string      Project UUID

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas workflow quote --help
Usage:
  dreamina-canvas workflow quote [flags]

Flags:
      --combos-file string               JSON file of combo variables; - reads stdin
      --completed-trial-run-id string    Trial run ID when continuing remaining combos after a trial
      --definition-revision int          Group definition revision; optional positive integer
      --expected-draft-version int       Required with source=group: expected draft version
      --from-node-ids stringArray        Restrict execution to these nodes and their dependents; repeatable
      --group-node-id string             Required with source=group: --group-node-id value
  -h, --help                             Show help for dreamina-canvas workflow quote
      --project-id string                Target project UUID
      --request-id string                Idempotent request UUID; generated when omitted
      --reuse-unchanged                  Reuse existing outputs of unchanged nodes
      --run-id string                    Required with source=retry: retried run ID
      --run-kind string                  normal|trial|batch|retry (default "normal")
      --selected-combo-ids stringArray   With source=retry: combo IDs to retry; repeatable
      --selected-step-ids stringArray    With source=retry: step IDs to retry; repeatable
      --source string                    Workflow source: group|template|retry; exactly one
      --template-id string               Required with source=template: template ID
      --template-version int32           Required with source=template: template version

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas workflow run --help
Usage:
  dreamina-canvas workflow run [flags]

Flags:
      --credit-confirmation-token string   Token from workflow confirm; required when the quote demands confirmation
  -h, --help                               Show help for dreamina-canvas workflow run
      --quote-id string                    quoteId returned by workflow quote
      --submit-id string                   Stable operation UUID; generated when omitted; reuse the same value to resume

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas workflow template --help
Usage:
  dreamina-canvas workflow template [flags]
  dreamina-canvas workflow template [command]

Available Commands:
  get           Get a template detail with variable and operation definitions (read-only)
  instantiate   Instantiate a template into a target project (write)
  instantiation Get template instantiation progress and node mapping (read-only)
  list          List visible workflow templates (read-only)

Flags:
  -h, --help   Show help for dreamina-canvas workflow template

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

Use "dreamina-canvas workflow template [command] --help" for more information about a command.

### dreamina-canvas workflow wait --help
Usage:
  dreamina-canvas workflow wait <run-id> [flags]

Flags:
  -h, --help                Show help for dreamina-canvas workflow wait
      --interval duration   Polling interval (default 5s)
      --timeout duration    Maximum wait; 0 queries once and exits 20 if not terminal (default 10m0s)

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas operation status --help
Usage:
  dreamina-canvas operation status <operation-ref> [flags]

Examples:
  # operation-ref is the submitId returned by node run
  operation status <submitId> --project-id <projectId>

Flags:
  -h, --help                Show help for dreamina-canvas operation status
      --project-id string   Project UUID; needed only when the local recovery record is missing and the service must be queried directly

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas operation wait --help
Usage:
  dreamina-canvas operation wait <operation-ref> [flags]

Examples:
  # operation-ref is the submitId returned by node run
  operation wait <submitId> --project-id <projectId> --timeout 10m --interval 5s

Flags:
  -h, --help                Show help for dreamina-canvas operation wait
      --interval duration   Polling interval (default 5s)
      --project-id string   Project UUID; needed only when the local recovery record is missing and the service must be queried directly
      --timeout duration    Maximum wait duration; 0 queries once (default 10m0s)

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas canvas create --help
Usage:
  dreamina-canvas canvas create <name> [flags]

Examples:
  canvas create "New canvas" --use
  # Without --use, pass the returned projectId explicitly to later write commands.

Flags:
  -h, --help                Show help for dreamina-canvas canvas create
      --project-id string   Client-generated canvas UUID; reuse the same value when retrying
      --use                 Set the new canvas as current

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas canvas current --help
Usage:
  dreamina-canvas canvas current [flags]

Flags:
  -h, --help   Show help for dreamina-canvas canvas current

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas canvas ls --help
Usage:
  dreamina-canvas canvas ls [flags]

Examples:
  Return locator fields only (projectId/name/createdAt/updatedAt/webUrl), not canvas content.
  Open the canvas with webUrl. Drafts, nodes, and resources are excluded; use node find to inspect them.

  Use the opaque nextCursor from one page as --cursor for the next. hasMore=false marks the end.
  Do not construct or parse a cursor.

  This command does not change the current canvas. Use canvas use <project-id> or canvas create --use to select a canvas.

Flags:
      --cursor string   Opaque nextCursor from the previous page; omit for the first page and do not construct or parse it
  -h, --help            Show help for dreamina-canvas canvas ls
      --limit int32     Items per page, from 1 through 100 (default 50)

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas canvas use --help
Usage:
  dreamina-canvas canvas use <project-id> [flags]

Flags:
  -h, --help   Show help for dreamina-canvas canvas use

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas node create image --help
Usage:
  dreamina-canvas node create image [flags]

Flags:
      --clear-tags                    Clear the complete node tag set
      --count int                     Generation count; follow --count min/max from model list; explicitly set that count for fixed-output models (default 1)
      --credit-ceiling int            Approved credit ceiling; with --run, stop before execution if the estimate exceeds it
      --credit-token string           Approved creditConfirmationToken; used with --run
      --dry-run                       Validate locally and print the plan; do not contact the service, write a draft, estimate credits, or charge credits
  -h, --help                          Show help for dreamina-canvas node create image
      --import-kind string            Node import kind: local_upload for a locally uploaded registered resource, or external_generated for an output imported from another platform; uses the same registration intent as resource upload
      --interval duration             Polling interval for --wait; defaults to 5s (default 5s)
      --mode string                   Image generation mode: t2i (text-to-image) or i2i (image-to-image); required with generation parameters and omitted for metadata-only updates or clearing generation parameters
      --model string                  Image model ID registered by the service
      --node-id string                Stable node_id; generated when omitted
      --project-id string             Project UUID; omit to use the current project
      --prompt string                 Complete image-generation prompt; use {{node:node_xxx}}, {{res:resourceId}}, {{uri:value}}, or {{vid:value}} for references and \{{ for a literal {{. Prefer Node ID for an existing canvas source to retain upstream edges. Use Resource ID for media without a source node (such as uploads), or an explicit user request to freeze; do not automatically extract it from node output
      --ratio string                  Image aspect ratio, such as 1:1
      --ref strings                   Complete typed reference set: node:value, res:value, uri:value, or vid:value; repeatable. Prefer Node ID for an existing canvas source to retain upstream edges. Use Resource ID for media without a source node (such as uploads), or an explicit user request to freeze; do not automatically extract it from node output
      --resolution string             Image resolution, such as 1K
      --resource-id strings           Resource IDs for existing image output on this node; repeatable; requires --import-kind local_upload or external_generated. Multiple values are ordered candidates in one batch, with the first as primary. Every resource must be registered and successful.
      --resource-source stringArray   Cross-project resource source: <Resource ID>@<source project UUID>; repeatable, only for resources assigned by this save
      --run                           After saving, estimate credits, obtain approval, and run this node
      --submit-id string              Stable submission UUID; generated when omitted with --run or --resource-id and reused to resume or retry an import
      --tag strings                   Color tag ID; repeatable; use default-tag-1 through default-tag-5 and do not add a tag unless explicitly requested
      --timeout duration              Maximum --wait duration; defaults to 10m and 0 queries once (default 10m0s)
      --title string                  Image node title; required when saving without --run; with --run, omission uses a non-empty prompt excerpt, otherwise specify a title; non-empty when provided, at most 512 UTF-16 code units
      --update-id string              Stable update UUID; generated when omitted
      --wait                          After --run, wait for this node's generation to reach a terminal state
      --x float                       Node left X; relative to the parent group when grouped; requires --y
      --y float                       Node top Y; relative to the parent group when grouped; requires --x

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

### dreamina-canvas node create video --help
Usage:
  dreamina-canvas node create video [flags]

Flags:
      --clear-tags                    Clear the complete node tag set
      --count int                     Generation count; the maximum is the --count max returned by model list (default 1)
      --credit-ceiling int            Approved credit ceiling; with --run, stop before execution if the estimate exceeds it
      --credit-token string           Approved creditConfirmationToken; used with --run
      --dry-run                       Validate locally and print the plan; do not contact the service, write a draft, estimate credits, or charge credits
      --duration float                Video duration in seconds; when omitted, 5 if the model allows it, otherwise the model's only allowed duration; models with several other durations require it
  -h, --help                          Show help for dreamina-canvas node create video
      --import-kind string            Node import kind: local_upload for a locally uploaded registered resource, or external_generated for an output imported from another platform; uses the same registration intent as resource upload
      --interval duration             Polling interval for --wait; defaults to 5s (default 5s)
      --mode string                   Video generation mode: t2v (text-to-video), first_last_frame, or m2v (multimodal-to-video); required with generation parameters and omitted for metadata-only updates or clearing generation parameters
      --model string                  Video model ID registered by the service
      --node-id string                Stable node_id; generated when omitted
      --project-id string             Project UUID; omit to use the current project
      --prompt string                 Complete video-generation prompt; use {{node:node_xxx}}, {{res:resourceId}}, {{uri:value}}, or {{vid:value}} for references and \{{ for a literal {{. Prefer Node ID for an existing canvas source to retain upstream edges. Use Resource ID for media without a source node (such as uploads), or an explicit user request to freeze; do not automatically extract it from node output
      --ratio string                  Video aspect ratio, such as 16:9
      --ref strings                   Complete typed reference set (node/res/uri/vid); first_last_frame accepts one first-frame reference or ordered first- and last-frame references. Prefer Node ID for an existing canvas source to retain upstream edges. Use Resource ID for media without a source node (such as uploads), or an explicit user request to freeze; do not automatically extract it from node output
      --resolution string             Video resolution, such as 720P
      --resource-id strings           Resource IDs for existing video output on this node; repeatable; requires --import-kind local_upload or external_generated. Multiple values are ordered candidates in one batch, with the first as primary. Every resource must be registered and successful.
      --resource-source stringArray   Cross-project resource source: <Resource ID>@<source project UUID>; repeatable, only for resources assigned by this save
      --run                           After saving, estimate credits, obtain approval, and run this node
      --submit-id string              Stable submission UUID; generated when omitted with --run or --resource-id and reused to resume or retry an import
      --tag strings                   Color tag ID; repeatable; use default-tag-1 through default-tag-5 and do not add a tag unless explicitly requested
      --timeout duration              Maximum --wait duration; defaults to 10m and 0 queries once (default 10m0s)
      --title string                  Node title; update only when the flag is present
      --update-id string              Stable update UUID; generated when omitted
      --wait                          After --run, wait for this node's generation to reach a terminal state
      --x float                       Node left X; relative to the parent group when grouped; requires --y
      --y float                       Node top Y; relative to the parent group when grouped; requires --x

Global Flags:
      --format string     Output format: json or table
      --non-interactive   Disable interactive prompts
      --profile string    Local sign-in state profile (default "default")
      --yes               Approve permitted operations without an interactive prompt

```
