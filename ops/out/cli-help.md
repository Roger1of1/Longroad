# Dreamina's official CLI (inbox 05): what was found, 16 November 2026, 17:45-18:10 UTC

Status: **not installed yet.** Running the downloaded installer was refused by this session's own permission check
(the session's automatic safety classifier), not by Dreamina. Waiting for Roger to allow it. Nothing was generated, the
web page was not opened in a browser, no sign-in was attempted.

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
