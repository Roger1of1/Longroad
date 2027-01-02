# Working with Roger

What Claude learned about working with Roger, Longroad's owner, in the sessions of September and October 2026. It is
kept here so that a new session, or a new Claude account, keeps it: Roger's first account was closed at the end of
October 2026, and chat history does not move between accounts. The working rules are in [CLAUDE.md](../CLAUDE.md) and
win over anything here; product decisions are in the [specification](specs/2026-09-12-dual-wearable-health-app-design.md),
the [UI decisions](specs/ui-design-decisions.md), the [release plan](plans/2026-10-22-public-release-apple-watch-only.md)
and [progress](progress.md). This file holds preferences, habits and context. Add to it when Roger states a new
preference.

## Talking to Roger

- Write to Roger in plain Chinese: short sentences, a concrete example, no unexplained jargon. Roger has asked what
  terms such as "macOS" meant in a Mac round; explain a term in one line when it first comes up. Everything that goes to
  GitHub stays in English (CLAUDE.md).
- Every message to Roger is in Chinese, including the short status lines written between tool calls ("语言用中文啊",
  14 November 2026, after a few interim lines came out in English). Only what goes to GitHub is English. Again on 1 December
  2026 ("中文"): a long session's closing report came out in English, after hours of English work on the Mac session and the
  docs. Check the language of the whole message before it goes out, the closing report above all.
- Lead with the answer. Roger's usual questions are "现在什么情况", "大概要多久", "什么水平，实话", "能上 TestFlight
  了吗". Answer with the state, what Roger has to do, and an honest time estimate. When Roger asks for an assessment
  ("实话"), give it straight, without flattery.
- "快问快答" means one or two lines per answer.
- **A short line may be a request, not a report (pitfall, 18 December 2026).** Roger's Chinese often leaves out the
  subject and the tense. "我没看到检查，直接跳出来我装到test flight" and "你直接跳出来，我找不到" were read as "a window
  came up and I uploaded a build", and he was asked twice which build. They read at least as well as "I saw no check:
  pop the upload window up and I will put the build on TestFlight; pop it up, I cannot find it". When a line of his
  can be either, do not build on the report: take the step that serves both readings (that night, the one command
  that ends with the Organizer open at the new build) and say in one sentence which reading was taken.
- **Answers go straight into the chat, as plain text, no pages** (Roger, 4 December 2026: "就是你直接贴在那儿，不要搞那种花里胡哨
  的文件文档了", after an HTML page explaining the slope, the age and the weather that he could not follow: "没看懂"). Explain
  in the chat itself, in short Chinese sentences with examples, even when the answer is long: no HTML artifact and no document
  unless he asks for one. This replaces the rule of 25 November 2026 ("简单的问题直接回复，复杂的，Answer me with HTML"). Pictures
  he should look at (screenshots, renders) still go to the side panel, as below.
- **Times in Seattle time, always.** Roger lives in Seattle: every time said to him (when a round started, when to check back,
  when a build will be ready) is Pacific time (PST, UTC−8; PDT, UTC−7, in summer), written like "上午 10:20（西雅图时间）",
  never UTC. "说了多少遍了用西雅图时间" (18 November 2026): he had asked before. Tools and logs speak UTC; convert before
  writing to him. The same holds for dates and times in the repository's prose (CLAUDE.md, "Dates and times are Seattle time").
- Batch questions. Number them, give a recommendation for each, and say that anything left unanswered follows the
  recommendation. Roger answers tersely ("b", "可以", "都按建议", "可以除了 3 不需要视频"). When Roger is about to
  leave ("我要出门了"), ask everything at once.
- Show, don't attach. Put screenshots, mock-ups and pages straight into the side panel (rendered files or an
  artifact), not as downloads: "你直接放在右边我看看，不要下载". Progress can also be shown in the side panel.
- Roger is warm and checks on Claude ("你做的很好，如果你感到委屈或者累了和我说"). Answer plainly and honestly.

## How Roger likes work done

- Big, finished chunks instead of stop-start rounds: "我不喜欢这样断断续续工作流", "一次做完一个大的", "最好做完全部只剩
  人工". Do everything that does not need Roger, then hand over only what does: the Mac round, Apple and GitHub
  settings, the art.
- Parallel work is welcome: subagents and lanes on their own `claude/...` branches, reviewed and then integrated
  ("派出 subagent 同时做", "派出一个队伍去做清理"). Roger once asked to spend the session's budget within three hours.
- Efficiency matters. Roger says "不高效" when a plan looks slow; choose the faster sound route and say why.
- **Fix bugs at the root (Roger, 25 November 2026).** Reason from first principles and established best practice, and do not
  cover a symptom. Before a fix or a design, state the real goal, the constraints and the success criterion; do not apply a
  convention by habit. Write each pitfall met on the way into the project's handoff documents (`docs/handoffs/`), so the next
  agent does not fall into it again.
- Who does what (Roger, 10 November 2026): execution goes to sub-agents (lanes) on the standard model; the main session's
  stronger model is kept for the hard problems, new ideas and architecture, and for reviewing and merging the lanes' work.
  **16 November 2026:** "基础干活让opus，fable来定方向计划": the lanes now run on Opus (set `model: "opus"` when starting one);
  the main session sets direction, plans, reviews and merges.
  Set the lanes' model explicitly when starting them; a lane otherwise inherits the main session's.
- When Roger asks "你能直接帮我做吗", do it if the session can. If it cannot (Roger's Mac, App Store Connect, a GitHub
  setting this session's access cannot change), say so in one line and give the shortest path: one script, or numbered
  taps with the exact URL. `tools/run-simulator.sh` came from such a request.
- Keep everything in GitHub so the next agent continues without repeating work: "确保进度跟上不要重复而且下一个 agent
  接手也能看到你进度". Clean up after large pushes: no duplicate logic, no dead files, rules in one place
  ("规则可以整在一条分枝，其他多余的删除").
- The code and the repository should read as if a professional team wrote them; the README and the GitHub description
  are professional English written for people.
- After a usage limit, continue on your own where the session allows it (Roger asked for this on 9 October 2026).
  21 November 2026: "做到上限了记得定时回来检查" (when a limit stops the work, come back on a schedule and check). Arm a
  check-in before a long run of lanes and again at every wake, so that a lane a limit stopped is picked up without Roger
  asking.
  **What went wrong on 21 November 2026, and the rules since.** A 5-hour limit stopped two lanes at about 01:50 (Seattle).
  Both one-shot check-ins fired while the limit still held (it lifted at 05:00) and nothing was scheduled after it, so
  the session sat idle until Roger asked on 23 November ("什么情况现在"); by then the cloud machine had been reclaimed with
  the two lanes' unpushed work on it, about a night of work, which had to be built again. Since then:
  - a lane commits small and pushes its own `claude/...` branch **after every commit**; its first commit is its note
    (`docs/reviews/...`) with a "State" section that says what is done and what is next, kept true in every commit;
  - the check-in is one **recurring hourly** scheduled task for the whole run, deleted when the work is handed over,
    never a chain of one-shots (a one-shot that fires inside a limit is spent);
  - nothing that matters lives only in the session's scratch directory: a reclaimed machine takes it.

  **Messages between cloud sessions: what went wrong on 26 and 27 November 2026.** The outside session sent its notes and
  its review to an operator child session by firing a scheduled task bound to that session, with the message as the fire's
  text. The fire reported success and returned a session id. On 27 November that id turned out to be a new, empty session
  (no repository, the task's own environment, origin `force_run_trigger`); the operator had been idle the whole time, and
  nothing in its notes shows that an earlier message arrived. Its reports to the outside session, sent the same way, never
  arrived either. Since then:
  - a message for another session is a **one-shot scheduled task bound to it** (`persistent_session_id`, a run time two or
    three minutes ahead, the message as the task's prompt), never a manual fire with a text;
  - **delivery is checked, not assumed**: the task's last run must name the target session, and the target must be seen
    running with a new update time. A different session id in the answer means the message went astray;
  - a child session's report lives on its branch (the "State" section of its note); the session that reviews it reads the
    branch at every check-in and does not wait to be told. **An interrupted session waits to be told to go on** (28 November 2026): the outside session interrupted
  the operator's turn to stop a paid step and then delivered the next round's brief; the operator's session sat idle
  asking whether to start, and nobody was looking. After an interrupt, the next message says in its first line "start
  now", and the sender checks a few minutes later that the session is running.
- The goal from 29 October 2026: finish the backend so that adapting it to the animation is the only work left ("我的目标是后端代码
  优化到只剩适配动画，其他都没事了"), and clear out whatever is outdated: docs, dead code, branches ("过时的可以都清理掉").
- 30 October 2026: put the backend first ("注重后端代码"); predictions, even estimated ones, must fit the person's own body so the
  app feels uncannily right ("就算有些预判的属性也要贴合用户的身体情况要用了觉得神奇"); and the picture must follow the body
  quickly, not hours later ("更新要快不要几个小时动画还没变"); the backend is to be ready before the UI is finished.
- 28 December 2026, back from a trip: a fault that shows at once in a film is mended before anything else ("他整个脸是歪着的，就很不自然"), but **a small one is not
  worth a round**. Of the yawn, where the face looks a little askew: "这种小细节就不用管了". Say that it is there, put everything in, get it onto Roger's phone, and let the
  full report from the phone say what is mended next ("你先全都放进去吧，然后给我推送一下，我自己去体验一下，然后再给你一份就是完整的体验报告").
  - After an absence Roger wants the present state in a few lines, not the history ("我看到了很多历史记录，但我不想去读了").

## The Mac rounds

- Roger runs `tools/mac-close-out.sh` on a Mac mini (Apple silicon) in `~/Longroad` and reports "终端跑完了", "终端好了"
  or "验证好了". The script pushes its results to the branch: fetch them from GitHub instead of asking for logs, unless
  the push failed.
- Since 2 November 2026 the cloud session can run the round itself (Roger's approval of 3 November 2026: "都按建议" to
  recording this). Roger keeps `claude remote-control` (spawn mode same-dir) running in a terminal in `~/Longroad` on the
  Mac mini; the Mac then shows up as a Remote Control ("bridge") environment, and Roger allowed the session to start
  sessions there. To run a round, start a session in that environment whose prompt is the close-out command (CLAUDE.md),
  plus any approved official replay commands, and read the result commits from GitHub. That session only runs the
  commands and pushes the script's own result commits: no code edits, one round at a time. When the Mac is not connected
  (the terminal closed, the Mac asleep), give Roger the command as before. The first such round ran on `421da007`.
- **That terminal must stay open for the whole round (pitfall, 26 November 2026).** The round runs as a background job of the
  Claude session that `claude remote-control` started, so closing that terminal, or restarting the Mac, stops the round
  with it. `caffeinate -i` only keeps an idle Mac awake. Symptoms: the session shows "disconnected", no results commit
  arrives, and `list_computer_folders` is empty although the bridge environment still reads "active". When Roger runs
  `cd ~/Longroad && claude remote-control` again, **the old session resumes by itself**, even though `get_session` still
  calls it "disconnected", and it picks up its last task. So never start a second session for the same round: send the
  old session a message saying what to do, and read its transcript with `list_events`. Two rounds at once share the
  DerivedData folder and the log names, and one of them stops on "build.db … database is locked". On the round of
  `8c6baa02` (17:19 PST on 26 November), the terminal closed during the UI tests. After the restart at 21:41 the old
  session and a new one started full rounds within one second of each other, and one pushed a "Stopped after the compile
  step" result (`bf8b8e0e`). A new session created while the terminal is closed waits as PENDING and starts by itself
  once it is open again. When telling Roger a round has started, remind him to keep that terminal open. Since 27 November
  2026 the round, the widget check and the archive each take `tools/mac-build-lock.sh` first, so a second one stops at
  once and names the first, instead of failing halfway.
- **Evidence goes in a folder of its own under `docs/ui-screenshots/` (pitfall, 26 November 2026).** A full round replaces
  the files directly in that folder with its own screenshots. Until 27 November 2026 it removed the whole folder, so every
  round since 20 November had deleted the evidence committed beside the shots (before-and-after media, review notes,
  widget checks); they were restored from history in `ddbedbb7`. Put such evidence in a named subfolder
  (`figure-walk-middle/`, `widget-sim-<commit>/`), never loose in `docs/ui-screenshots/`, and after a round check that the
  results commit deleted nothing outside the round's own screenshots.
- **The build cache lives on Roger's T7 (18 November 2026).** The Mac mini's disk is nearly full (about 11 GB free after the
  move), so the rounds' DerivedData and logs are inside a disk image at the top level of the Samsung T7 ("T7 Shield", exFAT,
  which also holds Roger's own files: never erase, move or touch them): `Longroad 编译缓存 (Longroad build cache).sparsebundle`
  (HFS+, 300 GB maximum, volume "Longroad Build"), with `Longroad 编译缓存 说明.txt` beside it saying what it is. Roger's
  words: "资料不丢，放在明显的地方以后也找得到就行". Every round and archive must use it, or the cache is rebuilt on the Mac
  and fills the disk: mount it if needed (`hdiutil attach "/Volumes/T7 Shield/Longroad 编译缓存 (Longroad build cache).sparsebundle"`),
  then prefix the commands with `LONGROAD_DERIVED_DATA="/Volumes/Longroad Build/DerivedData-LongroadCloseOut"
  LONGROAD_LOG_ROOT="/Volumes/Longroad Build/close-out-logs"` (`tools/testflight-upload.sh` reads both since 24 November
  2026 and, like the close-out, mounts the image and uses the volume by default; `tools/widget-sim-check.sh` reads only the
  DerivedData). An APFS image would not mount on the exFAT drive; HFS+ signs code fine.
  CLAUDE.md's close-out command carries the prefix (19 November 2026), and `tools/mac-close-out.sh` itself mounts the image when
  the T7 is connected and uses the volume when the variables are not set. The Mac mini is still the only build machine, and the
  cache shares the T7 with Roger's own files: the outside review of 19 November 2026 (D-13) suggested freeing space on the Mac
  or giving the cache a drive of its own; that is Roger's call (progress, "Owner to-dos").
- **A dead mount after the T7 drops off (pitfall, 28 November 2026).** At 00:25 PST a round stopped after a minute:
  `hdiutil: attach failed - 错误的文件描述符`, then `mkdir: /Volumes/Longroad Build: Input/output error`.
  - What happened: the T7 had dropped off and come back. "T7 Shield" was readable again, but the image's old attachment
    (`/dev/disk9`) was still listed as mounted, and every read of "Longroad Build" failed.
  - Why the script died: its folder test failed on the dead mount, `hdiutil attach` refused the image because it was still
    attached, and the round then wrote into the volume.
  - The scripts now repair it themselves. `tools/mac-build-volume.sh` runs after the build lock, in the round, the archive
    and the widget check. It reads the volume for real. On a dead attachment it detaches only that image's device
    (`hdiutil detach`, then `-force`) and attaches the image again.
  - When the volume cannot be had (the T7 not connected), a script whose variables point into the volume stops at once,
    before it pulls or builds, and says why. Without those variables it builds on the Mac's own disk. A round that stops
    there pushes no result commit, so read the Mac session's first reply.
  - By hand: `hdiutil info` names the image's `/dev/diskN`; `hdiutil detach /dev/diskN` (add `-force` if it refuses), then
    attach the image as above. Never detach "T7 Shield" itself.
  - **When even `detach -force` says "资源忙" (resource busy), ask Roger to restart the Mac, and only that** (28 November
    2026). That afternoon Roger ejected and replugged the T7, and `/dev/disk9` stayed attached under the same image helper
    (PID 9563); restarting only Claude or Remote Control does not clear it either (`uptime` shows whether the Mac
    restarted). Say it in one step: "T7 插着，重启 Mac，开机后打开 Remote Control 的终端，跟我说好了". The script says the
    same since then.
- **A round sent to a sleeping Mac runs in a dark wake and never finishes (pitfall, 30 November 2026).** A message to the Mac
  session at 03:05 PST reached a Mac mini that had gone to sleep for the night: it woke only for maintenance (a "dark wake",
  display off, fans quiet), started the round there, and fell asleep again and again ("Entering Sleep state due to 'Dark Wake
  Thermal Emergency'" in `pmset -g log`). `caffeinate -i` does not hold a dark wake. `swift test` crawled for two hours until
  the Mac session's two-hour limit on background commands stopped it: no result commit, nothing archived. Since then
  `tools/mac-stay-awake.sh` (called by the round, the widget check and the archive) wakes the Mac fully first and keeps it
  awake until the script ends, and the Mac session starts a round detached (`nohup`), so its own limit cannot stop it. The
  Mac session's `send_message` replies to this session are refused, and the `send_later` check-in armed for that round ended
  `ACCESS_DENIED` again (see "Never let a failure stop the work" below): the only watcher that works is a background wait here
  for the result commit, plus reading the Mac session with `list_events`.
  **Why it slept** (the Mac session read `pmset -g log` the same morning): not idle sleep and not heat. At 01:59:35 PST the
  log says "Entering Sleep state due to 'Software Sleep pid=645'", and PID 645 is `loginwindow`: a deliberate Sleep (the
  Apple menu, a short press of the power button, a shortcut, or an automation clicking Sleep). The only thing using the Mac in
  the minutes before was a Codex computer-use session (`SkyComputerUseService`, last action 01:52). The power settings were
  already right (`sleep 0`; "Prevent automatic sleeping when the display is off" on, Roger's screenshot), but they stop only
  idle sleep. "Dark Wake Thermal Emergency" is powerd ending a dark wake that works too hard, not heat (`pmset -g therm`: no
  thermal warning recorded; the Mac mini has no battery, so "Charge:0%" means nothing). So nobody, Roger or an agent,
  chooses Sleep on the Mac mini: turn the display off instead. And a session whose `connection_status` reads "disconnected",
  with an empty `list_computer_folders`, is not therefore unreachable: the Mac session picked up the next message a minute
  later. Read `list_events` again before asking Roger to wake the Mac (that morning I asked him needlessly, and told him to
  turn on a setting that was already on).
- **A fit test sees frames, not how a text breaks (pitfall, 30 November 2026).** `NotebookFitTests` checks that every element
  lies within the layout. Its first full run (the 8b45bab5 round) taught three things. XCUITest's snapshots keep what
  VoiceOver skips (a card's shadow picture, texts hidden from VoiceOver), so the test measures neither decoration nor wordless
  groupings. A shape whose path runs past its frame widens the frame of the view it is drawn in, clip or no clip (the hatching
  made the Body age chart's frame 300 pt wider). And a text squeezed into a column narrower than one of its words breaks
  inside the word ("RECOVE" over "RY") without leaving the layout: only the pictures show it. So after every round that
  touches a layout, look at its pictures at the largest sizes too, the Pro Max pass's `fit_*` among them; and never give a
  column of names less than the names' own width.
- **A compiler crash is not a code error until it repeats (pitfall, 30 November 2026).** In the round on `f97c3c92` Beta did
  not build: the Swift compiler crashed in an optimizer pass while compiling `Insights` for the simulator, on a plain function
  that had not changed since a good Beta build that morning. The log shows "Please submit a bug report" and a "Stack dump"
  naming an LLVM pass, and no `error:` line; the summary says BUILD FAILED with 0 warnings. Rebuilding that configuration alone
  with the round's own command and cache built it with 0 warnings. So before changing code for such a crash, rebuild once:
  `xcodebuild build` exactly as `build_app` in `tools/mac-close-out.sh` runs it, with `-configuration <name>` and the round's
  `-derivedDataPath`, then `tools/check-release-harness.sh --no-build <name>` on its product (the round skipped it). Restructure
  the function only if it crashes again in the same place.
- **A Mac session whose environment was deleted never comes back (pitfall, 1 December 2026).** At 17:23 PST the Mac session
  failed to start with `last_init_error` "environment_deleted" in `get_session`: the Remote Control environment it ran on no
  longer existed (the Mac or the Claude app restarted, or Remote Control was turned off), `list_environments` showed only the
  cloud Default, and `list_computer_folders` was empty. Unlike a merely "disconnected" session (above), it cannot resume. So do
  not wait for it or message it: give Roger CLAUDE.md's command with the branch named, in one block, and say that the
  terminal window must stay open. He ran the round on `5e7dafdb` that way ("给我应该终端代码"), from 17:28 to 19:53. Start a new
  Mac session only once Remote Control is on again and a new bridge environment is listed. With `--ui-tests` a round takes
  about two and a half hours (that one: the UI suite 85 minutes, the package tests 18), so the background wait here runs out
  once and is re-armed.
- Give the command as one copy-paste block (CLAUDE.md has the default; it pulls with `--rebase`, because a result commit
  whose push was refused stays on the Mac and a plain `git pull` then stops on "divergent branches"). A full round takes about 40 minutes, so batch
  fixes and validate them on Linux first (`tools/linux-check/run.sh`, `tools/linux-check/app-typecheck/run-all.sh`, which since
  8 November 2026 also type-checks every Mac-only test target, `tools/linux-check/app-tests/run.sh`, which since 28 December 2026
  runs those targets' tests, and `tools/figure-rig/ci-tests.sh --small-stack` for figure code).
  Since 12 November 2026 the first two also fail on slow type-checks (`tools/linux-check/typecheck-time.py`): the round on
  `78226561` lost a night to one expression the Mac's type checker rejected and Linux's accepted. Do not skip that guard
  (`LINUX_CHECK_TYPECHECK_TIME=0`) before a round.
- Never let a failure stop the work (Roger, 12 November 2026: "以后不要出现断了就停止的这种情况，你要自己知道并解决"). A Mac
  round on 78226561 failed at its compile step at midnight and nobody noticed until morning. Every Mac round now has two
  watchers: a background wait in the cloud session for the round's result commit (`Mac validation results` or `Mac compile
  check`) and a `send_later` backup check in case the session restarts. **Correction, 13 November 2026:** the `send_later`
  checks never ran in this environment: every one ended `ACCESS_DENIED` (they were deleted or disabled, the daily Xcode Cloud
  check too; confirmed again on 20 November 2026: an hourly check-in and a 07:40 morning summary created with `create_trigger`
  both ended `ACCESS_DENIED`, so Roger got no morning summary). The working watcher is the background wait, re-armed whenever the session reports a container restart (it
  names the lost task); background tasks stop after at most 2 hours, so a longer wait is re-armed in 2-hour pieces. On any failure (a compile error, a red test, a full
  disk, a refused push) diagnose, fix, validate on Linux, push and start the next round at once, without waiting for Roger,
  and arm both watchers again; tell Roger what happened afterwards. The Mac session's own prompt frees regenerable caches
  (Xcode's default DerivedData) when the disk is short, instead of stopping.
  A round that never starts (the disk short, another round running) leaves no result commit, so the waiter alone misses it:
  a few minutes after starting a round, read the Mac session's first reply and confirm the script is running. Its build
  cache is reused, so a round needs about 4 GB free beyond it, and the Mac session may not be allowed to delete files.
- Since 8 November 2026 every round compiles first (the package with its tests, the app for the iOS Simulator) and stops with
  the compile errors in its result commit when that fails, instead of spending 40 minutes on a build that cannot pass. Before a
  full round, or before merging a lane, run the quick check: the same command with `--compile-only` instead of the other flags
  (about 10 minutes; a "Mac compile check" result commit; exit status 1 when something did not compile). Name the branch:
  `caffeinate -i tools/mac-close-out.sh --compile-only` after the usual fetch, checkout and `pull --rebase`.
- **A round without `--ui-tests` builds Debug alone (pitfall, 18 December 2026).** Release, Internal and Beta (zero
  warnings) and the release harness check come with `--with-app`, which `--ui-tests` and `--full-audit` imply. Take
  `--ui-tests` out of CLAUDE.md's command to make a round shorter and those builds go with it, silently: put `--with-app`
  in its place. On 18 December a round meant to check the Beta's widget gallery before an archive was given to Roger as
  `--skip-replay` alone. It ran the package tests (5,554, green) and built Debug, and nothing in its result said that
  the three shipping builds had not been made. The shorter rounds, by what they check:
  - `--with-app --skip-replay`: the package tests, the four configurations with zero warnings, the release harness on
    Release, Internal and Beta. This is the round before a Beta's archive.
  - `--with-app --skip-tests --skip-replay`: the four configurations and the harness alone, after a round that already
    ran the tests on the same head.
  - `--compile-only`: the package with its tests, Debug and Release, the harness on Release (the bullet above).
  - `--skip-replay` alone: the package tests and Debug. Not enough before an archive.

  Since that day a round that builds no shipping variant says so in its result ("Shipping builds: Release, Internal and
  Beta NOT built …"). Before giving Roger a command, read the script's usage for each flag left in and each one taken out.
- **A step on the Mac is a fact only with evidence (pitfall, 18 December 2026).** A round pushed its result; the
  widget's simulator check and `tools/testflight-upload.sh` pushed nothing then (the next bullet is what changed). For
  two days the record and the messages to
  Roger spoke of "Beta 2332.2, archived on 17 December". The number had been worked out here from the commit count;
  Roger had said he would push the Beta once the check was done ("做好了就推testflight"); his "2332.2 还没传" was read
  as "archived, not uploaded". No archive had been made since 7 December, and nobody had seen the check's verdict
  (it had passed twice). So:
  - an archive, an upload, a check's verdict or a round is written down, and told to Roger, as done only when a
    commit on the branch, his paste or a file he sent shows it. "He said he would" and "the command was given" are
    not evidence: until there is some, the record and the message say "not known";
  - a number worked out here for a thing that may not exist yet (a build number from the commit count) is "the build
    that head would make", never "the build";
  - when a step's outcome matters and nothing has reported it, ask for it with one line. Since 19 December 2026 that
    is the status line of the next bullet, which pushes its answer to the branch by itself. Two read-only lines whose
    output he pasted worked that night, and still do when a report cannot be pushed:
    `ls -1dt ~/Library/Developer/Xcode/Archives/*/Longroad\ *.xcarchive | head -3` (the newest archives; the name
    holds the build number and the commit), and a listing of the log root's newest folders with the last lines of the
    newest `widget-sim-*/report.txt`. Asking him to find a number in the Organizer did not work ("我找不到").
- **One line for a new Beta (since 28 December 2026).** `tools/mac-beta.sh` takes the round before an archive, the widget's
  check and the archive in order, keeps the terminal when one is not green, waits for the fix this session pushes, and goes on
  by itself; after Roger's Return it runs the full round the same way
  ([tools/README.md](../tools/README.md), "One line from the checks to the upload window"). So:
  - give Roger that one line, once, and nothing else to paste. Say what he will see at the end (the Organizer; Distribute App,
    TestFlight Internal Only, Return), and tell him in the chat when the archive's report arrives;
  - watch the branch in the background and mend at once what comes back red: the Mac is waiting for the push. Push one fix that
    has passed on Linux, not several in a row: each push that is not papers starts the waiting step again;
  - papers may be pushed at any time. For another run without a change (no room on the disk until he has cleared some, a
    simulator that hung), push an empty commit with the line `Mac: run again`.
  - once the archive's report is there, later fixes may be pushed: the archive stays the package, and the full round takes them. When
    he should have another package, the commit that asks for it has the line `Mac: new package`. With the line `Mac: tests later`
    too it comes before the tests, in about half an hour (30 December 2026, "先出新包"): for a fault only his phone can judge.
- **The Mac's steps report their own outcome (since 19 December 2026).** `tools/mac-report.sh` writes a step's outcome
  and the Mac's state into the message of one empty commit on the work branch. The Mac's checkout is not touched.
  - Who calls it: the widget's simulator check and `tools/testflight-upload.sh` on every way out, and a round when it
    stops before its result commit is pushed. The title is `docs(progress): Mac step report: <step>, exit status <N>
    (…)`. So after giving Roger a command, watch the branch: a report or a result commit is the evidence. His paste is
    needed only when the terminal says the report could not be pushed ("这一步的结果没能自动报到分支上"). The terminal then
    says why in his words (a login that may not push names `gh auth switch --user Roger1of1`) and shows the report itself
    between two rules: ask for that part, and for nothing else.
  - **An upload made by hand in the Organizer is still not reported**: the script has ended by then, and the archive's
    report says so. The evidence is Roger's word, or the next report, which shows what Xcode wrote into the archive's
    `Info.plist`. What Xcode writes there had not been seen on his Mac when this was written: read the first real
    report before building on it.
  - When nothing has come and the outcome matters, give him this one line. It needs no pull, runs the remote branch's
    copy of the script and works on a checkout that is behind or not clean:

    ```sh
    cd ~/Longroad && git fetch origin && git show origin/<work branch>:tools/mac-report.sh | bash
    ```

  - The repository is public. A report holds no ID, no person's name and no file name of Roger's own: the list is in
    [tools/README.md](../tools/README.md), "What a Mac step leaves on the branch by itself". Keep it so when a report
    gains a line: whatever is read from the Mac goes through the script's redaction, with a test that a made-up secret
    does not come out.
  - A report commit counts in the commit count, so an archive made after one has a higher build number than the head
    before it would give. Say "the build that head would make" (the rule above) until a report names the archive.
  - A report that cannot be made or pushed changes nothing: one line on the terminal, the step's exit status as it
    was. `LONGROAD_NO_REPORT=1` turns it off.
- Roger's 全员检查 (9 November 2026: "检查不用多检查，就是等我说全员检查的时候再去"): the 18 accessibility audits added on
  8 November run only when he asks for a full check; then add `--full-audit` to the close-out command (it implies `--ui-tests`).
- A round's logs are kept in `<log root>/<date>-<time>-<commit>/` (the log root is `/Volumes/Longroad Build/close-out-logs`
  with the T7 cache, else `~/longroad-close-out-logs`; the newest 5 rounds; the result commit
  names the folder; `/tmp/longroad-close-out` links to the newest). When `swift test` crashes, the result commit names the test
  in flight, carries the crashed thread from the crash report (copied into that folder), and lists every test target's own
  result, re-run one by one.
- TestFlight uploads: `tools/testflight-upload.sh` (default scheme `Longroad Beta`; `--scheme "Longroad Internal"` or
  `Longroad`) archives into `~/Library/Developer/Xcode/Archives/`, so Xcode's Organizer shows it, runs the release harness
  check on the archived app, and uploads with an App Store Connect API key when one is on the Mac
  (`~/.appstoreconnect/private_keys/AuthKey_<KEY ID>.p8`, IDs in `~/.config/longroad/asc.env`; never in the repository).
  Without a key it stops after the archive and prints Roger's steps: Organizer → Distribute App → TestFlight Internal Only.
  Since 1 December 2026 it also opens the Organizer at the new archive itself (Roger: "给我弹出那个推的页面", pop the upload
  page up for me). For an archive made before that, give him one line that opens it: `open` on the `.xcarchive` in
  `~/Library/Developer/Xcode/Archives/<date>/` opens the Organizer with it selected.
  Since 19 December 2026 the script leaves its outcome on the work branch by itself (`tools/mac-report.sh`, above): what
  stopped it, or the archive's name and the row for `docs/release/builds.md`. The upload from the Organizer comes after
  the script has ended and is not in that report.
  The archive builds in the T7's DerivedData (24 November 2026: the Beta from `b02b1d52` built in Xcode's default DerivedData,
  filled the Mac's disk and failed three times). Only the archive itself is written to the Mac's disk.
  - After a good archive, the older Longroad archives move to `/Volumes/Longroad Build/Xcode Archives (from the Mac)/`, and the
    newest two stay in the Organizer. Roger asked for this on 25 November 2026: "把多余的放在t7".
- **Room on the Mac's own disk (25 November 2026).** `tools/mac-close-out.sh`, `tools/testflight-upload.sh` and
  `tools/widget-sim-check.sh` call `tools/mac-disk-room.sh` before they build. The floors are 6 GB, 1.5 GB and 4 GB.
  - Rounds also build the package (`swift build`, `swift test`, `swift run`) on the T7: `--scratch-path` is
    `/Volumes/Longroad Build/SwiftPM-Longroad`.
  - With less room, it clears only the regenerable caches: Xcode's default DerivedData for Longroad, the UI tests' `uitest-*`
    stores, and the Homebrew and node-gyp downloads.
  - If that is still not enough, the script stops before building anything. Its message ends with what rebuilds itself and
    holds none of Roger's files: the simulators' caches and the iPhone's debug symbols, with their sizes, and the simulators
    whose iOS is gone. Then the one command that clears them. It never runs that command itself: clearing them is Roger's
    call. (6 December 2026: a round stopped 0.5 GB short, 5622 MB of 6144, and the command had to come from a session.)
  - Why: a full disk stops the Mac session itself, because Claude Code cannot create its temporary files. On 24 November 2026
    only a command Roger typed at the Mac got it going again.
  The build number must be above the last upload's (`docs/release/builds.md`; add the row the script prints).
- More than one GitHub account is signed in to `gh` on Roger's Mac. If a pull or push from the Mac fails, check that
  `Roger1of1` is the active account (`gh auth switch --user Roger1of1`).
- In October 2026 the Mac ran macOS 15.7 and Swift 6.2.4; the upgrade plan is
  [release/xcode27-upgrade-and-energy.md](release/xcode27-upgrade-and-energy.md).

## Product taste

Summaries in Roger's words where possible; the decisions themselves are in the linked documents.

- 1 January 2027, on a list of 24 new acts for the widget's person: "你是有点凭空捏造，没有根据我们 widget 的特点和这个我们出发的本愿去设计" (made up out of thin air, not from what our widget is and what we set out to do). Laces the shoes do not have, a stone thrown where there is no sea, a cane tapped twice: "它点两下干嘛呢？根本就没有动机"
  (what for? there is no motive). **Before proposing an act: look at the drawing; read what Roger has already said about acts (14 November, 23 November, 1 and 15 December, below); name the state of the owner's body that causes it and the signal the app has for it; look at how the best designs do it; have others attack the list.** Only then does Roger see it.
- 28 December 2026, on hearing that the living widget was not in the build that will be sold: "测试版总是要放到正式版上的，这是不用商量的". The official version is the test version plus the purchase. Nothing
  is held back from it by a switch, and nobody asks him about it again; what is not ready stays off the branch (D-UI-34).
- 24 December 2026, after watching people use the app: "用户点进去，那些操作系统莫名其妙的，然后解释也有点沉浸在自己的世界里" (they open it, the controls make no
  sense, and the explanations talk to themselves), "虽然看着比较高级 … 但是用户就是看不懂" (it looks premium, but people do not understand it), "用户没有这个耐心去继续
  等它变动" (they have no patience to wait for the widget to move). So: what a stranger understands in ten seconds comes before how fine it looks. Every
  touch answers at once; nothing hides behind a tap ("过于隐私了 … 完全没必要"); a number stands alone, without its range ("用户不会看，反而还会造成一种
  干扰"); caution must not hide the result ("body age 也是显示的太保守了"). Test new screens on people who have never seen the app, before he does (D-UI-25,
  [the test](research/2026-12-24-first-time-user-test.md)).
- 24 December 2026, on the hill: "上坡就是从左边端到右边端都是一个上坡，而不是说一个平面然后折线，这样的话看着不太干净". A shape is one clean gesture across the whole
  picture; no short piece with a bend at each end (D-UI-26).
- 24 December 2026, on languages: "我们是要以英文为主体，你甚至没有中文版的都没什么关系". Screens, pictures, videos and store texts are designed and judged in English
  first. The Chinese catalogue stays complete, but no time goes into polishing it. (Messages to Roger stay in Chinese, above.)
- 2 December 2026, on the drawn figure on the slopes: sitting and walking must meet the ground naturally ("坐着和走路的自然的地面
  接触"). Shown a before-and-after picture of four poses, he looked closely and found at once what was still wrong: "脚就穿进了地
  里，然后手和屁股撑在完全没有的这个地方" (feet into the ground, a hand and a seat resting on nothing), "你找一个 agent 审查仔细看一下"
  (get an agent to review it carefully). So: whatever touches the ground touches the line, every frame, on every slope; nothing
  floats, nothing sinks; a foot in the air while walking is fine. Before showing him a fix of the figure, zoom in on every contact
  (2x to 4x), measure every frame, and have an outside reviewer check it; label pictures in Chinese, since English labels
  ("now", "fixed") do not tell him which side is which. How it is done: [handoffs/drawn-home.md](handoffs/drawn-home.md), "The
  ground".
- 1 December 2026, on the scene Home: "人上面有那个 energy you today recovery 那些东西，完全就是就是一个累赘，完全就是遮住的，一点用都
  没有。那一块要整个去掉，就整个 app 给它做的干净一点" (the Energy, You today and Recovery things over the figure are just a burden,
  they only cover it and are of no use at all; that whole block must go, and the whole app should be made cleaner). So Home is
  the picture, the figure and one sentence; words on the picture earn their place or go, and the readings live one tap down in
  the Notebook. It replaces his 13 November guidance on the notes (below), which asked for them to be part of the picture and
  still visible (D-UI-23).
- 25 November 2026: no secondary text the layout already says, but a first-time person must still know where to tap next and
  what happens; keep amounts, units, saved state, and the consequences of paying and deleting ("Avoid unnecessary secondary
  labels and descriptions. Let the layout do the explaining."). The rule and its test are [D-UI-22](specs/ui-design-decisions.md).
- 30 November 2026, on layouts across phones and text sizes: one adaptive layout, not a version per phone ("解决方案不是做
  多个版本，而是说把这个系统的显示做成一个自适应的一个状态"); it must fit every phone (his iPhone 17 Pro under Display Zoom, a Pro
  Max) at the smaller, normal and larger text sizes; and it follows Apple's own logic, changing its arrangement only when nothing
  else reads comfortably ("就根据苹果原生态的逻辑，如果真要换排版没办法才能看得舒服的话那就换"). So a piece first gives way
  (drawings smaller, down to about three quarters; "Wed" to "W", "周三" to "三", as Apple's week strips do; text wrapping), and
  only then moves (a label over its content, a row of days into a list), as Apple's apps do at the large sizes. The rules are
  `Sources/AppPresentation/Readouts/NotebookLayoutFit.swift`; `UITests/NotebookFitTests.swift` checks every Notebook page at
  320 pt, at the phone's own width and on a Pro Max.
- 28 November 2026, on the text audit's before and after mockups: the animation is the lead feature, focus is not ("专注功能不是我们
  的主推功能，我们主推是动画，所以也不用改太多"). Focus gets small fixes for what confuses, not a redesign; effort goes to the
  picture and the figure first. Shown seven mockups, he answered them in one message and kept what already works ("开始专注的现在
  就挺好").

- 2 November 2026: Apple Watch is the product's main body. WHOOP stays as it is, a hidden or internal feature (or later a separate
  WHOOP-only build), with its foundations and research kept but not pursued: "目前主体时Apple Watch所以这部分可以放一边（只要不丢掉就行）".
  So new research, shadow work and validation put the Apple path first; WHOOP code and tests stay green and nothing of it is
  removed.
- Longroad shows trends and gentle reminders through one picture (slope, weather, the figure's age and spirit), not
  precise numbers. Forecasts should feel uncannily right, so that users are delighted (26 September 2026). State and
  energy forecasting only, never disease prediction (research handoff).
- It must work fully with an Apple Watch alone and respect differences between men and women (26 September 2026). The
  public build is Apple Watch only; WHOOP is hidden but kept, with a way to remove it entirely should WHOOP's permission
  ever change (8 and 22 October 2026, release plan).
- It should not look like a conventional fitness app. The UI is the Field Notebook (D-UI-9). The picture follows the
  illustrator's watercolor painting (D-UI-13): no backpack, no hat. The current figure is young, so it has no cane; an
  older figure with a cane and the other poses will come from the illustrator (24 October 2026); the app icon is the
  illustrator's painting of the figure shading its eyes (28 October 2026).
- Natural before striking (27 October 2026, on the yellow-pad mock-ups): Roger's sketches mark intent, not exact colours ("the
  yellow I marked was only an example"); he rejects abrupt contrast and fragmented layouts ("太突兀", "太割裂", "不自然").
  Prefer pale paper, few larger pieces, and depth from soft shadows and recesses over hard colour edges.
  On the second round he added: bright yellow reads as fluorescent to him even when pale ("荧光的感觉"); he wants an
  aged, vintage paper ("复古"), soft rounded pieces rather than boxes, no doubled outlines (a frame around something that
  already has an edge), and layouts that are neat in both unity and separation ("一体化和边界感分离感做的整齐点").
- Motion (24–28 October 2026): natural before anything else ("要自然传神"): no hunched or furtive walk, joints that bend rather than swing, at most 30 fps; he chose the larger walk C as "最自然". He reviews motion by eye from GIFs and pages in the side panel, so show variants side by side with a recommendation.
- 9 November 2026: Home's figure has to be seen moving whenever Home is open, whatever the posture: a breath too faint to see
  counts as still ("现在首页还是没在动，你尝试让它动起来我看看"), and it should keep moving while Notes is open ("笔记展开的时候，
  它也可以继续动"). He looks at his own phone (dark appearance), so show his own case as well as the usual light one.
- 13 November 2026, after using the product v3 prototype: "方向可以"; "按行业顶尖标准做吧，我只是给你提点建议…你就一条龙做好
  就行" (the direction is fine; work to the top of the industry; these are suggestions; do it end to end). On the scene Home:
  "这些标记…可能有点缺乏重心，或者是莫名其妙…把这些笔记做的融入自然，然后别人又能看到" (marks on the main screen need a focal
  point and a reason to be where they are: part of the picture, and still visible). So a note is one line beside what it
  names, tied to it by a thin leader, and numbers that do not say what a thing means go one level down (D-UI-20; the notes
  themselves left Home on 1 December 2026, above). On the
  scenery: "现在的地图背景，然后以及地面，还有那个天气都非常的不好" (the stand-in sky, ground and weather look poor): ask
  what he wants painted by giving him the list first ([art brief](specs/ui-mocks/product-v3/art-brief/README.md)).
- 13 November 2026, after using the app: the figure must lose its inexplicable actions, "走着走着突然蹲下来，就是非常不自然" (it
  is walking along and suddenly squats down). Both of his notes hold: never look frozen (9 November), and nothing it does may look
  unmotivated (13 November). So a change of level is always bridged (the stride stops on a planted foot, the figure stands a beat,
  then lowers itself; a seat is left by rising, standing a beat and stepping off), a posture change nobody watched is not acted out
  when the picture comes into sight, and an idle gesture needs a visible reason or is the breath's own (a look around, a shift of the
  weight, a deep breath, a look up; not a kick at nothing, a shrug, a scratch, a nod at nobody). Evidence he can watch:
  [figure-natural](specs/ui-mocks/figure-natural/README.md).
- 14 November 2026, after looking at the seat and the new actions: "这个姿势还是穿透模型了，你要深度理解每个部位的作用，适当补充（隐藏）
  一些部位来让动画动作变得丝滑。现在这些动作还远远不够，过于僵硬，你要当作自己的动画一样去做", then "主要是你要修补（隐去）一些根据特定动作儿
  发生的细节，这要你完全理解人物与动作。目前这个还是像木偶一样" (the pose cuts through the model; the actions are stiff, a puppet;
  understand every part and every action, and repair or hide what each action brings out; own it as your own animation). So
  an action is not done when its checks pass: look at it frame by frame at the phone's scale on every body and slope, ask
  what a part is doing there (cloth hangs, a hand has a reason to be where it is, a prop stays in the hand, weight arrives
  before the hips go down), and cure what shows with a rule in the rig where one can do it. Show him old against new as
  video in the side panel, and say plainly what is still not right (D-UI-20, decision 5).
- 16 November 2026, the figure as drawn frames: "我感觉骨架路线优化的再好也是人偶的感觉" and "不如用 AI 的分析和预测去补齐这个
  矩阵，而不是说去在骨架上打磨". Roger opened "no AI imagery" for the figure's animation ("需要放开") and asked for a prototype
  made on Dreamina with his account; the skeleton becomes blocking and timing, a model repaints whole frames in the
  illustrator's style (D-UI-21). Judge it the way he does: on a phone-sized example beside the old one, and watch for the
  "AI 味" he rejected in the generated icons.
- 26 November 2026, after the Beta on his phone: only the child's animation passes ("现在就小孩儿的动画能看"). The grown-up's
  and the older man's are "十分的僵硬、木偶、卡顿", and the run's pose is "十分不自然，也是个大问题". He goes on with generated
  frames for them, for the widget and for Home's figure, in two steps ("两处都用，分两步"), and starts a paid run himself
  ("先不生成": he says when).
- 27 November 2026, on the first generated loops of the two older bodies:
  - **Every frame is painted with the brush texture from now on** ("小孩那个画成有笔触的，我很喜欢，以后都做有笔触的"): the
    watercolour washes of the grown-up's repainted coat, not the flat washes of the child's November set, which is to be
    repainted the same way.
  - A run has bent arms. He likes the grown-up's ("姿势挺好的") and wants the child's the same ("我更喜欢大人那种手臂弯曲的
    那种跑步姿势，把小孩做的一样"); the fast one, three cycles in two seconds.
  - The older man is slow: his walk at two cycles in three seconds, his nod while standing small ("头沉的少一点，更加自然
    一点"), and the hand behind his back does not move at all ("后面那只手应该是不要动的").
  - He likes the coat's front vent that opens in the stride ("我喜欢这个设计"), which the video model added.
  - The older man walks looking ahead, not at the ground (the same evening, on the redone walk): "我不想让他头看地面，就是
    呈现一个正常走路，只是略显吃力的一个状态". Slow and a little laboured, yes; bowed and downcast, no. It is the same
    taste as "no hunched or furtive look" for the child, applied to old age.
  - **What he sees and a frame-by-frame review missed.** The outside session passed the older man's walk; Roger rejected
    it at a glance: the head sliding through the collar ("头有点穿模，过了那个围巾"), the back hem through the thigh, the
    thigh's joint lines showing ("大腿的关节什么太明显了"), the back hand swinging, and too little texture ("最不精致，而且
    没有笔触"). The review had checked seams, fringes and one paint across postures, and had read "the hand stays behind
    him" as enough. Since then a generated loop is also checked for: layers that trade places from frame to frame (head
    and collar, hem and leg); contours that are the rig parts' edges and not the garment's (a thigh drawn as a lobe, a
    line across a knee); a part that is meant to be still, measured against the body and not judged by eye; and the
    same strength of texture on every garment and on every body.
  - **A new paint must not bring a new person.** The first textured child (27 November, evening) took the grown-up's
    face, hair and colours along with the grown-up's paint, because the grown-up's painting was the only reference with a
    face in it. A repaint is judged beside the character it repaints, on one ground line at one scale, with the heads at
    one scale: the head's size against the body, the hair, the eye, the hues.
    It happened again on the older man's head-up walk (27 November, night): with no face it had to keep, the repaint drew
    a realistic old man's profile on a head 13% smaller. So the head is also measured (the grey hair's area and axes
    against his other loops), and a face is put back as her drawing, never repainted.
  - **Old age is not shown as suffering** (28 November, 00:05, on that head-up walk): the posture is right ("抬头动作是
    对的"), but "表情有点过于沧桑了，可能嘴角的皱纹稍微减少一点，不要让用户看得难受". The older man's face stays her soft face:
    no folds or jowl lines round the mouth, a mild expression, a little effort and no distress. The test for his face is
    whether a user looking at him feels fondness or discomfort.
  - **Neither weathered nor young: her older man as she drew him** (28 November, 00:28). To answer "过于沧桑" the cheek
    stroke of her drawing was painted out of the walk's head; Roger at once: "现在又感觉老人改得太年轻了". His age is in
    her own marks (the cheek stroke, the temple strokes) and in his carriage. They are never removed and nothing is added;
    when a mark reads harsh in a new pose its strength is shown to Roger in two or three steps, and he chooses.
  - **The head rides clear of the collar** (the same message): "他的脖子卡进围巾里面了，非常的不好". When the head comes up,
    the neck shows between jaw and collar and the hair lies over the collar. A part that sits inside another reads as a
    fault even when every edge is clean.
  - **A new version is judged beside the last one Roger approved, at the size he sees it.** Round 7's walk passed the
    outside session's review (likeness to her drawing, the head's size, the height, each part measured) and he rejected it
    at a glance for three things: too young, the neck in the scarf, and still reading as head down. He had approved round
    6's lift ("抬头动作是对的"); round 7's head sat further back and lower and nobody had compared the two. So each new
    version is put beside the approved one for the property he approved (here the head's carriage on the shoulders), and
    is watched playing at the page's size with his questions asked of it: how old does he look, is anything stuck in
    anything, where is he looking. An edit to her drawing is his choice to make, never the reviewer's.
  - **A head rests on its scarf; it is neither buried in it nor lifted off it** (28 November, 00:53, on three heads of
    one key, none of which he could use): "现在脖子就是以一种很诡异的拉长的一个角度，根本就完全不自然", and of her head-down
    drawing "下巴和围巾去卡模型了，感觉就是有一种下巴穿模的感觉". He keeps the cheek stroke ("把那个嘴角的皱纹放大一点是一个
    好的选择"). The arrangement he approved is round 6's: a scarf that rolls round the whole neck and comes forward under the
    chin, the jaw just above its top edge, a thin strip of neck. Two things followed for how the work is run:
    stills come first and nothing is bought until the reviewer has looked at them whole, at the page's size, beside the
    approved version; and a brief gives the relation that must hold (the jaw on the scarf) and not a number that happens
    to produce it on another head (the skull's offset), because her head and the repaint's differ in size and chin.
  - **A review page shows the present version only.** He read the page's older, head-down loops as the present walk
    ("在那个文档里还是低头走路"). Superseded animations leave the page, or sit at the bottom under a plain label.
  - **Actions and ages are packs to be combined, and no set is final** (28 November, 00:12, while the first eight drawn
    clips were being handed over): "然后记得把动画和动作就是能分成一种组件技能包，因为之后根据不同的运动状态，可能就是需要把动作和
    这种年龄按小组件一样打出不同的组合，就是确保能灵活调用，然后就是不要说做了一套动作就定型了，以后都是要灵活穿插的". One action
    drawn for one age is one pack; the motion state picks which packs play; more are drawn and mixed in later. So nothing
    is built around today's list: action names stay open, which pack a state plays is one table, and adding a pack is a
    recipe, not a redesign. It is the same foundation as his "灵活，有代表性而且在组合里合理" of 10 November.
- All final art is hand-made, with no AI imagery (D-UI-2), except the figure's animation frames since 16 November 2026
  (D-UI-21). Generated icon rounds were rejected as "AI 味太重" and "太丑"
  (D-UI-11).
- Privacy is a selling point: no third-party analytics, crash or other SDKs, and the privacy label stays "Data Not
  Collected" (8 October 2026). Since 18 November 2026 an SDK may come in when Roger approves it by name (RevenueCat and
  PostHog so far, not added; CLAUDE.md); the label changes only when one is added.
- Minimum iOS 26 (Roger accepted the recommendation on 8 October 2026).
- Release route: TestFlight internal for Roger's own use and, in parallel, an App Store submission with "Manually
  release this version", to learn the review findings early (23 October 2026; the answers to the release questions are
  in section 8 of the release plan).
- Roger pays for the Apple Developer Program and Mobbin. For Mobbin references, pick a few apps that fit Longroad's
  calm, non-fitness character and let Roger choose ("不要小题大做").

- 10 November 2026, the foundation and a future advertising pitch: every calculation is the person against themselves, at
  each time scale ("我们的数据计算都是相对于自己（此刻，几小时前，几天前，几周前，一个月前……）"); each variable must be flexible,
  representative and sensible in combination; the picture should produce as many combinations as the science supports, and
  rules pinned earlier may be revised for it ("尽可能打出最多的组合同时背后的科学依据要makesense"). The plan:
  [picture combinations](plans/2026-11-10-picture-combinations-plan.md). The same day he added that such an idea is a
  reference, not a mandate ("也不用比得过多，我的想法只是给你做个参考"): when Roger floats a direction, use it to tune what
  exists and bring back the few changes that matter; do not turn it into a programme of new features (the backpack for sleep
  debt and a months-scale comparison went too far).
- 10 November 2026, the figure's age: relative to the person's own state and different every day, playful ("年轻人不注意身体饮食
  也能显示为老年，老年人健康相对自己也能活出小孩一天"). Home today reads as unclear and without a visual focus to him; some
  people dislike notebook-style apps, and much information makes that worse.
- 14 November 2026, on the option D prototype's nine clips: the figure's actions must show the body's state, not exist for the sake
  of a pose. In his words (“有很多动作都是无用功，而且只是给自己徒添麻烦的……像眨眼、打哈欠，能体现出一个劳累的身体状态。但是伤心的走……会给人一种负面的能量，我觉得用户就肯定不想看到它……所以我觉得得做一次比较大的精简，就是看哪些交互姿势是真的有用，能体现出身体状态，而哪些姿势就是完全为了做姿势而做的……老头走着要坐下来，然后中年人走着走着可能要扶一下腰，或者是休息一下，然后小孩走的话可以活泼一点……得给不同年龄段分出真正有意义的走路的姿势包与相对应的交互体验，不然的话只是在做无用功”; in English: "Many actions are wasted effort and only make trouble for ourselves. Some are necessary — blinking, yawning —
  because they show a tired body state. The sad walk gives off negative energy; users certainly won't want to see it. … The sweater
  showing while walking makes basically no difference; don't gild the lily. So we need a big pruning: find which interactions/poses
  are truly useful and show the body state … mapping specific ages/states to specific actions. For example, the old man walks and
  then needs to sit down; the middle-aged man, while walking, may put a hand on his lower back, or rest a moment; the child can walk
  more lively. Each age group needs a truly meaningful walking pack with matching interaction experience; otherwise it's wasted
  work."). So: no negative-looking states (tired, never sad), nothing "out of nowhere" (a cheer, a point at the sky, a wave), no detail
  nobody will notice; each age its own walk and the few actions that age and energy explain. The audit and the per-age packs:
  [research/2026-11-14-action-pruning.md](research/2026-11-14-action-pruning.md).
- 16 November 2026, the figure as drawn frames (D-UI-21, recorded on `claude/product-v3`) and new skins later: a new outfit must
  not mean paying to regenerate every clip. In his words: "100美元以下都没关系，主要是400美元重新生成所有视频就太亏了" (anything
  under about 100 US dollars is fine; about 400 dollars to regenerate every video is too costly). So the frame pipeline is chosen
  for what a new skin costs as well as for how it looks: repainted keys carried onto the in-betweens (images, cheap; the
  carrying is not a generative model) as the main route, a video model only where that fails; colour changes as a recolour of
  a marked clothing region and accessories pinned to the rig's per-frame head and body positions, neither regenerated; every
  generation's inputs, prompts and settings recorded so that a new outfit is a rerun, not a project. The prototype measures a
  second outfit's real cost.
- 20 November 2026, on the scene Home's empty bands: the figure is not made larger to fill a screen, "人太大了不精致" (a big
  figure is not refined). Emptiness is answered by composition (what stands where; one deliberate band of quiet sky instead
  of three gaps) and by the illustrator's scenery, not by scale. In the small widget he agreed to a larger figure, about
  half the widget's height.
- 20 November 2026, on the three-stroke confidence tally: "直接删掉把握大小这个说法，用户要确定性" (delete the notion of how sure
  the app is; users want certainty). The UI shows no confidence level and does not hedge a reading: it says the thing, or
  says plainly that there is not enough data yet. A number that will change later still says so in plain words (the body
  age's "Early estimate", which he kept).
- 21 November 2026, on building the UI plan ([plans/2026-11-21-ui-plan.md](plans/2026-11-21-ui-plan.md)): "做出来要符合审美和
  顶级app页面设计交互" (what is built has to meet good taste and the page design and interaction of the best apps). A change
  to a screen is judged on a rendered picture before it is called done, not on its tests alone.

- 23 November 2026, the action packs by age, slope and weather: shown a page of options in four rounds, he answered them all
  in one line, "先全部按推荐吧，每个年龄/坡度/天气有各自的合理的动作就行". The bar: each age, each slope and each weather has its
  own sensible action, and no more than that (no table of every cell, no props, no gait made for a rare day). When the
  recommendations are on one page with pictures, expect one answer for all of them, and treat "先" as "for now": he judges
  on what is then shown ([plans/2026-11-24-action-packs-matrix.md](plans/2026-11-24-action-packs-matrix.md)).
- 1-2 December 2026, on the drawn widget and the drawn figure at rest: a still pose is still, "你累了坐着或者是静态的时候，
  你的围巾是不会动的呀" (sitting tired or standing still, the scarf does not move): nothing swings in a wind no one feels. But a
  figure that only repeats a short loop for hours is stiff, "半天也不动……完全没有一点交互": at rest it should rest most of the
  time and now and then do something its age and energy explain ("可以站起身，挠一挠后脑勺，然后继续慢慢走"). Where it meets
  the ground, sitting and walking, the contact must look natural on every slope ("跟地面的接触要自然一点"). And no tester's
  words over the picture: a diagnostic line that covers the figure is a fault, however useful to us.
- 10 to 15 December 2026, the grown-up's and the older man's new animation (Three Ages v4; recorded on
  `claude/v4-integration` on 16 December 2026 from the coordinating session's brief and the review page
  `docs/specs/ui-mocks/v4-motion-2026-12-15/README.md` on `claude/v4-motion`):
  - **New animation goes into code only after Roger has watched the videos and approved them** (10 December 2026, about 17:10
    Seattle): "在正式融入代码之前，记得把视频给我过一下目，等我批准再说。" (before anything formally goes into the code, remember
    to let me look over the videos, and wait until I approve). The v4 round followed it: he
    reviewed the coastal videos on 15 December and, asked "这一版能交给主线放进 App 吗？" (can this version go to the main line
    and into the app?), answered "可以，放进去吧" (yes, put it in), about 16:00 Seattle time.
  - **Three Ages v4 is the character baseline** (14 December 2026): "v4是对的，final那个已经过时了" (v4 is right; the "final" one
    is out of date). The older man is drawn at v4's own proportion, **96 % of the grown-up's height** (1,399 against 1,458
    figure units), never fitted to older packs.
  - **The older man's seat is A, the cane lying on the ground in front of his feet** (15 December 2026): "我喜欢 A，因为 B 的话
    根本就不符合逻辑" (I like A; B makes no sense at all), B being the cane held upright in both hands while he sits.
  - **A rest is a still picture; no breathing loop, no pulsing** (15 December 2026), on round 1's out-and-back stands and
    seats: "大人会抽搐2下……坐下的时候肚子一鼓一鼓的，实在是太离谱了，这种小细节根本就不需要" (the grown-up twitches twice …
    seated, his belly pulses: absurd; this kind of small detail is not needed at all). A rest holds one picture and blinks
    now and then (every 3 to 6 s, irregularly); only the eye moves. Anything that swells, pulses or breathes visibly on a
    still pose is a fault.
  - **A change of pose is a movement with intention, never a cut or a fade between poses** (15 December 2026): "老人也是走了
    一下后，突然突兀的停下，然后直接就闪下，然后坐下去了，就是完全没有衔接动作，也没有灵性，这就非常不好" (the older man walks,
    stops dead, flashes, and is seated: no connecting movement and no life; very bad). Round 2, which he approved, drew it
    so: walking to standing slows over its last steps and stops; sitting down is a lowering with a glance and a settle; standing up pushes up; setting off leans
    into the first step. The road follows the feet while they move, so nothing slides. A dissolve between two poses is a
    stand-in, never the finished work.
- 25 December 2026, on the background and on other agents' work: "不要把我以前其他 agent 更新的全都忽略了" (do not ignore everything
  my other agents updated before). What went wrong: the videos he approved on 15 December showed the people walking on a
  coast whose road moved back under their feet; only the people were taken into the app, and that the coast was left out
  stood in one line of a hand-over he does not read. Ten days later he asked where it was. Since then:
  - **what he approves is the whole picture he saw.** If a part of it is not taken, he is told in the same message, in one
    plain sentence, what is left out and why;
  - before a new round, **list every branch on GitHub, the `codex/` ones too,** and say what each holds that the app does not;
  - a bare picture reads as unfinished ("毛坯房", an unfurnished flat), however tidy it is, and a person who walks while the
    ground stands still reads as walking on the spot ("原地踏步").
- 25 December 2026, on the pages behind Home: "我要改的不是主页 AI， 而是用户点进 UI 之后的理解程度" (what I want changed is how well
  people understand once they have tapped into the UI). A page is judged by what a first-time reader can say after a look at it:
  how am I, compared with what, and what do I do today (D-UI-28).
- 25 December 2026, an hour later, **what the app is for, in his words:** "这个 app 设计的初衷就是用简单的图示意象来表达一些复杂的信息，然后复杂的信息除非用户想看，不然的话
  大多数时候是放在最后优先级的" (the app was made to say complicated things with simple pictures; the complicated part comes last, unless somebody wants to see
  it). No show of rigour: "不要说去直接来一套莫名其妙的看似严谨的东西去吓唬用户". Words he named as unreadable: "Steady energy", the shares of cloudy and rain,
  "Steady, 58 ms". And **Home stays clean, as it was:** when understanding is the problem, do not add labels, hints or buttons to Home; make the page behind the
  tap answer (D-UI-28, D-UI-29). The clarity pass of 24 December had added a row of cells, a hint and three choices to Home; all three came off again.

## People

- Roger: owner and art director; makes every product call.
- The illustrator: a classmate of Roger's who paints in Procreate on iPad, and the main hand for the figure (D-UI-3,
  D-UI-13, [art collaboration note](artifacts/art-collaboration.md)).
- An animation consultant session (24 October 2026) answered Roger's questions on Live2D and skeletal animation; its
  work is on the branch `claude/animation` (the parts lab moved there with the walk; handoff [figure-animation.md](handoffs/figure-animation.md)).

## Moving to a new Claude account (26 October 2026)

What carries over: this repository (CLAUDE.md, this file, progress, decisions, plans, tools) and
`Roger1of1/longroad-privacy`. The skills used so far are built in to every account; there were no custom skills to copy.

What does not: chat history; pages published on claude.ai (the Longroad ones are copied to [artifacts/](artifacts/README.md));
the cloud environment and its connectors; session scratchpads (the Linux type-check harness is now
`tools/linux-check/app-typecheck/`).

Setting up the new account:

1. Connect GitHub as `Roger1of1` and let the Claude GitHub App reach `Roger1of1/Longroad` and `Roger1of1/longroad-privacy`.
2. Create a cloud environment with trusted network access (the old one was "Default - trusted network access"). A
   session installs Swift for the Linux checks with `tools/linux-check/setup-swift.sh`.
3. Reconnect connectors only when a task needs them (Gmail, Google Drive and Gamma were connected; the code needs none).
4. Start a session on the current work branch (see the top of [progress](progress.md)) and say: "Read CLAUDE.md, docs/working-with-roger.md and
   docs/progress.md, then continue from where the last session stopped."
