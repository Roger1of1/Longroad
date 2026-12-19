# Longroad UI text audit: secondary labels, captions, helper lines

Read-only audit of branch `claude/sleepy-meitner-fcf9up` at `5969c948`, the night of 25 November 2026 (Seattle; 26 November UTC),
against D-UI-22. Nothing in the app was changed by it. It is a proposal: rows marked **[decided]** wait for Roger, and the rest
are applied screen by screen after his look.

> **Roger's decisions, 28 November 2026, about 13:00 Seattle** (after the before and after mockups of section 4's L1 to L14;
> docs/progress.md, "The UI text pass"). His words:
> "首先那个开始专注的现在就挺好，然后那个就是专注结束页专注时的进度，这个 UI 做的还是有点，就是有点令人困惑……但是专注功能不是我们的主推功能，我们主推是动画，所以也不用改太多。那目前这样的话就就先改吧"
> ("Start focus is fine as it is; the end page and the progress during focus are a little confusing… but focus is not our lead
> feature, the animation is, so it need not change much. As it is now, make the changes"). Decided and done on
> `claude/ui-text-pass`:
>
> - **L1:** the scene Home's why line is removed. **L6:** the picture glosses are removed (on the metric pages only the "In the
>   picture" sentence). **L12:** the tour's example uses Home's notes; the sky card's title is removed. **L13:** the focus card's
>   progress word is VoiceOver's only. **L14:** the end sheet's cost sentence title and caption are removed.
> - **L3** ("Start focus" and its first-use lines) and **L4** (the handle's caption for the first three openings): no change.
> - Every other row is not part of that pass and stays a proposal. In focus nothing else changes.
>
> The rows touched carry a bold note in their class or decisions cell.

- **Rule tested:** Roger, 25 November 2026: "Avoid unnecessary secondary labels and descriptions. Let the layout do the
  explaining."
- **Sources:**
  - `Shared/Localizable.xcstrings` (997 keys), `App/InfoPlist.xcstrings`, `App/AppShortcuts.xcstrings`;
  - the views that use them;
  - `Sources/WidgetCore/WidgetCopy.swift` (the widget copy lives in Swift, not in a catalog);
  - the screenshots in `docs/ui-screenshots/`;
  - D-UI-1 to D-UI-21;
  - `docs/plans/2026-11-13-product-v3.md` and `docs/plans/2026-11-21-ui-plan.md` (U-1 to U-12).

**Classes:**

- **KEEP:** the text is an amount, a unit, a time, a saved or progress state, a payment or deletion consequence, a legal or
  privacy statement, or something the layout cannot show.
- **REMOVE:** the layout, the title or the control already says it.
- **REWRITE:** the text exists because a control or the layout is unclear. The table says what the control or layout should
  become.

A row marked **[decided]** touches an element that Roger or the lead settled in a named decision. Before acting on it, ask
Roger.

## 1. Summary

**How much text there is.** The catalog holds 997 keys:

- 943 of them can be seen on screen;
- 34 are VoiceOver-only labels and hints;
- 20 are App Intents and Siri metadata.

The visible English strings come to about 5,500 words. 156 visible strings are 60 characters or longer. Most of them sit in four
places:

- Settings › Data: 29 strings, nearly all import, export and error results;
- the Recovery page: 16 (its conclusion sentences);
- the onboarding's last page: 10;
- the Energy page: 8.

Some long text lives outside the catalog: the Methods chapters, the notification bodies and the privacy policy (AppCore). This
audit treats them as reference text.

**The main patterns of excess:**

1. **Saying one thing two to four times on one screen.**
   - The scene Home's why line repeats two of the notes word for word ("Recovery is steady" and "Recovery · Steady").
   - Every metric page has a small-caps header label that equals the page title, then a gloss line.
   - The Recovery page says the state as "Steady", as "Gentle slope. Inside your own usual range.", as a band with a "Your
     usual" bracket and as a circled tier with two words.
   - The Day so far page says the bedtime projection four times.
   - Body age says "Likely range" three times, and "Compared with people your age and sex" twice.
   - The paywall lists what stops after the trial twice.
   - The Notifications onboarding page shows the word "Notifications" as its label and again as its title.
2. **Captions that describe the control next to them.** Examples: "Starts when you tap Start free trial", "One tap. You can turn
   this off in Settings", "Shown only when you ask", "Pick how you feel first", "Turn this on if you train most weeks".
3. **"You can change this in Settings" reassurances (six strings).** "Not now" and "Skip" already say this.
4. **How-it-works prose where a person expects an action.** Detail-page glosses, "What it means today" sentences that describe
   the method ("Your place on the road follows today's steps"), and the lead paragraphs of VO₂ max, Alert layers, Device changes
   and Walk rhythm. This text belongs in the folded "How it's figured" section or in Methods.
5. **Three words for one state.** The Recovery word ("Steady"), the picture word ("Gentle slope") and the action word ("Steady",
   which is "稳着来" in Chinese, while the same page's headline says "平稳"). On top of these come the picture glosses ("the
   slope", "the sky").
6. **Instructions where a button should be.**
   - "Answer 'How do you feel?' and the figure follows" is text, not a button.
   - "Connect WHOOP" and "Your free trial ends within a day" are drawn in the verdict's type but are hidden buttons.
   - The night-data page shows two source cards that look like choices but cannot be tapped.

**What should stay:**

- every amount, unit and time stamp;
- saved states ("Noted 2:40 PM", "Connected", "Access requested");
- the trial and payment terms (one copy each);
- everything on the delete-all sheet, the WHOOP disconnect dialog and the passphrase warning;
- the wellness disclaimer;
- the on-device statement where Health access is asked for;
- the Health purpose strings;
- "Data by WHOOP".

**Count over the tables below:** 300 classified rows (a row is one key or one family of keys).

- KEEP: 163 (54%);
- REMOVE: 87 (29%);
- REWRITE: 50 (17%).

Most REWRITE rows replace a sentence with a button label or a direct label on a drawing.

## 2. Per screen

Placeholders (`%@`, `%lld`) are shown as in the catalog. A key with `*` stands for its family.

### 2.1 Home, scene version

Internal and Beta builds. After U-1 it becomes the only Home. Screenshots: `home-scene_*`, `home-scene-firstRun_*`.

| key | English | zh-Hans | where it shows | class | reason | proposed change |
|---|---|---|---|---|---|---|
| `scene.why.*` (16 keys: `lead.*`, `clause.*`, `alone.*`, `both`, `single`) | "Recovery is steady, and your energy is clear until 2:39 PM." | 恢复得平稳，下午 2:39 前精力都好。 | Under the verdict, every day | REMOVE **[decided: D-UI-19 item 2]** **Done 28 Nov (L1): the why line removed; the notes stay as they are.** | It says the Recovery note ("Recovery · Steady") and the Energy note ("Energy · Clear until 2:39 PM") again, 200 pt higher on the same screen. When the notes become a list (large text), the list sits right under it. | Drop the why line; the notes, tied to the picture, are the "why". If Roger keeps the why line, make the notes name-only instead (this touches D-UI-20 item 2). The two decisions overlap, and only one of them should stay. |
| `home.notebook.name.*` + `scene.annotation.separator` + value | "Energy · Clear until 2:39 PM", "Recovery · Steady", "Day so far · 62%" | 精力 · 晴到 下午 2:39 … | Notes on the picture | KEEP **[decided: D-UI-20 item 2]** | Each note is a name and its value or state. | none |
| `home.figureAge.*` | "An old-timer's day" | 老人的一天 | Note by the figure's head | KEEP | State | none |
| `scene.annotation.pending` | "Not yet" | 还没有 | Note value while pending | KEEP | State | none |
| `scene.notebook.handle` | "Swipe up for the Notebook" | 上滑打开笔记本 | Under the handle until the Notebook has been opened 3 times | REWRITE **[decided: U-5]** **Roger, 28 Nov (L4): no change; the caption keeps its three openings.** | It describes a gesture. A first-time user wants to know where the tap leads, not how to swipe. | Label the handle "Notebook" / "笔记本", always shown, as a button name with a ⌃ grabber. The gesture then needs no instruction, and the label never expires. |
| `scene.firstRun.whenLink` | "What comes when ›" | 什么时候有什么 › | First run, under the verdict | KEEP **[decided: U-1 step 1]** | A link that names its page | none |
| `scene.example.link` | "See an example ›" | 先看示例 › | First run | KEEP | A link | none |
| `scene.firstRun.fetchingHistory`, `scene.firstRun.waitingForFirstScore`, `onboarding.finale.history.title.*` | "Getting your history" / "Your first hillside arrives after tomorrow morning's data" | 正在取回你的历史数据 / 明早的数据到了，第一幅山坡就会出现 | In the verdict's place on the first run, with the backfill rule | KEEP **[decided: D-UI-10 backfill line]** | Progress state | none |
| `scene.setup.connectWhoop`, `.reconnectWhoop`, `.completeProfile` | "Connect WHOOP" / "Add birthday and sex in Health" | 连接 WHOOP / 去健康 app 填生日与性别 | In the verdict's place, verdict type, a plain-styled button that opens Settings | REWRITE | A first-time user reads this as the day's sentence, not as a button. It also opens Settings, not the WHOOP page. | Draw it as a pen-outlined button under the verdict that opens the WHOOP page (or Health) directly. |
| `scene.trialEndingSoon` | "Your free trial ends within a day" | 免费试用将在一天内结束 | In the verdict's place, a hidden button to the paywall | REWRITE (keep the sentence) | A payment consequence, so the sentence stays, but the tap target is invisible. | Keep the sentence and add a visible pen link "Unlock" next to it. |
| `scene.notice.startFailed`, `.endFailed`, `.ratingNotSaved` | "Couldn't start. Try again in a moment." | 没能开始，稍后再试 | In the verdict's place | KEEP | Error state | none |
| `focus.start` | "Start focus" | 开始专注 | Foot strip, primary button | REWRITE **[decided: D-UI-10 A1/E1, D-UI-15 item 5]** **Roger, 28 Nov (L3): no change; "Start focus" stays.** | A first-time user cannot say what "focus" starts: a 40-minute reading stretch, then a walk. U-10 moved the explanation to first use, so it costs text later. | Name what happens: "Start reading · 40 min" / "开始读书 · 40 分钟" (today's tier from the walk rhythm); "Start exercise focus" when a workout is running. Then `focus.firstUse.body` can go. |
| `scene.link.checkIn` | "How do you feel?" | 感觉怎样？ | Foot strip | KEEP | A question that is its own button | none |
| `scene.notes.*` hints, `scene.setup.hint`, `scene.trialEndingSoon.hint` | "Opens Settings" | 打开设置 | VoiceOver only | KEEP | Not visible | Update the hints if the targets change (rows above). |

### 2.2 Home, classic version

Release build until U-1 step 3 deletes it. Screenshots: `home_*`, `home-more_*`, `home-firstRun_*`.

| key | English | zh-Hans | where it shows | class | reason | proposed change |
|---|---|---|---|---|---|---|
| `home.today.label.today`, `home.today.label.now` | "Today" / "Now" | 今天 / 现在 | Margin label beside the verdict | REMOVE | The date is the header line above it. | none |
| `scene.summary.*` (13 keys) | "Gentle slope · Clear · 62% of today's road" | 缓坡 · 晴 · 今天的路走了 62% | Line under the verdict | REWRITE **[decided: D-UI-14 item 1; D-UI-19 item 2 replaced it on the scene Home]** | It names the picture's code. D-UI-19 found that unclear, yet Release users still see it. | Until U-1 step 3, use the scene Home's plain names ("Recovery · Steady · Day so far 62%"), or drop it. |
| `scene.notes.toggle` | "Notes ›" | 笔记 › | Under the verdict | KEEP | A control | none |
| `home.entry.*.label` | "Recovery", "Energy today", "Energy now", "You, today", "Day so far", "Body age" | 恢复 … | Entry labels | KEEP | Names | none |
| readout titles (`home.slope.title.*`, `home.weather.until.*`, `home.energy.band.*`, `home.road.title`) | "Gentle slope · Steady", "Clear until 2:39 PM" | 缓坡 · 稳着来 … | Entry sentences | KEEP | State | none |
| stamps: time, `home.slope.since`, `home.energy.estimated`, `home.energy.noted*`, `home.stamp.notYet` | "Since Sat, Oct 10", "Estimated", "Noted 2:40 PM" | %@ 起 / 估计 / %@ 记下 | Entry stamps | KEEP | Time and source state | none |
| `home.energy.estimated.until` | "From your sleep and the time of day, until 2:39 PM" | 按你的睡眠和时段估计，到 %@ 为止 | Energy now entry, context | REWRITE | The source is already in the "Estimated" stamp. | "Until 2:39 PM" (`home.energy.until`) |
| `home.energy.unknown.context` | "Answer "How do you feel?" and the figure follows" | 回答"感觉怎样？"，小人就跟着变 | Energy entry when unknown | REWRITE | An instruction to press a button that sits elsewhere | Put a "How do you feel?" pen link in the entry itself. |
| `home.energy.wait.context` | "Follows your answers and last night's sleep" | 跟着你的回答和昨晚的睡眠 | Energy entry while pending | REMOVE | Method text; "Not yet" is the state. | Move to the Energy page's "How it's figured". |
| `home.figureAge.pending.context` | "Set each morning once last night is in." | 每天早上昨晚的数据进来后定一次。 | You, today entry, pending | REMOVE | Method text | Already in `detail.figureAge.how` |
| `home.road.wait.context` | "After the sync" | 同步之后 | Day so far, pending | REMOVE | Adds nothing to "Waiting for today's first data". | none |
| `home.bodyAge.calibrating.context` | "Checks in progress" | 校准进行中 | Under "Calibrating" | REMOVE | Repeats the title | none |
| `home.bodyAge.hidden` + `home.bodyAge.reveal` | "Hidden for privacy" + "Tap to show" | 为隐私遮住了 + 点一下显示 | Body age entry, under a hatched veil | REWRITE **[decided: D-UI-12 item 1, D-UI-10 item 3]** | Two lines for one control | One veil button labelled "Show body age" / "显示身体年龄" (the text already used as its VoiceOver label). |
| `home.bodyAge.updatesMondays`, `home.bodyAge.range`, `.earlyRange`, `.earlyEstimate` | "Updates Mondays", "Range 31–35" | 每周一更新 / 区间 31–35 | Body age entry | KEEP | Schedule and amounts | none |
| `home.road.slept`, `.sleepNotIn`, `.stepsOnly` | "Slept 7 h 20 min" | 睡了 7 小时 20 分 | Day so far entry | KEEP | Amount and state | none |
| `home.note.usual`, `detail.weather.then.*` | "Your usual", "Then cloudy" | 你的平常 / 之后转多云 | Hand notes on the micro drawings | KEEP | They label the band and the next stretch. | none |
| `locked.*` | see 2.15 | | Locked Home | | | |

### 2.3 Notebook hub

Today and Last 7 days. Screenshots: `notebook_*`, `notebook-week_*`.

| key | English | zh-Hans | where it shows | class | reason | proposed change |
|---|---|---|---|---|---|---|
| `home.notebook.title` + date | "Notebook Thu, Oct 15" | 笔记本 10月15日 周四 | Sheet title | KEEP | none | none |
| `home.notebook.tab.*` | "Today" / "Last 7 days" | 今天 / 最近 7 天 | Tabs | KEEP | Controls | none |
| `home.notebook.when.now` + time | "Now 10:30 AM" | 现在 上午10:30 | Group caption over the Energy card | REWRITE **[decided: D-UI-19 item 4, groups by time scale]** | The order of the cards shows the grouping. Only the time is information. | Drop the caption; the reading time becomes the Energy card's stamp. |
| `home.notebook.when.today`, `.lastNight`, `.longer` | "So far today", "Last night", "Longer" | 到现在 / 昨晚 / 长期 | Group captions | REMOVE **[decided: D-UI-19 item 4]** | "So far today" sits over one card named "Day so far". The others group what the order already groups. | Keep the order and a slightly larger gap between groups. |
| `home.notebook.word.*` | "the sky", "the road", "the slope", "the figure" | 天空 / 路 / 坡 / 人物 | Second word of each card's name | REMOVE **[decided: D-UI-19 item 6]** **Done 28 Nov (L6).** | The scene Home's notes now name these parts in the picture with the plain names ("Energy" by the sun), so the gloss no longer connects anything new. | Plain name only |
| Energy card sub (`home.energy.estimated.until` / `energyStamp`) | "From your sleep and the time of day, until 2:39 PM" | 按你的睡眠和时段估计，到 下午2:39 为止 | Energy card | REWRITE | It tells the source, while the number "4 h 10 m" next to it has no meaning on its own. | Sub becomes "Clear until 2:39 PM" (the forecast in words), which explains the 4 h 10 m. "Estimated" or "Noted 2:40 PM" moves to the stamp. |
| bar segment words, axis times | "Clear / Cloudy / Rain", "10:30 AM … 11:29 PM" | 晴 / 多云 / 有雨 | Energy bar | KEEP | Data labels | none |
| `home.notebook.when.now` on drawings | "now" | 现在 | Bar and road-chart marker | REMOVE | The axis starts at the time printed under it. | none |
| `home.road.title`, steps value, `home.road.slept`, `detail.road.about` | "62% of today's road", "6,240 steps", "Slept 7 h 20 min", "~9,100" | 今天的路走了 62% / 6,240 步 / 约 9,100 | Day so far card | KEEP | Amounts | none |
| Recovery sub (`ReadoutText.tierSlopeWord`) | "Gentle" | 缓坡 | Under "Steady" | REMOVE **[decided: D-UI-19 item 6]** **Done 28 Nov (L6): the card has no sub line.** | The picture word glosses the plain word, which is a second vocabulary. | none |
| `home.note.usual` | "Your usual" | 你的平常 | Hand note on the band | KEEP **[decided: D-UI-19 item 7]** | Legend of the recurring drawing | none |
| You, today sub (`home.figureAge.reason.*`) | "A shorter night than usual." | 昨晚比平常睡得少。 | You, today card | KEEP | The reason, which cannot be seen elsewhere | none |
| `home.bodyAge.hidden` + `home.bodyAge.reveal` | "Hidden for privacy" + "Tap to show" | 为隐私遮住了 + 点一下显示 | Body age card | REWRITE **[decided: D-UI-12 item 1]** | As in 2.2 | One veil button "Show body age" |
| `home.bodyAge.updatesMondays`, `home.bodyAge.range` | "Updates Mondays", "Range 31–35" | 每周一更新 / 区间 31–35 | Body age card | KEEP | Schedule and amounts | none |
| `home.notebook.week.range` | "Oct 9 to Oct 15, against your own usual" | 10月9日 至 10月15日 · 和你自己的平常比 | Week tab header | REWRITE | ", against your own usual" repeats the legend under the ledger. | Keep the dates only. |
| `home.notebook.week.legend` | "Dashed lines are your usual." | 虚线是你的平常水平。 | Under the ledger | REWRITE | A legend for one mark | A direct hand note "your usual" on the first dashed line, as the cards do. Drop the sentence. |
| `home.notebook.word.figureAge`, `.slope` (week rows) | "You / the figure", "Recovery / the slope" | 你 人物 / 恢复 坡 | Row labels | REMOVE **[decided: D-UI-19 item 6]** **Done 28 Nov (L6): "You", "Recovery".** | Gloss | none |
| `home.unit.steps` (week row) | "Steps / steps" | 步数 / 步 | Steps row | REMOVE | The name already says steps. | none |
| `home.notebook.week.hours` | "Sleep / hours" | 睡眠 / 小时 | Sleep row | KEEP | Unit | none |
| `home.notebook.week.empty` | "Nothing to show for the last 7 days yet." | 最近 7 天还没有数据。 | Empty week | KEEP | State | none |

### 2.4 Metric pages: parts every page shares

Product v3 anatomy, D-UI-19 item 5. `DetailSheetFrame`, `DetailAnatomy`.

| key | English | zh-Hans | where it shows | class | reason | proposed change |
|---|---|---|---|---|---|---|
| `home.entry.*.label` as sheet label | "RECOVERY", "ENERGY", "DAY SO FAR", "YOU, TODAY", "BODY AGE" | 恢复 … | Small caps beside the mark, above the title | REMOVE **[decided: D-UI-9 label + stamp record]** | The page title one line below says the same word ("Recovery"; "Energy" over "Energy today"). | Keep the mark and the stamp ("Since Sat, Oct 10", "Updated Mon, Oct 12"). |
| `detail.gloss.slope` | "How your body is coping, from your heart overnight. In the picture: the slope." | 身体扛得怎么样，看的是你夜里的心跳。在画里：坡的陡缓。 | Under the page title | REMOVE **[decided: D-UI-19 item 5]** **Done in part 28 Nov (L6): only "In the picture: the slope." removed; the first sentence stays.** | The hero caption gives the source; "What it means today" gives the meaning; "In the picture: the slope" is the picture gloss. | Move the first clause to "How it's figured". |
| `detail.gloss.energy` | "How much you have in the tank, now and through today. In the picture: the sky." | 现在和今天接下来，你还有多少劲。在画里：天空。 | Energy page | REMOVE **[decided: D-UI-19 item 5]** **Done in part 28 Nov (L6): only "In the picture: the sky." removed; the first sentence stays.** | The hero (now) and "Rest of today" chart show it. | none |
| `detail.gloss.road` | "How far through today's movement you are. In the picture: where you stand on the road." | 今天的活动量走到哪了。在画里：你站在路上的位置。 | Day so far page | REMOVE **[decided]** **Done in part 28 Nov (L6): only "In the picture: …" removed; the first sentence stays.** | "62% of today's road" says it. | none |
| `detail.gloss.figureAge` | "Today's body against your own recent days. In the picture: the figure." | 今天的身体，和你自己最近这些天比。在画里：人物。 | You, today page | REMOVE **[decided]** **Done in part 28 Nov (L6): only "In the picture: the figure." removed; the first sentence stays.** | The "Against your usual" rows and the week strip show it. | none |
| `detail.gloss.bodyAge` | "The slow picture, over months. Compared with people your age and sex." | 慢慢变化的那一面，按月看。和同龄同性别的人比。 | Body age page | REMOVE **[decided]** | The second sentence is printed again as the hero caption; "Updated" and "Last 12 weeks" give the time scale. | none |
| `detail.section.means` | "What it means today" | 对今天意味着什么 | Card caption | KEEP **[decided: D-UI-19 item 5]** | The card's own heading | Its contents are in the page tables below. |
| `detail.section.how`, `detail.section.source`, `detail.source.*`, `detail.source.dataByWhoop` | "How it's figured ›", "Data source ›", "Data by WHOOP" | 怎么算的 / 数据来源 / 数据来自 WHOOP | Folded rows at the foot | KEEP **[decided: D-UI-10, WHOOP readings name their source]** | The method lives here, folded. The WHOOP attribution stays. | This is where the removed glosses and method sentences go. |
| `detail.stamp.onHold` | "On hold" | 暂停中 | Stamp | KEEP | State | none |

### 2.5 Recovery page

Screenshots: `detail-slope_*`.

| key | English | zh-Hans | where it shows | class | reason | proposed change |
|---|---|---|---|---|---|---|
| `home.notebook.recovery.*` | "Steady" | 平稳 | Hero state | KEEP | State | none |
| `detail.slope.sub.within`, `.above`, `.below` | "Gentle slope. Inside your own usual range." | 缓坡。在你自己的平常范围内。 | Under the state | REMOVE | "Gentle slope" is the picture word, and "inside your usual range" is drawn right below as a dot inside a band bracketed "Your usual". | none |
| `detail.slope.caption`, `.caption.sdnn` | "Heart rate variability, 7-night average" | 心率变异性，7 晚均值 | Under "46 ms" | KEEP | Says what the number is | none |
| `detail.slope.range.note` | "Your usual" | 你的平常范围 | Bracket hand note | KEEP | Legend of the band | none |
| `detail.slope.tier.*` (picture word + action word) | "Flat / Go", "Gentle / Steady", "Uphill / Care", "Steep / Recover" | 平地 放开走 / 缓坡 稳着来 / 上坡 悠着点 / 陡坡 歇一歇 | Four-tier scale, current tier circled | REWRITE **[decided: D-UI-10 item 7, tier names and verbs written once here; D-UI-19 item 6]** | Two more words per tier on top of the hero's "Steady". In Chinese the circled "稳着来" differs from the hero's "平稳". | One word per tier, the page's own word (Fully recovered / Steady / A bit strained / Strained), with the drawings. The action stays in the "means" card. |
| `detail.slope.means.*` | "Your body is handling things as usual." | 身体和平常一样扛得住。 | "What it means today" | REMOVE | It repeats "Steady" and the Home why line. | Keep only the action. |
| `detail.slope.action.*` | "A normal day." / "Go gently today." | 平常的一天。/ 今天悠着点。 | "What it means today" | KEEP | The one actionable line | none |
| `detail.slope.chart.title` | "Last 28 nights" | 最近 28 晚 | Above the chart, beside the 7 / 28 / 90 control | REMOVE | The selected "28" in the control says it. | none |
| `detail.span` | "Sep 17 – Oct 14" | 9月17日 – 10月14日 | Under the chart title | KEEP | Dates | none |
| hand note on chart (`detail.slope.note.*`) | "Within your usual" | 在平常之内 | On the chart | REMOVE | Third statement of the same fact; the legend names the band. | none |
| `detail.legend.usualRange`, `.average`, `.eachNight` | "Usual range", "7-night average", "Each night" | 平常范围 / 7 晚均值 / 每一晚 | Chart legend | KEEP | Three marks need a key. | none |
| `detail.slope.chart.reading`, `.partial`, `.unavailable` | "Reading the last 90 nights", "20 of 28 nights" | 正在读取最近 90 晚 … | Chart status | KEEP | Progress and amount | none |
| `detail.slope.fact.*` | "Your usual range 41–55 ms", "Sleeping heart rate 52 bpm" | 你的平常范围 / 睡眠心率 | Fact rows | KEEP | Amounts | none |
| `detail.slope.how`, `.conclusion.*`, `.drawing.*` | "We compare your last 7 nights of HRV with your own past 4 weeks…" | 把你最近 7 晚的心率变异性和你自己过去 4 周比… | Folded "How it's figured" | KEEP | Method, folded | none |
| `detail.slope.wait.lead.*`, `detail.slope.why`, `.why.body` | "Last night's data hasn't come in yet, so today's reading is on hold." / "Why it waits" + paragraph | 昨晚的数据还没进来，今天的读数先等一等。 | Waiting state | KEEP (lead) / REWRITE (why) | The lead is a state. The "Why it waits" paragraph is method. | Fold "Why it waits" into "How it's figured". |

### 2.6 Energy page

Screenshots: `detail-weather_*`.

| key | English | zh-Hans | where it shows | class | reason | proposed change |
|---|---|---|---|---|---|---|
| `detail.weather.forecastAt` | "Forecast at 10:24 AM" | 10:24 的预报 | Stamp | KEEP | Time | none |
| `home.entry.weather.label` (title) | "Energy today" | 今天的精力 | Page title | KEEP | Title (the "ENERGY" label above it goes, 2.4) | none |
| `home.energy.band.*` + `home.weather.until.*` | "Plenty of energy" / "Clear until 2:39 PM" | 精力充沛 / 晴到 下午2:39 | Hero state and sub | KEEP | Now versus forecast | none |
| `detail.weather.caption.*` | "Focus time left before the next dip" | 下一个低谷之前还能专注多久 | Under "4 h 10 m" | KEEP | Says what the number is | none |
| `detail.weather.chart.title` | "Rest of today" | 今天余下的时段 | Above the bar | REMOVE | The bar runs from "Now" to the evening, which shows it. | none |
| `detail.energy.means.*` | "Do the demanding work before 2:39 PM." | 费脑的事放在 下午2:39 之前。 | "What it means today" | KEEP | Action | none |
| `detail.energy.row.now` + `energyStamp` + note | "Right now · Estimated · From your sleep and the time of day, until 2:39 PM" | 现在 · 估计 · 按你的睡眠和时段估计… | Fact row | REWRITE | The note repeats the stamp and the hero sub. | "Right now · Estimated" |
| `detail.weather.then.*` + `detail.weather.untilTime` | "Then cloudy 2:39 PM · Until 8:29 PM" | 之后转多云 · 到 下午8:29 | Fact rows | KEEP | Times | none |
| `detail.energy.lead.reported` | "From your answer. The figure walks with this energy until it expires." | 来自你的回答。到时效结束前，小人都按这份精力走。 | Hero sub when noted | REWRITE | Method text | "Noted 2:40 PM · until 6:40 PM" (time and state) |
| `detail.energy.lead.estimated` | "No recent answer, so this is estimated from your sleep and the time of day." | 最近没有回答，所以这是按你的睡眠和时段估计的。 | Hero sub when estimated | REWRITE | Method text | "Estimated", with a "How do you feel?" pen link |
| `detail.energy.lead.unknown`, `.expired` | "No answer yet today, and no estimate without last night's sleep." | 今天还没有回答，没有昨晚的睡眠也估计不了。 | Hero sub when unknown | REWRITE | It describes a missing input while the fix is a button somewhere else. | A "How do you feel?" button on the hero card |
| `detail.energy.lead.heldBack`, `home.energy.heldBack` | "Your body is recovering today, so the figure is kept steady at most." | 今天身体在恢复，所以小人最多保持平稳。 | Hero sub on strain days | KEEP | A cap the person cannot see otherwise | none |
| `detail.weather.accuracy`, `detail.weather.ratings`, `detail.weather.bar.*` | "How often it's right", "12 of your energy answers", "This forecast / Always cloudy / Same as last stretch" | 准不准 / 你的 12 次精力回答 … | Accuracy section | KEEP | Evidence with amounts | none |
| `detail.energy.how`, `detail.weather.how`, `detail.weather.wait.lead` | (method paragraphs) | | Folded / waiting | KEEP | Folded method | none |

### 2.7 Day so far page

Screenshots: `detail-road_*`.

| key | English | zh-Hans | where it shows | class | reason | proposed change |
|---|---|---|---|---|---|---|
| `home.road.title` | "62% of today's road" | 今天的路走了 62% | Hero | KEEP | Amount | none |
| `detail.road.sub.pace` | "On pace for about 9,100 steps by bedtime." | 照这个节奏，睡前大约 9,100。 | Hero sub | REMOVE | The projection is said four times: this sub, "~9,100" on the chart, the "At today's pace" hand note and legend, and the "By bedtime" row. | Keep the chart label and the row. |
| `detail.road.caption` | "Steps so far today" | 今天到现在的步数 | Under "6,240 steps" | REMOVE | The unit "steps" and the title "Day so far" say it. | none |
| `detail.road.chart.title` | "Steps today" | 今天的步数 | Chart caption | REMOVE | Same | none |
| hand note `detail.legend.atPace` + legend `detail.legend.stepsSoFar`, `.atPace` | "At today's pace", "Steps so far" | 按今天的步速 / 到现在的步数 | Chart | REWRITE | The hand note and the legend say the same thing. | Keep the legend, or the hand note, not both. |
| `detail.road.fact.byBedtime` + `.byBedtime.sub` | "By bedtime ~9,100 · At today's pace, by 11:29 PM" | 到睡前 · 按今天的步速，到 下午11:29 | Fact row | KEEP (shorten) | Amount and time | "By 11:29 PM · ~9,100" |
| `detail.road.fact.slept` | "Slept 7 h 20 min" | 睡了 | Fact row | KEEP | Amount | none |
| `detail.road.means` | "Your place on the road follows today's steps." | 你在路上的位置跟着今天的步数走。 | "What it means today" | REMOVE | Method, not meaning; it is in `detail.road.how`. | If nothing remains, drop the card on this page (touches D-UI-19 item 5). |
| action line (the verdict) | "A 25-min walk will do" | 走 25 分钟就好 | "What it means today" | KEEP | Action | none |

### 2.8 You, today page

Screenshots: `detail-figureAge_*`.

| key | English | zh-Hans | where it shows | class | reason | proposed change |
|---|---|---|---|---|---|---|
| `home.figureAge.*` + `home.figureAge.reason.*` | "An old-timer's day" / "A shorter night than usual." | 老人的一天 / 昨晚比平常睡得少。 | Hero | KEEP | State and reason | none |
| `detail.figureAge.week` | "The last seven days" | 最近七天 | Strip caption | KEEP | Time span | none |
| `detail.figureAge.letter.*` | "C / G / O" | 小 / 大 / 老 | Letters under the seven heads | REMOVE | The painted heads show the age; VoiceOver has `detail.figureAge.day.*`. | none |
| `detail.figureAge.means.*` | "It resets each morning." / "A light, quick day." / "An ordinary day for you." | 每天早上重新算。/ 轻快的一天。/ 对你来说是平常的一天。 | "What it means today" | REMOVE | They repeat the title or describe the method. | Keep the actions. |
| `detail.figureAge.action.*` | "An earlier night tonight changes tomorrow's figure." / "Use it." | 今晚早点睡，明天的人物就会变。/ 趁状态好，用起来。 | "What it means today" | KEEP | Action | none |
| `detail.figureAge.parts`, `.part.*`, `.better`, `.below`, `.about` | "Against your usual: Last night's heart · Below your usual" | 和你的平常比 … | Rows | KEEP | Information | none |

### 2.9 Body age page

Screenshots: `detail-bodyAge_*`, `detail-bodyAgeShown_*`. The `detail-bodyAgeCalibrating_*` screenshot shows the hidden state, not the calibrating one, so the calibrating rows below come from the code.

| key | English | zh-Hans | where it shows | class | reason | proposed change |
|---|---|---|---|---|---|---|
| `detail.bodyAge.updated` | "Updated Mon, Oct 12" | 10月12日 周一 更新 | Stamp | KEEP | Time | none |
| `home.bodyAge.*` titles | "On par with your peers" | 与同龄人持平 | Hero | KEEP | State | none |
| `detail.bodyAge.sub.range` | "Likely range 31 to 35." | 大概在 31 到 35 岁之间。 | Hero sub | REMOVE | The range is also in the chart band, its legend and the "Likely range 31–35 yrs" row. | none |
| `detail.bodyAge.caption` | "Compared with people your age and sex" | 和你同龄同性别的人相比 | Under "33 yrs" | KEEP | Says what the number is (the gloss copy goes, 2.4) | none |
| `detail.bodyAge.early.caption` | "Early estimate while it calibrates" | 校准期间的早期估计 | Under the number, early | REWRITE | "while it calibrates" is said by the checks section. | "Early estimate" (`home.bodyAge.earlyEstimate`) |
| `detail.bodyAge.chart.title`, `.yourAge`, `detail.legend.bodyAge`, `.likelyRange` | "Last 12 weeks", "Your age", "Body age / Likely range" | 最近 12 周 … | Chart | KEEP | Data labels | none |
| `detail.bodyAge.fact.yourAge` + `.fact.calendar` | "Your age 36 yrs · By the calendar" | 你的年龄 · 按日历 | Fact row | REWRITE | The note exists because the label is ambiguous. | Label "Calendar age" / "日历年龄"; drop the note. |
| `detail.bodyAge.hidden.title` | "Body age is hidden" | 身体年龄遮住了 | Hero, hidden | REWRITE **[decided: D-UI-10 item 3, veiled by default]** | Four texts describe one veil (title, box, box sub, chart label). | One hatched veil over the hero and the chart with one button "Show body age". |
| `detail.bodyAge.hidden.box`, `.boxSub` | "Hidden on Home" / "Shown only when you ask." | 首页上遮着 / 你要看才显示。 | Hero, hidden | REMOVE | Covered by the veil and its button | none |
| `detail.bodyAge.chart.hidden` | "Hidden with the number" | 和数字一起遮着 | Chart placeholder | REMOVE | Same veil | none |
| `detail.bodyAge.show`, `.hideAgain` | "Show" / "Hide on Home again" | 显示 / 首页上再遮起来 | Buttons | KEEP | Controls ("Show" becomes "Show body age") | none |
| `detail.bodyAge.moves`, `detail.bodyAge.metric.*`, `.effect.*` | "What moves it: Cardio fitness · Helps" | 什么在影响它 … | Rows | KEEP | Information | none |
| `detail.bodyAge.calibrating.lead` | "Body age needs enough data from a few slow-moving signals first. The checks below show what it's waiting for." | 身体年龄要先攒够几项慢变信号的数据。下面几道校准写着它在等什么。 | Calibrating | REMOVE | The checks section with its header and count says it. | none |
| `detail.bodyAge.checks`, `.checks.count`, `.gate.*` (names, subs, `done`, `waived`, `more`, `needsRecent`, `count`) | "What it's waiting for · 2 of 4 passed", "Scored nights · Overnight HRV and heart rate · 3 more to go" | 在等什么 · 过了 2 道，共 4 道 … | Checks | KEEP | Progress and amounts | none |
| `detail.bodyAge.gate.footnote` | "If a watch reading still hasn't come in 8 weeks after your first scored night, it stops holding things up." | 第一个打分夜之后过了 8 周… | Under the checks | REMOVE | An edge rule; method | Move to "How it's figured". |

### 2.10 First-run page ("What comes when")

Screenshots: `detail-firstRun_*`, `detail-firstRun-history_*`.

| key | English | zh-Hans | where it shows | class | reason | proposed change |
|---|---|---|---|---|---|---|
| sheet label "Recovery · Not yet" | "RECOVERY Not yet" | 恢复 还没有 | Header | REWRITE | It is opened by "What comes when", but its header says Recovery. | Header mark only, or the label "What comes when". |
| `detail.firstRun.title` | "Your first hillside arrives after tomorrow morning's data" | 明早的数据到了，第一幅山坡就会出现 | Title | KEEP | State | none |
| `detail.firstRun.lead` | "Longroad needs a few weeks to learn your normal. Until then, the slope is an unfinished sketch. That's an honest "not yet", not an error." | Longroad 要几周才能摸清你的常态… | Under the title | REMOVE | The timeline's "The first few weeks" row says it. | none |
| `detail.firstRun.history.body` | "Everything is worked out on this iPhone, and your data stays here." | 一切都在这台 iPhone 上算，你的数据也留在这里。 | Under "Getting your history" | REMOVE | The privacy line already stands where Health access is granted (onboarding, Settings › Apple Health). | none |
| `detail.firstRun.when*` | "What comes when: Tomorrow morning / The first few weeks / After about a month / Over the following months" + bodies | 什么时候有什么 … | Timeline | KEEP | Information the layout cannot give | Trim bodies to one clause each. |

### 2.11 Onboarding

Screenshots: `onboarding-*`, `public-onboarding-*`.

| key | English | zh-Hans | where it shows | class | reason | proposed change |
|---|---|---|---|---|---|---|
| `onboarding.page` | "Page 3" | 第 3 页 | Header stamp, beside the tally marks | REMOVE **[decided: D-UI-10, page numbers without total]** | The tally marks at the right show the page. | Keep the tally. |
| `onboarding.*.label` (`tour`, `night`, `health`, `notifications.title`, `whoopWrites`, `trial`, `finale`) | "THE PICTURE", "APPLE HEALTH", "NOTIFICATIONS", "FREE TRIAL", "FIRST WEEKS" | 这幅画 / Apple 健康 / 通知 / 免费试用 / 最初几周 | Small-caps page label | REMOVE **[decided: D-UI-9 label + stamp]** | Each repeats the title under it. On Notifications the label and the title are the same key. | none |
| `onboarding.laterInSettings` | "You can change this anytime in Settings." | 随时可以在设置里改。 | Footer of Health and Notifications | REMOVE | "Not now" carries it. | none |
| `onboarding.tour.lead` | "Each morning Longroad reads last night and draws your day." | 每天早上，Longroad 读昨晚的数据，画出你的这一天。 | Tour | KEEP | The one statement of what the app does | none |
| `onboarding.tour.example` | "Example" | 示例 | On the tour picture | KEEP | State | none |
| `onboarding.tour.note.*`, `.slope.note`, `.weather.note` | "Slope · Steep today", "Sky · Next few hours" | 坡度 · 今天是陡坡 / 天空 · 接下来几小时 | Notes on the example | REWRITE **[decided: D-UI-19 item 6, picture words stay in the tour]** **Done 28 Nov (L12): Home's notes for the example, "Recovery · Strained", "Energy · Clear until 2:40 PM".** | The tour teaches "Slope" and "Sky", while Home's notes say "Recovery" and "Energy". A new person learns words the first screen does not use. | Use Home's names: "Recovery · Strained", "Energy · Next few hours". |
| `onboarding.tour.weather.title` | "The sky is the next few hours" | 天空是接下来几个小时 | Card title | REMOVE **Done 28 Nov (L12): the three skies stay.** | The same as the "Sky · Next few hours" note on the picture above it | Keep the card's three weathers. |
| `onboarding.tour.slope.title` | "The slope is today's resistance" | 坡度是今天的阻力 | Card title | KEEP **[decided: D-UI-10, "slope means resistance"]** **Roger, 28 Nov (L12): stays.** | Definition | none |
| `onboarding.tour.weather.*Hint`, tier words | "Focus now / A dip ahead / Take a walk", "Flat / Go …" | 适合专注 / 低谷将至 / 起身走走 | Under each weather and tier | KEEP | Meaning per state | none |
| `onboarding.night.lead` | "Longroad draws each morning's hillside from last night's sleep and overnight readings." | Longroad 按昨晚的睡眠与夜间读数画每天早上的画面。 | Night data page | REMOVE | The tour said it. | none |
| `onboarding.night.whoop.detail`, `.appleWatch.detail` | "Overnight HRV, sleeping heart rate and sleep." / "The same, from a watch you wear to sleep." | 夜间心率变异性、睡眠心率与睡眠。/ 同样这些，来自睡觉时戴着的手表。 | Two source cards | REWRITE | The cards look like a choice but cannot be tapped. The choice is a link and a button further down. | Make the two cards the choice: tap WHOOP to sign in, tap Apple Watch to continue. Drop the details. |
| `onboarding.night.useAppleWatch`, `.useWhoop` | "Use Apple Watch at night instead ›" | 夜里改用 Apple Watch › | Link above the button | REMOVE | Replaced by the tappable cards | none |
| `onboarding.night.signInNote` | "You sign in on WHOOP's own page. You can switch sources later in Settings." | 登录在 WHOOP 自己的页面上完成。以后可以在设置里换来源。 | Under the cards | REMOVE | "Sign in with WHOOP" says it, and the second sentence is a reassurance. | none |
| `onboarding.night.whoopFooter`, `.appleWatch.footer` | "You can switch to Apple Watch later in Settings." | 以后可以在设置里换成 Apple Watch。 | Footer | REMOVE | Reassurance | none |
| `onboarding.whoop.credentialsHint`, `.redirect` | "Paste the client ID and client secret of your app in the WHOOP Developer Dashboard…" | 粘贴你在 WHOOP Developer Dashboard 里… | Developer-credential builds only | KEEP | Needed to fill the form; not in the public flow | none |
| `onboarding.whoop.outcome.*`, `onboarding.night.connected.*` | "Sign-in didn't finish. Try again when you're ready." / "Connected" | 登录没有完成… / 已连接 | Results | KEEP | State | none |
| `onboarding.night.appleWatch.wear`, `.sleepFocus` | "Wear your Apple Watch to sleep. Longroad reads your sleep and overnight readings from it." / "Turn on the Sleep Focus at bedtime so the watch can also record wrist temperature." | 睡觉时戴着 Apple Watch… / 睡前打开「睡眠」专注模式… | Apple Watch page rows | KEEP (shorten) | Instructions for things done outside the app | "Wear your Apple Watch to sleep." / "Turn on Sleep Focus at bedtime." |
| `onboarding.night.appleWatch.missing` | "A night without the watch counts as missing. Daytime parts, like your activity, keep working." | 没戴表的夜按缺失处理；白天的部分（比如活动）照常。 | Apple Watch page | KEEP (shorten) | Consequence | "No watch, no reading for that night." |
| `onboarding.health.title` + `.lead` | "Read from Apple Health" / "Longroad reads a few kinds of data from the Health app to draw your hillside." | 读取健康数据 / Longroad 从健康 app 读取几类数据来画画面。 | Health page | REMOVE (lead) | The list header and the list say it. | none |
| `onboarding.health.reasons.title` | "What Longroad reads" | 读取哪些数据 | List header | KEEP | Heads the privacy list | none |
| `onboarding.health.reason.*` | "Heart rate and resting heart rate", … | 心率与静息心率 … | List | KEEP (privacy) | What health data is read | none |
| `onboarding.health.onDevice` | "Everything is worked out on this iPhone, and your data stays here." | 一切都在这台 iPhone 上计算，数据只留在这里。 | List foot | KEEP (privacy) | Belongs at the moment of consent | none |
| `settings.profile.fromHealth` | "From Health" | 来自健康 app | Stamp on Sex and Birth year rows | REMOVE | The page is the Apple Health page. | none |
| `settings.profile.notRead`, `.missing`, `.openHealth` | "Not read yet" / "Add details in Health" | 还没读取 / 去健康 app 填写 | About you | KEEP | State and control | none |
| `settings.region.stamp` | "Age comparisons & holidays" | 年龄对照与假日 | Region row | KEEP | What the choice changes | none |
| `onboarding.health.requested`, `.unsupported` | "Access requested" | 已请求访问 | State | KEEP | State | none |
| `onboarding.whoopWrites.lead` | "WHOOP is writing steps to Health. Longroad counts steps only from Apple Watch and iPhone, but the Health app's total may count some twice." | WHOOP 在往健康 app 写步数… | Duplicate steps page | REWRITE | The table "Which steps Longroad counts" shows the first two facts. | "The Health app may count some steps twice." |
| `onboarding.whoopWrites.countedTitle`, `.counted`, `.notCounted`, `.alsoWorkouts`, `.how*`, `.openHealth` | "Which steps Longroad counts", "Counted / Not counted", "Also writes workouts", the 3 steps | Longroad 认哪些步数 … | Table and steps | KEEP | Facts and instructions for another app | none |
| `onboarding.notifications.lead` | "Longroad sends only three kinds." | Longroad 只发三类通知。 | Notifications page | REMOVE | Three cards follow. | none |
| `onboarding.notifications.*.stamp` | "Rare, any time", "Sun 8:00 PM", "During focus" | 少见，随时 / 专注时 | Card stamps | KEEP | When each arrives | none |
| `onboarding.notifications.strain.detail` | "When your nights point to unusual strain." | 夜间数据显示负荷不同寻常时。 | Strain card | KEEP | Says what "strain" means | none |
| `onboarding.notifications.weekly.detail` | "A short look back at your week." | 简短回顾你的这一周。 | Weekly card | REMOVE | The label says it. | none |
| `onboarding.notifications.focus.detail` | "A nudge to get up and walk, marked Time Sensitive." | 提醒你起身走走，标为「时间敏感」。 | Stand up card | REWRITE | Only "Time Sensitive" is new information. | "Time Sensitive" / "时间敏感" |
| trial page | see 2.15 | | | | | |
| `onboarding.finale.lead` | "Longroad needs a few weeks to learn your normal. Until then the slope is an unfinished sketch: an honest "not yet," not an error." | Longroad 要花几周学你的常态… | Last page, no history | REMOVE | The timeline's "The first few weeks" row says it. | none |
| `onboarding.finale.history.lead.today` | "Your watch already has a record of your nights. Longroad starts from there." | 你的手表里已经有夜里的记录… | Last page, history found | REMOVE | "Reading your last 90 days" right under it shows it. | none |
| `onboarding.finale.history.lead.tomorrow`, `.incomplete` | "…none from last night. Wear it tonight." | …只是昨晚没有。今晚戴着睡吧。 | Last page | KEEP | Instruction with a reason | none |
| `onboarding.finale.weeks.stamp`, `.later.stamp` | "While calibrating", "With enough data" | 校准期间 / 数据够了之后 | Timeline stamps | REMOVE | They repeat the row title and body. | none |
| `onboarding.finale.month.title` + `.month.stamp` | "After about a month · After 28 nights" | 大约一个月后 · 28 夜之后 | Timeline row | REWRITE | Two ways to say one time | Title "After 28 nights" |
| `onboarding.finale.history.*` (`reading`, `read`, `soFar`, `togo`, `onRecord`, `today`) | "Reading your last 90 days.", "19 nights so far", "After 10 more nights" | 正在读最近 90 天的记录。… | Timeline | KEEP | Progress and amounts | none |
| `onboarding.finale.note`, `.history.inAMoment`, `.history.allSet` | "See you then", "In a moment", "All set" | 明早见 / 一会儿见 / 好了 | Hand notes | REMOVE ("See you then", "In a moment"), KEEP ("All set": state) **[decided: D-UI-9/D-UI-14, hand notes allowed]** | They carry no information; the progress rule shows the state. | none |
| `onboarding.finale.disclaimer.label` + Methods disclaimer text | "Wellness reference: For general wellness only. Not a medical device…" | 健康参考 … | Last page | KEEP (legal) | Regulatory | none |

### 2.12 Focus

Session card on Home, first use, walk break, session end. Screenshots: `focus_*`, `segmentRating_*`, `sessionEnd*`.

Roger, 28 November 2026: focus is not the lead feature ("我们主推是动画"), so it changes little: L13 and L14 only (below); "Start
focus" and its first-use lines stay (L3).

| key | English | zh-Hans | where it shows | class | reason | proposed change |
|---|---|---|---|---|---|---|
| progress title (AppCore) + `focus.session.since` | "READING Since 10:30 AM" | 读段 10:30 起 | Card label + stamp | REWRITE | "Reading" repeats the title "Read till the page is full". | Keep "Since 10:30 AM" as the stamp of the title line. |
| `focus.reading.title`, `.walk.title`, `.exercise.title` | "Read till the page is full" / "Stand up and walk" / "Ends on its own when you stop" | 读到这一页写满 / 站起来走一走 / 你停下它就自己结束 | Card title | KEEP | What to do now | none |
| `focus.firstUse.body` | "When the page fills, stand up and walk, then come back to the book." | 这一页写满了，就起身走走，再回来接着读。 | First use only | REMOVE **[decided: U-10, focus taught at first use]** **Roger, 28 Nov (L3): no change; the first-use explanation stays.** | "· then walk 5 min" and the filling page say it. If Start focus names the rhythm (2.1), nothing is left to teach. | none |
| `focus.firstUse.fine` | "The lengths change a little each time, so Longroad learns which rhythm suits you. You can turn this off in Settings." | 每次读与走的时长会略有变化…可以在设置里关掉。 | First use only | REWRITE **[decided: U-10]** **Roger, 28 Nov (L3): no change.** | The first sentence is information (lengths vary on purpose, so it is not a bug). The second is a reassurance. | Keep the first sentence only, once. |
| `focus.progress.*` | "Just started / Halfway through / Almost done" | 刚开始 / 过半 / 快结束了 | Stamp under the page drawing | REMOVE visually, KEEP as VoiceOver value **[decided: D-UI-9/D-UI-10, progress only in words]** **Done 28 Nov (L13): not printed; the timer shape's VoiceOver value.** | The filling page is the progress. | Ask Roger, because it reverses "progress only in words". |
| `focus.reading.next`, `focus.walk.next` | "· then walk 5 min", "· then back to the book" | · 然后走 5 分钟 / · 然后回去读书 | After the progress word | KEEP **Done 28 Nov (L13): shown alone, "Then walk 5 min", "Then back to the book".** | Amount and next step | none |
| `focus.exercise.hint`, `.hint.whoop` | "Start your workout on your watch as usual." | 照常在手表上开始锻炼。 | Exercise card | KEEP | Instruction outside the app | none |
| `focus.exercise.note` | "No finish line" | 没有终点 | Exercise card | REMOVE | The title and the path without a finish mark say it. | none |
| `focus.segmentRating.prompt` | "How did that reading stretch feel?" | 刚才这段读得怎么样？ | Walk break | KEEP | Names the five-figure control | none |
| `focus.segmentRating.noted` | "Noted for that reading stretch: Good" | 刚才那段记下了：好 | After rating | KEEP (shorten) | Saved state | "Noted: Good" / "记下了：好" |
| `focus.endSheet.ended` + times | "FOCUS ENDED 10:02 – 11:47 AM" | 专注结束 | Sheet label | KEEP | Time | none |
| cost sentence (AppCore) | "Sat 95 min, HR a bit high, fast drop after walks" | | Sheet title | KEEP **[decided: spec 10.6 cost sentence, D-UI-10 item 16]** **Done 28 Nov (L14): removed from the sheet; the facts stay. AppCore and the Live Activity unchanged.** | It repeats the three facts below. | Ask Roger: the sentence or the facts. |
| `focus.endSheet.caption` | "What this session cost your body. It isn't a score." | 这一场花了身体多少。不是打分。 | Under the title | REMOVE **Done 28 Nov (L14).** | It explains the format; the facts are units, not points. | none |
| `focus.endSheet.fact.*`, `.unit.*`, `.stretches`, `.overUsual`, `.backToUsual`, `.aboutUsual`, `.tooSoon`, `.noWalkYet`, `.slowToSettle` | "Seated 95 min · 4 stretches", "Heart rate +8 bpm · Over your usual", "After walks ≤5 min · Back to usual" | 坐着 95 分钟 · 4 段 … | Facts | KEEP | Amounts and state | none |
| `focus.endSheet.question` | "How did this session feel?" | 这一场过得怎么样？ | Rating | KEEP | Names the control | none |
| `focus.endSheet.footnote` | "One tap. You can turn this off in Settings." | 点一下就好。可以在设置里关掉。 | Beside Skip | REMOVE | "Skip" and the five figures say it. | none |
| `focus.endSheet.noted`, `.endedByYou`, `.wrappedUp`, `.timeLimit`, `.walkNotFinished` | "Noted: Good", "Ended by you" | 记下了：好 / 你结束的 | States | KEEP | State | none |

### 2.13 Check-in sheet

Screenshots: `checkIn_*`.

| key | English | zh-Hans | where it shows | class | reason | proposed change |
|---|---|---|---|---|---|---|
| `scene.checkIn.title` + time | "CHECK-IN 8:49 PM" | 打卡 | Header | KEEP | Time | none |
| `scene.checkIn.feel.question` | "How do you feel right now?" | 现在感觉怎样？ | Title | KEEP | Names the control | none |
| `scene.checkIn.energy.question` | "And your energy?" | 精力呢？ | Second question | KEEP | Names the control | none |
| `scene.checkIn.optional` | "Optional" | 可选 | Beside the second question | REMOVE | Save turns on after the first answer alone, which shows it. | none |
| scale ends | "Dragging / Full of energy" | 拖着腿 / 精神抖擞 | Energy boxes | KEEP | Scale anchors | none |
| `scene.checkIn.pickFirst` | "Pick how you feel first" | 先选现在的感觉 | Beside the disabled Save | REMOVE | The disabled Save and the question order show it. | none |
| `scene.checkIn.slot.*` | "Evening check-in" | 晚上的打卡 | Beside Save after picking | REMOVE | The header already gives the time. | none |
| `scene.checkIn.latest`, `scene.checkIn.noted` | "Earlier today: Good", "Noted" | 今天早些时候：好 / 记下了 | State lines | KEEP | Saved state | none |
| `scene.checkIn.unwell.header` | "FEELING UNWELL" | 身体不适 | Section caption | REMOVE | It repeats the control "I'm feeling unwell". | none |
| `scene.checkIn.unwell.off` | "Off" | 没标 | Under the empty tick box | REMOVE | The empty box says it. | none |
| `scene.checkIn.unwell.on` | "On since Tue · ends by itself Tue, Nov 10" | %@ 起标着 · %@ 自动结束 | Under the ticked box | KEEP | Saved state and end date | none |
| `scene.checkIn.unwell.footer` | "Mark the days you feel unwell. Those nights stay out of your baseline, and strain alerts pause while the mark is on. It ends by itself after two weeks." | 标出身体不适的日子：那几夜不进你的基线… | Under the box | REWRITE | The first sentence repeats the control. The rest is the consequence, which cannot be seen. | "Keeps these nights out of your usual and pauses strain alerts, for up to two weeks." |
| `scene.checkIn.unwell.remove` | "Remove (marked by mistake)" | 删掉（标错了） | Button | KEEP | Deletion consequence in the label | none |
| `scene.checkIn.failure.*` | "Couldn't save. Try again." | 没记下，再试一次。 | Errors | KEEP | none | none |

### 2.14 Notification landing card

Screenshots: `landing_*`, `landingAcute_*`.

| key | English | zh-Hans | where it shows | class | reason | proposed change |
|---|---|---|---|---|---|---|
| `landing.kind.*` + `landing.stamp.night` | "STRAIN ALERT Night of Thu, Oct 8" | 负荷提醒 · 10月8日 那一夜 | Card header | KEEP | Kind and date | none |
| alert body (AppCore notification content) | "Your sleeping resting heart rate has been above…a health professional can help." | | Card body | KEEP (long, out of catalog) | Health alert with a safety line | Review the length with the notification copy, not here. |
| `landing.useful`, `.notRelevant` | "Useful / Not relevant" | 有用 / 无关 | Buttons | KEEP | none | none |
| `landing.noted.*` | "Thanks. Noted as useful." | 谢谢，记为有用。 | After answering | KEEP | Saved state | none |
| `scene.link.checkIn` on the card | "How do you feel?" | 感觉怎样？ | Inside the card | REMOVE | The same link sits in the foot strip below. | none |

### 2.15 Paywall, trial terms and the locked Home

Screenshots: `paywall_*`, `onboarding-trial_*`, `locked_*`.

**Scope:** under U-6 and the pricing baseline of 20 November 2026, all of this is redone on `claude/pricing-storekit` (yearly
$39.99 with a 14-day trial, monthly, lifetime). Make these changes there. A subscription paywall must also show, by App Store
rule 3.1.2, the price, the period, auto-renewal, how to cancel, and links to the Terms and the privacy policy. Those lines are
KEEP and cannot be cut.

| key | English | zh-Hans | where it shows | class | reason | proposed change |
|---|---|---|---|---|---|---|
| `paywall.stamp.*` | "Trial not started", "Free trial · ends Oct 29" | 试用还没开始 … | Header stamp | KEEP | State | none |
| `paywall.subtitle.trial`, `.subtitle.unlock` | "Try every feature free first, then unlock once to keep it going." | 先免费试用全部功能，之后一次性解锁即可继续使用。 | Paywall and trial page lead | REMOVE | The rows under it say it. | none |
| `onboarding.trial.label` / `.title` | "FREE TRIAL" / "Try Longroad free" | 免费试用 / 免费试用 Longroad | Trial page | REMOVE (label) | It repeats the title. | none |
| `paywall.terms.trial` + `.daysUnit` | "Free trial · 14 days" | 免费试用 · 14 天 | Row | KEEP | Amount | none |
| `paywall.terms.starts` | "Starts when you tap Start free trial." | 从你点「开始免费试用」时算起。 | Under the trial row | REMOVE | The button says it. | none |
| `paywall.terms.after` + `.stops` | "After 14 days: Nightly sync, daily analysis… stop. Your data stays on this iPhone to export or delete." | 14 天之后：每晚的同步…都会停下… | Row | KEEP (payment consequence), once | The "What's included / After the trial: Stops" table on the same sheet says it a second time. | Keep one: the table, with the data line under it. |
| `paywall.terms.unlockOnce` + price + `.oneTime` | "Unlock once $12.99 · A one-time purchase, not a subscription." | 一次性解锁 · 一次性购买，不是订阅。 | Row | KEEP (payment) | Price and terms | Replaced by the baseline's three tiers. |
| `paywall.terms.payment`, `.paymentNone`, `.nothingToEnter` | "Payment info · None · Nothing to enter now, and no automatic charge." | 付款信息 · 无 · 现在什么都不用填，到期也不会自动扣费。 | Row | REWRITE (payment, keep the substance) | "Nothing to enter now" repeats "None". | "Payment info · None · No automatic charge". Under the baseline the yearly trial does renew automatically, so this line must change to the auto-renew disclosure. |
| `paywall.terms.length`, `.noCharge`, `.price`, `.afterTrial`, `.title` | (long forms for the terms sheet) | | "Free trial terms" | KEEP (payment) | Terms | none |
| `paywall.included.title`, `.afterTrial`, items, `.stops`, `.kept`, `.paused*` | "What's included · After the trial: Nightly data sync · Stops" | 包含哪些功能 · 试用之后 … | Table | KEEP | Payment consequence, one copy | none |
| `paywall.included.data` | "Everything is worked out on this iPhone. Your data stays here, and you can export or delete it anytime." | 一切都在这台 iPhone 上计算… | Under the table | KEEP (privacy + consequence) | none | none |
| `paywall.loading`, `.unavailable`, `.awaitingApproval`, `.done`, `paywall.failure.*` | "Getting prices from the App Store", "Purchase didn't go through" | 正在从 App Store 读取价格 … | States and errors | KEEP | none | none |
| `locked.card.trial` + `locked.card.ended` | "FREE TRIAL Ended Fri, Oct 9" | 免费试用 · 10月9日 结束 | Locked card label | REWRITE | The label repeats the title "Your free trial has ended". | Keep the stamp with the date; drop the word label. |
| `locked.title.*` | "Your free trial has ended" | 你的免费试用已结束 | Locked card | KEEP | State | none |
| `locked.message.trialEnded` | "Nightly data sync and hillside updates are paused. Unlock once to pick up where you left off." | 每晚的数据同步和画面更新已暂停。一次性解锁即可接着用。 | Locked card | KEEP the first sentence (payment consequence), REMOVE the second | The Unlock button says it. | none |
| `locked.message.trialAvailable`, `.refunded` | "Your hillside, alerts, and focus sessions begin once you start the free trial." | 开始免费试用后… | Locked card | KEEP | Consequence | none |
| `locked.dataNote` | "Your data stays on this iPhone. Export and delete are always available in Settings." | 数据留在这台 iPhone 上… | Locked Home | KEEP | Non-payment consequence | none |
| `locked.included`, `locked.scene` | "What's included" | 包含哪些功能 | Links | KEEP | Links | none |
| `paywall.purchase.footer` | "Export, import, and delete keep working whether or not Longroad is unlocked." | 无论是否解锁，导出、导入和删除都照常可用。 | Settings › Unlock and Data | REMOVE (in Settings) | The paywall and locked card say it where it matters. | none |

### 2.16 Settings, main screen

Screenshots: `settings_*`, `public-settings_*`, `beta-settings_*`.

| key | English | zh-Hans | where it shows | class | reason | proposed change |
|---|---|---|---|---|---|---|
| `settings.home` | "‹ HOME" | 首页 | Back label | KEEP | Control | none |
| `paywall.purchase.unlocked` + `settings.unlock.*` | "Unlocked ✓ One-time purchase", "Free trial · Day 3 of 14", "Ends Oct 29" | 已解锁 · 一次性购买 / 第 3 天，共 14 天 | Unlock card | KEEP | Purchase state and amounts | none |
| `settings.unlock.notStarted` | "Not started. No payment info needed." | 还没开始。不需要付款信息。 | Unlock card | KEEP (payment) | none | none |
| `settings.unlock.paused` | "Nightly sync and hillside updates are paused." | 每晚的同步与画面更新已暂停。 | Unlock card | KEEP (payment consequence) | none | none |
| `settings.health.reads` | "Reads heart rate, steps, workouts, sleep, and your birth date and sex" | 读取心率、步数、锻炼、睡眠… | Subtitle of the Apple Health row | REMOVE | The page behind the row lists it. | none |
| `settings.nightData.footer` | "Night data is where your sleep and overnight readings come from. Switching sources starts your baselines over." | 夜间数据是睡眠与夜间读数的来源… | Connections footnote | REMOVE | The switch opens a confirmation dialog that states the consequence (`settings.nightData.confirm.*`, KEEP). | none |
| `settings.connections.footer.public` | "Your nights come from Apple Watch. Wear it to bed so Longroad can read your sleep and overnight readings." | 夜间数据来自 Apple Watch… | Connections footnote, public build | REWRITE | A sentence where a row would do | A row "Night data · Apple Watch" (value). The wearing instruction was given in onboarding. |
| `settings.you.row.detail` | "Sex and birth year from Health, region, training, and reference points" | 健康 app 里的性别与出生年份、地区、训练与参照点 | Subtitle of "Your details" | REMOVE | A table of contents of the next page | none |
| `settings.sceneFocus.bodyAge.footer` | "Turning off Body age hides the age comparison everywhere: the figure keeps the same build… Your history is kept…" | 关掉身体年龄后，各处都不再比较年龄… | Subtitle of the Body age tick box | REWRITE | It is a consequence, but a long one. | "Off: no age comparison anywhere. Your history is kept." |
| `settings.sceneFocus.footer` | "Rating your focus sessions is how your personal experiment learns what works for you." | 专注结束时的自评是个人实验了解什么适合你的依据。 | Section footnote | REMOVE | Method; the experiment row has "Learn more". | none |
| `settings.experiment.on`, `.off` | "Reading blocks and walk breaks vary a little so Longroad can learn what suits you. It all stays on this iPhone." / "Off. Focus follows your walk rhythm." | 读段与走动段的长短会有些变化… / 关着。专注按你的走动节奏表走。 | Experiment tick box | KEEP (shorten) | What the switch does | Drop "It all stays on this iPhone." |
| `common.learnMore` | "Learn more ›" | 了解更多 › | Experiment row | KEEP | Link to Methods | none |
| `settings.rhythm.today`, cycle | "Walk rhythm · Today · 40 + 5 min" | 走动节奏表 · 今天 · 40 + 5 分钟 | Row | KEEP | Amounts | none |
| `settings.notifications.permission` + status | "Permission · Allowed" | 系统权限 · 已允许 | Row | KEEP | State | none |
| `settings.alertLayers.advanced` + `.count` | "Alert layers · Advanced · 3 of 3 on" | 提醒分层 · 高级 · 开着 3 层，共 3 层 | Row | KEEP | State. "Advanced" tells most people to skip it. | none |
| `settings.notifications.footer` | "Strain alerts are rare. If you turn them off, the Sunday summary and the walk reminders during focus still come." | 负荷提醒很少。关掉它，周日的小结和专注时的起身提醒照常。 | Notifications footnote | REWRITE | It exists because only one of three kinds has a row. | Show the three kinds as rows (Strain alerts with its tick box; Weekly summary; Walk reminders during focus), each with its state. |
| `settings.notifications.whoopNote` | "WHOOP sends its own alerts too. If you'd rather rely on those, you can turn off Longroad's here." | WHOOP 自己也会发提醒… | Notifications footnote | REMOVE | Advice the tick box already allows | none |
| `settings.data.row.detail`, `.detail.public` | "Encrypted backup, WHOOP Journal, diagnostics, delete all data" | 加密备份、WHOOP Journal、运行报告、删除全部数据 | Subtitle of "Your data" | REWRITE | It exists because "Your data" does not say that deletion is inside. | Name the row "Backup & delete" / "备份与删除" and drop the subtitle. |
| `settings.data.row.value` | "On this iPhone" | 在这台 iPhone 上 | Row value | KEEP (privacy) | none | none |
| `settings.about.languageFooter` | "Longroad follows your iPhone's language. To choose a different language just for Longroad, tap Language to open its page in the Settings app." | Longroad 跟随 iPhone 的语言… | About footnote | REWRITE | It exists because the Language row shows no value. | "Language · English ↗" (value plus an out-of-app mark); drop the footnote. |
| `settings.agePreview.footer`, `settings.widgetMotion.footer` | "Draws the figure at another age for the rest of today. Nothing is recorded." / "Off: the drawn widgets show their still picture. For when the moving figure misbehaves." | 今天剩下的时间… / 关掉：手绘组件只画静止的画… | Beta-only rows | KEEP (first sentences) / REMOVE ("For when the moving figure misbehaves.") | Testers need what a switch does. | none |
| `settings.crossSource.*` | "Resting heart rate readings differ" + body + "Learn more" | 两台设备的静息心率对不上 … | Notice row | KEEP (shorten the body) | State the person cannot see | "Alerts that use it are paused. Check both devices fit snugly." |

### 2.17 Settings, inner pages

Screenshots: `settings-*`.

| key | English | zh-Hans | where it shows | class | reason | proposed change |
|---|---|---|---|---|---|---|
| `settings.profile.health.header` + `settings.profile.fromHealth` | "FROM APPLE HEALTH" + "From Health" on each row | 来自健康 app | You page | REMOVE (row stamps) | The section header says it. | none |
| `settings.profile.reload` + `settings.profile.health.footer` | "Read again from Health" + "Sex and birth year come from the Health app and are only shown here. To change them, edit your details in Health." | 重新读取… / 性别与出生年份来自健康 app，这里只显示… | You page | REWRITE | The footer explains why there is no edit control. | One button "Edit in Health" (`settings.profile.openHealth`) that opens Health; keep "Read again" as a link; drop the footer. |
| `settings.profile.regularlyTrained.footer` | "Turn this on if you train most weeks. Longroad uses it as a starting point until it learns your own baseline." | 大多数周都有训练就打开… | Tick box | REWRITE | It exists because the label is vague. | Label "I train most weeks" / "我大多数周都训练"; the second sentence goes to Methods. |
| `settings.rhr.row.detail`, `settings.rhr.footer` | "The sleeping heart rate your body age compares against." / "…Leave it empty to use the default." | 身体年龄拿来比较的睡眠心率。/ …留空用默认值。 | Row and page | REWRITE | It exists because "Sleep RHR reference" is jargon. | Title "Body age: sleeping heart-rate reference" / "身体年龄的睡眠心率参照"; the placeholder "Default 60" shows the empty case. |
| `settings.rhr.default`, `.isDefault`, `.saved`, `.reset`, `.outOfRange` | "Default 60", "Reference saved." | 默认 60 / 已保存参照点。 | State | KEEP | Saved state | none |
| `settings.vo2.footer` | "Enter a VO₂ max from a lab or running test. Longroad compares it with your watch's average estimate from the past 60 days and keeps that offset." | 填实验室或跑步测试的实测值… | VO₂ max page lead | REWRITE | It exists because the field has no clear label. | Field label "Lab or running-test VO₂ max" / "实验室或跑步测试的 VO₂ max"; the method goes to Methods. |
| field caption = `settings.vo2.title` | "VO₂ MAX CALIBRATION" | VO₂ max 校准值 | Above the field | REMOVE | It repeats the page title. | none |
| `settings.vo2.placeholder`, `.offset`, `.saved*`, `.cleared`, `.outOfRange`, unit | "Not calibrated", "mL/kg/min", "Saved your calibration and offset." | 未校准 … | Field and results | KEEP | State and unit | none |
| `settings.hardwareChanges.footer` | "Record the day you started wearing a new WHOOP. The night you fall asleep that evening counts… strain alerts pause for about 17 nights… usual range rebuilds after 14 qualifying nights." | 登记开始戴新 WHOOP 的那一天… | Device changes lead | REWRITE | The first two sentences explain the button; the rest is consequence. | Date label "First day with the new WHOOP"; button "Record new WHOOP"; keep one line: "Strain alerts pause about 17 nights; your usual rebuilds over 14 nights." |
| `settings.hardwareChanges.linkFooter` | "If you started wearing a new WHOOP, record the day so your baselines restart cleanly." | 换了新 WHOOP 的话，登记那一天… | Under the link row | REMOVE | Covered by renaming the row "Started a new WHOOP" | none |
| `settings.hardwareChanges.empty`, `.recorded` | "No device changes recorded." | 还没有登记过换设备。 | List | KEEP | State | none |
| `settings.rhythm.lead` | "How long you read before getting up, and how long you walk. The steeper the slope, the shorter the reading and the longer the walk." | 读多久起身、走多久。坡越陡… | Walk rhythm lead | REMOVE | The four cards (Reading / Walk break minutes, ordered flat to steep) show it. | none |
| legend + `settings.rhythm.scale` | "— Reading ▬ Walk break · Drawn to a one-hour scale" | 读段 / 走动段 / 按一小时的比例画 | Under the lead | REMOVE | The rows name both parts with minutes; the mini bar is decorative. | none |
| `settings.rhythm.default`, `.reset`, `.today` | "Default 40", "Restore default", "Today" | 默认 40 / 恢复默认 / 今天 | Rows | KEEP | State | none |
| `settings.rhythm.note` | "If you change a slope's times, focus on those days uses your times and isn't part of the personal experiment." | 改过某种坡度的时间后… | Page foot | KEEP (consequence of − / +) | The person cannot see it otherwise. | none |
| `settings.alertLayers.footer` | "Each layer looks for a different kind of change… most people can leave them alone. When Strain alerts is off in Notifications, no strain alerts are sent, whatever this page says." | 每一层找的是数据里不同类型的变化… | Alert layers lead | REWRITE | The last sentence exists because the switches stay live when Strain alerts is off. | Grey out "Short-term changes" with the stamp "Strain alerts off" when they are off; drop the paragraph ("Advanced" on the row says the rest). |
| `settings.alertLayers.*.detail` | "Sudden overnight shifts, sent as strain alerts" | 夜间读数的突然变化，以负荷提醒发出 | Under each switch | KEEP | Where the result goes | none |
| `settings.alertLayers.whoopResetNote` | "These layers were tuned to your WHOOP data, so deleting your WHOOP data turns them all back on." | 这些分层是按你的 WHOOP 数据调的… | Page foot | KEEP (deletion consequence), move | It belongs to the delete action. | Put it in the WHOOP disconnect dialog's "delete" option. |
| `settings.health.reads` list (shared with onboarding) + `onboarding.health.onDevice` | as 2.11 | | Apple Health page | KEEP (privacy) | none | none |
| `onboarding.health.lead` reused | "Longroad reads a few kinds of data from the Health app to draw your hillside." | | Apple Health page lead | REMOVE | Same as 2.11 | none |
| `settings.health.checkInHealth` + `settings.health.footer` | "Check access in Health ›" + "Health doesn't tell apps whether you turned off read access. Data you turned off reads as empty here. To review access, open the Health app and go to Sharing, then Apps." | 在健康 app 里检查权限 › + 健康 app 不告诉第三方 app… | Apple Health page | REWRITE | A platform limit the person cannot see; the path is an instruction. | Keep "Data you turned off in Health reads as empty here."; make the link open Health. |
| `settings.whoop.footer` (page lead) | "Your WHOOP credentials stay in this iPhone's keychain and never leave it. You can also revoke access from your WHOOP account." | WHOOP 凭据只存在这台 iPhone 的钥匙串里… | WHOOP page | KEEP the first sentence (privacy), REMOVE the second | none | none |
| `settings.whoop.status.*` + `onboarding.whoop.connected` | "Status · Connected" + "✓ CONNECTED TO WHOOP" | 状态 · 已连接 + 已连接 WHOOP | WHOOP page | REMOVE (the check line) | Two lines say Connected. | none |
| `settings.whoop.disconnect.footer` | "Disconnecting always removes your WHOOP credentials from this iPhone. Deleting WHOOP data also removes what was calculated from it." | 断开总会删除这台 iPhone 上的 WHOOP 凭据… | Under "Disconnect WHOOP…" | REMOVE | The dialog it opens states every consequence (`settings.whoop.disconnect.message`, KEEP) before anything happens. | none |
| `settings.whoop.disconnect.*` (title, message, options, done*, incomplete) | "Disconnect WHOOP?" + message, "Disconnect and keep history" / "…and delete WHOOP data" | 断开 WHOOP？… | Dialog and results | KEEP (deletion) | none | none |
| `settings.whoop.appleWatchSourceNote` | "Your night data comes from Apple Watch. Connecting WHOOP doesn't change that. To use WHOOP for your nights, switch Night data in Settings." | 夜间数据现在来自 Apple Watch… | WHOOP page | REWRITE | It exists because the source choice lives on another screen. | Put the Night data choice on the WHOOP page as well. |
| `settings.nightData.confirm.*` | "Switch night data source?" + consequences | 换夜间数据的来源？… | Dialog | KEEP | Consequence | none |
| `settings.region.footer` | "Used for age comparisons and public holidays." | 用于年龄对照与公共假日。 | Region chooser | REMOVE | The same as the row's stamp "Age comparisons & holidays" | none |
| `settings.data.lead` | "Longroad keeps everything on this iPhone. It isn't included in iCloud Backup." | Longroad 把一切都存在这台 iPhone 上，不进 iCloud 云备份。 | Data page | KEEP (privacy + data-loss consequence) | none | none |
| `settings.data.export.detail` | "The only way to move your data to a new iPhone: export it here, then import it on the new one." | 把数据搬到新 iPhone 的唯一办法… | Under Export | REMOVE | The lead already says it is not in iCloud Backup. | none |
| `settings.data.import.detail` | "Brings in a backup made by Longroad. You'll need its passphrase." | 导入 Longroad 做的备份，需要它的口令。 | Under Import | REMOVE | The passphrase sheet asks for it. | none |
| `settings.data.journal.detail` | "From journal_entries.csv in your WHOOP data export. Only a few questions, such as alcohol, late caffeine and travel." | 来自 WHOOP 导出数据里的 journal_entries.csv… | Under Import WHOOP Journal | KEEP the first sentence (which file), REMOVE the second | none | none |
| `settings.data.diagnostics.detail*` | "You see the full report first. It has no health readings, WHOOP IDs or tokens…" | 先看到报告全文… | Under Share diagnostics | REWRITE | It exists because "Share" sounds like it sends at once. | Button "Preview diagnostics report"; the preview's preface (KEEP) carries the privacy line. |
| `settings.data.diagnostics.preface` | "This is everything in the report. Nothing leaves this iPhone unless you tap Share." | 下面是报告的全部内容… | Diagnostics sheet | KEEP (privacy) | none | none |
| `settings.data.deleteAll.detail` | "Removes everything Longroad stored on this iPhone. You see what's deleted and what isn't first." | 删除 Longroad 存在这台 iPhone 上的一切… | Under Delete all data | REWRITE | The confirmation sheet states the consequence in full before anything is deleted. | Button "Delete all data…" (the ellipsis means a confirmation follows); drop the subtitle. |
| `paywall.purchase.footer` (Data page) | "Export, import, and delete keep working whether or not Longroad is unlocked." | 无论是否解锁… | Data page foot | REMOVE | See 2.15 | none |
| `settings.data.deleteAll.stamp` | "This iPhone" | 这台 iPhone | Delete sheet stamp | REMOVE | The lead says "on this iPhone". | none |
| `settings.data.deleteAll.lead` | "This removes everything Longroad stored on this iPhone and returns the app to how it was when you first opened it. It can't be undone." | …删除不可撤销。 | Delete sheet | KEEP (deletion) | none | none |
| `settings.data.deleteAll.exportFirst` | "To keep a copy, cancel and export an encrypted backup first." | 想留一份的话，先取消，导出加密备份。 | Delete sheet | REWRITE | An instruction to leave and come back | A secondary button "Export a backup first" on the sheet |
| `settings.data.deleteAll.removes.*`, `.keeps.*` + headers | "Deleted: Your history…" / "Not affected: Data in Apple Health…" | 会删除 … / 不受影响 … | Delete sheet | KEEP (deletion) | none | Drop the counts "4" beside the headers (the lists show them). |
| `settings.data.passphrase.footer`, `.tooShort`, `.mismatch` | "If you forget this passphrase, the backup can't be opened, and Longroad can't recover it." | 口令忘了，备份就打不开… | Passphrase sheet | KEEP (data-loss consequence) | none | none |
| `settings.data.background.*`, import and journal results and failures | "Exporting backup", "Backup imported. Added: 120…", "Nothing was imported." | | Progress and results | KEEP | State and amounts | none |
| `settings.privacy.openWeb` + policy text | "Open on the web" | 在网页上打开 | Privacy page | KEEP (legal; must match `docs/privacy-policy.md`) | none | none |

### 2.18 Widgets and Live Activity

These strings come from `WidgetCopy` (Swift).

| key | English | zh-Hans | where it shows | class | reason | proposed change |
|---|---|---|---|---|---|---|
| `widget.displayName`, `widget.description` | "Hillside Walker", "Today's slope, how far you've come, and your energy ahead." | 山坡小人 / 今天的坡、走到了哪、接下来的精神。 | Widget gallery | KEEP | System metadata | none |
| subtitle and age line (from the app) | the verdict / age line | | Widget caption line | KEEP | Product voice | none |
| `widget.startFocus`, `.endFocus` | "Start focus / End focus" | 开始专注 / 结束专注 | Widget button | REWRITE | Same as 2.1 | Follow the in-app label if it changes ("Start reading"). |
| `widget.openApp`, `.locked`, `.openToUpdate` | "Open Longroad", "Unlock in Longroad" | 打开 Longroad / 在 Longroad 里解锁 | Placeholder | KEEP | State and action | none |
| `widget.reading`, `.walkBreak`, `.exercising`, `.focusing`, `.focusEnded` | "READING" | 在读书 | Live Activity label | REMOVE (while running), KEEP "Focus ended" **[decided: D-UI-9 label]** | The pose mark and the line under it ("Read till the page is full") say the same. | none |
| `widget.say.*` | "Read till the page is full" | 读到这一页写满 | Live Activity line | KEEP | What to do now | none |
| `widget.weather.*` | "Clearing at 2:39 PM" | 转晴 下午2:39 | Live Activity | KEEP | Time | none |
| `widget.rate.*` | "How did this session feel?" | 这一场过得怎么样？ | Live Activity rating | KEEP | Names the control | none |

### 2.19 Other screens and system text

| key | English | zh-Hans | where it shows | class | reason | proposed change |
|---|---|---|---|---|---|---|
| `scene.example.marker` | "Example" | 示例 | Example Home, detail stamps | KEEP | State: these are not your data. | none |
| `scene.example.close.*`, `.day.*` | "Back to my data", "Steep, rainy day" | 回到我的数据 / 陡坡雨天 | Example buttons | KEEP | Controls that name their result | none |
| `methods.intro` | "How the app reads your data, where each number comes from, and what it can't tell you." | app 怎么读你的数据… | Methods header | REMOVE | The title and the contents list say it. | none |
| `methods.*` chapters, experiment and scorecard lines | "Contents", "§ 3", "Settled on Oct 2." | | Methods | KEEP | Reference text: this is where explanations removed elsewhere should go. | Drop "When the result changes, this page says so." from `methods.forecastScorecard.note`. |
| `root.erasureIncomplete.*`, `root.startupFailed` | "Deleting didn't finish" + message | 删除没有做完 … | Alerts | KEEP (deletion) | none | none |
| App Intents sentence keys (20), `AppShortcuts.xcstrings` (6) | "Start Reading Focus", "Read seated, then get up and walk…" | | Shortcuts and Siri | KEEP **[decided: D-UI-10 item 18 exception]** | System metadata | none |
| `InfoPlist.xcstrings` `NSHealthShareUsageDescription`, `NSHealthUpdateUsageDescription` | "Longroad reads your date of birth, biological sex…" | | iOS Health permission sheet | KEEP (legal, required by HealthKit and App Review) | none | none |
| VoiceOver-only keys (`*.a11y`, `*.hint`, `*.spoken`; 34) | "Shows Home with sample data. Nothing of yours is read or saved." | | VoiceOver | KEEP | Not visible. When visible words go (progress words, letters under heads, the "Off" state), keep their meaning in VoiceOver. | none |

## 3. The 15 highest-impact changes, ranked

The ranking weighs how often a person sees the screen and how much the text confuses or costs them. After each change comes the
first-time test: **where do I tap next, and what happens?**

1. **Scene Home: drop the why line** (2.1; decision overlap D-UI-19 item 2 with D-UI-20 item 2).
   - Today two of the four notes are said twice, on every view of Home.
   - Test: "I read *A 25-min walk will do*. I tap *Start reading · 40 min* (change 2) to begin, or I tap *Recovery · Steady*
     under the slope to see why it is steady."
2. **Name what "Start focus" starts** (2.1, 2.12, 2.18; D-UI-10 A1/E1, D-UI-15 item 5, U-10).
   - The label becomes "Start reading · 40 min" / "开始读书 · 40 分钟", or "Start exercise focus" during a workout. Then
     `focus.firstUse.body` goes.
   - Test: "I tap *Start reading · 40 min*; a reading stretch of 40 minutes starts, then a walk."
3. **Turn the hidden verdict-slot buttons into visible ones** (2.1).
   - Today "Connect WHOOP" and "Your free trial ends within a day" are drawn in the verdict's type. They become pen buttons that
     go straight to the WHOOP page or the paywall.
   - Test: "I tap *Connect WHOOP*; WHOOP's sign-in opens." / "I tap *Unlock*; the unlock options open."
4. **Every metric page: drop the header label that repeats the title, and the gloss line** (2.4; D-UI-9, D-UI-19 item 5).
   - The state, the number and its caption come first.
   - Test: "On *Recovery* I see *Steady, 46 ms, Heart rate variability, 7-night average*; I tap *28* to see four weeks, or
     *How it's figured* for the method."
5. **Recovery page: one statement of the state** (2.5; D-UI-10 item 7, D-UI-19 item 6).
   - Remove the sub line, the chart title and the chart's hand note. The tier scale shows one word per tier. "What it means
     today" keeps only the action.
   - This also fixes the Chinese 平稳 / 稳着来 mismatch.
   - Test: "I see *Steady*, my dot inside *Your usual*, *A normal day*; I tap 7 / 28 / 90 to change the record."
6. **Notebook Today: drop the time-group captions and the picture glosses; give the Energy card its forecast in words** (2.3;
   D-UI-19 items 4 and 6).
   - The Energy card's sub becomes "Clear until 2:39 PM" beside "4 h 10 m".
   - Test: "I tap the *Energy* card (*Plenty of energy · Clear until 2:39 PM · 4 h 10 m*) and its page opens."
7. **Replace "answer How do you feel? and…" instructions with the button itself** (2.2, 2.6).
   - This covers the Energy card and page when energy is unknown, expired or estimated: `home.energy.unknown.context`,
     `detail.energy.lead.*`.
   - Test: "I tap *How do you feel?* on the Energy card; the check-in opens; afterwards the card says *Noted 2:40 PM*."
8. **Body age hidden: one veil, one button** (2.2, 2.3, 2.9; D-UI-12 item 1, D-UI-10 item 3).
   - "Show body age" replaces "Hidden for privacy", "Tap to show", "Body age is hidden", "Hidden on Home", "Shown only when you
     ask" and "Hidden with the number".
   - Test: "I tap *Show body age*; the number and its chart appear; *Hide on Home again* puts the veil back."
9. **Check-in sheet: remove "Optional", "Pick how you feel first", the slot label, the "Feeling unwell" header and "Off";
   shorten the unwell footer to its consequence** (2.13).
   - Test: "I tap a figure, *Save* turns on, I tap *Save*; *Noted* appears. I tick *I'm feeling unwell*; the line says these
     nights stay out of my usual and alerts pause, up to two weeks."
10. **Focus card and session end: remove the micro-text** (2.12; U-10, D-UI-9/D-UI-10, spec 10.6).
    - Remove the "Reading" label, `focus.firstUse.body`, "No finish line", the end-sheet caption and "One tap. You can turn
      this off in Settings." Keep the experiment disclosure once.
    - Ask Roger about the progress words and the cost sentence.
    - Test: "During a session I see *Read till the page is full · then walk 5 min* and the page filling; I tap *End focus* to
      stop. At the end I tap one of five figures or *Skip*."
11. **Day so far page: say the bedtime projection once, and drop the method sentence from "What it means today"** (2.7).
    - Test: "I see *62% of today's road, 6,240 steps*, a line to *~9,100*; nothing else to tap but *28*-style controls and the
      folded method."
12. **Onboarding frame: remove the page label, "Page N", the leads that repeat the cards and every "You can change this…
    in Settings"** (2.11; D-UI-9, D-UI-10).
    - Test: "On *Notifications* I see three kinds with when they arrive; I tap *Allow notifications* (the system asks) or *Not
      now* (the next page)."
13. **Night-data page: make the two source cards the choice** (2.11).
    - Remove the details, the "instead" link, the sign-in note and the footers.
    - Test: "I tap *WHOOP*; WHOOP's sign-in opens. I tap *Apple Watch*; the next page tells me to wear it to sleep."
14. **Paywall and trial page: one copy of each term** (2.15; U-6, pricing baseline; App Store 3.1.2).
    - Remove the lead and "Starts when you tap…". Merge the payment row. Keep the "what stops" table once. Do this on
      `claude/pricing-storekit`, and keep the auto-renew disclosures the subscription needs.
    - Test: "I see *14 days free, then $39.99 a year, renews automatically, cancel anytime in Settings*; I tap *Start free
      trial*; the App Store sheet asks me to confirm."
15. **Settings: rename the rows so their subtitles can go; turn explanation footers into controls** (2.16, 2.17).
    - "Backup & delete"; "Language · English ↗"; three notification rows; "Edit in Health"; "I train most weeks"; "Lab or
      running-test VO₂ max"; "Record new WHOOP"; "Preview diagnostics report"; "Export a backup first" on the delete sheet;
      greyed alert layers when strain alerts are off.
    - Remove the subtitles and footers that repeat a dialog (night-data switch, WHOOP disconnect).
    - Test: "To delete everything I tap *Backup & delete › Delete all data…*; a sheet lists what goes and what stays; I can tap
      *Export a backup first* or *Delete everything*."

## 4. Changes that need a layout change, not just text removal

Each item names the decisions it touches. Items marked "ask Roger" reverse or narrow a recorded decision. Roger answered L1, L3,
L4, L6, L12, L13 and L14 on 28 November 2026 (the note at the top); each answer is at the end of its row.

| # | Change | Layout work | Decisions touched |
|---|---|---|---|
| L1 | Why line versus notes on the scene Home | Remove the why line, or make the notes name-only. Recheck the measured text block (`SceneAnnotationLayout`) and the list fallback. | D-UI-19 item 2 and D-UI-20 item 2 overlap; ask Roger which one stays. **Roger, 28 Nov: remove the why line. Done; the measured text block gives its height to the notes.** |
| L2 | Verdict-slot prompts (setup, trial ending) as visible buttons | A pen button under the verdict; route the setup prompt to the WHOOP page or Health, not to Settings' root. | D-UI-19 item 2 (one sentence first), D-UI-15 item 5 (button style); the spec's chrome states |
| L3 | "Start focus" names its session and minutes | Button label from today's rhythm and the detected kind; the widget's focus button follows. | D-UI-10 A1/E1 (only the Start focus button starts focus), D-UI-15 item 5, U-10 (teaching at first use); ask Roger **Roger, 28 Nov: no change ("开始专注的现在就挺好").** |
| L4 | Notebook handle labelled "Notebook" permanently | Grabber plus a button label in place of the expiring gesture caption | U-5 ("同意加把手"; the caption lasts three openings); ask Roger **Roger, 28 Nov: no change (the caption for the first three openings).** |
| L5 | Notebook Today without time-group captions; Energy card stamp carries the time | Spacing between groups instead of captions; stamp slot on the Energy card | D-UI-19 item 4 |
| L6 | No picture glosses (card second words, week row glosses, detail "In the picture: …") | Card header with the plain name only | D-UI-19 item 6 (picture words as the gloss); ask Roger **Roger, 28 Nov: remove the glosses; on the metric pages only the "In the picture" sentence. Done.** |
| L7 | Metric pages without the sheet-frame label and the gloss line | `DetailSheetFrame` shows the mark and the stamp; `DetailPageHeader` loses `gloss` | D-UI-9 (label + stamp record), D-UI-19 item 5 (name and place in the picture) |
| L8 | Recovery tier scale with one word per tier | `TierScale` cell with one label | D-UI-10 item 7 (names and verbs written once on this page), D-UI-19 item 6 |
| L9 | Body age veil as one control over the hero and the chart | One `HatchedVeil` spanning both cards, one button | D-UI-12 item 1 ("Tap to show" kept), D-UI-10 item 3 (veiled by default, two switches unchanged) |
| L10 | Onboarding header without the small-caps label and "Page N" | `OnboardingPageHeader`: back button and tally only | D-UI-10 (page numbers without total), D-UI-9 |
| L11 | Night-data source cards as the choice | Two tappable cards replace the link and the button | D-UI-10 (WHOOP button in ink, no logo) |
| L12 | Tour vocabulary equals Home's ("Recovery", "Energy") | Notes on the example picture renamed; the tier and weather cards keep their drawings | D-UI-19 item 6 (picture words stay in the tour); ask Roger **Roger, 28 Nov: Home's names and forms on the example; the sky card's title removed. Done.** |
| L13 | Focus progress shown by the drawing only | Progress words become a VoiceOver value | D-UI-9 and D-UI-10 (timer as shape, progress only in words); ask Roger **Roger, 28 Nov: the word only as VoiceOver's value; nothing else in focus. Done.** |
| L14 | Session end: the cost sentence or the three facts | Title row or facts row | Spec 10.6 (cost sentence), D-UI-10 item 16; ask Roger **Roger, 28 Nov: the facts stay; the cost sentence title and the caption go. Done.** |
| L15 | Check-in without helper states | Save enabled after the first answer is the only cue | none |
| L16 | Settings rows that replace footers | Three notification rows; Night data choice also on the WHOOP page; Language row with value and ↗; "Backup & delete" row; "Export a backup first" on the delete sheet; greyed alert layers; "Edit in Health" | D-UI-9 (index rows), D-UI-15 (rust outline only for delete) |
| L17 | Paywall with one "what stops" table and the subscription disclosures | Rebuilt on `claude/pricing-storekit` | U-6, pricing baseline (20 November 2026), App Store rule 3.1.2 |
| L18 | Week ledger: a direct "your usual" label on the dashed line | Hand note on the first dashed line; no legend sentence | D-UI-19 item 7 (the usual band as the recurring drawing) |
| L19 | Classic Home summary line in plain names | Only while Release still ships the classic Home | D-UI-14 item 1; D-UI-19 item 2; U-1 step 3 deletes the screen |
| L20 | Hand notes that carry nothing ("See you then", "In a moment") | Remove | D-UI-9 and D-UI-14 item 3 (hand notes allowed, at most two per screen, never carrying needed information) |

**Notes and limits:**

- The first-time-user test was judged from the screenshots and the code, not on a phone.
- The `detail-bodyAgeCalibrating_*` screenshot shows the hidden state, so the calibrating layout was read from the code only.
- Long text outside the catalog was not classified line by line: Methods chapters, notification bodies, the privacy policy.
- Every REMOVE that drops visible words of state must keep the meaning in VoiceOver. The tests that pin keys and text would
  need updating with any change: `UIStringCatalogTests`, the UI tests' identifiers.
