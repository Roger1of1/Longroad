# 05: move to Dreamina's official CLI; stop driving the web page (16 November 2026)

Roger asked how to call the generator through an API so the account is not banned ("怎么调用api，防止封号"). Dreamina
has an official command-line tool made for exactly this: "Dreamina CLI: Automate Image and Video Creation with AI Agents"
(`https://dreamina.capcut.com/tools/dreamina-cli`; the account menu's "Plugins & CLI"). It signs in by device
authorization in the browser and spends the account's own credits. From now on this desk uses the CLI only and **never
drives the web page with a browser again** (that is what the risk control reacted to).

What the lead could find (search summaries only; the CLI's own `-h` output is the authority):
- install: an official install page `https://dreamina.capcut.com/ai-tool/install`; community guides quote
  `curl -fsSL https://jimeng.jianying.com/cli | bash` (that host is the mainland product's; prefer the international
  install page's own command if it gives one), binary in `~/.local/bin/dreamina`;
- sign-in on a machine without a browser: `dreamina login --headless` prints a verification URL and a user code (some
  guides: then `dreamina login checklogin --device_code=<code> --poll=30`); `dreamina user_credit` checks it worked;
- some models need a one-time authorization on the web first (an `AigcComplianceConfirmationRequired` error), and the
  CLI page's FAQ says a first video must have been generated on the website before the CLI may make videos. Roger is
  about to make three videos by hand in his own browser, which covers that.

Do, in order, and **generate nothing**:
1. Read the install page and the CLI page (with `curl`/`WebFetch`, not a browser), install the CLI for this account's
   region. If hosts are refused, ask for exactly those in ONE `update_environment` call after one plain Chinese sentence to
   Roger saying which and why.
2. `dreamina --help` and the `-h` of every generation subcommand: write them verbatim to `ops/out/cli-help.md`, and below
   them, in plain words: which image and video models it offers; whether it does first and last frames, reference images,
   a reference video (Omni reference); resolutions, durations, ratios; how the output is downloaded; what it says about
   credits and limits.
3. Start the headless sign-in. Send Roger the verification URL and the code with one Chinese sentence, for example
   "这是 Dreamina 官方命令行工具的登录确认：请用手机或电脑打开这个链接，确认登录（不用输入密码）。", and wait for him.
   Never ask for a password or a code from his phone in chat.
4. After sign-in: `dreamina user_credit`; record the balance. Then stop and write `ops/STATUS.md`: "CLI ready, nothing
   generated". The lead sends the generation file next.

`ops/README.md`'s rules all stand (no purchases, no plan changes, credits are Roger's money, never remove a watermark or a
label). If the CLI's own terms or help say something about automation, commercial use or limits, quote it in
`ops/out/cli-help.md`.
