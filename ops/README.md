# The Dreamina operator's desk (branch `claude/v3-frames-ops`)

This branch is a working desk, not product code: it is never merged. It carries what goes between two sessions that
cannot talk to each other directly:

- **the lead** (the long-running session that plans the figure's drawn frames, D-UI-21 in
  `docs/specs/ui-design-decisions.md`): it has the rig, the kit's tools and the ingest tools, but its network cannot reach
  the generator;
- **the operator** (a session on the cloud environment "Longroad", whose network may reach `dreamina.capcut.com`): it
  drives the generator's web page in a browser signed in to Roger's account, and nothing else.

## Who writes where

| Path | Written by | What |
|---|---|---|
| `ops/inbox/NN-name.md` | the lead only | Instructions, numbered. Done in order. |
| `ops/kit/` | the lead only | The files to upload (the character sheet, key poses, blocking videos) and the run sheet. |
| `ops/out/` | the operator only | What came out: generated files (chosen takes, unedited), `log.md` (one block per generation), screenshots, notes. |
| `ops/STATUS.md` | the operator only | One short paragraph: what was done last, what it is waiting for, when it will look again. |

Both sides `git pull --rebase origin claude/v3-frames-ops` before every push and never touch the other side's paths, so
pushes do not conflict.

## The operator's loop

1. Pull. Do the lowest-numbered inbox file not yet marked done in `ops/STATUS.md`, exactly as written. If something in it
   cannot be done, say so in `ops/STATUS.md` and go on to what can.
2. Record every generation in `ops/out/log.md`: the inbox item and step, the mode and model as the page names them, the
   references in order (file names), the prompt verbatim, every setting, the credits it cost, the output's file name, one
   line of what you see in the result. Keep the chosen takes as files; a rejected take is kept as a small JPEG still or
   contact sheet, not as a video.
3. Commit, pull with rebase, push. Update `ops/STATUS.md` in the same commit.
4. Nothing new in the inbox: schedule a check-in for yourself (every 10 minutes for the first two hours without news, then
   every 30 minutes, stop after 12 hours) and on each one pull and look again.

## Rules that do not bend

- Only this site, only for this work. No other account action: no purchases, no plan changes, no settings changes, no
  deleting of anything in the account, no sharing or publishing of results on the site (keep generations private where
  the page offers the choice).
- Never ask Roger for a password, an email address, a phone number or a verification code in chat, and never type one
  into a page. A sign-in is done by Roger himself (for example by scanning a QR code you show him).
- Prompts name no person, no project, no product. Uploads are only the files under `ops/kit/` (the illustrator has agreed
  to her originals being used as the reference: D-UI-21).
- Credits are Roger's money: follow the budget an inbox file states, stop a branch that clearly fails, and never start a
  generation an inbox file does not ask for.
- Never remove or hide a watermark or an AI label that the service puts on its output.
- Talk to Roger in plain, short Chinese, and only when you need him (a sign-in, an approval). Everything in this branch
  is English.
- Never merge anything, never push to `main` or to any branch other than `claude/v3-frames-ops`.
