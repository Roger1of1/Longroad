# 00: reach the site, let Roger sign in, read what the page really offers

Nothing is generated and nothing is uploaded in this step.

1. **Browser.** Playwright's pre-installed Chromium (`require('playwright')` works from any directory; never install
   another). Use `chromium.launchPersistentContext(<a profile directory under your scratchpad>, ...)` so the sign-in
   survives between your runs; viewport 1440 x 900; headless. Outbound HTTPS goes through the session's proxy
   (`HTTPS_PROXY`; give Chromium the proxy and the CA bundle if it does not pick them up: `/root/.ccr/README.md`; never
   disable TLS verification).
2. **Open** `https://dreamina.capcut.com/ai-tool/generate`. Log every request the proxy refuses (a 403 on CONNECT, or
   "no rule allows host"). If the page cannot work without hosts the environment does not allow (its scripts and styles,
   its sign-in service, its API, its image and video storage), collect their exact names, leaving out analytics and
   advertising hosts, and ask for them in ONE `update_environment` call (your environment is "Longroad"; exact host names
   only; its list may hold 20 in all and two are used), after one plain Chinese sentence to Roger saying which hosts and
   why. Reload; ask a second time only if something essential is still refused.
3. **Sign-in.** Find the sign-in options the page offers and screenshot them into `ops/out/screens/`. If there is a
   QR-code sign-in (for example with the CapCut mobile app): screenshot the code large and sharp, send it to Roger with
   SendUserFile and one Chinese sentence (for example "请用手机上的 CapCut App 扫这个码登录 Dreamina。码过期了我会重新发。"),
   watch the page for the sign-in to complete (up to three minutes a code), send a fresh code when one expires, at most
   five codes. If there is no QR sign-in, stop: write the options you found to `ops/STATUS.md`, tell Roger in one Chinese
   sentence that this page offers no way to sign in without typing his account details, and that the lead will propose
   another way. Do not try any other sign-in.
4. **Signed in: read, do not generate.** Write `ops/out/dreamina-live.md` from what the page itself shows, with
   screenshots of each panel in `ops/out/screens/`:
   - the plan and the credits the account has; what the page says about watermarks on downloads and about commercial use
     for this plan;
   - the image models and the video models on offer, by their exact names;
   - for the image generator: how reference images are added, how many, what kinds (style, character, pose ...), sizes
     and ratios, credits per image;
   - for the video generator: the modes on offer (Omni reference, first and last frame, multiframes, others) and whether
     they can be combined; the limits the page states (number and kinds of references; a reference video's length and
     size; durations; resolutions; ratios; frames a second if stated; credits per generation at each setting); how
     references are named inside a prompt; whether a seed or a "same as before" option exists; where finished files are
     downloaded and in what format;
   - the Terms of Service and any AI terms linked from the page: quote, with the document's date, what they say about
     (a) who owns outputs and whether commercial use is allowed, (b) the licence the service takes over uploaded
     material, (c) whether uploads or outputs train models and whether there is an opt-out, (d) labels or watermarks.
5. Commit `ops/out/` and `ops/STATUS.md`, pull with rebase, push, then follow the loop in `ops/README.md`.
