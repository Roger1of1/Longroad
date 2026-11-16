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
  14 November 2026, after a few interim lines came out in English). Only what goes to GitHub is English.
- Lead with the answer. Roger's usual questions are "现在什么情况", "大概要多久", "什么水平，实话", "能上 TestFlight
  了吗". Answer with the state, what Roger has to do, and an honest time estimate. When Roger asks for an assessment
  ("实话"), give it straight, without flattery.
- "快问快答" means one or two lines per answer.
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
- Who does what (Roger, 10 November 2026): execution goes to sub-agents (lanes) on the standard model; the main session's
  stronger model is kept for the hard problems, new ideas and architecture, and for reviewing and merging the lanes' work.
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
- The goal from 29 October 2026: finish the backend so that adapting it to the animation is the only work left ("我的目标是后端代码
  优化到只剩适配动画，其他都没事了"), and clear out whatever is outdated: docs, dead code, branches ("过时的可以都清理掉").
- 30 October 2026: put the backend first ("注重后端代码"); predictions, even estimated ones, must fit the person's own body so the
  app feels uncannily right ("就算有些预判的属性也要贴合用户的身体情况要用了觉得神奇"); and the picture must follow the body
  quickly, not hours later ("更新要快不要几个小时动画还没变"); the backend is to be ready before the UI is finished.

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
- Give the command as one copy-paste block (CLAUDE.md has the default; it pulls with `--rebase`, because a result commit
  whose push was refused stays on the Mac and a plain `git pull` then stops on "divergent branches"). A full round takes about 40 minutes, so batch
  fixes and validate them on Linux first (`tools/linux-check/run.sh`, `tools/linux-check/app-typecheck/run-all.sh`, which since
  8 November 2026 also type-checks every Mac-only test target, and `tools/figure-rig/ci-tests.sh --small-stack` for figure code).
  Since 12 November 2026 the first two also fail on slow type-checks (`tools/linux-check/typecheck-time.py`): the round on
  `78226561` lost a night to one expression the Mac's type checker rejected and Linux's accepted. Do not skip that guard
  (`LINUX_CHECK_TYPECHECK_TIME=0`) before a round.
- Never let a failure stop the work (Roger, 12 November 2026: "以后不要出现断了就停止的这种情况，你要自己知道并解决"). A Mac
  round on 78226561 failed at its compile step at midnight and nobody noticed until morning. Every Mac round now has two
  watchers: a background wait in the cloud session for the round's result commit (`Mac validation results` or `Mac compile
  check`) and a `send_later` backup check in case the session restarts. **Correction, 13 November 2026:** the `send_later`
  checks never ran in this environment: every one ended `ACCESS_DENIED` (they were deleted or disabled, the daily Xcode Cloud
  check too). The working watcher is the background wait, re-armed whenever the session reports a container restart (it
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
- Roger's 全员检查 (9 November 2026: "检查不用多检查，就是等我说全员检查的时候再去"): the 18 accessibility audits added on
  8 November run only when he asks for a full check; then add `--full-audit` to the close-out command (it implies `--ui-tests`).
- A round's logs stay on the Mac in `~/longroad-close-out-logs/<date>-<time>-<commit>/` (the newest 5 rounds; the result commit
  names the folder; `/tmp/longroad-close-out` links to the newest). When `swift test` crashes, the result commit names the test
  in flight, carries the crashed thread from the crash report (copied into that folder), and lists every test target's own
  result, re-run one by one.
- TestFlight uploads: `tools/testflight-upload.sh` (default scheme `Longroad Beta`; `--scheme "Longroad Internal"` or
  `Longroad`) archives into `~/Library/Developer/Xcode/Archives/`, so Xcode's Organizer shows it, runs the release harness
  check on the archived app, and uploads with an App Store Connect API key when one is on the Mac
  (`~/.appstoreconnect/private_keys/AuthKey_<KEY ID>.p8`, IDs in `~/.config/longroad/asc.env`; never in the repository).
  Without a key it stops after the archive and prints Roger's steps: Organizer → Distribute App → TestFlight Internal Only.
  The build number must be above the last upload's (`docs/release/builds.md`; add the row the script prints).
- More than one GitHub account is signed in to `gh` on Roger's Mac. If a pull or push from the Mac fails, check that
  `Roger1of1` is the active account (`gh auth switch --user Roger1of1`).
- In October 2026 the Mac ran macOS 15.7 and Swift 6.2.4; the upgrade plan is
  [release/xcode27-upgrade-and-energy.md](release/xcode27-upgrade-and-energy.md).

## Product taste

Summaries in Roger's words where possible; the decisions themselves are in the linked documents.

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
- All final art is hand-made, with no AI imagery (D-UI-2). Generated icon rounds were rejected as "AI 味太重" and "太丑"
  (D-UI-11).
- Privacy is a selling point: no third-party analytics, crash or other SDKs, and the privacy label stays "Data Not
  Collected" (8 October 2026; CLAUDE.md).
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
